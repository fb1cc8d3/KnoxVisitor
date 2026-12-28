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


-- Lignes du mod dans ~/Zomboid/console.txt (et dans le journal du serveur).
function KV.log(part, msg)
    print("[KnoxVisitor] " .. tostring(part) .. ": " .. tostring(msg))
end

-- Petit hasard reproductible (même résultat pour les mêmes nombres, de tous les côtés et à chaque partie) : sert au
-- dessin du site, qui doit être le même à chaque chargement. Pas de math.random en Kahlua.
function KV.hash(a, b, salt)
    local h = ((a or 0) * 73856093 + (b or 0) * 19349663 + (salt or 0) * 83492791) % 1000003
    if h < 0 then h = h + 1000003 end
    return h
end
