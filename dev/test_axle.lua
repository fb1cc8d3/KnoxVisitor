-- Banc hors jeu des essieux qui tournent (Knox Visitor 0.6.0, client/KnoxVisitor/KV_ConvoyAxle.lua) : l'essieu du
-- milieu du tracteur (pièce KV_MidAxle) et le dernier essieu de la remorque (KV_LastAxle) sont des pièces animées ; le
-- fichier choisit le palier (Stop, Roll1 à Roll14, Back1 à Back8) d'après la vitesse et n'appelle
-- BaseVehicle.playPartAnim que quand il change.
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode absente plante avec son nom), d'après le jeu 42.22.2
-- (lua_api de pz-modkit et scripts du jeu) :
--   - IsoCell.getVehicles() rend un java.util.Set : iterator(), hasNext(), next() ; pas de get(i) ni de size() ;
--   - BaseVehicle : getScriptName, getId (short), getCurrentSpeedKmHour (négative en marche arrière), getX, getY,
--     getWorldPos(x, y, z, Vector3f) (point du véhicule -> monde ; x(), y() = le sol, comme ISVehicleMenu),
--     getPartById(id) (nil si la pièce manque), playPartAnim(VehiclePart, String) ;
--   - Kahlua : ni next, ni goto, ni math.huge (absent du Lua du jeu) ;
--   - Events.OnTick, getCell, getTimestampMs, Vector3f.new.
-- Le banc relit aussi KV_Convoy.txt : pour chaque pièce, Stop + Roll1..14 + Back1..8, rate = vitesse (m/s) / tour de
-- roue (3,896 m et 2,513 m, essieu_milieu.md) à 0,001 près, loop = true, reverse = true pour Back, prise au bon nom.
--
-- Usage (Lua 5.4 ou 5.5) :
--   lua dev/test_axle.lua [dossier media du mod]               tous les cas
--   lua dev/test_axle.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local FILE = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyAxle.lua"
local SCRIPT = MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt"
-- 0.6.0 : l'objet des essieux (le jeu ne dessine le modèle d'une pièce que si un objet y est installé)
local PART_FILE = MEDIA .. "/lua/shared/KnoxVisitor/KV_ConvoyAxlePart.lua"
local ITEMS = MEDIA .. "/scripts/KnoxVisitor/KV_Items.txt"
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end

-- valeurs communes (essieu_milieu.md), indépendantes du fichier essayé
local WANT = {
    { vehicle = "Base.KV_ArmyTractor", part = "KV_MidAxle", take = "KV_MidAxle_Roll", circ = 3.896,
      model = "KV_ArmyTractorMidAxle", offset = { 0.0, 0.62, -2.355 } },
    { vehicle = "Base.KV_ArmyLowboyTrailer", part = "KV_LastAxle", take = "KV_LastAxle_Roll", circ = 2.513,
      model = "KV_ArmyLowboyTrailerLastAxle", offset = { 0.0, 0.40, -6.20 } },
}
local ROLL = { 2, 4, 6, 8, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55 }
local BACK = { 2, 4, 6, 8, 10, 15, 20, 25 }

-- ---------------------------------------------------------------- faux jeu
local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : méthode absente " .. tostring(k), 2) end })
end

local function newVector()
    return strict("Vector3f", {
        _v = { vx = 0, vy = 0, vz = 0 },
        x = function(self) return self._v.vx end,
        y = function(self) return self._v.vy end,
        z = function(self) return self._v.vz end,
    })
end

local function newGame(src)
    local G = { now = 0, prints = {}, handlers = {}, vehicles = {}, scans = 0 }
    local m = {}
    for k, v in pairs(math) do m[k] = v end
    m.huge = nil
    local env = {
        math = m, string = string, table = table, tostring = tostring, tonumber = tonumber, type = type,
        ipairs = ipairs, pairs = pairs, pcall = pcall, error = error, setmetatable = setmetatable,
        print = function(s) table.insert(G.prints, s) end,
        getTimestampMs = function() return G.now end,
        getCell = function()
            if G.noVehicleList then return strict("IsoCell", {}) end
            return strict("IsoCell", {
                getVehicles = function()
                    G.scans = G.scans + 1
                    return strict("Set", {
                        iterator = function()
                            local i = 0
                            return strict("Iterator", {
                                hasNext = function() return i < #G.vehicles end,
                                next = function() i = i + 1; return G.vehicles[i] end,
                            })
                        end,
                    })
                end,
            })
        end,
        Events = strict("Events", {
            OnTick = strict("OnTick", { Add = function(fn) table.insert(G.handlers, fn) end }),
        }),
        Vector3f = strict("Vector3f", { new = newVector }),
    }
    env.next = nil
    env._G = env
    local chunk = assert(load(src, "=KV_ConvoyAxle.lua", "t", env))
    chunk()
    G.env = env
    G.A = env.KnoxVisitor.ConvoyAxle
    return G
end

-- Véhicule du convoi : vel = vitesse vraie (km/h, signée), heading en degrés (0 = vers +y) ; remote = conduit par un
-- autre joueur (vitesse lue nulle, seule la position bouge).
local function newVehicle(G, script, id, opts)
    opts = opts or {}
    local s = { script = script, id = id, vel = 0, x = 100, y = 100, heading = opts.heading or 0, remote = opts.remote,
                plays = {}, partCalls = 0, fail = opts.fail, item = (not opts.noItem) and { type = "KnoxVisitor.ConvoyAxle" } or nil }
    local v
    local part = strict("VehiclePart", { _owner = nil, getInventoryItem = function(self) return s.item end })
    v = strict("BaseVehicle(" .. script .. ")", {
        _s = s,
        getScriptName = function(self) return self._s.script end,
        getId = function(self) return self._s.id end,
        getCurrentSpeedKmHour = function(self) return self._s.remote and 0 or self._s.vel end,
        getX = function(self) return self._s.x end,
        getY = function(self) return self._s.y end,
        getWorldPos = function(self, lx, ly, lz, out)
            if type(lx) ~= "number" or type(lz) ~= "number" or out == nil then error("getWorldPos : arguments", 2) end
            local r = math.rad(self._s.heading)
            out._v.vx = self._s.x + lz * math.sin(r) + lx * math.cos(r)
            out._v.vy = self._s.y + lz * math.cos(r) - lx * math.sin(r)
            out._v.vz = ly
            return out
        end,
        getPartById = function(self, pid)
            if type(pid) ~= "string" then error("getPartById : id attendu", 2) end
            self._s.partCalls = self._s.partCalls + 1
            if opts.noPart then return nil end
            for _, w in ipairs(WANT) do
                if w.vehicle == self._s.script and w.part == pid then return part end
            end
            return nil
        end,
        playPartAnim = function(self, p, animId)
            if p ~= part then error("playPartAnim : pièce d'un autre véhicule", 2) end
            if type(animId) ~= "string" then error("playPartAnim : id d'animation attendu", 2) end
            if self._s.fail then error("RuntimeException: anim " .. animId) end
            table.insert(self._s.plays, { id = animId, t = G.now })
        end,
    })
    part._owner = v
    return v
end

local function otherCar(G, id)
    return strict("BaseVehicle(Base.CarNormal)", {
        getScriptName = function() return "Base.CarNormal" end,
    })
end

-- fait passer le temps : une image toutes les 16 ms ; les véhicules avancent à leur vitesse vraie
local function run(G, ms)
    local stop = G.now + ms
    while G.now < stop do
        for _, h in ipairs(G.handlers) do h() end
        G.now = G.now + 16
        for _, v in ipairs(G.vehicles) do
            local s = rawget(v, "_s")
            if s then
                local d = s.vel / 3.6 * 0.016
                local r = math.rad(s.heading)
                s.x, s.y = s.x + d * math.sin(r), s.y + d * math.cos(r)
            end
        end
    end
end

local function ids(v)
    local t = {}
    for _, p in ipairs(v._s.plays) do table.insert(t, p.id) end
    return table.concat(t, ",")
end

-- ---------------------------------------------------------------- cas
local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

case("paliers : la vitesse donne le palier le plus proche, en avant comme en arrière", function(src)
    local A = newGame(src).A
    local want = {
        { 0, "Stop" }, { 0.9, "Stop" }, { 1.2, "Roll1" }, { 2, "Roll1" }, { 4.2, "Roll2" }, { 10, "Roll5" },
        { 14, "Roll6" }, { 15, "Roll6" }, { 32, "Roll9" }, { 33, "Roll10" }, { 9, "Roll4" }, { 55, "Roll14" }, { 90, "Roll14" },
        { -0.9, "Stop" }, { -1.5, "Back1" }, { -10, "Back5" }, { -21, "Back7" }, { -25, "Back8" }, { -40, "Back8" },
    }
    for _, w in ipairs(want) do
        local got = A.choose(nil, w[1])
        expect(got == w[2], string.format("%.1f km/h : %s (attendu %s)", w[1], got, w[2]))
        expect(A.choose("Stop", w[1]) == w[2], string.format("%.1f km/h depuis Stop : %s", w[1], A.choose("Stop", w[1])))
    end
end)

case("écart : pas d'hésitation entre deux paliers ; arrêt sous 0,7 km/h, départ au-dessus de 1", function(src)
    local A = newGame(src).A
    local want = {
        { "Roll5", 12.9, "Roll5" }, { "Roll5", 13.1, "Roll6" }, { "Roll6", 12.1, "Roll6" }, { "Roll6", 11.9, "Roll5" },
        { "Roll14", 200, "Roll14" }, { "Roll1", 0.8, "Roll1" }, { "Roll1", 0.6, "Stop" }, { "Stop", 0.9, "Stop" },
        { "Back3", -7.4, "Back3" }, { "Back3", -7.6, "Back4" }, { "Roll3", -6, "Back3" }, { "Back3", 6, "Roll3" },
        { "Back1", -0.6, "Stop" }, { "Roll9", 9.5, "Roll5" },
    }
    for _, w in ipairs(want) do
        local got = A.choose(w[1], w[2])
        expect(got == w[3], string.format("%s à %.1f km/h : %s (attendu %s)", w[1], w[2], got, w[3]))
    end
end)

-- les blocs d'une pièce du script, lus simplement (pas d'accolade dans un bloc anim)
local function partBlock(script, name)
    local a = script:find("part%s+" .. name .. "%s*{")
    if not a then return nil end
    local open = script:find("{", a, true)
    local depth, i = 0, open
    while i <= #script do
        local c = script:sub(i, i)
        if c == "{" then depth = depth + 1 elseif c == "}" then
            depth = depth - 1
            if depth == 0 then return script:sub(open, i) end
        end
        i = i + 1
    end
    return nil
end

local function checkScript(script, A)
    for _, w in ipairs(WANT) do
        local body = partBlock(script, w.part)
        expect(body, "KV_Convoy.txt : pièce " .. w.part .. " absente")
        local mb = script:match("model%s+" .. w.model .. "%s*(%b{})")
        expect(mb and mb:find("static%s*=%s*false"), "modèle " .. w.model .. " absent ou sans static = false")
        -- banc du 14/12/2026 : un modèle à squelette au shader des roues n'est pas dessiné (portières du jeu : vehicle)
        expect(mb and mb:find("shader%s*=%s*vehicle%s*,"), "modèle " .. w.model .. " : shader = vehicle manquant (invisible en jeu)")
        expect(body:find("file%s*=%s*" .. w.model .. "%s*,"), w.part .. " : modèle " .. w.model .. " pas utilisé")
        -- 0.6.0 : objet installé (sinon le modèle n'est pas dessiné), à la création et au chargement ; caché, sans démontage
        expect(body:find("itemType%s*=%s*KnoxVisitor%.ConvoyAxle%s*,"), w.part .. " : itemType = KnoxVisitor.ConvoyAxle manquant")
        expect(body:find("specificItem%s*=%s*false%s*,"), w.part .. " : specificItem = false manquant (le jeu chercherait KnoxVisitor.ConvoyAxle2)")
        local lua = body:match("lua%s*(%b{})")
        expect(lua and lua:find("create%s*=%s*Vehicles%.Create%.Default%s*,") and lua:find("init%s*=%s*KnoxVisitor%.ConvoyAxlePart%.init%s*,"),
            w.part .. " : lua { create = Vehicles.Create.Default, init = KnoxVisitor.ConvoyAxlePart.init } manquant")
        expect(body:find("category%s*=%s*nodisplay") and not body:find("table%s+uninstall"), w.part .. " : pièce visible ou démontable")
        local ox, oy, oz = body:match("offset%s*=%s*([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)")
        expect(ox and math.abs(tonumber(ox) - w.offset[1]) < 1e-3 and math.abs(tonumber(oy) - w.offset[2]) < 1e-3
            and math.abs(tonumber(oz) - w.offset[3]) < 1e-3,
            string.format("%s : place %s %s %s (attendu %.3f %.3f %.3f)", w.part, tostring(ox), tostring(oy),
                tostring(oz), w.offset[1], w.offset[2], w.offset[3]))
        local anims = {}
        for id, b in body:gmatch("anim%s+(%w+)%s*(%b{})") do anims[id] = b end
        local stop = anims.Stop
        expect(stop and stop:find("animate%s*=%s*false") and stop:find("anim%s*=%s*" .. w.take .. "%s*,"),
            w.part .. " : Stop absent ou animé")
        local function level(prefix, list)
            local count = 0
            for id in pairs(anims) do if id:match("^" .. prefix .. "%d+$") then count = count + 1 end end
            expect(count == #list, string.format("%s : %d anims %s (attendu %d)", w.part, count, prefix, #list))
            for i, kmh in ipairs(list) do
                local b = anims[prefix .. i]
                expect(b, w.part .. " : " .. prefix .. i .. " absent")
                expect(b:find("anim%s*=%s*" .. w.take .. "%s*,"), w.part .. " " .. prefix .. i .. " : prise attendue " .. w.take)
                local rate = tonumber(b:match("rate%s*=%s*([%d%.]+)"))
                local want = kmh / 3.6 / w.circ
                expect(rate and math.abs(rate - want) <= 0.001,
                    string.format("%s %s%d : rate %s (attendu %.3f pour %d km/h)", w.part, prefix, i, tostring(rate), want, kmh))
                expect(b:find("loop%s*=%s*true"), w.part .. " " .. prefix .. i .. " : loop = true manquant")
                local rev = b:find("reverse%s*=%s*true") ~= nil
                expect(rev == (prefix == "Back"), w.part .. " " .. prefix .. i .. " : reverse " .. tostring(rev))
            end
        end
        level("Roll", ROLL)
        level("Back", BACK)
        local info = A.PARTS[w.vehicle]
        expect(info and info.part == w.part and math.abs(info.circ - w.circ) < 1e-6,
            "KV_ConvoyAxle.lua : " .. w.vehicle .. " -> " .. tostring(info and info.part) .. " / " .. tostring(info and info.circ))
    end
    expect(#A.LEVELS == #ROLL and #A.BACK_LEVELS == #BACK, "KV_ConvoyAxle.lua : nombre de paliers")
    for i, k in ipairs(ROLL) do expect(A.LEVELS[i] == k, "LEVELS[" .. i .. "] = " .. tostring(A.LEVELS[i])) end
    for i, k in ipairs(BACK) do expect(A.BACK_LEVELS[i] == k, "BACK_LEVELS[" .. i .. "] = " .. tostring(A.BACK_LEVELS[i])) end
end

case("KV_Convoy.txt : pour chaque pièce, Stop + Roll1..14 + Back1..8, rate = vitesse / tour de roue, mêmes paliers", function(src, script)
    checkScript(script, newGame(src).A)
end)

case("en jeu : playPartAnim seulement quand le palier change ; nos véhicules seulement", function(src)
    local G = newGame(src)
    local tr = newVehicle(G, "Base.KV_ArmyTractor", 7)
    local tl = newVehicle(G, "Base.KV_ArmyLowboyTrailer", 8)
    G.vehicles = { otherCar(G, 9), tr, tl }
    tr._s.vel = 10
    run(G, 3000)
    expect(ids(tr) == "Roll5", "tracteur à 10 km/h : " .. ids(tr))
    expect(ids(tl) == "Stop", "remorque garée : " .. ids(tl))
    tr._s.vel = 20; tl._s.vel = 20
    run(G, 2000)
    expect(ids(tr) == "Roll5,Roll7", "tracteur à 20 km/h : " .. ids(tr))
    expect(ids(tl) == "Stop,Roll7", "remorque à 20 km/h : " .. ids(tl))
    -- arrêt net (de 20 à 0 d'une image à l'autre) : la vitesse lue est nulle, l'estimation par le déplacement donne
    -- encore la moyenne du dernier intervalle ; au plus un palier de passage, puis Stop
    tr._s.vel = 0; tl._s.vel = 0
    run(G, 2000)
    local seq = ids(tr)
    expect(seq == "Roll5,Roll7,Stop" or seq:match("^Roll5,Roll7,Roll%d+,Stop$"), "tracteur arrêté : " .. seq)
    local n = #tr._s.plays
    tr._s.vel = -6
    run(G, 2000)
    expect(#tr._s.plays == n + 1 and tr._s.plays[n + 1].id == "Back3", "tracteur en arrière à 6 km/h : " .. ids(tr))
    expect(#G.prints == 0, "lignes de journal : " .. #G.prints)
end)

case("véhicule d'un autre joueur : vitesse estimée par le déplacement (avant, arrière, de biais) ; saut ignoré", function(src)
    local G = newGame(src)
    local tr = newVehicle(G, "Base.KV_ArmyTractor", 3, { remote = true, heading = 30 })
    local tl = newVehicle(G, "Base.KV_ArmyLowboyTrailer", 4, { remote = true, heading = 200 })
    local north = newVehicle(G, "Base.KV_ArmyLowboyTrailer", 6, { remote = true, heading = 0 })
    G.vehicles = { tr, tl, north }
    tr._s.vel = 10; tl._s.vel = -6; north._s.vel = -6
    run(G, 2000)
    expect(tr._s.plays[#tr._s.plays].id == "Roll5", "tracteur distant à 10 km/h : " .. ids(tr))
    expect(tl._s.plays[#tl._s.plays].id == "Back3", "remorque distante à -6 km/h : " .. ids(tl))
    expect(north._s.plays[#north._s.plays].id == "Back3", "remorque distante cap nord à -6 km/h : " .. ids(north))
    tr._s.vel = 0
    run(G, 1000)
    expect(tr._s.plays[#tr._s.plays].id == "Stop", "tracteur distant arrêté : " .. ids(tr))
    local n = #tr._s.plays
    tr._s.x = tr._s.x + 300                            -- saut (zone rechargée, téléportation)
    run(G, 1000)
    expect(#tr._s.plays == n, "saut de 300 cases pris pour une vitesse : " .. ids(tr))
end)

case("pièce absente, ou playPartAnim refusée : pas d'erreur, une ligne, plus d'essai ; l'autre véhicule marche", function(src)
    local G = newGame(src)
    local tr = newVehicle(G, "Base.KV_ArmyTractor", 1, { noPart = true })
    local tl = newVehicle(G, "Base.KV_ArmyLowboyTrailer", 2, { fail = true })
    local tr2 = newVehicle(G, "Base.KV_ArmyTractor", 5)
    G.vehicles = { tr, tl, tr2 }
    tr._s.vel = 10; tl._s.vel = 10; tr2._s.vel = 10
    run(G, 1000)
    tr._s.vel = 30; tl._s.vel = 30; tr2._s.vel = 30
    run(G, 3000)
    expect(tr._s.partCalls == 1, "pièce absente cherchée " .. tr._s.partCalls .. " fois")
    expect(#tl._s.plays == 0, "animation refusée puis jouée ?")
    expect(tl._s.partCalls == 1, "après un refus, nouvel essai : " .. tl._s.partCalls .. " recherches de la pièce")
    expect(ids(tr2) == "Roll5,Roll9", "l'autre tracteur : " .. ids(tr2))
    local noPart, failed = 0, 0
    for _, l in ipairs(G.prints) do
        if l:find("no part KV_MidAxle", 1, true) then noPart = noPart + 1 end
        if l:find("playPartAnim KV_LastAxle", 1, true) then failed = failed + 1 end
    end
    expect(noPart == 1 and failed == 1, string.format("lignes : pièce absente %d, refus %d (attendu 1 et 1)", noPart, failed))
end)

case("liste refaite toutes les 2 s au plus ; véhicule parti oublié ; revenu (nouvel objet) rejoué", function(src)
    local G = newGame(src)
    local tr = newVehicle(G, "Base.KV_ArmyTractor", 11)
    G.vehicles = { tr }
    tr._s.vel = 10
    run(G, 10000)
    expect(G.scans >= 4 and G.scans <= 6, "listes des véhicules en 10 s : " .. G.scans)
    G.vehicles = {}
    run(G, 2500)
    expect(G.A.state[11] == nil, "état gardé pour un véhicule parti")
    local back = newVehicle(G, "Base.KV_ArmyTractor", 11)  -- même id, nouvel objet (zone rechargée)
    back._s.vel = 10
    G.vehicles = { back }
    run(G, 2500)
    expect(ids(back) == "Roll5", "véhicule revenu : " .. ids(back))
    local other = newVehicle(G, "Base.KV_ArmyTractor", 11)  -- objet remplacé sans passer par une liste vide
    other._s.vel = 10
    G.vehicles = { other }
    run(G, 2500)
    expect(ids(other) == "Roll5", "objet remplacé sous le même id : " .. ids(other))
end)

case("secours A.relaunch : relancé à chaque tour ; sans lui, un seul appel", function(src)
    local G = newGame(src)
    local tr = newVehicle(G, "Base.KV_ArmyTractor", 1)
    G.vehicles = { tr }
    tr._s.vel = 10
    run(G, 7000)
    expect(ids(tr) == "Roll5", "sans relance : " .. ids(tr))
    G.A.relaunch = true
    local t0 = G.now
    run(G, 7000)
    local p = tr._s.plays
    expect(#p >= 5 and #p <= 7, "avec relance, appels en 7 s : " .. #p)
    for i = 2, #p do
        local gap = p[i].t - p[i - 1].t
        if p[i - 1].t >= t0 then
            expect(gap >= 1400 and gap <= 1600, "écart entre deux relances : " .. gap .. " ms (un tour : 1 403 ms)")
        end
    end
    tr._s.vel = 0
    run(G, 500)
    local n = #p
    run(G, 5000)
    expect(#p == n, "Stop relancé : " .. (#p - n) .. " appels")
end)

case("liste des véhicules illisible : pas d'erreur, une ligne, nouvel essai, puis tout repart", function(src)
    local G = newGame(src)
    local tr = newVehicle(G, "Base.KV_ArmyTractor", 1)
    G.vehicles = { tr }
    tr._s.vel = 10
    G.noVehicleList = true
    run(G, 5000)
    local lines = 0
    for _, l in ipairs(G.prints) do if l:find("no vehicle list", 1, true) then lines = lines + 1 end end
    expect(lines == 1, "lignes « no vehicle list » : " .. lines .. " (attendu 1)")
    expect(#tr._s.plays == 0, "joué sans liste : " .. ids(tr))
    G.noVehicleList = false
    run(G, 2500)
    expect(ids(tr) == "Roll5", "liste de nouveau lisible : " .. ids(tr))
end)

case("deux chargements du fichier : un seul accrochage à OnTick", function(src)
    local G = newGame(src)
    local chunk = assert(load(src, "=KV_ConvoyAxle.lua", "t", G.env))
    chunk()
    expect(#G.handlers == 1, "accrochages : " .. #G.handlers)
end)

case("objet de la pièce pas encore reçu (0.6.0) : rien joué ni noté, joué dès qu'il arrive", function(src)
    local G = newGame(src)
    local tr = newVehicle(G, "Base.KV_ArmyTractor", 1, { noItem = true })
    G.vehicles = { tr }
    tr._s.vel = 10
    run(G, 2000)
    expect(#tr._s.plays == 0, "joué sans objet : " .. ids(tr))
    expect(G.A.state[1] == nil or G.A.state[1].anim == nil, "palier noté sans objet : " .. tostring(G.A.state[1] and G.A.state[1].anim))
    tr._s.item = { type = "KnoxVisitor.ConvoyAxle" }
    run(G, 500)
    expect(ids(tr) == "Roll5", "objet arrivé : " .. ids(tr))
end)

-- 0.6.0 : KV_ConvoyAxlePart.lua (init de la pièce, lancé par le jeu au chargement du véhicule, serveur et joueurs)
local CUR_PART = nil
local function partEnv(mode, opts)
    opts = opts or {}
    local E = { prints = {}, created = 0, instanced = 0, transmits = 0 }
    local env = {
        type = type, tostring = tostring,
        print = function(l) table.insert(E.prints, l) end,
        isClient = function() return mode == "client" end,
        isServer = function() return mode == "server" end,
        instanceItem = function(t) E.instanced = E.instanced + 1; return { type = t } end,
    }
    if not opts.noUtils then
        -- VehicleUtils.createPartInventoryItem du jeu : pose l'objet de itemType s'il n'y en a pas, rend l'objet
        env.VehicleUtils = { createPartInventoryItem = function(part)
            E.created = E.created + 1
            if part:getInventoryItem() then return part:getInventoryItem() end
            local it = { type = "KnoxVisitor.ConvoyAxle" }
            part:setInventoryItem(it)
            return it
        end }
    end
    assert(load(CUR_PART, "=KV_ConvoyAxlePart.lua", "t", env))()
    E.init = env.KnoxVisitor.ConvoyAxlePart.init
    return E
end
local function fakePart(E)
    local item = nil
    local part
    part = strict("VehiclePart", {
        getInventoryItem = function() return item end,
        setInventoryItem = function(_, it) item = it end,
        getId = function() return "KV_MidAxle" end,
    })
    local veh = strict("BaseVehicle", {
        transmitPartItem = function(_, p)
            if p ~= part then error("transmitPartItem : autre pièce", 2) end
            E.transmits = E.transmits + 1
        end,
        getScriptName = function() return "Base.KV_ArmyTractor" end,
        getId = function() return 7 end,
    })
    return veh, part
end

case("objet des essieux (0.6.0, KV_ConvoyAxlePart.init) : posé par le serveur et transmis, en solo sans envoi, jamais chez un joueur ni deux fois ; repli", function()
    local items = readAll(ITEMS)
    expect(items:find("module%s+KnoxVisitor") and items:find("item%s+ConvoyAxle%s*{"), "KV_Items.txt : item ConvoyAxle (module KnoxVisitor) absent")
    local E = partEnv("server")
    local v, p = fakePart(E)
    E.init(v, p)
    expect(p:getInventoryItem() and E.created == 1 and E.transmits == 1,
        string.format("serveur : objet %s, créé %d, transmis %d", tostring(p:getInventoryItem()), E.created, E.transmits))
    expect(#E.prints == 1 and E.prints[1]:find("item KnoxVisitor.ConvoyAxle put on KV_MidAxle", 1, true), "serveur : ligne du journal")
    E.init(v, p)
    expect(E.created == 1 and E.transmits == 1 and #E.prints == 1, "serveur : objet reposé au second chargement")
    local S = partEnv("solo")
    local v2, p2 = fakePart(S)
    S.init(v2, p2)
    expect(p2:getInventoryItem() and S.created == 1 and S.transmits == 0, "solo : objet " .. tostring(p2:getInventoryItem()) .. ", transmis " .. S.transmits)
    local C = partEnv("client")
    local v3, p3 = fakePart(C)
    C.init(v3, p3)
    expect(p3:getInventoryItem() == nil and C.created == 0 and C.instanced == 0 and C.transmits == 0, "joueur : objet posé par son jeu")
    local F = partEnv("server", { noUtils = true })
    local v4, p4 = fakePart(F)
    F.init(v4, p4)
    expect(p4:getInventoryItem() and p4:getInventoryItem().type == "KnoxVisitor.ConvoyAxle" and F.instanced == 1 and F.transmits == 1,
        "repli sans VehicleUtils : objet " .. tostring(p4:getInventoryItem()))
end)

case("Lua du jeu : ni goto ni math.huge", function(src)
    expect(not src:find("goto", 1, true) and not CUR_PART:find("goto", 1, true), "goto n'existe pas dans Kahlua")
    expect(not src:find("math.huge", 1, true), "math.huge n'est pas sûr dans Kahlua (absent du Lua du jeu)")
end)

-- ---------------------------------------------------------------- lancement
local function runAll(src, script, quiet)
    local fails = 0
    for i, c in ipairs(CASES) do
        local ok, err = pcall(c.fn, src, script)
        if ok then
            if not quiet then print("  ok " .. i .. " : " .. c.name) end
        else
            fails = fails + 1
            if not quiet then print("  ÉCHEC " .. i .. " : " .. c.name .. "\n      " .. tostring(err)) end
        end
    end
    return fails
end

-- { nom, texte, remplacement [, "script"] } : la première occurrence du texte est remplacée
local MUTATIONS = {
    { "palier gardé sans écart", "            if speed >= low and speed <= high then return cur end\n", "" },
    { "appel à chaque contrôle", "if id == st.anim and not again then return end", "if false then return end" },
    { "jamais Stop en roulant", "    if moving and speed < A.STOP_KMH then return \"Stop\" end\n", "" },
    { "départ sans seuil", "    if not moving and speed < A.START_KMH then return \"Stop\" end\n", "    if speed == 0 then return \"Stop\" end\n" },
    { "marche arrière jouée en avant", "    if kmh < 0 then prefix, levels = \"Back\", A.BACK_LEVELS end\n", "" },
    { "tous les véhicules", "local info = A.PARTS[v:getScriptName()]", "local info = A.PARTS[v:getScriptName()] or A.PARTS[\"Base.KV_ArmyTractor\"]" },
    { "sans pcall", "    return pcall(function() v:playPartAnim(part, id) end)\n", "    v:playPartAnim(part, id)\n    return true\n" },
    { "pas d'estimation", "A.ESTIMATE_BELOW = 0.5", "A.ESTIMATE_BELOW = 0" },
    { "sens de l'estimation inversé", "(p1:y() - p0:y()) < 0 then est = -est end", "(p1:y() - p0:y()) > 0 then est = -est end" },
    { "sens pris sur la hauteur", "dx * (p1:x() - p0:x()) + dy * (p1:y() - p0:y())", "dx * (p1:x() - p0:x()) + dy * (p1:z() - p0:z())" },
    { "saut pris pour une vitesse", "    if est > A.ESTIMATE_MAX then return kmh end\n", "" },
    { "liste refaite à chaque contrôle", "now - A.scanAt >= A.SCAN_MS", "true" },
    { "état jamais oublié", "        if not seen[key] then A.state[key] = nil end\n", "" },
    { "objet remplacé pas rejoué", "if st == nil or st.v ~= v then", "if st == nil then" },
    { "pièce absente : nouvel essai à chaque contrôle", "        st.off = true\n        print(\"[KnoxVisitor] axle: no part", "        print(\"[KnoxVisitor] axle: no part" },
    { "refus : nouvel essai à chaque contrôle", "        st.off = true\n        print(\"[KnoxVisitor] axle: playPartAnim", "        print(\"[KnoxVisitor] axle: playPartAnim" },
    { "liste des véhicules sans pcall", "    local ok, err = pcall(collect, list, seen)\n", "    collect(list, seen)\n    local ok, err = true, nil\n" },
    { "liste illisible : une ligne à chaque essai", "        if not A.scanFailed then\n", "        if true then\n" },
    { "relance sans effet", "local again = A.relaunch and", "local again = false and" },
    { "Stop relancé", "    if k == nil then return nil end\n", "    if k == nil then return 1000 end\n" },
    { "tour de roue du tracteur faux", "circ = 3.896", "circ = 3.0" },
    { "un palier de moins", "40, 45, 50, 55 }", "40, 45, 50 }" },
    { "accroché deux fois au rechargement", "if not A.installed then", "if true then" },
    { "script : rate Roll5 du tracteur faux", "rate = 0.713,", "rate = 0.813,", "script" },
    { "script : Back1 de la remorque sans reverse", "rate = 0.221,\n                loop = true,\n                reverse = true,", "rate = 0.221,\n                loop = true,", "script" },
    { "script : Roll1 du tracteur sans loop", "rate = 0.143,\n                loop = true,\n", "rate = 0.143,\n", "script" },
    { "script : prise mal nommée", "anim = KV_LastAxle_Roll,", "anim = Armature|KV_LastAxle_Roll,", "script" },
    { "script : modèle statique", "texture = Vehicles/KV_ArmyTractor,\n        shader = vehicle,\n        static = false,", "texture = Vehicles/KV_ArmyTractor,\n        shader = vehicle,\n        static = true,", "script" },
    { "script : essieu au shader des roues (invisible)", "texture = Vehicles/KV_ArmyLowboyTrailer,\n        shader = vehicle,\n        static = false,", "texture = Vehicles/KV_ArmyLowboyTrailer,\n        shader = vehiclewheel,\n        static = false,", "script" },
    { "script : essieu du tracteur mal placé", "offset = 0.0 0.62 -2.355,", "offset = 0.0 0.62 -2.300,", "script" },
    { "script : pièce sans objet (invisible)", "            itemType = KnoxVisitor.ConvoyAxle,\n", "", "script" },
    { "script : objet au nom du mechanicType (ConvoyAxle2)", "            specificItem = false,\n", "", "script" },
    { "script : pas d'init au chargement", "init = KnoxVisitor.ConvoyAxlePart.init,", "", "script" },
    { "joué avant l'objet", "    if part:getInventoryItem() == nil then return end\n", "" },
    { "objet posé par le jeu d'un joueur", "    if isClient() then return end\n", "", "part" },
    { "objet reposé à chaque chargement", "if part == nil or part:getInventoryItem() ~= nil then return end", "if part == nil then return end", "part" },
    { "objet pas transmis aux joueurs", "    if isServer() then vehicle:transmitPartItem(part) end\n", "", "part" },
    { "objet transmis en solo", "if isServer() then vehicle:transmitPartItem(part) end", "if true then vehicle:transmitPartItem(part) end", "part" },
    { "repli sans objet", "        part:setInventoryItem(item)\n", "", "part" },
}

local src = readAll(FILE)
local script = readAll(SCRIPT)
local partSrc = readAll(PART_FILE)
CUR_PART = partSrc
print("== test_axle : essieux qui tournent (KV_ConvoyAxle.lua, KV_Convoy.txt)")
local fails = runAll(src, script, false)
if fails > 0 then
    print("test_axle : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_axle : " .. #CASES .. " cas OK")
if WANT_MUT then
    local caught = 0
    for _, m in ipairs(MUTATIONS) do
        local onScript = m[4] == "script"
        local onPart = m[4] == "part"
        local text = onScript and script or (onPart and partSrc or src)
        local a, b = text:find(m[2], 1, true)
        if not a then
            print("  mutation introuvable : " .. m[1])
            os.exit(1)
        end
        local broken = text:sub(1, a - 1) .. m[3] .. text:sub(b + 1)
        local f
        if onScript then
            f = runAll(src, broken, true)
        elseif onPart then
            CUR_PART = broken
            f = (load(broken, "=mutant", "t", {}) == nil) and 1 or runAll(src, script, true)
            CUR_PART = partSrc
        else
            f = (load(broken, "=mutant", "t", {}) == nil) and 1 or runAll(broken, script, true)
        end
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
