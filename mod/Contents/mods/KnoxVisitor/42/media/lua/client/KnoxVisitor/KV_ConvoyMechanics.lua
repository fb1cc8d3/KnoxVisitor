-- Knox Visitor 0.6.1 : le tracteur M1070 dessiné dans la fenêtre de mécanique (jeu de chaque joueur).
--
-- Choix du joueur (brainstorm du convoi, Q14 = C) : le schéma du tracteur vu de dessus, à gauche de la fenêtre, comme
-- les véhicules du jeu, au lieu de rien. Le jeu le dessine lui-même (client/Vehicles/ISUI/ISVehicleMechanics.lua,
-- renderCarOverlay) d'après client/Vehicles/ISUI/ISCarMechanicsOverlay.lua :
--   - CarList[nom du script] = { imgPrefix, x, y } : « media/ui/vehicles/mechanic overlay/<préfixe>base.png »
--     (263 x 600), dessiné à x, y de la fenêtre ;
--   - pour chaque pièce du véhicule dont l'id est dans PartList : « <préfixe><img>.png », blanc sur transparent, teinté
--     par le jeu selon l'état de la pièce (vert à rouge), clignotant en rouge quand la pièce est démontée ;
--   - le survol de la souris (isMouseOverPart, info-bulle et clic qui choisit la pièce dans la liste) lit
--     PartList[id].vehicles[<préfixe>] = { x, y, x2, y2 }, en coordonnées de la fenêtre (getMouseX).
-- Les images (media/ui/vehicles/mechanic overlay/kvm1070_*.png) viennent du modèle du tracteur vu de dessus
-- (dev/blender/meca_m1070.py) : 50 px par case, l'avant en haut. Les pneus arrière dessinent chacun une ligne entière de
-- roues (TireRearLeft la 2e, TireRearRight la 4e), comme sur le véhicule ; l'essieu animé KV_MidAxle dessine la 3e.
-- La roue de secours (KV_SpareTire) et l'essieu animé ne sont pas dans la liste du jeu : ils y sont ajoutés, et ne
-- servent qu'au tracteur (aucun véhicule du jeu n'a ces pièces). Les entrées du jeu ne reçoivent que le rectangle de
-- notre préfixe : rien ne change pour les autres véhicules.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local M = KV.ConvoyMechanics or {}
KV.ConvoyMechanics = M

M.SCRIPT = "Base.KV_ArmyTractor"
M.PREFIX = "kvm1070_"
M.OWN = { KV_SpareTire = "spare", KV_MidAxle = "midaxle" }   -- pièces du mod : leur image

-- Rectangles de survol, en pixels de la fenêtre : { x, y, x2, y2 } (le schéma est dessiné à x = 10, y = 0).
M.RECTS = {
    Battery               = { 226, 223, 269, 254 },
    BrakeFrontLeft        = {  13, 165,  56, 203 },
    BrakeFrontRight       = { 226, 165, 269, 203 },
    BrakeRearLeft         = {  13, 362,  56, 400 },
    BrakeRearRight        = { 226, 515, 269, 553 },
    DoorFrontLeft         = {  81, 199,  87, 237 },
    DoorFrontRight        = { 195, 199, 201, 237 },
    Engine                = {  93,  37, 189,  94 },
    EngineDoor            = { 104, 115, 178, 174 },
    GasTank               = {  13, 227,  56, 274 },
    HeadlightLeft         = {  86, 119,  98, 125 },
    HeadlightRight        = { 184, 119, 196, 125 },
    Muffler               = { 226, 261, 269, 314 },
    SuspensionFrontLeft   = {  13, 126,  56, 165 },
    SuspensionFrontRight  = { 226, 126, 269, 165 },
    SuspensionRearLeft    = {  13, 323,  56, 362 },
    SuspensionRearRight   = { 226, 476, 269, 515 },
    TireFrontLeft         = {  80, 133, 101, 196 },
    TireFrontRight        = { 181, 133, 202, 196 },
    TireRearLeft          = {  80, 330, 202, 393 },
    TireRearRight         = {  80, 483, 202, 545 },
    TruckBed              = { 100, 295, 182, 328 },
    WindowFrontLeft       = {  88, 201,  97, 234 },
    WindowFrontRight      = { 185, 201, 194, 234 },
    Windshield            = { 104, 174, 178, 184 },
    KV_SpareTire          = { 226, 321, 269, 374 },
    KV_MidAxle            = {  80, 406, 202, 469 },
}

-- Le schéma dans les tables du jeu. Rend vrai quand tout est posé ; peut être appelé plusieurs fois (rien en double).
function M.install()
    local O = ISCarMechanicsOverlay
    if O == nil or type(O.CarList) ~= "table" or type(O.PartList) ~= "table" then return false end
    O.CarList[M.SCRIPT] = { imgPrefix = M.PREFIX, x = 10, y = 0 }
    for id, img in pairs(M.OWN) do
        if O.PartList[id] == nil then O.PartList[id] = { img = img, vehicles = {} } end
    end
    for id, r in pairs(M.RECTS) do
        local e = O.PartList[id]
        if e ~= nil then
            e.vehicles = e.vehicles or {}
            e.vehicles[M.PREFIX] = { x = r[1], y = r[2], x2 = r[3], y2 = r[4] }
        end
    end
    return true
end

-- 0.7.2 : la fenêtre se fermait toute seule. Le jeu (ISVehicleMechanics:update) la ferme quand DistTo dépasse 6 cases, en
-- additionnant les écarts en x et en y jusqu'au CENTRE du véhicule. Garé de biais, le capot du tracteur est à plus de 6,
-- et l'arrière de la remorque l'est toujours : la fenêtre s'ouvrait, disparaissait, et le capot se refermait. Pour nos
-- deux véhicules, elle reste ouverte à M.REACH cases au plus de leur boîte (extents et centerOfMassOffset du script).
M.REACH = 3
M.BOX = {                                                -- demi-largeur, arrière, avant (cases, repère du véhicule)
    ["Base.KV_ArmyTractor"] = { 1.30, -4.56, 4.355 },
    ["Base.KV_ArmyLowboyTrailer"] = { 1.655, -8.62, 4.20 },
}

local wp
local function at(vehicle, z)
    wp = wp or Vector3f.new()
    vehicle:getWorldPos(0, 0, z, wp)
    return wp:x(), wp:y()
end

-- Ce personnage est-il à côté d'un de nos deux véhicules ?
function M.beside(vehicle, chr)
    local box = vehicle ~= nil and chr ~= nil and M.BOX[vehicle:getScriptName()] or nil
    if box == nil then return false end
    local ox, oy = at(vehicle, 0)
    local fx, fy = at(vehicle, 1)                        -- une case vers l'avant
    fx, fy = fx - ox, fy - oy
    local len = math.sqrt(fx * fx + fy * fy)
    if len < 0.01 then return false end
    local dx, dy = chr:getX() - ox, chr:getY() - oy
    local along, side = (dx * fx + dy * fy) / len, math.abs(dx * fy - dy * fx) / len
    return side - box[1] <= M.REACH and along - box[3] <= M.REACH and box[2] - along <= M.REACH
end

-- Enveloppe ISVehicleMechanics.update (une seule fois). Véhicule disparu ou joueur trop loin : la règle du jeu.
-- Comparée à la fonction en place, pas à un drapeau : un mod chargé après le nôtre (tsarslib) la remplace en entier, sans
-- rappeler l'ancienne ; l'enveloppe est alors reposée à OnGameStart.
function M.installWindow()
    local W = ISVehicleMechanics
    if W == nil or type(W.update) ~= "function" or W.update == M.windowUpdate then return false end
    local original = W.update
    W.update = function(self)
        local v = self.vehicle
        local sq = v ~= nil and M.BOX[v:getScriptName()] ~= nil and v:getSquare() or nil
        if sq ~= nil and sq:getMovingObjects():indexOf(v) >= 0 and M.beside(v, self.chr) then
            return self:recalculGeneralCondition()
        end
        return original(self)
    end
    M.windowUpdate = W.update
    return true
end

-- 0.7.2 : même règle, même défaut pour la fenêtre des sièges (ISVehicleSeatUI:update), ouverte devant le capot.
function M.installSeats()
    local W = ISVehicleSeatUI
    if W == nil or type(W.update) ~= "function" or W.update == M.seatsUpdate then return false end
    local original = W.update
    W.update = function(self)
        if not M.beside(self.vehicle, self.character) then return original(self) end
        ISPanelJoypad.update(self)
        self:centerOnScreen()
    end
    M.seatsUpdate = W.update
    return true
end

M.install()
M.installWindow()
M.installSeats()
if not M.hooked then
    M.hooked = true
    Events.OnGameStart.Add(function()
        M.install()
        M.installWindow()
        M.installSeats()
    end)
end
