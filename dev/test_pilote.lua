-- Banc hors jeu du pilote de Knox Visitor 0.3.0 : server/KnoxVisitor/KV_PilotServer.lua et la tenue KV_Pilot de
-- media/clothing/clothing.xml. Repris du banc du prototype de l'étude du pilote (02/12/2026), réduit à la décision du
-- joueur du 02/12/2026 : UN zombie militaire par monde, pas très loin du site du crash, avec un parachute de Knox
-- Parachute (KnoxParachute.Parachute, plié, prêt à servir) dans son inventaire à sa mort.
--
-- Charge les vrais fichiers du mod, en lecture seule :
--   - les fichiers partagés du site (KV_Core, KV_Site, KV_SiteRoutes, KV_SiteLayouts, KV_SitePost, KV_SitePlan,
--     KV_SiteBuildings) et ceux de la soucoupe et des accessoires (KV_SaucerData, KV_Saucer, KV_PropsData, KV_Props),
--     pour calculer les vrais plans des 9 endroits : S, M, et L avec le convoi en véhicules, en accessoire ou sans ;
--   - KV_PilotServer.lua, dans un jeu simulé strict, comme dev/test_site.lua :
--       * un environnement Lua par processus (solo, serveur, joueur), sans next ni math.random (Kahlua) ; son ModData
--         global (celui du serveur est sauvegardé) ; ses événements ;
--       * classes strictes : une méthode que le jeu n'a pas (ou que ce banc n'a pas vérifiée dans le jar avec
--         dev/jdis.py) plante avec son nom ;
--       * en multijoueur, server/ tourne aussi chez un joueur : il doit s'arrêter tout de suite ;
--       * addZombiesInOutfit (forme à 6 arguments, comme KV_SiteServer.lua) crée de vrais zombies là où il tourne :
--         ceux du serveur arrivent chez les joueurs (ZombiePacket), ceux d'un joueur sont des fantômes ; la tenue doit
--         exister pour les deux sexes (sinon le zombie n'est pas habillé : IsoZombie.dressInNamedOutfit @21-50) ;
--       * la mort suit le jeu 42.22.2 : DoZombieInventory (serveur et solo) PUIS OnZombieDead, puis le cadavre reprend
--         l'inventaire et l'envoie aux joueurs (IsoGameCharacter.die @15-56, IsoZombie.onKilled @38-52,
--         IsoDeadBody.<init> @697-702, DeadCharacterPacket.writeCharacterInventory @12) ; chez un joueur, l'événement
--         part aussi, sans DoZombieInventory ; un zombie qui brûle lance OnZombieDead une fois de plus
--         (IsoGameCharacter.ReduceHealthWhenBurning @229-251) : le banc essaie l'événement en plus avant et après
--         DoZombieInventory ;
--       * la réserve de la population garde la tenue, pas la ModData (ZombiePopulationManager.removeChunkFromWorld
--         @275-297, PersistentOutfits.applyOutfit @64-70) : le zombie revient comme un nouvel objet ;
--       * 0.4.0 : le pilote passe par KnoxVisitor.Dress.spawn (server/KnoxVisitor/KV_Dress.lua) ; addZombiesInOutfit
--         suit l'ordre du jeu : création, OnZombieCreate, fiche de la réserve (registerZombie : la tenue de ce
--         moment), sexe, habillage ; la fiche peut servir au retour de la réserve (partie enregistrée pendant qu'il
--         était réel) ; W.asyncClothes : ses vêtements arrivent quelques ticks plus tard (nu jusque-là, comme
--         IsoZombie.dressInNamedOutfit @51-67) ; à sa mort, DoZombieInventory (@22-33) ne rhabille qu'un zombie dont la
--         tenue n'est pas encore posée ;
--       * ItemContainer.AddItem d'un objet que le jeu ne connaît pas (Knox Parachute absent) : noté comme une faute.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_pilote.lua [dossier media du mod]               tous les cas
--   lua dev/test_pilote.lua [dossier media du mod] --mutations   chaque version cassée doit faire échouer le banc
--   lua dev/test_pilote.lua --mutation=N                         la mutation N seule, avec ses échecs

local MEDIA = "mod/Contents/mods/KnoxVisitor/42/media"
local RUN_MUT = false
local ONLY = nil            -- --mutation=N : seulement la mutation N, avec ses échecs (mise au point)
for _, a in ipairs(arg) do
    if a:match("^%-%-mutation=%d+$") then RUN_MUT = true; ONLY = tonumber(a:match("%d+"))
    elseif a == "--mutations" then RUN_MUT = true
    elseif a:sub(1, 2) ~= "--" then MEDIA = a end
end
MEDIA = MEDIA:gsub("/$", "")
local GAME = (os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media"
-- Knox Parachute, dépôt voisin (lecture seule, contrôle facultatif du nom de l'objet)
local KP_ITEMS_FILE = MEDIA .. "/../../../../../../../KnoxParachute/mod/Contents/mods/KnoxParachute/42/media/scripts/KnoxParachute/KP_Items.txt"
local KP_MODINFO = MEDIA .. "/../../../../../../../KnoxParachute/mod/Contents/mods/KnoxParachute/42/mod.info"

local function readFile(p)
    local f = io.open(p, "rb"); if not f then return nil end
    local s = f:read("a"); f:close(); return s
end

local FAILS, CHECKS, QUIET = 0, 0, false
local function check(cond, msg)
    CHECKS = CHECKS + 1
    if not cond then
        FAILS = FAILS + 1
        if not QUIET then print("  ECHEC : " .. msg) end
    end
    return cond
end
local function say(fmt, ...) if not QUIET then print(string.format(fmt, ...)) end end

---------------------------------------------------------------------------------------------------
-- Sources (les mutations remplacent un morceau du texte de SRC.server ou de SRC.clothing)
local SHARED = MEDIA .. "/lua/shared/KnoxVisitor/"
local SERVER = MEDIA .. "/lua/server/KnoxVisitor/"
local SRC = {
    server = readFile(SERVER .. "KV_PilotServer.lua"),
    clothing = readFile(MEDIA .. "/clothing/clothing.xml"),
}
assert(SRC.server and SRC.clothing, "KV_PilotServer.lua ou clothing.xml introuvable dans " .. MEDIA)
local SITE_FILES = { "KV_Core", "KV_Site", "KV_SiteRoutes", "KV_SiteLayouts", "KV_SitePost", "KV_SitePlan",
                     "KV_SiteBuildings" }
local MOD_FILES = {}     -- « KnoxVisitor/Nom » -> source (partagés et serveur)
for _, f in ipairs(SITE_FILES) do MOD_FILES["KnoxVisitor/" .. f] = assert(readFile(SHARED .. f .. ".lua"), f) end
for _, f in ipairs({ "KV_SaucerData", "KV_Saucer", "KV_PropsData", "KV_Props", "KV_Dress" }) do
    MOD_FILES["KnoxVisitor/" .. f] = assert(readFile(SERVER .. f .. ".lua"), f)
end
local SITE_SERVER_SRC = assert(readFile(SERVER .. "KV_SiteServer.lua"), "KV_SiteServer.lua")

-- Données du jeu installé (s'il est là) : GUID des vêtements (fileGuidTable.xml), tenues du jeu et leurs GUID.
local GAME_GUIDS, GAME_OUTFITS, GAME_OUTFIT_GUIDS = nil, nil, nil
do
    local ft = readFile(GAME .. "/fileGuidTable.xml")
    if ft then
        GAME_GUIDS = {}
        for path, guid in ft:gmatch("<path>([^<]+)</path>%s*<guid>([^<]+)</guid>") do
            GAME_GUIDS[guid] = path:match("([^/]+)%.xml$") or path
        end
    end
    local cx = readFile(GAME .. "/clothing/clothing.xml")
    if cx then
        GAME_OUTFITS, GAME_OUTFIT_GUIDS = {}, {}
        for n in cx:gmatch("<m_Name>([^<]+)</m_Name>") do GAME_OUTFITS[n] = true end
        for g in cx:gmatch("<m_Guid>([^<]+)</m_Guid>") do GAME_OUTFIT_GUIDS[g] = true end
    end
end

-- Les tenues du mod : MOD_OUTFITS[nom] = { Male = corps, Female = corps } (relu à chaque passage : mutations).
local function parseOutfits(xml)
    local out = {}
    for sex, body in xml:gmatch("<m_(%a+)Outfits>(.-)</m_%a+Outfits>") do
        local name = body:match("<m_Name>([^<]+)</m_Name>")
        if name then out[name] = out[name] or {}; out[name][sex] = body end
    end
    return out
end
local MOD_OUTFITS = {}

---------------------------------------------------------------------------------------------------
-- Classes strictes du jeu simulé (seulement les appels vérifiés dans le jeu 42.22.2).
local function Class(name, parent)
    local c = { name = name, methods = {}, parent = parent }
    c.mt = { __index = function(o, k)
        if type(k) == "string" and k:sub(1, 1) == "_" then return nil end   -- champ interne du banc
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
local function list(t) return ArrayList.make({ _t = t }) end

local Sprite = Class("IsoSprite")
function Sprite.methods:getName() return self._name end

local IsoObject = Class("IsoObject")
function IsoObject.methods:getSprite() return self._sprite end
local IsoTree = Class("IsoTree", IsoObject)

-- IsoGridSquare : getModData, hasModData, getFloor, isOutside, getRoom, isWaterSquare, getObjects,
-- getVehicleContainer (vérifiés dans IsoGridSquare.class)
local Square = Class("IsoGridSquare")
function Square.methods:getX() return self._x end
function Square.methods:getY() return self._y end
function Square.methods:getZ() return 0 end
function Square.methods:getModData() return self._md end
function Square.methods:hasModData()
    for _ in pairs(self._md) do return true end        -- le jeu : table non vide
    return false
end
function Square.methods:getFloor() return self._floor end
function Square.methods:isOutside() return self._outside end
function Square.methods:getRoom() return self._room end
function Square.methods:isWaterSquare() return self._water == true end
function Square.methods:getObjects() return list(self._objs) end
function Square.methods:getVehicleContainer() return self._vehicle end

local Item = Class("InventoryItem")
function Item.methods:getFullType() return self._t end

local Container = Class("ItemContainer")
function Container.methods:containsTypeRecurse(t)
    for _, it in ipairs(self._items) do if it._t == t then return true end end
    return false
end
function Container.methods:AddItem(t)
    local P = self._proc
    if type(t) ~= "string" then P.fault("AddItem(type) attendu") return nil end
    if not P.knownItem(t) then
        table.insert(P.unknownItems, t)                -- le jeu ne crée rien (objet inconnu)
        return nil
    end
    local it = Item.make({ _t = t })
    table.insert(self._items, it)
    return it
end

local Zombie = Class("IsoZombie")
function Zombie.methods:getInventory() return self._inv end
-- 0.4.0 : la tenue comme le jeu 42.22.2 (voir dev/test_site.lua) : _id = numéro de tenue (nom, sexe, graine) ;
-- _visual = getOutfitName (nil : nu) ; _outfit = nom de la tenue du numéro ; _record = fiche de la réserve.
-- 0.5.6 : le numéro comme le jeu (PersistentOutfits.initOutfit, pickOutfitMale/Female) : place de la tenue dans la liste
-- du monde (une par nom, la même pour les deux sexes) x 65536 + graine ; une femme a le bit 31, donc un int Java négatif.
local OUTFIT_PLACE, OUTFIT_PLACES, OUTFIT_SEED = {}, 40, 0
local OUTFIT_OF = {}        -- numéro -> { name, female }
local function outfitSexOk(name, female)
    local mo = MOD_OUTFITS[name]
    if mo then return (female and mo.Female or (not female) and mo.Male) ~= nil end
    return GAME_OUTFITS == nil or GAME_OUTFITS[name] == true
end
local function pickOutfitId(name, female)
    if not outfitSexOk(name, female) then return 0 end
    if not OUTFIT_PLACE[name] then OUTFIT_PLACES = OUTFIT_PLACES + 1; OUTFIT_PLACE[name] = OUTFIT_PLACES end
    OUTFIT_SEED = OUTFIT_SEED % 32767 + 1
    local id = OUTFIT_PLACE[name] * 65536 + OUTFIT_SEED
    if female then id = id - 2147483648 end
    OUTFIT_OF[id] = { name = name, female = female }
    return id
end
function Zombie.methods:getOutfitName() return self._visual end
function Zombie.methods:getPersistentOutfitID() return self._id or 0 end
function Zombie.methods:isFemale() return self._female == true end
function Zombie.methods:setFemaleEtc(b)
    if type(b) ~= "boolean" then error("setFemaleEtc(vrai ou faux)", 2) end
    self._female = b
end
function Zombie.methods:dressInPersistentOutfit(name)
    if type(name) ~= "string" then error("dressInPersistentOutfit(nom)", 2) end
    self:dressInPersistentOutfitID(pickOutfitId(name, self._female == true))
end
function Zombie.methods:dressInPersistentOutfitID(id)
    if math.type(id) ~= "integer" then error("dressInPersistentOutfitID(numéro)", 2) end
    self._id, self._init, self._visual = id, true, nil
    local o = OUTFIT_OF[id]
    self._outfit = o and o.name or nil
    if not o then return end
    self._female = o.female
    local P = self._proc
    if P and P.W.asyncClothes and (P.tick or 0) < (P.clothesAt or 0) then return end   -- vêtements pas encore là
    self._visual = o.name
end
function Zombie.methods:resetModelNextFrame() self._resets = (self._resets or 0) + 1 end

local SM = Class("ScriptManager")
function SM.methods:FindItem(t)
    if type(t) ~= "string" then error("FindItem(nom) attendu", 2) end
    self._proc.findItemCalls = self._proc.findItemCalls + 1
    return self._proc.knownItem(t) and {} or nil
end

local KP_TYPES = { ["KnoxParachute.Parachute"] = true, ["KnoxParachute.ParachuteDeployed"] = true,
                   ["KnoxParachute.ParachuteUsed"] = true }

---------------------------------------------------------------------------------------------------
-- Le monde simulé : la carte du serveur (ou du solo), ses zombies, les joueurs connectés.
local GRASS = "blends_natural_01_16"
local function newWorld()
    local W = { squares = {}, zombies = {}, box = nil, clients = {}, spawnCalls = 0, spawnArgs = nil, lookups = 0 }
    function W.loaded(x, y)
        local b = W.box
        return b == nil or (x >= b[1] and x <= b[3] and y >= b[2] and y <= b[4])
    end
    -- kind : grass (défaut), road, water, roofless (pièce sans toit, dehors), indoor (sous un toit, sans pièce), nofloor
    function W.square(x, y, kind)
        kind = kind or "grass"
        local floorName = ({ road = "blends_street_01_80", water = "blends_natural_02_0" })[kind] or GRASS
        local sq = Square.make({ _x = x, _y = y, _objs = {}, _md = {}, _outside = kind ~= "indoor",
                                 _room = (kind == "roofless") and { room = true } or nil, _water = kind == "water" })
        if kind ~= "nofloor" then
            sq._floor = IsoObject.make({ _sprite = Sprite.make({ _name = floorName }) })
            table.insert(sq._objs, sq._floor)
        end
        W.squares[x .. "," .. y] = sq
        return sq
    end
    function W.at(x, y) return W.squares[x .. "," .. y] end
    function W.add(x, y, sprite, cls)
        local sq = W.at(x, y)
        local o = (cls or IsoObject).make({ _sprite = Sprite.make({ _name = sprite }) })
        table.insert(sq._objs, o)
        return o
    end
    function W.fill(cx, cy, r, kindAt)
        for y = cy - r, cy + r do
            for x = cx - r, cx + r do W.square(x, y, kindAt and kindAt(x, y) or "grass") end
        end
    end
    function W.marked()
        local n = 0
        for _, sq in pairs(W.squares) do if sq._md.KV_pilot then n = n + 1 end end
        return n
    end
    return W
end

-- Ce que porte un zombie de ces tenues à sa mort (DoZombieInventory : WornItems.setFromItemVisuals).
local WORN = {
    KV_Pilot = { "Base.Boilersuit_Flying", "Base.Shoes_Black", "Base.Hat_SPHhelmet", "Base.Necklace_DogTag_Male",
                 "Base.Belt", "Base.Socks_Heavy" },
    KV_ArmyCombat = { "Base.Hat_Army", "Base.Vest_BulletArmy", "Base.Trousers_CamoGreen", "Base.Shoes_ArmyBoots" },
    AirCrew = { "Base.Boilersuit_Flying", "Base.Shoes_Black", "Base.Belt" },
}

---------------------------------------------------------------------------------------------------
-- Un processus : solo, serveur ou joueur.
local KNOWN_EVENTS = { EveryOneMinute = true, EveryTenMinutes = true, OnZombieDead = true, OnTick = true,
                       OnZombieCreate = true,      -- 0.4.0 : VirtualZombieManager.createRealZombieAlways @39-44
                       OnInitGlobalModData = true, LoadGridsquare = true, OnClientCommand = true,
                       OnServerCommand = true }

local function newProcess(kind, W, opts)
    opts = opts or {}
    local P = { kind = kind, W = W, handlers = {}, moddata = opts.moddata or {}, logs = {}, ghosts = {}, inbox = {},
                unknownItems = {}, faults = {}, loaded = {}, kp = opts.kp == true, findItemCalls = 0, hours = 100,
                zombies = {} }
    function P.fault(msg) table.insert(P.faults, msg) end
    function P.knownItem(t)
        if KP_TYPES[t] then return P.kp end
        return t:sub(1, 5) == "Base."
    end
    local env = {}
    for _, k in ipairs({ "type", "tonumber", "tostring", "pairs", "ipairs", "select", "error", "assert", "pcall",
                         "setmetatable", "getmetatable", "rawget", "rawset" }) do env[k] = _G[k] end
    env.unpack = table.unpack
    env.string = { sub = string.sub, format = string.format, find = string.find, match = string.match,
                   gsub = string.gsub, len = string.len, lower = string.lower, upper = string.upper,
                   rep = string.rep, byte = string.byte, char = string.char, gmatch = string.gmatch }
    env.table = { insert = table.insert, concat = table.concat, sort = table.sort, remove = table.remove }
    env.math = {}
    for k, v in pairs(math) do env.math[k] = v end
    env.math.random, env.math.randomseed = nil, nil               -- absents de Kahlua
    env.math.atan2 = function(y, x) return math.atan(y, x) end    -- Kahlua l'a (le plan du cratère s'en sert)
    env._G = env
    env.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
        table.insert(P.logs, table.concat(t, " "))
    end
    env.isClient = function() return kind == "client" end
    env.isServer = function() return kind == "server" end
    env.instanceof = function(o, name) return instanceOf(o, name) end
    P.seed = 4242
    function P.rand(n)
        P.seed = (P.seed * 1103515245 + 12345) % 2147483648
        return math.floor(P.seed / 2147483648 * n)
    end
    env.ZombRand = function(n) return P.rand(n) end
    -- 0.5.6 : IsoZombie.new(nil), un objet zombie jamais posé dans le monde (KV_Dress.lua, D.outfitNumbers)
    if not opts.noIsoZombie then
        env.IsoZombie = { new = function(cell)
            if cell ~= nil then P.fault("IsoZombie.new(nil) attendu") end
            P.newZombies = (P.newZombies or 0) + 1
            return Zombie.make({ _id = 0, _female = false, _md = {} })
        end }
    end
    env.Events = setmetatable({}, { __index = function(t, k)
        if not KNOWN_EVENTS[k] then error("événement inconnu du banc : " .. tostring(k), 2) end
        local e = { Add = function(f) P.handlers[k] = P.handlers[k] or {}; table.insert(P.handlers[k], f) end,
                    Remove = function() end }
        rawset(t, k, e)
        return e
    end })
    env.ModData = {
        getOrCreate = function(k) P.moddata[k] = P.moddata[k] or {}; return P.moddata[k] end,
        exists = function(k) return P.moddata[k] ~= nil end,
        get = function(k) return P.moddata[k] end,
    }
    env.getGameTime = function() return { getWorldAgeHours = function() return P.hours end } end
    env.getTimestampMs = function() return (P.tick or 0) * 375 end          -- 0.7.3 : 3,75 s par minute de jeu
    env.getScriptManager = function() return SM.make({ _proc = P }) end
    env.getCell = function()
        return { getGridSquare = function(_, x, y, z)
            if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
                error("getGridSquare(x, y, z) attendu", 2)
            end
            if kind == "client" then return nil end              -- le banc ne donne pas de carte aux joueurs
            W.lookups = W.lookups + 1
            if z ~= 0 or not W.loaded(x, y) then return nil end
            return W.squares[x .. "," .. y]
        end }
    end
    -- 0.7.1 : Résistance des zombies du bac à sable (getSandboxOptions) et ZombRandFloat, sur un hasard à part (les
    -- tirages de ZombRand du banc ne bougent pas). Le banc joue « Résistants » (1) : santé du jeu de 3,5 à 3,8.
    env.getSandboxOptions = function()
        return { getOptionByName = function(_, name)
            if name ~= "ZombieLore.Toughness" then P.fault("option de bac à sable inattendue : " .. tostring(name)) return nil end
            return { getValue = function() return 1 end }
        end }
    end
    P.fseed = 777
    env.ZombRandFloat = function(a, b)
        P.fseed = (P.fseed * 1103515245 + 12345) % 2147483648
        return a + (b - a) * (P.fseed / 2147483648)
    end
    -- addZombiesInOutfit : 0.7.1, la forme longue (x, y, z, nombre, tenue, femmes %, rampant, sur le ventre, faux mort,
    -- à terre, invulnérable, assis, santé) ; la forme à 6 arguments donnait toujours 1,0 de santé
    env.addZombiesInOutfit = function(...)
        local n = select("#", ...)
        local x, y, z, count, outfit, female = ...
        local health = select(13, ...)
        local ok = n == 13 and type(x) == "number" and type(y) == "number" and type(z) == "number"
            and type(count) == "number" and count >= 1 and type(outfit) == "string" and type(female) == "number"
            and female >= 0 and female <= 100 and type(health) == "number"
        for i = 7, 12 do if select(i, ...) ~= false then ok = false end end
        if not ok then
            P.fault("addZombiesInOutfit(x, y, z, nombre, tenue, femmes %, 6 x false, santé) attendu")
            error("addZombiesInOutfit : arguments", 2)
        end
        -- 0.7.1 : la santé que le jeu donne à ses zombies en « Résistants », pas 1,0
        if health < 3.5 or health > 3.8 then P.fault(string.format("santé %.2f : pas celle du jeu en Résistants (3,5 à 3,8)", health)) end
        W.healths = W.healths or {}
        table.insert(W.healths, health)
        local mo = MOD_OUTFITS[outfit]
        if not (mo or (GAME_OUTFITS and GAME_OUTFITS[outfit])) then P.fault("tenue inconnue : " .. outfit) end
        if mo and not (mo.Male and mo.Female) then
            P.fault("tenue " .. outfit .. " sans les deux sexes : un zombie de l'autre sexe ne serait pas habillé")
        end
        -- 0.4.0 : le sexe est tiré par KnoxVisitor.Dress.spawn et passé tel quel : 0 ou 100 %
        if female ~= 0 and female ~= 100 then P.fault("addZombiesInOutfit : femmes " .. female .. " %, pas le sexe tiré par le mod (0 ou 100)") end
        W.spawnCalls = W.spawnCalls + 1
        W.spawnArgs = { x = x, y = y, z = z, count = count, outfit = outfit, female = female }
        if W.asyncClothes and P.clothesAt == nil then P.clothesAt = (P.tick or 0) + 5 end
        local made = {}
        for _ = 1, count do
            -- l'ordre du jeu : création (tenue 0), OnZombieCreate, fiche de la réserve, sexe, habillage
            local zb = Zombie.make({ _proc = P, _id = 0, _female = P.rand(2) == 0, _x = x, _y = y, _md = {} })
            zb._inv = Container.make({ _items = {}, _proc = P })
            P.fire("OnZombieCreate", zb)
            zb._record = zb._id
            zb._female = P.rand(100) < female
            zb:dressInPersistentOutfit(outfit)
            table.insert(made, zb)
            if kind == "client" then
                table.insert(P.ghosts, zb)                   -- fantôme : lui seul le voit
            else
                table.insert(W.zombies, zb)
                if kind == "server" then
                    for _, cl in ipairs(W.clients) do
                        table.insert(cl.inbox, { kind = "zombie", outfit = zb._outfit, x = x, y = y })
                    end
                end
            end
        end
        if P.spawnHook then P.spawnHook() end
        return list(made)
    end
    local function req(name)
        if P.loaded[name] then return end
        local src = MOD_FILES[name]
        if not src then return end                           -- fichiers du jeu : rien à faire ici
        P.loaded[name] = true
        local fn, err = load(src, "=" .. name, "t", env)
        if not fn then error(err) end
        fn()
    end
    env.require = req
    P.env = env
    function P.loadSite()
        for _, f in ipairs(SITE_FILES) do req("KnoxVisitor/" .. f) end
    end
    function P.loadPilot()
        local fn, err = load(SRC.server, "=KV_PilotServer.lua", "t", env)
        if not fn then error(err) end
        fn()
    end
    function P.fire(name, ...)
        for _, f in ipairs(P.handlers[name] or {}) do f(...) end
    end
    function P.minutes(n)
        for _ = 1, n do
            for _ = 1, 10 do P.tick = (P.tick or 0) + 1; P.fire("OnTick") end   -- 0.4.0 : 10 ticks par minute
            P.hours = P.hours + 1 / 60
            P.fire("EveryOneMinute")
        end
    end
    function P.handlerCount()
        local c = 0
        for _, l in pairs(P.handlers) do c = c + #l end
        return c
    end
    function P.logCount(pat)
        local n = 0
        for _, l in ipairs(P.logs) do if l:find(pat) then n = n + 1 end end
        return n
    end
    function P.logged(pat) return P.logCount(pat) > 0 end
    return P
end

-- La mort d'un zombie, dans l'ordre du jeu. order : "normal" ; "burn" (OnZombieDead en plus AVANT DoZombieInventory) ;
-- "burnLate" (en plus APRÈS). Rend le contenu du cadavre (liste de types).
local function doZombieInventory(zb)
    -- IsoZombie.DoZombieInventory @22-33 : habillé selon son numéro seulement si sa tenue n'est pas encore posée
    if zb._visual == nil and not zb._init and (zb._id or 0) ~= 0 then zb._visual = zb._outfit end
    zb._inv._items = {}                                      -- ItemContainer.removeAllItems (@36-40)
    for _, t in ipairs(WORN[zb._visual or ""] or {}) do table.insert(zb._inv._items, Item.make({ _t = t })) end
end
local function kill(P, zb, order)
    if order == "burn" then P.fire("OnZombieDead", zb) end
    if P.kind ~= "client" then doZombieInventory(zb) end
    P.fire("OnZombieDead", zb)
    if order == "burnLate" then P.fire("OnZombieDead", zb) end
    local corpse = {}
    for _, it in ipairs(zb._inv._items) do table.insert(corpse, it._t) end
    for i, z in ipairs(P.W.zombies) do if z == zb then table.remove(P.W.zombies, i); break end end
    if P.kind == "server" then
        for _, cl in ipairs(P.W.clients) do
            local copy = {}
            for _, t in ipairs(corpse) do table.insert(copy, t) end
            table.insert(cl.inbox, { kind = "corpse", items = copy })
        end
    end
    return corpse
end
local function count(listOfTypes, t)
    local n = 0
    for _, x in ipairs(listOfTypes) do if x == t then n = n + 1 end end
    return n
end

-- Un zombie qui revient de la réserve de la population : un nouvel objet, même tenue, ModData vide.
-- how = "save" (0.4.0) : revenu avec sa fiche (partie enregistrée pendant qu'il était réel, ⏳ code natif) ; sinon avec
-- sa tenue du moment (déchargement du morceau : removeChunkFromWorld @277). Tenue 0 : habillé au hasard (civil).
local function fromReserve(P, zb, how)
    for i, z in ipairs(P.W.zombies) do if z == zb then table.remove(P.W.zombies, i); break end end
    local id = (how == "save") and zb._record or zb._id
    local o = OUTFIT_OF[id or 0]
    local name = o and o.name or "Generic01"
    local nz = Zombie.make({ _outfit = name, _visual = name, _id = id, _female = o and o.female, _x = zb._x, _y = zb._y, _md = {} })
    nz._inv = Container.make({ _items = {}, _proc = P })
    table.insert(P.W.zombies, nz)
    return nz
end

---------------------------------------------------------------------------------------------------
-- Les vrais plans du site (calculés une fois : ils ne dépendent pas du pilote).
local PLANS = {}            -- { spot, size, convoy, plan }
local PLAN_BY = {}          -- PLAN_BY[spot .. size] = plan (L : convoi en véhicules, comme une nouvelle partie)
local SITE_INFO = {}
do
    local W = newWorld()
    local P = newProcess("solo", W)
    P.loadSite()
    local env = P.env
    local okS = pcall(function()
        env.require("KnoxVisitor/KV_Props")
        env.require("KnoxVisitor/KV_Saucer")
    end)
    local KV = env.KnoxVisitor
    local Site, Plan = KV.Site, KV.Site.Plan
    SITE_INFO.saucer = okS and KV.Saucer ~= nil and KV.Props ~= nil
    SITE_INFO.halfL = Site.LAYOUTS.L.half
    SITE_INFO.armyFemale = Plan.ZOMBIE.ArmyCamoGreen.female
    SITE_INFO.spots = Site.SPOTS
    for _, s in ipairs(Site.SPOTS) do
        for _, size in ipairs({ "S", "M", "L" }) do
            local modes = (size == "L") and { "vehicles", "props", "none" } or { "none" }
            for _, mode in ipairs(modes) do
                local plan = Plan.build(s.id, size, Plan.DEFAULT_ZOMBIES[size], {
                    saucer = SITE_INFO.saucer and KV.Saucer or nil, post = size == "L", postZombies = 60,
                    props = SITE_INFO.saucer and KV.Props or nil, convoy = mode })
                table.insert(PLANS, { spot = s.id, size = size, convoy = mode, plan = plan })
                if mode == "vehicles" or size ~= "L" then PLAN_BY[s.id .. size] = plan end
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- Un processus avec le site et le pilote, et un site (ModData global) commencé ou non.
local function pilotProcess(kind, W, opts)
    opts = opts or {}
    local P = newProcess(kind, W, opts)
    P.loadSite()
    P.loadPilot()
    local KV = P.env.KnoxVisitor
    local Site = KV.Site
    local spot, size = opts.spot or "B", opts.size or "L"
    -- KV_SiteServer.lua vient après KV_PilotServer.lua (ordre alphabétique) : le pilote ne doit pas en avoir besoin au
    -- chargement. S.data = ModData.getOrCreate(Site.MODDATA) ; S.plan() = le plan de l'endroit et de la taille.
    Site.server = {
        data = function() return P.env.ModData.getOrCreate(Site.MODDATA or "KnoxVisitor_Site") end,
        plan = function() return opts.plan or PLAN_BY[spot .. size] end,
    }
    if opts.started ~= nil then
        local d = Site.server.data()
        d.spot, d.size = spot, size
        d.started = opts.started
    end
    return P, KV
end

-- Remplit la carte autour de la fenêtre de l'endroit (toutes les cases de la fenêtre et 3 autour).
local function fillZone(W, zone, kindAt)
    W.fill(zone.x, zone.y, zone.half + 3, kindAt)
end

-- La première case « ok » de la fenêtre dans l'ordre attendu (calcul indépendant du code testé : distance au carré,
-- puis y, puis x).
local function expectedFirst(zone, okAt)
    local best = nil
    for dy = -zone.half, zone.half do
        for dx = -zone.half, zone.half do
            if okAt(zone.x + dx, zone.y + dy) then
                local k = { dx * dx + dy * dy, dy, dx }
                if not best or k[1] < best[1] or (k[1] == best[1] and (k[2] < best[2] or (k[2] == best[2] and k[3] < best[3]))) then
                    best = k
                end
            end
        end
    end
    return best and { x = zone.x + best[3], y = zone.y + best[2] } or nil
end

---------------------------------------------------------------------------------------------------
local function run()
    FAILS, CHECKS = 0, 0
    MOD_OUTFITS = parseOutfits(SRC.clothing)

    -------------------------------------------------------------------------------- 0. le fichier chez un joueur
    say("== 0. multijoueur : server/ s'arrête tout de suite chez un joueur")
    do
        local W = newWorld()
        local C = newProcess("client", W, { kp = true })
        C.loadSite()
        C.loadPilot()
        check(C.handlerCount() == 0, "joueur : aucun événement inscrit (" .. C.handlerCount() .. ")")
        check(C.env.KnoxVisitor.Site.Pilot == nil, "joueur : rien de défini")
        C.minutes(3)
        check(#C.ghosts == 0 and W.spawnCalls == 0, "joueur : aucun zombie créé chez lui")
    end

    -------------------------------------------------------------------------------- 1. les fenêtres des 9 endroits
    say("== 1. la fenêtre aux 9 endroits, contre les vrais plans (S, M ; L avec le convoi en véhicules, en accessoire ou sans)")
    local zones, info = {}, {}
    do
        local W = newWorld()
        local P, KV = pilotProcess("solo", W, { kp = true })
        local Pilot, Plan = KV.Site.Pilot, KV.Site.Plan
        check(Pilot ~= nil and type(Pilot.zone) == "function", "KnoxVisitor.Site.Pilot.zone existe")
        if not Pilot then return FAILS end
        check(#SITE_INFO.spots == 9, "9 endroits")
        for _, s in ipairs(SITE_INFO.spots) do
            local z = Pilot.zone(s.id)
            zones[s.id] = z
            check(z ~= nil and z.half == 6, s.id .. " : fenêtre de 13 x 13 cases")
        end
        for _, e in ipairs(PLANS) do
            local z, plan = zones[e.spot], e.plan
            local tag = e.spot .. e.size .. (e.size == "L" and ("/" .. e.convoy) or "")
            check(plan ~= nil, tag .. " : plan")
            if z and plan then
                local inPlan, inL = 0, 0
                local m = 3
                for y = z.y - z.half - m, z.y + z.half + m do
                    for x = z.x - z.half - m, z.x + z.half + m do
                        if plan.squares[x .. "," .. y] then inPlan = inPlan + 1 end
                        if math.max(math.abs(x - plan.x), math.abs(y - plan.y)) <= SITE_INFO.halfL then inL = inL + 1 end
                    end
                end
                check(inPlan == 0, string.format("%s : la fenêtre (+3 cases) touche %d cases du plan", tag, inPlan))
                check(inL == 0, string.format("%s : la fenêtre (+3 cases) touche %d cases de l'emprise L", tag, inL))
                -- de l'autre côté de l'entrée (la piste et le poste sont devant l'entrée)
                local ex, ey = Plan.rot(plan.side, 0, 1)
                check((z.x - plan.x) * ex + (z.y - plan.y) * ey < 0, tag .. " : fenêtre du côté opposé à l'entrée")
                -- pas très loin : chaque case de la fenêtre à 27 cases au moins et 60 au plus du centre du site, en
                -- cases de déplacement (le plus grand des deux écarts) ; distance à vol d'oiseau pour le rapport
                local cmin, cmax, dmin, dmax = 1e9, 0, 1e9, 0
                for y = z.y - z.half, z.y + z.half do
                    for x = z.x - z.half, z.x + z.half do
                        local c = math.max(math.abs(x - plan.x), math.abs(y - plan.y))
                        local dd = math.sqrt((x - plan.x) ^ 2 + (y - plan.y) ^ 2)
                        cmin = math.min(cmin, c); cmax = math.max(cmax, c)
                        dmin = math.min(dmin, dd); dmax = math.max(dmax, dd)
                    end
                end
                check(cmin >= 27 and cmax <= 60, string.format("%s : fenêtre à %d-%d cases du centre (27-60)", tag, cmin, cmax))
                if e.size == "L" and e.convoy == "vehicles" then
                    info[e.spot] = { side = plan.side, cx = z.x - plan.x, cy = z.y - plan.y, dmin = dmin, dmax = dmax,
                                     cmin = cmin, cmax = cmax, zx = z.x, zy = z.y }
                end
            end
        end
        say("   %d plans contrôlés (soucoupe en morceaux : %s)", #PLANS, tostring(SITE_INFO.saucer))
        for _, s in ipairs(SITE_INFO.spots) do
            local i = info[s.id]
            if i then
                say("   %s (entrée %s) : fenêtre centrée en %d,%d, soit (%+d, %+d) du centre du site L ; cases à %d-%d cases (déplacement), %.1f-%.1f à vol d'oiseau",
                    s.id, i.side, i.zx, i.zy, i.cx, i.cy, i.cmin, i.cmax, i.dmin, i.dmax)
            end
        end
        -- la spirale : 169 cases, chacune une fois, du centre vers les bords ; à distance égale, par y puis x
        local sp = Pilot.SPIRAL
        check(type(sp) == "table" and #sp == 169, "spirale : 169 cases")
        local seen, okOrder = {}, true
        for i, o in ipairs(sp) do
            local k = o[1] .. "," .. o[2]
            if seen[k] or math.abs(o[1]) > 6 or math.abs(o[2]) > 6 then okOrder = false end
            seen[k] = true
            if i > 1 then
                local a, b = sp[i - 1], o
                local da, db = a[1] ^ 2 + a[2] ^ 2, b[1] ^ 2 + b[2] ^ 2
                if da > db or (da == db and (a[2] > b[2] or (a[2] == b[2] and a[1] >= b[1]))) then okOrder = false end
            end
        end
        check(okOrder, "spirale : du centre vers les bords, sans doublon, ordre fixe")
        check(sp[1][1] == 0 and sp[1][2] == 0 and sp[2][1] == 0 and sp[2][2] == -1 and sp[3][1] == -1 and sp[3][2] == 0,
            "spirale : (0, 0), (0, -1), (-1, 0) ...")
    end

    -------------------------------------------------------------------------------- 2. le choix de la case
    say("== 2. le choix de la case : spirale, refus (arbre, rocher, clôture, pièce, toit, eau, route, sans sol, site, plan, véhicule)")
    do
        local zone = { x = 5000, y = 5000, z = 0, half = 6 }
        local function setup()
            local W = newWorld()
            W.fill(zone.x, zone.y, 9)
            local P, KV = pilotProcess("solo", W, { kp = true })
            return W, P, KV.Site.Pilot
        end
        -- chaque refus, seul, sur la case du centre : la case suivante de la spirale est prise
        local refusals = {
            { "arbre", function(W, x, y) W.add(x, y, "e_americanholly_1_3", IsoTree) end },
            { "arbre de la carte", function(W, x, y) W.add(x, y, "vegetation_trees_01_8", IsoTree) end },
            { "rocher", function(W, x, y) W.add(x, y, "boulders_0") end },
            { "minerai", function(W, x, y) W.add(x, y, "crafting_ore_01_2") end },
            { "clôture", function(W, x, y) W.add(x, y, "fencing_01_88") end },
            { "pièce sans toit", function(W, x, y) W.square(x, y, "roofless") end },
            { "sous un toit", function(W, x, y) W.square(x, y, "indoor") end },
            { "eau", function(W, x, y) W.square(x, y, "water") end },
            { "route", function(W, x, y) W.square(x, y, "road") end },
            { "sans sol", function(W, x, y) W.square(x, y, "nofloor") end },
            { "case du site", function(W, x, y) W.at(x, y)._md.KV_sq = 1 end },
            { "véhicule", function(W, x, y) W.at(x, y)._vehicle = { vehicle = true } end },
        }
        for _, r in ipairs(refusals) do
            local W, P, Pilot = setup()
            r[2](W, zone.x, zone.y)
            local a, why = Pilot.choose(zone, Pilot.look, nil)
            check(a and a.x == zone.x and a.y == zone.y - 1, r[1] .. " : refusé, case suivante de la spirale prise (" ..
                tostring(a and (a.x .. "," .. a.y) or why) .. ")")
            check(#P.faults == 0, r[1] .. " : aucune faute (" .. table.concat(P.faults, " ; ") .. ")")
        end
        -- cases du plan du site : jamais prises
        do
            local W, P, Pilot = setup()
            local a = Pilot.choose(zone, Pilot.look, { [zone.x .. "," .. zone.y] = { x = zone.x, y = zone.y } })
            check(a and a.x == zone.x and a.y == zone.y - 1, "case du plan du site : refusée")
        end
        -- végétation basse seulement : la case convient
        do
            local W, P, Pilot = setup()
            for _, spr in ipairs({ "f_bushes_1_3", "blends_grassoverlays_01_8", "d_generic_1_20", "d_plants_1_5",
                                   "vegetation_groundcover_01_3", "e_newgrass_1_12", "d_floorleaves_1_2" }) do
                W.add(zone.x, zone.y, spr)
            end
            local a = Pilot.choose(zone, Pilot.look, nil)
            check(a and a.x == zone.x and a.y == zone.y, "herbe, buissons, plantes, feuilles, branches : la case convient")
        end
        -- refus cumulés : la k-ième case de la spirale
        do
            local W, P, Pilot = setup()
            local blockers = { "boulders_0", "fencing_01_88" }
            local blocked = {}
            local okAll = true
            for k = 1, 12 do
                local o = Pilot.SPIRAL[k]
                local x, y = zone.x + o[1], zone.y + o[2]
                if k % 3 == 0 then W.add(x, y, "e_redmapleJUMBO_1_0", IsoTree) else W.add(x, y, blockers[k % 2 + 1]) end
                blocked[x .. "," .. y] = true
                local a = Pilot.choose(zone, Pilot.look, nil)
                local e = expectedFirst(zone, function(xx, yy) return not blocked[xx .. "," .. yy] end)
                if not (a and e and a.x == e.x and a.y == e.y) then okAll = false end
            end
            check(okAll, "12 refus cumulés : chaque fois la première case libre dans l'ordre (distance, y, x)")
            local a = Pilot.choose(zone, Pilot.look, nil)
            check(a and a.x == zone.x and a.y == zone.y + 2, "après 12 refus : la 13e case, (0, +2) (" ..
                tostring(a and ((a.x - zone.x) .. "," .. (a.y - zone.y))) .. ")")
        end
        -- une case de la fenêtre pas chargée : on attend
        do
            local W, P, Pilot = setup()
            W.box = { zone.x - 9, zone.y - 9, zone.x + 5, zone.y + 9 }      -- la colonne x + 6 manque
            local a, why = Pilot.choose(zone, Pilot.look, nil)
            check(a == nil and why == "wait", "fenêtre pas toute chargée : attendre (" .. tostring(why) .. ")")
            W.box = nil
            check(Pilot.choose(zone, Pilot.look, nil) ~= nil, "fenêtre chargée : une case")
            -- une case marquée par le pilote (déjà venu) : rien
            W.at(zone.x + 6, zone.y + 6)._md.KV_pilot = true
            local b, why2 = Pilot.choose(zone, Pilot.look, nil)
            check(b == nil and why2 == "ours", "case marquée dans la fenêtre : déjà fait (" .. tostring(why2) .. ")")
        end
        -- aucune case ne convient
        do
            local W = newWorld()
            W.fill(zone.x, zone.y, 9, function() return "road" end)
            local P, KV = pilotProcess("solo", W, { kp = true })
            local a, why = KV.Site.Pilot.choose(zone, KV.Site.Pilot.look, nil)
            check(a == nil and why == "none", "aucune case : « none » (" .. tostring(why) .. ")")
        end
    end

    -------------------------------------------------------------------------------- 3. le serveur crée le pilote, une fois
    say("== 3. création par le serveur (et en solo) : après le début du site, une seule fois, jamais recréé")
    local zB = zones.B
    for _, kind in ipairs({ "solo", "server" }) do
        local W = newWorld()
        fillZone(W, zB)
        W.add(zB.x, zB.y, "e_americanholly_1_3", IsoTree)                -- un arbre au centre : la case (0, -1)
        local P, KV = pilotProcess(kind, W, { kp = true, started = false })
        local d = KV.Site.server.data()
        P.minutes(3)
        check(d.pilot == nil and W.spawnCalls == 0, kind .. " : rien avant le début du site")
        d.started = true
        P.minutes(1)
        check(W.spawnCalls == 1 and #W.zombies == 1, kind .. " : un zombie dès la minute suivante (" .. W.spawnCalls .. ")")
        local a = W.spawnArgs or {}
        check(a.outfit == "KV_Pilot" and a.count == 1 and a.z == 0, kind .. " : un zombie en tenue KV_Pilot")
        check(KV.Site.Pilot.FEMALE_CHANCE == SITE_INFO.armyFemale and (a.female == 0 or a.female == 100),
            string.format("%s : femmes %s %% comme les soldats KV_ArmyCombat (%s), sexe tiré par le mod (appel : %s)",
            kind, tostring(KV.Site.Pilot.FEMALE_CHANCE), tostring(SITE_INFO.armyFemale), tostring(a.female)))
        local zb0 = W.zombies[1]
        check(zb0 and zb0._record == zb0._id and zb0._outfit == "KV_Pilot" and zb0:getOutfitName() == "KV_Pilot",
            kind .. " : habillé avant sa fiche de réserve (0.4.0, KV_Dress.lua) : fiche = tenue KV_Pilot")
        check(a.x == zB.x and a.y == zB.y - 1, kind .. " : sur la première case libre de la spirale")
        check(d.pilot and d.pilot.done and d.pilot.x == a.x and d.pilot.y == a.y and d.pilot.made == 1,
            kind .. " : noté dans le ModData global du site")
        local sq = W.at(a.x or 0, a.y or 0)
        check(sq and sq._md.KV_pilot == true and W.marked() == 1, kind .. " : la case du pilote est marquée")
        check(P.logged("pilot at"), kind .. " : ligne du journal")
        -- encore des minutes
        P.minutes(5)
        check(W.spawnCalls == 1 and d.pilot.x == a.x and not d.pilot.recovered, kind .. " : toujours un seul, rien de refait")
        -- redémarrage (même ModData global, enregistré)
        local P2 = pilotProcess(kind, W, { kp = true, moddata = P.moddata })
        P2.minutes(3)
        check(W.spawnCalls == 1, kind .. " : redémarrage : toujours un seul")
        -- le pilote a disparu (supprimé, ou parti) : jamais recréé
        W.zombies = {}
        P2.minutes(3)
        check(W.spawnCalls == 1, kind .. " : pilote disparu : jamais recréé")
        -- arrêt brutal : ModData global perdu (le site retrouve son endroit et sa marque KV_sq)
        local P3, KV3 = pilotProcess(kind, W, { kp = true, started = true })
        P3.minutes(3)
        local d3 = KV3.Site.server.data()
        check(W.spawnCalls == 1 and d3.pilot and d3.pilot.recovered, kind .. " : ModData global perdu : case marquée, rien de refait")
        check(P3.logged("already in the world"), kind .. " : arrêt brutal : ligne du journal")
        check(#P.faults + #P2.faults + #P3.faults == 0, kind .. " : aucune faute")
    end
    -- une erreur juste après la création du zombie : pas de second pilote
    do
        local W = newWorld()
        fillZone(W, zB)
        local P, KV = pilotProcess("server", W, { kp = true, started = true })
        P.spawnHook = function() error("panne simulée après la création") end
        local okE = pcall(P.minutes, 1)
        check(okE, "erreur : rattrapée par le pilote (le jeu n'en voit rien)")
        P.spawnHook = nil
        P.minutes(3)
        check(W.spawnCalls == 1 and #W.zombies == 1, "erreur après la création : un seul pilote (" .. W.spawnCalls .. ")")
        local d = KV.Site.server.data()
        check(d.pilot and d.pilot.x == W.spawnArgs.x and d.pilot.y == W.spawnArgs.y and not d.pilot.recovered,
            "erreur après la création : la place du pilote était notée AVANT")
        check(P.logCount("error") == 1, "erreur : écrite une fois dans le journal (" .. P.logCount("error") .. ")")
        local P2 = pilotProcess("server", W, { kp = true, moddata = P.moddata })
        P2.minutes(2)
        check(W.spawnCalls == 1, "erreur puis redémarrage : un seul pilote")
    end
    -- fenêtre pas chargée : attendre, à peu de frais ; puis le pilote quand tout est chargé
    do
        local W = newWorld()
        fillZone(W, zB)
        W.box = { 0, 0, 1, 1 }                                         -- rien de chargé près du site
        local P, KV = pilotProcess("server", W, { kp = true, started = true })
        P.minutes(5)
        check(W.spawnCalls == 0 and KV.Site.server.data().pilot == nil, "fenêtre loin des joueurs : rien, on attend")
        check(W.lookups <= 5, "fenêtre loin des joueurs : une case regardée par minute au plus (" .. W.lookups .. ")")
        W.box = { zB.x - 9, zB.y - 9, zB.x + 9, zB.y + 5 }             -- le bas de la fenêtre manque
        P.minutes(3)
        check(W.spawnCalls == 0, "fenêtre en partie chargée : on attend")
        W.box = nil
        P.minutes(1)
        check(W.spawnCalls == 1, "fenêtre chargée : le pilote")
    end
    -- aucune case : renoncer, une ligne dans le journal, plus rien ensuite
    do
        local W = newWorld()
        fillZone(W, zB, function() return "road" end)
        local P, KV = pilotProcess("server", W, { kp = true, started = true })
        P.minutes(1)
        local d = KV.Site.server.data()
        check(W.spawnCalls == 0 and d.pilot and d.pilot.none, "aucune case : pas de pilote, noté")
        check(P.logged("no free square"), "aucune case : ligne du journal")
        local before = W.lookups
        P.minutes(10)
        check(W.lookups == before, "aucune case : plus rien regardé ensuite")
    end
    -- cases du plan dans la fenêtre (un plan qui déborderait) : jamais prises
    do
        local W = newWorld()
        fillZone(W, zB)
        local squares = {}
        for y = zB.y - 6, zB.y + 6 do for x = zB.x - 6, zB.x + 1 do squares[x .. "," .. y] = { x = x, y = y } end end
        local P = pilotProcess("server", W, { kp = true, started = true, plan = { squares = squares } })
        P.minutes(1)
        local a = W.spawnArgs or {}
        check(W.spawnCalls == 1 and a.x == zB.x + 2 and a.y == zB.y, "plan du site dans la fenêtre : case hors du plan (" ..
            tostring(a.x and ((a.x - zB.x) .. "," .. (a.y - zB.y))) .. ")")
    end

    -------------------------------------------------------------------------------- 4. Knox Parachute absent, puis ajouté
    say("== 4. sans Knox Parachute : pas de pilote ; Knox Parachute ajouté à la partie : le pilote vient")
    do
        local W = newWorld()
        fillZone(W, zB)
        local P, KV = pilotProcess("server", W, { kp = false, started = true })
        P.minutes(10)
        local d = KV.Site.server.data()
        check(W.spawnCalls == 0 and d.pilot == nil and W.marked() == 0, "sans KP : aucun zombie, rien de noté, aucune marque")
        check(W.lookups == 0, "sans KP : aucune case regardée (" .. W.lookups .. ")")
        check(P.findItemCalls <= 10, "sans KP : un seul contrôle par minute (" .. P.findItemCalls .. ")")
        check(#P.unknownItems == 0, "sans KP : aucun objet inconnu demandé")
        -- nouvelle session avec Knox Parachute (même monde, même ModData global)
        local P2 = pilotProcess("server", W, { kp = true, moddata = P.moddata })
        P2.minutes(1)
        check(W.spawnCalls == 1 and #W.zombies == 1, "KP ajouté plus tard : le pilote vient")
    end

    -------------------------------------------------------------------------------- 5. la mort
    say("== 5. à sa mort : UN parachute plié de Knox Parachute (aussi s'il brûle) ; rien pour les autres")
    for _, kind in ipairs({ "solo", "server" }) do
        for _, order in ipairs({ "normal", "burn", "burnLate" }) do
            local W = newWorld()
            fillZone(W, zB)
            local P = pilotProcess(kind, W, { kp = true, started = true })
            P.minutes(1)
            local zb = W.zombies[1]
            if check(zb ~= nil, kind .. "/" .. order .. " : pilote créé") then
                local corpse = kill(P, zb, order)
                local tag = kind .. "/" .. order
                check(count(corpse, "KnoxParachute.Parachute") == 1, tag .. " : un parachute plié sur le cadavre (" ..
                    count(corpse, "KnoxParachute.Parachute") .. ")")
                check(count(corpse, "KnoxParachute.ParachuteUsed") == 0 and count(corpse, "KnoxParachute.ParachuteDeployed") == 0,
                    tag .. " : ni parachute à replier, ni parachute ouvert")
                check(count(corpse, "Base.Boilersuit_Flying") == 1 and count(corpse, "Base.Hat_SPHhelmet") == 1,
                    tag .. " : la combinaison et le casque restent")
                check(#P.unknownItems == 0 and #P.faults == 0, tag .. " : aucune faute")
            end
        end
    end
    -- 0.4.0 : né nu (vêtements pas encore chargés) : rhabillé avec le même numéro, reconnu à sa mort ; revenu de la
    -- réserve par sa fiche (partie enregistrée pendant qu'il était réel) : toujours un pilote
    for _, kind in ipairs({ "solo", "server" }) do
        local W = newWorld()
        fillZone(W, zB)
        W.asyncClothes = true
        local P = pilotProcess(kind, W, { kp = true, started = true })
        P.minutes(1)
        local zb = W.zombies[1]
        if check(zb ~= nil, kind .. " : pilote créé (vêtements en retard)") then
            check(zb:getOutfitName() == nil, kind .. " : né nu (vêtements pas encore chargés)")
            P.minutes(6)
            check(zb:getOutfitName() == "KV_Pilot" and (zb._resets or 0) >= 1, kind .. " : rhabillé en KV_Pilot (resetModelNextFrame)")
            check(P.logged("dress: ") and P.logged("1 re%-dressed"), kind .. " : ligne « dress » du journal")
            check(zb._record == zb._id, kind .. " : fiche de la réserve = sa tenue")
            local back = fromReserve(P, zb, "save")
            local corpse = kill(P, back, "normal")
            check(count(corpse, "KnoxParachute.Parachute") == 1, kind .. " : revenu par sa fiche : reconnu, un parachute")
            check(#P.faults == 0, kind .. " : aucune faute (vêtements en retard)")
        end
    end
    -- revenu de la réserve de la population (nouvel objet, ModData perdue) : reconnu à sa tenue
    do
        local W = newWorld()
        fillZone(W, zB)
        local P = pilotProcess("server", W, { kp = true, started = true })
        P.minutes(1)
        local back = fromReserve(P, W.zombies[1])
        local corpse = kill(P, back, "normal")
        check(count(corpse, "KnoxParachute.Parachute") == 1, "revenu de la réserve : reconnu à sa tenue, un parachute")
    end
    -- les autres zombies : rien
    do
        local W = newWorld()
        local P = pilotProcess("server", W, { kp = true, started = false })
        for _, outfit in ipairs({ "KV_ArmyCombat", "AirCrew", false }) do
            local zb = Zombie.make({ _outfit = outfit or nil, _visual = outfit or nil, _md = {} })
            zb._inv = Container.make({ _items = {}, _proc = P })
            local corpse = kill(P, zb, "burn")
            check(count(corpse, "KnoxParachute.Parachute") == 0, tostring(outfit or "sans tenue") .. " : pas de parachute")
        end
        check(#P.unknownItems == 0, "autres zombies : rien demandé au jeu")
    end
    -- 0.5.6 (trouvé par pz-modkit 0.4.2) : le pilote reconnu au NUMÉRO de sa tenue. Un objet zombie réutilisé par le jeu
    -- garde le nom de tenue de l'ancien zombie (IsoZombie.resetForReuse ne vide pas le HumanVisual) ; un habillage en
    -- attente de vêtements laisse le nom vide (DoZombieInventory @15-33 rhabille par le numéro au moment de la mort).
    do
        local W = newWorld()
        local P = pilotProcess("server", W, { kp = true, started = false })
        local other = Zombie.make({ _proc = P, _female = false, _md = {} })
        other._inv = Container.make({ _items = {}, _proc = P })
        other:dressInPersistentOutfit("Generic01")
        other._visual = "KV_Pilot"                          -- le nom de l'ancien zombie de cet objet
        check(count(kill(P, other, "normal"), "KnoxParachute.Parachute") == 0,
            "objet réutilisé, nom KV_Pilot périmé, numéro d'une autre tenue : pas de parachute")
        for _, female in ipairs({ false, true }) do
            local pz = Zombie.make({ _proc = P, _female = female, _md = {} })
            pz._inv = Container.make({ _items = {}, _proc = P })
            pz:dressInPersistentOutfit("KV_Pilot")
            pz._visual = nil                                -- vêtements en attente : nom vide
            check((pz._id < 0) == female, "numéro négatif pour une femme (bit 31)")
            check(count(kill(P, pz, "normal"), "KnoxParachute.Parachute") == 1,
                (female and "pilote femme" or "pilote homme") .. " au nom vide : reconnu à son numéro, un parachute")
        end
        check(P.newZombies == 1, "numéros des tenues calculés une fois (IsoZombie.new : " .. tostring(P.newZombies) .. ")")
        check(P.logged("outfit numbers: KV_Pilot"), "une ligne au journal avec le numéro du pilote")
        -- sans IsoZombie.new (numéros inconnus) : reconnu à son nom, comme avant la 0.5.6
        local P2 = pilotProcess("server", newWorld(), { kp = true, started = false, noIsoZombie = true })
        local named = Zombie.make({ _proc = P2, _female = false, _md = {} })
        named._inv = Container.make({ _items = {}, _proc = P2 })
        named:dressInPersistentOutfit("KV_Pilot")
        check(count(kill(P2, named, "normal"), "KnoxParachute.Parachute") == 1, "sans IsoZombie.new : reconnu à son nom")
    end
    -- Knox Parachute absent à sa mort (retiré de la partie après la création) : rien, aucun objet inconnu demandé
    do
        local W = newWorld()
        fillZone(W, zB)
        local P = pilotProcess("server", W, { kp = true, started = true })
        P.minutes(1)
        local P2 = pilotProcess("server", W, { kp = false, moddata = P.moddata })
        local corpse = kill(P2, W.zombies[1], "burn")
        check(count(corpse, "KnoxParachute.Parachute") == 0 and #P2.unknownItems == 0,
            "KP absent à sa mort : pas de parachute, aucun objet inconnu demandé")
        check(count(corpse, "Base.Boilersuit_Flying") == 1, "KP absent à sa mort : le cadavre garde ses vêtements")
    end

    -------------------------------------------------------------------------------- 6. multijoueur
    say("== 6. multijoueur : un serveur et 2 joueurs")
    do
        local W = newWorld()
        fillZone(W, zB)
        local S = pilotProcess("server", W, { kp = true, started = true })
        local C1 = newProcess("client", W, { kp = true }); C1.loadSite(); C1.loadPilot()
        local C2 = newProcess("client", W, { kp = true }); C2.loadSite(); C2.loadPilot()
        W.clients = { C1, C2 }
        S.minutes(1)
        C1.minutes(1); C2.minutes(1)
        local function got(C, k)
            local n, last = 0, nil
            for _, m in ipairs(C.inbox) do if m.kind == k then n = n + 1; last = m end end
            return n, last
        end
        local n1, m1 = got(C1, "zombie")
        local n2 = got(C2, "zombie")
        check(n1 == 1 and n2 == 1 and m1.outfit == "KV_Pilot", "les 2 joueurs reçoivent le même pilote (ZombiePacket)")
        check(#C1.ghosts == 0 and #C2.ghosts == 0 and W.spawnCalls == 1, "aucun zombie créé chez un joueur")
        -- la mort : le serveur décide ; chez le joueur, l'événement part aussi sur sa copie (sans DoZombieInventory)
        local copy = Zombie.make({ _outfit = "KV_Pilot", _visual = "KV_Pilot", _md = {} }); copy._inv = Container.make({ _items = {}, _proc = C1 })
        local corpse = kill(S, W.zombies[1], "normal")
        C1.fire("OnZombieDead", copy)
        check(#copy._inv._items == 0, "joueur : sa copie du zombie ne reçoit rien (le cadavre vient du serveur)")
        local c1, cm1 = got(C1, "corpse")
        local c2, cm2 = got(C2, "corpse")
        check(c1 == 1 and c2 == 1 and count(cm1.items, "KnoxParachute.Parachute") == 1 and
              count(cm2.items, "KnoxParachute.Parachute") == 1, "les 2 joueurs voient un parachute sur le cadavre")
        check(count(corpse, "KnoxParachute.Parachute") == 1, "serveur : un parachute sur le cadavre")
    end

    -------------------------------------------------------------------------------- 7. la tenue
    say("== 7. la tenue KV_Pilot (media/clothing/clothing.xml) : homme et femme, objets du jeu seulement")
    do
        local o = MOD_OUTFITS.KV_Pilot
        check(o and o.Male and o.Female, "KV_Pilot : homme et femme")
        if o and o.Male and o.Female then
            local gm, gf = o.Male:match("<m_Guid>([^<]+)</m_Guid>"), o.Female:match("<m_Guid>([^<]+)</m_Guid>")
            check(gm and gm == gf, "KV_Pilot : même GUID pour les deux sexes")
            check(gm and gm:match("^%x+%-%x+%-%x+%-%x+%-%x+$") and #gm == 36, "KV_Pilot : GUID bien formé")
            local others = true
            for name, b in pairs(MOD_OUTFITS) do
                for _, body in pairs(b) do
                    if name ~= "KV_Pilot" and body:match("<m_Guid>([^<]+)</m_Guid>") == gm then others = false end
                end
            end
            check(others and not (GAME_OUTFIT_GUIDS and GAME_OUTFIT_GUIDS[gm]), "KV_Pilot : GUID neuf (ni du jeu, ni de KV_ArmyCombat)")
            local function items(body)
                local out = {}
                for blk in body:gmatch("<m_items>(.-)</m_items>") do
                    local first = blk:match("<itemGUID>([^<]+)</itemGUID>")
                    local subs = {}
                    for sb in blk:gmatch("<subItems>(.-)</subItems>") do table.insert(subs, sb:match("<itemGUID>([^<]+)</itemGUID>")) end
                    table.insert(out, { guid = first, prob = tonumber(blk:match("<probability>([^<]+)</probability>")), subs = subs })
                end
                return out
            end
            local ALWAYS = { ["25b7d5d3-c92f-4aaa-8fe7-a8563871621c"] = "Boilersuit_Flying",
                             ["593bea3d-c127-4574-ac1e-2197dc56e486"] = "Shoes_Black",
                             ["28c04952-0f67-45fa-a325-2288b032fe5d"] = "Hat_SPHhelmet",
                             ["86a018e3-8701-4f67-9751-afd478c81f3f"] = "Belt",
                             ["6d9f4838-ed93-449a-9603-4b43e630b5b8"] = "Socks_Heavy" }
            local TAG = { Male = "49c8541a-7929-4752-bac3-4e303c9b9baf", Female = "6881c7a5-b977-49b8-97f0-b9ff4ec4cfc9" }
            local RING, SILVER = "4cbb081e-0e9a-4248-bec1-0aa226e082e1", "e4b3135f-a541-4870-a7b9-2ba6f730bc5c"
            for _, sex in ipairs({ "Male", "Female" }) do
                local list2 = items(o[sex])
                local by = {}
                for _, it in ipairs(list2) do by[it.guid] = it end
                for g, n in pairs(ALWAYS) do
                    check(by[g] and by[g].prob == nil and #by[g].subs == 0, sex .. " : " .. n .. " toujours porté")
                end
                check(by[TAG[sex]] and by[TAG[sex]].prob == nil, sex .. " : plaque d'identité toujours portée")
                if sex == "Male" then
                    check(by[RING] and by[RING].prob == 0.3 and by[RING].subs[1] == SILVER, "Male : alliance 30 % (or ou argent)")
                    check(#list2 == 7, "Male : 7 objets (" .. #list2 .. ")")
                else
                    check(by[RING] == nil and #list2 == 6, "Female : 6 objets, sans alliance (" .. #list2 .. ")")
                end
                local allVanilla, unknown = true, {}
                for g in o[sex]:gmatch("<itemGUID>([^<]+)</itemGUID>") do
                    if GAME_GUIDS and not GAME_GUIDS[g] then allVanilla = false; table.insert(unknown, g) end
                    if g:sub(1, 8) == "3c74ee14" then allVanilla = false; table.insert(unknown, g) end   -- KV_PilotChute du prototype
                end
                check(allVanilla, sex .. " : objets du jeu seulement (" .. table.concat(unknown, ", ") .. ")")
                if GAME_GUIDS then
                    check(GAME_GUIDS["28c04952-0f67-45fa-a325-2288b032fe5d"] == "Hat_SPHhelmet" and
                          GAME_GUIDS[TAG[sex]] == (sex == "Male" and "Necklace_DogTag_Male" or "Necklace_DogTag_Female"),
                          sex .. " : GUID du casque de vol et de la plaque (fileGuidTable.xml du jeu)")
                end
            end
        end
        -- 0.4.0 : le mod a un vêtement à lui, la combinaison NBC de l'armée (clothingItems/KV_HazmatSuitArmy.xml, tenue
        -- KV_HazmatArmy des zombies du site) ; le pilote n'en porte aucun (objets du jeu seulement, contrôlé plus haut)
        -- 0.4.1 : le fichier redéclare aussi, avec le GUID du jeu, chaque vêtement du jeu de nos tenues (sinon la tenue
        -- le saute : voir l'en-tête de fileGuidTable.xml). Ceux-là ne sont pas « à nous ».
        local mg = (readFile(MEDIA .. "/fileGuidTable.xml") or ""):gsub("<!%-%-.-%-%->", "")
        local modClothes, redeclared = {}, {}
        for path, g in mg:gmatch("<path>([^<]+)</path>%s*<guid>([^<]+)</guid>") do
            local name = path:match("([%w_]+)%.xml$")
            local vanilla
            if GAME_GUIDS then vanilla = GAME_GUIDS[g] == name else vanilla = name:sub(1, 3) ~= "KV_" end
            if vanilla then
                redeclared[g] = name
            else
                table.insert(modClothes, name)
                check(not (o and o.Male and (o.Male:find(g, 1, true) or o.Female:find(g, 1, true))),
                    "le pilote ne porte pas le vêtement du mod " .. path)
            end
        end
        check(#modClothes == 1 and modClothes[1] == "KV_HazmatSuitArmy",
            "un seul vêtement à nous, la combinaison NBC de l'armée (0.4.0) : " .. table.concat(modClothes, ", "))
        if o and o.Male and o.Female then
            for _, sex in ipairs({ "Male", "Female" }) do
                for g in o[sex]:gmatch("<itemGUID>([^<]+)</itemGUID>") do
                    check(redeclared[g] ~= nil,
                        sex .. " : le vêtement du jeu " .. g .. " du pilote est redéclaré dans notre fileGuidTable.xml (0.4.1)")
                end
            end
        end
        check(MOD_OUTFITS.KV_ArmyCombat and MOD_OUTFITS.KV_ArmyCombat.Male and MOD_OUTFITS.KV_ArmyCombat.Female,
            "KV_ArmyCombat toujours là (homme et femme)")
    end

    -------------------------------------------------------------------------------- 8. contrat avec le site, Kahlua
    say("== 8. contrat avec KV_SiteServer.lua, Knox Parachute, règles de Kahlua")
    do
        for _, s in ipairs({ "Site.server = S", "S.data = data", "d.started = true", "d.spot = spot.id",
                             "function S.plan()", "ModData.getOrCreate(Site.MODDATA)" }) do
            check(SITE_SERVER_SRC:find(s, 1, true), "KV_SiteServer.lua contient « " .. s .. " »")
        end
        local keysOk = true
        for k, op in pairs(PLAN_BY.BL.squares) do
            if k ~= op.x .. "," .. op.y then keysOk = false; break end
        end
        check(keysOk, "plan.squares : clés « x,y »")
        local kpItems, kpInfo = readFile(KP_ITEMS_FILE), readFile(KP_MODINFO)
        if kpItems and kpInfo then
            check(kpItems:find("module KnoxParachute") and kpItems:find("\n%s*item Parachute%s*\n"),
                "Knox Parachute (dépôt voisin) : l'objet KnoxParachute.Parachute existe")
            check(kpInfo:find("\nid=KnoxParachute"), "Knox Parachute (dépôt voisin) : id KnoxParachute")
        end
        local code = SRC.server:gsub("%-%-[^\n]*", "")
        check(not code:find("next%("), "pas de next()")
        check(not code:find("math%.random"), "pas de math.random")
        check(not code:find("goto"), "pas de goto")
        local ascii = true
        for str in code:gmatch('"([^"\n]*)"') do if str:find("[\128-\255]") then ascii = false end end
        check(ascii, "chaînes ASCII seulement")
        check(SRC.server:find("\nif isClient%(%) then return end\n"),
            "server/ : s'arrête chez un joueur")
    end
    return FAILS
end

---------------------------------------------------------------------------------------------------
local ok0, fails = pcall(run)
if not ok0 then print("ERREUR du banc : " .. tostring(fails)); os.exit(1) end
print(string.format("\ntest_pilote : %d contrôles, %d échecs", CHECKS, fails))
if not RUN_MUT then os.exit(fails == 0 and 0 or 1) end

-- Mutations : chaque version cassée doit faire échouer le banc. { fichier, { { trouver, remplacer }, ... }, nom }
local MUTATIONS = {
    { "server", { { "if isClient() then return end", "" } }, "server/ tourne chez le joueur" },
    { "server", { { "    d.pilot = { done = true, x = spot.x, y = spot.y, z = spot.z, at = getGameTime():getWorldAgeHours() }\n", "" },
                  { "d.pilot.made = n", "d.pilot = { done = true, x = spot.x, y = spot.y, made = n }" } }, "drapeau posé après le zombie" },
    { "server", { { "    sq:getModData().KV_pilot = true\n", "" } }, "case du pilote non marquée" },
    { "server", { { 'if s == "ours" then return nil, "ours" end', "" } }, "case marquée ignorée" },
    { "server", { { 'if s == nil then return nil, "wait" end', "" } }, "fenêtre pas chargée ignorée" },
    { "server", { { "if d.pilot ~= nil or not d.started", "if not d.started" } }, "pilote déjà fait ignoré" },
    { "server", { { "or not d.started or d.spot == nil then return end", "or d.spot == nil then return end" } }, "avant le début du site" },
    { "server", { { "    if not P.kpActive() then return end\n    local zone", "    local zone" } }, "pilote sans Knox Parachute" },
    { "server", { { "return getScriptManager():FindItem(P.PARACHUTE) ~= nil", "return true" } }, "Knox Parachute toujours vu" },
    { "server", { { "if not KV.Dress.isIn(zombie, P.OUTFIT) then return end", "if zombie == nil then return end" } }, "parachute à tous les zombies" },
    { "server", { { "if not KV.Dress.isIn(zombie, P.OUTFIT) then return end",
                    "if zombie == nil or zombie:getOutfitName() ~= P.OUTFIT then return end" } }, "pilote reconnu à son nom (0.5.5)" },
    { "server", { { "    if not P.kpActive() then return end\n    local inv", "    local inv" } }, "parachute sans Knox Parachute" },
    { "server", { { "if inv == nil or inv:containsTypeRecurse(P.PARACHUTE) then return end", "if inv == nil then return end" } }, "parachute en double" },
    { "server", { { 'if md and md.KV_sq then return "no" end', "" } }, "case du site prise" },
    { "server", { { ' and not (planSquares and planSquares[x .. "," .. y])', "" } }, "case du plan prise" },
    { "server", { { 'if instanceof(obj, "IsoTree") then return "no" end', "" } }, "arbre accepté" },
    { "server", { { '"d_floorleaves" }', '"d_floorleaves", "boulders" }' } }, "rocher accepté" },
    { "server", { { "or not sq:isOutside() ", "" } }, "case sous un toit acceptée" },
    { "server", { { "or sq:getRoom() ~= nil ", "" } }, "pièce sans toit acceptée" },
    { "server", { { " or sq:isWaterSquare()", "" } }, "eau acceptée" },
    { "server", { { 'if not fname or string.sub(fname, 1, 15) ~= "blends_natural_" then return "no" end', "" } }, "route acceptée" },
    { "server", { { 'if sq:getVehicleContainer() ~= nil then return "no" end', "" } }, "véhicule accepté" },
    { "server", { { "if a[2] ~= b[2] then return a[2] < b[2] end", "if a[2] ~= b[2] then return a[2] > b[2] end" } }, "spirale : ordre en y" },
    { "server", { { "        return a[1] < b[1]\n", "        return a[1] > b[1]\n" } }, "spirale : ordre en x" },
    { "server", { { "if a[3] ~= b[3] then return a[3] < b[3] end", "" } }, "pas une spirale" },
    { "server", { { "P.ZONE_U, P.ZONE_V = -36, -36", "P.ZONE_U, P.ZONE_V = 36, 36" } }, "fenêtre côté entrée" },
    { "server", { { "P.ZONE_U, P.ZONE_V = -36, -36", "P.ZONE_U, P.ZONE_V = -20, -20" } }, "fenêtre sur l'emprise" },
    { "server", { { "Site.Plan.rot(routes.L.side, P.ZONE_U, P.ZONE_V)", "P.ZONE_U, P.ZONE_V" } }, "fenêtre pas tournée" },
    { "server", { { "P.ZONE_HALF = 6 ", "P.ZONE_HALF = 5 " } }, "fenêtre de 11 x 11" },
    { "server", { { "P.FEMALE_CHANCE = 15", "P.FEMALE_CHANCE = 50" } }, "femmes : pas comme les soldats" },
    { "server", { { 'P.OUTFIT = "KV_Pilot"', 'P.OUTFIT = "AirCrew"' } }, "tenue du jeu" },
    { "server", { { 'P.PARACHUTE = "KnoxParachute.Parachute"', 'P.PARACHUTE = "KnoxParachute.ParachuteUsed"' } }, "parachute à replier" },
    { "server", { { "KV.Dress.spawn(spot.x, spot.y, spot.z, P.OUTFIT, P.FEMALE_CHANCE)",
                    "KV.Dress.spawn(spot.x, spot.y, spot.z, P.OUTFIT, P.FEMALE_CHANCE); KV.Dress.spawn(spot.x, spot.y, spot.z, P.OUTFIT, P.FEMALE_CHANCE)" } }, "deux zombies" },
    { "server", { { "KV.Dress.spawn(spot.x, spot.y, spot.z, P.OUTFIT, P.FEMALE_CHANCE)",
                    "addZombiesInOutfit(spot.x, spot.y, spot.z, 1, P.OUTFIT, P.FEMALE_CHANCE, false, false, false, false, false, false, 1.0)" } }, "autre forme d'appel" },
    -- 0.4.0 : le pilote passe par KV_Dress.lua
    { "server", { { "KV.Dress.spawn(spot.x, spot.y, spot.z, P.OUTFIT, P.FEMALE_CHANCE)",
                    "addZombiesInOutfit(spot.x, spot.y, spot.z, 1, P.OUTFIT, P.FEMALE_CHANCE)" } }, "pilote sans KV_Dress (fiche, nu)" },
    { "server", { { "require \"KnoxVisitor/KV_Dress\"\n", "" } }, "KV_Dress.lua pas chargé" },
    { "server", { { 'elseif why == "none" then', 'elseif why == "jamais" then' } }, "pas de renoncement" },
    { "server", { { 'elseif why == "ours" then', 'elseif why == "jamais" then' } }, "arrêt brutal non noté" },
    { "server", { { "local ok, err = pcall(P.tryPlace)", "local ok, err = true, P.tryPlace()" } }, "erreur non rattrapée" },
    { "server", { { "Events.OnZombieDead.Add(P.onZombieDead)", "" } }, "mort non suivie" },
    { "server", { { "KV.everyMinute(P.everyMinute)", "Events.EveryTenMinutes.Add(P.everyMinute)" } }, "toutes les 10 minutes" },
    { "clothing", { { "\t<m_FemaleOutfits>\n\t\t<m_Name>KV_Pilot</m_Name>", "\t<m_FemaleOutfits>\n\t\t<m_Name>KV_PilotF</m_Name>" } }, "tenue sans femme" },
    { "clothing", { { "\t\t<m_items>\n\t\t\t<itemGUID>28c04952-0f67-45fa-a325-2288b032fe5d</itemGUID>",
                      "\t\t<m_items>\n\t\t\t<probability>0.8</probability>\n\t\t\t<itemGUID>28c04952-0f67-45fa-a325-2288b032fe5d</itemGUID>" } }, "casque de vol pas toujours" },
    { "clothing", { { "\t\t<m_items>\n\t\t\t<itemGUID>49c8541a-7929-4752-bac3-4e303c9b9baf</itemGUID>",
                      "\t\t<m_items>\n\t\t\t<itemGUID>3c74ee14-492b-43ca-aab4-0f0adb9bb0d3</itemGUID>" } }, "objet à nous dans la tenue" },
    { "clothing", { { "<m_Guid>1786d824-f9f3-435e-9089-8e35537e8d16</m_Guid>", "<m_Guid>6f3a0c4e-5b1d-4f7a-9c2e-4b8d1a7e3c51</m_Guid>" } }, "GUID de KV_ArmyCombat" },
}
local ORIG = { server = SRC.server, clothing = SRC.clothing }
local killed, total = 0, 0
QUIET = ONLY == nil
for i, m in ipairs(MUTATIONS) do
  if ONLY == nil or ONLY == i then
    total = total + 1
    local src = ORIG[m[1]]
    local found = true
    for _, r in ipairs(m[2]) do
        local a, b = src:find(r[1], 1, true)
        if not a then found = false; break end
        src = src:sub(1, a - 1) .. r[2] .. src:sub(b + 1)
    end
    if not found then
        print(string.format("mutation %2d %-40s texte introuvable", i, m[3]))
    else
        SRC[m[1]] = src
        local ok, f = pcall(run)
        local dead = (not ok) or f > 0
        if dead then killed = killed + 1 end
        print(string.format("mutation %2d %-40s %s", i, m[3], dead and "tuée" or "SURVIT"))
        if not ok then print("  erreur : " .. tostring(f)) end
        SRC[m[1]] = ORIG[m[1]]
    end
  end
end
print(string.format("test_pilote : %d mutations tuées sur %d", killed, total))
os.exit((fails == 0 and killed == total) and 0 or 1)
