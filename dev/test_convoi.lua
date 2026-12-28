-- Banc hors jeu de l'avertissement du convoi (Knox Visitor 0.5.3, client/KnoxVisitor/KV_ConvoyWarn.lua) : le message
-- « la remorque va se décrocher » en virage serré et « reculez doucement » en marche arrière rapide, au seul
-- conducteur, une fois par épisode, au plus toutes les 4 s. 0.6.0 : message dès 50° (au lieu de 65°), et la butée
-- douce : freins serrés (setForceBrake) à chaque mise à jour quand l'angle dépasse 75° en avançant (60° en marche
-- arrière) et grandit encore, jamais à l'arrêt. Le limiteur de marche arrière en Lua (14/12/2026) est retiré le
-- 15/12/2026 (sans effet au volant, touche de recul tenue) : la vitesse arrière est tenue par le script du tracteur
-- (maxSpeedReverse = 15, KV_Convoy.txt), contrôlé ici, comme la pointe bridée vers 50 km/h (maxSpeed = 32).
-- 0.6.1 : le gyrophare et le capot du tracteur (pièce EngineDoor : modèle animé, quatre anims, et dans le FBX deux os
-- avec leur grappe de peau et une seule action, lus hors jeu) sont contrôlés ici aussi.
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode absente plante avec son nom), d'après ce qui a été
-- vérifié dans le jeu 42.22.2 et en jeu le 05/12/2026 :
--   - le Lua du jeu (Kahlua) : ni next ni goto ; math.acos et math.deg existent (journal d'articulation du banc
--     multijoueur, en jeu) ;
--   - BaseVehicle : getVehicleTowing, getScriptName, getDriver, getCurrentSpeedKmHour (négative en marche arrière),
--     getForwardVector(Vector3f) qui remplit le vecteur donné (x, z = le plan du sol), setForceBrake() (sans
--     argument ; appelée à chaque mise à jour par l'action ISStopVehicle du jeu) ;
--   - IsoPlayer : getVehicle, isLocalPlayer, getPlayerNum ; Vector3f.new, x(), z() (org.joml) ;
--   - HaloTextHelper.addBadText(joueur, texte), getText(clé), getTimestampMs, Events.OnPlayerUpdate.
--   - Courbe d'articulation : celle mesurée en jeu (8 km/h, plein braquage) : 0° à 1,2 s, 50° à 3,6 s, 60° à 4,3 s,
--     69° à 4,9 s, 78° à 5,5 s, 87° à 6,1 s ; dételée à 6,4 s.
--
-- Usage (Lua 5.4 ou 5.5) :
--   lua dev/test_convoi.lua [dossier media du mod]               tous les cas
--   lua dev/test_convoi.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local FILE = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyWarn.lua"
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end

-- ---------------------------------------------------------------- faux jeu
local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : méthode absente " .. tostring(k), 2) end })
end

local function newGame(src)
    local G = { now = 0, halos = {}, prints = {}, handlers = {} }
    local env = {
        math = math, string = string, table = table, tostring = tostring, tonumber = tonumber, type = type,
        ipairs = ipairs, pairs = pairs, pcall = pcall, error = error, setmetatable = setmetatable,
        print = function(s) table.insert(G.prints, s) end,
        getTimestampMs = function() return G.now end,
        getText = function(k) return "<" .. k .. ">" end,
        HaloTextHelper = strict("HaloTextHelper", {
            addBadText = function(p, text) table.insert(G.halos, { p = p, text = text, t = G.now }) end,
        }),
        Events = strict("Events", {
            OnPlayerUpdate = strict("OnPlayerUpdate", { Add = function(fn) table.insert(G.handlers, fn) end }),
        }),
        Vector3f = strict("Vector3f", {
            new = function()
                return strict("Vector3f", {
                    _v = { vx = 0, vy = 0, vz = 0 },
                    x = function(self) return self._v.vx end,
                    y = function(self) return self._v.vy end,
                    z = function(self) return self._v.vz end,
                })
            end,
        }),
    }
    env.next = nil
    env._G = env
    local chunk = assert(load(src, "=KV_ConvoyWarn.lua", "t", env))
    chunk()
    G.env = env
    G.W = env.KnoxVisitor.ConvoyWarn
    return G
end

-- un véhicule : script, cap (degrés), vitesse ; tow = véhicule tiré ; driver = joueur au volant
local function newVehicle(script, heading, G)
    local veh = { script = script, heading = heading or 0, kmh = 0, tow = nil, driver = nil, brakeAt = {} }
    return strict("BaseVehicle(" .. script .. ")", {
        _s = veh,
        getScriptName = function(self) return self._s.script end,
        getVehicleTowing = function(self) return self._s.tow end,
        getDriver = function(self) return self._s.driver end,
        getCurrentSpeedKmHour = function(self) return self._s.kmh end,
        getForwardVector = function(self, out)
            local r = math.rad(self._s.heading)
            out._v.vx, out._v.vy, out._v.vz = math.sin(r), 0.01, math.cos(r)
            return out
        end,
        setForceBrake = function(self, extra)
            if extra ~= nil then error("setForceBrake : le jeu ne prend aucun argument", 2) end
            table.insert(self._s.brakeAt, G and G.now or 0)
        end,
    })
end

local function newPlayer(num, isLocal)
    local pl = { num = num or 0, isLocal = isLocal ~= false, vehicle = nil }
    return strict("IsoPlayer", {
        _s = pl,
        getVehicle = function(self) return self._s.vehicle end,
        isLocalPlayer = function(self) return self._s.isLocal end,
        getPlayerNum = function(self) return self._s.num end,
    })
end

-- mise en place : tracteur + remorque (scripts au choix), joueur au volant
local function rig(G, tractorScript, trailerScript)
    local tr = newVehicle(tractorScript or "Base.KV_ArmyTractor", 0, G)
    local tl = newVehicle(trailerScript or "Base.KV_ArmyLowboyTrailer", 0, G)
    tr._s.tow = tl
    local p = newPlayer(0, true)
    p._s.vehicle = tr
    tr._s.driver = p
    return p, tr, tl
end

-- fait passer le temps : `ms` millisecondes, une mise à jour du joueur toutes les 16 ms (60 images/s)
local function run(G, p, ms, setter)
    local stop = G.now + ms
    while G.now < stop do
        if setter then setter(G.now) end
        for _, h in ipairs(G.handlers) do h(p) end
        G.now = G.now + 16
    end
end

-- courbe mesurée en jeu (ms depuis le début du virage -> articulation)
local CURVE = { { 0, 0 }, { 1200, 0 }, { 3600, 50.5 }, { 4300, 60.3 }, { 4900, 69.4 }, { 5500, 78.1 }, { 6100, 86.8 } }
local function curveAt(t)
    if t <= CURVE[1][1] then return CURVE[1][2] end
    for i = 2, #CURVE do
        local a, b = CURVE[i - 1], CURVE[i]
        if t <= b[1] then return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1]) end
    end
    return CURVE[#CURVE][2]
end

-- ---------------------------------------------------------------- cas
local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

case("angle calculé : 0, 30, 65, 90, 120, 180° entre les deux caps", function(src)
    local G = newGame(src)
    local a, b = newVehicle("Base.KV_ArmyTractor", 10), newVehicle("Base.KV_ArmyLowboyTrailer", 10)
    for _, d in ipairs({ 0, 30, 65, 90, 120, 180 }) do
        b._s.heading = 10 + d
        local got = G.W.articulation(a, b)
        expect(math.abs(got - d) < 0.5, string.format("angle %d° : calculé %.2f°", d, got))
    end
    b._s.heading = 10 - 70
    expect(math.abs(G.W.articulation(a, b) - 70) < 0.5, "angle de l'autre côté (-70°) : doit valoir 70°")
end)

case("virage serré à 8 km/h (courbe mesurée en jeu) : un seul message, dès 50°, au moins 2,5 s avant la butée", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = 8
    local t0 = G.now
    run(G, p, 6100, function(now) tl._s.heading = curveAt(now - t0) end)
    expect(#G.halos == 1, "messages : " .. #G.halos .. " (attendu 1)")
    local h = G.halos[1]
    expect(h.p == p, "message à un autre que le conducteur")
    expect(h.text == "<IGUI_KV_ConvoyTooTight>", "texte : " .. tostring(h.text))
    local art = curveAt(h.t - t0)
    expect(art >= 50 and art < 52, string.format("message à %.1f° (attendu dès 50°)", art))
    expect(6400 - (h.t - t0) >= 2500, string.format("message %d ms avant le dételage (attendu 2 500 au moins)", 6400 - (h.t - t0)))
    local warn, brake = 0, 0
    for _, line in ipairs(G.prints) do
        if line:find("convoy: warning IGUI_KV_ConvoyTooTight", 1, true) then warn = warn + 1 end
        if line:find("convoy: brake at", 1, true) then brake = brake + 1 end
    end
    expect(warn == 1, "ligne du journal du message : " .. warn .. " (attendu 1)")
    -- butée douce : freins serrés dès 75°, puis à chaque mise à jour jusqu'à la fin de la courbe
    local b = tr._s.brakeAt
    expect(#b > 0, "aucun coup de frein pendant que l'angle monte vers la butée")
    local first = curveAt(b[1] - t0)
    expect(first >= 75 and first < 77, string.format("freins serrés à %.1f° (attendu dès 75°)", first))
    expect(#b >= 40, "coups de frein : " .. #b .. " (attendu un par mise à jour, 40 au moins)")
    expect(brake == 1, "ligne du journal du freinage : " .. brake .. " (attendue une fois, au début)")
    expect(#tl._s.brakeAt == 0, "freins demandés à la remorque (le jeu n'en donne pas aux remorques)")
end)

case("pas de message sous 50°, ni à l'arrêt, ni en roulant tout doucement ; pas de freinage", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = 8; tl._s.heading = 49
    run(G, p, 5000)
    tr._s.kmh = 0; tl._s.heading = 85
    run(G, p, 5000)
    tr._s.kmh = 0.5
    run(G, p, 5000)
    expect(#G.halos == 0, "messages : " .. #G.halos)
    expect(#tr._s.brakeAt == 0, "coups de frein : " .. #tr._s.brakeAt)
end)

case("un message par épisode : rien de plus tant que l'angle ne redescend pas sous 35°, puis de nouveau", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = 8; tl._s.heading = 70
    run(G, p, 1000)
    tl._s.heading = 55          -- redescend, mais pas sous 35°
    run(G, p, 5000)
    tl._s.heading = 72
    run(G, p, 5000)
    expect(#G.halos == 1, "sans redescendre sous 35° : " .. #G.halos .. " messages (attendu 1)")
    tl._s.heading = 30
    run(G, p, 1000)
    tl._s.heading = 70
    run(G, p, 1000)
    expect(#G.halos == 2, "après être redescendu sous 35° : " .. #G.halos .. " messages (attendu 2)")
end)

-- l'angle varie de a à b (degrés) en `ms` millisecondes, depuis maintenant
local function ramp(G, tl, a, b, ms)
    local t0 = G.now
    return function(now)
        local f = (now - t0) / ms
        if f > 1 then f = 1 end
        tl._s.heading = a + (b - a) * f
    end
end

case("butée douce : pas de freins si l'angle redescend ou ne bouge plus, ni convoi arrêté", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = 8
    run(G, p, 3000, ramp(G, tl, 88, 76, 3000))          -- en avançant, l'angle redescend (volant redressé)
    expect(#tr._s.brakeAt == 0, "angle qui redescend : " .. #tr._s.brakeAt .. " coups de frein")
    run(G, p, 2000)                                     -- angle qui ne bouge plus (76°)
    expect(#tr._s.brakeAt == 0, "angle stable : " .. #tr._s.brakeAt .. " coups de frein")
    tr._s.kmh = 0.3
    run(G, p, 2000, ramp(G, tl, 76, 89, 2000))          -- presque arrêté, l'angle monte
    tr._s.kmh = -0.3
    run(G, p, 2000, ramp(G, tl, 61, 89, 2000))
    expect(#tr._s.brakeAt == 0, "convoi arrêté : " .. #tr._s.brakeAt .. " coups de frein")
end)

case("butée douce en marche arrière : dès 60° si l'angle grandit ; fin quand il ne grandit plus", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = -3
    local t0 = G.now
    run(G, p, 3000, ramp(G, tl, 40, 70, 3000))          -- 10° par seconde
    local b = tr._s.brakeAt
    expect(#b > 0, "aucun coup de frein en marche arrière")
    local first = 40 + 30 * (b[1] - t0) / 3000
    expect(first >= 60 and first < 62, string.format("freins serrés à %.1f° (attendu dès 60°)", first))
    run(G, p, 500)                                      -- l'angle ne bouge plus : fin du freinage
    local n = #b
    run(G, p, 1500)
    expect(#b == n, "freinage qui dure alors que l'angle ne grandit plus : " .. (#b - n) .. " coups de plus")
end)

case("butée douce : un coup de frein par mise à jour ; plus rien une fois descendu ou passé passager", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = 8
    run(G, p, 1000, ramp(G, tl, 76, 86, 1000))
    expect(#tr._s.brakeAt >= 50, "coups de frein en 1 s : " .. #tr._s.brakeAt .. " (attendu 50 au moins, 60 images/s)")
    -- le conducteur passe sur le siège passager (un autre prend le volant) pendant le freinage
    local other = newPlayer(1, true)
    tr._s.driver = other
    local n = #tr._s.brakeAt
    run(G, p, 1000, ramp(G, tl, 86, 89, 1000))
    expect(#tr._s.brakeAt == n, "passager : " .. (#tr._s.brakeAt - n) .. " coups de frein de plus")
    -- de nouveau au volant, puis descendu du véhicule pendant le freinage
    tr._s.driver = p
    run(G, p, 500, ramp(G, tl, 76, 81, 500))
    expect(#tr._s.brakeAt > n, "de retour au volant : pas de freinage")
    p._s.vehicle = nil
    n = #tr._s.brakeAt
    run(G, p, 500, ramp(G, tl, 81, 86, 500))
    expect(#tr._s.brakeAt == n, "descendu : " .. (#tr._s.brakeAt - n) .. " coups de frein de plus")
    expect(G.W.state[0] == nil, "état gardé après être descendu")
end)

case("marche arrière rapide en ligne droite : aucun frein ni message en Lua (la vitesse arrière est tenue par le script)", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    for _, kmh in ipairs({ -9, -12, -26.8 }) do
        tr._s.kmh = kmh
        run(G, p, 1000)
    end
    expect(#tr._s.brakeAt == 0, "attelé, droit, jusqu'à -26,8 km/h : " .. #tr._s.brakeAt .. " coups de frein (attendu 0)")
    expect(#G.halos == 0, "attelé, droit : " .. #G.halos .. " message(s) (attendu 0)")
    for _, l in ipairs(G.prints) do expect(not l:find("reverse limit", 1, true), "ligne de l'ancien limiteur : " .. l) end
end)

case("le tracteur tient ses vitesses par son script : maxSpeed = 32 (pointe 52 km/h en solo), maxSpeedReverse = 15 (10 km/h au volant), pas la remorque", function()
    local txt = readAll(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt")
    local a = txt:find("vehicle KV_ArmyTractor", 1, true)
    local b = txt:find("vehicle KV_ArmyLowboyTrailer", 1, true)
    expect(a and b and a < b, "blocs du tracteur et de la remorque introuvables")
    local tractor, trailer = txt:sub(a, b - 1), txt:sub(b)
    -- la pointe vaut maxSpeed + 20 km/h en solo (banc du 15/12/2026 : 32 -> 52,0 ; 36 -> 56,0 ; 50 -> 69 à 70)
    local top = tractor:match("\n%s*maxSpeed%s*=%s*([%d%.]+)%s*,")
    expect(tonumber(top) == 32, "maxSpeed du tracteur : " .. tostring(top) .. " (attendu 32, bridé vers 50 km/h)")
    local v = tractor:match("\n%s*maxSpeedReverse%s*=%s*([%d%.]+)%s*,")
    expect(tonumber(v) == 15, "maxSpeedReverse du tracteur : " .. tostring(v) .. " (attendu 15)")
    expect(not trailer:find("maxSpeedReverse", 1, true), "maxSpeedReverse dans la remorque (le jeu ne la conduit pas)")
end)

case("gyrophare (0.6.1) : la rampe de feux du jeu sur le tracteur seul, orange des deux côtés, sirène du jeu", function()
    local txt = readAll(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt")
    local a = txt:find("vehicle KV_ArmyTractor", 1, true)
    local b = txt:find("vehicle KV_ArmyLowboyTrailer", 1, true)
    expect(a and b and a < b, "blocs du tracteur et de la remorque introuvables")
    local tractor, trailer = txt:sub(a, b - 1):gsub("/%*.-%*/", ""), txt:sub(b):gsub("/%*.-%*/", "")
    -- la pièce « lightbar » vient du gabarit du jeu (template_lightbar.txt) ; sans elle, hasLightbar() est faux
    expect(tractor:find("\n%s*template%s*=%s*lightbar%s*,"), "template = lightbar absent du tracteur")
    local bar = tractor:match("\n%s*lightbar%s*(%b{})")
    expect(bar, "bloc lightbar absent du tracteur")
    for _, side in ipairs({ "leftCol", "rightCol" }) do
        local r, g, bl = bar:match(side .. "%s*=%s*([%d%.]+);([%d%.]+);([%d%.]+)")
        expect(tonumber(r) == 1.0 and tonumber(g) == 0.73 and tonumber(bl) == 0.2,
            side .. " : " .. tostring(r) .. ";" .. tostring(g) .. ";" .. tostring(bl) .. " (attendu l'orange des rangers 1.0;0.73;0.2)")
    end
    -- sans soundSiren, une sirène mise par la fenêtre du jeu ne fait aucun bruit mais attire quand même les zombies
    -- (banc du 17/12/2026) : le son est celui des 23 rampes de feux du jeu
    local siren = bar:match("soundSiren%s*=%s*([%w_]+)")
    expect(siren == "VehicleSiren", "soundSiren du tracteur : " .. tostring(siren) .. " (attendu VehicleSiren)")
    expect(not trailer:find("lightbar", 1, true), "rampe de feux sur la remorque")
end)

case("capot (0.6.1) : pièce EngineDoor animée, deux volets sur deux os, une seule action, comme le capot du jeu", function()
    local txt = readAll(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt"):gsub("/%*.-%*/", "")
    local a = txt:find("vehicle KV_ArmyTractor", 1, true)
    local b = txt:find("vehicle KV_ArmyLowboyTrailer", 1, true)
    expect(a and b and a < b, "blocs du tracteur et de la remorque introuvables")
    local tractor, trailer = txt:sub(a, b - 1), txt:sub(b)
    -- le modèle : une pièce à os comme les portes (static = false, shader vehicle, la texture de la caisse)
    local model = txt:match("\n%s*model%s+KV_ArmyTractorHood%s*(%b{})")
    expect(model, "modèle KV_ArmyTractorHood absent")
    expect(model:find("mesh%s*=%s*vehicles/KV_ArmyTractorHood%s*,"), "mesh du capot : " .. model)
    expect(model:find("shader%s*=%s*vehicle%s*,"), "shader du capot (attendu vehicle)")
    expect(model:find("static%s*=%s*false%s*,"), "static = false absent du capot (sans lui, pas d'animation)")
    expect(not model:find("texture", 1, true), "texture dans le modèle du capot (il prend celle de la caisse)")
    -- la pièce : celle du gabarit EngineDoor du jeu (sons, zone Engine, pose, dépose), dessinée par le modèle
    expect(tractor:find("\n%s*template%s*=%s*EngineDoor%s*,"), "template = EngineDoor absent du tracteur")
    local part = tractor:match("\n%s*part%s+EngineDoor%s*(%b{})")
    expect(part, "part EngineDoor absente du tracteur")
    local def = part:match("model%s+Default%s*(%b{})")
    expect(def, "model Default absent de la pièce EngineDoor")
    expect(def:find("file%s*=%s*KV_ArmyTractorHood%s*,"), "file du capot (attendu KV_ArmyTractorHood)")
    local ox, oy, oz = def:match("offset%s*=%s*([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)%s*,")
    expect(tonumber(ox) == 0.0 and tonumber(oy) == 2.54 and tonumber(oz) == 2.88,
        "offset du capot : " .. tostring(ox) .. " " .. tostring(oy) .. " " .. tostring(oz) .. " (attendu 0.0 2.54 2.88)")
    expect(def:find("rotate%s*=%s*0%.0%s+0%.0%s+0%.0%s*,"), "rotate du capot (attendu 0.0 0.0 0.0)")
    -- les quatre anims, comme la voiture moderne du jeu (même action, mêmes rates que les portes du tracteur)
    local want = {
        Close = { rate = 2.5 }, Open = { reverse = true, rate = 2.0 },
        Closed = { reverse = true, animate = false }, Opened = { animate = false },
    }
    for name, w in pairs(want) do
        local an = part:match("anim%s+" .. name .. "%s*(%b{})")
        expect(an, "anim " .. name .. " absente du capot")
        expect(an:match("anim%s*=%s*([%w_]+)") == "KV_Hood_closing", "anim " .. name .. " : action " .. tostring(an:match("anim%s*=%s*([%w_]+)")))
        expect((an:find("reverse%s*=%s*true") ~= nil) == (w.reverse == true), "anim " .. name .. " : reverse")
        expect((an:find("animate%s*=%s*false") ~= nil) == (w.animate == false), "anim " .. name .. " : animate")
        local r = an:match("rate%s*=%s*([%d%.]+)")
        expect((w.rate == nil and r == nil) or tonumber(r) == w.rate, "anim " .. name .. " : rate " .. tostring(r))
    end
    expect(not trailer:find("EngineDoor", 1, true), "capot sur la remorque")
    -- le FBX, lu hors jeu : deux os (une grappe de peau chacun), une seule pile d'animation, KV_Hood_closing
    local fbx = readAll(MEDIA .. "/models_X/vehicles/KV_ArmyTractorHood.fbx")
    expect(fbx:sub(1, 18) == "Kaydara FBX Binary", "KV_ArmyTractorHood.fbx n'est pas un FBX binaire")
    for _, os_ in ipairs({ "HoodLeft", "HoodRight" }) do
        expect(fbx:find(os_ .. "\0\1Model", 1, true), "os " .. os_ .. " absent du FBX")
        expect(fbx:find(os_ .. "\0\1SubDeformer", 1, true), "grappe de peau " .. os_ .. " absente du FBX")
    end
    local piles = {}
    for n in fbx:gmatch("([%w_]+)%z\1AnimStack") do piles[#piles + 1] = n end
    expect(#piles == 1 and piles[1] == "KV_Hood_closing", "piles d'animation du FBX : " .. table.concat(piles, ", "))
end)

case("au plus un message toutes les 4 s, et le message retardé arrive quand même", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = -12; tl._s.heading = 20
    run(G, p, 500)
    expect(#G.halos == 1 and G.halos[1].text == "<IGUI_KV_ConvoyReverse>", "marche arrière : pas de message")
    tr._s.kmh = 8; tl._s.heading = 70          -- 0,5 s plus tard : virage serré
    run(G, p, 2000)
    expect(#G.halos == 1, "deuxième message avant 4 s")
    run(G, p, 2500)
    expect(#G.halos == 2 and G.halos[2].text == "<IGUI_KV_ConvoyTooTight>", "message retardé jamais affiché")
    expect(G.halos[2].t - G.halos[1].t >= 4000, "écart " .. (G.halos[2].t - G.halos[1].t) .. " ms")
end)

case("marche arrière : message au-dessus de 10 km/h dès 15° ; rien à 8 km/h ; de nouveau après avoir redressé", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    tr._s.kmh = -8; tl._s.heading = 30
    run(G, p, 3000)
    expect(#G.halos == 0, "à -8 km/h : " .. #G.halos .. " messages")
    tr._s.kmh = -12; tl._s.heading = 14
    run(G, p, 3000)
    expect(#G.halos == 0, "à 14° : " .. #G.halos .. " messages")
    tl._s.heading = 16
    run(G, p, 500)
    expect(#G.halos == 1 and G.halos[1].text == "<IGUI_KV_ConvoyReverse>", "à -12 km/h et 16° : pas de message")
    run(G, p, 5000)
    expect(#G.halos == 1, "même épisode : " .. #G.halos .. " messages")
    tl._s.heading = 5           -- redressé
    run(G, p, 500)
    tl._s.heading = 20
    run(G, p, 500)
    expect(#G.halos == 2, "après avoir redressé : " .. #G.halos .. " messages")
    tr._s.kmh = -1              -- presque arrêté : épisode fini
    run(G, p, 4500)
    tr._s.kmh = -12
    run(G, p, 500)
    expect(#G.halos == 3, "après un arrêt : " .. #G.halos .. " messages")
end)

case("seulement le conducteur, seulement un joueur de ce jeu, seulement le convoi", function(src)
    local G = newGame(src)
    -- passager : le conducteur est un autre
    local p, tr, tl = rig(G)
    tr._s.driver = newPlayer(1, true)
    tr._s.kmh = 8; tl._s.heading = 80
    run(G, p, 2000, ramp(G, tl, 76, 88, 2000))
    expect(#G.halos == 0, "passager prévenu")
    expect(#tr._s.brakeAt == 0, "freins serrés par un passager")
    -- joueur d'un autre jeu (copie distante)
    local G2 = newGame(src)
    local p2, tr2, tl2 = rig(G2)
    p2._s.isLocal = false
    tr2._s.kmh = 8; tl2._s.heading = 80
    run(G2, p2, 2000)
    expect(#G2.halos == 0, "joueur distant prévenu")
    -- tracteur sans remorque
    local G3 = newGame(src)
    local p3, tr3 = rig(G3)
    tr3._s.tow = nil; tr3._s.kmh = 8
    run(G3, p3, 2000)
    expect(#G3.halos == 0, "tracteur seul : message")
    -- pick-up du jeu et remorque du jeu : pas le convoi
    local G4 = newGame(src)
    local p4, tr4, tl4 = rig(G4, "Base.PickUpTruck", "Base.Trailer")
    tr4._s.kmh = 8; tl4._s.heading = 80
    run(G4, p4, 2000)
    expect(#G4.halos == 0, "véhicules du jeu : message")
    -- pick-up du jeu qui tire la remorque M1000 : prévenu
    local G5 = newGame(src)
    local p5, tr5, tl5 = rig(G5, "Base.PickUpTruck", "Base.KV_ArmyLowboyTrailer")
    tr5._s.kmh = 8; tl5._s.heading = 80
    run(G5, p5, 2000)
    expect(#G5.halos == 1, "pick-up + remorque M1000 : " .. #G5.halos .. " messages (attendu 1)")
    -- à pied : rien, et l'état est oublié
    p5._s.vehicle = nil
    run(G5, p5, 500)
    expect(G5.W.state[0] == nil, "état gardé après être descendu")
end)

case("écran partagé (0.7.2) : le premier de deux joueurs, au volant, est prévenu et freiné", function(src)
    local G = newGame(src)
    local p, tr, tl = rig(G)
    local other = newPlayer(1, true)
    tr._s.kmh = 8
    local t0 = G.now
    while G.now < t0 + 6100 do
        tl._s.heading = curveAt(G.now - t0)
        for _, h in ipairs(G.handlers) do h(p); h(other) end
        G.now = G.now + 16
    end
    expect(#G.halos == 1 and G.halos[1].p == p, "messages : " .. #G.halos .. " (attendu 1)")
    expect(G.W.state[0] ~= nil and G.W.state[0].braking == tr, "pas de butée douce pour le premier joueur")
end)

case("deux chargements du fichier : un seul accrochage à OnPlayerUpdate", function(src)
    local G = newGame(src)
    local chunk = assert(load(src, "=KV_ConvoyWarn.lua", "t", G.env))
    chunk()
    expect(#G.handlers == 1, "accrochages : " .. #G.handlers)
end)

-- ---------------------------------------------------------------- lancement
local function runAll(src, quiet)
    local fails = 0
    for i, c in ipairs(CASES) do
        local ok, err = pcall(c.fn, src)
        if ok then
            if not quiet then print("  ok " .. i .. " : " .. c.name) end
        else
            fails = fails + 1
            if not quiet then print("  ÉCHEC " .. i .. " : " .. c.name .. "\n      " .. tostring(err)) end
        end
    end
    return fails
end

local MUTATIONS = {
    { "écran partagé : compteur commun", "W.counts[n] = (W.counts[n] or 0) + 1\n    if W.counts[n] % W.EVERY",
        "W.counts[0] = (W.counts[0] or 0) + 1\n    if W.counts[0] % W.EVERY" },
    { "seuil du virage à 85°", "W.FORWARD_DEG = 50", "W.FORWARD_DEG = 85" },
    { "seuil du virage revenu à 65°", "W.FORWARD_DEG = 50", "W.FORWARD_DEG = 65" },
    { "pas de butée douce", "    if W.mustBrake(st, art, kmh) then\n", "    if false then\n" },
    { "butée douce sans ligne de journal", "            print(string.format(\"[KnoxVisitor] convoy: brake at %.0f degrees, %.1f km/h\", art, kmh))\n", "" },
    { "ancien limiteur revenu (freins dès 10 km/h en arrière)", "    if W.mustBrake(st, art, kmh) then\n", "    if W.mustBrake(st, art, kmh) or kmh <= -10 then\n" },
    { "butée douce à 85°", "W.BRAKE_DEG = 75", "W.BRAKE_DEG = 85" },
    { "freins même si l'angle ne grandit pas", "local growing = art - last > W.BRAKE_GROW", "local growing = true" },
    { "freins à l'arrêt", "    if math.abs(kmh) < W.BRAKE_KMH then return false end\n", "" },
    { "un seul coup de frein par contrôle", "            cur:setForceBrake()\n", "" },
    { "marche arrière : seuil de la marche avant", "    return art >= W.BRAKE_REVERSE_DEG\n", "    return art >= W.BRAKE_DEG\n" },
    { "freins gardés par un passager", "if cur == braking and cur:getDriver() == player then", "if cur == braking then" },
    { "freins jamais relâchés", "    else\n        st.braking = nil\n    end\n", "    end\n" },
    { "message jamais affiché", "    HaloTextHelper.addBadText(player, getText(key))\n", "" },
    { "passager prévenu aussi", "if v == nil or v:getDriver() ~= player then", "if v == nil then" },
    { "toute remorque", "if v:getScriptName() ~= W.TRACTOR and t:getScriptName() ~= W.TRAILER then return nil, nil end", "" },
    { "plus de réarmement (message à chaque contrôle)", "        st.tight, st.at = true, now\n", "        st.at = now\n" },
    { "pas d'attente de 4 s", "    if st.at ~= nil and now - st.at < W.COOLDOWN_MS then return nil end\n", "" },
    { "marche arrière ignorée", "    elseif kmh <= -W.REVERSE_KMH and", "    elseif false and" },
    { "angle avec la hauteur (y) au lieu de z", "fa:x(), fa:z(), fb:x(), fb:z()", "fa:x(), fa:y(), fb:x(), fb:y()" },
    { "joueurs distants aussi", "if player == nil or not player:isLocalPlayer() then return end", "if player == nil then return end" },
    { "accroché deux fois au rechargement", "if not W.installed then", "if true then" },
}

local src = readAll(FILE)
print("== test_convoi : avertissement du convoi (KV_ConvoyWarn.lua)")
local fails = runAll(src, false)
if fails > 0 then
    print("test_convoi : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_convoi : " .. #CASES .. " cas OK")
if WANT_MUT then
    local caught = 0
    for _, m in ipairs(MUTATIONS) do
        local a, b = src:find(m[2], 1, true)
        if not a then
            print("  mutation introuvable : " .. m[1])
            os.exit(1)
        end
        local broken = src:sub(1, a - 1) .. m[3] .. src:sub(b + 1)
        local okLoad = load(broken, "=mutant", "t", {})
        local f = (okLoad == nil) and 1 or runAll(broken, true)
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
