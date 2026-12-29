-- Banc hors jeu du coffre de la semi-remorque M1000 en multijoueur (Knox Visitor 0.6.4) :
--   client/KnoxVisitor/KV_ConvoyCargoClient.lua  transfert du jeu enveloppé, geste, demande, réponse ;
--   server/KnoxVisitor/KV_ConvoyCargoServer.lua  vérifications et déplacement de l'objet par le serveur ;
--   shared/KnoxVisitor/KV_ConvoyRamps.lua        constantes, zone du coffre, rampes baissées ;
--   scripts/KnoxVisitor/KV_Convoy.txt            l'area TruckBed (lue ici) ; Translate/*  le texte « inventaire ».
--
-- Pourquoi : en multijoueur le jeu refuse tout transfert avec le conteneur d'un véhicule à plus de 5 cases de son
-- centre (banc du 17/12/2026), et le coffre se fouille à l'arrière (8 à 11 cases). Le serveur fait donc le transfert.
--
-- Plusieurs « jeux » tournent ensemble, chacun avec son Lua et ses faux objets STRICTS (une méthode ou une globale
-- absente plante avec son nom), d'après le jeu 42.23 (lua_api de pz-modkit ; media/lua du jeu :
-- client/TimedActions/ISInventoryTransferAction.lua, shared/TimedActions/ISBaseTimedAction.lua) :
--   - un serveur dédié (isServer vrai) et des joueurs (isClient vrai, une image toutes les 16 ms), ou une partie solo
--     (les deux faux : sendClientCommand déclenche OnClientCommand tout de suite) ;
--   - chaque jeu a ses objets (même id d'un jeu à l'autre) et ses conteneurs : coffre de la remorque, coffre du tracteur,
--     inventaire de chaque joueur, sacs, sol ; sendRemoveItemFromContainer / sendAddItemToContainer du serveur
--     arrivent chez chaque joueur après le temps du réseau (60 ms, W.lat), dans l'ordre d'envoi ; le jeu d'un joueur
--     garde l'objet (même id) qu'il déplace ainsi ; W.drop : le serveur ne reçoit plus rien ;
--   - le transfert du jeu (ISInventoryTransferAction) est une maquette : new(…) avec setmetatable(o, self) comme le
--     jeu, setOnComplete, forceComplete / forceStop, startActionAnim… ; en solo, son perform déplace l'objet ;
--   - ISBaseTimedAction.stop vide la file (resetQueue), ISBaseTimedAction.perform passe à l'action suivante ;
--   - la file : isValid puis waitToStart tant qu'elle n'a pas commencé (isValid faux : action retirée SANS stop, comme
--     le jeu, banc du 18/12/2026), start, puis isValid et update à chaque image ; perform après forceComplete, stop
--     après forceStop ou isValid faux ;
--   - KV.ConvoyRampsClient (say, speed, face, refreshLoot) et KV.ConvoyRampsServer (rolling) sont remplacés par des maquettes :
--     leurs vrais fichiers sont essayés par dev/test_rampes.lua.
-- Kahlua : ni next, ni math.huge dans le Lua du mod.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_coffre.lua [dossier media du mod]               tous les cas
--   lua dev/test_coffre.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end

local FILES = {
    core = MEDIA .. "/lua/shared/KnoxVisitor/KV_Core.lua",
    shared = MEDIA .. "/lua/shared/KnoxVisitor/KV_ConvoyRamps.lua",
    client = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyCargoClient.lua",
    server = MEDIA .. "/lua/server/KnoxVisitor/KV_ConvoyCargoServer.lua",
    script = MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt",
}
local ORIG = {}
for k, p in pairs(FILES) do ORIG[k] = readAll(p) end
local SRC = ORIG
local LANGS = { "AR", "CN", "EN", "ES", "ES_CL", "ES_MX", "FR", "PTBR", "RU" }

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

-- ---------------------------------------------------------------- la zone du coffre, lue dans le script

local function truckBed(script)
    local body = script:match("vehicle%s+KV_ArmyLowboyTrailer%s*(%b{})")
    if not body then return nil end
    local a, b, c, d = body:match("area%s+TruckBed%s*{%s*xywh%s*=%s*([-%d%.]+)%s+([-%d%.]+)%s+([-%d%.]+)%s+([-%d%.]+)")
    if not a then return nil end
    return { tonumber(a), tonumber(b), tonumber(c), tonumber(d) }
end

-- ---------------------------------------------------------------- le monde

local W
local TX, TY = 1000, 2000              -- la remorque, repère : x local -> x + TX, z local -> TY - z

local function toWorld(lx, lz) return TX + lx, TY - lz end

local function newWorld(opt)
    opt = opt or {}
    W = { now = 0, lat = 60, procs = {}, net = {}, faults = {}, kmh = 0, serverKmh = 0, drop = false,
          players = {}, area = truckBed(SRC.script), instant = false, itemLimit = 0, trading = {},
          seed = {
              -- id, type, poids, catégorie, où
              { 501, "Base.Bullets308Box", 0.6, "Item", "trunk" },
              { 502, "Base.Hammer", 1.5, "Weapon", "trunk" },
              { 503, "Base.WaterBottle", 1.2, "Food", "trunk" },
              { 504, "Base.Plank", 3.0, "Item", "trunk" },
              { 601, "Base.Bag_ALICEpack_Army", 1.0, "Container", "trunk" },
              { 701, "Base.Nails", 0.1, "Item", "inv:bob" },
              { 702, "Base.Pistol", 1.0, "Weapon", "inv:bob" },
              { 801, "Base.Bag_Schoolbag", 0.5, "Container", "inv:bob" },
              { 802, "Base.Apple", 0.2, "Food", "bag:801" },
              { 901, "Base.Rope", 0.5, "Item", "inv:alice" },
              { 951, "Base.Brick", 2.0, "Item", "floor" },
              { 961, "Base.TireIron", 1.0, "Item", "tractor" },
              { 971, "Base.Saw", 1.0, "Item", "trailer2" },
          },
          max = { trailer2 = 50, trunk = 200, ["inv:bob"] = 50, ["inv:alice"] = 50, ["bag:801"] = 3, ["bag:601"] = 30, floor = 999,
                  tractor = 100 } }
    for k, v in pairs(opt) do W[k] = v end
    return W
end

local function fault(msg) table.insert(W.faults, msg) end

local function putAt(user, lx, lz)
    local x, y = toWorld(lx, lz)
    W.players[user] = W.players[user] or { equipped = {}, worn = {}, hands = {} }
    W.players[user].x, W.players[user].y = x, y
end

local function putAtTrunk(user)
    local a = W.area
    putAt(user, a[1], a[2] - a[4] / 2 + 0.3)            -- au pied des rampes, dans la zone
end

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. "." .. tostring(k) .. " : absent du jeu simulé", 2) end })
end

-- ---------------------------------------------------------------- les objets et conteneurs d'un jeu

local Item, Cont = {}, {}

local function newItem(P, id, ftype, w, cat)
    local it = setmetatable({ _id = id, _type = ftype, _w = w, _cat = cat, _P = P, _fav = false, _delta = 0 }, Item)
    P.byId[id] = it
    return it
end

Item.__index = function(self, k)
    local m = rawget(Item, "methods")[k]
    if m ~= nil then return m end
    if type(k) == "string" and k:sub(1, 1) == "_" then return nil end      -- champs du banc
    error("InventoryItem." .. tostring(k) .. " : absent du jeu simulé", 2)
end
Item.methods = {
    getID = function(self) return self._id end,
    getFullType = function(self) return self._type end,
    getType = function(self) return (self._type:gsub("^.*%.", "")) end,
    getCurrentUsesFloat = function(self) return self._uses end,
    getCondition = function(self) return self._cond end,
    setUsedDelta = function(self, d) self._uses = d end,
    setCondition = function(self, n) self._cond = n end,
    setFavorite = function(self, b) self._fav = b end,
    getActualWeight = function(self) return self._w end,
    getWeight = function(self) return self._w end,
    isFavorite = function(self) return self._fav end,
    setJobDelta = function(self, d) self._delta = d end,
    getContainer = function(self) return self._container end,
    getCategory = function(self) return self._cat end,
    getInventory = function(self)
        if self._cat ~= "Container" then error("getInventory : " .. self._type .. " n'est pas un sac (InventoryContainer)", 2) end
        return self._inv
    end,
    getName = function(self) return self._type end,
}

Cont.__index = function(self, k)
    local m = rawget(Cont, "methods")[k]
    if m ~= nil then return m end
    if type(k) == "string" and k:sub(1, 1) == "_" then return nil end      -- champs du banc
    error("ItemContainer." .. tostring(k) .. " : absent du jeu simulé", 2)
end

local function newCont(P, key, ctype, parent, max, owner, holder)
    local c = setmetatable({ _key = key, _type = ctype, _parent = parent, _max = max, _owner = owner, _holder = holder,
                             _items = {}, _P = P }, Cont)
    P.conts[key] = c
    return c
end

local function weightOf(c)
    local w = 0
    for _, it in ipairs(c._items) do w = w + it._w end
    return w
end

Cont.methods = {
    getType = function(self) return self._type end,
    getParent = function(self) return self._parent end,
    getItems = function(self)
        local items = self._items
        return strict("ArrayList", { size = function() return #items end, get = function(_, i) return items[i + 1] end,
                                     isEmpty = function() return #items == 0 end })
    end,
    contains = function(self, item)
        for _, it in ipairs(self._items) do if it == item then return true end end
        return false
    end,
    -- ce conteneur est-il dans l'objet (le sac lui-même ou un sac dedans) ?
    isInside = function(self, item)
        local c = self
        while c ~= nil do
            if c._holder == item then return true end
            c = c._holder ~= nil and c._holder._container or nil
        end
        return false
    end,
    hasRoomFor = function(self, chr, item)
        if type(chr) ~= "table" or chr._user == nil then error("hasRoomFor(personnage, objet)", 2) end
        return weightOf(self) + item._w <= self._max
    end,
    isInCharacterInventory = function(self, chr)
        local c = self
        while c ~= nil do
            if c._owner ~= nil then return c._owner == chr._user end
            c = c._holder ~= nil and c._holder._container or nil
        end
        return false
    end,
    getContainingItem = function(self) return self._holder end,
    getItemWithID = function(self, id)
        if type(id) ~= "number" then error("getItemWithID(int) : " .. type(id), 2) end
        for _, it in ipairs(self._items) do if it._id == id then return it end end
        return nil
    end,
    getItemWithIDRecursiv = function(self, id)
        if type(id) ~= "number" then error("getItemWithIDRecursiv(int) : " .. type(id), 2) end
        for _, it in ipairs(self._items) do
            if it._id == id then return it end
            if it._inv ~= nil then
                local f = it._inv:getItemWithIDRecursiv(id)
                if f ~= nil then return f end
            end
        end
        return nil
    end,
    DoRemoveItem = function(self, item)
        for i, it in ipairs(self._items) do
            if it == item then
                table.remove(self._items, i)
                item._container = nil
                return
            end
        end
        fault("DoRemoveItem : objet absent de " .. self._key .. " chez " .. self._P.name)
    end,
    AddItem = function(self, item)
        if type(item) ~= "table" then error("AddItem(objet)", 2) end
        if item._container ~= nil then fault("AddItem : objet encore dans " .. item._container._key .. " chez " .. self._P.name) end
        table.insert(self._items, item)
        item._container = self
        return item
    end,
    getCapacityWeight = function(self) return weightOf(self) end,
    getMaxWeight = function(self) return self._max end,
}

-- le conteneur d'une clé dans un jeu : coffre, tracteur, sol, inventaire, sac
local function contOf(P, key)
    local c = P.conts[key]
    if c == nil then error("conteneur inconnu chez " .. P.name .. " : " .. key, 2) end
    return c
end

-- ---------------------------------------------------------------- un jeu (serveur, joueur ou solo)

local function makeVehicle(P, id, script, trunkKey, trunkType)
    local v
    local part = strict("VehiclePart", {
        getItemContainer = function() return P.conts[trunkKey] end,
        setContainerContentAmount = function(self, x)
            if P.kind == "client" then fault("setContainerContentAmount chez un joueur") end
            P.contentAmount = x
        end,
        getIndex = function() return 2 end,
    })
    v = strict("BaseVehicle(" .. id .. ")", {
        _class = "BaseVehicle",
        getId = function() return id end,
        getScriptName = function() return script end,
        getModData = function() return P.md end,
        isRemovedFromWorld = function() return W.removed == true and id == 300 end,
        getSquare = function() return strict("IsoGridSquare", {}) end,
        getPartById = function(self, pid) if pid == "TrailerTrunk" or pid == "TruckBed" then return part end return nil end,
        getWorldPos = function(self, lx, ly, lz, out)
            out._x, out._y = toWorld(lx, lz)
            return out
        end,
        getZ = function() return 0 end,
        isInArea = function(self, area, chr)
            if area ~= "TruckBed" or id ~= 300 then return false end
            local a = W.area
            local lx, lz = chr:getX() - TX, TY - chr:getY()
            return math.abs(lx - a[1]) <= a[3] / 2 and math.abs(lz - a[2]) <= a[4] / 2
        end,
    })
    newCont(P, trunkKey, trunkType, v, W.max[trunkKey])
    return v
end

local function makePlayer(P, user)
    W.players[user] = W.players[user] or { equipped = {}, worn = {}, hands = {} }
    local o = strict("IsoPlayer(" .. user .. ")", {
        _user = user, _class = "IsoPlayer",
        getX = function() return W.players[user].x end,
        getY = function() return W.players[user].y end,
        getVehicle = function() return W.players[user].inVehicle and P.tractor or nil end,
        getInventory = function() return P.conts["inv:" .. user] end,
        getUsername = function() return user end,
        getPlayerNum = function() return 0 end,
        getOnlineID = function() return user == "bob" and 11 or 12 end,
        -- comme le jeu : tenu en main ou porté ; equipped : équipé autrement (ni l'un ni l'autre)
        isEquipped = function(self, item)
            local w = W.players[user]
            return w.equipped[item._id] == true or w.hands[item._id] == true or w.worn[item._id] == true
        end,
        isHandItem = function(self, item) return W.players[user].hands[item._id] == true end,
        removeFromHands = function(self, item)
            if P.kind ~= "server" then fault("removeFromHands hors du serveur") end
            if item._container == nil then fault("removeFromHands : objet déjà sorti de l'inventaire") end
            W.players[user].hands[item._id] = nil
            W.unsynced = user
            return true
        end,
        isEquippedClothing = function(self, item) return W.players[user].worn[item._id] == true end,
        updateEquippedRadioFreq = function() P.radioRead = (P.radioRead or 0) + 1 end,
        isDead = function() return W.players[user].dead == true end,
        removeAttachedItem = function(self, item)
            if P.kind ~= "server" then fault("removeAttachedItem hors du serveur") end
            W.players[user].attached = (W.players[user].attached or {})
            W.players[user].attached[item._id] = nil
        end,
        isTimedActionInstant = function() return W.instant end,
        -- 0.7.5 : ce que l'action du jeu lit pour sa durée
        hasTrait = function(self, t) if t == nil then error("hasTrait(nil)", 2) end return (W.players[user].traits or {})[t] == true end,
        isWearingAwkwardGloves = function() return W.players[user].gloves == true end,
        getEmitter = function() return strict("Emitter", { playSound = function(self, s) P.sounds[#P.sounds + 1] = s return 1 end }) end,
    })
    P.playerObjs[user] = o
    newCont(P, "inv:" .. user, "none", o, W.max["inv:" .. user], user)
    return o
end

local function seedItems(P)
    -- les sacs d'abord (leurs conteneurs), puis le reste
    for pass = 1, 2 do
        for _, s in ipairs(W.seed) do
            local id, ftype, w, cat, where = s[1], s[2], s[3], s[4], s[5]
            local isBag = cat == "Container"
            if (pass == 1) == isBag then
                local c = P.conts[where]
                if c ~= nil then
                    local it = newItem(P, id, ftype, w, cat)
                    if isBag then it._inv = newCont(P, "bag:" .. id, "none", nil, W.max["bag:" .. id] or 10, nil, it) end
                    c:AddItem(it)
                end
            end
        end
    end
end

local function copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = copy(v) end
    return o
end

local function makeEnv(P)
    local m = {}
    for k, v in pairs(math) do m[k] = v end
    m.huge = nil
    local handlers = P.handlers
    local function event(name)
        return strict("Events." .. name, { Add = function(fn) table.insert(handlers[name], fn) end })
    end
    local env = {
        math = m, string = string, table = table, tostring = tostring, tonumber = tonumber, type = type,
        ipairs = ipairs, pairs = pairs, pcall = pcall, error = error, setmetatable = setmetatable,
        print = function(s) table.insert(P.prints, tostring(s)) end,
        isClient = function() return P.kind == "client" end,
        isServer = function() return P.kind == "server" end,
        getTimestampMs = function() return W.now end,
        getText = function(k) return k end,
        triggerEvent = function(name, a1, a2, a3)
            if P.kind ~= "solo" then fault("triggerEvent(" .. tostring(name) .. ") hors du solo") return end
            for _, h in ipairs(P.handlers[name] or {}) do h(a1, a2, copy(a3)) end
        end,
        Vector3f = strict("Vector3f", { new = function()
            local o = {}
            o.x = function(self) return self._x end
            o.y = function(self) return self._y end
            return o
        end }),
        instanceof = function(o, name)
            if type(o) ~= "table" then return false end
            if name == "BaseVehicle" then return o._class == "BaseVehicle" end
            if name == "InventoryContainer" then return getmetatable(o) == Item and o._cat == "Container" end
            if name == "Radio" then return getmetatable(o) == Item and o._cat == "Radio" end
            if name == "IsoGameCharacter" then return rawget(o, "_class") == "IsoPlayer" end
            error("instanceof : classe pas prévue : " .. tostring(name), 2)
        end,
        -- 0.7.2 : la fenêtre d'échange entre joueurs et la limite d'objets du serveur, comme le jeu (luautils.lua)
        ISTradingUI = strict("ISTradingUI", { GetUIForPlayer = function(chr)
            if P.kind ~= "client" then fault("ISTradingUI hors d'un joueur") end
            if not W.trading[chr._user] then return nil end
            return strict("ISTradingUI:instance", { isVisible = function() return W.trading[chr._user] == true end })
        end }),
        -- 0.7.2 : abri d'autrui, option SafehouseAllowLoot décochée (vraie règle du jeu : la case du centre du véhicule)
        SafeHouse = strict("SafeHouse", { isSafehouseAllowLoot = function(sq, chr)
            if sq == nil or chr == nil then error("isSafehouseAllowLoot(case, joueur)", 2) end
            return not (W.safehouse and W.safehouse ~= chr._user)
        end }),
        getServerOptions = function()
            return strict("ServerOptions", { getInteger = function(_, name)
                if name ~= "ItemNumbersLimitPerContainer" then error("option pas prévue : " .. tostring(name), 2) end
                return W.itemLimit
            end })
        end,
        luautils = strict("luautils", {
            findRootInventory = function(c)
                while c._holder ~= nil and c._holder._container ~= nil do c = c._holder._container end
                return c
            end,
            countItemsRecursive = function(list, n)
                for _, c in ipairs(list) do
                    for _, it in ipairs(c._items) do
                        n = n + 1
                        if it._inv ~= nil then n = n + P.env.luautils.countItemsRecursive({ it._inv }, 0) end
                    end
                end
                return n
            end,
        }),
        Events = strict("Events", { OnClientCommand = event("OnClientCommand"), OnServerCommand = event("OnServerCommand"),
                                    OnGameStart = event("OnGameStart") }),
        instanceItem = function(t)
            if P.kind == "client" then fault("instanceItem chez un joueur") end
            W.newId = (W.newId or 5000) + 1
            local it = newItem(P, W.newId, t, 0.1, "Item")
            it._made = true
            return it
        end,
        getVehicleById = function(id)
            if P.kind == "client" then fault("getVehicleById chez un joueur") end
            if id == 300 then return P.trailer end
            if id == 301 then return P.tractor end
            return nil
        end,
        sendClientCommand = function(player, module, cmd, args)
            if P.kind == "server" then fault("sendClientCommand sur le serveur") return end
            table.insert(P.sent, { module = module, cmd = cmd, args = copy(args), t = W.now })
            if P.kind == "solo" then
                for _, h in ipairs(P.handlers.OnClientCommand) do h(module, cmd, player, copy(args)) end
            elseif not W.drop then
                table.insert(W.net, { at = W.now + W.lat, to = W.server, kind = "cmd", user = player._user,
                                      module = module, cmd = cmd, args = copy(args) })
            end
        end,
        sendServerCommand = function(player, module, cmd, args)
            if P.kind ~= "server" then fault("sendServerCommand hors du serveur") return end
            table.insert(P.replies, { user = player._user, cmd = cmd, args = copy(args) })
            for _, c in ipairs(W.procs) do
                local mine = false
                for _, u in ipairs(c.users) do if u == player._user then mine = true end end
                if c.kind == "client" and mine and not W.drop then
                    table.insert(W.net, { at = W.now + W.lat, to = c, kind = "srv", module = module, cmd = cmd, args = copy(args) })
                end
            end
        end,
        sendRemoveItemFromContainer = function(cont, item)
            if P.kind ~= "server" then fault("sendRemoveItemFromContainer hors du serveur") return end
            if item._container ~= nil then fault("sendRemoveItemFromContainer : objet encore dans un conteneur") end
            for _, c in ipairs(W.procs) do
                if c.kind == "client" then
                    table.insert(W.net, { at = W.now + W.lat, to = c, kind = "remove", key = cont._key, id = item._id })
                end
            end
        end,
        sendEquip = function(player)
            if P.kind ~= "server" then fault("sendEquip hors du serveur") return end
            if W.unsynced == player._user then W.unsynced = nil end
        end,
        sendAddItemToContainer = function(cont, item)
            if P.kind ~= "server" then fault("sendAddItemToContainer hors du serveur") return end
            if item._container ~= cont then fault("sendAddItemToContainer : objet pas dans ce conteneur") end
            for _, c in ipairs(W.procs) do
                if c.kind == "client" then
                    table.insert(W.net, { at = W.now + W.lat, to = c, kind = "add", key = cont._key, id = item._id,
                                          ftype = item._type, w = item._w, cat = item._cat })
                end
            end
        end,
    }
    if P.kind ~= "server" then
        env.HaloTextHelper = strict("HaloTextHelper", {
            addBadText = function(player, text) table.insert(P.halos, text) end,
        })
        env.getPlayer = function() return P.playerObjs[P.users[1]] end
        env.getNumActivePlayers = function() return #P.users end
        env.getSpecificPlayer = function(i) return P.playerObjs[P.users[i + 1]] end
        env.ISInventoryPage = { renderDirty = false }
        env.CharacterTrait = strict("CharacterTrait", { DEXTROUS = "DEXTROUS", ALL_THUMBS = "ALL_THUMBS" })
        P.page = env.ISInventoryPage
        -- ISBaseTimedAction : stop vide la file (resetQueue), perform passe à la suivante (onCompleted)
        local Base = { Type = "ISBaseTimedAction" }
        Base.__index = Base
        function Base:derive(t)
            local o = setmetatable({ Type = t }, self)
            o.__index = o
            return o
        end
        function Base:isValidStart() return true end
        function Base.stop(self)
            self._baseStop = true
            for i = #P.queue, 1, -1 do table.remove(P.queue, i) end
        end
        function Base.perform(self)
            self._basePerform = true
            if P.queue[1] == self then table.remove(P.queue, 1) end
        end
        env.ISBaseTimedAction = Base
        -- ISInventoryTransferAction du jeu (maquette) : en multijoueur la fin vient d'une transaction (jamais ici :
        -- elle serait refusée à l'arrière de la remorque) ; en solo, perform déplace l'objet
        local A = Base:derive("ISInventoryTransferAction")
        function A:new(character, item, src, dest, time)
            local o = {}
            setmetatable(o, self)
            self.__index = self
            o.character, o.item, o.srcContainer, o.destContainer = character, item, src, dest
            o.maxTime = P.kind == "client" and -1 or 50
            o.loopedAction = true
            o.queueList = { { items = { item } } }
            o.stopOnWalk, o.stopOnRun = true, true
            o._vanillaNew = (o._vanillaNew or 0) + 1
            return o
        end
        function A:isValid() return self.srcContainer:contains(self.item) end
        function A:waitToStart() return false end
        function A:start() self._vanillaStart = true end
        function A:update()
            if P.kind == "client" then self._transaction = true return end
            self._t = (self._t or 0) + 16
            if self._t >= 500 then self._fc = true end
        end
        function A:perform()
            if P.kind ~= "client" then
                self.srcContainer:DoRemoveItem(self.item)
                self.destContainer:AddItem(self.item)
            end
            if self.onCompleteFunc then
                local a = self.onCompleteArgs
                self.onCompleteFunc(a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8])
            end
            Base.perform(self)
        end
        function A:stop() Base.stop(self) end
        function A:startActionAnim() self._anim = true end
        function A:stopLoopingSound() self._loopStopped = true end
        function A:playTransferCompleteSound(item) P.sounds[#P.sounds + 1] = "complete:" .. item._type end
        function A:forceComplete() self._fc = true end
        function A:forceStop() self._fs = true end
        function A:setOnComplete(fn, a1, a2, a3, a4, a5, a6, a7, a8)
            self.onCompleteFunc, self.onCompleteArgs = fn, { a1, a2, a3, a4, a5, a6, a7, a8 }
        end
        env.ISInventoryTransferAction = A
        env.ISTimedActionQueue = strict("ISTimedActionQueue", {
            add = function(a) table.insert(P.queue, a) return a end,
            getTimedActionQueue = function(player) return { current = P.queue[1], queue = P.queue } end,
        })
    end
    env.next = nil
    env._G = env
    setmetatable(env, { __index = function(_, k)
        if k == "KnoxVisitor" then return nil end
        error("globale absente du jeu simulé : " .. tostring(k), 2)
    end })
    return env
end

local function load1(P, key, name)
    local chunk, err = load(SRC[key], "=" .. name, "t", P.env)
    if not chunk then error("chargement de " .. name .. " : " .. tostring(err)) end
    chunk()
end

-- kind : "server", "client", "solo" ; users : joueurs de ce jeu
local function newProc(kind, users, name)
    local P = { kind = kind, users = users or {}, name = name or kind, md = copy(W.md or { KV_rampL = true, KV_rampR = true }),
                halos = {}, prints = {}, sent = {}, replies = {}, queue = {}, playerObjs = {}, sounds = {},
                byId = {}, conts = {}, refreshes = 0,
                handlers = { OnClientCommand = {}, OnServerCommand = {}, OnGameStart = {} } }
    P.env = makeEnv(P)
    P.trailer = makeVehicle(P, 300, "Base.KV_ArmyLowboyTrailer", "trunk", "TrailerTrunk")
    P.tractor = makeVehicle(P, 301, "Base.KV_M1070", "tractor", "TruckBed")
    P.other = makeVehicle(P, 302, "Base.Trailer", "trailer2", "TrailerTrunk")      -- une remorque du jeu
    newCont(P, "floor", "floor", nil, W.max.floor)
    for _, u in ipairs({ "bob", "alice" }) do makePlayer(P, u) end
    seedItems(P)
    table.insert(W.procs, P)
    if kind == "server" then W.server = P end
    load1(P, "core", "KV_Core.lua")
    load1(P, "shared", "KV_ConvoyRamps.lua")
    local KV = P.env.KnoxVisitor
    if kind ~= "server" then
        KV.ConvoyRampsClient = {
            say = function(player, key)
                if player == nil or type(key) ~= "string" or key == "bad" then return end
                P.env.HaloTextHelper.addBadText(player, P.env.getText(key))
            end,
            speed = function(v) return W.kmh end,
            face = function(chr, v) P.faced = v end,                                  -- 0.7.5
            refreshLoot = function() P.refreshes = P.refreshes + 1 end,
        }
        load1(P, "client", "KV_ConvoyCargoClient.lua")
    end
    -- le jeu d'un joueur charge aussi media/lua/server : le fichier doit s'y arrêter tout de suite
    load1(P, "server", "KV_ConvoyCargoServer.lua")
    if kind ~= "client" then
        KV.ConvoyRampsServer = { rolling = function(v, e, now)
            if e == nil or e.v ~= v then fault("rolling : suivi d'un autre véhicule") end
            return W.serverKmh >= 1
        end }
    end
    P.KV = KV
    P.CC, P.CS, P.R = KV.ConvoyCargoClient, KV.ConvoyCargoServer, KV.ConvoyRamps
    for _, h in ipairs(P.handlers.OnGameStart) do h() end
    return P
end

-- ---------------------------------------------------------------- le temps

local function deliver(msg)
    local P = msg.to
    if msg.kind == "cmd" then
        local player = P.playerObjs[msg.user]
        for _, h in ipairs(P.handlers.OnClientCommand) do h(msg.module, msg.cmd, player, copy(msg.args)) end
    elseif msg.kind == "srv" then
        for _, h in ipairs(P.handlers.OnServerCommand) do h(msg.module, msg.cmd, copy(msg.args)) end
    elseif msg.kind == "remove" then
        local c = contOf(P, msg.key)
        local it = c:getItemWithID(msg.id)
        if it == nil then fault("paquet remove : objet " .. msg.id .. " absent de " .. msg.key .. " chez " .. P.name) return end
        c:DoRemoveItem(it)
    elseif msg.kind == "add" then
        local c = contOf(P, msg.key)
        local it = P.byId[msg.id]
        if it == nil then it = newItem(P, msg.id, msg.ftype, msg.w, msg.cat) end
        if it._container ~= nil then fault("paquet add : objet " .. msg.id .. " déjà dans " .. it._container._key .. " chez " .. P.name) return end
        c:AddItem(it)
    end
end

local function runQueue(P)
    local a = P.queue[1]
    if a == nil then return end
    if not a._started then
        if not a._checked then
            a._checked = true
            if not a:isValidStart() then table.remove(P.queue, 1) return end
        end
        if not a:isValid() then
            -- le jeu (42.23) : isValid faux avant le début, l'action est retirée sans stop, et ISTimedActionQueue:tick vide
            -- toute la file à l'image suivante (« bugged action, cleared queue »)
            a._invalid = true
            for i = #P.queue, 1, -1 do table.remove(P.queue, i) end
            return
        end
        if a:waitToStart() then return end
        a._started = true
        a:start()
        return
    end
    if not a:isValid() then
        a._invalid = true
        a:stop()
        if P.queue[1] == a then table.remove(P.queue, 1) end
        return
    end
    a:update()
    if a._fc then
        a._done = true
        a:perform()
        if P.queue[1] == a then fault("action finie mais restée en file chez " .. P.name) table.remove(P.queue, 1) end
    elseif a._fs then
        a._stopped = true
        a:stop()
        if P.queue[1] == a then table.remove(P.queue, 1) end
    end
end

local function run(ms)
    local stop = W.now + ms
    while W.now < stop do
        W.now = W.now + 16
        local i = 1
        while i <= #W.net do
            local msg = W.net[i]
            if msg.at <= W.now then
                table.remove(W.net, i)
                deliver(msg)
            else
                i = i + 1
            end
        end
        for _, P in ipairs(W.procs) do
            if P.kind ~= "server" then runQueue(P) end
        end
    end
end

-- ---------------------------------------------------------------- aides

local function noFaults()
    expect(#W.faults == 0, "faute : " .. tostring(W.faults[1]))
    for _, P in ipairs(W.procs) do
        for _, line in ipairs(P.prints) do
            expect(not line:find("cargo: [^%a]") or line:find("took") or line:find("stored"), P.name .. " : " .. line)
        end
    end
end

-- où est l'objet id dans ce jeu (clé du conteneur), ou nil
local function whereIs(P, id)
    local it = P.byId[id]
    return it ~= nil and it._container ~= nil and it._container._key or nil
end

-- tous les jeux voient chaque objet au même endroit, et chaque objet n'est qu'à un endroit
local function sameEverywhere()
    for _, s in ipairs(W.seed) do
        local id = s[1]
        local at = whereIs(W.procs[1], id)
        for _, P in ipairs(W.procs) do
            local n = 0
            for _, c in pairs(P.conts) do
                for _, it in ipairs(c._items) do if it._id == id then n = n + 1 end end
            end
            if n > 1 then return false, P.name .. " : objet " .. id .. " en " .. n .. " exemplaires" end
            if whereIs(P, id) ~= at then
                return false, "objet " .. id .. " : " .. tostring(at) .. " chez " .. W.procs[1].name .. ", " ..
                    tostring(whereIs(P, id)) .. " chez " .. P.name
            end
        end
    end
    return true
end

-- un transfert comme le jeu le fait (glisser, menu, « Tout prendre ») : ISInventoryTransferAction:new puis la file
local function transfer(P, user, id, fromKey, toKey, onDone)
    local chr = P.playerObjs[user]
    local a = P.env.ISInventoryTransferAction:new(chr, P.byId[id], contOf(P, fromKey), contOf(P, toKey))
    if onDone then a:setOnComplete(onDone, id) end
    P.env.ISTimedActionQueue.add(a)
    return a
end

-- fait tourner le monde jusqu'à ce que ce jeu ait envoyé n demandes (la demande part au bout du geste)
local function untilSent(P, n)
    local guard = 0
    while #P.sent < n do
        run(16)
        guard = guard + 1
        if guard > 1000 then error("demande jamais partie", 2) end
    end
end

-- ---------------------------------------------------------------- les cas

case("script et traductions : zone TruckBed lue, texte « inventaire » dans les 9 langues", function()
    newWorld()
    expect(W.area ~= nil, "area TruckBed introuvable dans KV_Convoy.txt")
    for _, lang in ipairs(LANGS) do
        local ig = readAll(MEDIA .. "/lua/shared/Translate/" .. lang .. "/IG_UI.json")
        expect(ig:find('"IGUI_KV_CargoInventory"%s*:%s*"[^"]+"'), lang .. " : clé IGUI_KV_CargoInventory absente")
        expect(not ig:find("IGUI_KV_RampsCargoSide", 1, true), lang .. " : clé IGUI_KV_RampsCargoSide encore là")
    end
    local fr = readAll(MEDIA .. "/lua/shared/Translate/FR/IG_UI.json")
    expect(fr:find("Le chargement s'échange seulement avec votre inventaire.", 1, true), "FR : texte choisi")
    local S = newProc("server")
    expect(S.R.CARGO_COMMAND == "convoyCargo" and S.R.CARGO_REPLY == "convoyCargoDone" and S.R.CARGO_REACH == 3.0,
        "R.CARGO_COMMAND, R.CARGO_REPLY, R.CARGO_REACH")
    expect(S.R.MSG.inventory == "IGUI_KV_CargoInventory" and S.R.MSG.cargoSide == nil, "R.MSG.inventory, plus de cargoSide")
end)

case("dédié : bob prend une boîte de .308 dans le coffre ; le serveur la déplace ; tous les jeux d'accord", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local alice = newProc("client", { "alice" }, "alice")
    putAtTrunk("bob")
    putAt("alice", 3, -5)
    local done = 0
    local a = transfer(bob, "bob", 501, "trunk", "inv:bob", function(id) done = done + 1 end)
    expect(a.KV_cargo and a.Type == "KV_ConvoyCargoTransfer" and a.KV_vehicle == bob.trailer, "notre action")
    expect(a.maxTime == -1 and a.loopedAction == false and #a.queueList == 0, "pas de transaction ni de lot du jeu")
    expect(a.durationMs == 0.6 * 800, "geste de 0,48 s pour 0,6 kg (" .. tostring(a.durationMs) .. ")")
    expect(a.srcContainer == bob.conts.trunk and a.destContainer == bob.conts["inv:bob"] and a.stopOnWalk == true,
        "champs du jeu gardés (source, destination, arrêt en marchant)")
    run(32)
    expect(a._started and a._anim and bob.sounds[1] == "RummageInInventory", "geste du jeu : animation et bruit de fouille")
    expect(#bob.sent == 0, "rien d'envoyé pendant le geste")
    expect(bob.faced == bob.trailer, "0.7.5 : tourné vers la remorque")
    run(480)
    expect(#bob.sent == 1, "une demande au bout du geste")
    local args = bob.sent[1].args
    expect(bob.sent[1].cmd == "convoyCargo" and args.vehicle == 300 and args.item == 501 and args.take == true
        and args.bag == nil, "{ vehicle = 300, item = 501, take = true }")
    expect(whereIs(bob, 501) == "trunk" and whereIs(S, 501) == "trunk", "rien ne bouge avant le serveur")
    run(300)
    noFaults()
    expect(a._done and done == 1 and not a._stopped, "action finie à la réponse, setOnComplete rejoué une fois")
    expect(whereIs(S, 501) == "inv:bob", "serveur : dans l'inventaire de bob")
    local ok, why = sameEverywhere()
    expect(ok, why)
    expect(S.contentAmount == S.conts.trunk:getCapacityWeight(), "contenu de la pièce remis (setContainerContentAmount)")
    expect(#bob.halos == 0 and #alice.halos == 0 and bob.refreshes >= 1 and bob.page.renderDirty == true,
        "aucun texte ; fenêtres relues")
    expect(a._loopStopped and a.item._delta == 0 and bob.sounds[#bob.sounds] == "complete:Base.Bullets308Box",
        "fin du geste : bruit arrêté, barre remise, son de fin")
    expect(S.prints[#S.prints]:find("cargo: bob took Base.Bullets308Box from trailer 300", 1, true), "journal du serveur")
end)

case("dédié : ranger, prendre dans un sac porté, ranger depuis un sac ; le sac est désigné par son id", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    transfer(bob, "bob", 701, "inv:bob", "trunk")
    run(1000)
    expect(bob.sent[1].args.take == false and bob.sent[1].args.bag == nil, "ranger : take = false")
    expect(whereIs(S, 701) == "trunk" and whereIs(bob, 701) == "trunk", "les clous dans le coffre")
    transfer(bob, "bob", 503, "trunk", "bag:801")
    run(1500)
    expect(bob.sent[2].args.take == true and bob.sent[2].args.bag == 801, "prendre dans le sac : bag = 801")
    expect(whereIs(S, 503) == "bag:801" and whereIs(bob, 503) == "bag:801", "la bouteille dans le sac de bob")
    transfer(bob, "bob", 802, "bag:801", "trunk")
    run(1000)
    expect(bob.sent[3].args.take == false and bob.sent[3].args.bag == 801, "ranger depuis le sac : bag = 801")
    expect(whereIs(S, 802) == "trunk", "la pomme dans le coffre")
    -- un sac pris dans le coffre, puis un objet du coffre rangé dans ce sac (maintenant porté)
    transfer(bob, "bob", 601, "trunk", "inv:bob")
    run(1500)
    expect(whereIs(S, 601) == "inv:bob" and whereIs(bob, 601) == "inv:bob", "le sac de l'armée pris")
    transfer(bob, "bob", 504, "trunk", "bag:601")
    run(3000)
    expect(whereIs(S, 504) == "bag:601" and bob.sent[5].args.bag == 601, "la planche dans le sac de l'armée")
    noFaults()
    local ok, why = sameEverywhere()
    expect(ok, why)
end)

case("dédié : une bougie allumée se range éteinte, avec son usure et son état (comme ISTransferAction)", function()
    newWorld()
    table.insert(W.seed, { 703, "Base.CandleLit", 0.1, "Item", "inv:bob" })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    S.byId[703]._uses, S.byId[703]._cond = 0.4, 7
    putAtTrunk("bob")
    transfer(bob, "bob", 703, "inv:bob", "trunk")
    run(1000)
    noFaults()
    local new = S.byId[5001]
    expect(new ~= nil and new._type == "Base.Candle" and new._uses == 0.4 and new._cond == 7 and whereIs(S, 5001) == "trunk",
        "serveur : bougie éteinte dans le coffre")
    expect(whereIs(S, 703) == nil and whereIs(bob, 703) == nil and whereIs(bob, 5001) == "trunk", "l'allumée partie, partout")
    -- reprise : rien à éteindre
    transfer(bob, "bob", 5001, "trunk", "inv:bob")
    run(1000)
    noFaults()
    expect(whereIs(S, 5001) == "inv:bob" and whereIs(bob, 5001) == "inv:bob", "reprise telle quelle")
end)

case("dédié (0.7.2) : la Lame du Visiteur s'éteint avant d'entrer dans le coffre, comme dans tout conteneur", function()
    newWorld()
    table.insert(W.seed, { 704, "KnoxVisitor.VisitorBlade", 1, "HandWeapon", "inv:bob" })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local seen = {}
    S.env.KnoxVisitor.Blade = { server = { putAway = function(item) seen[#seen + 1] = { item._id, whereIs(S, item._id) } end } }
    putAtTrunk("bob")
    transfer(bob, "bob", 704, "inv:bob", "trunk")
    run(1000)
    noFaults()
    expect(whereIs(S, 704) == "trunk" and whereIs(bob, 704) == "trunk", "la lame est dans le coffre")
    expect(#seen == 1 and seen[1][1] == 704 and seen[1][2] ~= "trunk", "éteinte une fois, avant d'entrer dans le coffre")
end)

case("dédié (0.7.2) : un talkie rangé ou repris, les fréquences du personnage relues, comme l'action du jeu", function()
    newWorld()
    table.insert(W.seed, { 704, "Base.WalkieTalkie1", 0.5, "Radio", "inv:bob" })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    transfer(bob, "bob", 704, "inv:bob", "trunk")
    run(1500)
    expect(whereIs(S, 704) == "trunk" and bob.radioRead == 1, "rangé : relues une fois (" .. tostring(bob.radioRead) .. ")")
    transfer(bob, "bob", 501, "trunk", "inv:bob")
    run(1500)
    expect(whereIs(S, 501) == "inv:bob" and bob.radioRead == 1, "autre objet : pas relues")
    noFaults()
end)

case("écran partagé (0.7.2) : la réponse va au joueur de ce jeu qui a demandé, pas au premier", function()
    newWorld()
    local S = newProc("server")
    local duo = newProc("client", { "alice", "bob" }, "duo")
    putAtTrunk("bob")
    putAtTrunk("alice")
    local asked = {}
    duo.env.ISTimedActionQueue = setmetatable({ getTimedActionQueue = function(player)
        table.insert(asked, player._user)
        return { current = player._user == "bob" and duo.queue[1] or nil, queue = {} }
    end }, { __index = duo.env.ISTimedActionQueue })
    local a = transfer(duo, "bob", 501, "trunk", "inv:bob")
    run(1000)
    noFaults()
    expect(S.replies[1].args.onlineID == 11 and asked[1] == "bob", "réponse au nom de bob (" .. tostring(asked[1]) .. ")")
    expect(a._done and whereIs(duo, 501) == "inv:bob", "bob, deuxième joueur : action finie")
end)

case("dédié : bob et alice prennent le même objet en même temps ; un seul l'a, l'autre « plus là », rien en double", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local alice = newProc("client", { "alice" }, "alice")
    putAtTrunk("bob")
    putAtTrunk("alice")
    local done = { bob = 0, alice = 0 }
    local ab = transfer(bob, "bob", 502, "trunk", "inv:bob", function() done.bob = done.bob + 1 end)
    local aa = transfer(alice, "alice", 502, "trunk", "inv:alice", function() done.alice = done.alice + 1 end)
    -- et chacun range quelque chose pendant ce temps (le serveur reçoit tout dans l'ordre)
    local eq = { _equip = true }
    function eq:isValidStart() return true end
    function eq:isValid() return true end
    function eq:waitToStart() return false end
    function eq:start() end
    function eq:update() self._fc = true end
    function eq:perform() table.remove(alice.queue, 1) end
    function eq:stop() end
    alice.env.ISTimedActionQueue.add(eq)
    run(2000)
    noFaults()
    expect(whereIs(S, 502) == "inv:bob", "le marteau chez bob (sa demande est arrivée la première)")
    expect(done.bob == 1 and done.alice == 0, "bob fini, alice arrêtée (" .. done.bob .. "/" .. done.alice .. ", "
        .. tostring(ab._done) .. "/" .. tostring(aa._stopped) .. ", alice a envoyé " .. #alice.sent .. ")")
    expect(aa._stopped and not aa._done and #alice.halos == 0, "alice : action arrêtée, sans texte (refus « bad »)")
    expect(not eq._started, "l'action suivante d'alice est vidée avec la file (comme le jeu)")
    local ok, why = sameEverywhere()
    expect(ok, why)
    local n = 0
    for _, P in ipairs({ S }) do for _, c in pairs(P.conts) do n = n + #c._items end end
    expect(n == #W.seed, "aucun objet créé ni perdu sur le serveur (" .. n .. "/" .. #W.seed .. ")")
end)

case("refus dans le jeu du joueur : rampes relevées, convoi qui roule, hors de la zone, sol, objet porté, plein, véhicule", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    local function try(id, from, to, want, label)
        bob.halos = {}
        local a = transfer(bob, "bob", id, from, to)
        run(600)
        expect(a._invalid and not a._started and #bob.sent == 0, label .. " : refusé avant le geste, rien d'envoyé")
        expect(table.concat(bob.halos, ",") == (want or ""), label .. " : texte " .. table.concat(bob.halos, ","))
    end
    bob.md.KV_rampL, bob.md.KV_rampR = false, false
    try(501, "trunk", "inv:bob", "IGUI_KV_RampsClosed", "rampes relevées")
    bob.md.KV_rampR = true
    W.kmh = 4
    try(501, "trunk", "inv:bob", "IGUI_KV_RampsRolling", "convoi qui roule")
    W.kmh = 0
    putAt("bob", 2.6, -2)
    try(501, "trunk", "inv:bob", "IGUI_KV_RampsTooFar", "sur le flanc")
    putAtTrunk("bob")
    try(501, "trunk", "floor", "IGUI_KV_CargoInventory", "vers le sol")
    try(951, "floor", "trunk", "IGUI_KV_CargoInventory", "depuis le sol")
    try(961, "tractor", "trunk", "IGUI_KV_CargoInventory", "depuis le coffre du tracteur")
    W.players.bob.equipped[702] = true
    try(702, "inv:bob", "trunk", "IGUI_KV_CargoWorn", "objet équipé sans être tenu")
    W.players.bob.equipped[702] = nil
    W.players.bob.worn[801] = true
    try(801, "inv:bob", "trunk", "IGUI_KV_CargoWorn", "sac porté sur le dos")
    run(4000)
    W.players.bob.worn[801] = nil
    bob.byId[701]._fav = true
    try(701, "inv:bob", "trunk", nil, "objet favori")
    bob.byId[701]._fav = false
    try(504, "trunk", "bag:801", nil, "sac trop petit")
    try(601, "trunk", "bag:601", "IGUI_KV_CargoInventory", "un sac du coffre dans lui-même (pas porté)")
    W.players.bob.inVehicle = true
    try(501, "trunk", "inv:bob", nil, "assis dans un véhicule")
    W.players.bob.inVehicle = false
    -- pendant le geste (commencé, rien d'envoyé) : le convoi démarre ; arrêtée par stop, le texte une fois
    bob.halos = {}
    local a = transfer(bob, "bob", 503, "trunk", "inv:bob")
    run(300)
    expect(a._started and #bob.sent == 0 and #bob.halos == 0, "geste commencé")
    W.kmh = 4
    run(300)
    W.kmh = 0
    expect(a._invalid and a._baseStop and #bob.sent == 0 and a.item._delta == 0, "arrêtée par stop, barre remise, rien d'envoyé")
    expect(table.concat(bob.halos, ",") == "IGUI_KV_RampsRolling", "le texte une fois : " .. table.concat(bob.halos, ","))
    noFaults()
    local ok, why = sameEverywhere()
    expect(ok, why)
end)

case("objet déjà parti du coffre (0.7.2) : sauté sans rien demander, le reste de la file arrive (« Tout prendre »)", function()
    -- cliqué deux fois, puis « Tout prendre » : le jeu garde tout dans la file, l'objet arrivé aussi
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local alice = newProc("client", { "alice" }, "alice")
    putAtTrunk("bob")
    putAtTrunk("alice")
    local done = {}
    local function note(id) done[#done + 1] = id end
    transfer(bob, "bob", 501, "trunk", "inv:bob", note)
    local twice = transfer(bob, "bob", 501, "trunk", "inv:bob", note)
    transfer(bob, "bob", 502, "trunk", "inv:bob", note)
    transfer(bob, "bob", 503, "trunk", "inv:bob", note)
    run(12000)
    noFaults()
    expect(whereIs(S, 501) == "inv:bob" and whereIs(S, 502) == "inv:bob" and whereIs(S, 503) == "inv:bob", "les trois objets chez bob")
    expect(twice._done and not twice._anim and #bob.sent == 3 and #bob.halos == 0, "sauté : " .. #bob.sent .. " demandes, aucun texte")
    expect(table.concat(done, ",") == "501,501,502,503", "suites jouées : " .. table.concat(done, ","))
    local n = 0
    for _, s in ipairs(bob.sounds) do if s:find("^complete:") then n = n + 1 end end
    expect(n == 3, "un bruit par objet arrivé (" .. n .. ")")
    -- pris par quelqu'un d'autre pendant le geste, avant la demande : sauté aussi
    bob.sent, bob.halos = {}, {}
    local lost = transfer(bob, "bob", 601, "trunk", "inv:bob")
    local after = transfer(bob, "bob", 502, "inv:bob", "trunk")
    run(100)
    expect(lost._started and #bob.sent == 0, "geste commencé")
    local c = contOf(bob, "trunk")
    c:DoRemoveItem(bob.byId[601])
    run(3000)
    expect(lost._done and not lost._stopped and after._done and #bob.halos == 0, "parti pendant le geste : la suite continue")
    expect(whereIs(S, 502) == "trunk" and #bob.sent == 1, "seule la suite est demandée")
end)

case("refus muets du jeu (0.7.2) : limite d'objets par conteneur du serveur, fenêtre d'échange ouverte", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    local function try(id, from, to, want, label)
        bob.halos = {}
        local sent = #bob.sent
        local a = transfer(bob, "bob", id, from, to)
        run(4000)
        expect((#bob.sent > sent) == want, label .. " : " .. (want and "refusé" or "envoyé au serveur"))
        expect(want or a._invalid and #bob.halos == 0, label .. " : pas refusé en silence")
    end
    local count = bob.env.luautils.countItemsRecursive({ contOf(bob, "trunk") }, 0)
    W.itemLimit = count
    try(701, "inv:bob", "trunk", false, "remorque pleine en nombre")
    W.itemLimit = count + 1
    try(701, "inv:bob", "trunk", true, "encore une place")
    try(702, "inv:bob", "trunk", false, "de nouveau pleine")
    W.itemLimit = 1
    try(501, "trunk", "inv:bob", true, "prendre dans la remorque : vers soi, comme le jeu")
    W.itemLimit = 0
    W.trading.bob = true
    try(702, "inv:bob", "trunk", false, "fenêtre d'échange ouverte")
    W.trading.bob = nil
    -- la remorque dans l'abri d'alice (SafehouseAllowLoot décoché), bob au pied des rampes : ni prendre, ni ranger
    W.safehouse = "alice"
    try(502, "trunk", "inv:bob", false, "prendre dans l'abri d'autrui")
    try(702, "inv:bob", "trunk", false, "ranger dans l'abri d'autrui")
    local chr, CS = S.playerObjs.bob, S.CS
    expect(CS.request(chr, { vehicle = 300, item = 502, take = true }, 0) == "safehouse", "abri d'autrui, demande forgée : le serveur refuse")
    W.safehouse = nil
    try(702, "inv:bob", "trunk", true, "fenêtre fermée, abri à lui")
    noFaults()
    local ok, why = sameEverywhere()
    expect(ok, why)
end)

case("refus du serveur : il voit autre chose que le joueur ; texte, action arrêtée, rien ne bouge", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    local function try(want, label, prep, undo)
        bob.halos = {}
        local n = #bob.sent
        local a = transfer(bob, "bob", 503, "trunk", "inv:bob")
        untilSent(bob, n + 1)          -- au bout du geste (0,96 s) ; le serveur la reçoit 60 ms plus tard
        prep()
        run(100)
        undo()
        run(300)
        expect(#bob.sent == n + 1, label .. " : demande envoyée")
        expect(a._stopped and not a._done, label .. " : action arrêtée")
        expect(table.concat(bob.halos, ",") == (want or ""), label .. " : texte " .. table.concat(bob.halos, ","))
        expect(whereIs(S, 503) == "trunk" and whereIs(bob, 503) == "trunk", label .. " : rien n'a bougé")
    end
    -- le serveur voit le convoi rouler, les rampes relevées, le joueur loin
    try("IGUI_KV_RampsRolling", "convoi qui roule (serveur)", function() W.serverKmh = 5 end, function() W.serverKmh = 0 end)
    expect(S.replies[#S.replies].args.key == "IGUI_KV_RampsRolling" and S.replies[#S.replies].args.ok == false
        and S.replies[#S.replies].args.item == 503, "réponse { item, ok = false, key }")
    -- la demande part à la fin du geste : on change le monde du serveur juste avant qu'elle arrive
    local function serverSees(fn, back) return function() fn() end, function() back() end end
    local A, B = serverSees(function() S.md.KV_rampL, S.md.KV_rampR = false, false end,
                            function() S.md.KV_rampL, S.md.KV_rampR = true, true end)
    bob.halos = {}
    local a = transfer(bob, "bob", 503, "trunk", "inv:bob")
    untilSent(bob, #bob.sent + 1)
    A()
    run(100)
    B()
    run(300)
    expect(a._stopped and table.concat(bob.halos, ",") == "IGUI_KV_RampsClosed", "rampes relevées (serveur) : " .. table.concat(bob.halos, ","))
    -- loin pour le serveur (sa position du joueur est en retard) : plus de 3 cases du centre de la zone
    bob.halos = {}
    a = transfer(bob, "bob", 503, "trunk", "inv:bob")
    untilSent(bob, #bob.sent + 1)
    local keep = W.players.bob.x
    W.players.bob.x = keep + 5
    run(100)
    W.players.bob.x = keep
    run(300)
    expect(a._stopped and table.concat(bob.halos, ",") == "IGUI_KV_RampsTooFar", "loin (serveur) : " .. table.concat(bob.halos, ","))
    -- à moins de 3 cases du centre, hors de la zone (retard du serveur) : accepté
    a = transfer(bob, "bob", 503, "trunk", "inv:bob")
    untilSent(bob, #bob.sent + 1)
    W.players.bob.x = keep + 2.5
    run(100)
    W.players.bob.x = keep
    run(300)
    expect(a._done and whereIs(S, 503) == "inv:bob", "à 2,5 cases pour le serveur : accepté")
    noFaults()
    local ok, why = sameEverywhere()
    expect(ok, why)
end)

-- 0.7.2 : un générateur ramassé au sol est dans les deux mains ; le jeu le range dans un coffre, notre remorque aussi
case("dédié : un objet tenu en main se range, et quitte les mains sur le serveur ; un favori tenu reste", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    W.players.bob.hands[702] = true
    S.byId[702]._fav, bob.byId[702]._fav = true, true
    transfer(bob, "bob", 702, "inv:bob", "trunk")
    run(4000)
    expect(#bob.sent == 0 and S.byId[702]._container == S.conts["inv:bob"], "favori en main : il reste")
    expect(S.CS.request(S.playerObjs.bob, { vehicle = 300, item = 702, take = false }, 0) == "worn", "favori en main : worn")
    expect(W.players.bob.hands[702] == true, "favori refusé : toujours en main")
    S.byId[702]._fav, bob.byId[702]._fav = false, false
    bob.halos = {}
    transfer(bob, "bob", 702, "inv:bob", "trunk")
    run(4000)
    expect(#bob.sent == 1 and #bob.halos == 0, "demande envoyée, aucun refus (" .. table.concat(bob.halos, ",") .. ")")
    expect(S.byId[702]._container == S.conts.trunk and bob.byId[702]._container == bob.conts.trunk, "rangé partout")
    expect(W.players.bob.hands[702] == nil, "plus en main")
    expect(W.unsynced == nil, "les mains envoyées aux joueurs (sendEquip)")
    -- coffre plein : refusé avant de toucher aux mains
    W.players.bob.hands[701] = true
    S.conts.trunk._max = 8
    expect(S.CS.request(S.playerObjs.bob, { vehicle = 300, item = 701, take = false }, 0) == "full", "coffre plein : full")
    expect(W.players.bob.hands[701] == true, "coffre plein : toujours en main")
    S.conts.trunk._max = 200
    -- pris dans le coffre : les mains ne changent pas
    expect(S.CS.request(S.playerObjs.bob, { vehicle = 300, item = 702, take = true }, 0) == "ok", "repris")
    -- 0.7.2 : à la ceinture : rangé, plus accroché ; refusé (coffre plein) : toujours accroché
    W.players.bob.hands = {}
    W.players.bob.attached = { [702] = true }
    S.conts.trunk._max = 1
    expect(S.CS.request(S.playerObjs.bob, { vehicle = 300, item = 702, take = false }, 0) == "full", "ceinture, coffre plein")
    expect(W.players.bob.attached[702] == true, "coffre plein : toujours à la ceinture")
    S.conts.trunk._max = 200
    expect(S.CS.request(S.playerObjs.bob, { vehicle = 300, item = 702, take = false }, 0) == "ok", "ceinture : rangé")
    expect(W.players.bob.attached[702] == nil, "rangé mais encore à la ceinture sur le serveur")
    -- mort entre la demande et son arrivée : rien ne bouge
    W.players.bob.dead = true
    expect(S.CS.request(S.playerObjs.bob, { vehicle = 300, item = 702, take = true }, 0) == "bad", "mort : refusé")
    expect(S.byId[702]._container == S.conts.trunk, "mort : l'objet a quitté le coffre")
    W.players.bob.dead = false
    noFaults()
end)

case("serveur : demandes mal formées, autre véhicule, sac inconnu, objet porté ou favori, plein, déjà pris", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    local chr = S.playerObjs.bob
    local CS = S.CS
    expect(CS.request(chr, nil, 0) == "bad" and CS.request(chr, { vehicle = "300", item = 501 }, 0) == "bad"
        and CS.request(nil, { vehicle = 300, item = 501 }, 0) == "bad", "arguments mal formés : bad")
    expect(CS.request(chr, { vehicle = 301, item = 961, take = true }, 0) == "bad", "le tracteur : bad")
    expect(CS.request(chr, { vehicle = 999, item = 501, take = true }, 0) == "bad", "véhicule inconnu : bad")
    expect(CS.request(chr, { vehicle = 300, item = 501, take = true, bag = 9999 }, 0) == "bad", "sac inconnu : bad")
    expect(CS.request(chr, { vehicle = 300, item = 501, take = true, bag = 701 }, 0) == "bad", "« sac » qui n'en est pas un : bad")
    expect(CS.request(chr, { vehicle = 300, item = 501, take = true, bag = "801" }, 0) == "bad", "id de sac en texte : bad")
    expect(CS.request(chr, { vehicle = 300, item = 901, take = true }, 0) == "gone", "objet absent du coffre : gone")
    expect(CS.request(chr, { vehicle = 300, item = 501, take = false }, 0) == "gone", "ranger un objet qu'il n'a pas : gone")
    W.players.bob.equipped[702] = true
    expect(CS.request(chr, { vehicle = 300, item = 702, take = false }, 0) == "worn", "équipé sans être tenu : worn")
    W.players.bob.equipped[702] = nil
    W.players.bob.worn[801] = true
    expect(CS.request(chr, { vehicle = 300, item = 801, take = false }, 0) == "worn", "sac porté : worn")
    W.players.bob.worn[801] = nil
    S.byId[702]._fav = true
    expect(CS.request(chr, { vehicle = 300, item = 702, take = false }, 0) == "worn", "favori : worn")
    S.byId[702]._fav = false
    expect(CS.request(chr, { vehicle = 300, item = 504, take = true, bag = 801 }, 0) == "full", "sac trop petit : full")
    expect(CS.request(chr, { vehicle = 300, item = 801, take = false, bag = 801 }, 0) == "gone", "sac dans lui-même : gone")
    S.conts.trunk._max = 8
    expect(CS.request(chr, { vehicle = 300, item = 702, take = false }, 0) == "full", "coffre plein : full")
    S.conts.trunk._max = 200
    W.players.bob.inVehicle = true
    expect(CS.request(chr, { vehicle = 300, item = 501, take = true }, 0) == "bad", "dans un véhicule : bad")
    W.players.bob.inVehicle = false
    W.removed = true
    expect(CS.request(chr, { vehicle = 300, item = 501, take = true }, 0) == "bad", "remorque retirée du monde : bad")
    W.removed = false
    expect(CS.request(chr, { vehicle = 300, item = 501, take = true }, 0) == "ok", "tout va bien : ok")
    expect(CS.request(chr, { vehicle = 300, item = 501, take = true }, 0) == "gone", "pris deux fois : gone")
    -- d'autres commandes du module : ignorées
    for _, h in ipairs(S.handlers.OnClientCommand) do h("KnoxVisitor", "convoyRamps", chr, { vehicle = 300, item = 502, take = true }) end
    for _, h in ipairs(S.handlers.OnClientCommand) do h("Autre", "convoyCargo", chr, { vehicle = 300, item = 502, take = true }) end
    expect(whereIs(S, 502) == "trunk", "autres commandes : rien")
    run(200)
    noFaults()
end)

case("sans réponse du serveur : l'action s'arrête au bout de 5 s, rien ne bouge ; réponse tardive : son texte", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    W.drop = true
    local a = transfer(bob, "bob", 501, "trunk", "inv:bob")
    run(480 + 32)
    expect(#bob.sent == 1 and a.sentAt ~= nil, "demande partie (perdue)")
    run(4800)
    expect(not a._stopped, "attend encore avant 5 s")
    run(400)
    expect(a._stopped and not a._done and whereIs(bob, 501) == "trunk" and whereIs(S, 501) == "trunk", "arrêtée après 5 s, rien ne bouge")
    W.drop = false
    -- une réponse (refus) qui arrive quand l'action est finie : le texte, une fois
    bob.halos = {}
    for _, h in ipairs(bob.handlers.OnServerCommand) do h("KnoxVisitor", "convoyCargoDone", { item = 501, ok = false, key = "IGUI_KV_RampsRolling" }) end
    expect(table.concat(bob.halos, ",") == "IGUI_KV_RampsRolling", "refus tardif : son texte")
    for _, h in ipairs(bob.handlers.OnServerCommand) do h("KnoxVisitor", "convoyCargoDone", { item = 501, ok = true }) end
    for _, h in ipairs(bob.handlers.OnServerCommand) do h("KnoxVisitor", "convoyRampsNo", { key = "IGUI_KV_RampsMoving" }) end
    for _, h in ipairs(bob.handlers.OnServerCommand) do h("Autre", "convoyCargoDone", { item = 501, ok = false, key = "X" }) end
    expect(#bob.halos == 1, "accord tardif, autres commandes : rien")
    -- la réponse d'un autre objet ne termine pas l'action en cours
    local b = transfer(bob, "bob", 502, "trunk", "inv:bob")
    run(1200 + 32)
    expect(b.sentAt ~= nil and not b._done, "demande du marteau partie")
    for _, h in ipairs(bob.handlers.OnServerCommand) do h("KnoxVisitor", "convoyCargoDone", { item = 501, ok = true }) end
    run(32)
    expect(not b._done and b.reply == nil, "réponse pour un autre objet : l'action attend toujours")
    run(400)
    expect(b._done and whereIs(bob, 502) == "inv:bob", "puis sa réponse la termine")
    noFaults()
end)

case("prendre puis équiper (menu du jeu) : l'action suivante trouve l'objet déjà arrivé", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    transfer(bob, "bob", 502, "trunk", "inv:bob")
    -- comme ISEquipWeaponAction : valide seulement si l'objet est dans l'inventaire du personnage
    local inv = bob.conts["inv:bob"]
    local item = bob.byId[502]
    local eq = {}
    function eq:isValidStart() return true end
    function eq:isValid() return inv:contains(item) end
    function eq:waitToStart() return false end
    function eq:start() self._began = W.now end
    function eq:update() self._fc = true end
    function eq:perform() self._equipped = true table.remove(bob.queue, 1) end
    function eq:stop() self._dropped = true table.remove(bob.queue, 1) end
    bob.env.ISTimedActionQueue.add(eq)
    run(3000)
    noFaults()
    expect(eq._equipped and not eq._dropped, "le marteau équipé après le transfert (" .. tostring(eq._dropped) .. ")")
end)

case("solo : le transfert du jeu sert (pas de limite des 5 cases), rien d'envoyé ; durée nulle si instantané", function()
    newWorld()
    local P = newProc("solo", { "bob" }, "solo")
    putAtTrunk("bob")
    local a = transfer(P, "bob", 501, "trunk", "inv:bob")
    expect(not a.KV_cargo and getmetatable(a) == P.env.ISInventoryTransferAction, "action du jeu")
    run(1000)
    expect(a._done and whereIs(P, 501) == "inv:bob" and #P.sent == 0, "déplacé par le jeu, rien d'envoyé")
    -- la durée du geste, vue directement (règle commune)
    local chr = P.playerObjs.bob
    expect(P.CC.duration(chr, P.byId[504]) == 3 * 800 and P.CC.duration(chr, P.byId[701]) == 0.3 * 800,
        "durée bornée entre 0,3 et 3 kg")
    -- 0.7.5 : Adroit, Maladroit, gants encombrants, comme pour tout transfert du jeu
    local B = W.players.bob
    B.traits = { DEXTROUS = true }
    expect(P.CC.duration(chr, P.byId[504]) == 3 * 400, "Adroit : moitié moins long")
    B.traits = { ALL_THUMBS = true }
    expect(P.CC.duration(chr, P.byId[504]) == 3 * 1600, "Maladroit : deux fois plus long")
    B.gloves = true
    expect(P.CC.duration(chr, P.byId[504]) == 3 * 1600, "Maladroit et gants encombrants : deux fois, pas quatre")
    B.traits = nil
    expect(P.CC.duration(chr, P.byId[504]) == 3 * 1600, "gants encombrants : deux fois plus long")
    B.gloves = nil
    W.instant = true
    expect(P.CC.duration(chr, P.byId[504]) == 0, "personnage instantané : 0")
    -- si une demande arrivait quand même en solo : la réponse par l'événement, aucune faute
    W.instant = false
    expect(P.CS.request(chr, { vehicle = 300, item = 502, take = true }, W.now) == "ok" and whereIs(P, 502) == "inv:bob",
        "demande en solo : faite, réponse par l'événement")
    noFaults()
end)

case("enveloppe : une seule fois ; seulement le coffre de nos remorques ; objet nil ; autres classes ; erreur gardée", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtTrunk("bob")
    local A = bob.env.ISInventoryTransferAction
    expect(A.KV_convoyCargo == true, "enveloppe posée")
    local new1 = A.new
    for _, h in ipairs(bob.handlers.OnGameStart) do h() end
    expect(A.new == new1 and bob.CC.install() == false, "OnGameStart de nouveau : pas de seconde enveloppe")
    local chr = bob.playerObjs.bob
    local x = A:new(chr, bob.byId[961], bob.conts.tractor, bob.conts["inv:bob"])
    expect(not x.KV_cargo, "coffre du tracteur : l'action du jeu")
    x = A:new(chr, bob.byId[971], bob.conts.trailer2, bob.conts["inv:bob"])
    expect(not x.KV_cargo, "coffre d'une remorque du jeu : l'action du jeu")
    expect(bob.KV.ConvoyCargoServer == nil and #bob.handlers.OnClientCommand == 0, "fichier du serveur arrêté chez un joueur")
    x = A:new(chr, bob.byId[951], bob.conts.floor, bob.conts["inv:bob"])
    expect(not x.KV_cargo, "sol : l'action du jeu")
    x = A:new(chr, nil, bob.conts.trunk, bob.conts["inv:bob"])
    expect(not x.KV_cargo, "objet nil (le jeu le permet) : l'action du jeu")
    local Sub = A:derive("ISGrabItemAction")
    x = A.new(Sub, chr, bob.byId[501], bob.conts.trunk, bob.conts["inv:bob"])
    expect(not x.KV_cargo and getmetatable(x) == Sub, "une classe dérivée du jeu : pas touchée")
    local Act = bob.CC.actionClass()
    expect(Act == bob.CC.actionClass() and Act.Type == "KV_ConvoyCargoTransfer", "notre classe faite une fois")
    -- une erreur dans le test du conteneur : l'action du jeu, et une ligne au journal
    local bad = setmetatable({}, { __index = function() error("boum") end })
    x = A:new(chr, bob.byId[501], bad, bob.conts["inv:bob"])
    expect(not x.KV_cargo and bob.prints[#bob.prints]:find("[KnoxVisitor] cargo:", 1, true), "erreur gardée, l'action du jeu")
    bob.prints = {}
    run(100)
    noFaults()
end)

-- ---------------------------------------------------------------- passage

local function runAll(quiet)
    local fails = 0
    for _, c in ipairs(CASES) do
        local ok, err = pcall(c.fn)
        if ok then
            if not quiet then print("  ok : " .. c.name) end
        else
            fails = fails + 1
            if not quiet then print("  ÉCHEC : " .. c.name .. "\n    " .. tostring(err)) end
        end
    end
    return fails
end

-- { nom, fichier, texte, remplacement } : la première occurrence est remplacée
local MUTATIONS = {
    { "joueur : rien enveloppé", "client", "    A.new = function(self, character, item, src, dest, time)\n", "    local _ = function(self, character, item, src, dest, time)\n" },
    { "joueur : enveloppé aussi en solo", "client", "if self == A and item ~= nil and isClient() then", "if self == A and item ~= nil then" },
    { "joueur : classes dérivées enveloppées", "client", "if self == A and item ~= nil and isClient() then", "if item ~= nil and isClient() then" },
    { "joueur : tous les coffres", "client", "    if v == nil or not instanceof(v, \"BaseVehicle\") or not R.isOurs(v) then return nil end\n", "    if v == nil then return nil end\n" },
    { "joueur : transaction du jeu gardée", "client", "                o.maxTime = -1               -- la fin vient de la réponse du serveur (update)\n                o.loopedAction = false\n                o.queueList = {}\n", "" },
    { "joueur : enveloppé deux fois", "client", "    A.KV_convoyCargo = true\n", "" },
    { "joueur : erreur pas gardée", "client", "local ok, v = pcall(function() return CC.trunkVehicle(src) or CC.trunkVehicle(dest) end)", "local ok, v = true, CC.trunkVehicle(src) or CC.trunkVehicle(dest)" },
    { "joueur : rampes relevées permises", "client", "    if not R.anyDown(v:getModData()) then return R.MSG.closed end\n", "" },
    { "joueur : convoi qui roule permis", "client", "    if RC ~= nil and RC.speed(v) >= R.STILL_KMH then return R.MSG.rolling end\n", "" },
    { "joueur : zone pas vérifiée", "client", "    if not v:isInArea(R.AREA, chr) then return R.MSG.far end\n", "" },
    { "joueur : sol et autres meubles permis", "client", "    if not CC.mine(chr, take and dest or src) then return R.MSG.inventory end\n", "" },
    { "joueur : sacs portés refusés", "client", "    return cont ~= nil and (cont == chr:getInventory() or cont:isInCharacterInventory(chr))\n", "    return cont ~= nil and cont == chr:getInventory()\n" },
    { "joueur : objet porté rangé", "client", "        if chr:isEquippedClothing(item) or (chr:isEquipped(item) and not chr:isHandItem(item)) then return R.MSG.worn end\n", "" },
    { "joueur : favori rangé", "client", "        if item:isFavorite() then return \"bad\" end", "" },
    { "joueur : objet tenu refusé (avant la 0.7.2)", "client", "(chr:isEquipped(item) and not chr:isHandItem(item))", "chr:isEquipped(item)" },
    { "joueur : vêtement porté, refus muet", "client", "then return R.MSG.worn end", "then return \"bad\" end" },
    { "0.7.2 : joueur : abri d'autrui oublié", "client", "    if R.forbidden(v, chr) then return true end\n", "" },
    { "0.7.2 : serveur : abri d'autrui oublié", "server", "    if R.forbidden(v, player) then ", "    if false then " },
    { "joueur : place pas vérifiée", "client", "    if not dest:hasRoomFor(chr, item) or CC.serverRefuses", "    if CC.serverRefuses" },
    { "joueur : objet déjà parti, la file vidée", "client", "            self.gone = true\n            return true\n", "            return false\n" },
    { "joueur : objet déjà parti, demandé au serveur", "client", "            self.gone = true\n", "" },
    { "joueur : objet déjà parti, geste joué", "client", "        if self.gone then return end\n", "" },
    { "joueur : objet déjà parti, jamais fini", "client", "        if self.gone then return self:forceComplete() end\n", "        if self.gone then return end\n" },
    { "joueur : objet déjà parti, bruit d'arrivée", "client", "        if not self.gone then self:playTransferCompleteSound(self.item) end\n", "        self:playTransferCompleteSound(self.item)\n" },
    { "joueur : depuis un véhicule", "client", "    if v:isRemovedFromWorld() or chr:getVehicle() ~= nil then return \"bad\" end\n", "" },
    { "joueur : refus muet", "client", "        if self.stopWhy ~= nil then CC.say(self.character, self.stopWhy) end\n", "" },
    { "joueur : refus avant le geste muet", "client", "            CC.say(self.character, why)\n        end\n        return false\n", "        end\n        return false\n" },
    { "joueur : refus pendant le geste muet", "client", "            self.stopWhy = why       -- dit par stop ; « bad » : rien (CC.say)\n", "" },
    { "joueur : refus dit deux fois", "client", "        if self.started then\n            self.stopWhy = why", "        if true then\n            CC.say(self.character, why)\n            self.stopWhy = why" },
    { "joueur : demande tout de suite", "client", "if now - self.startMs >= self.durationMs and not CC.send(self) then", "if not CC.send(self) then" },
    { "joueur : demande à chaque image", "client", "        if self.sentAt ~= nil or self.gone then return true end\n", "" },
    { "joueur : fini sans réponse", "client", "            if self.reply.ok == true then self:forceComplete() else self:forceStop() end\n", "            self:forceComplete()\n" },
    { "joueur : attend toujours", "client", "        elseif now - self.sentAt > CC.WAIT_MS then\n            self:forceStop()\n", "        elseif false then\n" },
    { "joueur : réponse d'un autre objet prise", "client", "if cur ~= nil and cur.KV_cargo and cur.sentId == args.item then", "if cur ~= nil and cur.KV_cargo then" },
    { "joueur : refus tardif muet", "client", "    elseif args.ok ~= true and type(args.key) == \"string\" then\n        CC.say(p, args.key)\n", "    elseif false then\n" },
    { "joueur : texte du serveur perdu", "client", "        if args.ok ~= true and type(args.key) == \"string\" then cur.stopWhy = args.key end\n", "" },
    { "joueur : setOnComplete oublié", "client", "            self.onCompleteFunc(a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8])\n", "" },
    { "joueur : file pas avancée", "client", "        ISBaseTimedAction.perform(self)\n", "" },
    { "joueur : sac pas désigné", "client", "        bag = holder:getID()\n", "" },
    { "joueur : prendre / ranger inversé", "client", "    local take = CC.trunkVehicle(act.srcContainer) == v\n    local other", "    local take = CC.trunkVehicle(act.destContainer) == v\n    local other" },
    { "joueur : pas de geste", "client", "        self:startActionAnim()\n", "" },
    { "joueur : pas de bruit de fouille", "client", "        self.loopSound = self.character:getEmitter():playSound(\"RummageInInventory\")\n", "" },
    { "joueur : bruit jamais arrêté", "client", "    function Act:perform()\n        self:stopLoopingSound()\n", "    function Act:perform()\n" },
    { "joueur : fenêtres pas relues", "client", "        ISInventoryPage.renderDirty = true\n", "" },
    { "joueur : durée fixe", "client", "    local ms = math.max(CC.MIN_KG, math.min(CC.MAX_KG, item:getActualWeight())) * CC.MS_PER_KG\n", "    local ms = CC.MS_PER_KG\n" },
    { "joueur : durée sans borne", "client", "    local ms = math.max(CC.MIN_KG, math.min(CC.MAX_KG, item:getActualWeight())) * CC.MS_PER_KG\n", "    local ms = item:getActualWeight() * CC.MS_PER_KG\n" },
    { "joueur : Adroit oublié", "client", "    if chr:hasTrait(CharacterTrait.DEXTROUS) then ms = ms * 0.5 end\n", "" },
    { "joueur : Maladroit oublié", "client", "chr:hasTrait(CharacterTrait.ALL_THUMBS) or chr:isWearingAwkwardGloves()", "chr:isWearingAwkwardGloves()" },
    { "joueur : gants encombrants oubliés", "client", "chr:hasTrait(CharacterTrait.ALL_THUMBS) or chr:isWearingAwkwardGloves()", "chr:hasTrait(CharacterTrait.ALL_THUMBS)" },
    { "joueur : dos à la remorque", "client", "        if RC ~= nil then RC.face(self.character, self.KV_vehicle) end", "" },
    { "serveur : chargé chez un joueur", "server", "if isClient() then return end\n", "" },
    { "serveur : autre véhicule accepté", "server", "    if not R.isOurs(v) or v:isRemovedFromWorld() or player:getVehicle() ~= nil or player:isDead() then\n", "    if v == nil then\n" },
    { "serveur : convoi qui roule accepté", "server", "    if RS ~= nil and RS.rolling(v, R.track(v), now) then\n", "    if false then\n" },
    { "serveur : rampes relevées acceptées", "server", "    if not R.anyDown(v:getModData()) then\n", "    if false then\n" },
    { "serveur : distance pas vérifiée", "server", "    if not R.nearCargo(v, player, R.CARGO_REACH) then\n", "    if false then\n" },
    { "serveur : zone seule, sans marge", "server", "    if not R.nearCargo(v, player, R.CARGO_REACH) then\n", "    if not v:isInArea(R.AREA, player) then\n" },
    { "serveur : sac pas vérifié", "server", "    if it == nil or not instanceof(it, \"InventoryContainer\") then return nil end\n", "    if it == nil then return nil end\n" },
    { "serveur : id de sac en texte", "server", "    if type(bag) ~= \"number\" then return nil end\n", "    if bag == nil then return nil end\n" },
    { "serveur : objet porté rangé", "server", "    if not take and (item:isFavorite() or player:isEquippedClothing(item) or (player:isEquipped(item) and not held)) then\n", "    if false then\n" },
    { "serveur : favori tenu rangé", "server", "(item:isFavorite() or player:isEquippedClothing(item)", "(player:isEquippedClothing(item)" },
    { "serveur : objet tenu refusé (avant la 0.7.2)", "server", "(player:isEquipped(item) and not held)", "player:isEquipped(item)" },
    { "serveur : objet rangé resté en main", "server", "        player:removeFromHands(item)\n", "" },
    { "serveur : objet rangé resté à la ceinture", "server", "    if not take then player:removeAttachedItem(item) end\n", "" },
    { "serveur : joueur mort servi", "server", " or player:isDead() then\n", " then\n" },
    { "serveur : mains pas envoyées aux joueurs", "server", "        if isServer() then sendEquip(player) end\n", "" },
    { "serveur : place pas vérifiée", "server", "    if not dest:hasRoomFor(player, item) then", "    if false then" },
    { "serveur : retiré sans prévenir", "server", "    if isServer() then sendRemoveItemFromContainer(src, item) end", "" },
    { "serveur : ajouté sans prévenir", "server", "    if isServer() then sendAddItemToContainer(dest, item) end\n", "" },
    { "serveur : contenu de la pièce pas remis", "server", "    part:setContainerContentAmount(trunk:getCapacityWeight())\n", "" },
    { "serveur : pas de réponse", "server", "    answer(player, id, true)\n", "" },
    { "serveur : refus sans texte", "server", "    local args = { item = id, ok = ok, key = key }\n", "    local args = { item = id, ok = ok }\n" },
    { "serveur : réponse par l'événement en multijoueur", "server", "    if isServer() then\n", "    if false then\n" },
    { "serveur : prendre / ranger inversé", "server", "    if not take then src, dest = mine, trunk end\n", "" },
    { "serveur : autres commandes prises", "server", "    if module ~= R.MODULE or command ~= R.CARGO_COMMAND then return end\n", "    if module ~= R.MODULE then return end\n" },
    { "serveur : Lame rangée allumée", "server", "then KV.Blade.server.putAway(item) end", "then end" },
    { "serveur : bougie rangée allumée", "server", "    item = CS.unlit(item)\n", "" },
    { "serveur : bougie éteinte neuve", "server", "    new:setUsedDelta(item:getCurrentUsesFloat())\n", "" },
    { "joueur : talkie rangé, fréquences pas relues", "client", "        if instanceof(self.item, \"Radio\") then self.character:updateEquippedRadioFreq() end\n", "" },
    { "joueur : écran partagé, réponse au premier", "client", "KV.localPlayer(args.onlineID)", "getPlayer()" },
    { "joueur : limite d'objets du serveur ignorée", "client", "    return total + moved > limit\n", "    return false\n" },
    { "joueur : limite aussi vers soi", "client", "instanceof(dest:getParent(), \"IsoGameCharacter\") or ", "" },
    { "joueur : rangement pendant un échange", "client", "    if trade ~= nil and trade:isVisible() then return true end\n", "" },
    { "serveur : jamais branché", "server", "    Events.OnClientCommand.Add(function(module, command, player, args)\n        return CS.onClientCommand(module, command, player, args)\n    end)\n", "" },
}

print("== test_coffre : coffre de la M1000 en multijoueur (KV_ConvoyCargoClient.lua, KV_ConvoyCargoServer.lua)")
local fails = runAll(false)
if fails > 0 then
    print("test_coffre : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_coffre : " .. #CASES .. " cas OK")
if WANT_MUT then
    local caught = 0
    for _, m in ipairs(MUTATIONS) do
        local text = ORIG[m[2]]
        local a, b = text:find(m[3], 1, true)
        if not a then
            print("  mutation introuvable : " .. m[1])
            os.exit(1)
        end
        SRC = {}
        for k, v in pairs(ORIG) do SRC[k] = v end
        SRC[m[2]] = text:sub(1, a - 1) .. m[4] .. text:sub(b + 1)
        local f = runAll(true)
        SRC = ORIG
        if f > 0 then
            caught = caught + 1
            print("  attrapée : " .. m[1])
        else
            print("  PAS ATTRAPÉE : " .. m[1])
        end
    end
    print(string.format("mutations : %d/%d attrapées", caught, #MUTATIONS))
    if caught < #MUTATIONS then os.exit(1) end
end
