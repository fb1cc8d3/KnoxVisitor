-- Knox Visitor 0.6.0 : le menu d'attelage du jeu trouve la remorque du convoi.
--
-- Le menu radial d'un véhicule (« Atteler la remorque », ISVehicleMenu.showRadialMenu) et l'action d'attelage
-- (ISVehicleMenu.onAttachTrailer, ISAttachTrailerToVehicle:perform) cherchent l'autre véhicule avec
-- ISVehicleTrailerUtils.getTowableVehicleNear(case, véhicule, attacheA, attacheB) : seulement les véhicules dont la case
-- (celle de leur origine) est à 6 cases au plus de celle du véhicule (jeu 42.22.2,
-- client/Vehicles/ISVehicleTrailerUtils.lua). Le convoi de la 0.6.0 (tracteur M1070 + remorque M1000) a 9 cases entre
-- ses deux origines quand la sellette est sous le pivot : le jeu ne proposait plus de réatteler la remorque après un
-- dételage (virage trop serré, KV_ConvoyWarn.lua). Pour nos deux véhicules seulement, et seulement quand le jeu ne
-- trouve rien, on cherche jusqu'à 10 cases avec la même règle (canAttachTrailer : les deux attaches assez proches).
-- Le serveur ne regarde pas la distance (VehicleCommands.attachTrailer -> addPointConstraint) : rien à faire de son côté.
-- Rapprocher les deux origines aurait sorti le centre de masse physique (l'origine, voir KV_Convoy.txt) du milieu des
-- roues : tracteur sans poids sur l'avant, ou remorque qui pique du nez une fois dételée.
-- Tourne chez chaque joueur (solo et multijoueur), dans le jeu ; aucun message réseau de plus.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local H = KV.ConvoyHitch or {}
KV.ConvoyHitch = H

H.SCRIPTS = { ["Base.KV_ArmyTractor"] = true, ["Base.KV_ArmyLowboyTrailer"] = true }
H.RANGE = 10              -- cases autour de l'origine du véhicule (le jeu : 6)

-- Un véhicule du convoi ?
function H.ours(vehicle)
    if vehicle == nil then return false end
    local ok, name = pcall(function() return vehicle:getScriptName() end)
    return ok and H.SCRIPTS[name] == true
end

-- Comme le jeu, plus loin : le premier véhicule du convoi, autre que `vehicle`, qui peut s'atteler par ces attaches.
function H.findFar(square, vehicle, attachmentA, attachmentB)
    local cell = getCell()
    if cell == nil then return nil end
    local sx, sy, sz = square:getX(), square:getY(), square:getZ()
    for y = sy - H.RANGE, sy + H.RANGE do
        for x = sx - H.RANGE, sx + H.RANGE do
            local sq = cell:getGridSquare(x, y, sz)
            if sq then
                local objs = sq:getMovingObjects()
                for i = 1, objs:size() do
                    local o = objs:get(i - 1)
                    if instanceof(o, "BaseVehicle") and o ~= vehicle and H.ours(o)
                        and vehicle:canAttachTrailer(o, attachmentA, attachmentB) then
                        return o
                    end
                end
            end
        end
    end
    return nil
end

-- Enveloppe la recherche du jeu (une seule fois) : son résultat d'abord, la nôtre seulement pour le convoi.
function H.install()
    local U = ISVehicleTrailerUtils
    if U == nil or type(U.getTowableVehicleNear) ~= "function" or U.KV_convoyHitch then return false end
    local original = U.getTowableVehicleNear
    U.KV_convoyHitch = true
    U.getTowableVehicleNear = function(square, ignoreVehicle, attachmentA, attachmentB)
        local found = original(square, ignoreVehicle, attachmentA, attachmentB)
        if found ~= nil or square == nil or not H.ours(ignoreVehicle) then return found end
        return H.findFar(square, ignoreVehicle, attachmentA, attachmentB)
    end
    return true
end

H.install()
if not H.hooked then
    H.hooked = true
    Events.OnGameStart.Add(function() H.install() end)
end
