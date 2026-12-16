-- Knox Visitor 0.6.1 : la roue de secours du tracteur M1070 (pièce KV_SpareTire, scripts/KnoxVisitor/KV_Convoy.txt),
-- démontable, donnée une seule fois.
--
-- Choix du joueur (16/12/2026, brainstorm du convoi) : la roue debout au flanc droit devient une vraie roue de secours.
-- On la démonte avec une clé en croix (Mécanique 1, comme un pneu du jeu, sans cric) ; c'est un pneu robuste du jeu, avec
-- son air. Quand elle est partie, il reste son support peint et le plateau du moyeu en acier nu (version C).
--
-- Le modèle de la pièce est la roue du tracteur (KV_ArmyTractorWheel, statique, shader vehiclewheel) : au banc du
-- 16/12/2026, un tel modèle posé sur une pièce qui n'est pas une roue est dessiné à son offset, et disparaît quand la
-- pièce n'a plus d'objet (comme les portes et les essieux animés).
--
-- Qui reçoit la roue :
--   - un tracteur neuf : create = Vehicles.Create.Tire (le jeu : un pneu de la liste itemType, et son air) ;
--   - un tracteur posé avant la 0.6.1 : le jeu lui ajoute la pièce sans objet ; init = KnoxVisitor.ConvoySpare.init
--     (ci-dessous) la lui donne au chargement, une seule fois.
-- « Une seule fois » se lit dans le ModData du VÉHICULE (P.MARK), pas dans celui de la pièce : le serveur remplace le
-- tracteur d'un convoi d'avant la 0.6.0 (KV_SiteServer.lua, S.refitOldConvoy), et giveState ne recopie que le ModData du
-- véhicule et l'objet de chaque pièce. Une roue prise par un joueur ne revient donc ni au chargement suivant, ni après un
-- remplacement du tracteur.
-- La marque n'est lue que par le serveur (ou la partie solo) : elle n'est pas envoyée aux joueurs. Le jeu d'un joueur
-- ne fait rien ; il reçoit l'objet du serveur (transmitPartItem, comme KV_ConvoyAxlePart.lua) et l'air
-- (transmitPartModData, comme le jeu dans ISInflateTire). Banc : dev/test_secours.lua.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local P = KV.ConvoySpare or {}
KV.ConvoySpare = P

P.PART = "KV_SpareTire"
P.MARK = "KV_spare"        -- ModData du tracteur : la roue de secours a été donnée (ou le tracteur est né avec)

local function log(msg)
    print("[KnoxVisitor] spare: " .. msg)
end

-- Le pneu et son air, comme le jeu pour un pneu neuf (Vehicles.Create.Tire, media/lua/server/Vehicles/Vehicles.lua).
function P.give(vehicle, part)
    if Vehicles ~= nil and Vehicles.Create ~= nil and type(Vehicles.Create.Tire) == "function" then
        Vehicles.Create.Tire(vehicle, part)
    elseif VehicleUtils ~= nil and type(VehicleUtils.createPartInventoryItem) == "function" then
        VehicleUtils.createPartInventoryItem(part)
    end
    local item = part:getInventoryItem()
    if item == nil then return nil end
    if isServer() then
        vehicle:transmitPartItem(part)
        vehicle:transmitPartModData(part)
    end
    return item
end

function P.init(vehicle, part)
    if isClient() then return end
    if vehicle == nil or part == nil then return end
    local md = vehicle:getModData()
    if md[P.MARK] then return end                -- déjà donnée : une roue prise reste prise
    md[P.MARK] = true
    if part:getInventoryItem() ~= nil then return end   -- tracteur neuf : create l'a déjà posée
    local item = P.give(vehicle, part)
    log("tractor " .. tostring(vehicle:getId()) .. " from before 0.6.1: spare tyre " ..
        tostring(item ~= nil and item:getFullType() or "none") .. " given once")
end
