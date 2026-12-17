-- Knox Visitor 0.6.1 : la banquette de l'équipage du tracteur M1070, deux places de plus (4 au lieu de 2).
--
-- Choix du joueur (16/12/2026, brainstorm du convoi, Q13 = C) : le groupe voyage ensemble. Le vrai M1070 a une banquette
-- d'équipage derrière les deux sièges ; la cabine de la 0.6.0 la dessine déjà. Les places RearLeft et RearRight
-- (scripts/KnoxVisitor/KV_Convoy.txt) se prennent par la porte avant de leur côté (sans position dehors, un joueur
-- reconnecté à l'arrière n'était assis que dans son jeu : banc du 17/12/2026).
--
-- Chaque place a son siège, une pièce du jeu (SeatRearLeft, SeatRearRight : gabarit Seat, objet Base.NormalCarSeat, un
-- petit conteneur) : le jeu lit ce conteneur quand on dort dans un véhicule (ISWorldObjectContextMenu.getBedQuality), et
-- une place sans sa pièce lèverait une erreur.
--
-- Qui reçoit les sièges :
--   - un tracteur neuf : create = Vehicles.Create.Default (le jeu : un objet de la liste itemType) ;
--   - un tracteur posé avant la 0.6.1 : au banc du 17/12/2026 (serveur dédié, 4 tracteurs de la 0.6.0), le jeu a ajouté
--     les deux pièces au chargement et y a posé lui-même un siège (NormalCarSeat2, par le create de la pièce) : init
--     n'a eu qu'à poser la marque. init = KnoxVisitor.ConvoySeats.init (ci-dessous) reste le filet : une pièce venue
--     sans objet reçoit son siège au chargement, une seule fois.
-- « Une seule fois » se lit dans le ModData du VÉHICULE (une marque par pièce, S.MARK .. id), comme la roue de secours
-- (KV_ConvoySpare.lua) : giveState (KV_SiteServer.lua) ne recopie que le ModData du véhicule et l'objet de chaque pièce.
-- Un siège démonté par un joueur ne revient donc ni au chargement suivant, ni après un remplacement du tracteur.
-- Seul le serveur (ou la partie solo) agit ; le jeu d'un joueur reçoit l'objet par transmitPartItem. Banc :
-- dev/test_banquette.lua.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local S = KV.ConvoySeats or {}
KV.ConvoySeats = S

S.PARTS = { SeatRearLeft = true, SeatRearRight = true }
S.MARK = "KV_seat_"        -- ModData du tracteur : S.MARK .. id = le siège de cette pièce a été donné (ou il est né avec)

local function log(msg)
    print("[KnoxVisitor] seats: " .. msg)
end

-- Le siège, comme le jeu pour une pièce neuve (Vehicles.Create.Default, media/lua/server/Vehicles/Vehicles.lua).
function S.give(vehicle, part)
    if Vehicles ~= nil and Vehicles.Create ~= nil and type(Vehicles.Create.Default) == "function" then
        Vehicles.Create.Default(vehicle, part)
    elseif VehicleUtils ~= nil and type(VehicleUtils.createPartInventoryItem) == "function" then
        VehicleUtils.createPartInventoryItem(part)
    end
    local item = part:getInventoryItem()
    if item == nil then return nil end
    if isServer() then
        vehicle:transmitPartItem(part)
    end
    return item
end

function S.init(vehicle, part)
    if isClient() then return end
    if vehicle == nil or part == nil then return end
    local id = part:getId()
    if not S.PARTS[id] then return end
    local md = vehicle:getModData()
    local mark = S.MARK .. id
    if md[mark] then return end                      -- déjà donné : un siège démonté reste démonté
    md[mark] = true
    if part:getInventoryItem() ~= nil then return end   -- tracteur neuf : create l'a déjà posé
    local item = S.give(vehicle, part)
    log("tractor " .. tostring(vehicle:getId()) .. " from before 0.6.1: " .. id .. " " ..
        tostring(item ~= nil and item:getFullType() or "none") .. " given once")
end
