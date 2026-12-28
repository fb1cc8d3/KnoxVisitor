-- Knox Visitor 0.7.2 : le butin des quatre véhicules du site copiés du jeu (scripts/KnoxVisitor/KV_Vehicles.txt). Le jeu
-- range ses tables de butin de véhicule par nom de script (server/Vehicles/VehicleDistributions.lua) : les copies, sous
-- un autre nom, n'en avaient pas, et leurs coffres, boîtes à gants et sièges étaient toujours vides (vu en jeu le
-- 27/12/2026, 42.23.0 : 141 objets dans 8 ambulances du jeu, 0 dans 8 des nôtres). Même table que l'original : le même
-- tirage, avec les options de butin de la partie. Un véhicule déjà posé garde ce qu'il a.
-- Le tracteur du convoi n'a pas de modèle dans le jeu, mais le jeu a la table d'un camion lourd de l'armée
-- (VehicleDistributions.ArmyHeavy : boîte à gants et sièges avant), qu'aucun de ses véhicules n'utilise.

require "Vehicles/VehicleDistributions"

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

KV.VEHICLE_LOOT = {
    KV_PickUpTruckCamo = "PickUpTruck_Camo",
    KV_PickUpVanCamo = "PickUpVan_Camo",
    KV_VanAmbulance = "VanAmbulance",
    KV_CarLightsKST = "CarLightsKST",
}

KV.VEHICLE_LOOT_ARMY = "KV_ArmyTractor"

local tables = VehicleDistributions and VehicleDistributions[1]
if type(tables) == "table" then
    for ours, theirs in pairs(KV.VEHICLE_LOOT) do
        if tables[ours] == nil then tables[ours] = tables[theirs] end
    end
    if tables[KV.VEHICLE_LOOT_ARMY] == nil and VehicleDistributions.ArmyHeavy then
        tables[KV.VEHICLE_LOOT_ARMY] = { Normal = VehicleDistributions.ArmyHeavy }
    end
end
