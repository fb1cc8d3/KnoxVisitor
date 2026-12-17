-- Banc hors jeu du capot et des portières du tracteur M1070 vus par les autres joueurs (Knox Visitor 0.6.1) :
--   client/KnoxVisitor/KV_ConvoyDoorsClient.lua  guetteur, enveloppe des deux actions du jeu ;
--   client/KnoxVisitor/KV_ConvoyAxle.lua         la boucle qui l'appelle.
--
-- Plusieurs « jeux » tournent ensemble, chacun avec son Lua et ses faux objets STRICTS (une méthode ou une globale
-- absente plante avec son nom), d'après le jeu 42.23 (lua_api de pz-modkit, media/lua du jeu) :
--   - chaque jeu a son tracteur (même id) ; l'état des portes est tenu par le « serveur » du banc et recopié dans
--     chaque jeu (transmitPartDoor) ;
--   - les deux actions du jeu sont imitées comme shared/Vehicles/TimedActions/ISOpenVehicleDoor.lua et
--     ISCloseVehicleDoor.lua : start() joue « Open » ou « Close » dans ce jeu seulement ; complete() se fait sur le
--     serveur (ici : le banc change l'état puis l'envoie) ;
--   - playPartAnim note chaque animation jouée, par jeu et par pièce.
-- Kahlua : ni next, ni math.huge, ni goto, ni // dans le Lua du mod.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_portes.lua [dossier media du mod]               tous les cas
--   lua dev/test_portes.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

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
    doors = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyDoorsClient.lua",
    axle = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyAxle.lua",
}
local ORIG = {}
for k, p in pairs(FILES) do ORIG[k] = readAll(p) end
local SRC = ORIG

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. "." .. tostring(k) .. " n'existe pas", 2) end })
end

-- ------------------------------------------------------------------ le monde du banc
local PARTS = { "EngineDoor", "DoorFrontLeft", "DoorFrontRight" }
local W          -- { now, games = {}, door = { [pièce] = ouvert }, item = { [pièce] = vrai } }

local function newWorld()
    W = { now = 1000, games = {}, door = {}, item = {} }
    for _, p in ipairs(PARTS) do W.door[p] = false; W.item[p] = true end
end

-- un jeu : son Lua (env), son tracteur, ses animations jouées
local function newGame(name, opts)
    opts = opts or {}
    local g = { name = name, anims = {}, prints = {}, door = {}, item = {} }
    for _, p in ipairs(PARTS) do g.door[p] = W.door[p]; g.item[p] = W.item[p] end
    local v
    local parts = {}
    for _, p in ipairs(PARTS) do
        if not (opts.missing == p) then
            local door = strict("VehicleDoor", { isOpen = function() return g.door[p] end })
            parts[p] = strict("VehiclePart", {
                getId = function() return p end,
                getDoor = function() return door end,
                getInventoryItem = function() return g.item[p] and {} or nil end,
            })
        end
    end
    v = strict("BaseVehicle", {
        getId = function() return 244 end,
        getScriptName = function() return "Base.KV_ArmyTractor" end,
        getPartById = function(_, id) return parts[id] end,
        playPartAnim = function(_, part, id)
            if g.animFails then error("animation refusée") end
            table.insert(g.anims, part:getId() .. " " .. id)
        end,
        -- pour la boucle des essieux (A.update est remplacée : elle n'est pas l'objet de ce banc)
        isRemovedFromWorld = function() return false end,
    })
    g.v, g.parts = v, parts
    local ticks = {}
    local env = setmetatable({}, { __index = function(_, k)
        if k == "KnoxVisitor" then return nil end            -- « KnoxVisitor = KnoxVisitor or {} » : lu avant d'exister
        error("globale absente : " .. tostring(k), 2)
    end })
    for k, val in pairs({
        print = function(s) table.insert(g.prints, tostring(s)) end,
        pairs = pairs, ipairs = ipairs, tostring = tostring, type = type, pcall = pcall, table = table, math = math,
        string = string, error = error, setmetatable = setmetatable,
        getTimestampMs = function() return W.now end,
        getCell = function()
            return { getVehicles = function()
                local done = false
                return { iterator = function()
                    return { hasNext = function() return not done end, next = function() done = true; return v end }
                end }
            end }
        end,
        Events = { OnGameStart = { Add = function() end }, OnTick = { Add = function(f) table.insert(ticks, f) end } },
    }) do rawset(env, k, val) end
    -- les deux actions du jeu, imitées (start seulement : complete se fait sur le serveur)
    local function action(animId)
        local cls = {}
        cls.start = function(self) self.vehicle:playPartAnim(self.part, animId) end
        cls.new = function(_, chr, vehicle, part) return setmetatable({ vehicle = vehicle, part = part }, { __index = cls }) end
        return cls
    end
    rawset(env, "ISOpenVehicleDoor", action("Open"))
    rawset(env, "ISCloseVehicleDoor", action("Close"))
    local function run(key)
        local chunk = assert(load(SRC[key], "@" .. FILES[key], "t", env))
        chunk()
    end
    if opts.axle then
        run("axle")
        env.KnoxVisitor.ConvoyAxle.update = function() end
    end
    run("doors")
    g.env, g.ticks = env, ticks
    g.DV = env.KnoxVisitor.ConvoyDoorsClient
    table.insert(W.games, g)
    return g
end

-- un contrôle du guetteur dans ce jeu
local function look(g)
    g.DV.tick({ { v = g.v } }, W.now)
end

local function lookAll()
    for _, gg in ipairs(W.games) do look(gg) end
end

-- l'action du jeu dans le jeu g : start (animation chez lui), puis le serveur change l'état et l'envoie à tous
local function act(g, partId, open, delayMs)
    local cls = open and g.env.ISOpenVehicleDoor or g.env.ISCloseVehicleDoor
    cls:new(nil, g.v, g.parts[partId]):start()
    W.now = W.now + (delayMs or 600)
    W.door[partId] = open
    for _, gg in ipairs(W.games) do gg.door[partId] = open end
end

local function count(g, what)
    local n = 0
    for _, a in ipairs(g.anims) do if a == what then n = n + 1 end end
    return n
end

-- ------------------------------------------------------------------ les cas
case("1 choix : rien à la première vue, rien sans changement, rien si ce jeu l'a déjà joué", function()
    newWorld()
    local DV = newGame("x").DV
    expect(DV.choose(nil, true, false) == nil, "première vue : rien")
    expect(DV.choose(nil, false, false) == nil, "première vue fermée : rien")
    expect(DV.choose(false, false, false) == nil, "pas de changement : rien")
    expect(DV.choose(false, true, false) == "Open", "ouverture : Open")
    expect(DV.choose(true, false, false) == "Close", "fermeture : Close")
    expect(DV.choose(false, true, true) == nil, "déjà jouée ici : rien")
end)

case("2 bob ouvre le capot : une animation chez bob, une chez alice", function()
    newWorld()
    local bob, alice = newGame("bob"), newGame("alice")
    lookAll()
    act(bob, "EngineDoor", true)
    lookAll(); lookAll()
    expect(count(bob, "EngineDoor Open") == 1, "bob : " .. table.concat(bob.anims, ", "))
    expect(#bob.anims == 1, "bob : rien d'autre que son geste")
    expect(count(alice, "EngineDoor Open") == 1, "alice : " .. table.concat(alice.anims, ", "))
    expect(#alice.anims == 1, "alice : une seule animation")
end)

case("3 première vue d'un capot déjà ouvert : rien (le jeu pose le modèle)", function()
    newWorld()
    W.door.EngineDoor = true
    local alice = newGame("alice")
    lookAll(); lookAll()
    expect(#alice.anims == 0, "alice : " .. table.concat(alice.anims, ", "))
end)

case("4 alice referme la portière gauche : bob la voit se fermer, une fois", function()
    newWorld()
    W.door.DoorFrontLeft = true
    local bob, alice = newGame("bob"), newGame("alice")
    lookAll()
    act(alice, "DoorFrontLeft", false)
    lookAll(); lookAll()
    expect(count(bob, "DoorFrontLeft Close") == 1 and #bob.anims == 1, "bob : " .. table.concat(bob.anims, ", "))
    expect(count(alice, "DoorFrontLeft Close") == 1 and #alice.anims == 1, "alice : " .. table.concat(alice.anims, ", "))
end)

case("5 solo : une seule animation, l'ouverture puis la fermeture", function()
    newWorld()
    local solo = newGame("solo")
    look(solo)
    act(solo, "EngineDoor", true)
    look(solo)
    act(solo, "EngineDoor", false)
    look(solo); look(solo)
    expect(table.concat(solo.anims, ", ") == "EngineDoor Open, EngineDoor Close", "solo : " .. table.concat(solo.anims, ", "))
end)

case("6 capot démonté puis remonté ouvert : rien (le jeu refait le modèle et sa pose)", function()
    newWorld()
    local bob, alice = newGame("bob"), newGame("alice")
    lookAll()
    for _, g in ipairs(W.games) do g.item.EngineDoor = false end
    lookAll()
    for _, g in ipairs(W.games) do g.door.EngineDoor = true end    -- l'état change pendant que la pièce est démontée
    lookAll()
    for _, g in ipairs(W.games) do g.item.EngineDoor = true end
    lookAll(); lookAll()
    expect(#alice.anims == 0 and #bob.anims == 0, "alice : " .. table.concat(alice.anims, ", "))
end)

case("7 geste trop ancien (plus de 15 s) : l'animation est rejouée à l'arrivée de l'état", function()
    newWorld()
    local bob = newGame("bob")
    look(bob)
    act(bob, "EngineDoor", true, 16000)
    look(bob)
    expect(count(bob, "EngineDoor Open") == 2, "bob : " .. table.concat(bob.anims, ", "))
end)

case("8 geste dans l'autre sens : l'état reçu l'emporte", function()
    newWorld()
    W.door.EngineDoor = true
    local bob = newGame("bob")
    look(bob)
    -- bob commence à fermer (animation chez lui), mais c'est une ouverture... non : un autre joueur ouvre la portière
    -- pendant que bob ferme le capot ; puis l'état du capot change dans l'autre sens que la note de bob
    bob.env.ISCloseVehicleDoor:new(nil, bob.v, bob.parts.EngineDoor):start()
    W.now = W.now + 500
    bob.door.EngineDoor = false
    look(bob)
    expect(count(bob, "EngineDoor Close") == 1, "fermeture notée : jouée une fois")
    bob.env.ISCloseVehicleDoor:new(nil, bob.v, bob.parts.EngineDoor):start()   -- note « fermer »
    W.now = W.now + 500
    bob.door.EngineDoor = true                                                  -- un autre joueur l'a rouvert
    look(bob)
    expect(count(bob, "EngineDoor Open") == 1, "réouverture par un autre : jouée ; " .. table.concat(bob.anims, ", "))
end)

case("9 pièce absente : le tracteur est laissé tel quel, une ligne, rien ne casse", function()
    newWorld()
    local g = newGame("vieux", { missing = "EngineDoor" })
    look(g); look(g)
    expect(#g.anims == 0, "aucune animation")
    expect(#g.prints == 1 and g.prints[1]:find("no door EngineDoor", 1, true), "une ligne : " .. table.concat(g.prints, " | "))
end)

case("10 animation refusée par le jeu : une ligne, plus d'essai", function()
    newWorld()
    local bob, alice = newGame("bob"), newGame("alice")
    lookAll()
    alice.animFails = true
    act(bob, "EngineDoor", true)
    lookAll()
    act(bob, "EngineDoor", false)
    lookAll()
    expect(#alice.prints == 1 and alice.prints[1]:find("playPartAnim EngineDoor Open failed", 1, true),
        "une ligne : " .. table.concat(alice.prints, " | "))
end)

case("11 la boucle des essieux appelle le guetteur", function()
    newWorld()
    local bob, alice = newGame("bob", { axle = true }), newGame("alice", { axle = true })
    local function frames(n)
        for _ = 1, n do
            for _, g in ipairs(W.games) do for _, f in ipairs(g.ticks) do f() end end
            W.now = W.now + 16
        end
    end
    frames(30)
    act(bob, "EngineDoor", true)
    frames(30)
    expect(count(alice, "EngineDoor Open") == 1, "alice : " .. table.concat(alice.anims, ", "))
    expect(count(bob, "EngineDoor Open") == 1 and #bob.anims == 1, "bob : " .. table.concat(bob.anims, ", "))
end)

case("12 enveloppe posée une fois (Lua rechargé) : toujours une seule animation", function()
    newWorld()
    local bob, alice = newGame("bob"), newGame("alice")
    local first = bob.env.ISOpenVehicleDoor.start
    bob.DV.install(); bob.DV.install()
    expect(bob.env.ISOpenVehicleDoor.start == first, "l'action du jeu enveloppée une deuxième fois")
    lookAll()
    act(bob, "EngineDoor", true)
    lookAll()
    expect(#bob.anims == 1 and #alice.anims == 1, "bob : " .. table.concat(bob.anims, ", "))
end)

case("13 Kahlua : ni next, ni math.huge, ni goto, ni //", function()
    local s = SRC.doors:gsub("%-%-[^\n]*", "")
    expect(not s:find("%f[%w_]next%s*%("), "next")
    expect(not s:find("math%.huge"), "math.huge")
    expect(not s:find("%f[%w_]goto%f[^%w_]"), "goto")
    expect(not s:find("//", 1, true), "//")
end)

-- ------------------------------------------------------------------ passage
local function runAll(quiet)
    local fails = {}
    for _, c in ipairs(CASES) do
        local ok, err = pcall(c.fn)
        if not ok then table.insert(fails, c.name .. " : " .. tostring(err)) end
        if not quiet then print((ok and "ok    " or "ÉCHEC ") .. c.name .. (ok and "" or ("\n      " .. tostring(err)))) end
    end
    return fails
end

local fails = runAll(false)
print(string.format("%d cas, %d échec(s)", #CASES, #fails))
if #fails > 0 then os.exit(1) end

if WANT_MUT then
    -- chaque version cassée doit faire échouer au moins un cas, et ceux attendus
    local MUTS = {
        { "le geste de ce jeu n'est pas lu", "doors", "if shown == nil or shown == open or mine then return nil end",
          "if shown == nil or shown == open then return nil end", { "2", "4", "5", "11", "12" } },
        { "la première vue joue la pose figée", "doors", "if shown ~= nil and shown ~= open then",
          "if shown == nil then anim = open and \"Opened\" or \"Closed\" elseif shown ~= open then", { "3" } },
        { "pas de limite de temps au geste", "doors", "return m.open == open and now - m.at <= DV.MINE_MS",
          "return m.open == open", { "7" } },
        { "le sens du geste n'est pas comparé", "doors", "return m.open == open and now - m.at <= DV.MINE_MS",
          "return now - m.at <= DV.MINE_MS", { "8" } },
        { "pièce démontée : état gardé", "doors", "st.shown[partId] = nil            -- démontée",
          "st.shown[partId] = st.shown[partId]  -- démontée", { "6" } },
        { "pas de note dans l'enveloppe", "doors", "local ok, err = pcall(DV.noteMine, self.vehicle, self.part, open)",
          "local ok, err = true, nil", { "2", "4", "5" } },
        { "la boucle des essieux n'appelle pas le guetteur", "axle", "if DV ~= nil then DV.tick(A.list, now) end",
          "", { "11" } },
        { "enveloppe posée à chaque install", "doors", "or cls.KV_convoyDoors then return false end",
          "then return false end", { "12" } },
    }
    local bad = 0
    for _, m in ipairs(MUTS) do
        local name, key, from, to, want = m[1], m[2], m[3], m[4], m[5]
        local s, n = ORIG[key]:gsub(from:gsub("[%p]", "%%%0"), (to:gsub("%%", "%%%%")))
        if n ~= 1 then
            print("MUTATION INTROUVABLE : " .. name); bad = bad + 1
        else
            SRC = setmetatable({ [key] = s }, { __index = ORIG })
            local f = runAll(true)
            SRC = ORIG
            local caught = {}
            for _, line in ipairs(f) do caught[line:match("^(%d+)")] = true end
            local missing = {}
            for _, w in ipairs(want) do if not caught[w] then table.insert(missing, w) end end
            local got = {}
            for k, _ in pairs(caught) do table.insert(got, k) end
            table.sort(got, function(a, b) return tonumber(a) < tonumber(b) end)
            if #missing == 0 then
                print("attrapée (cas " .. table.concat(got, ", ") .. ") : " .. name)
            else
                bad = bad + 1
                print("MUTATION PAS ATTRAPÉE par " .. table.concat(missing, ", ") .. " (cas " .. table.concat(got, ", ") ..
                    ") : " .. name)
            end
        end
    end
    print(string.format("%d mutation(s), %d mal attrapée(s)", #MUTS, bad))
    if bad > 0 then os.exit(1) end
end
