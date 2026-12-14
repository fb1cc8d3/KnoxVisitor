-- Knox Visitor 0.6.0 : l'objet des essieux animés du convoi (pièces KV_MidAxle du tracteur et KV_LastAxle de la
-- remorque, scripts/KnoxVisitor/KV_Convoy.txt).
--
-- Le jeu ne dessine le modèle d'une pièce de véhicule que si un objet y est installé : au banc du 14/12/2026, une pièce
-- sans objet restait invisible, même après part:setModelVisible("Default", true) ; avec un objet, l'essieu se voit et
-- son animation tourne. Chaque pièce a donc l'objet KnoxVisitor.ConvoyAxle (scripts/KnoxVisitor/KV_Items.txt) :
--   - create = Vehicles.Create.Default (le jeu, media/lua/server/Vehicles/Vehicles.lua : VehicleUtils.
--     createPartInventoryItem pose l'objet de itemType) quand le véhicule est créé ;
--   - init = KnoxVisitor.ConvoyAxlePart.init (ci-dessous) au chargement du véhicule : pose l'objet s'il manque (un
--     convoi d'une partie d'avant la 0.6.0 reçoit ces deux pièces nouvelles sans objet).
-- Seul le serveur (ou la partie solo) pose l'objet ; part:getVehicle():transmitPartItem(part) le donne aux joueurs
-- (même appel que VehicleUtils.RemoveTire du jeu). Le jeu d'un joueur ne fait rien : il reçoit l'objet du serveur.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local P = KV.ConvoyAxlePart or {}
KV.ConvoyAxlePart = P

P.ITEM = "KnoxVisitor.ConvoyAxle"

function P.init(vehicle, part)
    if isClient() then return end
    if part == nil or part:getInventoryItem() ~= nil then return end
    local item = nil
    if VehicleUtils and type(VehicleUtils.createPartInventoryItem) == "function" then
        item = VehicleUtils.createPartInventoryItem(part)
    end
    if item == nil then
        -- repli : itemType vide ou fonction du jeu absente : l'objet directement
        item = instanceItem(P.ITEM)
        if item == nil then return end
        part:setInventoryItem(item)
    end
    if isServer() then vehicle:transmitPartItem(part) end
    print("[KnoxVisitor] axle: item " .. P.ITEM .. " put on " .. tostring(part:getId()) .. " of " ..
        tostring(vehicle:getScriptName()) .. " " .. tostring(vehicle:getId()))
end
