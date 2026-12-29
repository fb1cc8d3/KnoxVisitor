-- Knox Visitor : la table commune du mod et quelques outils (fichier partagé : serveur, joueurs, solo).
--
-- KnoxVisitor (en local : KV) est la seule table globale du mod. Chaque partie du mod y range la sienne :
--   KV.Ray (le Rayon du Visiteur), KV.Site (le site du crash), KV.Lore (les papiers), KV.Blade (la Lame du Visiteur,
--   KV_Blade*.lua), KV.Saucer et KV.Props (la soucoupe et le camion du poste, server/KV_Saucer.lua, KV_Props.lua :
--   serveur seulement), KV.Core (le Coeur du Visiteur, KV_VisitorCore*.lua ; ce fichier-ci, KV_Core.lua, n'est que la
--   table commune), KV.DebugMenu (le menu [KV debug], client/KV_DebugMenu.lua).
-- Ordre de chargement du jeu : shared/ puis client/ puis server/ (serveur dédié : shared/ puis server/ ; en
-- multijoueur, les fichiers de server/ tournent aussi chez les joueurs et s'y arrêtent tout de suite), et par ordre
-- alphabétique dans chaque dossier. Un fichier n'appelle la table d'un autre qu'au moment où elle sert (événement,
-- commande), jamais au chargement, sauf par require (banc : dev/test_site.lua charge aussi dans l'ordre inverse).
-- Chacun commence par « KnoxVisitor = KnoxVisitor or {} ».
--
-- Kahlua (le Lua du jeu) : pas de next(), pas de goto, pas de math.random (ZombRand) ; aucune chaîne non ASCII dans
-- le code (le jeu l'affiche « ? ») : les textes passent par les traductions (Translate/FR, Translate/EN).

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

KV.MODULE = "KnoxVisitor"   -- module des commandes réseau (sendClientCommand / sendServerCommand) et des scripts

-- Millisecondes pendant lesquelles un tir du Rayon marque un zombie (KV_rayHit) : la mort qu'il provoque arrive dans
-- l'image qui suit, chez le serveur comme dans le jeu du tireur. Passé ce délai, la marque est périmée : un zombie qui
-- meurt ensuite d'autre chose (incendie, voiture, un autre zombie) ne devient pas un squelette. 0.5.9.
KV.RAY_HIT_MS = 4000

-- Lit une option de partie (page « Knox Visitor » : SandboxVars.KnoxVisitor.<Nom>), avec une valeur par défaut.
-- Une partie qui ne connaît pas encore l'option prend la valeur par défaut.
function KV.sandbox(name, default)
    local vars = SandboxVars and SandboxVars.KnoxVisitor
    if vars and vars[name] ~= nil then return vars[name] end
    return default
end

-- Zombies tués envoyés au tueur (0.5.7). Quand le jeu du joueur n'applique pas lui-même le coup mortel du Rayon ou de
-- la Lame, c'est le serveur qui tue et compte le zombie dans les tués du joueur ; le jeu du joueur ne compte que les
-- zombies qu'il tue lui-même et ne reçoit le compte du serveur qu'à la connexion (ConnectedPacket) : sans cet envoi,
-- l'écran du personnage (« Zombies tués ») oubliait ces zombies jusqu'à la reconnexion (banc de pz-modkit du
-- 09/12/2026, au milieu de 45 zombies : 3 sur le serveur, 1 chez le joueur).
-- Serveur seulement : en solo, le jeu compte lui-même. Chez le joueur (client/KnoxVisitor/KV_KillsClient.lua), le
-- compte ne baisse jamais.
KV.CMD_KILLS = "kills"

-- 0.7.2 : le joueur de ce jeu qui a cet identifiant réseau, sinon le premier. Le serveur répond à une connexion, qui
-- peut avoir plusieurs joueurs (écran partagé) : la réponse au deuxième allait au premier.
function KV.localPlayer(onlineID)
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p ~= nil and onlineID ~= nil and p:getOnlineID() == onlineID then return p end
    end
    return getSpecificPlayer(0)
end

function KV.sendKills(character)
    if not isServer() or character == nil or not instanceof(character, "IsoPlayer") then return end
    sendServerCommand(character, KV.MODULE, KV.CMD_KILLS, { n = character:getZombieKills(),
        onlineID = character:getOnlineID() })
end

function KV.receiveKills(player, args)
    local n = type(args) == "table" and tonumber(args.n) or nil
    if player == nil or n == nil or n <= player:getZombieKills() then return false end
    player:setZombieKills(n)
    return true
end

-- 0.7.3 : pour le Rayon et la Lame : « Défense maximum des armures de zombies » (option du jeu, 85 d'origine) à 100 : un gilet pare-balles arrête tout
-- (dégâts à 0), la santé descendue à presque rien ne passait jamais à zéro, et le mod la rendait : le zombie ne mourait pas,
-- même en vingt coups. Un coup que le jeu ignore pour une autre raison garde ses dégâts : on ne tue pas à sa place.
function KV.armorStops(attacker, damage)
    if (tonumber(damage) or 1) > 0 then return false end
    if instanceof(attacker, "IsoPlayer") and attacker:isDoShove() then return false end   -- poussée : jamais de dégâts
    local lore = SandboxVars and SandboxVars.ZombieLore
    return lore ~= nil and (tonumber(lore.ZombiesMaxDefense) or 85) >= 100
end

-- Là où le jeu décide (solo, serveur) : le jeu transmet ensuite la mort aux joueurs.
-- 0.7.5 : sur un serveur, le zombie est d'abord retiré au joueur dont le jeu le fait bouger. Sinon ce jeu, qui ne sait rien de cette
-- mort, renvoie aussitôt l'état d'avant, et le zombie revit pour tous un dixième de seconde plus tard (vu en jeu le 29/12/2026).
function KV.killArmored(zombie, hit)
    if instanceof(hit.attacker, "IsoPlayer") then hit.attacker:setZombieKills(hit.attacker:getZombieKills() + 1) end
    if isServer() then
        zombie:setOwner(nil)
        zombie:setOwnerPlayer(nil)
    end
    zombie:Kill(hit.weapon, hit.attacker)
    KV.sendKills(hit.attacker)
end

-- Lignes du mod dans ~/Zomboid/console.txt (et dans le journal du serveur).
function KV.log(part, msg)
    print("[KnoxVisitor] " .. tostring(part) .. ": " .. tostring(msg))
end

-- 0.7.3 : pose un objet au sol, à l'abri du nettoyage. L'option du jeu « Basculer la liste des objets supprimés en objets
-- conservés » (ItemRemovalListBlacklistToggle) efface, au chargement d'une zone, tout objet au sol absent de sa liste après
-- 24 h ; le jeu en protège les siens et ce que pose un joueur (ISDropWorldItemAction), pas ce qu'un mod pose lui-même.
function KV.keepOnGround(worldItem)
    if worldItem and not worldItem:isIgnoreRemoveSandbox() then worldItem:setIgnoreRemoveSandbox(true) end
end
function KV.layDown(sq, item, x, y, h)
    sq:AddWorldInventoryItem(item, x, y, h or 0)
    KV.keepOnGround(item:getWorldItem())
end

-- 0.7.3 : fait `fn` à chaque minute de jeu, et au moins toutes les 4 secondes réelles. Une minute de jeu dure 3,75 s avec un
-- jour de 1 h 30, mais 10 s avec un jour de 4 h et 60 s avec un jour en temps réel : on quittait la caisse K-7 sans ses
-- objets, et les véhicules du site, le pilote et ses affaires apparaissaient jusqu'à une minute après l'arrivée du joueur.
-- Rien ne change avec un jour de 1 h 30 ou moins.
KV.MINUTE_MS = 4000
function KV.everyMinute(fn)
    local last = nil
    local function run()
        last = getTimestampMs()
        fn()
    end
    Events.EveryOneMinute.Add(run)
    Events.OnTick.Add(function()
        local now = getTimestampMs()
        if last == nil or now < last then last = now end       -- première image, ou horloge de l'ordinateur reculée
        if now - last >= KV.MINUTE_MS then run() end
    end)
end

-- Petit hasard reproductible (même résultat pour les mêmes nombres, de tous les côtés et à chaque partie) : sert au
-- dessin du site, qui doit être le même à chaque chargement. Pas de math.random en Kahlua.
function KV.hash(a, b, salt)
    local h = ((a or 0) * 73856093 + (b or 0) * 19349663 + (salt or 0) * 83492791) % 1000003
    if h < 0 then h = h + 1000003 end
    return h
end
