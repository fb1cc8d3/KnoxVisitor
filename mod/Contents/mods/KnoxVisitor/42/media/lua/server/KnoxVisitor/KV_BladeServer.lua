-- Knox Visitor 0.1.0 : la Lame du Visiteur, côté serveur (et solo). Le serveur tient la charge.
--
-- En multijoueur, les fichiers de server/ tournent aussi chez les joueurs : ce fichier s'arrête tout de suite chez
-- eux. En solo, le même code tourne dans le jeu du joueur.
--
-- 1. Chaque minute de jeu, pour les lames tenues en main :
--    - allumée : la charge baisse de 1 / BladeLitMinutes par minute ; vide, elle s'éteint. 0.6.3 : un serveur dont le
--      temps va vite (tous les joueurs endormis) saute des appels d'EveryOneMinute (mesuré le 18/12/2026, serveur
--      dédié à x40 : 93,9 % des minutes ; en solo, aucun). Une lame déjà allumée au passage d'avant perd le temps
--      écoulé depuis (dix minutes au plus) ; avant, un appel sauté passait pour un allumage et lui rendait une
--      minute de recharge. Une lame qu'on vient d'allumer garde le calcul d'avant (B.drainMinute) ;
--    - éteinte : la charge revient (à la minute près : une lame qu'on allume n'a pas perdu sa recharge).
-- 2. Toutes les 10 minutes de jeu, pour toutes les lames que les joueurs portent, même dans un sac :
--    - la charge revient ; une lame allumée hors des mains s'éteint ; l'état est remis au maximum ; le modèle suit.
--    Une lame posée ailleurs (sol, caisse) n'est pas suivie : son horloge la fait rattraper son retard quand un
--    joueur la reprend.
-- 3. Chaque changement est envoyé : la charge au seul porteur (commande KnoxVisitor / bladeCharge, 0.5.2),
--    syncItemFields (l'état) et syncItemActivated (éteinte par le serveur) aux joueurs proches. Rien en solo
--    (LuaManager.GlobalObject, jar 42.22.2 : syncItemFields seulement si GameServer.server ; syncItemActivated
--    seulement si GameClient.client ou GameServer.server).
--    Jusqu'à la 0.5.1, la charge partait par syncItemModData, que le jeu envoie à tous les joueurs proches
--    (sendToRelative) : inutile chez eux, et un joueur qui ne connaissait pas le porteur (administrateur invisible)
--    faisait une erreur Java en le lisant (SyncItemModDataPacket.parse, NullPointerException), essai local du
--    05/12/2026.
--
-- Événements : EveryOneMinute, EveryTenMinutes (stubs Umbrella events.lua, utilisés aussi par le site 0.3.0 du
-- Retro Ray Gun : RRG_SiteServer.lua). getOnlinePlayers sur le serveur = GameServer.getPlayers() (jar).

if isClient() then return end

require "KnoxVisitor/KV_Blade"

local KV = KnoxVisitor
local B = KV.Blade

local BS = {}
B.server = BS

local function nowHours()
    return getGameTime():getWorldAgeHours()
end

-- Les joueurs à servir : sur un serveur, les joueurs connectés ; en solo, les joueurs locaux.
local function players()
    local out = {}
    if isServer() then
        local list = getOnlinePlayers()
        if list then
            for i = 0, list:size() - 1 do table.insert(out, list:get(i)) end
        end
    else
        for i = 0, getNumActivePlayers() - 1 do
            local p = getSpecificPlayer(i)
            if p then table.insert(out, p) end
        end
    end
    return out
end
BS.players = players

-- La charge de cette lame part chez son porteur, et chez lui seul (serveur seulement ; rien en solo).
local function sendCharge(player, blade)
    if not isServer() then return end
    local md = blade:getModData()
    sendServerCommand(player, "KnoxVisitor", B.CMD_CHARGE, {
        id = blade:getID(), c = tonumber(md[B.KEY_CHARGE]), t = tonumber(md[B.KEY_CLOCK]),
        onlineID = player:getOnlineID(),
    })
end

-- 1. Chaque minute : les lames en main.
BS.MAX_MINUTES_PER_CALL = 10
local litAt = {}   -- id de la lame -> heure du monde du dernier passage où elle était allumée en main

-- Minutes écoulées, au millième près (une minute de jeu vaut alors 1, pas 0,99999999 : les seuils de 10 % et de 0 %
-- tombent à la minute près), de 0 à BS.MAX_MINUTES_PER_CALL.
local function elapsed(last, now)
    local m = math.floor((now - last) * 60 * 1000 + 0.5) / 1000
    if m < 0 then return 0 end
    if m > BS.MAX_MINUTES_PER_CALL then return BS.MAX_MINUTES_PER_CALL end
    return m
end

function BS.everyMinute()
    local now = nowHours()
    local seen = {}
    for _, player in ipairs(players()) do
        if not player:isDead() then
            for _, blade in ipairs(B.handBlades(player)) do
                if blade:isActivated() then
                    local id = blade:getID()
                    local minutes = litAt[id] and elapsed(litAt[id], now)
                    litAt[id], seen[id] = now, true
                    local before, after = B.drainMinute(blade, now, minutes)
                    if math.floor(before * 20) ~= math.floor(after * 20) then
                        B.log(string.format("lit drain: charge %.1f%%", after * 100))   -- tous les 5 %
                    end
                    if after <= 0 then
                        B.setLit(player, blade, false, not isServer(), "empty")
                    end
                    sendCharge(player, blade)
                elseif B.recharge(blade, now) then
                    sendCharge(player, blade)
                end
                if isServer() then B.applyState(blade, player) end
            end
        end
    end
    for id in pairs(litAt) do
        if not seen[id] then litAt[id] = nil end   -- éteinte, rangée, posée : elle repartira d'un allumage
    end
end

-- 2. Toutes les 10 minutes : toutes les lames portées.
function BS.service(player, now)
    local blades = player:getInventory():getAllTypeRecurse(B.TYPE)
    for i = 0, blades:size() - 1 do
        local blade = blades:get(i)
        if blade:isActivated() and not player:isHandItem(blade) then
            B.setLit(player, blade, false, not isServer(), "not in hands")
        end
        if B.recharge(blade, now) then sendCharge(player, blade) end
        if B.repair(blade) and isServer() then syncItemFields(player, blade) end
        if not player:isHandItem(blade) then B.applyState(blade, nil) end      -- glissée à la ceinture : voir 3
    end
end

function BS.everyTenMinutes()
    local now = nowHours()
    for _, player in ipairs(players()) do
        if not player:isDead() then BS.service(player, now) end
    end
end

-- 3. 0.7.2 : une lame ne s'allume que dans les mains de qui l'allume. Glissée des mains dans une caisse, son porteur
--    l'éteignait chez lui, mais son message la cherchait dans son inventaire : elle restait allumée sur le serveur, et
--    qui la prenait en main l'avait allumée. Un transfert d'un conteneur à un autre se fait sans aucun Lua sur le serveur
--    (createItemTransaction ; ISTransferAction n'y sert qu'à poser un objet au sol) : une lame posée ou mise dans la
--    remorque s'éteint avant, les autres quand quelqu'un les prend en main.
function BS.putAway(item)
    if not B.isBlade(item) then return false end
    if not item:isActivated() then
        B.applyState(item, nil)      -- déjà éteinte par le jeu, qui ne touche pas au modèle
        return false
    end
    item:setActivated(false)
    B.applyState(item, nil)
    B.log("changes hands or container: put out")
    return true
end

if isServer() and ISTransferAction ~= nil and not ISTransferAction.KV_blade then
    ISTransferAction.KV_blade = true
    local original = ISTransferAction.transferItem
    function ISTransferAction:transferItem(character, item, ...)
        BS.putAway(item)
        return original(self, character, item, ...)
    end
end

if isServer() and ISEquipWeaponAction ~= nil and not ISEquipWeaponAction.KV_blade then
    ISEquipWeaponAction.KV_blade = true
    local original = ISEquipWeaponAction.complete
    function ISEquipWeaponAction:complete()
        local item, player = self.item, self.character
        -- éteinte avant : sendEquip, dans l'action du jeu, la montre éteinte aux autres. Son porteur, lui, garde l'objet qu'il
        -- a déjà, allumé, et son jeu n'applique cet état qu'à un objet tenu en main (SyncItemActivatedPacket.getItem, essayé
        -- avec les classes du jeu) : il ne le reçoit qu'après sendEquip
        local out = not player:isHandItem(item) and BS.putAway(item)
        local done = original(self)
        if out then syncItemActivated(player, item) end
        return done
    end
end

-- Lâchée, posée ou rangée : le jeu éteint l'arme dans cette action, en solo comme sur le serveur, sans toucher au modèle.
-- La lame restait dessinée au sol, et dans la sauvegarde, jusqu'à ce que quelqu'un la prenne en main (Ray Saber avait
-- corrigé la même chose en 0.2.5).
if ISUnequipAction ~= nil and not ISUnequipAction.KV_blade then
    ISUnequipAction.KV_blade = true
    local original = ISUnequipAction.complete
    function ISUnequipAction:complete()
        local done = original(self)
        if B.isBlade(self.item) then B.applyState(self.item, nil) end
        return done
    end
end

-- 0.7.2 : tombée des mains (mort, chute par-dessus une clôture) ou glissée des mains à la ceinture, aucune des actions
-- ci-dessus ne passe. Le serveur montrait aux autres sa copie, éteinte par le message du porteur mais au modèle allumé : au
-- sol ou à la ceinture jusqu'à ce que quelqu'un la prenne en main. Le jeu prévient quand une main change, l'objet encore
-- dans l'inventaire. Encore allumée à cet instant (le message du porteur arrive juste après, ou bien elle passe d'une main
-- à l'autre), elle est revue au tick suivant.
local loose = {}
function BS.outOfHands(player)
    if not instanceof(player, "IsoPlayer") then return end
    local blades = player:getInventory():getAllTypeRecurse(B.TYPE)
    for i = 0, blades:size() - 1 do
        local blade = blades:get(i)
        if not player:isHandItem(blade) then
            if blade:isActivated() then
                table.insert(loose, { player = player, blade = blade })
            else
                B.applyState(blade, nil)
            end
        end
    end
end

function BS.settleLoose()
    if #loose == 0 then return end
    local list = loose
    loose = {}
    for _, l in ipairs(list) do
        if not l.player:isHandItem(l.blade) then BS.putAway(l.blade) end
    end
end

-- 0.7.5 : la lame en main suit l'état allumé quatre fois par seconde. Le serveur compte les dégâts d'un coup avec SA copie de l'arme
-- (42.23, Hit.getHitDamageData), et le message du porteur n'y change que l'état, sans appeler de Lua (SyncItemActivatedPacket) :
-- jusqu'à la minute de jeu suivante, une lame allumée frappait un joueur, un animal ou une porte comme une poignée éteinte.
-- Allumée sans charge (jeu modifié), elle garde les valeurs de la poignée : la minute l'éteint.
BS.HANDS_MS = 250
local nextHands = 0
function BS.settleHands()
    local ms = getTimestampMs()
    if ms < nextHands and nextHands - ms <= BS.HANDS_MS then return end
    nextHands = ms + BS.HANDS_MS
    local now = nowHours()
    for _, player in ipairs(players()) do
        for _, blade in ipairs(B.handBlades(player)) do
            if not blade:isActivated() or B.chargeAt(blade, now) > 0 then B.applyState(blade, player) end
        end
    end
end

if isServer() then
    Events.OnTick.Add(BS.settleHands)
    Events.OnEquipPrimary.Add(BS.outOfHands)
    Events.OnEquipSecondary.Add(BS.outOfHands)
    Events.OnTick.Add(BS.settleLoose)
end

Events.EveryOneMinute.Add(BS.everyMinute)
Events.EveryTenMinutes.Add(BS.everyTenMinutes)
