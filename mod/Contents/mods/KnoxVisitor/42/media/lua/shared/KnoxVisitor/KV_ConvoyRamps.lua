-- Knox Visitor 0.6.1 : les rampes de la semi-remorque M1000, porte du chargement (partagé : serveur, solo, joueurs).
--
-- Choix du joueur du 16/12/2026 :
--   - deux pièces simples, KV_RampLeft et KV_RampRight (scripts/KnoxVisitor/KV_Convoy.txt), sans bloc door, sans
--     verrou, sans démontage ; l'objet KnoxVisitor.ConvoyRamp (KV_Items.txt) est posé par init, comme les essieux
--     (KV_ConvoyAxlePart.lua) : le jeu ne dessine le modèle d'une pièce que si un objet y est installé ;
--   - l'état est tenu par le serveur (ou la partie solo) dans le ModData du VÉHICULE (la remorque), pas de la pièce :
--     KV_rampL / KV_rampR, true = rampe baissée ; absent = relevée (convoi posé avant la 0.6.1). Le ModData du
--     véhicule part avec lui (sauvegarde, joueur qui arrive plus tard) et vehicle:transmitModData() l'envoie aux jeux
--     qui ont la remorque chargée (banc pz-modkit du 08/12/2026, lintvehicles.py) ;
--   - mouvement B : abaisser = la gauche, puis la droite 1,5 s plus tard ; relever = la droite, puis la gauche ; chaque
--     rampe met 1,5 s (45 images à 30 i/s, rapport du modeleur) ; une seule rampe baissée : « Abaisser » baisse
--     l'autre, « Relever » relève tout ;
--   - les rampes sont la porte du chargement : le coffre TrailerTrunk (même id, capacité 200, tenue par
--     R.keepCapacity) ne s'ouvre que si au moins une rampe est baissée ; on manœuvre les rampes à leur pied (area
--     KV_RampFoot) et, depuis la 0.6.4 (choix du joueur du 18/12/2026), on fouille le coffre au même endroit (area
--     TruckBed, à l'arrière : elle contient le pied des rampes). En multijoueur, le jeu refuse un transfert d'objet à
--     plus de 5 cases du centre du véhicule (banc du 17/12/2026, KV_Convoy.txt) et l'arrière est à 8 à 11 cases :
--     chaque transfert avec ce coffre passe par le serveur (KV_ConvoyCargoClient.lua, KV_ConvoyCargoServer.lua) ;
--   - convoi neuf : la rampe gauche baissée, la droite relevée (R.markNew, à la pose) ; convoi déjà posé sans état :
--     les deux relevées.
-- Ce fichier : les constantes, l'état lu dans le ModData, le plan d'un mouvement (R.plan), le test d'accès au coffre
-- (R.containerAccess, appelé par le jeu chez chaque joueur et sur le serveur), l'init des pièces et la marque d'un
-- convoi neuf. Le serveur applique les mouvements (server/KnoxVisitor/KV_ConvoyRampsServer.lua) ; chaque jeu anime et
-- joue les sons d'après l'état (client/KnoxVisitor/KV_ConvoyRampsClient.lua).
--
-- Preuves (jeu 42.23, media/lua) :
--   - server/Vehicles/Vehicles.lua l. 36-40 (Vehicles.ContainerAccess.TruckBedOpen) : un test d'accès reçoit (vehicle,
--     part, chr), refuse un joueur dans un véhicule et vérifie vehicle:isInArea(part:getArea(), chr) ; l. 24-34
--     (TruckBed) ne regarde que les portes TrunkDoor, DoorRear et TrunkDoorOpened : d'où notre propre test ;
--   - scripts/generated/vehicles/template_trunk.txt l. 47-66 : part TrailerTrunk (area TruckBed, container capacity
--     100, test = Vehicles.ContainerAccess.TruckBedOpen) ; vehicle_car_small_template.txt l. 130-138 : un véhicule
--     surcharge capacity et test de son coffre dans un bloc container après le template ;
--   - VehicleUtils.createPartInventoryItem, part:setInventoryItem, vehicle:transmitPartItem : comme
--     KV_ConvoyAxlePart.lua (banc du 14/12/2026 : l'objet posé par le serveur arrive chez les joueurs) ;
--   - BaseVehicle : getModData, transmitModData, isInArea(String, IsoGameCharacter), getWorldPos(float, float, float,
--     Vector3f), getScriptName, getPartById ; IsoGameCharacter : getVehicle (pz-modkit lua-api, jeu 42.22.2).

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local R = KV.ConvoyRamps or {}
KV.ConvoyRamps = R

R.MODULE = "KnoxVisitor"                 -- module des commandes réseau (KV_Core.lua : KV.MODULE, chargé après ce fichier)
R.COMMAND = "convoyRamps"                -- joueur -> serveur : { vehicle = id, lower = vrai pour abaisser }
R.REPLY = "convoyRampsNo"                -- serveur -> joueur : refus, { key = clé du texte }
R.TRAILER = "Base.KV_ArmyLowboyTrailer"
R.ITEM = "KnoxVisitor.ConvoyRamp"
R.CARGO = "TrailerTrunk"                 -- le coffre (S.CONVOY.cargoPart de KV_SiteServer.lua)
R.AREA = "TruckBed"                      -- sa zone, à l'arrière : le pied des rampes et le bout du plateau (0.6.4)
R.AREA_AT = { 0.0, -9.30 }               -- centre de la zone TruckBed (x, z), vérifié par dev/test_rampes.lua
R.FOOT_AREA = "KV_RampFoot"              -- le pied des rampes, où on les manœuvre
R.TRANSFER_REACH = 5.0                   -- jeu, multijoueur : transfert refusé au-delà (centre du véhicule, en cases)
R.CARGO_COMMAND = "convoyCargo"          -- joueur -> serveur : { vehicle, item, take, bag } (KV_ConvoyCargoServer.lua)
R.CARGO_REPLY = "convoyCargoDone"        -- serveur -> joueur : { item, ok, key }
R.CARGO_REACH = 3.0                      -- serveur : à 3 cases au plus du centre de la zone du coffre (la zone, plus
                                         -- un peu de marge : le serveur voit le joueur avec un léger retard)
R.SIDES = { "L", "R" }
R.PART = { L = "KV_RampLeft", R = "KV_RampRight" }
R.KEY = { L = "KV_rampL", R = "KV_rampR" }      -- ModData de la remorque : true = baissée
R.ORDER_LOWER = { "L", "R" }             -- mouvement B : la gauche d'abord...
R.ORDER_RAISE = { "R", "L" }             -- ... et relevée en dernier
R.MOVE_MS = 1500                         -- une rampe : 45 images à 30 i/s (rate = 1.0 dans KV_Convoy.txt)
-- Repère de la remorque (x : +gauche, y : hauteur, z : +avant), mesures du maillage par le modeleur (16/12/2026) :
-- charnière y 1,10 z -7,98 ; rampes x 0,90 à 1,52 (gauche) et -1,52 à -0,90 (droite) ; bout baissé z -10,03.
R.HINGE = { L = { 1.21, 1.10, -7.98 }, R = { -1.21, 1.10, -7.98 } }
R.TIP = { L = { 1.21, 0.0, -10.03 }, R = { -1.21, 0.0, -10.03 } }
R.FOOT = { 0.0, -10.0 }                  -- centre de l'area KV_RampFoot (x, z), vérifié par dev/test_rampes.lua
R.REACH = 2.0                            -- serveur et action : dans la zone, ou à 2 cases au plus de son centre
R.MENU_REACH = 5.0                       -- menu radial : à 5 cases au plus du pied des rampes
R.STILL_KMH = 1.0                        -- convoi arrêté : moins de 1 km/h
R.SCRAPE_KMH = 3.0                       -- une rampe baissée racle la route à partir de 3 km/h
-- bruits pour les zombies (addSound, émis par le serveur) : { rayon en cases, volume }
R.NOISE = { land = { 8, 8 }, scrape = { 10, 10 } }
R.MSG = {
    lower = "IGUI_KV_RampsLower",        -- tranche du menu
    raise = "IGUI_KV_RampsRaise",
    down = "IGUI_KV_RampsDown",          -- au conducteur, au départ
    scrape = "IGUI_KV_RampsScrape",      -- au conducteur, quand le raclement commence
    busy = "IGUI_KV_RampsMoving",        -- refus : les rampes bougent encore
    rolling = "IGUI_KV_RampsRolling",    -- refus : le convoi roule
    far = "IGUI_KV_RampsTooFar",         -- refus : trop loin du pied des rampes
    closed = "IGUI_KV_RampsClosed",      -- dans la zone du coffre, rampes relevées : une fois par entrée
    inventory = "IGUI_KV_CargoInventory", -- multijoueur : le coffre ne s'échange qu'avec l'inventaire du joueur
    worn = "IGUI_KV_CargoWorn",          -- multijoueur, ranger : un vêtement ou un sac porté
}

function R.isOurs(vehicle)
    return vehicle ~= nil and vehicle:getScriptName() == R.TRAILER
end

-- État d'une rampe lu dans le ModData de la remorque (une table) : true = baissée.
function R.down(md, side)
    return md ~= nil and md[R.KEY[side]] == true
end

function R.anyDown(md)
    return R.down(md, "L") or R.down(md, "R")
end

-- Le plan d'une demande : la liste des pas { side, down, at } (at : ms depuis la demande), dans l'ordre du mouvement
-- B, et la durée totale (ms). nil, 0 si rien ne bouge (tout est déjà comme demandé).
function R.plan(md, lower)
    local order = lower and R.ORDER_LOWER or R.ORDER_RAISE
    local steps, at = {}, 0
    for _, side in ipairs(order) do
        if R.down(md, side) ~= lower then
            table.insert(steps, { side = side, down = lower, at = at })
            at = at + R.MOVE_MS
        end
    end
    if #steps == 0 then return nil, 0 end
    return steps, at
end

local wp
-- Un point du repère de la remorque, dans le monde : x, y (cases), z (niveau de la remorque).
function R.world(vehicle, p)
    wp = wp or Vector3f.new()
    vehicle:getWorldPos(p[1], p[2], p[3], wp)
    return wp:x(), wp:y(), vehicle:getZ()
end

-- Le joueur est-il près de la zone du coffre ? Dedans, ou à reach cases au plus de son centre.
function R.nearCargo(vehicle, chr, reach)
    if vehicle == nil or chr == nil then return false end
    if vehicle:isInArea(R.AREA, chr) then return true end
    local x, y = R.world(vehicle, { R.AREA_AT[1], 0, R.AREA_AT[2] })
    local dx, dy = chr:getX() - x, chr:getY() - y
    return dx * dx + dy * dy <= reach * reach
end

-- 0.7.2 : la remorque est-elle dans l'abri d'autrui, sur un serveur où l'on ne peut rien y prendre (SafehouseAllowLoot
-- décoché) ? Le jeu regarde la case du centre du véhicule, même si le joueur se tient dehors (TransactionManager).
function R.forbidden(vehicle, chr)
    local sq = vehicle:getSquare()
    return sq ~= nil and not SafeHouse.isSafehouseAllowLoot(sq, chr)
end

-- Le joueur est-il au pied des rampes ? Dans leur zone, ou à reach cases au plus de son centre.
function R.near(vehicle, chr, reach)
    if vehicle == nil or chr == nil then return false end
    if vehicle:isInArea(R.FOOT_AREA, chr) then return true end
    local x, y = R.world(vehicle, { R.FOOT[1], 0, R.FOOT[2] })
    local dx, dy = chr:getX() - x, chr:getY() - y
    return dx * dx + dy * dy <= reach * reach
end

-- Test d'accès du coffre (container test de TrailerTrunk) : à pied, dans sa zone, au moins une rampe baissée.
function R.containerAccess(vehicle, part, chr)
    if vehicle == nil or part == nil or chr == nil then return false end
    if chr:getVehicle() ~= nil then return false end
    if not vehicle:isInArea(part:getArea(), chr) then return false end
    return R.anyDown(vehicle:getModData())
end

-- Capacité du coffre. Le jeu (classe VehiclePart, qui nomme « TrailerTrunk » en dur) recalcule celle d'une pièce
-- TrailerTrunk à chaque changement d'état ou d'objet : l'état de la pièce, borné entre 80 et 100, quelle que soit la
-- capacité du script ou le maximum de l'objet (banc du 16/12/2026 : notre remorque à 200 dans le script lisait 100 en
-- état 100, 99 en état 99, 80 de l'état 80 à 0, et la remorque Base.Trailer du jeu pareil ; un StepVan, dont la pièce
-- s'appelle TruckBed, garde 160 à tout état). Renommer la pièce perdrait ce que BaseVehicle fait d'un TrailerTrunk
-- (il le nomme aussi) : on garde le nom et chaque machine (serveur, solo, jeu de chaque joueur) remet le double de la
-- valeur du jeu, 200 en bon état, 160 au plus bas, d'après l'état de la pièce que le jeu envoie déjà. Rien ne part
-- sur le réseau.
R.CAPACITY_FACTOR = 2
R.CAPACITY_LOW, R.CAPACITY_HIGH = 80, 100        -- bornes de la valeur du jeu

function R.trunkCapacity(condition)
    local c = math.floor(tonumber(condition) or R.CAPACITY_HIGH)
    if c < R.CAPACITY_LOW then c = R.CAPACITY_LOW end
    if c > R.CAPACITY_HIGH then c = R.CAPACITY_HIGH end
    return c * R.CAPACITY_FACTOR
end

-- Remet la capacité du coffre de la remorque si le jeu l'a recalculée ; vrai si elle a changé. Coffre démonté (pas
-- d'objet) : rien.
function R.keepCapacity(vehicle)
    local part = vehicle ~= nil and vehicle:getPartById(R.CARGO) or nil
    if part == nil or part:getInventoryItem() == nil or part:getItemContainer() == nil then return false end
    local want = R.trunkCapacity(part:getCondition())
    if part:getContainerCapacity() == want then return false end
    part:setContainerCapacity(want)
    return true
end

-- Remorques vues par le serveur (ou la partie solo) : init de leurs rampes. { v, x, y, t, kmh } ; la liste est purgée
-- par KV_ConvoyRampsServer.lua (véhicule sorti du monde).
R.trailers = R.trailers or {}

function R.track(vehicle)
    for i = 1, #R.trailers do
        if R.trailers[i].v == vehicle then return R.trailers[i] end
    end
    local e = { v = vehicle }
    table.insert(R.trailers, e)
    return e
end

-- init des pièces KV_RampLeft et KV_RampRight, au chargement de la remorque : pose l'objet s'il manque (convoi posé
-- avant la 0.6.1), sur le serveur ou en solo seulement, comme KV_ConvoyAxlePart.init. Sans table uninstall, l'objet
-- ne peut pas être enlevé : rien à dupliquer.
function R.init(vehicle, part)
    if isClient() then return end
    if vehicle == nil or part == nil then return end
    R.track(vehicle)
    if part:getInventoryItem() ~= nil then return end
    local item = nil
    if VehicleUtils and type(VehicleUtils.createPartInventoryItem) == "function" then
        item = VehicleUtils.createPartInventoryItem(part)
    end
    if item == nil then
        item = instanceItem(R.ITEM)
        if item == nil then return end
        part:setInventoryItem(item)
    end
    if isServer() then vehicle:transmitPartItem(part) end
    print("[KnoxVisitor] ramps: item " .. R.ITEM .. " put on " .. tostring(part:getId()) .. " of " ..
        tostring(vehicle:getScriptName()) .. " " .. tostring(vehicle:getId()))
end

-- Convoi neuf (S.placeConvoy, KV_SiteServer.lua) : la rampe gauche baissée, la droite relevée. Dans le même tick que la
-- création, comme KV_site et KV_livery : le ModData part avec la remorque neuve (paquet complet du véhicule) ; un
-- transmitModData ici partirait avant le véhicule.
function R.markNew(trailer)
    if trailer == nil then return end
    local md = trailer:getModData()
    -- pz-modkit: ignore vehicle-not-sent (remorque créée dans ce tick : le ModData part avec elle)
    md[R.KEY.L] = true
    md[R.KEY.R] = false
end
