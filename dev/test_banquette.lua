-- Banc hors jeu de la banquette de l'équipage du tracteur M1070 (Knox Visitor 0.6.1, 4 places au lieu de 2) :
--   shared/KnoxVisitor/KV_ConvoySeats.lua   les deux sièges donnés une seule fois aux tracteurs posés avant la 0.6.1
--                                           (une marque par pièce dans le ModData du tracteur) ;
--   client/KnoxVisitor/KV_ConvoySeatsClient.lua  monter sur la banquette depuis le dehors : le changement de place que
--                                           le jeu met en file sans place de départ la reçoit (ISSwitchVehicleSeat) ;
--   scripts/KnoxVisitor/KV_Convoy.txt       seats = 4, le gabarit PassengerSeat4, les places RearLeft et RearRight sur
--                                           la banquette de la cabine, prises par la porte avant de leur côté (sans
--                                           position dehors, un joueur reconnecté à l'arrière n'était assis que dans
--                                           son jeu : banc du 17/12/2026), et leurs pièces Seat*.
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode ou une globale absente plante avec son nom), d'après le
-- jeu 42.23 (media/lua/server/Vehicles/Vehicles.lua : Vehicles.Create.Default ; VehicleUtils.createPartInventoryItem ;
-- BaseVehicle : getModData, getId, transmitPartItem ; VehiclePart : getId, getInventoryItem, setInventoryItem) :
--   - un serveur dédié (isServer vrai), le jeu d'un joueur (isClient vrai) ou une partie solo (les deux faux) ;
--   - transmitPartItem chez un joueur ou en solo : faute (rien à envoyer) ;
--   - le remplacement du tracteur d'un convoi d'avant la 0.6.0 (KV_SiteServer.lua, giveState) recopie le ModData du
--     véhicule et l'objet de chaque pièce : le banc le refait.
-- Le script est lu tel quel : places et sièges, positions dans la banquette dessinée (dev/blender/m1070.py), et, si le
-- jeu est installé, ses gabarits (PassengerSeat4, Seat) et la petite voiture à deux portes qui sert de modèle.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_banquette.lua [dossier media du mod]               tous les cas
--   lua dev/test_banquette.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end
local GAME = (os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media"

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
    lua = readAll(MEDIA .. "/lua/shared/KnoxVisitor/KV_ConvoySeats.lua"),
    script = readAll(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt"),
    client = readAll(MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoySeatsClient.lua"),
}
local SRC = ORIG

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : absent " .. tostring(k), 2) end })
end

-- Le texte entre « <début> { » et son accolade fermante.
local function block(text, pattern, init)
    local a, b = text:find(pattern, init)
    if not a then return nil end
    local depth, i = 0, b
    while i <= #text do
        local c = text:sub(i, i)
        if c == "{" then depth = depth + 1 elseif c == "}" then
            depth = depth - 1
            if depth == 0 then return text:sub(a, i) end
        end
        i = i + 1
    end
    return nil
end
local function stripComments(t) return (t:gsub("/%*.-%*/", "")) end
local function nums(s)
    local t = {}
    for n in s:gmatch("[-%d%.]+") do table.insert(t, tonumber(n)) end
    return t
end

-- ---------------------------------------------------------------- faux jeu
local SEAT = "Base.NormalCarSeat"
local IDS = { "SeatRearLeft", "SeatRearRight" }

-- kind : "server", "client", "solo" ; opts.items : objets déjà posés, par id ; opts.md : ModData du tracteur
local function newGame(kind, opts)
    opts = opts or {}
    local G = { faults = {}, sent = {}, logs = {}, gave = 0, parts = {} }
    local function fault(msg) table.insert(G.faults, msg) end
    local items = {}
    for k, v in pairs(opts.items or {}) do items[k] = v end
    local function newPart(id)
        return strict("VehiclePart", {
            getId = function() return id end,
            getInventoryItem = function() return items[id] end,
            setInventoryItem = function(_, it) items[id] = it end,
        })
    end
    for _, id in ipairs({ "SeatFrontLeft", "SeatRearLeft", "SeatRearRight" }) do G.parts[id] = newPart(id) end
    local md = opts.md or {}
    G.md = md
    local vehicle = strict("BaseVehicle", {
        getModData = function() return md end,
        getId = function() return opts.id or 254 end,
        transmitPartItem = function(_, p)
            if kind ~= "server" then fault("transmitPartItem hors du serveur") end
            table.insert(G.sent, p:getId())
        end,
        transmitModData = function() fault("transmitModData : la marque n'est lue que par le serveur") end,
    })
    G.vehicle = vehicle
    local function newItem(full)
        return strict("InventoryItem", { getFullType = function() return full end })
    end
    G.newItem = newItem
    local env = {
        print = function(s) table.insert(G.logs, s) end,
        tostring = tostring, type = type, pairs = pairs, ipairs = ipairs,
        isServer = function() return kind == "server" end,
        isClient = function() return kind == "client" end,
    }
    local function create(p)
        G.gave = G.gave + 1
        if p:getInventoryItem() == nil then p:setInventoryItem(newItem(SEAT)) end
        return p:getInventoryItem()
    end
    if not opts.noCreateDefault then
        env.Vehicles = strict("Vehicles", { Create = strict("Vehicles.Create", {
            Default = function(v, p)
                if v ~= vehicle then fault("Create.Default : autre véhicule") end
                create(p)
            end,
        }) })
    end
    env.VehicleUtils = strict("VehicleUtils", { createPartInventoryItem = create })
    env.KnoxVisitor = {}
    -- une globale absente se lit nil dans le jeu ; le mod ne lit ainsi que Vehicles (Lua du serveur), testée avant
    setmetatable(env, { __index = function(_, k)
                            if k == "Vehicles" then return nil end
                            error("globale absente : " .. tostring(k), 2)
                        end,
                        __newindex = function(t, k, v) rawset(t, k, v) end })
    local chunk, err = load(SRC.lua, "=KV_ConvoySeats.lua", "t", env)
    if not chunk then error("chargement : " .. tostring(err)) end
    chunk()
    G.S = env.KnoxVisitor.ConvoySeats
    -- le jeu appelle init pour chaque pièce qui le déclare, à chaque chargement
    G.load = function() for _, id in ipairs(IDS) do G.S.init(vehicle, G.parts[id]) end end
    G.item = function(id) return items[id] end
    G.items = items
    return G
end

local function noFault(G) expect(#G.faults == 0, "fautes : " .. table.concat(G.faults, " ; ")) end

-- giveState de KV_SiteServer.lua : l'objet de chaque pièce et le ModData du véhicule passent au tracteur neuf.
local function refit(old, kind)
    local new = newGame(kind, { md = {}, items = old.items, id = 255 })
    for k, v in pairs(old.md) do new.md[k] = v end
    return new
end

-- ---------------------------------------------------------------- cas
case("tracteur neuf : les sièges de create restent, marques posées, rien d'autre", function()
    local G = newGame("server", { items = { SeatRearLeft = "siège A", SeatRearRight = "siège B" } })
    G.load()
    noFault(G)
    expect(G.item("SeatRearLeft") == "siège A" and G.item("SeatRearRight") == "siège B", "objet changé")
    expect(G.md.KV_seat_SeatRearLeft == true and G.md.KV_seat_SeatRearRight == true, "marques absentes")
    expect(G.gave == 0 and #G.sent == 0, "siège redonné ou envoyé à un tracteur neuf")
end)

case("tracteur d'avant la 0.6.1 (dédié) : deux sièges, envoyés, une fois", function()
    local G = newGame("server")
    G.load()
    noFault(G)
    for _, id in ipairs(IDS) do
        expect(G.item(id) ~= nil and G.item(id):getFullType() == SEAT, "pas de siège sur " .. id)
    end
    expect(table.concat(G.sent, ",") == "SeatRearLeft,SeatRearRight", "pas envoyés : " .. table.concat(G.sent, ","))
    expect(#G.logs == 2 and G.logs[1]:find("SeatRearLeft", 1, true) and G.logs[1]:find("given once", 1, true),
           "journal : " .. tostring(G.logs[1]))
    G.load()                                   -- chargement suivant
    expect(G.gave == 2 and #G.sent == 2, "sièges donnés deux fois")
end)

case("un siège démonté par un joueur ne revient pas ; l'autre reste", function()
    local G = newGame("server")
    G.load()
    G.parts.SeatRearRight:setInventoryItem(nil)    -- démonté (ISUninstallVehiclePart)
    G.load()
    noFault(G)
    expect(G.item("SeatRearRight") == nil, "le siège est revenu")
    expect(G.item("SeatRearLeft") ~= nil, "l'autre siège a disparu")
    expect(G.gave == 2, "siège redonné")
end)

case("marques séparées : un tracteur qui n'a reçu qu'un siège reçoit l'autre", function()
    local G = newGame("server", { md = { KV_seat_SeatRearLeft = true } })
    G.load()
    noFault(G)
    expect(G.item("SeatRearLeft") == nil, "siège redonné malgré sa marque")
    expect(G.item("SeatRearRight") ~= nil, "le siège sans marque n'a pas été donné")
end)

case("sièges démontés puis tracteur remplacé (convoi d'avant la 0.6.0) : pas de sièges neufs", function()
    local old = newGame("server")
    old.load()
    old.parts.SeatRearLeft:setInventoryItem(nil)
    old.parts.SeatRearRight:setInventoryItem(nil)
    local new = refit(old, "server")
    new.load()
    noFault(new)
    expect(new.item("SeatRearLeft") == nil and new.item("SeatRearRight") == nil, "sièges neufs après le remplacement")
    expect(new.gave == 0, "Create.Default appelé")
end)

case("sièges gardés puis tracteur remplacé : les mêmes, pas d'autres", function()
    local old = newGame("server")
    old.load()
    local a = old.item("SeatRearLeft")
    local new = refit(old, "server")
    new.load()
    noFault(new)
    expect(new.item("SeatRearLeft") == a and new.gave == 0, "siège changé ou redonné")
end)

case("jeu d'un joueur : ne fait rien (le serveur donne et envoie)", function()
    local G = newGame("client")
    G.load()
    noFault(G)
    expect(G.item("SeatRearLeft") == nil and G.gave == 0, "siège posé chez un joueur")
    expect(next(G.md) == nil, "marque posée chez un joueur")
end)

case("solo : deux sièges, sans rien envoyer", function()
    local G = newGame("solo")
    G.load()
    noFault(G)
    expect(G.item("SeatRearLeft") ~= nil and G.item("SeatRearRight") ~= nil, "pas de sièges en solo")
    expect(#G.sent == 0, "envoyé en solo")
end)

case("repli sans Vehicles.Create.Default : l'objet du jeu", function()
    local G = newGame("server", { noCreateDefault = true })
    G.load()
    noFault(G)
    expect(G.item("SeatRearLeft") ~= nil and G.item("SeatRearLeft"):getFullType() == SEAT, "pas d'objet par le repli")
end)

case("une autre pièce qui appellerait init : rien", function()
    local G = newGame("server")
    G.S.init(G.vehicle, G.parts.SeatFrontLeft)
    noFault(G)
    expect(G.item("SeatFrontLeft") == nil and G.gave == 0 and next(G.md) == nil, "siège avant touché")
end)

-- ---------------------------------------------------------------- le script
local function tractor()
    local text = stripComments(SRC.script)
    local t = block(text, "vehicle%s+KV_ArmyTractor%s*{")
    expect(t ~= nil, "véhicule KV_ArmyTractor introuvable")
    return t
end

-- La banquette dessinée (dev/blender/m1070.py, banquette et casque ; cabine : CAB_X 1,21, MUR 0,08, Z_CAB0 0,55) :
-- assise de z 0,65 à 1,11, dessus à y 2,08 du modèle, demi-largeur 1,09 ; casque posé dessus à x 0,55 (rayon 0,13).
local BENCH = { x = 1.09, z0 = 0.65, z1 = 1.11, top = 2.08, helmet = 0.55 }

case("script : 4 places, gabarit PassengerSeat4", function()
    local t = tractor()
    expect(t:find("seats%s*=%s*4%s*,"), "seats = 4")
    expect(t:find("template%s*=%s*PassengerSeat4%s*,"), "gabarit PassengerSeat4 (passages d'une place à l'autre)")
    expect(not t:find("template%s*=%s*PassengerSeat2%s*,"), "PassengerSeat2 gardé")
end)

case("script : places arrière sur la banquette, prises par la porte avant de leur côté", function()
    local t = tractor()
    local front = block(t, "passenger%s+FrontLeft%s*{")
    local fin = nums(block(front, "position%s+inside%s*{"):match("offset%s*=%s*([^,]+),"))
    for _, id in ipairs({ "RearLeft", "RearRight" }) do
        local p = block(t, "passenger%s+" .. id .. "%s*{")
        expect(p ~= nil, "place " .. id .. " absente")
        local inside = block(p, "position%s+inside%s*{")
        expect(inside ~= nil, id .. " : position inside")
        local o = nums(inside:match("offset%s*=%s*([^,]+),"))
        expect(#o == 3, id .. " : offset")
        expect(math.abs(o[1]) <= BENCH.x - 0.25, id .. " : hors de la banquette en x (" .. o[1] .. ")")
        expect(o[3] >= BENCH.z0 + 0.25 and o[3] <= BENCH.z1, id .. " : hors de l'assise en z (" .. o[3] .. ")")
        -- même écart à l'assise que les places avant (assise 2,12 -> y 1,70)
        expect(math.abs(o[2] - (fin[2] - (2.12 - BENCH.top))) < 0.011, id .. " : hauteur " .. o[2])
        expect(math.abs(o[1] - BENCH.helmet) >= 0.40, id .. " : assis sur le casque de la banquette")
        -- la place avant du même côté : sa porte, sa zone, sa position dehors
        local side = (id == "RearLeft") and "FrontLeft" or "FrontRight"
        local fp = block(t, "passenger%s+" .. side .. "%s*{")
        local fo = block(fp, "position%s+outside%s*{")
        local out = block(p, "position%s+outside%s*{")
        expect(out ~= nil, id .. " : position dehors absente (le gabarit garderait la sienne, à 0,6 du centre)")
        local oo, foo = nums(out:match("offset%s*=%s*([^,]+),") or ""), nums(fo:match("offset%s*=%s*([^,]+),"))
        expect(#oo == 3 and oo[1] == foo[1] and oo[2] == foo[2] and oo[3] == foo[3],
               id .. " : position dehors pas celle de la porte " .. side)
        expect(out:find("area%s*=%s*Seat" .. side .. "%s*,"), id .. " : zone dehors pas celle de " .. side)
        expect(p:find("door%s*=%s*Door" .. side .. "%s*,"), id .. " : pas la porte " .. side ..
               " (on monterait sans ouvrir, porte verrouillée comprise)")
        expect(p:match("\n%s*area%s*=%s*Seat" .. side .. "%s*,"), id .. " : zone de la place pas celle de " .. side)
        expect(not block(t, "area%s+Seat" .. id .. "%s*{"), id .. " : zone à part")
    end
    local l = nums(block(block(t, "passenger%s+RearLeft%s*{"), "position%s+inside%s*{"):match("offset%s*=%s*([^,]+),"))
    local r = nums(block(block(t, "passenger%s+RearRight%s*{"), "position%s+inside%s*{"):match("offset%s*=%s*([^,]+),"))
    expect(l[1] - r[1] >= 0.50, "places arrière l'une sur l'autre")
    expect(l[1] > r[1], "gauche et droite inversées")
end)

case("script : chaque place a son siège (le jeu lit son conteneur pour dormir)", function()
    local t = tractor()
    for _, id in ipairs({ "FrontLeft", "FrontRight", "RearLeft", "RearRight" }) do
        expect(t:find("template%s*=%s*Seat/part/Seat" .. id .. "%s*,"), "pas de siège Seat" .. id)
    end
    for _, id in ipairs(IDS) do
        local p = block(t, "part%s+" .. id .. "%s*{")
        expect(p ~= nil, "pièce " .. id .. " absente")
        expect(p:find("create%s*=%s*Vehicles%.Create%.Default%s*,"), id .. " : create")
        expect(p:find("init%s*=%s*KnoxVisitor%.ConvoySeats%.init%s*,"), id .. " : init")
        expect(not p:find("itemType"), id .. " : liste d'objets changée")
        -- 0.7.2 : sa zone existe (celle du gabarit, Seat<place>, n'est pas dans le tracteur : on ne pouvait ni le démonter ni le poser)
        local zone = p:match("\n%s*area%s*=%s*([%w_]+)%s*,")
        expect(zone == (id == "SeatRearLeft" and "SeatFrontLeft" or "SeatFrontRight"), id .. " : zone " .. tostring(zone))
        expect(block(t, "area%s+" .. zone .. "%s*{"), id .. " : zone " .. zone .. " absente du tracteur")
    end
end)

case("jeu : gabarits et petite voiture à deux portes", function()
    local tp = readMaybe(GAME .. "/scripts/generated/vehicles/template_passenger.txt")
    local ts = readMaybe(GAME .. "/scripts/generated/vehicles/template_seat.txt")
    local small = readMaybe(GAME .. "/scripts/generated/vehicles/vehicle_car_small.txt")
    local wo = readMaybe(GAME .. "/lua/client/ISUI/ISWorldObjectContextMenu.lua")
    if not (tp and ts and small and wo) then print("    (jeu absent : cas sauté)"); return end
    local s4 = block(tp, "template%s+vehicle%s+PassengerSeat4%s*{")
    expect(s4 and s4:find("template%s*=%s*PassengerSeat2%s*,"), "PassengerSeat4 ne reprend plus PassengerSeat2")
    for _, id in ipairs({ "FrontLeft", "FrontRight" }) do
        local p = block(s4, "passenger%s+" .. id .. "%s*{")
        expect(p and p:find("switchSeat%s+RearLeft") and p:find("switchSeat%s+RearRight"), id .. " : pas de passage")
    end
    local rl = block(s4, "passenger%s+RearLeft%s*{")
    expect(rl and rl:find("switchSeat%s+FrontLeft") and rl:find("switchSeat%s+FrontRight"), "RearLeft : pas de sortie")
    local seat = block(ts, "template%s+vehicle%s+Seat%s*{")
    for _, id in ipairs(IDS) do expect(block(seat, "part%s+" .. id .. "%s*{"), "gabarit Seat sans " .. id) end
    local sr = block(seat, "part%s+Seat%*%s*{")
    expect(sr and sr:find("itemType%s*=%s*Base%.NormalCarSeat"), "siège du jeu changé")
    -- le modèle : la petite voiture à deux portes, places arrière sans position dehors
    local c = block(small, "passenger%s+RearLeft%s*{")
    expect(c and block(c, "position%s+outside%s*{"):match("{%s*}"), "la petite voiture a changé ses places arrière")
    expect(wo:find("getPartForSeatContainer(vehicle:getSeat(playerObj))", 1, true),
           "getBedQuality ne lit plus le siège : revoir le commentaire de KV_Convoy.txt")
end)

-- ---------------------------------------------------------------- monter du dehors (jeu d'un joueur)
-- ISSwitchVehicleSeat du jeu (client/Vehicles/TimedActions/ISSwitchVehicleSeat.lua) : new note la place de départ du
-- joueur à la création (aucune s'il est dehors) ; isValid compare cette place à la place actuelle.
local function newClient()
    local G = { started = {}, calls = 0 }
    local A = {}
    A.isValid = function(self)
        G.calls = G.calls + 1
        local v = self.character:getVehicle()
        return v ~= nil and v:getSeat(self.character) ~= -1 and self.seatFrom == v:getSeat(self.character)
    end
    G.A = A
    G.W = { exitSeat = function(self, seat) table.insert(G.exits, seat); return "jeu" end }
    G.exits = {}
    local env = {
        print = function(s) G.printed = s end,
        tostring = tostring, type = type, pairs = pairs, ipairs = ipairs, pcall = pcall,
        ISSwitchVehicleSeat = A,
        ISVehicleSeatUI = G.W,
        Events = { OnGameStart = { Add = function(f) table.insert(G.started, f) end } },
        KnoxVisitor = {},
    }
    setmetatable(env, { __index = function(_, k) error("globale absente : " .. tostring(k), 2) end })
    local chunk, err = load(SRC.client, "=KV_ConvoySeatsClient.lua", "t", env)
    if not chunk then error("chargement : " .. tostring(err)) end
    chunk()
    G.C = env.KnoxVisitor.ConvoySeatsClient
    -- un joueur assis à la place « seat » d'un véhicule de script « script » (nil : dehors)
    G.player = function(script, seat)
        local v = script and strict("BaseVehicle", {
            getScriptName = function() return script end,
            getSeat = function() return seat end,
        })
        return strict("IsoPlayer", { getVehicle = function() return v end })
    end
    -- l'action telle que le jeu la crée (seatFrom nil : créée dehors), puis testée une fois le joueur assis
    G.valid = function(chr, seatFrom, seatTo)
        local action = { character = chr, seatFrom = seatFrom, seatTo = seatTo or 3 }
        return A.isValid(action), action
    end
    return G
end

case("monter du dehors : la place de départ lue une fois assis dans le tracteur", function()
    local G = newClient()
    local ok, a = G.valid(G.player("Base.KV_ArmyTractor", 1), nil)
    expect(ok == true, "changement de place refusé (le joueur resterait à l'avant)")
    expect(a.seatFrom == 1, "place de départ : " .. tostring(a.seatFrom))
    expect(G.calls == 1, "test du jeu pas appelé une fois")
end)

case("monter du dehors : rien pour un autre véhicule (le défaut du jeu reste le sien)", function()
    local G = newClient()
    local ok, a = G.valid(G.player("Base.SmallCar", 1), nil)
    expect(ok == false and a.seatFrom == nil, "autre véhicule touché")
end)

case("monter du dehors : une place de départ déjà notée n'est pas changée", function()
    local G = newClient()
    local ok, a = G.valid(G.player("Base.KV_ArmyTractor", 2), 0)
    expect(ok == false and a.seatFrom == 0, "place de départ réécrite : " .. tostring(a.seatFrom))
end)

case("monter du dehors : encore dehors, rien", function()
    local G = newClient()
    local ok, a = G.valid(G.player(nil), nil)
    expect(ok == false and a.seatFrom == nil, "place donnée à un joueur dehors")
    local ok2, a2 = G.valid(G.player("Base.KV_ArmyTractor", -1), nil)
    expect(ok2 == false and a2.seatFrom == nil, "place -1 donnée")
end)

case("monter du dehors : une erreur ne casse pas le test du jeu", function()
    local G = newClient()
    local chr = strict("IsoPlayer", { getVehicle = function() error("joueur cassé") end })
    local ok, res = pcall(G.A.isValid, { character = chr, seatTo = 3 })
    expect(G.printed and G.printed:find("seats: switch failed", 1, true), "erreur pas écrite au journal")
    expect(G.calls == 1, "test du jeu pas appelé")
    expect(not ok, "l'erreur du test du jeu lui-même doit rester la sienne")
end)

case("monter du dehors : enveloppé une seule fois (chargement et début de partie)", function()
    local G = newClient()
    local first = G.A.isValid
    for _, f in ipairs(G.started) do f() end
    G.C.install()
    expect(G.A.isValid == first, "enveloppe posée une deuxième fois")
    G.valid(G.player("Base.KV_ArmyTractor", 1), nil)
    expect(G.calls == 1, "test du jeu appelé " .. G.calls .. " fois")
    expect(#G.started == 1, "début de partie ajouté plusieurs fois")
end)

-- La fenêtre des sièges : le joueur assis à « from » clique la sortie de « seat » ; full = places occupées ;
-- gone = sièges démontés (jamais « occupés » pour le jeu, et ISVehicleSeatUI.exitSeat n'y passe pas).
local function exitBy(from, seat, full, script, gone)
    local G = newClient()
    local v = strict("BaseVehicle", { getScriptName = function() return script or "Base.KV_ArmyTractor" end,
        getSeat = function() return from end, isSeatOccupied = function(_, s) return full ~= nil and full[s] == true end,
        isSeatInstalled = function(_, s) return gone == nil or not gone[s] end })
    expect(G.W.exitSeat({ vehicle = v, character = {} }, seat) == "jeu", "retour du jeu perdu")
    expect(#G.exits == 1, "fenêtre du jeu appelée " .. #G.exits .. " fois")
    return G.exits[1]
end

case("fenêtre des sièges : on descend de sa place, sans passer par la banquette", function()
    -- le clic donne toujours la place arrière du côté cliqué (2 à gauche, 3 à droite)
    expect(exitBy(0, 2) == 0 and exitBy(1, 3) == 1, "devant, de son côté")
    expect(exitBy(0, 2, { [2] = true }) == 0, "objet lourd sur la banquette : on ne descendait plus")
    expect(exitBy(2, 2) == 2 and exitBy(3, 3) == 3 and exitBy(2, 0) == 2, "depuis la banquette, de son côté")
    expect(exitBy(0, 3) == 1 and exitBy(3, 2) == 0, "de l'autre côté : par la place avant")
    expect(exitBy(0, 3, { [1] = true }) == 3, "de l'autre côté, place avant prise : par la banquette")
    expect(exitBy(0, 3, nil, nil, { [1] = true }) == 3 and exitBy(1, 2, nil, nil, { [0] = true }) == 2,
        "de l'autre côté, siège avant démonté : par la banquette")
    expect(exitBy(0, 2, nil, "Base.CarNormal") == 2, "autre véhicule touché")
    expect(exitBy(-1, 2) == 2, "joueur debout")
    local G = newClient()
    local first = G.W.exitSeat
    for _, f in ipairs(G.started) do f() end
    expect(G.W.exitSeat == first, "enveloppe posée une deuxième fois")
    G.W.exitSeat({ vehicle = strict("BaseVehicle", {}), character = {} }, 2)
    expect(G.exits[1] == 2 and G.printed:find("seats: exit failed", 1, true), "une erreur ne doit pas casser la fenêtre")
end)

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
    { "siège posé chez un joueur", "lua", "    if isClient() then return end\n", "" },
    { "siège redonné à chaque chargement", "lua", "    if md[mark] then return end", "" },
    { "marque jamais posée", "lua", "    md[mark] = true\n", "" },
    { "une marque pour les deux sièges", "lua", "local mark = S.MARK .. id", "local mark = S.MARK" },
    { "deuxième siège sur un tracteur neuf", "lua", "    if part:getInventoryItem() ~= nil then return end", "" },
    { "objet pas envoyé", "lua", "        vehicle:transmitPartItem(part)\n", "" },
    { "envoyé en solo", "lua", "    if isServer() then\n        vehicle:transmitPartItem", "    if true then\n        vehicle:transmitPartItem" },
    { "toutes les pièces", "lua", "    if not S.PARTS[id] then return end\n", "" },
    { "marque posée après le don seulement", "lua", "    md[mark] = true\n    if part:getInventoryItem() ~= nil then return end",
      "    if part:getInventoryItem() ~= nil then return end\n    md[mark] = true" },
    { "sans repli", "lua", "    elseif VehicleUtils ~= nil", "    elseif false and VehicleUtils ~= nil" },
    { "script : 2 places", "script", "        seats = 4,", "        seats = 2," },
    { "script : PassengerSeat2", "script", "        template = PassengerSeat4,", "        template = PassengerSeat2," },
    { "script : sans init", "script", "                init = KnoxVisitor.ConvoySeats.init,\n", "" },
    { "script : sans siège arrière droit", "script", "        template = Seat/part/SeatRearRight,\n", "" },
    { "script : place gauche sur le casque", "script", "offset = 0.08 1.66 1.00,", "offset = 0.52 1.66 1.00," },
    { "script : place dans le vide", "script", "offset = -0.52 1.66 1.00,", "offset = -0.52 1.66 1.60," },
    { "script : place trop haute", "script", "offset = -0.52 1.66 1.00,", "offset = -0.52 1.70 1.00," },
    { "client : pas de place de départ", "client", "    action.seatFrom = seat\n", "" },
    { "client : tous les véhicules", "client", " or vehicle:getScriptName() ~= C.SCRIPT then return false end", " then return false end" },
    { "client : place déjà notée réécrite", "client", "action.seatFrom ~= nil or ", "" },
    { "client : place -1 acceptée", "client", "if seat == nil or seat < 0 then return false end", "if seat == nil then return false end" },
    { "client : enveloppé deux fois", "client", " or A.KV_convoySeats then return false end", " then return false end" },
    { "client : sans pcall", "client", "        local ok, err = pcall(C.fill, self)\n", "        local ok, err = true, C.fill(self)\n" },
    { "client : test du jeu oublié", "client", "        return original(self)\n", "        return true\n" },
    { "script : siège arrière sans zone", "script", "            area = SeatFrontRight,\n            lua", "            lua" },
    { "script : zone de l'autre côté", "script", "            area = SeatFrontLeft,\n            lua", "            area = SeatFrontRight,\n            lua" },
    { "fenêtre : pas enveloppée", "client", "C.install()\nC.installWindow()\n", "C.install()\n" },
    { "fenêtre : passe par la banquette", "client", "    if from % 2 == seat % 2 then return from end\n", "" },
    { "fenêtre : place avant prise", "client", " and not vehicle:isSeatOccupied(front) then", " then" },
    { "fenêtre : siège avant démonté", "client", "if vehicle:isSeatInstalled(front) and not", "if not" },
    { "fenêtre : tous les véhicules", "client", " or vehicle:getScriptName() ~= C.SCRIPT then return seat end", " then return seat end" },
    { "fenêtre : joueur debout", "client", "    if from == nil or from < 0 then return seat end\n", "" },
    { "fenêtre : enveloppée deux fois", "client", " or W.KV_convoySeats then return false end", " then return false end" },
    { "script : arrière sans position dehors", "script", "                offset = 1.65 0.0 2.20,\n                rotate = 0.0 0.0 0.0,\n                area = SeatFrontLeft,\n            }\n        }\n        passenger RearRight",
      "            }\n        }\n        passenger RearRight" },
    { "script : arrière sans porte", "script", "            door = DoorFrontRight,\n            area = SeatFrontRight,\n            position inside\n            {\n                offset = -0.52",
      "            area = SeatFrontRight,\n            position inside\n            {\n                offset = -0.52" },
    { "script : porte de l'autre côté", "script", "            door = DoorFrontLeft,\n            area = SeatFrontLeft,\n            position inside\n            {\n                offset = 0.08",
      "            door = DoorFrontRight,\n            area = SeatFrontLeft,\n            position inside\n            {\n                offset = 0.08" },
}

print("== test_banquette : banquette de l'équipage du M1070 (KV_ConvoySeats.lua, KV_ConvoySeatsClient.lua, KV_Convoy.txt)")
local fails = runAll(false)
if fails > 0 then
    print("test_banquette : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_banquette : " .. #CASES .. " cas OK")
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
