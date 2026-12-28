-- Knox Visitor 0.1.0 : la Lame du Visiteur, chez le joueur (même maniement que le Ray Saber).
--
-- 1. Allumer / éteindre :
--    - le menu « Allumer / Éteindre » du jeu (clic droit sur la lame tenue en main) ;
--    - une touche, réglable dans Options > Mods > Lame du Visiteur (par défaut celle à droite de M en AZERTY,
--      l'apostrophe en QWERTY : la même que le Ray Saber, chacun allume l'arme qu'il tient).
--    Il faut au moins une minute de charge, sinon grésillement et message.
-- 2. Surveillance (6 fois par seconde) : modèle 3D et dégâts, extinction quand la lame est vide ou quitte les mains,
--    bourdonnement très discret, messages « lame faible » / « lame épuisée ».
-- 3. Infobulle : charge en % et temps avant d'être pleine (ou temps qui reste, allumée).
-- 4. Multijoueur : la lame des autres joueurs prend le modèle allumé / éteint qu'ils ont choisi.
--
-- La charge n'est jamais calculée ici : elle vient du serveur (commande bladeCharge, à ce joueur seul, 0.5.2), ou, en
-- solo, de server/KV_BladeServer.lua.
--
-- Appels du jeu vérifiés (42.22.2) :
--   ISInventoryPaneContextMenu.onActivateItem(objet, numéro du joueur) : menu « Allumer / Éteindre » de tout objet
--     allumable tenu en main (media/lua/client/ISUI/ISInventoryPaneContextMenu.lua, l. 866-872 et 2853) ;
--   PZAPI.ModOptions:create / addKeyBind / addSlider, option:getValue() (media/lua/client/PZAPI/ModOptions.lua) ;
--   ISToolTipInv:render appelle deux fois self.item:DoTooltip(self.tooltip) (mesure puis dessin,
--     media/lua/client/ISUI/ISToolTipInv.lua) ; InventoryItem.DoTooltip finit par tooltip:setHeight(y + padBottom),
--     padBottom = 5 (ObjectTooltip.<init>) ; tooltip:beginLayout / layout:addItem / setLabel / setValue /
--     layout:render(x, y, tooltip) / endLayout : comme media/lua/client/Farming/CFarmingSystem.lua ;
--     ObjectTooltip.DrawText ne dessine rien en mesure (measureOnly) ;
--   getText(clé, valeurs...) : Translator.getText remplace %1, %2 ; un nombre entier s'écrit sans « .0 »
--     (Translator.fixupArgs) ;
--   getOnlinePlayers() chez un joueur = GameClient.instance.getPlayers() (LuaManager.GlobalObject).

require "KnoxVisitor/KV_Blade"
require "ISUI/ISInventoryPaneContextMenu"
require "ISUI/ISToolTipInv"
require "PZAPI/ModOptions"

local KV = KnoxVisitor
local B = KV.Blade
local BC = {}
B.client = BC

BC.HUM = "KV_BladeHum"
BC.PAD_LEFT = 5                  -- ObjectTooltip.padLeft et padBottom (ObjectTooltip.<init>, jar 42.22.2)
BC.PAD_BOTTOM = 5

local function now()
    return getGameTime():getWorldAgeHours()
end

local function halo(player, key, good, extra)
    local text = getText(key) .. (extra or "")
    if good then
        HaloTextHelper.addGoodText(player, text)
    else
        HaloTextHelper.addBadText(player, text)
    end
end

-- Durée lisible : « 45 min » ou « 1 h 15 min ».
function BC.timeText(minutes)
    minutes = math.max(0, math.floor(minutes + 0.5))
    if minutes >= 60 then
        return getText("IGUI_KV_BladeHoursMinutes", math.floor(minutes / 60), minutes % 60)
    end
    return getText("IGUI_KV_BladeMinutes", minutes)
end

-- Assez de charge pour allumer : au moins une minute de lame allumée (sinon le serveur l'éteindrait aussitôt).
function BC.canIgnite(blade)
    return B.chargeAt(blade, now()) * B.litMinutes() >= 1 - 0.000001
end

---------------------------------------------------------------------------------------------------
-- 1. Allumer / éteindre

function BC.toggle(player, blade)
    if blade:isActivated() then
        B.setLit(player, blade, false, true, "player")
        return
    end
    if not player:isHandItem(blade) then
        B.log("ignite refused: not in hand")
        halo(player, "IGUI_KV_BladeNotInHand", false)
        return
    end
    if not BC.canIgnite(blade) then
        B.log("ignite refused: empty")
        player:playSound("KV_BladeFizzle")
        halo(player, "IGUI_KV_BladeEmpty", false, " " .. BC.timeText(B.minutesToFull(blade, now())))
        return
    end
    B.setLit(player, blade, true, true, "player")
    -- 0.7.2 : notée allumée tout de suite : presque vide, le serveur peut l'éteindre avant le passage suivant, et les
    -- autres joueurs ne l'apprenaient pas
    BC.checkPlayer(player)
    halo(player, "IGUI_KV_BladeCharge", true, " " .. B.percent(B.chargeAt(blade, now())) .. " %")
    if player:isInvisible() then
        B.log("note: player invisible, the game mutes the character's sounds (debug cheat)")
    end
end

-- Le menu « Allumer / Éteindre » du jeu appelle cette fonction pour tout objet allumable : pour la lame, nos
-- vérifications d'abord.
-- Une seule enveloppe, même si le fichier est relu (debug) : drapeau sur la table du jeu.
if not ISInventoryPaneContextMenu.KV_bladeActivate then
    ISInventoryPaneContextMenu.KV_bladeActivate = true
    local previousActivate = ISInventoryPaneContextMenu.onActivateItem
    ISInventoryPaneContextMenu.onActivateItem = function(light, player, ...)
        if B.isBlade(light) then
            return BC.toggle(getSpecificPlayer(player), light)
        end
        return previousActivate(light, player, ...)
    end
end

-- 0.7.3 : le jeu (42.23) perd les réglages des mods qui ne sont pas actifs quand on accepte ses Options. ModOptions.ini est vidé
-- si aucun mod actif n'a de réglages (MainOptions ne l'a alors pas lu) ; sinon leurs lignes sont collées en une seule, qu'il
-- ne sait plus relire. Le mod garde donc sa copie. Il relit les deux avant le jeu ; une ligne saine, que le jeu lit ensuite,
-- l'emporte.
local OWN_FILE = "KnoxVisitorBlade_options.ini"

local function optionHead(options, option)
    return option.type .. "|" .. options.modOptionsID .. "|" .. option.id .. "|"
end

local function readOptions(options)
    for _, name in ipairs({ "ModOptions.ini", OWN_FILE }) do
        local file = getFileReader(name, false)
        local line = file and file:readLine()
        local found = {}
        while line do
            for _, option in ipairs(options.data or {}) do
                local _, last = string.find(line, optionHead(options, option), 1, true)
                local digits = last and not found[option.id] and string.match(string.sub(line, last + 1), "^%d+")
                if digits then
                    found[option.id] = true
                    if option.type == "keybind" then option.key = tonumber(digits) else option.value = tonumber(digits) end
                end
            end
            line = file:readLine()
        end
        if file then file:close() end
    end
end

-- La copie : à chaque « Accepter », et au début d'une partie ou au menu, une fois ModOptions.ini lu par le jeu.
local function keepOptions(options)
    local file = getFileWriter(OWN_FILE, true, false)
    if not file then return end
    for _, option in ipairs(options.data or {}) do
        local value = option.value
        if option.type == "keybind" then value = option.element and option.element.keyCode or option.key end
        file:write(optionHead(options, option) .. tostring(value) .. "\r\n")
    end
    file:close()
end

-- Options du joueur : touche et volume du bourdonnement (id à part : la page du mod reste libre pour les autres lots).
local options = PZAPI.ModOptions:create("KnoxVisitorBlade", getText("UI_KV_BladeModOptions"))
BC.keyToggle = options:addKeyBind("toggle", getText("UI_KV_BladeKey"), Keyboard.KEY_APOSTROPHE, getText("UI_KV_BladeKey_tooltip"))
BC.humVolume = options:addSlider("humVolume", getText("UI_KV_BladeHumVolume"), 0, 300, 10, 100, getText("UI_KV_BladeHumVolume_tooltip"))
readOptions(options)
options.apply = keepOptions
local function keepNow() keepOptions(options) end
Events.OnMainMenuEnter.Add(keepNow)
Events.OnGameStart.Add(keepNow)

local function humFactor()
    local v = BC.humVolume and tonumber(BC.humVolume:getValue()) or 100
    return math.max(0, math.min(300, v or 100)) / 100
end

function BC.onKeyPressed(key)
    if not BC.keyToggle or key == 0 or key ~= BC.keyToggle:getValue() then return end
    local player = getSpecificPlayer(0)
    if not player or player:isDead() or player:isAsleep() then return end
    local blade = B.handBlades(player)[1]
    if blade then
        B.log("toggle key pressed")
        BC.toggle(player, blade)
    end
end

---------------------------------------------------------------------------------------------------
-- 2. Surveillance

local CHECK_EVERY = 10          -- ticks
local tick = {}
local lastLit = {}              -- par joueur : lames allumées au dernier passage
local lastCharge = {}           -- par lame (ID) : charge vue au dernier passage
local hum = {}                  -- par joueur : { id, vol, starts, note, ghost = { e, id, vol } }

local function humOf(num)
    hum[num] = hum[num] or { starts = 0 }
    return hum[num]
end

local function watchCharge(player, blade)
    local id = blade:getID()
    local c = B.getCharge(blade)
    local before = lastCharge[id]
    lastCharge[id] = c
    if not before then return end
    if before > 0 and c <= 0 then
        halo(player, "IGUI_KV_BladeDepleted", false)
        player:playSound("KV_BladeFizzle")
    elseif before > B.LOW and c <= B.LOW then
        halo(player, "IGUI_KV_BladeLow", false)
        player:playSound("KV_BladeLow")
    end
end

-- Joueur invisible (triche du mode debug) : le jeu coupe les sons de SON émetteur (CharacterSoundEmitter.playSound
-- rend 0, vu au test du Plasma Saber 0.1.1). Le bourdonnement passe alors sur un émetteur libre du monde, replacé
-- sur le joueur, en local seulement (playSoundImpl(nom, false, nil)) : vérifié en jeu avec le Plasma Saber 0.1.7.
local function ghostStop(h)
    local g = h.ghost
    if not g then return end
    h.ghost = nil
    if g.id then g.e:stopSound(g.id) end
    B.log("hum (invisible) stop")
end

local function ghostHum(player, h, factor)
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local g = h.ghost
    if g and g.id and g.e:isPlaying(g.id) then
        g.e:setPos(x, y, z)
        if g.vol ~= factor then
            g.e:setVolume(g.id, factor)
            g.vol = factor
        end
        return
    end
    if g then ghostStop(h) end
    local e = getWorld():getFreeEmitter(x, y, z)
    if not e then return end
    local id = e:playSoundImpl(BC.HUM, false, nil)
    if not id or id == 0 then
        B.log("hum (invisible) FAILED (sound id 0)")
        h.note = "failed"
        return
    end
    e:setVolume(id, factor)
    h.ghost = { e = e, id = id, vol = factor }
    B.log("hum (invisible player, world emitter) start")
end

-- Bourdonnement tant qu'une lame est allumée en main. Le fichier boucle tout seul (loop = true, vérifié en jeu avec
-- le Plasma Saber 0.1.2) ; relancé s'il s'arrête, un seul essai par allumage si le jeu le refuse. Arrêt par son
-- identifiant : FMODSoundEmitter.stopSound prévient aussi les autres joueurs (stopSoundByName ne le fait pas).
local function updateHum(player, num, lit)
    local h = humOf(num)
    local emitter = player:getEmitter()
    local factor = humFactor()
    if lit and factor > 0 then
        if h.ghost and not player:isInvisible() then
            ghostStop(h)
            if h.note == "invisible" then h.note = nil end
        end
        if player:isInvisible() then
            if h.note ~= "invisible" then
                B.log("player invisible: hum moved to a world emitter")
                h.note = "invisible"
                if h.id then emitter:stopSound(h.id) end
                h.id, h.vol = nil, nil
            end
            ghostHum(player, h, factor)
        elseif h.note ~= "failed" and not emitter:isPlaying(BC.HUM) then
            h.starts = h.starts + 1
            local id = emitter:playSound(BC.HUM)
            if not id or id == 0 then
                B.log("hum start #" .. h.starts .. " FAILED (sound id 0)")
                h.note = "failed"
            else
                emitter:setVolume(id, factor)
                h.id, h.vol, h.note = id, factor, nil
                B.log("hum start #" .. h.starts)
            end
        elseif h.id and h.vol ~= factor then
            emitter:setVolume(h.id, factor)
            h.vol = factor
        end
    else
        ghostStop(h)
        local id = h.id
        h.starts, h.note, h.id, h.vol = 0, nil, nil, nil
        if id then emitter:stopSound(id) end
        if emitter:isPlaying(BC.HUM) then
            emitter:stopSoundByName(BC.HUM)
        end
        if id then B.log("hum stop") end
    end
end

-- 0.7.2 : une lame allumée, reprise d'une caisse et gardée dans l'inventaire, s'éteint (environ une fois par seconde, comme
-- le Ray Saber). Le serveur l'éteint aussi de son côté, mais son message n'atteint qu'une lame tenue en main.
local BAG_EVERY = 6             -- passages
local bagPass = {}
local function checkBag(player, num)
    bagPass[num] = (bagPass[num] or 0) + 1
    if bagPass[num] < BAG_EVERY then return end
    bagPass[num] = 0
    local blades = player:getInventory():getAllTypeRecurse(B.TYPE)
    for i = 0, blades:size() - 1 do
        local blade = blades:get(i)
        if blade:isActivated() and not player:isHandItem(blade) then B.setLit(player, blade, false, true, "put away") end
    end
end

function BC.checkPlayer(player)
    local num = player:getPlayerNum()
    local litNow = {}
    for _, blade in ipairs(B.handBlades(player)) do
        watchCharge(player, blade)
        -- vide : charge comptée (celle d'une lame tout juste allumée compte sa recharge d'avant, comme le serveur)
        if blade:isActivated() and B.chargeAt(blade, now()) <= 0 then
            B.setLit(player, blade, false, true, "empty")
        end
        B.applyState(blade, player)
        if blade:isActivated() then table.insert(litNow, blade) end
    end
    for _, blade in ipairs(lastLit[num] or {}) do
        if blade:isActivated() and not player:isHandItem(blade) then
            -- rangée, posée, lâchée : elle s'éteint
            B.setLit(player, blade, false, true, "left hands")
        elseif not blade:isActivated() then
            -- éteinte depuis le dernier passage (par le joueur ou par le serveur, qui ne prévient que ce joueur) :
            -- on renvoie l'état, que le serveur relaie aux joueurs proches
            if isClient() then syncItemActivated(player, blade) end
            -- 0.7.4 : éteinte par le serveur (vide) ou par le jeu (« Déséquiper », ISUnequipAction) : bruit pas encore joué
            if B.heard[blade:getID()] ~= false then B.playLit(player, blade, false) end
        end
    end
    lastLit[num] = litNow
    checkBag(player, num)
    updateHum(player, num, #litNow > 0)
end

function BC.onPlayerUpdate(player)
    if not player:isLocalPlayer() then return end
    local num = player:getPlayerNum()
    tick[num] = (tick[num] or 0) + 1
    if tick[num] < CHECK_EVERY then return end
    tick[num] = 0
    BC.checkPlayer(player)
end

-- 0.7.2 : changer de prise (à deux mains, dans l'autre main) n'éteint pas la lame. L'action du jeu vide les mains, puis y
-- remet l'arme (ISEquipWeaponAction.complete), et OnEquipPrimary part entre les deux : la lame semblait rangée. Pendant
-- cette action, le passage suivant décide (OnPlayerUpdate). Une lame qui tombe, elle, s'éteint tout de suite : au
-- serveur, le message doit arriver avant que l'objet touche le sol.
local gripped                   -- dernière arme équipée par ce jeu : { id, ms }
function BC.changingGrip(player, blade)
    local id, q = blade:getID(), ISTimedActionQueue.queues[player]
    local action = q and q.queue and q.queue[1]
    if action and action.Type == "ISEquipWeaponAction" and action.item and action.item:getID() == id then return true end
    return gripped ~= nil and gripped.id == id and getTimestampMs() - gripped.ms < 1000
end

-- L'action sort de la file à la fin de perform ; selon la partie, les mains changent juste avant ou juste après.
function BC.installGrip()
    if ISEquipWeaponAction == nil or ISEquipWeaponAction.KV_grip then return end
    ISEquipWeaponAction.KV_grip = true
    local perform = ISEquipWeaponAction.perform
    function ISEquipWeaponAction:perform(...)
        if B.isBlade(self.item) then gripped = { id = self.item:getID(), ms = getTimestampMs() } end
        return perform(self, ...)
    end
end
BC.installGrip()

function BC.onEquip(character, item)
    if instanceof(character, "IsoPlayer") and character:isLocalPlayer() then
        for _, blade in ipairs(lastLit[character:getPlayerNum()] or {}) do
            if not character:isHandItem(blade) and BC.changingGrip(character, blade) then return end
        end
        BC.checkPlayer(character)
    end
end

-- 4. Multijoueur : la lame des autres joueurs (état reçu par SyncItemActivatedPacket.processClient, qui le pose
-- sur l'objet tenu en main de ce joueur).
-- 0.7.2 : sa lame accrochée (ceinture, dos) aussi, toujours éteinte. Le serveur envoie l'objet accroché avec le modèle de sa
-- copie ; glissée allumée à la ceinture, elle partait parfois avant qu'il ait remis la poignée seule (une fois sur sept, le
-- 2026-12-27, serveur dédié) : les autres voyaient une lame verte à sa jambe jusqu'à la prochaine prise en main.
function BC.settleAttached(p)
    local attached = p:getAttachedItems()
    if not attached then return end
    for i = 0, attached:size() - 1 do
        local blade = attached:getItemByIndex(i)
        if B.isBlade(blade) and not p:isHandItem(blade) then
            if blade:isActivated() then blade:setActivated(false) end
            B.applyState(blade, p)
        end
    end
end

-- 0.7.2 : au sol, elle n'est jamais allumée. Tombée des mains (mort, chute par-dessus une clôture), le jeu du serveur la pose et
-- l'envoie dans la même image que les mains vidées, encore allumée ; éteinte à l'image suivante sur le serveur, elle le
-- restait aux yeux de tous (essai du 2026-12-28, serveur dédié). Chaque jeu l'éteint en la recevant.
function BC.settleGround(object)
    if not instanceof(object, "IsoWorldInventoryObject") then return end
    local blade = object:getItem()
    if not B.isBlade(blade) or not blade:isActivated() then return end
    blade:setActivated(false)
    B.applyState(blade, nil)
end

local remoteTick = 0
function BC.watchRemote()
    if not isClient() then return end
    remoteTick = remoteTick + 1
    if remoteTick < 30 then return end
    remoteTick = 0
    local list = getOnlinePlayers()
    if not list then return end
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        if p and not p:isLocalPlayer() then
            for _, blade in ipairs(B.handBlades(p)) do B.applyState(blade, p) end
            BC.settleAttached(p)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- 3. Infobulle : deux lignes sous celles du jeu.

BC.MINT = { 0.55, 1.0, 0.8 }

-- 0.7.2 : allumée, elle n'éclaire que dans les mains. Glissée allumée dans une caisse, elle est éteinte pour le serveur, mais
-- la copie des joueurs garde l'ancien état jusqu'à ce que quelqu'un la reprenne : l'infobulle la disait allumée.
function BC.isLitInHands(blade)
    if not blade:isActivated() then return false end
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player and player:isHandItem(blade) then return true end
    end
    return false
end

function BC.addTooltipRows(tooltip, blade)
    local t = now()
    local c = B.chargeAt(blade, t)
    local layout = tooltip:beginLayout()
    local row = layout:addItem()
    row:setLabel(getText("Tooltip_KV_BladeCharge"), 1, 1, 0.8, 1)
    row:setValue(B.percent(c) .. " %", BC.MINT[1], BC.MINT[2], BC.MINT[3], 1)
    row = layout:addItem()
    if BC.isLitInHands(blade) then
        row:setLabel(getText("Tooltip_KV_BladeLitLeft"), 1, 1, 0.8, 1)
        row:setValue(BC.timeText(B.minutesLeft(blade, t)), 1, 1, 1, 1)
    elseif c < 1 then
        row:setLabel(getText("Tooltip_KV_BladeFullIn"), 1, 1, 0.8, 1)
        row:setValue(BC.timeText(B.minutesToFull(blade, t)), 1, 1, 1, 1)
    else
        row:setLabel(getText("Tooltip_KV_BladeFull"), 1, 1, 0.8, 1)
    end
    local y = layout:render(BC.PAD_LEFT, tooltip:getHeight() - BC.PAD_BOTTOM, tooltip)
    tooltip:endLayout(layout)
    tooltip:setHeight(y + BC.PAD_BOTTOM)
end

-- Pendant le dessin d'une infobulle de lame, ISToolTipInv voit un objet « relais » : il appelle le DoTooltip du jeu,
-- puis ajoute nos lignes ; toute autre méthode demandée (par un autre mod qui enveloppe aussi render) passe à la
-- vraie lame. L'objet d'origine est remis dans tous les cas (même après une erreur).
function BC.tooltipRelay(item)
    local relay = {}
    relay.DoTooltip = function(_, tooltip)
        item:DoTooltip(tooltip)
        BC.addTooltipRows(tooltip, item)
    end
    -- 0.7.2 : __index est une table (bibliothèque Starlit), voir RT.relay de KV_RayTooltip.lua
    local methods = setmetatable({}, { __index = function(_, k)
        return function(_, ...) return item[k](item, ...) end
    end })
    return setmetatable(relay, { __index = methods })
end

-- Le Rayon du Visiteur (KV_RayTooltip.lua) et d'autres mods enveloppent aussi ISToolTipInv.render : chacun garde la
-- fonction d'avant et lui passe la main pour un objet qui n'est pas le sien (un seul relais par infobulle). Une seule
-- enveloppe de la lame, même si le fichier est relu (debug) : drapeau sur la table du jeu, comme le rayon.
function BC.installTooltip()
    if not ISToolTipInv or ISToolTipInv.KV_bladeTooltip then return false end
    ISToolTipInv.KV_bladeTooltip = true
    local previousRender = ISToolTipInv.render
    ISToolTipInv.render = function(self, ...)
        local item = self.item
        -- le relais du Rayon du Visiteur (KnoxVisitor.tooltipRelay, KV_RayTooltip.lua) n'est jamais une lame
        if item == nil or item == KV.tooltipRelay or not B.isBlade(item) then return previousRender(self, ...) end
        local relay, before = BC.tooltipRelay(item), KV.tooltipRelay
        self.item = relay
        KV.tooltipRelay = relay
        local ok, err = pcall(previousRender, self, ...)
        KV.tooltipRelay = before
        self.item = item
        if not ok then error(err) end
    end
    return true
end

BC.installTooltip()

Events.OnKeyPressed.Add(BC.onKeyPressed)
Events.OnPlayerUpdate.Add(BC.onPlayerUpdate)
Events.OnEquipPrimary.Add(BC.onEquip)
Events.OnEquipSecondary.Add(BC.onEquip)
Events.OnTick.Add(BC.watchRemote)
Events.OnObjectAdded.Add(BC.settleGround)

-- Multijoueur (0.5.2) : la charge de sa lame, envoyée par le serveur à lui seul (KV_BladeServer.lua, sendCharge).
-- getItemById cherche aussi dans les sacs (ItemContainer.getItemById, jar 42.22.2).
function BC.onServerCommand(module, command, args)
    if module ~= "KnoxVisitor" or command ~= B.CMD_CHARGE or type(args) ~= "table" then return end
    local player = KV.localPlayer(args.onlineID)
    local id = tonumber(args.id)
    local blade = player and id and player:getInventory():getItemById(id)
    if not blade or not B.isBlade(blade) then
        B.log("charge for blade " .. tostring(args.id) .. ": not in this inventory")
        return
    end
    local md = blade:getModData()
    md[B.KEY_CHARGE] = tonumber(args.c)
    md[B.KEY_CLOCK] = tonumber(args.t)
end
Events.OnServerCommand.Add(BC.onServerCommand)
