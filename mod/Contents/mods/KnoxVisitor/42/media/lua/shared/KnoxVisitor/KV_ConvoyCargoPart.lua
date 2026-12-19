-- Knox Visitor 0.6.0 : le coffre de la remorque du convoi (pièce TrailerTrunk, gabarit Trunk/part/TrailerTrunk du jeu)
-- dans un monde commencé avant la 0.6.0. Choix du joueur du 15/12/2026 : le remplir une seule fois, au premier
-- chargement.
--
-- Un convoi neuf reçoit son chargement à la pose (server/KnoxVisitor/KV_SiteServer.lua, S.fillConvoyCargo, qui note
-- P.MARK dans le ModData de la remorque). Une remorque posée avant la 0.6.0 n'avait pas de coffre : au chargement, le
-- jeu lui ajoute la pièce, sans objet (comme les essieux animés, KV_ConvoyAxlePart.lua), et le coffre reste vide.
-- init = KnoxVisitor.ConvoyCargoPart.init (KV_Convoy.txt), appelé par le jeu pour la pièce :
--   - pose l'objet de la pièce s'il manque (Base.TrailerTrunk, VehicleUtils.createPartInventoryItem du jeu, comme
--     Vehicles.Create.Default) et l'envoie aux joueurs ;
--   - met la remorque en attente : P.DELAY_TICKS plus tard (le jeu a alors rattelé ce qui pouvait l'être et chargé le
--     tracteur), un tracteur d'avant la 0.6.0 dont la cabine contient le pivot de la remorque est remplacé, 4 cases
--     plus en avant, et attelé (KV_SiteServer.lua, S.refitOldConvoy ; essayé à chaque chargement tant qu'il ne l'est
--     pas : quelqu'un dans la cabine, pas de place devant) ; puis, si P.MARK n'est toujours pas là (un convoi neuf la
--     reçoit dans le tick de sa pose) et si le coffre est vide, le serveur y met le chargement, l'envoie objet par
--     objet aux joueurs (ils ont alors la remorque : sinon « sendItemsToContainer: invalid vehicle id ») et note la
--     marque. Un coffre qui contient déjà quelque chose est seulement marqué : on n'y ajoute rien.
-- Seul le serveur (ou la partie solo) agit ; le jeu d'un joueur ne fait rien. Banc : dev/test_site.lua.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local P = KV.ConvoyCargoPart or {}
KV.ConvoyCargoPart = P

P.PART = "TrailerTrunk"
P.MARK = "KV_cargo"        -- ModData de la remorque : chargement mis (même nom que S.CONVOY.cargoMark)
P.DELAY_TICKS = 100        -- environ 10 s sur un serveur (OnTick 10 fois par seconde), 2 à 3 s en solo
P.pending = P.pending or {}

local function log(msg)
    print("[KnoxVisitor] convoy: " .. msg)
end

-- La remorque attendue est-elle encore dans le monde (zone pas déchargée entre-temps) ?
local function stillThere(vehicle)
    local ok, removed = pcall(function() return vehicle:isRemovedFromWorld() end)
    return ok and not removed
end

function P.fillOnce(vehicle)
    if not stillThere(vehicle) then return end    -- pas marquée : on réessaiera au prochain chargement
    local S = KV.Site and KV.Site.server
    if S ~= nil and type(S.refitOldConvoy) == "function" then S.refitOldConvoy(vehicle) end
    -- 0.6.5 : le grillage du site sous les rampes baissées, retiré une fois (KV_SiteServer.lua, S.clearRampLanding)
    if S ~= nil and type(S.clearRampLanding) == "function" then S.clearRampLanding(vehicle) end
    local md = vehicle:getModData()
    if md[P.MARK] then return end                  -- convoi neuf : chargement mis à la pose
    local part = vehicle:getPartById(P.PART)
    local cont = part ~= nil and part:getItemContainer() or nil
    if S == nil or type(S.fillConvoyCargo) ~= "function" or cont == nil then return end
    if not cont:isEmpty() then
        md[P.MARK] = true
        if isServer() then vehicle:transmitModData() end
        log("trailer " .. tostring(vehicle:getId()) .. " from before 0.6.0: trunk not empty, left as it is")
        return
    end
    local n = S.fillConvoyCargo(vehicle, isServer())
    if isServer() then vehicle:transmitModData() end
    log("trailer " .. tostring(vehicle:getId()) .. " from before 0.6.0: trunk filled once, cargo " .. tostring(n))
end

function P.tick()
    local keep = {}
    for _, e in ipairs(P.pending) do
        e.left = e.left - 1
        if e.left > 0 then table.insert(keep, e) else P.fillOnce(e.v) end
    end
    P.pending = keep
    if #keep == 0 then
        Events.OnTick.Remove(P.tick)
        P.ticking = false
    end
end

function P.init(vehicle, part)
    if isClient() then return end
    if vehicle == nil or part == nil then return end
    if part:getInventoryItem() == nil and VehicleUtils and type(VehicleUtils.createPartInventoryItem) == "function" then
        if VehicleUtils.createPartInventoryItem(part) ~= nil and isServer() then vehicle:transmitPartItem(part) end
    end
    for _, e in ipairs(P.pending) do
        if e.v == vehicle then return end
    end
    table.insert(P.pending, { v = vehicle, left = P.DELAY_TICKS })
    if not P.ticking then
        P.ticking = true
        Events.OnTick.Add(P.tick)
    end
end
