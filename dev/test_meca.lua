-- Banc hors jeu du tracteur M1070 dessiné dans la fenêtre de mécanique (Knox Visitor 0.6.1, choix Q14 = C) :
--   client/KnoxVisitor/KV_ConvoyMechanics.lua   CarList du tracteur, entrées ajoutées pour la roue de secours et
--                                               l'essieu animé, rectangle de survol de chaque pièce ;
--   media/ui/vehicles/mechanic overlay/kvm1070_*.png   le schéma et une image par pièce.
--
-- Le jeu est remplacé par un faux ISCarMechanicsOverlay fait comme celui du jeu 42.23
-- (media/lua/client/Vehicles/ISUI/ISCarMechanicsOverlay.lua : CarList, PartList[id] = { img, x, y, x2, y2, vehicles }).
-- Si le jeu est installé, sa vraie PartList est lue (nom de l'image de chaque pièce), ainsi que ses gabarits de
-- véhicule (media/scripts/generated/vehicles/template_*.txt) pour connaître toutes les pièces du tracteur.
--
-- Ce que le banc vérifie :
--   - le schéma et chaque image : PNG de 263 x 600 (la taille du schéma du jeu, dessiné à x = 10, y = 0) ;
--   - chaque rectangle : dans le schéma, non vide, pour une pièce que le jeu dessine (id dans sa PartList, ou une des
--     nôtres) et dont l'image existe ;
--   - chaque pièce du tracteur que le jeu dessine a son rectangle et son image (sinon : image manquante en jeu) ;
--   - install : rend faux sans les tables du jeu ; deux appels ne doublent rien ; les rectangles des autres véhicules
--     et ceux du jeu (x, y, x2, y2 de l'entrée) restent tels quels ; nos deux pièces n'écrasent pas une entrée
--     existante.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_meca.lua [dossier media du mod]               tous les cas
--   lua dev/test_meca.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end
local GAME = (os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media"
local OVERLAY = MEDIA .. "/ui/vehicles/mechanic overlay/"
local W, H = 263, 600
local NOTED = false

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end
local function readMaybe(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("a")
    f:close()
    return s
end

local ORIG = {
    lua = readAll(MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyMechanics.lua"),
    script = readAll(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt"),
}
local SRC = ORIG

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

-- Taille d'un PNG (en-tête IHDR), nil si ce n'est pas un PNG.
local function pngSize(path)
    local s = readMaybe(path)
    if not s or s:sub(1, 8) ~= "\137PNG\r\n\26\n" or s:sub(13, 16) ~= "IHDR" then return nil end
    return string.unpack(">I4", s, 17), string.unpack(">I4", s, 21)
end

-- La PartList du jeu (img de chaque id), ou une liste de repli tirée du jeu 42.23 si le jeu n'est pas là.
local GAME_IMG = {}
local overlaySrc = readMaybe(GAME .. "/lua/client/Vehicles/ISUI/ISCarMechanicsOverlay.lua")
if overlaySrc then
    for id, img in overlaySrc:gmatch('PartList%["([%w_]+)"%]%s*=%s*{%s*img%s*=%s*"([%w_]+)"') do GAME_IMG[id] = img end
else
    GAME_IMG = {
        Battery = "battery", BrakeFrontLeft = "brake_front_left", BrakeFrontRight = "brake_front_right",
        BrakeRearLeft = "brake_rear_left", BrakeRearRight = "brake_rear_right", DoorFrontLeft = "door_front_left",
        DoorFrontRight = "door_front_right", Engine = "engine", EngineDoor = "hood", GasTank = "gastank",
        HeadlightLeft = "headlight_left", HeadlightRight = "headlight_right", Muffler = "muffler",
        SuspensionFrontLeft = "suspension_front_left", SuspensionFrontRight = "suspension_front_right",
        SuspensionRearLeft = "suspension_rear_left", SuspensionRearRight = "suspension_rear_right",
        TireFrontLeft = "wheel_front_left", TireFrontRight = "wheel_front_right", TireRearLeft = "wheel_rear_left",
        TireRearRight = "wheel_rear_right", TruckBed = "trunk", WindowFrontLeft = "window_front_left",
        WindowFrontRight = "window_front_right", Windshield = "window_windshield",
    }
end

-- Le texte entre « <début> { » et son accolade fermante.
local function block(src, start)
    local a = src:find(start, 1, true)
    if not a then return nil end
    local open = src:find("{", a, true)
    local depth, i = 0, open
    while i <= #src do
        local c = src:sub(i, i)
        if c == "{" then depth = depth + 1 elseif c == "}" then depth = depth - 1; if depth == 0 then return src:sub(open, i) end end
        i = i + 1
    end
    return nil
end

-- Les parties d'un gabarit du jeu (template vehicle <nom>), sans les « Brake* » génériques.
local function templateParts(name)
    local f = io.popen('grep -rlw "template vehicle ' .. name .. '" "' .. GAME .. '/scripts" 2>/dev/null')
    local path = f and f:read("l")
    if f then f:close() end
    if not path then return nil end
    local b = block(readAll(path), "template vehicle " .. name)
    local t = {}
    for id in (b or ""):gmatch("\n%s*part%s+([%w_]+)%s*\n") do t[#t + 1] = id end
    return t
end

-- Les pièces du tracteur : « part X » de son bloc, « template = G/part/X », et les gabarits entiers si le jeu est là.
local function tractorParts(script)
    local b = assert(block(script, "vehicle KV_ArmyTractor"), "bloc du tracteur introuvable")
    b = b:gsub("/%*.-%*/", "")   -- les commentaires du script (« template = X » dans un commentaire)
    local ids, whole = {}, {}
    for id in b:gmatch("\n%s*part%s+([%w_]+)") do ids[id] = true end
    for line in b:gmatch("template%s*=%s*([%w_/]+)") do
        local only = line:match("/part/([%w_]+)$")
        if only then ids[only] = true else whole[#whole + 1] = line end
    end
    local resolved = true
    for _, name in ipairs(whole) do
        local parts = templateParts(name)
        if parts then for _, id in ipairs(parts) do ids[id] = true end else resolved = false end
    end
    return ids, resolved
end

-- Charge le module avec un faux ISCarMechanicsOverlay (nil : pas de tables du jeu).
local function loadModule(overlay)
    local onGameStart = {}
    local env = setmetatable({
        ISCarMechanicsOverlay = overlay,
        Events = { OnGameStart = { Add = function(fn) onGameStart[#onGameStart + 1] = fn end } },
    }, { __index = _G })
    env.KnoxVisitor = nil
    local chunk = assert(load(SRC.lua, "KV_ConvoyMechanics.lua", "t", env))
    chunk()
    return env.KnoxVisitor.ConvoyMechanics, onGameStart, env
end

local function fakeOverlay()
    local O = { CarList = { ["Base.CarNormal"] = { imgPrefix = "4door_", x = 10, y = 0 } }, PartList = {} }
    for id, img in pairs(GAME_IMG) do
        O.PartList[id] = { img = img, x = 1, y = 2, x2 = 3, y2 = 4, vehicles = { ["4door_"] = { x = 5, y = 6, x2 = 7, y2 = 8 } } }
    end
    return O
end

-- ---------------------------------------------------------------------------------------------------------------------

case("le schéma et chaque image : PNG de 263 x 600", function()
    local M = loadModule(fakeOverlay())
    local w, h = pngSize(OVERLAY .. M.PREFIX .. "base.png")
    expect(w == W and h == H, "schéma : " .. tostring(w) .. " x " .. tostring(h))
    for id in pairs(M.RECTS) do
        local img = M.OWN[id] or GAME_IMG[id]
        expect(img, id .. " : pièce que le jeu ne dessine pas (ni dans sa PartList, ni une des nôtres)")
        local iw, ih = pngSize(OVERLAY .. M.PREFIX .. img .. ".png")
        expect(iw == W and ih == H, id .. " : image " .. M.PREFIX .. img .. ".png absente ou pas en 263 x 600")
    end
end)

case("chaque rectangle est dans le schéma et non vide", function()
    local M = loadModule(fakeOverlay())
    local n = 0
    for id, r in pairs(M.RECTS) do
        n = n + 1
        expect(#r == 4, id .. " : 4 nombres")
        expect(r[1] < r[3] and r[2] < r[4], id .. " : rectangle vide ou retourné")
        expect(r[1] >= 10 and r[3] <= 10 + W and r[2] >= 0 and r[4] <= H, id .. " : hors du schéma (x 10..273, y 0..600)")
    end
    expect(n == 27, "27 pièces attendues, " .. n .. " trouvées")
end)

case("les pneus arrière et l'essieu animé : une ligne de roues chacun, dans l'ordre, sans chevauchement", function()
    local M = loadModule(fakeOverlay())
    local a, m, b = M.RECTS.TireRearLeft, M.RECTS.KV_MidAxle, M.RECTS.TireRearRight
    expect(a[4] <= m[2] and m[4] <= b[2], "ordre de haut en bas : TireRearLeft, KV_MidAxle, TireRearRight")
    expect(a[1] == m[1] and m[1] == b[1] and a[3] == m[3] and m[3] == b[3], "les trois lignes ont la même largeur")
end)

case("chaque pièce du tracteur que le jeu dessine a son rectangle", function()
    local M = loadModule(fakeOverlay())
    local ids, resolved = tractorParts(SRC.script)
    local missing = {}
    for id in pairs(ids) do
        if (GAME_IMG[id] or M.OWN[id]) and not M.RECTS[id] then missing[#missing + 1] = id end
    end
    table.sort(missing)
    expect(#missing == 0, "sans rectangle (image manquante en jeu) : " .. table.concat(missing, ", "))
    if not resolved and not NOTED then NOTED = true; print("  (jeu absent : gabarits entiers non lus)") end
    expect(not resolved or ids.BrakeRearRight and ids.HeadlightRearLeft, "gabarits du jeu mal lus (Brake, Headlight)")
    for id in pairs(M.OWN) do expect(ids[id], id .. " : pièce du mod absente du script du tracteur") end
end)

case("install : faux sans les tables du jeu, rien ne plante", function()
    local M = loadModule(nil)
    expect(M.install() == false, "install sans ISCarMechanicsOverlay doit rendre faux")
    local M2 = loadModule({ CarList = {} })
    expect(M2.install() == false, "install sans PartList doit rendre faux")
end)

case("install : CarList, nos pièces, nos rectangles ; le reste intact", function()
    local O = fakeOverlay()
    local M, starts = loadModule(O)
    expect(#starts == 1, "OnGameStart : un gestionnaire")
    local car = O.CarList[M.SCRIPT]
    expect(car and car.imgPrefix == M.PREFIX and car.x == 10 and car.y == 0, "CarList du tracteur")
    expect(O.CarList["Base.CarNormal"].imgPrefix == "4door_", "les autres véhicules gardent leur schéma")
    for id, img in pairs(M.OWN) do
        expect(O.PartList[id] and O.PartList[id].img == img, id .. " : entrée ajoutée avec son image")
    end
    for id, r in pairs(M.RECTS) do
        local v = O.PartList[id].vehicles[M.PREFIX]
        expect(v and v.x == r[1] and v.y == r[2] and v.x2 == r[3] and v.y2 == r[4], id .. " : rectangle posé")
        if GAME_IMG[id] then
            local e = O.PartList[id]
            expect(e.x == 1 and e.y == 2 and e.x2 == 3 and e.y2 == 4, id .. " : rectangle du jeu changé")
            local o = e.vehicles["4door_"]
            expect(o.x == 5 and o.y2 == 8, id .. " : rectangle d'un autre véhicule changé")
        end
    end
end)

case("install deux fois (chargement puis OnGameStart) : rien en double, rien d'écrasé", function()
    local O = fakeOverlay()
    O.PartList.KV_SpareTire = { img = "autre", vehicles = { x_ = { x = 1, y = 1, x2 = 2, y2 = 2 } } }
    local M, starts = loadModule(O)
    starts[1]()
    expect(M.install() == true, "install rend vrai")
    expect(O.PartList.KV_SpareTire.img == "autre", "une entrée déjà là n'est pas remplacée")
    expect(O.PartList.KV_SpareTire.vehicles.x_ ~= nil, "ses autres véhicules restent")
    local n = 0
    for _ in pairs(O.PartList.Battery.vehicles) do n = n + 1 end
    expect(n == 2, "Battery : 2 véhicules (4door_, le nôtre), " .. n .. " trouvés")
end)

case("rechargement du fichier (même session) : un seul gestionnaire OnGameStart", function()
    local O = fakeOverlay()
    local onGameStart = {}
    local env = setmetatable({
        ISCarMechanicsOverlay = O,
        Events = { OnGameStart = { Add = function(fn) onGameStart[#onGameStart + 1] = fn end } },
    }, { __index = _G })
    env.KnoxVisitor = nil
    assert(load(SRC.lua, "a", "t", env))()
    assert(load(SRC.lua, "b", "t", env))()
    expect(#onGameStart == 1, "deux chargements : " .. #onGameStart .. " gestionnaires")
end)

-- ---------------------------------------------------------------------------------------------------------------------

local function runAll(quiet)
    local fails = {}
    for _, c in ipairs(CASES) do
        local ok, err = pcall(c.fn)
        if not ok then fails[#fails + 1] = c.name .. " : " .. tostring(err) end
        if not quiet then print((ok and "OK   " or "ÉCHEC ") .. c.name .. (ok and "" or ("\n      " .. tostring(err)))) end
    end
    return fails
end

local function mutate(src, old, new)
    local a, b = src:find(old, 1, true)
    assert(a, "ancre de mutation absente : " .. old)
    return src:sub(1, a - 1) .. new .. src:sub(b + 1)
end

local MUTATIONS = {
    { "lua", "O.CarList[M.SCRIPT] = { imgPrefix = M.PREFIX, x = 10, y = 0 }", "" },
    { "lua", "imgPrefix = M.PREFIX, x = 10", "imgPrefix = M.PREFIX, x = 0" },
    { "lua", "if O.PartList[id] == nil then O.PartList[id] = { img = img, vehicles = {} } end",
      "O.PartList[id] = { img = img, vehicles = {} }" },
    { "lua", "if O.PartList[id] == nil then O.PartList[id] = { img = img, vehicles = {} } end", "" },
    { "lua", "e.vehicles[M.PREFIX] = { x = r[1], y = r[2], x2 = r[3], y2 = r[4] }",
      "e.vehicles = { [M.PREFIX] = { x = r[1], y = r[2], x2 = r[3], y2 = r[4] } }" },
    { "lua", "e.vehicles[M.PREFIX] = { x = r[1], y = r[2], x2 = r[3], y2 = r[4] }",
      "e.x, e.y, e.x2, e.y2 = r[1], r[2], r[3], r[4]" },
    { "lua", "if O == nil or type(O.CarList) ~= \"table\" or type(O.PartList) ~= \"table\" then return false end", "" },
    { "lua", "if not M.hooked then", "if true then" },
    { "lua", "KV_MidAxle = \"midaxle\"", "KV_MidAxle = \"mid_axle\"" },
    { "lua", "KV_SpareTire = \"spare\", ", "" },
    { "lua", "    Battery               = { 226, 223, 269, 254 },\n", "" },
    { "lua", "TireRearRight         = {  80, 483, 202, 545 }", "TireRearRight         = {  80, 483, 202, 645 }" },
    { "lua", "KV_MidAxle            = {  80, 406, 202, 469 }", "KV_MidAxle            = {  80, 470, 202, 500 }" },
    { "lua", "WindowFrontLeft       = {  88, 201,  97, 234 }", "WindowFrontLeft       = {  97, 201,  88, 234 }" },
    { "lua", "M.PREFIX = \"kvm1070_\"", "M.PREFIX = \"kvm1070\"" },
}

if WANT_MUT then
    local caught, total = 0, 0
    for i, m in ipairs(MUTATIONS) do
        total = total + 1
        SRC = { lua = ORIG.lua, script = ORIG.script }
        SRC[m[1]] = mutate(ORIG[m[1]], m[2], m[3])
        local fails = runAll(true)
        if #fails > 0 then caught = caught + 1 else print("NON ATTRAPÉE " .. i .. " : " .. m[2]) end
    end
    SRC = ORIG
    print(string.format("mutations attrapées : %d/%d", caught, total))
    os.exit(caught == total and 0 or 1)
end

local fails = runAll(false)
if #fails == 0 then print(string.format("test_meca : %d cas OK", #CASES))
else print(string.format("test_meca : %d cas, %d échec(s)", #CASES, #fails)) end
os.exit(#fails == 0 and 0 or 1)
