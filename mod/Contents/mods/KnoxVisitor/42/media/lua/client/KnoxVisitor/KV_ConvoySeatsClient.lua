-- Knox Visitor 0.6.1 : monter sur la banquette du M1070 depuis le dehors (jeu de chaque joueur).
--
-- Les places de la banquette (RearLeft, RearRight : shared/KnoxVisitor/KV_ConvoySeats.lua) se prennent par la porte avant
-- de leur côté. Quand ce chemin est bloqué (isEnterBlocked), le jeu fait monter le joueur par une autre place, puis met
-- en file le changement de place (client/Vehicles/ISUI/ISVehicleMenu.lua, processEnter : ISSwitchVehicleSeat:new(joueur,
-- place)). Mais l'action note sa place de départ à sa création (ISSwitchVehicleSeat:new : veh:getSeat(joueur)), quand le
-- joueur est encore dehors : elle n'en a pas, et isValid la refuse ensuite (seatFrom == getSeat). Le jeu la retire de la
-- file sans un mot, et le joueur reste à l'avant. Vu au banc du 17/12/2026 (jeu 42.23, serveur dédié, places arrière
-- encore sans position dehors : alice demande la place 3 du dehors, monte à la place 1 et y reste ; la file est vide).
-- Tout véhicule du jeu dont une place passe par une autre a le même défaut (la petite voiture à deux portes).
--
-- Pour le tracteur du convoi seulement, une action sans place de départ la lit quand le jeu la teste, une fois le joueur
-- assis. Rien ne change pour les autres véhicules, ni pour une action qui a déjà sa place de départ.
--
-- 0.7.2 : la fenêtre des sièges (ISVehicleSeatUI) dessine une flèche de sortie par place. Une place arrière a la même
-- position dehors que la place avant de son côté : les deux flèches sont l'une sur l'autre, et un clic prend la dernière,
-- celle de l'arrière. Le conducteur passait donc par la banquette avant de descendre, et ne descendait pas du tout si un
-- objet lourd était posé sur la place arrière. Un clic de son côté le fait maintenant descendre de sa place ; de l'autre
-- côté, il passe par la place avant si elle est libre (et si son siège n'est pas démonté : le jeu refuse alors sans un mot,
-- et on passe par la banquette, comme avant).

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local C = KV.ConvoySeatsClient or {}
KV.ConvoySeatsClient = C

C.SCRIPT = "Base.KV_ArmyTractor"

-- Donne sa place de départ à une action de changement de place créée dehors, si le joueur est maintenant assis dans
-- le tracteur du convoi. Rend vrai quand la place a été donnée.
function C.fill(action)
    if action == nil or action.seatFrom ~= nil or action.character == nil then return false end
    local vehicle = action.character:getVehicle()
    if vehicle == nil or vehicle:getScriptName() ~= C.SCRIPT then return false end
    local seat = vehicle:getSeat(action.character)
    if seat == nil or seat < 0 then return false end
    action.seatFrom = seat
    return true
end

-- La place par laquelle descendre quand on clique la sortie de « seat » dans la fenêtre des sièges du tracteur. Places :
-- 0 et 1 devant, 2 et 3 sur la banquette ; les places paires sont à gauche.
function C.exitSeat(vehicle, character, seat)
    if vehicle == nil or seat == nil or vehicle:getScriptName() ~= C.SCRIPT then return seat end
    local from = vehicle:getSeat(character)
    if from == nil or from < 0 then return seat end
    if from % 2 == seat % 2 then return from end
    local front = seat % 2
    if vehicle:isSeatInstalled(front) and not vehicle:isSeatOccupied(front) then return front end
    return seat
end

-- Enveloppe ISVehicleSeatUI.exitSeat (une seule fois).
function C.installWindow()
    local W = ISVehicleSeatUI
    if W == nil or type(W.exitSeat) ~= "function" or W.KV_convoySeats then return false end
    local original = W.exitSeat
    W.KV_convoySeats = true
    W.exitSeat = function(self, seat)
        local ok, better = pcall(C.exitSeat, self.vehicle, self.character, seat)
        if not ok then print("[KnoxVisitor] seats: exit failed: " .. tostring(better)) end
        return original(self, ok and better or seat)
    end
    return true
end

-- Enveloppe ISSwitchVehicleSeat.isValid (une seule fois) : la place de départ d'abord, puis le test du jeu.
function C.install()
    local A = ISSwitchVehicleSeat
    if A == nil or type(A.isValid) ~= "function" or A.KV_convoySeats then return false end
    local original = A.isValid
    A.KV_convoySeats = true
    A.isValid = function(self)
        local ok, err = pcall(C.fill, self)
        if not ok then print("[KnoxVisitor] seats: switch failed: " .. tostring(err)) end
        return original(self)
    end
    return true
end

C.install()
C.installWindow()
if not C.hooked then
    C.hooked = true
    Events.OnGameStart.Add(function() C.install(); C.installWindow() end)
end
