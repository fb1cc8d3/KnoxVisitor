-- Simulation hors jeu de KV_Effect.lua de Knox Visitor (repris du banc de Retro Ray Gun) : un tir du Rayon du
-- Visiteur tue, squelette, désintégration visuelle, tirs ignorés.
--
-- Le jeu est remplacé par de faux objets qui reproduisent ce qui a été vérifié dans son code
-- (42.22.2) :
--   - le Lua du jeu (Kahlua) n'a pas next() ;
--   - en solo, isRemoteZombie() vaut vrai et isLocal() vaut vrai ;
--   - la santé est un float Java : 0.0001 revient en Lua comme 0.0000999999… ;
--   - l'événement de coup arrive avant les dégâts (IsoGameCharacter.Hit) ; les dégâts sont retirés
--     de la santé pendant le coup, ramenée à 0 si elle passe dessous (IsoGameCharacter.applyDamage) ;
--     un coup mortel compte le zombie dans les tués du tireur puis le tue (hitConsequences), ce qui
--     déclenche OnZombieDead tout de suite ; en multijoueur, chez un joueur, le jeu ignore les dégâts
--     d'un zombie qu'il ne contrôle pas (IsoZombie.hitConsequences) et ne tue jamais : le serveur tue
--     et envoie la mort (DeadCharacterPacket → dieNetwork → Kill, quelle que soit la santé) ; Kill pose d'abord
--     le tueur (setAttackedBy) puis déclenche OnZombieDead (IsoGameCharacter.Kill, IsoZombie.onKilled) ;
--   - chez un AUTRE joueur, la mort envoyée par le serveur (priorité « immédiate ») arrive avant le coup relayé,
--     qui sort alors sur isDead() (essai local du 05/12/2026) : seul le tueur du paquet de mort renseigne (0.5.2) ;
--   - armes à feu : dégâts ×0,05 dans un bras ou une jambe, ×3 à la tête
--     (CombatManager.applyRangeHitLocationDamage), puis encore réduits (jusqu'à ×0,2 environ).
--
-- Usage (Lua 5.3 ou plus récent, pour string.pack ; par exemple « brew install lua ») :
--   lua dev/test_effect.lua mod/Contents/mods/KnoxVisitor/42/media/lua/shared/KnoxVisitor
--   lua dev/test_effect.lua <même dossier> --mutations   (chaque version cassée doit faire échouer le banc)

local DIR = (arg[1] or "mod/Contents/mods/KnoxVisitor/42/media/lua/shared/KnoxVisitor"):gsub("/+$", "")

-- Mutations : le dossier est copié dans un dossier temporaire, un fichier y est cassé, et ce banc relancé sur la copie
-- doit échouer.
local MUTATIONS = {
    { "le rayon ne descend plus la santé", "KV_Effect.lua", "    zombie:setHealth(KV.KILL_HEALTH)\n", "" },
    { "armure à 100 : le Rayon ne tue jamais (0.7.3)", "KV_Effect.lua", "    if KV.armorStops(attacker, damage) then d.armored = { attacker = attacker, weapon = weapon } end\n", "" },
    { "armure à 100 : un joueur tue sans le serveur (0.7.3)", "KV_Effect.lua", "e.armored and not isClient() and", "e.armored and" },
    { "armure à 100, serveur : le zombie revit (0.7.5)", "KV_Core.lua", "        zombie:setOwner(nil)\n        zombie:setOwnerPlayer(nil)\n", "" },
    { "tir ignoré : santé jamais rendue", "KV_Effect.lua", "            zombie:setHealth(e.health)\n", "" },
    { "un zombie presque mort est « remonté »", "KV_Effect.lua", "    if health <= KV.KILL_HEALTH then return end\n", "" },
    { "santé descendue par une autre arme : tueur oublié", "KV_Effect.lua", "    if d == nil then\n", "    if d == nil then\n        if health <= KV.KILL_HEALTH then return end\n" },
    { "santé descendue par une autre arme : rendue à la place de l'autre", "KV_Effect.lua", "health > KV.KILL_HEALTH and health or nil", "health" },
    { "pas de squelette", "KV_Effect.lua", "    zombie:setSkeleton(true)", "    zombie:setSkeleton(false)" },
    { "une autre arme garde la marque du rayon", "KV_Effect.lua", "            if md.KV_rayHit then md.KV_rayHit = nil; md.KV_rayHitAt = nil end\n", "" },
    { "option de désintégration ignorée", "KV_Effect.lua", 'local c = tonumber(KV.sandbox("RayDisintegrateChance", 10)) or 10', "local c = 10" },
    { "le mod tue lui-même", "KV_Effect.lua", "    local before = target:getHealth()\n", "    target:Kill(weapon, attacker)\n    local before = target:getHealth()\n" },
    { "chez un joueur, l'effet effacé avant la mort du serveur", "KV_Effect.lua", "if not isClient() and zombie:hasModData() then", "if zombie:hasModData() then" },
    { "next() dans le code", "KV_Effect.lua", "    if doomedCount == 0 then return end", "    if next(doomed) == nil then return end" },
    { "option « un tir tue » ignorée", "KV_Effect.lua", 'return KV.sandbox("VisitorRayOneHitKill", true) == true', "return true" },
    { "option « un tir tue » coupée par défaut", "KV_Effect.lua", 'KV.sandbox("VisitorRayOneHitKill", true)', 'KV.sandbox("VisitorRayOneHitKill", false)' },
    { "option coupée : plus de squelette", "KV_Effect.lua", "    md.KV_rayHit = true\n", "" },
    -- 0.5.2 : les autres joueurs (essai local du 05/12/2026)
    { "chez les autres joueurs, plus de squelette", "KV_Effect.lua", "    elseif killedByRemoteRay(zombie) then", "    elseif false then" },
    { "chez les autres, squelette quelle que soit l'arme du tueur", "KV_Effect.lua", "    return KV.isRayWeapon(killer:getPrimaryHandItem())", "    return true" },
    { "le joueur local compté comme un autre", "KV_Effect.lua", " and not chr:isLocalPlayer()", "" },
    -- 0.7.5 : à deux sur le même zombie
    { "à deux : la hache de l'autre efface la marque de notre tir", "KV_Effect.lua", "        if not otherPlayer(attacker) and target:hasModData() then", "        if target:hasModData() then" },
    { "à deux : tué par la hache de l'autre, squelette chez nous", "KV_Effect.lua", "        if otherPlayer(zombie:getAttackedBy()) then rayKill = false end      -- 0.7.5\n", "" },
    { "à deux : le tir de l'autre pose sa marque chez nous", "KV_Effect.lua", "otherPlayer(attacker) and {} or target:getModData()", "target:getModData()" },
    { "squelette chez les autres aussi sur le serveur", "KV_Effect.lua", "    return isClient() and chr ~= nil", "    return chr ~= nil" },
    { "le tirage dépend encore des dégâts", "KV_Effect.lua", "    local roll = rollPercent(target)\n", "    local roll = (rollPercent(target) + math.floor((damage or 0) * 1000)) % 100\n" },
    { "modData créée à chaque mort de zombie", "KV_Effect.lua", "local md = zombie:hasModData() and zombie:getModData() or nil", "local md = zombie:getModData()" },
    -- 0.5.2 : le coup de crosse, le Rayon en main (essai local du 05/12/2026)
    { "coup de crosse compté comme un tir (tue, squelette)", "KV_Effect.lua", "    local shove = isRay and isShove(attacker)\n", "    local shove = false\n" },
    { "coup de crosse : la marque d'un tir d'avant reste", "KV_Effect.lua", "    if not isRay or shove then\n", "    if shove then return end\n    if not isRay then\n" },
    { "coup de crosse reconnu à isAiming() (on pousse aussi en visant)", "KV_Effect.lua", "attacker:isDoShove() == true", "not attacker:isAiming()" },
    { "chaque coup du Rayon pris pour un coup de crosse", "KV_Effect.lua", "local shove = isRay and isShove(attacker)", "local shove = isRay" },
}
local RUN_MUTATIONS = false
for _, a in ipairs(arg) do if a == "--mutations" then RUN_MUTATIONS = true end end
if RUN_MUTATIONS then
    local function readAll(path) local f = io.open(path, "rb"); if not f then return nil end local t = f:read("a"); f:close(); return t end
    local tmp = io.popen("mktemp -d"):read("l")
    local alive = 0
    for i, m in ipairs(MUTATIONS) do
        os.execute('rm -rf "' .. tmp .. '/d" && cp -R "' .. DIR .. '" "' .. tmp .. '/d"')
        local path = tmp .. "/d/" .. m[2]
        local src = readAll(path) or ""
        local a, b = src:find(m[3], 1, true)
        if not a then print("  MUTATION " .. i .. " introuvable : " .. m[1]); alive = alive + 1
        else
            local f = io.open(path, "wb"); f:write(src:sub(1, a - 1) .. m[4] .. src:sub(b + 1)); f:close()
            if os.execute('lua "' .. arg[0] .. '" "' .. tmp .. '/d" > /dev/null 2>&1') then
                alive = alive + 1; print("  SURVIT " .. i .. " : " .. m[1])
            else print("  tuée " .. i .. " : " .. m[1]) end
        end
    end
    os.execute('rm -rf "' .. tmp .. '"')
    if alive > 0 then print("mutations : " .. alive .. " survivante(s)"); os.exit(1) end
    print("mutations : " .. #MUTATIONS .. " tuées sur " .. #MUTATIONS)
    os.exit(0)
end

-- Le code du mod, chargé comme Kahlua : ni next, ni math.random.
next = nil
math.random, math.randomseed = nil, nil

local handlers = {}
Events = setmetatable({}, { __index = function(t, k)
    local e = { Add = function(f) handlers[k] = f end }
    rawset(t, k, e)
    return e
end })
getDebug = function() return true end
local realPrint = print
print = function() end -- lignes de debug du mod : exécutées, pas affichées
local CLIENT, SERVER = false, false
isClient = function() return CLIENT end
isServer = function() return SERVER end
ZombRand = function(n) return 0 end
local G = { now = 0 }   -- 0.5.9 : l'heure réelle (getTimestampMs), avancée à chaque image
getTimestampMs = function() return G.now end
SandboxVars = { KnoxVisitor = {} } -- options absentes = valeurs par défaut
ScriptManager = { instance = { getItem = function() return nil end } }
instanceof = function(o, c) return type(o) == "table" and o.class == c end

local function float(v) return (string.unpack("f", string.pack("f", v))) end

local player = { class = "IsoPlayer", k = 0 }
function player:getZombieKills() return self.k end
function player:getOnlineID() return 5 end
function player:setZombieKills(v) self.k = v end
-- Coup de crosse ou coup de pied en cours (IsoLivingCharacter.isDoShove) ; viser (isAiming : seulement pour la
-- mutation qui s'y fierait). Un tir : ni l'un ni l'autre posé, isDoShove() faux.
function player:isDoShove() return self.doShove == true end
function player:isLocalPlayer() return true end
function player:isAiming() return self.aiming ~= false end

local function Zombie(health)
    local z = { class = "IsoZombie", h = float(health), dead = false, md = {} }
    function z:isDead() return self.dead end
    function z:getHealth() return self.h end
    function z:setHealth(v) self.h = float(v); self.sets = (self.sets or 0) + 1 end
    function z:getModData() self.mdCalls = (self.mdCalls or 0) + 1; return self.md end
    function z:hasModData() return self.hasMd ~= false end
    function z:getAttackedBy() return self.attackedBy end
    function z:getOnlineID() return 7 end
    function z:isRemoteZombie() return true end -- comme dans le jeu en solo
    function z:isLocal() return not self.remote end
    -- Kill appelé par le MOD (désintégration de l'option désactivée) ou par la mort envoyée par le serveur.
    -- sur un serveur, un zombie conduit par le jeu d'un joueur et tué sans lui être retiré revit en 0,1 s (vu en jeu, 42.23.0)
    z.owner, z.ownerPlayer = "connexion", "joueur"
    function z:setOwner(o) self.owner = o end
    function z:setOwnerPlayer(o) self.ownerPlayer = o end
    function z:Kill()
        self.killed = (self.killed or 0) + 1
        if SERVER and (self.owner ~= nil or self.ownerPlayer ~= nil) then self.revived = true; return end
        self:die()
    end
    function z:die() self.h = 0; self.dead = true; handlers.OnZombieDead(self) end
    function z:releaseBallisticsTarget() end
    function z:setSkeleton(v) self.skel = v end
    function z:isSkeleton() return self.skel end
    return z
end

local ray = { getFullType = function() return "KnoxVisitor.VisitorRay" end }
local axe = { getFullType = function() return "Base.Axe" end }



-- Le mod : KV_Core (la table et KnoxVisitor.sandbox) puis KV_Effect.
SENT = {}   -- 0.5.7 : commandes envoyées par le serveur (nombre de zombies tués au tueur)
function sendServerCommand(p, module, command, args) table.insert(SENT, { p = p, m = module, c = command, a = args }) end
dofile(DIR .. "/KV_Core.lua")
dofile(DIR .. "/KV_Effect.lua")

-- Effets visuels (lua/client/KnoxVisitor/KV_ClientFX.lua) : on note seulement l'appel.
KnoxVisitor.onSkeletonized = function(z, disintegrated) z.fx = disintegrated end

local WHERE = { body = 1.0, limb = 0.05, head = 3.0 }

-- Un coup, comme IsoGameCharacter.Hit : événement Lua, puis dégâts réduits et retirés de la santé, puis mort par le
-- jeu. applied = false : le jeu ignore les dégâts (jet de précision raté).
local function hit(z, damage, applied, where, weapon)
    handlers.OnWeaponHitCharacter(player, z, weapon or ray, damage)
    if not applied or z.dead then return end
    if CLIENT and z.remote then return end -- IsoZombie.hitConsequences : dégâts ignorés chez ce joueur
    local d = damage * WHERE[where or "body"] * 0.2
    z.h = float(z.h - d)
    if z.h < 0 then z.h = 0 end
    if z.h <= 0 then
        player:setZombieKills(player:getZombieKills() + 1)
        if not CLIENT then z:die() end -- en multijoueur, chez un joueur : le serveur s'en charge
    end
end
local tick = function() G.now = G.now + 16; handlers.OnTick() end   -- ~60 images par seconde
local n = 0
local function ok(name) n = n + 1; realPrint("  ok " .. n .. " : " .. name) end

realPrint("== Le Rayon du Visiteur : un tir qui porte tue")
assert(KnoxVisitor.isRayWeapon(ray) and KnoxVisitor.isRayWeapon("KnoxVisitor.VisitorRay"), "rayon reconnu")
assert(not KnoxVisitor.isRayWeapon("RetroRayGun.RayGun") and not KnoxVisitor.isRayWeapon(axe), "seulement le Rayon du Visiteur")
assert(KnoxVisitor.disintegrateChance() == 10, "désintégration : 10 % par défaut")
SandboxVars.KnoxVisitor.RayDisintegrateChance = 0

-- A. Un seul tir tue, quelle que soit la santé et l'endroit touché ; c'est le jeu qui tue.
for _, h in ipairs({ 3.8, 3.5, 1.8, 0.5 }) do
    for _, where in ipairs({ "limb", "body", "head" }) do
        local k = player.k
        local z = Zombie(h)
        hit(z, 0.9, true, where)
        tick()
        assert(z.dead and z.skel == true, "tué d'un tir " .. h .. " " .. where)
        assert(z.killed == nil, "le mod n'appelle jamais Kill")
        assert(player.k == k + 1, "compté une fois dans les tués")
        assert(z.fx == false, "pas de désintégration à 0 %")
    end
end
ok("un tir tue à 3,8 / 3,5 / 1,8 / 0,5 de santé, bras ou jambe, corps, tête ; squelette ; tué par le jeu, compté une fois")

-- A2. Dégâts minuscules (gilet pare-balles du zombie : jusqu'à 85 % de moins, CombatManager.calculateTotalDefense).
local tiny = Zombie(3.8)
hit(tiny, 0.9 * 0.15, true, "limb")
assert(tiny.dead, "dégâts minuscules")
ok("dégâts minuscules (0,9 × 0,15 × 0,05 × 0,2) : tué quand même")

-- B. Tir ignoré par le jeu : santé rendue au tick suivant, à l'identique.
local b = Zombie(2.87)
local before = b:getHealth()
hit(b, 1.2, false)
assert(b:getHealth() < 0.001, "santé descendue pendant le coup")
tick()
assert(not b.dead and b:getHealth() == before and not b.skel, "tir ignoré : santé rendue")
-- 0.5.9 : en solo et sur le serveur, un tir que le jeu a ignoré ne laisse plus de marque (le zombie ne doit pas
-- devenir un squelette s'il meurt plus tard d'un incendie ou d'une voiture). Chez le tireur en multijoueur,
-- la marque reste, le temps que la mort décidée par le serveur arrive (KV.RAY_HIT_MS).
assert(b.md.KV_rayHit == nil and b.md.KV_disintegrated == nil, "tir ignoré en solo : plus de marque")
tick()
assert(b:getHealth() == before, "rien au tick d'après")
ok("tir ignoré : santé rendue (2,87), zombie vivant, plus de marque, pas de squelette")

-- B2. Gilet pare-balles et « Défense maximum des armures de zombies » à 100 : dégâts à 0, le jeu ne tue jamais ; le mod tue.
do
    local z = Zombie(1.5); hit(z, 0, true); tick()
    assert(not z.dead and z:getHealth() == 1.5, "réglage d'origine (85) : un coup sans dégâts ne tue pas")
    SandboxVars.ZombieLore = { ZombiesMaxDefense = 100 }
    local k = player.k
    z = Zombie(1.5); hit(z, 0, true); tick()
    assert(z.dead and z.killed == 1 and z.skel == true and player.k == k + 1, "armure à 100 : tué, en squelette, compté une fois")
    SERVER = true   -- 0.7.5 : retiré à son conducteur avant d'être tué, sinon il revit
    z = Zombie(1.5); hit(z, 0, true); tick()
    assert(z.dead and not z.revived and z.skel == true, "armure à 100, sur un serveur : la mort tient")
    SERVER = false
    z = Zombie(1.5); hit(z, 1.2, false); tick()
    assert(not z.dead and z:getHealth() == 1.5, "armure à 100 : un tir raté (dégâts ignorés, pas à 0) ne tue pas")
    player.doShove = true
    z = Zombie(1.5); hit(z, 0, false); tick()
    player.doShove = nil
    assert(not z.dead and z:getHealth() == 1.5, "armure à 100 : pousser ne tue pas")
    CLIENT = true
    z = Zombie(1.5); z.remote = true; hit(z, 0, true); tick()
    CLIENT = false
    assert(not z.dead and z.killed == nil and z:getHealth() == 1.5, "chez un joueur en multijoueur : le serveur décide")
    SandboxVars.ZombieLore = nil
end
ok("armure qui arrête tout (option du jeu à 100) : tué par le mod ; tir raté, poussée, réglage d'origine : non")

-- C. Deux tirs avant le tick : le premier ignoré, le second porte ; deux ignorés : la santé d'avant le PREMIER tir.
local c = Zombie(3.0)
hit(c, 1.0, false); hit(c, 1.0, true, "limb")
tick()
assert(c.dead and c.skel and c.killed == nil, "deux tirs, le second porte")
local c2 = Zombie(3.3)
before = c2:getHealth()
hit(c2, 1.0, false); hit(c2, 1.0, false)
tick()
assert(not c2.dead and c2:getHealth() == before, "deux tirs ignorés : santé d'origine")
ok("deux tirs avant le tick : ignoré puis porté = mort ; deux ignorés = santé d'origine")

-- D. Un zombie déjà presque mort n'est pas « remonté ».
local d = Zombie(0.00005)
hit(d, 1.0, false)
tick()
assert(d:getHealth() == float(0.00005) and d.sets == nil, "santé déjà sous le seuil")
ok("santé déjà sous 0,0001 : le mod n'y touche pas")

-- E. Désintégration : seulement l'effet visuel, jamais de Kill du mod.
SandboxVars.KnoxVisitor.RayDisintegrateChance = 100
local e = Zombie(3.8)
local k = player.k
hit(e, 1.0, true, "limb")
tick(); tick()
assert(e.dead and e.skel and e.fx == true and e.killed == nil and player.k == k + 1, "désintégration visuelle")
local e2 = Zombie(2.0)
hit(e2, 1.0, false)
tick()
assert(not e2.dead and e2.md.KV_disintegrated == nil, "tir ignoré : pas d'indicateur qui traîne")
SandboxVars.KnoxVisitor.RayDisintegrateChance = 0
hit(e2, 1.0, true)
assert(e2.dead and e2.fx == false, "nouveau tirage à chaque tir")
ok("désintégration = effet visuel à la mort (option) ; tir ignoré = rien ; tirage refait à chaque tir")

-- F. Une autre arme n'est pas touchée par le mod.
local f = Zombie(2.5)
hit(f, 1.0, false); tick() -- marqué par le rayon (tir ignoré)
local fh = f:getHealth()
local sets = f.sets
hit(f, 0.8, true, "body", axe)
assert(f.sets == sets and not f.dead, "hache : santé jamais changée par le mod")
assert(math.abs(f:getHealth() - float(fh - 0.8 * 0.2)) < 1e-6, "hache : dégâts normaux")
assert(f.md.KV_rayHit == nil, "hache : plus marqué par le rayon")
tick()
assert(math.abs(f:getHealth() - float(fh - 0.8 * 0.2)) < 1e-6, "hache : rien au tick")
-- un zombie tué ensuite par la hache ne devient pas squelette
hit(f, 100, true, "body", axe)
assert(f.dead and not f.skel, "tué par la hache : pas de squelette")
ok("autre arme : dégâts normaux, santé jamais touchée, marque du rayon effacée, pas de squelette")

-- G. Multijoueur, chez un joueur : le jeu ignore les dégâts d'un zombie qu'il ne contrôle pas ; le mod rend la santé
-- au tick, puis la mort envoyée par le serveur le tue, avec son effet de désintégration.
CLIENT = true
SandboxVars.KnoxVisitor.RayDisintegrateChance = 100
local g = Zombie(3.2); g.remote = true
hit(g, 1.0, true, "limb")
tick()
assert(not g.dead and math.abs(g:getHealth() - float(3.2)) < 1e-6, "client : santé rendue en attendant le serveur")
assert(g.md.KV_disintegrated == true, "client : l'effet attend la mort envoyée par le serveur")
g:Kill() -- DeadCharacterPacket.processClient -> dieNetwork -> Kill
assert(g.dead and g.skel and g.fx == true, "client : squelette et désintégration à la mort réseau")
local g2 = Zombie(3.2)
hit(g2, 1.0, true, "limb")
tick()
assert(g2:getHealth() == 0 and g2.killed == nil, "client propriétaire : rien rendu, pas de Kill")
CLIENT = false
SandboxVars.KnoxVisitor.RayDisintegrateChance = 0
ok("multijoueur, chez un joueur : santé rendue en attendant la mort du serveur ; jamais de Kill du mod")

-- H. Sur le serveur : il applique les dégâts et tue, par le jeu.
SERVER = true
local h = Zombie(3.8)
hit(h, 1.0, true, "limb")
tick()
assert(h.dead and h.skel and h.killed == nil, "serveur : tué par le jeu")
SERVER = false
ok("serveur : tué par le jeu, squelette")

-- I. Option « un tir tue » coupée (0.5.1) : dégâts normaux du jeu, le mod ne touche pas la santé ; un zombie tué
-- par le Rayon devient quand même un squelette.
assert(KnoxVisitor.rayOneHitKill(), "option absente = activée")
SandboxVars.KnoxVisitor.VisitorRayOneHitKill = false
assert(not KnoxVisitor.rayOneHitKill(), "option lue")
local i1 = Zombie(3.8)
hit(i1, 1.0, true, "body")
tick()
assert(not i1.dead and i1.sets == nil, "option coupée : santé jamais changée par le mod")
assert(math.abs(i1:getHealth() - float(float(3.8) - 0.2)) < 1e-6, "option coupée : dégâts normaux")
assert(i1.md.KV_rayHit == true, "option coupée : toujours marqué par le rayon")
local k2 = player.k
hit(i1, 100, true, "head")
tick()
assert(i1.dead and i1.skel == true and i1.killed == nil and player.k == k2 + 1, "option coupée : tué par le jeu, squelette")
SandboxVars.KnoxVisitor.VisitorRayOneHitKill = nil
ok("option « un tir tue » coupée : dégâts normaux, santé jamais touchée par le mod ; tué par le jeu = squelette")

-- J. Chez un AUTRE joueur (0.5.2) : il n'a pas vu le coup avant la mort (le coup relayé arrive après et sort sur
-- isDead()). La mort envoyée par le serveur donne le tueur (Kill -> setAttackedBy, puis OnZombieDead).
local function remotePlayer(weapon, isLocal)
    return { class = "IsoPlayer", getPrimaryHandItem = function() return weapon end,
             isLocalPlayer = function() return isLocal == true end, getUsername = function() return "bob" end }
end
local function deathPacket(z, killer) z.attackedBy = killer; z:die() end
CLIENT = true
SandboxVars.KnoxVisitor.RayDisintegrateChance = 100
local j1 = Zombie(3.0); j1.remote = true; j1.hasMd = false
deathPacket(j1, remotePlayer(ray))
assert(j1.dead and j1.skel == true and j1.fx == true, "tué par un autre joueur qui tient le Rayon : squelette et effet")
hit(j1, 1.0, true, "body")   -- le coup relayé, en retard : sort sur isDead()
assert(j1.skel == true, "le coup en retard ne change rien")
SandboxVars.KnoxVisitor.RayDisintegrateChance = 0
local j2 = Zombie(3.0); j2.remote = true
deathPacket(j2, remotePlayer(ray))
assert(j2.skel == true and j2.fx == false, "sans désintégration : squelette seulement")
local j3 = Zombie(3.0); j3.remote = true; j3.hasMd = false
deathPacket(j3, remotePlayer(axe))
assert(j3.dead and not j3.skel and j3.fx == nil and j3.mdCalls == nil, "tueur avec une hache : cadavre normal, pas de modData créée")
local j4 = Zombie(3.0); j4.remote = true
deathPacket(j4, remotePlayer(ray, true))
assert(not j4.skel, "le joueur de ce jeu sans marque du rayon : pas de squelette (son propre tir pose la marque)")
local j5 = Zombie(3.0); j5.remote = true
deathPacket(j5, nil)
assert(not j5.skel, "tueur inconnu (joueur invisible) : cadavre normal")
-- 0.7.5 : à deux sur le même zombie, chez celui qui tire au rayon ; la hache de l'autre arrive en coup relayé
do
    local me, bob = remotePlayer(ray, true), remotePlayer(axe)
    me.isDoShove, bob.isDoShove = function() return false end, function() return false end
    local function strike(z, who, weapon) handlers.OnWeaponHitCharacter(who, z, weapon, 0.9) end
    local a = Zombie(3.0); a.remote = true
    strike(a, me, ray); strike(a, bob, axe); deathPacket(a, me)
    assert(a.skel == true, "tué au rayon, un coup de hache relayé avant la mort : squelette, comme chez les autres")
    local b = Zombie(3.0); b.remote = true
    strike(b, me, ray); deathPacket(b, bob)
    assert(not b.skel, "notre tir n'a pas compté, la hache de l'autre tue : pas de squelette, comme chez les autres")
    local c = Zombie(3.0); c.remote = true
    bob.getPrimaryHandItem = function() return ray end
    strike(c, bob, ray); tick()
    assert(not (c.md and c.md.KV_rayHit), "le tir relayé d'un autre joueur ne pose pas de marque ici")
    local d = Zombie(3.0); d.remote = true
    strike(d, me, ray); strike(d, me, axe); deathPacket(d, me)
    assert(not d.skel, "notre propre hache après notre tir : pas de squelette")
end
CLIENT = false
SERVER = true
local j6 = Zombie(3.0); j6.hasMd = false
deathPacket(j6, remotePlayer(ray))
assert(not j6.skel, "serveur : seul son propre coup décide (pas de déduction par l'arme)")
SERVER = false
ok("chez un autre joueur : squelette si le tueur tient le Rayon ; pas pour une autre arme, le joueur local, un tueur inconnu, ni sur le serveur")

-- K. Le même tirage chez le tireur et sur le serveur, même avec des dégâts différents (1,29 contre 3,47 à l'essai
-- local du 05/12/2026) : seul l'identifiant réseau du zombie compte (7 donne 61 sur 100).
for _, chance in ipairs({ 61, 62 }) do
    SandboxVars.KnoxVisitor.RayDisintegrateChance = chance
    CLIENT = true
    local kc = Zombie(3.0); kc.remote = true
    hit(kc, 1.29, true, "limb")
    tick()                       -- chez le tireur : santé rendue, la marque attend la mort du serveur
    CLIENT = false; SERVER = true
    local ks = Zombie(3.0)
    hit(ks, 3.47, true, "limb")
    SERVER = false
    -- le serveur tue tout de suite (marque lue et effacée à la mort) ; le tireur garde la marque jusqu'à la mort reçue
    assert((kc.md.KV_disintegrated == true) == (ks.fx == true), "même tirage chez le tireur et au serveur (chance " .. chance .. ")")
    assert(ks.fx == (chance > 61), "tirage 61 : désintégré à " .. chance .. " % ? " .. tostring(ks.fx))
    tick()
end
SandboxVars.KnoxVisitor.RayDisintegrateChance = 0
ok("même tirage de désintégration chez le tireur et au serveur, quels que soient les dégâts")

-- L. Coup de crosse, le Rayon en main (0.5.2, sécurité ajoutée par prudence) :
-- pas un tir. Le jeu le reconnaît à isDoShove() de l'attaquant juste avant l'événement (IsoGameCharacter.Hit), aussi
-- sur le serveur (le paquet de coup transmet l'état : fields.hit.Player, bit 2 de playerFlags). Debout, le jeu ignore
-- ses dégâts (ignoreDamage) ; au sol (coup de pied, isAimAtFloor), il fait ses dégâts normaux. On pousse aussi en
-- visant (zombie trop près, CombatManager.calculateAttackVars) : isAiming() ne dit rien.
local function shove(z, damage, floor, aiming)
    player.doShove, player.aiming = true, aiming
    hit(z, damage, floor == true, "body")
    player.doShove, player.aiming = nil, nil
end
SandboxVars.KnoxVisitor.RayDisintegrateChance = 100
for _, side in ipairs({ "solo", "serveur", "tireur en multijoueur" }) do
    SERVER, CLIENT = side == "serveur", side == "tireur en multijoueur"
    local l1 = Zombie(1.0); l1.remote = CLIENT
    shove(l1, 1.0, false, false)          -- coup de crosse sans viser
    shove(l1, 1.0, false, true)           -- coup de pistolet en visant (zombie trop près)
    tick()
    assert(not l1.dead and l1.sets == nil and l1:getHealth() == float(1.0), side .. " : coup de crosse, santé jamais touchée")
    assert(l1.md.KV_rayHit == nil and l1.md.KV_disintegrated == nil, side .. " : coup de crosse, pas de marque du rayon")
    -- la marque d'un tir ignoré juste avant est effacée ; achevé ensuite d'un coup de pied au sol : cadavre normal
    hit(l1, 1.0, false); tick()
    -- 0.5.9 : chez le serveur et en solo, un tir ignoré ne marque plus (le jeu a tout rendu) ; chez le tireur en
    -- multijoueur, la marque reste le temps que la mort décidée par le serveur arrive (KV.RAY_HIT_MS)
    local marked = l1.md.KV_rayHit == true
    assert(marked == (side == "tireur en multijoueur"),
        side .. " : tir ignoré, marque " .. (marked and "gardée" or "effacée"))
    shove(l1, 1.0, false, true)
    assert(l1.md.KV_rayHit == nil and l1.md.KV_disintegrated == nil, side .. " : coup de crosse après un tir, marque effacée")
    local kl = player.k
    shove(l1, 100, true)                  -- coup de pied au sol : dégâts normaux du jeu, qui tue
    if CLIENT then l1:Kill() end          -- chez le tireur : la mort envoyée par le serveur
    tick()
    assert(l1.dead and not l1.skel and l1.fx == nil, side .. " : achevé d'un coup de pied, cadavre normal")
    assert(CLIENT or player.k == kl + 1, side .. " : compté une fois dans les tués")
    -- un tir juste après un coup de crosse tue toujours
    local l2 = Zombie(3.8); l2.remote = CLIENT
    shove(l2, 1.0, false, true)
    hit(l2, 0.9, true, "limb")
    tick()
    if CLIENT then
        assert(not l2.dead and l2.md.KV_rayHit == true, side .. " : tir après le coup de crosse, marqué en attendant le serveur")
        l2:Kill()
    end
    assert(l2.dead and l2.skel == true and l2.fx == true, side .. " : tir juste après le coup de crosse, tué, squelette")
end
SERVER, CLIENT = false, false
-- N. 0.5.9 : la marque du rayon expire. Chez le tireur en multijoueur, la mort décidée par le serveur arrive
-- dans l'image qui suit (marque fraîche : squelette) ; un zombie qui meurt plus tard d'autre chose, non.
CLIENT = true
local s1 = Zombie(1.0); s1.remote = true
hit(s1, 1.0, false); tick()
assert(s1.md.KV_rayHit == true, "tir ignoré chez le tireur : marque gardée en attendant le serveur")
s1:Kill()                                        -- la mort du serveur, juste après : squelette
assert(s1.skel == true, "marque fraîche : squelette")
local s2 = Zombie(1.0); s2.remote = true
hit(s2, 1.0, false); tick()
G.now = G.now + KnoxVisitor.RAY_HIT_MS + 1       -- le tir ignoré date maintenant de plus de 4 s
s2:Kill()                                        -- le jeu reçoit une mort sans rapport (incendie, voiture)
assert(not s2.skel and s2.fx == nil, "marque périmée : cadavre normal")
CLIENT = false
-- Option « un tir tue » coupée : le coup de crosse ne marque pas non plus ; achevé au pied, cadavre normal.
SandboxVars.KnoxVisitor.VisitorRayOneHitKill = false
local l3 = Zombie(1.0)
shove(l3, 1.0, false)
assert(not l3.dead and l3.sets == nil and l3.md.KV_rayHit == nil, "option coupée : coup de crosse sans marque")
shove(l3, 100, true)
assert(l3.dead and not l3.skel, "option coupée : achevé d'un coup de pied, cadavre normal")
SandboxVars.KnoxVisitor.VisitorRayOneHitKill = nil
SandboxVars.KnoxVisitor.RayDisintegrateChance = 0
ok("coup de crosse ou coup de pied, le Rayon en main (solo, serveur, tireur ; en visant ou non ; option coupée) : "
    .. "santé jamais touchée, pas de marque (celle d'un tir d'avant effacée), pas de squelette ; un tir juste après tue")

-- 0.5.7 : sur le serveur, le tueur reçoit son nombre de zombies tués (son jeu ne le voyait qu'à la reconnexion) ;
-- rien pour un tir ignoré ni en solo ; chez le joueur, le compte du serveur est repris, jamais en baisse.
SERVER, CLIENT = true, false
SENT = {}
local kz = Zombie(2.2)
hit(kz, 0.9, true)
tick()
assert(kz.dead, "tué sur le serveur")
local got = nil
for _, s in ipairs(SENT) do if s.c == "kills" then got = s end end
assert(got and got.p == player and got.m == "KnoxVisitor" and got.a.n == player:getZombieKills(), "compte envoyé au tueur")
-- 0.7.2 : deux joueurs touchent le même zombie dans le même tick ; le jeu ignore le premier tir et tue avec le second.
-- Chacun reçoit son compte (le second ne le recevait pas).
do
    local second = { class = "IsoPlayer", k = 7, getOnlineID = function() return 33 end, isDoShove = function() return false end,
        getZombieKills = function(self) return self.k end }
    local z2 = Zombie(2.2)
    SENT = {}
    hit(z2, 0.9, false)                                                  -- premier tireur : ignoré
    handlers.OnWeaponHitCharacter(second, z2, ray, 0.9); z2.h = 0; second.k = 8; z2:die()   -- le second tue
    tick()
    local n1, n2
    for _, s in ipairs(SENT) do if s.c == "kills" then if s.p == player then n1 = s.a.n elseif s.p == second then n2 = s.a.n end end end
    assert(n2 == 8, "deux tireurs : le second, qui a tué, ne reçoit pas son compte")
    assert(n1 == player:getZombieKills(), "deux tireurs : le premier garde le sien")
    -- 0.7.2 : la santé déjà descendue dans ce tick par l'arme d'un autre joueur (Lame, Rayon, autre mod Knox)
    local z3 = Zombie(2.2); z3.h = 0.0001
    SENT = {}
    handlers.OnWeaponHitCharacter(second, z3, ray, 0.9); z3.h = 0; second.k = 9; z3:die()
    tick()
    local n3
    for _, s in ipairs(SENT) do if s.c == "kills" and s.p == second then n3 = s.a.n end end
    assert(n3 == 9, "santé descendue par une autre arme : le tueur ne reçoit pas son compte")
    local z4 = Zombie(2.2); z4.h = 0.0001
    handlers.OnWeaponHitCharacter(second, z4, ray, 0.9); tick()
    assert(z4.h == 0.0001 and not z4.dead, "santé descendue par une autre arme, tir ignoré : pas la nôtre à rendre")
end
SENT = {}
local kmiss = Zombie(2.2); hit(kmiss, 0.9, false); tick()
for _, s in ipairs(SENT) do assert(s.c ~= "kills", "tir ignoré : rien envoyé") end
SERVER = false
local ksolo = Zombie(2.2); hit(ksolo, 0.9, true); tick()
assert(ksolo.dead and #SENT == 0, "solo : rien envoyé")
local me = { k = 2 }
function me:getZombieKills() return self.k end
function me:setZombieKills(v) self.k = v end
assert(KnoxVisitor.receiveKills(me, { n = 6 }) and me.k == 6, "le joueur reprend le compte du serveur")
assert(not KnoxVisitor.receiveKills(me, { n = 4 }) and me.k == 6, "jamais en baisse")
assert(not KnoxVisitor.receiveKills(nil, { n = 9 }) and not KnoxVisitor.receiveKills(me, { n = "x" }), "entrée invalide ignorée")
ok("serveur : nombre de zombies tués envoyé au tueur après un tir mortel (rien si le tir est ignoré, rien en solo) ; "
    .. "joueur : compte repris, jamais en baisse")

realPrint("test_effect : " .. n .. " cas OK")
