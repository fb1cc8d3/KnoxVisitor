-- Banc hors jeu de la Lame du Visiteur (Knox Visitor 0.1.0, lot « lame ») : fichiers, solo, serveur et joueurs.
--
-- Le jeu est remplacé par un jeu simulé STRICT, écrit d'après ce qui a été vérifié dans le jeu 42.22.2 (classes du
-- jar lues avec KnoxVisitor-RayGun/dev/jdis.py, stubs Umbrella 42.22, media/lua du jeu) :
--   - chaque processus (solo, serveur, joueur) a son propre Lua, comme Kahlua : ni next, ni goto, ni math.random ;
--     ses événements, ses objets, ses joueurs ; l'heure du monde est commune ;
--   - ordre de chargement : solo et joueur = shared/ puis client/ puis server/ ; serveur = shared/ puis server/ ;
--     en multijoueur, les fichiers de server/ tournent aussi chez les joueurs ;
--   - classes strictes : une méthode que le jeu n'a pas (ou que ce banc n'a pas vérifiée) plante avec son nom ;
--   - réseau (LuaManager.GlobalObject et paquets du jar) :
--       syncItemActivated chez un joueur -> serveur : l'objet est cherché dans l'inventaire PRINCIPAL du joueur
--         (ItemContainer.getItemWithID, pas dans les sacs), l'état est posé puis relayé à tous les joueurs proches
--         (SyncItemActivatedPacket.processServer) ; syncItemActivated sur le serveur -> ce joueur seul ;
--         chez un joueur, l'objet est cherché dans les mains du porteur, le sien aussi : rangé dans son inventaire, il
--         n'est pas trouvé (essayé avec les classes du jeu, 42.23, 27/12/2026) ; s'il change, setActivated + son d'allumage (processClient, getItem) ;
--       syncItemModData : serveur seulement, vers les joueurs proches, la modData du joueur est REMPLACÉE
--         (SyncItemModDataPacket.parse : KahluaTable.load) ; rien chez un joueur ni en solo ; le mod ne s'en sert plus
--         pour la charge depuis la 0.5.2 (envoyée à tous les joueurs proches, erreur Java chez un joueur qui ne
--         connaît pas le porteur) ;
--       sendServerCommand(joueur, module, commande, table) : serveur seulement, vers CE joueur
--         (GameServer.sendServerCommand, paquet ClientCommand), qui reçoit OnServerCommand(module, commande, table) ;
--         la charge de la lame part ainsi au seul porteur (0.5.2) ; ItemContainer.getItemById cherche aussi dans les
--         sacs (jar 42.22.2) ;
--       syncItemFields : serveur seulement, vers ce joueur ;
--       sendAddItemToContainer : serveur seulement ; l'objet part avec sa modData ;
--   - InventoryItem.hasModData : table non nulle et non vide ; getModData crée la table ;
--     InventoryItem.setCondition : bornée à [0, max] ; HandWeapon.setActivated ;
--   - le joueur invisible (triche) : CharacterSoundEmitter.playSound rend 0 ;
--   - l'infobulle : ISToolTipInv.render appelle deux fois self.item:DoTooltip(self.tooltip) (mesure, dessin) ;
--     DoTooltip finit par setHeight(y + 5) ; ObjectTooltip.DrawText ne dessine rien en mesure ;
--   - getText : clé cherchée dans les JSON EN du mod, %1 %2 remplacés, nombre entier sans « .0 »
--     (Translator.fixupArgs) ; toute clé demandée doit exister en FR et en EN.
--
-- Usage (Lua 5.4 ou 5.5, /opt/homebrew/bin/lua), depuis la racine du dépôt :
--   lua dev/test_blade.lua [dossier media du mod]              tous les cas
--   lua dev/test_blade.lua [dossier media] --mutations         chaque version cassée du mod doit faire échouer le banc

local MEDIA = "mod/Contents/mods/KnoxVisitor/42/media"
local RUN_MUTATIONS = false
for _, a in ipairs(arg) do
    if a == "--mutations" then RUN_MUTATIONS = true
    elseif a:sub(1, 2) ~= "--" then MEDIA = a end
end
MEDIA = MEDIA:gsub("/$", "")

---------------------------------------------------------------------------------------------------
-- Outils
local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("a"); f:close()
    return s
end

local function listFiles(dir, pattern)
    local out = {}
    local p = io.popen('find "' .. dir .. '" -type f -name "' .. pattern .. '" 2>/dev/null | sort')
    for line in p:lines() do table.insert(out, line) end
    p:close()
    return out
end

local function deepcopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[deepcopy(k)] = deepcopy(x) end
    return t
end

local ttLine -- infobulle (plus bas)
local CURRENT = "?"
local function check(cond, msg)
    if not cond then error({ bench = true, msg = CURRENT .. " : " .. msg }, 2) end
end
local function near(a, b, eps) return a ~= nil and b ~= nil and math.abs(a - b) <= (eps or 1e-6) end

-- un float du jeu (la santé d'un zombie)
local function float(v) return (string.unpack("f", string.pack("f", v))) end

---------------------------------------------------------------------------------------------------
-- Fichiers du mod lus par le banc
local function jsonStrings(path)
    -- JSON plat { "clé": "texte", ... } (format des traductions du jeu)
    local s = readFile(path)
    if not s then return nil end
    local t = {}
    for k, v in s:gmatch('"([^"]+)"%s*:%s*"(.-)"%s*[,}\n]') do t[k] = v end
    return t
end

local LANG = {}
for _, lang in ipairs({ "EN", "FR" }) do
    LANG[lang] = {}
    for _, f in ipairs(listFiles(MEDIA .. "/lua/shared/Translate/" .. lang, "*.json")) do
        for k, v in pairs(jsonStrings(f) or {}) do LANG[lang][k] = v end
    end
end

local function parseBlocks(src, kind)
    local out = {}
    src = src:gsub("/%*.-%*/", "")
    for name, body in src:gmatch(kind .. "%s+([%w_]+)%s*(%b{})") do out[name] = body end
    return out
end
local function keys(body)
    local t = {}
    for k, v in body:gmatch("([%w_]+)%s*=%s*([^,\n]-)%s*,") do
        if t[k] == nil then t[k] = v else t[k] = t[k] .. "|" .. v end
    end
    return t
end

local ITEM_SRC = readFile(MEDIA .. "/scripts/KnoxVisitor/KV_Blade.txt") or ""
local ITEMS = parseBlocks(ITEM_SRC, "item")
local MODELS = parseBlocks(ITEM_SRC, "model")
local BLADE = keys(ITEMS.VisitorBlade or "")
local SOUND_SRC = readFile(MEDIA .. "/scripts/KnoxVisitor/KV_BladeSounds.txt") or ""
local SOUNDS = parseBlocks(SOUND_SRC, "sound")

---------------------------------------------------------------------------------------------------
-- Classes strictes
local function Class(name, parent)
    local c = { name = name, methods = {}, parent = parent }
    c.mt = {
        __index = function(o, k)
            if type(k) == "string" and k:sub(1, 1) == "_" then return nil end -- champ interne du banc
            local cls = c
            while cls do
                local m = cls.methods[k]
                if m ~= nil then return m end
                cls = cls.parent
            end
            error("API absente du jeu simulé : " .. name .. ":" .. tostring(k), 2)
        end,
    }
    function c.make(fields)
        fields = fields or {}
        fields.__class = c
        return setmetatable(fields, c.mt)
    end
    return c
end
local function instanceOf(o, name)
    if type(o) ~= "table" then return false end
    local c = rawget(o, "__class")
    while c do
        if c.name == name then return true end
        c = c.parent
    end
    return false
end

local ArrayList = Class("ArrayList")
function ArrayList.methods:size() return #self._t end
function ArrayList.methods:get(i)
    if i < 0 or i >= #self._t then error("ArrayList.get hors limites : " .. tostring(i), 2) end
    return self._t[i + 1]
end
local function list(t) return ArrayList.make({ _t = t or {} }) end

local Container = Class("ItemContainer")
local Item = Class("InventoryItem")
local HandWeapon = Class("HandWeapon", Item)
local WorldItem = Class("IsoWorldInventoryObject")
function WorldItem.methods:getItem() return self._item end
local Player = Class("IsoPlayer")
local Zombie = Class("IsoZombie")
local CharEmitter = Class("CharacterSoundEmitter")
local WorldEmitter = Class("FMODSoundEmitter")
local Tooltip = Class("ObjectTooltip")
local Layout = Class("ObjectTooltip.Layout")
local LayoutItem = Class("ObjectTooltip.LayoutItem")

---------------------------------------------------------------------------------------------------
-- Le monde : heure commune, processus, réseau
local WORLD = { hours = 100.0 }
local NET = { toServer = {} }
local SERVER, CLIENTS = nil, {}
local ALL = {}
local NEXT_ID = 0
local function newId() NEXT_ID = NEXT_ID + 1; return NEXT_ID end
local SANDBOX = {}

-- Conteneurs
local function newContainer(proc, owner)
    return Container.make({ _proc = proc, _items = {}, _owner = owner })
end
local function collect(c, ft, out)
    for _, it in ipairs(c._items) do
        if it._fullType == ft then table.insert(out, it) end
        if it._inv then collect(it._inv, ft, out) end
    end
    return out
end
function Container.methods:getAllTypeRecurse(ft)
    check(type(ft) == "string" and ft:find("%.") ~= nil, "getAllTypeRecurse doit recevoir le nom complet")
    return list(collect(self, ft, {}))
end
local function addTo(c, item)
    if item._container then
        for i, x in ipairs(item._container._items) do if x == item then table.remove(item._container._items, i); break end end
    end
    table.insert(c._items, item)
    item._container = c
    return item
end
local function removeFrom(item)
    local c = item._container
    if not c then return end
    for i, x in ipairs(c._items) do if x == item then table.remove(c._items, i); break end end
    item._container = nil
end
local function findInContainer(c, id, recurse)
    for _, it in ipairs(c._items) do
        if it._id == id then return it end
        if recurse and it._inv then
            local r = findInContainer(it._inv, id, true)
            if r then return r end
        end
    end
end
-- ItemContainer.getItemById(long) : cherche aussi dans les sacs (jar 42.22.2)
function Container.methods:getItemById(id)
    check(type(id) == "number", "getItemById doit recevoir un nombre")
    return findInContainer(self, id, true)
end

-- Objets
local function makeItem(proc, fullType, id)
    if fullType == "KnoxVisitor.VisitorBlade" then
        check(ITEMS.VisitorBlade ~= nil, "objet VisitorBlade absent du script")
        return HandWeapon.make({ _proc = proc, _id = id or newId(), _fullType = fullType, _md = nil, _act = false,
            _sprite = BLADE.WeaponSprite, _cond = tonumber(BLADE.ConditionMax), _condMax = tonumber(BLADE.ConditionMax),
            _canAct = BLADE.ActivatedItem == "true", _stats = {} })
    end
    if fullType == "Base.Bag_Schoolbag" then
        local it = Item.make({ _proc = proc, _id = id or newId(), _fullType = fullType, _md = nil, _act = false })
        it._inv = newContainer(proc, it)
        return it
    end
    if fullType == "Base.BaseballBat" then
        return HandWeapon.make({ _proc = proc, _id = id or newId(), _fullType = fullType, _md = nil, _act = false,
            _sprite = "BaseballBat", _cond = 10, _condMax = 10, _canAct = false, _stats = {} })
    end
    return Item.make({ _proc = proc, _id = id or newId(), _fullType = fullType, _md = nil, _act = false })
end
function Item.methods:getFullType() return self._fullType end
function Item.methods:getID() return self._id end
function Item.methods:hasModData() return self._md ~= nil and next(self._md) ~= nil end
function Item.methods:getModData() self._md = self._md or {}; return self._md end
function Item.methods:isActivated() return self._act end
function Item.methods:setActivated(v) self._act = v and true or false end
function Item.methods:playActivateDeactivateSound()
    check(self._proc.kind ~= "server", "son d'allumage demandé sur le serveur (il ne joue rien)")
    table.insert(self._proc.sounds, self._act and "KV_BladeIgnite" or "KV_BladeRetract")
end
-- 42.23 (0.7.4) : HandWeapon a ses propres playActivateSound et playDeactivateSound (lampe fixée à l'arme) : muettes ici
function HandWeapon.methods:playActivateDeactivateSound()
    check(self._proc.kind ~= "server", "son d'allumage demandé sur le serveur (il ne joue rien)")
end
function HandWeapon.methods:getSoundByID(id)
    return BLADE.SoundMap and BLADE.SoundMap:match(id == "Activate" and "Activate (KV_%a+)" or "Deactivate (KV_%a+)")
end
function Item.methods:getCondition() return self._cond end
function Item.methods:getConditionMax() return self._condMax end
function Item.methods:setCondition(n) self._cond = math.max(0, math.min(self._condMax, n)) end
-- InventoryItem.DoTooltip : nom, description, puis setHeight(y + padBottom)
function Item.methods:DoTooltip(tt)
    check(instanceOf(tt, "ObjectTooltip"), "DoTooltip(ObjectTooltip) attendu")
    ttLine(tt, self._fullType)
    tt._h = tt._y + 5
    tt._doTooltips = (tt._doTooltips or 0) + 1
end
function HandWeapon.methods:getWeaponSprite() return self._sprite end
function HandWeapon.methods:setWeaponSprite(s) self._sprite = s end
function HandWeapon.methods:getDoorDamage() return self._stats.setDoorDamage or tonumber(BLADE.DoorDamage) end
for _, m in ipairs({ "setMinDamage", "setMaxDamage", "setCriticalChance", "setDoorDamage", "setTreeDamage",
    "setSwingSound", "setZombieHitSound", "setImpactSound", "setDoorHitSound", "setHitFloorSound" }) do
    HandWeapon.methods[m] = function(self, v) self._stats[m] = v end
end

-- Joueurs
local function newPlayer(proc, user, isLocal, num)
    local p = Player.make({ _proc = proc, _user = user, _local = isLocal, _num = num or 0, _x = 10.5, _y = 20.5, _z = 0,
        _invisible = false, _dead = false, _halo = {}, _sounds = {}, _resets = 0 })
    p._inv = newContainer(proc, p)
    p._emitter = CharEmitter.make({ _proc = proc, _player = p, _playing = {}, _plays = 0, _ids = 0, _vol = {},
        _stopped = {} })
    return p
end
function Player.methods:getInventory() return self._inv end
function Player.methods:getPrimaryHandItem() return self._prim end
function Player.methods:getSecondaryHandItem() return self._sec end
function Player.methods:isHandItem(it) return it ~= nil and (it == self._prim or it == self._sec) end
function Player.methods:getAttachedItems()
    local l = self._attached or {}
    return { size = function() return #l end, getItemByIndex = function(_, i) return l[i + 1] end }
end
function Player.methods:isInvisible() return self._invisible end
function Player.methods:isDead() return self._dead end
function Player.methods:isAsleep() return false end
function Player.methods:isLocalPlayer() return self._local end
function Player.methods:getPlayerNum() return self._num end
function Player.methods:getOnlineID() return 20 + self._num end
function Player.methods:getEmitter() return self._emitter end
function Player.methods:getX() return self._x end
function Player.methods:getY() return self._y end
function Player.methods:getZ() return self._z end
function Player.methods:playSound(n)
    check(self._proc.kind ~= "server", "son de personnage demandé sur le serveur")
    table.insert(self._sounds, n)
    if n == "KV_BladeIgnite" or n == "KV_BladeRetract" then table.insert(self._proc.sounds, n) end
    return 1
end
function Player.methods:resetEquippedHandsModels()
    check(self._proc.kind ~= "server", "resetEquippedHandsModels sur le serveur (il ne dessine rien)")
    self._resets = self._resets + 1
end

-- Émetteur du personnage (CharacterSoundEmitter : playSound rend 0 si le personnage est invisible)
function CharEmitter.methods:playSound(n)
    self._plays = self._plays + 1
    if self._player._invisible or self._refuse then return 0 end
    self._ids = self._ids + 1
    local id = 1000 + self._ids
    self._playing[id] = n
    return id
end
function CharEmitter.methods:isPlaying(n)
    for _, x in pairs(self._playing) do if x == n then return true end end
    return false
end
function CharEmitter.methods:setVolume(id, v) self._vol[id] = v end
function CharEmitter.methods:stopSound(id) self._playing[id] = nil; table.insert(self._stopped, id) end
function CharEmitter.methods:stopSoundByName(n)
    for id, x in pairs(self._playing) do if x == n then self._playing[id] = nil end end
end
-- Émetteur libre du monde (son local : playSoundImpl(nom, false, nil))
function WorldEmitter.methods:playSoundImpl(n, doWorld, parent)
    check(doWorld == false and parent == nil, "playSoundImpl(nom, false, nil) attendu : son local")
    self._ids = self._ids + 1
    local id = 5000 + self._ids
    self._playing[id] = n
    return id
end
function WorldEmitter.methods:isPlaying(id) return self._playing[id] ~= nil end
function WorldEmitter.methods:setPos(x, y, z) self._pos = { x, y, z } end
function WorldEmitter.methods:setVolume(id, v) self._vol = v end
function WorldEmitter.methods:stopSound(id) self._playing[id] = nil; self._stopped = id end

function Player.methods:isDoShove() return self._doShove == true end
function Player.methods:getZombieKills() return self._kills or 0 end
function Player.methods:setZombieKills(v) self._kills = v end

-- Zombies (santé en float)
local function newZombie(h, remote) return Zombie.make({ _h = float(h), _dead = false, _sets = 0, _remote = remote }) end
function Zombie.methods:getHealth() return self._h end
function Zombie.methods:setHealth(v) self._h = float(v); self._sets = self._sets + 1 end
function Zombie.methods:isDead() return self._dead end
local ON_SERVER = false
-- sur un serveur, un zombie conduit par le jeu d'un joueur et tué sans lui être retiré revit en 0,1 s (vu en jeu, 42.23.0)
function Zombie.methods:setOwner(o) self._freed = o == nil end
function Zombie.methods:setOwnerPlayer(o) self._freed = self._freed and o == nil end
function Zombie.methods:Kill() if ON_SERVER and not self._freed then return end self._h, self._dead = 0, true end

-- Infobulle
local function newTooltip() return Tooltip.make({ _y = 5, _h = 130, _w = 50, _measure = false, _lines = {}, _drawn = {} }) end
function ttLine(tt, text)
    tt._y = tt._y + 15
    if not tt._measure then table.insert(tt._drawn, text) end
end
function Tooltip.methods:setMeasureOnly(b) self._measure = b; if b then self._y = 5 end end
function Tooltip.methods:getHeight() return self._h end
function Tooltip.methods:setHeight(h) self._h = h end
function Tooltip.methods:beginLayout()
    check(not self._layoutOpen, "beginLayout sans endLayout avant")
    self._layoutOpen = true
    return Layout.make({ _items = {}, _tt = self })
end
function Tooltip.methods:endLayout(l) check(self._layoutOpen, "endLayout sans beginLayout"); self._layoutOpen = false end
function Layout.methods:addItem() local li = LayoutItem.make({}); table.insert(self._items, li); return li end
function Layout.methods:render(x, y, tt)
    check(type(x) == "number" and type(y) == "number" and tt == self._tt, "layout:render(x, y, tooltip) attendu")
    check(near(y, tt._h - 5), "les lignes doivent commencer sous celles du jeu (hauteur - 5)")
    for _, li in ipairs(self._items) do
        y = y + 15
        if not tt._measure then table.insert(tt._drawn, (li._label or "") .. "|" .. (li._value or "")) end
    end
    return y
end
function LayoutItem.methods:setLabel(s, r, g, b, a) check(type(s) == "string" and a ~= nil, "setLabel(texte, r, g, b, a)"); self._label = s end
function LayoutItem.methods:setValue(s, r, g, b, a) check(type(s) == "string" and a ~= nil, "setValue(texte, r, g, b, a)"); self._value = s end

---------------------------------------------------------------------------------------------------
-- Processus
local Process = {}
Process.__index = Process
local KNOWN_EVENTS = { OnWeaponHitCharacter = true, OnTick = true, OnMainMenuEnter = true, OnGameStart = true, EveryOneMinute = true, EveryTenMinutes = true,
    OnKeyPressed = true, OnPlayerUpdate = true, OnEquipPrimary = true, OnEquipSecondary = true,
    OnObjectAdded = true, OnServerCommand = true }   -- 0.5.2 : la charge envoyée au porteur (LuaEventManager.AddEvents, Umbrella events.lua)
local TRANSLATIONS_USED = {}
local MS = 1000                 -- heure de l'ordinateur : 16 ms par image

-- Sources du mod : seulement les fichiers de ce lot (KV_Blade*), plus KV_Core.lua et KV_KillsClient.lua (0.5.7 : le
-- nombre de zombies tués envoyé au tueur), une copie modifiée pour les mutations. Ordre alphabétique, comme le jeu.
local SOURCES, FILE_ORDER = {}, {}
for _, dir in ipairs({ "shared", "client", "server" }) do
    local paths = listFiles(MEDIA .. "/lua/" .. dir, "KV_Blade*.lua")
    for _, extra in ipairs(listFiles(MEDIA .. "/lua/" .. dir, "KV_Core.lua")) do table.insert(paths, extra) end
    for _, extra in ipairs(listFiles(MEDIA .. "/lua/" .. dir, "KV_KillsClient.lua")) do table.insert(paths, extra) end
    table.sort(paths)
    for _, path in ipairs(paths) do
        local rel = path:sub(#(MEDIA .. "/lua/" .. dir .. "/") + 1)
        SOURCES[dir .. "/" .. rel] = readFile(path)
        table.insert(FILE_ORDER, { dir = dir, key = dir .. "/" .. rel })
    end
end
local PATCHED = nil
local function source(k) return (PATCHED and PATCHED[k]) or SOURCES[k] end

local function newProcess(kind, name)
    local p = setmetatable({ kind = kind, name = name, handlers = {}, loaded = {}, players = {}, sounds = {},
        logs = {}, items = {} }, Process)
    table.insert(ALL, p)
    return p
end
function Process:fire(ev, ...) for _, f in ipairs(self.handlers[ev] or {}) do f(...) end end
function Process:localPlayers()
    local out = {}
    for _, pl in ipairs(self.players) do if pl._local then table.insert(out, pl) end end
    return out
end
function Process:player(user)
    for _, pl in ipairs(self.players) do if pl._user == user then return pl end end
end

-- objet de ce processus (inventaires des joueurs, sacs compris)
function Process:findItem(id)
    for _, pl in ipairs(self.players) do
        local r = findInContainer(pl._inv, id, true)
        if r then return r end
        if pl._prim and pl._prim._id == id then return pl._prim end
    end
    for _, it in ipairs(self.items) do if it._id == id then return it end end
end

local function getText(k, ...)
    TRANSLATIONS_USED[k] = true
    local s = LANG.EN[k]
    check(s ~= nil, "clé de traduction absente (EN) : " .. tostring(k))
    check(LANG.FR[k] ~= nil, "clé de traduction absente (FR) : " .. tostring(k))
    local args = { ... }
    for i, v in ipairs(args) do
        if type(v) == "number" and v == math.floor(v) then v = string.format("%d", v) end -- Translator.fixupArgs
        s = s:gsub("%%" .. i, (tostring(v):gsub("%%", "%%%%")))
    end
    return s
end

local sentToServer -- défini plus bas
function Process:makeEnv()
    local p = self
    local env = {}
    env._G = env
    for _, k in ipairs({ "type", "tonumber", "tostring", "pairs", "ipairs", "select", "error", "assert", "pcall",
        "setmetatable", "getmetatable", "rawget", "rawset" }) do env[k] = _G[k] end
    env.unpack = table.unpack
    env.string = { sub = string.sub, format = string.format, find = string.find, match = string.match,
        gsub = string.gsub, len = string.len, lower = string.lower, upper = string.upper, rep = string.rep,
        byte = string.byte, char = string.char, gmatch = string.gmatch }
    env.table = { insert = table.insert, remove = table.remove, concat = table.concat, sort = table.sort }
    env.math = {}
    for k, v in pairs(math) do env.math[k] = v end
    env.math.random, env.math.randomseed = nil, nil -- absents de Kahlua
    env.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
        table.insert(p.logs, table.concat(t, " "))
    end
    env.isClient = function() return p.kind == "client" end
    env.isServer = function() return p.kind == "server" end
    env.getDebug = function() return true end
    env.instanceof = function(o, name) return instanceOf(o, name) end
    env.SandboxVars = { KnoxVisitor = SANDBOX }
    env.getText = getText
    -- shared/TimedActions/ISTransferAction.lua (42.23) : retire, ajoute, quitte les mains ; n'éteint aucune arme
    env.ISTransferAction = { transferItem = function(self, character, item, src, dest)
        check(self == env.ISTransferAction and item._container == src, "ISTransferAction.transferItem mal appelée")
        removeFrom(item)
        addTo(dest, item)
        return item
    end }
    -- shared/TimedActions/ISEquipWeaponAction.lua (42.23) : complete() sur le serveur ; n'allume ni n'éteint une arme
    env.ISTimedActionQueue = { queues = {} }
    env.getTimestampMs = function() return MS end
    env.ISEquipWeaponAction = { Type = "ISEquipWeaponAction", perform = function() return "faite" end, complete = function(self)
        check(not self.done, "ISEquipWeaponAction.complete : une fois par action"); self.done = true
        local it, who = self.item, self.character
        who._prim, who._sec = it, it
        for _, cl in ipairs(CLIENTS) do                  -- sendEquip, vers tous
            table.insert(cl.inbox, { kind = "equip", owner = who._user, t = it._fullType, id = it._id, md = deepcopy(it._md or {}), act = it._act })
        end
        return true
    end }
    -- shared/TimedActions/ISUnequipAction.lua (42.23) : éteint toute arme qui s'allume, sans toucher au modèle, vide les mains
    env.ISUnequipAction = { complete = function(self)
        local it, who = self.item, self.character
        if instanceOf(it, "HandWeapon") then it._act = false end
        if who._prim == it then who._prim = nil end
        if who._sec == it then who._sec = nil end
        return true
    end }
    env.getGameTime = function() return { getWorldAgeHours = function() return WORLD.hours end } end
    env.Events = setmetatable({}, { __index = function(t, k)
        if not KNOWN_EVENTS[k] then error("événement inconnu du banc (à vérifier dans le jeu) : " .. tostring(k), 2) end
        local e = { Add = function(f) p.handlers[k] = p.handlers[k] or {}; table.insert(p.handlers[k], f) end,
                    Remove = function() end }
        rawset(t, k, e)
        return e
    end })
    env.getOnlinePlayers = function()
        check(p.kind ~= "solo", "getOnlinePlayers en solo (liste vide dans le jeu)")
        return list(p.players)
    end
    env.getNumActivePlayers = function()
        check(p.kind ~= "server", "getNumActivePlayers sur le serveur")
        return #p:localPlayers()
    end
    env.getSpecificPlayer = function(i)
        if p.kind == "server" then return nil end
        return p:localPlayers()[i + 1]
    end
    env.getWorld = function()
        return { getFreeEmitter = function(_, x, y, z)
            p.worldEmitter = p.worldEmitter or WorldEmitter.make({ _playing = {}, _ids = 0 })
            p.worldEmitter._pos = { x, y, z }
            return p.worldEmitter
        end }
    end
    env.HaloTextHelper = {
        addGoodText = function(pl, text) table.insert(pl._halo, "+" .. text) end,
        addBadText = function(pl, text) table.insert(pl._halo, "-" .. text) end,
    }
    -- réseau
    env.syncItemActivated = function(player, item)
        if p.kind == "client" then
            if not player._local then return end
            table.insert(NET.toServer, { from = p, user = player._user, kind = "activated", id = item._id, act = item._act })
        elseif p.kind == "server" then
            for _, cl in ipairs(CLIENTS) do
                if cl.user == player._user then
                    table.insert(cl.inbox, { kind = "activated", owner = player._user, id = item._id, act = item._act })
                end
            end
        end
    end
    env.syncItemModData = function(player, item)
        if p.kind ~= "server" then return end
        p.modDataSyncs = (p.modDataSyncs or 0) + 1
        for _, cl in ipairs(CLIENTS) do
            table.insert(cl.inbox, { kind = "moddata", id = item._id, md = deepcopy(item._md or {}) })
        end
    end
    env.sendServerCommand = function(player, module, command, args)
        check(p.kind == "server", "sendServerCommand hors du serveur (ne fait rien dans le jeu)")
        check(type(module) == "string" and type(command) == "string" and type(args) == "table",
            "sendServerCommand(joueur, module, commande, table)")
        p.serverCmds = (p.serverCmds or 0) + 1
        for _, cl in ipairs(CLIENTS) do
            if cl.user == player._user then
                table.insert(cl.inbox, { kind = "servercmd", module = module, command = command, args = deepcopy(args) })
            end
        end
    end
    env.syncItemFields = function(player, item)
        if p.kind ~= "server" then return end
        for _, cl in ipairs(CLIENTS) do
            if cl.user == player._user then table.insert(cl.inbox, { kind = "fields", id = item._id, cond = item._cond }) end
        end
    end
    env.instanceItem = function(ft) return makeItem(p, ft) end
    if p.kind ~= "server" then
        env.Keyboard = { KEY_APOSTROPHE = 40 }
        env.getFileReader = function() return nil end   -- ModOptions.ini : voir test_reglages.lua
        env.getFileWriter = function() return nil end
        env.PZAPI = { ModOptions = { create = function(_, id, name)
            check(type(id) == "string" and type(name) == "string", "ModOptions:create(id, nom)")
            p.modOptionsId = id
            return {
                addKeyBind = function(_, oid, n, key, tip)
                    check(type(n) == "string" and type(tip) == "string", "addKeyBind(id, nom, touche, info)")
                    return { getValue = function() return p.keyValue or key end }
                end,
                addSlider = function(_, oid, n, mn, mx, step, v, tip)
                    check(mn == 0 and mx >= 100 and type(tip) == "string", "addSlider(id, nom, min, max, pas, valeur, info)")
                    return { getValue = function() return p.humVolume or v end }
                end,
            }
        end } }
        -- media/lua/client/ISUI/ISInventoryPaneContextMenu.lua (42.22.2, l. 2853)
        env.ISInventoryPaneContextMenu = { onActivateItem = function(light, player)
            local playerObj = env.getSpecificPlayer(player)
            light:setActivated(not light:isActivated())
            env.syncItemActivated(playerObj, light)
            light:playActivateDeactivateSound()
            p.vanillaActivate = (p.vanillaActivate or 0) + 1
        end }
        -- media/lua/client/ISUI/ISToolTipInv.lua : mesure puis dessin
        env.ISToolTipInv = { render = function(self)
            self.tooltip:setMeasureOnly(true)
            if self.item then self.item:DoTooltip(self.tooltip) end
            self.tooltip:setMeasureOnly(false)
            self._measuredH = self.tooltip:getHeight()
            self.tooltip._y = 5
            if self.item then self.item:DoTooltip(self.tooltip) end
        end }
    end
    env.require = function(name)
        if name == "ISUI/ISInventoryPaneContextMenu" or name == "ISUI/ISToolTipInv" or name == "PZAPI/ModOptions" then
            check(p.kind ~= "server", "require d'un fichier client du jeu sur le serveur : " .. name)
            return
        end
        for _, dir in ipairs({ "shared", "client", "server" }) do
            local k = dir .. "/" .. name .. ".lua"
            if SOURCES[k] then
                check(not (p.kind == "server" and dir == "client"), "require d'un fichier de client/ sur le serveur")
                p:loadFile(k)
                return
            end
        end
        error("require introuvable : " .. tostring(name), 2)
    end
    self.env = env
    return env
end

function Process:loadFile(k)
    if self.loaded[k] then return end
    self.loaded[k] = true
    local chunk, err = load(source(k), "@" .. k, "t", self.env)
    if not chunk then error("syntaxe : " .. tostring(err)) end
    chunk()
end

function Process:boot()
    self:makeEnv()
    local dirs = (self.kind == "server") and { "shared", "server" } or { "shared", "client", "server" }
    for _, dir in ipairs(dirs) do
        for _, f in ipairs(FILE_ORDER) do if f.dir == dir then self:loadFile(f.key) end end
    end
    return self
end
function Process:B() return self.env.KnoxVisitor and self.env.KnoxVisitor.Blade end

---------------------------------------------------------------------------------------------------
-- Réseau : messages en attente
local function applyToClient(cl, m)
    if m.kind == "activated" then
        -- SyncItemActivatedPacket.getItem / processClient
        local item
        local owner = cl:player(m.owner)
        if owner then                                    -- en main seulement, chez le porteur aussi (27/12/2026)
            if owner._prim and owner._prim._id == m.id then item = owner._prim
            elseif owner._sec and owner._sec._id == m.id then item = owner._sec end
        end
        if item and item._act ~= m.act then
            item._act = m.act                            -- le bruit du jeu : muet pour une arme (42.23)
        end
    elseif m.kind == "equip" then                        -- EquipPacket : l'objet, avec son état, dans les mains du joueur
        local pl = cl:player(m.owner)
        if pl._local then
            local mine = findInContainer(pl._inv, m.id, false)
            pl._prim, pl._sec = mine, mine
            cl:fire("OnEquipPrimary", pl, mine)
        elseif pl then
            local copy = makeItem(cl, m.t, m.id)
            copy._md, copy._act = deepcopy(m.md), m.act
            pl._prim, pl._sec = copy, copy
        end
    elseif m.kind == "moddata" then
        local item = cl:findItem(m.id)
        if not item then
            for _, pl in ipairs(cl.players) do
                if pl._prim and pl._prim._id == m.id then item = pl._prim end
            end
        end
        if item then item._md = deepcopy(m.md); cl.modDataIn = (cl.modDataIn or 0) + 1 end
        cl.lastMd = cl.lastMd or {}
        cl.lastMd[m.id] = deepcopy(m.md)
    elseif m.kind == "servercmd" then
        cl.cmdIn = (cl.cmdIn or 0) + 1
        if m.module == "KnoxVisitor" and m.command == "bladeCharge" then
            cl.chargeIn = (cl.chargeIn or 0) + 1
            cl.lastMd = cl.lastMd or {}
            cl.lastMd[m.args.id] = { KV_bladeCharge = m.args.c, KV_bladeT = m.args.t }
        end
        cl:fire("OnServerCommand", m.module, m.command, m.args)
    elseif m.kind == "fields" then
        local item = cl:findItem(m.id)
        if item then item._cond = m.cond end
    elseif m.kind == "addItem" then
        local pl = cl:player(m.owner)
        local item = makeItem(cl, m.t, m.id)
        item._md = deepcopy(m.md); item._act = m.act
        addTo(pl._inv, item)
        cl.lastMd = cl.lastMd or {}
        cl.lastMd[m.id] = deepcopy(m.md)
    end
end

local function flush()
    for _ = 1, 4 do
        local q = NET.toServer
        NET.toServer = {}
        for _, m in ipairs(q) do
            if SERVER and m.kind == "activated" then
                local sp = SERVER:player(m.user)
                -- SyncItemActivatedPacket.processServer : inventaire principal seulement (getItemWithID)
                local item = sp and findInContainer(sp._inv, m.id, false)
                if item and item._canAct then
                    item._act = m.act
                    for _, cl in ipairs(CLIENTS) do
                        table.insert(cl.inbox, { kind = "activated", owner = m.user, id = m.id, act = m.act })
                    end
                end
            end
        end
        for _, cl in ipairs(CLIENTS) do
            local inbox = cl.inbox
            cl.inbox = {}
            for _, m in ipairs(inbox) do applyToClient(cl, m) end
        end
    end
end

-- Une minute de jeu, puis 20 images. Comme GameTime.update (jar 42.22.2) : EveryTenMinutes (toutes les 10 minutes)
-- part AVANT EveryOneMinute dans la même mise à jour.
local function ticks(n)
    for _ = 1, n do
        MS = MS + 16
        for _, p in ipairs(ALL) do
            p:fire("OnTick")
            if p.kind ~= "server" then
                for _, pl in ipairs(p:localPlayers()) do p:fire("OnPlayerUpdate", pl) end
            end
        end
        flush()
    end
end
local function advance(minutes)
    for _ = 1, minutes do
        WORLD.minute = (WORLD.minute or 0) + 1
        WORLD.hours = WORLD.hours + 1 / 60
        for _, p in ipairs(ALL) do
            if WORLD.minute % 10 == 0 then p:fire("EveryTenMinutes") end
            p:fire("EveryOneMinute")
        end
        flush()
        ticks(20)
    end
end

-- Un serveur dont le temps va vite saute des appels d'EveryOneMinute (banc de pz-modkit, 18/12/2026, serveur dédié à
-- x40 : 136 appels pour 144,8 minutes de jeu) : le temps passe, l'appel n'a pas lieu quand skip(k) est vrai.
local function advanceSkipping(minutes, skip)
    for k = 1, minutes do
        WORLD.minute = (WORLD.minute or 0) + 1
        WORLD.hours = WORLD.hours + 1 / 60
        for _, p in ipairs(ALL) do
            if WORLD.minute % 10 == 0 then p:fire("EveryTenMinutes") end
            if not skip(k) then p:fire("EveryOneMinute") end
        end
        flush()
        ticks(20)
    end
end

local function resetWorld()
    NET.toServer = {}
    SERVER, CLIENTS, ALL = nil, {}, {}
    WORLD.hours, WORLD.minute = 100.0, 0
    for k in pairs(SANDBOX) do SANDBOX[k] = nil end
end

-- Solo : un processus, un joueur local
local function solo()
    resetWorld()
    local p = newProcess("solo", "solo")
    local pl = newPlayer(p, "solo", true, 0)
    table.insert(p.players, pl)
    p:boot()
    return p, pl
end

-- Multijoueur : un serveur et des joueurs ; chaque joueur voit les autres (mains copiées).
local function multi(users)
    resetWorld()
    SERVER = newProcess("server", "serveur")
    for _, u in ipairs(users) do table.insert(SERVER.players, newPlayer(SERVER, u, false, 0)) end
    for _, u in ipairs(users) do
        local cl = newProcess("client", "joueur " .. u)
        cl.user, cl.inbox = u, {}
        for _, v in ipairs(users) do table.insert(cl.players, newPlayer(cl, v, v == u, 0)) end
        table.insert(CLIENTS, cl)
    end
    SERVER:boot()
    for _, cl in ipairs(CLIENTS) do cl:boot() end
    return SERVER, CLIENTS
end
local function clientOf(user) for _, cl in ipairs(CLIENTS) do if cl.user == user then return cl end end end

-- Le serveur donne une lame neuve à un joueur (comme la caisse K-7 puis le transfert : l'objet part avec sa modData).
local function giveBlade(user)
    local sp = SERVER:player(user)
    local blade = makeItem(SERVER, "KnoxVisitor.VisitorBlade")
    check(SERVER:B().prepareNew(blade, WORLD.hours) == true, "prepareNew doit rendre vrai pour une lame")
    addTo(sp._inv, blade)
    for _, cl in ipairs(CLIENTS) do
        if cl.user == user then
            table.insert(cl.inbox, { kind = "addItem", owner = user, t = blade._fullType, id = blade._id,
                md = deepcopy(blade._md), act = blade._act })
        end
    end
    flush()
    return blade
end

-- Prendre en main à deux mains, partout (serveur, ce joueur, et la copie chez les autres).
local function equip(user, id)
    local sp = SERVER:player(user)
    local it = findInContainer(sp._inv, id, false)
    local A = SERVER.env.ISEquipWeaponAction
    check(setmetatable({ item = it, character = sp }, { __index = A }):complete() == true and sp._prim == it, "prise en main sur le serveur")
    flush()
end
local function unequip(user)
    SERVER:player(user)._prim, SERVER:player(user)._sec = nil, nil
    for _, cl in ipairs(CLIENTS) do local pl = cl:player(user); pl._prim, pl._sec = nil, nil end
end

-- Un coup, comme IsoGameCharacter.Hit : événement Lua, puis dégâts réduits (x 0,2) ; mort par le jeu là où il
-- décide (solo, serveur ; un joueur n'applique pas les dégâts d'un zombie qu'il ne contrôle pas).
local function hit(proc, attacker, z, weapon, damage, applied)
    proc:fire("OnWeaponHitCharacter", attacker, z, weapon, damage)
    if applied == false or z._dead or proc.kind == "client" then return end
    z._h = float(z._h - damage * 0.2)
    if z._h <= 0 then z._h = 0; z._dead = true end
end

local function lastHalo(pl) return pl._halo[#pl._halo] or "" end

-- Chez un joueur, la modData de la lame est exactement la dernière reçue du serveur : le mod ne l'écrit jamais.
local function sameTable(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not sameTable(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local function mirror(cl, item)
    check(cl.lastMd and cl.lastMd[item._id] ~= nil, "le joueur n'a rien reçu pour cette lame")
    check(sameTable(item._md or {}, cl.lastMd[item._id]), "chez le joueur, la charge a été écrite par le mod (pas par le serveur)")
end
local function charge(it) return it._md and it._md.KV_bladeCharge end

---------------------------------------------------------------------------------------------------
-- Scénarios
local SCENARIOS = {}
local n = 0
local function scenario(name, f) table.insert(SCENARIOS, { name = name, f = f }) end
local function ok(msg) n = n + 1; print("  ok : " .. msg) end

local function ignite(proc, pl, blade)
    proc.env.ISInventoryPaneContextMenu.onActivateItem(blade, pl._num)
    flush()
    ticks(10)
end
local function tooltipOf(proc, item)
    local ui = { tooltip = newTooltip(), item = item }
    proc.env.ISToolTipInv.render(ui)
    return ui
end

---------------------------------------------------------------------------------------------------
scenario("fichiers : objet, modèles, sons, options, traductions, code compatible Kahlua", function()
    check(ITEMS.VisitorBlade ~= nil, "objet KnoxVisitor.VisitorBlade absent de KV_Blade.txt")
    check(ITEM_SRC:match("module%s+KnoxVisitor") ~= nil, "module KnoxVisitor attendu")
    check(BLADE.ItemType == "base:weapon" and BLADE.TwoHandWeapon == "true" and BLADE.Categories == "base:longblade",
        "arme à deux mains, lame longue, comme le Ray Saber")
    check(BLADE.ActivatedItem == "true" and tonumber(BLADE.LightStrength) and tonumber(BLADE.LightDistance),
        "ActivatedItem et lumière")
    check(tonumber(BLADE.ConditionLowerChanceOneIn) >= 1000000, "ne s'use pas : ConditionLowerChanceOneIn énorme")
    check(BLADE.Sharpness == nil and BLADE.AmmoType == nil, "ni tranchant qui s'émousse, ni munition")
    check(BLADE.WeaponSprite == "KnoxVisitor.KV_Blade", "modèle éteint KnoxVisitor.KV_Blade")
    check(BLADE.Icon == "KV_VisitorBlade" and BLADE.Tooltip == "Tooltip_KV_VisitorBlade", "icône et infobulle")
    check(BLADE.SoundMap and BLADE.SoundMap:find("Activate KV_BladeIgnite", 1, true)
        and BLADE.SoundMap:find("Deactivate KV_BladeRetract", 1, true), "sons d'allumage et d'extinction")
    -- deux modèles, mêmes attaches que le Ray Saber, fichiers .x et texture présents
    local function pngSize(path)
        local s = readFile(path)
        if not s or s:sub(2, 4) ~= "PNG" then return nil end
        local function u32(i) local a, b, c, d = s:byte(i, i + 3); return ((a * 256 + b) * 256 + c) * 256 + d end
        return u32(17), u32(21)
    end
    for _, m in ipairs({ "KV_Blade", "KV_BladeLit" }) do
        local body = MODELS[m]
        check(body ~= nil, "modèle absent : " .. m)
        local mesh, tex = body:match("mesh%s*=%s*([%w_/]+)"), body:match("texture%s*=%s*([%w_/]+)")
        check(mesh == "KnoxVisitor/" .. m and tex == "KnoxVisitor/KV_Blade", "maillage / texture de " .. m)
        local x = readFile(MEDIA .. "/models_X/" .. mesh .. ".x") or ""
        check(x:sub(1, 16) == "xof 0303txt 0032" and x:find("Mesh") ~= nil, "fichier .x absent ou illisible : " .. mesh)
        check(body:find("attachment%s+world%s*{") and body:find("attachment%s+Bip01_Prop2%s*{"), "attaches de " .. m)
        check(body:find("offset = %-0%.013 0%.0001 0%.0025,") ~= nil, "attache en main du Ray Saber (Bip01_Prop2)")
    end
    local tw, th = pngSize(MEDIA .. "/textures/KnoxVisitor/KV_Blade.png")
    check(tw == 128 and th == 128, "texture 128 x 128")
    local iw, ih = pngSize(MEDIA .. "/textures/Item_KV_VisitorBlade.png")
    check(iw == 32 and ih == 32, "icône 32 x 32")
    -- sons : chaque son nommé par le mod existe, chaque fichier existe (wav mono 16 bits)
    local named = { "KV_BladeIgnite", "KV_BladeRetract", "KV_BladeHum", "KV_BladeSwing", "KV_BladeHit",
        "KV_BladeHitHard", "KV_BladeFizzle", "KV_BladeLow" }
    check(SOUND_SRC:match("module%s+Base") ~= nil, "sons dans le module Base (comme le Ray Saber)")
    for _, s in ipairs(named) do
        local body = SOUNDS[s]
        check(body ~= nil, "son absent : " .. s)
        for file in body:gmatch("file%s*=%s*([%w_/%.]+)") do
            local w = readFile(MEDIA .. "/" .. file:gsub("^media/", ""))
            check(w and w:sub(1, 4) == "RIFF" and w:sub(9, 12) == "WAVE", "fichier son absent : " .. file)
            check(w:byte(23) == 1 and w:byte(35) == 16, "wav mono 16 bits attendu : " .. file)
        end
    end
    -- 0.7.4, tous les sons du mod : le jeu affaiblit un son à partir de distanceMin (10 par défaut) : réglé à 10 cases ou
    -- moins sans lui, il arrivait à pleine puissance à n'importe quelle distance
    local clips = 0
    -- 0.7.4 : un bruit quand on range l'arme à la ceinture ou à l'étui et quand on l'en décroche (ISAttachItemHotbar et
    -- ISDetachItemHotbar ne jouent rien si l'objet n'en nomme pas ; toutes les armes du jeu en ont un, plus de 300)
    for f, name in pairs({ KV_Blade = "VisitorBlade", KV_Items = "VisitorRay" }) do
        local it = (readFile(MEDIA .. "/scripts/KnoxVisitor/" .. f .. ".txt") or ""):match("item " .. name .. "%s*(%b{})") or ""
        check(it:find("AttachmentType", 1, true) and it:find("AttachSound = %w+Attach,") and it:find("DetachSound = %w+Detach,"), name .. " : muet à la ceinture ou à l'étui")
    end
    for _, f in ipairs({ "KV_BladeSounds", "KV_Sounds", "KV_BeaconSounds", "KV_VisitorCoreSounds" }) do
        for name, body in pairs(parseBlocks(readFile(MEDIA .. "/scripts/KnoxVisitor/" .. f .. ".txt") or "", "sound")) do
            for clip in body:gmatch("clip%s*(%b{})") do
                local k = keys(clip)
                clips = clips + 1
                check(tonumber(k.distanceMax) > tonumber(k.distanceMin or 10), "portée : distanceMin manque à " .. name)
            end
        end
    end
    check(clips >= 20, "sons du mod lus : " .. clips)
    local hum = keys(SOUNDS.KV_BladeHum)
    check(hum.loop == "true" and tonumber(hum.volume) <= 0.06, "bourdonnement en boucle et très discret (<= 0,06)")
    -- les sons écrits dans le Lua existent
    for k in pairs(SOURCES) do
        local src = source(k)
        for s in src:gmatch('"(KV_Blade%a+)"') do
            check(SOUNDS[s] ~= nil or s == "KV_Blade" or s == "KV_BladeLit", "son inconnu dans " .. k .. " : " .. s)
        end
    end
    -- options de partie : bloc de ce lot, traduit en FR et EN
    local so = readFile(MEDIA .. "/sandbox-options.txt") or ""
    for _, o in ipairs({ "BladeOneHitKill", "BladeLitMinutes", "BladeRechargeMinutes" }) do
        local body = so:match("option%s+KnoxVisitor%." .. o .. "%s*(%b{})")
        check(body ~= nil, "option absente : KnoxVisitor." .. o)
        check(body:find("page = KnoxVisitor", 1, true) and body:find("translation = KnoxVisitor_" .. o, 1, true),
            "page et traduction de " .. o)
        for _, lang in ipairs({ "FR", "EN" }) do
            check(LANG[lang]["Sandbox_KnoxVisitor_" .. o] and LANG[lang]["Sandbox_KnoxVisitor_" .. o .. "_tooltip"],
                "traduction " .. lang .. " de l'option " .. o)
        end
    end
    check(so:match("BladeLitMinutes.-default%s*=%s*60") and so:match("BladeRechargeMinutes.-default%s*=%s*120")
        and so:match("BladeOneHitKill.-default%s*=%s*true"), "valeurs par défaut 60 / 120 / vrai")
    for _, lang in ipairs({ "FR", "EN" }) do
        check(LANG[lang]["KnoxVisitor.VisitorBlade"] ~= nil, "nom de l'objet en " .. lang)
        check(LANG[lang].Tooltip_KV_VisitorBlade ~= nil, "infobulle en " .. lang)
    end
    check(LANG.FR["KnoxVisitor.VisitorBlade"] == "Lame du Visiteur" and LANG.EN["KnoxVisitor.VisitorBlade"] == "Visitor's Blade",
        "noms du plan : Lame du Visiteur / Visitor's Blade")
    -- code : rien que Kahlua n'a pas, aucune chaîne non ASCII
    for k in pairs(SOURCES) do
        local code = source(k):gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", "")
        check(not code:find("[^%w_%.:]next%s*%("), "next() n'existe pas dans Kahlua : " .. k)
        check(not code:find("%f[%w_]goto%f[^%w_]"), "goto n'existe pas dans Kahlua : " .. k)
        check(not code:find("math%.random"), "math.random n'existe pas dans Kahlua (ZombRand) : " .. k)
        for str in code:gmatch('"([^"\n]*)"') do
            check(not str:find("[\128-\255]"), "chaîne non ASCII (le jeu l'affiche « ? ») dans " .. k .. " : " .. str)
        end
    end
    -- pas de recette, pas de réparation, pas de butin : aucun autre script ne nomme la lame
    for _, f in ipairs(listFiles(MEDIA .. "/scripts", "*.txt")) do
        if not f:find("KV_Blade", 1, true) then
            check(not (readFile(f) or ""):find("VisitorBlade", 1, true), "la lame est nommée hors de son script : " .. f)
        end
    end
    for k in pairs(SOURCES) do
        check(not source(k):find("ProceduralDistributions", 1, true), "pas de butin pour la lame : " .. k)
    end
    ok("objet, 2 modèles (+ texture 128, icône 32), 8 sons, 3 options traduites, code Kahlua sans non-ASCII")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : lame neuve, allumée par le menu, vidée en 60 minutes, éteinte seule", function()
    local p, pl = solo()
    local B = p:B()
    check(B ~= nil and B.prepareNew ~= nil, "interface KnoxVisitor.Blade.prepareNew absente")
    local blade = makeItem(p, "KnoxVisitor.VisitorBlade")
    check(B.prepareNew(blade, WORLD.hours) == true, "prepareNew rend vrai")
    check(charge(blade) == 1 and blade._md.KV_bladeT == WORLD.hours and not blade._act, "neuve : pleine, éteinte, horloge à maintenant")
    check(B.prepareNew(makeItem(p, "Base.BaseballBat"), WORLD.hours) == false, "prepareNew refuse un autre objet")
    addTo(pl._inv, blade)
    pl._prim, pl._sec = blade, blade
    p:fire("OnEquipPrimary", pl, blade)
    ignite(p, pl, blade)
    check(blade._act and blade._sprite == "KnoxVisitor.KV_BladeLit", "allumée : modèle allumé")
    check(blade._stats.setMinDamage == 8.5 and blade._stats.setMaxDamage == 8.5 and blade._stats.setSwingSound == "KV_BladeSwing"
        and blade._stats.setHitFloorSound == "KV_BladeHit", "allumée : dégâts et sons de la lame")
    check(p.sounds[#p.sounds] == "KV_BladeIgnite" and (p.vanillaActivate or 0) == 0, "son d'allumage, pas l'action du jeu")
    check(lastHalo(pl) == "+Charge: 100 %", "message de charge : " .. lastHalo(pl))
    check(pl._resets >= 1, "modèle en main refait")
    advance(30)
    check(near(charge(blade), 0.5, 1e-9), "30 minutes allumée : 50 %, vu " .. tostring(charge(blade)))
    advance(24)
    check(charge(blade) <= 0.1 and lastHalo(pl) == "-Blade low" and pl._sounds[#pl._sounds] == "KV_BladeLow",
        "lame faible sous 10 %")
    advance(6)
    check(charge(blade) == 0 and not blade._act, "vide à 60 minutes : éteinte")
    check(blade._sprite == "KnoxVisitor.KV_Blade" and blade._stats.setMinDamage == 0.2, "éteinte : modèle et dégâts")
    check(lastHalo(pl) == "-Blade depleted", "message « épuisée »")
    check(p.sounds[#p.sounds] == "KV_BladeRetract", "son d'extinction")
    -- à vide : refus
    ignite(p, pl, blade)
    check(not blade._act and pl._sounds[#pl._sounds] == "KV_BladeFizzle", "à vide, elle ne s'allume pas")
    check(lastHalo(pl):find("^%-Blade empty, full in ") ~= nil, "message « vide » avec le temps : " .. lastHalo(pl))
    ok("neuve pleine ; allumée 60 min (option par défaut) puis éteinte seule, messages et sons")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : recharge lame éteinte, dans un sac, au sol, horloge sauvegardée", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    B.prepareNew(blade, WORLD.hours)
    blade._md.KV_bladeCharge = 0
    pl._prim, pl._sec = blade, blade
    advance(60)
    check(near(charge(blade), 0.5, 1e-6), "en main, éteinte : 50 % en 60 minutes, vu " .. tostring(charge(blade)))
    advance(5)
    check(near(charge(blade), 0.5 + 5 / 120, 1e-6), "en main : recharge à la minute près (5 minutes), vu " .. tostring(charge(blade)))
    -- allumée : pas de recharge
    ignite(p, pl, blade)
    local c0 = charge(blade)
    advance(10)
    check(near(charge(blade), c0 - 10 / 60, 1e-6), "allumée : la charge baisse, sans recharge")
    ignite(p, pl, blade)
    check(not blade._act, "éteinte")
    -- dans un sac : recharge toutes les 10 minutes
    local bag = addTo(pl._inv, makeItem(p, "Base.Bag_Schoolbag"))
    pl._prim, pl._sec = nil, nil
    addTo(bag._inv, blade)
    advance((10 - WORLD.minute % 10) % 10)          -- juste après un passage des 10 minutes
    blade._md.KV_bladeCharge, blade._md.KV_bladeT = 0.2, WORLD.hours
    advance(60)
    check(near(charge(blade), 0.7, 1e-6), "dans un sac : +50 % en 60 minutes, vu " .. tostring(charge(blade)))
    advance(120)
    check(charge(blade) == 1, "pleine, jamais plus de 100 %")
    -- au sol : pas suivie, rattrape son retard quand on la reprend
    removeFrom(blade)
    table.insert(p.items, blade)
    blade._md.KV_bladeCharge, blade._md.KV_bladeT = 0.1, WORLD.hours
    advance(30)
    check(charge(blade) == 0.1, "au sol : rien ne bouge")
    for i, it in ipairs(p.items) do if it == blade then table.remove(p.items, i) end end
    addTo(pl._inv, blade)
    advance(10)
    check(near(charge(blade), 0.1 + 40 / 120, 1e-6), "reprise : rattrape les 40 minutes, vu " .. tostring(charge(blade)))
    -- horloge revenue en arrière : on repart de maintenant, sans rien perdre
    blade._md.KV_bladeT = WORLD.hours + 5
    advance(10)
    check(near(charge(blade), 0.1 + 40 / 120, 1e-6) and near(blade._md.KV_bladeT, WORLD.hours, 1e-9), "horloge future remise à maintenant")
    -- lame sans données (créée par un administrateur) : pleine au premier passage
    local admin = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    check(B.getCharge(admin) == 1 and not admin:hasModData(), "sans données : comptée pleine, rien écrit")
    advance(10)
    check(charge(admin) == 1 and admin._md.KV_bladeT ~= nil, "sans données : remplie par le serveur")
    ok("recharge 120 min (défaut), sac, sol + rattrapage, plafond 100 %, horloge future, lame d'administrateur")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : serveur rapide, appels d'EveryOneMinute sautés : le temps écoulé compte (0.6.3)", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    B.prepareNew(blade, WORLD.hours)
    pl._prim, pl._sec = blade, blade
    p:fire("OnEquipPrimary", pl, blade)
    ignite(p, pl, blade)
    -- 31 minutes, un appel sur trois sauté : 21 appels ; avant la 0.6.3, 21 minutes retirées et 10 de recharge rendues
    advanceSkipping(31, function(k) return k % 3 == 0 end)
    check(near(charge(blade), 1 - 31 / 60, 1e-9), "31 minutes allumée, 21 appels : 31 minutes retirées, vu " .. tostring(charge(blade)))
    -- un trou de 20 minutes (serveur arrêté) : dix au plus
    advanceSkipping(20, function() return true end)
    advance(1)
    check(near(charge(blade), 1 - 41 / 60, 1e-9), "20 minutes sans appel : dix au plus, vu " .. tostring(charge(blade)))
    -- éteinte 5 minutes en main, puis rallumée : elle repart d'un allumage (recharge, puis une minute)
    ignite(p, pl, blade)
    advance(5)
    local c0 = charge(blade)
    check(near(c0, 1 - 41 / 60 + 5 / 120, 1e-9), "éteinte en main : recharge, vu " .. tostring(c0))
    ignite(p, pl, blade)
    advance(1)
    check(near(charge(blade), c0 - 1 / 60, 1e-9), "rallumée : une minute, pas le temps éteint, vu " .. tostring(charge(blade)))
    ok("appels sautés : temps écoulé (31 minutes en 21 appels), dix au plus, rallumée : une minute")
end)

---------------------------------------------------------------------------------------------------
scenario("revenu lame allumée sur un serveur resté allumé : objet neuf, même numéro, modèle sauvegardé (0.7.2)", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    blade._act = true
    check(B.applyState(blade, pl) == true and blade:getDoorDamage() == B.STATS.on.door, "allumée : valeurs de la lame")
    check(B.applyState(blade, pl) == false, "déjà fait : rien à refaire")
    -- le jeu sauvegarde l'état et le modèle, pas les dégâts aux portes et aux arbres, le critique ni les sons
    local back = makeItem(p, "KnoxVisitor.VisitorBlade", blade:getID())
    back._act, back._sprite = true, B.SPRITE_ON
    check(B.applyState(back, pl) == true, "objet neuf au même numéro : pris pour déjà réglé")
    local s = back._stats
    check(s.setDoorDamage == B.STATS.on.door and s.setTreeDamage == B.STATS.on.tree and s.setCriticalChance == B.STATS.on.crit
        and s.setSwingSound == B.STATS.on.swing, "objet neuf : valeurs de lame allumée")
    check(B.applyState(back, pl) == false, "puis plus rien à refaire")
    ok("objet neuf au même numéro : portes, arbres, critique et sons remis")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : allumer demande une minute de charge ; touche ; extinction hors des mains ; reprise du sac", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    B.prepareNew(blade, WORLD.hours)
    blade._md.KV_bladeCharge = 0.5 / 60          -- une demi-minute de lame
    pl._prim, pl._sec = blade, blade
    p:fire("OnKeyPressed", 40); ticks(5)
    check(not blade._act, "moins d'une minute de charge : refus")
    advance(1)                                     -- +1/120 : un peu plus d'une minute de lame
    p:fire("OnKeyPressed", 40); ticks(5)
    check(blade._act, "une minute de charge : la touche l'allume")
    p:fire("OnKeyPressed", 41); ticks(5)
    check(blade._act, "une autre touche ne fait rien")
    p:fire("OnKeyPressed", 40); ticks(5)
    check(not blade._act, "la touche l'éteint")
    blade._md.KV_bladeCharge = 0.8
    p:fire("OnKeyPressed", 40); ticks(10)
    pl._prim, pl._sec = nil, nil
    ticks(10)
    check(not blade._act and p.sounds[#p.sounds] == "KV_BladeRetract", "rangée allumée : elle s'éteint")
    -- pas en main : refus
    ignite(p, pl, blade)
    check(not blade._act and lastHalo(pl) == "-Hold the blade first", "pas en main : refus")
    -- lame prise dans un sac (horloge vieille de 9 minutes) puis allumée : la recharge d'avant est comptée
    local bag = addTo(pl._inv, makeItem(p, "Base.Bag_Schoolbag"))
    addTo(bag._inv, blade)
    advance((10 - WORLD.minute % 10) % 10)          -- juste après un passage des 10 minutes
    blade._md.KV_bladeCharge, blade._md.KV_bladeT = 0.4, WORLD.hours
    advance(9)
    check(charge(blade) == 0.4, "pas de passage des 10 minutes : charge stockée inchangée")
    addTo(pl._inv, blade); pl._prim, pl._sec = blade, blade
    local shown = B.chargeAt(blade, WORLD.hours)
    check(near(shown, 0.4 + 9 / 120, 1e-9), "infobulle : 9 minutes de recharge comptées")
    p:fire("OnKeyPressed", 40); ticks(2)
    check(blade._act, "allumée tout de suite")
    advance(1)
    check(near(charge(blade), 0.4 + 9 / 120 - 1 / 60, 1e-6),
        "1re minute allumée : recharge d'avant comptée puis une minute de lame, vu " .. tostring(charge(blade)))
    ok("seuil d'une minute, touche (et pas une autre), extinction hors des mains, recharge comptée avant l'allumage")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : infobulle (charge en %, temps avant d'être pleine, temps qui reste)", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    B.prepareNew(blade, WORLD.hours)
    blade._md.KV_bladeCharge = 0.25
    local ui = tooltipOf(p, blade)
    check(ui.item == blade, "l'objet de l'infobulle est remis après le dessin")
    local d = ui.tooltip._drawn
    check(d[1] == "KnoxVisitor.VisitorBlade", "lignes du jeu d'abord")
    check(d[2] == "Charge:|25 %", "ligne de charge : " .. tostring(d[2]))
    check(d[3] == "Full in:|1 h 30 min", "temps avant d'être pleine : " .. tostring(d[3]))
    check(ui._measuredH == ui.tooltip._h, "la mesure compte nos lignes (même hauteur au dessin)")
    check(ui.tooltip._h == 5 + 15 * 3 + 5, "hauteur : lignes du jeu + 2 lignes")
    advance(30)                                    -- sans passage du serveur pour un objet pas en main : projection
    d = tooltipOf(p, blade).tooltip._drawn
    check(d[2] == "Charge:|50 %" and d[3] == "Full in:|1 h 0 min", "projection entre deux passages : " .. tostring(d[2]) .. " " .. tostring(d[3]))
    blade._md.KV_bladeCharge, blade._md.KV_bladeT = 0.9, WORLD.hours
    d = tooltipOf(p, blade).tooltip._drawn
    check(d[3] == "Full in:|12 min", "moins d'une heure : minutes seules : " .. tostring(d[3]))
    blade._md.KV_bladeCharge = 1
    d = tooltipOf(p, blade).tooltip._drawn
    check(d[2] == "Charge:|100 %" and d[3] == "Full|", "pleine : " .. tostring(d[3]))
    pl._prim, pl._sec = blade, blade
    p:fire("OnKeyPressed", 40); ticks(5)
    advance(15)
    d = tooltipOf(p, blade).tooltip._drawn
    check(d[2] == "Charge:|75 %" and d[3] == "Lit, time left:|45 min", "allumée : temps qui reste : " .. tostring(d[3]))
    -- 0.7.2 : glissée allumée dans une caisse : la copie du joueur garde l'ancien état, l'infobulle ne la dit plus allumée
    pl._prim, pl._sec = nil, nil
    d = tooltipOf(p, blade).tooltip._drawn
    check(string.find(d[3], "Full in:", 1, true) == 1, "rangée allumée : infobulle " .. tostring(d[3]))
    pl._prim, pl._sec = blade, blade
    -- autre objet : infobulle du jeu, rien de plus
    local bat = makeItem(p, "Base.BaseballBat")
    local u2 = tooltipOf(p, bat)
    check(#u2.tooltip._drawn == 1 and u2.item == bat, "autre objet : rien ajouté")
    -- une erreur pendant le dessin : l'objet est quand même remis, l'erreur remonte
    local ui3 = { tooltip = newTooltip(), item = blade }
    local savedDo = Item.methods.DoTooltip
    Item.methods.DoTooltip = function() error("boom") end
    local okr = pcall(p.env.ISToolTipInv.render, ui3)
    Item.methods.DoTooltip = savedDo
    check(not okr and ui3.item == blade, "erreur : l'objet d'origine est remis et l'erreur remonte")
    -- 0.7.2 : une bibliothèque chargée avant nous (Starlit) remplace DoTooltip dans la table de méthodes de l'objet le temps
    -- du dessin : l'objet reçu a la forme d'un objet du jeu (une table dans __index), et nos lignes sont là
    local relay0 = p:B().client.tooltipRelay(blade)
    local methods = getmetatable(relay0).__index
    check(type(methods) == "table", "relais : table de méthodes")
    local before = methods.DoTooltip
    check(type(before) == "function", "relais : la bibliothèque lit DoTooltip pour le remettre")
    methods.DoTooltip = function() error("l'infobulle de la bibliothèque ne connaît pas nos lignes") end
    local tip0 = newTooltip()
    relay0:DoTooltip(tip0)
    methods.DoTooltip = before
    check(#tip0._drawn == 3 and Item.methods.DoTooltip == savedDo, "bibliothèque d'infobulles : lignes du jeu et les nôtres, vrai objet intact")
    -- un autre mod qui demande une méthode de l'objet pendant le dessin : elle passe à la vraie lame
    local relay = p:B().client.tooltipRelay(blade)
    check(relay:getFullType() == "KnoxVisitor.VisitorBlade" and relay:isActivated() == blade._act, "relais : méthodes de la lame")
    ok("25 % / 1 h 30 min, projection, 12 min, pleine, allumée 45 min, autre objet intact, objet remis après erreur")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : un coup de lame allumée tue ; éteinte, vide ou option coupée : non", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    B.prepareNew(blade, WORLD.hours)
    pl._prim, pl._sec = blade, blade
    p:fire("OnKeyPressed", 40); ticks(5)
    check(blade._act, "allumée")
    for _, h in ipairs({ 3.8, 1.8, 0.5 }) do
        local z = newZombie(h); hit(p, pl, z, blade, 7.0); ticks(1)
        check(z._dead, "allumée : tue à " .. h)
    end
    local tiny = newZombie(3.8); hit(p, pl, tiny, blade, 0.01); check(tiny._dead, "même avec des dégâts minuscules")
    local ig = newZombie(2.9); local h0 = ig._h
    hit(p, pl, ig, blade, 8.0, false); ticks(1)
    check(not ig._dead and ig._h == h0, "coup ignoré par le jeu : santé rendue")
    -- 0.7.3 : gilet pare-balles et « Défense maximum des armures de zombies » à 100 : dégâts à 0, le jeu ne tue jamais
    p.env.SandboxVars.ZombieLore = { ZombiesMaxDefense = 100 }
    local kills = pl:getZombieKills()
    local vest = newZombie(1.5); hit(p, pl, vest, blade, 0); ticks(1)
    check(vest._dead and pl:getZombieKills() == kills + 1, "armure à 100 : tué, compté une fois")
    local solo = p.env.isServer    -- 0.7.5 : retiré à son conducteur avant d'être tué, sinon il revit
    local send = p.env.sendServerCommand
    p.env.isServer, p.env.sendServerCommand, ON_SERVER = function() return true end, function() end, true
    local vest1 = newZombie(1.5); hit(p, pl, vest1, blade, 0); ticks(1)
    p.env.isServer, p.env.sendServerCommand, ON_SERVER = solo, send, false
    check(vest1._dead, "armure à 100, sur un serveur : la mort tient")
    p.env.SandboxVars.ZombieLore.ZombiesMaxDefense = 85
    local vest2 = newZombie(1.5); hit(p, pl, vest2, blade, 0); ticks(1)
    check(not vest2._dead and vest2._h == 1.5, "réglage d'origine : un coup sans dégâts ne tue pas")
    p.env.SandboxVars.ZombieLore = nil
    -- 0.7.2 : la santé déjà descendue dans ce tick par l'arme d'un autre joueur : le tueur reçoit son compte, rien à rendre
    local KV, told = p.env.KnoxVisitor, {}
    local sendKills = KV.sendKills
    KV.sendKills = function(who) told[#told + 1] = who end
    local low = newZombie(0.0001); hit(p, pl, low, blade, 7.0); ticks(1)
    check(low._dead and #told == 1 and told[1] == pl, "santé descendue par une autre arme : le tueur ne reçoit pas son compte")
    local low2 = newZombie(0.0001); hit(p, pl, low2, blade, 7.0, false); ticks(1)
    check(not low2._dead and low2._sets == 0 and #told == 1, "santé descendue par une autre arme, coup ignoré : pas la nôtre à rendre")
    KV.sendKills = sendKills
    -- vide mais encore allumée (avant la minute du serveur) : pas de coup mortel
    blade._md.KV_bladeCharge = 0
    local z0 = newZombie(3.8); hit(p, pl, z0, blade, 1.0); ticks(1)
    check(not z0._dead and z0._sets == 0, "lame vide : pas de coup mortel")
    ticks(10)
    check(not blade._act, "lame vide : éteinte")
    -- éteinte : faible
    blade._md.KV_bladeCharge = 1
    local off = newZombie(3.8); hit(p, pl, off, blade, 0.3); ticks(1)
    check(not off._dead and off._sets == 0, "éteinte : zombie seulement blessé")
    -- autre arme
    local bat = makeItem(p, "Base.BaseballBat")
    local zb = newZombie(2.0); hit(p, pl, zb, bat, 1.0); ticks(1)
    check(not zb._dead and zb._sets == 0, "autre arme : rien")
    -- option coupée
    SANDBOX.BladeOneHitKill = false
    p:fire("OnKeyPressed", 40); ticks(5)
    check(blade._act, "rallumée")
    local zo = newZombie(3.8); hit(p, pl, zo, blade, 7.0); ticks(1)
    check(not zo._dead and zo._sets == 0, "option coupée : dégâts normaux")
    ok("allumée tue (3,8 / 1,8 / 0,5, dégâts minuscules), coup ignoré rendu, vide / éteinte / autre arme / option : non")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : ne s'use pas ; options de partie lues", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    B.prepareNew(blade, WORLD.hours)
    blade:setCondition(3)
    advance(10)
    check(blade._cond == blade._condMax, "état remis au maximum toutes les 10 minutes")
    SANDBOX.BladeLitMinutes, SANDBOX.BladeRechargeMinutes = 30, 60
    pl._prim, pl._sec = blade, blade
    p:fire("OnKeyPressed", 40); ticks(5)
    advance(30)
    check(charge(blade) == 0 and not blade._act, "option 30 minutes allumée : vide et éteinte à 30 minutes")
    advance(30)
    check(near(charge(blade), 0.5, 1e-6), "option recharge 60 minutes : 50 % en 30 minutes")
    check(p:B().client.timeText(75) == "1 h 15 min" and p:B().client.timeText(5) == "5 min", "durées lisibles")
    ok("état remis ; BladeLitMinutes 30 et BladeRechargeMinutes 60 respectées")
end)

---------------------------------------------------------------------------------------------------
scenario("solo : bourdonnement discret, réglable, arrêté par son identifiant ; joueur invisible", function()
    local p, pl = solo()
    local B = p:B()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    B.prepareNew(blade, WORLD.hours)
    pl._prim, pl._sec = blade, blade
    local em = pl._emitter
    p:fire("OnKeyPressed", 40); ticks(60)
    check(em._plays == 1 and em:isPlaying("KV_BladeHum"), "bourdonnement lancé une fois")
    local id = 1000 + em._ids
    check(em._vol[id] == 1.0, "volume 100 %")
    p.humVolume = 40; ticks(10)
    check(em._vol[id] == 0.4, "volume suit le réglage du joueur")
    p.humVolume = 0; ticks(10)
    check(not em:isPlaying("KV_BladeHum"), "réglage 0 : coupé")
    p.humVolume = 100; ticks(10)
    check(em:isPlaying("KV_BladeHum"), "relancé")
    local id2 = 1000 + em._ids
    p:fire("OnKeyPressed", 40); ticks(10)
    check(not em:isPlaying("KV_BladeHum") and em._stopped[#em._stopped] == id2, "arrêt par identifiant (prévient les autres)")
    -- invisible : émetteur du monde, local, qui suit le joueur
    pl._invisible = true
    local before = em._plays
    p:fire("OnKeyPressed", 40); ticks(30)
    check(em._plays == before, "invisible : pas d'essai sur l'émetteur muet du personnage")
    local we = p.worldEmitter
    check(we and we:isPlaying(5001), "invisible : bourdonnement sur un émetteur du monde")
    pl._x = 30.5; ticks(10)
    check(we._pos[1] == 30.5 and we._ids == 1, "suit le joueur sans relancer")
    pl._invisible = false; ticks(10)
    check(not we:isPlaying(5001) and em:isPlaying("KV_BladeHum"), "redevenu visible : retour sur le personnage")
    p:fire("OnKeyPressed", 40); ticks(10)
    -- son refusé : un seul essai par allumage
    em._refuse = true; before = em._plays
    p:fire("OnKeyPressed", 40); ticks(60)
    check(em._plays == before + 1, "son refusé : un seul essai")
    ok("une fois, volume réglable, coupé à 0, arrêt par identifiant, invisible sur l'émetteur du monde, un seul essai")
end)

---------------------------------------------------------------------------------------------------
scenario("multijoueur : le serveur tient la charge, le joueur allume, l'autre joueur voit", function()
    multi({ "alice", "bob" })
    local ca, cb = clientOf("alice"), clientOf("bob")
    check(SERVER:B().server ~= nil, "serveur : partie serveur chargée")
    check(ca:B().server == nil, "joueur : server/ s'arrête tout de suite")
    local sb = giveBlade("alice")
    local ab = ca:findItem(sb._id)
    check(ab and charge(ab) == 1 and ab._md.KV_bladeT == sb._md.KV_bladeT, "le joueur reçoit la lame pleine, avec son horloge")
    equip("alice", sb._id)
    local pa = ca:player("alice")
    ignite(ca, pa, ab)
    check(ab._act and sb._act, "allumée chez le joueur et sur le serveur")
    check(cb:player("alice")._prim._act, "l'autre joueur reçoit l'état")
    ticks(40)
    check(cb:player("alice")._prim._sprite == "KnoxVisitor.KV_BladeLit", "l'autre joueur voit le modèle allumé")
    check(#SERVER.sounds == 0, "aucun son joué sur le serveur")
    advance(30)
    check(near(charge(sb), 0.5, 1e-9) and near(charge(ab), 0.5, 1e-9), "30 minutes : 50 % sur le serveur et chez le joueur")
    mirror(ca, ab)
    -- 0.5.2 : la charge part au seul porteur, plus par syncItemModData (à tous les joueurs proches)
    check((ca.chargeIn or 0) > 0, "la charge arrive chez le porteur")
    check((cb.chargeIn or 0) == 0 and (cb.modDataIn or 0) == 0, "la charge n'est plus envoyée à l'autre joueur")
    check((SERVER.modDataSyncs or 0) == 0, "plus de syncItemModData pour la charge")
    -- le joueur n'écrit jamais la charge : la sienne est toujours une copie de celle du serveur
    advance(30)
    check(charge(sb) == 0 and not sb._act, "vide sur le serveur : éteinte par le serveur")
    check(charge(ab) == 0 and not ab._act, "chez le joueur aussi")
    ticks(20)
    check(#ca.sounds == 2 and ca.sounds[2] == "KV_BladeRetract",
        "éteinte par le serveur : un seul bruit chez le porteur (0.7.4), vu " .. table.concat(ca.sounds, ","))
    mirror(ca, ab)
    ticks(40)
    check(not cb:player("alice")._prim._act and cb:player("alice")._prim._sprite == "KnoxVisitor.KV_Blade",
        "l'autre joueur la voit éteinte")
    -- 0.7.2 : glissée allumée à la ceinture : la copie accrochée arrive avec le modèle allumé (dédié, 2026-12-27)
    local seen = cb:player("alice")
    local belt = makeItem(cb, "KnoxVisitor.VisitorBlade", sb._id)
    belt._act, belt._sprite = true, "KnoxVisitor.KV_BladeLit"
    seen._attached = { belt }
    local resets = seen._resets
    ticks(40)
    check(belt._sprite == "KnoxVisitor.KV_Blade" and not belt._act and seen._resets == resets + 1,
        "à la ceinture d'un autre joueur : la lame est encore dessinée")
    ticks(80)
    check(seen._resets == resets + 1, "à la ceinture d'un autre joueur : modèle refait sans raison")
    seen._attached = nil
    -- recharge sur le serveur, envoyée
    advance(60)
    check(near(charge(sb), 0.5, 1e-6) and near(charge(ab), 0.5, 1e-6), "recharge du serveur envoyée au joueur")
    mirror(ca, ab)
    -- dans un sac : le serveur la recharge aussi
    unequip("alice")
    local sbag = addTo(SERVER:player("alice")._inv, makeItem(SERVER, "Base.Bag_Schoolbag"))
    local abag = addTo(pa._inv, makeItem(ca, "Base.Bag_Schoolbag")); abag._id = sbag._id
    addTo(sbag._inv, sb); addTo(abag._inv, ab)
    advance(60)
    check(near(charge(sb), 1, 1e-6) and near(charge(ab), 1, 1e-6), "dans un sac : pleine, envoyé au joueur")
    mirror(ca, ab)
    -- l'infobulle du joueur : charge et temps lus sur sa copie
    local d = tooltipOf(ca, ab).tooltip._drawn
    check(d[2] == "Charge:|100 %" and d[3] == "Full|", "infobulle du joueur : " .. tostring(d[2]))
    ok("allumage relayé, charge tenue et envoyée par le serveur, extinction à vide relayée, recharge (sac compris)")
end)

---------------------------------------------------------------------------------------------------
-- 0.7.4 : combien de fois chaque bruit est joué, selon qui éteint la lame
scenario("bruits (0.7.4) : un seul à l'allumage, un seul à l'extinction, par la touche ou par « Déséquiper »", function()
    local function count(p, name) local n = 0 for _, s in ipairs(p.sounds) do if s == name then n = n + 1 end end return n end
    local p, pl = solo()
    local blade = addTo(pl._inv, makeItem(p, "KnoxVisitor.VisitorBlade"))
    p:B().prepareNew(blade, WORLD.hours)
    pl._prim, pl._sec = blade, blade
    p:fire("OnEquipPrimary", pl, blade)
    ignite(p, pl, blade); ticks(20)
    check(blade._act and count(p, "KV_BladeIgnite") == 1 and count(p, "KV_BladeRetract") == 0, "allumée : un seul bruit")
    ignite(p, pl, blade); ticks(20)
    check(not blade._act and count(p, "KV_BladeRetract") == 1, "éteinte par le joueur : un seul bruit")
    ignite(p, pl, blade); ticks(20)
    blade._act = false; pl._prim, pl._sec = nil, nil            -- ISUnequipAction.start : le jeu éteint, sans bruit
    ticks(20)
    check(count(p, "KV_BladeIgnite") == 2 and count(p, "KV_BladeRetract") == 2, "éteinte par le jeu : le mod joue le bruit")
    ok("un bruit par allumage et par extinction, aussi quand le jeu éteint la lame lui-même")
end)

---------------------------------------------------------------------------------------------------
scenario("multijoueur : joueur modifié (lame vide allumée), état, lame hors des mains", function()
    multi({ "alice" })
    local ca = clientOf("alice")
    local sb = giveBlade("alice")
    local ab = ca:findItem(sb._id)
    equip("alice", sb._id)
    local pa, sp = ca:player("alice"), SERVER:player("alice")
    sb._md.KV_bladeCharge = 0                      -- le serveur sait qu'elle est vide
    -- un client modifié allume quand même (sans passer par le mod, sans sa surveillance) et frappe
    local savedUpdate = ca.handlers.OnPlayerUpdate
    ca.handlers.OnPlayerUpdate = {}
    ab._act = true; ca.env.syncItemActivated(pa, ab); flush()
    check(sb._act, "le serveur a reçu l'allumage")
    local z = newZombie(3.8); hit(SERVER, sp, z, sb, 1.0); ticks(1)
    check(not z._dead, "sur le serveur, une lame vide ne tue pas")
    advance(1)
    check(not sb._act and not ab._act, "le serveur l'éteint dans la minute, le joueur aussi")
    ca.handlers.OnPlayerUpdate = savedUpdate
    -- état : remis par le serveur, envoyé
    sb._md.KV_bladeCharge = 1
    SERVER.env.syncItemModData(sp, sb); flush()
    sb:setCondition(2); ab._cond = 2
    advance(10)
    check(sb._cond == sb._condMax and ab._cond == ab._condMax, "état remis par le serveur et envoyé au joueur")
    -- une lame allumée hors des mains (joueur modifié) : éteinte au passage des 10 minutes
    ignite(ca, pa, ab)
    check(sb._act, "rallumée")
    unequip("alice")
    pa._prim, pa._sec = ab, ab                     -- le joueur modifié croit la tenir encore
    advance(10)
    check(not sb._act, "hors des mains sur le serveur : éteinte")
    check(not ab._act, "le joueur reçoit l'extinction")
    ok("lame vide allumée par un client modifié : ne tue pas, éteinte ; état remis ; lame hors des mains éteinte")
end)

---------------------------------------------------------------------------------------------------
scenario("multijoueur (0.7.2) : lame allumée glissée des mains dans une caisse, éteinte pour qui la reprend", function()
    multi({ "alice", "bob" })
    local ca, cb = clientOf("alice"), clientOf("bob")
    local sb = giveBlade("alice"); local ab = ca:findItem(sb._id)
    equip("alice", sb._id); ignite(ca, ca:player("alice"), ab)
    advance(5)
    check(sb._act, "serveur : lame allumée avant de la ranger")
    -- d'un conteneur à un autre, le serveur du jeu déplace l'objet lui-même : aucun Lua (createItemTransaction)
    local crate, T = newContainer(SERVER, nil), SERVER.env.ISTransferAction
    removeFrom(sb); addTo(crate, sb)
    unequip("alice"); removeFrom(ab)
    ticks(40); advance(30)
    check(sb._act, "caisse : toujours allumée pour le serveur (le message du porteur ne l'y trouve pas)")
    removeFrom(sb); addTo(SERVER:player("bob")._inv, sb)
    table.insert(cb.inbox, { kind = "addItem", owner = "bob", t = sb._fullType, id = sb._id, md = deepcopy(sb._md), act = sb._act })
    flush()
    check(cb:findItem(sb._id)._act, "cas pas atteint : bob reprend la lame allumée")
    equip("bob", sb._id)
    check(not ca:player("bob")._prim._act, "alice voit la lame éteinte dès que bob la prend en main")
    ticks(20)
    check(not cb:findItem(sb._id)._act and not sb._act, "bob : lame éteinte tant qu'il ne l'allume pas")
    check(cb:player("bob"):getEmitter():isPlaying("KV_BladeHum") == false, "bob : pas de bourdonnement")
    check(sb._sprite == BLADE.WeaponSprite, "et son modèle aussi, sur le serveur")
    ignite(cb, cb:player("bob"), cb:findItem(sb._id)); check(sb._act, "bob l'allume")
    equip("bob", sb._id); ticks(20)
    check(sb._act and cb:findItem(sb._id)._act, "déjà en main (d'une main à l'autre) : elle reste allumée")
    advance(1)
    check(sb._sprite ~= BLADE.WeaponSprite, "modèle allumé sur le serveur")
    -- posée au sol : le seul transfert que le serveur du jeu fait par ISTransferAction (TransactionProcessor.lua)
    local floor = newContainer(SERVER, nil)
    check(T:transferItem(SERVER:player("bob"), sb, sb._container, floor) == sb, "le transfert du jeu rend l'objet")
    check(sb._container == floor and not sb._act and sb._sprite == BLADE.WeaponSprite, "au sol : lame éteinte, modèle éteint")
    local bat = SERVER:player("alice")
    local other = makeItem(SERVER, "Base.BaseballBat"); other._act = true
    addTo(crate, other); T:transferItem(bat, other, crate, bat._inv)
    check(other._act, "un autre objet n'est pas touché")
    -- reprise allumée d'une caisse et gardée dans l'inventaire : éteinte des deux côtés, puis prise en main plus tard
    for _, minutes in ipairs({ 1, 12 }) do
        multi({ "alice", "bob" })
        cb = clientOf("bob")
        sb = giveBlade("alice"); removeFrom(sb); addTo(SERVER:player("bob")._inv, sb)
        sb._act = true
        table.insert(cb.inbox, { kind = "addItem", owner = "bob", t = sb._fullType, id = sb._id, md = deepcopy(sb._md), act = true })
        flush(); advance(minutes); ticks(60)              -- un passage sur l'inventaire tous les 60 ticks
        check(not cb:findItem(sb._id)._act, "gardée " .. minutes .. " min dans l'inventaire : éteinte chez bob")
        check(not sb._act, "et sur le serveur")
        equip("bob", sb._id); ticks(20)
        check(not cb:findItem(sb._id)._act and not sb._act, "puis en main : éteinte partout")
    end
    check(cb.env.ISTransferAction.KV_blade == nil and cb.env.ISEquipWeaponAction.KV_blade == nil, "enveloppes sur le serveur seulement")
end)

scenario("lame allumée lâchée, rangée ou glissée à la ceinture (0.7.2) : le modèle s'éteint avec elle", function()
    local function put(proc, who, it)     -- « Lâcher », « Placer », ranger : l'action du jeu
        return setmetatable({ item = it, character = who, reason = "drop" }, { __index = proc.env.ISUnequipAction }):complete()
    end
    multi({ "alice", "bob" })
    local ca = clientOf("alice")
    local sb = giveBlade("alice")
    equip("alice", sb._id); ignite(ca, ca:player("alice"), ca:findItem(sb._id))
    advance(2)
    check(sb._act and sb._sprite ~= BLADE.WeaponSprite, "cas pas atteint : lame allumée et dessinée sur le serveur")
    check(put(SERVER, SERVER:player("alice"), sb) == true, "l'action du jeu rend vrai")
    check(not sb._act and sb._sprite == BLADE.WeaponSprite, "lâchée sur un serveur : modèle allumé au sol")
    -- éteinte par le message de son porteur (l'état seul), puis posée au sol sans passer par la minute de jeu
    sb = giveBlade("alice")
    equip("alice", sb._id); ignite(ca, ca:player("alice"), ca:findItem(sb._id)); advance(1)
    sb._act = false
    local floor = newContainer(SERVER, nil)
    SERVER.env.ISTransferAction:transferItem(SERVER:player("alice"), sb, sb._container, floor)
    check(sb._sprite == BLADE.WeaponSprite, "éteinte puis posée : modèle allumé au sol")
    -- à la ceinture : le jeu n'y passe par aucune de ces actions
    sb = giveBlade("alice")
    equip("alice", sb._id); ignite(ca, ca:player("alice"), ca:findItem(sb._id)); advance(1)
    unequip("alice"); sb._act = false
    advance(10)
    check(sb._sprite == BLADE.WeaponSprite, "à la ceinture : modèle allumé dix minutes plus tard")
    -- les mains se vident sur le serveur (mort, chute, glissée à la ceinture) : le jeu prévient, l'objet encore dans
    -- l'inventaire. Le message du porteur (éteinte) arrive avant ou après (essayé avec les classes du jeu : après)
    local sp = SERVER:player("alice")
    local function emptied()
        sp._prim = nil; SERVER:fire("OnEquipPrimary", sp, nil)
        sp._sec = nil; SERVER:fire("OnEquipSecondary", sp, nil)
    end
    for _, before in ipairs({ true, false }) do
        sb = giveBlade("alice")
        equip("alice", sb._id); ignite(ca, ca:player("alice"), ca:findItem(sb._id)); advance(1)
        check(sb._act and sb._sprite ~= BLADE.WeaponSprite, "cas pas atteint : lame allumée et dessinée sur le serveur")
        if before then sb._act = false end
        emptied()
        if before then
            check(sb._sprite == BLADE.WeaponSprite, "mains vidées, lame déjà éteinte : modèle allumé dans l'instant")
        else
            sb._act = false
            SERVER:fire("OnTick")
            check(sb._sprite == BLADE.WeaponSprite, "mains vidées, puis lame éteinte : modèle encore allumé au tick suivant")
        end
    end
    -- 0.7.5 : à peine allumée, elle frappe déjà avec sa lame (le serveur compte les dégâts avec sa copie)
    local BB = SERVER:B()
    sb = giveBlade("alice")
    equip("alice", sb._id); sb._act = true; MS = MS + 300; SERVER:fire("OnTick")
    check(sb:getDoorDamage() == BB.STATS.on.door, "allumée depuis un quart de seconde : dégâts de la poignée")
    sb._act = false; MS = MS + 300; SERVER:fire("OnTick")
    check(sb:getDoorDamage() == BB.STATS.off.door, "éteinte depuis un quart de seconde : dégâts de la lame")
    sb:getModData()[BB.KEY_CHARGE] = 0; sb:getModData()[BB.KEY_CLOCK] = WORLD.hours
    sb._act = true; MS = MS + 300; SERVER:fire("OnTick")
    check(sb:getDoorDamage() == BB.STATS.off.door, "allumée sans charge : dégâts de la lame")
    sb._act = false; unequip("alice")
    -- d'une main à deux mains (l'action du jeu vide les mains puis les remplit) : elle reste allumée
    sb = giveBlade("alice")
    equip("alice", sb._id); ignite(ca, ca:player("alice"), ca:findItem(sb._id)); advance(1)
    emptied()
    sp._prim, sp._sec = sb, sb
    SERVER:fire("OnEquipPrimary", sp, sb); SERVER:fire("OnEquipSecondary", sp, sb); SERVER:fire("OnTick")
    check(sb._act and sb._sprite ~= BLADE.WeaponSprite, "reprise en main dans le même tick : éteinte")
    -- jamais de message : éteinte au tick suivant
    emptied(); SERVER:fire("OnTick")
    check(not sb._act and sb._sprite == BLADE.WeaponSprite, "mains vidées sans message : restée allumée")
    SERVER:fire("OnEquipPrimary", setmetatable({}, { __index = function() error("un zombie n'a pas d'inventaire à fouiller") end }), nil)
    check(ca.env.KnoxVisitor.Blade.server == nil, "rien de tel chez un joueur")
    -- en jeu le 2026-12-28 : à la mort, le jeu du serveur la pose dans la même image, encore allumée ; chaque jeu l'éteint
    for _, name in ipairs({ "alice", "bob" }) do
        local c = clientOf(name)
        local fallen = makeItem(c, "KnoxVisitor.VisitorBlade")
        fallen._act, fallen._sprite = true, "KnoxVisitor.KV_BladeLit"
        c:fire("OnObjectAdded", WorldItem.make({ _item = fallen }))
        check(not fallen._act and fallen._sprite == BLADE.WeaponSprite, "tombée à la mort : encore allumée au sol chez " .. name)
        local lamp = makeItem(c, "Base.BaseballBat"); lamp._act = true
        c:fire("OnObjectAdded", WorldItem.make({ _item = lamp })); c:fire("OnObjectAdded", newZombie(1))
        check(lamp._act, "un autre objet au sol n'est pas touché")
    end
    -- solo
    local p, pl = solo()
    local it = makeItem(p, "KnoxVisitor.VisitorBlade")
    p:B().prepareNew(it, WORLD.hours); addTo(pl._inv, it)
    pl._prim = it
    ignite(p, pl, it)
    check(it._act and it._sprite ~= BLADE.WeaponSprite, "cas pas atteint : lame allumée en solo")
    put(p, pl, it)
    check(not it._act and it._sprite == BLADE.WeaponSprite, "lâchée en solo, tenue à une main : modèle allumé au sol")
    local bat = makeItem(p, "Base.BaseballBat")
    check(put(p, pl, bat) == true, "un autre objet n'est pas touché")
    ok("le modèle suit : lâchée, posée éteinte, à la ceinture, en solo")
end)

scenario("changer de prise (0.7.2) : l'action du jeu vide les mains puis les remplit, la lame reste allumée", function()
    for _, kind in ipairs({ "solo", "client" }) do
        local p, pl, it
        local function fresh()
            if kind == "solo" then
                p, pl = solo()
                it = makeItem(p, "KnoxVisitor.VisitorBlade"); p:B().prepareNew(it, WORLD.hours); addTo(pl._inv, it)
                pl._prim = it
            else
                multi({ "alice" }); p = clientOf("alice"); pl = p:player("alice")
                local sb = giveBlade("alice"); equip("alice", sb._id); it = p:findItem(sb._id)
            end
            ignite(p, pl, it); ticks(20)
            check(it._act, "cas pas atteint : lame allumée")
        end
        local function hands(prim, sec)          -- comme ISEquipWeaponAction.complete, ou le paquet du serveur
            pl._prim = nil; p:fire("OnEquipPrimary", pl, nil)
            pl._sec = nil; p:fire("OnEquipSecondary", pl, nil)
            local between = it._act
            if prim then pl._prim = prim; p:fire("OnEquipPrimary", pl, prim) end
            if sec then pl._sec = sec; p:fire("OnEquipSecondary", pl, sec) end
            ticks(20)
            return between
        end
        local function action(item) return setmetatable({ item = item, character = pl }, { __index = p.env.ISEquipWeaponAction }) end
        for _, first in ipairs({ "mains", "perform" }) do
            fresh()
            local a = action(it)
            p.env.ISTimedActionQueue.queues[pl] = { queue = { a } }
            if first == "perform" then             -- l'action est finie et sortie de la file avant que les mains changent
                check(a:perform() == "faite", "l'action du jeu rend sa valeur")
                p.env.ISTimedActionQueue.queues[pl] = { queue = {} }
            end
            check(hands(it, it) and it._act, kind .. ", " .. first .. " d'abord : éteinte en passant à deux mains")
            p.env.ISTimedActionQueue.queues[pl] = { queue = { action(it) } }
            check(hands(nil, it) and it._act, kind .. ", " .. first .. " d'abord : éteinte en changeant de main")
            check(it._sprite ~= BLADE.WeaponSprite, kind .. " : allumée, mais dessinée éteinte")
        end
        -- l'action est arrêtée au milieu, la lame n'est plus en main : éteinte au passage suivant
        fresh(); p.env.ISTimedActionQueue.queues[pl] = { queue = { action(it) } }
        hands(nil, nil)
        check(not it._act, kind .. " : mains restées vides, lame encore allumée")
        -- remplacée par une autre arme, ou tombée : éteinte tout de suite
        fresh(); p.env.ISTimedActionQueue.queues[pl] = { queue = { action(makeItem(p, "Base.Katana")) } }
        check(not hands(nil, nil), kind .. " : remplacée par une autre arme, éteinte trop tard")
        fresh(); p.env.ISTimedActionQueue.queues[pl] = { queue = { action(it) } }; action(it):perform()
        p.env.ISTimedActionQueue.queues[pl] = nil; ticks(120)
        check(not hands(nil, nil), kind .. " : tombée deux secondes après avoir été équipée, éteinte trop tard")
    end
    ok("à deux mains, dans l'autre main ; remplacée ou tombée, elle s'éteint tout de suite")
end)

scenario("multijoueur (0.7.2) : presque vide, rallumée juste avant la minute de jeu ; éteinte par le serveur pour tous", function()
    for _, images in ipairs({ 2, 5, 15 }) do
        multi({ "alice", "bob" })
        local ca, cb = clientOf("alice"), clientOf("bob")
        local sb = giveBlade("alice"); local ab = ca:findItem(sb._id)
        equip("alice", sb._id)
        advance(5)
        for _, x in ipairs({ sb, ab }) do x._md.KV_bladeCharge, x._md.KV_bladeT = 1 / 60 - 0.005, WORLD.hours end
        ticks(21)
        WORLD.hours = WORLD.hours + 0.95 / 60
        ca.env.ISInventoryPaneContextMenu.onActivateItem(ab, 0)
        flush()
        local seen = cb:player("alice")._prim
        check(ab._act and sb._act and seen._act, images .. " images : allumée, vue par bob")
        ticks(images)
        WORLD.hours = WORLD.hours + 0.05 / 60
        for _, p in ipairs(ALL) do p:fire("EveryOneMinute") end
        flush(); ticks(200)
        check(not sb._act and not ab._act, images .. " images : vide, éteinte par le serveur et chez alice")
        check(not seen._act, images .. " images : bob la voit encore allumée")
    end
    ok("presque vide, rallumée juste avant la minute : éteinte par le serveur, chez le porteur et chez bob")
end)

scenario("caisse K-7 : prepareNew sur le serveur, la lame part pleine et éteinte", function()
    multi({ "alice" })
    local B = SERVER:B()
    local item = SERVER.env.instanceItem("KnoxVisitor.VisitorBlade")
    item:setActivated(true)
    check(B.prepareNew(item, 123.5) == true, "prepareNew rend vrai")
    check(item._md.KV_bladeCharge == 1 and item._md.KV_bladeT == 123.5 and not item._act, "pleine, horloge donnée, éteinte")
    check(item._sprite == "KnoxVisitor.KV_Blade", "modèle éteint")
    local sb = giveBlade("alice")
    local ab = clientOf("alice"):findItem(sb._id)
    check(ab and ab._md.KV_bladeCharge == 1, "le joueur reçoit la modData avec l'objet")
    ok("KnoxVisitor.Blade.prepareNew(item, nowHours) : pleine, éteinte, horloge ; modData transmise avec l'objet")
end)

---------------------------------------------------------------------------------------------------
-- Lancement
local function runAll(quiet)
    local failures = {}
    for _, sc in ipairs(SCENARIOS) do
        CURRENT = sc.name
        if not quiet then print("== " .. sc.name) end
        local okRun, err = pcall(sc.f)
        if not okRun then
            local msg = type(err) == "table" and err.msg or (CURRENT .. " : " .. tostring(err))
            table.insert(failures, msg)
            if not quiet then
                print("ÉCHEC : " .. msg)
                for _, pr in ipairs(ALL) do
                    for i = math.max(1, #pr.logs - 4), #pr.logs do print("    [" .. pr.name .. "] " .. pr.logs[i]) end
                end
            end
        end
    end
    return failures
end

local savedPrint = print
if not RUN_MUTATIONS then
    local failures = runAll(false)
    if #failures > 0 then
        print("test_blade : " .. #failures .. " échec(s)")
        os.exit(1)
    end
    print("test_blade : " .. n .. " cas OK")
    os.exit(0)
end

-- Mutations : chaque version cassée du mod doit faire échouer le banc.
local S, C, V = "shared/KnoxVisitor/KV_Blade.lua", "client/KnoxVisitor/KV_BladeClient.lua", "server/KnoxVisitor/KV_BladeServer.lua"
local MUTATIONS = {
    { "0.7.2 : revenu lame allumée, valeurs de lame éteinte", S, " and item:getDoorDamage() == s.door then return false end", " then return false end" },
    { "server/ ne s'arrête plus chez les joueurs", V, "if isClient() then return end", "" },
    { "le joueur écrit la charge de sa copie", C, "    local litNow = {}\n", "    local litNow = {}\n    for _, x in ipairs(B.handBlades(player)) do if x:isActivated() then B.drainMinute(x, now()) end end\n" },
    { "recharge même allumée", S, "    if item:isActivated() then\n        -- allumée", "    if false then\n        -- allumée" },
    { "durée allumée fixe (option ignorée)", S, "local after = before - (minutes or 1) / B.litMinutes()", "local after = before - (minutes or 1) / 60" },
    { "0.6.3 : une minute par appel, même quand le serveur en saute", S, "local after = before - (minutes or 1) / B.litMinutes()", "local after = before - 1 / B.litMinutes()" },
    { "0.6.3 : appel sauté pris pour un allumage (recharge rendue)", S, "local before = minutes and B.getCharge(item) or creditBeforeIgnition", "local before = creditBeforeIgnition" },
    { "0.6.3 : pas de plafond après un long trou", V, "    if m > BS.MAX_MINUTES_PER_CALL then return BS.MAX_MINUTES_PER_CALL end\n", "" },
    { "0.6.3 : lame éteinte jamais oubliée (temps éteint compté allumé)", V, "        if not seen[id] then litAt[id] = nil end", "        if false then litAt[id] = nil end" },
    { "recharge fixe (option ignorée)", S, "local gain = (nowHours - last) * 60 / B.rechargeMinutes()", "local gain = (nowHours - last) * 60 / 120" },
    { "recharge au-delà de 100 %", S, "    c = c + gain\n    if c >= B.FULL then c = 1 end", "    c = c + gain" },
    { "charge non envoyée au porteur", V, "    sendServerCommand(player, \"KnoxVisitor\", B.CMD_CHARGE, {", "    if false then sendServerCommand(player, \"KnoxVisitor\", B.CMD_CHARGE, {" },
    { "charge envoyée à tous les joueurs proches (comme avant la 0.5.2)", V, "    local md = blade:getModData()\n    sendServerCommand", "    syncItemModData(player, blade)\n    local md = blade:getModData()\n    sendServerCommand" },
    { "le porteur n'écrit pas la charge reçue", C, "    md[B.KEY_CHARGE] = tonumber(args.c)", "" },
    { "charge reçue cherchée hors des sacs", C, "player:getInventory():getItemById(id)", "player:getPrimaryHandItem()" },
    { "0.7.5 : serveur, coups de poignée éteinte jusqu'à la minute", V, "    Events.OnTick.Add(BS.settleHands)\n", "" },
    { "0.7.5 : allumée sans charge, dégâts de lame", V, "if not blade:isActivated() or B.chargeAt(blade, now) > 0 then B.applyState", "if true then B.applyState" },
    { "lame vide qui reste allumée (serveur)", V, 'B.setLit(player, blade, false, not isServer(), "empty")', "" },
    { "lame vide qui reste allumée (joueur)", C, 'B.setLit(player, blade, false, true, "empty")', "" },
    { "un coup tue lame éteinte", S, "if not B.isBlade(weapon) or not weapon:isActivated() then return end", "if not B.isBlade(weapon) then return end" },
    { "un coup tue avec une lame vide", S, "if B.chargeAt(weapon, getGameTime():getWorldAgeHours()) <= 0 then return end", "" },
    { "armure à 100 : la Lame ne tue jamais (0.7.3)", S, "    if KV.armorStops(attacker, damage) then d.armored = { attacker = attacker, weapon = weapon } end\n", "" },
    { "option du coup mortel ignorée", S, 'return B.sandbox("BladeOneHitKill", true) == true', "return true" },
    { "s'use", V, "if B.repair(blade) and isServer() then", "if false then" },
    { "état remis sans être envoyé", V, "if B.repair(blade) and isServer() then syncItemFields(player, blade) end", "B.repair(blade)" },
    { "pas de recharge dans les sacs", V, "        if B.recharge(blade, now) then sendCharge(player, blade) end\n", "" },
    { "pas de recharge en main", V, "elseif B.recharge(blade, now) then", "elseif false then" },
    { "allumée hors des mains sur le serveur", V, 'B.setLit(player, blade, false, not isServer(), "not in hands")', "" },
    { "allumer à vide permis", C, "if not BC.canIgnite(blade) then", "if false then" },
    { "seuil d'allumage à zéro", C, "return B.chargeAt(blade, now()) * B.litMinutes() >= 1 - 0.000001", "return B.chargeAt(blade, now()) > 0" },
    { "0.7.2 : lame reprise allumée dans une caisse", V, "not player:isHandItem(item) and BS.putAway(item)", "false" },
    { "0.7.2 : éteinte en passant d'une main à l'autre", V, "not player:isHandItem(item) and BS.putAway(item)", "BS.putAway(item)" },
    { "0.7.2 : porteur pas prévenu de l'extinction", V, "        if out then syncItemActivated(player, item) end\n", "" },
    { "0.7.2 : porteur prévenu avant d'avoir la lame en main", V, "        local done = original(self)\n        if out then syncItemActivated(player, item) end\n", "        if out then syncItemActivated(player, item) end\n        local done = original(self)\n" },
    { "0.7.2 : lame gardée allumée dans l'inventaire", C, "    checkBag(player, num)\n", "" },
    { "0.7.2 : mise en main du jeu oubliée", V, "        local done = original(self)\n        if out", "        local done = true\n        if out" },
    { "0.7.2 : lame allumée posée au sol", V, "        BS.putAway(item)\n", "" },
    { "0.7.2 : lâchée, modèle allumé au sol", V, "        if B.isBlade(self.item) then B.applyState(self.item, nil) end\n", "" },
    { "0.7.2 : éteinte puis posée, modèle allumé", V, "        B.applyState(item, nil)      -- déjà éteinte par le jeu, qui ne touche pas au modèle\n", "" },
    { "0.7.2 : à la ceinture, modèle allumé", V, "        if not player:isHandItem(blade) then B.applyState(blade, nil) end", "" },
    { "0.7.2 : tombée des mains, modèle allumé", V, "                B.applyState(blade, nil)\n            end\n", "            end\n" },
    { "0.7.2 : tombée des mains avant le message, modèle allumé", V, "        if not l.player:isHandItem(l.blade) then BS.putAway(l.blade) end", "" },
    { "0.7.2 : éteinte en passant d'une main à deux", V, "if not l.player:isHandItem(l.blade) then BS.putAway(l.blade) end", "BS.putAway(l.blade)" },
    { "0.7.2 : tombée des mains, seconde main oubliée", V, "    Events.OnEquipSecondary.Add(BS.outOfHands)\n", "" },
    { "0.7.2 : tombée des mains, revue jamais faite", V, "    Events.OnTick.Add(BS.settleLoose)\n", "" },
    { "0.7.2 : mains d'un zombie fouillées", V, '    if not instanceof(player, "IsoPlayer") then return end\n', "" },
    { "0.7.2 : action du jeu oubliée en lâchant", V, "        local done = original(self)\n        if B.isBlade(self.item)", "        local done = true\n        if B.isBlade(self.item)" },
    { "0.7.2 : éteinte sans changer de modèle", V, "    item:setActivated(false)\n    B.applyState(item, nil)\n", "    item:setActivated(false)\n" },
    { "0.7.2 : changer de prise l'éteint", C, "if not character:isHandItem(blade) and BC.changingGrip(character, blade) then return end", "" },
    { "0.7.2 : changer de prise, action déjà finie", C, "        if B.isBlade(self.item) then gripped = { id = self.item:getID(), ms = getTimestampMs() } end\n", "" },
    { "0.7.2 : changer de prise, action en cours", C, 'if action and action.Type == "ISEquipWeaponAction" and action.item and action.item:getID() == id then return true end', "" },
    { "0.7.2 : une autre arme prise pour un changement de prise", C, " and action.item:getID() == id then return true end", " then return true end" },
    { "0.7.2 : changement de prise jamais fini", C, " and getTimestampMs() - gripped.ms < 1000", "" },
    { "0.7.2 : action du jeu oubliée en équipant", C, "        return perform(self, ...)\n", "" },
    { "lame rangée allumée", C, 'B.setLit(player, blade, false, true, "left hands")', "" },
    { "infobulle : objet pas remis", C, "        self.item = item\n        if not ok", "        if not ok" },
    { "0.7.2 : lame rangée allumée, dite allumée par l'infobulle", C, "    if BC.isLitInHands(blade) then\n", "    if blade:isActivated() then\n" },
    { "infobulle : lignes absentes", C, "        BC.addTooltipRows(tooltip, item)\n", "" },
    { "infobulle : pas de projection", S, "    c = c + (upTo - t) * 60 / B.rechargeMinutes()\n", "" },
    { "infobulle : table de méthodes remplacée par une fonction", C, "    return setmetatable(relay, { __index = methods })\n", "    return setmetatable(relay, { __index = function(_, k) return methods[k] end })\n" },
    { "0.7.2 : santé descendue par une autre arme, tueur oublié", S, "    if d == nil then\n", "    if d == nil then\n        if health <= B.KILL_HEALTH then return end\n" },
    { "0.7.2 : santé descendue par une autre arme, rendue", S, "health > B.KILL_HEALTH and health or nil", "health" },
    { "infobulle : erreur avalée", C, "if not ok then error(err) end", "" },
    { "lame neuve pas pleine", S, "    md[B.KEY_CHARGE] = 1\n    md[B.KEY_CLOCK] = tonumber(nowHours)", "    md[B.KEY_CHARGE] = 0.5\n    md[B.KEY_CLOCK] = tonumber(nowHours)" },
    { "lame neuve sans horloge", S, "    md[B.KEY_CLOCK] = tonumber(nowHours) or getGameTime():getWorldAgeHours()\n", "" },
    { "lame neuve laissée allumée", S, "    if item:isActivated() then item:setActivated(false) end\n", "" },
    { "recharge d'avant l'allumage perdue", S, "    c = c + (nowHours - MINUTE - last) * 60 / B.rechargeMinutes()\n", "" },
    { "horloge d'une lame allumée remise au passage des 10 minutes", S,
        "    if item:isActivated() then\n        -- allumée : pas de recharge, et l'horloge ne bouge pas", "    if item:isActivated() then\n        md[B.KEY_CLOCK] = nowHours -- allumée : pas de recharge, et l'horloge ne bouge pas" },
    { "allumage pas envoyé au serveur", S, "        syncItemActivated(character, item)\n", "" },
    { "0.7.2 : lame allumée pas notée tout de suite", C, "    BC.checkPlayer(player)\n    halo(player", "    halo(player" },
    { "extinction du serveur pas relayée aux autres", C, "            if isClient() then syncItemActivated(player, blade) end\n", "" },
    { "les autres joueurs ne voient pas la lame allumée", C,
        "for _, blade in ipairs(B.handBlades(p)) do B.applyState(blade, p) end", "" },
    { "0.7.2 : lame glissée allumée à la ceinture, encore vue par les autres", C, "            BC.settleAttached(p)\n", "" },
    { "0.7.2 : tombée des mains à la mort, encore allumée au sol", C, "Events.OnObjectAdded.Add(BC.settleGround)\n", "" },
    { "bourdonnement arrêté seulement par son nom", C, "        if id then emitter:stopSound(id) end\n", "" },
    { "volume du bourdonnement ignoré", C, "                emitter:setVolume(id, factor)\n", "" },
    { "bourdonnement relancé en boucle", C, 'elseif h.note ~= "failed" and not emitter:isPlaying(BC.HUM) then', 'elseif h.note ~= "failed" then' },
    { "invisible : pas d'émetteur du monde", C, "            ghostHum(player, h, factor)\n", "" },
    { "modèle allumé jamais posé", S, "    item:setWeaponSprite(sprite)\n", "" },
    { "modèle en main refait sur le serveur", S, "    if character and not isServer() then", "    if character then" },
    { "chaîne non ASCII", C, 'B.log("ignite refused: empty")', 'B.log("allumage refus\195\169")' },
    { "bruit par la fonction du jeu, muette pour une arme", S, "if playSound and not isServer() then B.playLit(character, item, lit) end",
        "if playSound and not isServer() then item:playActivateDeactivateSound() end" },
    { "éteinte par le jeu ou par le serveur : en silence", C,
        "if B.heard[blade:getID()] ~= false then B.playLit(player, blade, false) end", "" },
    { "bruit d'extinction en double", C, "if B.heard[blade:getID()] ~= false then B.playLit", "if true then B.playLit" },
    { "next() de Lua standard", S, "    if doomedCount == 0 then return end", "    if next(doomed) == nil then return end" },
}

print("== mutations : chaque version cassée doit faire échouer le banc")
local alive = 0
for i, m in ipairs(MUTATIONS) do
    local src = SOURCES[m[2]]
    local a, b
    if src then a, b = src:find(m[3], 1, true) end
    if not a then
        print("  MUTATION " .. i .. " introuvable dans " .. m[2] .. " : " .. m[1])
        alive = alive + 1
    elseif src:find(m[3], b + 1, true) then
        print("  MUTATION " .. i .. " ambiguë (texte présent deux fois) : " .. m[1])
        alive = alive + 1
    else
        PATCHED = { [m[2]] = src:sub(1, a - 1) .. m[4] .. src:sub(b + 1) }
        n = 0
        print = function() end
        local failures = runAll(true)
        print = savedPrint
        if #failures == 0 then
            alive = alive + 1
            print("  SURVIT " .. i .. " : " .. m[1])
        else
            print("  tuée " .. i .. " : " .. m[1] .. "  ->  " .. failures[1]:sub(1, 120))
        end
    end
end
PATCHED = nil
if alive > 0 then
    print("mutations : " .. alive .. " survivante(s) sur " .. #MUTATIONS)
    os.exit(1)
end
print("mutations : " .. #MUTATIONS .. " tuées sur " .. #MUTATIONS)
