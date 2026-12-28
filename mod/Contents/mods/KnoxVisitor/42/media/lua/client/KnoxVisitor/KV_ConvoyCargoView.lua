-- Knox Visitor 0.6.1 : le générateur qu'on voit sur le plateau de la semi-remorque M1000 (jeu de chaque joueur).
--
-- Choix du joueur (16/12/2026, idée 9 B1 du designer) : tant qu'un générateur est dans le coffre de la remorque
-- (pièce TrailerTrunk), son modèle rouge se voit sur le plateau, entre les caisses et les rampes ; quand un joueur l'a
-- pris, il disparaît, et il revient si quelqu'un remet un générateur dans le coffre.
-- Le modèle est celui de la pièce cachée KV_CargoGenerator (scripts/KnoxVisitor/KV_Convoy.txt), qui porte l'objet
-- KnoxVisitor.ConvoyCargoView pour être dessinée (comme les essieux animés). Ce fichier ne change que l'affichage, dans
-- ce jeu : part:setModelVisible("Default", ...) ; rien n'est envoyé, rien n'est écrit dans la sauvegarde. Le contenu
-- du coffre est lu dans ce jeu : le serveur l'envoie à chaque joueur.
-- La boucle des essieux (KV_ConvoyAxle.lua, environ 6 fois par seconde) appelle V.tick avec les véhicules du convoi
-- chargés ici ; un modèle n'est changé que quand l'état change.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local V = KV.ConvoyCargoView or {}
KV.ConvoyCargoView = V

V.TRAILER = "Base.KV_ArmyLowboyTrailer"
V.PART = "KV_CargoGenerator"
V.MODEL = "Default"
V.TRUNK = "TrailerTrunk"
V.GENERATOR = "^Base%.Generator"       -- les générateurs du jeu : Base.Generator, Base.Generator_Yellow, …
V.shown = V.shown or {}                 -- id du véhicule -> { v = véhicule, item = objet de la pièce, want = montré }

-- Un générateur est-il dans le coffre de cette remorque (dans ce jeu) ?
function V.hasGenerator(vehicle)
    local trunk = vehicle:getPartById(V.TRUNK)
    local cont = trunk ~= nil and trunk:getItemContainer() or nil
    if cont == nil then return false end
    local items = cont:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item ~= nil and string.find(item:getFullType(), V.GENERATOR) ~= nil then return true end
    end
    return false
end

function V.update(vehicle)
    local part = vehicle:getPartById(V.PART)
    if part == nil then return end
    local want = V.hasGenerator(vehicle)
    -- 0.7.2 : une remorque revenue aussitôt garde son numéro, mais c'est un objet neuf, modèle visible
    local id, item = vehicle:getId(), part:getInventoryItem()
    local s = V.shown[id]
    if s ~= nil and s.v == vehicle and s.item == item and s.want == want then return end
    part:setModelVisible(V.MODEL, want)
    V.shown[id] = { v = vehicle, item = item, want = want }
end

-- list = { { v = véhicule, info = ... } } (KV_ConvoyAxle.lua) : les remorques du convoi chargées dans ce jeu.
function V.tick(list)
    local seen = {}
    for i = 1, #list do
        local v = list[i].v
        if v ~= nil and v:getScriptName() == V.TRAILER then
            seen[v:getId()] = true
            V.update(v)
        end
    end
    for id, _ in pairs(V.shown) do
        if not seen[id] then V.shown[id] = nil end    -- remorque déchargée : son modèle sera relu au retour
    end
end
