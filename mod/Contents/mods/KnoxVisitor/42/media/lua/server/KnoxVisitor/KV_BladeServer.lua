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
--    - la charge revient ; une lame allumée hors des mains s'éteint ; l'état est remis au maximum.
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
    end
end

function BS.everyTenMinutes()
    local now = nowHours()
    for _, player in ipairs(players()) do
        if not player:isDead() then BS.service(player, now) end
    end
end

Events.EveryOneMinute.Add(BS.everyMinute)
Events.EveryTenMinutes.Add(BS.everyTenMinutes)
