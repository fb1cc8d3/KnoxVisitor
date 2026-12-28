-- Knox Visitor : l'infobulle du Rayon du Visiteur montre ses charges et les minutes avant la prochaine charge.
--
-- Pourquoi : en testant la 0.3.0 de Retro Ray Gun, le joueur a cru que les charges ne revenaient pas ; il avait
-- attendu moins d'une minute réelle (20 minutes de jeu par charge, soit environ 1 min 15 s réelle avec la journée de
-- 1 h 30 des préréglages du jeu : Sandbox/Apocalypse.lua, DayLength = 4).
--
-- Deux lignes sous celles du jeu : « Charges : 3 / 6 » et « Prochaine charge : 12 min de jeu » (ou « Charges
-- pleines »). Même méthode que la Lame du Visiteur (lot « lame », KV_BladeClient.lua) :
--   - ISToolTipInv:render appelle deux fois self.item:DoTooltip(self.tooltip) (mesure, puis dessin :
--     media/lua/client/ISUI/ISToolTipInv.lua, render) ;
--   - pendant ce render, ISToolTipInv voit un objet « relais » : son DoTooltip appelle celui du jeu, puis ajoute nos
--     lignes avec la mise en page des infobulles du jeu : tooltip:beginLayout(), layout:addItem(),
--     item:setLabel/setValue(texte, r, g, b, a), layout:render(gauche, haut, tooltip), tooltip:endLayout(layout),
--     tooltip:setHeight(y + bas) (comme media/lua/client/Farming/CFarmingSystem.lua, l. 62-161 ; Umbrella :
--     ObjectTooltip.beginLayout/endLayout, ObjectTooltip.Layout.addItem/render, LayoutItem.setLabel/setValue) ;
--     InventoryItem.DoTooltip finit par tooltip:setHeight(y + padBottom), padBottom = 5 (ObjectTooltip.<init>) :
--     on ajoute nos lignes juste au-dessus de cette marge ;
--   - toute autre méthode demandée au relais passe au vrai rayon ; l'objet d'origine est remis même après une erreur.
-- Pas de item:setTooltip (il écrit dans le ModData de l'objet : InventoryItem.setTooltip) ni de texte variable passé à
-- getText (Translator.getTextInternal le note comme traduction manquante) : les nombres sont ajoutés hors de getText,
-- ou passés en %1 d'une clé qui existe.
--
-- Plusieurs mods (et la Lame du Visiteur) enveloppent aussi ISToolTipInv.render : chacun garde la fonction d'avant et
-- l'appelle ; pour un objet qui n'est pas le rayon, on passe la main sans rien toucher.

require "ISUI/ISToolTipInv"
require "KnoxVisitor/KV_Ray"

local KV = KnoxVisitor
local Ray = KV.Ray
local RT = {}
Ray.tooltip = RT

RT.PAD_LEFT = 5          -- ObjectTooltip.padLeft et padBottom (ObjectTooltip.<init>, jar 42.22.2)
RT.PAD_BOTTOM = 5
RT.GREEN = { 0.45, 1.0, 0.55 }   -- le vert du rayon

-- Les lignes à afficher : { { label, value }, ... } (value peut être nil). nowHours : heures de jeu.
function RT.lines(gun, nowHours)
    local ammo, max, minutes = Ray.status(gun, nowHours)
    local out = { { getText("Tooltip_KV_RayCharges"), tostring(ammo) .. " / " .. tostring(max) } }
    if minutes == nil then
        table.insert(out, { getText("Tooltip_KV_RayFull"), nil })
    else
        table.insert(out, { getText("Tooltip_KV_RayNextCharge"), getText("Tooltip_KV_RayMinutes", minutes) })
    end
    return out
end

function RT.addRows(tooltip, gun)
    local layout = tooltip:beginLayout()
    for i, l in ipairs(RT.lines(gun, getGameTime():getWorldAgeHours())) do
        local row = layout:addItem()
        row:setLabel(l[1], 1, 1, 0.8, 1)
        if l[2] then
            if i == 1 then row:setValue(l[2], RT.GREEN[1], RT.GREEN[2], RT.GREEN[3], 1)
            else row:setValue(l[2], 1, 1, 1, 1) end
        end
    end
    local y = layout:render(RT.PAD_LEFT, tooltip:getHeight() - RT.PAD_BOTTOM, tooltip)
    tooltip:endLayout(layout)
    tooltip:setHeight(y + RT.PAD_BOTTOM)
end

-- L'objet « relais » vu par ISToolTipInv pendant le dessin de l'infobulle du rayon.
function RT.relay(item)
    local relay = {}
    relay.DoTooltip = function(_, tooltip)
        item:DoTooltip(tooltip)
        RT.addRows(tooltip, item)
    end
    -- 0.7.2 : __index est une table, comme pour un objet du jeu : la bibliothèque Starlit (et d'autres mods) y remplace
    -- DoTooltip le temps du dessin ; avec une fonction, erreur à chaque image et pas d'infobulle.
    local methods = setmetatable({}, { __index = function(_, k)
        return function(_, ...) return item[k](item, ...) end
    end })
    return setmetatable(relay, { __index = methods })
end

function RT.install()
    if not ISToolTipInv or ISToolTipInv.KV_rayTooltip then return false end
    ISToolTipInv.KV_rayTooltip = true
    local previous = ISToolTipInv.render
    ISToolTipInv.render = function(self, ...)
        local item = self.item
        -- le relais de la Lame du Visiteur (KnoxVisitor.tooltipRelay, KV_BladeClient.lua) n'est jamais un rayon : une
        -- seule série de lignes par infobulle
        if item == nil or item == KV.tooltipRelay or not Ray.isRay(item) then return previous(self, ...) end
        local relay, before = RT.relay(item), KV.tooltipRelay
        self.item = relay
        KV.tooltipRelay = relay
        local ok, err = pcall(previous, self, ...)
        KV.tooltipRelay = before
        self.item = item
        if not ok then error(err) end
    end
    return true
end

RT.install()
