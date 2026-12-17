-- Knox Visitor 0.6.1 : pas de sirène sur le tracteur M1070, côté serveur (serveur dédié, serveur d'une partie hébergée,
-- partie solo). Le gyrophare du tracteur est la rampe de feux du jeu (KV_Convoy.txt, template = lightbar), dont la
-- fenêtre « Contrôle des gyrophares » a aussi 4 boutons de sirène. Le bloc lightbar du tracteur n'a pas de soundSiren
-- (le vrai M1070 n'en a pas) : la sirène ne fait aucun bruit, mais un mode de sirène autre que 0 attire quand même les
-- zombies (banc du 17/12/2026, partie hébergée, 12 zombies à 28 cases : sans sirène, distance moyenne 29,6 cases
-- pendant une minute ; sirène en mode 1, 4,5 cases en 90 s). La fenêtre du tracteur cache ces boutons
-- (client/KnoxVisitor/KV_ConvoyLightbarClient.lua) ; ici, une demande qui passerait quand même (autre mod, ancienne
-- fenêtre ouverte, manette) est annulée : le mode de sirène d'un tracteur revient à 0.
--
-- Le jeu reçoit la commande dans server/Vehicles/VehicleCommands.lua (Commands.setLightbarSirenMode, gestionnaire
-- OnClientCommand du module « vehicle », table locale : rien à remplacer). Ce fichier ajoute son propre gestionnaire :
--   - les fichiers du jeu sont chargés avant ceux des mods, donc ce gestionnaire passe après celui du jeu et remet le
--     mode à 0 tout de suite ;
--   - s'il passait avant (ordre changé par une version du jeu), le véhicule est revu au tick suivant (SS.tick).
-- Preuves (jeu 42.23, media/lua, et pz-modkit lua-api) : BaseVehicle getLightbarSirenMode, setLightbarSirenMode,
-- getScriptName ; IsoPlayer getVehicle ; setLightbarSirenMode fait sur le serveur est envoyé aux joueurs (banc du
-- 17/12/2026 : le mode lu dans les deux jeux suit celui du serveur) ; en solo, sendClientCommand déclenche
-- OnClientCommand directement (KV_ConvoyRampsServer.lua) ; OnTick tourne sur un serveur (KV_SiteServer.lua).

if isClient() then return end

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

KV.ConvoySiren = KV.ConvoySiren or {}
local SS = KV.ConvoySiren

SS.TRACTOR = "Base.KV_ArmyTractor"
SS.MODULE, SS.COMMAND = "vehicle", "setLightbarSirenMode"
SS.pending = SS.pending or {}

function SS.isTractor(vehicle)
    return vehicle ~= nil and vehicle:getScriptName() == SS.TRACTOR
end

-- Remet la sirène d'un tracteur à 0 ; vrai si elle était autre chose.
function SS.silence(vehicle)
    if not SS.isTractor(vehicle) or vehicle:getLightbarSirenMode() == 0 then return false end
    vehicle:setLightbarSirenMode(0)
    return true
end

function SS.onClientCommand(module, command, player, args)
    if module ~= SS.MODULE or command ~= SS.COMMAND or player == nil then return end
    local vehicle = player:getVehicle()
    if not SS.isTractor(vehicle) then return end
    SS.silence(vehicle)
    SS.pending[#SS.pending + 1] = vehicle
end

function SS.tick()
    if #SS.pending == 0 then return end
    local list = SS.pending
    SS.pending = {}
    for i = 1, #list do SS.silence(list[i]) end
end

if not SS.installed then
    SS.installed = true
    Events.OnClientCommand.Add(function(module, command, player, args)
        return SS.onClientCommand(module, command, player, args)
    end)
    Events.OnTick.Add(function() return SS.tick() end)
end
