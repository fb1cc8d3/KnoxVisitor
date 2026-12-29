-- Banc hors jeu du treuil du tracteur M1070 (Knox Visitor 0.6.1) :
--   shared/KnoxVisitor/KV_ConvoyWinch.lua         réglages, règles (refus), pas de la traction, bord qui avance ;
--   server/KnoxVisitor/KV_ConvoyWinchServer.lua   câble (ModData du tracteur), traction confiée au jeu du joueur, fin ;
--   client/KnoxVisitor/KV_ConvoyWinchClient.lua   menu, actions, glissement, obstacles, position renvoyée, câble, sons ;
--   shared/Translate/*/IG_UI.json                 les textes du treuil dans les 9 langues.
--
-- Plusieurs « jeux » tournent ensemble, chacun avec son Lua et ses faux objets STRICTS (une méthode ou une globale
-- absente plante avec son nom), d'après le jeu 42.23 (lua_api de pz-modkit, media/lua du jeu) et le banc du 17/12/2026 :
--   - un serveur dédié (isServer vrai) et des joueurs (isClient vrai), une image toutes les 16 ms ; ou une partie solo
--     (les deux faux : sendClientCommand déclenche OnClientCommand tout de suite) ;
--   - chaque jeu a sa copie de chaque véhicule (position, ModData, autorité) ; le réseau met 60 ms ; une table vide
--     envoyée arrive en nil ;
--   - IsoCell.getVehicles rend un ensemble Java : iterator et size, pas de get ;
--   - autorité d'un véhicule garé : le serveur ; authorizationServerOnSeat(joueur, vrai) la donne au jeu de ce joueur ;
--     setWorldTransform déplace la copie du jeu même quand il ne tient pas le véhicule (vu au banc le 17/12/2026 : le
--     serveur avait repris la voiture, le jeu de bob l'a tirée seul, 4 cases d'écart) ; v.jammed : véhicule coincé, il
--     ne bouge plus ; getAuthorizationDescription dit « auth=Local » dans le jeu qui le tient (texte du jeu) ; avec
--     w.drift, un petit pas, moins de 0,1 case, est allongé de 15 % (vu au banc le 17/12/2026, 5,77 cases pour 5
--     demandées, alors qu'un pas d'une case fait 1,000 case) ; updatePhysicsNetwork envoie la position
--     au plus toutes les 100 ms (un appel trop tôt est perdu) ; le serveur ne prend une position que du jeu qui tient le
--     véhicule et la renvoie aux autres ; un véhicule garé n'est jamais renvoyé par le serveur (vu au banc : le jeu qui
--     tirait gardait 0,09 case d'avance quand le serveur reprenait le véhicule tout de suite) ;
--   - la file des actions est jouée par le banc : marche (le joueur arrive en 0,5 s ; w.noPath : le chemin échoue, la
--     fonction de setOnFail est appelée et la file vidée, comme ISPathFindAction l. 22-32), puis isValidStart, puis
--     isValid et waitToStart à chaque image tant que le personnage se tourne (body.turn images), start, puis isValid
--     et update à chaque image, perform après forceComplete, stop après forceStop ou isValid faux ;
--   - options du serveur (getServerOptions():getBoolean, w.options), lues partout, solo compris ; joueurs connectés
--     (getOnlinePlayers, serveur : w.offline[nom] les retire ; authorizationServerOnSeat plante alors) ; un jeu
--     « figé » (g.paused) ne joue plus rien.
-- Kahlua : ni next, ni math.huge dans le Lua du mod.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_treuil.lua [dossier media du mod]               tous les cas
--   lua dev/test_treuil.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc
--   … --mutations --part=2/6                                     une part seulement (plusieurs côte à côte : plus court)

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local WANT_MUT = false
local PART, PARTS = 1, 1
for _, a in ipairs(arg) do
    if a == "--mutations" then WANT_MUT = true end
    local i, n = a:match("^%-%-part=(%d+)/(%d+)$")
    if i then PART, PARTS = tonumber(i), tonumber(n) end
end

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end

local FILES = {
    core = MEDIA .. "/lua/shared/KnoxVisitor/KV_Core.lua",
    shared = MEDIA .. "/lua/shared/KnoxVisitor/KV_ConvoyWinch.lua",
    server = MEDIA .. "/lua/server/KnoxVisitor/KV_ConvoyWinchServer.lua",
    client = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyWinchClient.lua",
}
local ORIG = {}
for k, p in pairs(FILES) do ORIG[k] = readAll(p) end
local SRC = ORIG
local LANGS = { "AR", "CN", "EN", "ES", "ES_CL", "ES_MX", "FR", "PTBR", "RU" }

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end
local function near(a, b, tol) return math.abs(a - b) <= tol end

-- ---------------------------------------------------------------- objets stricts

local function strict(t, what)
    return setmetatable(t, { __index = function(_, k) error(what .. " : pas de " .. tostring(k), 2) end })
end

-- un « float » du jeu (Vector3f, charge d'une cellule) : le nombre rangé n'est pas toujours celui qu'on donne
local function F32(v) return (string.unpack("f", string.pack("f", v))) end
local function vec(x, y, z)
    local v = { _x = x or 0, _y = y or 0, _z = z or 0 }
    function v:x() return self._x end
    function v:y() return self._y end
    function v:z() return self._z end
    function v:set(a, b, c) self._x, self._y, self._z = F32(a), F32(b), F32(c); return self end
    return strict(v, "Vector3f")
end

local function jlist(items)
    local l = { items = items }
    function l:size() return #self.items end
    function l:get(i) return self.items[i + 1] end
    return strict(l, "ArrayList")
end

-- IsoCell.getVehicles : un ensemble Java (iterator, size ; pas de get)
local function jset(items)
    local s = {}
    function s:size() return #items end
    function s:iterator()
        local i = 0
        local it = {}
        function it:hasNext() return i < #items end
        function it:next() i = i + 1; return items[i] end
        return strict(it, "Iterator")
    end
    return strict(s, "Set")
end

local function deepcopy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = deepcopy(v) end
    return o
end

local function isEmpty(t)
    for _ in pairs(t) do return false end
    return true
end

-- ---------------------------------------------------------------- le monde, les jeux

local World = {}
World.__index = World

-- spec d'un véhicule : id, script, x, y, fx, fy (avant, unitaire), width, length, ends (points d'attache), engine
local function newWorld(mode)
    local w = setmetatable({ mode = mode, t = 0, games = {}, net = {}, specs = {}, bodies = {}, solid = {}, trees = {}, walls = {},
        noises = 0, log = {}, options = {}, offline = {} }, World)
    return w
end

function World:at(delay, fn) table.insert(self.net, { at = self.t + delay, fn = fn }) end

function World:addVehicle(spec)
    spec.z = spec.z or 0
    self.specs[spec.id] = spec
    for _, g in ipairs(self.games) do g:addCopy(spec) end
end

function World:addBody(name, x, y)
    local b = { name = name, x = x, y = y, vehicle = nil }
    self.bodies[name] = b
    return b
end

local Game = {}
Game.__index = Game

local function vehicleCopy(g, spec)
    local w = g.world
    local v = { id = spec.id, script = spec.script, x = spec.x, y = spec.y, z = spec.z, fx = spec.fx, fy = spec.fy,
        width = spec.width, length = spec.length, ends = spec.ends ~= false, md = {}, seats = {}, speed = 0,
        engine = spec.engine == true, removed = false, auth = "server", lastSent = -1e9, jammed = false,
        __class = "BaseVehicle" }
    function v:getId() return self.id end
    function v:getScriptName() return self.script end
    function v:getX() return self.x end
    function v:getY() return self.y end
    function v:getZ() return self.z end
    function v:getModData() return self.md end
    function v:isRemovedFromWorld() return self.removed end
    function v:getMaxPassengers() return 4 end
    function v:getCharacter(i) return self.seats[i] end
    function v:getDriver() return self.seats[0] end
    function v:getCurrentSpeedKmHour() return self.speed end
    function v:getVehicleTowing() return rawget(self, "towing") end
    function v:getVehicleTowedBy() return rawget(self, "towedBy") end
    function v:isEngineRunning() return self.engine end
    -- repère du véhicule : x local = gauche, y = hauteur, z = avant (tracteur vers le nord : (0 ; 1,58 ; -0,18) donne
    -- 7654,00 ; 10820,18 au banc)
    function v:getWorldPos(lx, ly, lz, out)
        local leftx, lefty = self.fy, -self.fx
        return out:set(self.x + leftx * lx + self.fx * lz, self.y + lefty * lx + self.fy * lz, ly)
    end
    function v:getAttachmentWorldPos(name, out)
        if not self.ends then return nil end
        local s = (name == "trailerfront") and 1 or (name == "trailer") and -1 or nil
        if s == nil then return nil end
        return out:set(self.x + self.fx * self.length / 2 * s, self.y + self.fy * self.length / 2 * s, 0.4)
    end
    function v:getForwardVector(out) return out:set(self.fx, 0, self.fy) end
    function v:getScript()
        local me = self
        return strict({ getExtents = function() return vec(me.width, 1.5, me.length) end }, "VehicleScript")
    end
    function v:getWorldTransform(tr)
        tr.origin:set(self.x + 64000, 0.6, self.y + 64000)
        return tr
    end
    function v:holds() return g.kind == "solo" or (g.kind == "client" and self.auth == g.me) end
    function v:getAuthorizationDescription()
        local a = "Server"
        if g.kind == "client" and self.auth == g.me then a = "Local" elseif self.auth ~= "server" then a = "Remote" end
        return string.format("vid:%s(%d) pid:(%d) auth=%s static=false active=true", spec.script, self.id,
            a == "Server" and -1 or 0, a)
    end
    function v:setWorldTransform(tr)
        if g.kind == "server" then error("setWorldTransform sur le serveur", 2) end
        if self.jammed then return end
        local nx, ny = tr.origin:x() - 64000, tr.origin:z() - 64000
        local dx, dy = nx - self.x, ny - self.y
        if w.drift ~= nil and dx * dx + dy * dy < 0.01 then nx, ny = nx + dx * w.drift, ny + dy * w.drift end
        self.x, self.y = nx, ny
    end
    function v:updatePhysicsNetwork()
        if g.kind ~= "client" then error("updatePhysicsNetwork hors d'un jeu en multijoueur", 2) end
        if self.auth ~= g.me or w.t - self.lastSent < 100 then return end
        self.lastSent = w.t
        local x, y, me, id = self.x, self.y, g.me, self.id
        w:at(60, function()
            local sv = w.server.vehicles[id]
            if sv.auth ~= me then return end
            sv.x, sv.y = x, y
            for _, o in ipairs(w.games) do
                if o.kind == "client" and o.me ~= me then
                    w:at(60, function() o.vehicles[id].x, o.vehicles[id].y = x, y end)
                end
            end
        end)
    end
    function v:transmitModData()
        if g.kind ~= "server" then error("transmitModData hors du serveur", 2) end
        local md, id = deepcopy(self.md), self.id
        for _, o in ipairs(w.games) do
            if o.kind == "client" then w:at(60, function() o.vehicles[id].md = deepcopy(md) end) end
        end
    end
    function v:authorizationServerOnSeat(player, on)
        if g.kind ~= "server" then error("authorizationServerOnSeat hors du serveur", 2) end
        if w.offline[player:getUsername()] then error("joueur déconnecté", 2) end
        local who = on and player:getUsername() or "server"
        self.auth = who
        table.insert(w.log, string.format("%d auth %s à %d", self.id, who, w.t))
        local id = self.id
        for _, o in ipairs(w.games) do
            if o.kind == "client" then w:at(60, function() o.vehicles[id].auth = who end) end
        end
    end
    return strict(v, "BaseVehicle " .. spec.script)
end

function Game:addCopy(spec) self.vehicles[spec.id] = vehicleCopy(self, spec) end

-- le joueur vu par ce jeu (un seul objet par joueur et par jeu : le serveur compare les joueurs)
function Game:player(name)
    if self.players[name] then return self.players[name] end
    local b = self.world.bodies[name]
    local g = self
    local p = { __class = "IsoPlayer", body = b }
    function p:getX() return b.x end
    function p:getY() return b.y end
    function p:getUsername() return b.name end
    function p:getPlayerNum() return 0 end
    function p:getOnlineID() return b.name == "bob" and 11 or 12 end
    function p:getVehicle() return b.vehicle and g.vehicles[b.vehicle] or nil end
    function p:faceLocationF() end
    function p:shouldBeTurning()
        if (b.turn or 0) > 0 then
            b.turn = b.turn - 1
            return true
        end
        return false
    end
    function p:isTimedActionInstant() return false end
    self.players[name] = strict(p, "IsoPlayer " .. name)
    return self.players[name]
end

function Game:square(x, y, z)
    local g, w = self, self.world
    self.squares = self.squares or {}           -- une case = toujours le même objet, comme dans le jeu
    local key = x .. "," .. y .. "," .. z
    if self.squares[key] then return self.squares[key] end
    local sq = { x = x, y = y, z = z }
    function sq:getX() return x end
    function sq:getY() return y end
    function sq:isSolid() return w.solid[x .. "," .. y] == true end
    function sq:isSolidTrans() return false end
    function sq:getTree() return w.trees[x .. "," .. y] and "arbre" or nil end
    -- w.walls["x,y"] : mur sur le bord ouest de cette case
    function sq:isBlockedTo(o)
        return o.y == y and (o.x == x + 1 and w.walls[o.x .. "," .. y] or o.x == x - 1 and w.walls[x .. "," .. y]) == true
    end
    function sq:getVehicleContainer()
        for _, v in pairs(g.vehicles) do
            -- la case appartient au véhicule si son centre est dans sa boîte (plus 0,35 case)
            local dx, dy = x + 0.5 - v.x, y + 0.5 - v.y
            local along = dx * v.fx + dy * v.fy
            local side = dx * v.fy - dy * v.fx
            if math.abs(along) <= v.length / 2 + 0.35 and math.abs(side) <= v.width / 2 + 0.35 then return v end
        end
        return nil
    end
    function sq:getMovingObjects()
        local out = {}
        for name, b in pairs(w.bodies) do
            if b.vehicle == nil and math.floor(b.x) == x and math.floor(b.y) == y then table.insert(out, g:player(name)) end
        end
        return jlist(out)
    end
    self.squares[key] = strict(sq, "IsoGridSquare")
    return sq
end

local EVENTS = { OnClientCommand = true, OnServerCommand = true, OnTick = true, OnGameStart = true, OnPreUIDraw = true }

function Game:fire(name, ...)
    for _, fn in ipairs(self.handlers[name] or {}) do fn(...) end
end

local TEXTS = {}

local function newGame(w, kind, me)
    local g = setmetatable({ world = w, kind = kind, me = me, vehicles = {}, players = {}, handlers = {}, queue = {},
        halos = {}, sounds = {}, lines = 0 }, Game)
    for _, spec in pairs(w.specs) do g:addCopy(spec) end
    local env = {}
    for _, k in ipairs({ "math", "table", "string", "ipairs", "pairs", "tostring", "tonumber", "type", "pcall",
        "setmetatable", "error", "select" }) do env[k] = _G[k] end
    env.print = function(s) table.insert(w.log, tostring(s)) end
    env.isServer = function() return kind == "server" end
    env.isClient = function() return kind == "client" end
    env.getTimestampMs = function() return w.t end
    env.Vector3f = strict({ new = function() return vec() end }, "Vector3f")
    env.Transform = strict({ new = function() return strict({ origin = vec(), getOrigin = function(s) return s.origin end },
        "Transform") end }, "Transform")
    env.getVehicleById = function(id) return g.vehicles[id] end
    env.getServerOptions = function()
        return strict({ getBoolean = function(_, name) return w.options[name] == true end }, "ServerOptions")
    end
    if kind == "server" then
        env.getOnlinePlayers = function()
            local out = {}
            for name in pairs(w.bodies) do
                if not w.offline[name] then table.insert(out, g:player(name)) end
            end
            return jlist(out)
        end
    end
    env.getCell = function()
        local cell = {}
        function cell:getVehicles()
            local items = {}
            for _, v in pairs(g.vehicles) do table.insert(items, v) end
            table.sort(items, function(a, b) return a.id < b.id end)
            return jset(items)
        end
        function cell:getGridSquare(x, y, z) return g:square(x, y, z) end
        return strict(cell, "IsoCell")
    end
    env.instanceof = function(o, cls) return type(o) == "table" and rawget(o, "__class") == cls end
    env.Events = setmetatable({}, { __index = function(_, name)
        if not EVENTS[name] then error("évènement inconnu du banc : " .. tostring(name), 2) end
        return { Add = function(fn) g.handlers[name] = g.handlers[name] or {}; table.insert(g.handlers[name], fn) end }
    end })
    env.addSound = function()
        if kind == "client" then error("addSound dans le jeu d'un joueur", 2) end
        w.noises = w.noises + 1
    end
    env.sendServerCommand = function(player, module, cmd, args)
        if kind ~= "server" then error("sendServerCommand hors du serveur", 2) end
        local target = w.clients[player:getUsername()]
        local a = deepcopy(args)
        if type(a) == "table" and isEmpty(a) then a = nil end
        w:at(60, function() target:fire("OnServerCommand", module, cmd, a) end)
    end
    env.sendClientCommand = function(player, module, cmd, args)
        if kind == "server" then error("sendClientCommand sur le serveur", 2) end
        if kind == "solo" then g:fire("OnClientCommand", module, cmd, player, args); return end
        local a = deepcopy(args)
        if type(a) == "table" and isEmpty(a) then a = nil end
        local name = player:getUsername()
        -- 0.7.5 : une commande peut en doubler une autre (w.lateCmd arrive w.lateMs plus tard)
        w:at(60 + (w.lateCmd == cmd and w.lateMs or 0),
            function() w.server:fire("OnClientCommand", module, cmd, w.server:player(name), a) end)
    end
    env.getText = function(key)
        if TEXTS[key] == nil then error("texte absent : " .. tostring(key), 2) end
        return TEXTS[key]
    end
    env.HaloTextHelper = strict({ addBadText = function(chr, text) table.insert(g.halos, text) end }, "HaloTextHelper")
    env.getTexture = function(name) return name end
    env.getWorld = function()
        return strict({ getFreeEmitter = function()
            -- 0.7.4 : playSound part aussi sur le réseau, et chaque jeu joue déjà les siens
            return strict({ playSoundImpl = function(_, name, a, b)
                if a ~= false or b ~= nil then error("playSoundImpl(nom, false, nil) attendu", 2) end
                table.insert(g.sounds, name)
            end }, "Emitter")
        end }, "IsoWorld")
    end
    env.getRenderer = function()
        return strict({ renderlinef = function(_, _, ax, ay, bx, by, r, gr, b, alpha, width)
            g.lines = g.lines + 1
            if g.segs then table.insert(g.segs, { a = { ax, ay }, b = { bx, by }, alpha = alpha, w = width }) end
        end }, "SpriteRenderer")
    end
    env.getCore = function() return strict({ getZoom = function() return g.zoom or 1 end }, "Core") end
    env.isoToScreenX = function(_, x) return x * 10 end
    env.isoToScreenY = function(_, _, y) return y * 10 end
    if kind ~= "server" then
        env.getPlayer = function() return g:player(me) end
        env.getNumActivePlayers = function() return 1 end
        env.getSpecificPlayer = function(i) return i == 0 and g:player(me) or nil end
        -- actions : comme ISBaseTimedAction.lua du jeu, la file est jouée par Game:runQueue
        local Base = {}
        Base.__index = Base
        function Base:derive(typeName)
            local o = setmetatable({}, self)
            o.Type = typeName
            o.__index = o
            return o
        end
        function Base.new(cls, character) return setmetatable({ character = character, Type = cls.Type }, cls) end
        function Base:forceComplete() self._complete = true end
        function Base:forceStop() self._stop = true end
        function Base:setActionAnim() end
        function Base:stop() end
        function Base:perform() end
        env.ISBaseTimedAction = Base
        env.ISTimedActionQueue = strict({
            add = function(a) table.insert(g.queue, a) end,
            getTimedActionQueue = function() return { queue = g.queue, current = g.current } end,
        }, "ISTimedActionQueue")
        env.ISPathFindAction = strict({ pathToLocationF = function(_, chr, x, y)
            local a = { Type = "ISPathFindAction", walk = true, x = x, y = y }
            function a:setOnFail(fn, a1, a2, a3, a4) self.onFail, self.onFailArgs = fn, { a1, a2, a3, a4 } end
            return a
        end }, "ISPathFindAction")
        env.ISVehicleMenu = { doTowingMenu = function() end }
    end
    g.env = setmetatable(env, { __index = function(_, k) error("globale absente : " .. tostring(k), 2) end })
    env._G = env
    env.KnoxVisitor = {}
    local function run(key)
        local f = assert(load(SRC[key], "@" .. key, "t", g.env))
        f()
    end
    run("core")
    run("shared")
    if kind ~= "client" then run("server") end
    if kind ~= "server" then run("client") end
    g.W, g.WS, g.WC = env.KnoxVisitor.ConvoyWinch, env.KnoxVisitor.ConvoyWinchServer, env.KnoxVisitor.ConvoyWinchClient
    table.insert(w.games, g)
    return g
end

function Game:runQueue()
    local a = self.queue[1]
    if a == nil then return end
    local w = self.world
    if a.walk then
        a.t0 = a.t0 or w.t
        if w.t - a.t0 >= 500 then
            if w.noPath then
                if a.onFail then a.onFail(table.unpack(a.onFailArgs)) end
                self.queue = {}
                return
            end
            local b = w.bodies[self.me]
            b.x, b.y = a.x, a.y
            table.remove(self.queue, 1)
        end
        return
    end
    if not a._checked then
        if not a:isValidStart() then self.queue = {}; return end
        a._checked = true
        self.current = a
    end
    if not a._started then
        if not a:isValid() then
            a:stop()
            self.queue, self.current = {}, nil
            return
        end
        if a:waitToStart() then return end
        a._started = true
        a:start()
        return
    end
    if not a:isValid() or a._stop then
        a:stop()
        self.queue, self.current = {}, nil
        return
    end
    a:update()
    if a._complete then
        a:perform()
        table.remove(self.queue, 1)
        self.current = nil
    elseif a._stop then
        a:stop()
        self.queue, self.current = {}, nil
    end
end

function World:step()
    self.t = self.t + (self.frame or 16)
    local due = {}
    local keep = {}
    for _, m in ipairs(self.net) do
        if m.at <= self.t then table.insert(due, m) else table.insert(keep, m) end
    end
    self.net = keep
    table.sort(due, function(a, b) return a.at < b.at end)
    for _, m in ipairs(due) do m.fn() end
    for _, g in ipairs(self.games) do
        if not g.paused then
            if g.kind ~= "server" then g:runQueue() end
            g:fire("OnTick")
            if g.kind ~= "server" then g:fire("OnPreUIDraw") end
        end
    end
end

function World:run(ms)
    local stop = self.t + ms
    while self.t < stop do self:step() end
end

-- jusqu'à ce que la file du joueur soit vide (au plus ms)
function World:waitIdle(g, ms)
    local stop = self.t + ms
    repeat self:step() until (#g.queue == 0 and g.current == nil) or self.t - (self.jumped or 0) >= stop
    expect(#g.queue == 0, "la file du joueur ne s'est pas vidée en " .. ms .. " ms")
end

-- ---------------------------------------------------------------- la scène du banc

-- tracteur 250 vers le nord en 7654,10820 (treuil en 7654,00 ; 10820,18), épave 247 vers l'est en 7636,38 ; 10812
-- (largeur et longueur : getExtents du script, 2,60 x 8,91, lues au banc du 17/12/2026)
local TRACTOR = { id = 250, script = "Base.KV_ArmyTractor", x = 7654, y = 10820, fx = 0, fy = -1, width = 2.6,
    length = 8.91, engine = true }
local TRAILER = { id = 249, script = "Base.KV_ArmyLowboyTrailer", x = 7654, y = 10829, fx = 0, fy = -1, width = 3,
    length = 12 }
local WRECK = { id = 247, script = "Base.CarNormalBurnt", x = 7636.38, y = 10812, fx = 1, fy = 0, width = 1.46,
    length = 4.74 }

local function scene(mode, extra, without)
    local w = newWorld(mode)
    for _, s in ipairs({ TRACTOR, TRAILER, WRECK }) do
        if not (without and without[s.id]) then w:addVehicle(deepcopy(s)) end
    end
    for _, s in ipairs(extra or {}) do w:addVehicle(deepcopy(s)) end
    w:addBody("bob", 7642.5, 10812.5)
    w:addBody("alice", 7656.5, 10820.5)
    w.clients = {}
    if mode == "solo" then
        w.solo = newGame(w, "solo", "bob")
        w.clients.bob = w.solo
        return w, w.solo, w.solo
    end
    w.server = newGame(w, "server")
    w.clients.bob = newGame(w, "client", "bob")
    w.clients.alice = newGame(w, "client", "alice")
    return w, w.clients.bob, w.server
end

-- les gestes du menu, dans le jeu de bob
local function hook(w, g, id)
    g.WC.onHook(g:player(g.me), g.vehicles[id])
    w:waitIdle(g, 6000)
    w:run(200)
end

local function goControls(w, g)
    local cx, cy = g.W.controls(g.vehicles[250])
    local b = w.bodies[g.me]
    b.x, b.y = cx, cy
end

local function pull(w, g, settle)
    goControls(w, g)
    local result
    local WC = g.WC
    local Act = WC.pullClass()
    local finish = Act.finish
    Act.finish = function(self)
        if not self.finished then result = self.result end
        return finish(self)
    end
    WC.onPull(g:player(g.me), g.vehicles[250])
    w:waitIdle(g, 20000)
    Act.finish = finish
    w:run(settle or 1600)     -- la remise au serveur (1 s) et ce qui reste du réseau
    return result
end

local function pos(g, id) return g.vehicles[id].x, g.vehicles[id].y end

-- attelle (on = vrai) ou détache la remorque 249 du tracteur 250 dans les jeux donnés (tous par défaut)
local function hitch(w, on, games)
    for _, g in ipairs(games or w.games) do
        g.vehicles[250].towing = on and g.vehicles[249] or nil
        g.vehicles[249].towedBy = on and g.vehicles[250] or nil
    end
end

-- un deuxième tracteur, seul, plus loin de l'épave que le 250 (treuil à 18,2 cases du bout avant, contre 17,3)
local TRACTOR2 = { id = 251, script = "Base.KV_ArmyTractor", x = 7656, y = 10806, fx = 0, fy = -1, width = 2.6,
    length = 8.91, engine = true }

-- ---------------------------------------------------------------- les cas

case("textes : 20 clés dans les 9 langues, AR = ES, rien en trop", function()
    local w, g = scene("solo")
    local keys = {}
    for _, k in pairs(g.W.MSG) do keys[k] = true end
    local n = 0
    for _ in pairs(keys) do n = n + 1 end
    expect(n == 20, "W.MSG : " .. n .. " clés au lieu de 20")
    local per = {}
    for _, lang in ipairs(LANGS) do
        local txt = readAll(MEDIA .. "/lua/shared/Translate/" .. lang .. "/IG_UI.json")
        per[lang] = {}
        for k, v in txt:gmatch('"(IGUI_KV_Winch%w+)"%s*:%s*"(.-)"') do per[lang][k] = v end
        for k in pairs(keys) do expect(per[lang][k] and per[lang][k] ~= "", lang .. " : " .. k .. " manque") end
        for k in pairs(per[lang]) do expect(keys[k], lang .. " : clé en trop " .. k) end
    end
    for k in pairs(keys) do expect(per.AR[k] == per.ES[k], "AR doit recopier ES : " .. k) end
end)

case("Kahlua : ni next, ni math.huge ; getVehicles parcouru par un itérateur", function()
    for key, src in pairs(SRC) do
        local code = src:gsub("%-%-[^\n]*", "")
        expect(not code:find("[^%w_%.:]next%s*%("), key .. " : next() n'existe pas dans Kahlua")
        expect(not code:find("math%.huge"), key .. " : math.huge n'existe pas dans Kahlua")
        expect(not code:find("getVehicles%(%)%s*:%s*get%("), key .. " : getVehicles() est un ensemble, sans get")
    end
end)

case("W.step : 5 cases au plus, arrêt à W.CLOSE cases du treuil, la raison en 3e valeur", function()
    local w, g = scene("solo")
    local W = g.W
    local dx, dy, why = W.step(0, 0, 10, 0, 0, 0.1)
    expect(near(dx, 0.08, 1e-9) and dy == 0 and why == nil, "pas de 0,08 case vers le treuil")
    dx, dy, why = W.step(0, 0, 10, 0, 4.98, 0.1)
    expect(near(dx, 0.02, 1e-9), "le dernier pas s'arrête aux 5 cases")
    dx, dy, why = W.step(0, 0, 10, 0, 5, 0.1)
    expect(dx == nil and dy == nil and why == "pulled", "5 cases faites : nil, nil, \"pulled\" (rendu : " ..
        tostring(dx) .. ", " .. tostring(dy) .. ", " .. tostring(why) .. ")")
    dx, dy, why = W.step(0, 0, W.CLOSE + 0.005, 0, 0, 0.1)
    expect(dx == nil and why == "close", "crochet à W.CLOSE cases : nil, nil, \"close\"")
    dx = W.step(0, 0, W.CLOSE + 0.05, 0, 0, 0.1)
    expect(near(dx, 0.05, 1e-9), "le pas s'arrête à W.CLOSE cases du treuil")
end)

case("W.leadingPoints : le bord qui avance, coins et milieu", function()
    local w, g = scene("solo")
    -- voiture vers l'est (4 x 2) tirée vers le nord : son flanc nord
    local pts = g.W.leadingPoints(0, 0, 1, 0, 2, 4, 0, -1)
    expect(#pts == 10, #pts .. " points au lieu de 10")
    for i, p in ipairs(pts) do
        expect(near(p[2], -1, 1e-9), "point hors du flanc nord : " .. p[1] .. "," .. p[2])
        expect(p[3] == false, "tout le flanc nord est le bord le plus avancé")
        expect(i == 1 or math.abs(p[1] - pts[i - 1][1]) <= g.W.EDGE_STEP + 1e-9, "trou de plus de 0,45 case")
    end
    -- tirée de biais (30 degrés vers le sud) : le pare-chocs et le flanc sud, le coin sud-est en tête
    local lead, flank = 0, 0
    for _, p in ipairs(g.W.leadingPoints(0, 0, 1, 0, 2, 4, math.cos(math.pi / 6), 0.5)) do
        expect(near(p[1], 2, 1e-9) or near(p[2], 1, 1e-9), "point hors des deux côtés qui avancent")
        if p[3] then flank = flank + 1 else lead = lead + 1 end
    end
    expect(lead >= 2 and flank >= 8, lead .. " points en tête, " .. flank .. " en retrait")
    -- à 2 degrés de l'axe : le pare-chocs seulement
    for _, p in ipairs(g.W.leadingPoints(0, 0, 1, 0, 2, 4, math.cos(0.035), math.sin(0.035))) do
        expect(near(p[1], 2, 1e-9), "un flanc presque parallèle à la traction ne compte pas")
    end
end)

-- l'épave est à 28 degrés de l'axe du câble : l'autre moitié du pare-chocs et le flanc sud avancent aussi
local function inBox(x, y, px, py) return math.min(WRECK.length / 2 - math.abs(px - x), WRECK.width / 2 - math.abs(py - y)) end
local function deepest(x1, y1, px, py)
    local n = -9
    for k = 0, 1, 0.002 do n = math.max(n, inBox(WRECK.x + (x1 - WRECK.x) * k, WRECK.y + (y1 - WRECK.y) * k, px, py)) end
    return n
end

case("0.7.5 : tirée de biais, une personne ou un arbre devant n'importe quelle moitié du pare-chocs arrête", function()
    for _, m in ipairs({ "solo", "mp" }) do
        for _, e in ipairs({ { "alice", 7640.5, 10812.9 }, { "alice", 7640.5, 10813.4 }, { "arbre", 7640, 10812 },
            { "arbre", 7640, 10813 }, { "alice", 7637.5, 10813.9 }, { "arbre", 7637, 10813 }, { "mur", 7640, 10812 } }) do
            local w, g, s = scene(m)
            hook(w, g, 247)
            local px, py = e[2] + 0.5, e[3] + 0.5
            if e[1] == "alice" then
                px, py = e[2], e[3]
                w.bodies.alice.x, w.bodies.alice.y = px, py
            elseif e[1] == "arbre" then w.trees[e[2] .. "," .. e[3]] = true
            else w.walls[e[2] .. "," .. e[3]], px = true, e[2] end
            if m == "mp" or e[1] ~= "alice" then
                local res = pull(w, g)
                local x, y = pos(s, 247)
                local what = m .. ", " .. e[1] .. " en " .. e[2] .. "," .. e[3]
                expect(res == "stuck", what .. " : fin " .. tostring(res))
                expect(deepest(x, y, px, py) < 0, what .. " : dans la caisse de " .. deepest(x, y, px, py))
            end
        end
    end
end)

case("0.7.5 : ce que l'épave touche déjà de côté, ou ce qui est à côté sans être sur son chemin, ne la retient pas", function()
    -- objet plein sous le flanc sud, sous le flanc nord ; arbres collés derrière et au nord ; arbre dont le bord sud de la
    -- caisse frôle la case sans approcher du tronc
    for _, e in ipairs({ { "solid", 7635, 10812 }, { "solid", 7636, 10811 }, { "trees", 7636, 10810 }, { "trees", 7633, 10812 },
        { "trees", 7632, 10813 } }) do
        local w, g = scene("solo")
        hook(w, g, 247)
        w[e[1]][e[2] .. "," .. e[3]] = true
        local res = pull(w, g)
        expect(res == "pulled", e[1] .. " en " .. e[2] .. "," .. e[3] .. " : fin " .. tostring(res))
    end
    -- alice debout contre le flanc nord, qui n'avance pas
    local w, g = scene("mp")
    hook(w, g, 247)
    w.bodies.alice.x, w.bodies.alice.y = 7636.5, 10811.1
    local res = pull(w, g)
    expect(res == "pulled", "alice du côté qui s'éloigne : fin " .. tostring(res))
end)

case("tractorFor : le plus proche, câble trop court, treuil déjà pris", function()
    local far = { id = 260, script = "Base.CarNormal", x = 7600, y = 10812, fx = 1, fy = 0, width = 1.8, length = 4.5 }
    local other = { id = 261, script = "Base.CarNormal", x = 7650, y = 10805, fx = 1, fy = 0, width = 1.8, length = 4.5 }
    local w, g = scene("solo", { far, other })
    local W = g.W
    local t, e = W.tractorFor(g.vehicles[247])
    expect(t == g.vehicles[250] and e == "trailerfront", "l'épave : tracteur 250, bout avant")
    local _, why = W.tractorFor(g.vehicles[260])
    expect(why == W.MSG.short, "à 50 cases : " .. tostring(why))
    g.vehicles[250].md[W.KEY.target] = 261
    _, why = W.tractorFor(g.vehicles[247])
    expect(why == W.MSG.busy, "treuil qui tient 261 : " .. tostring(why))
    t = W.tractorFor(g.vehicles[261])
    expect(t == g.vehicles[250], "le véhicule déjà accroché reste atteignable")
end)

case("refus : dans un véhicule, occupé, attelé, moteur arrêté, loin des commandes, loin du bout", function()
    local w, g = scene("solo")
    local W, p, v, t = g.W, g:player("bob"), g.vehicles[247], g.vehicles[250]
    w.bodies.bob.x, w.bodies.bob.y = 7639.6, 10812.2
    expect(W.whyNotHook(p, v) == nil, "bob au bout de l'épave peut accrocher")
    w.bodies.bob.x = 7646
    expect(W.whyNotHook(p, v) == W.MSG.farHook, "à 6 cases du bout")
    w.bodies.bob.x = 7639.6
    v.seats[0] = p
    expect(W.whyNotHook(p, v) == W.MSG.occupied, "quelqu'un dedans")
    v.seats[0] = nil
    v.towedBy = t
    expect(W.whyNotHook(p, v) == W.MSG.towed, "attelé")
    v.towedBy = nil
    w.bodies.bob.vehicle = 250
    expect(W.whyNotHook(p, v) == "bad", "bob en voiture")
    w.bodies.bob.vehicle = nil
    t.md[W.KEY.target], t.md[W.KEY.hookEnd] = 247, "trailerfront"
    goControls(w, g)
    expect(W.whyNotPull(p, t) == nil, "aux commandes, moteur en marche : on tire")
    t.engine = false
    expect(W.whyNotPull(p, t) == W.MSG.engine, "moteur arrêté")
    t.engine = true
    t.speed = 12
    expect(W.whyNotPull(p, t) == W.MSG.moving, "tracteur qui roule")
    t.speed = 0
    w.bodies.bob.x = w.bodies.bob.x - 4
    expect(W.whyNotPull(p, t) == W.MSG.far, "loin des commandes")
end)

case("solo : accrocher, tirer 5 cases, puis au bout du câble, décrocher", function()
    local w, g = scene("solo")
    local W = g.W
    hook(w, g, 247)
    expect(g.vehicles[250].md[W.KEY.target] == 247, "câble accroché à l'épave")
    expect(g.vehicles[250].md[W.KEY.hookEnd] == "trailerfront", "au bout avant")
    local x0, y0 = pos(g, 247)
    local res = pull(w, g)
    expect(res == "pulled", "fin de la 1re traction : " .. tostring(res))
    local x1, y1 = pos(g, 247)
    expect(near(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2), 5, 0.02), "5 cases tirées")
    local hx, hy = W.hookPos(g.vehicles[247], "trailerfront")
    local wx, wy = W.winch(g.vehicles[250])
    local d = W.dist(hx, hy, wx, wy)
    -- dans l'axe du câble
    local ux, uy = (wx - hx) / d, (wy - hy) / d
    expect(near(((x1 - x0) * uy - (y1 - y0) * ux), 0, 0.02), "le véhicule suit le câble")
    expect(g.vehicles[250].md[W.KEY.pulling] == nil, "treuil arrêté")
    expect(g.WS.jobs[247] == nil, "traction close")
    local n = 0
    repeat res = pull(w, g); n = n + 1 until res == "close" or n > 4
    expect(res == "close", "au bout du câble : " .. tostring(res))
    hx, hy = W.hookPos(g.vehicles[247], "trailerfront")
    expect(near(W.dist(hx, hy, wx, wy), W.CLOSE, 0.02), "crochet à W.CLOSE cases du treuil")
    local halo = g.halos[#g.halos]
    expect(halo == TEXTS[W.MSG.close], "message au joueur : " .. tostring(halo))
    g.WC.onUnhook(g:player("bob"), g.vehicles[250], nil, nil)
    w:waitIdle(g, 6000)
    expect(g.vehicles[250].md[W.KEY.target] == nil, "câble décroché")
    expect(w.noises > 0, "bruit du treuil pour les zombies")
end)

-- Essai du joueur du 17/12/2026 : l'épave tirée par l'arrière du tracteur s'arrêtait sur « Le véhicule bute » (le
-- tracteur lui-même) ; avec W.CLOSE à 4 cases, « tout près » n'arrivait jamais par l'arrière.
case("par l'arrière, dans l'axe du tracteur : fin « tout près », à plus d'une case de son arrière, jamais « bute »", function()
    local behind = { id = 264, script = "Base.CarNormalBurnt", x = 7654, y = 10838, fx = 0, fy = -1, width = 1.46,
        length = 4.74 }
    for _, mode in ipairs({ "solo", "mp" }) do
        local w, g = scene(mode, { behind }, { [247] = true, [249] = true })
        local W = g.W
        hook(w, g, 264)
        expect(g.vehicles[250].md[W.KEY.target] == 264, mode .. " : câble accroché à l'épave de derrière")
        local results, res = {}, nil
        repeat
            res = pull(w, g)
            results[#results + 1] = tostring(res)
        until res ~= "pulled" or #results > 5
        expect(res == "close", mode .. " : fin des tractions : " .. table.concat(results, ", "))
        local hx, hy = W.hookPos(g.vehicles[264], "trailerfront")
        local wx, wy = W.winch(g.vehicles[250])
        expect(near(W.dist(hx, hy, wx, wy), W.CLOSE, 0.02), mode .. " : crochet à W.CLOSE cases du treuil")
        local rear = TRACTOR.y + TRACTOR.length / 2
        expect(hy - rear >= 1.0, string.format("%s : %.2f case(s) entre l'épave et l'arrière du tracteur", mode, hy - rear))
        expect(g.halos[#g.halos] == TEXTS[W.MSG.close], mode .. " : message au joueur : " .. tostring(g.halos[#g.halos]))
    end
end)

-- Essai du joueur du 17/12/2026 : retiré 1 s après la fin d'une traction, « Le treuil tourne déjà. » (le serveur
-- gardait la traction d'avant W.RELEASE_MS pour rendre le véhicule).
case("retirer tout de suite après la fin : le même joueur tire, pas « tourne déjà » ; un autre joueur attend", function()
    for _, mode in ipairs({ "solo", "mp" }) do
        local w, g, s = scene(mode)
        local W = g.W
        hook(w, g, 247)
        local res1 = pull(w, g, 0)
        expect(res1 == "pulled", mode .. " : 1re traction : " .. tostring(res1))
        local x1 = pos(s, 247)
        if mode == "mp" then
            -- alice aux commandes pendant que le véhicule est encore au jeu de bob : elle attend
            local a = w.clients.alice
            local cx, cy = a.W.controls(a.vehicles[250])
            w.bodies.alice.x, w.bodies.alice.y = cx + 0.3, cy
            a.WC.onPull(a:player("alice"), a.vehicles[250])
            w:waitIdle(a, 6000)
            expect(a.halos[#a.halos] == TEXTS[W.MSG.turning], "alice : " .. tostring(a.halos[#a.halos]))
            w.bodies.alice.x, w.bodies.alice.y = 7656.5, 10820.5
        end
        local n = #g.halos
        local res2 = pull(w, g)
        for i = n + 1, #g.halos do
            expect(g.halos[i] ~= TEXTS[W.MSG.turning], mode .. " : « " .. tostring(g.halos[i]) .. " » à la 2e traction")
        end
        expect(res2 == "pulled" or res2 == "close", mode .. " : 2e traction : " .. tostring(res2))
        local x2 = pos(s, 247)
        expect(x2 > x1 + 1, string.format("%s : l'épave a encore avancé (%.2f -> %.2f)", mode, x1, x2))
        expect(s.WS.jobs[247] == nil, mode .. " : traction close")
        expect(g.vehicles[250].md[W.KEY.pulling] == nil, mode .. " : treuil arrêté")
    end
end)

case("dédié : le véhicule confié au jeu de bob, puis rendu 1 s après ; même position partout", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    expect(s.vehicles[250].md[W.KEY.target] == 247 and w.clients.alice.vehicles[250].md[W.KEY.target] == 247,
        "le câble est vu par le serveur et par alice")
    local res = pull(w, g)
    expect(res == "pulled", "fin : " .. tostring(res))
    local gave, back
    for _, l in ipairs(w.log) do
        local id, who, at = l:match("^(%d+) auth (%S+) à (%d+)$")
        if id == "247" and who == "bob" then gave = tonumber(at) end
        if id == "247" and who == "server" then back = tonumber(at) end
    end
    expect(gave and back, "autorité donnée puis rendue")
    expect(s.vehicles[247].auth == "server" and g.vehicles[247].auth == "server", "rendu au serveur")
    local bx, by = pos(g, 247)
    local sx, sy = pos(s, 247)
    local ax, ay = pos(w.clients.alice, 247)
    expect(near(bx, sx, 0.005) and near(by, sy, 0.005), string.format("serveur %.3f,%.3f / bob %.3f,%.3f", sx, sy, bx, by))
    expect(near(ax, sx, 0.005) and near(ay, sy, 0.005), string.format("alice %.3f,%.3f / serveur %.3f,%.3f", ax, ay, sx, sy))
    expect(near(math.sqrt((bx - WRECK.x) ^ 2 + (by - WRECK.y) ^ 2), 5, 0.05), "5 cases tirées")
    expect(w.clients.alice.lines > 0, "alice voit le câble")
    local sounds = table.concat(w.clients.alice.sounds, ",")
    expect(sounds:find(W.SOUNDS.hook) and sounds:find(W.SOUNDS.motor), "alice entend : " .. sounds)
end)

case("le jeu allonge les petits pas de 15 % (banc du 17/12) : 5 cases réelles à 0,8 case/s, en solo et en dédié", function()
    -- la même durée à 100 images par seconde qu'à 60
    for _, m in ipairs({ { "solo", 16 }, { "mp", 16 }, { "solo", 10 }, { "mp", 10 } }) do
        local mode = m[1]
        local w, g, s = scene(mode)
        w.drift, w.frame = 0.15, m[2]
        hook(w, g, 247)
        local Act = g.WC.pullClass()
        local up, fin = Act.update, Act.finish
        local t0, t1
        Act.update = function(self)
            if self.go and t0 == nil then t0 = w.t end
            return up(self)
        end
        Act.finish = function(self)
            if t1 == nil then t1 = w.t end
            return fin(self)
        end
        local res = pull(w, g)
        Act.update, Act.finish = up, fin
        expect(res == "pulled", mode .. " : fin " .. tostring(res))
        local secs = (t1 - t0) / 1000
        expect(secs >= 6.0 and secs <= 6.6, mode .. string.format(" : %.2f s pour 5 cases (0,8 case par seconde)", secs))
        local bx, by = pos(g, 247)
        local d = math.sqrt((bx - WRECK.x) ^ 2 + (by - WRECK.y) ^ 2)
        expect(d >= 4.95 and d <= 5.05, mode .. string.format(" : %.3f cases tirées", d))
        local sx, sy = pos(s, 247)
        expect(near(bx, sx, 0.005) and near(by, sy, 0.005), mode .. " : même position au serveur")
    end
end)

case("dédié : un véhicule garé sur le chemin arrête la traction (« stuck »)", function()
    -- pick-up garé nord-sud juste devant le bout avant de l'épave
    local pick = { id = 253, script = "Base.KV_PickUpTruckCamo", x = 7643.2, y = 10815.5, fx = 0, fy = -1, width = 1.6,
        length = 4 }
    local w, g, s = scene("mp", { pick })
    hook(w, g, 247)
    local res = pull(w, g)
    expect(res == "stuck", "fin : " .. tostring(res))
    expect(g.halos[#g.halos] == TEXTS[g.W.MSG.stuck], "message au joueur")
    local x = pos(s, 247)
    expect(x > WRECK.x + 0.3 and x < WRECK.x + 4, "l'épave a avancé puis s'est arrêtée : " .. x)
end)

case("dédié : un mur sur le chemin arrête la traction", function()
    local w, g, s = scene("mp")
    for y = 10808, 10818 do w.solid["7641," .. y] = true end
    hook(w, g, 247)
    local res = pull(w, g)
    expect(res == "stuck", "fin : " .. tostring(res))
end)

case("dédié : refus du serveur (treuil déjà en marche), l'action s'arrête sans bouger", function()
    local w, g, s = scene("mp")
    hook(w, g, 247)
    s.WS.jobs[247] = { player = s:player("alice"), tractor = s.vehicles[250], target = s.vehicles[247], at = w.t,
        noiseAt = w.t }
    local x0 = pos(g, 247)
    pull(w, g)
    expect(pos(g, 247) == x0, "le véhicule n'a pas bougé")
    expect(g.halos[#g.halos] == TEXTS[g.W.MSG.turning], "message : " .. tostring(g.halos[#g.halos]))
end)

case("serveur : commandes sans arguments, d'un autre joueur, et traction abandonnée", function()
    local w, g, s = scene("mp")
    local WS, W = s.WS, s.W
    for _, cmd in pairs(W.CMD) do s:fire("OnClientCommand", W.MODULE, cmd, s:player("bob"), nil) end
    hook(w, g, 247)
    goControls(w, g)
    s:fire("OnClientCommand", W.MODULE, W.CMD.pull, s:player("bob"), { tractor = 250, target = 247 })
    expect(WS.jobs[247] ~= nil and s.vehicles[247].auth == "bob", "traction en cours, véhicule à bob")
    s:fire("OnClientCommand", W.MODULE, W.CMD.done, s:player("alice"), { tractor = 250, target = 247, result = "x" })
    expect(WS.jobs[247] ~= nil and WS.jobs[247].endAt == nil, "alice ne peut pas finir la traction de bob")
    w:run(W.TIMEOUT_MS + 1000)
    expect(WS.jobs[247] == nil and s.vehicles[247].auth == "server", "close au bout de 20 s, véhicule rendu")
end)

case("serveur : un câble d'avant ce démarrage est décroché", function()
    local w, g, s = scene("mp")
    local W = s.W
    s.vehicles[250].md[W.KEY.target], s.vehicles[250].md[W.KEY.hookEnd] = 247, "trailerfront"
    w:run(700)
    expect(s.vehicles[250].md[W.KEY.target] == nil, "câble gardé après un redémarrage")
    w:run(200)
    expect(g.vehicles[250].md[W.KEY.target] == nil, "les joueurs le voient décroché")
end)

case("menu : tirer et décrocher aux commandes, décrocher au bout, accrocher ailleurs", function()
    local w, g = scene("solo")
    local W, WC, p = g.W, g.WC, g:player("bob")
    local function slices(id)
        local menu = { slices = {} }
        function menu:addSlice(text) table.insert(self.slices, text) end
        g.env.ISVehicleMenu.doTowingMenu(p, g.vehicles[id], menu)
        return table.concat(menu.slices, " / ")
    end
    w.bodies.bob.x, w.bodies.bob.y = 7640, 10812.5
    expect(slices(247) == TEXTS[W.MSG.hook], "près de l'épave : « " .. slices(247) .. " »")
    hook(w, g, 247)
    expect(slices(247) == TEXTS[W.MSG.unhook], "épave accrochée : « " .. slices(247) .. " »")
    goControls(w, g)
    expect(slices(250) == TEXTS[W.MSG.pull] .. " / " .. TEXTS[W.MSG.unhook], "aux commandes : « " .. slices(250) .. " »")
    expect(WC.installMenu() == false, "le menu n'est enveloppé qu'une fois")
end)

case("attelé (choix du joueur du 17/12) : ni accrocher ni tirer, le menu dit pourquoi ; un tracteur seul est pris", function()
    local w, g = scene("solo")
    local W, WC, p = g.W, g.WC, g:player("bob")
    hitch(w, true)
    w.bodies.bob.x, w.bodies.bob.y = 7639.6, 10812.2
    expect(W.whyNotHook(p, g.vehicles[247]) == W.MSG.hitched, "attelé : " .. tostring(W.whyNotHook(p, g.vehicles[247])))
    local menu = { slices = {} }
    function menu:addSlice(text) table.insert(self.slices, text) end
    g.env.ISVehicleMenu.doTowingMenu(p, g.vehicles[247], menu)
    expect(table.concat(menu.slices, " / ") == TEXTS[W.MSG.hook], "la tranche « Accrocher » reste au menu")
    hook(w, g, 247)
    expect(g.vehicles[250].md[W.KEY.target] == nil, "rien d'accroché")
    expect(g.halos[#g.halos] == TEXTS[W.MSG.hitched], "message : " .. tostring(g.halos[#g.halos]))
    -- accroché tracteur seul, puis attelé : la traction est refusée, rien ne bouge
    hitch(w, false)
    hook(w, g, 247)
    expect(g.vehicles[250].md[W.KEY.target] == 247, "tracteur seul : accroché")
    hitch(w, true)
    local x0, y0 = pos(g, 247)
    pull(w, g)
    local x1, y1 = pos(g, 247)
    expect(x1 == x0 and y1 == y0, "attelé : l'épave n'a pas bougé")
    expect(g.halos[#g.halos] == TEXTS[W.MSG.hitched], "message : " .. tostring(g.halos[#g.halos]))
    expect(W.whyNotPull(p, g.vehicles[250]) == W.MSG.hitched, "whyNotPull : attelé")
    -- un autre tracteur, seul, un peu plus loin : c'est lui qui est pris
    local w2, g2 = scene("solo", { TRACTOR2 })
    hitch(w2, true)
    local t = g2.W.tractorFor(g2.vehicles[247])
    expect(t == g2.vehicles[251], "le tracteur seul (251), pas l'attelé (250) : " .. tostring(t and t:getId()))
    hitch(w2, false)
    t = g2.W.tractorFor(g2.vehicles[247])
    expect(t == g2.vehicles[250], "détachés : le plus proche (250)")
end)

case("dédié : le serveur refuse un tracteur attelé ; attelé pendant la traction, elle s'arrête", function()
    local w, g, s = scene("mp")
    local W = g.W
    -- attelé pour le serveur seulement (le jeu de bob ne l'a pas encore vu) : le serveur décide
    hitch(w, true, { s })
    hook(w, g, 247)
    expect(s.vehicles[250].md[W.KEY.target] == nil, "le serveur n'accroche pas")
    expect(g.halos[#g.halos] == TEXTS[W.MSG.hitched], "message du serveur : " .. tostring(g.halos[#g.halos]))
    hitch(w, false)
    hook(w, g, 247)
    expect(s.vehicles[250].md[W.KEY.target] == 247, "seul : accroché")
    -- quelqu'un attelle la remorque 1,5 s après le début de la traction
    w:at(1500, function() hitch(w, true) end)
    local nh = #g.halos
    pull(w, g)
    local sx, sy = pos(s, 247)
    local moved = math.sqrt((sx - WRECK.x) ^ 2 + (sy - WRECK.y) ^ 2)
    expect(moved > 0.3 and moved < 4.5, "arrêtée en chemin : " .. moved)
    expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[W.MSG.hitched],
        "un message à la fin de la traction : " .. tostring(g.halos[#g.halos]) .. " (" .. (#g.halos - nh) .. ")")
    expect(s.WS.jobs[247] == nil and s.vehicles[247].auth == "server", "traction close, véhicule rendu au serveur")
    local bx, by = pos(g, 247)
    expect(near(bx, sx, 0.005) and near(by, sy, 0.005), "même position chez bob et sur le serveur")
end)

case("un refus du serveur n'est pas dit deux fois à la fin de la traction", function()
    local w, g = scene("solo")
    local W, Act = g.W, g.WC.pullClass()
    hitch(w, true)
    local a = Act:new(g:player("bob"), g.vehicles[250], g.vehicles[247], "trailerfront")
    a.startMs, a.refused = 1, true
    goControls(w, g)
    expect(not a:isValid(), "attelé : isValid faux, la raison gardée")
    local n = #g.halos
    a:finish()
    expect(#g.halos == n, "refus déjà dit par WC.refused : " .. (#g.halos - n) .. " message(s) de plus")
    local b = Act:new(g:player("bob"), g.vehicles[250], g.vehicles[247], "trailerfront")
    b.startMs = 1
    expect(not b:isValid(), "attelé : isValid faux")
    b:finish()
    expect(g.halos[#g.halos] == TEXTS[W.MSG.hitched], "attelé en chemin, sans refus : le message")
end)

-- ---------------------------------------------------------------- corrections d'avant l'essai de la 0.6.1 (17/12/2026)

-- dans chaque jeu : quelqu'un s'assoit (place 0 = conducteur) ou le véhicule roule
local function seat(w, id, name, place)
    for _, g in ipairs(w.games) do g.vehicles[id].seats[place or 0] = g:player(name) end
end
local function speedAll(w, id, kmh)
    for _, g in ipairs(w.games) do g.vehicles[id].speed = kmh end
end
local function authBack(w, id)
    for _, l in ipairs(w.log) do
        if l:match("^" .. id .. " auth server") then return true end
    end
    return false
end

case("traction protégée (dédié) : alice s'assoit au volant de l'épave ; arrêtée, dit une fois, épave pas reprise", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    w:at(2000, function() seat(w, 247, "alice") end)
    local nh = #g.halos
    local res = pull(w, g)
    expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[W.MSG.occupied],
        "un message : " .. tostring(g.halos[#g.halos]) .. " (" .. (#g.halos - nh) .. ")")
    expect(res == nil, "pas une fin normale : " .. tostring(res))
    expect(s.WS.jobs[247] == nil and s.vehicles[250].md[W.KEY.pulling] == nil, "traction close, treuil arrêté")
    expect(not authBack(w, 247), "le serveur n'a pas repris l'épave à alice qui conduit")
    local sx = pos(s, 247)
    expect(sx > WRECK.x + 0.3 and sx < WRECK.x + 3, "l'épave s'est arrêtée en chemin : " .. sx)
end)

case("traction protégée : le jeu de bob ne voit pas la conductrice (banc du 17/12) ; le serveur le lui dit, il s'arrête", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    -- alice s'assoit, mais seul le serveur (et son jeu) le savent : bob ne la voit pas (joueuse invisible, ou retard)
    w:at(2000, function()
        s.vehicles[247].seats[0] = s:player("alice")
        w.clients.alice.vehicles[247].seats[0] = w.clients.alice:player("alice")
    end)
    local nh = #g.halos
    local res = pull(w, g)
    expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[W.MSG.occupied],
        "un message : " .. tostring(g.halos[#g.halos]) .. " (" .. (#g.halos - nh) .. ")")
    expect(res == nil, "pas une fin normale : " .. tostring(res))
    expect(s.WS.jobs[247] == nil and not authBack(w, 247), "traction close, épave laissée à la conductrice")
    local sx, bx = pos(s, 247), pos(g, 247)
    expect(sx < WRECK.x + 3 and bx < WRECK.x + 3, string.format("arrêtée en chemin : serveur %.2f, bob %.2f", sx, bx))
end)

case("traction protégée : serveur en retard, le jeu de bob s'arrête seul (conductrice, tracteur qui roule)", function()
    for _, which in ipairs({ "assise", "roule" }) do
        local w, g, s = scene("mp")
        local W = g.W
        hook(w, g, 247)
        local x2
        w:at(2000, function()
            s.WS.nextCheck = w.t + 4000                 -- le serveur ne regarde plus pendant 4 s
            if which == "assise" then seat(w, 247, "alice") else speedAll(w, 250, 12) end
            x2 = pos(g, 247)
        end)
        local nh = #g.halos
        pull(w, g)
        local want = which == "assise" and W.MSG.occupied or W.MSG.moving
        expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[want], which .. " : " .. tostring(g.halos[#g.halos]))
        local bx = pos(g, 247)
        expect(x2 ~= nil and bx - x2 < 0.1, string.format("%s : arrêtée tout de suite (%.3f case de plus)", which,
            bx - (x2 or 0)))
    end
end)

case("messages du treuil : le même texte pas redit dans la seconde et demie ; un autre, oui", function()
    local w, g = scene("solo")
    local W, WC = g.W, g.WC
    local bob = g:player("bob")
    local n = #g.halos
    WC.halo(bob, W.MSG.occupied)
    WC.refused(bob, W.MSG.occupied)            -- la clôture du serveur arrive juste après l'arrêt vu par ce jeu
    expect(#g.halos == n + 1, "dit une fois : " .. (#g.halos - n))
    WC.halo(bob, W.MSG.moving)
    expect(#g.halos == n + 2, "un autre texte est dit")
    w:run(WC.SAY_GAP_MS + 100)
    WC.halo(bob, W.MSG.occupied)
    expect(#g.halos == n + 3, "redit plus tard")
end)

case("le serveur seul voit le tracteur rouler : bob prévenu, véhicule rendu après sa dernière position", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    w:at(2000, function() s.vehicles[250].speed = 12 end)     -- le jeu de bob ne le voit pas encore
    local nh = #g.halos
    local res = pull(w, g)
    w:run(2000)
    expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[W.MSG.moving], "un message : " .. tostring(g.halos[#g.halos]))
    expect(res == nil, "pas une fin normale : " .. tostring(res))
    expect(s.WS.jobs[247] == nil and authBack(w, 247), "traction close, épave rendue au serveur")
    local sx, sy = pos(s, 247)
    local bx, by = pos(g, 247)
    expect(near(sx, bx, 0.005) and near(sy, by, 0.005), string.format("même position : serveur %.3f,%.3f / bob %.3f,%.3f",
        sx, sy, bx, by))
    expect(sx < WRECK.x + 3, "arrêtée en chemin : " .. sx)
end)

case("panne d'essence en pleine traction (0.7.5) : le treuil s'arrête et dit pourquoi, en solo et en dédié", function()
    for _, mode in ipairs({ "solo", "mp" }) do
        local w, g, s = scene(mode)
        local W = g.W
        hook(w, g, 247)
        w:at(2000, function() g.vehicles[250].engine = false; if s then s.vehicles[250].engine = false end end)
        local nh = #g.halos
        pull(w, g)
        w:run(2000)
        local x = pos(g, 247)
        expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[W.MSG.engine], mode .. " : un message : " .. tostring(g.halos[#g.halos]))
        expect(x > WRECK.x and x < WRECK.x + 3, mode .. " : arrêtée en chemin : " .. x)
        expect(not W.pulling(g.vehicles[250]), mode .. " : le treuil ne tourne plus")
    end
end)

case("traction protégée : passager seulement, le serveur reprend l'épave ; serveur seul : il clôt aussi", function()
    local w, g, s = scene("mp")
    hook(w, g, 247)
    w:at(2000, function() seat(w, 247, "alice", 1) end)
    pull(w, g)
    expect(authBack(w, 247), "un passager ne conduit pas : épave rendue au serveur")
    -- le serveur voit seul quelqu'un s'asseoir (le jeu de bob est figé) : il clôt la traction
    local w2, g2, s2 = scene("mp")
    hook(w2, g2, 247)
    goControls(w2, g2)
    g2.WC.onPull(g2:player("bob"), g2.vehicles[250])
    w2:run(2000)
    expect(s2.WS.jobs[247] ~= nil, "traction en cours")
    g2.paused = true
    s2.vehicles[247].seats[0] = s2:player("alice")
    w2:run(600)
    expect(s2.vehicles[250].md[s2.W.KEY.pulling] == nil and s2.WS.jobs[247].endAt ~= nil, "treuil arrêté en 0,5 s")
    w2:run(1200)
    expect(s2.WS.jobs[247] == nil, "traction close 1 s après")
    expect(not authBack(w2, 247), "pas repris à la conductrice")
end)

case("traction protégée : le tracteur roule, ou bob s'éloigne des commandes ; arrêtée avec la raison", function()
    for _, which in ipairs({ "roule", "loin" }) do
        local w, g, s = scene("mp")
        local W = g.W
        hook(w, g, 247)
        w:at(2000, function()
            if which == "roule" then speedAll(w, 250, 12) else w.bodies.bob.x = w.bodies.bob.x + 8 end
        end)
        local nh = #g.halos
        pull(w, g)
        local want = which == "roule" and W.MSG.moving or W.MSG.far
        expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[want], which .. " : " .. tostring(g.halos[#g.halos]))
        expect(s.WS.jobs[247] == nil and authBack(w, 247), which .. " : close, épave rendue au serveur")
        local sx = pos(s, 247)
        expect(sx < WRECK.x + 3, which .. " : arrêtée en chemin " .. sx)
    end
end)

case("le tracteur démarre pendant que bob se tourne : rien ne part, le message une fois", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    goControls(w, g)
    w.bodies.bob.turn = 20
    g.WC.onPull(g:player("bob"), g.vehicles[250])
    w:at(600, function() speedAll(w, 250, 6) end)
    local nh = #g.halos
    w:waitIdle(g, 4000)
    w:run(500)
    expect(#g.halos == nh + 1 and g.halos[#g.halos] == TEXTS[W.MSG.moving], "message : " .. tostring(g.halos[#g.halos]) ..
        " (" .. (#g.halos - nh) .. ")")
    expect(s.WS.jobs[247] == nil and s.vehicles[247].auth == "server", "aucune traction demandée")
end)

case("le jeu de bob ne tient plus le véhicule (banc du 17/12) : fin tout de suite, « n'avance plus », pas d'écart", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    -- le serveur reprend l'épave 2 s après le début (comme à la fin des 20 s)
    w:at(2000, function() s.vehicles[247]:authorizationServerOnSeat(s:player("bob"), false) end)
    local Act = g.WC.pullClass()
    local fin = Act.finish
    local t1
    Act.finish = function(self)
        if t1 == nil then t1 = w.t end
        return fin(self)
    end
    local t0 = w.t
    local res = pull(w, g)
    Act.finish = fin
    expect(res == "stalled", "fin : " .. tostring(res))
    expect(g.halos[#g.halos] == TEXTS[W.MSG.stalled], "message : " .. tostring(g.halos[#g.halos]))
    expect(t1 - t0 < 2000 + 500 + 300, "fin en " .. (t1 - t0) .. " ms")
    local sx, sy = pos(s, 247)
    local bx, by = pos(g, 247)
    expect(near(sx, bx, 0.005) and near(sy, by, 0.005), string.format("même position : serveur %.3f,%.3f / bob %.3f,%.3f",
        sx, sy, bx, by))
end)

case("véhicule tenu mais coincé (la physique le remet en place) : fin en 3 s, « n'avance plus »", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    w:at(2000, function() g.vehicles[247].jammed = true end)
    local t0 = w.t
    local res = pull(w, g)
    expect(res == "stalled", "fin : " .. tostring(res))
    expect(g.halos[#g.halos] == TEXTS[W.MSG.stalled], "message : " .. tostring(g.halos[#g.halos]))
    expect(w.t - t0 < 2000 + 500 + W.STALL_MS + 2000, "fin en " .. (w.t - t0) .. " ms (pas d'action sans fin)")
end)

case("solo (0.7.2) : la partie en pause 3 s ou une minute pendant la traction, elle reprend et finit", function()
    for _, ms in ipairs({ 3100, 60000 }) do
        local w, g = scene("solo")
        hook(w, g, 247)
        local x0, y0 = pos(g, 247)
        -- aucune image pendant la pause, l'horloge avance (w.jumped : pas compté dans l'attente du banc)
        w:at(2500, function() w.t, w.jumped = w.t + ms, ms end)
        local res = pull(w, g)
        local x1, y1 = pos(g, 247)
        local far = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
        expect(res == "pulled", "pause de " .. ms .. " ms : fin " .. tostring(res))
        expect(not table.concat(w.log, "\n"):find("(timeout)", 1, true), "pause de " .. ms .. " ms : close par le serveur")
        expect(far > 4.5 and far < 6.2, string.format("tirée de %.2f cases", far))
    end
end)

case("le serveur ne confie jamais le véhicule à bob : rien ne bouge, fin en 1 s, « n'avance plus »", function()
    local w, g, s = scene("mp")
    local W = g.W
    hook(w, g, 247)
    local auth = s.vehicles[247].authorizationServerOnSeat
    s.vehicles[247].authorizationServerOnSeat = function(self, player, on)
        if on then return end
        return auth(self, player, on)
    end
    local x0, y0 = pos(g, 247)
    local res = pull(w, g)
    s.vehicles[247].authorizationServerOnSeat = auth
    expect(res == "stalled", "fin : " .. tostring(res))
    local x1, y1 = pos(g, 247)
    expect(near(x0, x1, 0.003) and near(y0, y1, 0.003), string.format("pas bougé chez bob : %.3f,%.3f", x1, y1))
end)

case("bob se déconnecte en pleine traction : le serveur clôt tout de suite, le treuil n'est pas bloqué", function()
    local w, g, s = scene("mp")
    local W = s.W
    hook(w, g, 247)
    goControls(w, g)
    g.WC.onPull(g:player("bob"), g.vehicles[250])
    w:run(2000)
    expect(s.WS.jobs[247] ~= nil, "traction en cours")
    g.paused = true
    w.offline.bob = true
    w:run(700)
    expect(s.WS.jobs[247] == nil, "traction close sans attendre 20 s")
    expect(s.vehicles[250].md[W.KEY.pulling] == nil, "treuil arrêté, malgré l'appel d'autorité qui plante")
    local a = w.clients.alice
    w.bodies.alice.x, w.bodies.alice.y = a.W.controls(a.vehicles[250])
    w:run(200)
    expect(a.W.whyNotPull(a:player("alice"), a.vehicles[250]) == nil, "alice peut tirer à son tour")
end)

case("« tirer » lu après « fini » (0.7.5) : rien ne tourne sans personne, et on peut tirer de nouveau", function()
    local w, g, s = scene("mp")
    local W = s.W
    hook(w, g, 247)
    goControls(w, g)
    w.lateCmd, w.lateMs = W.CMD.pull, 300
    g.WC.onPull(g:player("bob"), g.vehicles[250])
    for _ = 1, 400 do
        w:step()
        if g.current ~= nil and (g.current.startMs or 0) > 0 then break end
    end
    w:run(100)
    local act, noises = g.current, w.noises
    act:stop()                                       -- bob bouge aussitôt : l'action s'arrête
    g.current, g.queue = nil, {}
    w:run(1000)
    expect(s.WS.jobs[247] == nil and s.vehicles[250].md[W.KEY.pulling] == nil, "le treuil tourne sans personne")
    expect(w.noises == noises, "bruit pour les zombies")
    expect(W.whyNotPull(s:player("bob"), s.vehicles[250]) == nil, "le treuil reste pris")
    w.lateCmd = nil
    goControls(w, g)
    g.WC.onPull(g:player("bob"), g.vehicles[250])
    w:run(2000)
    expect(s.WS.jobs[247] ~= nil, "la traction suivante est refusée")
end)

case("« fini » d'avant lu après le « tirer » suivant (0.7.5) : la nouvelle traction continue", function()
    local w, g, s = scene("mp")
    hook(w, g, 247)
    goControls(w, g)
    g.WC.onPull(g:player("bob"), g.vehicles[250])
    w:run(2500)
    local job = s.WS.jobs[247]
    expect(job ~= nil and job.n ~= nil, "traction en cours, numérotée")
    s:fire("OnClientCommand", s.W.MODULE, s.W.CMD.done, s:player("bob"), { tractor = 250, target = 247, n = job.n - 5000 })
    expect(job.endAt == nil, "arrêtée par la fin d'une autre traction")
end)

case("épave démontée au chalumeau en pleine traction (0.7.2) : close une fois, câble décroché", function()
    for _, after in ipairs({ 247, -1 }) do      -- l'id d'un véhicule retiré du monde : gardé, ou perdu
        local w, g, s = scene("mp")
        hook(w, g, 247); goControls(w, g)
        g.WC.pullClass(); g.WC.onPull(g:player("bob"), g.vehicles[250])
        w:run(3000)
        expect(s.WS.jobs[247] ~= nil, "préparation : pas de traction en cours")
        for _, h in ipairs(w.games) do h.vehicles[247].removed = true end
        s.vehicles[247].id = after
        local tractor, sent = s.vehicles[250], 0
        local send = tractor.transmitModData
        tractor.transmitModData = function(self) sent = sent + 1; return send(self) end
        w:run(5000)
        expect(s.WS.jobs[247] == nil, "traction jamais close (id " .. after .. ")")
        expect(s.W.hooked(tractor) == nil and not s.W.pulling(tractor), "câble encore noté sur l'épave disparue (id " .. after .. ")")
        expect(sent <= 3, "données du tracteur envoyées " .. sent .. " fois (id " .. after .. ")")
    end
end)

case("zone déchargée en pleine traction, puis revenue avec les mêmes numéros (0.7.2) : le treuil est libre", function()
  for _, gone in ipairs({ { 250, 247 }, { 250 } }) do      -- les deux, ou le tracteur seul (l'épave est dans la zone d'à côté)
    local w = scene("dedie")
    local sv, g = w.server, w.clients.bob
    local p = g:player("bob")
    g.WC.onHook(p, g.vehicles[247])
    w:run(12000)
    g.WC.onPull(p, g.vehicles[250])
    for _ = 1, 600 do
        w:step()
        if sv.vehicles[250].md.KV_winchPull then break end
    end
    w:run(1000)
    expect(sv.vehicles[250].md.KV_winchPull == true, "la traction n'a pas commencé")
    w.offline.bob, g.paused, g.queue, g.current = true, true, {}, nil
    w:run(100)                                   -- moins d'un contrôle du serveur (0,5 s)
    local back = {}
    for _, id in ipairs(gone) do
        local v, spec = sv.vehicles[id], deepcopy(w.specs[id])
        spec.x, spec.y = v.x, v.y
        table.insert(back, { id = id, spec = spec, md = deepcopy(v.md) })
    end
    for _, b in ipairs(back) do
        for _, game in ipairs(w.games) do
            local v = game.vehicles[b.id]
            v.removed, v.id, game.vehicles[b.id] = true, -1, nil
        end
        w.specs[b.id] = nil
    end
    w:run(5000)
    for _, b in ipairs(back) do
        w:addVehicle(b.spec)
        for _, game in ipairs(w.games) do game.vehicles[b.id].md = deepcopy(b.md) end
    end
    w.offline.bob, g.paused = nil, false
    w:run(3000)
    local t = sv.vehicles[250]
    expect(t.md.KV_winchPull == nil, "le treuil « tourne » toujours, sans traction")
    expect(sv.W.whyNotPull(sv:player("bob"), t) ~= sv.W.MSG.turning, "tirer toujours refusé")
  end
end)

-- Zone déchargée câble accroché, puis revenue. order : à qui va, au retour, l'id de chacun (le jeu redonne les derniers ids
-- rendus d'abord : tous gardés, ou échangés entre l'épave et une voiture garée à côté)
for _, order in ipairs({ { name = "les mêmes numéros", [250] = 250, [247] = 247, [246] = 246 },
                         { name = "les numéros de l'épave et d'une voiture échangés", [250] = 250, [247] = 246, [246] = 247 } }) do
    case("zone déchargée câble accroché, puis revenue avec " .. order.name .. " (0.7.2) : câble décroché, personne tiré", function()
        for _, mode in ipairs({ "solo", "dedie" }) do
            local w = scene(mode)
            local sv = w.server or w.clients.bob
            local g = w.clients.bob
            local other = deepcopy(w.specs[247])
            other.id, other.x = 246, other.x + 4
            w:addVehicle(other)
            hook(w, g, 247)
            expect(sv.W.hooked(sv.vehicles[250]) == 247, mode .. " : préparation, câble pas accroché")
            local back = {}
            for _, id in ipairs({ 250, 247, 246 }) do
                local v, spec = sv.vehicles[id], deepcopy(w.specs[id])
                spec.id, spec.x, spec.y = order[id], v.x, v.y
                table.insert(back, { id = order[id], spec = spec, md = deepcopy(v.md) })
            end
            for _, id in ipairs({ 250, 247, 246 }) do
                for _, game in ipairs(w.games) do
                    local v = game.vehicles[id]
                    v.removed, v.id, game.vehicles[id] = true, -1, nil
                end
                w.specs[id] = nil
            end
            w:run(3000)
            for _, b in ipairs(back) do
                w:addVehicle(b.spec)
                for _, game in ipairs(w.games) do game.vehicles[b.id].md = deepcopy(b.md) end
            end
            w:run(2000)
            expect(sv.W.hooked(sv.vehicles[250]) == nil, mode .. " : câble gardé, sur le véhicule "
                .. tostring(sv.W.hooked(sv.vehicles[250])))
        end
    end)
end

case("un second « Accrocher » arrivé pendant la traction (0.7.2) : refusé, la traction continue", function()
    local w, g, s = scene("mp")
    hook(w, g, 247); goControls(w, g)
    g.WC.pullClass(); g.WC.onPull(g:player("bob"), g.vehicles[250])
    w:run(1500)
    expect(s.W.pulling(s.vehicles[250]), "préparation : pas de traction en cours")
    local hx, hy = s.W.hookPos(s.vehicles[247], "trailerfront")
    w.bodies.alice.x, w.bodies.alice.y = hx, hy
    s:fire("OnClientCommand", s.W.MODULE, s.W.CMD.hook, s:player("alice"), { target = 247 })
    expect(s.W.pulling(s.vehicles[250]) and s.WS.jobs[247] ~= nil, "la traction a perdu sa marque")
    s:fire("OnClientCommand", s.W.MODULE, s.W.CMD.unhook, s:player("alice"), { tractor = 250 })
    expect(s.W.hooked(s.vehicles[250]) == 247, "décroché en pleine traction")
end)

case("un véhicule déjà tenu par un autre tracteur (0.7.5) : un seul câble", function()
    local other = deepcopy(TRACTOR)
    other.id, other.x = 251, TRACTOR.x - 4
    local w, g, s = scene("mp", { other })
    local W = s.W
    local first = s.W.tractorFor(s.vehicles[247])
    hook(w, g, 247)
    expect(W.hooked(first) == 247, "préparation : pas accroché")
    local px, py = W.hookPos(s.vehicles[247], "trailerfront")
    w.bodies.alice.x, w.bodies.alice.y = px, py
    expect(W.whyNotHook(s:player("alice"), s.vehicles[247]) == nil, "le même tracteur, par l'autre bout : refusé")
    -- le tracteur qui le tient vient d'être attelé à sa remorque : le treuil de l'autre était proposé à sa place
    first.towing = s.vehicles[249]
    expect(W.tractorFor(s.vehicles[247]) ~= first, "préparation : le même tracteur")
    local hx, hy = W.hookPos(s.vehicles[247], "trailerfront")
    w.bodies.alice.x, w.bodies.alice.y = hx, hy
    s:fire("OnClientCommand", W.MODULE, W.CMD.hook, s:player("alice"), { target = 247 })
    local n = 0
    for _, t in ipairs(W.tractors()) do if W.hooked(t) == 247 then n = n + 1 end end
    expect(n == 1, "câbles accrochés : " .. n)
    expect(W.whyNotHook(s:player("alice"), s.vehicles[247]) == W.MSG.towed, "refus : "
        .. tostring(W.whyNotHook(s:player("alice"), s.vehicles[247])))
end)

case("options du serveur : épave brûlée, voiture, remorque ; refus dit ; en solo, rien d'interdit", function()
    local w, g, s = scene("mp")
    local W = g.W
    expect(W.towingOption(g.vehicles[247]) == "DisableBurntTowing", "épave brûlée")
    expect(W.towingOption(g.vehicles[249]) == "DisableTrailerTowing", "remorque")
    w.options.DisableBurntTowing = true
    w.bodies.bob.x, w.bodies.bob.y = 7640, 10812.5
    hook(w, g, 247)
    expect(s.vehicles[250].md[W.KEY.target] == nil, "le serveur n'accroche pas")
    expect(g.halos[#g.halos] == TEXTS[W.MSG.forbidden], "message : " .. tostring(g.halos[#g.halos]))
    -- le serveur seul (un joueur qui n'a pas les options) : refus du serveur
    expect(s.W.whyNotHook(s:player("bob"), s.vehicles[247]) == W.MSG.forbidden, "le serveur refuse aussi")
    -- accroché avant l'option : la traction est refusée
    w.options.DisableBurntTowing = nil
    hook(w, g, 247)
    expect(s.vehicles[250].md[W.KEY.target] == 247, "sans l'option : accroché")
    w.options.DisableBurntTowing = true
    local x0 = pos(s, 247)
    pull(w, g)
    expect(pos(s, 247) == x0 and g.halos[#g.halos] == TEXTS[W.MSG.forbidden], "traction refusée")
    -- une voiture : DisableVehicleTowing ; l'épave reste permise
    local car = { id = 262, script = "Base.CarNormal", x = 7648, y = 10808, fx = 1, fy = 0, width = 1.8, length = 4.5 }
    local w2, g2, s2 = scene("mp", { car })
    w2.options.DisableVehicleTowing = true
    expect(s2.W.whyNotTarget(s2.vehicles[262]) == W.MSG.forbidden, "voiture interdite")
    expect(s2.W.whyNotTarget(s2.vehicles[247]) == nil, "épave permise")
    -- solo : les options ne comptent pas
    local w3, g3 = scene("solo")
    w3.options.DisableBurntTowing = true
    hook(w3, g3, 247)
    expect(g3.vehicles[250].md[W.KEY.target] == 247, "solo : accroché malgré l'option")
end)

case("chemin impossible jusqu'au bout du véhicule ou aux commandes : le texte, rien d'envoyé", function()
    local w, g, s = scene("mp")
    local W = g.W
    w.noPath = true
    g.WC.onHook(g:player("bob"), g.vehicles[247])
    w:waitIdle(g, 2000)
    w:run(300)
    expect(g.halos[#g.halos] == TEXTS[W.MSG.noWayHook], "message : " .. tostring(g.halos[#g.halos]))
    expect(s.vehicles[250].md[W.KEY.target] == nil, "rien d'accroché")
    w.noPath = nil
    hook(w, g, 247)
    w.noPath = true
    g.WC.onPull(g:player("bob"), g.vehicles[250])
    w:waitIdle(g, 2000)
    w:run(300)
    expect(g.halos[#g.halos] == TEXTS[W.MSG.noWayControls], "message : " .. tostring(g.halos[#g.halos]))
    expect(s.WS.jobs[247] == nil, "aucune traction")
    g.WC.onUnhook(g:player("bob"), g.vehicles[250], nil, nil)
    w:waitIdle(g, 2000)
    expect(g.halos[#g.halos] == TEXTS[W.MSG.noWayControls], "décrocher aux commandes : le même texte")
    expect(s.vehicles[250].md[W.KEY.target] == 247, "toujours accroché")
end)

case("Kahlua : aucun opérateur % dans le code du treuil ; phase des torons petite, reste juste", function()
    -- au banc (17/12/2026), « phase % step » avec une phase tirée de l'horloge a figé le jeu au début d'une traction :
    -- le % de Kahlua ne vaut pas celui de Lua pour un très grand nombre ; le banc hors jeu (Lua 5.x) ne le voit pas
    for key, src in pairs({ shared = SRC.shared, server = SRC.server, client = SRC.client }) do
        local n = 0
        for line in (src .. "\n"):gmatch("(.-)\n") do
            n = n + 1
            local code = line:gsub("%-%-.*$", ""):gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
            expect(not code:find("%%"), key .. ", ligne " .. n .. " : opérateur % (" .. line .. ")")
        end
    end
    local w, g = scene("solo")
    local WC = g.WC
    expect(near(WC.rest(10.5, 3.5), 0, 1e-9) and near(WC.rest(11, 3.5), 0.5, 1e-9), "reste juste")
    expect(near(WC.rest(-1, 3.5), 2.5, 1e-9), "reste d'un nombre négatif : positif")
    w.t = 1797526210000      -- l'horloge du jeu, en ms
    hook(w, g, 247)
    local c = WC.cables[250]
    c.pulling = true
    g.segs = {}
    WC.draw()
    local strands = 0
    for _, l in ipairs(g.segs) do if l.alpha == 0.45 then strands = strands + 1 end end
    g.segs = nil
    expect(strands > 10 and strands < 2000, "torons dessinés avec l'horloge du jeu : " .. strands)
end)

case("câble en écran partagé (0.7.2) : chaque joueur le voit sur sa part de l'écran, sans déborder sur l'autre", function()
    local w, g = scene("solo")
    local WC, env = g.WC, g.env
    hook(w, g, 247)
    local bob = g:player("bob")
    local seen = strict({ getX = function() return bob:getX() end, getY = function() return bob:getY() end,
                          getPlayerNum = function() return 1 end }, "IsoPlayer 2")
    -- deux parts de 1000 de large ; la caméra du deuxième joueur est décalée d'autant, comme isoToScreenX du jeu
    local x0
    env.isoToScreenX = function(n, x) return (x0 and (x * 10 - x0) or 0) + n * 1000 + 500 end
    env.getPlayerScreenLeft = function(n) return n * 1000 end
    env.getPlayerScreenTop = function() return -1e6 end
    env.getPlayerScreenWidth = function() return 1000 end
    env.getPlayerScreenHeight = function() return 2e6 end
    local function frame(players)
        env.getNumActivePlayers = function() return #players end
        env.getSpecificPlayer = function(i) return players[i + 1] end
        g.segs = {}
        WC.draw()
        local left, right = 0, 0
        for _, l in ipairs(g.segs) do
            if l.a[1] <= 1000 and l.b[1] <= 1000 then left = left + 1 else right = right + 1 end
            expect(#players == 1 or (l.a[1] <= 1000) == (l.b[1] <= 1000), "un trait à cheval sur les deux parts")
        end
        g.segs = nil
        return left, right
    end
    x0 = bob:getX() * 10
    local alone = frame({ bob })
    local left, right = frame({ bob, seen })
    expect(alone > 10 and left == alone and right == alone, "les deux parts : " .. left .. " et " .. right .. " traits, seul : " .. alone)
    -- le câble au bord de la part du premier : ce qui dépasse n'est pas dessiné chez le deuxième
    x0 = bob:getX() * 10 - 500
    left, right = frame({ bob, nil })
    local l2 = frame({ bob, seen })
    expect(l2 < left + right, "le bout qui dépasse est coupé (" .. l2 .. " traits sur " .. (left + right) .. ")")
end)

case("câble C (choix du joueur du 17/12) : par le rouleau du châssis ; lâche, il pend ; tendu en traction ; torons qui défilent ; crochet", function()
    local w, g = scene("solo")
    local W, WC, env = g.W, g.WC, g.env
    hook(w, g, 247)
    local c = WC.cables[250]
    expect(c ~= nil and c.v ~= nil, "câble connu du jeu")
    local function frame(pulling)
        c.pulling = pulling
        g.segs = {}
        WC.draw()
        local list = g.segs
        g.segs = nil
        return list
    end
    local function at(p, x, y) return near(p[1], x, 1e-6) and near(p[2], y, 1e-6) end
    -- à plat (écran = x, y du monde fois 10) : par le rouleau, et le crochet pend sous le point d'attache
    local rx, ry = W.point(g.vehicles[250], W.ROLLER)
    local hx, hy = W.hookPos(g.vehicles[247], c.hookEnd)
    local roller, hookLines = false, 0
    for _, l in ipairs(frame(false)) do
        if l.alpha == 1.0 and (at(l.a, rx * 10, ry * 10) or at(l.b, rx * 10, ry * 10)) then roller = true end
        if l.alpha == 1.0 and at(l.a, hx * 10, hy * 10) and near(l.b[1], hx * 10, 1e-6) and l.b[2] > l.a[2] then
            hookLines = hookLines + 1
        end
    end
    expect(roller, "le câble passe par le rouleau du bout du châssis")
    expect(hookLines == 1, "crochet sous le point d'attache : " .. hookLines)
    -- en hauteur (écran y = étage) : l'acier le plus bas, lâche et tendu
    env.isoToScreenY = function(_, _, _, z) return z end
    local function lowest(list)
        local m = math.huge
        for _, l in ipairs(list) do
            if l.alpha == 1.0 then m = math.min(m, l.a[2], l.b[2]) end
        end
        return m * W.Z_LEVEL
    end
    local slack, taut = lowest(frame(false)), lowest(frame(true))
    expect(slack < taut - 0.15, string.format("lâche, il pend : %.2f m contre %.2f m tendu", slack, taut))
    expect(taut > 0.25, string.format("tendu en traction : %.2f m", taut))
    -- un long câble lâche touche la route
    local pts = WC.strand(0, 0, { 0, 0, 1.25 }, { 12, 0, 0.4 }, math.min(WC.SAG_SLACK * 12, WC.SAG_MAX), 16, false)
    local m = math.huge
    for _, p in ipairs(pts) do m = math.min(m, p[2]) end
    expect(near(m * W.Z_LEVEL, 0.03, 1e-6), "un câble lâche de 12 m touche la route : " .. m * W.Z_LEVEL)
    env.isoToScreenY = function(_, _, y) return y * 10 end
    -- torons : ils défilent en traction, immobiles au repos
    local function firstStrand(list)
        for _, l in ipairs(list) do if l.alpha == 0.45 then return l.a[1], l.a[2] end end
    end
    local ax, ay = firstStrand(frame(true))
    w.t = w.t + 100
    local bx, by = firstStrand(frame(true))
    expect(ax ~= nil and not (near(ax, bx, 1e-9) and near(ay, by, 1e-9)), "les torons défilent en traction")
    ax, ay = firstStrand(frame(false))
    w.t = w.t + 100
    bx, by = firstStrand(frame(false))
    expect(near(ax, bx, 1e-9) and near(ay, by, 1e-9), "torons immobiles au repos")
end)

case("câble d'une autre session : ni dessiné ni entendu chez alice ; un tracteur arrivé avec son câble, sans son", function()
    local far = { id = 260, script = "Base.CarNormal", x = 7600, y = 10812, fx = 1, fy = 0, width = 1.8, length = 4.5 }
    local w, g, s = scene("mp", { far })
    local W = s.W
    local a = w.clients.alice
    -- l'ancien id du câble est maintenant une voiture à 54 cases : ce que le paquet du véhicule apporte
    for _, x in ipairs({ s, a }) do
        x.vehicles[250].md[W.KEY.target], x.vehicles[250].md[W.KEY.hookEnd] = 260, "trailerfront"
    end
    w:run(300)
    expect(a.lines == 0, "câble dessiné vers la voiture à 54 cases")
    expect(#a.sounds == 0, "sons : " .. table.concat(a.sounds, ","))
    w:run(900)
    expect(s.vehicles[250].md[W.KEY.target] == nil, "le serveur le décroche")
    expect(#a.sounds == 0, "son au décrochage : " .. table.concat(a.sounds, ","))
    -- un câble vraisemblable déjà là quand alice voit le tracteur : dessiné, sans son « accroché »
    local w2, g2, s2 = scene("mp")
    local a2 = w2.clients.alice
    a2.vehicles[250].md[W.KEY.target], a2.vehicles[250].md[W.KEY.hookEnd] = 247, "trailerfront"
    w2:run(300)
    expect(a2.lines > 0, "câble vraisemblable dessiné")
    expect(#a2.sounds == 0, "son pour un câble déjà là : " .. table.concat(a2.sounds, ","))
end)

-- ---------------------------------------------------------------- mutations : chaque faute vue doit casser le banc

local MUTATIONS = {
    { "0.7.5 : reste de l'arrondi oublié, le véhicule quitte le câble", "client", "dx + (self.restX or 0), dy + (self.restY or 0)", "dx, dy" },
    { "0.7.5 : reste de l'arrondi compté à l'envers", "client", "local restX, restY = dx - (o:x() - x), dy - (o:z() - z)", "local restX, restY = (o:x() - x) - dx, (o:z() - z) - dy" },
    { "0.7.5 : « tirer » en retard, traction fantôme", "server", "    if args.n ~= nil and WS.over[player:getUsername()] == args.n then return end\n", "" },
    { "0.7.5 : fin inconnue pas retenue", "server", "        WS.over[player:getUsername()] = args.n\n", "" },
    { "0.7.5 : le numéro refuse toutes les tractions suivantes", "server", "WS.over[player:getUsername()] == args.n then return", "WS.over[player:getUsername()] ~= nil then return" },
    { "0.7.5 : la fin d'une autre traction arrête celle-ci", "server", " or job.n ~= args.n then", " then" },
    { "0.7.5 : « fini » sans numéro", "client", "target = self.target:getId(), n = self.sentN, moved", "target = self.target:getId(), moved" },
    { "0.7.2 : épave démontée en pleine traction, jamais close", "server", "WS.jobs[job.id] = nil", "WS.jobs[job.target:getId()] = nil" },
    { "0.7.2 : treuil bloqué après une zone déchargée", "server", "        if W.pulling(t) and not busy[t] then", "        if false then" },
    { "0.7.2 : traction en cours effacée à chaque contrôle", "server", "        if W.pulling(t) and not busy[t] then", "        if W.pulling(t) then" },
    { "0.7.5 : un véhicule tenu par deux tracteurs", "shared", "    if holder ~= nil and holder ~= t then return W.MSG.towed end\n", "" },
    { "0.7.5 : raccrocher au même tracteur refusé", "shared", "    if holder ~= nil and holder ~= t then", "    if holder ~= nil then" },
    { "0.7.2 : second accrochage accepté pendant la traction", "shared", "    if W.pulling(t) then return W.MSG.turning end    --", "    --" },
    { "câble tout droit du treuil au crochet (avant le choix du 17/12, en travers du plateau)", "client",
        "local rx, ry, rh = W.point(c.t, W.ROLLER)", "local rx, ry, rh = wx, wy, wh" },
    { "câble lâche qui ne pend pas", "client",
        "if not c.pulling then sag = math.min(WC.SAG_SLACK * L, WC.SAG_MAX) end", "" },
    { "câble qui pend même en traction", "client",
        "if not c.pulling then sag = math.min(WC.SAG_SLACK * L, WC.SAG_MAX) end",
        "sag = math.min(WC.SAG_SLACK * L, WC.SAG_MAX)" },
    { "torons figés pendant la traction", "client",
        "if c.pulling then phase = WC.rest(now(), WC.STRAND_PERIOD_MS) / 1000 * WC.STRAND_SPEED * k end", "" },
    { "« phase % step » sur l'horloge (banc du 17/12 : le jeu figé au début de la traction)", "client",
        "local s = step - WC.rest(phase, step)", "local s = step - (phase % step)" },
    { "écran partagé : le câble pour le premier joueur seulement", "client",
        "    for i = 0, getNumActivePlayers() - 1 do\n        local player = getSpecificPlayer(i)\n        if player ~= nil then\n            WC.view",
        "    for i = 0, 0 do\n        local player = getSpecificPlayer(i)\n        if player ~= nil then\n            WC.view" },
    { "écran partagé : le câble déborde sur l'autre part", "client",
        "if v ~= nil and (outside(v, a) or outside(v, b)) then return end", "" },
    { "pas de crochet au bout du câble", "client",
        "WC.hook(r, isoToScreenX(n, hx, hy, z), isoToScreenY(n, hx, hy, z), k)", "" },
    { "le câble lâche reste en l'air (pas de butée au sol)", "client",
        "if h < 0.03 then h = 0.03 end", "" },
    { "retirer tout de suite : refusé « tourne déjà » (essai du joueur du 17/12)", "server",
        'if old.endAt ~= nil and old.player == player and old.result ~= "stalled" then', "if false then" },
    { "retirer tout de suite : un autre joueur prend la traction d'avant", "server",
        'if old.endAt ~= nil and old.player == player and old.result ~= "stalled" then',
        'if old.endAt ~= nil and old.result ~= "stalled" then' },
    { "arrêt à 4 cases du treuil (essai du joueur du 17/12 : par l'arrière, « bute » contre le tracteur)", "shared",
        "W.CLOSE = 6.0 ", "W.CLOSE = 4.0 " },
    { "W.step rend la raison en 2e valeur (vu au banc : « stopped » au lieu de « pulled »)", "shared",
        'return nil, nil, "pulled"', 'return nil, "pulled"' },
    { "le serveur reprend le véhicule tout de suite (0,09 case d'écart au banc)", "server",
        "    if job.endAt ~= nil then return end\n", "    if true then WS.close(job, args.result) return end\n" },
    { "le jeu du joueur ne renvoie plus sa position finale", "client",
        "if isClient() and self.go then WC.settle[self.target:getId()] = now() + W.SETTLE_MS end", "" },
    { "getVehicles lu comme une liste (vu par le lint de pz-modkit)", "shared",
        "    local it = getCell():getVehicles():iterator()\n    while it:hasNext() do\n        local v = it:next()\n",
        "    local list = getCell():getVehicles()\n    for i = 0, list:size() - 1 do\n        local v = list:get(i)\n" },
    { "les autres véhicules ne sont plus des obstacles", "client",
        "if other ~= nil and other ~= v then return true end", "" },
    { "plus de mur", "client", "if sq == nil or sq:isSolid() or", "if sq == nil or" },
    { "0.7.5 : un seul point sur trois mètres de bord", "shared", "W.EDGE_STEP = 0.45", "W.EDGE_STEP = 3" },
    { "0.7.5 : seul le côté bien en face compte (défaut d'avant)", "shared", "W.EDGE_ADV = 0.05", "W.EDGE_ADV = 0.6" },
    { "0.7.5 : un flanc parallèle à la traction compte", "shared", "W.EDGE_ADV = 0.05", "W.EDGE_ADV = -0.1" },
    { "0.7.5 : les flancs regardés comme le bord de tête", "shared", "ox * ux + oy * uy < best - 0.3 }", "false }" },
    { "0.7.5 : une case déjà sous l'épave la retient", "client", "or not under[sq] then", "or true then" },
    { "0.7.5 : plus d'arbre sur un flanc", "client", "closer(ax, ay, sq:getX() + 0.5, sq:getY() + 0.5, W.TRUNK)", "false" },
    { "0.7.5 : plus de personne sur un flanc", "client", "closer(ax, ay, o:getX(), o:getY(), W.BODY)", "false" },
    { "plus de mur entre deux cases", "client", "if from ~= nil and from ~= sq and from:isBlockedTo(sq) then return true end", "" },
    { "moteur pas demandé", "shared", "if not tractor:isEngineRunning() then return W.MSG.engine end\n", "\n" },
    { "0.7.5 : la traction continue moteur arrêté", "shared", "    if not tractor:isEngineRunning() then return W.MSG.engine end       -- 0.7.5", "    --" },
    { "0.7.2 : câble passé à la voiture qui reprend l'id", "server", "local drop = v == nil or WS.hooks[t:getId()] ~= v",
        "local drop = v == nil or WS.hooks[t:getId()] == nil" },
    { "câble d'avant le démarrage gardé", "server", "local drop = v == nil or WS.hooks[t:getId()] ~= v",
        "local drop = v == nil" },
    { "n'importe quel joueur finit la traction", "server", "if job == nil or job.player ~= player or job.n ~= args.n then",
        "if job == nil then" },
    { "tracteur attelé : on tire quand même", "shared", "    if W.hitched(tractor) then return W.MSG.hitched end\n", "" },
    { "tracteur attelé : son treuil est choisi quand même", "shared", "            if W.hitched(t) then\n",
        "            if false then\n" },
    { "W.hitched toujours faux", "shared", "return tractor ~= nil and tractor:getVehicleTowing() ~= nil",
        "return false" },
    { "menu : plus de tranche quand le seul tracteur est attelé", "client",
        "if (t ~= nil or why == W.MSG.hitched) and", "if t ~= nil and" },
    { "attelé pendant la traction : elle continue", "shared",
        "    if W.hitched(tractor) then return W.MSG.hitched end\n    if W.occupied(target)", "    if W.occupied(target)" },
    { "arrêtée en chemin : pas de message", "client", "if key == nil and not self.refused then key = self.stopWhy end", "" },
    { "refus du serveur dit deux fois", "client", "if key == nil and not self.refused then", "if key == nil then" },
    { "pas d'une image fixe : le véhicule va trop vite (1,2 case/s en hébergé au banc)", "client",
        "local dt = (t - self.goMs) / 1000 - self.moved / W.SPEED", "local dt = 0.016" },
    { "chemin compté par les pas demandés (ici le réel / 1,15 ; 5,77 cases au banc)", "client",
        "self.moved = W.dist(self.hx0, self.hy0, hx, hy)\n", "self.moved = W.dist(self.hx0, self.hy0, hx, hy) / 1.15\n" },
    { "quelqu'un monte dans l'épave : la traction continue", "shared",
        "    if W.occupied(target) then return W.MSG.occupied end\n    if W.speed(tractor)", "    if W.speed(tractor)" },
    { "le tracteur roule : la traction continue", "shared",
        "    if W.speed(tractor) >= W.STILL_KMH then return W.MSG.moving end\n    if not tractor:isEngineRunning() then return W.MSG.engine end       -- 0.7.5 : panne d'essence, contact coupé\n    local cx, cy = W.controls(tractor)\n    if W.dist(chr:getX(), chr:getY(), cx, cy) > W.MENU_REACH",
        "    local cx, cy = W.controls(tractor)\n    if W.dist(chr:getX(), chr:getY(), cx, cy) > W.MENU_REACH" },
    { "bob parti des commandes : la traction continue", "shared",
        "if W.dist(chr:getX(), chr:getY(), cx, cy) > W.MENU_REACH then return W.MSG.far end", "" },
    { "0.7.2 pause du solo comptée dans la traction (jeu)", "client", "if gap > W.PAUSE_MS then", "if false then" },
    { "0.7.2 pause du solo comptée dans la traction (serveur)", "server", "if gap > W.PAUSE_MS then", "if false then" },
    { "action sans fin quand le véhicule n'avance plus", "client", "elseif t - self.progMs > W.STALL_MS then",
        "elseif false then" },
    { "le serveur reprend l'épave à celui qui la conduit", "server", " and target:getDriver() == nil then", " then" },
    { "appel d'autorité sans pcall (joueur parti : treuil bloqué)", "server",
        "local ok, err = pcall(function() target:authorizationServerOnSeat(job.player, false) end)",
        "target:authorizationServerOnSeat(job.player, false)\n        local ok, err = true, nil" },
    { "treuil arrêté après l'appel d'autorité", "server",
        "    if not W.gone(job.tractor) then\n        job.tractor:getModData()[W.KEY.pulling] = nil\n        WS.save(job.tractor)\n    end\n    local target = job.target\n    if isServer() and not W.gone(target) and target:getDriver() == nil then\n        local ok, err = pcall(function() target:authorizationServerOnSeat(job.player, false) end)\n        if not ok then log(\"giving \" .. tostring(target:getId()) .. \" back failed: \" .. tostring(err)) end\n    end\n",
        "    local target = job.target\n    if isServer() and not W.gone(target) and target:getDriver() == nil then\n        target:authorizationServerOnSeat(job.player, false)\n    end\n    if not W.gone(job.tractor) then\n        job.tractor:getModData()[W.KEY.pulling] = nil\n        WS.save(job.tractor)\n    end\n" },
    { "joueur déconnecté : le serveur attend 20 s", "server", "elseif not WS.online(job.player) then", "elseif false then" },
    { "le serveur ne regarde pas qui s'assoit", "server", "        elseif W.occupied(job.target) then\n            WS.stopEarly",
        "        elseif false then\n            WS.stopEarly" },
    { "clôture du serveur : le joueur qui tire n'est pas prévenu (banc du 17/12)", "server",
        "    WS.tell(job.player, key)\n", "" },
    { "clôture du serveur : véhicule repris tout de suite (0,1 case d'écart chez bob au banc du 17/12)", "server",
        "    job.endAt = now + W.RELEASE_MS\n    job.result = why\n", "    job.result = why\n    WS.close(job, why)\n" },
    { "clôture du serveur : le treuil tourne encore 1 s", "server",
        "    job.result = why\n    if not W.gone(job.tractor) then\n        job.tractor:getModData()[W.KEY.pulling] = nil\n        WS.save(job.tractor)\n    end\n",
        "    job.result = why\n" },
    { "le même message du treuil dit deux fois de suite", "client",
        "    if last ~= nil and t - last < WC.SAY_GAP_MS then return end\n", "" },
    { "options du serveur ignorées", "shared", "    if W.forbidden(v) then return W.MSG.forbidden end\n", "" },
    { "options du serveur lues en solo", "shared", "    if not isClient() and not isServer() then return false end\n    local options", "    local options" },
    { "chemin impossible : sans un mot", "client", "    a:setOnFail(WC.halo, playerObj, failKey)\n", "" },
    { "arrêtée pendant que le personnage se tourne : sans un mot", "client",
        "            WC.halo(self.character, self.stopWhy)    -- arrêtée pendant que le personnage se tournait\n", "" },
    { "câble d'une autre session dessiné", "client",
        "        if v ~= nil and not W.cableOk(tr, v, hookEnd) then v = nil end     -- câble d'une autre session\n", "" },
    { "son « accroché » pour un câble déjà là", "client", "if hx ~= nil and WC.known[id] then", "if hx ~= nil then" },
    { "véhicule plus tenu par ce jeu : la traction continue chez lui (4 cases d'écart au banc du 17/12)", "client",
        "    if not isClient() then return true end\n    local d = v:getAuthorizationDescription()", "    if true then return true end\n    local d = v:getAuthorizationDescription()" },
    { "« n'avance plus » : le serveur ne renvoie pas sa position (0,09 case d'écart chez bob)", "server",
        "    if isServer() and why == \"stalled\" and", "    if false and why == \"stalled\" and" },
    { "sons envoyés aux autres joueurs", "client", "getWorld():getFreeEmitter(x, y, z):playSoundImpl(name, false, nil)",
        "getWorld():getFreeEmitter(x, y, z):playSound(name)" },
    { "véhicule jamais confié : la traction attend sans fin", "client", "elseif self.held or t - self.goAt > W.HOLD_WAIT_MS then", "elseif self.held then" },
}

-- ---------------------------------------------------------------- lancement

local function loadTexts()
    local txt = readAll(MEDIA .. "/lua/shared/Translate/FR/IG_UI.json")
    for k, v in txt:gmatch('"([%w_]+)"%s*:%s*"(.-)"') do TEXTS[k] = v end
end

local function runAll(quiet)
    local fails, names = 0, {}
    for i, c in ipairs(CASES) do
        local ok, err = pcall(c.fn)
        if ok then
            if not quiet then print("  ok  " .. c.name) end
        else
            fails = fails + 1
            table.insert(names, tostring(i))
            if not quiet then print("ÉCHEC : " .. c.name .. " : " .. tostring(err)) end
        end
    end
    return fails, table.concat(names, ",")
end

loadTexts()
local fails = runAll(false)
if fails > 0 then
    print("test_treuil : " .. fails .. " échec(s)")
    os.exit(1)
end
if WANT_MUT then
    local caught = 0
    local mine = {}
    for i, m in ipairs(MUTATIONS) do if i % PARTS == PART % PARTS then table.insert(mine, m) end end
    for _, m in ipairs(mine) do
        local name, file, from, to = m[1], m[2], m[3], m[4]
        local src = ORIG[file]
        local a, b = src:find(from, 1, true)
        if not a then
            print("MUTATION introuvable : " .. name)
            os.exit(1)
        end
        SRC = {}
        for k, v in pairs(ORIG) do SRC[k] = v end
        SRC[file] = src:sub(1, a - 1) .. to .. src:sub(b + 1)
        local f, names = runAll(true)
        if f > 0 then
            caught = caught + 1
            print("  attrapée (cas " .. names .. ") : " .. name)
        else
            print("NON ATTRAPÉE : " .. name)
        end
    end
    SRC = ORIG
    print(string.format("test_treuil : %d mutation(s) attrapée(s) sur %d", caught, #mine))
    if caught < #mine then os.exit(1) end
end
print("test_treuil : " .. #CASES .. " cas OK")
