-- Knox Visitor : le site du crash, côté serveur (et solo). Site v2 : tailles S / M / L, construction au fil du
-- chargement des cases, piste de terre, camions de l'armée, sol brûlé sans damier, beaucoup de zombies.
--
-- En multijoueur, les fichiers de server/ tournent aussi chez les joueurs : ce fichier s'arrête tout de suite chez
-- eux. C'est le serveur qui tire l'endroit, construit, crée les zombies et les camions, remplit les caisses, donne les
-- Rayons (et les Lames) du Visiteur et recharge les rayons ; le jeu envoie ensuite tout cela aux joueurs. En solo, le
-- même code tourne dans le jeu du joueur.
--
-- 1. Au début du monde (OnLoadedMapZones, depuis la 0.2.0 ; avant : OnInitGlobalModData), le serveur choisit UN
--    endroit parmi KnoxVisitor.Site.SPOTS (pas celui où Retro Ray Gun 0.3.0 a déjà construit son site, si la
--    sauvegarde en a un ; pas un endroit où un mod de carte a mis des bâtiments, Site.spotProblem) et le note dans son
--    ModData global
--    « KnoxVisitor_Site ». Il ne change plus jamais : le choix est calculé depuis la graine du monde (ou le nom de la
--    sauvegarde), et redonne le même endroit si le ModData global est perdu dans un arrêt brutal (S.choose).
-- 2. Le plan (KV_SitePlan.lua) dit quoi faire sur chaque case. Taille et nombre de zombies sont lus dans les options
--    tant que rien n'est construit, puis figés à la première case construite.
-- 3. Construction case par case, au fil du chargement : l'événement LoadGridsquare (déclenché pour chaque case d'un
--    morceau de carte chargé, en solo comme sur le serveur dédié : IsoChunk.doLoadGridsquare ; nom vérifié dans
--    LuaEventManager.AddEvents et Umbrella events.lua) met la case en file ; OnTick la construit un peu plus tard (au
--    plus PER_TICK cases par tick, hors du chargement lui-même). Un balayage toutes les 10 minutes de jeu rattrape les
--    cases déjà chargées avant le tirage. Chaque case construite reçoit la marque KV_sq dans ses données
--    (IsoGridSquare.getModData : enregistrées avec la carte, IsoGridSquare.save @577-608 et load @1083-1105) : une
--    case n'est jamais construite deux fois, même après un arrêt brutal (la marque et les objets partent dans la même
--    sauvegarde du morceau de carte). Les zombies d'une case naissent avec elle : bloc par bloc, comme les objets.
-- 4. Ce qui prend plusieurs cases (caisse K-7, camions, toits de la baraque radio et de la guérite, mirador) est posé
--    une fois toutes ses cases construites (chaque minute de jeu) ; drapeau dans le ModData global, posé AVANT, et
--    vérification sur place (caisse marquée, véhicule déjà là, marque KV_roof sur la case sous le toit, marque KV_bld
--    sur chaque case du mirador) pour ne rien poser deux fois après un arrêt brutal. Les toits : S.placeRoof (tuiles de
--    sol à z = 1). Le mirador (0.1.3) : S.placeBuilding (marches au sol, étages z = 1 à 3) ; la guérite et le mirador
--    ne se posent que sur des cases construites avec eux (marque KV_bsq, S.builtWithBuildings). La caisse K-7 sans case libre est réessayée toutes
--    les 10 minutes (S.processUnits). La soucoupe (lot « soucoupe »), elle, se pose case
--    par case avec le reste : KnoxVisitor.Saucer.placeOne(groupe, x, y, z, rotation, case x, case y) pose le seul
--    morceau de la case (server/KnoxVisitor/KV_Saucer.lua ; poser deux fois ne double rien). Groupes au cratère :
--    S.CRATER_GROUPS (A, B, D ; la moitié B pourra partir sur la remorque de la mini base).
-- 5. La caisse « pièces à conviction K-7 » : quand un joueur arrive à 3 cases d'elle, le serveur lui donne UN Rayon du
--    Visiteur s'il n'en a jamais reçu (un par compte en multijoueur, un par monde en solo), et une Lame du Visiteur si
--    le lot « lame » est là (même règle) : dans la caisse en solo, directement dans son inventaire en multijoueur. Pas
--    de 2e s'il en porte déjà un à son nom, ou si la caisse en contient un à son nom. Le Coeur du Visiteur (lot
--    « coeur ») : UN par monde (et par serveur), dans la caisse, préparé par KnoxVisitor.Core.prepareNew(objet) si elle
--    est là. « Déjà donné » est noté dans le ModData du site ET dans celui de la caisse (section 5).
-- 4b. Taille L : le poste d'écoute de l'armée à côté du site (KV_SitePost.lua), construit de la même façon. Son convoi
--    (le camion à remorque qui emportait la moitié B) : 1) 0.2.0 : nos véhicules conduisibles, le tracteur M-994 et la
--    remorque M-377 (S.CONVOY, KV_Convoy.txt ; unité posée par S.placeConvoy : addVehicleDebug, setAngles, état de
--    départ, attelage par le serveur ; sans clé grâce à leur script) ; 2) sinon (scripts absents, ou monde commencé en
--    0.1.0) l'accessoire 3D du lot « soucoupe » (server/KnoxVisitor/KV_Props.lua), case par case comme la
--    soucoupe : KnoxVisitor.Props.placeOne(nom, x, y, z, rotation, case x, case y) pose les morceaux (0, 1 ou 2) de
--    la case ; le plan place son pare-chocs avant sur la case du poste (Props.rotFor, frontOffset, footprint) ;
--    3) sinon rien (la moitié B est alors posée au sol à sa place par KnoxVisitor.Saucer.placeOne, ou des débris).
-- 4c. 0.4.0 : le barrage de police à l'entrée de la piste (shared/KnoxVisitor/KV_SiteRoadblock.lua) : ses tuiles et
--    ses zombies avec leurs cases, ses deux véhicules en unités « vehicle » (rb = vrai), comme le reste du site. Ses
--    morceaux ne sont posés que sur un sol naturel de la carte (S.roadblockGround : jamais sur une route, un trottoir,
--    un plancher ou l'eau) ; un morceau sauté est noté une fois dans le journal (S.roadblockSkipped). Seulement pour un
--    site commencé avec lui (d.roadblock, S.siteRoadblock) : un monde commencé avant la 0.4.0 n'a pas de barrage ;
--    chaque case construite avec lui reçoit la marque KV_rb, qui le retrouve après un arrêt brutal (S.markStarted).
-- 6. Chaque minute de jeu : les Rayons du Visiteur des joueurs regagnent leurs charges et leur état.
--
-- Appels du jeu utilisés (vérifiés dans le code du jeu 42.22.2) :
--   IsoObject.new(case, sprite, nom) + case:AddTileObject + objet:transmitCompleteItemToClients (MOCampfire.lua) ;
--   case:transmitRemoveItemFromSquare (enlève et prévient les joueurs sur un serveur, enlève seulement en solo) ;
--   sol : objet:setSprite(getSprite(nom)), objet:RemoveAttachedAnims(), objet:AttachExistingAnim(sprite, 0, 0, false,
--     0, false, 0.0), objet:transmitUpdatedSpriteToClients() : la recette de Commands.object.shovelGround
--     (media/lua/server/ClientCommands.lua, l. 183-216) ; le paquet UpdateItemSprite envoie aussi les fondus ;
--   toit : getWorld():isValidSquare, getCell():createNewGridSquare(x, y, z, true), case:EnsureSurroundNotNull,
--     case:addFloor(sprite), objet:transmitCompleteItemToClients, case:RecalcAllWithNeighbours(true) (serveur vanilla :
--     ISBuildIsoEntity.lua l. 528-537, ISWoodenFloor.lua l. 6-8, buildRecipeCode.lua l. 282-299) ;
--   case:disableErosion() (l'herbe et les arbres ne repoussent pas), et la même chose chez les joueurs par une
--     commande du mod (comme buildRecipeCode.lua, l. 428-431, qui envoie « erosion disableForSquare » case par case ;
--     ici une seule commande par lot de cases, pour ne pas inonder le réseau) ;
--   objet:createContainersFromSpriteProperties, conteneur:setExplored/setType/AddItem (ISMoveableSpriteProps.lua) ;
--   addZombiesInOutfit (crée de vrais zombies là où il tourne : serveur seulement ; le joueur reçoit leur tenue par
--     ZombiePacket, champ outfitId = getPersistentOutfitID) ; 0.4.0 : toujours par KnoxVisitor.Dress.spawn
--     (server/KnoxVisitor/KV_Dress.lua), qui habille le zombie avant sa fiche de réserve et rhabille ceux nés nus ;
--     0.7.1 : avec la santé que le jeu donne à ses zombies selon la Résistance (D.gameHealth), plus 1,0 toujours ;
--   0.4.0, la zone KV_Site des zombies de la région (shared/KnoxVisitor/KV_SiteZone.lua) : getWorld():registerZone
--     (IsoWorld.registerZone @0-18 -> IsoMetaGrid.registerZone @12-204), getWorld():getMetaGrid():getZonesIntersecting
--     et removeZone (Umbrella IsoMetaGrid.lua:244 et :450), zone:getName/getType/getX/getY/getWidth/getHeight
--     (Umbrella Zone.lua) ; section 7 ;
--   addVehicleDebug(script, IsoDirections.X, nil, case) (LuaManager.GlobalObject.addVehicleDebug @0-231 : crée,
--     ajoute au monde, enregistre dans VehiclesDB2 ; utilisé côté serveur par ProfessionVehicles.lua:26) ;
--     IsoDirections.N/E/S/W (media/lua/server/FireFighting/ISExtinguishCursor.lua, l. 69-75) ;
--     getScriptManager():getVehicle(nom) (ScriptManager.getVehicle -> ScriptBucketCollection.getScript : « Module.Nom »
--     ou module Base) ; case:getVehicleContainer() (IsoGridSquare.getVehicleContainer : véhicule à moins de 4 cases
--     qui couvre la case) ; pas de clé : scripts à neverSpawnKey = true
--     (BaseVehicle.trySpawnKey @15-18 ; scripts/KnoxVisitor/KV_Vehicles.txt) ;
--   objet:addItemToObjectSurface (IsoObject, passe par case:AddWorldInventoryItem, envoyé aux joueurs) ;
--   ModData.exists / ModData.get (zombie/world/moddata/ModData, Umbrella ; ModData.get dans le Lua vanilla) : le
--     ModData global d'un autre mod reste dans la sauvegarde ;
--   sendServerCommand(module, commande, données) sans joueur = à tous les joueurs (Umbrella ; buildRecipeCode.lua) ;
--   sendAddItemToContainer, syncHandWeaponFields, syncItemFields, sendRemoveItemFromContainer (ne font rien en solo) ;
--   objet:transmitModData (IsoObject, Umbrella IsoObject.lua:1492 ; server/ClientCommands.lua l. 85 et 332) ;
--   WorldGenParams.INSTANCE:getSeedString / getSeed, getWorld():getWorld() (section 1).

if isClient() then return end

require "KnoxVisitor/KV_Site"
require "KnoxVisitor/KV_SitePlan"
require "KnoxVisitor/KV_SiteRoadblock"
require "KnoxVisitor/KV_SiteZone"
require "KnoxVisitor/KV_Ray"
require "KnoxVisitor/KV_Dress"

local KV = KnoxVisitor
local Site = KV.Site
local Plan = Site.Plan
local Ray = KV.Ray

local S = {}
Site.server = S

S.PER_TICK = 64            -- cases construites au plus par tick (OnTick : 10 fois par seconde sur un serveur)
S.CRATER_GROUPS = nil   -- groupes de la soucoupe au cratère ; nil = A et D avec le poste (B est sur sa remorque), A, B, D sinon
                        -- (avec le poste, les mêmes que KnoxVisitor.Saucer.placeCrater : Saucer.CRATER_GROUPS)
S.OLD_RRG_SITE = "RetroRayGun_Site"   -- ModData global du site de Retro Ray Gun 0.3.0 (même liste d'endroits)

local function log(msg)
    print("[KnoxVisitor] site: " .. msg)
end
S.log = log

local function nowHours()
    return getGameTime():getWorldAgeHours()
end

-- ModData global du serveur. Champs : spot (id), x, y, z (centre du site), size, zombies, started, startedAt,
-- units = { [id] = vrai }, k7 = {x, y, z}, given = { [compte] = vrai } (rayons), givenBlade, givenCount.
local function data()
    local t = ModData.getOrCreate(Site.MODDATA)
    if t.given == nil then t.given = {} end
    if t.givenBlade == nil then t.givenBlade = {} end
    if t.units == nil then t.units = {} end
    return t
end
S.data = data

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
S.players = players

-- Un joueur vivant à moins de r cases de (x, y) ?
function S.playerWithin(x, y, r)
    for _, p in ipairs(players()) do
        if not p:isDead() and math.abs(p:getX() - x) < r and math.abs(p:getY() - y) < r then return true end
    end
    return false
end

---------------------------------------------------------------------------------------------------
-- 1. L'endroit, choisi une fois par monde, et toujours le même pour un monde donné.
--
-- Le ModData global n'est enregistré qu'aux sauvegardes complètes (GlobalModData.save : GameWindow.save @417 et
-- ServerMap.QueuedSaveAll @146 ; serveur dédié : SaveWorldEveryMinutes = 0 par défaut), alors que les cases du site
-- partent avec leur morceau de carte. Après un arrêt brutal, d.spot peut donc revenir à nil alors que le site est déjà
-- construit : l'endroit ne doit pas être tiré au hasard, mais calculé à partir du monde lui-même.
--
-- Le nombre du monde : la graine du monde si elle est connue, sinon le nom de la sauvegarde.
--   - WorldGenParams.INSTANCE (exposé à Lua : MainScreen.lua l. 672, WorldSelect.lua l. 157 ; Umbrella
--     WorldGenParams.lua:30 et :33) : IsoWorld.init le lit dans le fichier map_worldgen.bin de la sauvegarde
--     (WorldGenParams.load) AVANT OnInitGlobalModData (IsoWorld.init @1949, GlobalModData.init @2863), en solo comme
--     sur le serveur ; un serveur sans ce fichier prend son option Seed, ou en tire une et l'écrit dans l'option
--     (IsoWorld.init @1970-2018). getSeed() = getSeedString().hashCode() (setSeedString @0-13 ; getSeed @0-5 : un
--     entier de 32 bits). Le fichier est écrit à chaque sauvegarde (GameWindow.save @263, ServerMap.QueuedSaveAll @95),
--     et une nouvelle partie solo est enregistrée dès son chargement (GameLoadingState$1.runInner @336).
--   - getWorld():getWorld() : le nom de la sauvegarde (IsoWorld.getWorld, Umbrella IsoWorld.lua:179).
-- Kahlua : string.byte existe (se/krka/kahlua/stdlib/StringLib) ; tout reste sous 2^53 (calcul exact).
S.WORLD_MOD = 1000003

local function positiveMod(a, m)
    return a - math.floor(a / m) * m
end

local function seedNumber()
    local wg = WorldGenParams and WorldGenParams.INSTANCE
    if wg == nil then return nil end
    local s = wg:getSeedString()
    if type(s) ~= "string" or s == "" then return nil end
    local n = tonumber(wg:getSeed())
    if n == nil then return nil end
    return positiveMod(n, S.WORLD_MOD)
end

local function saveNameNumber()
    local name = getWorld():getWorld()
    if type(name) ~= "string" or name == "" then return nil end
    local h = 0
    for i = 1, #name do h = (h * 31 + string.byte(name, i)) % S.WORLD_MOD end
    return h
end

-- Retourne le nombre du monde (entier de 0 à WORLD_MOD - 1) et sa source ("seed" ou "save"), ou nil.
function S.worldNumber()
    local ok, n = pcall(seedNumber)
    if ok and n then return n, "seed" end
    local ok2, h = pcall(saveNameNumber)
    if ok2 and h then return h, "save" end
    return nil, nil
end

function S.choose()
    local d = data()
    if d.spot ~= nil then return d end
    if not Site.enabled() then return d end
    if not S.mapReady then return d end       -- carte pas encore chargée : on ne choisirait pas en connaissance de cause
    -- l'endroit où Retro Ray Gun 0.3.0 a peut-être déjà construit son site (même liste d'endroits) : pas là
    local avoid = nil
    if ModData.exists(S.OLD_RRG_SITE) then
        local old = ModData.get(S.OLD_RRG_SITE)
        if old and old.built and old.spot then avoid = old.spot end
    end
    local list = {}
    for _, s in ipairs(Site.SPOTS) do
        if s.id ~= avoid then table.insert(list, s) end
    end
    -- 0.2.0 : écarter les endroits où un mod de carte a mis des bâtiments (Site.spotProblem). Sur la carte vanilla,
    -- aucun n'est écarté : la liste et donc l'endroit restent ceux des versions d'avant. Si tous l'étaient, on garde
    -- la liste entière (mieux vaut un site en morceaux que pas de site).
    local grid = S.metaGrid()
    local free, taken = {}, {}
    for _, s in ipairs(list) do
        local why = Site.spotProblem(s, grid)
        if why then
            table.insert(taken, s.id)
            log("spot " .. tostring(s.id) .. " skipped (map mod?): " .. why)
        else
            table.insert(free, s)
        end
    end
    if #free > 0 then
        list = free
    elseif #taken > 0 then
        log("every spot looks taken by a map mod: normal choice kept")
    end
    local n, source = S.worldNumber()
    local index
    if n then
        index = KV.hash(n, #list, 1993) % #list + 1
    else
        index = ZombRand(#list) + 1          -- dernier recours : ni graine ni nom de sauvegarde
        source = "random"
    end
    local spot = list[index]
    d.spot = spot.id
    d.x, d.y, d.z = spot.x, spot.y, spot.z or 0
    log("chosen spot " .. tostring(spot.id) .. " at " .. tostring(spot.x) .. "," .. tostring(spot.y) ..
        " (from " .. tostring(source) .. ")" ..
        (avoid and (" (not " .. tostring(avoid) .. ": Retro Ray Gun 0.3.0 site)") or ""))
    return d
end

-- La grille de la carte (pièces des bâtiments), ou nil. Lue seulement une fois la carte chargée (S.mapReady) : à
-- OnInitGlobalModData, les fils qui lisent les .lotheader tournent encore (Site.spotProblem).
function S.metaGrid()
    if not S.mapReady then return nil end
    local ok, g = pcall(function() return getWorld():getMetaGrid() end)
    if ok then return g end
    return nil
end

-- Taille et nombre de zombies : ceux des options tant que rien n'est construit, figés ensuite.
function S.params(d)
    if d.started and d.size then return d.size, tonumber(d.zombies) or 0, tonumber(d.postZombies) or 0 end
    local size = Site.size()
    return size, Site.zombieCount(size), (size == "L") and Site.postZombieCount() or 0
end

-- Crochet en plus pour un autre lot ou une autre version (le poste d'écoute, lui, est dans le plan : KV_SitePost.lua).
-- Appelé par Plan.build avant l'index des blocs ; il peut ajouter des cases (outils.at(x, y) rend la case du plan à
-- remplir : objs, items, zombies, floor) et des unités (table.insert(plan.units, { id, kind, keys, ... }) avec un
-- nouveau kind traité dans S.runUnit). Vide.
function S.buildAnnex(plan, tools)
end

local planCache = nil

-- La file des cases à construire (section 3) : S.queue[S.qhead .. S.qtail], S.queued[clé] = vrai. Un indice de tête
-- plutôt que table.remove(file, 1) : dans Kahlua, retirer le premier élément décale tous les autres un par un
-- (TableLib.remove @12-68), soit N²/2 opérations pour vider une file de N cases (premier balayage d'un site L déjà
-- chargé : ~3 600 cases).
function S.resetQueue()
    S.queue, S.queued, S.qhead, S.qtail = {}, {}, 1, 0
end

function S.queueSize()
    return S.qtail - S.qhead + 1
end

-- Le plan du site (KV_SitePlan.lua) ; refait seulement si l'endroit, la taille, les zombies ou la soucoupe changent.
function S.plan()
    local d = data()
    if d.spot == nil then return nil end
    local size, zombies, postZombies = S.params(d)
    local saucerMode = (KV.Saucer and type(KV.Saucer.placeOne) == "function") and "model" or "fallback"
    local convoy = S.siteConvoyMode(d)
    local groups = S.CRATER_GROUPS and table.concat(S.CRATER_GROUPS, ",") or "auto"
    local roadblock = S.siteRoadblock(d)
    local cacheKey = table.concat({ tostring(d.spot), size, tostring(zombies), tostring(postZombies), saucerMode, convoy, groups,
        tostring(roadblock) }, "|")
    if planCache and planCache.cacheKey == cacheKey then
        return planCache
    end
    planCache = Plan.build(d.spot, size, zombies, { saucer = KV.Saucer, saucerGroups = S.CRATER_GROUPS, annex = S.buildAnnex,
        post = size == "L", postZombies = postZombies, props = KV.Props, convoy = convoy, roadblock = roadblock })
    if planCache then planCache.cacheKey = cacheKey end
    S.sessionDone = {}
    S.lateBlocks = {}
    S.resetQueue()
    if planCache then
        log(string.format("plan %s size %s: %d squares, %d units, %d + %d zombies, saucer %s, truck %s", tostring(d.spot), size,
            planCache.count, #planCache.units, planCache.zombiePlaced, planCache.postZombiePlaced, planCache.saucer,
            tostring(planCache.truck)))
        log("zombie outfits: site " .. S.outfitText(planCache.zombieByOutfit) .. "; post " ..
            S.outfitText(planCache.postZombieByOutfit))   -- 0.4.0 : tous les types de militaires (P.MIX)
        S.logRoadblock(planCache)
        S.safeZone(planCache)            -- 0.4.0 : la zone KV_Site suit le plan (section 7)
    end
    return planCache
end

-- 0.4.0 : « KV_ArmyCombat 54, KV_ArmyNBC 22, ... » (compte par tenue d'un plan, noms triés) ; « none » sans zombies.
function S.outfitText(counts)
    local names = {}
    for name in pairs(counts or {}) do table.insert(names, name) end
    if #names == 0 then return "none" end
    table.sort(names)
    local parts = {}
    for _, name in ipairs(names) do table.insert(parts, name .. " " .. tostring(counts[name])) end
    return table.concat(parts, ", ")
end

-- Une case du plan déjà construite (marque KV_sq) parmi les cases chargées, ou nil.
function S.builtSquare(p)
    if p == nil then return nil end
    local cell = getCell()
    for _, op in pairs(p.squares) do
        local sq = cell:getGridSquare(op.x, op.y, p.z)
        if sq and sq:hasModData() and sq:getModData().KV_sq then return sq end
    end
    return nil
end

-- Le site est commencé : taille et zombies figés. found = vrai quand une case déjà construite (sq) est trouvée alors
-- que le ModData global dit « rien de commencé » (arrêt brutal : la carte enregistrée, pas le ModData global).
-- 0.4.0 : la file peut arriver d'abord sur une case pas encore construite alors que d'autres cases du site, chargées,
-- le sont déjà : on les cherche aussi (S.builtSquare), une fois, avant de croire à un nouveau site.
function S.markStarted(d, found, sq)
    if d.started then return end
    if not found then
        local b = S.builtSquare(planCache)
        if b then found, sq = true, b end
    end
    local size, zombies, postZombies = S.params(d)
    -- 0.7.2 : la case trouvée dit la taille construite : l'option a pu changer entre le plantage et le redémarrage, et un
    -- second site, avec sa caisse K-7, se construirait par-dessus le premier
    local built = found and sq and sq:hasModData() and sq:getModData().KV_size
    if (built == "S" or built == "M" or built == "L") and built ~= size then
        size, zombies, postZombies = built, Site.zombieCount(built), (built == "L") and Site.postZombieCount() or 0
    end
    if built or not found then d.rev = S.REV end
    d.guess = not found or nil           -- 0.7.2 : cru neuf, S.trustSquare peut encore le démentir
    d.started = true
    d.startedAt = nowHours()
    d.size, d.zombies, d.postZombies = size, zombies, postZombies
    d.convoy = S.newConvoyMode()         -- 0.2.0 : le convoi du poste reste celui du début (S.siteConvoyMode)
    -- 0.4.0 : le barrage de police, figé lui aussi ; après un arrêt brutal, la case trouvée dit si le site a été commencé
    -- avec lui (marque KV_rb, S.processSquare) : un site d'avant la 0.4.0 n'en reçoit pas
    if found then
        d.roadblock = sq ~= nil and sq:hasModData() and sq:getModData().KV_rb == true
    else
        d.roadblock = true
    end
    local p = S.plan()
    if p then d.x, d.y, d.z = p.x, p.y, p.z end
    if found then
        log("site already in the world (saved map, global data not saved): size " .. tostring(size))
    else
        log("site started: size " .. tostring(size) .. ", " .. tostring(zombies) .. " + " .. tostring(postZombies) .. " zombies")
    end
end

-- 0.7.2 : la carte se charge morceau par morceau. Après un arrêt brutal, la première case du plan de la nouvelle option peut
-- arriver avant toute case construite : le site est cru neuf (d.guess). La première case déjà construite dans une autre
-- taille le détrompe : cette taille l'emporte, avant que le second site ait sa caisse K-7. Retourne vrai si elle a changé.
function S.trustSquare(d, sq)
    local built = d.guess and sq:getModData().KV_size
    if not (built == "S" or built == "M" or built == "L") or built == d.size then return false end
    d.guess = nil
    -- les cases du bord bâties par erreur prennent aussi la vraie taille : après un second arrêt brutal, la première trouvée
    -- ferait croire à un site de la mauvaise taille (S.markStarted)
    for _, op in pairs(planCache and planCache.squares or {}) do
        local q = getCell():getGridSquare(op.x, op.y, planCache.z)
        if q and q:hasModData() and q:getModData().KV_size == d.size then q:getModData().KV_size = built end
    end
    d.size, d.zombies, d.postZombies = built, Site.zombieCount(built), (built == "L") and Site.postZombieCount() or 0
    log("site already in the world with size " .. built .. ", this size is kept")
    local p = S.plan()
    if p then d.x, d.y, d.z = p.x, p.y, p.z end
    return true
end

-- L'endroit pour la carte : { id, x, y, z } (centre du site), ou nil s'il n'y a pas de site (option coupée avant la
-- construction). Un site commencé reste sur la carte même si l'option est coupée ensuite.
function S.info()
    local d = data()
    if not d.started then
        if not Site.enabled() then return nil end
        d = S.choose()
    end
    if d.spot == nil then return nil end
    local p = S.plan()
    if p then return { id = d.spot, x = p.x, y = p.y, z = p.z } end
    return { id = d.spot, x = d.x, y = d.y, z = d.z or 0 }
end

-- Multijoueur : envoie l'endroit à ce joueur seul ; son jeu marque la carte (KV_SiteClient.lua). Sans site, le joueur
-- reçoit « siteNone » (son personnage dit que le rapport ne mène nulle part).
function S.sendReveal(player)
    local info = S.info()
    if not info then
        sendServerCommand(player, Site.MODULE, "siteNone", { onlineID = player:getOnlineID() })
        return false
    end
    info.onlineID = player:getOnlineID()
    sendServerCommand(player, Site.MODULE, "siteReveal", info)
    return true
end

---------------------------------------------------------------------------------------------------
-- 2. Une case.

-- Ce qu'on enlève : arbres, buissons, herbes hautes, plantes, rochers (la carte et la génération du monde B42 en
-- posent : media/lua/server/WorldGen/features). SOFT : herbe rase, fondus d'herbe, feuilles mortes : laissés, sauf
-- sur une case dont le sol change (l'herbe se dessinerait par-dessus la terre ou le brûlé). Tout le reste bloque la
-- case : on n'y pose rien et son sol ne change pas (ce qu'un joueur a construit ou posé, ses cultures
-- vegetation_farming_*, son jardin vegetation_gardening_*, ses plantes en pot, séchoirs, foin, haies).
local REMOVE = { "vegetation_foliage", "vegetation_groundcover", "vegetation_trees", "jumbo_tree", "e_", "f_bushes",
                 "d_plants", "d_generic", "boulders", "crafting_ore" }
local SOFT = { "blends_natural", "blends_grassoverlays", "d_floorleaves" }
local KEEP = { "floors_burnt" }

local function startsWithAny(name, list)
    for _, p in ipairs(list) do
        if string.sub(name, 1, #p) == p then return true end
    end
    return false
end

-- Ce qui traîne sur une case sans l'occuper (0.7.2) : un objet au sol, des traces d'animaux, du verre cassé. Le jeu les
-- range dans la même liste que les murs : un casque ou un mégot tenait la place du convoi pour toujours.
local LOOSE = { "IsoWorldInventoryObject", "IsoAnimalTrack", "IsoBrokenGlass" }

-- "remove", "keep" ou "block"
local function kindOf(obj, changingFloor)
    if instanceof(obj, "IsoTree") then return "remove" end
    for _, class in ipairs(LOOSE) do
        if instanceof(obj, class) then return "keep" end
    end
    if obj:hasModData() and obj:getModData().KV_site then return "keep" end   -- un objet du site (soucoupe, ...)
    local sprite = obj:getSprite()
    local name = sprite and sprite:getName()
    if not name then return "block" end
    if startsWithAny(name, SOFT) then return changingFloor and "remove" or "keep" end
    if startsWithAny(name, KEEP) then return "keep" end
    if startsWithAny(name, REMOVE) then return "remove" end
    return "block"
end

-- Enlève la végétation de la case (le sol reste). Retourne vrai si la case est libre ensuite.
local function clearSquare(sq, changingFloor)
    local floor = sq:getFloor()
    local objects = sq:getObjects()
    local free = true
    for i = objects:size() - 1, 0, -1 do
        local obj = objects:get(i)
        if obj ~= floor then
            local kind = kindOf(obj, changingFloor)
            if kind == "remove" then
                sq:transmitRemoveItemFromSquare(obj)
            elseif kind == "block" then
                free = false
            end
        end
    end
    return free
end
S.clearSquare = clearSquare

-- Le sol de la case : sprite (terre, argile) et fondus (brûlé, mottes, suie, grille de l'aire), puis l'herbe : f.grass
-- donne des décalages (+1..+4 demi-cases, +8..+15 bandes) dans le bloc d'herbe du sol d'origine (16, 32 ou 48), que le
-- plan ne connaît pas ; rien si la case n'était pas de l'herbe. Seul un sol naturel change.
local function setFloor(floor, f)
    local spr = floor:getSprite()
    local name = spr and spr:getName()
    if not name or string.sub(name, 1, 18) ~= "blends_natural_01_" then return false end
    local n = tonumber(string.sub(name, 19))
    local grassBase = nil
    if n and n >= 16 and n <= 63 then grassBase = math.floor(n / 16) * 16 end
    if f.base then
        local s = getSprite(f.base)
        if not s then return false end
        floor:setSprite(s)
        floor:RemoveAttachedAnims()
    end
    for _, o in ipairs(f.overlays) do
        local s = getSprite(o)
        if s then floor:AttachExistingAnim(s, 0, 0, false, 0, false, 0.0) end
    end
    if f.base and grassBase then
        for _, off in ipairs(f.grass) do
            local s = getSprite("blends_natural_01_" .. (grassBase + off))
            if s then floor:AttachExistingAnim(s, 0, 0, false, 0, false, 0.0) end
        end
    end
    floor:transmitUpdatedSpriteToClients()
    return true
end

-- Conteneurs d'une tuile qui en a (caisse, tente, abri en bâche, comptoir) : créés, marqués « fouillés » (le jeu n'y
-- met rien au hasard : sinon, au premier regard, il remplit un conteneur non fouillé avec sa liste de butin).
local function containers(obj, kind)
    obj:createContainersFromSpriteProperties()
    local list = {}
    for i = 0, obj:getContainerCount() - 1 do
        local c = obj:getContainerByIndex(i)
        c:setExplored(true)
        if kind then c:setType(kind) end
        table.insert(list, c)
    end
    return list
end

local function addItems(container, fullType, count)
    for _ = 1, count or 1 do
        container:AddItem(fullType)
    end
end

-- Les objets de l'histoire (KV_Lore.lua) : KnoxVisitor.SITE_LORE_ITEMS = { "Module.Type", { type, count, where } }
local function loreItems()
    local list = KV.SITE_LORE_ITEMS
    local out = {}
    if type(list) ~= "table" then return out end
    for _, e in ipairs(list) do
        if type(e) == "string" then
            table.insert(out, { type = e, count = 1, where = "k7" })
        elseif type(e) == "table" and type(e.type or e[1]) == "string" then
            table.insert(out, { type = e.type or e[1], count = tonumber(e.count) or 1, where = e.where or "k7" })
        end
    end
    return out
end

local function addLore(container, where)
    if not container then return 0 end
    local n = 0
    for _, e in ipairs(loreItems()) do
        if e.where == where then
            if getScriptManager():FindItem(e.type) then
                addItems(container, e.type, e.count)
                n = n + e.count
            else
                log("lore item not found: " .. tostring(e.type))
            end
        end
    end
    return n
end

-- Caisses de l'armée (hors K-7) : matériel de caserne, trois lots. 0.5.10 : le camp de la zone Juliette est une
-- position militaire tenue par 40 à 180 soldats : les caisses donnent maintenant ce qu'un camp laisse derrière lui —
-- fusils et munitions, pistolet et chargeur, gilet pare-balles, casque, tenue de combat complète, sac ALICE. Noms
-- d'objets vérifiés dans les scripts du jeu (42.22.2) ; rien d'inventé.
-- 0.5.11 : 556Bullets et Bullets9mm sont des cartouches à l'unité (0,035 et 0,02 kg), pas des boîtes, et le fusil
-- (MagazineType Base.556Clip) n'avait pas de chargeur : une boîte de 5,56 et un chargeur M16 avec le fusil, la boîte
-- de 9 mm passe avec le pistolet ; veste de camouflage verte, comme le pantalon (la désert jurait avec lui).
S.CRATE_LOOT = {
    crate1 = { { "Base.AssaultRifle", 1 }, { "Base.556Clip", 1 }, { "Base.556Box", 1 },
               { "Base.Hat_GasMask", 1 }, { "Base.GasmaskFilter", 2 }, { "Base.Bandage", 3 } },
    crate2 = { { "Base.Pistol", 1 }, { "Base.9mmClip", 1 }, { "Base.Bullets9mmBox", 1 }, { "Base.Vest_BulletArmy", 1 },
               { "Base.Bag_ALICEpack_Army", 1 }, { "Base.Rope", 1 }, { "Base.BarbedWire", 2 },
               { "Base.DuctTape", 1 }, { "Base.Battery", 2 } },
    crate3 = { { "Base.Hat_Army", 1 }, { "Base.Jacket_ArmyCamoGreen", 1 }, { "Base.Trousers_CamoGreen", 1 },
               { "Base.Shoes_ArmyBoots", 1 }, { "Base.WaterBottle", 2 }, { "Base.CannedCorn", 2 },
               { "Base.HandTorch", 1 } },
    -- casiers du poste : la tenue de rechange du soldat
    locker = { { "Base.Bandage", 2 }, { "Base.WaterBottle", 1 }, { "Base.Hat_Army", 1 },
               { "Base.Vest_BulletArmy", 1 } },
    -- tente médicale du site (S, M, L) : un peu de matériel de premiers soins, en plus des papiers « tent » de
    -- l'histoire (noms vérifiés dans media/scripts/generated/items : normal.txt, drainable.txt, clothing.txt)
    tent_medical = { { "Base.Bandage", 2 }, { "Base.AlcoholWipes", 1 }, { "Base.SutureNeedle", 1 }, { "Base.Gloves_Surgical", 1 } },
    -- caisse J-07 de la salle radio du poste d'écoute (taille L) ; 0.5.0 : plus le cahier de l'opérateur radio
    -- (KnoxVisitor.SITE_LORE_ITEMS, where = "J07", KV_Lore.lua)
    J07 = { { "KnoxVisitor.ArmyMemo", 1 }, { "Base.Battery", 2 }, { "Base.HandTorch", 1 } },
}

-- Mods amis : si l'un d'eux est actif (son objet existe dans les scripts), la caisse K-7 donne en plus quelques
-- cellules pour son arme (noms vérifiés dans les mods eux-mêmes) :
--   - Retro Ray Gun (le pistolet rouge, la copie humaine) : RetroRayGun.EnergyCell ;
--   - Ray Saber (ex Plasma Saber, le sabre copié ; le mod change de nom mais garde son module) : PlasmaSaber.SaberCell ;
--   - Ray Generator (id RayGenerator, la copie humaine du Coeur) : RayGenerator.RayCell.
-- Contrôle doux : rien n'est donné si l'objet n'existe pas (mod absent) ; si le mod est actif sans l'objet, une ligne
-- dans le journal.
S.FRIEND_CELLS = {
    { types = { "RetroRayGun.EnergyCell" }, min = 3, extra = 3, mod = "RetroRayGun" },
    { types = { "PlasmaSaber.SaberCell" }, min = 1, extra = 2, mod = "PlasmaSaber" },
    { types = { "RayGenerator.RayCell" }, min = 1, extra = 2, mod = "RayGenerator" },
}

-- Le mod est-il actif (getActivatedMods, liste des identifiants : ISPauseModListUI.lua) ?
local function modActive(id)
    if not id or type(getActivatedMods) ~= "function" then return false end
    local ok, list = pcall(getActivatedMods)
    if not ok or not list then return false end
    for i = 0, list:size() - 1 do
        if list:get(i) == id then return true end
    end
    return false
end

function S.addFriendCells(container)
    local sm = getScriptManager()
    for _, f in ipairs(S.FRIEND_CELLS) do
        local found = false
        for _, t in ipairs(f.types) do
            if sm:FindItem(t) then
                addItems(container, t, f.min + ZombRand(f.extra))
                found = true
                break
            end
        end
        if not found and modActive(f.mod) then
            log("friend mod " .. tostring(f.mod) .. " active, but no cell item found (" .. table.concat(f.types, ", ") .. ")")
        end
    end
end

-- Butin en plus de la caisse K-7 (KnoxVisitor.Site.addExtraLoot : un autre fichier ou un autre mod remplit la
-- caisse ; prévu pour le « coeur du Visiteur »). Chaque fonction est appelée une fois, quand la caisse est posée.
function S.extraLoot(container, info)
    local n = 0
    for _, fn in ipairs(Site.EXTRA_LOOT or {}) do
        local ok, err = pcall(fn, container, info)
        if ok then n = n + 1 else log("extra loot error: " .. tostring(err)) end
    end
    return n
end

-- Compteurs de la session (journal, banc).
S.stats = { squares = 0, blocked = 0, placed = 0, items = 0, zombies = 0, floors = 0, removed = 0 }

-- Pose une tuile du jeu sur la case et l'envoie aux joueurs.
local function place(sq, def)
    local obj = IsoObject.new(sq, def.sprite, "KnoxVisitor")
    obj:getModData().KV_site = true      -- reconnu après un arrêt brutal (unités)
    local list = containers(obj, def.k7 and Site.K7_TYPE or nil)    -- conteneurs remplis AVANT l'envoi aux joueurs
    local c = list[1]
    if c then
        if def.fill and S.CRATE_LOOT[def.fill] then
            for _, e in ipairs(S.CRATE_LOOT[def.fill]) do
                if getScriptManager():FindItem(e[1]) then addItems(c, e[1], e[2]) end
            end
        end
        if def.fill == "tent_medical" then addLore(c, "tent") end
        if def.fill == "J07" then addLore(c, "J07") end     -- 0.5.0 : le cahier de l'opérateur radio
    end
    if def.k7 then
        obj:getModData().KV_K7 = true
        if c then
            addLore(c, "k7")
            S.addFriendCells(c)
            S.extraLoot(c, def.info or {})
        end
    end
    sq:AddTileObject(obj)
    obj:transmitCompleteItemToClients()
    if def.surface then
        obj:addItemToObjectSurface(def.surface)
        S.stats.items = S.stats.items + 1
    end
    S.stats.placed = S.stats.placed + 1
    return obj
end

-- Objet posé au sol (bûches, débris) ; envoyé aux joueurs par le jeu.
local function ground(sq, fullType)
    local item = instanceItem(fullType)
    if not item then return nil end
    KV.layDown(sq, item, ZombRand(20, 80) / 100, ZombRand(20, 80) / 100)
    S.stats.items = S.stats.items + 1
    return item
end

-- 0.6.1 : un récipient du jeu posé au sol avec 0 à « max » litres d'un liquide, tirés ici (le jerrycan du point de
-- carburant : KV_SitePlan.lua, P.JERRYCAN). Le jeu crée Base.JerryCan plein (FluidContainer, Petrol 1.0 de 20 L) : il est
-- vidé, puis rempli, avant d'être posé ; AddWorldInventoryItem l'envoie ensuite aux joueurs avec son contenu. Une fois
-- au sol, item:getFluidContainer() rend nil : c'est l'objet du sol (IsoWorldInventoryObject:getFluidContainer) qui tient
-- le liquide, et le joueur qui ramasse le jerrycan le retrouve (banc du 17/12/2026, serveur dédié : 2,4 L au sol sur le
-- serveur et chez les joueurs, 2,4 L d'essence dans l'inventaire de bob après ISGrabItemAction).
function S.groundFluid(sq, fullType, fluid, max)
    local item = instanceItem(fullType)
    if not item then return nil end
    local fc = item:getFluidContainer()
    local litres = 0
    if fc then
        fc:Empty()
        litres = ZombRand(0, math.floor(max * 10) + 1) / 10
        if litres > 0 then fc:addFluid(fluid, litres) end
    end
    KV.layDown(sq, item, ZombRand(20, 80) / 100, ZombRand(20, 80) / 100)
    S.stats.items = S.stats.items + 1
    log("jerrycan at " .. sq:getX() .. "," .. sq:getY() .. ": " .. fullType .. ", " .. litres .. " l of " .. fluid)
    return item
end

S.erosionBatch = {}

-- 0.6.0 : une épave du jeu (scripts *Burnt / *Smashed*, dossier burntAndSmashedVehicles) sur le passage ou sur la
-- place du convoi est enlevée (BaseVehicle:permanentlyRemove) ; un véhicule intact (peut-être celui d'un joueur)
-- reste, noté une seule fois dans le journal (S.wayNoted : un véhicule couvre plusieurs cases, et chaque case de
-- sortie est vue deux fois, à sa construction puis avant la pose du convoi ; banc du 14/12/2026 : 36 lignes pour une
-- seule voiture). Les épaves naissent au hasard au chargement : chaque monde a les siennes.
S.wayNoted = {}
function S.clearWreck(sq)
    local v = sq:getVehicleContainer()
    if v == nil or v:getModData().KV_site then return false end
    local name = v:getScriptName() or ""
    if name:find("Burnt", 1, true) or name:find("Smashed", 1, true) then
        log("exit: wreck " .. name .. " removed at " .. sq:getX() .. "," .. sq:getY())
        v:permanentlyRemove()
        return true
    end
    if not S.wayNoted[v] then
        S.wayNoted[v] = true
        log("exit: vehicle " .. name .. " left on the convoy's way at " .. sq:getX() .. "," .. sq:getY())
    end
    return false
end

-- 0.6.6 (choix B du joueur, 19/12/2026) : les tas de caisses au bord du cratère (KV_SiteLayouts.lua, pile = true), avec
-- le lot complet des autres caisses du site. Un site neuf les pose avec ses cases (S.processSquare) et marque chaque case
-- d'un tas (KV_pile). Une case construite par une version d'avant (marque KV_sq : jamais reconstruite) reçoit sa caisse
-- une fois, à son chargement, si elle est restée vide : son sol, des objets posés par terre, des objets du site qui ne
-- bloquent pas (bords, herbe) ; pas si un joueur y a construit ou posé quelque chose, ni sous un véhicule. Marquée dans
-- les deux cas : une caisse prise par un joueur ne revient pas, une case occupée reste comme elle est.
S.PILE_MARK = "KV_pile"
local function pileDefs(op)
    local list
    for _, def in ipairs(op and op.objs or {}) do
        if def.pile then
            list = list or {}
            table.insert(list, def)
        end
    end
    return list
end

function S.pileSquareFree(sq)
    if not sq:isFree(false) or sq:getVehicleContainer() ~= nil then return false end
    local floor = sq:getFloor()
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local obj = objects:get(i)
        if obj ~= floor and kindOf(obj, false) ~= "keep" then return false end
    end
    return true
end

-- Retourne le nombre de caisses posées (0 : rien à faire, déjà fait ou case occupée).
function S.addPileLate(sq, op)
    local defs = pileDefs(op)
    if defs == nil then return 0 end
    local md = sq:getModData()
    if md[S.PILE_MARK] or md.KV_sq ~= 1 then return 0 end
    md[S.PILE_MARK] = true
    if not S.pileSquareFree(sq) then
        log("square " .. sq:getX() .. "," .. sq:getY() .. " of a crate pile is taken, left as it is")
        return 0
    end
    for _, def in ipairs(defs) do place(sq, def) end
    log(#defs .. " pile crate(s) added at " .. sq:getX() .. "," .. sq:getY() .. " (square built before 0.6.6)")
    return #defs
end

-- Case ajoutée au plan par une mise à jour, sur un site déjà fini (0.7.2). Le plan de la taille L a changé en 0.6.0 (sortie
-- du convoi, barrage de l'autre côté) : un site d'avant en recevait un bout de second barrage et quelques zombies, et la
-- nouvelle sortie enlevait les épaves. Reconnue ainsi : site commencé avant la 0.7.2 (pas de d.rev), son convoi posé, et
-- d'autres cases de son bloc déjà construites avant cette session. Un bloc jamais vu reste construit comme avant : le site
-- a pu n'être aperçu que de loin. Regardé une fois par bloc et par session, avant d'y construire la première case.
S.REV = 1
S.lateBlocks = {}
function S.lateSquare(d, sq)
    if d.rev ~= nil or not d.units.convoy or planCache == nil then return false end
    local bk = math.floor(sq:getX() / 8) .. "," .. math.floor(sq:getY() / 8)
    if S.lateBlocks[bk] == nil then
        S.lateBlocks[bk] = false
        for _, k in ipairs(planCache.blocks[bk] or {}) do
            local op = planCache.squares[k]
            local q = getCell():getGridSquare(op.x, op.y, planCache.z)
            if q and q:hasModData() and q:getModData().KV_sq then
                S.lateBlocks[bk] = true
                break
            end
        end
    end
    return S.lateBlocks[bk]
end

-- La même question pour un véhicule du barrage : toutes ses cases étaient là avant cette session.
function S.lateUnit(d, squares)
    for _, sq in ipairs(squares) do
        if not S.lateSquare(d, sq) then return false end
    end
    return true
end

-- Construit une case du plan. Retourne vrai si la case a été traitée maintenant (faux : déjà faite).
function S.processSquare(sq, op)
    local d = data()
    if sq:hasModData() and sq:getModData().KV_sq then
        local old = planCache
        if not d.started then S.markStarted(d, true, sq) else S.trustSquare(d, sq) end
        if planCache ~= old then op = planCache and planCache.squares[sq:getX() .. "," .. sq:getY()] end   -- 0.7.2 : autre taille
        if op then S.addPileLate(sq, op) end
        return false
    end
    local before = planCache
    S.markStarted(d)
    -- 0.4.0 : le plan peut changer au début du site (options figées, barrage d'un site d'avant la 0.4.0 reconnu après
    -- un arrêt brutal) : la case suit le nouveau plan (et n'est pas construite si elle n'y est plus)
    if planCache ~= before then
        op = planCache and planCache.squares[sq:getX() .. "," .. sq:getY()]
        if op == nil then return false end
    end
    local late = S.lateSquare(d, sq)          -- avant la marque KV_sq de cette case
    local md = sq:getModData()
    md.KV_size = d.size                       -- 0.7.2 : la taille construite, après un arrêt brutal (S.markStarted)
    if d.roadblock then md.KV_rb = true end   -- 0.4.0 : case d'un site commencé avec le barrage (S.markStarted)
    if pileDefs(op) then md[S.PILE_MARK] = true end   -- 0.6.6 : la caisse du tas vient avec la case (S.addPileLate)
    S.stats.squares = S.stats.squares + 1
    local floor = sq:getFloor()
    if floor == nil or not sq:isOutside() then
        md.KV_sq = 2
        S.stats.blocked = S.stats.blocked + 1
        return true
    end
    md.KV_sq = 1
    -- 0.1.3 : case de la guérite ou du mirador construite avec eux (KV_SiteBuildings.lua) ; leur toit et leurs étages
    -- ne se posent que si toutes leurs cases l'ont (pas sur une case construite par une version d'avant)
    if op.bld then md.KV_bsq = true end
    local changing = op.floor ~= nil and op.floor.base ~= nil
    local free = clearSquare(sq, changing)
    if op.exit and not late then S.clearWreck(sq) end
    if op.floor and free and setFloor(floor, op.floor) then S.stats.floors = S.stats.floors + 1 end
    sq:disableErosion()
    table.insert(S.erosionBatch, sq:getX())
    table.insert(S.erosionBatch, sq:getY())
    if not free then
        md.KV_sq = 2
        S.stats.blocked = S.stats.blocked + 1
        return true
    end
    -- 0.4.0 : les morceaux du barrage de police (def.rb, z.rb) seulement sur un sol naturel de la carte
    local rbOk = not op.rb or (not late and S.roadblockGround(sq))
    if op.objs then
        -- trois passes : les bords (clôtures, murets, murs), puis les objets, puis les panneaux accrochés aux bords :
        -- l'ordre des tuiles d'une case de la carte du jeu (Louisville, 12504,4238 : grillage puis gabion)
        for pass = 1, 3 do
            for _, def in ipairs(op.objs) do
                local which = (def.edge and 1) or (def.sign and 3) or 2
                if which == pass then
                    if rbOk or not def.rb then place(sq, def) else S.roadblockSkipped(def.sprite, sq) end
                end
            end
        end
    end
    if op.saucer and KV.Saucer and type(KV.Saucer.placeOne) == "function" then
        for _, g in ipairs(op.saucer) do
            local ok, n = pcall(KV.Saucer.placeOne, g[1], g[2], g[3], sq:getZ(), g[4], sq:getX(), sq:getY())
            if ok and n then S.stats.saucer = (S.stats.saucer or 0) + n
            elseif not ok then log("saucer piece error: " .. tostring(n)) end
        end
    end
    if op.props and KV.Props and type(KV.Props.placeOne) == "function" then
        for _, g in ipairs(op.props) do
            local ok, n = pcall(KV.Props.placeOne, g[1], g[2], g[3], sq:getZ(), g[4], sq:getX(), sq:getY())
            if ok and n then S.stats.props = (S.stats.props or 0) + n
            elseif not ok then log("prop piece error: " .. tostring(n)) end
        end
    end
    if op.items then
        for _, t in ipairs(op.items) do ground(sq, t) end
    end
    if op.fluids then
        for _, t in ipairs(op.fluids) do S.groundFluid(sq, t[1], t[2], t[3]) end
    end
    if op.zombies and not late then
        for _, z in ipairs(op.zombies) do
            if rbOk or not z.rb then
                local made = KV.Dress.spawn(sq:getX(), sq:getY(), sq:getZ(), z[1], z[2])   -- KV_Dress.lua (0.4.0)
                if made then S.stats.zombies = S.stats.zombies + made:size() end
            else
                S.roadblockSkipped("zombie " .. tostring(z[1]), sq)
            end
        end
    end
    return true
end

-- L'érosion coupée aussi chez les joueurs qui ont déjà ces cases : une commande par lot (x1, y1, x2, y2, ...).
function S.flushErosion()
    if #S.erosionBatch == 0 then return end
    if isServer() then
        sendServerCommand(Site.MODULE, "erosionOff", { z = 0, list = S.erosionBatch })
    end
    S.erosionBatch = {}
end

---------------------------------------------------------------------------------------------------
-- 3. La file des cases à construire.
S.resetQueue()
S.sessionDone = {}
S.ready = false

local function enqueue(k)
    if S.queued[k] then return end
    S.queued[k] = true
    S.qtail = S.qtail + 1
    S.queue[S.qtail] = k
end

-- Une case vient d'être chargée (LoadGridsquare) : si elle est dans le plan, on la construira au prochain tick.
function S.onLoadGridsquare(sq)
    if not S.ready or sq == nil then return end
    local p = planCache
    if p == nil then return end
    if sq:getZ() ~= p.z then return end
    local x, y = sq:getX(), sq:getY()
    local bb = p.bbox
    if x < bb.x0 or x > bb.x1 or y < bb.y0 or y > bb.y1 then return end
    local k = x .. "," .. y
    if p.squares[k] then enqueue(k) end
end

-- Construit au plus PER_TICK cases de la file.
function S.drain(limit)
    if S.queueSize() <= 0 then return 0 end
    local p = S.plan()
    if not p then S.resetQueue(); return 0 end
    local d = data()
    if not d.started and not Site.enabled() then return 0 end
    local cell = getCell()
    local n = 0
    limit = limit or S.PER_TICK
    while S.qhead <= S.qtail and n < limit do
        local k = S.queue[S.qhead]
        S.queue[S.qhead] = nil
        S.qhead = S.qhead + 1
        S.queued[k] = nil
        local op = p.squares[k]
        if op then
            local sq = cell:getGridSquare(op.x, op.y, p.z)
            if sq and S.processSquare(sq, op) then n = n + 1 end
        end
    end
    if S.qhead > S.qtail then S.queue, S.qhead, S.qtail = {}, 1, 0 end   -- file vide : on repart de 1
    S.flushErosion()
    return n
end

-- Balayage : les cases du plan déjà chargées et pas encore construites (chargées avant le tirage, ou mod ajouté à une
-- partie en cours) vont dans la file. Un bloc entièrement construit n'est plus regardé de la session.
function S.sweep()
    local d = data()
    if d.spot == nil or (not d.started and not Site.enabled()) then return 0 end
    local p = S.plan()
    if not p then return 0 end
    local cell = getCell()
    local n = 0
    for bk, keys in pairs(p.blocks) do
        if not S.sessionDone[bk] then
            local all = true
            for _, k in ipairs(keys) do
                local op = p.squares[k]
                local sq = cell:getGridSquare(op.x, op.y, p.z)
                if not sq then
                    all = false
                elseif not (sq:hasModData() and sq:getModData().KV_sq) then
                    all = false
                    enqueue(k)
                    n = n + 1
                elseif not d.started then
                    S.markStarted(d, true, sq)
                end
            end
            if all then S.sessionDone[bk] = true end
        end
    end
    return n
end

---------------------------------------------------------------------------------------------------
-- 4. Ce qui prend plusieurs cases : caisse K-7, camions.

-- Toutes les cases de l'unité sont-elles chargées et construites ?
function S.unitReady(p, unit)
    local cell = getCell()
    for _, k in ipairs(unit.keys) do
        local op = p.squares[k]
        local sq = op and cell:getGridSquare(op.x, op.y, p.z)
        if not sq or not (sq:hasModData() and sq:getModData().KV_sq) then return false end
    end
    return #unit.keys > 0
end

local function unitSquares(p, unit)
    local cell = getCell()
    local out = {}
    for _, k in ipairs(unit.keys) do
        local op = p.squares[k]
        table.insert(out, cell:getGridSquare(op.x, op.y, p.z))
    end
    return out
end

-- Un objet marqué (KV_site, ou la marque demandée) est-il déjà sur une de ces cases ?
local function hasMarked(squares, mark)
    for _, sq in ipairs(squares) do
        local objects = sq:getObjects()
        for i = 0, objects:size() - 1 do
            local obj = objects:get(i)
            if obj:hasModData() and obj:getModData()[mark] then return sq end
        end
    end
    return nil
end

-- 0.7.2 : le convoi, les véhicules et la caisse K-7 peuvent quitter leur place. Après un arrêt brutal qui perd le
-- ModData global (d.units vide) alors que la carte est enregistrée, rien sur place ne disait plus qu'ils avaient été
-- posés : un convoi déjà emmené revenait en double, avec son chargement (hors jeu le 26/12/2026 : 8 véhicules -> 10).
-- Chaque case de l'unité reçoit donc la marque S.UNIT_MARK .. id, enregistrée avec son morceau de carte ; celle de la
-- caisse vaut "crate", pour retrouver sa place. Une seule case marquée suffit : un véhicule est écrit dans la base du
-- jeu dès sa pose, avant la carte. Le toit et les bâtiments ont déjà leur marque (KV_roof, KV_bld).
S.UNIT_MARK = "KV_unit_"
S.MARKED_KINDS = { convoy = true, vehicle = true, k7 = true }
S.unitsMarked = {}     -- unités marquées depuis le début de la session

local function unitMark(squares, unit)
    local found, at = false, nil
    for _, sq in ipairs(squares) do
        local m = sq:hasModData() and sq:getModData()[S.UNIT_MARK .. unit.id] or nil
        if m ~= nil then found = true end
        if m == "crate" then at = sq end
    end
    return found, at
end

function S.markUnit(p, unit, d)
    if not S.MARKED_KINDS[unit.kind] then return end
    for _, sq in ipairs(unitSquares(p, unit)) do
        local crate = unit.kind == "k7" and d.k7 ~= nil and sq:getX() == d.k7.x and sq:getY() == d.k7.y
        local mark = crate and "crate" or true
        if sq:getModData()[S.UNIT_MARK .. unit.id] ~= mark then
            sq:getModData()[S.UNIT_MARK .. unit.id] = mark
            sq:flagForHotSave()      -- à enregistrer au plus tôt (un serveur dédié attend quand même qu'il se décharge)
        end
        -- la caisse d'un site d'avant la 0.7.2 : sa case note tout de suite ce qui a déjà été donné, sans attendre
        -- qu'un joueur passe à côté (caisse déjà enlevée, puis arrêt brutal : tout était redonné)
        if crate then S.mergeGiven(d, nil, sq) end
    end
    S.unitsMarked[unit.id] = true
end

-- Une case de la caisse K-7 ou d'un véhicule (0.7.5) sert-elle maintenant ? Une case bloquée à sa construction
-- (KV_sq = 2 : un objet d'un joueur) est regardée de nouveau à chaque essai : si l'objet est parti, sa végétation est
-- enlevée et elle sert (revue M-7 : sinon la caisse ne serait jamais posée).
local function squareUsable(sq)
    local md = sq:getModData()
    if md.KV_sq == 2 then
        if sq:getFloor() == nil or not sq:isOutside() or not clearSquare(sq, false) then return false end
        md.KV_sq = 1
    end
    return md.KV_sq == 1
end

local function k7SquareFree(sq) return squareUsable(sq) and sq:isFree(false) end

-- Le toit plat de la baraque radio (unité « roof » du plan, KV_SitePlan.lua stepHuts) : une tuile de SOL (solidfloor)
-- posée à z = 1 au-dessus de chaque case intérieure construite (KV_sq = 1), salie de suie, envoyée aux joueurs.
-- Posé une fois toutes les cases de la baraque construites : dessous, les cases ne sont plus « dehors »
-- (IsoCell.checkHaveRoof) et S.processSquare les laisserait vides.
--   - comme le serveur vanilla : case créée si elle manque (ISBuildIsoEntity.lua l. 528-537 : isValidSquare,
--     createNewGridSquare(x, y, z, true), EnsureSurroundNotNull), sol posé par addFloor puis envoyé par
--     transmitCompleteItemToClients (ISWoodenFloor.lua l. 6-8 ; le paquet AddItemToMap emporte les fondus accrochés),
--     voisins recalculés (buildRecipeCode.lua l. 282-299, palier d'escalier : RecalcAllWithNeighbours(true)) ;
--   - chez le joueur, IsoObject.loadFromRemoteBuffer crée les cases du niveau 1 qui manquent (EnsureSurroundNotNull) ;
--     un joueur qui arrive plus tard reçoit le morceau de carte avec son niveau 1 ;
--   - jamais deux fois : marque KV_roof sur la case du bas (enregistrée avec la carte, posée AVANT), et rien sur une
--     case du niveau 1 qui a déjà un sol (celui d'un joueur reste) ;
--   - le jeu B42 cache ce toit quand il passerait devant le joueur (structure « orpheline » : sans bâtiment de la carte,
--     avec un getPlayerBuiltFloor ; FBORenderCutaways$OrphanStructures, IsoCell.GetBuildingsInFrontOfCharacter).
function S.placeRoof(p, unit)
    local cell = getCell()
    local z = unit.z or (p.z + 1)
    local n = 0
    for _, k in ipairs(unit.keys) do
        local op = p.squares[k]
        local below = op and cell:getGridSquare(op.x, op.y, p.z)
        local md = below and below:getModData()
        if md and md.KV_sq == 1 and not md.KV_roof then
            md.KV_roof = true
            local up = cell:getGridSquare(op.x, op.y, z)
            if up == nil and getWorld():isValidSquare(op.x, op.y, z) then up = cell:createNewGridSquare(op.x, op.y, z, true) end
            if up and up:getFloor() == nil then
                up:EnsureSurroundNotNull()
                local roof = up:addFloor(unit.sprite)
                if roof then
                    roof:getModData().KV_site = true
                    for _, g in ipairs(unit.grime and unit.grime[k] or {}) do
                        local s = getSprite(g)
                        if s then roof:AttachExistingAnim(s, 0, 0, false, 0, false, 0.0) end
                    end
                    roof:transmitCompleteItemToClients()
                    up:RecalcAllWithNeighbours(true)
                    n = n + 1
                end
            end
        end
    end
    S.stats.roof = (S.stats.roof or 0) + n
    log("roof " .. tostring(unit.id) .. ": " .. n .. " tiles at z = " .. z)
    return n > 0
end

-- Les cases d'une unité de la guérite ou du mirador (0.1.3) ont-elles été construites avec eux, et libres (KV_sq = 1,
-- marque KV_bsq posée par S.processSquare) ? Sinon (un objet d'un joueur, ou des cases construites par une version
-- d'avant la 0.1.3, avec le nid de sacs à la place de la guérite) : rien, une ligne dans le journal.
function S.builtWithBuildings(p, unit)
    local cell = getCell()
    for _, k in ipairs(unit.keys) do
        local op = p.squares[k]
        local sq = op and cell:getGridSquare(op.x, op.y, p.z)
        local md = sq and sq:getModData()
        if not md or md.KV_sq ~= 1 or not md.KV_bsq then
            log(tostring(unit.id) .. ": square " .. k .. " blocked or built before 0.1.3, not placed")
            return false
        end
    end
    return #unit.keys > 0
end

-- Le mirador (unité « building » du plan, KV_SiteBuildings.lua) : les marches de l'escalier au sol et tous les niveaux du
-- dessus (z = 1 à 3), posés une fois toutes les cases du bloc construites (S.unitReady), dans l'ordre du plan : niveau
-- par niveau, les sols puis les objets.
--   - toutes les cases du bloc doivent être libres et construites avec le mirador (S.builtWithBuildings) ;
--   - une case qui manque est créée comme pour le toit (isValidSquare, createNewGridSquare(x, y, z, true)) ; un sol par
--     addFloor puis transmitCompleteItemToClients (ISWoodenFloor.lua l. 6-8), sauf si la case du dessus a déjà un sol
--     (celui d'un joueur reste) ; un objet ou une marche par place() (IsoObject.new + AddTileObject +
--     transmitCompleteItemToClients, comme tout le site). Une marche est un objet simple, comme celles de la carte
--     (CellLoader.DoTileObjectCreation ne fait une classe à part que pour portes, fenêtres, lampes, radios... :
--     l'escalier passe par IsoObject.getNew) ; son type stairsBW/MW/TW vient de la tuile (IsoWorld.LoadTileDefinitions,
--     IsoSprite.setTileType) et AddTileObject -> RecalcAllWithNeighbours -> RecalcProperties le note dans la case
--     (HasStairs, getStairs) ;
--   - puis la case au-dessus de chaque marche est créée (le joueur passe par elle en montant ; buildRecipeCode.lua
--     l. 301-306 crée celle de la marche du haut) et chaque case touchée est recalculée (RecalcAllWithNeighbours(true),
--     buildRecipeCode.lua l. 297-306) ;
--   - jamais deux fois, même après un arrêt brutal : en plus de d.units[unit.id] (S.processUnits), chaque case reçoit
--     la marque KV_bld quand ses morceaux sont posés, enregistrée avec SA case (le bloc peut couvrir deux morceaux de
--     carte, enregistrés à des moments différents) ; une case qui l'a déjà est sautée. Un joueur qui arrive plus tard
--     reçoit le morceau de carte avec tous ses niveaux (IsoChunk.Save @277-402, de minLevel à maxLevel).
function S.placeBuilding(p, unit)
    if not S.builtWithBuildings(p, unit) then return false end
    local cell = getCell()
    local function square(x, y, z)
        local sq = cell:getGridSquare(x, y, z)
        if sq == nil and getWorld():isValidSquare(x, y, z) then sq = cell:createNewGridSquare(x, y, z, true) end
        return sq
    end
    local state, touched, steps = {}, {}, {}
    local n = 0
    for _, part in ipairs(unit.parts) do
        local k = part.x .. "," .. part.y .. "," .. part.z
        local st = state[k]
        if st == nil then
            local sq = square(part.x, part.y, part.z)
            st = { sq = sq, skip = sq == nil or (sq:hasModData() and sq:getModData().KV_bld == true) }
            state[k] = st
            if not st.skip then touched[#touched + 1] = st end
        end
        if not st.skip then
            local sq = st.sq
            if part.kind == "F" then
                if sq:getFloor() == nil then
                    sq:EnsureSurroundNotNull()
                    local f = sq:addFloor(part.sprite)
                    if f then
                        f:getModData().KV_site = true
                        f:transmitCompleteItemToClients()
                        n = n + 1
                    end
                end
            else
                place(sq, { sprite = part.sprite })
                n = n + 1
                if part.kind == "S" then steps[#steps + 1] = part end
            end
        end
    end
    for _, st in ipairs(touched) do st.sq:getModData().KV_bld = true end
    local recalc = {}
    for _, st in ipairs(touched) do recalc[#recalc + 1] = st.sq end
    for _, s in ipairs(steps) do
        local up = square(s.x, s.y, s.z + 1)
        if up then up:EnsureSurroundNotNull(); recalc[#recalc + 1] = up end
    end
    for _, sq in ipairs(recalc) do sq:RecalcAllWithNeighbours(true) end
    S.stats.building = (S.stats.building or 0) + n
    log("building " .. tostring(unit.id) .. ": " .. n .. " tiles, " .. #steps .. " steps, " .. #touched .. " squares")
    return n > 0
end

-- 0.7.2 : le convoi attend que sa place soit libre. Gardé avec le site (la partie peut être quittée entre-temps) ; chaque
-- raison une seule fois par session dans le journal (sinon une ligne toutes les 10 minutes, tant que la place est prise).
S.convoyNoted = {}
local function convoyWaits(d, why)
    d.convoyWaited = true
    if not S.convoyNoted[why] then
        S.convoyNoted[why] = true
        log("convoy: " .. why .. ": new try every " .. tostring(S.RETRY_MINUTES) .. " minutes")
    end
    return "retry"
end

-- 0.7.3 : ce que chaque nouvel essai redirait (place prise, joueur dessus), une fois par unité et par session dans le
-- journal, comme pour le convoi : avec un jour d'une minute, la même ligne revenait deux fois par seconde
S.unitNoted = {}
local function logOnce(unit, msg)
    local key = tostring(unit.id) .. msg
    if S.unitNoted[key] then return end
    S.unitNoted[key] = true
    log(msg)
end

function S.runUnit(p, unit, d)
    local squares = unitSquares(p, unit)
    if unit.kind == "roof" then
        if unit.bld and not S.builtWithBuildings(p, unit) then return false end   -- toit de la guérite
        return S.placeRoof(p, unit)
    elseif unit.kind == "building" then
        return S.placeBuilding(p, unit)
    elseif unit.kind == "k7" then
        local found = hasMarked(squares, "KV_K7")
        if found then
            d.k7 = { x = found:getX(), y = found:getY(), z = found:getZ() }
            log("K-7 crate already there")
            return false
        end
        -- la marque « crate » seulement : elle est dans le même morceau de carte que la caisse. Une marque simple d'à côté
        -- (ses cases sont parfois à cheval sur deux morceaux) dit que la caisse a été perdue avec le sien : on la repose
        local _, at = unitMark(squares, unit)
        if at ~= nil then
            -- posée avant l'arrêt brutal, puis enlevée : sa place reste celle des objets du Visiteur (S.giveRelic)
            d.k7 = { x = at:getX(), y = at:getY(), z = at:getZ() }
            log("K-7 crate placed before, gone since: not placed again")
            return false
        end
        for _, sq in ipairs(squares) do
            if k7SquareFree(sq) then
                place(sq, { sprite = Plan.K7_SPRITE, k7 = true,
                            info = { spot = p.spot, size = p.size, x = sq:getX(), y = sq:getY(), z = sq:getZ() } })
                d.k7 = { x = sq:getX(), y = sq:getY(), z = sq:getZ() }
                return true
            end
        end
        -- toutes ses cases sont prises (un objet d'un joueur) : nouvel essai plus tard (S.processUnits)
        logOnce(unit, "no free square for the K-7 crate yet: new try every " .. tostring(S.RETRY_MINUTES) .. " minutes")
        return "retry"
    elseif unit.kind == "convoy" then
        if hasMarked(squares, "KV_site") then
            log("convoy already there")
            return false
        end
        if unitMark(squares, unit) then
            log("convoy placed before, gone since: not placed again")
            return false
        end
        -- jamais sur ce qu'un joueur a construit (le mod peut arriver dans une partie en cours). Regardé avant d'enlever les
        -- épaves : un joueur a pu en remorquer une dans sa base
        local waited = d.convoyWaited
        for _, sq in ipairs(squares) do
            if not sq:isOutside() or not clearSquare(sq, false) then
                return convoyWaits(d, "something is built on its place")
            end
        end
        -- 0.6.0 : les épaves du jeu sur la place et sur le passage partent avant la pose (S.clearWreck) ; toutes, avant de
        -- chercher un véhicule intact : une épave cachée derrière lui resterait
        if not waited then
            for _, op in pairs(p.squares) do
                if op.exit then
                    local q = getCell():getGridSquare(op.x, op.y, p.z or 0)
                    if q then S.clearWreck(q) end
                end
            end
            for _, sq in ipairs(squares) do S.clearWreck(sq) end
        end
        -- ni sur la tête d'un joueur ; après une attente, pas non plus sous les yeux de qui vient de libérer la place. Après
        -- les épaves : on ne les enlève qu'au premier essai, et un joueur debout ici les faisait garder pour toujours
        for _, sq in ipairs(squares) do
            if S.playerWithin(sq:getX() + 0.5, sq:getY() + 0.5, waited and S.CONVOY_CLEAR or 1) then
                return convoyWaits(d, "a player is too close")
            end
        end
        for _, sq in ipairs(squares) do
            local there = sq:getVehicleContainer()
            if there and (there:getScriptName() == S.CONVOY.tractor or there:getScriptName() == S.CONVOY.trailer) then
                -- 0.7.2 : le nôtre, d'avant un arrêt brutal (données du site perdues, véhicules gardés). Attendre qu'il
                -- parte en poserait un second, avec son chargement
                log("convoy already there, kept from before a crash")
                return false
            end
            if there then
                -- 0.7.2 : pas pour toujours : le véhicule d'un joueur (mod ajouté à une partie en cours) partira peut-être
                return convoyWaits(d, "a vehicle is already there")
            end
        end
        d.convoyWaited = nil
        local res = S.placeConvoy(unit.fx, unit.fy, unit.z or 0, unit.heading, nil, waited)
        if res == "failed" and S.propsReady() and type(KV.Props.placeFront) == "function" then
            -- repli : les véhicules n'ont pas pu être posés (place non valide) : l'accessoire statique, avec sa moitié B
            local n = KV.Props.placeFront(unit.prop, unit.pfx, unit.pfy, unit.z or 0, unit.heading)
            log("convoy: vehicles not placed, static truck instead (" .. tostring(n) .. " pieces)")
            return (tonumber(n) or 0) > 0
        end
        if res ~= "none" and res ~= "failed" then S.notePlaced(d, unit, S.convoyPlaced[1], S.convoyPlaced[2]) end
        return res ~= "none" and res ~= "failed"
    elseif unit.kind == "vehicle" then
        if unitMark(squares, unit) then
            log("vehicle " .. unit.id .. ": placed before, not placed again")
            return false
        end
        if S.vehiclesOff() then
            logOnce(d, "vehicles turned off in this world (sandbox options): the site's vehicles are not placed")
            return false
        end
        -- 0.7.2 : comme le convoi, jamais sur la tête d'un joueur (mod ajouté à une partie en cours ; journée de jeu très
        -- longue : les véhicules arrivent jusqu'à une minute réelle après les cases). Nouvel essai 10 minutes plus tard
        for _, sq in ipairs(squares) do
            if S.playerWithin(sq:getX() + 0.5, sq:getY() + 0.5, 1) then
                logOnce(unit, "vehicle " .. unit.id .. ": a player is standing there, not placed yet")
                return "retry"
            end
        end
        for _, sq in ipairs(squares) do
            local there = sq:getVehicleContainer()
            if there and there:getScriptName() == unit.script then      -- le nôtre, posé juste avant un arrêt brutal
                log("vehicle " .. unit.id .. ": already there")
                return false
            end
            -- 0.7.5 : la voiture ou le coffre d'un joueur déjà là au premier passage : on attend aussi, comme le convoi.
            -- Jusqu'à la 0.7.4, ce véhicule et son butin étaient abandonnés pour toujours (relecture du 28/12/2026)
            if there then
                logOnce(unit, "vehicle " .. unit.id .. ": another vehicle is on its place, not placed yet")
                return "retry"
            end
            -- 0.7.2 : KV_sq date de la pose du sol ; pendant l'attente, un joueur a pu bâtir ici (comme pour le convoi)
            if not squareUsable(sq) or not sq:isOutside() or not clearSquare(sq, false) then
                logOnce(unit, "vehicle " .. unit.id .. ": something is built on its place, not placed yet")
                return "retry"
            end
            if unit.rb and not S.roadblockGround(sq) then     -- 0.4.0 : véhicule du barrage, jamais sur la route
                S.roadblockSkipped(unit.id, sq)
                return false
            end
        end
        if unit.rb and S.lateUnit(d, squares) then
            log("vehicle " .. unit.id .. ": this site was finished before the roadblock moved, not placed")
            return false
        end
        if not getScriptManager():getVehicle(unit.script) then
            log("vehicle script not found: " .. tostring(unit.script))
            return false
        end
        local center = getCell():getGridSquare(unit.x, unit.y, unit.z or 0)
        local v = addVehicleDebug(unit.script, IsoDirections[unit.dir] or IsoDirections.N, nil, center)
        if v then
            -- 0.6.0 : cap exact pour le barrage (addVehicleDebug ajoute +-0,2 radian au hasard : jusqu'à ~0,5 case de
            -- moins entre la voiture de police et le convoi à A). 0.7.2 : pour tous : de travers, 9 véhicules sur 99
            -- touchaient un objet plein même bien centrés, aucun une fois droits (27 plans, hors jeu)
            if S.HEADINGS[unit.dir] then v:setAngles(0, S.HEADINGS[unit.dir][4], 0) end
            v:getModData().KV_site = true
            S.notePlaced(d, unit, v)
            S.stats.vehicles = (S.stats.vehicles or 0) + 1
        end
        return v ~= nil
    end
    return false
end

-- La caisse K-7 sans case libre (toutes prises par des objets de joueurs), ou le convoi dont un véhicule occupe la place
-- (0.7.2) : nouvel essai toutes les RETRY_MINUTES minutes de jeu (S.unitWait : minutes à attendre par unité, compte de la
-- session), jusqu'à ce que l'unité soit posée.
S.RETRY_MINUTES = 10
S.unitWait = {}
-- d.convoyWaited : la place du convoi a été trouvée occupée (gardé avec le site jusqu'à la pose)
S.CONVOY_CLEAR = 25          -- cases sans joueur autour du convoi qui a attendu

local function waiting(unit)
    local w = S.unitWait[unit.id]
    if w == nil or w <= 0 then return false end
    S.unitWait[unit.id] = w - 1
    return true
end

function S.processUnits()
    local d = data()
    if not d.started then return 0 end
    local p = S.plan()
    if not p then return 0 end
    -- 0.7.2 : un site d'avant sans son convoi n'est pas fini (S.lateSquare) : noté pour de bon avant de rien poser. Sinon le
    -- convoi, posé en premier à l'arrivée du joueur, le faisait passer pour fini, et le barrage restait sans ses véhicules
    if d.rev == nil and not d.units.convoy then d.rev = S.REV end
    local n = 0
    for _, unit in ipairs(p.units) do
        if d.units[unit.id] then
            -- 0.7.2 : marquée au passage d'après sa pose ; celle d'une version d'avant, dès que ses cases sont chargées
            if S.MARKED_KINDS[unit.kind] and not S.unitsMarked[unit.id] and S.unitReady(p, unit) then
                S.markUnit(p, unit, d)
            end
        elseif S.unitReady(p, unit) and not waiting(unit) then
            d.units[unit.id] = true                      -- AVANT : une erreur au milieu ne la reposera pas
            local ok, res = pcall(S.runUnit, p, unit, d)
            if not ok then
                log("unit " .. tostring(unit.id) .. " error: " .. tostring(res))
            elseif res == "retry" then
                d.units[unit.id] = nil                   -- pas posée, rien de posé : on réessaiera
                S.unitWait[unit.id] = S.RETRY_MINUTES - 1
            end
            n = n + 1
        end
    end
    return n
end

-- 4d. Véhicules revenus d'avant un plantage (0.7.2). Le jeu écrit un véhicule neuf dans vehicles.db dès sa création,
-- mais son morceau de carte seulement quand il se décharge (serveur dédié, mesuré le 27/12/2026 : rien d'écrit après
-- 5 minutes sur place). Un plantage pendant la première visite du site perd donc la carte et garde les véhicules : le
-- site se reconstruit, ses véhicules aussi, et ceux d'avant reviennent PAR-DESSUS au rechargement suivant (16 au lieu
-- de 8, empilés deux par deux). Un revenant se reconnaît : un script à nous (KV_…, que le jeu ne pose jamais), sans
-- notre marque KV_site (la base l'a écrit avant elle), à la place d'une unité que nous avons posée depuis (isDouble),
-- ou à cette place, collé à son double marqué. Jamais un véhicule occupé, ni ailleurs que là : un joueur a pu l'emmener,
-- et garer deux des nôtres côte à côte. Reconnu à son seul voisin (site posé par une version d'avant), il est gardé s'il
-- contient quelque chose : ces versions-là les posaient vides, ce sont les affaires d'un joueur.
S.ORPHAN_NEAR = 2        -- cases : les deux se poussent quand ils apparaissent l'un dans l'autre

-- d.placed[unité][script] : numéro de clé (getKeyId) du véhicule posé. Un véhicule sans marque à cette place : un autre
-- numéro, ou posé pendant cette session (S.placedNow : la marque est alors en mémoire), c'est un double ; le même
-- numéro, ou aucun de noté, c'est le nôtre qui a perdu sa marque : il est gardé et la reçoit.
S.placedNow = {}

function S.notePlaced(d, unit, ...)
    S.placedNow[unit.id] = true
    local keys = {}
    for _, v in ipairs({ ... }) do
        local key = v:getKeyId()
        if key ~= nil and key ~= -1 then keys[v:getScriptName()] = key end
    end
    d.placed = d.placed or {}
    d.placed[unit.id] = keys
end

local function isDouble(d, home, v)
    local keys = d.placed and d.placed[home.id]
    local key = type(keys) == "table" and keys[v:getScriptName()] or nil
    if key ~= nil then return key ~= v:getKeyId() end
    return S.placedNow[home.id] == true
end

-- Le chargement que le mod met lui-même dans la remorque (une revenante sans marque l'a reçu à son retour, P.fillOnce de
-- KV_ConvoyCargoPart.lua) ne compte pas : seulement ce qui s'y ajoute.
-- Aussi dans les boîtes de ce chargement : un joueur a pu y ranger ses affaires.
local function onlyOurCargo(cont, cargo)
    local left, inside = {}, {}
    for _, def in ipairs(cargo or S.CONVOY.cargo) do
        left[def[1]] = (left[def[1]] or 0) + def[2]
        inside[def[1]] = def.inside
    end
    local items = cont:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local t = item:getFullType()
        if (left[t] or 0) < 1 then return false end
        left[t] = left[t] - 1
        if instanceof(item, "InventoryContainer") and not onlyOurCargo(item:getItemContainer(), inside[t] or {}) then
            return false
        end
    end
    return true
end

local function holdsItems(v)
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        local cont = part and part:getItemContainer()
        if cont and not cont:isEmpty()
            and not (v:getScriptName() == S.CONVOY.trailer and part:getId() == S.CONVOY.cargoPart and onlyOurCargo(cont)) then
            return true
        end
    end
    return false
end

-- Places de nos véhicules : { [script] = { { id = unité, x, y }, ... } }.
function S.vehicleHomes(p)
    local homes = {}
    local function add(script, id, x, y)
        homes[script] = homes[script] or {}
        table.insert(homes[script], { id = id, x = x, y = y })
    end
    for _, unit in ipairs(p.units) do
        if unit.kind == "vehicle" then
            add(unit.script, unit.id, unit.x, unit.y)
        elseif unit.kind == "convoy" then
            local L = S.convoyLayout(unit.fx, unit.fy, unit.heading)
            if L then
                add(S.CONVOY.tractor, unit.id, L.tractor[1], L.tractor[2])
                add(S.CONVOY.trailer, unit.id, L.trailer[1], L.trailer[2])
            end
        end
    end
    return homes
end

local function occupied(v)
    for i = 0, v:getMaxPassengers() - 1 do
        if v:getCharacter(i) ~= nil then return true end
    end
    return false
end

function S.dropOrphans(p, d)
    local homes = S.vehicleHomes(p)
    local bare, ours = {}, {}
    local it = getCell():getVehicles():iterator()
    while it:hasNext() do
        local v = it:next()
        if homes[v:getScriptName()] then table.insert(v:getModData().KV_site and ours or bare, v) end
    end
    local gone = 0
    for _, v in ipairs(bare) do
        local script, x, y = v:getScriptName(), v:getX(), v:getY()
        local function near(ox, oy) return math.abs(ox - x) <= S.ORPHAN_NEAR and math.abs(oy - y) <= S.ORPHAN_NEAR end
        local double, home = false, false
        for _, h in ipairs(homes[script]) do
            if near(h.x, h.y) then
                home = true
                if isDouble(d, h, v) then double = true end
            end
        end
        if home and not double and not holdsItems(v) then
            for _, o in ipairs(ours) do
                if o:getScriptName() == script and near(o:getX(), o:getY()) then double = true end
            end
        end
        if double and not occupied(v) then
            log(string.format("%s at %.1f,%.1f comes from before a crash, its double was placed since: removed", script, x, y))
            v:permanentlyRemove()
            gone = gone + 1
        elseif home and not double then
            v:getModData().KV_site = true
            table.insert(ours, v)                    -- un deuxième revenant au même endroit est son double
        end
    end
    return gone
end

-- 4c. Le barrage de police (0.4.0, shared/KnoxVisitor/KV_SiteRoadblock.lua).
-- Le site a-t-il le barrage ? Un site pas encore commencé : oui. Commencé : seulement s'il l'a été avec lui (d.roadblock,
-- S.markStarted). Un monde dont le site a commencé avant la 0.4.0 (d.started sans d.roadblock) n'en reçoit PAS, même
-- sur des cases encore jamais construites : un barrage à moitié posé, ou des véhicules et des zombies qui apparaissent
-- au raccord d'une partie en cours (où un joueur a peut-être garé sa voiture ou construit), serait pire que rien.
function S.siteRoadblock(d)
    if not (d and d.started) then return true end
    return d.roadblock == true
end

-- Un morceau du barrage ne se pose que sur un sol naturel de la carte (herbe, terre : blends_natural_01_*, la terre
-- de la piste comprise) : jamais sur la chaussée d'une route (blends_street_*), un trottoir, un plancher, l'eau
-- (blends_natural_02_*), ni une case sans sol.
function S.roadblockGround(sq)
    local floor = sq and sq:getFloor()
    local spr = floor and floor:getSprite()
    local name = spr and spr:getName()
    return type(name) == "string" and string.sub(name, 1, 18) == "blends_natural_01_"
end

-- Un morceau sauté au moment de construire : compté, et noté UNE fois par session dans le journal.
S.rbLogged = false
function S.roadblockSkipped(what, sq)
    S.stats.rbSkipped = (S.stats.rbSkipped or 0) + 1
    if S.rbLogged then return end
    S.rbLogged = true
    log("roadblock: " .. tostring(what) .. " not placed at " .. tostring(sq and sq:getX()) .. "," .. tostring(sq and sq:getY()) ..
        " (not natural ground: road, sidewalk, floor or water); other skipped pieces are not logged")
end

-- Une ligne par plan : où est le barrage, combien de morceaux, ceux qui ne tiennent pas (raccord à l'étroit).
function S.logRoadblock(p)
    local rb = p and p.roadblock
    if not rb then return end
    log(string.format("roadblock at %s,%s (track toward %s): %d pieces%s", tostring(rb.x), tostring(rb.y), tostring(rb.toward),
        rb.placed, (#rb.skipped > 0) and (", skipped: " .. table.concat(rb.skipped, "; ")) or ""))
end

-- Le convoi du poste : le camion à remorque qui emportait la moitié B de la soucoupe (docs/convoi.md). Mode, dans
-- l'ordre :
--   1. "vehicles" (0.2.0) : nos véhicules conduisibles, si leurs scripts existent (media/scripts/KnoxVisitor/
--      KV_Convoy.txt) : le tracteur (Base.KV_ArmyTractor) et la remorque (Base.KV_ArmyLowboyTrailer, la moitié B est
--      dans son maillage) ; 0.6.0 : M1070A0 et M1000 refaits d'après photos (M-994 et M-377 jusqu'à la 0.5), posés par le serveur (addVehicleDebug), sans
--      clé (neverSpawnKey dans leurs scripts : on démarre aux fils) et attelés par le serveur. Unité « convoy » du plan :
--      S.placeConvoy(fx, fy, z, heading) ;
--   2. "props" : l'accessoire 3D statique « truckV1 » du lot « soucoupe » (KnoxVisitor.Props, KV_Props.lua : rot 0 =
--      l'avant regarde le sud), posé case par case par S.processSquare (op.props, Props.placeOne) ; pas d'unité.
--      C'est le repli quand les scripts des véhicules manquent, le camion des mondes commencés en 0.1.0, et celui des
--      sites commencés dans un monde sans véhicules (0.7.3, S.newConvoyMode) ;
--   3. "none".
-- Le mode est figé au début du site (d.convoy, S.markStarted) : un monde commencé en 0.1.0 (d.started sans
-- d.convoy) garde son camion statique, pour ne jamais mettre les véhicules sur un camion déjà posé, ni laisser un
-- camion statique à moitié construit.
S.CONVOY = {
    tractor = "Base.KV_ArmyTractor",
    trailer = "Base.KV_ArmyLowboyTrailer",      -- « Trailer » dans le nom : vraie remorque (rotule, roule libre)
    prop = "truckV1",                           -- l'accessoire statique de la 0.1.0 (repli)
    gap = 9,              -- cases entre l'origine du tracteur et celle de la remorque : sellette z -2,05 + pivot z +6,95
                          -- (0.6.0, M1070 + M1000 ; 5 jusqu'à la 0.5)
    front = 4.341,        -- de l'origine du tracteur à son avant (pare-chocs), en cases (3,34 jusqu'à la 0.5 ; 4,545
                          -- avant les cotes du M1070A0 du 14/12/2026 : math.ceil donne toujours 5, même place)
    width = 2.60,         -- largeur du tracteur (extents x de KV_Convoy.txt), pour la place devant lui (S.refitOldConvoy)
    refitAlign = 0.985,   -- convoi d'avant la 0.6.0 : tracteur et remorque alignés à 10 degrés près (cosinus)
    refitMin = 2.5,       -- 0.7.5 : et sellette au moins 2,5 cases derrière le pivot. Un vieux convoi : 4. Un convoi neuf
                          -- dételé, tracteur reculé jusqu'à buter sous le col de cygne : 1,84 au plus (boîtes physics)
    hitch = "trailer",    -- attache du tracteur (sellette) et de la remorque (pivot)
    fuel = { 10, 25 },    -- essence du tracteur, en % du réservoir
    battery = { 55, 80 }, -- charge de la batterie, en %
    condition = { 55, 80 }, -- état des pièces, en %
    -- rouille, en % (0.6.0 : 5 à 15 au lieu de 20 à 40, gardé par le joueur le 16/12/2026 ; depuis la 2e couche
    -- d'uv des caisses, Veh_Rust du jeu tombe sur les bas de flancs et les arêtes, plus sur la moitié B ni le chargement)
    rust = { 5, 15 },
    -- 0.6.0 : les trois peintures (choix du joueur du 14/12/2026). Rang - 1 = index de skin (0, 1, 2) dans
    -- KV_Convoy.txt, même ordre pour les deux véhicules ; 0 = la texture d'avant (convois déjà posés).
    liveries = { "otan", "vert", "sable" },
    -- 0.6.0 : le chargement, de vrais objets du jeu dans le coffre de la remorque (part TrailerTrunk de KV_Convoy.txt,
    -- capacité 100 ; 200 depuis la 0.6.1, ouvert seulement rampes baissées, KV_ConvoyRamps.lua) : { type, nombre, inside = { { type, nombre } } pour remplir un sac ou une boîte }. Poids environ
    -- 46 : générateur 40, deux boîtes de munitions 2 x (1 + 0,6), mallette 1 + clé 1 + tournevis 0,5.
    cargoPart = "TrailerTrunk",
    -- ModData de la remorque : chargement mis (à la pose, ou une fois au premier chargement d'un convoi posé avant la
    -- 0.6.0 : shared/KnoxVisitor/KV_ConvoyCargoPart.lua, même nom que P.MARK)
    cargoMark = "KV_cargo",
    cargo = {
        { "Base.Generator", 1 },
        { "Base.Bag_AmmoBox_308", 2, inside = { { "Base.308Box", 1 } } },
        { "Base.Bag_ProtectiveCaseMilitary_Tools", 1, inside = { { "Base.Wrench", 1 }, { "Base.Screwdriver", 1 } } },
    },
    generatorFuel = { 0, 3 },   -- carburant du générateur (le jeu : 10 au plus, IsoGenerator.MaximumGeneratorFuel)
}
-- Sens de marche -> { dx, dy, direction donnée à addVehicleDebug, angle exact pour setAngles (degrés) }.
-- addVehicleDebug tourne le véhicule de IsoDirections.toAngle() + pi, plus un écart au hasard de +-0,2 radian
-- (LuaManager.GlobalObject.addVehicleDebug @60-127 ; toAngle = rang x 2 pi / 8 : N 0, W pi/2, S pi, E 3 pi/2,
-- IsoDirections.<clinit>) ; un angle de lacet de 0 met l'avant (+Z du véhicule) vers le sud (+y du monde).
S.HEADINGS = { N = { 0, -1, "N", 180 }, E = { 1, 0, "E", 90 }, S = { 0, 1, "S", 0 }, W = { -1, 0, "W", 270 } }

function S.propsReady()
    local P = KV.Props
    return P ~= nil and type(P.placeOne) == "function" and type(P.footprint) == "function" and type(P.rotFor) == "function"
        and type(P.frontOffset) == "function" and (type(P.exists) ~= "function" or P.exists(S.CONVOY.prop))
end

-- Ce que ce jeu sait poser maintenant.
function S.convoyMode()
    local ok, v = pcall(function()
        local sm = getScriptManager()
        return sm:getVehicle(S.CONVOY.tractor) and sm:getVehicle(S.CONVOY.trailer)
    end)
    if ok and v then return "vehicles" end
    if S.propsReady() then return "props" end
    return "none"
end

-- 0.7.3 : un monde réglé sans véhicules l'est aussi pour le mod : option du jeu « Véhicules » coupée, ou « Taux d'apparition
-- des véhicules » sur « Aucun » (1). Le jeu ne les lit que pour les siens (IsoChunk.AddVehicles) ; addVehicleDebug n'en tient
-- pas compte.
function S.vehiclesOff()
    return SandboxVars ~= nil and (SandboxVars.EnableVehicles == false or SandboxVars.CarSpawnRate == 1)
end

-- Le convoi d'un site qui commence : dans un monde sans véhicules, le camion fixe (la moitié B de la soucoupe reste à voir).
function S.newConvoyMode()
    if S.vehiclesOff() then return S.propsReady() and "props" or "none" end
    return S.convoyMode()
end

-- Le mode du site : celui du début, figé (voir plus haut).
function S.siteConvoyMode(d)
    if not (d and d.started) then return S.newConvoyMode() end
    local now = S.convoyMode()
    local frozen = d.convoy or "props"           -- commencé avant la 0.2.0 : le camion statique
    if frozen == "vehicles" then return now end   -- scripts perdus : le repli
    if frozen == "props" then return S.propsReady() and "props" or "none" end
    return "none"
end

-- Où poser les deux véhicules pour que l'avant du tracteur soit au plus au point (fx, fy) (un coin de case), en
-- marchant vers heading : les deux origines sur des coins de case (addVehicleDebug pose au coin nord-ouest de la case,
-- @130-159), à S.CONVOY.gap cases l'une de l'autre : la sellette et le pivot tombent au même point.
function S.convoyLayout(fx, fy, heading, gap)
    local h = S.HEADINGS[heading]
    if not h or type(fx) ~= "number" or type(fy) ~= "number" then return nil end
    fx, fy = math.floor(fx + 0.5), math.floor(fy + 0.5)       -- des coins de case : nombres entiers
    local back = math.ceil(S.CONVOY.front)
    local tx, ty = fx - h[1] * back, fy - h[2] * back
    gap = gap or S.CONVOY.gap
    return { tractor = { tx, ty }, trailer = { tx - h[1] * gap, ty - h[2] * gap }, h = h }
end

-- Pose un véhicule du convoi à l'origine (x, y). nil si le script manque (addVehicleDebug prendrait alors un véhicule
-- au hasard : BaseVehicle.setScript -> chooseRandomScript), si la case n'est pas chargée, ou si le jeu ne l'a pas mis
-- dans le monde (place non valide : IsoChunk.doSpawnedVehiclesInInvalidPosition). Dans ce dernier cas, le véhicule
-- n'a pas de numéro : il n'en reçoit un que dans addToWorld -> createPhysics (BaseVehicle.<init> @68-70 : -1 ;
-- createPhysics @0-51). getSquare ne suffit pas : il rend la case sous le véhicule, même hors du monde
-- (BaseVehicle.getSquare : getCell():getGridSquare(x, y, z)).
function S.spawnConvoyVehicle(script, x, y, z, h)
    if not getScriptManager():getVehicle(script) then
        log("convoy: vehicle script not found: " .. tostring(script))
        return nil
    end
    local sq = getCell():getGridSquare(x, y, z)
    if not sq then
        log("convoy: square " .. x .. "," .. y .. " not loaded, " .. script .. " not placed")
        return nil
    end
    local v = addVehicleDebug(script, IsoDirections[h[3]], nil, sq)
    if v == nil then return nil end
    if v:getId() < 0 or v:getSquare() == nil then
        log("convoy: " .. script .. " not added to the world at " .. x .. "," .. y .. " (place not valid)")
        return nil
    end
    v:setAngles(0, h[4], 0)                -- efface l'écart au hasard : les deux attaches l'une sur l'autre
    v:getModData().KV_site = true          -- même tick que la création : part avec le véhicule aux joueurs ; dans la
                                           -- base du jeu, seulement quand son morceau de carte se décharge (4d)
    return v
end

local function between(r)
    return r[1] + ZombRand(r[2] - r[1] + 1)
end

-- État de départ d'un véhicule abandonné par l'armée : pièces usées mais utilisables, un peu de rouille ; le tracteur
-- a peu d'essence, une batterie qui marche, ses portes fermées sans être verrouillées (l'équipage est parti en hâte)
-- et pas d'alarme. Les transmit* préviennent les joueurs (VehicleCommands.lua : setPartCondition,
-- setContainerContentAmount, setRust) ; dans le même tick que la création, tout part aussi avec le paquet complet.
function S.unlockCabDoors(v)
    if v == nil then return end
    for _, id in ipairs({ "DoorFrontLeft", "DoorFrontRight" }) do
        local part = v:getPartById(id)
        local door = part ~= nil and part:getDoor() or nil
        if door ~= nil and door:isLocked() then
            door:setLocked(false)
            door:setLockBroken(false)
            v:transmitPartDoor(part)
            log("convoy: cab door " .. id .. " was locked after hitching, unlocked")
        end
    end
end

function S.prepareConvoyVehicle(v, isTractor)
    local C = S.CONVOY
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        if part ~= nil and part:getInventoryItem() ~= nil then
            part:setCondition(between(C.condition))
            v:transmitPartCondition(part)
        end
    end
    if isTractor then
        local tank = v:getPartById("GasTank")
        if tank ~= nil and tank:getInventoryItem() ~= nil then
            tank:setContainerContentAmount(tank:getContainerCapacity() * between(C.fuel) / 100)
            v:transmitPartModData(tank)
        end
        local battery = v:getPartById("Battery")
        if battery ~= nil and battery:getInventoryItem() ~= nil then
            battery:getInventoryItem():setUsedDelta(between(C.battery) / 100)
            v:transmitPartUsedDelta(battery)
        end
        for _, id in ipairs({ "DoorFrontLeft", "DoorFrontRight" }) do
            local part = v:getPartById(id)
            local door = part ~= nil and part:getDoor() or nil
            if door ~= nil then
                door:setOpen(false)
                door:setLocked(false)
                door:setLockBroken(false)
                v:transmitPartDoor(part)
            end
        end
        v:setAlarmed(false)
    end
    v:setRust(between(C.rust) / 100)
    v:transmitRust()
end

-- 0.6.0 : la peinture du convoi, tirée une fois pour les deux véhicules (rang 0 à 2 de S.CONVOY.liveries).
function S.pickLivery()
    return ZombRand(#S.CONVOY.liveries)
end

-- Donne la peinture `index` (skin de KV_Convoy.txt) au véhicule, comme le jeu (VehicleCommands.lua, setSkinIndex :
-- setSkinIndex puis transmitSkinIndex sur le serveur) ; dans le même tick que la création, l'index part aussi avec le
-- paquet complet du véhicule. updateSkin refait le modèle dans ce jeu (solo, partie hébergée) ; un serveur dédié ne
-- dessine rien. Sans cela, chaque véhicule garderait la peinture tirée au hasard à sa création. Renvoie le nom.
function S.applyLivery(v, index)
    if v == nil or index == nil then return nil end
    local n = v:getSkinCount()
    if n <= 0 then return nil end
    if index < 0 or index >= n then index = 0 end         -- peinture inconnue de ce script : la première
    v:setSkinIndex(index)
    v:transmitSkinIndex()
    if not isServer() then pcall(function() v:updateSkin() end) end
    local name = S.CONVOY.liveries[index + 1]
    v:getModData().KV_livery = name        -- même tick que la création : part avec le véhicule
    return name
end

-- Un objet du chargement (et ce qu'il contient s'il en a), à l'état de la pose.
local function cargoItem(fullType, inside)
    local item = instanceItem(fullType)
    if item == nil then
        log("convoy: cargo item not found: " .. tostring(fullType))
        return nil
    end
    if fullType == "Base.Generator" then
        item:setCondition(between(S.CONVOY.condition))
        item:getModData().fuel = between(S.CONVOY.generatorFuel)   -- lu par IsoGenerator.setInfoFromItem une fois posé
    end
    if inside ~= nil and instanceof(item, "InventoryContainer") then
        local bag = item:getItemContainer()
        for _, e in ipairs(inside) do
            for _ = 1, e[2] do
                local sub = instanceItem(e[1])
                -- pz-modkit: ignore item-not-sent (dans une boîte pas encore posée : le contenu part avec elle)
                if sub ~= nil then bag:AddItem(sub) end
            end
        end
    end
    return item
end

-- 0.6.0 : remplit le coffre de la remorque avec le chargement (S.CONVOY.cargo), sur le serveur ou en solo, dans le
-- même tick que la création. Pas de sendAddItemToContainer : la remorque neuve part ensuite chez les joueurs avec son
-- coffre (paquet complet du véhicule) ; envoyé objet par objet dans ce tick, chaque objet arrivait avant le véhicule
-- (banc du 14/12/2026 : « sendItemsToContainer: invalid vehicle id », une ligne par objet, coffre quand même complet,
-- mêmes ids). Le contenu d'une boîte part avec elle. Renvoie le nombre d'objets mis (0 si le coffre manque : scripts
-- d'avant la 0.6.0).
-- send (15/12/2026) : remorque déjà chez les joueurs (convoi posé avant la 0.6.0, rempli une fois au premier
-- chargement, KV_ConvoyCargoPart.lua) : chaque objet leur est envoyé. La remorque est marquée (S.CONVOY.cargoMark).
function S.fillConvoyCargo(trailer, send)
    local C = S.CONVOY
    local part = trailer ~= nil and trailer:getPartById(C.cargoPart) or nil
    local cont = part ~= nil and part:getItemContainer() or nil
    if cont == nil then
        log("convoy: no cargo container (" .. C.cargoPart .. ") on the trailer")
        return 0
    end
    trailer:getModData()[C.cargoMark] = true
    local n = 0
    for _, e in ipairs(C.cargo) do
        for _ = 1, e[2] do
            local item = cargoItem(e[1], e.inside)
            if item ~= nil then
                -- pz-modkit: ignore item-not-sent (remorque neuve : le coffre part avec elle, voir plus haut)
                cont:AddItem(item)
                if send then sendAddItemToContainer(cont, item) end
                n = n + 1
            end
        end
    end
    return n
end

-- Attelage par le serveur, sans joueur : seulement si le jeu dit que c'est possible (BaseVehicle.canAttachTrailer :
-- attaches à moins d'1 case, véhicules alignés, aucun déjà attelé). addPointConstraint(nil, ...) : sans joueur, le jeu
-- ne compare pas sa distance aux véhicules (@5-77, qui n'aurait de toute façon écrit qu'un avertissement « attached
-- vehicles at a long distance », l'attelage se faisant quand même) et surtout ne lui donne pas la main sur les deux
-- véhicules (@401-467 : sur un serveur, autorisation LocalCollide au joueur nommé, corrigé en 0.5.3 d'après le jar
-- 42.22.2) ; sur un serveur, VehicleManager.attachTowing note l'attelage et l'envoie à tous les joueurs
-- (VehicleTowingAttach) ; un joueur qui arrive plus tard le reçoit à sa connexion (GameServer.sendInitialWorldState
-- -> VehicleTowingState) et son jeu refait la liaison (BaseVehicle.update -> tryReconnectToTowedVehicle).
-- Vrai si attelés. Sinon les deux véhicules restent dételés, alignés, attaches l'une sur l'autre : un clic dans le
-- menu du véhicule les attelle.
function S.hitchConvoy(tractor, trailer)
    local a = S.CONVOY.hitch
    local okCan, can = pcall(function() return tractor:canAttachTrailer(trailer, a, a) end)
    if not okCan or not can then
        log("convoy: not hitched (the game refuses: " .. tostring(okCan and "hitch points apart" or can) ..
            "); both vehicles left side by side, hitch them with the vehicle menu")
        return false
    end
    local ok, err = pcall(function() tractor:addPointConstraint(nil, trailer, a, a) end)
    if not ok or tractor:getVehicleTowing() ~= trailer then
        log("convoy: not hitched (" .. tostring(ok and "no link" or err) .. "); both vehicles left side by side, " ..
            "hitch them with the vehicle menu")
        return false
    end
    return true
end

-- 15/12/2026 : un convoi posé avant la 0.6.0. Jusqu'à la 0.5, la remorque était à 5 cases du tracteur ; la 0.6.0
-- (M1070 + M1000) les veut à 9 (S.CONVOY.gap). Rechargés avec les scripts de la 0.6.0, les deux véhicules restent où
-- ils étaient : le pivot de la remorque tombe 4 cases devant la sellette, dans la cabine, et le jeu ne les rattelle pas
-- (banc du 15/12/2026, monde de la 0.5.11 rechargé en 0.6.0 : dételés chez le serveur et chez le joueur, boîtes l'une
-- dans l'autre). La place de la 0.6.0 est celle de la 0.5 allongée de 5 rangées vers l'avant (KV_SitePost.lua :
-- truck.front v 45 -> 50, length 18 -> 23), et la clôture du site est à 2 rangées derrière la remorque (site L) : c'est
-- le tracteur qui avance, la remorque reste. Aucun code du jeu ne déplace un véhicule : le tracteur est remplacé
-- (BaseVehicle.permanentlyRemove, comme VehicleCommands.lua ; puis S.spawnConvoyVehicle) par un neuf, la sellette sous
-- le pivot, avec ce que l'ancien avait (objets des pièces, état, essence, air des pneus, contenu des conteneurs,
-- peinture, rouille, moteur, fils, numéro de clé, ModData), dans le tick de sa pose : tout part chez les joueurs avec
-- le paquet complet du véhicule. Puis l'attelage (S.hitchConvoy). Appelé une centaine de ticks après le chargement de
-- la remorque (shared/KnoxVisitor/KV_ConvoyCargoPart.lua), sur le serveur ou en solo.
local function groundForward(v)
    local f = Vector3f.new()
    v:getForwardVector(f)
    local x, y = f:x(), f:z()          -- x et z du vecteur avant = x et y du monde (banc du 15/12/2026 : cap N = 0, -1)
    local l = math.sqrt(x * x + y * y)
    if l < 0.01 then return nil end
    return x / l, y / l
end
local function attachmentAt(v, name)
    local p = Vector3f.new()
    local ok = pcall(function() v:getAttachmentWorldPos(name, p) end)
    if not ok then return nil end
    return p:x(), p:y()
end

-- Le tracteur du convoi dont la cabine contient le pivot de cette remorque (dételée), et (dx, dy) qui met sa sellette
-- sous le pivot, puis son vecteur avant ; nil sinon. Un convoi neuf (attelé, ou dételé : sellette et pivot l'un sur
-- l'autre) n'est jamais pris.
function S.oldConvoyTractor(trailer)
    local C = S.CONVOY
    if trailer == nil or trailer:getVehicleTowedBy() ~= nil then return nil end
    local rx, ry = groundForward(trailer)
    local px, py = attachmentAt(trailer, C.hitch)
    if rx == nil or px == nil then return nil end
    local sq0 = trailer:getSquare()
    local z = sq0 ~= nil and sq0:getZ() or 0
    local tractor = nil
    for k = 0, 3 do
        local sq = getCell():getGridSquare(math.floor(px + rx * k), math.floor(py + ry * k), z)
        local v = sq ~= nil and sq:getVehicleContainer() or nil
        if v ~= nil and v ~= trailer then
            tractor = v
            break
        end
    end
    if tractor == nil or tractor:getScriptName() ~= C.tractor or tractor:getVehicleTowing() ~= nil then return nil end
    local fx, fy = groundForward(tractor)
    local hx, hy = attachmentAt(tractor, C.hitch)
    if fx == nil or hx == nil or fx * rx + fy * ry < C.refitAlign then return nil end
    local dx, dy = px - hx, py - hy
    local along, side = dx * fx + dy * fy, dx * fy - dy * fx
    if along < C.refitMin or along > C.gap or math.abs(side) > 1 then return nil end
    return tractor, dx, dy, fx, fy
end

-- Les cases que le tracteur neuf prendra devant l'ancien : chargées, sans autre véhicule (le jeu ne met pas dans le
-- monde un véhicule posé sur un autre), libres (sans objet plein). Vrai, ou faux et la raison.
local function roomAhead(tractor, trailer, dx, dy, fx, fy)
    local C = S.CONVOY
    local ox, oy = tractor:getX(), tractor:getY()
    local z = tractor:getSquare():getZ()
    local d = math.sqrt(dx * dx + dy * dy)
    local half = C.width / 2
    local reach = math.ceil(C.front + d + 2)
    for sx = math.floor(ox) - reach, math.floor(ox) + reach do
        for sy = math.floor(oy) - reach, math.floor(oy) + reach do
            local cx, cy = sx + 0.5 - ox, sy + 0.5 - oy
            local a, l = cx * fx + cy * fy, math.abs(cx * fy - cy * fx)
            if a > C.front - 0.5 and a < C.front + d + 0.5 and l < half + 0.5 then
                local sq = getCell():getGridSquare(sx, sy, z)
                if sq == nil then return false, "square " .. sx .. "," .. sy .. " not loaded" end
                local v = sq:getVehicleContainer()
                if v ~= nil and v ~= tractor and v ~= trailer then return false, "a vehicle at " .. sx .. "," .. sy end
                if a > C.front and a < C.front + d and l < half and not sq:isFree(false) then
                    return false, "square " .. sx .. "," .. sy .. " blocked"
                end
            end
        end
    end
    return true
end

-- Ce que le tracteur avait, lu avant de l'enlever : pièces (objet, état, contenu, conteneur), puis le reste.
local function tractorState(v)
    local st = { parts = {}, md = {} }
    for i = 0, v:getPartCount() - 1 do
        local part = v:getPartByIndex(i)
        if part ~= nil then
            local e = { id = part:getId(), item = part:getInventoryItem(), cond = part:getCondition() }
            if (part:getContainerCapacity() or 0) > 0 then e.amount = part:getContainerContentAmount() end
            local cont = part:getItemContainer()
            if cont ~= nil then
                e.items = {}
                local list = cont:getItems()
                for j = 0, list:size() - 1 do table.insert(e.items, list:get(j)) end
            end
            table.insert(st.parts, e)
        end
    end
    for k, val in pairs(v:getModData()) do st.md[k] = val end
    st.skin = v:getSkinIndex()
    st.rust = v:getRust()
    st.hotwired, st.hotwiredBroken = v:isHotwired(), v:isHotwiredBroken()
    st.engine = { v:getEngineQuality(), v:getEngineLoudness(), v:getEnginePower() }
    st.keyId = v:getKeyId()
    return st
end

local function giveState(v, st)
    local moved = 0
    for _, e in ipairs(st.parts) do
        local part = v:getPartById(e.id)
        local ham = KV.ConvoyHam
        if part ~= nil and ham ~= nil and e.id == ham.PART and e.item ~= nil and not ham.accepts(part, e.item) then
            part = nil                            -- 0.6.1 : le vieux poste FM ne va pas sur la radio amateur du neuf
        end                                       -- (shared/KnoxVisitor/KV_ConvoyHam.lua) : le neuf garde la sienne
        if part ~= nil then
            part:setInventoryItem(e.item)         -- nil : pièce enlevée par un joueur, enlevée aussi
            -- 0.6.2 : une pièce qui ne porte jamais d'objet (moteur, chauffage, habitacle, gyrophare : itemType vide,
            -- comme le teste media/lua/server/Vehicles/Vehicles.lua) garde aussi son état ; avant, le moteur d'un
            -- convoi abîmé repartait à 100 % (banc du 17/12/2026, monde de la 0.5.12 rechargé en 0.6.1 : 63 -> 100)
            local types = part:getItemType()
            if e.item ~= nil or types == nil or types:isEmpty() then
                part:setCondition(e.cond)
                v:transmitPartCondition(part)     -- comme S.prepareConvoyVehicle, dans le même tick
            end
            local cap = part:getContainerCapacity() or 0
            if e.amount ~= nil and cap > 0 then
                part:setContainerContentAmount(math.min(e.amount, cap))
                v:transmitPartModData(part)
            end
            local cont = part:getItemContainer()
            if cont ~= nil and e.items ~= nil then
                cont:removeAllItems()             -- le butin tiré à la création du neuf
                -- pz-modkit: ignore item-not-sent (tracteur neuf : ses conteneurs partent avec lui, voir plus haut)
                for _, item in ipairs(e.items) do cont:AddItem(item); moved = moved + 1 end
            end
        end
    end
    for k, val in pairs(st.md) do v:getModData()[k] = val end
    S.applyLivery(v, st.skin)
    v:setRust(st.rust)
    -- 0.7.4 : le jeu réduit le bruit qu'on lui donne (x 0,37037, VehicleEngine.MYSTERY_LOUDNESS_SCALE) et rend le bruit
    -- déjà réduit : rendu tel quel, un moteur de 44 passait à 16
    v:setEngineFeature(st.engine[1], math.floor(st.engine[2] * 2.7) + 1, st.engine[3])
    v:setKeyId(st.keyId)
    if st.hotwired then v:cheatHotwire(true, st.hotwiredBroken) end
    v:setAlarmed(false)
    return moved
end

-- 0.7.5 : où poser le tracteur neuf, dans l'ordre à essayer. Le jeu ne pose un véhicule que sur un coin de case, tourné
-- au hasard de ±0,2 radian ; entre les boîtes du tracteur et de la remorque, il n'y a que 0,24 case. Un convoi garé
-- ailleurs qu'à la place du site n'est pas sur un coin : la place arrondie peut toucher la remorque. Si le jeu refusait
-- le neuf, l'ancien, déjà enlevé, serait perdu avec son contenu. Simple précaution : sur serveur dédié (42.23.0), aucun
-- refus en 26 poses, même l'un dans l'autre. Les quatre coins autour de la place exacte, du plus proche au plus loin,
-- trois fois chacun ; puis plus loin devant (dételé).
S.REFIT_TRIES = 3
S.REFIT_FAR = 6
local function refitPlaces(ex, ey, fx, fy)
    local near, places = {}, {}
    for _, cx in ipairs({ math.floor(ex), math.floor(ex) + 1 }) do
        for _, cy in ipairs({ math.floor(ey), math.floor(ey) + 1 }) do
            table.insert(near, { cx, cy, math.sqrt((cx - ex) ^ 2 + (cy - ey) ^ 2) })
        end
    end
    table.sort(near, function(a, b) return a[3] < b[3] end)
    for _, place in ipairs(near) do
        for _ = 1, S.REFIT_TRIES do table.insert(places, place) end
    end
    for k = 2, S.REFIT_FAR do
        table.insert(places, { math.floor(ex + fx * k + 0.5), math.floor(ey + fy * k + 0.5) })
    end
    return places
end

-- Remplace le tracteur d'un convoi d'avant la 0.6.0 (voir plus haut). Renvoie le tracteur neuf, ou nil (pas un vieux
-- convoi, ou pas maintenant : quelqu'un dans la cabine, moteur en marche, clé sur le contact, pas de place devant).
function S.refitOldConvoy(trailer)
    local tractor, dx, dy, fx, fy = S.oldConvoyTractor(trailer)
    if tractor == nil then return nil end
    local C = S.CONVOY
    local tag = "convoy from before 0.6.0 (tractor " .. tostring(tractor:getId()) .. ", trailer " ..
        tostring(trailer:getId()) .. "): "
    for i = 0, tractor:getMaxPassengers() - 1 do
        if tractor:getCharacter(i) ~= nil then
            log(tag .. "someone in the cab, not moved now")
            return nil
        end
    end
    if tractor:isEngineRunning() or tractor:isKeysInIgnition() then
        log(tag .. "engine running or key in the ignition, not moved now")
        return nil
    end
    local room, why = roomAhead(tractor, trailer, dx, dy, fx, fy)
    if not room then
        log(tag .. "no room ahead of the tractor (" .. tostring(why) .. "), left as it is")
        return nil
    end
    local sq = tractor:getSquare()
    local places, z = refitPlaces(tractor:getX() + dx, tractor:getY() + dy, fx, fy), sq:getZ()
    local letter
    if math.abs(fx) > math.abs(fy) then letter = fx > 0 and "E" or "W" else letter = fy > 0 and "S" or "N" end
    local h = S.HEADINGS[letter]
    local yaw = math.deg(math.atan2(fx, fy)) % 360     -- lacet 0 : l'avant vers le sud (S.HEADINGS)
    local st = tractorState(tractor)
    tractor:permanentlyRemove()
    local new, x, y = nil, places[1][1], places[1][2]
    for _, place in ipairs(places) do
        x, y = place[1], place[2]
        new = S.spawnConvoyVehicle(C.tractor, x, y, z, { h[1], h[2], h[3], yaw })
        if new ~= nil then break end
    end
    if new == nil then
        log(tag .. "ERROR: tractor removed but the new one was not placed near " .. places[1][1] .. "," .. places[1][2])
        return nil
    end
    local moved = giveState(new, st)
    local hitched = S.hitchConvoy(new, trailer)
    S.unlockCabDoors(new)
    log(string.format("%smoved %.1f squares ahead to %d,%d (new tractor %s), %s, %d items carried", tag,
        math.sqrt(dx * dx + dy * dy), x, y, tostring(new:getId()), hitched and "hitched" or "not hitched", moved))
    return new
end

-- Pose le convoi : l'avant du tracteur au point (fx, fy) (coin de case), marche vers heading (N, E, S, W). La
-- remorque d'abord (sans elle, pas de moitié B : le site pose alors l'accessoire statique), puis le tracteur, puis
-- l'attelage. Renvoie "hitched", "unhitched" (deux véhicules dételés), "trailer" (la remorque seule), "failed" (rien)
-- ou "none" (pas les scripts).
-- only (menu de debug, 0.4.0) : "tractor" ou "trailer" pour poser un seul des deux, à sa place dans le convoi (essai
-- du tracteur seul : il démarrait mais ne bougeait pas, attelé, le 02/12/2026).
-- 0.6.1 : convoi neuf, la rampe gauche baissée et la droite relevée (choix du joueur du 16/12/2026), dans le même tick
-- que la création (shared/KnoxVisitor/KV_ConvoyRamps.lua, R.markNew). Sans ce fichier : rampes relevées.
function S.markNewRamps(trailer)
    local R = KV.ConvoyRamps
    if R ~= nil and type(R.markNew) == "function" then R.markNew(trailer) end
end

-- 0.6.1 : le pied des rampes (zone KV_RampFoot, 10 cases derrière l'origine de la remorque, R.FOOT), où on les
-- manœuvre ; il tombe au bout de la place réservée du convoi, voire juste derrière : une épave du jeu y resterait sous
-- la rampe baissée et en bloquerait l'accès (banc du 16/12/2026, convoi posé à la main dans l'embouteillage de la
-- Dixie Highway : deux épaves au pied des rampes). Les épaves des cases à 2 cases au plus du pied partent, comme celles de
-- la place (S.clearWreck : nos véhicules, marqués KV_site, restent).
S.RAMP_FOOT_BACK = 10
S.RAMP_FOOT_CLEAR = 2
function S.clearRampFoot(trailerOrigin, h, z)
    if trailerOrigin == nil or h == nil then return 0 end
    local fx = math.floor(trailerOrigin[1] - h[1] * S.RAMP_FOOT_BACK)
    local fy = math.floor(trailerOrigin[2] - h[2] * S.RAMP_FOOT_BACK)
    local n = 0
    for dx = -S.RAMP_FOOT_CLEAR, S.RAMP_FOOT_CLEAR do
        for dy = -S.RAMP_FOOT_CLEAR, S.RAMP_FOOT_CLEAR do
            local sq = getCell():getGridSquare(fx + dx, fy + dy, z or 0)
            if sq ~= nil and S.clearWreck(sq) then n = n + 1 end
        end
    end
    return n
end

-- 0.6.5 : sous les rampes baissées, ni grillage, ni gabion, ni panneau du site (banc du 19/12/2026 : les rampes de la
-- remorque du site traversaient le cordon heras et le vantail plié du portail ; choix A du joueur). Un site neuf ne les
-- pose plus (KV_SitePlan.lua, réserve « ramps » : P.RAMP_LANDING rangées derrière la place, sur ses 4 colonnes). Un
-- site déjà construit les perd une fois, au chargement de sa remorque (KV_ConvoyCargoPart.lua, P.fillOnce) ; une
-- remorque d'un monde de la 0.5 reste où elle était (S.refitOldConvoy ne remplace que le tracteur) : mêmes rampes, même
-- nettoyage. Seulement sous la remorque du site (marquée KV_site), et seulement les objets du site (KV_site) de ces
-- sortes (grillage heras, murets de sacs de sable, gabions, panneaux) : jamais un objet d'un joueur (un muret de sacs
-- qu'il a construit reste). Les cases sont celles de la réserve du plan (plan.convoy.landing), les mêmes que pour un
-- site neuf, et seulement si la remorque est encore à sa place : le pied de ses rampes (KV_ConvoyRamps.lua, R.FOOT)
-- tombe dans la réserve, à S.RAMP_LANDING_SLACK case près. Remorque déplacée : rien de retiré ni de marqué (nouvel
-- essai au prochain chargement, si elle est revenue). Une case pas encore chargée : rien de marqué non plus. Renvoie le
-- nombre d'objets retirés, ou nil (pas encore possible).
S.RAMP_LANDING_MARK = "KV_rampLanding"
S.RAMP_LANDING_SLACK = 1
function S.rampLandingSprites()
    local set = {}
    local heras, sandbag = Plan.EDGES.heras, Plan.EDGES.sandbag
    for _, list in ipairs({ heras.N, heras.W, { heras.corner }, sandbag.N, sandbag.W, { sandbag.corner }, Plan.HESCO }) do
        for _, s in ipairs(list) do set[s] = true end
    end
    for _, kind in pairs(Plan.SIGNS) do
        for _, list in pairs(kind) do
            for _, s in ipairs(list) do set[s] = true end
        end
    end
    return set
end

-- Les cases {x, y, z} de la réserve du plan sous les rampes de cette remorque ; {} si le plan n'en a pas (convoi en
-- objets), false si la remorque n'est plus à sa place, nil si le plan ou les rampes manquent encore.
function S.rampLandingSquares(trailer)
    local R = KV.ConvoyRamps
    if R == nil or type(R.world) ~= "function" or R.FOOT == nil then return nil end
    local plan = S.plan()
    if plan == nil then return nil end
    local landing = plan.convoy and plan.convoy.landing
    if landing == nil or #landing == 0 then return {} end
    local fx, fy = R.world(trailer, { R.FOOT[1], 0, R.FOOT[2] })
    local z = math.floor(trailer:getZ())
    local slack = S.RAMP_LANDING_SLACK
    local list, atPlace = {}, false
    for _, k in ipairs(landing) do
        local xs, ys = k:match("^(%-?%d+),(%-?%d+)$")
        local x, y = tonumber(xs), tonumber(ys)
        if x ~= nil and y ~= nil then
            table.insert(list, { x, y, z })
            if fx >= x - slack and fx <= x + 1 + slack and fy >= y - slack and fy <= y + 1 + slack then atPlace = true end
        end
    end
    if not atPlace then return false end
    return list
end

function S.clearRampLanding(trailer)
    if trailer == nil then return nil end
    local md = trailer:getModData()
    if md[S.RAMP_LANDING_MARK] or not md.KV_site then return 0 end
    local cells = S.rampLandingSquares(trailer)
    if cells == nil then return nil end
    if cells == false then return 0 end
    local squares = {}
    for _, c in ipairs(cells) do
        local sq = getCell():getGridSquare(c[1], c[2], c[3])
        if sq == nil then return nil end
        table.insert(squares, sq)
    end
    local sprites = S.rampLandingSprites()
    local n = 0
    for _, sq in ipairs(squares) do
        local objects = sq:getObjects()
        for i = objects:size() - 1, 0, -1 do
            local obj = objects:get(i)
            local spr = obj:getSprite()
            local name = spr and spr:getName()
            if name and sprites[name] and obj:hasModData() and obj:getModData().KV_site then
                sq:transmitRemoveItemFromSquare(obj)
                n = n + 1
            end
        end
    end
    md[S.RAMP_LANDING_MARK] = true
    if isServer() then trailer:transmitModData() end
    if n > 0 then log("convoy: " .. n .. " fence piece(s) removed under the ramps of trailer " .. tostring(trailer:getId())) end
    return n
end

-- keepWrecks (0.7.2) : la place a attendu ; une épave au pied des rampes peut être celle qu'un joueur a remorquée
function S.placeConvoy(fx, fy, z, heading, only, keepWrecks)
    S.convoyPlaced = {}
    if S.convoyMode() ~= "vehicles" then return "none" end
    local trailerScript = S.CONVOY.trailer
    local L = S.convoyLayout(fx, fy, heading)
    if not L then
        log("convoy: bad heading " .. tostring(heading))
        return "failed"
    end
    if only == "tractor" or only == "trailer" then
        local alone = S.spawnConvoyVehicle(S.CONVOY[only], L[only][1], L[only][2], z, L.h)
        if not alone then
            log("convoy: " .. only .. " alone not placed")
            return "failed"
        end
        S.prepareConvoyVehicle(alone, only == "tractor")
        local aloneLivery = S.applyLivery(alone, S.pickLivery())
        local aloneCargo = only == "trailer" and S.fillConvoyCargo(alone) or 0
        if only == "trailer" then
            S.markNewRamps(alone)
            S.clearRampFoot(L.trailer, L.h, z)
        end
        if only == "tractor" then S.debugHotwire(alone) end
        S.stats.vehicles = (S.stats.vehicles or 0) + 1
        log(string.format("convoy: %s alone at %d,%d heading %s, livery %s, cargo %d", only, L[only][1], L[only][2],
            heading, tostring(aloneLivery), aloneCargo))
        return only .. " alone"
    end
    -- 0.6.0 : une seule peinture pour les deux véhicules
    local livery = S.pickLivery()
    local trailer = S.spawnConvoyVehicle(trailerScript, L.trailer[1], L.trailer[2], z, L.h)
    if not trailer then
        log("convoy: trailer not placed")
        return "failed"
    end
    S.convoyPlaced = { trailer }
    S.prepareConvoyVehicle(trailer, false)
    local liveryName = S.applyLivery(trailer, livery)
    local cargo = S.fillConvoyCargo(trailer)
    S.markNewRamps(trailer)
    if not keepWrecks then S.clearRampFoot(L.trailer, L.h, z) end
    local tractor = S.spawnConvoyVehicle(S.CONVOY.tractor, L.tractor[1], L.tractor[2], z, L.h)
    if not tractor then
        log("convoy: tractor not placed, the trailer stays alone")
        return "trailer"
    end
    S.convoyPlaced = { trailer, tractor }
    S.prepareConvoyVehicle(tractor, true)
    S.applyLivery(tractor, livery)
    S.stats.vehicles = (S.stats.vehicles or 0) + 2
    local hitched = S.hitchConvoy(tractor, trailer)
    if S.placingDebug then S.debugHotwire(tractor) end
    -- 0.4.0, essai du 02/12/2026 (soir) : attelé, « la barre de progression a lieu mais il ne se passe rien » en ouvrant
    -- la portière du tracteur (ISOpenVehicleDoor.complete n'ouvre qu'une porte non verrouillée, sans message) : les
    -- portes sont déverrouillées de nouveau APRÈS l'attelage, et le journal de debug dit leur état (KV_ConvoyDrive.lua).
    S.unlockCabDoors(tractor)
    log(string.format("convoy: tractor at %d,%d and trailer at %d,%d heading %s, %s, livery %s, cargo %d",
        L.tractor[1], L.tractor[2], L.trailer[1], L.trailer[2], heading, hitched and "hitched" or "not hitched",
        tostring(liveryName), cargo))
    return hitched and "hitched" or "unhitched"
end

---------------------------------------------------------------------------------------------------
-- Menu de debug « Convoy » (client/KnoxVisitor/KV_ConvoyClient.lua) : poser le convoi attelé près du joueur, pour le
-- premier essai en jeu. Mêmes règles que les autres commandes de debug du mod : sur un serveur, seulement pour un
-- joueur qui a le droit de poser des tuiles (administrateur : Capability.UseBrushToolManager), même si le serveur
-- tourne en -debug ; en solo, le mode -debug suffit ; la case visée doit être près du joueur.
S.DEBUG_CONVOY = "convoyDebug"
S.DEBUG_CONVOY_REPLY = "convoyDebugDone"
S.DEBUG_RANGE = 40

local function debugAllowed(player)
    if isServer() then
        if player == nil then return false end
        local role = player:getRole()
        return role ~= nil and role:hasCapability(Capability.UseBrushToolManager) == true
    end
    return getDebug() == true
end
S.debugAllowed = debugAllowed

-- 0.4.0 : un tracteur posé par le menu de debug est déjà démarré aux fils (la triche du jeu, ISVehicleMechanics.lua
-- « CHEAT: Hotwire » -> VehicleCommands.cheatHotwire -> BaseVehicle.cheatHotwire) : sans clé et sans les compétences
-- pour faire les fils, le tracteur ne démarrait pas à l'essai du 02/12/2026 (journal : « engine false » tout du long).
function S.debugHotwire(v)
    if v == nil then return end
    local ok, err = pcall(function() v:cheatHotwire(true, false) end)
    if not ok then log("debug: hotwire refused (" .. tostring(err) .. ")") end
end

function S.onConvoyDebug(player, args)
    local who = player ~= nil and tostring(player:getUsername()) or "?"
    if player == nil or not debugAllowed(player) then
        log("debug command refused for " .. who)
        return
    end
    if type(args) ~= "table" then args = {} end
    local px, py, pz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    local x, y = tonumber(args.x), tonumber(args.y)
    if x == nil or y == nil then x, y = px, py end
    x, y = math.floor(x), math.floor(y)
    if math.abs(x - px) > S.DEBUG_RANGE or math.abs(y - py) > S.DEBUG_RANGE or not S.HEADINGS[args.heading] then
        log("debug command refused for " .. who .. ": target too far or bad heading")
        return
    end
    local only = (args.only == "tractor" or args.only == "trailer") and args.only or nil
    S.placingDebug = true
    local okP, res = pcall(S.placeConvoy, x, y, pz, args.heading, only)
    S.placingDebug = false
    if not okP then
        log("debug: convoy error " .. tostring(res))
        res = "failed"
    end
    local text = string.format("KV debug: convoy %s, front at %d,%d heading %s", res, x, y, args.heading)
    log(text)
    if isServer() then
        sendServerCommand(player, Site.MODULE, S.DEBUG_CONVOY_REPLY, { text = text })
    else
        player:Say(text)   -- solo : le joueur du serveur est le joueur local
    end
end

---------------------------------------------------------------------------------------------------
-- 5. Les objets du Visiteur à la caisse K-7 : un Rayon et une Lame par compte (multijoueur), par monde (solo) ; un seul
-- Coeur par monde.
--   - Solo : les objets apparaissent dans la caisse.
--   - Multijoueur : le Rayon et la Lame vont directement dans l'inventaire de leur propriétaire (sinon un autre joueur
--     pourrait prendre dans la caisse commune ceux d'un joueur, qui n'en aurait jamais d'autre), avec un message
--     (commande « relicFound », KV_SiteClient.lua). Le Coeur, unique par monde, reste dans la caisse : le premier
--     arrivé le prend (voulu).
--   - « Déjà donné » est noté à deux endroits : le ModData global (d.given, d.givenBlade, d.givenCore) et le ModData de
--     la caisse K-7 elle-même (KV_given = { given = {...}, givenBlade = {...}, givenCore = {...} }), enregistré avec son
--     morceau de carte (IsoObject.save écrit le ModData de l'objet ; la remise n'a lieu qu'à 3 cases de la caisse, donc
--     caisse chargée). Si l'un des deux dit « donné », c'est donné ; les deux sont remis d'accord à chaque passage
--     (S.mergeGiven). Un arrêt brutal qui fait perdre le ModData global ne redonne donc rien.
local function accountKey(player)
    if isServer() then return "user:" .. tostring(player:getUsername()) end
    return "world"
end
S.accountKey = accountKey

-- Le conteneur de la caisse K-7, sa case et l'objet caisse (ou nil).
local function findK7Container(d)
    if not d.k7 then return nil end
    local sq = getCell():getGridSquare(d.k7.x, d.k7.y, d.k7.z)
    if not sq then return nil end
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local obj = objects:get(i)
        local c = obj:getContainer()
        if c and c:getType() == Site.K7_TYPE then return c, sq, obj end
    end
    return nil, sq, nil
end
S.findK7Container = findK7Container

-- Remet d'accord les listes « déjà donné » du ModData global et de la caisse K-7 (union des deux). Quand la note de la
-- caisse change : IsoObject.transmitModData (comme server/ClientCommands.lua l. 85 et 332). Sur un serveur, elle part
-- chez les joueurs (@31-38 : GameServer.sendObjectModData), leur copie reste la même ; en solo comme sur le serveur,
-- le morceau de carte de la caisse est marqué pour être enregistré sans attendre (@41 flagForHotSave ->
-- IsoChunk.requiresHotSave, lu par IsoChunkMap.updateInternal @400-424 : ChunkSaveWorker.AddHotSave ; serveur :
-- ServerMap$ServerCell.update @67-76 : saveChunk).
local function mergeWith(d, holder)
    if holder == nil then return false end
    local md = holder:getModData()
    local box = md.KV_given
    if type(box) ~= "table" then box = {}; md.KV_given = box end
    local changed = false
    for _, relic in ipairs(S.RELICS) do
        local g = d[relic.list]
        if g == nil then g = {}; d[relic.list] = g end
        local b = box[relic.list]
        if type(b) ~= "table" then b = {}; box[relic.list] = b end
        for k, v in pairs(b) do
            if v and not g[k] then g[k] = true end           -- la caisse se souvient : le ModData global aussi
        end
        for k, v in pairs(g) do
            if v and not b[k] then b[k] = true; changed = true end
        end
    end
    return changed
end

-- 0.7.2 : la case de la caisse garde aussi la liste : la caisse enlevée du monde l'emportait avec elle.
function S.mergeGiven(d, crate, sq)
    if mergeWith(d, sq) then sq:flagForHotSave() end
    local changed = mergeWith(d, crate)
    if changed then crate:transmitModData() end
    return changed
end

-- Un de ces objets est-il au nom de ce compte (KV_owner, mis quand le serveur le crée) ?
local function ownedBy(list, key)
    for i = 0, list:size() - 1 do
        local it = list:get(i)
        if it:hasModData() and it:getModData().KV_owner == key then return true end
    end
    return false
end

-- Ce joueur a-t-il déjà le sien, sans que la liste le dise (liste perdue dans un arrêt brutal) : il le porte, ou la
-- caisse contient le sien ? Celui d'un autre ne compte pas.
local function alreadyHasOne(player, key, container, fullType)
    local inv = player:getInventory()
    if inv and ownedBy(inv:getAllTypeRecurse(fullType), key) then return true end
    if container and ownedBy(container:getAllTypeRecurse(fullType), key) then return true end
    return false
end

-- Les objets donnés à chaque compte. La Lame vient du lot « lame » : donnée seulement si son objet existe ; sa
-- fonction KnoxVisitor.Blade.prepareNew(objet, heures) la prépare si elle est là.
S.RELICS = {
    { id = "ray", type = KV.RAY, list = "given", name = "visitor ray",
      prepare = function(item, now) Ray.prepareNew(item, now) end },
    { id = "blade", type = "KnoxVisitor.VisitorBlade", list = "givenBlade", name = "visitor blade",
      prepare = function(item, now)
          local blade = KV.Blade
          if blade and type(blade.prepareNew) == "function" then blade.prepareNew(item, now) end
      end },
    -- le Coeur du Visiteur (lot « coeur ») : un seul par monde, même sur un serveur (perWorld)
    { id = "core", type = "KnoxVisitor.VisitorCore", list = "givenCore", name = "visitor core", perWorld = true,
      prepare = function(item, now)
          local core = KV.Core
          if core and type(core.prepareNew) == "function" then core.prepareNew(item) end
      end },
}

-- Donne l'objet à ce joueur : dans son inventaire (multijoueur, sauf le Coeur), sinon dans la caisse K-7 (ou au sol
-- si la caisse a disparu). Retourne l'objet donné, ou nil.
function S.giveRelic(player, relic)
    local d = data()
    local key = relic.perWorld and "world" or accountKey(player)
    if not getScriptManager():FindItem(relic.type) then return nil end
    local container, sq, crate = findK7Container(d)
    if not container and not sq then return nil end
    S.mergeGiven(d, crate, sq)
    local given = d[relic.list]
    if given == nil then given = {}; d[relic.list] = given end
    if given[key] then return nil end
    if alreadyHasOne(player, key, container, relic.type) then
        given[key] = true
        S.mergeGiven(d, crate, sq)
        log(relic.name .. " already there for " .. key .. ": none added")
        return nil
    end
    local item = instanceItem(relic.type)
    if not item then return nil end
    relic.prepare(item, nowHours())
    item:getModData().KV_owner = key
    if isServer() and not relic.perWorld then
        -- multijoueur : directement à son propriétaire (ClientCommands.lua l. 229-230 : AddItem puis
        -- sendAddItemToContainer sur l'inventaire du joueur), et le message chez lui seul
        local inv = player:getInventory()
        inv:AddItem(item)
        sendAddItemToContainer(inv, item)
        sendServerCommand(player, Site.MODULE, "relicFound", { onlineID = player:getOnlineID(), relic = relic.id })
    elseif container then
        container:AddItem(item)
        sendAddItemToContainer(container, item)
    else
        KV.layDown(sq, item, 0.5, 0.5)
    end
    given[key] = true
    S.mergeGiven(d, crate, sq)
    if relic.list == "given" then d.givenCount = (d.givenCount or 0) + 1 end
    log(relic.name .. " for " .. key)
    return item
end

function S.checkK7()
    local d = data()
    if not d.k7 then return end
    for _, p in ipairs(players()) do
        -- 0.7.2 : pas à un joueur mort (getOnlinePlayers les donne encore) : son objet serait compté comme donné
        if not p:isDead() and math.floor(p:getZ()) == d.k7.z then
            local dx, dy = p:getX() - (d.k7.x + 0.5), p:getY() - (d.k7.y + 0.5)
            if dx * dx + dy * dy <= 9 then
                for _, relic in ipairs(S.RELICS) do S.giveRelic(p, relic) end
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- 6. Les Rayons du Visiteur des joueurs : charges, état, charges sorties par erreur.
function S.serviceRay(player, now)
    local inv = player:getInventory()
    local guns = inv:getAllTypeRecurse(KV.RAY)
    -- une charge sortie en objet (ne devrait pas arriver) retourne dans un rayon
    local stray = inv:getAllTypeRecurse(KV.RAY_CHARGE)
    for i = 0, stray:size() - 1 do
        local charge = stray:get(i)
        local from = charge:getContainer()
        for j = 0, guns:size() - 1 do
            local gun = guns:get(j)
            if gun:getCurrentAmmoCount() < gun:getMaxAmmo() then
                gun:setCurrentAmmoCount(gun:getCurrentAmmoCount() + 1)
                syncHandWeaponFields(player, gun)
                break
            end
        end
        if from then
            from:DoRemoveItem(charge)
            sendRemoveItemFromContainer(from, charge)
        end
    end
    for j = 0, guns:size() - 1 do
        local gun = guns:get(j)
        if Ray.recharge(gun, now) then syncHandWeaponFields(player, gun) end
        if Ray.repair(gun) then syncItemFields(player, gun) end
    end
end

-- 0.7.2 : après ISReloadWeaponAction.onShoot du jeu, qui retire la charge (fichier du jeu, chargé avant celui-ci).
function S.onShot(player, weapon)
    if not Ray.isRay(weapon) then return end
    if Ray.shot(weapon, nowHours()) then syncHandWeaponFields(player, weapon) end
end

function S.serviceAll()
    local now = nowHours()
    for _, p in ipairs(players()) do
        S.serviceRay(p, now)
    end
end

---------------------------------------------------------------------------------------------------
-- 7. La zone KV_Site (0.4.0) : les zombies de la région qui naissent ou passent sur le site sont habillés par le jeu en
-- soldats ou en combinaisons de protection (définition et preuves : shared/KnoxVisitor/KV_SiteZone.lua). Serveur et
-- solo seulement : ce fichier s'arrête chez les joueurs, qui habillent par le numéro de tenue reçu
-- (ModelManager.dressInRandomOutfit @29-61) et n'ont pas besoin de la zone.
-- Posée à OnLoadedMapZones (S.onMapReady), puis à chaque nouveau plan (taille changée avant le début). Les zones sont
-- enregistrées avec la carte (map_zone.bin) et reviennent AVANT OnLoadedMapZones (IsoWorld.init @3157-3178 ->
-- IsoMetaGrid.loadZone @70-331, qui remplace toutes les zones par celles de la sauvegarde) : on cherche d'abord les
-- nôtres (nom et type) sur le rectangle, on garde celle qui a les bonnes bornes et on retire les autres (doublon,
-- ancienne taille). Site coupé avant d'avoir commencé : aucune zone, l'ancienne est retirée. Une zone doit être posée
-- après la lecture de map_zone.bin : avant, elle serait remplacée (d'où S.mapReady).
-- Rectangle : celui du plan (camp et poste d'écoute en L, KV_SitePlan.lua plan.bbox) agrandi de Site.ZONE_MARGIN.
function S.zoneRect(p)
    local bb, m = p.bbox, Site.ZONE_MARGIN or 8
    return bb.x0 - m, bb.y0 - m, bb.x1 - bb.x0 + 1 + 2 * m, bb.y1 - bb.y0 + 1 + 2 * m
end

-- Rend la zone gardée ou posée (nil : pas de zone voulue).
function S.ensureZone(p)
    if p == nil or p.bbox == nil or not S.mapReady then return nil end
    local d = data()
    local want = d.started == true or Site.enabled()
    local x, y, w, h = S.zoneRect(p)
    local z = p.z or 0
    local grid = getWorld():getMetaGrid()
    local found = grid:getZonesIntersecting(x, y, z, w, h)
    local kept, removed = nil, 0
    for i = found:size() - 1, 0, -1 do
        local zn = found:get(i)
        if zn:getType() == Site.ZONE_TYPE and zn:getName() == Site.ZONE_NAME then
            if want and kept == nil and zn:getX() == x and zn:getY() == y and zn:getWidth() == w and zn:getHeight() == h then
                kept = zn
            else
                grid:removeZone(zn)
                removed = removed + 1
            end
        end
    end
    if want and kept == nil then
        kept = getWorld():registerZone(Site.ZONE_NAME, Site.ZONE_TYPE, x, y, z, w, h)
        log(string.format("zone %s at %d,%d (%d x %d squares): zombies of the area in army outfits%s", Site.ZONE_NAME,
            x, y, w, h, removed > 0 and (", " .. removed .. " old zone(s) removed") or ""))
    elseif removed > 0 then
        log(string.format("zone %s: %d old zone(s) removed%s", Site.ZONE_NAME, removed, want and "" or " (site off)"))
    end
    return kept
end

-- Une fois par plan ; une erreur est notée sans gêner le site.
S.zoneKey = nil
function S.safeZone(p)
    if p == nil or not S.mapReady or S.zoneKey == p.cacheKey then return end
    local ok, err = pcall(S.ensureZone, p)
    if ok then
        S.zoneKey = p.cacheKey
    else
        log("zone error: " .. tostring(err))
    end
end

---------------------------------------------------------------------------------------------------
-- Événements.
-- OnLoadedMapZones (IsoWorld.init @3251) : la carte est chargée (pièces de toutes les cellules : CreateStep2 @3089).
-- Avant la 0.2.0, ce travail se faisait à OnInitGlobalModData (@2863), trop tôt pour lire les bâtiments ; le ModData
-- global, lui, est déjà là (GlobalModData.init @2860). Rattrapé à la première minute de jeu si l'événement n'est pas
-- venu (S.everyMinute).
function S.onMapReady()
    if S.ready then return end
    S.mapReady = true
    S.choose()
    S.ready = true
    S.safeZone(S.plan())                 -- 0.4.0 : la zone KV_Site (section 7)
end

local firstMinute = true
function S.everyMinute()
    if firstMinute then
        firstMinute = false
        if not S.ready then S.onMapReady() end
        S.sweep()
    end
    S.processUnits()
    local d, p = data(), nil
    if d.started then p = S.plan() end
    if p then S.dropOrphans(p, d) end
    S.checkK7()
    S.serviceAll()
end

function S.everyTenMinutes()
    -- 0.7.2 : option « Site du crash » rallumée en pleine partie : l'endroit n'est choisi qu'au chargement de la carte
    if S.mapReady and data().spot == nil and Site.enabled() then S.choose() end
    S.sweep()
end

function S.onTick()
    if S.queueSize() > 0 then S.drain(S.PER_TICK) end
end

-- 0.5.3 : le jeu du conducteur a dételé tout seul la remorque du convoi (choc dans l'attelage, règle de toutes les
-- remorques du jeu : Bullet.onVehicleConstraintImpulse -> BaseVehicle.breakConstraintOnServer -> commande « vehicle » /
-- « detachTrailerSpontaneous », que VehicleCommands.lua du jeu traite : dételage chez tout le monde). Une ligne dans le
-- journal du serveur, pour les rapports de bug ; rien d'autre (le conducteur est prévenu avant un virage trop serré ou
-- une marche arrière rapide, KV_ConvoyWarn.lua). Le choc n'est pas toujours un virage : en partie hébergée, le
-- 05/12/2026, une remorque posée de travers sur un sol inégal (penchée de 3 à 4°) s'est dételée à l'arrêt 2 s après le
-- démarrage du conducteur ; posée sur un sol dégagé, elle est restée attelée. En solo, le jeu n'envoie pas cette commande.
function S.onVehicleCommand(module, command, player, args)
    if module ~= "vehicle" or command ~= "detachTrailerSpontaneous" then return end
    local v = type(args) == "table" and type(args.vehicle) == "number" and getVehicleById(args.vehicle) or nil
    if v == nil then return end
    local name = v:getScriptName()
    if name ~= S.CONVOY.tractor and name ~= S.CONVOY.trailer then return end
    log(string.format("convoy: the game unhitched the trailer by itself (shock in the hitch, the rule of every game "
        .. "trailer), driver %s, %s at %d,%d; hitch it again with the vehicle menu", tostring(player and player:getUsername()),
        tostring(name), math.floor(v:getX()), math.floor(v:getY())))
end

-- Commandes des joueurs (multijoueur).
-- « siteReveal » : le joueur vient de lire le rapport de la Zone Juliette (KV_LoreClient.lua) ; il le tient encore
-- dans son inventaire. Sans le rapport, pas de réponse (un client modifié ne peut pas demander l'endroit).
S.REPORT = "KnoxVisitor.JulietReport"

function S.onClientCommand(module, command, player, args)
    if module ~= Site.MODULE then return end
    if command == S.DEBUG_CONVOY then
        S.onConvoyDebug(player, args)
    elseif command == "siteReveal" then
        local inv = player and player:getInventory()
        if inv and inv:containsTypeRecurse(S.REPORT) then
            S.sendReveal(player)
        else
            log("siteReveal refused (no report) for " .. tostring(player and player:getUsername()))
        end
    end
end

Events.OnLoadedMapZones.Add(S.onMapReady)
Events.LoadGridsquare.Add(S.onLoadGridsquare)
Events.OnTick.Add(S.onTick)
KV.everyMinute(S.everyMinute)
Events.OnWeaponSwingHitPoint.Add(S.onShot)
Events.EveryTenMinutes.Add(S.everyTenMinutes)
Events.OnClientCommand.Add(S.onClientCommand)
Events.OnClientCommand.Add(S.onVehicleCommand)
