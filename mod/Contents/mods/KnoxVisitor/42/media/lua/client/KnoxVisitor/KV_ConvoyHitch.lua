-- Knox Visitor 0.6.0 : le menu d'attelage du jeu trouve la remorque du convoi, et le joueur trouve où se mettre.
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
--
-- 0.6.0, essai du routier du 14/12/2026 : « Dételer » et « Atteler », depuis l'un ou l'autre véhicule, finissaient
-- sur « Impossible de se frayer un chemin vers la remorque. ». ISVehicleMenu.onAttachTrailer et onDetachTrailer
-- passent par ISVehicleTrailerUtils.walkToTrailer(joueur, véhicule qui tire, attache, action) : il envoie le joueur à
-- l'une des deux places de BaseVehicle.getPlayerTrailerWorldPos (coins de la boîte extents + 0,35 du côté de
-- l'attache). Pour le tracteur, ces places sont dans la remorque (le col de cygne commence 0,24 derrière sa boîte) ;
-- le jeu les refuse toutes les deux et affiche le message. Pour le seul tracteur du convoi (le véhicule qui tire, que
-- le menu soit ouvert depuis le tracteur ou depuis la remorque), on envoie le joueur à côté de la sellette, sur une
-- case libre, assez près de l'attache pour ISDetachTrailerFromVehicle.perform, qui ne fait rien au-delà de 4 « cases »
-- au sens de character:DistTo(x, y) : la seule version de DistTo à deux nombres prend des entiers (DistTo(int, int),
-- l'attache est ramenée au coin de sa case) et additionne les écarts, |x - ⌊xa⌋| + |y - ⌊ya⌋| (banc du 14/12/2026,
-- partie hébergée : place à 2,34 de l'attache, DistTo 4,30, dételage refusé sans un mot). On compte donc comme lui, avec
-- de la marge (H.MAX_HITCH). Si aucune case ne va, ou en triche de mécanique (ISVehicleMechanics.cheat), le jeu fait
-- comme avant. L'échec de la marche affiche le message du jeu (le jeu passe ISVehicleMenu.onTrailerPathFail, qui
-- n'existe pas).
--
-- 0.6.1 (2e brainstorm du convoi, choix du joueur du 17/12/2026, Q4) : sur un serveur qui interdit le remorquage
-- (options DisableVehicleTowing ou DisableTrailerTowing), le menu du jeu n'offre plus d'atteler le tracteur et la
-- remorque du convoi (client/Vehicles/ISUI/ISVehicleMenu.lua l. 495-590 : le tracteur est un « véhicule », la M1000 une
-- « remorque », et il faut les deux options à faux) ; une M1000 dételée y serait perdue pour toujours. La paire du
-- convoi se rattelle toujours, comme un seul véhicule en deux morceaux : quand l'une de ces options est vraie, la
-- tranche du jeu (même texte ContextMenu_Vehicle_AttachTrailer, même action ISVehicleMenu.onAttachTrailer) est ajoutée
-- pour nos deux véhicules seulement. Le serveur ne regarde aucune option à l'attelage (server/Vehicles/
-- VehicleCommands.lua l. 330-342). Les autres véhicules suivent les options, le treuil aussi (KV_ConvoyWinch.lua).
-- Tourne chez chaque joueur (solo et multijoueur), dans le jeu ; aucun message réseau de plus.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local H = KV.ConvoyHitch or {}
KV.ConvoyHitch = H

H.SCRIPTS = { ["Base.KV_ArmyTractor"] = true, ["Base.KV_ArmyLowboyTrailer"] = true }
H.TRACTOR = "Base.KV_ArmyTractor"
H.RANGE = 10              -- cases autour de l'origine du véhicule (le jeu : 6)
H.SIDES = { 2.30, 2.90 }  -- x des places, dans le repère du tracteur : sa boîte fait 1,30 de chaque côté, le col de
                          -- cygne de la remorque 1,655 au plus
H.ALONG = { 0.0, -0.6, 0.6, -1.2, 1.2 }  -- décalages le long du tracteur, autour de l'attache
H.MAX_HITCH = 3.7         -- au plus 3,7 à la façon de DistTo(int, int) : |x - ⌊xa⌋| + |y - ⌊ya⌋| (le jeu : rien au-delà de 4 ;
                          -- le joueur arrive à 0,03 près de la place, banc du 14/12/2026)

-- Un véhicule du convoi ?
function H.ours(vehicle)
    if vehicle == nil then return false end
    local ok, name = pcall(function() return vehicle:getScriptName() end)
    return ok and H.SCRIPTS[name] == true
end

-- Le tracteur du convoi ?
function H.isTractor(vehicle)
    if vehicle == nil then return false end
    local ok, name = pcall(function() return vehicle:getScriptName() end)
    return ok and name == H.TRACTOR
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

local vWorld, vHitch

-- La première place libre d'un côté (side : 1 gauche, -1 droite) : x, y du monde, ou nil.
local function sideSpot(vehicle, side, az, hx, hy, z, cell)
    local fx, fy = math.floor(hx), math.floor(hy)
    for _, sx in ipairs(H.SIDES) do
        for _, dz in ipairs(H.ALONG) do
            vehicle:getWorldPos(side * sx, 0, az + dz, vWorld)
            local wx, wy = vWorld:x(), vWorld:y()
            if math.abs(wx - fx) + math.abs(wy - fy) <= H.MAX_HITCH then
                local sq = cell:getGridSquare(math.floor(wx), math.floor(wy), z)
                if sq ~= nil and sq:isFree(false) then return wx, wy end
            end
        end
    end
    return nil, nil
end

-- Places où envoyer le joueur, à côté de l'attache `attachment` de `vehicle` : au plus une de chaque côté, sur une
-- case libre, à moins de H.MAX_HITCH de l'attache ; liste à plat x, y, z (ISPathFindAction:pathToNearest), vide si
-- rien ne va.
function H.sidePositions(vehicle, attachment)
    local script = vehicle:getScript()
    local att = script ~= nil and script:getAttachmentById(attachment) or nil
    local sq0 = vehicle:getSquare()
    local cell = getCell()
    if att == nil or sq0 == nil or cell == nil then return {} end
    vWorld = vWorld or Vector3f.new()
    vHitch = vHitch or Vector3f.new()
    vehicle:getTowingWorldPos(attachment, vHitch)
    local hx, hy, z = vHitch:x(), vHitch:y(), sq0:getZ()
    local az = att:getOffset():z()
    local out = {}
    for _, side in ipairs({ 1, -1 }) do
        local wx, wy = sideSpot(vehicle, side, az, hx, hy, z, cell)
        if wx ~= nil then
            table.insert(out, wx)
            table.insert(out, wy)
            table.insert(out, z)
        end
    end
    return out
end

-- Enveloppe la recherche du jeu (une seule fois) : son résultat d'abord, la nôtre seulement pour le convoi.
function H.installSearch()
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

-- Enveloppe la marche jusqu'à l'attelage (une seule fois) : pour le tracteur du convoi, à côté de la sellette.
function H.installWalk()
    local U = ISVehicleTrailerUtils
    if U == nil or type(U.walkToTrailer) ~= "function" or U.KV_convoyWalk then return false end
    local original = U.walkToTrailer
    U.KV_convoyWalk = true
    U.walkToTrailer = function(playerObj, vehicle, attachment, nextAction)
        if (ISVehicleMechanics ~= nil and ISVehicleMechanics.cheat) or not H.isTractor(vehicle) then
            return original(playerObj, vehicle, attachment, nextAction)
        end
        local ok, locations = pcall(H.sidePositions, vehicle, attachment)
        if not ok or type(locations) ~= "table" or #locations == 0 then
            return original(playerObj, vehicle, attachment, nextAction)
        end
        local action = ISPathFindAction:pathToNearest(playerObj, locations)
        action:setOnFail(U.onTrailerPathFail, playerObj)
        ISTimedActionQueue.add(action)
        if nextAction then ISTimedActionQueue.add(nextAction) end
        return true
    end
    return true
end

-- Le serveur interdit-il d'atteler notre paire par le menu du jeu ? (multijoueur seulement, comme le jeu)
function H.pairBlocked()
    if not isClient() then return false end
    local options = getServerOptions()
    if options == nil then return false end
    return options:getBoolean("DisableVehicleTowing") == true or options:getBoolean("DisableTrailerTowing") == true
end

-- La tranche « Atteler » du jeu pour notre paire, quand le jeu l'a retenue : le tracteur tire, attaches « trailer ».
function H.addPairSlice(playerObj, vehicle, menu)
    if not H.ours(vehicle) or not H.pairBlocked() then return false end
    if vehicle:getVehicleTowing() ~= nil or vehicle:getVehicleTowedBy() ~= nil then return false end
    local other = ISVehicleTrailerUtils.getTowableVehicleNear(vehicle:getSquare(), vehicle, "trailer", "trailer")
    if not H.ours(other) then return false end
    local tractor, trailer = vehicle, other
    if not H.isTractor(tractor) then tractor, trailer = other, vehicle end
    if not H.isTractor(tractor) or H.isTractor(trailer) then return false end
    local text = getText("ContextMenu_Vehicle_AttachTrailer", ISVehicleMenu.getVehicleDisplayName(trailer),
        ISVehicleMenu.getVehicleDisplayName(tractor))
    menu:addSlice(text, getTexture("media/ui/ZoomIn.png"), ISVehicleMenu.onAttachTrailer, playerObj, tractor,
        "trailer", "trailer")
    return true
end

-- Enveloppe le menu de remorquage du jeu (une seule fois) : le jeu d'abord, la tranche de notre paire ensuite.
function H.installMenu()
    local M = ISVehicleMenu
    if M == nil or type(M.doTowingMenu) ~= "function" or M.KV_convoyPair then return false end
    local original = M.doTowingMenu
    M.KV_convoyPair = true
    M.doTowingMenu = function(playerObj, vehicle, menu)
        local result = original(playerObj, vehicle, menu)
        local ok, err = pcall(H.addPairSlice, playerObj, vehicle, menu)
        if not ok then print("[KnoxVisitor] hitch: menu failed: " .. tostring(err)) end
        return result
    end
    return true
end

function H.install()
    local a = H.installSearch()
    local b = H.installWalk()
    local c = H.installMenu()
    return a or b or c
end

H.install()
if not H.hooked then
    H.hooked = true
    Events.OnGameStart.Add(function() H.install() end)
end
