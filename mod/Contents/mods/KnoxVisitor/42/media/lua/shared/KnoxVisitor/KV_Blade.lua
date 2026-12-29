-- Knox Visitor 0.1.0 : la Lame du Visiteur (fichier partagé : chargé en solo, sur le serveur et chez les joueurs).
--
-- L'original extraterrestre du Ray Saber (ex Plasma Saber), trouvé dans la caisse K-7 du crash. Même maniement :
-- allumée ou éteinte, lumière, bourdonnement, un coup de lame allumée tue un zombie (option). Mais :
--   - pas de cellule : la charge est gardée dans la lame (modData KV_bladeCharge, de 0 à 1) ;
--   - chaque minute de jeu lame allumée en main coûte 1 / BladeLitMinutes (option, 60 par défaut) ;
--   - la charge revient seule quand la lame est éteinte : pleine en BladeRechargeMinutes (option, 120 par défaut),
--     même dans un sac ; une lame laissée ailleurs rattrape son retard quand on la reprend (horloge KV_bladeT,
--     heures de jeu depuis le début du monde) ;
--   - la lame s'éteint seule quand elle est vide ; elle ne s'use pas (état remis au maximum).
--
-- Qui fait quoi (multijoueur) :
--   - le serveur (et le jeu en solo) tient la charge : il la retire, la rend, et l'envoie aux joueurs proches
--     (syncItemModData : ne fait rien chez un joueur ni en solo ; LuaManager.GlobalObject.syncItemModData, jar 42.22.2).
--     Chez un joueur, la charge n'est jamais écrite par le mod : elle n'est que lue (copie reçue du serveur) ;
--   - allumer / éteindre se fait chez le joueur, envoyé au serveur par syncItemActivated (le serveur le met sur SON
--     objet puis le relaie aux joueurs proches : SyncItemActivatedPacket.processServer) ; le serveur éteint lui-même
--     une lame vide ou sortie des mains et le dit au joueur (même appel, branche serveur) ;
--   - un coup mortel : voir plus bas (chaque côté, le serveur décide).
--
-- Appels du jeu vérifiés (jar 42.22.2 lu avec KnoxVisitor-RayGun/dev/jdis.py, stubs Umbrella 42.22,
-- media/lua du jeu) : voir les commentaires de chaque fonction.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
KV.Blade = KV.Blade or {}
local B = KV.Blade

B.TYPE = "KnoxVisitor.VisitorBlade"
B.SPRITE_OFF = "KnoxVisitor.KV_Blade"          -- modèles de KV_Blade.txt
B.SPRITE_ON = "KnoxVisitor.KV_BladeLit"
B.KEY_CHARGE = "KV_bladeCharge"                -- modData : charge de 0 à 1
B.KEY_CLOCK = "KV_bladeT"                      -- modData : heure de jeu où la charge a été comptée
B.CMD_CHARGE = "bladeCharge"                   -- commande du serveur au porteur : la charge (0.5.2)
B.LOW = 0.10                                   -- « lame faible » sous 10 %
B.FULL = 0.999999                              -- pleine (l'heure du monde est une somme de petits pas : 0,99999999)
B.KILL_HEALTH = 0.0001

-- Valeurs allumée / éteinte. Éteinte = mêmes valeurs que le script (KV_Blade.txt). Comme le Ray Saber.
-- Pour comparer : katana du jeu 8 / 8. Avec l'option « Un coup de lame allumée tue un zombie », les dégâts allumés
-- ne comptent plus contre les zombies.
-- 0.7.5 : allumée, minimum et maximum égaux, comme le katana du jeu (8 et 8). Avec 7 et 10, une lame tenue à une main frappait
-- presque dix fois moins fort, au hasard (mesuré en jeu le 29/12/2026) : le jeu tire bien plus bas une arme à deux mains tenue à
-- une main, sauf si les deux sont égaux.
B.STATS = {
    on  = { min = 8.5, max = 8.5, crit = 40.0, door = 15, tree = 10,
            swing = "KV_BladeSwing", hit = "KV_BladeHit", doorHit = "KV_BladeHitHard", floorHit = "KV_BladeHit" },
    off = { min = 0.2, max = 0.4, crit = 5.0, door = 1, tree = 0,
            swing = "LeadPipeSwing", hit = "LeadPipeHit", doorHit = "LeadPipeHit", floorHit = "LeadPipeHit" },
}

-- Lignes de test dans ~/Zomboid/console.txt, seulement avec -debug.
function B.log(msg)
    if getDebug() then
        print("[KnoxVisitor] blade: " .. msg .. " (isClient=" .. tostring(isClient()) .. " isServer=" .. tostring(isServer()) .. ")")
    end
end

-- Options de partie (page KnoxVisitor), avec une valeur par défaut pour une partie qui ne les connaît pas.
function B.sandbox(name, default)
    local vars = SandboxVars and SandboxVars.KnoxVisitor
    if vars and vars[name] ~= nil then return vars[name] end
    return default
end

-- Minutes de jeu lame allumée, de pleine à vide.
function B.litMinutes()
    local m = tonumber(B.sandbox("BladeLitMinutes", 60)) or 60
    if m < 1 then m = 1 end
    return m
end

-- Minutes de jeu lame éteinte, de vide à pleine.
function B.rechargeMinutes()
    local m = tonumber(B.sandbox("BladeRechargeMinutes", 120)) or 120
    if m < 1 then m = 1 end
    return m
end

function B.oneHitKill()
    return B.sandbox("BladeOneHitKill", true) == true
end

function B.isBlade(item)
    return item ~= nil and instanceof(item, "HandWeapon") and item:getFullType() == B.TYPE
end

-- Charge comptée (de 0 à 1). Sans données (lame créée par un administrateur) : pleine, le serveur la remplit à son
-- prochain passage. hasModData ne crée pas la table (InventoryItem.hasModData : table non nulle et non vide).
function B.getCharge(item)
    if not item:hasModData() then return 1 end
    local c = tonumber(item:getModData()[B.KEY_CHARGE])
    if c == nil then return 1 end
    if c < 0 then return 0 end
    if c > 1 then return 1 end
    return c
end

local function clockOf(item)
    if not item:hasModData() then return nil end
    return tonumber(item:getModData()[B.KEY_CLOCK])
end

-- Charge à l'heure nowHours, telle que le serveur la comptera : la lame éteinte regagne sa charge depuis l'horloge.
-- Sert à l'infobulle et aux vérifications du joueur : entre deux envois du serveur, la copie du joueur garde la
-- charge et l'horloge d'un même instant, la projection reste juste. Allumée, l'horloge suit chaque minute ; si elle
-- a plus d'une minute, la lame vient d'être allumée et le serveur comptera la recharge jusqu'à la minute d'avant
-- (B.drainMinute) : même calcul ici.
local MINUTE = 1 / 60

function B.chargeAt(item, nowHours)
    local c = B.getCharge(item)
    local t = clockOf(item)
    if c >= 1 or t == nil or nowHours <= t then return c end
    local upTo = nowHours
    if item:isActivated() then
        if nowHours - t <= MINUTE * 1.5 then return c end
        upTo = nowHours - MINUTE
    end
    c = c + (upTo - t) * 60 / B.rechargeMinutes()
    if c >= B.FULL then c = 1 end
    return c
end

-- Pourcentage affiché : arrondi vers le bas (99,9 % n'est pas « plein »), 1 % tant qu'il reste quelque chose.
function B.percent(c)
    local p = math.floor((c or 0) * 100 + 0.000001)
    if p <= 0 and (c or 0) > 0 then p = 1 end
    if p > 100 then p = 100 end
    return p
end

-- Minutes de jeu avant d'être pleine (éteinte) et minutes qui restent (allumée), arrondies vers le haut.
function B.minutesToFull(item, nowHours)
    local c = B.chargeAt(item, nowHours)
    if c >= 1 then return 0 end
    return math.ceil((1 - c) * B.rechargeMinutes() - 0.000001)
end

function B.minutesLeft(item, nowHours)
    return math.ceil(B.chargeAt(item, nowHours) * B.litMinutes() - 0.000001)
end

---------------------------------------------------------------------------------------------------
-- Ce qui suit écrit la charge : seulement en solo ou sur le serveur (appelé depuis server/KV_BladeServer.lua).

-- Une lame neuve : pleine, éteinte, horloge à maintenant. Appelée par la caisse K-7 du site (lot « port »),
-- sur le serveur, avant de mettre la lame dans la caisse (la modData part avec l'objet : sendAddItemToContainer).
-- Retourne vrai si c'est bien une lame.
function B.prepareNew(item, nowHours)
    if not B.isBlade(item) then return false end
    local md = item:getModData()
    md[B.KEY_CHARGE] = 1
    md[B.KEY_CLOCK] = tonumber(nowHours) or getGameTime():getWorldAgeHours()
    if item:isActivated() then item:setActivated(false) end
    B.applyState(item, nil)
    return true
end

-- Le serveur ne voit l'allumage qu'à la minute suivante. Une lame allumée dont l'horloge a plus d'une minute était
-- donc éteinte jusque-là (prise dans un sac ou au sol puis allumée tout de suite) : sa recharge compte jusqu'à la
-- minute d'avant, comme le joueur l'a vue dans l'infobulle (B.chargeAt). Retourne la charge ainsi comptée.
local function creditBeforeIgnition(md, c, nowHours)
    local last = tonumber(md[B.KEY_CLOCK])
    if last == nil or tonumber(md[B.KEY_CHARGE]) == nil or nowHours - last <= MINUTE * 1.5 then return c end
    c = c + (nowHours - MINUTE - last) * 60 / B.rechargeMinutes()
    if c > 1 then c = 1 end
    return c
end

-- Rend la charge gagnée depuis l'horloge. Retourne vrai si la modData a changé d'une façon que le joueur doit
-- recevoir.
function B.recharge(item, nowHours)
    local md = item:getModData()
    if tonumber(md[B.KEY_CHARGE]) == nil then
        -- jamais vue (créée par un administrateur, objet d'une version de test) : pleine
        md[B.KEY_CHARGE] = 1
        md[B.KEY_CLOCK] = nowHours
        return true
    end
    local last = tonumber(md[B.KEY_CLOCK])
    if last == nil or last > nowHours then
        -- horloge absente ou revenue en arrière : on repart de maintenant
        md[B.KEY_CLOCK] = nowHours
        return true
    end
    local c = B.getCharge(item)
    if item:isActivated() then
        -- allumée : pas de recharge, et l'horloge ne bouge pas : la minute de lame allumée (B.drainMinute) compte le
        -- temps d'avant l'allumage puis avance l'horloge. EveryTenMinutes part juste avant EveryOneMinute dans la même
        -- mise à jour (GameTime.update, jar 42.22.2) : remettre l'horloge ici effacerait ce temps.
        return false
    end
    if c >= 1 then
        -- pleine : rien à rendre, l'horloge suit
        md[B.KEY_CLOCK] = nowHours
        return false
    end
    local gain = (nowHours - last) * 60 / B.rechargeMinutes()
    if gain <= 0 then return false end
    c = c + gain
    if c >= B.FULL then c = 1 end
    md[B.KEY_CHARGE] = c
    md[B.KEY_CLOCK] = nowHours
    return true
end

-- Une minute de lame allumée (recharge d'avant l'allumage comptée d'abord). 0.6.3 : minutes, quand le serveur l'a vue
-- allumée à son passage d'avant (KV_BladeServer.lua) : le temps écoulé depuis, sans recharge. Retourne la charge
-- d'avant et d'après.
function B.drainMinute(item, nowHours, minutes)
    local md = item:getModData()
    local before = minutes and B.getCharge(item) or creditBeforeIgnition(md, B.getCharge(item), nowHours)
    local after = before - (minutes or 1) / B.litMinutes()
    if after < 0.000001 then after = 0 end
    md[B.KEY_CHARGE] = after
    md[B.KEY_CLOCK] = nowHours
    return before, after
end

-- Ne s'use pas : état remis au maximum (comme le Rayon du Visiteur). Retourne vrai s'il a changé.
-- InventoryItem.getCondition / getConditionMax / setCondition(int) : stubs Umbrella InventoryItem.
function B.repair(item)
    local max = item:getConditionMax()
    if item:getCondition() < max then
        item:setCondition(max)
        return true
    end
    return false
end

---------------------------------------------------------------------------------------------------
-- État allumé / éteint (tous les côtés).

-- Les lames tenues en main (une seule fois si elle est tenue à deux mains).
function B.handBlades(character)
    local out = {}
    local a, b = character:getPrimaryHandItem(), character:getSecondaryHandItem()
    if B.isBlade(a) then table.insert(out, a) end
    if B.isBlade(b) and b ~= a then table.insert(out, b) end
    return out
end

-- Modèle 3D, dégâts et sons qui vont avec l'état allumé / éteint. Ne refait rien si c'est déjà fait (appelé
-- souvent). HandWeapon.setWeaponSprite / setMinDamage / … / setHitFloorSound : stubs Umbrella HandWeapon ; le
-- modèle en main est refait par IsoGameCharacter.resetEquippedHandsModels (pas sur le serveur : il ne dessine rien).
-- 0.7.2 : la valeur « portes » de l'objet est relue. Le jeu sauvegarde le modèle, pas les dégâts aux portes et aux
-- arbres, le critique ni les sons : quelqu'un parti lame allumée puis revenu avait, sur un serveur resté allumé, un
-- objet neuf au même numéro, que `applied` croyait déjà réglé.
local applied = {}

function B.applyState(item, character)
    local lit = item:isActivated()
    local key = lit and "on" or "off"
    local sprite = lit and B.SPRITE_ON or B.SPRITE_OFF
    local id = item:getID()
    local s = lit and B.STATS.on or B.STATS.off
    if applied[id] == key and item:getWeaponSprite() == sprite and item:getDoorDamage() == s.door then return false end
    item:setWeaponSprite(sprite)
    item:setMinDamage(s.min)
    item:setMaxDamage(s.max)
    item:setCriticalChance(s.crit)
    item:setDoorDamage(s.door)
    item:setTreeDamage(s.tree)
    item:setSwingSound(s.swing)
    item:setZombieHitSound(s.hit)
    item:setImpactSound(s.hit)
    item:setDoorHitSound(s.doorHit)
    item:setHitFloorSound(s.floorHit)
    applied[id] = key
    if character and not isServer() then
        character:resetEquippedHandsModels()
    end
    B.log("state " .. key .. ", charge " .. B.percent(B.getCharge(item)) .. "%")
    return true
end

-- Allume / éteint sans autre vérification (faites avant). reason : pour le journal.
-- syncItemActivated (LuaManager.GlobalObject, jar 42.22.2) : chez un joueur, envoie l'état au serveur (paquet
-- SyncItemActivated : le serveur le pose sur son objet, cherché dans l'inventaire principal, puis le relaie aux
-- joueurs proches) ; sur le serveur, l'envoie au joueur (son jeu pose l'état et joue le son) ; en solo, rien.
function B.setLit(character, item, lit, playSound, reason)
    if item:isActivated() == lit then
        B.applyState(item, character)
        return false
    end
    B.log((lit and "ignite" or "retract") .. " (" .. tostring(reason or "?") .. "), charge "
        .. B.percent(B.getCharge(item)) .. "%")
    item:setActivated(lit)
    if character and (isClient() or isServer()) then
        syncItemActivated(character, item)
    end
    if playSound and not isServer() then B.playLit(character, item, lit) end
    B.applyState(item, character)
    return true
end

-- Le bruit d'allumage ou d'extinction (0.7.4). En 42.23, le jeu ne le joue plus pour une arme : HandWeapon a ses propres
-- playActivateSound et playDeactivateSound, qui ne servent que la lampe fixée à l'arme. item:playActivateDeactivateSound
-- était donc muette pour la Lame, dans les trois modes (essai du 28/12/2026 : lampe torche entendue, Lame non).
-- character:playSound l'envoie aussi aux joueurs proches. B.heard : dernier état dont ce jeu a joué le bruit.
B.heard = B.heard or {}
function B.playLit(character, item, lit)
    B.heard[item:getID()] = lit
    local name = item:getSoundByID(lit and "Activate" or "Deactivate")
    if character and name then character:playSound(name) end
end

---------------------------------------------------------------------------------------------------
-- Un coup de lame allumée tue un zombie (option BladeOneHitKill, activée par défaut). Même méthode que le Ray Saber
-- 0.1.7, vérifiée en jeu (« one-hit kill: health 1.67 -> 0.0001 ») : l'événement OnWeaponHitCharacter arrive AVANT
-- que le jeu retire les dégâts (IsoGameCharacter.Hit) ; on descend la santé du zombie à presque rien, les dégâts du
-- jeu la font passer à zéro et c'est le jeu qui tue (compté dans les tués ; en multijoueur, mort décidée par le
-- serveur : DeadCharacterPacket.processClient). Si le jeu ignore le coup, la santé est rendue au tick suivant.
-- Il faut une lame allumée ET chargée : un joueur qui allumerait une lame vide (client modifié) ne tue pas sur le
-- serveur, qui lit sa propre charge (B.chargeAt : celle d'une lame tout juste allumée compte sa recharge d'avant).
local doomed = {}
local doomedCount = 0 -- Kahlua n'a pas next() : on tient le compte

local function doom(zombie, attacker, weapon, damage)
    local health, d = zombie:getHealth(), doomed[zombie]
    -- Deux coups avant le tick : on garde la santé d'avant le premier et tous les attaquants. Le jeu peut ignorer le
    -- premier et tuer avec le second (0.7.2).
    if d == nil then
        -- déjà presque mort : pas de santé à rendre ; l'attaquant compte quand même : une autre de nos armes a pu la
        -- descendre dans ce tick (0.7.2)
        d = { health = health > B.KILL_HEALTH and health or nil, attackers = {} }
        doomedCount = doomedCount + 1
        doomed[zombie] = d
    end
    if attacker ~= nil then d.attackers[attacker] = true end
    if KV.armorStops(attacker, damage) then d.armored = { attacker = attacker, weapon = weapon } end
    if health <= B.KILL_HEALTH then return end
    zombie:setHealth(B.KILL_HEALTH)
    B.log(string.format("one-hit kill: health %.2f -> %.4f", health, zombie:getHealth()))
end

-- Au tick suivant. La santé est un float du jeu : 0.0001 revient en Lua comme 0.0000999..., d'où la marge.
function B.restoreIgnored()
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
        elseif e.armored and not isClient() and math.abs(zombie:getHealth() - B.KILL_HEALTH) < B.KILL_HEALTH * 0.01 then
            B.log("one-hit kill: all the damage stopped by armor, killed by the mod")
            KV.killArmored(zombie, e.armored)
        elseif e.health ~= nil and math.abs(zombie:getHealth() - B.KILL_HEALTH) < B.KILL_HEALTH * 0.01 then
            zombie:setHealth(e.health)
            B.log(string.format("one-hit kill: health back to %.2f", e.health))
        end
    end
end

function B.onWeaponHitCharacter(attacker, target, weapon, damage)
    if not B.isBlade(weapon) or not weapon:isActivated() then return end
    if B.chargeAt(weapon, getGameTime():getWorldAgeHours()) <= 0 then return end
    if B.oneHitKill() and instanceof(target, "IsoZombie") and not target:isDead() then
        doom(target, attacker, weapon, damage)
    end
end

Events.OnWeaponHitCharacter.Add(B.onWeaponHitCharacter)
Events.OnTick.Add(B.restoreIgnored)
