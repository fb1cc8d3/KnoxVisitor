-- Banc hors jeu des rampes animées de la semi-remorque M1000 (Knox Visitor 0.6.1) :
--   shared/KnoxVisitor/KV_ConvoyRamps.lua        état, plan du mouvement B, accès au coffre, init, convoi neuf ;
--   server/KnoxVisitor/KV_ConvoyRampsServer.lua  demandes, pas du mouvement, bruits pour les zombies ;
--   client/KnoxVisitor/KV_ConvoyRampsClient.lua  guetteur (animations, sons), messages au conducteur, menu, action ;
--   client/KnoxVisitor/KV_ConvoyAxle.lua         la boucle qui appelle le guetteur ;
--   scripts/KnoxVisitor/KV_Convoy.txt, KV_Items.txt, Translate/*  pièces, animations, coffre, objet, textes.
--
-- Plusieurs « jeux » tournent ensemble, chacun avec son Lua et ses faux objets STRICTS (une méthode ou une globale
-- absente plante avec son nom), d'après le jeu 42.22.2 / 42.23 (lua_api de pz-modkit, media/lua du jeu) :
--   - un serveur dédié (isServer vrai, OnTick 10 fois par seconde) et des joueurs (isClient vrai, une image toutes les
--     16 ms), ou une partie solo (les deux faux, sendClientCommand déclenche OnClientCommand tout de suite :
--     SinglePlayerClient) ;
--   - chaque jeu a sa remorque et son ModData ; vehicle:transmitModData() du serveur recopie le ModData chez chaque
--     joueur après le temps du réseau (60 ms) ; transmitModData ou addSound chez un joueur, sendServerCommand en solo :
--     faute ;
--   - la vitesse d'un véhicule n'est lue que dans le jeu de son conducteur (ailleurs : 0, comme une remorque tirée par
--     un autre joueur) ; le serveur la lit ou non selon le cas ;
--   - isInArea(zone, joueur) lit la zone (xywh) dans KV_Convoy.txt ; canAccessContainer appelle le test du coffre
--     nommé dans KV_Convoy.txt ;
--   - la file des actions est jouée par le banc : marche (le joueur arrive au centre de la zone en 0,5 s ; W.noPath :
--     le chemin échoue, la fonction de setOnFail est appelée et la file vidée, comme ISPathFindAction l. 22-32), puis
--     isValidStart, puis isValid et waitToStart à chaque image tant que le personnage se tourne (W.players[nom].turn
--     images ; isValid faux : action retirée SANS stop, comme le jeu, banc du 18/12/2026), start, puis isValid et
--     update à chaque image, perform après forceComplete, stop après forceStop ou isValid faux.
-- Kahlua : ni next, ni math.huge dans le Lua du mod.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_rampes.lua [dossier media du mod]               tous les cas
--   lua dev/test_rampes.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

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
    server = MEDIA .. "/lua/server/KnoxVisitor/KV_ConvoyRampsServer.lua",
    client = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyRampsClient.lua",
    axle = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyAxle.lua",
    script = MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt",
    items = MEDIA .. "/scripts/KnoxVisitor/KV_Items.txt",
}
local ORIG = {}
for k, p in pairs(FILES) do ORIG[k] = readAll(p) end
local SRC = ORIG                      -- sources du passage en cours (une mutation en change une)
local LANGS = { "AR", "CN", "EN", "ES", "ES_CL", "ES_MX", "FR", "PTBR", "RU" }
local KEYS = { "IGUI_KV_RampsLower", "IGUI_KV_RampsRaise", "IGUI_KV_RampsDown", "IGUI_KV_RampsScrape",
               "IGUI_KV_RampsMoving", "IGUI_KV_RampsRolling", "IGUI_KV_RampsTooFar", "IGUI_VehiclePartKV_RampLeft",
               "IGUI_VehiclePartKV_RampRight", "IGUI_KV_RampsClosed", "IGUI_KV_CargoInventory" }

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end
local function near(a, b, tol) return math.abs(a - b) <= tol end

-- ---------------------------------------------------------------- le script, lu simplement

local function block(text, pattern)
    local a = text:find(pattern)
    if not a then return nil end
    local open = text:find("{", a, true)
    local depth, i = 0, open
    while i <= #text do
        local c = text:sub(i, i)
        if c == "{" then depth = depth + 1 elseif c == "}" then
            depth = depth - 1
            if depth == 0 then return text:sub(open, i) end
        end
        i = i + 1
    end
    return nil
end

local function stripComments(t) return (t:gsub("/%*.-%*/", "")) end

-- zones, zone des pièces et test du coffre de la remorque, d'après le script du passage
local function trailerGeom()
    local script = stripComments(SRC.script)
    local body = block(script, "vehicle%s+KV_ArmyLowboyTrailer%s*{") or ""
    local g = { areas = {}, partArea = { TrailerTrunk = "TruckBed" } }
    for name, b in body:gmatch("area%s+([%w_]+)%s*(%b{})") do
        local a, bb, c, d = b:match("xywh%s*=%s*([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)")
        g.areas[name] = { tonumber(a), tonumber(bb), tonumber(c), tonumber(d) }
    end
    for _, id in ipairs({ "KV_RampLeft", "KV_RampRight" }) do
        local pb = block(body, "part%s+" .. id .. "%s*{")
        g.partArea[id] = pb and pb:match("\n%s*area%s*=%s*([%w_]+)") or nil
    end
    local tb = block(body, "part%s+TrailerTrunk%s*{") or ""
    local cb = block(tb, "container%s*{") or ""
    g.trunkTest = cb:match("test%s*=%s*([%w_%.]+)")
    return g
end

-- ---------------------------------------------------------------- le monde (la vérité commune à tous les jeux)

local W
local GEOM

local function newWorld(opts)
    opts = opts or {}
    GEOM = trailerGeom()
    W = { now = 0, lat = 60, net = {}, procs = {}, tx = 100.5, ty = 100.5, heading = opts.heading or 0, vel = 0,
          id = 77, tractorId = 76, players = {}, driver = nil, hitched = true, serverSeesSpeed = opts.serverSeesSpeed,
          md = opts.md or {}, items = opts.items ~= false, faults = {}, removed = false, autoInit = opts.autoInit ~= false }
    return W
end

local function fault(msg) table.insert(W.faults, msg) end

local function toWorld(lx, lz)
    local r = math.rad(W.heading)
    return W.tx + lz * math.sin(r) + lx * math.cos(r), W.ty + lz * math.cos(r) - lx * math.sin(r)
end

local function toLocal(x, y)
    local r = math.rad(W.heading)
    local dx, dy = x - W.tx, y - W.ty
    return dx * math.cos(r) - dy * math.sin(r), dx * math.sin(r) + dy * math.cos(r)
end

local function tractorPos()
    local r = math.rad(W.heading)
    return W.tx + 9 * math.sin(r), W.ty + 9 * math.cos(r)
end

-- un joueur à un point du repère de la remorque (lx, lz)
local function putAt(user, lx, lz)
    local x, y = toWorld(lx, lz)
    W.players[user] = W.players[user] or {}
    W.players[user].x, W.players[user].y = x, y
end

local function putAtFoot(user)
    local a = GEOM.areas.KV_RampFoot
    putAt(user, a[1], a[2])
end

-- un joueur au centre de la zone du coffre (à l'arrière depuis la 0.6.4)
local function putAtTrunk(user)
    local a = GEOM.areas.TruckBed
    putAt(user, a[1], a[2])
end

local function copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = type(v) == "table" and copy(v) or v end
    return o
end

-- ---------------------------------------------------------------- les faux objets d'un jeu

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : méthode absente " .. tostring(k), 2) end })
end

local function newVector()
    return strict("Vector3f", {
        _v = { 0, 0, 0 },
        x = function(self) return self._v[1] end,
        y = function(self) return self._v[2] end,
        z = function(self) return self._v[3] end,
    })
end

local SIDE_OF = { KV_RampLeft = "L", KV_RampRight = "R" }

local function inArea(area, chr)
    local a = GEOM.areas[area]
    if a == nil then error("isInArea : zone inconnue du script " .. tostring(area), 3) end
    local lx, lz = toLocal(chr:getX(), chr:getY())
    return math.abs(lx - a[1]) <= a[3] / 2 and math.abs(lz - a[2]) <= a[4] / 2
end

local function emitter(P, x, y)
    return strict("BaseSoundEmitter", {
        -- 0.7.4 : playSound part aussi sur le réseau (FMODSoundEmitter) ; chaque jeu joue déjà les siens
        playSound = function() error("playSound envoie le son aux autres joueurs : playSoundImpl(nom, false, nil)", 2) end,
        playSoundImpl = function(self, name, a, b)
            if type(name) ~= "string" or a ~= false or b ~= nil then error("playSoundImpl(nom, false, nil) attendu", 2) end
            table.insert(P.sounds, { name = name, x = x, y = y, t = W.now })
            return 1
        end,
    })
end

local function resolve(env, path)
    local cur = env
    for part in path:gmatch("[^%.]+") do
        if type(cur) ~= "table" then return nil end
        cur = rawget(cur, part)
    end
    return cur
end

local function speedSeenBy(P, isTrailer)
    if isTrailer and W.trailerBlind then return 0 end
    if P.kind == "server" then return W.serverSeesSpeed and W.vel or 0 end
    for _, u in ipairs(P.users) do
        if u == W.driver or (W.players[u] and W.players[u].inTractor) then return W.vel end
    end
    return 0
end

local makePlayer

-- Le jeu (VehiclePart) recalcule la capacité d'une pièce TrailerTrunk à chaque changement d'état : l'état borné entre 80
-- et 100 (banc du 16/12/2026, remorque du jeu et la nôtre).
local function gameTrunkCapacity(cond)
    return math.max(80, math.min(100, cond))
end

local function makeVehicles(P)
    local trailer, tractor
    local parts = {}
    -- le coffre et un sac dedans (Bag_ProtectiveCaseMilitary_Tools du chargement) : la fenêtre du butin les liste
    local bagInv = strict("ItemContainer(sac)", { _bag = true })
    local bag = strict("InventoryItem(sac)", {
        getCategory = function() return "Container" end, getInventory = function() return bagInv end,
        getTex = function() return "tex" end, getName = function() return "Sac" end,
        getVisual = function() return nil end, getClothingItem = function() return nil end })
    local container = strict("ItemContainer", { _trunk = true,
        getType = function() return "TrailerTrunk" end,
        getItems = function() return strict("ArrayList", { size = function() return 1 end, get = function(self, i) return bag end }) end })
    P.bagInv = bagInv
    local function part(id, index, owner)
        local key = SIDE_OF[id] or id
        local p = strict("VehiclePart(" .. id .. ")", {
            _id = id, _side = SIDE_OF[id],
            getId = function() return id end,
            getIndex = function() return index end,
            getInventoryItem = function() return P.items[key] and P.ITEM or nil end,
            setInventoryItem = function(self, it) P.items[key] = it ~= nil end,
            getArea = function() return GEOM.partArea[id] end,
            getItemContainer = function() return id == "TrailerTrunk" and container or nil end,
            getVehicle = function() return owner() end,
            getCondition = function() return P.trunk.cond end,
            setCondition = function(self, c)
                if id ~= "TrailerTrunk" then return end
                P.trunk.cond = c
                P.trunk.cap = gameTrunkCapacity(c)
            end,
            getContainerCapacity = function() return id == "TrailerTrunk" and P.trunk.cap or 0 end,
            setContainerCapacity = function(self, n)
                if id ~= "TrailerTrunk" then fault("setContainerCapacity sur " .. id) return end
                if type(n) ~= "number" then error("setContainerCapacity : nombre attendu", 2) end
                P.trunk.cap = n
                P.trunk.sets = P.trunk.sets + 1
            end,
        })
        return p
    end
    parts.KV_RampLeft = part("KV_RampLeft", 0, function() return trailer end)
    parts.KV_RampRight = part("KV_RampRight", 1, function() return trailer end)
    parts.TrailerTrunk = part("TrailerTrunk", 2, function() return trailer end)
    parts.KV_LastAxle = part("KV_LastAxle", 3, function() return trailer end)
    local byIndex = { [0] = parts.KV_RampLeft, [1] = parts.KV_RampRight, [2] = parts.TrailerTrunk, [3] = parts.KV_LastAxle }
    local midAxle = part("KV_MidAxle", 0, function() return tractor end)
    P.container = container
    trailer = strict("BaseVehicle(KV_ArmyLowboyTrailer)", {
        getScriptName = function() return "Base.KV_ArmyLowboyTrailer" end,
        getId = function() return W.id end,
        getX = function() return W.tx end,
        getY = function() return W.ty end,
        getZ = function() return 0 end,
        getWorldPos = function(self, lx, ly, lz, out)
            if type(lx) ~= "number" or type(ly) ~= "number" or type(lz) ~= "number" or out == nil then
                error("getWorldPos : arguments", 2)
            end
            out._v[1], out._v[2] = toWorld(lx, lz)
            out._v[3] = ly
            return out
        end,
        getModData = function() return P.md end,
        transmitModData = function()
            P.transmits.md = P.transmits.md + 1
            if P.kind == "client" then fault("transmitModData chez un joueur") return end
            if P.kind == "server" then
                table.insert(P.mdLog, { t = W.now, L = P.md.KV_rampL, R = P.md.KV_rampR })
                for _, c in ipairs(W.procs) do
                    if c.kind == "client" then
                        table.insert(W.net, { at = W.now + W.lat, to = c, kind = "md", md = copy(P.md) })
                    end
                end
            end
        end,
        transmitPartItem = function(self, p)
            P.transmits.item = P.transmits.item + 1
            if P.kind ~= "server" then fault("transmitPartItem hors du serveur") return end
            for _, c in ipairs(W.procs) do
                if c.kind == "client" then
                    table.insert(W.net, { at = W.now + W.lat, to = c, kind = "item", key = SIDE_OF[p:getId()] or p:getId() })
                end
            end
        end,
        getPartById = function(self, id)
            if type(id) ~= "string" then error("getPartById : id attendu", 2) end
            return parts[id]
        end,
        isRemovedFromWorld = function() return W.removed end,
        getCurrentSpeedKmHour = function() return speedSeenBy(P, true) end,
        getVehicleTowedBy = function() return W.hitched and tractor or nil end,
        getVehicleTowing = function() return nil end,
        isInArea = function(self, area, chr) return inArea(area, chr) end,
        canAccessContainer = function(self, index, chr)
            local p = byIndex[index]
            if p == nil or p:getItemContainer() == nil then return false end
            local fn = GEOM.trunkTest and resolve(P.env, GEOM.trunkTest) or nil
            if type(fn) ~= "function" then return true end     -- pas de test : ouvert (comme le jeu)
            return fn(trailer, p, chr) == true
        end,
        getEmitter = function() return emitter(P, W.tx, W.ty) end,
        playPartAnim = function(self, p, id)
            if type(id) ~= "string" then error("playPartAnim : id attendu", 2) end
            if p._side ~= nil then
                if not P.items[p._side] then fault("animation de rampe jouée sans objet chez " .. P.name) end
                table.insert(P.anims, { side = p._side, id = id, t = W.now })
            else
                table.insert(P.axleAnims, { id = id, t = W.now })
            end
        end,
    })
    tractor = strict("BaseVehicle(KV_ArmyTractor)", {
        getScriptName = function() return "Base.KV_ArmyTractor" end,
        getId = function() return W.tractorId end,
        getX = function() local x = tractorPos() return x end,
        getY = function() local _, y = tractorPos() return y end,
        getWorldPos = function(self, lx, ly, lz, out)
            local x, y = tractorPos()
            local r = math.rad(W.heading)
            out._v[1], out._v[2], out._v[3] = x + lz * math.sin(r) + lx * math.cos(r), y + lz * math.cos(r) - lx * math.sin(r), ly
            return out
        end,
        getCurrentSpeedKmHour = function() return speedSeenBy(P) end,
        getPartById = function(self, id) return id == "KV_MidAxle" and midAxle or nil end,
        playPartAnim = function(self, p, id) table.insert(P.axleAnims, { id = id, t = W.now }) end,
        getDriver = function()
            if W.driver == nil then return nil end
            return P.playerObjs[W.driver]
        end,
        getVehicleTowing = function() return W.hitched and trailer or nil end,
        isRemovedFromWorld = function() return false end,
        isInArea = function() return true end,
    })
    P.items.T, P.items.A, P.items.KV_MidAxle = true, true, true
    P.trailer, P.tractor = trailer, tractor
end

makePlayer = function(P, user)
    W.players[user] = W.players[user] or { x = 0, y = 0 }
    local o = strict("IsoPlayer(" .. user .. ")", {
        _user = user,
        getX = function() return W.players[user].x end,
        getY = function() return W.players[user].y end,
        getVehicle = function()
            if W.players[user].inTractor then return P.tractor end
            return nil
        end,
        getUsername = function() return user end,
        getPlayerNum = function() return 0 end,
        getOnlineID = function() return user == "bob" and 11 or 12 end,
        setBannedAttacking = function(self, b) P.banned = b end,
        faceLocationF = function(self, x, y)
            if type(x) ~= "number" or type(y) ~= "number" then error("faceLocationF : nombres attendus", 2) end
        end,
        shouldBeTurning = function()
            local st = W.players[user]
            if (st.turn or 0) > 0 then
                st.turn = st.turn - 1
                return true
            end
            return false
        end,
        isTimedActionInstant = function() return false end,
        isLocalPlayer = function() return P.kind ~= "server" end,
    })
    P.playerObjs[user] = o
    return o
end

-- ---------------------------------------------------------------- un jeu (serveur, joueur ou solo)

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
        Vector3f = strict("Vector3f", { new = newVector }),
        Events = strict("Events", { OnTick = event("OnTick"), OnClientCommand = event("OnClientCommand"),
                                    OnServerCommand = event("OnServerCommand"), OnGameStart = event("OnGameStart"),
                                    OnRefreshInventoryWindowContainers = event("OnRefreshInventoryWindowContainers") }),
        getText = function(k) return k end,
        instanceItem = function(t) return { _type = t } end,
        VehicleUtils = strict("VehicleUtils", {
            createPartInventoryItem = function(p) p:setInventoryItem(P.ITEM) return P.ITEM end,
        }),
        getVehicleById = function(id)
            if P.kind == "client" then fault("getVehicleById chez un joueur") end
            if id == W.id and not W.removed then return P.trailer end
            if id == W.tractorId then return P.tractor end
            return nil
        end,
        addSound = function(src, x, y, z, radius, volume)
            if P.kind == "client" then fault("addSound chez un joueur") return end
            for _, v in ipairs({ x, y, z, radius, volume }) do
                if type(v) ~= "number" or v ~= math.floor(v) then error("addSound : entiers attendus", 2) end
            end
            table.insert(P.noises, { x = x, y = y, radius = radius, volume = volume, t = W.now })
        end,
        sendClientCommand = function(player, module, cmd, args)
            if P.kind == "server" then fault("sendClientCommand sur le serveur") return end
            table.insert(P.sent, { module = module, cmd = cmd, args = copy(args), t = W.now })
            if P.kind == "solo" then
                for _, h in ipairs(P.handlers.OnClientCommand) do h(module, cmd, player, copy(args)) end
            else
                table.insert(W.net, { at = W.now + W.lat, to = W.server, kind = "cmd", user = player._user,
                                      module = module, cmd = cmd, args = copy(args) })
            end
        end,
        sendServerCommand = function(player, module, cmd, args)
            if P.kind ~= "server" then fault("sendServerCommand hors du serveur") return end
            for _, c in ipairs(W.procs) do
                if c.kind == "client" and c.playerObjs[player._user] ~= nil then
                    table.insert(W.net, { at = W.now + W.lat, to = c, kind = "srv", module = module, cmd = cmd, args = copy(args) })
                end
            end
        end,
    }
    if P.kind ~= "server" then
        env.HaloTextHelper = strict("HaloTextHelper", {
            addBadText = function(player, text) table.insert(P.halos, { user = player._user, text = text, t = W.now }) end,
        })
        env.getNumActivePlayers = function() return #P.users end
        env.getSpecificPlayer = function(i) return P.playerObjs[P.users[i + 1]] end
        env.getPlayer = function() return P.playerObjs[P.users[1]] end
        env.getTexture = function(path) return { path = path } end
        env.getWorld = function()
            return strict("IsoWorld", { getFreeEmitter = function(self, x, y, z)
                if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then error("getFreeEmitter : nombres", 2) end
                return emitter(P, x, y)
            end })
        end
        env.getCell = function()
            return strict("IsoCell", { getVehicles = function()
                return strict("Set", { iterator = function()
                    local list, i = { P.trailer, P.tractor }, 0
                    if W.removed then list = { P.tractor } end
                    return strict("Iterator", {
                        hasNext = function() return i < #list end,
                        next = function() i = i + 1 return list[i] end,
                    })
                end })
            end })
        end
        -- comme ISInventoryPage (jeu 42.23) : la relecture des conteneurs ne trouve pas la remorque (le pied des rampes est
        -- à 2 cases de sa caisse, hors des 3 x 3 cases lues), appelle les mods à l'étape « beforeFloor », ajoute le sol,
        -- puis lit le choix forcé pendant son délai, s'il est dans la liste
        env.getPlayerLoot = function(n)
            P.loot = P.loot or { visible = false, isCollapsed = true, player = n, onCharacter = false, backpacks = {},
                setForceSelectedContainer = function(self, c, k) self.forced = c; self.forcedUntil = W.now + (k or 1000) end,
                addContainerButton = function(self, inv, tex, name, tip)
                    if inv == nil then error("addContainerButton : conteneur nil", 2) end
                    local b = { inventory = inv, name = name, setTextureRGBA = function() end }
                    table.insert(self.backpacks, b)
                    return b
                end,
                checkExplored = function(self, inv, chr) self.explored = (self.explored or 0) + 1 end,
                refreshBackpacks = function(self)
                    self.backpacks = {}
                    local function stage(name)
                        for _, h in ipairs(P.handlers.OnRefreshInventoryWindowContainers) do h(self, name) end
                    end
                    stage("begin")
                    -- joueur collé à la caisse : le jeu trouve lui-même la remorque et met le coffre
                    if W.gameSeesTrailer and P.trailer:canAccessContainer(2, P.playerObjs[P.users[n + 1]]) then
                        self:addContainerButton(P.container, nil, "IGUI_VehiclePartTrailerTrunk", nil)
                    end
                    stage("beforeFloor")
                    self:addContainerButton({ _floor = true }, nil, "Sol", nil)
                    stage("buttonsAdded")
                    stage("end")
                    self.refreshes = (self.refreshes or 0) + 1
                    if self.forced ~= nil and W.now <= self.forcedUntil then
                        for _, b in ipairs(self.backpacks) do if b.inventory == self.forced then self.shown = self.forced end end
                    end
                end,
                setVisible = function(self, b) self.visible = b end,
                clearMaxDrawHeight = function(self) self.cleared = true end }
            return P.loot
        end
        -- 0.7.5 : la manette de ce joueur (W.joypad = son nom), comme JoyPadSetup.lua
        env.getJoypadData = function(n)
            if W.joypad == nil or P.users[n + 1] ~= W.joypad then return nil end
            P.joypad = P.joypad or { player = n }
            return P.joypad
        end
        env.updateJoypadFocus = function(data) P.focused = data.focus end
        P.dirty = 0
        env.ISInventoryPage = { dirtyUI = function()
            P.dirty = P.dirty + 1
            if P.loot then P.loot:refreshBackpacks() end
        end }
        local Base = { Type = "ISBaseTimedAction" }
        Base.__index = Base
        function Base:derive(t)
            local o = setmetatable({ Type = t }, self)
            o.__index = o
            return o
        end
        function Base.new(self, character)
            local o = setmetatable({}, self)
            o.character, o.maxTime, o.stopOnWalk, o.stopOnRun = character, -1, true, true
            return o
        end
        function Base:setActionAnim(a) self._anim = a end
        function Base:forceComplete() self._forceComplete = true end
        function Base:forceStop() self._forceStop = true end
        function Base:stop() self._stopCalled = true end
        function Base:perform() self._performCalled = true end
        env.ISBaseTimedAction = Base
        env.ISTimedActionQueue = strict("ISTimedActionQueue", {
            add = function(a) table.insert(P.queue, a) end,
            getTimedActionQueue = function(player) return { current = P.queue[1], queue = P.queue } end,
        })
        env.ISPathFindAction = strict("ISPathFindAction", {
            pathToVehicleArea = function(self, chr, v, area)
                if self == nil or v == nil or type(area) ~= "string" then error("pathToVehicleArea(self, joueur, véhicule, zone)", 2) end
                local a = { _path = true, area = area, chr = chr }
                function a:setOnFail(fn, a1, a2, a3, a4) self._onFail, self._onFailArgs = fn, { a1, a2, a3, a4 } end
                return a
            end,
        })
        -- getVehicleToInteractWith : ce que le jeu trouve lui-même (W.gamePick : « trailer », « tractor » ou rien, comme au
        -- pied des rampes baissées, banc du 18/12/2026)
        env.ISVehicleMenu = { doTowingMenu = function(playerObj, vehicle, menu) P.towingCalls = P.towingCalls + 1 end,
                              getVehicleToInteractWith = function(playerObj)
                                  P.pickCalls = (P.pickCalls or 0) + 1
                                  if W.gamePick == "trailer" then return P.trailer end
                                  if W.gamePick == "tractor" then return P.tractor end
                                  return nil
                              end }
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
    local P = { kind = kind, users = users or {}, name = name or kind, md = copy(W.md), items = {}, anims = {}, axleAnims = {},
                sounds = {}, noises = {}, halos = {}, prints = {}, sent = {}, mdLog = {}, queue = {}, playerObjs = {},
                transmits = { md = 0, item = 0 }, towingCalls = 0, ITEM = { _type = "KnoxVisitor.ConvoyRamp" },
                handlers = { OnTick = {}, OnClientCommand = {}, OnServerCommand = {}, OnGameStart = {},
                             OnRefreshInventoryWindowContainers = {} } }
    P.items.L, P.items.R = W.items, W.items
    P.items.TrailerTrunk = true
    P.trunk = { cond = 100, cap = gameTrunkCapacity(100), sets = 0 }      -- la valeur du jeu au chargement
    makeVehicles(P)
    for _, u in ipairs(P.users) do makePlayer(P, u) end
    P.env = makeEnv(P)
    load1(P, "core", "KV_Core.lua")
    load1(P, "shared", "KV_ConvoyRamps.lua")
    if kind ~= "server" then
        load1(P, "axle", "KV_ConvoyAxle.lua")
        load1(P, "client", "KV_ConvoyRampsClient.lua")
    end
    if kind ~= "client" then load1(P, "server", "KV_ConvoyRampsServer.lua") end
    for _, h in ipairs(P.handlers.OnGameStart) do h() end
    P.R = P.env.KnoxVisitor.ConvoyRamps
    P.RS = P.env.KnoxVisitor.ConvoyRampsServer
    P.RC = P.env.KnoxVisitor.ConvoyRampsClient
    table.insert(W.procs, P)
    if kind == "server" or kind == "solo" then
        W.server = P
        -- la remorque chargée par le serveur : le jeu appelle l'init de chaque pièce (lua { init = ... })
        if W.autoInit then
            P.R.init(P.trailer, P.trailer:getPartById("KV_RampLeft"))
            P.R.init(P.trailer, P.trailer:getPartById("KV_RampRight"))
        end
    end
    return P
end

-- un joueur qui se connecte : son jeu reçoit la remorque telle qu'elle est sur le serveur (ModData et objets)
local function connect(users, name)
    local saved = { md = W.md, items = W.items }
    W.md = copy(W.server.md)
    W.items = W.server.items.L and W.server.items.R
    local P = newProc("client", users, name)
    W.md, W.items = saved.md, saved.items
    return P
end

-- le serveur (ou la partie solo) charge la remorque : init des deux pièces, comme le jeu (part lua init)
local function serverInit(S)
    S.R.init(S.trailer, S.trailer:getPartById("KV_RampLeft"))
    S.R.init(S.trailer, S.trailer:getPartById("KV_RampRight"))
end

-- ---------------------------------------------------------------- le temps

local function runActions(P)
    local a = P.queue[1]
    if a == nil then return end
    if a._path then
        a._t = a._t or W.now
        if W.now - a._t >= 500 and W.noPath then
            if a._onFail then a._onFail(table.unpack(a._onFailArgs)) end
            for i = #P.queue, 1, -1 do table.remove(P.queue, i) end
            return
        end
        if W.now - a._t >= 500 then
            local wx, wy = toWorld(GEOM.areas[a.area][1], GEOM.areas[a.area][2])
            W.players[a.chr._user].x, W.players[a.chr._user].y = wx, wy
            table.remove(P.queue, 1)
        end
        return
    end
    if not a._begun then
        a._begun = true
        if not a:isValidStart() then
            a._invalidStart = true
            table.remove(P.queue, 1)
            return
        end
        a._waiting = true
    end
    if a._waiting then
        if not a:isValid() then
            -- le jeu (42.23) : isValid faux avant start, l'action est retirée sans stop (banc du 18/12/2026)
            a._invalid = true
            table.remove(P.queue, 1)
            return
        end
        if a:waitToStart() then return end
        a._waiting = false
        a:start()
        return
    end
    if not a:isValid() then
        a._invalid = true
        a:stop()
        table.remove(P.queue, 1)
        return
    end
    a:update()
    if a._forceStop then
        a:stop()
        table.remove(P.queue, 1)
    elseif a._forceComplete then
        a:perform()
        a._doneAt = W.now
        table.remove(P.queue, 1)
    end
end

local function deliver()
    for i = #W.net, 1, -1 do
        local m = W.net[i]
        if m.at <= W.now then
            table.remove(W.net, i)
            local P = m.to
            if m.kind == "md" then
                P.md = m.md
            elseif m.kind == "item" then
                P.items[m.key] = true
            elseif m.kind == "cmd" then
                local player = P.playerObjs[m.user] or makePlayer(P, m.user)
                for _, h in ipairs(P.handlers.OnClientCommand) do h(m.module, m.cmd, player, m.args) end
            elseif m.kind == "srv" then
                for _, h in ipairs(P.handlers.OnServerCommand) do h(m.module, m.cmd, m.args) end
            end
        end
    end
end

-- fait passer le temps : une image toutes les 16 ms chez les joueurs et en solo, un tick toutes les 100 ms au serveur
local function run(ms)
    local stop = W.now + ms
    while W.now < stop do
        -- messages dans l'ordre d'envoi
        table.sort(W.net, function(a, b) return a.at > b.at end)
        deliver()
        for _, P in ipairs(W.procs) do
            if P.kind == "server" then
                if W.now % 100 < 16 then for _, h in ipairs(P.handlers.OnTick) do h() end end
            else
                for _, h in ipairs(P.handlers.OnTick) do h() end
                runActions(P)
            end
        end
        W.now = W.now + 16
        local d = W.vel / 3.6 * 0.016
        local r = math.rad(W.heading)
        W.tx, W.ty = W.tx + d * math.sin(r), W.ty + d * math.cos(r)
    end
end

-- ---------------------------------------------------------------- lectures

local function animsOf(P, side)
    local t = {}
    for _, a in ipairs(P.anims) do if a.side == side then table.insert(t, a.id) end end
    return table.concat(t, ",")
end

-- la première vue puis les mouvements (Open, Close) : les poses figées rejouées toutes les 5 s sont laissées de côté
local function movesOf(P, side)
    local t = {}
    for _, a in ipairs(P.anims) do
        if a.side == side and (#t == 0 or a.id == "Open" or a.id == "Close") then table.insert(t, a.id) end
    end
    return table.concat(t, ",")
end

-- chaque pose figée rejouée suit l'état montré (baissée après Open ou Opened, relevée après Close ou Closed)
local function framesConsistent(P, side)
    local down = nil
    for _, a in ipairs(P.anims) do
        if a.side == side then
            local d = a.id == "Open" or a.id == "Opened"
            if down ~= nil and (a.id == "Opened" or a.id == "Closed") and d ~= down then return false end
            down = d
        end
    end
    return true
end

local function animAt(P, side, id, k)
    local n = 0
    for _, a in ipairs(P.anims) do
        if a.side == side and a.id == id then
            n = n + 1
            if n == (k or 1) then return a.t end
        end
    end
    return nil
end

local function soundsNamed(P, name)
    local t = {}
    for _, s in ipairs(P.sounds) do if s.name == name then table.insert(t, s) end end
    return t
end

-- combien de fois la fenêtre du butin de ce jeu liste ce conteneur
local function lootCount(P, inv)
    local n = 0
    for _, b in ipairs(P.loot and P.loot.backpacks or {}) do if b.inventory == inv then n = n + 1 end end
    return n
end

local function halosOf(P)
    local t = {}
    for _, h in ipairs(P.halos) do table.insert(t, h.text) end
    return table.concat(t, ",")
end

local function noFaults()
    expect(#W.faults == 0, "faute : " .. tostring(W.faults[1]))
    for _, P in ipairs(W.procs) do
        for _, line in ipairs(P.prints) do
            expect(not line:find("failed", 1, true), P.name .. " : " .. line)
        end
    end
end

-- ouvre le menu radial pour la remorque (ou un autre véhicule) ; rend les tranches
local function openMenu(P, user, vehicle)
    local menu = { slices = {} }
    function menu:addSlice(text, tex, fn, a1, a2, a3)
        table.insert(self.slices, { text = text, tex = tex, fn = fn, args = { a1, a2, a3 } })
    end
    P.env.ISVehicleMenu.doTowingMenu(P.playerObjs[user], vehicle or P.trailer, menu)
    return menu.slices
end

local function sliceTexts(slices)
    local t = {}
    for _, s in ipairs(slices) do table.insert(t, s.text) end
    return table.concat(t, ",")
end

local function choose(slices, text)
    for _, s in ipairs(slices) do
        if s.text == text then
            s.fn(s.args[1], s.args[2], s.args[3])
            return true
        end
    end
    error("tranche absente : " .. text .. " (" .. sliceTexts(slices) .. ")", 2)
end

-- ---------------------------------------------------------------- cas

case("KV_Convoy.txt, KV_Items.txt, traductions : deux pièces animées, coffre 200 à notre test, zone au pied des rampes", function()
    local script = stripComments(SRC.script)
    for _, s in ipairs({ "Left", "Right" }) do
        local model = "KV_ArmyLowboyTrailerRamp" .. s
        local mb = block(script, "model%s+" .. model .. "%s*{")
        expect(mb and mb:find("mesh%s*=%s*vehicles/" .. model .. "%s*,") and mb:find("static%s*=%s*false")
            and mb:find("shader%s*=%s*vehicle%s*,"), "modèle " .. model .. " : mesh, static = false, shader = vehicle")
        local f = io.open(MEDIA .. "/models_X/vehicles/" .. model .. ".fbx", "rb")
        expect(f ~= nil, "modèle " .. model .. ".fbx absent de models_X/vehicles")
        f:close()
        local body = block(block(script, "vehicle%s+KV_ArmyLowboyTrailer%s*{") or "", "part%s+KV_Ramp" .. s .. "%s*{")
        expect(body, "pièce KV_Ramp" .. s .. " absente de la remorque")
        expect(body:find("itemType%s*=%s*KnoxVisitor%.ConvoyRamp%s*,") and body:find("specificItem%s*=%s*false%s*,"),
            "KV_Ramp" .. s .. " : itemType = KnoxVisitor.ConvoyRamp et specificItem = false")
        local lua = block(body, "lua%s*{") or ""
        expect(lua:find("create%s*=%s*Vehicles%.Create%.Default%s*,") and lua:find("init%s*=%s*KnoxVisitor%.ConvoyRamps%.init%s*,"),
            "KV_Ramp" .. s .. " : lua { create = Vehicles.Create.Default, init = KnoxVisitor.ConvoyRamps.init }")
        expect(not body:find("table%s+uninstall") and not body:find("door%s*{") and not body:find("nodisplay"),
            "KV_Ramp" .. s .. " : ni démontage, ni porte, et visible dans la mécanique")
        expect(body:find("category%s*=%s*bodywork"), "KV_Ramp" .. s .. " : catégorie carrosserie")
        expect(body:find("file%s*=%s*" .. model .. "%s*,"), "KV_Ramp" .. s .. " : modèle " .. model)
        local ox, oy, oz = body:match("offset%s*=%s*([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)")
        expect(ox and near(tonumber(ox), 0, 1e-6) and near(tonumber(oy), 1.10, 1e-6) and near(tonumber(oz), -7.98, 1e-6),
            "KV_Ramp" .. s .. " : offset 0.0 1.10 -7.98 (axe des charnières, rapport du modeleur)")
        local take = "KV_Ramp" .. s .. "_closing"
        local anims = {}
        for id, b in body:gmatch("anim%s+(%w+)%s*(%b{})") do anims[id] = b end
        local want = { Close = { rev = false, still = false }, Open = { rev = true, still = false },
                       Closed = { rev = true, still = true }, Opened = { rev = false, still = true } }
        for id, w in pairs(want) do
            local b = anims[id]
            expect(b and b:find("anim%s*=%s*" .. take .. "%s*,"), "KV_Ramp" .. s .. " " .. id .. " : prise " .. take)
            expect((b:find("reverse%s*=%s*true") ~= nil) == w.rev, "KV_Ramp" .. s .. " " .. id .. " : reverse")
            expect((b:find("animate%s*=%s*false") ~= nil) == w.still, "KV_Ramp" .. s .. " " .. id .. " : animate")
            expect(not b:find("loop"), "KV_Ramp" .. s .. " " .. id .. " : pas de boucle")
            if not w.still then
                -- 45 images à 30 i/s : 1,5 s à rate 1.0, la durée du mouvement côté Lua (R.MOVE_MS)
                local rate = tonumber(b:match("rate%s*=%s*([%d%.]+)"))
                expect(rate and near(1.5 / rate * 1000, 1500, 1), "KV_Ramp" .. s .. " " .. id .. " : rate " .. tostring(rate))
            end
        end
    end
    local G = trailerGeom()
    local a = G.areas.KV_RampFoot
    expect(a and a[2] <= -9.9 and a[2] - a[4] / 2 <= -10.03 and a[2] + a[4] / 2 > -10.03 and a[3] >= 3.04,
        "area KV_RampFoot : au pied des rampes (bouts à z -10,03, x -1,52 à 1,52)")
    expect(G.partArea.KV_RampLeft == "KV_RampFoot" and G.partArea.KV_RampRight == "KV_RampFoot", "zone des rampes : KV_RampFoot")
    -- le coffre (0.6.4, choix du joueur du 18/12/2026) : à l'arrière, là où on manœuvre les rampes ; sa zone contient
    -- celle du pied des rampes et va jusqu'au bout du plateau (z -7,98), sans entrer dans la caisse ; les deux rampes
    -- (x 0,90 à 1,52 de chaque côté) sont dedans ; elle ne chevauche aucune roue
    local t = G.areas.TruckBed
    expect(t and t[1] - t[3] / 2 <= a[1] - a[3] / 2 and t[1] + t[3] / 2 >= a[1] + a[3] / 2
        and t[2] - t[4] / 2 <= a[2] - a[4] / 2 and t[2] + t[4] / 2 >= a[2] + a[4] / 2, "area TruckBed : contient KV_RampFoot")
    expect(t and t[2] + t[4] / 2 <= -7.85 and t[2] + t[4] / 2 >= -8.1, "area TruckBed : jusqu'au bout du plateau (z -7,98)")
    expect(t and t[1] - t[3] / 2 <= -1.52 and t[1] + t[3] / 2 >= 1.52, "area TruckBed : les deux rampes dedans")
    for _, w in ipairs({ "TireFrontLeft", "TireFrontRight", "TireRearLeft", "TireRearRight" }) do
        local r = G.areas[w]
        local apart = math.abs(r[1] - t[1]) * 2 >= r[3] + t[3] or math.abs(r[2] - t[2]) * 2 >= r[4] + t[4]
        expect(apart, "area TruckBed : ne chevauche pas " .. w)
    end
    expect(G.trunkTest == "KnoxVisitor.ConvoyRamps.containerAccess", "coffre : test = KnoxVisitor.ConvoyRamps.containerAccess")
    local body = block(script, "vehicle%s+KV_ArmyLowboyTrailer%s*{")
    local cb = block(block(body, "part%s+TrailerTrunk%s*{"), "container%s*{")
    expect(cb:find("capacity%s*=%s*200%s*,"), "coffre : capacité 200")
    expect(body:find("template%s*=%s*Trunk/part/TrailerTrunk"), "coffre : même id TrailerTrunk (gabarit du jeu)")
    local ib = block(stripComments(SRC.items), "item%s+ConvoyRamp%s*{")
    local weight = ib and tonumber(ib:match("Weight%s*=%s*([%d%.]+)"))
    expect(weight and weight * 2 >= 20 and weight * 2 <= 25, "objet ConvoyRamp : deux rampes de 20 à 25 kg en tout")
    -- les constantes du Lua suivent le script
    newWorld()
    local S = newProc("solo", { "solo" })
    expect(near(S.R.FOOT[1], a[1], 1e-6) and near(S.R.FOOT[2], a[2], 1e-6), "R.FOOT = centre de l'area KV_RampFoot")
    expect(S.R.FOOT_AREA == "KV_RampFoot" and S.R.AREA == "TruckBed" and S.R.TRANSFER_REACH == 5.0, "R.FOOT_AREA, R.AREA, R.TRANSFER_REACH")
    local tb = GEOM.areas.TruckBed
    expect(near(S.R.AREA_AT[1], tb[1], 1e-6) and near(S.R.AREA_AT[2], tb[2], 1e-6), "R.AREA_AT = centre de l'area TruckBed")
    expect(S.R.MOVE_MS == 1500 and S.R.ITEM == "KnoxVisitor.ConvoyRamp", "R.MOVE_MS et R.ITEM")
    for _, lang in ipairs(LANGS) do
        local ig = readAll(MEDIA .. "/lua/shared/Translate/" .. lang .. "/IG_UI.json")
        for _, k in ipairs(KEYS) do
            expect(ig:find('"' .. k .. '"%s*:%s*"[^"]+"'), lang .. " : clé " .. k .. " absente")
        end
        local it = readAll(MEDIA .. "/lua/shared/Translate/" .. lang .. "/ItemName.json")
        expect(it:find('"KnoxVisitor%.ConvoyRamp"%s*:%s*"[^"]+"'), lang .. " : nom de l'objet KnoxVisitor.ConvoyRamp")
    end
    local fr = readAll(MEDIA .. "/lua/shared/Translate/FR/IG_UI.json")
    for _, t in ipairs({ "Abaisser les rampes", "Relever les rampes", "Rampe gauche", "Rampe droite",
                         "Rampes baissées : relevez-les avant de rouler.", "Les rampes raclent la route !" }) do
        expect(fr:find(t, 1, true), "FR : texte choisi absent : " .. t)
    end
    local en = readAll(MEDIA .. "/lua/shared/Translate/EN/IG_UI.json")
    expect(en:find('"Lower Ramps"', 1, true) and en:find('"Raise Ramps"', 1, true), "EN : Lower Ramps / Raise Ramps")
end)

case("plan du mouvement B : gauche puis droite à l'abaissement, droite puis gauche au relevage, 1,5 s d'écart", function()
    newWorld()
    local R = newProc("solo", { "solo" }).R
    local function plan(l, r, lower)
        local steps, total = R.plan({ KV_rampL = l, KV_rampR = r }, lower)
        if steps == nil then return "rien", total end
        local t = {}
        for _, s in ipairs(steps) do table.insert(t, s.side .. (s.down and "v" or "^") .. s.at) end
        return table.concat(t, " "), total
    end
    local want = {
        { false, false, true, "Lv0 Rv1500", 3000 }, { nil, nil, true, "Lv0 Rv1500", 3000 },
        { true, false, true, "Rv0", 1500 }, { true, true, true, "rien", 0 },
        { true, true, false, "R^0 L^1500", 3000 }, { true, false, false, "L^0", 1500 },
        { false, false, false, "rien", 0 }, { false, true, false, "R^0", 1500 }, { false, true, true, "Lv0", 1500 },
    }
    for _, w in ipairs(want) do
        local got, total = plan(w[1], w[2], w[3])
        expect(got == w[4] and total == w[5], string.format("L=%s R=%s %s : %s / %d (attendu %s / %d)", tostring(w[1]),
            tostring(w[2]), w[3] and "abaisser" or "relever", got, total, w[4], w[5]))
    end
    expect(R.anyDown({ KV_rampR = true }) and not R.anyDown({}) and not R.anyDown({ KV_rampL = false }), "anyDown")
end)

case("coffre : ouvert à pied dans sa zone (à l'arrière, au pied des rampes) si au moins une rampe est baissée, sinon fermé", function()
    newWorld()
    local S = newProc("solo", { "solo" })
    local R, v, chr = S.R, S.trailer, S.playerObjs.solo
    local trunk = v:getPartById("TrailerTrunk")
    putAtTrunk("solo")
    expect(not v:canAccessContainer(trunk:getIndex(), chr), "rampes relevées : fermé")
    S.md.KV_rampL = true
    expect(v:canAccessContainer(trunk:getIndex(), chr), "rampe gauche baissée : ouvert")
    S.md.KV_rampL, S.md.KV_rampR = false, true
    expect(v:canAccessContainer(trunk:getIndex(), chr), "rampe droite baissée : ouvert")
    putAt("solo", 1.95, -0.80)        -- le flanc gauche des 0.6.1 à 0.6.3
    expect(not v:canAccessContainer(trunk:getIndex(), chr), "sur le flanc (coffre des 0.6.1 à 0.6.3) : fermé")
    putAt("solo", 0.0, -8.2)          -- juste derrière le plateau
    expect(v:canAccessContainer(trunk:getIndex(), chr), "au bout du plateau : ouvert")
    putAtFoot("solo")
    expect(v:canAccessContainer(trunk:getIndex(), chr), "au pied des rampes : ouvert")
    putAt("solo", 0.0, -11.5)
    expect(not v:canAccessContainer(trunk:getIndex(), chr), "à 1,5 case derrière les rampes : fermé")
    putAtTrunk("solo")
    W.players.solo.inTractor = true
    expect(not v:canAccessContainer(trunk:getIndex(), chr), "dans un véhicule : fermé")
    W.players.solo.inTractor = false
    expect(R.containerAccess(v, trunk, chr) == true and R.containerAccess(nil, trunk, chr) == false, "containerAccess")
end)

-- l'état du coffre change sur le serveur (choc, réparation) : le jeu l'envoie et chaque machine recalcule sa capacité
local function trunkCondition(c)
    for _, P in ipairs(W.procs) do P.trailer:getPartById("TrailerTrunk"):setCondition(c) end
end

case("coffre : capacité 200 (160 au plus bas) tenue par le serveur, chaque jeu et le solo, après chaque recalcul du jeu", function()
    newWorld()
    local S = newProc("server")
    local R = S.R
    expect(R.trunkCapacity(100) == 200 and R.trunkCapacity(99) == 198 and R.trunkCapacity(80) == 160 and
        R.trunkCapacity(0) == 160 and R.trunkCapacity(nil) == 200 and R.trunkCapacity(150) == 200,
        "R.trunkCapacity : deux fois la valeur du jeu")
    local bob = newProc("client", { "bob" }, "bob")
    putAt("bob", 0, -14)
    expect(S.trunk.cap == 100 and bob.trunk.cap == 100, "au chargement : la valeur du jeu (100)")
    run(1500)
    expect(S.trunk.cap == 200 and bob.trunk.cap == 200, "remise à 200 sur le serveur et chez bob (" .. S.trunk.cap .. "/" ..
        bob.trunk.cap .. ")")
    for _, c in ipairs({ 90, 50, 0, 100 }) do
        trunkCondition(c)
        run(1500)
        local want = math.max(80, math.min(100, c)) * 2
        expect(S.trunk.cap == want and bob.trunk.cap == want, "état " .. c .. " : " .. want .. " partout (" .. S.trunk.cap ..
            "/" .. bob.trunk.cap .. ")")
    end
    local n, m = S.trunk.sets, bob.trunk.sets
    run(3000)
    expect(S.trunk.sets == n and bob.trunk.sets == m, "capacité juste : rien de réécrit")
    -- coffre démonté (pas d'objet) : on n'y touche pas
    S.items.TrailerTrunk, bob.items.TrailerTrunk = false, false
    trunkCondition(70)
    run(1500)
    expect(S.trunk.cap == 80 and bob.trunk.cap == 80, "coffre démonté : la valeur du jeu reste")
    -- solo
    newWorld()
    local solo = newProc("solo", { "solo" })
    putAt("solo", 0, -14)
    run(1500)
    expect(solo.trunk.cap == 200, "solo : 200 (" .. solo.trunk.cap .. ")")
    noFaults()
end)

case("dédié : bob abaisse ; le serveur baisse la gauche puis la droite 1,5 s plus tard, chacun anime une fois, sons et bruits", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local alice = newProc("client", { "alice" }, "alice")
    putAt("bob", 0, -13)
    putAt("alice", 4, -12)
    run(1000)
    for _, P in ipairs({ bob, alice }) do
        expect(animsOf(P, "L") == "Closed" and animsOf(P, "R") == "Closed", P.name .. " : première vue, relevées : " .. animsOf(P, "L"))
        expect(#P.sounds == 0, P.name .. " : pas de son à la première vue")
        expect(P.dirty == 0, P.name .. " : fenêtre du butin pas relue à la première vue")
    end
    local slices = openMenu(bob, "bob")
    expect(sliceTexts(slices) == "IGUI_KV_RampsLower", "menu : seulement Abaisser (" .. sliceTexts(slices) .. ")")
    choose(slices, "IGUI_KV_RampsLower")
    run(5000)
    noFaults()
    expect(#bob.sent == 1 and bob.sent[1].cmd == "convoyRamps" and bob.sent[1].args.lower == true and bob.sent[1].args.vehicle == W.id,
        "une seule demande, { vehicle = id, lower = true }")
    local t0 = bob.sent[1].t
    expect(#S.mdLog == 2, "deux envois du ModData (un par rampe) : " .. #S.mdLog)
    local t1 = S.mdLog[1].t
    expect(S.mdLog[1].L == true and S.mdLog[1].R ~= true and t1 - t0 <= W.lat + 120, "la gauche d'abord, dès la demande")
    expect(S.mdLog[2].L == true and S.mdLog[2].R == true and near(S.mdLog[2].t - t1, 1500, 100), "la droite 1,5 s plus tard")
    for _, P in ipairs({ bob, alice }) do
        expect(movesOf(P, "L") == "Closed,Open" and movesOf(P, "R") == "Closed,Open",
            P.name .. " : une animation par rampe (" .. animsOf(P, "L") .. " / " .. animsOf(P, "R") .. ")")
        expect(framesConsistent(P, "L") and framesConsistent(P, "R"), P.name .. " : poses rejouées conformes à l'état")
        local tl, tr = animAt(P, "L", "Open"), animAt(P, "R", "Open")
        -- tick du serveur (100 ms) et contrôle du guetteur (10 images, 160 ms) : l'écart vu varie un peu
        expect(tl - t1 <= W.lat + 220 and near(tr - tl, 1500, 280), P.name .. " : gauche à " .. tl .. ", droite à " .. tr)
        local chain, gate, drop = soundsNamed(P, "TableLegChainDetach"), soundsNamed(P, "MetalGateOpen"), soundsNamed(P, "MetalBarDrop")
        expect(#chain == 2 and #gate == 2 and #drop == 2, P.name .. " : trois sons par rampe")
        expect(near(chain[1].t, tl, 20) and chain[1].t < gate[1].t and near(drop[1].t - tl, 1500, 40) and near(drop[2].t - tr, 1500, 40),
            P.name .. " : chaîne au départ, portail pendant la descente, barre au sol à 1,5 s")
        local x, y = toWorld(1.21, -10.03)
        expect(near(drop[1].x, x, 0.05) and near(drop[1].y, y, 0.05), P.name .. " : la barre tombe au bout de la rampe gauche")
        expect(#soundsNamed(P, "MetalGateClose") == 0, P.name .. " : pas de son de relevage")
    end
    expect(#S.noises == 2 and S.noises[1].radius == 8 and near(S.noises[1].t - t1, 1500, 120) and near(S.noises[2].t - t1, 3000, 120),
        "deux bruits de 8 cases au serveur, quand chaque rampe touche le sol (" .. #S.noises .. ")")
    local x, y = toWorld(-1.21, -10.03)
    expect(S.noises[2].x == math.floor(x) and S.noises[2].y == math.floor(y), "le second au bout de la rampe droite")
    local act = nil
    for _, a in ipairs({ bob.queue[1] }) do act = a end
    expect(act == nil, "action finie")
    expect(bob.loot ~= nil and bob.loot.visible and not bob.loot.isCollapsed and bob.loot.shown == bob.container
        and bob.loot.cleared, "abaissement fini : la fenêtre du butin de bob s'ouvre sur le coffre")
    expect(alice.loot == nil, "alice (à 4 cases, hors de la zone) : sa fenêtre pas touchée")
    expect(bob.dirty == 3 and alice.dirty == 2, "fenêtres du butin relues à chaque rampe, chez chacun, et une fois de plus chez bob "
        .. "pour montrer le coffre (" .. bob.dirty .. "/" .. alice.dirty .. ")")
    expect(#bob.halos == 0 and #alice.halos == 0, "aucun texte : bob venu par le menu, alice hors de la zone (" .. halosOf(bob) .. ")")
end)

case("fenêtre du butin : le coffre listé à l'arrière, rampes baissées, une fois, sorti au relevage ; ailleurs rien", function()
    newWorld({ md = { KV_rampL = true, KV_rampR = true } })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local alice = newProc("client", { "alice" }, "alice")
    putAtTrunk("bob")
    putAt("alice", 1.95, -0.80)                  -- le flanc gauche, coffre des 0.6.1 à 0.6.3
    run(500)
    bob.env.getPlayerLoot(0)
    alice.env.getPlayerLoot(0)
    bob.env.ISInventoryPage.dirtyUI()
    alice.env.ISInventoryPage.dirtyUI()
    expect(lootCount(bob, bob.container) == 1 and lootCount(bob, bob.bagInv) == 1 and bob.loot.explored == 1
        and bob.loot.backpacks[1].name == "IGUI_VehiclePartTrailerTrunk" and bob.loot.backpacks[2].inventory == bob.bagInv,
        "bob à l'arrière, rampes baissées : le coffre (« Remorque »), puis son sac, coffre exploré")
    expect(lootCount(alice, alice.container) == 0, "alice sur le flanc (hors de la zone du coffre) : pas de coffre")
    putAtFoot("alice")
    alice.env.ISInventoryPage.dirtyUI()
    expect(lootCount(alice, alice.container) == 1, "alice au pied des rampes : le coffre")
    W.gameSeesTrailer = true
    bob.env.ISInventoryPage.dirtyUI()
    expect(lootCount(bob, bob.container) == 1, "le jeu a déjà mis le coffre : pas de second bouton (" .. lootCount(bob, bob.container) .. ")")
    W.gameSeesTrailer = false
    bob.loot.onCharacter = true
    bob.loot:refreshBackpacks()
    expect(lootCount(bob, bob.container) == 0, "fenêtre de l'inventaire du personnage : rien")
    bob.loot.onCharacter = false
    expect(sliceTexts(openMenu(bob, "bob")) == "IGUI_KV_RampsRaise", "dans la zone du coffre : la tranche des rampes")
    choose(openMenu(alice, "alice"), "IGUI_KV_RampsRaise")
    run(4000)
    expect(lootCount(bob, bob.container) == 0 and lootCount(bob, bob.bagInv) == 0, "rampes relevées par alice : le coffre sort de la fenêtre de bob")
    noFaults()
end)

case("relever : la droite puis la gauche ; une seule baissée : « Abaisser » baisse l'autre, « Relever » relève la seule", function()
    newWorld({ md = { KV_rampL = true, KV_rampR = true } })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtFoot("bob")
    run(500)
    expect(animsOf(bob, "L") == "Opened" and animsOf(bob, "R") == "Opened", "première vue : baissées")
    local slices = openMenu(bob, "bob")
    expect(sliceTexts(slices) == "IGUI_KV_RampsRaise", "deux baissées : seulement Relever")
    choose(slices, "IGUI_KV_RampsRaise")
    run(4000)
    noFaults()
    expect(movesOf(bob, "R") == "Opened,Close" and movesOf(bob, "L") == "Opened,Close", "une animation par rampe : " .. animsOf(bob, "L"))
    expect(near(animAt(bob, "L", "Close") - animAt(bob, "R", "Close"), 1500, 150), "la droite d'abord, la gauche 1,5 s plus tard")
    expect(#soundsNamed(bob, "MetalGateClose") == 2 and #soundsNamed(bob, "TableLegChainAttach") == 2
        and #soundsNamed(bob, "MetalBarDrop") == 0, "sons du relevage")
    expect(#S.noises == 0, "pas de bruit au relevage")
    expect(bob.loot == nil, "pas de fenêtre du butin au relevage")
    expect(bob.dirty == 2, "fenêtre du butin relue à chaque rampe relevée (" .. bob.dirty .. ")")
    -- une seule baissée
    S.md.KV_rampL, S.md.KV_rampR = true, false
    S.trailer:transmitModData()
    run(500)
    slices = openMenu(bob, "bob")
    expect(sliceTexts(slices) == "IGUI_KV_RampsLower,IGUI_KV_RampsRaise", "une baissée : les deux tranches")
    choose(slices, "IGUI_KV_RampsLower")
    local before = #S.mdLog
    run(3000)
    expect(#S.mdLog == before + 1 and S.md.KV_rampR == true and S.md.KV_rampL == true, "abaisser : seule la droite bouge")
    expect(bob.queue[1] == nil, "action d'une rampe finie")
    S.md.KV_rampR = false
    S.trailer:transmitModData()
    run(500)
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsRaise")
    run(3000)
    expect(S.md.KV_rampL == false and S.md.KV_rampR == false, "relever : la gauche seule, tout est relevé")
    noFaults()
end)

case("solo : pas de double animation, action de 3 s (1,5 s pour une rampe), rien d'envoyé", function()
    newWorld()
    local S = newProc("solo", { "solo" })
    putAt("solo", 0, -12)
    run(300)
    choose(openMenu(S, "solo"), "IGUI_KV_RampsLower")
    local act = S.queue[2]
    expect(act and act.KV_convoyRamps and act.lower == true, "la marche puis l'action")
    run(5000)
    noFaults()
    expect(movesOf(S, "L") == "Closed,Open" and movesOf(S, "R") == "Closed,Open", "une animation par rampe : " .. animsOf(S, "L") .. " / " .. animsOf(S, "R"))
    expect(framesConsistent(S, "L") and framesConsistent(S, "R"), "poses rejouées conformes à l'état")
    expect(act._anim == "VehicleTrailer" and act._performCalled and not act._stopCalled, "action jouée jusqu'au bout")
    expect(near(act._doneAt - S.sent[1].t, 3000, 40), "action de 3 s pour deux rampes (" .. (act._doneAt - S.sent[1].t) .. ")")
    expect(S.transmits.md == 0 and S.transmits.item == 0, "rien d'envoyé en solo")
    expect(S.loot ~= nil and S.loot.visible and S.loot.shown == S.container, "fenêtre du butin ouverte sur le coffre")
    expect(#S.noises == 2, "bruits des rampes au sol en solo")
    S.md.KV_rampR = false
    run(300)
    choose(openMenu(S, "solo"), "IGUI_KV_RampsRaise")
    act = S.queue[2]
    run(3000)
    expect(act._performCalled and near(act._doneAt - S.sent[2].t, 1500, 40), "une rampe : action de 1,5 s")
end)

case("refus : convoi qui roule (vitesse lue ou déplacement), rampes qui bougent, trop loin, dans un véhicule ; texte et action arrêtée", function()
    newWorld({ serverSeesSpeed = true })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtFoot("bob")
    run(500)
    bob.halos = {}                               -- « Le chargement est fermé » (il est dans la zone du coffre)
    -- convoi qui roule, vitesse lue par le serveur
    W.vel = 5
    run(300)
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    -- refusé tout de suite au menu (17/12/2026) : rien en file, le texte
    expect(#bob.queue == 0, "convoi qui roule : rien en file (" .. #bob.queue .. ")")
    run(600)
    expect(halosOf(bob) == "IGUI_KV_RampsRolling" and #bob.sent == 0,
        "refus dans le jeu du joueur : « Arrêtez d'abord le convoi », une fois, rien d'envoyé (" .. halosOf(bob) .. ")")
    local chr, tv = bob.playerObjs.bob, bob.trailer
    putAt("bob", 0, -20)
    expect(bob.RC.whyNot(chr, tv) == "IGUI_KV_RampsRolling", "roule et loin : le convoi qui roule d'abord")
    W.vel = 0
    run(1200)
    expect(bob.RC.whyNot(chr, tv) == "IGUI_KV_RampsTooFar", "arrêté et loin : trop loin")
    W.vel = 5
    run(600)
    bob.halos = {}
    local P = S.playerObjs.bob or (function() local o = nil; for _, x in pairs(S.playerObjs) do o = x end; return o end)()
    if P == nil then P = makePlayer(S, "bob") end
    putAtFoot("bob")
    expect(S.RS.request(P, { vehicle = W.id, lower = true }, W.now) == "rolling", "serveur : refus, le convoi roule")
    putAt("bob", 0, -20)
    expect(S.RS.request(P, { vehicle = W.id, lower = true }, W.now) == "rolling", "serveur : loin d'un convoi qui roule, le convoi d'abord")
    putAtFoot("bob")
    W.vel = 0
    run(300)
    expect(halosOf(bob):find("IGUI_KV_RampsRolling", 1, true), "bob lit « Arrêtez d'abord le convoi » : " .. halosOf(bob))
    expect(S.md.KV_rampL ~= true and #S.mdLog == 0, "rien n'a bougé")
    -- remorque tirée par un autre joueur : le serveur lit 0, il estime par le déplacement
    W.serverSeesSpeed = false
    local e = S.R.track(S.trailer)
    e.x, e.y, e.t, e.kmh = W.tx, W.ty - 0.7, W.now - 500, 0      -- 0,7 case en 0,5 s : 5 km/h
    expect(S.RS.rolling(S.trailer, e, W.now), "déplacement depuis le dernier relevé : roule")
    e.x, e.y, e.t, e.kmh = W.tx, W.ty, W.now - 100, 6             -- relevé trop récent pour estimer ; le dernier : 6 km/h
    expect(S.RS.rolling(S.trailer, e, W.now), "vitesse du dernier relevé : roule")
    e.x, e.y, e.t, e.kmh = W.tx, W.ty, W.now - 500, 0
    expect(not S.RS.rolling(S.trailer, e, W.now), "arrêtée : ne roule pas")
    W.serverSeesSpeed, W.trailerBlind, W.vel = true, true, 4      -- seul le tracteur lit sa vitesse
    expect(S.RS.rolling(S.trailer, {}, W.now), "le tracteur roule : roule")
    W.serverSeesSpeed, W.trailerBlind, W.vel = false, nil, 0
    -- convoi qui roule vu seulement du serveur : l'action démarre chez le joueur, le serveur refuse, l'action s'arrête
    W.vel = 0
    run(1200)
    local ee = S.R.track(S.trailer)
    ee.kmh = 7
    S.RS.nextCheck = W.now + 100000
    bob.halos = {}
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    act = bob.queue[2]
    run(1500)
    expect(halosOf(bob) == "IGUI_KV_RampsRolling", "texte du refus : " .. halosOf(bob))
    expect(act._begun and act._stopCalled and not act._performCalled, "action arrêtée après le refus")
    expect(#S.mdLog == 0, "rien n'a bougé")
    ee.kmh = 0
    S.RS.nextCheck = nil
    -- rampes qui bougent : une seconde demande pendant le mouvement
    bob.halos = {}
    expect(S.RS.request(P, { vehicle = W.id, lower = true }, W.now) == "ok", "première demande acceptée")
    expect(S.RS.request(P, { vehicle = W.id, lower = false }, W.now + 500) == "busy", "seconde pendant le mouvement : refusée")
    run(4000)
    expect(halosOf(bob) == "IGUI_KV_RampsMoving", "texte « bougent encore » : " .. halosOf(bob))
    expect(S.md.KV_rampL == true and S.md.KV_rampR == true, "le premier mouvement va au bout")
    expect(S.RS.request(P, { vehicle = W.id, lower = false }, W.now) == "ok", "après le mouvement : acceptée")
    run(4000)
    -- trop loin
    bob.halos = {}
    putAt("bob", 0, -17)
    expect(S.RS.request(P, { vehicle = W.id, lower = true }, W.now) == "far", "trop loin : refusée")
    putAt("bob", 1.95, -0.80)
    expect(S.RS.request(P, { vehicle = W.id, lower = true }, W.now) == "far",
        "depuis le flanc (coffre des 0.6.1 à 0.6.3) : refusée, on manœuvre au pied des rampes")
    putAt("bob", 0, -17)
    run(300)
    expect(halosOf(bob) == "IGUI_KV_RampsTooFar", "texte « approchez-vous »")
    -- dans un véhicule, ou une demande fausse
    putAtFoot("bob")
    W.players.bob.inTractor = true
    expect(S.RS.request(P, { vehicle = W.id, lower = true }, W.now) == "bad", "dans un véhicule : rien")
    W.players.bob.inTractor = false
    expect(S.RS.request(P, { vehicle = W.tractorId, lower = true }, W.now) == "bad", "autre véhicule : rien")
    expect(S.RS.request(P, { vehicle = "77", lower = true }, W.now) == "bad", "id pas un nombre : rien")
    expect(S.md.KV_rampL == false and S.md.KV_rampR == false, "rien n'a bougé")
    noFaults()
end)

case("première vue et init : convoi neuf (gauche baissée), vieux convoi (relevées, objets posés par le serveur), joueur arrivé plus tard", function()
    -- convoi neuf : marqué à la pose, dans le même tick, sans envoi
    newWorld()
    local S = newProc("server")
    S.R.markNew(S.trailer)
    expect(S.md.KV_rampL == true and S.md.KV_rampR == false and S.transmits.md == 0, "R.markNew : gauche baissée, droite relevée, sans envoi")
    local bob = connect({ "bob" }, "bob")
    putAt("bob", 0, -14)
    run(1000)
    expect(animsOf(bob, "L") == "Opened" and animsOf(bob, "R") == "Closed" and #bob.sounds == 0,
        "convoi neuf vu par bob : gauche baissée, droite relevée, figées, sans son (" .. animsOf(bob, "L") .. "/" .. animsOf(bob, "R") .. ")")
    -- vieux convoi : pièces sans objet, pas d'état
    newWorld({ items = false, autoInit = false })
    S = newProc("server")
    bob = newProc("client", { "bob" }, "bob")
    putAt("bob", 0, -14)
    bob.R.init(bob.trailer, bob.trailer:getPartById("KV_RampLeft"))
    expect(not bob.items.L and bob.transmits.item == 0, "init chez un joueur : rien")
    run(1000)
    expect(animsOf(bob, "L") == "" and animsOf(bob, "R") == "", "pas d'animation avant l'objet")
    serverInit(S)
    expect(S.items.L and S.items.R and S.transmits.item == 2, "init du serveur : objets posés et envoyés")
    serverInit(S)
    expect(S.transmits.item == 2, "objets déjà là : rien de plus")
    expect(#S.R.trailers == 1 and S.R.trailers[1].v == S.trailer, "remorque suivie par le serveur, une fois")
    run(1000)
    expect(animsOf(bob, "L") == "Closed" and animsOf(bob, "R") == "Closed", "objets arrivés : relevées, figées")
    expect(S.md.KV_rampL == nil and S.md.KV_rampR == nil, "vieux convoi : pas d'état écrit (relevées)")
    -- solo : init pose l'objet sans rien envoyer
    newWorld({ items = false, autoInit = false })
    local solo = newProc("solo", { "solo" })
    serverInit(solo)
    expect(solo.items.L and solo.items.R and solo.transmits.item == 0, "solo : objets posés, rien d'envoyé")
    -- joueur arrivé plus tard
    newWorld()
    S = newProc("server")
    bob = newProc("client", { "bob" }, "bob")
    putAtFoot("bob")
    run(300)
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    run(4500)
    local carl = connect({ "carl" }, "carl")
    putAt("carl", 3, -14)
    run(1000)
    expect(animsOf(carl, "L") == "Opened" and animsOf(carl, "R") == "Opened" and #carl.sounds == 0,
        "carl, arrivé après : baissées d'emblée, sans son")
    noFaults()
end)

case("pose figée rejouée toutes les 5 s, jamais pendant un mouvement ; remorque rechargée : première vue", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtFoot("bob")
    run(5600)
    expect(animsOf(bob, "L") == "Closed,Closed", "pose rejouée après 5 s : " .. animsOf(bob, "L"))
    -- un mouvement qui couvre l'heure du rafraîchissement suivant (vers 10,6 s)
    run(4000)
    S.RS.request(makePlayer(S, "bob"), { vehicle = W.id, lower = true }, W.now)
    run(7000)
    local start = animAt(bob, "L", "Open")
    for _, a in ipairs(bob.anims) do
        if a.side == "L" and (a.id == "Opened" or a.id == "Closed") then
            expect(not (a.t > start and a.t < start + 1500), "pose figée jouée pendant le mouvement, à " .. a.t)
        end
    end
    expect(animsOf(bob, "L"):find("Closed,Closed,Open,Opened", 1, true), "après le mouvement, la pose baissée : " .. animsOf(bob, "L"))
    -- remorque rechargée chez bob (nouvel objet, même id) : première vue
    local n = #bob.anims
    W.removed = true
    run(2500)
    expect(bob.RC.state[W.id] == nil, "remorque sortie du monde : son état est oublié")
    W.removed = false
    run(2500)
    local after = {}
    for i = n + 1, #bob.anims do if bob.anims[i].side == "L" then table.insert(after, bob.anims[i].id) end end
    expect(after[1] == "Opened" and #soundsNamed(bob, "TableLegChainDetach") == 2, "rechargée : pose figée sans son (" .. table.concat(after, ",") .. ", " .. #soundsNamed(bob, "TableLegChainDetach") .. ")")
    -- zone rechargée entre deux relevés de la liste : nouvel objet, même id ; son modèle est neuf : première vue au relevé suivant (2 s)
    run(500)
    n = #bob.anims
    local t = W.now
    bob.RC.state[W.id].refreshAt = W.now + 100000     -- pas de pose rejouée par le rafraîchissement pendant l'essai
    makeVehicles(bob)
    run(2300)
    after = {}
    for i = n + 1, #bob.anims do if bob.anims[i].side == "R" then table.insert(after, bob.anims[i].id .. "@" .. (bob.anims[i].t - t)) end end
    expect(after[1] ~= nil and after[1]:find("^Opened@") and tonumber(after[1]:match("@(%d+)")) <= 2200,
        "nouvel objet au même id : pose figée au relevé suivant de la liste (" .. table.concat(after, ",") .. ")")
    noFaults()
end)

case("rouler rampes baissées : messages au conducteur seulement, raclement dans chaque jeu, bruit du serveur ; rien rampes relevées", function()
    newWorld({ md = { KV_rampL = true, KV_rampR = false } })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local alice = newProc("client", { "alice" }, "alice")
    W.players.bob = { x = 0, y = 0, inTractor = true }
    W.driver = "bob"
    putAt("alice", 6, -12)
    run(2000)
    expect(#bob.halos == 0 and #soundsNamed(alice, "GarageDoorOpen") == 0 and #S.noises == 0, "à l'arrêt : rien")
    local tStart = W.now
    W.vel = 10
    run(6000)
    expect(halosOf(bob) == "IGUI_KV_RampsDown,IGUI_KV_RampsScrape", "conducteur : les deux messages, une fois : " .. halosOf(bob))
    expect(bob.halos[2].t - bob.halos[1].t >= 2000, "au moins 2 s entre les deux")
    expect(bob.halos[1].t - tStart <= 400, "le premier au départ (" .. (bob.halos[1].t - tStart) .. " ms)")
    expect(#alice.halos == 0, "rien pour alice")
    for _, P in ipairs({ bob, alice }) do
        local n = #soundsNamed(P, "GarageDoorOpen")
        expect(n >= 2 and n <= 3, P.name .. " : raclement répété toutes les 2,5 s (" .. n .. ")")
    end
    expect(#S.noises >= 4 and #S.noises <= 7 and S.noises[1].radius == 10, "bruit du raclement au serveur, une fois par seconde : " .. #S.noises)
    -- arrêt puis départ : de nouveau
    W.vel = 0
    run(2000)
    local nh, nn = #bob.halos, #S.noises
    W.vel = 10
    run(3000)
    expect(#bob.halos == nh + 2, "nouveau départ : de nouveau les messages")
    -- lentement : message de départ, pas de raclement
    W.vel = 0
    run(2000)
    nh = #bob.halos
    local ns, nn2 = #soundsNamed(alice, "GarageDoorOpen"), #S.noises
    W.vel = 2
    run(4000)
    expect(#bob.halos == nh + 1 and bob.halos[#bob.halos].text == "IGUI_KV_RampsDown", "2 km/h : le message de départ seul")
    expect(#soundsNamed(alice, "GarageDoorOpen") == ns and #S.noises == nn2, "2 km/h : pas de raclement")
    -- rampes relevées : rien
    W.vel = 0
    S.md.KV_rampL = false
    S.trailer:transmitModData()
    run(2000)
    nh, ns, nn = #bob.halos, #soundsNamed(alice, "GarageDoorOpen"), #S.noises
    W.vel = 15
    run(5000)
    expect(#bob.halos == nh and #soundsNamed(alice, "GarageDoorOpen") == ns and #S.noises == nn, "rampes relevées : ni message, ni son, ni bruit")
    -- passager : pas de message
    W.vel = 0
    S.md.KV_rampL = true
    S.trailer:transmitModData()
    W.driver = "carl"
    run(1000)
    nh = #bob.halos
    W.vel = 10
    run(3000)
    expect(#bob.halos == nh, "bob passager : pas de message")
    noFaults()
end)

case("menu radial : nos tranches près du pied des rampes ou du coffre, à pied, pour la remorque ; menu du jeu gardé ; installé une fois", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtFoot("bob")
    run(300)
    local slices = openMenu(bob, "bob")
    expect(bob.towingCalls == 1, "le menu d'attelage du jeu est toujours appelé")
    expect(#slices == 1 and slices[1].tex.path == "media/ui/vehicles/vehicle_exit.png", "icône des portières du jeu")
    -- OnGameStart de nouveau (rechargement) : pas de seconde enveloppe
    bob.RC.installMenu()
    for _, h in ipairs(bob.handlers.OnGameStart) do h() end
    slices = openMenu(bob, "bob")
    expect(#slices == 1 and bob.towingCalls == 2, "une seule tranche, une seule fois le menu du jeu")
    putAt("bob", 0, -16)
    expect(#openMenu(bob, "bob") == 0, "à 6 cases : rien")
    putAt("bob", 4.5, -3)
    expect(#openMenu(bob, "bob") == 0, "le long du flanc (coffre des 0.6.1 à 0.6.3) : rien")
    putAt("bob", -4.5, 6)
    expect(#openMenu(bob, "bob") == 0, "à l'avant, de l'autre côté : rien")
    putAtTrunk("bob")
    expect(#openMenu(bob, "bob") == 1, "dans la zone du coffre : la tranche")
    putAt("bob", 2.5, -12.5)
    expect(#openMenu(bob, "bob") == 1, "près de l'arrière : la tranche")
    expect(#openMenu(bob, "bob", bob.tractor) == 0, "le tracteur : rien")
    W.players.bob.inTractor = true
    expect(#openMenu(bob, "bob") == 0, "dans un véhicule : rien")
    W.players.bob.inTractor = false
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    expect(bob.queue[1]._path and bob.queue[1].area == "KV_RampFoot" and bob.queue[2].KV_convoyRamps, "marche jusqu'au pied des rampes, puis l'action")
    noFaults()
end)

case("aucun refus muet : le convoi démarre pendant que bob se tourne ; le texte une fois, rien d'envoyé", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAtFoot("bob")
    run(300)
    bob.halos = {}                               -- « Le chargement est fermé » (il est dans la zone du coffre)
    W.players.bob.turn = 20
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    local act = bob.queue[2]
    run(560)                                     -- la marche (0,5 s), puis le personnage se tourne
    expect(act._begun and act._waiting, "l'action attend que le personnage soit tourné")
    W.vel = 5
    run(300)
    expect(act._invalid and not act._stopCalled, "isValid faux pendant le demi-tour : action retirée par le jeu, sans stop")
    expect(halosOf(bob) == "IGUI_KV_RampsRolling", "le texte, une fois : " .. halosOf(bob))
    expect(#bob.sent == 0 and S.md.KV_rampL ~= true, "rien d'envoyé, rien n'a bougé")
    W.vel = 0
    -- trop loin pendant l'action (le joueur s'en va) : « Approchez-vous… », une fois
    run(300)
    bob.halos = {}
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    run(800)
    putAt("bob", 0, -20)
    run(300)
    run(300)
    expect(halosOf(bob) == "IGUI_KV_RampsTooFar", "parti en route, puis le refus du serveur : une fois (" .. halosOf(bob) .. ")")
    -- le convoi démarre pendant la marche : refus au départ de l'action, avec son texte
    W.vel = 0
    putAtFoot("bob")
    run(2000)
    bob.halos = {}
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    run(200)
    W.vel = 5
    run(600)
    expect(halosOf(bob) == "IGUI_KV_RampsRolling" and #bob.queue == 0, "démarré pendant la marche : " .. halosOf(bob))
    W.vel = 0
    -- le convoi démarre pendant l'action commencée (la demande est partie, acceptée) : arrêtée par stop, le texte une fois
    run(2000)
    bob.halos = {}
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    local act2 = bob.queue[2]
    run(900)                                     -- la marche (0,5 s), puis l'action commence
    expect(act2.started and #bob.sent >= 1, "action commencée, demande partie")
    W.vel = 5
    run(300)
    W.vel = 0
    expect(act2._invalid and act2._stopCalled and halosOf(bob) == "IGUI_KV_RampsRolling",
        "convoi qui démarre pendant l'action : stop, le texte une fois (" .. halosOf(bob) .. ")")
    noFaults()
end)

case("aucun refus muet : chemin impossible jusqu'au pied des rampes, le texte du jeu, rien d'envoyé", function()
    newWorld()
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAt("bob", 2.5, -12.5)
    run(300)
    W.noPath = true
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    run(800)
    expect(halosOf(bob) == "IGUI_PlayerText_NoWayToTrailer", "texte du jeu : " .. halosOf(bob))
    expect(#bob.queue == 0 and #bob.sent == 0, "file vidée, rien d'envoyé")
    W.noPath = nil
    noFaults()
end)

case("coffre fermé : « Le chargement est fermé… » une fois par entrée dans sa zone, rampes relevées ; rien rampes baissées", function()
    newWorld({ md = { KV_rampL = false, KV_rampR = false } })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local R = bob.RC
    local seen = {}
    expect(R.cargoDecide(seen, 77, true, false) == true, "entrée, rampes relevées : dit")
    expect(R.cargoDecide(seen, 77, true, false) == false, "toujours dedans : pas redit")
    expect(R.cargoDecide(seen, 77, false, false) == false and seen[77] == nil, "sorti : oublié")
    expect(R.cargoDecide(seen, 77, true, true) == false, "entrée, une rampe baissée : rien")
    expect(R.cargoDecide(seen, 77, true, false) == false, "rampes relevées pendant qu'il est dedans : rien de plus")
    putAt("bob", 1.95, -0.80)
    run(500)
    expect(halosOf(bob) == "", "sur le flanc (coffre des 0.6.1 à 0.6.3) : rien (" .. halosOf(bob) .. ")")
    putAtFoot("bob")
    run(3000)
    expect(halosOf(bob) == "IGUI_KV_RampsClosed", "au pied des rampes, dans la zone du coffre : une fois (" .. halosOf(bob) .. ")")
    putAtTrunk("bob")
    run(500)
    expect(halosOf(bob) == "IGUI_KV_RampsClosed", "toujours dans la zone : pas redit (" .. halosOf(bob) .. ")")
    putAt("bob", 1.95, -0.80)
    run(500)
    putAtTrunk("bob")
    run(500)
    expect(halosOf(bob) == "IGUI_KV_RampsClosed,IGUI_KV_RampsClosed", "de nouveau à l'entrée suivante : " .. halosOf(bob))
    W.players.bob.inTractor = true
    putAt("bob", 1.95, -0.80)
    run(300)
    putAtTrunk("bob")
    run(500)
    expect(select(2, halosOf(bob):gsub("RampsClosed", "")) == 2, "assis dans un véhicule : rien")
    W.players.bob.inTractor = false
    -- en marche vers le pied des rampes (la marche en cours, l'action des rampes en file) : rien en entrant dans la zone
    W.players.bob.x, W.players.bob.y = toWorld(0, -13)
    run(500)
    bob.halos = {}
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    putAtTrunk("bob")                            -- le personnage entre dans la zone pendant la marche (0,5 s)
    run(300)
    expect(bob.queue[1] ~= nil and bob.queue[1]._path and halosOf(bob) == "", "pendant la marche, dans la zone : rien (" .. halosOf(bob) .. ")")
    run(4500)
    expect(halosOf(bob) == "" and S.md.KV_rampL == true, "rampes baissées, rien dit")
    S.md.KV_rampL, S.md.KV_rampR = false, false
    S.trailer:transmitModData()
    putAt("bob", 0, -13)
    run(800)
    bob.halos = {}
    -- venu par le menu baisser les rampes : rien en entrant dans la zone, même si le serveur refuse
    local ee = S.R.track(S.trailer)
    ee.kmh = 7
    S.RS.nextCheck = W.now + 100000
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    run(4500)
    expect(halosOf(bob) == "IGUI_KV_RampsRolling", "par le menu, refusé : seulement le refus (" .. halosOf(bob) .. ")")
    expect(bob.RC.handlingRamps(bob.playerObjs.bob) == false, "plus d'action des rampes en file")
    noFaults()
end)

case("abaissement fini : le coffre s'ouvre dans la fenêtre du butin, sans un mot ; rien au relevage ni après un refus", function()
    newWorld({ md = { KV_rampL = false, KV_rampR = false } })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    putAt("bob", 0, -13)
    run(300)
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    run(4500)
    expect(halosOf(bob) == "", "après l'abaissement : rien dit (" .. halosOf(bob) .. ")")
    expect(bob.loot ~= nil and bob.loot.visible and bob.loot.shown == bob.container and lootCount(bob, bob.container) == 1,
        "la fenêtre du butin ouverte sur le coffre")
    bob.loot.visible, bob.loot.shown = false, nil
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsRaise")
    run(4500)
    expect(halosOf(bob) == "", "au relevage : rien (" .. halosOf(bob) .. ")")
    expect(not bob.loot.visible and lootCount(bob, bob.container) == 0, "au relevage : fenêtre pas rouverte, coffre sorti")
    expect(not bob.RC.showTrunk(bob.playerObjs.bob, bob.trailer), "showTrunk, rampes relevées : rien")
    -- refus du serveur (le convoi roule, vu du serveur seul) : seulement le texte du refus
    local ee = S.R.track(S.trailer)
    ee.kmh = 7
    S.RS.nextCheck = W.now + 100000
    choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
    run(4500)
    expect(halosOf(bob) == "IGUI_KV_RampsRolling", "refus : " .. halosOf(bob))
    expect(not bob.loot.visible, "refus : fenêtre pas ouverte")
    noFaults()
end)

case("0.7.5 : à la manette, la fenêtre du butin prend la main sur le coffre ; à la souris, rien ne change", function()
    for _, who in ipairs({ "bob", "alice" }) do
        newWorld()
        newProc("server")
        local bob = newProc("client", { "bob" }, "bob")
        W.joypad = who
        putAtTrunk("bob")
        run(100)
        choose(openMenu(bob, "bob"), "IGUI_KV_RampsLower")
        run(4500)
        expect(bob.loot ~= nil and bob.loot.visible and bob.loot.shown == bob.container, who .. " : fenêtre ouverte sur le coffre")
        if who == "bob" then
            expect(bob.focused == bob.loot and bob.banned == true, "manette de bob : la fenêtre a la main, le personnage ne frappe pas")
        else
            expect(bob.focused == nil and bob.banned == nil and not bob.loot.isCollapsed, "bob à la souris : fenêtre dépliée, rien d'autre")
        end
        noFaults()
    end
    W.joypad = nil
end)

case("touche V au pied des rampes baissées : le jeu ne trouve rien, la remorque est prise ; ailleurs le choix du jeu", function()
    newWorld({ md = { KV_rampL = true, KV_rampR = true } })
    local S = newProc("server")
    local bob = newProc("client", { "bob" }, "bob")
    local M = bob.env.ISVehicleMenu
    local chr = bob.playerObjs.bob
    putAtFoot("bob")
    run(300)
    expect(M.KV_convoyPick == true, "enveloppe posée au chargement")
    W.gamePick = nil
    expect(M.getVehicleToInteractWith(chr) == bob.trailer, "au pied des rampes, le jeu ne trouve rien : la remorque")
    putAtTrunk("bob")
    expect(M.getVehicleToInteractWith(chr) == bob.trailer, "au centre de la zone du coffre : la remorque")
    putAt("bob", 1.2, -11.9)
    expect(M.getVehicleToInteractWith(chr) == bob.trailer, "à 2,3 cases du pied, hors des zones : la remorque")
    putAt("bob", 0, -14)
    expect(M.getVehicleToInteractWith(chr) == nil, "à 4 cases derrière : rien")
    putAt("bob", 1.95, -0.80)
    expect(M.getVehicleToInteractWith(chr) == nil, "sur le flanc, le jeu ne trouve rien : rien")
    putAtFoot("bob")
    W.gamePick = "tractor"
    expect(M.getVehicleToInteractWith(chr) == bob.tractor, "le jeu trouve un véhicule : le sien d'abord")
    W.gamePick = nil
    W.players.bob.inTractor = true
    expect(M.getVehicleToInteractWith(chr) == nil, "assis dans un véhicule : rien de plus")
    W.players.bob.inTractor = false
    -- OnGameStart de nouveau : pas de seconde enveloppe
    local calls = bob.pickCalls or 0
    for _, h in ipairs(bob.handlers.OnGameStart) do h() end
    M.getVehicleToInteractWith(chr)
    expect((bob.pickCalls or 0) - calls == 1, "une seule enveloppe : le jeu appelé une fois")
    -- et le menu de la remorque suit : les tranches des rampes
    expect(sliceTexts(openMenu(bob, "bob", M.getVehicleToInteractWith(chr))) == "IGUI_KV_RampsRaise", "menu : Relever")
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
    { "chemin impossible : sans un mot", "client", "    walk:setOnFail(RC.onPathFail, playerObj)\n", "" },
    { "convoi en marche : la demande part quand même", "client",
        "    if RC.speed(vehicle) >= R.STILL_KMH then\n        RC.say(playerObj, R.MSG.rolling)\n        return\n    end\n", "" },
    { "arrêtée en route : sans un mot", "client",
        "if self.stopWhy ~= nil and not self.refused then RC.say(self.character, self.stopWhy) end", "" },
    { "coffre fermé : rien dit", "client", "                    RC.say(player, R.MSG.closed)\n", "" },
    { "même texte dit deux fois de suite", "client", "    if last ~= nil and now - last < RC.SAY_GAP_MS then return end\n", "" },
    { "coffre fermé : redit à chaque contrôle", "client", "    if seen[id] then return false end\n", "" },
    { "coffre fermé : dit aussi rampes baissées", "client", "    return not down\n", "    return true\n" },
    { "abaissement fini : coffre pas montré", "client", "        if self.lower then RC.showTrunk(self.character, self.vehicle) end\n", "" },
    { "coffre montré même fermé", "client", "    if cont == nil or not v:canAccessContainer(part:getIndex(), chr) then return false end\n", "    if cont == nil then return false end\n" },
    { "coffre montré mais fenêtre pliée", "client", "            loot.isCollapsed = false\n", "" },
    { "manette : la fenêtre ne prend pas la main", "client", "        updateJoypadFocus(joypad)\n", "" },
    { "manette : main donnée à autre chose", "client", "        joypad.focus = loot\n", "" },
    { "manette : le personnage frappe pendant la fouille", "client", "        chr:setBannedAttacking(true)\n", "" },
    { "coffre fermé : dit à qui manœuvre les rampes", "client", "                if inside and RC.handlingRamps(player) then\n", "                if false then\n" },
    { "action en file pas vue", "client", "    for _, a in ipairs(q.queue or {}) do\n        if a.KV_convoyRamps then return true end\n", "    for _, a in ipairs({}) do\n        if a.KV_convoyRamps then return true end\n" },
    { "V : enveloppe jamais posée", "client", "    M.getVehicleToInteractWith = function(playerObj)\n", "    local _ = function(playerObj)\n" },
    { "V : la remorque passe avant le choix du jeu", "client", "        if v ~= nil then return v end\n", "" },
    { "V : enveloppé deux fois", "client", "    M.KV_convoyPick = true\n", "" },
    { "V : remorque prise de partout", "client", "and (v:isInArea(R.AREA, playerObj) or R.near(v, playerObj, RC.PICK_REACH)) then", "then" },
    { "V : remorque prise depuis un véhicule", "client", "    if playerObj == nil or playerObj:getVehicle() ~= nil then return nil end\n    for _, st in pairs(RC.state)", "    if playerObj == nil then return nil end\n    for _, st in pairs(RC.state)" },
    { "tranches partout près de la remorque", "shared", "R.FOOT[2] })\n    local dx, dy = chr:getX() - x, chr:getY() - y\n    return dx * dx + dy * dy <= reach * reach\n",
        "R.FOOT[2] })\n    local dx, dy = chr:getX() - x, chr:getY() - y\n    return true\n" },
    { "plan qui ignore l'état", "shared", "if R.down(md, side) ~= lower then", "if true then" },
    { "abaisser : la droite d'abord", "shared", "R.ORDER_LOWER = { \"L\", \"R\" }", "R.ORDER_LOWER = { \"R\", \"L\" }" },
    { "relever : la gauche d'abord", "shared", "R.ORDER_RAISE = { \"R\", \"L\" }", "R.ORDER_RAISE = { \"L\", \"R\" }" },
    { "les deux rampes ensemble", "shared", "            at = at + R.MOVE_MS\n", "" },
    { "coffre toujours ouvert", "shared", "    return R.anyDown(vehicle:getModData())\n", "    return true\n" },
    { "coffre ouvert hors de sa zone", "shared", "    if not vehicle:isInArea(part:getArea(), chr) then return false end\n", "" },
    { "coffre ouvert depuis un véhicule", "shared", "    if chr:getVehicle() ~= nil then return false end\n", "" },
    { "convoi neuf : gauche relevée", "shared", "    md[R.KEY.L] = true\n", "    md[R.KEY.L] = false\n" },
    { "convoi neuf : droite baissée", "shared", "    md[R.KEY.R] = false\n", "    md[R.KEY.R] = true\n" },
    { "objet posé chez un joueur", "shared", "    if isClient() then return end\n    if vehicle == nil or part == nil", "    if vehicle == nil or part == nil" },
    { "objet reposé à chaque chargement", "shared", "    if part:getInventoryItem() ~= nil then return end\n", "" },
    { "objet pas envoyé aux joueurs", "shared", "    if isServer() then vehicle:transmitPartItem(part) end\n", "" },
    { "remorque pas suivie par le serveur", "shared", "    R.track(vehicle)\n    if part:getInventoryItem()", "    if part:getInventoryItem()" },
    { "pied des rampes : zone seule, sans marge", "shared", "R.FOOT[2] })\n    local dx, dy = chr:getX() - x, chr:getY() - y\n    return dx * dx + dy * dy <= reach * reach\n",
        "R.FOOT[2] })\n    local dx, dy = chr:getX() - x, chr:getY() - y\n    return false\n" },
    { "serveur : changement pas envoyé", "server", "    if changed and isServer() then v:transmitModData() end\n", "" },
    { "serveur : convoi qui roule accepté", "server", "    if RS.rolling(v, e, now) then\n", "    if false then\n" },
    { "serveur : vitesse lue seule", "server", "    if e.kmh ~= nil then speed = math.max(speed, e.kmh) end\n    local est = RS.estimate(e, v, now)\n    if est ~= nil then speed = math.max(speed, est) end\n", "" },
    { "serveur : sans le dernier relevé", "server", "    if e.kmh ~= nil then speed = math.max(speed, e.kmh) end\n", "" },
    { "serveur : sans l'estimation du moment", "server", "    if est ~= nil then speed = math.max(speed, est) end\n", "" },
    { "serveur : tracteur pas regardé", "server", "    if tractor ~= nil then speed = math.max(speed, math.abs(tractor:getCurrentSpeedKmHour() or 0)) end\n", "" },
    { "serveur : seuil d'arrêt ignoré", "server", "    return speed >= R.STILL_KMH\n", "    return speed > 100\n" },
    { "serveur : deux mouvements à la fois", "server", "    if RS.busy(v) then\n", "    if false then\n" },
    { "serveur : distance pas vérifiée", "server", "    if not R.near(v, player, R.REACH) then\n", "    if false then\n" },
    { "serveur : demande depuis un véhicule", "server", "    if player:getVehicle() ~= nil then return \"bad\" end\n", "" },
    { "serveur : autre véhicule accepté", "server", "    if not R.isOurs(v) or v:isRemovedFromWorld() then return \"bad\" end\n", "    if v == nil then return \"bad\" end\n" },
    { "serveur : pas de bruit au sol", "server", "            RS.noise(v, R.TIP[land.side], R.NOISE.land)\n", "" },
    { "serveur : bruit au relevage", "server", "if s.down then table.insert(job.lands", "if not s.down then table.insert(job.lands" },
    { "serveur : raclement rampes relevées", "server", "if e.kmh >= R.SCRAPE_KMH and R.anyDown(v:getModData()) then", "if e.kmh >= R.SCRAPE_KMH then" },
    { "serveur : raclement à l'arrêt", "server", "if e.kmh >= R.SCRAPE_KMH and R.anyDown(v:getModData()) then", "if R.anyDown(v:getModData()) then" },
    { "serveur : refus sans texte", "server", "        sendServerCommand(player, R.MODULE, R.REPLY, { key = key, onlineID = player:getOnlineID() })\n", "" },
    { "serveur : mouvement jamais fini", "server", "    job.done = job.i > #job.steps and #job.lands == 0 and now - job.start >= job.total\n", "    job.done = false\n" },
    { "joueur : pas d'animation au changement", "client", "    if shown ~= target then\n", "    if false then\n" },
    { "joueur : première vue animée avec sons", "client", "        if target then return \"Opened\", false end\n", "        if target then return \"Open\", true end\n" },
    { "joueur : première vue relevée animée", "client", "        return \"Closed\", false\n", "        return \"Close\", true\n" },
    { "joueur : joué avant l'objet", "client", "        if part:getInventoryItem() ~= nil then\n", "        if true then\n" },
    { "joueur : sans les sons", "client", "                    RC.queueSounds(v, side, target, now)\n", "" },
    { "joueur : barre au sol trop tôt", "client", "{ \"MetalBarDrop\", 1500, \"tip\" }", "{ \"MetalBarDrop\", 0, \"tip\" }" },
    { "joueur : barre à la charnière", "client", "{ \"MetalBarDrop\", 1500, \"tip\" }", "{ \"MetalBarDrop\", 1500, \"hinge\" }" },
    { "joueur : pose figée pendant le mouvement", "client", "if id == nil and refresh and now >= (st.moving[side] or 0) then", "if id == nil and refresh then" },
    { "joueur : pose jamais rejouée", "client", "    local refresh = st.refreshAt ~= nil and now >= st.refreshAt\n", "    local refresh = false\n" },
    { "joueur : remorque rechargée pas revue", "client", "    if st == nil or st.v ~= v then\n", "    if st == nil then\n" },
    { "joueur : état jamais oublié", "client", "        if not seen[key] then RC.state[key] = nil end\n", "" },
    { "joueur : raclement à l'arrêt", "client", "if R.anyDown(md) and math.abs(kmh or 0) >= R.SCRAPE_KMH then", "if R.anyDown(md) then" },
    { "joueur : raclement rampes relevées", "client", "if R.anyDown(md) and math.abs(kmh or 0) >= R.SCRAPE_KMH then", "if math.abs(kmh or 0) >= R.SCRAPE_KMH then" },
    { "joueur : raclement à chaque contrôle", "client", "            st.scrapeAt = now + RC.SCRAPE_EVERY_MS\n", "" },
    { "conducteur : messages rampes relevées", "client", "    if not down or speed < RC.DRIVER_STOP_KMH then\n", "    if speed < RC.DRIVER_STOP_KMH then\n" },
    { "conducteur : les deux messages ensemble", "client", " and now - st.warned >= RC.DRIVER_GAP_MS then", " then" },
    { "conducteur : plus de message après un arrêt", "client", "        st.warned, st.scraped = nil, nil\n", "" },
    { "conducteur : raclement annoncé lentement", "client", "    if st.scraped == nil and speed >= R.SCRAPE_KMH", "    if st.scraped == nil" },
    { "conducteur : message au passager", "client", "    if v == nil or v:getDriver() ~= player then return nil, nil end\n", "    if v == nil then return nil, nil end\n" },
    { "menu : Abaisser tout baissé", "client", "    if R.plan(md, true) ~= nil then\n", "    if true then\n" },
    { "menu : partout autour", "client",
        "    if not R.near(vehicle, playerObj, R.MENU_REACH) then return end", "" },
    { "menu : tous les véhicules", "client", "    if not R.isOurs(vehicle) or playerObj:getVehicle() ~= nil then return end\n", "    if playerObj:getVehicle() ~= nil then return end\n" },
    { "menu : enveloppé deux fois", "client", "    M.KV_convoyRamps = true\n", "" },
    { "menu : sans la marche", "client", "    ISTimedActionQueue.add(walk)\n", "" },
    { "menu : marche vers le coffre", "client", "pathToVehicleArea(playerObj, vehicle, R.FOOT_AREA)", "pathToVehicleArea(playerObj, vehicle, R.AREA)" },
    { "action : refus muet pendant le demi-tour", "client", "            RC.say(self.character, why)\n        end\n        return false\n", "        end\n        return false\n" },
    { "action : refus ignoré", "client", "        if self.refused then\n", "        if false then\n" },
    { "butin : coffre jamais ajouté", "client", "    if stage ~= \"beforeFloor\" or page == nil or page.onCharacter then return end\n", "    do return end\n" },
    { "butin : coffre ajouté sans le test d'accès", "client", "if cont ~= nil and v:canAccessContainer(part:getIndex(), chr) and not RC.listed(page, cont) then", "if cont ~= nil and not RC.listed(page, cont) then" },
    { "butin : coffre en double", "client", "if cont ~= nil and v:canAccessContainer(part:getIndex(), chr) and not RC.listed(page, cont) then", "if cont ~= nil and v:canAccessContainer(part:getIndex(), chr) then" },
    { "butin : coffre dans l'inventaire du personnage", "client", "if stage ~= \"beforeFloor\" or page == nil or page.onCharacter then return end", "if stage ~= \"beforeFloor\" or page == nil then return end" },
    { "butin : sacs du coffre oubliés", "client", "                if it:getCategory() == \"Container\" then\n", "                if false then\n" },
    { "butin : coffre pas exploré", "client", "            if type(page.checkExplored) == \"function\" then page:checkExplored(b.inventory, chr) end\n", "" },
    { "butin : événement jamais branché", "client", "        Events.OnRefreshInventoryWindowContainers.Add(function(page, stage) return RC.addTrunkButton(page, stage) end)\n", "" },
    { "serveur : trop loin avant le convoi qui roule", "server", "    local e = R.track(v)\n    if RS.rolling(v, e, now) then\n        RS.tell(player, R.MSG.rolling)\n        return \"rolling\"\n    end\n    if not R.near(v, player, R.REACH) then\n        RS.tell(player, R.MSG.far)\n        return \"far\"\n    end\n", "    if not R.near(v, player, R.REACH) then\n        RS.tell(player, R.MSG.far)\n        return \"far\"\n    end\n    local e = R.track(v)\n    if RS.rolling(v, e, now) then\n        RS.tell(player, R.MSG.rolling)\n        return \"rolling\"\n    end\n" },
    { "joueur : refus muet", "client", "            RC.say(self.character, why)\n", "" },
    { "joueur : trop loin avant le convoi qui roule", "client", "    if RC.speed(v) >= R.STILL_KMH then return R.MSG.rolling end\n    if not R.near(v, chr, R.REACH) then return R.MSG.far end\n", "    if not R.near(v, chr, R.REACH) then return R.MSG.far end\n    if RC.speed(v) >= R.STILL_KMH then return R.MSG.rolling end\n" },
    { "butin : pas relu au mouvement des rampes", "client", "                    RC.refreshLoot()\n", "" },
    { "action : toujours 1,5 s", "client", "        self.durationMs = math.max(total, R.MOVE_MS)\n", "        self.durationMs = R.MOVE_MS\n" },
    { "action : convoi qui roule permis chez le joueur", "client", "    if RC.speed(v) >= R.STILL_KMH then return R.MSG.rolling end\n", "" },
    { "action : distance pas vérifiée chez le joueur", "client", "    if not R.near(v, chr, R.REACH) then return R.MSG.far end\n", "" },
    { "boucle : guetteur pas appelé", "axle", "    if RC ~= nil then RC.tick(A.list, now) end\n", "" },
    { "boucle : sons jamais joués", "axle", "    if RC ~= nil then RC.frame() end\n", "" },
    { "boucle : vitesse pas gardée", "axle", "    st.kmh = kmh", "    local _ = kmh" },
    { "script : coffre ouvert rampes relevées", "script", "test = KnoxVisitor.ConvoyRamps.containerAccess,", "test = Vehicles.ContainerAccess.TruckBedOpen," },
    { "script : capacité 100", "script", "capacity = 200,", "capacity = 100," },
    { "script : coffre sur le flanc des 0.6.1 à 0.6.3", "script", "xywh = 0.0 -9.30 3.60 2.80,", "xywh = 1.95 -0.80 0.70 2.60," },
    { "script : coffre sur le flanc de la 0.6.0", "script", "xywh = 0.0 -9.30 3.60 2.80,", "xywh = 1.95 -4.60 0.70 1.40," },
    { "script : coffre trop court (pied des rampes hors de sa zone)", "script", "xywh = 0.0 -9.30 3.60 2.80,", "xywh = 0.0 -9.00 3.60 2.20," },
    { "script : coffre loin du plateau", "script", "xywh = 0.0 -9.30 3.60 2.80,", "xywh = 0.0 -9.80 3.60 1.80," },
    { "script : coffre trop étroit (une rampe dehors)", "script", "xywh = 0.0 -9.30 3.60 2.80,", "xywh = 0.4 -9.30 2.60 2.80," },
    { "script : rampes manœuvrées au coffre", "script", "            area = KV_RampFoot,", "            area = TruckBed," },
    { "script : rampe sans init", "script", "init = KnoxVisitor.ConvoyRamps.init,", "" },
    { "script : Open sans reverse", "script", "anim = KV_RampLeft_closing,\n                reverse = true,\n                rate = 1.0,", "anim = KV_RampLeft_closing,\n                rate = 1.0," },
    { "script : Opened = image relevée", "script", "anim = KV_RampRight_closing,\n                animate = false,", "anim = KV_RampRight_closing,\n                reverse = true,\n                animate = false," },
    { "script : rampe trop lente", "script", "anim = KV_RampLeft_closing,\n                rate = 1.0,", "anim = KV_RampLeft_closing,\n                rate = 0.5," },
    { "script : rampe démontable", "script", "            itemType = KnoxVisitor.ConvoyRamp,\n", "            itemType = KnoxVisitor.ConvoyRamp,\n            table uninstall { area = TruckBed, }\n" },
    { "script : modèle statique", "script", "mesh = vehicles/KV_ArmyLowboyTrailerRampLeft,\n        shader = vehicle,\n        static = false,", "mesh = vehicles/KV_ArmyLowboyTrailerRampLeft,\n        shader = vehicle,\n        static = true," },
    { "capacité jamais remise", "shared", "    part:setContainerCapacity(want)\n", "" },
    { "capacité : la valeur du jeu", "shared", "R.CAPACITY_FACTOR = 2", "R.CAPACITY_FACTOR = 1" },
    { "capacité : sans borne basse", "shared", "    if c < R.CAPACITY_LOW then c = R.CAPACITY_LOW end\n", "" },
    { "capacité : sans borne haute", "shared", "    if c > R.CAPACITY_HIGH then c = R.CAPACITY_HIGH end\n", "" },
    { "capacité réécrite à chaque contrôle", "shared", "    if part:getContainerCapacity() == want then return false end\n", "" },
    { "capacité d'un coffre démonté", "shared", "part:getInventoryItem() == nil or part:getItemContainer() == nil", "part:getItemContainer() == nil" },
    { "serveur : capacité pas tenue", "server", "            R.keepCapacity(v)\n", "" },
    { "joueur : capacité pas tenue", "client", "            R.keepCapacity(v)\n", "" },
    { "sons envoyés aux autres joueurs", "client", "getWorld():getFreeEmitter(x, y, z):playSoundImpl(name, false, nil)",
        "getWorld():getFreeEmitter(x, y, z):playSound(name)" },
    { "raclement envoyé aux autres joueurs", "client", "em:playSoundImpl(RC.SOUNDS.scrape, false, nil)", "em:playSound(RC.SOUNDS.scrape)" },
    { "objet trop lourd", "items", "Weight = 12.0,\n        Icon = SheetMetal,", "Weight = 40.0,\n        Icon = SheetMetal," },
}

print("== test_rampes : rampes de la M1000 (KV_ConvoyRamps*.lua, KV_ConvoyAxle.lua, KV_Convoy.txt)")
local fails = runAll(false)
if fails > 0 then
    print("test_rampes : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_rampes : " .. #CASES .. " cas OK")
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
