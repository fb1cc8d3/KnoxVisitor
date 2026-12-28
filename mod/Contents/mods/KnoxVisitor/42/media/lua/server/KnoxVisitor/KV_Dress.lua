-- Knox Visitor 0.4.0 : habiller nos zombies (site, poste d'écoute, pilote) pour de bon.
--
-- Essai du joueur du 02/12/2026 : autour du convoi, beaucoup de zombies du poste « en sous-vêtements » (sans aucun
-- vêtement), quelques-uns en tenue. Ce que fait addZombiesInOutfit (vérifié avec dev/jdis.py, jeu 42.22.2,
-- LuaManager$GlobalObject.addZombiesInOutfit, forme longue) :
--   1. @129-136 crée le zombie (VirtualZombieManager.createRealZombieAlways(dir, false)) : tenue 0 en solo, tenue
--      tirée par la zone de la case sur un serveur (createZombieOutsideWorld @86-107) ;
--      dans createRealZombieAlways : OnZombieCreate @39-44, PUIS la fiche de la réserve de la population
--      (ZombiePopulationManager.registerZombie @184-193, qui lit getPersistentOutfitID @29-37) ;
--   2. @158-183 tire le sexe (setFemaleEtc(Rand(100) < femmes %)) ;
--   3. @186-302 écrit « Spawning new ... Zed, Dressed in <tenue> » : le nom DEMANDÉ, avant l'habillage ;
--   4. @305-320 habille (dressInPersistentOutfit) et coupe l'habillage au hasard (dressInRandomOutfit = false).
-- Deux défauts en sortent :
--   - la fiche de la réserve garde la tenue d'avant l'habillage (0 en solo, celle de la zone sur un serveur) :
--     packRealZombies n'envoie jamais la tenue, seule la mise en réserve d'un zombie réel la met à jour
--     (removeChunkFromWorld @277/@366, virtualizeZombie @49) ; un zombie qui revient de la réserve avec cette fiche est
--     rhabillé au hasard ;
--   - un zombie peut rester NU : IsoZombie.dressInNamedOutfit @51-67 s'arrête (pendingOutfitName) si un vêtement de
--     la tenue n'est pas encore chargé (chargement asynchrone : ClothingItemAssetManager.startLoading, FileTask) ; il
--     n'est rhabillé que par clothingItemChanged @5-71, appelé seulement pour un zombie déjà affiché
--     (IsoGameCharacter.setAddedToModelManager @36, ModelManager.Add @246). Nos zombies naissent hors de l'écran : si
--     le chargement finit avant qu'ils y arrivent, ModelManager.Add @85-128 ne refait rien (persistentOutfitInit
--     vrai) : nus toute la session. Et une tenue sans version pour le sexe tiré donne l'ID 0 (pickOutfitFemale @12-17)
--     : IsoZombie.dressInPersistentOutfitID @0-28 vide les vêtements et s'arrête (le Ghillie à 10 % de femmes).
-- Ce fichier :
--   - habille le zombie dans OnZombieCreate, seul moment Lua AVANT la fiche (@39-44 < @184-193) : la fiche a la bonne
--     tenue ; le sexe tiré ici est passé à addZombiesInOutfit (100 ou 0 %) pour qu'il ne retire pas au sort ;
--     addZombiesInOutfit ré-habille ensuite avec une autre graine (pickOutfitMale/Female @18-53 : Rand(500)) : on
--     remet le même numéro que la fiche (dressInPersistentOutfitID), même aspect avant et après la réserve ;
--   - surveille quelques instants les zombies restés nus (getOutfitName() nil : HumanVisual vidé, IsoZombie
--     .dressInNamedOutfit @7-11) et les rhabille avec le même numéro (dressInPersistentOutfitID + resetModelNextFrame) ;
--     les objets IsoZombie sont réutilisés par le jeu (createZombieOutsideWorld @173-230) : on compare le numéro avant
--     de toucher, et la liste ne vit que quelques minutes ;
--   - écrit une ligne par minute de jeu où il s'est passé quelque chose (« dress: ... ») : le console.txt du joueur dit
--     si des zombies sont nés nus.
-- Multijoueur : tout se passe sur le serveur. Le numéro de tenue part chez les joueurs avec le zombie (ZombiePacket.set
-- @15-18), après la fin de l'appel ; les joueurs habillent par ce numéro (NetworkZombieSimulator.parseZombie @156-164),
-- et le rhabillage différé garde le même numéro : rien à renvoyer. Il habille la copie du serveur, celle qui compte
-- pour le cadavre (IsoZombie.DoZombieInventory @22-33 ne rhabille pas un zombie dont persistentOutfitInit est vrai).
-- 0.5.6 : le pilote et les tenues du balayage sont reconnus à leur numéro de tenue, plus à getOutfitName (D.outfitOf).
-- Kahlua : pas de next(), pas de goto, pas de math.random ; chaînes ASCII seulement.

if isClient() then return end

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
KV.Dress = KV.Dress or {}
local D = KV.Dress

D.FIRST_CHECK = 30     -- premier contrôle d'un zombie nu : 30 ticks plus tard (3 s sur un serveur, moins en solo)
D.RETRY = 60           -- puis tous les 60 ticks
D.MAX_TRIES = 6        -- au plus 6 rhabillages, puis on le note « encore nu » et on l'oublie

D.pending = nil        -- habillage à faire dans OnZombieCreate (un seul zombie, pendant un appel de D.spawn)
D.watch = {}           -- zombies nés nus : { z, id, due, tries }
D.tick = 0
local function newStats()
    return { born = 0, dressed = 0, waiting = 0, redressed = 0, byGame = 0, naked = 0, noSex = 0, lost = 0, reseeded = 0 }
end
D.stats = newStats()

local function log(msg)
    print("[KnoxVisitor] dress: " .. tostring(msg))
end
D.log = log

-- OnZombieCreate : le zombie de D.spawn, avant sa fiche de réserve. Tous les autres zombies (ceux du jeu) : rien.
-- 0.4.0, essai du 02/12/2026 (soir) : 37 zombies nus sur 184, tous en KV_ArmyCombat ou KV_ArmyNBC (environ 30 %
-- de ces tenues), et le rhabillage avec le MÊME numéro ne les habillait pas (« 0 re-dressed ») : le numéro de tenue
-- contient la graine du tirage des vêtements (PersistentOutfits.dressInOutfit @14-64 : OutfitRNG.setSeed), donc le même
-- tirage, le même échec. Un zombie né nu est rhabillé dans la même tenue avec une autre graine
-- (IsoGameCharacter.dressInPersistentOutfit -> pickOutfit : graine au hasard), jusqu'à D.RESEED fois, AVANT sa fiche
-- de réserve et l'envoi aux joueurs : la graine gardée est une graine qui habille.
D.RESEED = 8
-- Seulement un zombie habillé « pour de faux » : nom de tenue posé (habillage fait, pas en attente de vêtements) mais
-- aucun vêtement visible. Un zombie en attente (nom nil) est laissé à la surveillance (D.watch).
-- 0.4.0, essai du 02/12/2026 (soir, capture du joueur) : le pilote (KV_Pilot, copie de la tenue AirCrew du jeu, qui
-- laisse le jeu ajouter un haut au hasard) est mort en débardeur, sans combinaison ni casque : le même tirage raté, mais
-- pas « nu ». Chaque tenue à nous a une pièce qu'elle porte toujours ; sans elle, le tirage est raté aussi.
D.SIGNATURE = {
    -- (KV_ArmyCombat et KV_ArmyNBC : retirees en 0.4.1, gardees pour les zombies des sauvegardes ; leurs vetements du
    -- jeu sont declares dans le fileGuidTable.xml du mod depuis la 0.4.1, le gilet et le masque y sont donc)
    KV_ArmyCombat = "Vest_BulletArmy",
    KV_ArmyNBC = "Hat_NBCmask",
    KV_HazmatArmy = "HazmatSuitArmy",        -- la combinaison NBC de l'armée
    KV_Pilot = "Boilersuit_Flying",          -- la combinaison de vol
}
function D.hasItem(zb, frag)
    local ok, found = pcall(function()
        local v = zb:getItemVisuals()
        for i = 0, v:size() - 1 do
            local t = v:get(i):getItemType()
            if t ~= nil and string.find(t, frag, 1, true) then return true end
        end
        return false
    end)
    return ok and found
end
function D.badSeed(zb, outfit)
    -- pz-modkit: ignore outfit-name -- juste après notre habillage : nil = vêtements en attente, pas une tenue à lire
    local name = zb:getOutfitName()
    if name == nil then return false end
    if D.isNaked(zb) then return true end
    local sig = D.SIGNATURE[outfit or name]
    return sig ~= nil and not D.hasItem(zb, sig)
end
-- 0.4.1, essai du 03/12/2026 (journal et videos du joueur) : dans le jeu, D.hasItem ne voyait jamais le gilet de
-- KV_ArmyCombat ni le masque de KV_ArmyNBC ; chaque tirage etait donc juge rate, D.reseed allait jusqu'au 8e tirage
-- et le gardait (nu une fois sur trois), et le balayage recommencait chaque minute : des zombies nus, des vetements
-- qui changent sans cesse. Maintenant on garde le premier tirage avec la piece obligatoire ; sinon on revient au
-- premier tirage habille (meme numero = meme graine, dressInPersistentOutfitID) si le dernier est nu : jamais un nu
-- quand un tirage habille a ete vu (un dernier tirage habille sans la piece est garde).
function D.reseed(zb, outfit)
    local n, dressedId = 0, nil
    if not D.isNaked(zb) then dressedId = zb:getPersistentOutfitID() end
    while n < D.RESEED and D.badSeed(zb, outfit) do
        zb:dressInPersistentOutfit(outfit)
        n = n + 1
        if dressedId == nil and not D.isNaked(zb) then dressedId = zb:getPersistentOutfitID() end
    end
    if dressedId ~= nil and dressedId ~= 0 and D.isNaked(zb) then
        zb:dressInPersistentOutfitID(dressedId)
    end
    return n
end

-- 0.4.1 : une ligne au journal, une seule fois par partie, pour le premier zombie habille sans sa piece obligatoire :
-- ses vetements visibles (pour comprendre pourquoi le gilet ou le masque n'est pas vu).
function D.visualsText(zb, name)
    local parts = {}
    pcall(function()
        local v = zb:getItemVisuals()
        for i = 0, math.min(v:size(), 16) - 1 do table.insert(parts, tostring(v:get(i):getItemType())) end
    end)
    return string.format("outfit %s without its piece %s; visible clothes: %s", tostring(name),
        tostring(D.SIGNATURE[tostring(name)]), table.concat(parts, ", "))
end

function D.onZombieCreate(zombie)
    local o = D.pending
    if o == nil or o.done or zombie == nil then return end
    o.done = true
    zombie:setFemaleEtc(o.female)
    zombie:dressInPersistentOutfit(o.outfit)
    local n = D.reseed(zombie, o.outfit)
    if n > 0 then D.stats.reseeded = (D.stats.reseeded or 0) + 1 end
    o.id = zombie:getPersistentOutfitID()
end

-- 0.7.1 : la santé que le jeu donne à ses propres zombies. La forme courte de addZombiesInOutfit (6 arguments) donne
-- toujours 1,0, quel que soit le réglage « Résistance » des zombies : sur un serveur « Résistants », les soldats et le
-- pilote étaient 3,5 fois moins solides que les zombies autour, et plus solides qu'eux sur un serveur « Fragiles »
-- (banc de pz-modkit 0.5.120, 21/12/2026, dédié, hébergé et solo : 1,00 pour chacun, contre 3,50 à 3,77 et 0,54 à
-- 0,77). Les zombies que le jeu fait lui-même (VirtualZombieManager.createRealZombieNow, la carte, spawnHorde)
-- reçoivent une base selon ZombieLore.Toughness (1 résistants 3,5 ; 2 normaux 1,5 ; 3 fragiles 0,5 ; 4 aléatoire,
-- le défaut : de 0,5 à 3,5) plus 0 à 0,3 (mesuré sur 200 à 400 zombies par réglage, jeu 42.23.0). La forme longue
-- donne la santé qu'on lui passe : on tire la même.
D.TOUGH_BASE = { 3.5, 1.5, 0.5 }

function D.toughness()
    local opt = getSandboxOptions():getOptionByName("ZombieLore.Toughness")
    return opt and opt:getValue() or 2
end

function D.gameHealth()
    local base = D.TOUGH_BASE[D.toughness()] or ZombRandFloat(0.5, 3.5)
    return base + ZombRandFloat(0, 0.3)
end

-- Crée UN zombie dans cette tenue (comme addZombiesInOutfit(x, y, z, 1, tenue, femmes %), avec la santé du jeu) ;
-- rend la liste du jeu. Forme longue : rampant, tombé sur le ventre, faux mort, à terre, invulnérable, assis = non.
function D.spawn(x, y, z, outfit, femalePct)
    local female = ZombRand(100) < (tonumber(femalePct) or 0)
    D.pending = { outfit = outfit, female = female }
    local ok, made = pcall(addZombiesInOutfit, x, y, z, 1, outfit, female and 100 or 0,
        false, false, false, false, false, false, D.gameHealth())
    local o = D.pending
    D.pending = nil                       -- toujours, sinon le prochain zombie du jeu prendrait notre tenue
    if not ok then error(made) end
    if made == nil or made:size() == 0 then return made end
    local zb = made:get(0)
    local st = D.stats
    st.born = st.born + 1
    local id = o.id
    if id == nil or id == 0 then
        -- pas de version de cette tenue pour ce sexe (ou OnZombieCreate pas venu) : ce que le jeu a fait reste
        st.noSex = st.noSex + 1
        log("no " .. (female and "female" or "male") .. " version of outfit " .. tostring(outfit))
        return made
    end
    if zb:getPersistentOutfitID() ~= id then zb:dressInPersistentOutfitID(id) end
    if zb:getOutfitName() ~= nil then   -- pz-modkit: ignore outfit-name -- habillé à l'instant : nil = en attente
        st.dressed = st.dressed + 1
    else
        st.waiting = st.waiting + 1
        table.insert(D.watch, { z = zb, id = id, due = D.tick + D.FIRST_CHECK, tries = 0 })
    end
    return made
end

-- Les zombies nés nus : rhabillés avec le même numéro quand c'est l'heure.
function D.onTick()
    D.tick = D.tick + 1
    if #D.watch == 0 then return end
    local st = D.stats
    local keep = {}
    for _, w in ipairs(D.watch) do
        local zb = w.z
        if D.tick < w.due then
            table.insert(keep, w)
        elseif zb:getPersistentOutfitID() ~= w.id then
            st.lost = st.lost + 1                      -- objet réutilisé pour un autre zombie, ou parti en réserve
        -- pz-modkit: ignore outfit-name -- même numéro (contrôlé juste avant) : nil = encore en attente de vêtements
        elseif zb:getOutfitName() ~= nil then
            st.byGame = st.byGame + 1                  -- habillé par le jeu entre-temps (affiché à l'écran)
        else
            zb:dressInPersistentOutfitID(w.id)
            zb:resetModelNextFrame()
            w.tries = w.tries + 1
            if zb:getOutfitName() ~= nil then   -- pz-modkit: ignore outfit-name -- rhabillé à l'instant
                st.redressed = st.redressed + 1
            elseif w.tries >= D.MAX_TRIES then
                st.naked = st.naked + 1
            else
                w.due = D.tick + D.RETRY
                table.insert(keep, w)
            end
        end
    end
    D.watch = keep
end

-- Une ligne par minute de jeu où il s'est passé quelque chose.
function D.everyMinute()
    local st = D.stats
    if st.born + st.redressed + st.byGame + st.naked + st.lost == 0 then return end
    log(string.format("%d zombie(s) born, %d dressed at birth (%d with another seed), %d waiting for clothes, %d no outfit for that sex; " ..
        "%d re-dressed, %d dressed by the game, %d still naked, %d lost; %d watched",
        st.born, st.dressed, st.reseeded or 0, st.waiting, st.noSex, st.redressed, st.byGame, st.naked, st.lost, #D.watch))
    D.stats = newStats()
end

-- 0.4.0, essai du joueur du 02/12/2026 : sur sa capture, des zombies nus dans le camp alors que le journal disait
-- « 180 dressed at birth ». Le nom de la tenue ne suffit pas : un zombie peut garder son nom de tenue sans aucun
-- vêtement (IsoZombie.dressInNamedOutfit garde la tenue en attente quand ses vêtements ne sont pas encore chargés).
-- Chaque minute de jeu, tous les zombies vivants du rectangle du site (le plan et sa lisière, comme la zone KV_Site :
-- les nôtres ET ceux du jeu) sans aucun vêtement visible (IsoGameCharacter.getItemVisuals() vide) sont rhabillés :
-- avec leur propre numéro de tenue s'ils en ont un (même nom, même fiche de réserve), sinon (numéro 0, jamais habillé)
-- dans une tenue de la zone KV_Site. Une ligne de journal quand
-- il y en a, et en mode -debug un compte des tenues toutes les 10 minutes.
-- repli, comme le mélange du site (« tous les types de militaires ») : casque, masque à gaz, combinaison kaki, jaune
-- 0.4.1 : soldats dans la tenue de base du jeu (ArmyCamoGreen), plus KV_ArmyCombat ni KV_ArmyNBC
D.SWEEP_OUTFITS = { "ArmyCamoGreen", "ArmyCamoGreen", "ArmyCamoGreen", "ArmyCamoGreen", "KV_HazmatArmy", "HazardSuit" }
-- 0.4.1 : nos tenues retirees ; un zombie deja ne dans l'une d'elles et trouve nu (ou en sous-vetements) est rhabille
-- dans la tenue de base du jeu
D.RETIRED = { KV_ArmyCombat = "ArmyCamoGreen", KV_ArmyNBC = "ArmyCamoGreen" }
D.SWEEP_CENSUS_EVERY = 10
D.sweepCount = 0

function D.siteRect()
    local S = KV.Site and KV.Site.server
    if not S or type(S.plan) ~= "function" or type(S.zoneRect) ~= "function" then return nil end
    local p = S.plan()
    if not p or not p.bbox then return nil end
    local x, y, w, h = S.zoneRect(p)
    return x, y, x + w, y + h
end

-- 0.4.1, essai du 03/12/2026 : un zombie « habille » de sa seule culotte (Base.Briefs_SmallTrunks_WhiteTINT) est nu
-- aussi. Sous-vetements du jeu (media/scripts/generated/items/clothing.txt, emplacements underwear*, socks) : ces noms.
D.UNDERWEAR = { "Briefs", "Boxers", "Bra_", "Underpants", "FrillyUnderpants", "Bikini", "Corset", "Garter",
    "Stockings", "Tights", "Socks", "AthleticCup", "BoobTube", "SwimTrunks", "Swimsuit" }
function D.isUnderwear(t)
    for _, p in ipairs(D.UNDERWEAR) do
        if string.find(t, "." .. p, 1, true) then return true end
    end
    return false
end
function D.isNaked(zb)
    local ok, v = pcall(function()
        local vis = zb:getItemVisuals()
        for i = 0, vis:size() - 1 do
            local t = vis:get(i):getItemType()
            if t == nil or not D.isUnderwear(tostring(t)) then return false end
        end
        return true
    end)
    return ok and v == true
end

-- 0.4.1 (relecture) : le balayage ne touche que les tenues que le mod pose ou que la zone KV_Site donne (et les zombies
-- sans tenue) ; une tenue du jeu faite pour etre en sous-vetements (Naked, Stripper...) n'est jamais rhabillee.
D.MANAGED = { ArmyCamoGreen = true, ArmyServiceUniform = true, HazardSuit = true, Ghillie = true, PoliceState = true,
    KV_ArmyCombat = true, KV_ArmyNBC = true, KV_HazmatArmy = true, KV_Pilot = true }
function D.isManaged(name)
    return name == nil or D.MANAGED[tostring(name)] == true
end

-- 0.5.6 : reconnaître une tenue à son NUMÉRO, plus à son nom. Trouvé par pz-modkit 0.4.2 (contrôle multiplayer) et vu
-- en jeu le 07/12/2026 sur un serveur dédié (mod d'essai Zombie Conductor) : getOutfitName() lit le HumanVisual du
-- zombie, que le jeu ne vide pas quand il réutilise un objet zombie (IsoZombie.resetForReuse remet seulement le numéro
-- à zéro) et que setPersistentOutfitID(id) laisse tel quel (numéro posé, pas d'habillage) : sur un serveur, un zombie
-- vivant peut porter le nom de tenue d'un ancien zombie ; à sa mort, DoZombieInventory (@15-33) le rhabille d'après
-- son numéro, mais un habillage en attente de vêtements laisse le nom vide. Le numéro (getPersistentOutfitID) est
-- toujours le sien : bits 16 à 30 = place de la tenue dans la liste du monde (PersistentOutfits.initOutfit : une place
-- par nom de tenue, la même pour les deux sexes), bit 31 = femme, bits bas = graine du tirage.
-- Le numéro de nos tenues : le jeu le donne lui-même, en habillant un objet zombie jamais posé dans le monde
-- (IsoZombie.new(nil) puis dressInPersistentOutfit), une fois par partie (D.outfitNumbers). Aucune de ces tenues n'a de
-- version « avancée » (ZombiesStageDefinitions : seulement Bandit et Survivalist).
function D.numberOfId(id)
    if id == nil or id == 0 then return nil end
    if id < 0 then id = id + 4294967296 end   -- int Java signé : une femme (bit 31) a un numéro négatif
    return math.floor(id / 65536) % 32768
end
function D.numberOf(zb)
    return D.numberOfId(zb:getPersistentOutfitID())
end
D.numbers, D.names = nil, nil   -- { [nom] = numéro } et { [numéro] = nom } des tenues de D.MANAGED
D.NUMBERS_RETRY = 600           -- ticks entre deux essais ratés
D.numbersTried = nil
function D.outfitNumbers()
    if D.numbers ~= nil then return D.numbers end
    if IsoZombie == nil or (D.numbersTried ~= nil and D.tick - D.numbersTried < D.NUMBERS_RETRY) then return nil end
    D.numbersTried = D.tick
    local made, z = pcall(IsoZombie.new, nil)
    if not made or z == nil then return nil end
    local numbers, names = {}, {}
    for name in pairs(D.MANAGED) do
        for _, female in ipairs({ false, true }) do   -- une tenue d'un seul sexe donne 0 pour l'autre (Ghillie)
            if numbers[name] == nil then
                local ok = pcall(function()
                    z:setFemaleEtc(female)
                    z:dressInPersistentOutfit(name)
                end)
                local n = ok and D.numberOf(z) or nil
                if n ~= nil then numbers[name], names[n] = n, name end
            end
        end
    end
    if numbers.KV_Pilot == nil then return nil end
    D.numbers, D.names = numbers, names
    log("outfit numbers: KV_Pilot " .. tostring(numbers.KV_Pilot))
    return numbers
end
-- La tenue d'un zombie d'après son numéro : un nom de D.MANAGED, D.OTHER pour une autre tenue, nil sans tenue (numéro
-- 0). Tant que les numéros ne sont pas connus : getOutfitName(), comme avant la 0.5.6.
D.OTHER = "other"
function D.outfitOf(zb)
    if D.outfitNumbers() == nil then
        return zb:getOutfitName()   -- pz-modkit: ignore outfit-name -- repli, tant que les numéros ne sont pas connus
    end
    local n = D.numberOf(zb)
    if n == nil then return nil end
    return D.names[n] or D.OTHER
end
-- Est-ce un zombie dans cette tenue ? (le pilote : KV_PilotServer.lua)
function D.isIn(zb, outfit)
    return zb ~= nil and D.outfitOf(zb) == outfit
end

function D.sweep()
    local x0, y0, x1, y1 = D.siteRect()
    if x0 == nil then return end
    local cell = getCell()
    local list = cell and cell:getZombieList()
    if list == nil then return end
    D.sweepCount = D.sweepCount + 1
    local n, naked, fixed, census, nosig = 0, 0, 0, {}, 0
    for i = 0, list:size() - 1 do
        local zb = list:get(i)
        local x, y = zb:getX(), zb:getY()
        -- 0.7.2 : un joueur mort relevé en zombie garde ce qu'il portait, même presque nu
        if x >= x0 and x < x1 and y >= y0 and y < y1 and not zb:isDead() and not zb:isReanimatedPlayer() then
            n = n + 1
            local name = D.outfitOf(zb)   -- 0.5.6 : d'après son numéro (un objet réutilisé garde l'ancien nom)
            local key = name ~= nil and tostring(name) or "none"
            -- 0.4.1 : seulement les zombies nus ; un zombie habille sans sa piece obligatoire est laisse tel quel (le
            -- rhabiller chaque minute changeait ses vetements sans cesse et pouvait le laisser nu)
            if not D.isNaked(zb) and name ~= nil and D.badSeed(zb, name) then
                nosig = nosig + 1
                if not D.sigLogged then D.sigLogged = true; log(D.visualsText(zb, name)) end
            end
            if D.isManaged(name) and D.isNaked(zb) then
                naked = naked + 1
                key = key .. " (naked)"
                local id = zb:getPersistentOutfitID()
                if id ~= nil and id ~= 0 then
                    zb:dressInPersistentOutfitID(id)   -- sa propre tenue : même numéro, même fiche de réserve
                    -- 0.4.1 : d'abord sa propre tenue (complete depuis que ses vetements du jeu sont declares ; c'est
                    -- aussi ce que les joueurs habillent par le numero) ; toujours nu et tenue retiree : la tenue de
                    -- base du jeu ; sinon meme tenue, autre graine (voir D.reseed)
                    local newName = name ~= nil and D.RETIRED[tostring(name)] or nil
                    if newName ~= nil and D.isNaked(zb) then
                        zb:dressInPersistentOutfit(newName)
                        D.reseed(zb, newName)
                    elseif name ~= nil then
                        D.reseed(zb, name)
                    end
                else
                    local pick = D.SWEEP_OUTFITS[ZombRand(#D.SWEEP_OUTFITS) + 1]
                    zb:dressInPersistentOutfit(pick)
                    D.reseed(zb, pick)   -- 0.5.6 : la tenue tirée (avant : son nom, vide si l'habillage attendait)
                end
                zb:resetModelNextFrame()
                if not D.isNaked(zb) then fixed = fixed + 1 end
            end
            census[key] = (census[key] or 0) + 1
        end
    end
    local wantCensus = getDebug() and n > 0 and D.sweepCount % D.SWEEP_CENSUS_EVERY == 1
    if naked == 0 and not wantCensus then return end
    local parts = {}
    for k, v in pairs(census) do table.insert(parts, k .. " " .. tostring(v)) end
    table.sort(parts)
    log(string.format("site sweep: %d zombie(s) in the site, %d naked, %d re-dressed at once, %d dressed without their piece (left); outfits: %s",
        n, naked, fixed, nosig, table.concat(parts, ", ")))
end

function D.everyMinuteAll()
    D.everyMinute()
    local ok, err = pcall(D.sweep)
    if not ok and not D.sweepErrorLogged then
        D.sweepErrorLogged = true
        log("site sweep error: " .. tostring(err))
    end
end

Events.OnZombieCreate.Add(D.onZombieCreate)
Events.OnTick.Add(D.onTick)
Events.EveryOneMinute.Add(D.everyMinuteAll)
