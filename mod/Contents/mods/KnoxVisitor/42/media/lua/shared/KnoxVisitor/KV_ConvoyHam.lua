-- Knox Visitor 0.6.1 : la radio de bord du tracteur M1070 est une radio amateur (pièce Radio, gabarit Radio_HAM du jeu,
-- scripts/KnoxVisitor/KV_Convoy.txt), qui entend la balise du copilote sur 243,0 MHz.
--
-- Choix du joueur (Q12 = B, brainstorm du convoi, 16/12/2026) : la radio amateur civile du jeu, Base.HamRadio1 (10 à
-- 500 MHz, portée 7 500 cases, deux sens). Allumée et réglée sur 243,0 MHz, elle donne le « chaud et froid » de la
-- balise à qui est assis dans le tracteur (client/KnoxVisitor/KV_BeaconClient.lua, C.listening).
--
-- Qui la reçoit :
--   - un tracteur neuf : create = Vehicles.Create.Radio_HAM (le jeu : une HamRadio1, sauf pour un véhicule
--     « Police ») ;
--   - un tracteur posé avec la 0.6.0 (poste FM du gabarit Radio) : init = KnoxVisitor.ConvoyHam.init (ci-dessous)
--     remplace le poste FM par une HamRadio1 au chargement, comme le jeu quand un joueur pose une radio
--     (ISInstallVehiclePart:complete : setInventoryItem, puis Vehicles.InstallComplete.Radio, qui règle l'appareil de
--     la pièce d'après l'objet et appelle transmitPartItem) ;
--   - un tracteur d'avant la 0.6.0, remplacé par le serveur (KV_SiteServer.lua, giveState) : il garde la radio amateur
--     du neuf ; son vieux poste FM n'est pas recopié (H.accepts).
-- Sans marque « déjà fait » (au contraire de la roue de secours, KV_ConvoySpare.lua) : seul un objet que la pièce
-- refuse est remplacé, et un joueur ne peut y poser qu'une radio amateur (liste itemType). Le remplacement ne se fait
-- donc qu'une fois, et une radio enlevée par un joueur (pièce vide) n'est jamais rendue. Le serveur (ou la partie
-- solo) remplace ; le jeu d'un joueur ne fait rien, il reçoit l'objet du serveur. Banc : dev/test_radio.lua.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local H = KV.ConvoyHam or {}
KV.ConvoyHam = H

H.PART = "Radio"
H.ITEM = "Base.HamRadio1"

local function log(msg)
    print("[KnoxVisitor] radio: " .. msg)
end

-- La pièce accepte-t-elle cet objet ? (sa liste itemType : Base.HamRadio1, Base.HamRadio2, Base.HamRadioMakeShift)
function H.accepts(part, item)
    if part == nil or item == nil then return false end
    local types = part:getItemType()
    if types == nil then return false end
    local full = item:getFullType()
    for i = 0, types:size() - 1 do
        if types:get(i) == full then return true end
    end
    return false
end

-- La radio amateur à la place de l'objet de la pièce, réglée comme le jeu la règle à la pose.
function H.give(vehicle, part)
    local item = instanceItem(H.ITEM)
    if item == nil then return nil end
    part:setInventoryItem(item)
    if Vehicles ~= nil and Vehicles.InstallComplete ~= nil and type(Vehicles.InstallComplete.Radio) == "function" then
        Vehicles.InstallComplete.Radio(vehicle, part)
    elseif isServer() then
        vehicle:transmitPartItem(part)
    end
    return item
end

function H.init(vehicle, part)
    if isClient() then return end
    if vehicle == nil or part == nil then return end
    local old = part:getInventoryItem()
    if old == nil then return end                  -- enlevée par un joueur : pas rendue
    if H.accepts(part, old) then return end        -- tracteur neuf : create a posé la radio amateur
    local item = H.give(vehicle, part)
    log("tractor " .. tostring(vehicle:getId()) .. " from 0.6.0: " .. tostring(old:getFullType()) .. " replaced by " ..
        tostring(item ~= nil and item:getFullType() or "nothing"))
end
