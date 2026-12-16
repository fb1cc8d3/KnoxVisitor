-- Knox Visitor 0.6.1 : la roue de secours du M1070 dans la fenêtre de mécanique (jeu de chaque joueur).
--
-- La pièce KV_SpareTire (shared/KnoxVisitor/KV_ConvoySpare.lua) garde son air (container contentType = Air) : démontée,
-- la roue sort gonflée et se monte telle quelle sur un essieu. Mais la fenêtre de mécanique du jeu propose alors
-- « Gonfler » et « Dégonfler » (client/Vehicles/ISUI/ISVehicleMechanics.lua, doPartContextMenu : toute pièce à air qui
-- a un objet), et ces actions appellent vehicle:setTireInflation(part:getWheelIndex(), ...)
-- (shared/Vehicles/TimedActions/ISInflateTire.lua, ISDeflateTire.lua). La roue de secours n'est pas une roue du
-- véhicule : son indice est -1, et le jeu lève « IllegalArgumentException: invalid wheel index »
-- (Bullet.setTireInflation ; banc du 16/12/2026, jeu 42.23). Ces deux choix sont donc retirés du menu de cette pièce,
-- après que le jeu l'a construit ; tout le reste du menu (démonter, réparer…) reste celui du jeu.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local C = KV.ConvoySpareClient or {}
KV.ConvoySpareClient = C

C.PART = "KV_SpareTire"
C.HIDDEN = { "IGUI_InflateTire", "IGUI_DeflateTire" }   -- textes du jeu des deux choix

-- Retire du menu de la pièce les choix qui demandent une roue du véhicule.
function C.trim(part, context)
    if part == nil or context == nil or part:getId() ~= C.PART then return 0 end
    local n = 0
    for _, key in ipairs(C.HIDDEN) do
        local name = getText(key)
        if context:getOptionFromName(name) ~= nil then
            context:removeOptionByName(name)
            n = n + 1
        end
    end
    return n
end

-- Enveloppe ISVehicleMechanics.doPartContextMenu (une seule fois) : le menu du jeu d'abord, puis le tri.
function C.install()
    local M = ISVehicleMechanics
    if M == nil or type(M.doPartContextMenu) ~= "function" or M.KV_convoySpare then return false end
    local original = M.doPartContextMenu
    M.KV_convoySpare = true
    M.doPartContextMenu = function(self, part, x, y)
        local result = original(self, part, x, y)
        local ok, err = pcall(C.trim, part, self.context)
        if not ok then print("[KnoxVisitor] spare: menu failed: " .. tostring(err)) end
        return result
    end
    return true
end

C.install()
if not C.hooked then
    C.hooked = true
    Events.OnGameStart.Add(function() C.install() end)
end
