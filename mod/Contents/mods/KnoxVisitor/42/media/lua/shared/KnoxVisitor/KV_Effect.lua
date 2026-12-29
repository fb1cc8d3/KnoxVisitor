-- Knox Visitor : l'effet du Rayon du Visiteur (repris de la partie « rayon » de Retro Ray Gun, RRG_Effect.lua).
--
-- 1. Un tir du rayon qui porte tue le zombie, quelle que soit sa santé et l'endroit touché (option « Rayon du
--    Visiteur : un tir tue un zombie », activée par défaut ; coupée, le Rayon fait les dégâts normaux d'une arme à
--    feu, d'après son script : MinDamage 0,9, MaxDamage 1,4).
-- 2. Un zombie tué par le rayon devient un squelette (son cadavre reste squelette).
-- 3. Option « Chance de désintégration » (10 % par défaut) : le zombie tombe avec le même crépitement et un éclair
--    plus long (380 ms au lieu de 220, KV_ClientFX.lua) : seulement un effet visuel, il serait mort de toute façon.
--
-- Comment le tir tue : augmenter les dégâts ne suffirait pas. Un zombie a jusqu'à 3,8 de santé
-- (IsoZombie.resetForReuse), et le jeu multiplie les dégâts de toute arme à feu par 0,05 dans un bras ou une jambe
-- (CombatManager.applyRangeHitLocationDamage), puis les réduit encore (IsoGameCharacter.processHitDamage). À la
-- place, au moment du coup (l'événement OnWeaponHitCharacter arrive AVANT que le jeu retire les dégâts :
-- IsoGameCharacter.Hit), on descend la santé du zombie à presque rien. Les dégâts du jeu, même minuscules, la font
-- passer à zéro, et c'est le jeu lui-même qui tue le zombie par son chemin normal (hitConsequences) : zombie compté
-- dans les tués du tireur, OnZombieDead (donc le squelette), et en multijoueur la mort décidée par le serveur puis
-- envoyée aux joueurs. Le mod n'appelle jamais Kill : pas de double mort.
-- Si le jeu ignore les dégâts du tir (option du jeu « Chances d'infliger des dégâts » : un tir qui rate son jet de
-- précision touche à l'écran sans dégâts ; zombie invulnérable...), la santé n'a pas bougé au tick suivant : on lui
-- rend sa santé d'avant.
--
-- Seulement un TIR (0.5.2) : un coup donné le Rayon en main sans tirer (coup de crosse, coup de pistolet, coup de
-- pied au sol) arrive aussi dans OnWeaponHitCharacter avec le Rayon comme arme. Par prudence, le mod ne le compte
-- jamais comme un tir. (L'essai local du 05/12/2026 qui semblait montrer un coup de crosse mortel comptait en fait de
-- vrais tirs : le jeu tire tout seul tant que la visée reste tenue par un script, et les charges revenaient vite.) Le
-- jeu lui-même distingue ces coups par isDoShove() de l'attaquant (IsoLivingCharacter, exposé à Lua ; le Lua du jeu
-- s'en sert pour choisir entre tir et poussée avec une arme à feu : ISReloadWeaponAction.attackHook) :
--   - IsoGameCharacter.Hit, juste avant de déclencher OnWeaponHitCharacter : attaquant IsoPlayer avec isDoShove() et
--     qui ne vise pas le sol = coup sans dégâts (ignoreDamage) ;
--   - chez le tireur, CombatManager.attackCollisionCheck met setDoShove(true) dès que l'animation de poussée joue
--     (drapeau ShoveAnim des animations shoveAim, coup de pistolet compris), avant les coups ; l'animation du tir
--     (AnimSets player/ranged) exige bDoShove faux (bDoShove = isDoShove :
--     IsoLivingCharacter.registerVariableCallbacks) ;
--   - sur le serveur, qui décide de la mort, le paquet de coup transmet l'état : fields.hit.Player.set lit
--     isDoShove() (bit 2 de playerFlags, envoyé par write, relu par parse) et Player.process le remet sur le joueur
--     distant (setDoShove) dans PlayerHit.preProcess, avant processHits -> Hit.process -> IsoGameCharacter.Hit.
-- Un tel coup est donc traité comme une autre arme : santé jamais touchée, marque d'un tir précédent effacée.
-- isAiming() ne convient pas : on peut pousser en visant (zombie trop près, CombatManager.calculateAttackVars).
--
-- Pourquoi jamais de squelette vivant : quand un joueur vise avec une arme à feu, le moteur suit les os du zombie
-- visé (35 os). Le modèle squelette du jeu en a 45 : viser un squelette vivant fait planter le jeu. Le jeu lui-même
-- ne crée des squelettes qu'au moment de la mort ; un zombie mort n'est plus visé.
--
-- Fichier partagé : en multijoueur, l'événement de coup arrive chez le tireur et sur le serveur, qui décide de la
-- mort. Chez un joueur, le jeu ignore les dégâts d'un zombie qu'il ne contrôle pas (IsoZombie.hitConsequences) et le
-- mod rend la santé au tick suivant, ce qui ne gêne pas : la mort envoyée par le serveur tue le zombie quelle que soit
-- sa santé (DeadCharacterPacket.processClient -> dieNetwork -> Kill). Le jeu sauvegarde l'état squelette du cadavre.
--
-- Chez les AUTRES joueurs (0.5.2) : la mort envoyée par le serveur (DeadZombiePacket, priorité « immédiate ») arrive
-- AVANT le coup relayé, qui sort alors sur isDead() : sans rien de plus, ils voyaient un cadavre normal (essai local
-- du 05/12/2026). Le paquet de mort donne le tueur (Kill appelle setAttackedBy avant OnZombieDead) : un zombie tué
-- par un autre joueur qui tient le Rayon du Visiteur devient squelette chez eux aussi. Le cadavre ne peut plus être
-- changé après coup : IsoDeadBody n'a pas de setSkeleton, et l'IsoObjectChange BECOME_SKELETON du jeu viderait son
-- inventaire chez les joueurs seulement (IsoDeadBody.loadChange). Cas rare laissé : un zombie achevé d'un coup de
-- pied par un joueur qui a le Rayon en main sera squelette chez les autres, normal chez lui et au serveur. Le paquet
-- de mort ne dit pas le genre de coup, et isDoShove() du tueur chez les autres vient d'un autre paquet, envoyé à part
-- (NetworkPlayerVariables) : pas sûr au moment de la mort, il pourrait gâcher le squelette d'un vrai tir.
--
-- Ce fichier ne touche qu'au Rayon du Visiteur. Le pistolet à rayons de Retro Ray Gun a son propre code ; les deux
-- marques (KV_rayHit ici, RRG_rayHit là-bas) ne se gênent pas.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

KV.RAY = "KnoxVisitor.VisitorRay"
KV.RAY_WEAPONS = { [KV.RAY] = true }

-- Vrai pour le Rayon du Visiteur (l'objet, ou son nom complet « Module.Type »).
function KV.isRayWeapon(item)
    if item == nil then return false end
    local fullType = item
    if type(item) ~= "string" then fullType = item:getFullType() end
    return KV.RAY_WEAPONS[fullType] == true
end

-- Lignes de test dans ~/Zomboid/console.txt, seulement quand le jeu est lancé avec -debug.
local function debugLog(msg)
    if getDebug() then
        print("[KnoxVisitor] ray: " .. msg .. " (isClient=" .. tostring(isClient()) .. " isServer=" .. tostring(isServer()) .. ")")
    end
end

-- Tirage sur 100. En solo : vraiment au hasard. En multijoueur, chaque côté doit tomber sur le même résultat : on le
-- calcule à partir du seul identifiant réseau du zombie, le même partout. Jusqu'à la 0.5.1, les dégâts du coup
-- entraient dans le calcul ; ils ne sont pas les mêmes chez le tireur et au serveur (1,29 contre 3,47 pour un même
-- tir, essai local du 05/12/2026) : les deux côtés tiraient deux résultats différents. La désintégration n'est qu'un
-- effet visuel (éclair plus long) : un même zombie retire le même résultat à chaque tir, sans conséquence.
local function rollPercent(zombie)
    if not isClient() and not isServer() then
        return ZombRand(100)
    end
    local id = zombie:getOnlineID() or 0
    local h = (id * 7919 + 104729) % 2147483647
    h = (h * 48271) % 2147483647
    return h % 100
end

-- Option « Rayon du Visiteur : un tir tue un zombie » (activée par défaut), comme celle de la Lame et celle du
-- pistolet de Retro Ray Gun. Lue de chaque côté : les options de partie sont les mêmes chez le serveur et les joueurs.
function KV.rayOneHitKill()
    return KV.sandbox("VisitorRayOneHitKill", true) == true
end

function KV.disintegrateChance()
    local c = tonumber(KV.sandbox("RayDisintegrateChance", 10)) or 10
    if c < 0 then c = 0 end
    if c > 100 then c = 100 end
    return c
end

KV.KILL_HEALTH = 0.0001

-- Zombies dont la santé a été descendue : zombie -> santé d'avant le tir. Pas de next() en Kahlua : on tient le
-- compte nous-mêmes.
local doomed = {}
local doomedCount = 0

local function doom(zombie, attacker, weapon, damage)
    local health, d = zombie:getHealth(), doomed[zombie]
    -- Deux tirs avant le tick : on garde la santé d'avant le premier et tous les attaquants. Le jeu peut ignorer le
    -- premier et tuer avec le second (0.7.2).
    if d == nil then
        -- déjà presque mort : pas de santé à rendre ; l'attaquant compte quand même : une autre de nos armes a pu la
        -- descendre dans ce tick (0.7.2)
        d = { health = health > KV.KILL_HEALTH and health or nil, attackers = {} }
        doomedCount = doomedCount + 1
        doomed[zombie] = d
    end
    if attacker ~= nil then d.attackers[attacker] = true end
    if KV.armorStops(attacker, damage) then d.armored = { attacker = attacker, weapon = weapon } end
    if health <= KV.KILL_HEALTH then return end
    zombie:setHealth(KV.KILL_HEALTH)
end

-- La santé est un nombre à virgule du jeu (float) : 0.0001 revient en Lua comme 0.0000999999..., d'où la marge.
local function healthUnchanged(zombie)
    return math.abs(zombie:getHealth() - KV.KILL_HEALTH) < KV.KILL_HEALTH * 0.01
end

-- Coup de crosse, coup de pistolet ou coup de pied, l'arme en main, sans tirer (voir l'en-tête) : le jeu le
-- reconnaît à isDoShove() de l'attaquant au même moment (IsoGameCharacter.Hit). Juste aussi sur le serveur pour le
-- joueur distant (le paquet de coup transmet l'état). Seul un IsoPlayer est regardé, comme le fait le jeu.
local function isShove(attacker)
    return attacker ~= nil and instanceof(attacker, "IsoPlayer") and attacker:isDoShove() == true
end

-- 0.7.5 : dans le jeu d'un joueur, le personnage d'un AUTRE joueur ? Son coup, relayé par le serveur, peut arriver entre
-- notre tir et la mort envoyée par le serveur : il ne pose ni n'efface plus la marque du rayon, et une mort de sa main se
-- lit à l'arme qu'il tient (killedByRemoteRay). Avant, à deux sur le même zombie, l'un voyait un squelette, l'autre non.
local function otherPlayer(chr)
    return isClient() and chr ~= nil and instanceof(chr, "IsoPlayer") and not chr:isLocalPlayer()
end

-- Appelé AVANT que le jeu applique les dégâts du coup.
local function onWeaponHitCharacter(attacker, target, weapon, damage)
    if not instanceof(target, "IsoZombie") or target:isDead() then return end
    local isRay = weapon ~= nil and KV.isRayWeapon(weapon)
    local shove = isRay and isShove(attacker)
    if not isRay or shove then
        -- Touché ensuite par une autre arme, ou par un coup qui n'est pas un tir : pas un « kill » du rayon.
        if not otherPlayer(attacker) and target:hasModData() then
            local md = target:getModData()
            if md.KV_rayHit then md.KV_rayHit = nil; md.KV_rayHitAt = nil end
            if md.KV_disintegrated then md.KV_disintegrated = nil end
        end
        if shove then
            debugLog(string.format("shove zombie %d with the ray in hand (not a shot): health %.2f left to the game",
                target:getOnlineID() or -1, target:getHealth()))
        end
        return
    end
    local md = otherPlayer(attacker) and {} or target:getModData()
    md.KV_rayHit = true
    md.KV_rayHitAt = getTimestampMs()   -- 0.5.9 : la marque expire (KV.RAY_HIT_MS), voir onZombieDead
    local chance = KV.disintegrateChance()
    local roll = rollPercent(target)
    -- Chaque tir refait le tirage (le même de tous les côtés en multijoueur) ; onZombieDead le lit à la mort.
    md.KV_disintegrated = (chance > 0 and roll < chance) or nil
    if not KV.rayOneHitKill() then
        -- Option coupée : le jeu applique les dégâts normaux du tir. Si ce tir tue, le cadavre devient quand même un
        -- squelette (la marque KV_rayHit), avec la désintégration tirée ci-dessus.
        debugLog(string.format("hit zombie %d (one-hit kill off): health %.2f, damage %.2f, roll %d/%d",
            target:getOnlineID() or -1, target:getHealth(), damage or 0, roll, chance))
        return
    end
    local before = target:getHealth()
    doom(target, attacker, weapon, damage)
    debugLog(string.format("hit zombie %d: health %.2f -> %.4f, roll %d/%d",
        target:getOnlineID() or -1, before, target:getHealth(), roll, chance))
end

-- Au tick suivant, le jeu a fini d'appliquer le coup. Zombie mort = le jeu l'a tué ; encore vivant avec la santé
-- laissée par le mod = le jeu a ignoré ce tir : on lui rend sa santé.
local function restoreIgnored()
    if doomedCount == 0 then return end
    local list = {}
    for zombie, d in pairs(doomed) do
        table.insert(list, { zombie = zombie, health = d.health, attackers = d.attackers, armored = d.armored })
    end
    doomed = {}
    doomedCount = 0
    for _, e in ipairs(list) do
        local zombie = e.zombie
        if zombie:isDead() then
            for attacker in pairs(e.attackers) do KV.sendKills(attacker) end   -- 0.5.7 : le tueur voit ce zombie dans ses tués (KV_Core.lua)
        elseif e.armored and not isClient() and healthUnchanged(zombie) then
            debugLog("all the damage stopped by armor: killed by the mod")
            KV.killArmored(zombie, e.armored)
        elseif e.health ~= nil and healthUnchanged(zombie) then
            zombie:setHealth(e.health)
            -- Là où le jeu décide de la mort (solo, serveur), le tir raté n'a rien désintégré. Pas chez un joueur en
            -- multijoueur : la mort envoyée par le serveur peut arriver après ce tick et doit garder son effet.
            if not isClient() and zombie:hasModData() then
                local md = zombie:getModData()
                md.KV_disintegrated, md.KV_rayHit, md.KV_rayHitAt = nil, nil, nil   -- 0.5.9 : le tir n'a rien fait
            end
            debugLog(string.format("shot ignored by the game: health back to %.2f", e.health))
        end
    end
end

-- Chez un joueur, zombie tué par un AUTRE joueur qui tient le Rayon du Visiteur (voir l'en-tête : la mort arrive avant
-- le coup relayé). Le tueur vient du paquet de mort (IsoGameCharacter.Kill -> setAttackedBy, puis OnZombieDead dans
-- IsoZombie.onKilled) ; l'arme tenue par un autre joueur est connue de tous (on la voit dans ses mains).
local function killedByRemoteRay(zombie)
    local killer = zombie:getAttackedBy()
    if not otherPlayer(killer) then return false end
    return KV.isRayWeapon(killer:getPrimaryHandItem())
end

-- Appelé au moment où le zombie meurt, avant que son cadavre soit créé.
local function onZombieDead(zombie)
    local md = zombie:hasModData() and zombie:getModData() or nil
    local disintegrated, rayKill = nil, false
    if md and md.KV_rayHit then
        local at = md.KV_rayHitAt
        -- 0.5.9 : une marque trop vieille ne compte plus, le zombie meurt d'autre chose ; sans heure (partie d'avant la
        -- 0.5.9), elle compte
        rayKill = at == nil or getTimestampMs() - at <= KV.RAY_HIT_MS
        if otherPlayer(zombie:getAttackedBy()) then rayKill = false end      -- 0.7.5
        if rayKill then disintegrated = md.KV_disintegrated == true end
        md.KV_rayHit, md.KV_disintegrated, md.KV_rayHitAt = nil, nil, nil
    end
    if rayKill then
        -- squelette : voir plus bas
    elseif killedByRemoteRay(zombie) then
        local chance = KV.disintegrateChance()
        disintegrated = chance > 0 and rollPercent(zombie) < chance
        debugLog(string.format("zombie %d killed by %s holding the ray (another player): skeleton here too",
            zombie:getOnlineID() or -1, tostring(zombie:getAttackedBy():getUsername())))
    else
        return
    end
    zombie:releaseBallisticsTarget()
    zombie:setSkeleton(true) -- le cadavre, créé juste après, copie cet état
    debugLog("zombie dead -> skeleton=" .. tostring(zombie:isSkeleton()) .. " disintegrated=" .. tostring(disintegrated))
    if KV.onSkeletonized then -- effets visuels et sonores, seulement chez les joueurs (client/KnoxVisitor/KV_ClientFX.lua)
        KV.onSkeletonized(zombie, disintegrated)
    end
end

Events.OnWeaponHitCharacter.Add(onWeaponHitCharacter)
Events.OnTick.Add(restoreIgnored)
Events.OnZombieDead.Add(onZombieDead)
