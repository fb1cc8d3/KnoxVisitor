-- Knox Visitor 0.6.1 : la fenêtre « Contrôle des gyrophares » du jeu (ISLightbarUI) sans les boutons de sirène quand
-- elle est ouverte dans le tracteur M1070. Le tracteur n'a pas de sirène (KV_Convoy.txt, bloc lightbar sans
-- soundSiren) ; sans ce fichier, les 4 boutons restaient là, ne faisaient aucun bruit et attiraient pourtant les zombies
-- (banc du 17/12/2026 ; le serveur remet aussi la sirène d'un tracteur à 0 : server/KnoxVisitor/KV_ConvoySirenServer.lua).
--
-- Dans le tracteur : les boutons ÉTEINT, CRIARD, ALERTE et ALARME sont cachés (un bouton caché ne reçoit plus de clic),
-- leurs voyants et leurs noms ne sont plus dessinés, une ligne « Pas de sirène sur ce camion. » prend leur place ; à la
-- manette, la molette puis Fermer. La molette des gyrophares et le reste de la fenêtre sont ceux du jeu. Dans un autre
-- véhicule (police, rangers…), la fenêtre du jeu ne change pas.
--
-- Preuves (jeu 42.23, client/Vehicles/ISUI/ISLightbarUI.lua) : createChildren crée btn_sndStandby, btn_sndYelp,
-- btn_sndWall, btn_sndAlarm, lightsKnob et close, puis les range pour la manette (insertNewLineOfButtons) ; prerender
-- dessine le titre (IGUI_VehicleLightbar_Title), les voyants et les noms des boutons de sirène, puis replace la molette
-- sur le mode lu dans le véhicule ; new() lit le véhicule du joueur (o.vehicle). ISPanelJoypad.joypadButtonsY est la
-- liste des lignes de la manette (client/ISUI/ISPanelJoypad.lua).

require "Vehicles/ISUI/ISLightbarUI"

if ISLightbarUI == nil then return end

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

KV.ConvoyLightbarUI = KV.ConvoyLightbarUI or {}
local LU = KV.ConvoyLightbarUI

LU.TRACTOR = "Base.KV_ArmyTractor"
LU.SIREN_BUTTONS = { "btn_sndStandby", "btn_sndYelp", "btn_sndWall", "btn_sndAlarm" }
LU.NOTE_X, LU.NOTE_Y = 110, 125   -- milieu de la place des 4 boutons (x 50 à 170, y 50 à 210)

function LU.isTractor(ui)
    local vehicle = ui and ui.vehicle
    return vehicle ~= nil and vehicle:getScriptName() == LU.TRACTOR
end

function LU.createChildren(ui)
    LU.gameCreateChildren(ui)
    if not LU.isTractor(ui) then return end
    for _, key in ipairs(LU.SIREN_BUTTONS) do
        local button = ui[key]
        if button then button:setVisible(false) end
    end
    ui.joypadButtonsY = {}
    ui:insertNewLineOfButtons(ui.lightsKnob)
    ui:insertNewLineOfButtons(ui.close)
end

function LU.prerender(ui)
    if not LU.isTractor(ui) then return LU.gamePrerender(ui) end
    ui.backgroundColor.a = 0.7
    ISPanelJoypad.prerender(ui)
    ui:drawTextCentre(getText("IGUI_VehicleLightbar_Title"), ui:getWidth() / 2, 10, 1, 1, 1, 1, UIFont.Medium)
    ui:drawTextCentre(getText("IGUI_KV_NoSiren"), LU.NOTE_X, LU.NOTE_Y, 0.8, 0.8, 0.8, 1, UIFont.Small)
    local lights = ui.vehicle:getLightbarLightsMode()
    if lights ~= ui.lightsKnob:getValue() and ui.lightsKnob.dragging == false then
        ui.lightsKnob:setKnobPosition(lights)
    end
end

if not LU.installed then
    LU.installed = true
    LU.gameCreateChildren = ISLightbarUI.createChildren
    LU.gamePrerender = ISLightbarUI.prerender
    function ISLightbarUI:createChildren() return LU.createChildren(self) end
    function ISLightbarUI:prerender() return LU.prerender(self) end
end
