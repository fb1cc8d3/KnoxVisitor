-- Banc hors jeu du Coeur du Visiteur (Knox Visitor 0.1, lot « coeur ») : tuile créée en Lua, objet, modèle, sons,
-- générateur du jeu (poser, ramasser), boucle « garde-plein » du serveur, chien de garde, fumées, feu, masse,
-- fenêtre d'infos, option de carburant, commande de debug, solo et multijoueur.
--
-- Le jeu est remplacé par un jeu simulé strict qui suit ce qui a été lu dans le code du jeu 42.22.2 (docs/coeur.md) :
--   - chaque processus (solo, serveur, joueur) a son environnement Lua, comme Kahlua : ni next, ni goto, ni
--     math.random ; ordre de chargement : solo et joueur = shared/, client/, server/ ; serveur = shared/, server/ ;
--   - classes strictes : une méthode que le jeu n'a pas (ou que ce banc n'a pas vérifiée) plante avec son nom ;
--   - IsoWorld.init : OnInitWorld, puis valeurs des propriétés des tuiles du jeu, table des propriétés
--     (TilePropertyAliasMap : nom inconnu = rien, valeur inconnue = la première valeur connue), puis
--     OnLoadedTileDefinitions(gestionnaire), puis liaison tuile -> modèle par le nom (common/media/spriteModels.txt) ;
--   - IsoSpriteManager.AddSprite(nom, id) (reprend le numéro d'une tuile du même nom), getSprite(nom) (crée une
--     tuile sans numéro, 20000000), IsoSprite.setSpriteID (seulement si l'ancien numéro est enregistré) ;
--   - IsoGridSquare.AddWorldInventoryItem : type contenant « .Generator », ou tag base:generator + WorldObjectSprite
--     -> IsoGenerator (setInfoFromItem : état, modData.fuel nombre) ; serveur : envoyé aux joueurs, qui retrouvent la
--     tuile par son NUMÉRO ;
--   - IsoGenerator : getGeneratorItemType par le nom de la tuile (table faite des scripts tagués), getSoundPrefix
--     (propriété GeneratorSound), setFuel/setCondition/setActivated/setConnected envoient un paquet (serveur),
--     setTotalPowerUsing non ; calcul par heure (serveur, solo) : toxique, essence, usure, arrêt à 0 ;
--   - le retrait d'un objet lance OnObjectAboutToBeRemoved (solo et serveur) ;
--   - actions vanilla ISTakeGenerator.complete, ISActivateGenerator.complete, ISGeneratorInfoWindow,
--     onAddFuelGenerator : copies de leur logique ;
--   - fumées (0.5.12, mesuré en jeu 42.23.0) : dans une image, le générateur pose le drapeau, puis la mise à jour du
--     personnage lance OnPlayerUpdate PUIS le blesse s'il est encore posé, puis OnTick : hurtFrame() le rejoue ; un
--     joueur reçoit le drapeau du serveur (setToxic chez lui, sans paquet en retour).
--
-- Usage (depuis la racine du dépôt) :
--   lua dev/test_core.lua [dossier media]               tous les cas
--   lua dev/test_core.lua [dossier media] --mutations   chaque version cassée doit faire échouer le banc

local MEDIA = "mod/Contents/mods/KnoxVisitor/42/media"
local RUN_MUTATIONS = false
for _, a in ipairs(arg) do
    if a == "--mutations" then RUN_MUTATIONS = true
    elseif a:sub(1, 2) ~= "--" then MEDIA = a end
end
MEDIA = MEDIA:gsub("/$", "")
local COMMON = MEDIA:gsub("/42/media$", "/common/media")

---------------------------------------------------------------------------------------------------
-- Outils
local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("a"); f:close()
    return s
end

local function deepcopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[deepcopy(k)] = deepcopy(x) end
    return t
end

local function netcopy(v)
    if type(v) ~= "table" then
        if type(v) == "function" or type(v) == "userdata" then return nil end
        return v
    end
    if getmetatable(v) ~= nil then return nil end
    local t, n = {}, 0
    for k, x in pairs(v) do
        local c = netcopy(x)
        if c ~= nil then t[k] = c; n = n + 1 end
    end
    if n == 0 then return nil end
    return t
end

local CURRENT = "?"
local function check(cond, msg)
    if not cond then error({ bench = true, msg = CURRENT .. " : " .. msg }, 2) end
end

local FILECACHE, PATCHED = {}, nil
local function modFile(rel)
    if PATCHED and PATCHED[rel] then return PATCHED[rel] end
    if FILECACHE[rel] == nil then
        local path = rel:sub(1, 7) == "common:" and (COMMON .. "/" .. rel:sub(8)) or (MEDIA .. "/" .. rel)
        FILECACHE[rel] = readFile(path) or false
    end
    return FILECACHE[rel] or nil
end

local SHARED = "lua/shared/KnoxVisitor/KV_VisitorCore.lua"
local SERVER = "lua/server/KnoxVisitor/KV_VisitorCoreServer.lua"
local CLIENT = "lua/client/KnoxVisitor/KV_VisitorCoreClient.lua"
local SCRIPT = "scripts/KnoxVisitor/KV_VisitorCore.txt"
local SOUNDS = "scripts/KnoxVisitor/KV_VisitorCoreSounds.txt"
local SPRITEMODELS = "common:spriteModels.txt"
local MODEL_X = "models_X/KnoxVisitor/KV_Core.x"
local SANDBOX = "sandbox-options.txt"
local DEBUGMENU = "lua/client/KnoxVisitor/KV_DebugMenu.lua"   -- menu de debug commun du mod (intégration 0.1.0)
local FILES = {
    { dir = "shared", rel = SHARED, name = "KnoxVisitor/KV_VisitorCore" },
    { dir = "client", rel = DEBUGMENU, name = "KnoxVisitor/KV_DebugMenu" },
    { dir = "client", rel = CLIENT, name = "KnoxVisitor/KV_VisitorCoreClient" },
    { dir = "server", rel = SERVER, name = "KnoxVisitor/KV_VisitorCoreServer" },
}

-- Numéro de tuile calculé ici comme IsoWorld.getSpriteID (fichier >= 2) : 1048576 + (f - 2) * 262144 + (t - 1) * 512 + i.
local function spriteID(file, set, index) return 1048576 + (file - 2) * 262144 + (set - 1) * 512 + index end
local EXPECT_ID = spriteID(7919, 512, 0)
local CORE_SPRITE = "knoxvisitor_core_01_0"

---------------------------------------------------------------------------------------------------
-- Scripts du mod : objets, modèles, sons.
local function stripComments(s) return (s:gsub("/%*.-%*/", "")) end

local function parseBlocks(src)
    local out = {}
    src = stripComments(src)
    for modname, body in src:gmatch("module%s+([%w_]+)%s*(%b{})") do
        body = body:sub(2, -2):gsub("imports%s*%b{}", "")
        for kind, name, b in body:gmatch("([%a]+)%s+([%w_]+)%s*(%b{})") do
            local kv, clip = {}, nil
            local inner = b:sub(2, -2)
            local cb = inner:match("clip%s*(%b{})")
            if cb then
                clip = {}
                for k, v in cb:sub(2, -2):gmatch("([%w_]+)%s*=%s*([^,\n]-)%s*,") do clip[k] = v end
                inner = inner:gsub("clip%s*%b{}", "")
            end
            for line in inner:gmatch("[^\n]+") do
                if line:find("%S") then
                    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*,%s*$")
                    check(k ~= nil, "ligne de script illisible dans " .. name .. " : " .. line)
                    kv[k] = v
                end
            end
            table.insert(out, { module = modname, kind = kind, name = name, kv = kv, clip = clip })
        end
    end
    return out
end

local function scripts()
    local items, models, sounds = {}, {}, {}
    for _, rel in ipairs({ SCRIPT, SOUNDS }) do
        local src = modFile(rel)
        check(src ~= nil, "script absent : " .. rel)
        for _, b in ipairs(parseBlocks(src)) do
            local full = b.module .. "." .. b.name
            if b.kind == "item" then items[full] = b.kv
            elseif b.kind == "model" then models[full] = b.kv
            elseif b.kind == "sound" then sounds[b.name] = b
            else check(false, rel .. " : bloc inconnu " .. b.kind) end
        end
    end
    -- un générateur vanilla, pour la table tuile -> objet (media/scripts/generated/items/normal.txt)
    items["Base.Generator"] = { Tags = "base:heavyitem;base:generator;base:hasmetal;base:ignorezombiedensity;base:showcondition",
        WorldObjectSprite = "appliances_misc_01_0", ConditionLowerChanceOneIn = "30", ConditionMax = "100",
        SoundRadius = "20", SoundVolume = "1" }
    return items, models, sounds
end

local function hasTag(kv, tag)
    for t in (kv.Tags or ""):gmatch("[^;]+") do if t == tag then return true end end
    return false
end

-- common/media/spriteModels.txt : { ["tileset_index"] = { modelScript, translate, rotate, scale } }
local function spriteModels()
    local src = modFile(SPRITEMODELS)
    if not src then return {} end
    local out = {}
    local body = src:match("^%s*spriteModel%s*(%b{})%s*$")
    check(body ~= nil, "spriteModels.txt : un bloc « spriteModel { ... } » attendu")
    check(body:find("VERSION%s*=%s*1%s*,") ~= nil, "spriteModels.txt : VERSION = 1 attendu")
    for ts in body:gmatch("tileset%s*(%b{})") do
        local name = ts:match("name%s*=%s*([%w_]+)%s*,")
        check(name ~= nil, "spriteModels.txt : tileset sans nom")
        for tile in ts:gmatch("tile%s*(%b{})") do
            local x, y = tile:match("xy%s*=%s*(%d+) (%d+)%s*,")
            check(x ~= nil, "spriteModels.txt : xy = <x> <y> attendu (un espace)")
            local t = {}
            for k, v in tile:gmatch("([%w_]+)%s*=%s*([^,\n]-)%s*,") do t[k] = v end
            out[string.format("%s_%d", name, tonumber(x) + tonumber(y) * 8)] = t
        end
    end
    return out
end

local function jsonKeys(rel)
    local src = modFile(rel)
    local t = {}
    if not src then return t end
    for k, v in src:gmatch('"([^"]+)"%s*:%s*"(.-)"%s*[,}\n]') do t[k] = v end
    return t
end

---------------------------------------------------------------------------------------------------
-- Classes strictes du jeu simulé.
local function Class(name, parent)
    local c = { name = name, methods = {}, parent = parent }
    c.mt = { __index = function(o, k)
        if type(k) == "string" and k:sub(1, 1) == "_" then return nil end
        local cls = c
        while cls do
            local m = cls.methods[k]
            if m ~= nil then return m end
            cls = cls.parent
        end
        error("API absente du jeu simulé : " .. name .. ":" .. tostring(k), 2)
    end }
    function c.make(f) f = f or {}; f.__class = c; return setmetatable(f, c.mt) end
    return c
end

local ArrayList = Class("ArrayList")
function ArrayList.methods:size() return #self.t end
function ArrayList.methods:get(i)
    if type(i) ~= "number" or i < 0 or i >= #self.t then error("ArrayList.get hors limites : " .. tostring(i), 2) end
    return self.t[i + 1]
end
function ArrayList.methods:contains(v) for _, x in ipairs(self.t) do if x == v then return true end end return false end
function ArrayList.methods:add(v) table.insert(self.t, v) end
local function list(t) return ArrayList.make({ t = t or {} }) end

local HashMap = Class("HashMap")
function HashMap.methods:get(k) return self.m[k] end
function HashMap.methods:put(k, v) self.m[k] = v end
function HashMap.methods:containsKey(k) return self.m[k] ~= nil end

-- Propriétés des tuiles : table des noms et valeurs (TilePropertyAliasMap).
local PropertyContainer = Class("PropertyContainer")
function PropertyContainer.methods:set(name, value, checkFlag)
    if type(name) == "table" and name.flag then           -- set(IsoFlagType.x) : drapeau de la case
        self._flags[name.flag] = true
        return
    end
    check(type(name) == "string", "PropertyContainer.set(nom, ...) attendu")
    if value == nil then value = "" end
    local alias = self._proc.alias
    check(alias ~= nil, "propriété posée avant la table des propriétés (TilePropertyAliasMap)")
    local values = alias[name]
    if values == nil then return end                       -- nom inconnu : rien
    local v = value
    if #values == 0 then v = ""
    else
        local found = false
        for _, x in ipairs(values) do if x == value then found = true end end
        if not found then v = values[1] end               -- valeur inconnue : la première (getOrDefault 0)
    end
    self._p[name] = v
end
function PropertyContainer.methods:get(name) return self._p[name] end
function PropertyContainer.methods:has(flag)
    if type(flag) == "table" and flag.flag then return self._flags[flag.flag] == true end
    return self._p[flag] ~= nil
end
function PropertyContainer.methods:unset(flag)
    check(type(flag) == "table" and flag.flag ~= nil, "PropertyContainer.unset(IsoFlagType.x) attendu")
    self._flags[flag.flag] = nil
end
function PropertyContainer.methods:CreateKeySet() self._keyset = true end

local Sprite = Class("IsoSprite")
local function newSprite(proc, id)
    return Sprite.make({ _proc = proc, _id = id or 20000000, _props = PropertyContainer.make({ _proc = proc, _p = {}, _flags = {} }) })
end
function Sprite.methods:getName() return self._name end
function Sprite.methods:setName(n) self._name = n end
function Sprite.methods:getID() return self._id end
function Sprite.methods:getProperties() return self._props end
function Sprite.methods:LoadSingleTexture(path)
    check(type(path) == "string", "LoadSingleTexture(chemin) attendu")
    if self._proc.kind == "server" then self._texture = nil; return nil end -- serveur sans écran : null
    -- Texture.getSharedTexture : un chemin avec extension est lu dans les fichiers du mod
    check(path:find("%.png$") ~= nil, "texture sans extension : le jeu ne la trouve pas (" .. path .. ")")
    local rel = path:gsub("^media/", "")
    check(readFile(MEDIA .. "/" .. rel) ~= nil, "texture absente : " .. path)
    self._texture = path
    return path
end

local SpriteManager = Class("IsoSpriteManager")
local function newManager(proc) return SpriteManager.make({ _proc = proc, named = {}, int = {} }) end
function SpriteManager.methods:AddSprite(name, id)
    check(type(name) == "string", "AddSprite(nom, numéro) attendu")
    local spr = newSprite(self._proc, 20000000)
    if id == nil then self.named[name] = spr; return spr end
    if self.named[name] then id = self.named[name]._id end   -- jar : reprend le numéro de la tuile du même nom
    self.named[name] = spr
    spr._id = id
    self.int[id] = spr
    return spr
end
function SpriteManager.methods:getSprite(name)
    if type(name) == "number" then return self.int[name] end
    if self.named[name] then return self.named[name] end
    return self:AddSprite(name)
end

local FlagExterior = { flag = "exterior" }

local Building = Class("IsoBuilding")
function Building.methods:isToxic() return self._toxic == true end
function Building.methods:setToxic(b)
    self._toxicCalls = (self._toxicCalls or 0) + 1        -- un paquet à chaque appel (GameServer.sendToxicBuilding)
    self._toxic = b
end

local Square = Class("IsoGridSquare")
local IsoObject = Class("IsoObject")
local Fire = Class("IsoFire", IsoObject)
local Generator = Class("IsoGenerator", IsoObject)

local function key(x, y, z) return x .. "," .. y .. "," .. z end

function Square.methods:getX() return self._x end
function Square.methods:getY() return self._y end
function Square.methods:getZ() return self._z end
function Square.methods:getBuilding() return self._building end
function Square.methods:getProperties() return self._props end
function Square.methods:getObjects() return list(self._objects) end

function IsoObject.methods:getSquare() return self._sq end
function IsoObject.methods:getModData() return self._md end
function IsoObject.methods:getSprite() return self._sprite end
function IsoObject.methods:getObjectIndex()
    if not self._sq then return -1 end
    for i, o in ipairs(self._sq._objects) do if o == self then return i - 1 end end
    return -1
end

local NET = { toServer = {} }
local CLOCK = { ms = 100000 }  -- getTimestampMs du banc, avancé à la main
local CLIENTS = {}

-- Retrait d'un objet du monde (RemoveTileObject en solo, removeItemFromMap sur un serveur) : événement, puis retrait.
local function removeObject(proc, obj)
    local sq = obj._sq
    check(proc.kind ~= "client", "un joueur enlève un objet du monde : il ne serait enlevé que chez lui")
    proc:fire("OnObjectAboutToBeRemoved", obj)
    for i, o in ipairs(sq._objects) do
        if o == obj then table.remove(sq._objects, i); break end
    end
    proc.process[obj] = nil
    obj._sq = nil
    if proc.kind == "server" then
        for _, cl in ipairs(CLIENTS) do table.insert(cl.inbox, { kind = "remove", x = sq._x, y = sq._y, z = sq._z, id = obj._uid }) end
    end
end

local function sync(gen)
    local proc = gen._proc
    if proc.kind == "server" or proc.kind == "client" then
        proc.syncs = (proc.syncs or 0) + 1
        if proc.kind == "server" then
            for _, cl in ipairs(CLIENTS) do
                table.insert(cl.inbox, { kind = "sync", id = gen._uid, fuel = gen._fuel, cond = gen._cond, on = gen._on, plug = gen._plug })
            end
        end
    end
end

local UID = 0
local function addGenerator(proc, sq, sprite, fields)
    UID = UID + 1
    local g = Generator.make({ _proc = proc, _sq = sq, _sprite = sprite, _md = {}, _fuel = 0, _cond = 100, _on = false,
        _plug = false, _power = 0, _uid = UID, _items = {} })
    for k, v in pairs(fields or {}) do g[k] = v end
    table.insert(sq._objects, g)
    proc.process[g] = true
    return g
end

function Generator.methods:getFuel() return self._fuel end
function Generator.methods:setFuel(f) self._fuel = math.max(0, math.min(f, 10.0)); sync(self) end
function Generator.methods:getCondition() return self._cond end
function Generator.methods:setCondition(c) self._cond = math.max(0, math.min(c, 100)); sync(self) end
function Generator.methods:isConnected() return self._plug end
function Generator.methods:setConnected(b) self._plug = b; sync(self) end
function Generator.methods:isActivated() return self._on end
function Generator.methods:setActivated(b)
    if b == self._on then return end
    local sq = self._sq
    if not sq._props:has(FlagExterior) and sq._building then sq._building:setToxic(b) end
    self._on = b
    self._proc.events = self._proc.events or {}
    table.insert(self._proc.events, b and "start" or "stop")
    sync(self)
end
function Generator.methods:getTotalPowerUsing() return self._power end
function Generator.methods:setTotalPowerUsing(p) self._power = p end
function Generator.methods:getItemsPowered() return list(self._items) end
function Generator.methods:getFuelPercentage() return self._fuel / 10.0 * 100 end
function Generator.methods:getGeneratorItemType()
    local proc = self._proc
    if self._sprite and self._sprite._name then
        local t = proc:spriteToType()[self._sprite._name]
        if t then return t end
    end
    return "Base.Generator"
end
function Generator.methods:getSoundPrefix()
    if self._sprite == nil then return "Generator" end
    local v = self._sprite._props._p.GeneratorSound
    return v or "Generator"
end
function Generator.methods:remove()
    if not self._sq then return end
    removeObject(self._proc, self)
end
function Generator.methods:sync() sync(self) end

-- Calcul par heure du jeu (IsoGenerator.update, serveur ou solo seulement).
local function hourTick(proc, gen, hours, load)
    if proc.kind == "client" or not gen._on then return end
    local sq = gen._sq
    local script = proc.items[gen:getGeneratorItemType()]
    local chance = tonumber(script and script.ConditionLowerChanceOneIn) or 30
    if not sq._props:has(FlagExterior) and sq._building then sq._building:setToxic(true) end
    for _ = 1, hours do
        gen._fuel = gen._fuel - gen._power * 0.1
        if chance < 1000 then gen._cond = gen._cond - 1 end   -- usure pire cas pour un générateur ordinaire
        if gen._fuel <= 0 then break end
    end
    if gen._fuel <= 0 then gen._fuel = 0; gen:setActivated(false) end
    if gen._cond <= 0 then gen._cond = 0; gen:setActivated(false) end
    if proc.kind == "server" then sync(gen) end
    gen._power = 0.02 + (load or 0)              -- setSurroundingElectricity recalcule la charge
end

local Item = Class("InventoryItem")
function Item.methods:getFullType() return self._type end
function Item.methods:getModData() return self._md end
function Item.methods:getCondition() return self._cond end
function Item.methods:setCondition(c) self._cond = math.max(0, math.min(c, self._max)) end
function Item.methods:getConditionMax() return self._max end

local Container = Class("ItemContainer")
function Container.methods:AddItem(it) table.insert(self._items, it); return it end

local Role = Class("Role")
function Role.methods:hasCapability(cap) check(cap ~= nil, "hasCapability(nil)"); return self._caps[cap] == true end

local Player = Class("IsoPlayer")
function Player.methods:getUsername() return self._user end
function Player.methods:getX() return self._x or 0 end     -- menu de debug commun (KV_DebugMenu.lua) : case visée
function Player.methods:getY() return self._y or 0 end
function Player.methods:getRole() return self._role end
function Player.methods:getInventory() return self._inv end
function Player.methods:Say(t) check(type(t) == "string", "Say(chaîne) attendu"); table.insert(self._said, t) end
function Player.methods:getCurrentBuilding() return self._building end

local Menu = Class("ISContextMenu")
local function newMenu() return Menu.make({ _options = {} }) end
function Menu.methods:addOption(name, target, fn, ...)
    check(type(name) == "string", "addOption : nom attendu")
    local o = { name = name, target = target, onSelect = fn, params = { ... } }
    table.insert(self._options, o)
    return o
end
function Menu.methods:addSubMenu(option, sub) option.subMenu = sub end

local Panel = Class("ISToolTip")
function Panel.methods:setName(n) self._name = n end
function Panel.methods:setTexture(t) self._tex = t end

---------------------------------------------------------------------------------------------------
-- Processus
local Process = {}
Process.__index = Process
local ALL_PROCS = {}

local function newProcess(kind, name, opts)
    opts = opts or {}
    local p = setmetatable({ kind = kind, name = name, handlers = {}, squares = {}, players = {}, logs = {}, inbox = {},
        loaded = {}, debug = opts.debug or false, admin = opts.admin or false, localQueue = {}, process = {},
        global = {}, sandbox = opts.sandbox or {}, said = {} }, Process)
    p.manager = newManager(p)
    table.insert(ALL_PROCS, p)
    return p
end

function Process:fire(event, ...)
    for _, f in ipairs(self.handlers[event] or {}) do f(...) end
end

function Process:square(x, y, z, opts)
    opts = opts or {}
    local k = key(x, y, z or 0)
    if not self.squares[k] then
        local props = PropertyContainer.make({ _proc = self, _p = {}, _flags = {} })
        if opts.exterior then props._flags.exterior = true end
        self.squares[k] = Square.make({ _proc = self, _x = x, _y = y, _z = z or 0, _objects = {}, _props = props,
            _building = opts.building })
    end
    return self.squares[k]
end

function Process:spriteToType()
    if not self._s2t then
        self._s2t = {}
        for full, kv in pairs(self.items) do
            if hasTag(kv, "base:generator") and kv.WorldObjectSprite then self._s2t[kv.WorldObjectSprite] = full end
        end
    end
    return self._s2t
end

local function newItem(proc, full)
    local kv = proc.items[full]
    if not kv then return nil end
    local max = tonumber(kv.ConditionMax) or 100
    return Item.make({ _type = full, _md = {}, _cond = max, _max = max })
end

-- IsoGridSquare.AddWorldInventoryItem
local function addWorldItem(proc, sq, item)
    check(proc.kind ~= "client", "un joueur pose un objet au sol : il n'existerait que chez lui")
    local kv = proc.items[item._type]
    if item._type:find(".Generator", 1, true) or (hasTag(kv, "base:generator") and kv.WorldObjectSprite) then
        local spr = proc.manager:getSprite(kv.WorldObjectSprite)
        local fuel = type(item._md.fuel) == "number" and item._md.fuel or 0
        local g = addGenerator(proc, sq, spr, { _cond = item._cond, _fuel = math.min(fuel, 10.0) })
        g._md.generatorFullType = item._type
        if proc.kind == "server" then
            for _, cl in ipairs(CLIENTS) do
                table.insert(cl.inbox, { kind = "addGen", x = sq._x, y = sq._y, z = sq._z, id = g._uid, spriteId = spr._id,
                    fuel = g._fuel, cond = g._cond, on = g._on, plug = g._plug })
            end
        end
        return g
    end
    proc.floorItems = proc.floorItems or {}
    table.insert(proc.floorItems, item)
    return item
end

function Square.methods:AddWorldInventoryItem(item, x, y, z)
    check(rawget(item, "__class") == Item and type(x) == "number" and type(y) == "number" and type(z) == "number",
        "AddWorldInventoryItem(objet, x, y, hauteur) attendu")
    return addWorldItem(self._proc, self, item)
end

local KNOWN_EVENTS = { OnInitWorld = true, OnLoadedTileDefinitions = true, EveryTenMinutes = true, EveryOneMinute = true,
    OnObjectAboutToBeRemoved = true, OnClientCommand = true, OnServerCommand = true, OnFillWorldObjectContextMenu = true,
    OnGameStart = true, OnTick = true, OnPlayerUpdate = true, EveryHours = true }

function Process:makeEnv()
    local p = self
    local env = {}
    env._G = env
    for _, k in ipairs({ "type", "tonumber", "tostring", "pairs", "ipairs", "select", "error", "assert", "pcall",
                         "setmetatable", "getmetatable", "rawget", "rawset" }) do env[k] = _G[k] end
    env.string = { sub = string.sub, format = string.format, find = string.find, match = string.match, gsub = string.gsub,
                   len = string.len, lower = string.lower, upper = string.upper, rep = string.rep, gmatch = string.gmatch }
    env.table = { insert = table.insert, remove = table.remove, concat = table.concat, sort = table.sort }
    env.math = {}
    for k, v in pairs(math) do env.math[k] = v end
    env.math.random, env.math.randomseed = nil, nil
    env.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
        table.insert(p.logs, table.concat(t, " "))
    end
    env.isClient = function() return p.kind == "client" end
    env.isServer = function() return p.kind == "server" end
    env.getDebug = function() return p.debug end
    env.getTimestampMs = function() return CLOCK.ms end
    env.SandboxVars = { KnoxVisitor = p.sandbox }
    env.Capability = { UseBrushToolManager = "UseBrushToolManager", AddItem = "AddItem" }
    env.IsoFlagType = { exterior = FlagExterior }
    env.instanceof = function(o, cls)
        if type(o) ~= "table" or rawget(o, "__class") == nil then return false end
        local c = rawget(o, "__class")
        while c do
            if c.name == cls then return true end
            c = c.parent
        end
        return false
    end
    env.Events = setmetatable({}, { __index = function(t, k)
        if not KNOWN_EVENTS[k] then error("événement inconnu du banc (à vérifier dans le jeu) : " .. tostring(k), 2) end
        local e = { Add = function(f)
            check(type(f) == "function", "Events." .. k .. ".Add(fonction) attendu")
            p.handlers[k] = p.handlers[k] or {}
            table.insert(p.handlers[k], f)
        end }
        rawset(t, k, e)
        return e
    end })
    env.ArrayList = { new = function() return list() end }
    env.IsoWorld = { PropertyValueMap = p.pvm }
    env.IsoSpriteManager = { instance = p.manager }
    env.IsoSprite = { setSpriteID = function(manager, id, spr)
        if manager.int[spr._id] then              -- jar : seulement si l'ancien numéro est enregistré
            manager.int[spr._id] = nil
            spr._id = id
            manager.int[id] = spr
        end
    end }
    env.getCell = function()
        return { getGridSquare = function(_, x, y, z) return p.squares[key(x, y, z)] end,
                 getProcessIsoObjects = function()
                     p.scans = (p.scans or 0) + 1
                     local t = {}
                     for o in pairs(p.process) do t[#t + 1] = o end
                     table.sort(t, function(a, b) return a._uid < b._uid end)
                     return list(t)
                 end }
    end
    env.ModData = { getOrCreate = function(name)
        check(p.kind ~= "client", "ModData global du coeur lu chez un joueur")
        p.global[name] = p.global[name] or {}
        return p.global[name]
    end }
    env.instanceItem = function(full)
        local it = newItem(p, full)
        check(it ~= nil, "instanceItem : objet inconnu " .. tostring(full))
        return it
    end
    env.sendAddItemToContainer = function(c, it) p.sentItems = (p.sentItems or 0) + 1 end
    env.sendClientCommand = function(player, module, cmd, args)
        check(p.kind ~= "server", "sendClientCommand sur le serveur")
        local msg = { user = player._user, module = module, cmd = cmd, args = netcopy(args) }
        if p.kind == "client" then table.insert(NET.toServer, msg) else table.insert(p.localQueue, msg) end
    end
    env.sendServerCommand = function(a, b, c, d)
        if p.kind ~= "server" then return end
        local target, module, cmd, args = nil, a, b, c
        if type(a) == "table" then target, module, cmd, args = a, b, c, d end
        for _, cl in ipairs(CLIENTS) do
            if target == nil or cl.user == target._user then
                table.insert(cl.inbox, { kind = "command", module = module, cmd = cmd, args = netcopy(args) })
            end
        end
    end
    -- actions et fenêtres vanilla enveloppées par le mod (copies de leur logique)
    env.ISTakeGenerator = { complete = function(self)
        local g = self.generator
        local it = env.instanceItem(g:getGeneratorItemType())
        self.character:getInventory():AddItem(it)
        it:setCondition(g:getCondition())
        if g:getFuel() > 0 then it:getModData().fuel = g:getFuel() end
        g:remove()
        return true
    end }
    -- branche d'échec (état <= 50, une chance sur deux) omise : un coeur est toujours à 100
    env.ISActivateGenerator = { complete = function(self)
        if not self.generator then return end
        self.generator:setActivated(self.activate)
        self.generator:sync()
        return true
    end }
    env.ISDestroyStuffAction = { isValid = function(self) return true end, complete = function(self) return true end }
    if p.kind ~= "server" then
        env.getText = function(k, ...)
            check(type(k) == "string", "getText(clé) attendu")
            local en = jsonKeys("lua/shared/Translate/EN/IG_UI.json")
            check(en[k] ~= nil or k == "IGUI_PowerConsumption" or k:sub(1, 12) == "IGUI_Generat", "clé de traduction absente : " .. k)
            return "<" .. k .. ">"
        end
        env.getSpecificPlayer = function(i) return p.players[i + 1] end
        env.isAdmin = function() return p.kind == "client" and p.admin end
        env.ISContextMenu = { getNew = function(_, parent) return newMenu() end }
        env.ISDestroyCursor = { canDestroy = function(self, object) return true end }
        env.ISGeneratorInfoWindow = {
            getRichText = function(object, displayStats) return "VANILLA" .. (displayStats and " stats" or "") end,
            setObject = function(self, object) self.object = object; self.panel:setName(env.getText("IGUI_Generator_TypeGas")) end,
        }
        env.ISWorldObjectContextMenu = { onAddFuelGenerator = function(worldobjects, can, gen, player, context)
            context:addOption(env.getText("IGUI_Generator_AddFuel"), worldobjects, nil)
        end }
    end
    env.require = function(name)
        for _, f in ipairs(FILES) do
            if f.name == name then
                if p.kind == "server" and f.dir == "client" then error("require d'un fichier de client/ sur le serveur", 2) end
                p:loadFile(f.rel)
                return
            end
        end
        error("require introuvable : " .. tostring(name), 2)
    end
    self.env = env
    return env
end

function Process:loadFile(rel)
    if self.loaded[rel] then return end
    self.loaded[rel] = true
    local src = modFile(rel)
    check(src ~= nil, "fichier absent : " .. rel)
    local chunk, err = load(src, "@" .. rel, "t", self.env)
    if not chunk then error("syntaxe : " .. tostring(err)) end
    chunk()
end

-- Démarrage : Lua, puis IsoWorld.init (tuiles), puis OnGameStart chez un joueur.
function Process:boot()
    self.items = select(1, scripts())
    self.pvm = HashMap.make({ m = {} })
    self:makeEnv()
    local dirs = (self.kind == "server") and { "shared", "server" } or { "shared", "client", "server" }
    for _, dir in ipairs(dirs) do
        for _, f in ipairs(FILES) do if f.dir == dir then self:loadFile(f.rel) end end
    end
    -- IsoWorld.init
    self:fire("OnInitWorld")
    local function addValue(k, v)
        local l = self.pvm.m[k]
        if l == nil then l = list(); self.pvm.m[k] = l end
        if not l:contains(v) then l:add(v) end
    end
    addValue("GeneratorSound", "OldGenerator")       -- tuiles du jeu (newtiledefinitions, noiseworks)
    addValue("BlocksPlacement", "")
    addValue("CustomName", "Generator")
    self.alias = {}
    for k, l in pairs(self.pvm.m) do
        local vals = {}
        for _, v in ipairs(l.t) do if v ~= "" then vals[#vals + 1] = v end end
        self.alias[k] = vals
    end
    self.pvm.m = {}                                  -- GenerateTilePropertyLookupTables vide la table
    -- tuiles vanilla utiles
    local vg = self.manager:AddSprite("appliances_misc_01_0", 8000)
    vg:setName("appliances_misc_01_0")
    self:fire("OnLoadedTileDefinitions", self.manager)
    -- IsoWorld.loadedTileDefinitions -> SpriteModelManager.initSprites : liaison par le nom
    local models = select(2, scripts())
    for name, t in pairs(spriteModels()) do
        local spr = self.manager.named[name]
        if spr then
            check(models[t.modelScript] ~= nil, "spriteModels.txt : modelScript inconnu " .. tostring(t.modelScript))
            spr._model = t
        end
    end
    if self.kind ~= "server" then self:fire("OnGameStart") end
    return self
end

local function addPlayer(proc, user, opts)
    opts = opts or {}
    local pl = Player.make({ _proc = proc, _user = user, _said = {}, _inv = Container.make({ _items = {} }),
        _role = Role.make({ _caps = opts.caps or {} }) })
    table.insert(proc.players, pl)
    return pl
end

local function solo(opts)
    opts = opts or {}
    local p = newProcess("solo", "solo", { debug = opts.debug, sandbox = opts.sandbox }):boot()
    addPlayer(p, "me")
    return p
end

local function mp(opts)
    opts = opts or {}
    CLIENTS = {}
    NET.toServer = {}
    local s = newProcess("server", "serveur", { debug = opts.serverDebug, sandbox = opts.sandbox }):boot()
    local c = newProcess("client", "joueur", { admin = opts.admin, sandbox = opts.sandbox, debug = opts.clientDebug }):boot()
    c.user = "bob"
    table.insert(CLIENTS, c)
    addPlayer(s, "bob", { caps = opts.caps })
    addPlayer(c, "bob")
    if opts.second then
        local c2 = newProcess("client", "joueur2", { sandbox = opts.sandbox }):boot()
        c2.user = "eve"
        table.insert(CLIENTS, c2)
        addPlayer(s, "eve")
        addPlayer(c2, "eve")
        return s, c, c2
    end
    return s, c
end

local function applyToClient(cl, m)
    if m.kind == "addGen" then
        local sq = cl:square(m.x, m.y, m.z)
        local spr = cl.manager:getSprite(m.spriteId)     -- IsoObject.load : tuile retrouvée par son numéro
        local g = addGenerator(cl, sq, spr, { _fuel = m.fuel, _cond = m.cond, _on = m.on, _plug = m.plug })
        g._uid = m.id
    elseif m.kind == "sync" or m.kind == "remove" then
        for o in pairs(cl.process) do
            if o._uid == m.id then
                if m.kind == "sync" then o._fuel, o._cond, o._on, o._plug = m.fuel, m.cond, m.on, m.plug
                else
                    for i, x in ipairs(o._sq._objects) do if x == o then table.remove(o._sq._objects, i) break end end
                    cl.process[o] = nil
                end
            end
        end
    elseif m.kind == "command" then
        cl:fire("OnServerCommand", m.module, m.cmd, deepcopy(m.args))
    end
end

local function pump(server)
    local q = NET.toServer
    NET.toServer = {}
    for _, m in ipairs(q) do
        local pl = nil
        for _, x in ipairs(server.players) do if x._user == m.user then pl = x end end
        if pl then server:fire("OnClientCommand", m.module, m.cmd, pl, deepcopy(m.args)) end
    end
    for _, cl in ipairs(CLIENTS) do
        local inbox = cl.inbox
        cl.inbox = {}
        for _, m in ipairs(inbox) do applyToClient(cl, m) end
    end
end

-- Une image du jeu pour ce personnage (ordre mesuré en jeu) : OnPlayerUpdate, puis la blessure si le bâtiment est
-- encore toxique, puis OnTick. Retourne vrai si le personnage a été blessé.
local function hurtFrame(proc, pl)
    proc:fire("OnPlayerUpdate", pl)
    local b = pl._building
    local hurt = b ~= nil and b._toxic == true
    if hurt then pl._hurt = (pl._hurt or 0) + 1 end
    proc:fire("OnTick", 0)
    CLOCK.ms = CLOCK.ms + 16
    return hurt
end

-- Heure pleine dans l'ordre mesuré (solo et serveur, 42.23.0) : image N, EveryHours puis OnTick ; image N+1, le
-- générateur passe l'heure (hourTick), puis le personnage, puis OnTick. remote : copie d'un joueur tenue par le
-- serveur, qu'il met à jour (et blesse) sans lancer OnPlayerUpdate.
local function fullHour(proc, gen, pl, remote)
    proc:fire("EveryHours")
    proc:fire("OnTick", 0)
    hourTick(proc, gen, 1, 0)
    if remote then
        local b = pl._building
        local hurt = b ~= nil and b._toxic == true
        if hurt then pl._hurt = (pl._hurt or 0) + 1 end
        proc:fire("OnTick", 0)
        return hurt
    end
    return hurtFrame(proc, pl)
end

local function pumpSolo(p)
    local q = p.localQueue
    p.localQueue = {}
    for _, m in ipairs(q) do p:fire("OnClientCommand", m.module, m.cmd, p.players[1], deepcopy(m.args)) end
end

local function generators(proc, sprite)
    local out = {}
    for o in pairs(proc.process) do
        if rawget(o, "__class") == Generator and (sprite == nil or (o._sprite and o._sprite._name == sprite)) then out[#out + 1] = o end
    end
    table.sort(out, function(a, b) return a._uid < b._uid end)
    return out
end

-- Pose un coeur comme un joueur qui le lâche (ISDropWorldItemAction -> AddWorldInventoryItem, sur le serveur).
local function dropCore(proc, x, y, opts)
    opts = opts or {}
    local it = newItem(proc, "KnoxVisitor.VisitorCore")
    check(it ~= nil, "objet KnoxVisitor.VisitorCore absent des scripts")
    proc.env.KnoxVisitor.Core.prepareNew(it)
    local sq = proc:square(x, y, 0, opts)
    return addWorldItem(proc, sq, it), sq
end

---------------------------------------------------------------------------------------------------
-- Cas
local CASES = {}
local n = 0
local function case(name, f) table.insert(CASES, { name = name, f = f }) end
local function ok() n = n + 1 end

case("scripts : objet, modèle, sons, tuile liée au modèle, traductions, option", function()
    local items, models, sounds = scripts()
    local it = items["KnoxVisitor.VisitorCore"]
    check(it ~= nil, "objet KnoxVisitor.VisitorCore absent")
    check(not ("KnoxVisitor.VisitorCore"):find(".Generator", 1, true), "type contenant .Generator")
    check(hasTag(it, "base:generator"), "tag base:generator absent : il ne deviendrait pas un générateur")
    check(hasTag(it, "base:heavyitem"), "tag base:heavyitem absent")
    check(it.WorldObjectSprite == CORE_SPRITE, "WorldObjectSprite attendu " .. CORE_SPRITE)
    check(it.ItemType == "base:normal", "ItemType base:normal attendu")
    local w = tonumber(it.Weight)
    check(w and w >= 12 and w <= 18, "poids d'environ 15 attendu")
    check((tonumber(it.SoundRadius) or 0) >= 1 and tonumber(it.SoundRadius) <= 2, "SoundRadius 1 attendu (0 voudrait dire 20)")
    check((tonumber(it.SoundVolume) or 0) >= 1, "SoundVolume >= 1 attendu (0 voudrait dire 20)")
    check((tonumber(it.ConditionLowerChanceOneIn) or 0) >= 100000, "usure : ConditionLowerChanceOneIn énorme attendu")
    check(it.Tooltip == "Tooltip_KV_VisitorCore", "infobulle Tooltip_KV_VisitorCore attendue")
    check(readFile(MEDIA .. "/textures/Item_" .. tostring(it.Icon) .. ".png") ~= nil, "icône absente : Item_" .. tostring(it.Icon))
    -- aucun autre générateur n'utilise la tuile du coeur
    for full, kv in pairs(items) do
        if full ~= "KnoxVisitor.VisitorCore" then check(kv.WorldObjectSprite ~= CORE_SPRITE, "tuile du coeur partagée : " .. full) end
    end
    local m = models["KnoxVisitor.KV_Core"]
    check(m ~= nil, "modèle KnoxVisitor.KV_Core absent")
    check(m.static == "true" and m.undoCoreScale == "true", "modèle : static et undoCoreScale attendus")
    check(m.scale == nil, "modèle : pas de scale (1 unité = 1 case)")
    check(modFile("models_X/" .. m.mesh .. ".x") ~= nil, "maillage absent : " .. tostring(m.mesh))
    check(readFile(MEDIA .. "/textures/" .. m.texture .. ".png") ~= nil, "texture absente : " .. tostring(m.texture))
    for _, suffix in ipairs({ "Loop", "Starting", "Stopping", "FailedToStart", "Backfire" }) do
        local s = sounds["KV_Core" .. suffix]
        check(s ~= nil and s.clip ~= nil, "son KV_Core" .. suffix .. " absent (préfixe GeneratorSound = KV_Core)")
        check(s.module == "Base", "son KV_Core" .. suffix .. " : module Base attendu")
        local f = s.clip.file
        check(f and readFile(MEDIA .. "/" .. f:gsub("^media/", "")) ~= nil, "fichier son absent : " .. tostring(f))
        local vol = tonumber(s.clip.volume) or 1
        check(vol <= 0.3, "son KV_Core" .. suffix .. " trop fort (" .. vol .. ")")
        check((tonumber(s.clip.distanceMax) or 100) <= 12, "son KV_Core" .. suffix .. " entendu de trop loin")
    end
    check(sounds.KV_CoreLoop.kv.loop == "true", "KV_CoreLoop : loop = true attendu")
    local sm = spriteModels()[CORE_SPRITE]
    check(sm ~= nil, "common/media/spriteModels.txt : tuile " .. CORE_SPRITE .. " non liée")
    check(sm.modelScript == "KnoxVisitor.KV_Core", "spriteModels.txt : modelScript KnoxVisitor.KV_Core attendu")
    for _, k in ipairs({ "translate", "rotate" }) do
        check(sm[k] and sm[k]:match("^%S+ %S+ %S+$"), "spriteModels.txt : " .. k .. " = trois nombres séparés par un espace")
    end
    for _, lang in ipairs({ "EN", "FR" }) do
        local base = "lua/shared/Translate/" .. lang .. "/"
        check(jsonKeys(base .. "ItemName.json")["KnoxVisitor.VisitorCore"] ~= nil, lang .. " : nom de l'objet absent")
        check(jsonKeys(base .. "Tooltip.json")["Tooltip_KV_VisitorCore"] ~= nil, lang .. " : infobulle absente")
        local ui = jsonKeys(base .. "IG_UI.json")
        for _, k in ipairs({ "IGUI_KV_CoreName", "IGUI_KV_CoreEndless", "IGUI_KV_CoreNoFumes" }) do
            check(ui[k] ~= nil, lang .. " : clé absente " .. k)
        end
        local sb = jsonKeys(base .. "Sandbox.json")
        check(sb.Sandbox_KnoxVisitor_CoreEnabled and sb.Sandbox_KnoxVisitor_CoreEnabled_tooltip, lang .. " : option absente")
    end
    check(jsonKeys("lua/shared/Translate/EN/Tooltip.json").Tooltip_KV_VisitorCore:lower():find("endless power", 1, true),
        "infobulle EN : « endless power » attendu")
    check(jsonKeys("lua/shared/Translate/FR/IG_UI.json").IGUI_KV_CoreEndless:find("sans fin", 1, true),
        "fenêtre FR : « sans fin » attendu")
    local sbx = modFile(SANDBOX) or ""
    check(sbx:find("option KnoxVisitor%.CoreEnabled%s*{[^}]*type = boolean, default = true") ~= nil,
        "sandbox-options.txt : KnoxVisitor.CoreEnabled (booléen, vrai) attendu")
    ok()
end)

case("modèle .x : repère du jeu, dans sa case, faces vers l'extérieur", function()
    local src = modFile(MODEL_X)
    check(src ~= nil, "modèle absent")
    check(src:match('TextureFilename%s*{%s*"([^"]+)"') == "KV_Core.png", "texture du .x : KV_Core.png attendue")
    local ms = src:find("\n%s*Mesh%s+[%w_]+%s*{")
    local mn = src:find("MeshNormals%s*{", ms)
    local t, i = {}, 1
    for x in src:sub(ms, mn - 1):gsub("^[^{]*{", ""):gmatch("%-?%d+%.?%d*") do t[#t + 1] = tonumber(x) end
    local function take() local v = t[i]; i = i + 1; return v end
    local V, F = {}, {}
    for k = 1, take() do V[k] = { take(), take(), take() } end
    for k = 1, take() do check(take() == 3, "faces triangulaires attendues"); F[k] = { take() + 1, take() + 1, take() + 1 } end
    local ymax, vol = 0, 0
    for _, v in ipairs(V) do
        check(math.abs(v[1]) <= 0.5 and math.abs(v[3]) <= 0.5, "sommet hors de la case")
        check(v[2] >= -1e-6, "sommet sous le sol")
        ymax = math.max(ymax, v[2])
    end
    check(ymax > 0.8 and ymax < 1.0, "hauteur de l'Orbe attendue vers 0,9 m")
    for _, f in ipairs(F) do
        local a, b, c = V[f[1]], V[f[2]], V[f[3]]
        vol = vol + (a[1] * (b[2] * c[3] - b[3] * c[2]) - a[2] * (b[1] * c[3] - b[3] * c[1]) + a[3] * (b[1] * c[2] - b[2] * c[1])) / 6
    end
    check(vol > 0, "volume signé négatif : faces retournées (miroir sans inversion)")
    ok()
end)

case("tuile créée en Lua : numéro fixe, nom, son, modèle (solo, serveur, joueur)", function()
    local s, c = mp()
    local p = solo()
    for _, proc in ipairs({ p, s, c }) do
        local spr = proc.manager.named[CORE_SPRITE]
        check(spr ~= nil, proc.name .. " : tuile du coeur absente")
        check(spr._id == EXPECT_ID, proc.name .. " : numéro " .. tostring(spr._id) .. " au lieu de " .. EXPECT_ID)
        check(proc.manager.int[EXPECT_ID] == spr, proc.name .. " : tuile non enregistrée par son numéro")
        check(spr._name == CORE_SPRITE, proc.name .. " : nom de tuile absent (getGeneratorItemType le lit)")
        check(spr._props._p.GeneratorSound == "KV_Core", proc.name .. " : GeneratorSound = " .. tostring(spr._props._p.GeneratorSound))
        check(spr._props._p.BlocksPlacement ~= nil, proc.name .. " : BlocksPlacement absent")
        check(spr._model ~= nil, proc.name .. " : modèle 3D non lié à la tuile")
        if proc.kind ~= "server" then check(spr._texture ~= nil, proc.name .. " : image 2D de secours absente") end
        check(proc.env.KnoxVisitor.Core.tileReady == true, proc.name .. " : tileReady faux")
    end
    -- une tuile du même nom déjà créée sans numéro (getSprite) : le numéro est remis
    local q = newProcess("solo", "solo2")
    q.items = select(1, scripts()); q.pvm = HashMap.make({ m = {} }); q:makeEnv()
    q.alias = { GeneratorSound = { "OldGenerator", "KV_Core" }, BlocksPlacement = {} }
    q.manager:getSprite(CORE_SPRITE)
    q:loadFile(SHARED)
    q:fire("OnLoadedTileDefinitions", q.manager)
    check(q.manager.named[CORE_SPRITE]._id == EXPECT_ID, "tuile déjà demandée par son nom : numéro non remis")
    ok()
end)

case("poser le coeur : un générateur du jeu, de type coeur, plein, son doux, vu par les joueurs", function()
    local p = solo()
    local g = dropCore(p, 10, 10)
    check(rawget(g, "__class") == Generator, "le coeur posé n'est pas un IsoGenerator")
    check(g:getGeneratorItemType() == "KnoxVisitor.VisitorCore", "type retrouvé par la tuile : " .. g:getGeneratorItemType())
    check(g:getSoundPrefix() == "KV_Core", "préfixe des sons : " .. g:getSoundPrefix())
    check(g:getFuel() == 10.0 and g:getCondition() == 100, "coeur neuf : plein et 100 attendus")
    check(p.env.KnoxVisitor.Core.isCore(g), "isCore faux pour le coeur posé")
    -- un générateur vanilla reste vanilla
    local v = addGenerator(p, p:square(12, 10, 0), p.manager.named.appliances_misc_01_0, { _fuel = 5 })
    check(not p.env.KnoxVisitor.Core.isCore(v), "générateur vanilla pris pour un coeur")
    check(v:getGeneratorItemType() == "Base.Generator", "générateur vanilla : type changé")
    -- multijoueur : le joueur retrouve la tuile par son numéro
    local s, c = mp()
    dropCore(s, 20, 20)
    pump(s)
    local cg = generators(c, CORE_SPRITE)
    check(#cg == 1, "joueur : coeur non reçu (ou tuile inconnue par son numéro)")
    check(c.env.KnoxVisitor.Core.isCore(cg[1]), "joueur : isCore faux")
    ok()
end)

case("prepareNew : état au maximum, réservoir plein, autre objet refusé", function()
    local p = solo()
    local Core = p.env.KnoxVisitor.Core
    local it = newItem(p, "KnoxVisitor.VisitorCore")
    it._cond = 3
    check(Core.prepareNew(it) == true, "prepareNew(coeur) doit répondre vrai")
    check(it._cond == it._max and it._md.fuel == 10.0, "prepareNew : état max et fuel 10 attendus")
    local other = newItem(p, "Base.Generator")
    check(Core.prepareNew(other) == false and other._md.fuel == nil, "prepareNew : un autre objet doit être refusé")
    check(Core.prepareNew(nil) == false, "prepareNew(nil) doit répondre faux")
    ok()
end)

case("serveur : garde-plein toutes les 10 minutes, sans paquet inutile", function()
    local s, c = mp()
    local g = dropCore(s, 5, 5)
    g._plug = true
    g:setActivated(true)
    pump(s)
    s.syncs = 0
    s:fire("EveryTenMinutes")
    check(s.syncs == 0, "rien n'a changé mais " .. s.syncs .. " paquet(s) envoyé(s)")
    check(g._md.KV_on == true, "chien de garde : KV_on non noté")
    g._power = 0.2                                  -- le jeu a recalculé la charge de la maison
    s:fire("EveryTenMinutes")
    check(g._power == 0, "charge non remise à 0")
    hourTick(s, g, 5, 0.2)
    check(g._fuel == 10.0, "charge à 0 : le calcul par heure ne doit rien brûler")
    g._fuel = 9.5; g._cond = 97
    s.syncs = 0
    s:fire("EveryTenMinutes")
    check(g._fuel == 10.0 and g._cond == 100, "plein et état 100 non remis")
    check(s.syncs == 2, "deux paquets attendus (essence, état), pas " .. s.syncs)
    check(g._power == 0, "charge non remise à 0")
    pump(s)
    check(generators(c, CORE_SPRITE)[1]._fuel == 10.0, "joueur : essence non reçue")
    -- le joueur ne fait pas tourner la boucle
    check(c.handlers.EveryTenMinutes == nil and c.handlers.EveryOneMinute == nil, "boucle du serveur lancée chez un joueur")
    ok()
end)

case("chien de garde : rallumé après une longue absence, pas si le joueur l'a éteint", function()
    local p = solo()
    local g = dropCore(p, 5, 5)
    g._plug = true
    g:setActivated(true)
    p:fire("EveryTenMinutes")
    -- rattrapage de 3 semaines avec une grosse charge : vidé et éteint par le jeu
    g._power = 0.5
    hourTick(p, g, 500, 0.5)
    check(g._on == false and g._fuel == 0, "préparation : le rattrapage devait l'éteindre")
    p:fire("EveryTenMinutes")
    check(g._on == true and g._fuel == 10.0, "coeur vidé par le rattrapage non rallumé")
    -- le joueur l'éteint : il reste éteint
    g:setActivated(false)
    p:fire("EveryTenMinutes")
    check(g._on == false and g._md.KV_on == nil, "coeur éteint par le joueur rallumé")
    p:fire("EveryTenMinutes")
    check(g._on == false, "coeur éteint par le joueur rallumé au passage suivant")
    -- 0.5.12 : dans une maison, le rallumage (qui rend toxique) est suivi de l'effacement, dans le même passage
    local house = Building.make({})
    local h = dropCore(p, 8, 8, { building = house })
    h._plug = true
    h:setActivated(true); p:fire("EveryTenMinutes")
    h._power = 0.5
    hourTick(p, h, 500, 0.5)
    check(h._on == false, "préparation : le rattrapage devait l'éteindre (maison)")
    house._toxic = false
    p:fire("EveryTenMinutes")
    check(h._on == true and house._toxic == false, "rallumage dans une maison : fumées laissées jusqu'au tick")
    -- 0.7.2 : allumé par le joueur, qui part avant la dizaine de minutes suivante
    local far = dropCore(p, 11, 11)
    far._plug = true
    local pl = p.env.getSpecificPlayer(0)
    p.env.ISActivateGenerator.complete({ generator = far, activate = true, character = pl })
    far._power = 0.5
    hourTick(p, far, 500, 0.5)
    check(far._on == false and far._fuel == 0, "préparation : le rattrapage devait l'éteindre (parti tout de suite)")
    p:fire("EveryTenMinutes")
    check(far._on == true and far._fuel == 10.0, "parti juste après l'avoir allumé : coeur pas rallumé")
    p.env.ISActivateGenerator.complete({ generator = far, activate = false, character = pl })
    far._fuel = 0
    p:fire("EveryTenMinutes")
    check(far._on == false, "éteint par le joueur, qui part tout de suite : rallumé")
    -- débranché puis vidé : pas rallumé (le jeu refuse d'allumer un générateur débranché)
    g:setActivated(true); p:fire("EveryTenMinutes")
    g._plug = false; g._fuel = 0; g._on = false
    p:fire("EveryTenMinutes")
    check(g._on == false, "coeur débranché rallumé")
    ok()
end)

case("fumées : effacées pour un coeur, gardées si un vrai générateur tourne", function()
    local s = mp()
    local house = Building.make({})
    local g = dropCore(s, 5, 5, { building = house })
    g._plug = true
    g:setActivated(true)
    check(house._toxic == true, "préparation : l'allumage rend le bâtiment toxique")
    house._toxicCalls = 0
    s:fire("EveryOneMinute")
    check(house._toxic == false and house._toxicCalls == 1, "fumées du coeur non effacées (ou effacées deux fois)")
    s:fire("EveryOneMinute")
    check(house._toxicCalls == 1, "setToxic appelé alors que rien n'a changé")
    hourTick(s, g, 1, 0)
    check(house._toxic == true, "préparation : le calcul par heure remet le drapeau")
    s:fire("EveryOneMinute")
    check(house._toxic == false, "fumées remises par le jeu non effacées")
    -- un vrai générateur allumé dans la même maison : ses fumées restent
    local v = addGenerator(s, s:square(7, 5, 0, { building = house }), s.manager.named.appliances_misc_01_0, { _fuel = 5, _plug = true })
    v:setActivated(true)
    s:fire("EveryOneMinute")
    check(house._toxic == true, "fumées d'un vrai générateur effacées")
    -- 0.7.2 : un générateur à rayons (mod Ray Generator) ne fume pas ; option « pas de fumées » décochée : si
    v:setActivated(false)
    local r = addGenerator(s, s:square(8, 5, 0, { building = house }), s.manager.named.appliances_misc_01_0, { _fuel = 5, _plug = true })
    -- 0.7.3 : reconnu par Ray Generator lui-même, pas par le type que donne le jeu
    s.env.RayGenerator = { isRayGenerator = function(o) return o == r end }
    r:setActivated(true)
    CLOCK.ms = CLOCK.ms + 2000                  -- le « oui » du vrai générateur est gardé une seconde
    s:fire("EveryOneMinute")
    check(house._toxic == false, "générateur à rayons pris pour un vrai : fumées du coeur laissées")
    s.env.SandboxVars.RayGenerator = { NoFumes = false }
    house._toxic = true
    s:fire("EveryOneMinute")
    check(house._toxic == true, "générateur à rayons qui fume (option décochée) : fumées effacées")
    s.env.SandboxVars.RayGenerator = nil
    -- Ray Generator retiré : sa tuile est celle d'un générateur à essence, qui fume
    s.env.RayGenerator = nil
    CLOCK.ms = CLOCK.ms + 2000
    s:fire("EveryOneMinute")
    check(house._toxic == true, "sans Ray Generator, un générateur à essence pris pour le sien : fumées effacées")
    -- dehors : rien à faire
    local out = dropCore(s, 30, 30, { exterior = true })
    out._plug = true; out:setActivated(true)
    ok()
end)

case("fumées (0.5.12) : le personnage n'est jamais blessé (solo : allumage, heures pleines, tick)", function()
    local p = solo()
    local pl = p.players[1]
    local house = Building.make({})
    pl._building = house
    p:fire("EveryOneMinute")                    -- coeurs relus juste avant la pose : celui-ci n'est pas encore connu
    local g = dropCore(p, 5, 5, { building = house })
    g._plug = true
    p.env.ISActivateGenerator.complete({ generator = g, activate = true, character = pl })
    check(g._on == true, "préparation : coeur allumé")
    check(house._toxic == false, "allumage d'un coeur : fumées non effacées tout de suite")
    for h = 1, 3 do
        hourTick(p, g, 1, 0)
        check(house._toxic == true, "préparation : le calcul par heure pose le drapeau")
        check(not hurtFrame(p, pl), "heure pleine " .. h .. " : personnage blessé par les fumées du coeur")
        check(house._toxic == false, "heure pleine " .. h .. " : drapeau gardé après l'image")
    end
    -- personnage ailleurs : effacé quand même à la fin de l'image (un autre peut entrer)
    pl._building = nil
    hourTick(p, g, 1, 0)
    hurtFrame(p, pl)
    check(house._toxic == false, "tick : fumées gardées quand personne n'est dedans")
    -- vrai générateur dans la même maison : ses fumées restent, sans relire les objets à chaque image
    pl._building = house
    local v = addGenerator(p, p:square(7, 5, 0, { building = house }), p.manager.named.appliances_misc_01_0, { _fuel = 5, _plug = true })
    v:setActivated(true)
    p.scans = 0
    local hurt = 0
    for _ = 1, 20 do if hurtFrame(p, pl) then hurt = hurt + 1 end end
    check(hurt == 20 and house._toxic == true, "fumées d'un vrai générateur effacées (" .. hurt .. " images)")
    check(p.scans <= 2, "objets relus " .. p.scans .. " fois en 20 images près d'un vrai générateur")
    ok()
end)

case("fumées (0.5.12) : masque horaire, le jeu ne pose plus le drapeau ; copie du joueur sur le serveur", function()
    local s = mp()
    local shouse = Building.make({})
    local sp = s.players[1]
    sp._building = shouse
    local g, sq = dropCore(s, 5, 5, { building = shouse })
    g._plug = true
    s.env.ISActivateGenerator.complete({ generator = g, activate = true, character = sp })
    shouse._toxicCalls = 0
    for h = 1, 3 do
        check(not fullHour(s, g, sp, true), "heure pleine " .. h .. " : copie du joueur blessée sur le serveur")
        check(shouse._toxicCalls == 0, "heure pleine " .. h .. " : le jeu a posé le drapeau (paquet, icône, blessure)")
        check(not sq._props:has(FlagExterior), "heure pleine " .. h .. " : case du coeur laissée « extérieur »")
    end
    -- coeur sur une case déjà « extérieur » d'un bâtiment : la case le reste
    local g2, sq2 = dropCore(s, 9, 9, { building = shouse, exterior = true })
    g2._plug = true
    g2:setActivated(true)
    fullHour(s, g2, sp, true)
    check(sq2._props:has(FlagExterior), "case « extérieur » rendue intérieure par le masque")
    -- vrai générateur dans la même maison : ses fumées restent
    local v = addGenerator(s, s:square(7, 5, 0, { building = shouse }), s.manager.named.appliances_misc_01_0, { _fuel = 5, _plug = true })
    v:setActivated(true)
    check(fullHour(s, v, sp, true) and shouse._toxic == true, "fumées d'un vrai générateur effacées")
    v:setActivated(false)
    -- ... aussi sur la case même du coeur (0.7.2) : la case n'est pas marquée, le jeu repose les fumées à chaque heure
    local both = addGenerator(s, sq, s.manager.named.appliances_misc_01_0, { _fuel = 5, _plug = true })
    both:setActivated(true)
    for h = 1, 3 do
        for b in pairs(s.env.KnoxVisitor.Core.fumesUntil) do s.env.KnoxVisitor.Core.fumesUntil[b] = nil end
        shouse._toxic = false
        fullHour(s, g, sp, true)
        check(fullHour(s, both, sp, true) and shouse._toxic == true, "vrai générateur sur la case du coeur, heure " .. h .. " : fumées perdues")
    end
    both:setActivated(false)
    CLOCK.ms = CLOCK.ms + 2000
    s:fire("OnTick")
    check(not fullHour(s, g, sp, true) and shouse._toxic == false, "vrai générateur éteint sur la case du coeur : fumées restées")
    ok()
end)

case("fumées (0.5.12) : maison sans coeur ; coeur ramassé", function()
    local p = solo()
    local pl = p.players[1]
    local shed = Building.make({})
    pl._building = shed
    local v = addGenerator(p, p:square(40, 40, 0, { building = shed }), p.manager.named.appliances_misc_01_0, { _fuel = 5, _plug = true })
    v:setActivated(true)
    p:fire("EveryOneMinute")
    p.scans = 0
    for _ = 1, 20 do hurtFrame(p, pl) end
    check(shed._toxic == true, "fumées d'une maison sans coeur effacées")
    check(p.scans <= 1, "objets relus " .. p.scans .. " fois en 20 images dans une maison sans coeur")
    -- coeur ramassé : encore dans la liste jusqu'à la minute suivante, il ne compte plus
    local house = Building.make({})
    local g = dropCore(p, 5, 5, { building = house })
    g._plug = true
    p.env.ISActivateGenerator.complete({ generator = g, activate = true, character = pl })
    p.env.ISTakeGenerator.complete({ generator = g, character = pl })
    house._toxic = true
    pl._building = house
    hurtFrame(p, pl)
    check(house._toxic == true, "coeur ramassé : fumées effacées quand même")
    ok()
end)

case("fumées (0.5.12) : chaque joueur efface chez lui avant d'être blessé, le serveur à chaque tick", function()
    local s, c = mp()
    local shouse, chouse = Building.make({}), Building.make({})
    c:square(5, 5, 0, { building = chouse })
    c:square(7, 5, 0, { building = chouse })
    local sp, cp = s.players[1], c.players[1]
    sp._building, cp._building = shouse, chouse
    local g = dropCore(s, 5, 5, { building = shouse })
    g._plug = true
    s.env.ISActivateGenerator.complete({ generator = g, activate = true, character = sp })
    check(shouse._toxic == false, "serveur : fumées non effacées à l'allumage")
    pump(s)
    check(#generators(c) == 1 and generators(c)[1]._on == true, "préparation : coeur allumé chez le joueur")
    for h = 1, 2 do
        hourTick(s, g, 1, 0)
        chouse._toxic = true                       -- paquet du serveur (IsoBuilding.setToxic -> sendToxicBuilding)
        check(not hurtFrame(c, cp), "heure pleine " .. h .. " : joueur blessé par les fumées du coeur")
        check(chouse._toxic == false, "heure pleine " .. h .. " : drapeau gardé chez le joueur")
        check(#NET.toServer == 0, "le joueur envoie quelque chose au serveur")
        s:fire("OnTick", 0)
        check(shouse._toxic == false, "heure pleine " .. h .. " : serveur, drapeau gardé après le tick")
    end
    -- vrai générateur : ses fumées restent chez le joueur et sur le serveur
    local v = addGenerator(s, s:square(7, 5, 0, { building = shouse }), s.manager.named.appliances_misc_01_0, { _fuel = 5, _plug = true })
    for _, cl in ipairs(CLIENTS) do
        table.insert(cl.inbox, { kind = "addGen", x = 7, y = 5, z = 0, id = v._uid, spriteId = v._sprite._id, fuel = 5, cond = 100, on = false, plug = true })
    end
    v:setActivated(true)
    pump(s)
    chouse._toxic = true
    check(hurtFrame(c, cp) and chouse._toxic == true, "joueur : fumées d'un vrai générateur effacées")
    s:fire("OnTick", 0)
    check(shouse._toxic == true, "serveur : fumées d'un vrai générateur effacées")
    ok()
end)

case("option CoreEnabled désactivée : le coeur redevient un générateur ordinaire", function()
    local p = solo({ sandbox = { CoreEnabled = false } })
    local house = Building.make({})
    local g = dropCore(p, 5, 5, { building = house })
    g._plug = true; g:setActivated(true)
    g._fuel = 4
    p:fire("EveryTenMinutes"); p:fire("EveryOneMinute")
    check(g._fuel == 4 and house._toxic == true, "option désactivée : le serveur garde quand même le coeur")
    p.players[1]._building = house
    p.env.KnoxVisitor.Core.loadedCores()        -- coeurs connus quand même (commande de debug « service »)
    check(hurtFrame(p, p.players[1]) and house._toxic == true, "option désactivée : fumées du coeur effacées quand même")
    house._toxic = false
    check(fullHour(p, g, p.players[1]) and house._toxic == true, "option désactivée : heure pleine sans fumées (masque)")
    local menu = newMenu()
    p.env.ISWorldObjectContextMenu.onAddFuelGenerator({}, nil, g, 0, menu)
    check(#menu._options == 1, "option désactivée : « Ajouter du carburant » doit revenir")
    check(p.env.ISGeneratorInfoWindow.getRichText(g, true):find("VANILLA") ~= nil, "option désactivée : fenêtre vanilla attendue")
    ok()
end)

case("ramasser (0.7.3) : un coeur même si le jeu a d'abord fait tourner une partie sans le mod", function()
    local s = mp()
    local g = dropCore(s, 8, 8)
    local v = addGenerator(s, s:square(9, 8, 0), s.manager.named.appliances_misc_01_0, { _fuel = 5 })
    -- la liste « tuile -> objet » du jeu, faite pendant la partie sans le mod et jamais refaite
    s._s2t = { appliances_misc_01_0 = "Base.Generator" }
    check(g:getGeneratorItemType() == "Base.Generator", "banc : la liste du jeu devrait ignorer le coeur")
    local pl = s.players[1]
    local real = s.env.instanceItem
    s.env.ISTakeGenerator.complete({ generator = g, character = pl })
    check(#pl._inv._items == 1 and pl._inv._items[1]._type == "KnoxVisitor.VisitorCore",
        "coeur ramassé après une partie sans le mod : " .. tostring(pl._inv._items[1] and pl._inv._items[1]._type))
    check(pl._inv._items[1]._md.fuel == 10.0, "coeur rendu sans sa charge")
    check(s.env.instanceItem == real, "instanceItem pas remis en place")
    -- un générateur du jeu reste un générateur du jeu
    s.env.ISTakeGenerator.complete({ generator = v, character = pl })
    check(pl._inv._items[2]._type == "Base.Generator", "générateur du jeu changé en coeur")
    -- le jeu échoue en route : l'erreur passe et rien ne reste détourné
    local g2 = dropCore(s, 12, 8)
    local okTake = pcall(s.env.ISTakeGenerator.complete, { generator = g2, character = nil })
    check(not okTake and s.env.instanceItem == real, "erreur du ramassage : instanceItem reste détourné")
    ok()
end)

case("ramasser (0.7.3) : raté en route ou fini par deux joueurs", function()
    local s = mp()
    local pl = s.players[1]
    -- l'action casse en route (autre mod) : le coeur est encore posé ; un feu l'enlève ensuite, il doit revenir
    local g = dropCore(s, 8, 8)
    local okTake = pcall(s.env.ISTakeGenerator.complete, { generator = g, character = nil })
    check(not okTake, "erreur du ramassage avalée")
    check(#generators(s, CORE_SPRITE) == 1, "banc : le coeur devrait être encore posé")
    removeObject(s, g)
    s:fire("EveryTenMinutes")
    check(#generators(s, CORE_SPRITE) == 1, "coeur brûlé après un ramassage raté : perdu")
    -- deux joueurs le ramassent en même temps : un seul coeur
    g = generators(s, CORE_SPRITE)[1]
    s.env.ISTakeGenerator.complete({ generator = g, character = pl })
    local again = s.env.ISTakeGenerator.complete({ generator = g, character = pl })
    check(#pl._inv._items == 1 and again == false, "coeur ramassé deux fois : " .. #pl._inv._items .. " dans le sac")
    ok()
end)

case("ramasser : rend un coeur, pas de retour fantôme", function()
    local s, c = mp()
    local g = dropCore(s, 8, 8)
    local pl = s.players[1]
    s.env.ISTakeGenerator.complete({ generator = g, character = pl })
    check(#pl._inv._items == 1 and pl._inv._items[1]._type == "KnoxVisitor.VisitorCore", "ramassage : coeur attendu dans l'inventaire")
    check(#generators(s, CORE_SPRITE) == 0, "coeur toujours posé")
    local pend = s.global.KnoxVisitor_Core and s.global.KnoxVisitor_Core.pending
    check(pend == nil or #pend == 0, "coeur ramassé noté comme détruit")
    s:fire("EveryTenMinutes")
    check(#generators(s, CORE_SPRITE) == 0, "coeur ramassé reposé par le serveur")
    -- reposé : redevient un coeur plein
    local sq = s:square(9, 9, 0)
    local g2 = addWorldItem(s, sq, pl._inv._items[1])
    check(s.env.KnoxVisitor.Core.isCore(g2) and g2._fuel == 10.0, "coeur reposé : plein attendu")
    ok()
end)

case("feu : le coeur revient sur sa case quand le feu est éteint", function()
    local s, c = mp()
    local g, sq = dropCore(s, 8, 8)
    g._plug = true; g:setActivated(true)
    -- IsoGridSquare.BurnWalls : éteint, puis enlevé (événement avant le retrait)
    g._on = false
    removeObject(s, g)
    local fire = Fire.make({ _proc = s, _sq = sq, _md = {} })
    table.insert(sq._objects, fire)
    check(#generators(s, CORE_SPRITE) == 0, "préparation : coeur enlevé")
    s:fire("EveryTenMinutes")
    check(#generators(s, CORE_SPRITE) == 0, "coeur reposé dans le feu")
    for i, o in ipairs(sq._objects) do if o == fire then table.remove(sq._objects, i) end end
    check(s.env.KnoxVisitor.Core.restorePending() == 1, "un coeur à reposer attendu")
    local back = generators(s, CORE_SPRITE)
    check(#back == 1 and back[1]._sq == sq, "coeur non reposé sur sa case après le feu")
    check(back[1]._fuel == 10.0 and back[1]._on == false and back[1]._plug == false, "coeur reposé : plein, éteint, débranché")
    check(#s.global.KnoxVisitor_Core.pending == 0, "retour du coeur non effacé de la liste")
    s:fire("EveryTenMinutes")
    check(#generators(s, CORE_SPRITE) == 1, "coeur reposé deux fois")
    pump(s)
    check(#generators(c, CORE_SPRITE) == 1, "joueur : coeur reposé non reçu")
    -- case non chargée : on attend
    local g3 = dropCore(s, 40, 40)
    removeObject(s, g3)
    s.squares[key(40, 40, 0)] = nil
    s:fire("EveryTenMinutes")
    check(#s.global.KnoxVisitor_Core.pending == 1, "case non chargée : le retour doit attendre")
    ok()
end)

case("la masse ne casse pas un coeur (action du serveur, curseur du joueur)", function()
    local s, c = mp()
    local g = dropCore(s, 3, 3)
    local v = addGenerator(s, s:square(4, 3, 0), s.manager.named.appliances_misc_01_0)
    check(s.env.ISDestroyStuffAction.isValid({ item = g }) == false, "serveur : la masse casse le coeur")
    check(s.env.ISDestroyStuffAction.isValid({ item = v }) == true, "serveur : la masse ne casse plus rien")
    -- 0.5.1 (audit multijoueur M-3) : le serveur n'appelle que complete()
    check(s.env.ISDestroyStuffAction.complete({ item = g }) == false, "serveur : complete() de la masse casse le coeur")
    check(s.env.ISDestroyStuffAction.complete({ item = v }) == true, "serveur : complete() de la masse ne casse plus rien")
    pump(s)
    local cg = generators(c, CORE_SPRITE)[1]
    check(c.env.ISDestroyCursor.canDestroy({}, cg) == false, "joueur : curseur de la masse sur le coeur")
    check(c.env.ISDestroyCursor.canDestroy({}, v) == true, "joueur : curseur de la masse refuse tout")
    ok()
end)

case("joueur : fenêtre d'infos « énergie sans fin », pas d'option de carburant", function()
    local s, c = mp()
    dropCore(s, 3, 3)
    pump(s)
    local g = generators(c, CORE_SPRITE)[1]
    g._items = { "Fridge (0.08 L/h)" }
    g._on = true
    local W = c.env.ISGeneratorInfoWindow
    local t = W.getRichText(g, true)
    check(t:find("IGUI_KV_CoreEndless", 1, true) and t:find("IGUI_KV_CoreNoFumes", 1, true), "fenêtre : énergie sans fin attendue")
    check(not t:find("VANILLA") and not t:find("Toxic"), "fenêtre : texte vanilla (essence, fumées) pour un coeur")
    check(t:find("Fridge", 1, true), "fenêtre : appareils alimentés absents")
    check(W.getRichText(g, false):find("IGUI_KV_CoreEndless", 1, true), "infobulle du menu : énergie sans fin attendue")
    local win = { panel = Panel.make({}) }
    W.setObject(win, g)
    check(win.panel._name == "<IGUI_KV_CoreName>", "fenêtre : titre du coeur attendu")
    local v = addGenerator(c, c:square(9, 9, 0), c.manager.named.appliances_misc_01_0)
    check(W.getRichText(v, true) == "VANILLA stats", "fenêtre d'un générateur vanilla modifiée")
    W.setObject(win, v)
    check(win.panel._name == "<IGUI_Generator_TypeGas>", "titre d'un générateur vanilla modifié")
    local menu = newMenu()
    c.env.ISWorldObjectContextMenu.onAddFuelGenerator({}, nil, g, 0, menu)
    check(#menu._options == 0, "option « Ajouter du carburant » proposée pour le coeur")
    c.env.ISWorldObjectContextMenu.onAddFuelGenerator({}, nil, v, 0, menu)
    check(#menu._options == 1, "option de carburant d'un générateur vanilla perdue")
    ok()
end)

case("debug : menu réservé, le serveur vérifie et donne un coeur neuf", function()
    -- solo -debug : menu, commande locale, coeur dans l'inventaire
    local p = solo({ debug = true })
    local menu = newMenu()
    p:fire("OnFillWorldObjectContextMenu", 0, menu, {}, false)
    local opt = nil
    -- menu de debug commun du mod (KV_DebugMenu.lua, intégration 0.1.0) : [KV debug] > Visitor's Core > options
    for _, o in ipairs(menu._options) do
        if o.name == "[KV debug]" and o.subMenu then
            for _, so in ipairs(o.subMenu._options) do
                if so.name == "Visitor's Core" and so.subMenu then
                    for _, it in ipairs(so.subMenu._options) do if it.name:find("Spawn") then opt = it end end
                end
            end
        end
    end
    check(opt ~= nil, "solo -debug : option de debug absente")
    opt.onSelect(opt.target, table.unpack(opt.params))
    check(#p.players[1]._inv._items == 0, "le joueur s'est donné le coeur lui-même")
    pumpSolo(p)
    local it = p.players[1]._inv._items[1]
    check(it and it._type == "KnoxVisitor.VisitorCore" and it._md.fuel == 10.0, "solo : coeur neuf attendu dans l'inventaire")
    check(#p.players[1]._said == 1, "solo : réponse non dite")
    -- solo sans -debug : pas de menu ; la commande forcée est refusée
    local q = solo()
    local m2 = newMenu()
    q:fire("OnFillWorldObjectContextMenu", 0, m2, {}, false)
    check(#m2._options == 0, "menu de debug sans -debug")
    q.env.sendClientCommand(q.players[1], "KnoxVisitor", "coreDebug", { action = "spawn" })
    pumpSolo(q)
    check(#q.players[1]._inv._items == 0, "solo sans -debug : commande de debug acceptée")
    -- revue M-5 : serveur lancé en -debug, joueur ordinaire (client modifié) : refusé quand même
    local sd, cd = mp({ serverDebug = true })
    cd.env.sendClientCommand(cd.players[1], "KnoxVisitor", "coreDebug", { action = "spawn" })
    pump(sd)
    check(#sd.players[1]._inv._items == 0, "serveur -debug : coeur donné à un joueur sans droit")
    -- serveur : joueur ordinaire refusé, administrateur (AddItem) accepté, réponse à lui seul
    local s, c = mp()
    c.env.sendClientCommand(c.players[1], "KnoxVisitor", "coreDebug", { action = "spawn" })
    pump(s)
    check(#s.players[1]._inv._items == 0, "serveur : coeur donné sans droit")
    local s2, c2, other = mp({ admin = true, caps = { AddItem = true }, second = true })
    local m3 = newMenu()
    c2:fire("OnFillWorldObjectContextMenu", 0, m3, {}, false)
    check(#m3._options == 1, "administrateur : menu de debug absent")
    c2.env.sendClientCommand(c2.players[1], "KnoxVisitor", "coreDebug", { action = "spawn" })
    pump(s2)
    check(#s2.players[1]._inv._items == 1 and (s2.sentItems or 0) == 1, "serveur : coeur non donné (ou non envoyé)")
    check(#c2.players[1]._said == 1, "administrateur : réponse non reçue")
    check(#other.players[1]._said == 0, "réponse du debug envoyée à un autre joueur")
    -- 0.5.1 : joueur de serveur lancé en -debug sans être administrateur : pas de menu (rien ne s'exécute chez lui)
    local s4, c4 = mp({ clientDebug = true })
    local m4 = newMenu()
    c4:fire("OnFillWorldObjectContextMenu", 0, m4, {}, false)
    check(#m4._options == 0, "joueur -debug sans droit : menu de debug affiché")
    ok()
end)

case("sauvegarde : la tuile est retrouvée par son numéro au redémarrage", function()
    local p = solo()
    local g = dropCore(p, 5, 5)
    local savedId = g._sprite._id
    local q = solo()                               -- nouveau lancement du jeu
    local spr = q.manager:getSprite(savedId)
    check(spr ~= nil and spr._name == CORE_SPRITE, "au rechargement, le numéro sauvé ne donne plus la tuile du coeur")
    ok()
end)

case("Lua du lot : ni next, ni goto, ni math.random, chaînes en ASCII", function()
    for _, f in ipairs(FILES) do
        local src = modFile(f.rel)
        local code = src:gsub("%-%-[^\n]*", "")
        check(not code:find("%f[%w_]next%s*%("), f.rel .. " : next() n'existe pas dans Kahlua")
        check(not code:find("%f[%w_]goto%f[^%w_]"), f.rel .. " : goto n'existe pas dans Kahlua")
        check(not code:find("math%.random"), f.rel .. " : math.random n'existe pas dans Kahlua")
        for s in code:gmatch('"([^"\n]*)"') do
            check(not s:find("[\128-\255]"), f.rel .. " : chaîne non ASCII (le jeu affiche « ? ») : " .. s)
        end
    end
    ok()
end)

---------------------------------------------------------------------------------------------------
-- Lancement
local function runAll(quiet)
    local failures = {}
    for _, c in ipairs(CASES) do
        CURRENT = c.name
        ALL_PROCS = {}
        CLIENTS = {}
        if not quiet then print("== " .. c.name) end
        local okRun, err = pcall(c.f)
        if not okRun then
            local msg = type(err) == "table" and err.msg or tostring(err)
            table.insert(failures, msg)
            if not quiet then
                print("ÉCHEC : " .. msg)
                for _, pr in ipairs(ALL_PROCS) do
                    for i = math.max(1, #pr.logs - 3), #pr.logs do print("    [" .. pr.name .. "] " .. tostring(pr.logs[i])) end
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
        print("test_core : " .. #failures .. " échec(s)")
        os.exit(1)
    end
    print("test_core : " .. n .. " cas OK")
    os.exit(0)
end

local function flipFaces(src)
    local a = src:find("\n%s*Mesh%s+[%w_]+%s*{")
    local b = src:find("MeshMaterialList%s*{", a)
    return src:sub(1, a - 1) .. src:sub(a, b - 1):gsub("3;(%d+),(%d+),(%d+);", "3;%1,%3,%2;") .. src:sub(b)
end

local MUTATIONS = {
    { "server/ ne s'arrête plus chez les joueurs", SERVER, "if isClient() then return end", "" },
    { "numéro de tuile changé", SHARED, "Core.TILE_SET = 512", "Core.TILE_SET = 511" },
    { "numéro de tuile dans la plage du jeu", SHARED, "1048576 + (Core.TILE_FILE - 2)", "(Core.TILE_FILE - 2)" },
    { "tuile créée sans numéro", SHARED, "manager:AddSprite(Core.SPRITE, Core.SPRITE_ID)", "manager:AddSprite(Core.SPRITE)" },
    { "numéro d'une tuile déjà demandée non remis", SHARED, "if spr:getID() ~= Core.SPRITE_ID then IsoSprite.setSpriteID(manager, Core.SPRITE_ID, spr) end", "" },
    { "tuile sans nom", SHARED, "    spr:setName(Core.SPRITE)\n", "" },
    { "valeur du son non déclarée avant la table", SHARED, "Events.OnInitWorld.Add(Core.registerSoundValue)", "" },
    { "valeur du son déclarée sous un autre nom", SHARED, "then values:add(Core.SOUND_PREFIX) end", 'then values:add("KV_CoreX") end' },
    { "tuile créée trop tôt (avant la table)", SHARED, "Events.OnLoadedTileDefinitions.Add(Core.registerTile)", "Events.OnInitWorld.Add(Core.registerTile)" },
    { "pas d'image de secours", SHARED, "    spr:LoadSingleTexture(Core.TILE_TEXTURE)", "    spr:LoadSingleTexture(Core.SPRITE)" },
    { "prepareNew sans essence", SHARED, "    md.fuel = Core.MAX_FUEL\n", "" },
    { "prepareNew accepte tout", SHARED, "if item == nil or item:getFullType() ~= Core.ITEM then return false end", "if item == nil then return false end" },
    { "prepareNew sans l'état", SHARED, "    item:setCondition(item:getConditionMax())\n", "" },
    { "option ignorée", SHARED, 'return Core.sandbox("CoreEnabled", true) ~= false', "return true" },
    { "isCore accepte tous les générateurs", SHARED, "return Core.isCoreSprite(obj:getSprite())", "return true" },
    { "plein non remis", SERVER, "        gen:setFuel(Core.MAX_FUEL)\n        sent = sent + 1\n", "        sent = sent + 1\n" },
    { "plein remis à chaque passage (paquet inutile)", SERVER, "if fuel < Core.MAX_FUEL - Core.FUEL_EPS then", "if true then" },
    { "état non remis", SERVER, "if cond < 100 then", "if false then" },
    { "état remis à chaque passage", SERVER, "if cond < 100 then", "if cond <= 100 then" },
    { "charge non remise à 0", SERVER, "if gen:getTotalPowerUsing() > 0 then gen:setTotalPowerUsing(0) end", "" },
    { "chien de garde absent", SERVER, "            restart = true\n", "" },
    { "0.7.2 allumage noté dix minutes plus tard", SERVER, "        if Core.isCore(gen) then gen:getModData().KV_on = gen:isActivated() == true or nil end\n", "" },
    { "0.7.2 extinction pas notée tout de suite", SERVER, "KV_on = gen:isActivated() == true or nil end", "KV_on = gen:isActivated() == true or gen:getModData().KV_on end" },
    { "chien de garde rallume ce que le joueur éteint", SERVER, "            md.KV_on = nil\n        end", "            restart = gen:isConnected()\n        end" },
    { "chien de garde ignore le branchement", SERVER, "if (fuel <= Core.FUEL_EPS or cond <= 0) and gen:isConnected() then", "if fuel <= Core.FUEL_EPS or cond <= 0 then" },
    { "boucle des 10 minutes non branchée", SERVER, "Events.EveryTenMinutes.Add(Core.everyTenMinutes)", "" },
    { "fumées jamais effacées", SHARED, "    building:setToxic(false)\n", "" },
    { "fumées d'un vrai générateur effacées", SHARED, 'if Core.smokes(o) then', "if false then" },
    { "0.7.2 : vrai générateur sur la case du coeur, fumées perdues", SERVER, " and not smokesOn(sq) then", " then" },
    { "0.7.2 : générateur à rayons pris pour un vrai", SHARED, "o:isActivated() and not Core.isRayGenerator(o)", "o:isActivated()" },
    { "0.7.2 : option « pas de fumées » de Ray Generator ignorée", SHARED, "return not (vars ~= nil and vars.NoFumes == false)", "return true" },
    { "setToxic sans changement", SHARED, "if building == nil or not building:isToxic() then return false end", "if building == nil then return false end" },
    { "fumées : passage par minute non branché", SERVER, "Events.EveryOneMinute.Add(Core.clearFumes)", "" },
    { "0.5.12 : garde du personnage non branchée", SHARED, "Events.OnPlayerUpdate.Add(Core.guardPlayer)", "" },
    { "0.5.12 : garde sans l'option", SHARED, "    if not Core.enabled() then return end\n    Core.clearBuilding", "    Core.clearBuilding" },
    { "0.5.12 : vrai générateur effacé par la garde", SHARED, "if not Core.coreIn(building) or Core.realFumes(building) then return false end",
        "if not Core.coreIn(building) then return false end" },
    { "0.5.12 : fumées effacées sans coeur", SHARED, "if not Core.coreIn(building) or Core.realFumes(building) then return false end",
        "if Core.realFumes(building) then return false end" },
    { "0.5.12 : coeur pas encore connu jamais trouvé", SHARED, "    Core.loadedCores()\n    return knownCoreIn(building)", "    return false" },
    { "0.5.12 : objets relus à chaque image (maison sans coeur)", SHARED,
        "if Core.knownAt ~= nil and now - Core.knownAt < Core.RESCAN_MS then return false end", "" },
    { "0.5.12 : « oui » d'un vrai générateur pas gardé", SHARED, "        Core.fumesUntil[building] = now + Core.RESCAN_MS\n", "" },
    { "0.5.12 : coeur ramassé encore compté", SHARED, "if sq ~= nil and g:getObjectIndex() ~= -1 and g:isActivated()", "if g:isActivated()" },
    { "0.5.12 : tick non branché", SERVER, "Events.OnTick.Add(Core.onTick)", "" },
    { "0.5.12 : tick sans l'option", SERVER, "    if not Core.enabled() then return 0 end\n    return clearAll(Core.known)", "    return clearAll(Core.known)" },
    { "0.5.12 : masque horaire non branché", SERVER, "Events.EveryHours.Add(Core.maskSquares)", "" },
    { "0.5.12 : masque rendu au premier tick", SERVER, "Core.MASK_TICKS = 2", "Core.MASK_TICKS = 1" },
    { "0.5.12 : masque jamais rendu", SERVER, "        if Core.maskLeft == 0 then Core.unmaskSquares() end\n", "" },
    { "0.5.12 : case déjà « extérieur » rendue intérieure", SERVER, "            if not props:has(IsoFlagType.exterior) and", "            if" },
    { "0.5.12 : masque sans l'option", SERVER, "    Core.unmaskSquares()\n    if not Core.enabled() then return 0 end\n", "    Core.unmaskSquares()\n" },
    { "0.5.12 : rallumage sans effacement", SERVER, "        if Core.clearBuilding(sq:getBuilding()) then sent = sent + 1 end", "" },
    { "0.5.12 : allumage non enveloppé", SERVER, "Core.wrapActivateGenerator()\nCore.protect", "Core.protect" },
    { "0.5.12 : coeur allumé non retenu", SERVER, "            Core.remember(gen)\n", "" },
    { "ramassage non marqué", SERVER, "        gen:getModData().KV_taking = true\n", "" },
    { "0.7.3 : coeur rendu selon la liste du jeu", SERVER, "pcall(takeAsCore, original, self)", "pcall(original, self)" },
    { "0.7.3 : ramassage raté, coeur encore marqué", SERVER, "        if gen:getObjectIndex() ~= -1 then gen:getModData().KV_taking = nil end\n", "" },
    { "0.7.3 : erreur du ramassage avalée", SERVER, "if not ok then error(r) end\n        return r", "return r" },
    { "0.7.3 : coeur ramassé par deux joueurs", SERVER, "if gen:getObjectIndex() == -1 then return false end", "" },
    { "0.7.3 : tout générateur rendu en coeur", SERVER, "        if not mine then return original(self) end\n", "" },
    { "0.7.3 : instanceItem pas remis", SERVER, "    instanceItem = real\n", "" },
    { "0.7.3 : erreur du ramassage avalée", SERVER, "    if not ok then error(r) end\n", "" },
    { "0.7.3 : générateur à rayons pas reconnu", SHARED, "not RG.isRayGenerator(obj) then return false end", "true then return false end" },
    { "ramassage : action non enveloppée", SERVER, "Core.wrapTakeGenerator()\nCore", "Core" },
    { "feu : coeur perdu", SERVER, "Events.OnObjectAboutToBeRemoved.Add(Core.onObjectAboutToBeRemoved)", "" },
    { "feu : reposé dans le feu", SERVER, "if sq == nil or burning(sq) then", "if sq == nil then" },
    { "feu : liste jamais vidée", SERVER, "    g.pending = keep\n", "" },
    { "feu : reposé sans préparer", SERVER, "            Core.prepareNew(item)\n            -- tag", "            -- tag" },
    { "masse : action non protégée", SERVER, "Core.protectFromSledgehammer()\nEvents", "Events" },
    { "0.5.1 : complete() de la masse non protégé", SERVER, "            if Core.isCore(self.item) then return false end\n            return originalComplete", "            return originalComplete" },
    { "debug permis à tous (solo sans -debug)", SERVER, "    return getDebug() == true\nend\nCore.debugAllowed", "    return true\nend\nCore.debugAllowed" },
    { "debug : le -debug du serveur suffit (revue M-5)", SERVER, "local function debugAllowed(player)\n    if isServer() then", "local function debugAllowed(player)\n    if getDebug() then return true end\n    if isServer() then" },
    { "debug : droit d'administrateur ignoré", SERVER, "if role ~= nil and role:hasCapability(Capability.AddItem) then return true end", "" },
    { "debug : coeur non préparé", SERVER, "        Core.prepareNew(item)\n        local inv", "        local inv" },
    { "debug : coeur non envoyé au joueur", SERVER, "        sendAddItemToContainer(inv, item)\n", "" },
    { "debug : réponse à tout le monde", SERVER, "sendServerCommand(player, Core.MODULE, Core.DEBUG_REPLY", "sendServerCommand(Core.MODULE, Core.DEBUG_REPLY" },
    { "debug : pas de réponse en solo", SERVER, "        player:Say(text)", "" },
    { "chaîne non ASCII", SERVER, '"KV debug: Visitor\'s Core added to your inventory"', '"KV debug : C\197\147ur ajout\195\169"' },
    { "math.random (absent de Kahlua)", SERVER, "    local keep, n = {}, 0", "    local keep, n = {}, math.random(0)" },
    { "fenêtre : texte vanilla", CLIENT, "if endless(object) then return Client.richText(object, displayStats) end", "" },
    { "fenêtre : titre vanilla", CLIENT, 'if Core.isCore(object) then self.panel:setName(getText("IGUI_KV_CoreName")) end', "" },
    { "fenêtre : appareils oubliés", CLIENT, '            text = text .. "   " .. items:get(i) .. " <LINE> "\n', "" },
    { "option de carburant gardée", CLIENT, "        if endless(generator) then return end\n", "" },
    { "carburant refusé à tous les générateurs", CLIENT, "        if endless(generator) then return end\n", "        if true then return end\n" },
    { "curseur de la masse non protégé", CLIENT, "    Client.protectFromSledgehammer()\nend", "end" },
    { "menu de debug pour tous", DEBUGMENU, "    if isClient() then return isAdmin() end\n    return getDebug()", "    return true" },
    { "0.5.1 : le -debug d'un joueur de serveur suffit", DEBUGMENU, "if isClient() then return isAdmin() end", "if isClient() then return isAdmin() or getDebug() end" },
    { "menu : le joueur se donne le coeur", CLIENT, 'sendClientCommand(player, Core.MODULE, "coreDebug", { action = action })',
        'player:getInventory():AddItem(instanceItem(Core.ITEM))' },
    { "réponse du serveur non dite", CLIENT, "player:Say(args.text)", "local _ = args.text" },
    { "script : type contenant .Generator", SCRIPT, "item VisitorCore", "item GeneratorCore" },
    { "script : sans tag générateur", SCRIPT, "base:heavyitem;base:generator;", "base:heavyitem;" },
    { "script : tuile vanilla partagée", SCRIPT, "WorldObjectSprite = knoxvisitor_core_01_0,", "WorldObjectSprite = appliances_misc_01_0," },
    { "script : SoundRadius 0 (= 20)", SCRIPT, "SoundRadius = 1,", "SoundRadius = 0," },
    { "script : usure normale", SCRIPT, "ConditionLowerChanceOneIn = 1000000,", "ConditionLowerChanceOneIn = 30," },
    { "script : modèle sans undoCoreScale", SCRIPT, "        undoCoreScale = true,\n", "" },
    { "sons : boucle sans loop", SOUNDS, "        loop = true,\n", "" },
    { "sons : bourdonnement trop fort", SOUNDS, "volume = 0.12,", "volume = 1.0," },
    { "sons : mauvais préfixe", SOUNDS, "sound KV_CoreStarting", "sound KVCoreStarting" },
    { "spriteModels : tuile non liée", SPRITEMODELS, "name = knoxvisitor_core_01,", "name = knoxvisitor_core_1," },
    { "spriteModels : modèle sans module", SPRITEMODELS, "modelScript = KnoxVisitor.KV_Core,", "modelScript = KV_Core," },
    { "spriteModels : deux espaces", SPRITEMODELS, "translate = 0.0000 0.0000 0.0000,", "translate = 0.0000  0.0000 0.0000," },
    { "option de partie absente", SANDBOX, "option KnoxVisitor.CoreEnabled", "option KnoxVisitor.CoreOn" },
    { "modèle .x : faces retournées", MODEL_X, nil, flipFaces },
    { "modèle .x : un sommet hors de la case", MODEL_X, "\n  0.", "\n  0.7" },
}

print("== mutations : chaque version cassée doit faire échouer le banc")
local alive = 0
for i, m in ipairs(MUTATIONS) do
    PATCHED = nil
    local src = modFile(m[2])
    local patched = nil
    if type(m[4]) == "function" then patched = m[4](src)
    else
        local a, b = src:find(m[3], 1, true)
        if a then patched = src:sub(1, a - 1) .. m[4] .. src:sub(b + 1) end
    end
    if not patched or patched == src then
        print("  MUTATION " .. i .. " introuvable dans " .. m[2] .. " : " .. m[1])
        alive = alive + 1
    else
        PATCHED = { [m[2]] = patched }
        n = 0
        print = function() end
        local failures = runAll(true)
        print = savedPrint
        if #failures == 0 then
            alive = alive + 1
            print("  SURVIT " .. i .. " : " .. m[1])
        else
            print("  tuée " .. i .. " : " .. m[1] .. "  ->  " .. failures[1]:sub(1, 110))
        end
    end
end
PATCHED = nil
if alive > 0 then
    print("mutations : " .. alive .. " survivante(s)")
    os.exit(1)
end
print("mutations : " .. #MUTATIONS .. " tuées sur " .. #MUTATIONS)
