-- Banc hors jeu de la balise de détresse de Knox Visitor 0.5.0 (243,0 MHz) : shared/KnoxVisitor/KV_Beacon.lua,
-- server/KnoxVisitor/KV_BeaconServer.lua, server/KnoxVisitor/KV_BeaconSpots.lua (généré par dev/cartes/balise.py),
-- client/KnoxVisitor/KV_BeaconClient.lua, l'objet, le son, l'option et les traductions. Construit comme
-- dev/test_pilote.lua.
--
-- Charge les vrais fichiers du mod (KV_Core, KV_Site, KV_Beacon*), en lecture seule, dans un jeu simulé strict :
--   * un environnement Lua par processus (solo, serveur, joueur), sans next ni math.random (Kahlua) ; son ModData
--     global ; ses événements ; en multijoueur, server/ tourne aussi chez un joueur et doit s'arrêter tout de suite ;
--   * classes strictes : une méthode que le jeu n'a pas (ou que ce banc n'a pas vérifiée dans le jar avec
--     dev/jdis.py) plante avec son nom ;
--   * la radio, comme le jeu 42.22.2 : OnLoadRadioScripts sur le serveur et en solo seulement, à chaque chargement
--     (ZomboidRadio.Init @57-93, @327-347) ; RadioScriptManager.AddChannel(chaîne, false) n'ajoute rien si la fréquence
--     est prise (@4-24) ; getRadioChannel(uuid) cherche par GUID ; RadioChannel.update lit une ligne de l'émission à la
--     fois et l'envoie (solo : appareils du joueur ; serveur : à tous les joueurs, paquet WaveSignal), puis plus
--     d'émission après la dernière ligne (@42-67) ; un appareil reçoit s'il est allumé, sur la fréquence, et télé
--     seulement pour une chaîne de télé (ZomboidRadio.DistributeTransmission @186-252) ;
--   * réseau : sendClientCommand -> OnClientCommand du serveur ; sendServerCommand([joueur,] ...) -> ce joueur ou tous ;
--     copie des arguments (table vide -> nil) ; ordre de livraison réglable (non ordonné dans le jeu) ;
--   * la carte du serveur : seules les cases « chargées » existent ; AddWorldInventoryItem(objet, x, y, h) envoie
--     l'objet aux joueurs (IsoGridSquare.AddWorldInventoryItem @533-546) ; chaque joueur a ses propres cases (radios
--     posées près de lui) ;
--   * l'heure réelle des joueurs (getTimestampMs) : 375 ms par tick, 10 ticks par minute de jeu (journée par défaut).
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_balise.lua [dossier media du mod]               tous les cas
--   lua dev/test_balise.lua [dossier media du mod] --mutations   chaque version cassée doit faire échouer le banc
--   lua dev/test_balise.lua --mutations --part=i/n               une mutation sur n (i de 0 à n - 1), à lancer côte à côte
--   lua dev/test_balise.lua --mutation=N                         la mutation N seule, avec ses échecs

local MEDIA = "mod/Contents/mods/KnoxVisitor/42/media"
local RUN_MUT = false
local ONLY = nil
local PART, PARTS = 0, 1
for _, a in ipairs(arg) do
    if a:match("^%-%-mutation=%d+$") then RUN_MUT = true; ONLY = tonumber(a:match("%d+"))
    elseif a == "--mutations" then RUN_MUT = true
    elseif a:match("^%-%-part=%d+/%d+$") then PART, PARTS = tonumber(a:match("=(%d+)")), tonumber(a:match("/(%d+)"))
    elseif a:sub(1, 2) ~= "--" then MEDIA = a end
end
MEDIA = MEDIA:gsub("/$", "")
local GAME = (os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media"
local KP_ITEMS_FILE = MEDIA .. "/../../../../../../../KnoxParachute/mod/Contents/mods/KnoxParachute/42/media/scripts/KnoxParachute/KP_Items.txt"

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
-- Sources (les mutations remplacent un morceau du texte d'une entrée de SRC).
local SHARED = MEDIA .. "/lua/shared/KnoxVisitor/"
local SERVER = MEDIA .. "/lua/server/KnoxVisitor/"
local CLIENT = MEDIA .. "/lua/client/KnoxVisitor/"
local SRC = {
    shared = readFile(SHARED .. "KV_Beacon.lua"),
    server = readFile(SERVER .. "KV_BeaconServer.lua"),
    spots = readFile(SERVER .. "KV_BeaconSpots.lua"),
    client = readFile(CLIENT .. "KV_BeaconClient.lua"),
    sandbox = readFile(MEDIA .. "/sandbox-options.txt"),
    item = readFile(MEDIA .. "/scripts/KnoxVisitor/KV_Beacon.txt"),
    sounds = readFile(MEDIA .. "/scripts/KnoxVisitor/KV_BeaconSounds.txt"),
    igui_fr = readFile(MEDIA .. "/lua/shared/Translate/FR/IG_UI.json"),
}
for k, v in pairs(SRC) do assert(v, "fichier introuvable : " .. k) end
local CORE_SRC = assert(readFile(SHARED .. "KV_Core.lua"))
local SITE_SRC = assert(readFile(SHARED .. "KV_Site.lua"))
local ROUTES_SRC = assert(readFile(SHARED .. "KV_SiteRoutes.lua"))
local SITE_SERVER_SRC = assert(readFile(SERVER .. "KV_SiteServer.lua"))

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
-- IsoWaveSignal (radios et télés posées) : getDeviceData (vérifié : zombie.iso.objects.IsoWaveSignal)
local IsoWaveSignal = Class("IsoWaveSignal", IsoObject)
function IsoWaveSignal.methods:getDeviceData() return self._dd end
local IsoRadio = Class("IsoRadio", IsoWaveSignal)
local IsoTelevision = Class("IsoTelevision", IsoWaveSignal)

-- DeviceData : getIsTurnedOn, getChannel, getIsTelevision (vérifiés : zombie.radio.devices.DeviceData)
local DeviceData = Class("DeviceData")
function DeviceData.methods:getIsTurnedOn() return self._on == true end
function DeviceData.methods:getChannel() return self._channel end
function DeviceData.methods:getIsTelevision() return self._tv == true end

local Item = Class("InventoryItem")
function Item.methods:getFullType() return self._t end
function Item.methods:getModData() self._md = self._md or {} return self._md end
local Radio = Class("Radio", Item)          -- zombie.inventory.types.Radio
function Radio.methods:getDeviceData() return self._dd end

local Container = Class("ItemContainer")
function Container.methods:getItems() return list(self._items) end
function Container.methods:containsTypeRecurse(t)
    for _, it in ipairs(self._items) do
        if it._t == t then return true end
        if it._inv and it._inv:containsTypeRecurse(t) then return true end
    end
    return false
end
function Container.methods:getAllType(t)
    local out = {}
    for _, it in ipairs(self._items) do if it._t == t then table.insert(out, it) end end
    return list(out)
end
function Container.methods:getAllTypeRecurse(t)
    local out = {}
    for _, it in ipairs(self._items) do
        if it._t == t then table.insert(out, it) end
        if it._inv then for _, o in ipairs(it._inv:getAllTypeRecurse(t)._t) do table.insert(out, o) end end
    end
    return list(out)
end
local function newContainer() return Container.make({ _items = {} }) end

-- IsoPlayer : getX/Y/Z, getInventory, getUsername, getOnlineID, isDead, addLineChatElement(texte, r, v, b)
-- (vérifié : IsoGameCharacter.addLineChatElement(Ljava/lang/String;FFF)V -> ChatElement.addChatLine, local)
local Player = Class("IsoPlayer")
function Player.methods:getX() return self._x end
function Player.methods:getY() return self._y end
function Player.methods:getZ() return self._z or 0 end
function Player.methods:getInventory() return self._inv end
function Player.methods:getUsername() return self._user end
function Player.methods:getOnlineID() return self._id end
function Player.methods:isDead() return self._dead == true end
-- 0.6.1 : le véhicule où le joueur est assis, ou nil (IsoGameCharacter.getVehicle) ; sa pièce « Radio »
-- (BaseVehicle.getPartById, VehiclePart.getInventoryItem, VehiclePart.getDeviceData : vérifiés, zombie.vehicles)
function Player.methods:getVehicle() return self._vehicle end
local Vehicle = Class("BaseVehicle")
function Vehicle.methods:getPartById(id) return self._parts[id] end
local VehiclePart = Class("VehiclePart")
function VehiclePart.methods:getInventoryItem() return self._item end
function VehiclePart.methods:getDeviceData() return self._dd end
function Player.methods:addLineChatElement(text, r, g, b, ...)
    local ok = select("#", ...) == 0 and type(text) == "string"
    for _, c in ipairs({ r, g, b }) do ok = ok and type(c) == "number" and c >= 0 and c <= 1 end
    if not ok then error("addLineChatElement(texte, r, v, b) attendu", 2) end
    table.insert(self._lines, { text = text, r = r, g = g, b = b, ms = self._proc.ms })
end

-- La radio du jeu : RadioChannel (DynamicRadioChannel), RadioBroadCast, RadioLine, RadioScriptManager.
local Channel = Class("RadioChannel")
function Channel.methods:GetFrequency() return self._freq end
function Channel.methods:GetName() return self._name end
function Channel.methods:GetCategory() return self._cat end
function Channel.methods:getGUID() return self._guid end
function Channel.methods:getAiringBroadcast() return self._airing end
function Channel.methods:setAiringBroadcast(bc)
    if bc ~= nil and not instanceOf(bc, "RadioBroadCast") then error("setAiringBroadcast(RadioBroadCast ou nil)", 2) end
    self._airing = bc
end
local DynChannel = Class("DynamicRadioChannel", Channel)
local Broadcast = Class("RadioBroadCast")
function Broadcast.methods:AddRadioLine(line)
    if not instanceOf(line, "RadioLine") then error("AddRadioLine(RadioLine)", 2) end
    table.insert(self._lines, line)
end
function Broadcast.methods:getID() return self._id end
local Line = Class("RadioLine")
local RSM = Class("RadioScriptManager")
function RSM.methods:AddChannel(ch, force)
    local P = self._proc
    if not instanceOf(ch, "RadioChannel") or type(force) ~= "boolean" then error("AddChannel(RadioChannel, boolean)", 2) end
    P.addChannelCalls = P.addChannelCalls + 1
    if force or P.channels[ch._freq] == nil then P.channels[ch._freq] = ch end   -- @4-44
end
function RSM.methods:getRadioChannel(uuid)
    for _, ch in pairs(self._proc.channels) do if ch._guid == uuid then return ch end end
    return nil
end

local Emitter = Class("FMODSoundEmitter")
function Emitter.methods:playSoundImpl(name, loop, obj, ...)
    local P = self._proc
    if type(name) ~= "string" or loop ~= false or obj ~= nil or select("#", ...) > 0 then
        P.fault("playSoundImpl(nom, false, nil) attendu (son local)")
        return 0
    end
    P.soundSeq = P.soundSeq + 1
    table.insert(P.sounds, { name = name, id = P.soundSeq, vol = nil })
    return P.soundSeq
end
function Emitter.methods:setVolume(id, v)
    local P = self._proc
    for _, s in ipairs(P.sounds) do if s.id == id then s.vol = v end end
end

local Grid = Class("IsoMetaGrid")
function Grid.methods:countRoomsIntersecting(x, y, w, h)
    for _, v in ipairs({ x, y, w, h }) do
        if math.type(v) ~= "integer" then error("countRoomsIntersecting : entiers attendus", 2) end
    end
    local n = 0
    for _, r in ipairs(self._rooms) do
        if r.x >= x and r.x < x + w and r.y >= y and r.y < y + h then n = n + 1 end
    end
    return n
end

-- IsoGridSquare
local Square = Class("IsoGridSquare")
function Square.methods:getX() return self._x end
function Square.methods:getY() return self._y end
function Square.methods:getZ() return 0 end
function Square.methods:getModData() return self._md end
function Square.methods:hasModData()
    for _ in pairs(self._md) do return true end
    return false
end
function Square.methods:getFloor() return self._floor end
function Square.methods:isOutside() return self._outside end
function Square.methods:getRoom() return self._room end
function Square.methods:isWaterSquare() return self._water == true end
function Square.methods:getObjects() return list(self._objs) end
function Square.methods:getVehicleContainer() return self._vehicle end
local WorldItemObj = Class("IsoWorldInventoryObject", IsoObject)
function WorldItemObj.methods:getItem() return self._item end
function Square.methods:getWorldObjects()
    local out = {}
    for _, it in ipairs(self._items) do table.insert(out, WorldItemObj.make({ _item = it.item })) end
    return list(out)
end
-- 0.7.3 : l'objet au sol que l'option « garder seulement la liste » n'efface pas (_kept)
function WorldItemObj.methods:isIgnoreRemoveSandbox() return self._item._kept == true end
function WorldItemObj.methods:setIgnoreRemoveSandbox(on) self._item._kept = on end
function Item.methods:getWorldItem() return self._ground and WorldItemObj.make({ _item = self }) or nil end
-- Un joueur glisse un objet du sol dans un coffre (ISTransferAction) : il quitte la case sans passer par un inventaire.
function Square.methods:testTakeAway(fullType)
    for i, it in ipairs(self._items) do
        if it.t == fullType then table.remove(self._items, i); return it.item end
    end
end
function Square.methods:AddWorldInventoryItem(item, x, y, h, ...)
    local P = self._proc or self._w.mapProc
    local ok = instanceOf(item, "InventoryItem") and select("#", ...) == 0
    for _, c in ipairs({ x, y }) do ok = ok and type(c) == "number" and c >= 0 and c <= 1 end
    ok = ok and type(h) == "number" and h >= 0 and h <= 1
    if not ok then P.fault("AddWorldInventoryItem(objet, x, y, h) attendu"); return nil end
    if P.onWorldItem then P.onWorldItem(self, item) end
    table.insert(self._items, { t = item._t, x = x, y = y, h = h, item = item })
    item._ground = true
    if P.kind == "server" then
        for _, cl in ipairs(P.W.clients) do table.insert(cl.inbox, { kind = "worldItem", t = item._t, x = self._x, y = self._y }) end
    end
    if P.kind == "client" then P.fault("objet posé chez un joueur") end
    return item
end

---------------------------------------------------------------------------------------------------
-- Objets du jeu installé (s'il est là) et de Knox Parachute.
local GAME_ITEMS = nil
do
    local dir = GAME .. "/scripts/generated/items/"
    local names = { "normal.txt", "container.txt", "drainable.txt", "weapon.txt", "radio.txt" }
    for _, n in ipairs(names) do
        local s = readFile(dir .. n)
        if s then
            GAME_ITEMS = GAME_ITEMS or {}
            for it in s:gmatch("\n%s*item%s+([%w_]+)%s*\n") do GAME_ITEMS["Base." .. it] = true end
        end
    end
end
local KP_TYPES = { ["KnoxParachute.Parachute"] = true, ["KnoxParachute.ParachuteDeployed"] = true,
                   ["KnoxParachute.ParachuteUsed"] = true }

---------------------------------------------------------------------------------------------------
-- Le monde simulé : la carte du serveur, les joueurs connectés, le réseau.
local GRASS = "blends_natural_01_16"
local function newWorld()
    local W = { squares = {}, box = nil, clients = {}, toServer = {}, server = nil, order = "normal" }
    function W.loaded(x, y)
        local b = W.box
        return b == nil or (x >= b[1] and x <= b[3] and y >= b[2] and y <= b[4])
    end
    -- kind : grass (défaut), road, water, roofless, indoor, nofloor, site, tree, bush, rock, fence
    function W.square(x, y, kind)
        kind = kind or "grass"
        local floorName = ({ road = "blends_street_01_80", water = "blends_natural_02_0" })[kind] or GRASS
        local sq = Square.make({ _w = W, _x = x, _y = y, _objs = {}, _md = {}, _items = {},
                                 _outside = kind ~= "indoor", _room = (kind == "roofless") and { room = true } or nil,
                                 _water = kind == "water" })
        if kind ~= "nofloor" then
            sq._floor = IsoObject.make({ _sprite = Sprite.make({ _name = floorName }) })
            table.insert(sq._objs, sq._floor)
        end
        if kind == "site" then sq._md.KV_sq = 1 end
        if kind == "tree" then table.insert(sq._objs, IsoTree.make({ _sprite = Sprite.make({ _name = "e_americanholly_1_3" }) })) end
        if kind == "bush" then table.insert(sq._objs, IsoObject.make({ _sprite = Sprite.make({ _name = "f_bushes_1_10" }) })) end
        if kind == "rock" then table.insert(sq._objs, IsoObject.make({ _sprite = Sprite.make({ _name = "boulders_0" }) })) end
        if kind == "fence" then table.insert(sq._objs, IsoObject.make({ _sprite = Sprite.make({ _name = "fencing_01_8" }) })) end
        W.squares[x .. "," .. y] = sq
        return sq
    end
    function W.at(x, y) return W.squares[x .. "," .. y] end
    function W.fill(cx, cy, r, kindAt)
        for y = cy - r, cy + r do
            for x = cx - r, cx + r do W.square(x, y, kindAt and kindAt(x, y) or "grass") end
        end
    end
    function W.items()
        local out = {}
        for _, sq in pairs(W.squares) do
            for _, it in ipairs(sq._items) do table.insert(out, { sq = sq, t = it.t, x = it.x, y = it.y, h = it.h }) end
        end
        return out
    end
    return W
end

-- Copie réseau des arguments : table vide -> nil ; objets retirés.
local function netcopy(v)
    if type(v) ~= "table" then
        if type(v) == "function" then return nil end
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

---------------------------------------------------------------------------------------------------
-- Un processus : solo, serveur ou joueur.
local KNOWN_EVENTS = { EveryOneMinute = true, EveryTenMinutes = true, OnTick = true, OnClientCommand = true,
                       OnServerCommand = true, OnLoadRadioScripts = true, OnGameStart = true }
local SITE_MODDATA = "KnoxVisitor_Site"

local function newProcess(kind, W, opts)
    opts = opts or {}
    local P = { kind = kind, W = W, handlers = {}, moddata = opts.moddata or {}, logs = {}, faults = {}, loaded = {},
                hours = opts.hours or 100, ms = 0, kp = opts.kp == true, sandbox = opts.sandbox or {},
                players = {}, inbox = {}, channels = {}, addChannelCalls = 0, sounds = {}, soundSeq = 0,
                worldNumber = opts.worldNumber, grid = opts.rooms and Grid.make({ _rooms = opts.rooms }) or nil,
                heard = {}, minute = 0, broadcastsMade = 0, emitters = 0 }
    P.squares = (kind == "client") and {} or W.squares
    function P.fault(msg) table.insert(P.faults, msg) end
    function P.knownItem(t)
        if KP_TYPES[t] then return P.kp end
        if t == "KnoxVisitor.DistressBeacon" then return true end
        if t:sub(1, 5) == "Base." then return GAME_ITEMS == nil or GAME_ITEMS[t] == true end
        return false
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
    env.math.random, env.math.randomseed = nil, nil
    env._G = env
    env.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
        table.insert(P.logs, table.concat(t, " "))
    end
    env.isClient = function() return kind == "client" end
    env.isServer = function() return kind == "server" end
    env.instanceof = function(o, name) return instanceOf(o, name) end
    env.ZombRand = function() P.fault("ZombRand : le choix doit venir du monde"); return 0 end
    env.SandboxVars = { KnoxVisitor = P.sandbox }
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
    env.getText = function(k, ...)
        if select("#", ...) > 0 then P.fault("getText avec arguments : " .. tostring(k)) end
        return "T:" .. tostring(k)
    end
    -- 0.5.4 : getTextOrNull (traduction chargée par le jeu, nil sans message sinon) ; P.noModText = serveur qui n'a
    -- pas les traductions des mods (dédié ou hébergé) : nil, ou la clé si P.noModText == "key".
    env.getTextOrNull = function(k, ...)
        if select("#", ...) > 0 then P.fault("getTextOrNull avec arguments : " .. tostring(k)) end
        if P.noModText == "key" then return k end
        if P.noModText then return nil end
        return "T:" .. tostring(k)
    end
    -- Translator.getLanguage():name() : la langue de la machine (P.lang, « EN » par défaut).
    env.Translator = { getLanguage = function()
        return { name = function() return P.lang or "EN" end }
    end }
    -- getModFileReader(modId, chemin depuis le dossier 42 du mod, createIfNull) : un BufferedReader, nil si le fichier
    -- manque. P.modReads compte les ouvertures ; P.readerError fait planter readLine.
    P.modReads = {}
    env.getModFileReader = function(modId, path, create, ...)
        if modId ~= "KnoxVisitor" then P.fault("getModFileReader : id du mod " .. tostring(modId)) end
        if create ~= false then P.fault("getModFileReader : createIfNull doit être false") end
        if type(path) ~= "string" or path:sub(1, 6) ~= "media/" then P.fault("getModFileReader : chemin " .. tostring(path)) end
        P.modReads[path] = (P.modReads[path] or 0) + 1
        local txt = (path == "media/lua/shared/Translate/FR/IG_UI.json") and SRC.igui_fr
                    or readFile(MEDIA:gsub("/media$", "") .. "/" .. tostring(path))
        if txt == nil or P.noModFiles then return nil end
        local lines, n = {}, 0
        for l in (txt .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = l end
        if lines[#lines] == "" then lines[#lines] = nil end
        return { readLine = function()
                     if P.readerError then error("lecture impossible") end
                     n = n + 1
                     return lines[n]
                 end,
                 close = function() end }
    end
    env.getScriptManager = function()
        return { FindItem = function(_, t) return P.knownItem(t) and {} or nil end }
    end
    env.instanceItem = function(t)
        if type(t) ~= "string" then error("instanceItem(type)", 2) end
        if not P.knownItem(t) then table.insert(P.faults, "objet inconnu : " .. t); return nil end
        return Item.make({ _t = t })
    end
    env.getCell = function()
        return { getGridSquare = function(_, x, y, z)
            if math.type(x) ~= "integer" or math.type(y) ~= "integer" or math.type(z) ~= "integer" then
                error("getGridSquare(x, y, z) : entiers attendus", 2)
            end
            if P.squareError then P.squareError = false; error("panne du banc") end
            if z ~= 0 then return nil end
            if kind ~= "client" and not W.loaded(x, y) then return nil end
            return P.squares[x .. "," .. y]
        end }
    end
    env.getWorld = function()
        return setmetatable({}, { __index = function(_, k)
            if k == "getFreeEmitter" then return function(_, x, y, z)
                if kind == "server" then P.fault("getFreeEmitter sur le serveur") end
                if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then error("getFreeEmitter(x, y, z)", 2) end
                P.emitters = P.emitters + 1
                if P.noEmitter then return nil end
                return Emitter.make({ _proc = P })
            end end
            error("API absente du jeu simulé : IsoWorld:" .. tostring(k), 2)
        end })
    end
    env.getTimestampMs = function()
        return P.ms
    end
    -- La radio du jeu (serveur et solo)
    env.ChannelCategory = { Military = "Military", Radio = "Radio", Emergency = "Emergency", Television = "Television",
                            Amateur = "Amateur", Other = "Other" }
    env.DynamicRadioChannel = { new = function(name, freq, cat, uuid, ...)
        if type(name) ~= "string" or math.type(freq) ~= "integer" or type(cat) ~= "string" or type(uuid) ~= "string"
            or select("#", ...) > 0 then
            error("DynamicRadioChannel.new(nom, fréquence entière, catégorie, uuid)", 2)
        end
        return DynChannel.make({ _name = name, _freq = freq, _cat = cat, _guid = uuid })
    end }
    env.RadioBroadCast = { new = function(id, a, b)
        if type(id) ~= "string" or math.type(a) ~= "integer" or math.type(b) ~= "integer" then error("RadioBroadCast.new(id, -1, -1)", 2) end
        P.broadcastsMade = P.broadcastsMade + 1
        return Broadcast.make({ _id = id, _lines = {}, _pos = 0 })
    end }
    env.RadioLine = { new = function(text, r, g, b, ...)
        if type(text) ~= "string" or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" or select("#", ...) > 0 then
            error("RadioLine.new(texte, r, v, b)", 2)
        end
        return Line.make({ _text = text, _r = r, _g = g, _b = b })
    end }
    -- Réseau
    env.sendClientCommand = function(player, module, cmd, args)
        if kind ~= "client" then P.fault("sendClientCommand hors d'un joueur"); return end
        if not instanceOf(player, "IsoPlayer") then error("sendClientCommand(joueur, ...)", 2) end
        table.insert(W.toServer, { from = P, module = module, cmd = cmd, args = netcopy(args) })
        P.sent = (P.sent or 0) + 1
    end
    env.sendServerCommand = function(a, b, c, d)
        if kind ~= "server" then return end              -- ne fait rien en solo
        local target, module, cmd, args = nil, a, b, c
        if type(a) == "table" then target, module, cmd, args = a, b, c, d end
        for _, cl in ipairs(W.clients) do
            if target == nil or cl.serverPlayer == target then
                table.insert(cl.inbox, { kind = "command", module = module, cmd = cmd, args = netcopy(args) })
            end
        end
    end
    env.getOnlinePlayers = function()
        if kind ~= "server" then P.fault("getOnlinePlayers hors du serveur") end
        return list(P.players)
    end
    env.getNumActivePlayers = function()
        if kind == "server" then P.fault("getNumActivePlayers sur le serveur") end
        return #P.players
    end
    env.getSpecificPlayer = function(i)
        if kind == "server" then return nil end
        return P.players[i + 1]
    end
    -- require : fichiers du mod
    local MODFILES = {
        ["KnoxVisitor/KV_Core"] = function() return CORE_SRC end,
        ["KnoxVisitor/KV_Site"] = function() return SITE_SRC end,
        ["KnoxVisitor/KV_Beacon"] = function() return SRC.shared end,
        ["KnoxVisitor/KV_BeaconSpots"] = function() return SRC.spots end,
    }
    local function req(name)
        if P.loaded[name] then return end
        local get = MODFILES[name]
        if not get then error("require inconnu du banc : " .. tostring(name), 2) end
        P.loaded[name] = true
        local fn, err = load(get(), "=" .. name, "t", env)
        if not fn then error(err) end
        fn()
    end
    env.require = req
    P.env = env
    function P.loadFile(name, src)
        local fn, err = load(src, "=" .. name, "t", env)
        if not fn then error(err) end
        fn()
    end
    function P.fire(name, ...)
        for _, f in ipairs(P.handlers[name] or {}) do f(...) end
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

-- Le site simulé (KV_SiteServer.lua est chargé après la balise : il n'est lu qu'au moment où il sert). Seuls S.data,
-- S.worldNumber, S.metaGrid et S.players servent (contrat contrôlé au cas 11).
local function stubSite(P)
    local Site = P.env.KnoxVisitor.Site
    Site.server = {
        data = function()
            return P.env.ModData.getOrCreate(SITE_MODDATA)
        end,
        worldNumber = function() return P.worldNumber, P.worldNumber and "seed" or nil end,
        metaGrid = function() return P.grid end,
        players = function()
            local out = {}
            for _, p in ipairs(P.players) do table.insert(out, p) end
            return out
        end,
    }
end

-- Démarre un processus : shared/, puis client/ (pas sur le serveur), puis server/ ; le site ; puis ZomboidRadio.Init
-- (serveur et solo seulement) qui lance OnLoadRadioScripts.
local function boot(P, opts)
    opts = opts or {}
    for _, f in ipairs({ "KnoxVisitor/KV_Beacon", "KnoxVisitor/KV_Core", "KnoxVisitor/KV_Site" }) do P.env.require(f) end
    if P.kind ~= "server" then P.loadFile("KV_BeaconClient.lua", SRC.client) end
    P.loadFile("KV_BeaconServer.lua", SRC.server)
    P.env.require("KnoxVisitor/KV_BeaconSpots")
    stubSite(P)
    if P.kind ~= "client" then
        P.W.mapProc = P                  -- la carte du monde est celle de ce processus (solo ou serveur)
        if opts.otherChannel then
            P.channels[243000] = DynChannel.make({ _name = "Autre mod", _freq = 243000, _cat = "Amateur", _guid = "OTHER-1" })
        end
        P.fire("OnLoadRadioScripts", RSM.make({ _proc = P }), opts.newGame == true)
    end
    return P
end

-- Les appareils d'un processus (radios dans l'inventaire des joueurs locaux, radios posées sur ses cases).
local function devices(P)
    local out = {}
    for _, p in ipairs(P.players) do
        for _, it in ipairs(p._inv._items) do if it._dd then table.insert(out, it._dd) end end
    end
    for _, sq in pairs(P.squares) do
        for _, o in ipairs(sq._objs) do if o._dd then table.insert(out, o._dd) end end
    end
    return out
end
local function distribute(P, freq, text, isTv)
    for _, dd in ipairs(devices(P)) do
        if dd._on and dd._channel == freq and (dd._tv == true) == isTv then
            dd._heard = dd._heard or {}
            table.insert(dd._heard, text)
        end
    end
end

-- RadioChannel.update : une ligne par appel ; deux appels par minute de jeu.
local function radioPump(P)
    for freq, ch in pairs(P.channels) do
        local bc = ch._airing
        if bc then
            bc._pos = bc._pos + 1
            local line = bc._lines[bc._pos]
            if line == nil then
                ch._airing = nil
            else
                table.insert(P.heard, line._text)
                if P.kind == "server" then
                    for _, cl in ipairs(P.W.clients) do table.insert(cl.inbox, { kind = "wave", freq = freq, text = line._text }) end
                else
                    distribute(P, freq, line._text, ch._cat == "Television")
                end
            end
        end
    end
end

-- Une minute de jeu pour un processus : 10 ticks (375 ms réels chacun), EveryTenMinutes, EveryOneMinute, radio.
local function minuteOf(P)
    for _ = 1, 10 do
        P.ms = P.ms + 375
        P.fire("OnTick")
    end
    P.hours = P.hours + 1 / 60
    P.minute = P.minute + 1
    if P.minute % 10 == 0 then P.fire("EveryTenMinutes") end
    P.fire("EveryOneMinute")
    if P.kind ~= "client" then
        radioPump(P)
        radioPump(P)
    end
end

-- Livraison du réseau : vers le serveur, puis vers chaque joueur (W.order = "reverse" : dans l'ordre inverse).
local function deliver(W)
    local guard = 0
    while (#W.toServer > 0 or (function()
        for _, cl in ipairs(W.clients) do if #cl.inbox > 0 then return true end end
        return false
    end)()) and guard < 50 do
        guard = guard + 1
        local q = W.toServer
        W.toServer = {}
        for _, m in ipairs(q) do
            if W.server then W.server.fire("OnClientCommand", m.module, m.cmd, m.from.serverPlayer, m.args) end
        end
        for _, cl in ipairs(W.clients) do
            local inbox = cl.inbox
            cl.inbox = {}
            local a, b, step = 1, #inbox, 1
            if W.order == "reverse" then a, b, step = #inbox, 1, -1 end
            for i = a, b, step do
                local m = inbox[i]
                if m.kind == "command" then
                    cl.received = cl.received or {}
                    table.insert(cl.received, m)
                    cl.fire("OnServerCommand", m.module, m.cmd, m.args)
                elseif m.kind == "wave" then
                    distribute(cl, m.freq, m.text, false)
                elseif m.kind == "worldItem" then
                    cl.worldItems = (cl.worldItems or 0) + 1
                end
            end
        end
    end
end

-- n minutes pour tout le monde (serveur ou solo, puis joueurs), avec le réseau après chaque minute.
local function run(W, procs, n)
    for _ = 1, n do
        for _, P in ipairs(procs) do minuteOf(P) end
        deliver(W)
    end
end

local function newPlayer(P, x, y, user)
    local p = Player.make({ _proc = P, _x = x, _y = y, _z = 0, _inv = newContainer(), _user = user or "solo",
                            _id = #P.players + 1, _lines = {} })
    table.insert(P.players, p)
    return p
end
local function radioItem(on, channel, tv)
    return Radio.make({ _t = tv and "Base.TvBlack" or "Base.WalkieTalkie5", _dd = DeviceData.make({ _on = on, _channel = channel, _tv = tv }) })
end
local function worldRadio(P, x, y, on, channel, tv)
    local key = x .. "," .. y
    local sq = P.squares[key]
    if not sq then
        sq = Square.make({ _proc = P, _x = x, _y = y, _objs = {}, _md = {}, _items = {}, _outside = true })
        P.squares[key] = sq
    end
    local cls = tv and IsoTelevision or IsoRadio
    local o = cls.make({ _sprite = Sprite.make({ _name = "appliances_com_01_48" }),
                         _dd = DeviceData.make({ _on = on, _channel = channel, _tv = tv }) })
    table.insert(sq._objs, o)
    return o
end

-- Un site dans le ModData du processus (comme KV_SiteServer.lua le laisse).
local function siteData(spot, started)
    return { [SITE_MODDATA] = { spot = spot, started = started, given = {}, givenBlade = {}, units = {} } }
end
local function deepcopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = deepcopy(x) end
    return t
end

---------------------------------------------------------------------------------------------------
-- Les vrais centres et plans du site (pour les distances et les emprises).
local ROUTES, PLAN_BOXES, SPOTS_BASE, ZONE_MARGIN = {}, {}, {}, 8
do
    local m = {}
    for k, v in pairs(math) do m[k] = v end
    m.atan2 = function(y, x) return math.atan(y, x) end   -- Kahlua l'a (le plan du cratère s'en sert)
    local env = { pairs = pairs, ipairs = ipairs, type = type, tostring = tostring, tonumber = tonumber, math = m,
                  string = string, table = table, print = function() end, pcall = pcall, error = error,
                  select = select, setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget,
                  unpack = table.unpack, assert = assert }
    env._G = env
    env.isClient = function() return false end
    env.isServer = function() return false end
    local files = { "KV_Core", "KV_Site", "KV_SiteRoutes", "KV_SiteLayouts", "KV_SitePost", "KV_SitePlan", "KV_SiteBuildings",
                    "KV_SiteRoadblock", "KV_SiteZone" }
    local loaded = {}
    env.require = function(name)
        local f = name:match("^KnoxVisitor/(.+)$")
        if not f or loaded[f] then return end
        local src = readFile(SHARED .. f .. ".lua")
        if not src then return end
        loaded[f] = true
        assert(load(src, "=" .. f, "t", env))()
    end
    for _, f in ipairs(files) do env.require("KnoxVisitor/" .. f) end
    local Site = env.KnoxVisitor.Site
    ZONE_MARGIN = Site.ZONE_MARGIN or 8
    for _, s in ipairs(Site.SPOTS) do
        SPOTS_BASE[s.id] = { x = s.x, y = s.y }
        ROUTES[s.id] = {}
        for _, size in ipairs({ "S", "M", "L" }) do
            local r = Site.ROUTES[s.id][size]
            table.insert(ROUTES[s.id], { x = r.x, y = r.y })
            for _, mode in ipairs(size == "L" and { "vehicles", "props", "none" } or { "none" }) do
                local ok, plan = pcall(Site.Plan.build, s.id, size, Site.Plan.DEFAULT_ZOMBIES and Site.Plan.DEFAULT_ZOMBIES[size] or 40,
                    { post = size == "L", postZombies = 60, convoy = mode, roadblock = true })
                if ok and plan and plan.bbox then
                    PLAN_BOXES[s.id] = PLAN_BOXES[s.id] or {}
                    table.insert(PLAN_BOXES[s.id], plan.bbox)
                end
            end
        end
    end
end

-- La place attendue (calcul indépendant du code testé) : KV.hash(n, octet de l'endroit, 243) % #liste + 1.
local function expectedIndex(n, spot, count)
    local h = (n * 73856093 + string.byte(spot) * 19349663 + 243 * 83492791) % 1000003
    if h < 0 then h = h + 1000003 end
    return h % count + 1
end

-- La première case de la fenêtre, attendue (calcul indépendant : distance au carré, puis y, puis x).
local function expectedFirst(cx, cy, okAt)
    local best = nil
    for dy = -6, 6 do
        for dx = -6, 6 do
            if okAt(cx + dx, cy + dy) then
                local k = { dx * dx + dy * dy, dy, dx }
                if not best or k[1] < best[1] or (k[1] == best[1] and (k[2] < best[2] or (k[2] == best[2] and k[3] < best[3]))) then
                    best = k
                end
            end
        end
    end
    return best and { x = cx + best[3], y = cy + best[2] } or nil
end

local function count(t, x)
    local n = 0
    for _, v in ipairs(t) do if v == x then n = n + 1 end end
    return n
end

---------------------------------------------------------------------------------------------------
local function run_all()
    FAILS, CHECKS = 0, 0
    local spotsEnv = {}
    spotsEnv._G = spotsEnv
    assert(load(SRC.spots, "=spots", "t", spotsEnv))()
    local SPOTS = spotsEnv.KnoxVisitor.BeaconSpots

    -------------------------------------------------------------------------------- 0. qui charge quoi
    say("== 0. multijoueur : server/ s'arrête chez un joueur ; le serveur ne charge pas client/")
    do
        local W = newWorld()
        local C = boot(newProcess("client", W))
        check(C.env.KnoxVisitor.Beacon.server == nil, "joueur : la partie serveur ne tourne pas")
        check(C.env.KnoxVisitor.Beacon.client ~= nil and #(C.handlers.OnTick or {}) == 1 and #(C.handlers.OnServerCommand or {}) == 1,
            "joueur : OnTick et OnServerCommand du « chaud et froid »")
        check(C.handlerCount() == 2, "joueur : 2 événements seulement (" .. C.handlerCount() .. ")")
        local Sv = boot(newProcess("server", W))
        check(Sv.env.KnoxVisitor.Beacon.client == nil and #(Sv.handlers.OnTick or {}) == 1,
            "serveur : pas de client/, et le rythme de KV.everyMinute (0.7.3)")
        check(#(Sv.handlers.EveryOneMinute or {}) == 1 and #(Sv.handlers.OnClientCommand or {}) == 1 and
              #(Sv.handlers.OnLoadRadioScripts or {}) == 1, "serveur : minute, commandes, radio")
        check(C.addChannelCalls == 0, "joueur : aucune chaîne (ZomboidRadio.Init s'arrête chez lui)")
    end

    -------------------------------------------------------------------------------- 1. les points du copilote
    say("== 1. les points du copilote (KV_BeaconSpots.lua) contre les vrais centres et plans du site")
    do
        check(SRC.spots:find("FICHIER GÉNÉRÉ par dev/cartes/balise.py", 1, true), "fichier généré par dev/cartes/balise.py")
        local n = 0
        for id, base in pairs(SPOTS_BASE) do
            local l = SPOTS[id]
            check(type(l) == "table" and #l >= 4 and #l <= 8, id .. " : 4 à 8 points (" .. tostring(l and #l) .. ")")
            local seen = {}
            for i, c in ipairs(l or {}) do
                n = n + 1
                check(math.type(c.x) == "integer" and math.type(c.y) == "integer", id .. i .. " : entiers")
                check(not seen[c.x .. "," .. c.y], id .. i .. " : en double")
                seen[c.x .. "," .. c.y] = true
                for _, r in ipairs(ROUTES[id]) do
                    local d = math.sqrt((c.x - r.x) ^ 2 + (c.y - r.y) ^ 2)
                    check(d >= 250 and d <= 500, string.format("%s%d : %.0f cases d'un centre du site (250 à 500)", id, i, d))
                end
                local d0 = math.sqrt((c.x - base.x) ^ 2 + (c.y - base.y) ^ 2)
                check(math.abs(d0 - c.d) <= 1.5, id .. i .. " : distance notée")
                for _, bb in ipairs(PLAN_BOXES[id] or {}) do
                    local inside = c.x + 6 >= bb.x0 - ZONE_MARGIN and c.x - 6 <= bb.x1 + ZONE_MARGIN and
                                   c.y + 6 >= bb.y0 - ZONE_MARGIN and c.y - 6 <= bb.y1 + ZONE_MARGIN
                    check(not inside, id .. i .. " : fenêtre dans l'emprise d'un plan du site")
                end
                check(c.kind == "woods" or c.kind == "grass", id .. i .. " : bois ou herbe")
                if i > 1 then
                    local da = math.abs(c.a - l[i - 1].a)
                    check(math.min(da, 360 - da) >= 20, id .. i .. " : écarté de 20 degrés au moins du précédent")
                end
            end
        end
        local plans = 0
        for _, l in pairs(PLAN_BOXES) do plans = plans + #l end
        check(plans == 45, "45 plans du site calculés (" .. plans .. ")")
        say("   %d points, %d plans", n, plans)
    end

    -------------------------------------------------------------------------------- 2. la chaîne de radio
    say("== 2. la chaîne 243,0 MHz : enregistrée une fois par chargement, fréquence prise, site coupé")
    do
        local W = newWorld()
        local P = boot(newProcess("solo", W, { moddata = siteData("B", false), worldNumber = 77 }), { newGame = true })
        local ch = P.channels[243000]
        check(P.addChannelCalls == 1, "AddChannel une fois (" .. P.addChannelCalls .. ")")
        check(ch and instanceOf(ch, "DynamicRadioChannel") and ch._cat == "Military" and ch._guid == "KV-BCN-243" and
              ch._name == "T:IGUI_KV_BeaconChannel", "chaîne : 243000, Military, KV-BCN-243, nom traduit")
        check(P.env.KnoxVisitor.Beacon.server.channel == ch, "le serveur garde la chaîne")
        -- 0.5.2 : serveur sans les textes des mods (getTextOrNull rend nil, ou la clé) et langue inconnue : repli anglais
        do
            local S = P.env.KnoxVisitor.Beacon.server
            for _, mode in ipairs({ true, "key" }) do
                P.noModText = mode
                check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Distress beacon", "sans traduction (" .. tostring(mode) .. ") : nom de repli")
                local bc = S.makeBroadcast()
                check(bc and bc._lines and bc._lines[1] and bc._lines[1]._text == "beep... ... beep... ... beep...",
                    "sans traduction : texte de repli sur la radio")
            end
            P.noModText = nil
            check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "T:IGUI_KV_BeaconChannel", "avec traduction : le texte traduit")
        end
        -- 0.5.4 : serveur (dédié ou hébergé) sans les traductions des mods : il lit nos fichiers Translate dans sa langue
        do
            local function server(lang, mode)
                local Q = boot(newProcess("server", newWorld(), { moddata = siteData("B", false), worldNumber = 77 }), { newGame = true })
                Q.lang, Q.noModText = lang, (mode == nil) and true or mode
                return Q, Q.env.KnoxVisitor.Beacon.server
            end
            local FR_FILE = "media/lua/shared/Translate/FR/IG_UI.json"
            local Q, S = server("FR")
            check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Balise de d\195\169tresse", "serveur FR : nom de la chaîne en français")
            local bc = S.makeBroadcast()
            check(bc and bc._lines[1] and bc._lines[1]._text == "bip... ... bip... ... bip...", "serveur FR : radio en français")
            check(#bc._lines == S.RADIO_LINES, "serveur FR : toutes les lignes")
            S.text("IGUI_KV_BeaconRadio", "x"); S.makeBroadcast()
            check(Q.modReads[FR_FILE] == 1, "serveur FR : fichier lu une seule fois (" .. tostring(Q.modReads[FR_FILE]) .. ")")
            check(#Q.faults == 0, "serveur FR : appels conformes (" .. table.concat(Q.faults, " ; ") .. ")")
            -- le nom de la chaîne enregistrée au chargement : déjà traduit
            local Q2 = boot((function()
                local R = newProcess("server", newWorld(), { moddata = siteData("B", false), worldNumber = 77 })
                R.lang, R.noModText = "FR", true
                return R
            end)(), { newGame = true })
            check(Q2.channels[243000] and Q2.channels[243000]._name == "Balise de d\195\169tresse", "serveur FR : chaîne enregistrée en français")
            -- getTextOrNull qui rend la clé : nos fichiers quand même
            Q, S = server("ES_MX", "key")
            check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Baliza de socorro", "serveur ES_MX (clé rendue) : nos fichiers")
            Q, S = server("AR")
            check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Baliza de socorro", "serveur AR (0.5.5) : espagnol, nos fichiers")
            Q, S = server("RU")
            check(S.text("IGUI_KV_BeaconRadio", "beep") ~= "beep" and S.text("IGUI_KV_BeaconRadio", "beep"):find("\208\191", 1, true) ~= nil,
                "serveur RU : radio en russe (UTF-8)")
            -- anglais, langue inconnue : pas de lecture, texte de repli
            for _, lang in ipairs({ "EN", "DE", "KO" }) do
                Q, S = server(lang)
                check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Distress beacon", "serveur " .. lang .. " : anglais")
                local reads = 0
                for _, c in pairs(Q.modReads) do reads = reads + c end
                check(reads == 0, "serveur " .. lang .. " : aucun fichier ouvert (" .. reads .. ")")
            end
            -- fichier absent ou illisible : anglais, pas d'erreur
            Q, S = server("FR"); Q.noModFiles = true
            check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Distress beacon", "fichier absent : anglais")
            Q, S = server("PTBR"); Q.readerError = true
            check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Distress beacon", "fichier illisible : anglais")
            check(S.text("IGUI_KV_BeaconRadio", "beep") == "beep" and Q.modReads["media/lua/shared/Translate/PTBR/IG_UI.json"] == 1,
                "fichier illisible : pas relu à chaque texte")
            -- Translator absent ou en panne : anglais
            Q, S = server("FR"); Q.env.Translator = nil
            check(S.lang() == "EN" and S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "Distress beacon", "sans Translator : anglais")
            -- solo (le jeu a nos traductions) : la sienne, sans lire nos fichiers
            Q, S = server("FR", false)
            check(S.text("IGUI_KV_BeaconChannel", "Distress beacon") == "T:IGUI_KV_BeaconChannel" and Q.modReads[FR_FILE] == nil,
                "traduction du jeu présente : elle d'abord")
            -- S.LANGS = nos dossiers Translate ; chaque fichier se lit et donne les deux textes ; EN = les textes de repli
            local dirs, n = {}, 0
            local pipe = io.popen('ls "' .. MEDIA .. '/lua/shared/Translate"')
            for d in pipe:lines() do dirs[d] = true; n = n + 1 end
            pipe:close()
            local same = n > 0
            for d in pairs(dirs) do if not S.LANGS[d] then same = false end end
            for d in pairs(S.LANGS) do if not dirs[d] then same = false end end
            check(same, "S.LANGS = les dossiers Translate du mod (" .. n .. ")")
            for d in pairs(dirs) do
                local t = S.parseJson(readFile(MEDIA .. "/lua/shared/Translate/" .. d .. "/IG_UI.json") or "")
                for _, k in ipairs({ "IGUI_KV_BeaconChannel", "IGUI_KV_BeaconRadio" }) do
                    check(type(t[k]) == "string" and #t[k] > 0, d .. " : " .. k .. " lu par S.parseJson")
                end
                if d == "EN" then
                    check(t.IGUI_KV_BeaconChannel == "Distress beacon" and t.IGUI_KV_BeaconRadio == "beep... ... beep... ... beep...",
                        "EN = textes de repli du code")
                end
            end
            check(SRC.server:find('S.text("IGUI_KV_BeaconChannel", "Distress beacon")', 1, true) and
                  SRC.server:find('S.text("IGUI_KV_BeaconRadio", "beep... ... beep... ... beep...")', 1, true), "code : textes de repli")
            local t = S.parseJson('{\n  "a": "x \\"y\\" z",\n  "b": "1\\n2\\t3\\\\",\n  "c":"",\n  "d" : "ok"\n}')
            check(t.a == 'x "y" z' and t.b == "1\n2\t3\\" and t.c == "" and t.d == "ok", "S.parseJson : guillemets, \\n, \\t, \\\\, vide")
        end
        check(P.logged("channel 243.0 MHz registered"), "journal : chaîne enregistrée")
        -- partie existante : la chaîne revient au chargement suivant (rien dans la sauvegarde)
        local again = boot(newProcess("solo", W, { moddata = P.moddata, worldNumber = 77 }), { newGame = false })
        check(again.addChannelCalls == 1 and again.channels[243000] and again.env.KnoxVisitor.Beacon.server.channel ==
              again.channels[243000], "partie existante : chaîne enregistrée au chargement")
        -- fréquence déjà prise par un autre mod
        local taken = boot(newProcess("solo", newWorld(), { moddata = siteData("B", false), worldNumber = 77 }), { otherChannel = true })
        check(taken.channels[243000]._guid == "OTHER-1", "fréquence prise : la chaîne de l'autre mod reste")
        check(taken.env.KnoxVisitor.Beacon.server.channel == nil and taken.logged("already used"), "fréquence prise : pas de chaîne, une ligne")
        -- site coupé au chargement
        -- site coupé au chargement (0.5.1) : la chaîne existe quand même, muette tant qu'il n'y a pas de site
        local off = boot(newProcess("solo", newWorld(), { moddata = {}, sandbox = { SiteEnabled = false } }))
        check(off.channels[243000] ~= nil and off.env.KnoxVisitor.Beacon.server.channel == off.channels[243000],
            "site coupé : chaîne enregistrée quand même")
        run(off.W or newWorld(), { off }, 2)
        check(off.channels[243000]._airing == nil, "site coupé, pas de site : chaîne muette")
    end

    -------------------------------------------------------------------------------- 3. le point du monde
    say("== 3. le point du copilote : une fois, selon le nombre du monde, le même après un arrêt brutal")
    do
        local W = newWorld()
        local P = boot(newProcess("solo", W, { moddata = siteData("B", false), worldNumber = 4242 }))
        local list = SPOTS.B
        local want = list[expectedIndex(4242, "B", #list)]
        run(W, { P }, 1)
        local b = P.moddata[SITE_MODDATA].beacon
        check(b and b.tx == want.x and b.ty == want.y and b.spot == "B", "point attendu dès la première minute, site pas commencé")
        run(W, { P }, 30)
        check(P.logCount("copilot's point") == 1, "point choisi une seule fois (" .. P.logCount("copilot's point") .. ")")
        -- arrêt brutal : le ModData global perdu, même calcul
        local lost = boot(newProcess("solo", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        run(W, { lost }, 1)
        local b2 = lost.moddata[SITE_MODDATA].beacon
        check(b2 and b2.tx == want.x and b2.ty == want.y, "ModData perdu : le même point")
        -- des mondes différents : des points différents
        local seen, distinct = {}, 0
        for n = 1, 60 do
            local Q = boot(newProcess("solo", newWorld(), { moddata = siteData("B", false), worldNumber = n * 7919 }))
            run(Q.W, { Q }, 1)
            local bq = Q.moddata[SITE_MODDATA].beacon
            local e = list[expectedIndex(n * 7919, "B", #list)]
            check(bq and bq.tx == e.x and bq.ty == e.y, "monde " .. n .. " : point attendu")
            if bq and not seen[bq.tx .. "," .. bq.ty] then seen[bq.tx .. "," .. bq.ty] = true; distinct = distinct + 1 end
        end
        check(distinct == #list, "60 mondes : tous les points de l'endroit servent (" .. distinct .. "/" .. #list .. ")")
        -- pièces de bâtiment autour du point (mod de carte) : le suivant
        local i0 = expectedIndex(4242, "B", #list)
        local nextOne = list[i0 % #list + 1]
        local R = boot(newProcess("solo", newWorld(), { moddata = siteData("B", false), worldNumber = 4242,
                                                         rooms = { { x = want.x + 20, y = want.y - 20 } } }))
        run(R.W, { R }, 1)
        local br = R.moddata[SITE_MODDATA].beacon
        check(br and br.tx == nextOne.x and br.ty == nextOne.y and R.logged("skipped: building rooms"), "pièces autour : point suivant")
        local far = boot(newProcess("solo", newWorld(), { moddata = siteData("B", false), worldNumber = 4242,
                                                           rooms = { { x = want.x + 40, y = want.y } } }))
        run(far.W, { far }, 1)
        check(far.moddata[SITE_MODDATA].beacon.tx == want.x, "pièce à 40 cases : le point reste")
        local rooms = {}
        for _, c in ipairs(list) do table.insert(rooms, { x = c.x, y = c.y }) end
        local all = boot(newProcess("solo", newWorld(), { moddata = siteData("B", false), worldNumber = 4242, rooms = rooms }))
        run(all.W, { all }, 1)
        check(all.moddata[SITE_MODDATA].beacon.tx == want.x and all.logged("first one kept"), "tous pris : le premier, une ligne")
        -- sans nombre du monde : le premier point (jamais de hasard)
        local none = boot(newProcess("solo", newWorld(), { moddata = siteData("E", false) }))
        run(none.W, { none }, 1)
        check(none.moddata[SITE_MODDATA].beacon.tx == SPOTS.E[1].x and #none.faults == 0, "sans nombre du monde : le premier point")
        -- pas d'endroit tiré : rien
        local early = boot(newProcess("solo", newWorld(), { moddata = {}, worldNumber = 3 }))
        run(early.W, { early }, 5)
        check(early.moddata[SITE_MODDATA] == nil or early.moddata[SITE_MODDATA].beacon == nil, "pas d'endroit : pas de point")
        -- les 9 endroits
        for id in pairs(SPOTS_BASE) do
            local Q = boot(newProcess("solo", newWorld(), { moddata = siteData(id, true), worldNumber = 99 }))
            run(Q.W, { Q }, 1)
            local bq = Q.moddata[SITE_MODDATA].beacon
            local e = SPOTS[id][expectedIndex(99, id, #SPOTS[id])]
            check(bq and bq.tx == e.x and bq.ty == e.y, id .. " : point attendu")
        end
    end

    -------------------------------------------------------------------------------- 4. les objets
    say("== 4. la voile, la trousse et la balise : posées une fois, fenêtre chargée, arrêt brutal, cases refusées")
    do
        local list = SPOTS.B
        local want = list[expectedIndex(4242, "B", #list)]
        local W = newWorld()
        W.box = { 0, 0, 1, 1 }                                  -- rien de chargé
        local P = boot(newProcess("solo", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        W.fill(want.x, want.y, 9)
        run(W, { P }, 5)
        check(#W.items() == 0, "fenêtre pas chargée : rien")
        W.box = { want.x - 6, want.y - 6, want.x + 5, want.y + 6 }    -- une colonne manque
        run(W, { P }, 3)
        check(#W.items() == 0, "fenêtre à moitié chargée : rien")
        W.box = nil
        local marked = nil
        P.onWorldItem = function(sq, item)
            if marked == nil then
                local b = P.moddata[SITE_MODDATA].beacon
                marked = sq._md.KV_beacon ~= nil and b and b.placed == true
            end
        end
        run(W, { P }, 1)
        local items = W.items()
        check(#items == 8, "8 objets (" .. #items .. ")")
        check(marked == true, "drapeau et marque de la case AVANT les objets")
        local sq = W.at(want.x, want.y)
        check(sq and #sq._items == 8 and sq._md.KV_beacon == 1, "tous sur la case du centre, marquée")
        local kinds = {}
        for _, it in ipairs(sq and sq._items or {}) do kinds[#kinds + 1] = it.t end
        local KIT = { "Base.FirstAidKit_Military", "Base.CanteenMilitary", "Base.HandTorch", "Base.HuntingKnife",
                      "Base.Matches", "Base.Whistle" }
        check(kinds[1] == "Base.Sheet", "sans Knox Parachute : la voile est un drap du jeu (" .. tostring(kinds[1]) .. ")")
        for i, t in ipairs(KIT) do check(kinds[i + 1] == t, "trousse " .. i .. " : " .. t) end
        check(kinds[8] == "KnoxVisitor.DistressBeacon", "la balise en dernier")
        if sq and #sq._items == 8 then
            local its = sq._items
            for i = 3, 7 do check(its[i].x > its[i - 1].x and its[i].y == its[2].y, "trousse en rang, du plus grand au plus petit, vers l'est") end
            check(its[2].y > its[1].y + 0.3, "trousse au sud de la voile")
            check(its[8].x == its[1].x and its[8].y == its[1].y and its[8].h > its[1].h, "balise posée sur la voile")
        end
        local b = P.moddata[SITE_MODDATA].beacon
        check(b.placed and b.x == want.x and b.y == want.y and P.logged("copilot's things at"), "noté : placé, case exacte, journal")
        run(W, { P }, 30)
        check(#W.items() == 8, "pas d'autre objet ensuite")
        -- rechargement normal et arrêt brutal (ModData global perdu)
        local again = boot(newProcess("solo", W, { moddata = P.moddata, worldNumber = 4242 }))
        run(W, { again }, 5)
        check(#W.items() == 8, "rechargé : rien en double")
        local lost = boot(newProcess("solo", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        run(W, { lost }, 5)
        local bl = lost.moddata[SITE_MODDATA].beacon
        check(#W.items() == 8 and bl.placed and bl.recovered and bl.x == want.x and lost.logged("already in the world"),
            "ModData perdu : case marquée retrouvée, rien en double")
        -- Knox Parachute : le « Parachute à replier »
        local W2 = newWorld()
        W2.fill(want.x, want.y, 7)
        local K = boot(newProcess("solo", W2, { moddata = siteData("B", true), worldNumber = 4242, kp = true }))
        run(W2, { K }, 1)
        local s2 = W2.at(want.x, want.y)
        check(s2 and s2._items[1] and s2._items[1].t == "KnoxParachute.ParachuteUsed", "avec Knox Parachute : Parachute à replier")
        -- cases refusées : le centre, puis les premières de la spirale
        local bad = { [want.x .. "," .. want.y] = "water", [want.x .. "," .. (want.y - 1)] = "road",
                      [(want.x - 1) .. "," .. want.y] = "site", [(want.x + 1) .. "," .. want.y] = "indoor",
                      [want.x .. "," .. (want.y + 1)] = "roofless", [(want.x - 1) .. "," .. (want.y - 1)] = "tree",
                      [(want.x + 1) .. "," .. (want.y - 1)] = "rock", [(want.x - 1) .. "," .. (want.y + 1)] = "fence",
                      [(want.x + 1) .. "," .. (want.y + 1)] = "nofloor" }
        local W3 = newWorld()
        W3.fill(want.x, want.y, 7, function(x, y) return bad[x .. "," .. y] end)
        W3.at(want.x, want.y - 2)._vehicle = {}            -- un véhicule sur la première case libre de la spirale
        W3.at(want.x - 2, want.y)._objs[2] = IsoObject.make({ _sprite = Sprite.make({ _name = "f_bushes_1_10" }) })
        local Q = boot(newProcess("solo", W3, { moddata = siteData("B", true), worldNumber = 4242 }))
        run(W3, { Q }, 1)
        local e = expectedFirst(want.x, want.y, function(x, y)
            return bad[x .. "," .. y] == nil and not (x == want.x and y == want.y - 2)
        end)
        local bq = Q.moddata[SITE_MODDATA].beacon
        check(bq.x == e.x and bq.y == e.y, string.format("cases refusées : %d,%d attendu (%s,%s)", e.x, e.y, tostring(bq.x), tostring(bq.y)))
        check(e.x == want.x - 2 and e.y == want.y, "le véhicule écarte sa case ; le buisson bas est accepté ; à égalité, l'ouest d'abord")
        -- que des arbres : une case avec un arbre (second choix)
        local W4 = newWorld()
        W4.fill(want.x, want.y, 7, function(x, y)
            if x == want.x + 3 and y == want.y + 3 then return "grass" end
            if x == want.x and y == want.y + 1 then return "water" end
            return "tree"
        end)
        local T = boot(newProcess("solo", W4, { moddata = siteData("B", true), worldNumber = 4242 }))
        run(W4, { T }, 1)
        local bt = T.moddata[SITE_MODDATA].beacon
        check(bt.x == want.x + 3 and bt.y == want.y + 3, "une case propre loin du centre passe avant les arbres")
        local W5 = newWorld()
        W5.fill(want.x, want.y, 7, function(x, y) return (x == want.x and y == want.y) and "water" or "tree" end)
        local T2 = boot(newProcess("solo", W5, { moddata = siteData("B", true), worldNumber = 4242 }))
        run(W5, { T2 }, 1)
        local bt2 = T2.moddata[SITE_MODDATA].beacon
        check(bt2.x == want.x and bt2.y == want.y - 1, "que des arbres : la première case avec un arbre")
        -- rien de possible
        local W6 = newWorld()
        W6.fill(want.x, want.y, 7, function() return "water" end)
        local N = boot(newProcess("solo", W6, { moddata = siteData("B", true), worldNumber = 4242 }))
        run(W6, { N }, 3)
        local bn = N.moddata[SITE_MODDATA].beacon
        check(bn.placed and bn.none and #W6.items() == 0 and N.logCount("no free square") == 1, "aucune case : rien, une ligne")
        for _, Pr in ipairs({ P, again, lost, K, Q, T, T2, N }) do
            check(#Pr.faults == 0, "fautes : " .. table.concat(Pr.faults, " ; "))
            check(not Pr.logged("error"), "erreur au journal")
        end
    end

    -------------------------------------------------------------------------------- 5. l'émission et le chaud et froid
    say("== 5. l'émission sur 243,0 MHz et le « chaud et froid » (solo)")
    do
        local B0 = nil
        local W = newWorld()
        local P = boot(newProcess("solo", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        B0 = P.env.KnoxVisitor.Beacon
        local list = SPOTS.B
        local want = list[expectedIndex(4242, "B", #list)]
        -- les niveaux
        local cases = { { 0, 6 }, { 9.99, 6 }, { 10, 5 }, { 99, 5 }, { 100, 4 }, { 299, 4 }, { 300, 3 }, { 799, 3 },
                        { 800, 2 }, { 1500, 2 }, { 1500.5, 1 }, { 9000, 1 } }
        for _, c in ipairs(cases) do check(B0.level(c[1]) == c[2], "niveau à " .. c[1] .. " cases : " .. c[2]) end
        -- un joueur, une radio réglée sur 243,0 MHz
        local pl = newPlayer(P, want.x + 2000, want.y)
        local radio = radioItem(true, 243000)
        table.insert(pl._inv._items, radio)
        run(W, { P }, 2)
        check(P.channels[243000]._airing ~= nil or count(radio._dd._heard or {}, "T:IGUI_KV_BeaconRadio") > 0, "émission en cours")
        run(W, { P }, 20)
        local heard = count(radio._dd._heard or {}, "T:IGUI_KV_BeaconRadio")
        check(heard >= 20, "la radio entend la balise (" .. heard .. " lignes)")
        check(P.broadcastsMade <= 22 / 3 + 2, "une émission à la fois (" .. P.broadcastsMade .. ")")
        local fm = radioItem(true, 98000)
        local tv = radioItem(true, 243000, true)
        table.insert(pl._inv._items, fm)
        table.insert(pl._inv._items, tv)
        run(W, { P }, 6)
        check(fm._dd._heard == nil and tv._dd._heard == nil, "ni la radio FM ni la télé")
        -- chaud et froid : un bip par période, le texte et la couleur du niveau
        local function linesAt(dist, minutes)
            pl._x, pl._y = want.x + dist, want.y
            pl._lines = {}
            P.sounds = {}
            run(W, { P }, minutes)
            return pl._lines, P.sounds
        end
        for lv, dist in ipairs({ 2000, 1000, 500, 200, 50, 4 }) do
            local L = B0.LEVELS[lv]
            local lines, sounds = linesAt(dist, 16)                 -- 60 secondes réelles
            local maxLines = math.floor(60000 / L.period) + 1
            check(#lines >= 1 and #lines <= maxLines, string.format("niveau %d : %d lignes en 60 s (au plus %d)", lv, #lines, maxLines))
            local okText = true
            for _, l in ipairs(lines) do
                if l.text ~= "T:" .. L.text or l.r ~= L.color[1] or l.g ~= L.color[2] or l.b ~= L.color[3] then okText = false end
            end
            check(okText, "niveau " .. lv .. " : texte et couleur")
            for i = 2, #lines do check(lines[i].ms - lines[i - 1].ms >= L.period, "niveau " .. lv .. " : pas plus d'un bip par période") end
            check(#sounds == #lines, "niveau " .. lv .. " : un bip sonore par ligne")
            for _, s in ipairs(sounds) do check(s.name == "KV_BeaconBeep" and s.vol == L.volume, "niveau " .. lv .. " : son et volume") end
        end
        -- la radio éteinte, une autre fréquence, une télé, la radio dans un sac, mort
        radio._dd._on = false
        local l1 = linesAt(50, 8)
        check(#l1 == 0, "radio éteinte : rien")
        radio._dd._on, radio._dd._channel = true, 243200
        check(#linesAt(50, 8) == 0, "243,2 MHz : rien")
        radio._dd._channel = 243000
        table.remove(pl._inv._items, 1)                         -- la radio part dans un sac
        local bag = Item.make({ _t = "Base.Bag_ALICEpack", _inv = newContainer() })
        table.insert(bag._inv._items, radio)
        table.insert(pl._inv._items, bag)
        check(#linesAt(50, 8) == 0, "radio dans un sac : rien")
        local emittersBefore = P.emitters
        check(#linesAt(50, 8) == 0 and P.emitters == emittersBefore, "sans radio : pas de son")
        -- radios posées : à 3 cases oui, à 4 non ; télé jamais
        local tvw = worldRadio(P, math.floor(want.x + 50) + 1, want.y, true, 243000, true)
        check(#linesAt(50, 8) == 0, "télé posée sur 243,0 : rien")
        local far = worldRadio(P, math.floor(want.x + 50) + 4, want.y, true, 243000)
        check(#linesAt(50, 8) == 0, "radio posée à 4 cases : rien")
        local near = worldRadio(P, math.floor(want.x + 50) - 3, want.y + 3, true, 243000)
        check(#linesAt(50, 8) >= 1, "radio posée à 3 cases : bip")
        near._dd._on = false
        tvw._dd._on, far._dd._on = false, false
        -- 0.6.1 : la radio de bord du véhicule où le joueur est assis (le tracteur du convoi, une voiture de police)
        local function hamPart(on, channel)
            return VehiclePart.make({ _dd = DeviceData.make({ _on = on, _channel = channel }),
                                      _item = Item.make({ _t = "Base.HamRadio1" }) })
        end
        local veh = Vehicle.make({ _parts = { Radio = hamPart(true, 243000) } })
        pl._vehicle = veh
        check(#linesAt(50, 8) >= 1, "radio de bord sur 243,0 : bip")
        veh._parts.Radio._dd._on = false
        check(#linesAt(50, 8) == 0, "radio de bord éteinte : rien")
        veh._parts.Radio = hamPart(true, 98000)
        check(#linesAt(50, 8) == 0, "radio de bord sur 98,0 : rien")
        veh._parts.Radio = hamPart(true, 243000)
        veh._parts.Radio._item = nil
        check(#linesAt(50, 8) == 0, "radio de bord enlevée : rien")
        veh._parts.Radio = VehiclePart.make({ _item = Item.make({ _t = "Base.HamRadio1" }) })
        check(#linesAt(50, 8) == 0, "pièce radio sans appareil : rien")
        veh._parts = { KV_SpareTire = hamPart(true, 243000) }
        check(#linesAt(50, 8) == 0, "véhicule sans pièce « Radio » : rien")
        veh._parts = { Radio = hamPart(true, 243000) }
        pl._vehicle = nil
        check(#linesAt(50, 8) == 0, "descendu du véhicule : rien")
        table.insert(pl._inv._items, radio)
        pl._dead = true
        check(#linesAt(50, 8) == 0, "joueur mort : rien")
        pl._dead = false
        P.noEmitter = true
        check(#linesAt(50, 8) >= 1, "pas d'émetteur libre : le texte quand même")
        P.noEmitter = false
        check(#P.faults == 0, "fautes : " .. table.concat(P.faults, " ; "))
    end

    -------------------------------------------------------------------------------- 6. trouvée
    say("== 6. la balise ramassée : le signal s'arrête (solo), même après rechargement")
    do
        local W = newWorld()
        local list = SPOTS.B
        local want = list[expectedIndex(4242, "B", #list)]
        W.fill(want.x, want.y, 7)
        local P = boot(newProcess("solo", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        local pl = newPlayer(P, want.x + 3, want.y)
        local radio = radioItem(true, 243000)
        table.insert(pl._inv._items, radio)
        run(W, { P }, 12)
        local before = #pl._lines
        check(before >= 1, "près de la balise : des bips")
        local sq = W.at(want.x, want.y)
        local idx = nil
        for i, it in ipairs(sq._items) do if it.t == "KnoxVisitor.DistressBeacon" then idx = i end end
        local beacon = table.remove(sq._items, idx)
        local bag = Item.make({ _t = "Base.Bag_ALICEpack", _inv = newContainer() })
        table.insert(bag._inv._items, beacon.item)
        table.insert(pl._inv._items, bag)                       -- ramassée dans un sac porté
        run(W, { P }, 1)
        local b = P.moddata[SITE_MODDATA].beacon
        check(b.found and b.foundBy == "solo" and sq._md.KV_beacon == 2 and P.logged("picked up by solo"), "trouvée : notée, case marquée, journal")
        check(P.channels[243000]._airing == nil, "plus d'émission")
        local heardBefore = #(radio._dd._heard or {})
        pl._lines = {}
        run(W, { P }, 20)
        check(#pl._lines == 0 and #(radio._dd._heard or {}) == heardBefore, "plus de bip, plus rien sur 243,0")
        table.remove(pl._inv._items)                            -- la balise reposée ailleurs
        run(W, { P }, 5)
        check(P.moddata[SITE_MODDATA].beacon.found, "trouvée pour de bon")
        local again = boot(newProcess("solo", W, { moddata = P.moddata, worldNumber = 4242 }))
        local p2 = newPlayer(again, want.x + 3, want.y)
        table.insert(p2._inv._items, radioItem(true, 243000))
        run(W, { again }, 10)
        check(#p2._lines == 0 and again.channels[243000]._airing == nil, "rechargé : toujours muette")
        -- arrêt brutal après la trouvaille : le ModData global perdu, la case marquée 2 la rend muette
        local lost = boot(newProcess("solo", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        local p3 = newPlayer(lost, want.x + 3, want.y)
        table.insert(p3._inv._items, radioItem(true, 243000))
        run(W, { lost }, 10)
        local bl = lost.moddata[SITE_MODDATA].beacon
        check(bl.found and bl.recovered and lost.logged("already picked up") and #W.items() == 7, "ModData perdu : la case marquée 2 la rend muette, rien reposé")
        p3._lines = {}
        run(W, { lost }, 10)
        check(#p3._lines == 0, "ModData perdu : plus de bip")
        check(#P.faults == 0 and #again.faults == 0, "fautes")
    end

    -------------------------------------------------------------------------------- 6 ter. balise créée par un administrateur (0.7.5)
    do
        local W = newWorld()
        local list = SPOTS.B
        local want = list[expectedIndex(4242, "B", #list)]
        local S = boot(newProcess("server", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        W.server = S
        local function join(user, x, y)
            local C = boot(newProcess("client", W))
            C.serverPlayer = newPlayer(S, x, y, user)
            C.player = newPlayer(C, x, y, user)
            table.insert(W.clients, C)
            return C
        end
        local admin = join("admin", want.x + 6000, want.y + 3000)
        local bob = join("bob", want.x + 400, want.y)
        table.insert(bob.player._inv._items, radioItem(true, 243000))
        run(W, { S, admin, bob }, 16)
        table.insert(admin.serverPlayer._inv._items, Item.make({ _t = "KnoxVisitor.DistressBeacon" }))
        run(W, { S, admin, bob }, 2)
        bob.player._lines = {}
        run(W, { S, admin, bob }, 20)
        check(not S.moddata[SITE_MODDATA].beacon.found, "balise d'administrateur : la vraie passe pour trouvée")
        check(#bob.player._lines >= 1 and S.channels[243000]._airing ~= nil, "balise d'administrateur : la vraie s'est tue")
        -- la vraie, posée par une version d'avant (sans marque) : marquée quand sa case est chargée, puis trouvée
        W.fill(want.x, want.y, 7)
        run(W, { S, admin, bob }, 5)
        local sq = W.at(want.x, want.y)
        local idx = nil
        for k, it in ipairs(sq._items) do if it.t == "KnoxVisitor.DistressBeacon" then idx = k end end
        check(idx ~= nil and not S.moddata[SITE_MODDATA].beacon.found, "la vraie balise est posée")
        sq._items[idx].item._md = nil
        run(W, { S, admin, bob }, 2)
        local beacon = table.remove(sq._items, idx)
        table.insert(bob.serverPlayer._inv._items, beacon.item)
        run(W, { S, admin, bob }, 1)
        local b = S.moddata[SITE_MODDATA].beacon
        check(b.found and b.foundBy == "bob", "balise d'une version d'avant ramassée : pas trouvée par bob")
        check(#S.faults == 0 and #bob.faults == 0, "fautes")
    end

    -------------------------------------------------------------------------------- 7. la pile
    say("== 7. la pile : option « Pile de la balise » (jours de jeu depuis la mise en route de la balise, 0.5.1)")
    do
        -- since : heure de mise en route de la balise (0 = le début de la partie) ; false = pas encore de balise
        local function proc(sandbox, hours, since)
            local W = newWorld()
            local md = siteData("B", true)
            if since ~= false then md[SITE_MODDATA].beacon = { since = since or 0 } end
            local P = boot(newProcess("solo", W, { moddata = md, worldNumber = 4242, sandbox = sandbox, hours = hours }))
            return P, W
        end
        local P, W = proc({}, 30 * 24 - 2 / 60)
        run(W, { P }, 1)
        check(not P.moddata[SITE_MODDATA].beacon.dead and P.env.KnoxVisitor.Beacon.server.state().on, "30 jours (défaut) : encore en vie juste avant")
        run(W, { P }, 2)
        local b = P.moddata[SITE_MODDATA].beacon
        check(b.dead and not P.env.KnoxVisitor.Beacon.server.state().on and P.logged("battery dead after 30 days"), "30 jours : morte")
        check(P.channels[243000]._airing == nil, "pile morte : plus d'émission")
        P.sandbox.BeaconBatteryDays = 0
        run(W, { P }, 3)
        check(P.moddata[SITE_MODDATA].beacon.dead, "une pile morte ne revient pas")
        local Z = proc({ BeaconBatteryDays = 0 }, 100000)
        run(Z.W or newWorld(), { Z }, 2)
        check(not Z.moddata[SITE_MODDATA].beacon.dead, "0 = jamais")
        local F = proc({ BeaconBatteryDays = 5 }, 5 * 24 + 0.5)
        run(newWorld(), { F }, 1)
        check(F.moddata[SITE_MODDATA].beacon.dead, "5 jours : morte à 120 h")
        local B0 = P.env.KnoxVisitor.Beacon
        P.sandbox.BeaconBatteryDays = -3
        check(B0.batteryDays() == 0, "en dessous de 0 : 0")
        P.sandbox.BeaconBatteryDays = 999
        check(B0.batteryDays() == 365, "au-dessus de 365 : 365")
        P.sandbox.BeaconBatteryDays = nil
        check(B0.batteryDays() == 30, "défaut : 30")
        -- morte avant d'être trouvée : les objets sont quand même posés
        local Dd, Wd = proc({ BeaconBatteryDays = 1 }, 200)
        local want = SPOTS.B[expectedIndex(4242, "B", #SPOTS.B)]
        Wd.fill(want.x, want.y, 7)
        run(Wd, { Dd }, 1)
        check(Dd.moddata[SITE_MODDATA].beacon.dead and #Wd.items() == 8, "pile morte : la voile et la trousse sont là")
        -- 0.5.1 : une sauvegarde de 45 jours qui reçoit la balise (mise à jour) : elle arrive vivante, puis meurt 30 jours
        -- après sa mise en route.
        local O, Wo = proc({}, 45 * 24, false)
        run(Wo, { O }, 1)
        local ob = O.moddata[SITE_MODDATA].beacon
        check(ob and not ob.dead and math.abs((ob.since or -1) - 45 * 24) < 0.1 and O.env.KnoxVisitor.Beacon.server.state().on,
            "sauvegarde de 45 jours : la balise arrive vivante")
        O.hours = 75 * 24 - 0.1
        run(Wo, { O }, 1)
        check(not ob.dead, "sauvegarde de 45 jours : encore en vie juste avant 30 jours")
        O.hours = 75 * 24
        run(Wo, { O }, 1)
        check(ob.dead and O.logged("battery dead after 30 days"), "sauvegarde de 45 jours : morte 30 jours après sa mise en route")
        -- une balise de la 0.5.0 (pas de since) : l'heure est posée à son premier contrôle, pas de mort tout de suite
        local V, Wv = proc({}, 40 * 24, nil)
        run(Wv, { V }, 1)
        local vb = V.moddata[SITE_MODDATA].beacon
        check(vb.tx ~= nil and vb.dead, "balise mise en route au début d'une partie de 40 jours : morte (30 jours)")
        local V2, Wv2 = proc({}, 40 * 24, 0)
        run(Wv2, { V2 }, 1)
        local vb2 = V2.moddata[SITE_MODDATA].beacon
        vb2.dead, vb2.since = nil, nil            -- comme une balise de la 0.5.0 : point choisi, pas d'heure
        run(Wv2, { V2 }, 1)
        check(not vb2.dead and math.abs((vb2.since or -1) - 40 * 24) < 0.1, "balise de la 0.5.0 sans heure : heure posée au premier contrôle, encore en vie")
        -- 0.5.1 : balise glissée du sol directement dans un coffre (jamais dans un inventaire) : trouvée, muette pour tous
        local G, Wg = proc({}, 200, 200)
        local wantG = SPOTS.B[expectedIndex(4242, "B", #SPOTS.B)]
        Wg.fill(wantG.x, wantG.y, 7)
        run(Wg, { G }, 1)
        local gb = G.moddata[SITE_MODDATA].beacon
        local bsq
        for _, it in ipairs(Wg.items()) do if it.t == "KnoxVisitor.DistressBeacon" then bsq = it.sq end end
        check(gb.placed and bsq ~= nil and G.env.KnoxVisitor.Beacon.server.state().on, "balise posée, elle bipe")
        -- 0.7.3 : l'option « garder seulement la liste » n'efface rien de ce que le mod a posé
        local laid, kept = 0, 0
        for _, sq in pairs(Wg.squares) do
            for _, it in ipairs(sq._items) do laid = laid + 1; if it.item._kept == true then kept = kept + 1 end end
        end
        check(laid >= 8 and kept == laid, "objets du copilote gardés au sol : " .. kept .. " sur " .. laid)
        for _, it in ipairs(bsq._items) do if it.t == "KnoxVisitor.DistressBeacon" then it.item._kept = nil end end
        run(Wg, { G }, 2)
        for _, it in ipairs(bsq._items) do
            check(it.t ~= "KnoxVisitor.DistressBeacon" or it.item._kept == true, "balise posée avant la 0.7.3 : protégée au contrôle suivant")
        end
        check(not gb.found, "balise toujours sur sa case : pas trouvée")
        bsq:testTakeAway("KnoxVisitor.DistressBeacon")
        run(Wg, { G }, 1)
        check(gb.found and not G.env.KnoxVisitor.Beacon.server.state().on and G.logged("no longer on its square"),
            "balise glissée dans un coffre : trouvée, le signal s'arrête")
    end

    -------------------------------------------------------------------------------- 8. multijoueur
    say("== 8. multijoueur : serveur + 2 joueurs, joueur en retard, ordre des messages, trouvée par un joueur")
    do
        local W = newWorld()
        local list = SPOTS.B
        local want = list[expectedIndex(4242, "B", #list)]
        local S = boot(newProcess("server", W, { moddata = siteData("B", true), worldNumber = 4242 }))
        W.server = S
        local function join(name, x, y)
            local C = boot(newProcess("client", W))
            C.name = name
            local cp = newPlayer(C, x, y, name)
            C.serverPlayer = newPlayer(S, x, y, name)
            C.player = cp
            table.insert(W.clients, C)
            return C
        end
        local A = join("alice", want.x + 500, want.y)
        local Bc = join("bob", want.x + 50, want.y)
        local ra, rb = radioItem(true, 243000), radioItem(true, 243000)
        table.insert(A.player._inv._items, ra)
        table.insert(Bc.player._inv._items, rb)
        local procs = { S, A, Bc }
        run(W, procs, 1)
        check(A.env.KnoxVisitor.Beacon.client.state and A.env.KnoxVisitor.Beacon.client.state.on and
              A.env.KnoxVisitor.Beacon.client.state.x == want.x, "joueur : état reçu (le point)")
        run(W, procs, 16)
        check(#A.player._lines >= 1 and #Bc.player._lines >= 1, "les deux joueurs entendent la balise")
        check(A.player._lines[1].text == "T:IGUI_KV_BeaconBeep3" and Bc.player._lines[1].text == "T:IGUI_KV_BeaconBeep5",
            "chacun son niveau (500 et 50 cases)")
        check(count(ra._dd._heard or {}, "T:IGUI_KV_BeaconRadio") > 0, "joueur : l'émission arrive par le réseau")
        check(#S.sounds == 0 and #S.faults == 0, "serveur : aucun son, aucune faute")
        local states = 0
        for _, m in ipairs(A.received or {}) do if m.cmd == "beaconState" then states = states + 1 end end
        check(states <= 2, "pas d'état envoyé à chaque minute (" .. states .. ")")
        -- un joueur en retard : il demande, il reçoit (lui seul)
        local Lt = join("late", want.x + 200, want.y)
        table.insert(Lt.player._inv._items, radioItem(true, 243000))
        local aBefore = #(A.received or {})
        run(W, { S, A, Bc, Lt }, 1)
        check(Lt.sent == 1 and Lt.env.KnoxVisitor.Beacon.client.state and Lt.env.KnoxVisitor.Beacon.client.state.on,
            "joueur en retard : une demande, l'état reçu")
        check(#(A.received or {}) == aBefore, "la réponse ne part qu'à lui")
        run(W, { S, A, Bc, Lt }, 40)
        check(Lt.sent == 1, "plus de demande une fois l'état reçu (" .. tostring(Lt.sent) .. ")")
        -- les objets : posés par le serveur, reçus par les joueurs
        W.fill(want.x, want.y, 7)
        run(W, { S, A, Bc, Lt }, 1)
        check(#W.items() == 8 and A.worldItems == 8 and Bc.worldItems == 8, "objets posés par le serveur, reçus par tous")
        for _, C in ipairs({ A, Bc, Lt }) do
            local n = 0
            for _ in pairs(C.squares) do n = n + 1 end
            check(n == 0 and #C.faults == 0, C.name .. " : ne pose rien, aucune faute")
        end
        -- bob ramasse la balise : arrêt pour tous
        local sq = W.at(want.x, want.y)
        local idx = nil
        for i, it in ipairs(sq._items) do if it.t == "KnoxVisitor.DistressBeacon" then idx = i end end
        local it = table.remove(sq._items, idx)
        table.insert(Bc.serverPlayer._inv._items, it.item)
        table.insert(Bc.player._inv._items, Item.make({ _t = it.t }))
        run(W, { S, A, Bc, Lt }, 1)
        check(S.moddata[SITE_MODDATA].beacon.found and S.moddata[SITE_MODDATA].beacon.foundBy == "bob", "serveur : trouvée par bob")
        for _, C in ipairs({ A, Bc, Lt }) do
            check(C.env.KnoxVisitor.Beacon.client.state and C.env.KnoxVisitor.Beacon.client.state.on == false, C.name .. " : état « muette » reçu")
            C.player._lines = {}
        end
        local heard = #(ra._dd._heard or {})
        run(W, { S, A, Bc, Lt }, 20)
        for _, C in ipairs({ A, Bc, Lt }) do check(#C.player._lines == 0, C.name .. " : plus de bip") end
        check(#(ra._dd._heard or {}) == heard, "plus rien sur 243,0 chez les joueurs")
        -- messages dans le désordre : un état plus ancien est ignoré
        local W2 = newWorld()
        W2.order = "reverse"
        local S2 = boot(newProcess("server", W2, { moddata = siteData("B", true), worldNumber = 4242 }))
        W2.server = S2
        local C2 = boot(newProcess("client", W2))
        C2.serverPlayer = newPlayer(S2, want.x, want.y, "c2")
        C2.player = newPlayer(C2, want.x + 30, want.y, "c2")
        table.insert(W2.clients, C2)
        W2.fill(want.x, want.y, 7)
        minuteOf(S2)                                            -- état 1 (point), puis état 2 (case exacte) avant livraison
        S2.moddata[SITE_MODDATA].beacon.found = true            -- puis trouvée (état 3), même minute
        minuteOf(S2)
        deliver(W2)
        check(C2.env.KnoxVisitor.Beacon.client.state and C2.env.KnoxVisitor.Beacon.client.state.on == false,
            "désordre : le dernier état gagne")
        -- le serveur ne répond pas : la demande revient toutes les 30 secondes
        local W3 = newWorld()
        local C3 = boot(newProcess("client", W3))
        C3.player = newPlayer(C3, 0, 0, "c3")
        table.insert(W3.clients, C3)
        run(W3, { C3 }, 24)                                     -- 90 secondes, aucun serveur
        check(C3.sent == 3 or C3.sent == 4, "sans réponse : une demande toutes les 30 s (" .. tostring(C3.sent) .. ")")
    end

    -------------------------------------------------------------------------------- 9. sans site
    say("== 9. sans site : pas de balise ; site commencé puis option coupée : la balise reste")
    do
        local W = newWorld()
        local P = boot(newProcess("solo", W, { moddata = {}, sandbox = { SiteEnabled = false }, worldNumber = 5 }))
        local pl = newPlayer(P, 11440, 8416)
        table.insert(pl._inv._items, radioItem(true, 243000))
        run(W, { P }, 20)
        check((P.moddata[SITE_MODDATA] == nil or P.moddata[SITE_MODDATA].beacon == nil) and #pl._lines == 0, "site coupé : rien")
        -- endroit tiré, puis l'option coupée avant la construction : la balise se tait (pas de site)
        local W2 = newWorld()
        local Q = boot(newProcess("solo", W2, { moddata = siteData("B", false), worldNumber = 4242 }))
        run(W2, { Q }, 1)
        check(Q.env.KnoxVisitor.Beacon.server.state().on, "endroit tiré : la balise bipe")
        Q.sandbox.SiteEnabled = false
        run(W2, { Q }, 1)
        check(not Q.env.KnoxVisitor.Beacon.server.state().on and Q.channels[243000]._airing == nil, "option coupée avant la construction : muette")
        -- site commencé, puis option coupée : la balise continue (le site reste)
        local W3 = newWorld()
        local R = boot(newProcess("solo", W3, { moddata = siteData("B", true), worldNumber = 4242 }))
        R.sandbox.SiteEnabled = false
        run(W3, { R }, 2)
        check(R.env.KnoxVisitor.Beacon.server.state().on, "site commencé, option coupée ensuite : la balise bipe")
        -- une panne dans la minute : notée une fois, le jeu continue
        R.squareError = true
        local ok = pcall(run, W3, { R }, 2)
        check(ok and R.logCount("beacon: error") == 1, "panne : une ligne, pas d'arrêt")
    end

    -------------------------------------------------------------------------------- 10. réglage des radios du jeu
    say("== 10. les radios du jeu qui vont jusqu'à 243,0 MHz (media/scripts/generated/items/radio.txt)")
    do
        local rt = readFile(GAME .. "/scripts/generated/items/radio.txt")
        if rt then
            local function range(name)
                local body = rt:match("\n%s*item " .. name .. "%s*\n%s*(%b{})")
                if not body then return nil end
                return tonumber(body:match("MinChannel = (%d+)")), tonumber(body:match("MaxChannel = (%d+)")), body
            end
            for _, n in ipairs({ "WalkieTalkie3", "WalkieTalkie4", "WalkieTalkie5", "ManPackRadio", "HamRadio1", "HamRadio2",
                                 "HamRadioMakeShift" }) do
                local a, b = range(n)
                check(a and a <= 243000 and b >= 243000, n .. " va jusqu'à 243,0 MHz")
                check(a and ((243000 - a) % 200) == 0, n .. " : 243,0 sur la grille de 0,2 MHz depuis le bas")
            end
            for _, n in ipairs({ "WalkieTalkie1", "WalkieTalkie2", "WalkieTalkieMakeShift", "RadioBlack", "RadioRed", "RadioMakeShift", "CDplayer" }) do
                local a, b = range(n)
                check(a and not (a <= 243000 and b >= 243000), n .. " ne va pas jusqu'à 243,0 MHz")
            end
            local _, _, w5 = range("WalkieTalkie5")
            local it = SRC.item
            check(w5 and w5:find("Icon = WalkieTalkieMilitary") and w5:find("StaticModel = WalkieTalkieUSArmy") and
                  w5:find("WorldStaticModel = WalkieTalkieUSArmy"), "le talkie-walkie militaire du jeu : icône et modèle")
        end
        local dr = readFile(GAME .. "/lua/server/radio/ISDynamicRadio.lua")
        if dr then
            check(dr:find("DynamicRadioChannel.new(v.name, v.freq, cat, v.uuid)", 1, true) and dr:find("_scriptManager:AddChannel(dynamicChannel,false)", 1, true)
                  and dr:find("Events.OnLoadRadioScripts.Add", 1, true) and dr:find("ChannelCategory.Military", 1, true),
                "le jeu crée ses chaînes de la même façon (ISDynamicRadio.lua)")
            check(dr:find("freq = {88000,108000}", 1, true), "fréquences en kHz (FM : 88000 à 108000)")
        end
    end

    -------------------------------------------------------------------------------- 11. fichiers
    say("== 11. objet, son, option, traductions, contrat avec le site, règles de Kahlua")
    do
        local it = SRC.item
        local body = it:match("item DistressBeacon%s*(%b{})") or ""
        for _, kv in ipairs({ "ItemType = base:normal", "Icon = WalkieTalkieMilitary", "StaticModel = WalkieTalkieUSArmy",
                              "WorldStaticModel = WalkieTalkieUSArmy", "Tooltip = Tooltip_KV_DistressBeacon",
                              "DisplayCategory = Communications" }) do
            check(body:find(kv, 1, true), "objet DistressBeacon : " .. kv)
        end
        check(it:find("module KnoxVisitor", 1, true), "objet dans le module KnoxVisitor")
        -- le son
        local snd = SRC.sounds:match("sound KV_BeaconBeep%s*(%b{})") or ""
        local file = snd:match("file = media/sound/([%w_]+%.wav)")
        check(file == "KV_BeaconBeep.wav", "son KV_BeaconBeep : fichier")
        local wav = file and readFile(MEDIA .. "/sound/" .. file)
        check(wav and wav:sub(1, 4) == "RIFF" and wav:sub(9, 12) == "WAVE", "son : fichier WAV présent")
        if wav then
            local ch, rate, bits = string.unpack("<I2", wav, 23), string.unpack("<I4", wav, 25), string.unpack("<I2", wav, 35)
            check(ch == 1 and rate == 44100 and bits == 16, "son : mono, 44 100 Hz, 16 bits")
        end
        -- l'option
        local o = SRC.sandbox:match("option KnoxVisitor%.BeaconBatteryDays%s*(%b{})") or ""
        check(o:find("page = KnoxVisitor", 1, true) and o:find("translation = KnoxVisitor_BeaconBatteryDays", 1, true) and
              o:find("type = integer", 1, true) and o:find("min = 0,", 1, true) and o:find("max = 365,", 1, true) and
              o:find("default = 30,", 1, true), "option BeaconBatteryDays : entier 0 à 365, 30 par défaut")
        local W = newWorld()
        local P = boot(newProcess("solo", W, { moddata = {} }))
        local B0 = P.env.KnoxVisitor.Beacon
        check(B0.DEFAULT_BATTERY_DAYS == tonumber(o:match("default = (%d+)")) and B0.MAX_BATTERY_DAYS == tonumber(o:match("max = (%d+)")),
            "défauts du Lua = défauts de l'option")
        -- traductions
        local keys = { "IGUI_KV_BeaconChannel", "IGUI_KV_BeaconRadio" }
        for _, L in ipairs(B0.LEVELS) do table.insert(keys, L.text) end
        local files = { IG_UI = keys, ItemName = { "KnoxVisitor.DistressBeacon" }, Tooltip = { "Tooltip_KV_DistressBeacon" },
                        Sandbox = { "Sandbox_KnoxVisitor_BeaconBatteryDays", "Sandbox_KnoxVisitor_BeaconBatteryDays_tooltip" } }
        for _, lang in ipairs({ "FR", "EN" }) do
            for f, ks in pairs(files) do
                local txt = (lang == "FR" and f == "IG_UI") and SRC.igui_fr or readFile(MEDIA .. "/lua/shared/Translate/" .. lang .. "/" .. f .. ".json") or ""
                for _, k in ipairs(ks) do
                    local v = txt:match('"' .. k:gsub("%.", "%%.") .. '"%s*:%s*"([^"]*)"')
                    check(v and #v > 0, lang .. " " .. f .. " : " .. k)
                    if v then
                        local low = v:lower()
                        check(not low:find("abattu") and not low:find("shot down") and not low:find("junior"), lang .. " " .. k .. " : mots interdits")
                    end
                end
            end
        end
        local tipFR = (readFile(MEDIA .. "/lua/shared/Translate/FR/Tooltip.json") or ""):match('"Tooltip_KV_DistressBeacon"%s*:%s*"([^"]*)"') or ""
        check(tipFR:find("243,0 MHz", 1, true) and tipFR:find("WHIPPOORWILL 2", 1, true), "infobulle FR : 243,0 MHz et WHIPPOORWILL 2")
        -- les objets posés existent
        if GAME_ITEMS then
            for _, t in ipairs({ "Base.Sheet", "Base.FirstAidKit_Military", "Base.CanteenMilitary", "Base.HandTorch",
                                 "Base.HuntingKnife", "Base.Matches", "Base.Whistle", "Base.WalkieTalkie5" }) do
                check(GAME_ITEMS[t], "objet du jeu : " .. t)
            end
        end
        local kp = readFile(KP_ITEMS_FILE)
        if kp then check(kp:find("\n%s*item ParachuteUsed%s*\n"), "Knox Parachute : ParachuteUsed existe") end
        -- contrat avec KV_SiteServer.lua
        for _, s in ipairs({ "Site.server = S", "S.data = data", "S.players = players", "function S.worldNumber()",
                             "function S.metaGrid()", "ModData.getOrCreate(Site.MODDATA)", "d.spot = spot.id",
                             "d.started = true" }) do
            check(SITE_SERVER_SRC:find(s, 1, true), "KV_SiteServer.lua contient « " .. s .. " »")
        end
        -- Kahlua
        for name, src in pairs({ shared = SRC.shared, server = SRC.server, client = SRC.client, spots = SRC.spots }) do
            local code = src:gsub("%-%-[^\n]*", "")
            check(not code:find("[^%w_]next%s*%(") and not code:find("math%.random") and not code:find("goto%s"),
                name .. " : ni next, ni math.random, ni goto")
            local ascii = true
            for str in code:gmatch('"([^"\n]*)"') do if str:find("[\128-\255]") then ascii = false end end
            check(ascii, name .. " : chaînes ASCII")
        end
        check(SRC.server:find("\nif isClient%(%) then return end\n"), "server/ : s'arrête chez un joueur")
    end
    return FAILS
end

---------------------------------------------------------------------------------------------------
local ok0, fails = pcall(run_all)
if not ok0 then print("ERREUR du banc : " .. tostring(fails)); os.exit(1) end
print(string.format("\ntest_balise : %d contrôles, %d échecs", CHECKS, fails))
if not RUN_MUT then os.exit(fails == 0 and 0 or 1) end

-- Mutations : chaque version cassée doit faire échouer le banc. { fichier, { { trouver, remplacer }, ... }, nom }
local MUTATIONS = {
    { "server", { { "if isClient() then return end", "" } }, "server/ tourne chez le joueur" },
    { "server", { { "function S.registerChannel(scriptManager)\n    local ch", "function S.registerChannel(scriptManager)\n    if not Site.enabled() then return nil end\n    local ch" } }, "0.5.1 : pas de chaîne quand l'option est coupée au chargement" },
    { "server", { { "if nowHours() - (tonumber(b.since) or 0) >= days * 24 then", "if nowHours() >= days * 24 then" } }, "0.5.1 : pile comptée depuis le début de la partie" },
    { "server", { { "    if b.since == nil then b.since = nowHours() end\n", "" } }, "0.5.1 : balise de la 0.5.0 sans heure" },
    { "server", { { "            if not b.found then S.checkGone(d) end\n", "" } }, "0.5.1 : balise glissée dans un coffre jamais trouvée" },
    { "server", { { "        if item and item:getFullType() == B.ITEM then\n", "        if item then\n" } }, "0.5.1 : n'importe quel objet au sol compte comme la balise" },
    { "server", { { "return KV.keepOnGround(objs:get(i)) ", "return " } }, "0.7.3 : balise déjà posée, effacée par le nettoyage" },
    { "server", { { "    KV.layDown(sq, item, pos[1], pos[2], pos[3])", "    sq:AddWorldInventoryItem(item, pos[1], pos[2], pos[3])" } }, "0.7.3 : affaires du copilote effacées par le nettoyage" },
    { "server", { { "scriptManager:AddChannel(ch, false)", "scriptManager:AddChannel(ch, true)" } }, "chaîne forcée sur la fréquence d'un autre" },
    { "server", { { "local got = scriptManager:getRadioChannel(B.UUID)", "local got = ch" } }, "chaîne pas relue" },
    { "server", { { "B.FREQ, ChannelCategory.Military, B.UUID", "B.FREQ, ChannelCategory.Radio, B.UUID" } }, "catégorie Radio" },
    { "server", { { "S.text(\"IGUI_KV_BeaconChannel\", \"Distress beacon\")", "\"Distress beacon\"" } }, "nom pas traduit" },
    { "server", { { "t ~= \"\" and t ~= key then return t end", "t ~= \"\" then return t end" } }, "0.5.2 : clé brute sur un serveur sans traductions" },
    { "server", { { "    local lang = S.lang()\n    if lang ~= \"EN\" and S.LANGS[lang] then\n        local own = S.own(lang)\n        if own and type(own[key]) == \"string\" and own[key] ~= \"\" then return own[key] end\n    end\n", "" } }, "0.5.4 : serveur en anglais (nos fichiers jamais lus)" },
    { "server", { { "FR = true, ", "" } }, "0.5.4 : FR absent de S.LANGS" },
    { "server", { { "lang ~= \"EN\" and S.LANGS[lang]", "lang ~= \"EN\"" } }, "0.5.4 : langue inconnue : fichier cherché" },
    { "server", { { "lang ~= \"EN\" and S.LANGS[lang]", "S.LANGS[lang]" } }, "0.5.4 : anglais lu dans le fichier" },
    { "server", { { "S.TRANSLATE .. lang .. \"/IG_UI.json\"", "S.TRANSLATE .. \"EN/IG_UI.json\"" } }, "0.5.4 : toujours le fichier anglais" },
    { "server", { { "S.MOD_ID = \"KnoxVisitor\"", "S.MOD_ID = \"Knox Visitor\"" } }, "0.5.4 : mauvais id de mod" },
    { "server", { { "if S.OWN[lang] == nil then", "if true then" } }, "0.5.4 : fichier relu à chaque texte" },
    { "server", { { "S.OWN[lang] = (ok and type(t) == \"table\") and t or false", "S.OWN[lang] = (ok and type(t) == \"table\") and t or nil" } }, "0.5.4 : fichier illisible relu à chaque texte" },
    { "server", { { "local ok, t = pcall(function()\n            local r = getModFileReader", "local ok, t = true, (function()\n            local r = getModFileReader" },
                  { "            return S.parseJson(table.concat(lines, \"\\n\"))\n        end)", "            return S.parseJson(table.concat(lines, \"\\n\"))\n        end)()" } }, "0.5.4 : lecture sans pcall" },
    { "server", { { "(e == \"n\" and \"\\n\")", "(e == \"n\" and \"n\")" } }, "0.5.4 : \\n mal lu" },
    { "server", { { "if s:sub(q, q) == '\"' then j = q + 1; break end", "j = q + 1; break" } }, "0.5.4 : \\\" coupe le texte" },
    { "server", { { "local ok, t = pcall(function() return getTextOrNull(key) end)\n    if ok and", "local ok, t = pcall(function() return getTextOrNull(key) end)\n    if false and" } }, "0.5.4 : traduction du jeu ignorée en solo" },
    { "server", { { "if ch:getAiringBroadcast() == nil then ch:setAiringBroadcast(S.makeBroadcast()) end", "ch:setAiringBroadcast(S.makeBroadcast())" } }, "une émission par minute" },
    { "server", { { "    elseif ch:getAiringBroadcast() ~= nil then\n        ch:setAiringBroadcast(nil)\n", "" } }, "émission pas coupée" },
    { "server", { { "b.tx ~= nil and not b.found and not b.dead", "b.tx ~= nil and not b.dead" } }, "trouvée : bipe encore" },
    { "server", { { "b.tx ~= nil and not b.found and not b.dead", "b.tx ~= nil and not b.found" } }, "pile morte : bipe encore" },
    { "server", { { "and not b.dead and S.allowed(d)", "and not b.dead" } }, "bipe sans site" },
    { "server", { { "(d.started == true or Site.enabled())", "Site.enabled()" } }, "site commencé puis coupé : muette" },
    { "server", { { "if n then start = KV.hash(", "if false then start = KV.hash(" } }, "toujours le premier point" },
    { "server", { { "if not S.roomsNear(grid, list[i]) then return list[i], i end", "do return list[i], i end" } }, "pièces ignorées" },
    { "server", { { "S.ROOM_R = 30 ", "S.ROOM_R = 3 " } }, "pièces cherchées trop près" },
    { "server", { { "    if b and b.tx then return b end\n    local c, i", "    local c, i" } }, "point refait chaque minute" },
    { "server", { { "    if md and md.KV_beacon then return \"ours\" end\n", "" } }, "case marquée ignorée" },
    { "server", { { "    if md and md.KV_sq then return \"no\" end\n", "" } }, "case du site prise" },
    { "server", { { " or sq:isWaterSquare()", "" } }, "eau acceptée" },
    { "server", { { "or not sq:isOutside() ", "" } }, "sous un toit accepté" },
    { "server", { { "or sq:getRoom() ~= nil ", "" } }, "pièce sans toit acceptée" },
    { "server", { { "if not fname or string.sub(fname, 1, 15) ~= \"blends_natural_\" then return \"no\" end", "" } }, "route acceptée" },
    { "server", { { "if sq:getVehicleContainer() ~= nil then return \"no\" end", "" } }, "véhicule accepté" },
    { "server", { { "                state = \"tree\"\n", "                return \"no\"\n" } }, "arbres jamais" },
    { "server", { { "                state = \"tree\"\n", "                state = \"ok\"\n" } }, "arbre comme une case propre" },
    { "server", { { "        if s == nil then return nil, \"wait\" end\n", "" } }, "fenêtre pas chargée ignorée" },
    { "server", { { "for _, want in ipairs({ \"ok\", \"tree\" }) do", "for _, want in ipairs({ \"tree\", \"ok\" }) do" } }, "arbres d'abord" },
    { "server", { { "if a[2] ~= b[2] then return a[2] < b[2] end", "if a[2] ~= b[2] then return a[2] > b[2] end" } }, "spirale : ordre en y" },
    { "server", { { "        return a[1] < b[1]\n", "        return a[1] > b[1]\n" } }, "spirale : ordre en x" },
    { "server", { { "if a[3] ~= b[3] then return a[3] < b[3] end", "" } }, "pas une spirale" },
    { "server", { { "    b.placed, b.x, b.y, b.z, b.placedAt = true, spot.x, spot.y, spot.z, nowHours()\n", "" },
                  { "    b.items = n\n", "    b.items = n\n    b.placed, b.x, b.y, b.z, b.placedAt = true, spot.x, spot.y, spot.z, nowHours()\n" } }, "drapeau posé après les objets" },
    { "server", { { "    sq:getModData().KV_beacon = 1\n", "" } }, "case pas marquée" },
    { "server", { { "and S.CANOPY_KP or S.CANOPY", "and S.CANOPY or S.CANOPY_KP" } }, "voile inversée" },
    { "server", { { "    if addAt(sq, B.ITEM, S.BEACON_AT) then n = n + 1 end\n", "" } }, "pas de balise" },
    { "server", { { "S.KIT_X = { 0.12, 0.27, 0.42, 0.56, 0.70, 0.84 }", "S.KIT_X = { 0.84, 0.70, 0.56, 0.42, 0.27, 0.12 }" } }, "trousse du plus petit au plus grand" },
    { "server", { { "S.BEACON_AT = { 0.42, 0.36, 0.1 }", "S.BEACON_AT = { 0.42, 0.36, 0.0 }" } }, "balise à côté de la voile" },
    { "server", { { "    elseif why == \"ours\" then", "    elseif why == \"jamais\" then" } }, "arrêt brutal non noté" },
    { "server", { { "    elseif why == \"none\" then", "    elseif why == \"jamais\" then" } }, "pas de renoncement" },
    { "server", { { "    if sq then sq:getModData().KV_beacon = 2 end\n", "" } }, "case pas marquée trouvée" },
    { "server", { { "        if sq and sq:getModData().KV_beacon == 2 and not b.found then", "        if false then" } }, "marque 2 pas relue" },
    { "server", { { "inv:getAllTypeRecurse(B.ITEM)", "inv:getAllType(B.ITEM)" } }, "sac porté pas fouillé" },
    { "server", { { "if l:get(i):getModData()[S.REAL] then return S.markFound(d, p) end", "return S.markFound(d, p)" } }, "0.7.5 : une balise d'administrateur éteint la vraie" },
    { "server", { { "            item:getModData()[S.REAL] = true ", "            local _ = true " } }, "0.7.5 : balise d'avant jamais marquée" },
    { "server", { { "(tonumber(b.since) or 0) >= days * 24 then", "(tonumber(b.since) or 0) >= days then" } }, "pile en heures" },
    { "server", { { "    if days <= 0 then return end\n", "" } }, "0 = morte tout de suite" },
    { "server", { { "        d.beacon.seq = (d.beacon.seq or 0) + 1\n", "" } }, "pas de numéro d'état" },
    { "server", { { "    if isServer() then sendServerCommand(Site.MODULE, B.CMD_STATE, st) end", "" } }, "état jamais envoyé" },
    { "server", { { "    if key == S.lastKey then return end\n", "" } }, "état envoyé chaque minute" },
    { "server", { { "    sendServerCommand(player, Site.MODULE, B.CMD_STATE, S.publicState(S.siteData()))", "    sendServerCommand(Site.MODULE, B.CMD_STATE, S.publicState(S.siteData()))" } }, "réponse à tous" },
    { "server", { { "Events.OnClientCommand.Add(S.onClientCommand)", "" } }, "joueur en retard ignoré" },
    { "server", { { "local ok, err = pcall(S.update)", "local ok, err = true, S.update()" } }, "erreur non rattrapée" },
    { "server", { { "KV.everyMinute(S.everyMinute)", "Events.EveryTenMinutes.Add(S.everyMinute)" } }, "toutes les 10 minutes" },
    { "server", { { "local start = 1\n", "local start = 2\n" } }, "sans nombre du monde : pas le premier" },
    { "client", { { "and not dd:getIsTelevision() ", "" } }, "télé acceptée" },
    { "client", { { "and dd:getChannel() == B.FREQ", "" } }, "toute fréquence" },
    { "client", { { "dd ~= nil and dd:getIsTurnedOn() and", "dd ~= nil and" } }, "radio éteinte acceptée" },
    { "client", { { "if instanceof(o, \"IsoWaveSignal\") and C.tuned(o:getDeviceData()) then return true end", "" } }, "radios posées ignorées" },
    { "client", { { "C.RANGE = 3 ", "C.RANGE = 4 " } }, "radios posées à 4 cases" },
    { "client", { { "if part ~= nil and part:getInventoryItem() ~= nil and C.tuned(part:getDeviceData()) then return true end", "" } }, "radio de bord ignorée" },
    { "client", { { "part:getInventoryItem() ~= nil and ", "" } }, "radio de bord enlevée acceptée" },
    { "client", { { "C.VEHICLE_PART = \"Radio\"", "C.VEHICLE_PART = \"KV_SpareTire\"" } }, "autre pièce du véhicule" },
    { "client", { { "    if due and now < due then return nil end\n", "" } }, "un bip à chaque contrôle" },
    { "client", { { "C.nextBeep[num] = now + L.period", "C.nextBeep[num] = now + C.TICK_MS" } }, "période fixe" },
    { "client", { { "    if id and id ~= 0 then e:setVolume(id, volume) end\n", "" } }, "volume fixe" },
    { "client", { { "e:playSoundImpl(C.SOUND, false, nil)", "e:playSoundImpl(C.SOUND, true, nil)" } }, "son en boucle" },
    { "client", { { "    if C.state and seq < (C.state.seq or 0) then return end\n", "" } }, "état ancien accepté" },
    { "client", { { "    if C.helloAt and now < C.helloAt then return end\n", "" } }, "demande à chaque seconde" },
    { "client", { { "    if isClient() then return C.state end\n", "    do return C.state end\n" } }, "solo sans état" },
    { "client", { { "L.color[1], L.color[2], L.color[3]", "1, 1, 1" } }, "couleur fixe" },
    { "client", { { "if p and not p:isDead() then", "if p then" } }, "joueur mort" },
    { "shared", { { "    if dist > 1500 then return 1 end", "    if dist >= 1500 then return 1 end" } }, "1500 cases : trop loin" },
    { "shared", { { "{ min = 10,   text", "{ min = 20,   text" } }, "niveau 5 à 20 cases" },
    { "shared", { { "    if n > B.MAX_BATTERY_DAYS then n = B.MAX_BATTERY_DAYS end\n", "" } }, "pile sans plafond" },
    { "shared", { { "B.DEFAULT_BATTERY_DAYS = 30", "B.DEFAULT_BATTERY_DAYS = 20" } }, "défaut 20 jours" },
    { "shared", { { "B.FREQ = 243000", "B.FREQ = 243200" } }, "243,2 MHz" },
    { "spots", { { "        { x = 11554, y = 8661,", "        { x = 11454, y = 8561," } }, "point trop près du site" },
    { "sandbox", { { "type = integer, min = 0, max = 365, default = 30,", "type = integer, min = 0, max = 365, default = 20," } }, "option : défaut 20" },
    { "item", { { "Icon = WalkieTalkieMilitary", "Icon = WalkieTalkieBudget" } }, "icône d'un autre talkie" },
    { "sounds", { { "file = media/sound/KV_BeaconBeep.wav", "file = media/sound/KV_BeaconBip.wav" } }, "son sans fichier" },
    { "igui_fr", { { "\"IGUI_KV_BeaconBeep4\": ", "\"IGUI_KV_BeaconBip4\": " } }, "traduction FR manquante" },
}
local ORIG = {}
for k, v in pairs(SRC) do ORIG[k] = v end
local killed, total = 0, 0
QUIET = ONLY == nil
for i, m in ipairs(MUTATIONS) do
  if (ONLY == nil and i % PARTS == PART) or ONLY == i then
    total = total + 1
    local src = ORIG[m[1]]
    local found = true
    for _, r in ipairs(m[2]) do
        local a, b = src:find(r[1], 1, true)
        if not a then found = false; break end
        src = src:sub(1, a - 1) .. r[2] .. src:sub(b + 1)
    end
    if not found then
        print(string.format("mutation %2d %-45s texte introuvable", i, m[3]))
    else
        SRC[m[1]] = src
        local ok, f = pcall(run_all)
        local dead = (not ok) or f > 0
        if dead then killed = killed + 1 end
        print(string.format("mutation %2d %-45s %s", i, m[3], dead and "tuée" or "SURVIT"))
        if not ok then print("  erreur : " .. tostring(f)) end
        SRC[m[1]] = ORIG[m[1]]
    end
  end
end
print(string.format("test_balise : %d mutations tuées sur %d", killed, total))
os.exit((fails == 0 and killed == total) and 0 or 1)
