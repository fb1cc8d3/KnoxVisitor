-- Banc hors jeu du site du crash de Knox Visitor (site v2 ; repris du banc de Retro Ray Gun 0.3.0) : le plan des
-- trois tailles aux 9 endroits, la construction case par case au fil du chargement (LoadGridsquare, marque par case,
-- jamais deux fois), la piste, le sol brûlé sans damier, les camions, les zombies par zone, la caisse K-7, le Rayon et
-- la Lame du Visiteur, la soucoupe (lot « soucoupe ») ou son repli, la marque sur la carte, l'infobulle, les options,
-- les traductions, la tenue des soldats.
-- Intégration 0.1.0 : le banc charge les vrais fichiers des quatre lots (port, lame, soucoupe et props, coeur) ; deux
-- cas d'intégration (site L entier en solo et sur un serveur avec 2 joueurs ; infobulles, menu [KV debug],
-- rechargement) ; un processus peut sauter des fichiers (Process.without) ou les charger dans l'ordre inverse
-- (Process.reverse).
--
-- Le jeu est remplacé par un jeu simulé qui suit ce qui a été vérifié dans le code du jeu 42.22.2 (classes du jar
-- lues avec jd.py, fichiers media/, références pz-mod-docs/references/multijoueur.md) :
--   - chaque processus (solo, serveur, joueur) a son propre environnement Lua, comme Kahlua : ni next, ni
--     math.random ; ses événements, son ModData global (seul celui du serveur est sauvegardé), sa carte, son heure ;
--   - ordre de chargement : solo et joueur = shared/ puis client/ puis server/ ; serveur = shared/ puis server/ ;
--     en multijoueur, les fichiers de server/ tournent aussi chez les joueurs ;
--   - classes « strictes » : une méthode que le jeu n'a pas (ou que ce banc n'a pas vérifiée) plante avec son nom ;
--   - réseau : sendClientCommand → OnClientCommand du serveur au passage suivant ; sendServerCommand(joueur, …) →
--     ce joueur seul ; copie des arguments (table vide → nil) ; sendServerCommand ne fait rien en solo ;
--   - ce que le serveur pose n'arrive chez les joueurs que par les appels qui envoient (transmitCompleteItemToClients,
--     transmitRemoveItemFromSquare, AddWorldInventoryItem, sendAddItemToContainer, syncHandWeaponFields,
--     syncItemFields, sendRemoveItemFromContainer) ; tous ces appels ne font rien en solo ;
--   - addZombiesInOutfit crée de vrais zombies là où il tourne : ceux du serveur sont envoyés aux joueurs par le jeu,
--     ceux créés chez un joueur sont des fantômes que lui seul voit ; la tenue doit exister (clothing.xml du jeu ou
--     du mod) ; 0.4.0 : dans l'ordre du jeu (création, OnZombieCreate, fiche de la réserve, sexe, habillage), avec les
--     numéros de tenue (PersistentOutfits), une tenue sans version pour le sexe tiré = zombie nu, des vêtements
--     chargés quelques ticks après la première demande (nu jusque-là) ; les joueurs reçoivent le numéro de tenue ;
--   - 0.4.0 : les zones de la carte (registerZone, getZonesIntersecting, removeZone), enregistrées avec la carte, et
--     la tenue des zombies de la région tirée selon la zone (vraies tables ZombiesZoneDefinition du jeu et du mod) ;
--   - LoadGridsquare est déclenché pour chaque case chargée (IsoChunk.doLoadGridsquare), là où la case est chargée ;
--   - la ModData d'une case (IsoGridSquare.getModData) reste avec la carte ; le sol change par setSprite,
--     RemoveAttachedAnims, AttachExistingAnim et transmitUpdatedSpriteToClients (envoyé aux joueurs) ;
--   - addVehicleDebug(script, IsoDirections, nil, case) : script connu (jeu ou KV_Vehicles.txt), là où il tourne ;
--     case:getVehicleContainer() voit le véhicule sur ses cases ;
--   - la charge d'un tir n'est retirée que là où isClient() est faux (ISReloadWeaponAction.onShoot) ;
--   - noms de tuiles et d'objets vérifiés dans les fichiers du jeu installé (s'il est là).
--
-- Usage (Lua 5.4 ou 5.5) :
--   lua dev/test_site.lua [dossier media du mod]            tous les cas
--   lua dev/test_site.lua [dossier media] --mutations       chaque version cassée du mod doit faire échouer le banc

local MEDIA = "mod/Contents/mods/KnoxVisitor/42/media"
local RUN_MUTATIONS = false
local ONLY_MUTATION = nil   -- --mutation=N : seulement la mutation N (pour la mise au point)
ONLY_SCENARIO = nil         -- --scenario=texte : seulement ces scénarios (globale : 200 locales au plus en Lua)
for _, a in ipairs(arg) do
    if a:match("^%-%-mutation=%d+$") then RUN_MUTATIONS = true; ONLY_MUTATION = tonumber(a:match("%d+"))
    elseif a == "--mutations" then RUN_MUTATIONS = true
    elseif a:match("^%-%-scenario=") then ONLY_SCENARIO = a:sub(12)
    elseif a:sub(1, 2) ~= "--" then MEDIA = a end
end
MEDIA = MEDIA:gsub("/$", "")

local GAME = (os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media"

---------------------------------------------------------------------------------------------------
-- Outils
local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("a"); f:close()
    return s
end

local function listFiles(dir)
    local out = {}
    local p = io.popen('find "' .. dir .. '" -type f -name "*.lua" 2>/dev/null | sort')
    for line in p:lines() do table.insert(out, line) end
    p:close()
    return out
end

local function deepcopy(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local t = {}
    seen[v] = t
    for k, x in pairs(v) do t[deepcopy(k, seen)] = deepcopy(x, seen) end
    return t
end

-- Copie réseau des arguments d'une commande (règle § 2 de multijoueur.md) : table vide → nil ; fonctions et objets
-- du jeu retirés.
local function netcopy(v)
    if type(v) ~= "table" then
        if type(v) == "function" or type(v) == "userdata" then return nil end
        return v
    end
    if getmetatable(v) ~= nil then return nil end -- objet du jeu
    local t, n = {}, 0
    for k, x in pairs(v) do
        local c = netcopy(x)
        if c ~= nil then t[k] = c; n = n + 1 end
    end
    if n == 0 then return nil end
    return t
end

local FAILS = {}
local CURRENT = "?"
local function check(cond, msg)
    if not cond then
        error({ bench = true, msg = CURRENT .. " : " .. msg }, 2)
    end
end

---------------------------------------------------------------------------------------------------
-- Données vérifiées du jeu (si le jeu est installé) : noms de tuiles, objets vanilla, symboles de la carte.
local GAME_TILES, GAME_ITEMS, MAP_SYMBOLS, GAME_OUTFITS, GAME_VEHICLES = nil, nil, nil, nil, nil
-- 0.4.0 : sexes de chaque tenue du jeu (GAME_OUTFIT_SEX[nom] = { Male = vrai, Female = vrai }) et les définitions de
-- zones du jeu (media/lua/shared/NPCs/ZombiesZoneDefinition.lua), chargées dans chaque processus avant le mod
local GAME_OUTFIT_SEX, GAME_ZZD = nil, nil
-- propriétés des tuiles qui comptent pour le site (0.1.2) : sol plein, côté d'un fondu, pilier de mur ; finition du
-- camp : bords (WallN, WallWTrans, HoppableN...), coins, poteaux, panneaux (Facing, MoveType), gabions. Valeur de la
-- propriété (ou "" si vide).
local TILE_PROPS = {}
do
    local tdir = GAME .. "/tile_definitions/"
    local names = {}
    local found = false
    -- tiledefinitions_erosion : les tuiles d_generic_1_* (branches, cailloux, herbe sèche) du décor du cratère (0.1.2)
    for _, f in ipairs({ "newtiledefinitions.tiles.txt", "tiledefinitions_noiseworks.patch.tiles.txt",
                         "tiledefinitions_erosion.tiles.txt" }) do
        local s = readFile(tdir .. f)
        if s then
            found = true
            for n in s:gmatch("//%s*([%w_]+)%s*\n%s*tile") do names[n] = true end
            for n, body in s:gmatch("//%s*([%w_]+)%s*\n%s*tile%s*(%b{})") do
                if n:find("^floors_burnt_01_") or n:find("^blends_natural_01_") or n:find("^industry_") or
                    n:find("^location_military_tent_01_") or n:find("^overlay_grime_floor_01_") or n:find("^fencing_") or
                    n:find("^carpentry_02_") or n:find("^fixtures_bathroom_02_") or n:find("^fixtures_doors_fences_01_") or
                    n:find("^location_military_generic_01_") or n:find("^walls_burnt_01_") or
                    -- 0.1.3 : la guérite et le mirador (marches stairsBW/MW/TW, sols pleins, murs, garde-corps, lampes)
                    n:find("^fixtures_stairs_01_") or n:find("^fixtures_railings_01_") or n:find("^constructedobjects_01_") or
                    n:find("^walls_detailing_01_") or n:find("^walls_commercial_01_") or n:find("^roofs_03_") or
                    n:find("^floors_interior_tilesandwood_01_") or n:find("^location_shop_mall_01_") or
                    n:find("^lighting_outdoor_01_") or n:find("^overlay_grime_wall_01_") or
                    -- 0.4.0 : le barrage de police (cônes, barrières de chantier)
                    n:find("^street_decoration_01_") or n:find("^construction_01_") then
                    local pr = TILE_PROPS[n] or {}    -- le correctif (patch) complète la tuile, comme le jeu
                    for k, val in body:gmatch("\n%s*([%w_]+)%s*=[ \t]*([^\n]*)") do pr[k] = val:gsub("%s+$", "") end
                    TILE_PROPS[n] = pr
                end
            end
        end
    end
    if found then GAME_TILES = names end
    local p = io.popen('find "' .. GAME .. '/scripts" -type f -name "*.txt" 2>/dev/null')
    local items, any = {}, false
    for path in p:lines() do
        local s = readFile(path)
        if s then
            local module = s:match("module%s+([%w_]+)") or "Base"
            for name in s:gmatch("\n%s*item%s+([%w_]+)%s*\n") do items[module .. "." .. name] = true; any = true end
        end
    end
    p:close()
    if any then GAME_ITEMS = items end
    local cx = readFile(GAME .. "/clothing/clothing.xml")
    if cx then
        GAME_OUTFITS = {}
        for n in cx:gmatch("<m_Name>([^<]+)</m_Name>") do GAME_OUTFITS[n] = true end
        GAME_OUTFIT_SEX = {}
        for sex, body in cx:gmatch("<m_(%a+)Outfits>(.-)</m_%a+Outfits>") do
            local nm = body:match("<m_Name>([^<]+)</m_Name>")
            if nm then GAME_OUTFIT_SEX[nm] = GAME_OUTFIT_SEX[nm] or {}; GAME_OUTFIT_SEX[nm][sex] = true end
        end
    end
    GAME_ZZD = readFile(GAME .. "/lua/shared/NPCs/ZombiesZoneDefinition.lua")
    local pv = io.popen('find "' .. GAME .. '/scripts" -type f -name "*.txt" 2>/dev/null')
    local vs, anyV = {}, false
    for path in pv:lines() do
        local t = readFile(path)
        if t and t:find("vehicle", 1, true) then
            local module = t:match("module%s+([%w_]+)") or "Base"
            for name in t:gmatch("\n%s*vehicle%s+([%w_]+)%s*\n") do vs[module .. "." .. name] = true; anyV = true end
        end
    end
    pv:close()
    if anyV then GAME_VEHICLES = vs end
    local ms = readFile(GAME .. "/lua/shared/Definitions/MapSymbolDefinitions.lua")
    if ms then
        MAP_SYMBOLS = {}
        for n in ms:gmatch('addTexture%("([%w_]+)"') do MAP_SYMBOLS[n] = true end
    end
end

-- Scripts d'objets du mod : item Nom { clé = valeur, ... }
local function parseItems(src)
    local items = {}
    src = src:gsub("/%*.-%*/", "")
    local module = src:match("module%s+([%w_]+)")
    for name, body in src:gmatch("item%s+([%w_]+)%s*(%b{})") do
        local t = {}
        for k, v in body:gmatch("([%w_]+)%s*=%s*([^,\n]-)%s*,") do t[k] = v end
        items[module .. "." .. name] = t
    end
    return items
end
-- 0.4.0 : les fichiers de données du mod (media/...) passent par mediaFile ; une mutation « media/... » en donne une
-- version modifiée (PATCHED_MEDIA), relue au début de chaque passage (loadModItems, loadModOutfits dans runAll).
local PATCHED_MEDIA = nil -- { [chemin relatif à media/] = contenu modifié }
local function mediaFile(rel)
    if PATCHED_MEDIA and PATCHED_MEDIA[rel] then return PATCHED_MEDIA[rel] end
    return readFile(MEDIA .. "/" .. rel)
end
-- tous les objets du mod (KV_Items.txt, les papiers de KV_Lore.txt, la Lame de KV_Blade.txt, le Coeur de
-- KV_VisitorCore.txt, la combinaison NBC de KV_Clothing.txt...)
local MOD_ITEMS = {}
local loadModItems
do
    local files = {}   -- chemins relatifs à media/
    local p = io.popen('find "' .. MEDIA .. '/scripts" -type f -name "*.txt" 2>/dev/null | sort')
    for path in p:lines() do table.insert(files, path:sub(#MEDIA + 2)) end
    p:close()
    loadModItems = function()
        for k in pairs(MOD_ITEMS) do MOD_ITEMS[k] = nil end
        for _, rel in ipairs(files) do
            for k, v in pairs(parseItems(mediaFile(rel) or "")) do MOD_ITEMS[k] = v end
        end
    end
end
loadModItems()
-- modèles de sprite du mod (blocs « spriteModel Nom » : soucoupe et props), pour IsoObject:setSpriteModelName
local MOD_SPRITE_MODELS = {}
do
    local p = io.popen('find "' .. MEDIA .. '/scripts" -type f -name "*.txt" 2>/dev/null | sort')
    for path in p:lines() do
        local t = readFile(path) or ""
        local module = t:match("module%s+([%w_]+)") or "Base"
        for name in t:gmatch("\n%s*spriteModel%s+([%w_]+)") do MOD_SPRITE_MODELS[module .. "." .. name] = true end
    end
    p:close()
end
-- véhicules du mod (KV_Vehicles.txt, KV_Convoy.txt : module Base) et tenues du mod (media/clothing/clothing.xml).
-- 0.2.0 : la géométrie des véhicules du convoi (KV_Convoy.txt, scale = 1.0 : en cases) sert au jeu simulé : boîte
-- extents centrée sur centerOfMassOffset (BaseVehicle.testCollisionWithVehicle, IsoGridSquare.getVehicleContainer),
-- attaches (BaseVehicle.canAttachTrailer), neverSpawnKey, roues (pièces des pneus).
local MOD_VEHICLES = {}
local VEHICLE_GEOM = {}
local function numbers(s)
    local t = {}
    for v in (s or ""):gmatch("[-%d%.]+") do table.insert(t, tonumber(v)) end
    return t
end
do
    local p = io.popen('find "' .. MEDIA .. '/scripts" -type f -name "*.txt" 2>/dev/null | sort')
    for path in p:lines() do
        local t = (readFile(path) or ""):gsub("/%*.-%*/", "")
        local module = t:match("module%s+([%w_]+)") or "?"
        for name, body in t:gmatch("\n%s*vehicle%s+([%w_]+)%s*(%b{})") do
            local full = module .. "." .. name
            MOD_VEHICLES[full] = body
            if path:find("KV_Convoy%.txt$") then
                local flat = body:sub(2, -2):gsub("%b{}", "")       -- clés du véhicule seulement (pas des sous-blocs)
                local g = { extents = numbers(flat:match("\n%s*extents%s*=%s*([^,\n]+),")),
                            com = numbers(flat:match("centerOfMassOffset%s*=%s*([^,\n]+),")),
                            neverSpawnKey = flat:find("neverSpawnKey%s*=%s*true") ~= nil, att = {}, wheels = {} }
                for an, ab in body:gmatch("attachment%s+([%w_]+)%s*(%b{})") do
                    g.att[an] = { offset = numbers(ab:match("offset%s*=%s*([^,\n]+),")), canAttach = ab:match("canAttach%s*=%s*([%w_]+)") }
                end
                for wn in body:gmatch("wheel%s+([%w_]+)%s*%b{}") do table.insert(g.wheels, wn) end
                g.skins = 0                                          -- 0.6.0 : peintures (blocs skin)
                for _ in body:gmatch("\n%s*skin%s*%b{}") do g.skins = g.skins + 1 end
                g.trunk = body:find("template%s*=%s*Trunk/part/TrailerTrunk") ~= nil   -- 0.6.0 : coffre de remorque
                -- 15/12/2026 : la pièce du coffre complétée par l'init de KV_ConvoyCargoPart.lua (convoi d'avant la 0.6.0)
                local tb = body:match("part%s+TrailerTrunk%s*(%b{})") or ""
                g.trunkInit = tb:find("init%s*=%s*KnoxVisitor%.ConvoyCargoPart%.init%s*,") ~= nil
                VEHICLE_GEOM[full] = g
            end
        end
    end
    p:close()
end
local MOD_OUTFITS = {}
local function loadModOutfits()
    for k in pairs(MOD_OUTFITS) do MOD_OUTFITS[k] = nil end
    local x = mediaFile("clothing/clothing.xml") or ""
    for sex, body in x:gmatch("<m_(%a+)Outfits>(.-)</m_%a+Outfits>") do
        local name = body:match("<m_Name>([^<]+)</m_Name>")
        if name then MOD_OUTFITS[name] = MOD_OUTFITS[name] or {}; MOD_OUTFITS[name][sex] = body end
    end
end
loadModOutfits()
-- 0.4.0, « tous les types de militaires » (choix du joueur du 02/12/2026) : les tenues de nos zombies du site, du poste,
-- et les parts voulues (%) des tenues du site et de la zone KV_Site (soldats en casque 45, dont les officiers du site ;
-- masques à gaz 18 ; combinaisons kaki de l'armée 22 ; combinaisons jaunes du jeu 15)
local W = {
    -- 0.4.1 (essai du joueur du 03/12/2026 : des soldats en culotte) : les soldats dans la tenue de base du jeu
    -- (ArmyCamoGreen, 63 % avec les officiers), plus de KV_ArmyCombat ni de KV_ArmyNBC (masques à gaz)
    SITE = { ArmyCamoGreen = true, ArmyServiceUniform = true, HazardSuit = true, KV_HazmatArmy = true },
    POST = { ArmyCamoGreen = true, ArmyServiceUniform = true, HazardSuit = true, KV_HazmatArmy = true, Ghillie = true },
    SHARES = { ArmyCamoGreen = 63, KV_HazmatArmy = 22, HazardSuit = 15 },
    MIXED = { ["HazardSuit>KV_HazmatArmy"] = true },   -- seul changement permis
    round = function(v) return math.floor(v + 0.5) end,
}

-- 0.4.0 : les numéros de tenue du jeu (PersistentOutfits, 42.22.2) : index du nom dans la liste triée des tenues
-- (PersistentOutfits.init @82-105, initOutfit @44-54) x 65536 + graine 1 à 500 (pickOutfitMale/Female @18-56), bit 31
-- = femme ; 0 = pas de version de la tenue pour ce sexe (pickOutfitFemale @12-17). Sexes : clothing.xml du jeu et du
-- mod (sans le jeu installé : les deux, sauf Ghillie, homme seulement dans 42.22.2).
local FALLBACK_SEX = { Ghillie = { Male = true } }
local function outfitSexes(name)
    local mo = MOD_OUTFITS[name]
    if mo then return { Male = mo.Male ~= nil, Female = mo.Female ~= nil } end
    if GAME_OUTFIT_SEX then return GAME_OUTFIT_SEX[name] end    -- nil : tenue inconnue
    return FALLBACK_SEX[name] or { Male = true, Female = true }
end
local function hasSex(name, female)
    local sx = outfitSexes(name)
    if sx == nil then return false end
    if female then return sx.Female == true end
    return sx.Male == true
end
local OUTFIT_NAMES, OUTFIT_INDEX = {}, {}
do
    local seen = {}
    for nm in pairs(MOD_OUTFITS) do seen[nm] = true end
    for nm in pairs(GAME_OUTFIT_SEX or {}) do seen[nm] = true end
    for _, nm in ipairs({ "Generic01", "Generic02", "ArmyCamoGreen", "ArmyServiceUniform", "HazardSuit", "Ghillie",
                          "ArmyInstructor", "ArmyCamoDesert", "Agent", "KV_TestMarker" }) do seen[nm] = true end
    for nm in pairs(seen) do OUTFIT_NAMES[#OUTFIT_NAMES + 1] = nm end
    table.sort(OUTFIT_NAMES)
    for i, nm in ipairs(OUTFIT_NAMES) do OUTFIT_INDEX[nm] = i end
end
local FEMALE_BIT = 2147483648
local function outfitIdName(id)
    if id == nil or id == 0 then return nil end
    return OUTFIT_NAMES[(id % FEMALE_BIT) // 65536]
end
-- 0.5.6 : getPersistentOutfitID est un int Java signé : une femme (bit 31) a un numéro négatif
local function outfitIdFemale(id) return id ~= nil and id < 0 end
local function pickOutfitId(proc, name, female)
    if not OUTFIT_INDEX[name] or not hasSex(name, female) then return 0 end
    return OUTFIT_INDEX[name] * 65536 + proc:rand(500) + 1 - (female and FEMALE_BIT or 0)
end
-- Vêtements chargés de façon asynchrone (ClothingItemAssetManager.startLoading, FileTask) : ceux d'une tenue sont
-- prêts CLOTHES_TICKS ticks après la première demande dans ce processus ; avant, le zombie reste nu
-- (IsoZombie.dressInNamedOutfit @51-67). proc.syncClothes : tout est prêt tout de suite.
local CLOTHES_TICKS = 5
-- 0.4.0, vu en jeu le 02/12/2026 : environ 30 % des tirages (graines) de KV_ArmyCombat et KV_ArmyNBC laissent le zombie
-- nu, toujours le même pour une graine donnée (« 0 re-dressed » avec le même numéro). Ici : une graine sur trois, pour
-- ces deux tenues seulement (les tenues du jeu et KV_HazmatArmy, vues habillées, ne le font pas).
local BAD_SEED_OUTFITS = { KV_ArmyCombat = true, KV_ArmyNBC = true }
local function badSeed(id)
    local name = outfitIdName(id)
    return BAD_SEED_OUTFITS[name] == true and (id % 65536) % 3 == 0
end
local function clothesReady(proc, name)
    if proc == nil or proc.syncClothes then return true end
    proc.clothesAt = proc.clothesAt or {}
    local t = proc.tick or 0
    if proc.clothesAt[name] == nil then proc.clothesAt[name] = t + CLOTHES_TICKS end
    return t >= proc.clothesAt[name]
end

---------------------------------------------------------------------------------------------------
-- Classes strictes du jeu simulé.
local Classes = {}
local function Class(name, parent)
    local c = { name = name, methods = {}, parent = parent }
    c.mt = {
        __index = function(o, k)
            if type(k) == "string" and k:sub(1, 1) == "_" then return nil end -- champ interne du banc
            local cls = c
            while cls do
                local m = cls.methods[k]
                if m ~= nil then return m end
                cls = cls.parent
            end
            error("API absente du jeu simulé : " .. name .. ":" .. tostring(k), 2)
        end,
    }
    function c.make(fields)
        fields = fields or {}
        fields.__class = c
        return setmetatable(fields, c.mt)
    end
    Classes[name] = c
    return c
end

local function instanceOf(o, name)
    if type(o) ~= "table" then return false end
    local c = rawget(o, "__class")
    while c do
        if c.name == name then return true end
        c = c.parent
    end
    return false
end

local ArrayList = Class("ArrayList")
function ArrayList.methods:size() return #self.t end
function ArrayList.methods:get(i)
    if i < 0 or i >= #self.t then error("ArrayList.get hors limites : " .. tostring(i), 2) end
    return self.t[i + 1]
end
function ArrayList.methods:isEmpty() return #self.t == 0 end
local function list(t) return ArrayList.make({ t = t or {} }) end

-- Réseau du jeu simulé (déclaré ici : les véhicules simulés envoient aussi aux joueurs).
local NET = { toServer = {}, toClient = {} }
local SERVER = nil      -- processus serveur courant (multijoueur)
local CLIENTS = {}      -- processus joueurs connectés

---------------------------------------------------------------------------------------------------
-- Véhicules simulés (0.2.0, le convoi) : seulement les appels vérifiés dans le jeu 42.22.2 (Umbrella BaseVehicle.lua,
-- VehiclePart.lua, VehicleDoor.lua, DrainableComboItem.lua ; jar : addVehicleDebug, setAngles, canAttachTrailer,
-- addPointConstraint, VehicleManager.attachTowing). Les autres véhicules (camions du site) n'ont que getModData.
local Vehicle = Class("BaseVehicle")
local VPart = Class("VehiclePart")
local VDoor = Class("VehicleDoor")
local PartItem = Class("DrainableComboItem")
-- Vehicle.gloveboxLoot (banc, 15/12/2026) : objet mis dans la boîte à gants d'un tracteur à sa création
Class("Vector3f")
function Classes.Vector3f.methods:x() return self._x end
function Classes.Vector3f.methods:y() return self._y end
function Classes.Vector3f.methods:z() return self._z end
local VEHICLE_ERRORS = {}      -- appels interdits vus (véhicule fantôme, attelage chez un joueur...)
local HITCH_REFUSED = false    -- banc : canAttachTrailer répond non (repli « dételés, alignés »)
local INVALID_PLACE = {}       -- banc : [script] = vrai : le jeu ne met pas ce véhicule dans le monde (place non valide)

function Vehicle.methods:getModData() return self._md end
-- BaseVehicle.getSquare : la case sous le véhicule (getCell():getGridSquare(x, y, z)), même hors du monde ;
-- BaseVehicle.getId : le numéro donné par addToWorld -> createPhysics, -1 avant (et hors du monde)
function Vehicle.methods:getSquare() return self._sq end
function Vehicle.methods:getId() return self._inWorld and self._id or -1 end
function Vehicle.methods:getX() return self._x end
function Vehicle.methods:getY() return self._y end
function Vehicle.methods:getAngleY() return self._yaw end
-- BaseVehicle.setAngles(x, y, z) : degrés ; ne fait rien si les angles entiers sont déjà les mêmes (@0-31)
function Vehicle.methods:setAngles(ax, ay, az)
    check(type(ax) == "number" and type(ay) == "number" and type(az) == "number", "setAngles(x, y, z) en degrés")
    if not self._inWorld then table.insert(VEHICLE_ERRORS, "setAngles sur un véhicule hors du monde") end
    self._yaw = ay % 360; self._pitch = ax; self._roll = az
    self._setAngles = (self._setAngles or 0) + 1
end
function Vehicle.methods:getPartCount() return #self._parts end
function Vehicle.methods:getPartByIndex(i) return self._parts[i + 1] end
function Vehicle.methods:getPartById(id)
    for _, part in ipairs(self._parts) do if part._id == id then return part end end
    return nil
end
local function vehicleTransmit(v, what)
    v._transmits = v._transmits or {}
    v._transmits[what] = (v._transmits[what] or 0) + 1
end
function Vehicle.methods:transmitPartCondition(part) vehicleTransmit(self, "condition") end
function Vehicle.methods:transmitPartModData(part) vehicleTransmit(self, "modData") end
function Vehicle.methods:transmitPartUsedDelta(part) vehicleTransmit(self, "usedDelta") end
function Vehicle.methods:transmitPartDoor(part) vehicleTransmit(self, "door") end
function Vehicle.methods:transmitRust() vehicleTransmit(self, "rust") end
-- 15/12/2026 : coffre d'un convoi d'avant la 0.6.0 (KV_ConvoyCargoPart.lua) : BaseVehicle.transmitModData,
-- transmitPartItem, isRemovedFromWorld (zone déchargée : banc, _removed)
function Vehicle.methods:transmitModData() vehicleTransmit(self, "vehicleModData") end
function Vehicle.methods:transmitPartItem(part) vehicleTransmit(self, "partItem") end
function Vehicle.methods:isRemovedFromWorld() return self._removed == true or not self._inWorld end
-- 15/12/2026 : convoi d'avant la 0.6.0 (S.refitOldConvoy) : vecteur avant et attaches dans le monde (Vector3f : x, z
-- du vecteur avant = x, y du monde ; mesuré au banc : cap N -> 0, -1), sièges, moteur, clé, retrait du véhicule.
-- BaseVehicle.getForwardVector(Vector3f), getAttachmentWorldPos(nom, Vector3f), getMaxPassengers, getCharacter(siège),
-- isEngineRunning, isKeysInIgnition, getEngineQuality / Loudness / Power, setEngineFeature, getKeyId, setKeyId,
-- isHotwiredBroken, getRust, permanentlyRemove (sur un serveur, retiré aussi chez les joueurs).
function Vehicle.methods:getForwardVector(out)
    local t = math.rad(self._yaw)
    out._x, out._y, out._z = math.sin(t), 0, math.cos(t)
    return out
end
-- 0.6.5 : BaseVehicle.getZ (niveau) et getWorldPos(x, y, z, Vector3f) : un point du repère du véhicule (x : +gauche,
-- y : hauteur, z : +avant) dans le monde, x() et y() = x, y du monde (KV_ConvoyRamps.lua, R.world ; même convention que
-- dev/test_rampes.lua). La gauche d'un véhicule qui roule vers le sud (+y) est l'est (+x).
function Vehicle.methods:getZ() return self._z or 0 end
function Vehicle.methods:getWorldPos(lx, ly, lz, out)
    if type(lx) ~= "number" or type(ly) ~= "number" or type(lz) ~= "number" or out == nil then
        error("getWorldPos : arguments", 2)
    end
    local t = math.rad(self._yaw or 0)
    local fx, fy = math.sin(t), math.cos(t)
    out._x = self._x + fx * lz + fy * lx
    out._y = self._y + fy * lz - fx * lx
    out._z = ly
    return out
end
function Vehicle.methods:getMaxPassengers() return 2 end
function Vehicle.methods:getCurrentSpeedKmHour() return 0 end      -- à l'arrêt (KV_ConvoyAxle.lua, chez un joueur)
function Vehicle.methods:isInArea(area, chr) return false end      -- personne au pied des rampes (KV_ConvoyRampsClient.lua)
function Vehicle.methods:getCharacter(seat) return self._seats ~= nil and self._seats[seat] or nil end
function Vehicle.methods:isEngineRunning() return self._engineRunning == true end
function Vehicle.methods:isKeysInIgnition() return self._keysIn == true end
function Vehicle.methods:getEngineQuality() return self._engine and self._engine[1] or 100 end
function Vehicle.methods:getEngineLoudness() return self._engine and self._engine[2] or 30 end
function Vehicle.methods:getEnginePower() return self._engine and self._engine[3] or 700 end
function Vehicle.methods:setEngineFeature(q, l, f)
    check(type(q) == "number" and type(l) == "number" and type(f) == "number", "setEngineFeature(qualité, bruit, puissance)")
    self._engine = { q, math.floor(l * 0.37037), f }                    -- comme le jeu 42.23 (VehicleEngine)
end
function Vehicle.methods:getKeyId() return self._keyId or -1 end
function Vehicle.methods:setKeyId(k) check(type(k) == "number", "setKeyId(nombre)"); self._keyId = k end
function Vehicle.methods:isHotwiredBroken() return self._hotwiredBroken == true end
function Vehicle.methods:getRust() return self._rust or 0 end
function Vehicle.methods:permanentlyRemove()
    local proc = self._proc
    check(proc and proc.kind ~= "client", "permanentlyRemove chez un joueur")
    for i, o in ipairs(proc.vehicles or {}) do if o == self then table.remove(proc.vehicles, i); break end end
    self._removed, self._inWorld = true, false
    proc.removedVehicles = (proc.removedVehicles or 0) + 1
    if proc.kind == "server" then
        for _, cl in ipairs(CLIENTS) do table.insert(cl.inbox, { kind = "vehicleRemove", id = self._id }) end
    end
end
function Vehicle.methods:setRust(r) check(type(r) == "number" and r >= 0 and r <= 1, "setRust(0 à 1)"); self._rust = r end
function Vehicle.methods:setAlarmed(b) self._alarmed = b == true end
-- 0.6.0 : peintures (BaseVehicle.getSkinCount, getSkinIndex, setSkinIndex, transmitSkinIndex, updateSkin ; le jeu :
-- VehicleCommands.lua, setSkinIndex puis transmitSkinIndex sur le serveur)
function Vehicle.methods:getSkinCount() local g = VEHICLE_GEOM[self._script]; return g and g.skins or 0 end
function Vehicle.methods:getSkinIndex() return self._skin or 0 end
function Vehicle.methods:setSkinIndex(i)
    check(type(i) == "number" and i == math.floor(i) and i >= 0 and i < self:getSkinCount(), "setSkinIndex(0 à getSkinCount() - 1)")
    self._skin = i
end
function Vehicle.methods:transmitSkinIndex() vehicleTransmit(self, "skin") end
function Vehicle.methods:updateSkin()
    if self._proc and self._proc.kind == "server" then table.insert(VEHICLE_ERRORS, "updateSkin sur un serveur dédié") end
    self._skinUpdated = (self._skinUpdated or 0) + 1
end
-- BaseVehicle.cheatHotwire(hotwired, broken) (la triche de mécanique du jeu, VehicleCommands.cheatHotwire)
function Vehicle.methods:cheatHotwire(h, b) self._hotwired = h == true; self._hotwiredBroken = b == true end
function Vehicle.methods:isHotwired() return self._hotwired == true end
function Vehicle.methods:getVehicleTowing() return self._towing end
function Vehicle.methods:getVehicleTowedBy() return self._towedBy end
-- 0.4.0 (option d'essai « sit at the wheel ») : nom du script, sièges, entrée (BaseVehicle.enter -> setPassenger)
function Vehicle.methods:getScriptName() return self._script end
function Vehicle.methods:isSeatOccupied(seat) return self._seats ~= nil and self._seats[seat] ~= nil end
function Vehicle.methods:enter(seat, chr)
    self._seats = self._seats or {}
    self._seats[seat] = chr
    chr._vehicle = self
    return true
end
function Vehicle.methods:setCharacterPosition(chr, seat, pos) self._charPos = pos end
function Vehicle.methods:transmitCharacterPosition(seat, pos) vehicleTransmit(self, "charPos") end
function Vehicle.methods:playPassengerAnim(seat, anim) self._anim = anim end

-- Point d'une attache dans le monde : origine + attache tournée du lacet (lacet 0 : +Z du véhicule vers le sud ;
-- +X du véhicule = gauche).
local function attachWorld(v, name)
    local g = VEHICLE_GEOM[v._script]
    local a = g and g.att[name]
    if not a then return nil end
    local t = math.rad(v._yaw)
    local ax, az = a.offset[1], a.offset[3]
    return v._x + ax * math.cos(t) + az * math.sin(t), v._y - ax * math.sin(t) + az * math.cos(t), a.offset[2]
end
-- 15/12/2026 : BaseVehicle.getAttachmentWorldPos(nom, Vector3f) (S.oldConvoyTractor)
function Vehicle.methods:getAttachmentWorldPos(name, out)
    local x, y, h = attachWorld(self, name)
    check(x ~= nil, "getAttachmentWorldPos : attache inconnue " .. tostring(name))
    out._x, out._y, out._z = x, y, h
    return out
end
-- Coins de la boîte extents (centrée sur centerOfMassOffset), dans le monde.
local function vehicleCorners(v)
    local g = VEHICLE_GEOM[v._script]
    local t = math.rad(v._yaw)
    local out = {}
    for _, c in ipairs({ { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } }) do
        local lx = g.com[1] + c[1] * g.extents[1] / 2
        local lz = g.com[3] + c[2] * g.extents[3] / 2
        table.insert(out, { v._x + lx * math.cos(t) + lz * math.sin(t), v._y - lx * math.sin(t) + lz * math.cos(t) })
    end
    return out
end
local function polysOverlap(a, b)   -- séparation sur les axes des côtés (deux rectangles)
    for _, poly in ipairs({ a, b }) do
        for i = 1, 4 do
            local p1, p2 = poly[i], poly[i % 4 + 1]
            local nx, ny = p2[2] - p1[2], p1[1] - p2[1]
            local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
            for _, q in ipairs(a) do local d = q[1] * nx + q[2] * ny; amin = math.min(amin, d); amax = math.max(amax, d) end
            for _, q in ipairs(b) do local d = q[1] * nx + q[2] * ny; bmin = math.min(bmin, d); bmax = math.max(bmax, d) end
            if amax <= bmin or bmax <= amin then return false end
        end
    end
    return true
end
local function insidePoly(poly, x, y)
    local sgn = nil
    for i = 1, 4 do
        local p1, p2 = poly[i], poly[i % 4 + 1]
        local c = (p2[1] - p1[1]) * (y - p1[2]) - (p2[2] - p1[2]) * (x - p1[1])
        if sgn == nil then sgn = c >= 0 elseif (c >= 0) ~= sgn then return false end
    end
    return true
end
-- BaseVehicle.canAttachTrailer(@0-446) : pas déjà attelés, attaches présentes, canAttach des deux côtés, à peu près
-- alignés (|cos| >= 0,6), distance des attaches < 1 case si un des noms contient « Trailer » (sinon < 2).
function Vehicle.methods:canAttachTrailer(other, a, b)
    check(other and other.__class == Vehicle and type(a) == "string" and type(b) == "string", "canAttachTrailer(véhicule, attache, attache)")
    if HITCH_REFUSED then return false end
    if self._towing or self._towedBy or other._towing or other._towedBy then return false end
    local ga, gb = VEHICLE_GEOM[self._script], VEHICLE_GEOM[other._script]
    if not (ga and gb and ga.att[a] and gb.att[b]) then return false end
    if ga.att[a].canAttach and ga.att[a].canAttach ~= b then return false end
    if gb.att[b].canAttach and gb.att[b].canAttach ~= a then return false end
    if math.abs(math.cos(math.rad(self._yaw - other._yaw))) < 0.6 then return false end
    local x1, y1, h1 = attachWorld(self, a)
    local x2, y2, h2 = attachWorld(other, b)
    local d2 = (x1 - x2) ^ 2 + (y1 - y2) ^ 2 + (h1 - h2) ^ 2
    local trailer = self._script:find("Trailer") or other._script:find("Trailer")
    return d2 < (trailer and 1 or 4)
end
-- BaseVehicle.addPointConstraint(joueur, véhicule, attache, attache) : ne vérifie PAS canAttachTrailer ; avec un
-- joueur, il doit être à 10 cases au plus ; sur le serveur, VehicleManager.attachTowing note l'attelage et envoie
-- VehicleTowingAttach à tous les joueurs connectés.
function Vehicle.methods:addPointConstraint(player, other, a, b)
    check(other and other.__class == Vehicle and type(a) == "string" and type(b) == "string", "addPointConstraint(joueur, véhicule, attache, attache)")
    local proc = self._proc
    if proc.kind == "client" then table.insert(VEHICLE_ERRORS, "attelage fait chez un joueur") end
    if player ~= nil then table.insert(VEHICLE_ERRORS, "attelage avec un joueur (contrôle de distance)") end
    self._towing, other._towedBy = other, self
    self._towAtt = { a, b }
    if proc.kind == "server" then
        proc.towed = proc.towed or {}
        proc.towed[self._id] = other._id
        for _, cl in ipairs(CLIENTS) do table.insert(cl.inbox, { kind = "towing", a = self._id, b = other._id }) end
    end
end

function VPart.methods:getId() return self._id end
function VPart.methods:getInventoryItem() return self._item end
function VPart.methods:getCondition() return self._cond end
function VPart.methods:setCondition(n)
    check(type(n) == "number" and n >= 0 and n <= 100, "VehiclePart:setCondition(0 à 100)")
    self._cond = n
end
function VPart.methods:getContainerCapacity() return self._capacity end
function VPart.methods:getContainerContentAmount() return self._amount end
function VPart.methods:setContainerContentAmount(n)
    check(type(n) == "number" and n >= 0 and n <= self._capacity, "setContainerContentAmount(0 à la capacité)")
    self._amount = n
end
function VPart.methods:getDoor() return self._door end
function VPart.methods:getItemContainer() return self._container end      -- 0.6.0 : coffre de la remorque
-- 0.6.1 : VehiclePart.getItemType (liste itemType du script) et InventoryItem.getFullType : la radio amateur du
-- tracteur (KV_ConvoyHam.lua, lue par giveState ; ses cas : dev/test_radio.lua)
function VPart.methods:getItemType() return list(self._itemTypes or {}) end
function VPart.methods:setInventoryItem(item)       -- 15/12/2026 : objet repris de l'ancien tracteur, ou nil
    check(item == nil or instanceOf(item, "DrainableComboItem"), "VehiclePart:setInventoryItem(objet de pièce ou nil)")
    self._item = item
end
function VDoor.methods:setOpen(b) self._open = b == true end
function VDoor.methods:setLocked(b) self._locked = b == true end
function VDoor.methods:setLockBroken(b) self._broken = b == true end
function VDoor.methods:isLocked() return self._locked end
function PartItem.methods:setUsedDelta(d) check(type(d) == "number" and d >= 0 and d <= 1, "setUsedDelta(0 à 1)"); self._delta = d end
function PartItem.methods:getUsedDelta() return self._delta end
function PartItem.methods:getFullType() return self._fullType end

-- Pièces d'un véhicule du convoi à sa création (briques vanilla de KV_Convoy.txt) ; addVehicleDebug les met en bon
-- état (setGeneralPartCondition(1.3, 10)), essence et batterie au hasard, portes verrouillées une fois sur deux
-- (Vehicles.Create.Door, LockedCar par défaut), alarme possible.
local function makeParts(proc, full)
    local g = VEHICLE_GEOM[full]
    local parts = {}
    local function add(id, extra)
        local part = VPart.make({ _id = id, _cond = 100, _item = PartItem.make({ _delta = 1 }) })
        for k, v in pairs(extra or {}) do part[k] = v end
        table.insert(parts, part)
        return part
    end
    if not g then return parts end
    for _, w in ipairs(g.wheels) do add("Tire" .. w); add("Suspension" .. w) end
    if full:find("Tractor") then
        for _, w in ipairs(g.wheels) do add("Brake" .. w) end
        for _, id in ipairs({ "Engine", "Muffler", "EngineDoor", "Heater", "GloveBox", "SeatFrontLeft", "SeatFrontRight",
                              "Windshield", "WindowFrontLeft", "WindowFrontRight", "Radio", "HeadlightLeft", "HeadlightRight",
                              "HeadlightRearLeft", "HeadlightRearRight", "TruckBed" }) do add(id) end
        -- 0.6.1 : la radio amateur (gabarit Radio_HAM, Vehicles.Create.Radio_HAM : HamRadio1)
        local radio = nil
        for _, part in ipairs(parts) do if part._id == "Radio" then radio = part end end
        radio._itemTypes = { "Base.HamRadio1", "Base.HamRadio2", "Base.HamRadioMakeShift" }
        radio._item = PartItem.make({ _delta = 1, _fullType = "Base.HamRadio1" })
        add("GasTank", { _capacity = 100, _amount = proc:rand(100) })
        add("Battery", { _item = PartItem.make({ _delta = proc:rand(100) / 100 }) })
        local locked = true      -- le pire cas de Vehicles.Create.Door : verrouillées
        add("DoorFrontLeft", { _door = VDoor.make({ _locked = locked, _open = false }) })
        add("DoorFrontRight", { _door = VDoor.make({ _locked = locked, _open = false }) })
        table.insert(parts, VPart.make({ _id = "PassengerCompartment", _cond = 100 }))   -- sans objet
    end
    return parts
end

---------------------------------------------------------------------------------------------------
-- Le jeu simulé : processus, réseau, carte, objets.
local NEXT_ID = 0
local newMenu   -- menus du clic droit (plus bas)
local function newId() NEXT_ID = NEXT_ID + 1; return NEXT_ID end

-- Conteneurs des tuiles (propriété « container » des fichiers de tuiles du jeu, vérifiée avec
-- python3 -I dev/pz_tiles.py '<motif>' --props) : de toutes les tuiles posées par le site, seules celles-ci en ont.
-- La tente (camping_04_96 à _103) n'en a qu'un, sur _100 ; chaque case des abris en bâche a le sien (« shelter »).
local SPRITE_CONTAINER = {
    location_military_generic_01_0 = "militarycrate", location_military_generic_01_1 = "militarycrate",
    location_military_generic_01_8 = "militarycrate", location_military_generic_01_9 = "militarycrate",   -- grises (0.1.2)
    camping_04_100 = "tent", camping_04_119 = "tent", camping_04_4 = "tent", camping_04_23 = "tent",
    location_military_generic_01_22 = "militarylocker", location_military_generic_01_23 = "militarylocker",
    location_military_generic_01_30 = "militarylocker", location_military_generic_01_31 = "militarylocker",
    trashcontainers_01_24 = "smallbox", trashcontainers_01_26 = "smallbox", trashcontainers_01_27 = "smallbox",   -- cartons
    camping_03_8 = "shelter", camping_03_9 = "shelter", camping_03_14 = "shelter", camping_03_15 = "shelter",
}

local Sprite = Class("IsoSprite")
function Sprite.methods:getName() return self._name end

local Container = Class("ItemContainer")
local Item = Class("InventoryItem")
local HandWeapon = Class("HandWeapon", Item)
local IsoObject = Class("IsoObject")
local IsoTree = Class("IsoTree", IsoObject)
local Square = Class("IsoGridSquare")
local Zombie = Class("IsoZombie")
local Player = Class("IsoPlayer")
-- 0.4.0 : zone de la carte (zombie/iso/zones/Zone ; Umbrella Zone.lua) : nom, type, rectangle, étage
local ZoneC = Class("Zone")
function ZoneC.methods:getName() return self._name end
function ZoneC.methods:getType() return self._type end
function ZoneC.methods:getX() return self._x end
function ZoneC.methods:getY() return self._y end
function ZoneC.methods:getZ() return self._z end
function ZoneC.methods:getWidth() return self._w end
function ZoneC.methods:getHeight() return self._h end

local function newContainer(proc, kind, owner)
    return Container.make({ _proc = proc, _items = {}, _type = kind, _explored = false, _owner = owner, _id = newId() })
end

function Container.methods:getType() return self._type end
function Container.methods:setType(t) self._type = t end
function Container.methods:setExplored(b) self._explored = b end
function Container.methods:isExplored() return self._explored end
function Container.methods:getItems() return list(self._items) end
function Container.methods:isEmpty() return #self._items == 0 end     -- 15/12/2026 (KV_ConvoyCargoPart.lua)
function Container.methods:removeAllItems()        -- 15/12/2026 (S.refitOldConvoy : butin du tracteur neuf)
    for _, it in ipairs(self._items) do it._container = nil end
    self._items = {}
end

local makeItem -- défini plus bas
function Container.methods:AddItem(x)
    local item = x
    if type(x) == "string" then
        item = makeItem(self._proc, x)
        if not item then return nil end
    end
    if item._container then item._container:DoRemoveItem(item) end
    table.insert(self._items, item)
    item._container = self
    return item
end
function Container.methods:DoRemoveItem(item)
    for i, it in ipairs(self._items) do
        if it == item then table.remove(self._items, i); item._container = nil; return end
    end
end
local function collectRecurse(c, fullType, out)
    for _, it in ipairs(c._items) do
        if it._fullType == fullType then table.insert(out, it) end
        if it._inv then collectRecurse(it._inv, fullType, out) end
    end
    return out
end
function Container.methods:getAllTypeRecurse(fullType)
    check(fullType:find("%.") ~= nil, "getAllTypeRecurse doit recevoir le nom complet")
    return list(collectRecurse(self, fullType, {}))
end
function Container.methods:containsTypeRecurse(fullType)
    check(fullType:find("%.") ~= nil, "containsTypeRecurse doit recevoir le nom complet")
    return #collectRecurse(self, fullType, {}) > 0
end

function makeItem(proc, fullType)
    local known = MOD_ITEMS[fullType] or (GAME_ITEMS == nil) or GAME_ITEMS[fullType]
    if not known then return nil end -- le jeu rend nil pour un objet inconnu
    local s = MOD_ITEMS[fullType] or {}
    local cls = (s.ItemType == "base:weapon") and HandWeapon or Item
    local it = cls.make({ _proc = proc, _id = newId(), _fullType = fullType, _md = {},
        _ammo = 0, _maxAmmo = tonumber(s.MaxAmmo or "0") or 0,
        _condMax = tonumber(s.ConditionMax or "10") or 10 })
    it._cond = it._condMax
    proc.created = proc.created or {}
    table.insert(proc.created, it)
    return it
end
function Item.methods:getFullType() return self._fullType end
-- 0.6.1 : le contenant à liquide d'un objet (FluidContainer du jeu : Empty, addFluid, getAmount). Seul le jerrycan du
-- jeu en a un ici (normal.txt : JerryCan, Capacity 20, Petrol 1.0 : né plein).
do
local FLUID_ITEMS = { ["Base.JerryCan"] = { capacity = 20.0, fluid = "Petrol" } }
local FluidC = Class("FluidContainer")
function FluidC.methods:Empty() self._amount = 0; self._fluid = nil end
function FluidC.methods:addFluid(fluid, amount)
    check(type(fluid) == "string" and fluid ~= "", "addFluid(nom du liquide, litres)")
    check(type(amount) == "number" and amount > 0, "addFluid : litres > 0")
    check(self._fluid == nil or self._fluid == fluid, "addFluid : deux liquides mêlés")
    check(self._amount + amount <= self._capacity + 1e-9, "addFluid : plus que la contenance")
    self._fluid = fluid
    self._amount = self._amount + amount
end
function FluidC.methods:getAmount() return self._amount end
function Item.methods:getFluidContainer()
    local f = FLUID_ITEMS[self._fullType]
    if not f then return nil end
    if not self._fc then
        self._fc = FluidC.make({ _capacity = f.capacity, _amount = f.capacity, _fluid = f.fluid })
    end
    return self._fc
end
end
function Item.methods:getType() return self._fullType:match("%.(.+)$") end
function Item.methods:getModData() return self._md end
function Item.methods:hasModData() return next(self._md) ~= nil end -- le jeu : table non vide
function Item.methods:getID() return self._id end
function Item.methods:getContainer() return self._container end
function Item.methods:getWorldItem() return self._ground end
function Item.methods:getCurrentAmmoCount() return self._ammo end
function Item.methods:setCurrentAmmoCount(n) self._ammo = n end
function Item.methods:getMaxAmmo() return self._maxAmmo end
function Item.methods:getCondition() return self._cond end
function Item.methods:setCondition(n) self._cond = n end
function Item.methods:getConditionMax() return self._condMax end
function Item.methods:isActivated() return self._act == true end
function Item.methods:setActivated(b) self._act = b == true end
-- HandWeapon : modèle en main, dégâts, sons (stubs Umbrella HandWeapon, lus par test_blade.lua)
function HandWeapon.methods:getWeaponSprite() return self._wsprite end
function HandWeapon.methods:getDoorDamage() return self._setDoorDamage or 1 end
function HandWeapon.methods:setWeaponSprite(v) check(type(v) == "string", "setWeaponSprite(nom)"); self._wsprite = v end
for _, m in ipairs({ "setMinDamage", "setMaxDamage", "setCriticalChance", "setDoorDamage", "setTreeDamage" }) do
    HandWeapon.methods[m] = function(self, v) check(type(v) == "number", m .. "(nombre)"); self["_" .. m] = v end
end
for _, m in ipairs({ "setSwingSound", "setZombieHitSound", "setImpactSound", "setDoorHitSound", "setHitFloorSound" }) do
    HandWeapon.methods[m] = function(self, v) check(type(v) == "string", m .. "(nom)"); self["_" .. m] = v end
end

-- Objets de la carte
IsoWorldInventoryObject = Class("IsoWorldInventoryObject", IsoObject)     -- (globale : 200 locales au plus en Lua)
-- 0.7.3 : l'objet au sol que l'option « garder seulement la liste » n'efface pas
function IsoWorldInventoryObject.methods:isIgnoreRemoveSandbox() return self._kept == true end
function IsoWorldInventoryObject.methods:setIgnoreRemoveSandbox(on) self._kept = on end
local function newObject(proc, sq, sprite, cls)
    return (cls or IsoObject).make({ _proc = proc, _sq = sq, _sprite = Sprite.make({ _name = sprite }),
        _md = {}, _containers = {}, _id = newId() })
end
function IsoObject.methods:getSprite() return self._sprite end
function spriteName(o) return o._sprite and o._sprite._name or "" end   -- un objet au sol n'en a pas (globale : 200 locales)
function IsoObject.methods:setSprite(spr)
    check(type(spr) == "table" and spr.__class == Sprite, "setSprite(IsoSprite) attendu (getSprite(nom))")
    self._sprite = spr
end
function IsoObject.methods:RemoveAttachedAnims() self._anims = {} end
function IsoObject.methods:AttachExistingAnim(spr, ox, oy, loop, hold, del, zb)
    check(type(spr) == "table" and spr.__class == Sprite, "AttachExistingAnim : IsoSprite attendu")
    check(ox == 0 and oy == 0 and loop == false and hold == 0 and del == false and zb == 0.0,
        "AttachExistingAnim(sprite, 0, 0, false, 0, false, 0.0) comme shovelGround")
    self._anims = self._anims or {}
    table.insert(self._anims, spr._name)
end
function IsoObject.methods:transmitUpdatedSpriteToClients()
    local proc = self._proc
    if proc.kind ~= "server" then return end
    local sq = self._sq
    for _, cl in ipairs(CLIENTS) do
        table.insert(cl.inbox, { kind = "sprite", x = sq._x, y = sq._y, z = sq._z, id = self._id, sprite = self._sprite._name,
            anims = deepcopy(self._anims or {}) })
    end
end
function IsoObject.methods:getModData() return self._md end
-- IsoObject.setSpriteModelName (soucoupe et props, lot « soucoupe ») : un bloc « spriteModel » des scripts du mod
function IsoObject.methods:setSpriteModelName(name)
    check(type(name) == "string" and MOD_SPRITE_MODELS[name], "setSpriteModelName : modèle de sprite inconnu " .. tostring(name))
    self._spriteModel = name
end
function IsoObject.methods:getSpriteModelName() return self._spriteModel end
function IsoObject.methods:hasModData() return next(self._md) ~= nil end -- IsoObject.hasModData : table non vide
function IsoObject.methods:getSquare() return self._sq end
function IsoObject.methods:getContainer() return self._containers[1] end
function IsoObject.methods:getContainerCount() return #self._containers end
function IsoObject.methods:getContainerByIndex(i) return self._containers[i + 1] end
function IsoObject.methods:createContainersFromSpriteProperties()
    if #self._containers > 0 then return end
    local kind = SPRITE_CONTAINER[self._sprite._name]
    if kind then table.insert(self._containers, newContainer(self._proc, kind, self)) end
end
function IsoObject.methods:transmitCompleteItemToClients()
    local proc = self._proc
    if proc.kind ~= "server" then return end -- ne fait rien en solo ni chez un joueur
    proc.transmitted = (proc.transmitted or 0) + 1
    local sq = self._sq
    local data = { sprite = self._sprite._name, containers = {}, spriteModel = self._spriteModel, md = deepcopy(self._md),
                   anims = deepcopy(self._anims), floor = self._floor }
    for _, c in ipairs(self._containers) do
        local items = {}
        for _, it in ipairs(c._items) do table.insert(items, { t = it._fullType, id = it._id, ammo = it._ammo }) end
        table.insert(data.containers, { type = c._type, explored = c._explored, items = items, id = c._id })
    end
    for _, cl in ipairs(CLIENTS) do
        table.insert(cl.inbox, { kind = "addObject", x = sq._x, y = sq._y, z = sq._z, data = deepcopy(data), id = self._id })
    end
end
-- IsoObject.transmitModData (Umbrella IsoObject.lua:1492 ; server/ClientCommands.lua l. 85 et 332) : sur un serveur, le
-- ModData de l'objet part chez les joueurs ; ne fait rien en solo
function IsoObject.methods:transmitModData()
    local proc = self._proc
    proc.modDataSent = (proc.modDataSent or 0) + 1
    if proc.kind ~= "server" then return end
    local sq = self._sq
    for _, cl in ipairs(CLIENTS) do
        table.insert(cl.inbox, { kind = "objModData", x = sq._x, y = sq._y, z = sq._z, id = self._id, md = deepcopy(self._md) })
    end
end
function IsoObject.methods:addItemToObjectSurface(fullType)
    -- le jeu : ItemSpawner.spawnItem → case:AddWorldInventoryItem(objet, x, y, z) (envoyé sur un serveur)
    local item = makeItem(self._proc, fullType)
    if not item then return nil end
    self._sq:AddWorldInventoryItem(item, 0.5, 0.5, 0.3)
    item._ground:setIgnoreRemoveSandbox(true)            -- ItemSpawner protège les objets du jeu
    return item
end

-- Menus du clic droit
newMenu = function()
    local m = { __menu = true, _options = {} }
    function m:addOption(name, target, fn, ...)
        check(type(name) == "string", "addOption : nom attendu")
        local o = { name = name, target = target, onSelect = fn, params = { ... } }
        table.insert(self._options, o)
        return o
    end
    function m:addSubMenu(option, sub)
        check(type(option) == "table" and sub and sub.__menu, "addSubMenu(option, menu) attendu")
        option.subMenu = sub
    end
    return m
end

-- Cases
local function newSquare(proc, x, y, z)
    local sq = Square.make({ _proc = proc, _x = x, _y = y, _z = z, _objects = {}, _items = {}, _outside = true, _md = {} })
    return sq
end
function Square.methods:getX() return self._x end
function Square.methods:getModData() return self._md end
function Square.methods:flagForHotSave() self._hot = (self._hot or 0) + 1 end   -- 0.7.2 : morceau enregistré sans attendre
function Square.methods:hasModData() return next(self._md) ~= nil end -- IsoGridSquare.hasModData : table non vide
function Square.methods:disableErosion() self._erosionOff = true end
function Square.methods:getVehicleContainer()
    for _, v in ipairs(self._proc.vehicles or {}) do
        if v._geom then
            if v._inWorld ~= false and insidePoly(v._corners or vehicleCorners(v), self._x + 0.5, self._y + 0.5) then return v end
        elseif self._x >= v._x0 and self._x <= v._x1 and self._y >= v._y0 and self._y <= v._y1 then return v end
    end
    return nil
end
function Square.methods:getY() return self._y end
function Square.methods:getZ() return self._z end
function Square.methods:getFloor() return self._objects[1] end
function Square.methods:getObjects() return list(self._objects) end
function Square.methods:isOutside() return self._outside end
function Square.methods:isFree(b)
    for i, o in ipairs(self._objects) do
        if i > 1 and o._solid then return false end
    end
    return true
end
-- Niveaux au-dessus du sol (toit de la baraque, 0.1.2), comme le serveur vanilla (ISBuildIsoEntity.lua l. 528-537,
-- ISWoodenFloor.lua l. 6-8, buildRecipeCode.lua l. 282-299 ; Umbrella IsoGridSquare.addFloor, EnsureSurroundNotNull,
-- RecalcAllWithNeighbours, IsoCell.createNewGridSquare, IsoWorld.isValidSquare) :
--   - addFloor(sprite) pose une tuile de sol en premier objet et retire l'ancien sol plein ; à z > 0, la case du dessous
--     n'est plus « dehors » (IsoCell.checkHaveRoof) ; la tuile doit être un sol plein (solidfloor) ;
--   - rien n'est envoyé aux joueurs sans transmitCompleteItemToClients.
function Square.methods:addFloor(sprite)
    check(type(sprite) == "string", "addFloor(nom de tuile) attendu")
    check(GAME_TILES == nil or GAME_TILES[sprite], "addFloor : tuile inconnue du jeu " .. sprite)
    check(TILE_PROPS[sprite] == nil or TILE_PROPS[sprite].solidfloor, "addFloor : la tuile n'est pas un sol plein " .. sprite)
    local proc = self._proc
    local o = newObject(proc, self, sprite)
    o._floor = true
    if self._objects[1] and self._objects[1]._floor then table.remove(self._objects, 1) end
    table.insert(self._objects, 1, o)
    proc.floorsAdded = (proc.floorsAdded or 0) + 1
    if self._z > 0 then
        local below = proc.world.squares[self._x .. "," .. self._y .. "," .. (self._z - 1)]
        if below then below._outside = false end
    end
    return o
end
function Square.methods:EnsureSurroundNotNull()
    local proc = self._proc
    for dx = -1, 1 do
        for dy = -1, 1 do
            local k = (self._x + dx) .. "," .. (self._y + dy) .. "," .. self._z
            if not proc.world.squares[k] then proc.world.squares[k] = newSquare(proc, self._x + dx, self._y + dy, self._z) end
        end
    end
end
function Square.methods:RecalcAllWithNeighbours(b)
    check(b == true, "RecalcAllWithNeighbours(true), comme buildRecipeCode.lua")
    self._recalc = (self._recalc or 0) + 1
end
function Square.methods:AddTileObject(obj, index)
    obj._sq = self
    table.insert(self._objects, obj)
    self._proc.added = (self._proc.added or 0) + 1
end
function Square.methods:RemoveTileObject(obj)
    for i, o in ipairs(self._objects) do
        if o == obj then table.remove(self._objects, i); return i - 1 end
    end
    return -1
end
function Square.methods:transmitRemoveItemFromSquare(obj)
    local idx = self:RemoveTileObject(obj)
    if idx < 0 then return -1 end
    if self._proc.kind == "server" then
        for _, cl in ipairs(CLIENTS) do
            table.insert(cl.inbox, { kind = "removeObject", x = self._x, y = self._y, z = self._z, id = obj._id })
        end
    end
    return idx
end
function Square.methods:AddWorldInventoryItem(item, x, y, h)
    if type(item) == "string" then item = makeItem(self._proc, item) end
    if not item then return nil end
    table.insert(self._items, item)
    item._world = self
    -- comme le jeu (ISMoveableSpriteProps.lua, l. 2087) : l'objet au sol est aussi dans la liste des objets de la case
    local w = newObject(self._proc, self, nil, IsoWorldInventoryObject)
    w._sprite, w._item, item._ground = nil, item, w
    table.insert(self._objects, w)
    if self._proc.kind == "server" then
        for _, cl in ipairs(CLIENTS) do
            table.insert(cl.inbox, { kind = "worldItem", x = self._x, y = self._y, z = self._z, t = item._fullType, id = item._id })
        end
    end
    return item
end

-- La carte d'un processus : seules les cases « chargées » existent.
local function newWorld()
    -- zones : celles de la carte, enregistrées avec elle (map_zone.bin : IsoMetaGrid.save @14-23) et revenues avant
    -- OnLoadedMapZones au rechargement (IsoWorld.init @3157-3178) ; un processus rechargé reprend ce monde
    return { squares = {}, zones = {} }
end
local function key(x, y, z) return x .. "," .. y .. "," .. z end

-- Charge une zone (rectangle x0..x1, y0..y1) : herbe, quelques arbres et buissons ; LoadGridsquare pour chaque case
-- chargée (comme IsoChunk.doLoadGridsquare). FLOOR_AT(x, y) peut imposer un sol (route existante, plancher).
local FLOOR_AT = nil
local function loadRect(proc, x0, y0, x1, y1)
    for x = x0, x1 do
        for y = y0, y1 do
            local k = key(x, y, 0)
            if not proc.world.squares[k] then
                local sq = newSquare(proc, x, y, 0)
                sq._objects[1] = newObject(proc, sq, (FLOOR_AT and FLOOR_AT(x, y)) or ("blends_natural_01_" .. (16 + (x + y) % 16)))
                sq._objects[1]._floor = true
                if (x * 7 + y * 3) % 11 == 0 then
                    local tree = newObject(proc, sq, "e_americanholly_1_" .. (x % 4), IsoTree); tree._solid = true
                    table.insert(sq._objects, tree)
                elseif (x + y * 5) % 13 == 0 then
                    table.insert(sq._objects, newObject(proc, sq, "f_bushes_1_" .. (y % 8)))
                elseif (x * 3 + y) % 17 == 0 then
                    table.insert(sq._objects, newObject(proc, sq, "blends_grassoverlays_01_" .. (x % 8)))
                end
                for i, o in ipairs(sq._objects) do o._id = "map:" .. k .. ":" .. i end -- même objet chez tous
                proc.world.squares[k] = sq
                proc:fire("LoadGridsquare", sq)
            end
        end
    end
end
local function loadArea(proc, cx, cy, r) loadRect(proc, cx - r, cy - r, cx + r, cy + r) end

local function playerBuilt(proc, x, y)
    local sq = proc.world.squares[key(x, y, 0)]
    local o = newObject(proc, sq, "carpentry_01_16")
    o._solid = true
    table.insert(sq._objects, o)
    return o
end

-- Zombies (0.4.0 : la tenue suit le jeu 42.22.2). Champs : _id = getPersistentOutfitID ; _visual = getOutfitName (nil :
-- nu, HumanVisual vide) ; _outfit = nom de la tenue du numéro (contrôles du banc) ; _record = tenue de la fiche de la
-- réserve (ZombiePopulationManager.registerZombie @29-37) ; _female = isFemale ; _resets = resetModelNextFrame.
function Zombie.methods:getOutfitName() return self._visual end
function Zombie.methods:getPersistentOutfitID() return self._id or 0 end
function Zombie.methods:isFemale() return self._female == true end
function Zombie.methods:setFemaleEtc(b)
    check(type(b) == "boolean", "setFemaleEtc(vrai ou faux)")
    self._female = b
end
-- IsoGameCharacter.dressInPersistentOutfit @21-35 : pickOutfit(nom, isFemale()) puis dressInPersistentOutfitID
function Zombie.methods:dressInPersistentOutfit(name)
    check(type(name) == "string", "dressInPersistentOutfit(nom)")
    self:dressInPersistentOutfitID(pickOutfitId(self._proc, name, self._female == true))
end
-- IsoZombie.dressInPersistentOutfitID @0-43 : vide, pose le numéro ; 0 : reste nu ; sinon applyOutfit (sexe du bit 31,
-- @0-61) et dressInNamedOutfit, nu tant que les vêtements ne sont pas chargés
function Zombie.methods:dressInPersistentOutfitID(id)
    check(math.type(id) == "integer", "dressInPersistentOutfitID(numéro entier)")
    self._id, self._init = id, true
    if self._shown then self._needReset = true end   -- déjà affiché : resetModelNextFrame attendu
    self._outfit = outfitIdName(id)
    self._visual = nil
    self._undies = nil
    if id == 0 then return end
    self._female = outfitIdFemale(id)
    if clothesReady(self._proc, self._outfit) then self._visual = self._outfit; self._bare = nil end
    if badSeed(id) then self._bare = true end   -- nom de tenue, mais aucun vêtement (vu en jeu, 0.4.0)
    self._topOnly = nil
    if outfitIdName(id) == "KV_Pilot" and (id % 65536) % 3 == 0 then self._topOnly = true end   -- pilote : un haut seul
end
function Zombie.methods:resetModelNextFrame() self._resets = (self._resets or 0) + 1; self._needReset = nil end
-- 0.4.0 (balayage du site, KV_Dress.lua D.sweep) : position, mort, vêtements visibles (IsoGameCharacter.getItemVisuals :
-- vide quand le zombie est nu ; _bare = nu malgré un nom de tenue, le cas vu en jeu le 02/12/2026)
function Zombie.methods:getX() return self._x end
function Zombie.methods:getY() return self._y end
function Zombie.methods:isDead() return self._dead == true end
function Zombie.methods:isReanimatedPlayer() return self._player == true end
-- (0.4.0 : la pièce que la tenue porte toujours, KV_Dress.lua D.SIGNATURE ; _topOnly = tirage raté du pilote : un haut
-- au hasard seulement, vu en jeu le 02/12/2026)
local SIG_ITEM = { KV_ArmyCombat = "Base.Vest_BulletArmy", KV_ArmyNBC = "Base.Hat_NBCmask",
    KV_HazmatArmy = "KnoxVisitor.HazmatSuitArmy", KV_Pilot = "Base.Boilersuit_Flying" }
function Zombie.methods:getItemVisuals()
    local zb = self
    local function item()
        if zb._topOnly then return "Base.Vest_DefaultTEXTURE" end
        -- 0.4.1, vu en jeu le 03/12/2026 : le gilet de KV_ArmyCombat et le masque de KV_ArmyNBC jamais vus par D.hasItem
        if zb._proc and zb._proc.sigHidden and (zb._visual == "KV_ArmyCombat" or zb._visual == "KV_ArmyNBC") then
            return "Base.Clothes_" .. tostring(zb._visual)
        end
        return SIG_ITEM[zb._visual] or ("Base.Clothes_" .. tostring(zb._visual))
    end
    if zb._undies then   -- 0.4.1 : en sous-vêtements seulement (vu en jeu le 03/12/2026)
        return { size = function() return 1 end,
                 get = function(_, i) return { getItemType = function() return "Base.Briefs_SmallTrunks_WhiteTINT" end } end }
    end
    return { size = function() return (zb._visual == nil or zb._bare) and 0 or 1 end,
             get = function(_, i) return { getItemType = function() return item() end } end }
end

-- Joueurs
local function newPlayer(proc, username, x, y, onlineID, num)
    local p = Player.make({ _proc = proc, _user = username, _x = x + 0.5, _y = y + 0.5, _z = 0,
        _onlineID = onlineID or 0, _num = num or 0, _said = {}, _halo = {} })
    p._inv = newContainer(proc, "none", p)
    return p
end
function Player.methods:getX() return self._x end
function Player.methods:getY() return self._y end
function Player.methods:getZ() return self._z end
function Player.methods:getInventory() return self._inv end
function Player.methods:getUsername() return self._user end
function Player.methods:getOnlineID() return self._onlineID end
function Player.methods:getPlayerNum() return self._num end
function Player.methods:Say(text) table.insert(self._said, text) end
function Player.methods:getVehicle() return self._vehicle end
function Player.methods:getNearVehicle() return self._near end
-- Lame du Visiteur (KV_Blade*.lua) : objets en main, état du joueur
function Player.methods:isDead() return self._dead == true end
function Player.methods:getPrimaryHandItem() return self._primary end
function Player.methods:getSecondaryHandItem() return self._secondary end
function Player.methods:isHandItem(it) return it ~= nil and (it == self._primary or it == self._secondary) end
function Player.methods:isLocalPlayer() return self._proc.kind ~= "server" end
-- Coup de crosse ou coup de pied en cours (IsoLivingCharacter.isDoShove ; KV_Effect.lua : seul un tir du Rayon tue)
function Player.methods:isDoShove() return self._doShove == true end
function Player.methods:resetEquippedHandsModels() end
-- Rôles du joueur (B42 : IsoPlayer.getRole, Role.hasCapability, Capability.AddItem / UseBrushToolManager ; Umbrella)
local Role = Class("Role")
function Role.methods:hasCapability(cap) check(cap ~= nil, "hasCapability(nil)"); return self._caps[cap] == true end
function Player.methods:getRole() return Role.make({ _caps = self._caps or {} }) end

local TRANSLATIONS_USED = {} -- clés de traduction demandées par le mod (getText, notes de carte)
local SPRITES_ASKED = {}     -- tuiles demandées par le mod (getSprite)

---------------------------------------------------------------------------------------------------
-- Carte du monde (symboles) : MapItem.getSingleton() → symboles ; UIWorldMap:getAPIv3():getSymbolsAPIv2().
local MapItemC = Class("MapItem")
local UIWorldMapC = Class("UIWorldMap")
local UIWorldMapV3C = Class("UIWorldMapV3")
local SymbolsV2 = Class("WorldMapSymbolsV2")
local SymbolC = Class("WorldMapBaseSymbolV2")
function SymbolC.methods:setRGBA(r, g, b, a) self._rgba = { r, g, b, a } end
function SymbolC.methods:setAnchor(x, y) self._anchor = { x, y } end
function SymbolC.methods:setScale(s) self._scale = s end
function SymbolC.methods:isTexture() return self._kind == "texture" end
function SymbolC.methods:isText() return self._kind == "text" end
function SymbolC.methods:getWorldX() return self._x end
function SymbolC.methods:getWorldY() return self._y end
-- 0.6.1 (marque C) : WorldMapBaseSymbolV2 / WorldMapTextureSymbolV2 / WorldMapTextSymbolV2 du jeu 42.23 (noms lus dans
-- les classes) ; taille qui suit le zoom par défaut, blanc par défaut.
function SymbolC.methods:setApplyZoom(b) check(type(b) == "boolean", "setApplyZoom(booléen)"); self._applyZoom = b end
function SymbolC.methods:isApplyZoom() return self._applyZoom ~= false end
function SymbolC.methods:getRed() return (self._rgba or { 1, 1, 1, 1 })[1] end
function SymbolC.methods:getGreen() return (self._rgba or { 1, 1, 1, 1 })[2] end
function SymbolC.methods:getBlue() return (self._rgba or { 1, 1, 1, 1 })[3] end
function SymbolC.methods:getScale() return self._scale or 1 end
function SymbolC.methods:setPosition(x, y) self._x, self._y = x, y end
function SymbolC.methods:isShared() return self._shared == true end
function SymbolC.methods:canClientModify() return self._canModify ~= false end
function SymbolC.methods:getSymbolID()
    check(self._kind == "texture", "getSymbolID sur une note : le jeu n'a cette méthode que sur les symboles")
    return self._id
end
function SymbolC.methods:getUntranslatedText()
    check(self._kind == "text", "getUntranslatedText sur un symbole : le jeu n'a cette méthode que sur les notes")
    if self._translated then return nil end
    return self._text
end
function UIWorldMapC.methods:getAPIv3() self._api = self._api or UIWorldMapV3C.make({ _ui = self }); return self._api end
function UIWorldMapV3C.methods:setMapItem(mi) self._mi = mi end
function UIWorldMapV3C.methods:getSymbolsAPIv2()
    check(self._mi ~= nil, "getSymbolsAPIv2 sans setMapItem : le jeu planterait (symbols nul)")
    return SymbolsV2.make({ _list = self._mi._symbols })
end
function SymbolsV2.methods:addTexture(id, x, y)
    check(MAP_SYMBOLS == nil or MAP_SYMBOLS[id], "symbole de carte inconnu du jeu : " .. tostring(id))
    local s = SymbolC.make({ _kind = "texture", _id = id, _x = x, _y = y })
    table.insert(self._list, s)
    return s
end
-- Le jeu (WorldMapSymbols.addTranslatedText / addUntranslatedText → addText(texte, translated, ...)) :
-- « translated » = texte déjà traduit, affiché tel quel ; « untranslated » = clé, traduite à l'affichage
-- (WorldMapTextSymbol.getTranslatedText : Translator.getText(texte) quand translated est faux).
function SymbolsV2.methods:addTranslatedText(text, layer, x, y)
    local s = SymbolC.make({ _kind = "text", _text = text, _translated = true, _layer = layer, _x = x, _y = y })
    table.insert(self._list, s)
    return s
end
function SymbolsV2.methods:addUntranslatedText(text, layer, x, y)
    TRANSLATIONS_USED[text] = true
    local s = SymbolC.make({ _kind = "text", _text = text, _translated = false, _layer = layer, _x = x, _y = y })
    table.insert(self._list, s)
    return s
end
function SymbolC.methods:getTranslatedText()
    if self._translated then return self._text end
    return "<traduit:" .. self._text .. ">"
end
function SymbolsV2.methods:getSymbolCount() return #self._list end
function SymbolsV2.methods:getSymbolByIndex(i) return self._list[i + 1] end
function SymbolsV2.methods:sendModifySymbol(sym)
    check(sym._shared == true, "sendModifySymbol d'une marque qui n'est pas partagée")
    check(sym._canModify ~= false, "sendModifySymbol d'une marque qu'on ne peut pas modifier")
    sym._sent = (sym._sent or 0) + 1
end
-- Carte du monde ouverte (ISWorldMap_instance.mapAPI) : symboles du même MapItem, et ses marqueurs (WorldMapMarkersV1 :
-- addGridSquareMarker, removeMarker ; WorldMapGridSquareMarkerV1 : setMinScreenRadius, setBlink), jamais sauvegardés.
local MapUI = { Markers = Class("WorldMapMarkersV1"), Marker = Class("WorldMapGridSquareMarkerV1"),
    Api = Class("UIWorldMapV1"), Window = Class("ISWorldMap") } -- une seule locale : le fichier est à la limite de 200
function MapUI.Markers.methods:addGridSquareMarker(x, y, r, red, green, blue, a)
    check(type(x) == "number" and type(y) == "number" and type(r) == "number" and type(a) == "number",
        "addGridSquareMarker(x, y, rayon, r, g, b, a)")
    local m = MapUI.Marker.make({ _x = x, _y = y, _r = r, _rgba = { red, green, blue, a } })
    table.insert(self._list, m)
    return m
end
function MapUI.Markers.methods:removeMarker(m)
    for i, o in ipairs(self._list) do if o == m then table.remove(self._list, i); return end end
end
function MapUI.Marker.methods:setMinScreenRadius(px) self._minPx = px end
function MapUI.Marker.methods:setBlink(b) check(type(b) == "boolean", "setBlink(booléen)"); self._blink = b end
function MapUI.Api.methods:getSymbolsAPIv2() return SymbolsV2.make({ _list = self._mi._symbols }) end
function MapUI.Api.methods:getMarkersAPI() return self._markers end
function MapUI.Window.methods:isVisible() return self._visible == true end

---------------------------------------------------------------------------------------------------
-- Infobulles du jeu (ObjectTooltip, sa mise en page) : ISToolTipInv:render appelle deux fois
-- self.item:DoTooltip(self.tooltip) (mesure puis dessin) ; InventoryItem.DoTooltip pose ses lignes puis
-- tooltip:setHeight(y + 5). Les lignes ajoutées par le mod passent par beginLayout / addItem / setLabel / setValue /
-- render / endLayout (CFarmingSystem.lua).
local TooltipC = Class("ObjectTooltip")
local LayoutC = Class("ObjectTooltip.Layout")
local LayoutItemC = Class("ObjectTooltip.LayoutItem")
function TooltipC.methods:getHeight() return self._h end
function TooltipC.methods:setHeight(h) self._h = h end
function TooltipC.methods:beginLayout()
    check(self._open == nil, "beginLayout deux fois sans endLayout")
    self._open = LayoutC.make({ _items = {} })
    return self._open
end
function TooltipC.methods:endLayout(l)
    check(self._open == l, "endLayout d'une autre mise en page")
    self._open = nil
end
function LayoutC.methods:addItem() local it = LayoutItemC.make({}); table.insert(self._items, it); return it end
function LayoutC.methods:render(left, top, ui)
    check(type(left) == "number" and type(top) == "number" and ui.__class == TooltipC, "Layout:render(gauche, haut, tooltip)")
    for _, it in ipairs(self._items) do table.insert(ui._rows, { label = it._label, value = it._value, y = top }) end
    return top + 14 * #self._items
end
function LayoutItemC.methods:setLabel(t, r, g, b, a)
    check(type(t) == "string" and type(a) == "number", "setLabel(texte, r, g, b, a)")
    self._label = t
end
function LayoutItemC.methods:setValue(t, r, g, b, a)
    check(type(t) == "string" and type(a) == "number", "setValue(texte, r, g, b, a)")
    self._value = t
end
function Item.methods:DoTooltip(tooltip)
    tooltip._rows = {}
    tooltip._gameLines = (tooltip._gameLines or 0) + 1
    tooltip:setHeight(100)
end

---------------------------------------------------------------------------------------------------
-- Processus
local Process = {}
Process.__index = Process

local TICKS_PER_MINUTE = 10 -- OnTick par minute de jeu dans ce banc (serveur : 10 par seconde, 2,5 s par minute)
VEHICLES_ON = true       -- l'option du jeu « Véhicules » (SandboxVars.EnableVehicles) ; globale : 200 locales au plus ici
CAR_RATE = 3             -- « Taux d'apparition des véhicules » (SandboxVars.CarSpawnRate : 1 = aucun, 3 = d'origine)
local SANDBOX = {}       -- options de partie (SandboxVars.KnoxVisitor), communes à tous les processus
local MAP_ALLOWED = true -- option du serveur « carte du monde »

local ALL_PROCS = {}
local function newProcess(kind, name)
    local p = setmetatable({ kind = kind, name = name, handlers = {}, moddata = {}, world = newWorld(),
        hours = 7 * 24 + 9, inbox = {}, players = {}, logs = {}, zombies = {}, seed = 12345, loaded = {},
        worldSeed = "KnoxBench1993", saveName = "30-11-2026_21-04-11",
        mapItem = MapItemC.make({ _symbols = {} }) }, Process)
    table.insert(ALL_PROCS, p)
    return p
end

function Process:fire(event, ...)
    for _, f in ipairs(self.handlers[event] or {}) do f(...) end
end

function Process:rand(a, b)
    self.seed = (self.seed * 1103515245 + 12345) % 2147483648
    local r = self.seed / 2147483648
    if b == nil then return math.floor(r * a) end
    return a + math.floor(r * (b - a))
end

-- 0.4.0 : la tenue que le jeu donne à un zombie de la région selon la zone de sa case (ZombiesZoneDefinition, 42.22.2 :
-- getDefinitionZoneAt @0-84, pickDefinition @43-672, getRandomOutfitInSetList @36-61, applyDefinition @38-50), avec
-- les vraies tables Lua chargées (celles du jeu et celle du mod). Rend le nom de la tenue et le sexe. Tenues
-- ordinaires du banc : Generic01 (pas de zone, ou rien tiré : getRandomDefaultOutfit), Generic02 (tenue tirée sans
-- version pour ce sexe : OutfitManager.GetRandomOutfit).
function Process:zoneOutfit(x, y, z, female)
    local defs = self.env.ZombiesZoneDefinition or {}
    local zn, def = nil, nil
    local zs = self.world.zones
    for i = #zs, 1, -1 do
        local c = zs[i]
        if c._z == z and x >= c._x and x < c._x + c._w and y >= c._y and y < c._y + c._h and
            c._type:lower() == "zombiestype" and c._name and type(defs[c._name]) == "table" then
            zn, def = c, defs[c._name]
            break
        end
    end
    if not def then return "Generic01", female end
    local cts = tonumber(def.chanceToSpawn) or -1
    if cts ~= -1 and self:rand(100) >= cts then return "Generic01", female end
    local mc, fc = tonumber(def.maleChance) or -1, tonumber(def.femaleChance) or -1
    if mc > 0 and self:rand(100) < mc then female = false end
    if fc > 0 and self:rand(100) < fc then female = true end
    zn._spawned = zn._spawned or {}
    local keys = {}
    for k, o in pairs(def) do if type(o) == "table" then keys[#keys + 1] = k end end
    table.sort(keys)
    local mand, lst, total = {}, {}, 0
    for _, k in ipairs(keys) do
        local o = def[k]
        local g = o.gender
        if not o.room and not (g == "male" and female) and not (g == "female" and not female) then
            if o.mandatory == "true" then
                if (zn._spawned[o.name] or 0) < (tonumber(o.toSpawn) or -1) then mand[#mand + 1] = o end
            else
                lst[#lst + 1] = o
                total = total + (tonumber(o.chance) or 0)
            end
        end
    end
    local pick = nil
    if #mand > 0 then
        pick = mand[self:rand(#mand) + 1]
    else
        local roll = self:rand(100000) / 1000
        if total > 100 then roll = self:rand(math.floor(total * 1000)) / 1000 end
        local cum = 0
        for _, o in ipairs(lst) do
            cum = cum + (tonumber(o.chance) or 0)
            if roll < cum then pick = o; break end
        end
    end
    if not pick then return "Generic01", female end
    if not hasSex(pick.name, female) then return "Generic02", female end
    zn._spawned[pick.name] = (zn._spawned[pick.name] or 0) + 1
    return pick.name, female
end

-- 0.4.0 : un zombie de la région devient réel (ZombiePopulationManager.addZombieStanding @210-220 ->
-- createRealZombieAlways) avec la tenue `id` de sa fiche (0 : jamais vu). Serveur : tenue de la zone tirée à la
-- création (pickPersistentOutfit) ; puis OnZombieCreate et la fiche ; solo : habillé selon la zone à son premier
-- affichage (ModelManager.dressInRandomOutfit @86-113). Affiché : habillé même si ses vêtements arrivent plus tard
-- (ModelManager.Add @85 puis @246). Rangé dans self.natural.
function Process:realizeZombie(x, y, z, id)
    local zb = Zombie.make({ _proc = self, _x = x, _y = y, _z = z or 0, _female = self:rand(2) == 0, _id = id or 0,
        _md = {}, _natural = true })
    if zb._id == 0 and self.kind == "server" then
        local nm, f = self:zoneOutfit(x, y, z or 0, self:rand(2) == 0)
        zb._id = pickOutfitId(self, nm, f)
    end
    zb._outfit = outfitIdName(zb._id)
    self:fire("OnZombieCreate", zb)
    zb._record = zb._id
    if zb._id == 0 then
        local nm, f = self:zoneOutfit(x, y, z or 0, zb._female)
        zb._female = f
        zb:dressInPersistentOutfit(nm)
    else
        zb:dressInPersistentOutfitID(zb._id)
    end
    zb._visual = zb._outfit
    self.natural = self.natural or {}
    table.insert(self.natural, zb)
    return zb
end

local KNOWN_EVENTS = {
    OnWeaponHitCharacter = true, OnTick = true, OnZombieDead = true, OnInitGlobalModData = true, OnGameStart = true, OnMainMenuEnter = true,
    -- 0.2.0 : la carte est chargée (IsoWorld.init @3251, après CreateStep2 @3089 ; Umbrella events.lua:1248)
    OnLoadedMapZones = true,
    -- 0.4.0 : un zombie devient réel (VirtualZombieManager.createRealZombieAlways @39-44 ; LuaEventManager.AddEvents @119)
    OnZombieCreate = true,
    OnEquipPrimary = true, OnWeaponSwingHitPoint = true, OnPreDistributionMerge = true, EveryOneMinute = true,
    -- 0.5.2 : l'éclair du tir d'un autre joueur (KV_ClientFX.lua ; LuaEventManager.AddEvents, Umbrella events.lua)
    OnWeaponSwing = true,
    EveryTenMinutes = true, OnClientCommand = true, OnServerCommand = true, LoadGridsquare = true,
    -- 0.5.12 : masque horaire du Coeur (KV_VisitorCoreServer.lua ; vu en jeu 42.23.0)
    EveryHours = true,
    -- 0.6.1 : le coffre de la remorque dans la fenêtre du butin (KV_ConvoyRampsClient.lua ; ISInventoryPage.lua
    -- l. 1560-1909 du jeu 42.23, triggerEvent ; branché et vu au banc du 16/12/2026)
    OnRefreshInventoryWindowContainers = true,
    -- 0.6.1 : le câble du treuil dessiné sur l'écran (KV_ConvoyWinchClient.lua ; client/erosion/debug/DebugDemoTime.lua
    -- du jeu 42.23 s'y branche ; le fil d'un mod d'essai de pz-modkit, vu en jeu)
    OnPreUIDraw = true,
    -- autres lots (noms vérifiés par leurs bancs : test_blade.lua, test_core.lua, test_saucer.lua ; LuaEventManager)
    OnInitWorld = true, OnLoadedTileDefinitions = true, OnKeyPressed = true, OnPlayerUpdate = true,
    OnEquipSecondary = true, OnObjectAdded = true, OnObjectAboutToBeRemoved = true, OnFillWorldObjectContextMenu = true,
    -- 0.5.0 : la chaîne de la balise (ZomboidRadio.Init @327-347 ; media/lua/server/radio/ISDynamicRadio.lua) ; le banc
    -- ne lance pas la radio : la chaîne et le « chaud et froid » ont leur banc, dev/test_balise.lua
    OnLoadRadioScripts = true,
}

-- Sources du mod (une copie modifiée pour les mutations).
local SOURCES = {}
local FILE_ORDER = {}
do
    for _, dir in ipairs({ "shared", "client", "server" }) do
        for _, path in ipairs(listFiles(MEDIA .. "/lua/" .. dir)) do
            local rel = path:sub(#(MEDIA .. "/lua/" .. dir .. "/") + 1)
            -- Tous les fichiers du mod, ceux des autres lots compris (Lame, soucoupe et props, Coeur) : intégration
            -- 0.1.0. Leurs détails ont leurs propres bancs (dev/test_blade.lua, test_saucer.lua, test_core.lua) ; un
            -- scénario peut démarrer un processus sans certains fichiers (Process.without) pour essayer les replis.
            if not rel:find("^Translate/") then
                SOURCES[dir .. "/" .. rel] = readFile(path)
                table.insert(FILE_ORDER, { dir = dir, rel = rel, key = dir .. "/" .. rel })
            end
        end
    end
end
local PATCHED = nil -- { [clé] = source modifiée }
local function source(k) return (PATCHED and PATCHED[k]) or SOURCES[k] end

function Process:makeEnv()
    local p = self
    local env = {}
    env._G = env
    for _, k in ipairs({ "type", "tonumber", "tostring", "pairs", "ipairs", "select", "error", "assert", "pcall",
                         "setmetatable", "getmetatable", "rawget", "rawset", "unpack" }) do env[k] = _G[k] end
    env.unpack = table.unpack
    env.string = { sub = string.sub, format = string.format, find = string.find, match = string.match,
                   gsub = string.gsub, len = string.len, lower = string.lower, upper = string.upper,
                   rep = string.rep, byte = string.byte, char = string.char, gmatch = string.gmatch }
    env.table = { insert = table.insert, concat = table.concat, sort = table.sort,
        -- revue M-3 : table.remove(t, 1) sur une longue table décale tous les éléments (Kahlua TableLib.remove) ; compté
        remove = function(t, pos)
            if pos == 1 and #t > 256 then p.headRemovals = (p.headRemovals or 0) + 1 end
            if pos == nil then return table.remove(t) end
            return table.remove(t, pos)
        end }
    env.math = {}
    for k, v in pairs(math) do env.math[k] = v end
    env.math.random, env.math.randomseed = nil, nil -- absents de Kahlua
    env.math.atan2 = function(y, x) return math.atan(y, x) end -- Kahlua l'a (Lua vanilla : ISKnob.lua l. 137)
    env.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
        table.insert(p.logs, table.concat(t, " "))
    end
    env.isClient = function() return p.kind == "client" end
    env.isServer = function() return p.kind == "server" end
    env.getDebug = function() return p.debug == true end
    env.getTimestampMs = function() return math.floor((p.tick or 0) * 100) end   -- horloge réelle : 10 ticks par seconde
    env.ZombRand = function(a, b) return p:rand(a, b) end
    -- 0.7.1 : Résistance des zombies (getSandboxOptions) et ZombRandFloat, sur un hasard à part (les tirages de ZombRand
    -- du banc ne bougent pas). Le banc joue « Fragiles » (3) : santé du jeu de 0,5 à 0,8 (1,0 serait faux).
    env.getSandboxOptions = function()
        return { getOptionByName = function(_, name)
            check(name == "ZombieLore.Toughness", "option de bac à sable inattendue : " .. tostring(name))
            return { getValue = function() return 3 end }
        end }
    end
    p.fseed = 991
    env.ZombRandFloat = function(a, b)
        p.fseed = (p.fseed * 1103515245 + 12345) % 2147483648
        return a + (b - a) * (p.fseed / 2147483648)
    end
    -- 0.5.6 : IsoZombie.new(nil), un objet zombie jamais posé dans le monde (KV_Dress.lua, D.outfitNumbers) ; ses
    -- habillages ne comptent pas dans le chargement des vêtements du processus
    env.IsoZombie = { new = function(cell)
        check(cell == nil, "IsoZombie.new(nil)")
        p.newZombies = (p.newZombies or 0) + 1
        local temp = { syncClothes = true, rand = function() return 0 end }
        return Zombie.make({ _proc = temp, _x = 0, _y = 0, _z = 0, _female = false, _id = 0, _md = {} })
    end }
    -- WorldGenParams.INSTANCE (zombie/iso/worldgen/WorldGenParams, exposé : MainScreen.lua l. 672) : getSeedString, et
    -- getSeed() = hashCode() Java de la chaîne (setSeedString @0-13), entier signé de 32 bits ; getWorld():getWorld() =
    -- nom de la sauvegarde (IsoWorld.getWorld)
    env.WorldGenParams = { INSTANCE = setmetatable({}, { __index = function(_, k)
        if k == "getSeedString" then return function() return p.worldSeed end end
        if k == "getSeed" then return function()
            local h = 0
            for i = 1, #(p.worldSeed or "") do h = (h * 31 + string.byte(p.worldSeed, i)) % 4294967296 end
            if h >= 2147483648 then h = h - 4294967296 end
            return h
        end end
        error("API absente du jeu simulé : WorldGenParams:" .. tostring(k), 2)
    end }) }
    -- volume par son (0.7.4) : aucun son dans ce banc, voir test_volume.lua
    env.GameSounds = { getCategories = function() return { size = function() return 0 end } end }
    env.SystemDisabler = { getEnableAdvancedSoundOptions = function() return true end }
    env.getCore = env.getCore or function() return { getOptionSoundVolume = function() return 8 end } end
    env.getWorld = function()
        return setmetatable({}, { __index = function(_, k)
            if k == "getWorld" then return function() return p.saveName end end
            -- IsoWorld.getMetaGrid -> IsoMetaGrid.countRoomsIntersecting(x, y, w, h) (Umbrella IsoMetaGrid.lua:44) : les
            -- pièces des bâtiments (p.mapRooms = { { x, y }, ... }, un point par pièce) dans [x, x + w) x [y, y + h) ;
            -- 0 tant que la carte n'est pas lue (p.mapLoaded) ; p.metaGridError : la lecture échoue
            if k == "getMetaGrid" then return function()
                if p.metaGridError then error("IsoMetaGrid indisponible (banc)") end
                return { countRoomsIntersecting = function(_, x, y, w, h)
                    check(type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number"
                        and w > 0 and h > 0, "countRoomsIntersecting(x, y, w, h) attendu")
                    p.roomQueries = (p.roomQueries or 0) + 1
                    if not p.mapLoaded then return 0 end
                    local n = 0
                    for _, r in ipairs(p.mapRooms or {}) do
                        if r.x >= x and r.x < x + w and r.y >= y and r.y < y + h then n = n + 1 end
                    end
                    return n
                end,
                -- 0.4.0 : IsoMetaGrid.getZonesIntersecting(x, y, z, w, h) (Umbrella IsoMetaGrid.lua:244 ; même étage) et
                -- removeZone(zone) (IsoMetaGrid.lua:450)
                getZonesIntersecting = function(_, x, y, z, w, h)
                    for _, v in ipairs({ x, y, z, w, h }) do check(math.type(v) == "integer", "getZonesIntersecting : entiers attendus") end
                    local out = {}
                    for _, zn in ipairs(p.world.zones) do
                        if zn._z == z and zn._x < x + w and x < zn._x + zn._w and zn._y < y + h and y < zn._y + zn._h then
                            out[#out + 1] = zn
                        end
                    end
                    return list(out)
                end,
                removeZone = function(_, zn)
                    for i, o in ipairs(p.world.zones) do if o == zn then table.remove(p.world.zones, i); return end end
                    check(false, "removeZone : zone inconnue")
                end }
            end end
            -- 0.4.0 : IsoWorld.registerZone(nom, type, x, y, z, w, h) (@0-18 -> IsoMetaGrid.registerZone @12-204 : bornes
            -- @79-200, largeur et hauteur 1202 au plus) ; posée avant la lecture de map_zone.bin, elle serait remplacée
            -- (IsoMetaGrid.loadZone @70-331) ; inutile chez un joueur (il habille par le numéro reçu)
            if k == "registerZone" then return function(_, name, ztype, x, y, z, w, h)
                check(p.kind ~= "client", "zone posée chez un joueur")
                check(p.mapZonesLoaded == true, "zone posée avant OnLoadedMapZones : remplacée par celles de map_zone.bin")
                for _, v in ipairs({ x, y, z, w, h }) do check(math.type(v) == "integer", "registerZone : entiers attendus") end
                check(type(name) == "string" and type(ztype) == "string" and w > 0 and h > 0 and w <= 1202 and h <= 1202,
                    "registerZone(nom, type, x, y, z, w, h)")
                local zn = ZoneC.make({ _name = name, _type = ztype, _x = x, _y = y, _z = z, _w = w, _h = h })
                table.insert(p.world.zones, zn)
                p.zoneRegistrations = (p.zoneRegistrations or 0) + 1
                return zn
            end end
            if k == "isValidSquare" then return function(_, x, y, z)
                check(type(x) == "number" and type(y) == "number" and type(z) == "number", "isValidSquare(x, y, z) attendu")
                return z >= 0 and z <= 31
            end end
            error("API absente du jeu simulé : IsoWorld:" .. tostring(k), 2)
        end })
    end
    env.instanceof = function(o, name) return instanceOf(o, name) end
    env.SandboxVars = { KnoxVisitor = SANDBOX, Map = { AllowWorldMap = MAP_ALLOWED }, EnableVehicles = VEHICLES_ON, CarSpawnRate = CAR_RATE }
    env.Events = setmetatable({}, { __index = function(t, k)
        if not KNOWN_EVENTS[k] then error("événement inconnu du banc (à vérifier dans le jeu) : " .. tostring(k), 2) end
        local e = { Add = function(f) p.handlers[k] = p.handlers[k] or {}; table.insert(p.handlers[k], f) end,
                    -- 15/12/2026 : Remove retire vraiment (KV_ConvoyCargoPart.lua se retire de OnTick) ; une fonction vide
                    -- prend sa place pour ne pas décaler l'appel en cours (Process:fire)
                    Remove = function(f)
                        for i, h in ipairs(p.handlers[k] or {}) do if h == f then p.handlers[k][i] = function() end end end
                    end }
        rawset(t, k, e)
        return e
    end })
    env.ModData = {
        getOrCreate = function(k)
            p.moddata[k] = p.moddata[k] or {}
            return p.moddata[k]
        end,
        exists = function(k) return p.moddata[k] ~= nil end,
        get = function(k) return p.moddata[k] end,
    }
    env.getGameTime = function() return { getWorldAgeHours = function() return p.hours end } end
    env.getCell = function()
        return {
            getGridSquare = function(_, x, y, z) return p.world.squares[key(x, y, z)] end,
            -- IsoCell.getVehicles (0.6.1, le treuil cherche les tracteurs) : un ensemble Java (iterator, size ; pas de get,
            -- vu en jeu 42.22.2 et relevé par le lint de pz-modkit) ; 0.7.2 : les véhicules du monde simulé
            getVehicles = function()
                local all, i = {}, 0
                -- (les véhicules d'un joueur décrits par leur seule emprise, reçus du serveur, n'ont pas de méthodes)
                for _, v in ipairs(p.vehicles or {}) do if v.getScriptName then all[#all + 1] = v end end
                return {
                    size = function() return #all end,
                    iterator = function()
                        return { hasNext = function() return i < #all end, next = function() i = i + 1; return all[i] end }
                    end,
                }
            end,
            -- IsoCell.getZombieList (0.4.0, balayage du site) : les zombies réels de ce jeu, les nôtres et ceux de la région
            getZombieList = function()
                local all = {}
                for _, zb in ipairs(p.zombies or {}) do table.insert(all, zb) end
                for _, zb in ipairs(p.natural or {}) do table.insert(all, zb) end
                return list(all)
            end,
            -- IsoCell.createNewGridSquare(x, y, z, recalcAll) : la case, reliée à son morceau de carte (enregistrée avec lui)
            createNewGridSquare = function(_, x, y, z, recalc)
                check(recalc == true, "createNewGridSquare(x, y, z, true), comme ISBuildIsoEntity.lua")
                check(p.kind ~= "client", "createNewGridSquare chez un joueur : case fantôme")
                local k = key(x, y, z)
                p.world.squares[k] = p.world.squares[k] or newSquare(p, x, y, z)
                return p.world.squares[k]
            end,
            -- IsoCell.getProcessIsoObjects (Coeur du Visiteur : générateurs chargés) ; aucun générateur ici
            getProcessIsoObjects = function() return list(p.processObjects or {}) end,
            addLamppost = function() p.lamps = (p.lamps or 0) + 1 end, removeLamppost = function() end,
        }
    end
    env.instanceItem = function(t) return makeItem(p, t) end
    env.Vector3f = { new = function() return Classes.Vector3f.make({ _x = 0, _y = 0, _z = 0 }) end }   -- org.joml.Vector3f
    env.getScriptManager = function()
        return { FindItem = function(_, t) return (MOD_ITEMS[t] or GAME_ITEMS == nil or GAME_ITEMS[t]) and {} or nil end,
                 getVehicle = function(_, n)
                     local full = n:find("%.") and n or ("Base." .. n)
                     return (MOD_VEHICLES[full] or (GAME_VEHICLES == nil and full:find("^Base%.")) or (GAME_VEHICLES and GAME_VEHICLES[full])) and {} or nil
                 end }
    end
    env.getSprite = function(name)
        check(type(name) == "string", "getSprite(nom) attendu")
        SPRITES_ASKED[name] = true
        if GAME_TILES and not GAME_TILES[name] then return nil end -- le jeu rend nil pour une tuile inconnue
        return Sprite.make({ _name = name })
    end
    env.IsoDirections = { N = { _dir = "N" }, S = { _dir = "S" }, E = { _dir = "E" }, W = { _dir = "W" } }
    env.addVehicleDebug = function(script, dir, skin, sq)
        check(p.kind ~= "client", "addVehicleDebug chez un joueur : véhicule fantôme")
        check(type(script) == "string" and type(dir) == "table" and dir._dir and skin == nil and sq and sq.__class == Square,
            "addVehicleDebug(script, IsoDirections.X, nil, case) attendu")
        local full = script:find("%.") and script or ("Base." .. script)
        check(MOD_VEHICLES[full] or GAME_VEHICLES == nil or GAME_VEHICLES[full], "véhicule inconnu du jeu : " .. script)
        p.vehicles = p.vehicles or {}
        local g = VEHICLE_GEOM[full]
        if g then
            -- véhicule du convoi (0.2.0) : au coin nord-ouest de la case, tourné vers la direction + pi, plus un écart au
            -- hasard de +-0,2 radian (LuaManager.GlobalObject.addVehicleDebug @54-159) ; dans le monde seulement si sa
            -- boîte ne touche pas celle d'un véhicule déjà posé (IsoChunk.doSpawnedVehiclesInInvalidPosition) ; pièces
            -- en bon état, rouille 0 (@212-226)
            local base = ({ N = 180, W = 270, S = 0, E = 90 })[dir._dir]
            local v = Vehicle.make({ _proc = p, _script = full, _dir = dir._dir, _md = {}, _id = newId(), _geom = true,
                                     _x = sq._x, _y = sq._y, _sq = sq, _yaw = (base + p:rand(-11, 12)) % 360, _rust = 0, _keyId = 1000000 + newId(),
                                     _alarmed = true })      -- le pire cas : alarme posée
            v._parts = makeParts(p, full)
            if g.trunk then
                table.insert(v._parts, VPart.make({ _id = "TrailerTrunk", _cond = 100,
                    _container = newContainer(p, "TrailerTrunk", v) }))
            end
            -- 15/12/2026 : boîte à gants du tracteur (conteneur de pièce) ; Vehicle.gloveboxLoot : un objet tiré à la création (le
            -- pire cas pour S.refitOldConvoy, qui rend au tracteur neuf le contenu de l'ancien)
            for _, part in ipairs(v._parts) do
                if part._id == "GloveBox" then
                    part._container = newContainer(p, "GloveBox", v)
                    if Vehicle.gloveboxLoot then part._container:AddItem(Vehicle.gloveboxLoot) end
                end
            end
            local mine = vehicleCorners(v)
            v._inWorld = not INVALID_PLACE[full]
            for _, o in ipairs(p.vehicles) do
                if o._geom and o._inWorld and polysOverlap(mine, vehicleCorners(o)) then v._inWorld = false end
            end
            if v._inWorld then table.insert(p.vehicles, v) end
            p.spawned = p.spawned or {}
            table.insert(p.spawned, v)
            if p.kind == "server" and v._inWorld then
                -- VehicleManager.sendVehicles : paquet complet (BaseVehicle.save) au passage suivant : état de ce moment-là
                for _, cl in ipairs(CLIENTS) do table.insert(cl.inbox, { kind = "vehicle", script = full, ref = v }) end
            end
            return v
        end
        -- PickUp : environ 2 x 5 cases, dans l'axe de la direction ; centre au coin nord-ouest de la case (0.7.2, vu en jeu :
        -- posé en 8687,8987, l'ambulance est en 8687,01,8987,00), lacet au hasard comme le jeu
        local ns = dir._dir == "N" or dir._dir == "S"
        local v = { _script = full, _dir = dir._dir, _md = {}, _id = newId(), _sx = sq._x, _sy = sq._y, _x = sq._x, _y = sq._y,
                    _x0 = sq._x - (ns and 1 or 2), _x1 = sq._x + (ns and 0 or 2),
                    _y0 = sq._y - (ns and 2 or 1), _y1 = sq._y + (ns and 2 or 0), _yaw = 11, _keyId = 1000000 + newId() }
        function v.getModData(self) return self._md end
        -- 0.7.2 : revenants d'un plantage (S.dropOrphans)
        v._parts = { VPart.make({ _id = "Engine", _cond = 100 }), VPart.make({ _id = "TruckBed", _cond = 100, _container = newContainer(p, "TruckBed", v) }) }
        for _, m in ipairs({ "getScriptName", "getX", "getY", "getMaxPassengers", "getCharacter", "getKeyId", "getPartCount",
            "getPartByIndex" }) do v[m] = Vehicle.methods[m] end
        function v.permanentlyRemove(self)
            check(p.kind ~= "client", "permanentlyRemove chez un joueur")
            for i, o in ipairs(p.vehicles) do if o == self then table.remove(p.vehicles, i); break end end
        end
        -- 0.6.0 : véhicules du barrage remis à leur cap exact (BaseVehicle.setAngles, degrés)
        function v.setAngles(self, ax, ay, az)
            check(type(ax) == "number" and type(ay) == "number" and type(az) == "number", "setAngles(x, y, z) en degrés")
            self._yaw = ay
            self._setAngles = (self._setAngles or 0) + 1
        end
        table.insert(p.vehicles, v)
        if p.kind == "server" then
            for _, cl in ipairs(CLIENTS) do table.insert(cl.inbox, { kind = "vehicle", script = full, x0 = v._x0, y0 = v._y0, x1 = v._x1, y1 = v._y1 }) end
        end
        return v
    end
    env.ScriptManager = { instance = { getItem = function(_, t)
        local s = MOD_ITEMS[t]
        if not s then return nil end
        return { getMinDamage = function() return tonumber(s.MinDamage) end,
                 getMaxDamage = function() return tonumber(s.MaxDamage) end,
                 DoParam = function() end }
    end } }
    env.IsoObject = { new = function(sq, sprite, name)
        check(type(sprite) == "string" and type(name) == "string", "IsoObject.new(case, sprite, nom) attendu")
        check(GAME_TILES == nil or GAME_TILES[sprite], "tuile inconnue du jeu : " .. tostring(sprite))
        local o = newObject(p, sq, sprite)
        o._name = name
        -- solid / solidtrans (tile_definitions) : caisses, fûts, casiers (pas les panneaux muraux 16-29), tentes,
        -- gabions fencing_01_96-103, tables ; un bord (grillage, murets) ne rend pas la case occupée
        local mil = tonumber(sprite:match("^location_military_generic_01_(%d+)$") or "")
        if (mil and (mil < 16 or mil > 29)) or sprite:find("^camping_04_") or sprite:find("^fencing_01_9[6-9]$") or
            sprite:find("^fencing_01_10[0-3]$") or sprite:find("^furniture_tables_high_") or sprite == "boulders_0" then o._solid = true end
        return o
    end }
    -- addZombiesInOutfit (LuaManager$GlobalObject, 42.22.2), dans l'ordre du jeu : création (sur un serveur, tenue de la
    -- zone de la case : createZombieOutsideWorld @86-107), OnZombieCreate (createRealZombieAlways @39-44), fiche de la
    -- réserve (registerZombie @184-193), sexe (@158-183), habillage (@305-320). Le paquet part plus tard avec le
    -- numéro de tenue de ce moment-là (ZombiePacket.set @15-18).
    -- 0.7.1 : la forme longue, avec la santé (13e argument) ; la forme à 6 arguments donnait toujours 1,0
    env.addZombiesInOutfit = function(x, y, z, n, outfit, female, crawler, front, fakeDead, knocked, invulnerable, sitting,
                                      health, ...)
        check(select("#", ...) == 0 and crawler == false and front == false and fakeDead == false and knocked == false
            and invulnerable == false and sitting == false, "addZombiesInOutfit : forme longue, 6 x false puis la santé")
        check(type(health) == "number" and health >= 0.5 and health <= 0.8,
            "santé " .. tostring(health) .. " : pas celle du jeu en Fragiles (0,5 à 0,8)")
        p.healths = (p.healths or 0) + 1
        check(type(outfit) == "string" and (MOD_OUTFITS[outfit] or GAME_OUTFITS == nil or GAME_OUTFITS[outfit]),
            "tenue de zombie inconnue : " .. tostring(outfit))
        check(type(female) == "number" and female >= 0 and female <= 100, "femaleChance : nombre de 0 à 100")
        -- 0.4.0 : le sexe est tiré par KnoxVisitor.Dress.spawn et passé tel quel (0 ou 100 %) : pas de second tirage
        check(female == 0 or female == 100, "femaleChance " .. tostring(female) .. " : le sexe tiré par le mod (0 ou 100)")
        local made = {}
        for _ = 1, n do
            local zb = Zombie.make({ _proc = p, _x = x, _y = y, _z = z, _female = p:rand(2) == 0, _id = 0, _md = {},
                _ghost = p.kind == "client" })
            if p.kind == "server" then
                local nm, f = p:zoneOutfit(x, y, z, p:rand(2) == 0)
                zb._id = pickOutfitId(p, nm, f)
            end
            zb._outfit = outfitIdName(zb._id)
            p:fire("OnZombieCreate", zb)
            zb._record = zb._id
            zb._female = p:rand(100) < female
            zb:dressInPersistentOutfit(outfit)
            table.insert(p.zombies, zb)
            table.insert(made, zb)
            if p.kind == "server" then
                for _, cl in ipairs(CLIENTS) do table.insert(cl.inbox, { kind = "zombie", x = x, y = y, ref = zb }) end
            end
        end
        return list(made)
    end
    env.sendAddItemToContainer = function(c, item)
        p.sendAdds = (p.sendAdds or 0) + 1       -- 15/12/2026 : compté partout (en solo, aucun envoi attendu)
        if p.kind ~= "server" then return end
        for _, cl in ipairs(CLIENTS) do
            table.insert(cl.inbox, { kind = "addItem", owner = c._owner, cid = c._id, t = item._fullType, id = item._id,
                ammo = item._ammo })
        end
    end
    env.sendRemoveItemFromContainer = function(c, item)
        if p.kind ~= "server" then return end
        for _, cl in ipairs(CLIENTS) do table.insert(cl.inbox, { kind = "removeItem", id = item._id }) end
    end
    env.syncHandWeaponFields = function(player, item)
        if p.kind ~= "server" then return end
        p.syncs = (p.syncs or 0) + 1
        for _, cl in ipairs(CLIENTS) do
            if cl.user == player._user then
                table.insert(cl.inbox, { kind = "syncWeapon", id = item._id, ammo = item._ammo, md = deepcopy(item._md) })
            end
        end
    end
    env.syncItemFields = function(player, item)
        if p.kind ~= "server" then return end
        for _, cl in ipairs(CLIENTS) do
            if cl.user == player._user then table.insert(cl.inbox, { kind = "syncItem", id = item._id, cond = item._cond }) end
        end
    end
    env.sendClientCommand = function(player, module, cmd, args)
        if p.kind ~= "client" then return end -- en solo, rien ne part
        table.insert(NET.toServer, { from = p, user = player._user, module = module, cmd = cmd, args = netcopy(args) })
    end
    env.sendServerCommand = function(a, b, c, d)
        if p.kind ~= "server" then return end -- ne fait rien en solo
        local target, module, cmd, args = nil, a, b, c
        if type(a) == "table" then target, module, cmd, args = a, b, c, d end
        for _, cl in ipairs(CLIENTS) do
            if target == nil or cl.user == target._user then
                table.insert(cl.inbox, { kind = "command", module = module, cmd = cmd, args = netcopy(args) })
            end
        end
    end
    env.getOnlinePlayers = function()
        check(p.kind ~= "solo", "getOnlinePlayers en solo")
        return list(p.players)   -- chez un joueur : les joueurs connectés qu'il voit (ici, les siens)
    end
    env.isAdmin = function() return p.admin == true end
    env.Capability = { AddItem = "AddItem", UseBrushToolManager = "UseBrushToolManager" }
    env.syncItemModData = function(player, item)
        if p.kind ~= "server" then return end
        for _, cl in ipairs(CLIENTS) do
            table.insert(cl.inbox, { kind = "syncWeapon", id = item._id, ammo = item._ammo, md = deepcopy(item._md) })
        end
    end
    env.getNumActivePlayers = function()
        check(p.kind ~= "server", "getNumActivePlayers sur le serveur")
        return #p.players
    end
    env.getSpecificPlayer = function(i)
        if p.kind == "server" then return nil end
        return p.players[i + 1]
    end
    env.getText = function(k, ...)
        TRANSLATIONS_USED[k] = true
        local args = { ... }
        if #args == 0 then return k end
        return k .. "(" .. table.concat(args, "|") .. ")"
    end
    -- côté joueur seulement
    if p.kind ~= "server" then
        env.HaloTextHelper = { addGoodText = function(player, text) table.insert(player._halo, text) end,
                               addText = function(player, text) table.insert(player._halo, text) end }
        env.ISWorldMap = { IsAllowed = function() return MAP_ALLOWED end }
        -- ISWorldMap.ShowWorldMap du jeu : la carte n'est créée qu'à la première ouverture, puis gardée
        -- (ISWorldMap_instance) ; refusée sans l'option « carte du monde ».
        env.ISWorldMap.ShowWorldMap = function(playerNum)
            if not MAP_ALLOWED then return end
            if not env.ISWorldMap_instance then
                env.ISWorldMap_instance = MapUI.Window.make({ mapAPI = MapUI.Api.make({ _mi = p.mapItem,
                    _markers = MapUI.Markers.make({ _list = {} }) }) })
            end
            env.ISWorldMap_instance._visible = true
            p.mapOpened = (p.mapOpened or 0) + 1
        end
        env.ISMap = { SCALE = 0.666 }
        env.MapItem = { getSingleton = function() return p.mapItem end }
        env.UIWorldMap = { new = function(t)
            check(type(t) == "table", "UIWorldMap.new(table) attendu")
            p.hiddenMaps = (p.hiddenMaps or 0) + 1
            return UIWorldMapC.make({})
        end }
        env.IsoLightSource = { new = function() return {} end }
        -- menus du clic droit (ISContextMenu : addOption(nom, cible, fonction, ...), addSubMenu, getNew)
        env.ISContextMenu = { getNew = function(_, parent)
            check(parent ~= nil and parent.__menu, "ISContextMenu:getNew(menu parent) attendu")
            return newMenu()
        end }
        env.getTimestampMs = function() return 0 end
    end
    -- modules du jeu demandés par require
    env.require = function(name)
        if name == "TimedActions/ISUnloadBulletsFromFirearm" then
            env.ISUnloadBulletsFromFirearm = env.ISUnloadBulletsFromFirearm or { isValid = function() return true end, serverStart = function(self) self.started = true end,
                animEvent = function(self) self.unloaded = true end, complete = function() return true end }
            return
        elseif name == "TimedActions/ISRackFirearm" then
            env.ISRackFirearm = env.ISRackFirearm or { isValid = function() return true end, serverStart = function(self) self.started = true end,
                animEvent = function(self) self.unloaded = true end, complete = function() return true end }
            return
        elseif name == "TimedActions/ISReadABook" then
            -- lecture des papiers de l'histoire (KV_LoreClient.lua, testée par dev/test_lore.lua) : la fenêtre des
            -- imprimés du jeu, comme ISReadABook.lua (start au début, displayPrintMedia à la fin)
            env.ISReadABook = env.ISReadABook or { start = function() end, displayPrintMedia = function() end }
            return
        elseif name == "ISUI/ISToolTipInv" then
            -- media/lua/client/ISUI/ISToolTipInv.lua : render dessine l'infobulle de self.item (mesure puis dessin)
            env.ISToolTipInv = env.ISToolTipInv or { render = function(self)
                if self.item then self.item:DoTooltip(self.tooltip) end
                if self.item then self.item:DoTooltip(self.tooltip) end
            end }
            return
        elseif name == "ISUI/ISInventoryPaneContextMenu" then
            -- menu « Allumer / Éteindre » du jeu (KV_BladeClient.lua l'enveloppe)
            env.ISInventoryPaneContextMenu = env.ISInventoryPaneContextMenu or { onActivateItem = function(item, player)
                item:setActivated(not item:isActivated())
            end }
            return
        elseif name == "PZAPI/ModOptions" then
            -- options du joueur (PZAPI.ModOptions, media/lua/shared/PZAPI/ModOptions.lua) : touche et curseur
            env.Keyboard = env.Keyboard or { KEY_APOSTROPHE = 40 }
            env.getFileReader = function() return nil end   -- ModOptions.ini : voir test_reglages.lua
            env.getFileWriter = function() return nil end
            env.PZAPI = env.PZAPI or { ModOptions = { create = function(_, id, name)
                local o = { id = id }
                function o:addKeyBind(k, n, def) return { getValue = function() return def end } end
                function o:addSlider(k, n, a, b, step, def) return { getValue = function() return def end } end
                return o
            end } }
            return
        elseif name == "Definitions/ContainerButtonIcons" then
            env.ContainerButtonIcons = env.ContainerButtonIcons or { militarycrate = "crate", floor = "floor" }
            return
        elseif name == "Vehicles/VehicleDistributions" then
            env.VehicleDistributions = env.VehicleDistributions or { { PickUpTruck_Camo = { "pick-up" },
                PickUpVan_Camo = { "van" }, VanAmbulance = { "ambulance" }, CarLightsKST = { "police" } }, ArmyHeavy = { "camion lourd" } }
            return
        elseif name == "Items/ProceduralDistributions" then
            env.ProceduralDistributions = env.ProceduralDistributions or { list = setmetatable({}, { __index =
                function(t, k) local l = { items = {} }; rawset(t, k, l); return l end }) }
            env.ItemPickerJava = { Parse = function() end }
            return
        end
        for _, dir in ipairs({ "shared", "client", "server" }) do
            local k = dir .. "/" .. name .. ".lua"
            if SOURCES[k] then
                if p.kind == "server" and dir == "client" then
                    error("require d'un fichier de client/ sur le serveur : " .. name, 2)
                end
                p:loadFile(k)
                return
            end
        end
        error("require introuvable : " .. tostring(name), 2)
    end
    self.env = env
    return env
end

function Process:loadFile(k)
    if self.loaded[k] then return end
    self.loaded[k] = true
    local src = source(k)
    local chunk, err = load(src, "@" .. k, "t", self.env)
    if not chunk then error("syntaxe : " .. tostring(err)) end
    chunk()
end

-- Fichier sauté par ce processus (self.without = { "KV_Saucer", ... } : préfixes de noms de fichiers) ?
function Process:skips(k)
    for _, prefix in ipairs(self.without or {}) do
        if k:find("/KnoxVisitor/" .. prefix, 1, true) then return true end
    end
    return false
end

function Process:boot(pre)
    self:makeEnv()
    if pre then pre(self.env) end
    -- 0.4.0 : media/lua/shared/NPCs/ZombiesZoneDefinition.lua du jeu (partagé, chargé avant les mods)
    if GAME_ZZD then
        local f = assert(load(GAME_ZZD, "@ZombiesZoneDefinition.lua", "t", self.env))
        f()
    end
    local dirs = (self.kind == "server") and { "shared", "server" } or { "shared", "client", "server" }
    for _, dir in ipairs(dirs) do
        -- self.reverse : fichiers de chaque dossier dans l'ordre inverse (aucun appel d'un fichier à l'autre au chargement,
        -- hors require)
        local a, b, step = 1, #FILE_ORDER, 1
        if self.reverse then a, b, step = #FILE_ORDER, 1, -1 end
        for i = a, b, step do
            local f = FILE_ORDER[i]
            if f.dir == dir and not self:skips(f.key) then self:loadFile(f.key) end
        end
    end
    self:fire("OnInitGlobalModData", true)
    -- IsoWorld.init : les pièces de toutes les cellules sont lues par des fils (CreateStep1), attendus par CreateStep2,
    -- APRÈS OnInitGlobalModData ; OnLoadedMapZones vient ensuite. self.noMapZonesEvent : l'événement ne vient pas.
    self.mapLoaded = true
    self.mapZonesLoaded = true   -- 0.4.0 : zones de map_zone.bin lues (IsoWorld.init @3157-3178), avant l'événement
    if not self.noMapZonesEvent then self:fire("OnLoadedMapZones") end
    return self
end

-- Avance l'horloge minute par minute (EveryOneMinute à chaque minute, EveryTenMinutes toutes les 10).
function Process:advance(minutes)
    for _ = 1, minutes do
        -- 0.4.0 : les zombies déjà là au début de la minute sont affichés (un rhabillage doit être suivi de
        -- resetModelNextFrame, sinon le jeu garde l'ancien modèle à l'écran)
        for _, z in ipairs(self.zombies or {}) do z._shown = true end
        for _ = 1, TICKS_PER_MINUTE do self.tick = (self.tick or 0) + 1; self:fire("OnTick") end
        self.minute = (self.minute or 0) + 1
        self.hours = self.hours + 1 / 60
        if self.minute % 10 == 0 then self:fire("EveryTenMinutes") end -- GameTime.update : juste avant EveryOneMinute
        self:fire("EveryOneMinute")
    end
end

-- Messages en attente : commandes vers le serveur, puis envois vers chaque joueur.
local function findItemById(proc, id)
    local function inC(c)
        for _, it in ipairs(c._items) do
            if it._id == id then return it end
            if it._inv then local r = inC(it._inv); if r then return r end end
        end
    end
    for _, pl in ipairs(proc.players) do local r = inC(pl._inv); if r then return r end end
    for _, sq in pairs(proc.world.squares) do
        for _, o in ipairs(sq._objects) do for _, c in ipairs(o._containers) do local r = inC(c); if r then return r end end end
        for _, it in ipairs(sq._items) do if it._id == id then return it end end
    end
end

local function findContainerById(proc, cid, owner)
    if owner and owner.__class == Player then
        for _, pl in ipairs(proc.players) do if pl._user == owner._user then return pl._inv end end
    end
    for _, sq in pairs(proc.world.squares) do
        for _, o in ipairs(sq._objects) do for _, c in ipairs(o._containers) do if c._id == cid then return c end end end
    end
end

local function applyToClient(cl, m)
    local sq = m.x and cl.world.squares[key(m.x, m.y, m.z or 0)]
    if m.kind == "addObject" then
        if not sq and (m.z or 0) > 0 then
            -- IsoObject.loadFromRemoteBuffer : IsoCell.EnsureSurroundNotNull(x, y, z) crée les cases du niveau
            sq = newSquare(cl, m.x, m.y, m.z)
            cl.world.squares[key(m.x, m.y, m.z)] = sq
        end
        if not sq then return end
        local o = newObject(cl, sq, m.data.sprite)
        o._id = m.id
        o._spriteModel = m.data.spriteModel   -- IsoObject.save/load : nom du modèle (drapeau 8192) et ModData
        o._md = deepcopy(m.data.md or {})
        o._anims = deepcopy(m.data.anims)     -- sprites accrochés (IsoObject.save)
        o._floor = m.data.floor
        for _, cd in ipairs(m.data.containers) do
            local c = newContainer(cl, cd.type, o)
            c._id = cd.id
            c._explored = cd.explored
            for _, it in ipairs(cd.items) do
                local item = makeItem(cl, it.t); item._id = it.id; item._ammo = it.ammo; c:AddItem(item)
            end
            table.insert(o._containers, c)
        end
        if o._floor then
            if sq._objects[1] and sq._objects[1]._floor then table.remove(sq._objects, 1) end
            table.insert(sq._objects, 1, o)
        else
            table.insert(sq._objects, o)
        end
    elseif m.kind == "sprite" then
        if not sq then return end
        for _, o in ipairs(sq._objects) do
            if o._id == m.id then o._sprite = Sprite.make({ _name = m.sprite }); o._anims = m.anims end
        end
    elseif m.kind == "vehicle" then
        cl.vehicles = cl.vehicles or {}
        if m.ref then
            -- VehicleFullUpdate : BaseVehicle.save au moment de l'envoi (position, lacet, ModData, attelage, pièces)
            local v = m.ref
            local copy = { _script = v._script, _id = v._id, _x = v._x, _y = v._y, _yaw = v._yaw, _md = deepcopy(v._md),
                           _geom = true, _inWorld = true, _towingId = v._towing and v._towing._id or nil }
            for _, o in ipairs(cl.vehicles) do if o._id == v._id then return end end
            copy._corners = vehicleCorners(copy)
            table.insert(cl.vehicles, copy)
        else
            table.insert(cl.vehicles, { _script = m.script, _x0 = m.x0, _y0 = m.y0, _x1 = m.x1, _y1 = m.y1 })
        end
    elseif m.kind == "vehicleRemove" then
        for i, o in ipairs(cl.vehicles or {}) do if o._id == m.id then table.remove(cl.vehicles, i); break end end
    elseif m.kind == "towing" then
        -- VehicleTowingAttach (processClient : la paire dans VehicleManager.towedVehicleMap, puis addPointConstraint)
        cl.towed = cl.towed or {}
        cl.towed[m.a] = m.b
    elseif m.kind == "towingState" then
        -- VehicleTowingState, envoyé à la connexion (GameServer.sendInitialWorldState) : toute la table du serveur
        cl.towed = cl.towed or {}
        for k, v in pairs(m.map) do cl.towed[k] = v end
    elseif m.kind == "objModData" then
        if not sq then return end
        for _, o in ipairs(sq._objects) do if o._id == m.id then o._md = deepcopy(m.md) end end
    elseif m.kind == "removeObject" then
        if not sq then return end
        for i, o in ipairs(sq._objects) do if o._id == m.id then table.remove(sq._objects, i); break end end
    elseif m.kind == "worldItem" then
        if not sq then return end
        local item = makeItem(cl, m.t); item._id = m.id
        table.insert(sq._items, item)
    elseif m.kind == "zombie" then
        -- ZombiePacket : le numéro de tenue du serveur à l'envoi ; le joueur habille par ce numéro
        -- (NetworkZombieSimulator.parseZombie @156-164, ModelManager.dressInRandomOutfit @29-61 ; affiché : rhabillé par
        -- clothingItemChanged quand ses vêtements arrivent)
        local id = m.ref and m.ref._id or 0
        table.insert(cl.zombies, Zombie.make({ _proc = cl, _x = m.x, _y = m.y, _id = id, _outfit = outfitIdName(id),
            _visual = outfitIdName(id), _female = outfitIdFemale(id), _ghost = false }))
    elseif m.kind == "addItem" then
        local c = findContainerById(cl, m.cid, m.owner)
        if c then local item = makeItem(cl, m.t); item._id = m.id; item._ammo = m.ammo; c:AddItem(item) end
    elseif m.kind == "removeItem" then
        local it = findItemById(cl, m.id)
        if it and it._container then it._container:DoRemoveItem(it) end
    elseif m.kind == "syncWeapon" then
        local it = findItemById(cl, m.id)
        if it then it._ammo = m.ammo; it._md = m.md end
    elseif m.kind == "syncItem" then
        local it = findItemById(cl, m.id)
        if it then it._cond = m.cond end
    elseif m.kind == "command" then
        cl:fire("OnServerCommand", m.module, m.cmd, m.args)
    end
end

local function flush()
    for _ = 1, 4 do
        local q = NET.toServer
        NET.toServer = {}
        for _, m in ipairs(q) do
            if SERVER then
                local sp
                for _, pl in ipairs(SERVER.players) do if pl._user == m.user then sp = pl end end
                SERVER:fire("OnClientCommand", m.module, m.cmd, sp, m.args)
            end
        end
        for _, cl in ipairs(CLIENTS) do
            local inbox = cl.inbox
            cl.inbox = {}
            for _, m in ipairs(inbox) do applyToClient(cl, m) end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- Aides des scénarios
local function siteOf(proc) return proc.moddata["KnoxVisitor_Site"] end

local function resetWorld()
    NET.toServer = {}
    SERVER = nil
    CLIENTS = {}
    for k in pairs(SANDBOX) do SANDBOX[k] = nil end
    MAP_ALLOWED = true
    FLOOR_AT = nil
end

-- Aides du site v2
local function srvOf(proc) return proc.env.KnoxVisitor.Site.server end
local function planOf(proc) return srvOf(proc).plan() end
local function forceSpot(proc, id)
    proc.moddata["KnoxVisitor_Site"] = proc.moddata["KnoxVisitor_Site"] or {}
    proc.moddata["KnoxVisitor_Site"].spot = id
end
local function loadPlan(proc, plan, margin)
    local bb = plan.bbox
    local m = margin or 2
    loadRect(proc, bb.x0 - m, bb.y0 - m, bb.x1 + m, bb.y1 + m)
end
local function sqAt(proc, x, y) return proc.world.squares[key(x, y, 0)] end
-- 0.4.0 : ce que le barrage de police (KV_SiteRoadblock.lua) met dans un plan : zombies, véhicules, objets (rb = vrai)
local function rbCount(plan)
    local n = { zombies = 0, vehicles = 0, objs = 0 }
    for _, op in pairs(plan.squares) do
        for _, z in ipairs(op.zombies or {}) do if z.rb then n.zombies = n.zombies + 1 end end
        for _, o in ipairs(op.objs or {}) do if o.rb then n.objs = n.objs + 1 end end
    end
    for _, u in ipairs(plan.units) do if u.rb then n.vehicles = n.vehicles + 1 end end
    return n
end
-- objets posés par le mod sur les cases du plan (marque KV_site)
local function siteObjects(proc, plan)
    local out = {}
    for _, op in pairs(plan.squares) do
        local sq = sqAt(proc, op.x, op.y)
        if sq then
            for i, o in ipairs(sq._objects) do
                if i > 1 and o._md and o._md.KV_site then table.insert(out, o) end
            end
        end
    end
    return out
end
local function clientObjects(proc, plan)
    local out = {}
    for _, op in pairs(plan.squares) do
        local sq = sqAt(proc, op.x, op.y)
        if sq then for i, o in ipairs(sq._objects) do
            local nm = spriteName(o)
            if i > 1 and not (nm:find("^e_") or nm:find("^f_bushes") or nm:find("^blends_")) then table.insert(out, o) end
        end end
    end
    return out
end
local function marked(proc, plan)
    local n = 0
    for _, op in pairs(plan.squares) do
        local sq = sqAt(proc, op.x, op.y)
        if sq and sq._md.KV_sq then n = n + 1 end
    end
    return n
end
-- Le toit de la baraque (0.1.2) : les tuiles de sol posées à z > 0 sur la carte d'un processus, et leur nombre par case.
local ROOF_TILE = "industry_trucks_01_38"
local function roofTiles(proc)
    local out, perSquare = {}, 0
    for _, sq in pairs(proc.world.squares) do
        if sq._z > 0 then
            local n = 0
            for _, o in ipairs(sq._objects) do
                if spriteName(o) == ROOF_TILE then table.insert(out, o); n = n + 1 end
            end
            perSquare = math.max(perSquare, n)
        end
    end
    return out, perSquare
end
-- Contrôle du toit : n tuiles, à z = 1, chacune en sol (1er objet) au-dessus d'une case intérieure, salie de suie.
local function checkRoof(proc, plan, n, tag)
    local tiles, perSquare = roofTiles(proc)
    check(#tiles == n and perSquare <= 1, tag .. " : toit de " .. n .. " tuiles, une par case (" .. #tiles .. ")")
    local roof
    for _, u in ipairs(plan.units) do if u.kind == "roof" and u.sprite == ROOF_TILE then roof = u end end
    local keys, soot = {}, 0
    for _, k in ipairs(roof.keys) do keys[k] = true end
    for _, o in ipairs(tiles) do
        local sq = o._sq
        local k = sq._x .. "," .. sq._y
        check(sq._z == 1 and keys[k] and sq._objects[1] == o, tag .. " : toit hors de l'intérieur ou pas en sol (" .. k .. "," .. sq._z .. ")")
        local want = roof.grime[k]
        check(#(o._anims or {}) == #want, tag .. " : suie du toit en " .. k)
        for i, a in ipairs(o._anims or {}) do check(a == want[i], tag .. " : suie du toit en " .. k) end
        if #want > 0 then soot = soot + 1 end
    end
    check(n == 0 or soot >= 10, tag .. " : toit sali de suie (" .. soot .. " tuiles)")
    return tiles
end

local function k7Container(proc)
    local d = SERVER and siteOf(SERVER) or siteOf(proc)
    local sq = proc.world.squares[key(d.k7.x, d.k7.y, d.k7.z)]
    for _, o in ipairs(sq._objects) do
        for _, c in ipairs(o._containers) do if c._type == "KV_K7" then return c end end
    end
end
local function countType(c, t)
    local n = 0
    for _, it in ipairs(c._items) do if it._fullType == t then n = n + 1 end end
    return n
end
-- Le tir d'une arme, comme ISReloadWeaponAction.onShoot : la charge n'est retirée que si isClient() est faux.
local function shoot(proc, gun)
    if proc.kind ~= "client" and gun._ammo >= 1 then gun._ammo = gun._ammo - 1 end
end
local function logged(proc, text)
    for _, l in ipairs(proc.logs) do if l:find(text, 1, true) then return true end end
    return false
end
-- Un faux lot « soucoupe » qui suit l'interface de server/KnoxVisitor/KV_Saucer.lua (v0.1/soucoupe, d649371) :
-- footprint(groupe, rot), pairOffset(groupe, rot), placeOne(groupe, x, y, z, rot, sx, sy) (objets KV_site, KV_saucer).
local function fakeSaucer(proc)
    local G = { A = { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }, B = { { 0, 0 }, { 1, 0 }, { 0, 1 } }, D = { { 0, 0 }, { 1, 1 } } }
    local OFF = { A = { -2, 0 }, B = { 3, 1 }, D = { 0, 3 } }
    local function rotate(dx, dy, r)
        if r == 90 then return -dy, dx elseif r == 180 then return -dx, -dy elseif r == 270 then return dy, -dx end
        return dx, dy
    end
    local S = { calls = {} }
    function S.footprint(g, r)
        local out = {}
        for _, d in ipairs(G[g] or {}) do local x, y = rotate(d[1], d[2], r); table.insert(out, { x, y, dx = x, dy = y }) end
        return out
    end
    function S.pairOffset(g, r) local o = OFF[g]; if not o then return nil, nil end return rotate(o[1], o[2], r) end
    function S.placeOne(g, x, y, z, r, sx, sy)
        table.insert(S.calls, { g, x, y, z, r, sx, sy })
        for _, d in ipairs(G[g] or {}) do
            local dx, dy = rotate(d[1], d[2], r)
            if x + dx == sx and y + dy == sy then
                local sq = proc.world.squares[key(sx, sy, z)]
                local o = newObject(proc, sq, "boulders_0")
                o._solid = true
                o._md.KV_site = true
                o._md.KV_saucer = g
                sq:AddTileObject(o)
                o:transmitCompleteItemToClients()
                return 1
            end
        end
        return 0
    end
    function S.place() error("le site pose la soucoupe case par case (placeOne)") end
    return S
end

local n = 0
local function ok(msg) n = n + 1; print("  ok " .. n .. " : " .. msg) end

---------------------------------------------------------------------------------------------------
-- Les sols de la 0.1.2 : cratère « terre retournée », glissade, aire « plaques d'atterrissage ».
-- Côtés d'un fondu : propriétés FloorAttachmentN/W/E/S des tuiles du jeu (repli sans le jeu : les mêmes, relevées
-- avec dev/pz_tiles.py dans media/tile_definitions 42.22.2).
local BURNT_SIDES = { [16] = "N", [20] = "N", [29] = "N", [17] = "W", [21] = "W", [28] = "W", [18] = "E", [22] = "E",
                      [30] = "E", [19] = "S", [23] = "S", [31] = "S", [24] = "ES", [25] = "NW", [26] = "SW", [27] = "EN" }
local function attachSides(name)
    local out, pr = {}, TILE_PROPS[name]
    if pr then
        for _, sd in ipairs({ "N", "W", "E", "S" }) do if pr["FloorAttachment" .. sd] then out[sd] = true end end
        return out
    end
    for c in (BURNT_SIDES[tonumber(name:match("^floors_burnt_01_(%d+)$") or "") or -1] or ""):gmatch(".") do out[c] = true end
    return out
end
local NB4 = { N = { 0, -1 }, W = { -1, 0 }, E = { 1, 0 }, S = { 0, 1 } }
local CRATER_MAT = { halo = 0, clay = 1, dirt = 2, burnt = 3 }
local STRONG_FLOOR = { road = true, berm = true, ruts = true, helipad = true, interior = true, skid = true }
local function floorKind(plan, x, y)
    local op = plan.squares[x .. "," .. y]
    return op and op.floor and op.floor.kind
end
-- matière du cratère d'une case (0 herbe, 1 argile, 2 terre, 3 brûlé) ; nil : la piste, l'aire, le poste
local function craterMat(plan, x, y)
    local k = floorKind(plan, x, y)
    if STRONG_FLOOR[k] then return nil end
    return CRATER_MAT[k] or 0
end
-- Contrôles d'un plan : brûlé jamais tourné vers une case non brûlée, brûlé plein sur terre, aucune case isolée, au
-- plus 8 fondus par case, herbe en décalages, plus de gravier ni de sol brûlé plein de la 0.1.1, décor hors des cases
-- réservées. Rend les comptes par sorte de sol.
local function checkPlanFloors(plan, tag)
    local n = { mud = 0, blobs = 0, decor = 0, grate = 0, haloBlobs = 0, craterGrass = 0 }
    local CLAY = { blends_natural_01_96 = true, blends_natural_01_101 = true, blends_natural_01_102 = true, blends_natural_01_103 = true }
    local function burntAt(x, y) local k = floorKind(plan, x, y); return k == "burnt" or k == "skid" end
    for _, op in pairs(plan.squares) do
        local f = op.floor
        if f then
            n[f.kind] = (n[f.kind] or 0) + 1
            check(#f.overlays + #f.grass <= 8, tag .. " : plus de 8 fondus sur une case (" .. op.x .. "," .. op.y .. ")")
            check(f.base == nil or not f.base:find("^blends_street_01_") and not f.base:find("^floors_burnt_01_"),
                tag .. " : sol de la 0.1.1 (gravier ou brûlé plein) " .. tostring(f.base))
            for _, g in ipairs(f.grass) do
                check(math.type(g) == "integer" and g >= 1 and g <= 15 and g ~= 5 and g ~= 6 and g ~= 7, tag .. " : herbe en décalage attendue")
            end
            for _, o in ipairs(f.overlays) do
                if o:find("^floors_burnt_01_") and f.kind ~= "burnt" and f.kind ~= "skid" then
                    local sides = attachSides(o)
                    local any = false
                    for sd in pairs(sides) do
                        any = true
                        check(burntAt(op.x + NB4[sd][1], op.y + NB4[sd][2]),
                            tag .. " : brûlé tourné vers une case non brûlée (" .. o .. " en " .. op.x .. "," .. op.y .. ", côté " .. sd .. ")")
                    end
                    check(any, tag .. " : morceau de brûlé sans côté " .. o)
                end
                if o:find("^blends_natural_01_12%d$") then
                    n.blobs = n.blobs + 1
                    if f.kind == "halo" then n.haloBlobs = n.haloBlobs + 1 end
                end
                if o == "industry_01_38" then n.grate = n.grate + 1 end
                for _, m in ipairs({ 27, 32, 33, 40, 41, 42, 44 }) do   -- boue de l'aire (celle des ornières à part)
                    if o == "overlay_grime_floor_01_" .. m then
                        if f.kind == "ruts" then n.rutsMud = (n.rutsMud or 0) + 1 else n.mud = n.mud + 1 end
                    end
                end
            end
            if (f.kind == "clay" or f.kind == "dirt") and #f.grass > 0 then n.craterGrass = n.craterGrass + 1 end
            check(f.kind ~= "clay" or CLAY[f.base], tag .. " : argile = blends_natural_01_96/101/102/103")
            check(f.kind ~= "dirt" or f.base:find("^blends_natural_01_[67]%d$"), tag .. " : terre = blends_natural_01_64/69/70/71")
            if f.kind == "burnt" or f.kind == "skid" then
                check(f.base and f.base:match("^blends_natural_01_(%d+)$") and tonumber(f.base:match("(%d+)$")) >= 64
                    and f.overlays[1] == "floors_burnt_01_25" and f.overlays[2] == "floors_burnt_01_24",
                    tag .. " : brûlé = terre + brûlé plein (25 puis 24)")
            end
        end
        for _, o in ipairs(op.objs or {}) do
            if o.sprite:find("^d_generic_1_") then
                n.decor = n.decor + 1
                check(not op.reserved, tag .. " : décor du cratère sur une case réservée")
                for _, o2 in ipairs(op.objs) do   -- seul un bord (clôture, poteau) ou un panneau peut partager sa case
                    check(o2 == o or o2.edge or o2.sign, tag .. " : décor du cratère sur un objet du plan " .. o2.sprite)
                end
                check(not STRONG_FLOOR[floorKind(plan, op.x, op.y)], tag .. " : décor sur la piste, l'aire ou le poste")
            end
        end
    end
    -- aucune case isolée (ses 4 voisines d'une même autre matière : un losange net)
    local bb = plan.bbox
    for x = bb.x0, bb.x1 do
        for y = bb.y0, bb.y1 do
            local m = craterMat(plan, x, y)
            local a, b, c, d = craterMat(plan, x, y - 1), craterMat(plan, x - 1, y), craterMat(plan, x + 1, y), craterMat(plan, x, y + 1)
            check(not (m and a and a == b and b == c and c == d and a ~= m), tag .. " : case isolée en " .. x .. "," .. y)
        end
    end
    return n
end
-- 0.4.0, bords de la piste (version A « demi-cases vanilla », choisie par le joueur le 03/12/2026) : chaque case de
-- terre de la piste, du parc et des ornières suit la règle des chemins de terre de la carte (343 151 cases de terre de
-- la carte vanilla portent une demi-case d'herbe, 6 479 cases une demi-case de terre ; étude des bords) : deux côtés
-- d'herbe qui se suivent -> la demi-case (+1 N+W, +2 E+S, +3 S+W, +4 E+N), un côté seul -> la bande (+8..+11), et rien
-- d'autre ; les côtés couverts par ces morceaux (FloorAttachment des tuiles du jeu, repli : relevés avec dev/pz_tiles.py)
-- sont exactement les côtés d'herbe. Une diagonale de la piste a 4 rangées (une de plus du côté (sy, -sx)) ; ses deux
-- rangées du milieu restent de la terre pleine (sans herbe) : avec les demi-rangées du bord, 3 rangées de terre visible,
-- soit 3 / racine(2) = 2,1 cases en travers. Une case du bord dont les deux voisines du dehors sont de l'herbe porte la
-- demi-case. Rend les comptes dans st (demi-cases sur la piste, bords de diagonale, demi-cases de ces bords).
-- (dans un bloc : le bloc principal du banc est à la limite de 200 variables locales de Lua)
local checkTrackEdges
do
local TRACK_FLOOR = { road = true, berm = true, ruts = true }
-- ce que le plan ne compte pas comme de l'herbe pour les fondus (nbMat : terre, brûlé, argile)
local NOT_GRASS = { road = true, berm = true, ruts = true, helipad = true, interior = true, skid = true, clay = true,
                    dirt = true, burnt = true }
local EDGE_HALF = { { "N", "W", 1 }, { "E", "S", 2 }, { "S", "W", 3 }, { "E", "N", 4 } }
local EDGE_BAND = { N = 8, W = 9, E = 10, S = 11 }
-- une voisine compte-t-elle comme de l'herbe pour les fondus de la piste ? (le plan à contrôler est construit sans la
-- guérite ni le mirador : voir l'appel)
local function edgeGrass(plan, x, y)
    return not NOT_GRASS[floorKind(plan, x, y) or "-"]
end
local GRASS_PIECE_SIDES = { [1] = "NW", [2] = "ES", [3] = "SW", [4] = "EN", [8] = "N", [9] = "W", [10] = "E", [11] = "S",
                            [12] = "N", [13] = "W", [14] = "E", [15] = "S" }
function checkTrackEdges(plan, route, tag, st)
    for _, op in pairs(plan.squares) do
        local f = op.floor
        if f and TRACK_FLOOR[f.kind] then
            local grass, left = {}, {}
            for _, sd in ipairs({ "N", "W", "E", "S" }) do
                local d = NB4[sd]
                grass[sd] = edgeGrass(plan, op.x + d[1], op.y + d[2])
                left[sd] = grass[sd]
            end
            local want = {}
            for _, hp in ipairs(EDGE_HALF) do
                if left[hp[1]] and left[hp[2]] then want[#want + 1] = hp[3]; left[hp[1]], left[hp[2]] = false, false end
            end
            for _, sd in ipairs({ "N", "W", "E", "S" }) do if left[sd] then want[#want + 1] = EDGE_BAND[sd] end end
            if table.concat(f.grass, ",") ~= table.concat(want, ",") then
                local nk = {}
                for _, sd in ipairs({ "N", "W", "E", "S" }) do
                    nk[#nk + 1] = sd .. "=" .. tostring(floorKind(plan, op.x + NB4[sd][1], op.y + NB4[sd][2]))
                end
                check(false, tag .. " : bord de la piste (" .. f.kind .. ") en " .. op.x .. "," .. op.y .. " : herbe {" ..
                    table.concat(f.grass, ",") .. "} au lieu de {" .. table.concat(want, ",") .. "} ; voisines " .. table.concat(nk, " "))
            end
            local covered = {}
            for _, g in ipairs(f.grass) do
                local sides = attachSides("blends_natural_01_" .. (16 + g))
                if next(sides) == nil then
                    for c in (GRASS_PIECE_SIDES[g] or ""):gmatch(".") do sides[c] = true end
                end
                for sd in pairs(sides) do
                    check(grass[sd] and not covered[sd], tag .. " : morceau d'herbe " .. (16 + g) .. " tourné vers la terre ou en double en " ..
                        op.x .. "," .. op.y .. " (côté " .. sd .. ")")
                    covered[sd] = true
                end
                if g <= 4 then st.halves = st.halves + 1 end
            end
            for sd, v in pairs(grass) do
                check(not v or covered[sd], tag .. " : côté d'herbe sans morceau en " .. op.x .. "," .. op.y .. " (" .. sd .. ")")
            end
        end
    end
    local road = route.road
    for i = 1, #road - 1 do
        local ax, ay, bx, by = road[i][1], road[i][2], road[i + 1][1], road[i + 1][2]
        local sx = (bx > ax and 1) or (bx < ax and -1) or 0
        local sy = (by > ay and 1) or (by < ay and -1) or 0
        local steps = math.max(math.abs(bx - ax), math.abs(by - ay))
        if sx ~= 0 and sy ~= 0 then
            for s2 = 1, steps - 1 do
                local px, py = ax + sx * s2, ay + sy * s2
                -- les 4 rangées (niveau x * sy - y * sx) : c - 1, c, c + 1 (le losange), c + 2 (la rangée de la 0.4.0)
                for _, q in ipairs({ { px - sy, py }, { px, py + sx }, { px, py }, { px + sy, py }, { px, py - sx },
                                     { px + sy, py - sx } }) do
                    check(STRONG_FLOOR[floorKind(plan, q[1], q[2]) or "-"], tag .. " : diagonale de la piste sans ses 4 rangées en " ..
                        q[1] .. "," .. q[2])
                end
                for _, q in ipairs({ { px, py }, { px + sy, py } }) do
                    local f = plan.squares[q[1] .. "," .. q[2]].floor
                    check(not TRACK_FLOOR[f.kind] or #f.grass == 0, tag .. " : herbe au milieu de la diagonale en " .. q[1] .. "," .. q[2])
                end
                -- les cases du bord (rangées c - 1 et c + 2) : demi-case si leurs deux voisines du dehors sont de l'herbe
                for _, e in ipairs({ { px - sy, py, -1 }, { px, py + sx, -1 }, { px + sy, py - sx, 1 } }) do
                    local f = plan.squares[e[1] .. "," .. e[2]].floor
                    if TRACK_FLOOR[f.kind] and edgeGrass(plan, e[1] + e[3] * sy, e[2]) and edgeGrass(plan, e[1], e[2] - e[3] * sx) then
                        st.diagEdges = st.diagEdges + 1
                        local half = false
                        for _, g in ipairs(f.grass) do if g >= 1 and g <= 4 then half = true end end
                        check(half, tag .. " : bord de diagonale sans demi-case d'herbe en " .. e[1] .. "," .. e[2])
                        if half then st.diagHalves = st.diagHalves + 1 end
                    end
                end
            end
        end
    end
end
end

-- La forme du cratère dans le repère local (u, v) : la même pour les quatre côtés et à chaque endroit.
local function craterSignature(plan)
    local t = {}
    for v = -plan.half, plan.half do
        for u = -plan.half, plan.half do
            local x, y = plan.world(u, v)
            local op = plan.squares[x .. "," .. y]
            local m = craterMat(plan, x, y)
            -- 0.1.3 : le carré du mirador (6 x 6 du repère local) : son bloc de 5 x 6 est fixe dans le monde
            if op and op.reserved == "building" then t[#t + 1] = "b" else t[#t + 1] = m and tostring(m) or "x" end
        end
    end
    return table.concat(t)
end
-- Un plan en texte (pour comparer deux constructions : même résultat sur chaque machine, à chaque chargement).
local function planText(plan)
    local keys = {}
    for k in pairs(plan.squares) do keys[#keys + 1] = k end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do
        local op = plan.squares[k]
        local f = op.floor
        out[#out + 1] = k .. (f and (":" .. f.kind .. ":" .. tostring(f.base) .. ":" .. table.concat(f.overlays, ",") .. ":" ..
            table.concat(f.grass, ",")) or "")
        for _, o in ipairs(op.objs or {}) do out[#out + 1] = o.sprite end
    end
    for _, u in ipairs(plan.units) do out[#out + 1] = u.id .. ":" .. table.concat(u.keys, ";") end
    return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------
-- Scénarios
local SCENARIOS = {}
local function scenario(name, f) table.insert(SCENARIOS, { name = name, f = f }) end

scenario("plan : 9 endroits x 3 tailles, rotation, sols sans damier, piste, réserves, zombies", function()
    resetWorld()
    local solo = newProcess("solo", "plan"):boot()
    local Site = solo.env.KnoxVisitor.Site
    local P = Site.Plan
    -- rotation des bords (calcul à la main, voir KV_SitePlan.lua)
    local function e(side, u, v, edge) local x, y, s2 = P.rotEdge(side, u, v, edge); return x .. "," .. y .. s2 end
    check(e("S", 3, 4, "N") == "3,4N" and e("S", 3, 4, "W") == "3,4W", "bord, côté S : inchangé")
    check(e("N", 3, 4, "N") == "-3,-3N" and e("N", 3, 4, "W") == "-2,-4W", "bord, côté N")
    check(e("E", 3, 4, "N") == "4,-3W" and e("E", 3, 4, "W") == "4,-2N", "bord, côté E")
    check(e("W", 3, 4, "N") == "-3,3W" and e("W", 3, 4, "W") == "-4,3N", "bord, côté W")
    check(P.rotDir("E", "N") == "W" and P.rotDir("W", "N") == "E" and P.rotDir("N", "N") == "S", "directions tournées")
    local parts = {}
    local shapes, sides, craterSize = {}, {}, {}
    local shareSum = {}   -- 0.4.0 : zombies par tenue et par taille, sur les 9 endroits
    local edgeSt = { halves = 0, diagEdges = 0, diagHalves = 0 }   -- 0.4.0 : bords de la piste (checkTrackEdges)
    for _, spot in ipairs(Site.SPOTS) do
        for _, size in ipairs({ "S", "M", "L" }) do
            local want = P.DEFAULT_ZOMBIES[size]
            local plan = P.build(spot.id, size, want, {})
            local tag = spot.id .. size
            local layout = Site.LAYOUTS[size]
            local route = Site.ROUTES[spot.id][size]
            check(plan.x == route.x and plan.y == route.y, tag .. " : centre de la piste")
            -- l'emprise entière est nettoyée (plus d'arbre oublié dans le cordon)
            for u = -layout.half, layout.half do
                for v = -layout.half, layout.half do
                    local x, y = plan.world(u, v)
                    check(plan.squares[x .. "," .. y] and plan.squares[x .. "," .. y].clear, tag .. " : case de l'emprise non nettoyée")
                end
            end
            -- la piste : chaque point de la ligne, du raccord à l'entrée, est en terre
            local road = route.road
            for i = 1, #road - 1 do
                local ax, ay, bx, by = road[i][1], road[i][2], road[i + 1][1], road[i + 1][2]
                local sx = (bx > ax and 1) or (bx < ax and -1) or 0
                local sy = (by > ay and 1) or (by < ay and -1) or 0
                for s2 = 0, math.max(math.abs(bx - ax), math.abs(by - ay)) do
                    local op = plan.squares[(ax + sx * s2) .. "," .. (ay + sy * s2)]
                    check(op and op.floor and op.floor.base, tag .. " : la piste a un trou")
                end
            end
            -- les sols de la 0.1.2 (cratère, aire) : contrôles communs ; cases paires ET impaires (pas de damier)
            local nf = checkPlanFloors(plan, tag)
            -- 0.4.0 : bords de la piste (version A). Le plan pose les sols (étape 4) avant la guérite et le mirador (étape
            -- 5c, KV_SiteBuildings.lua, qui remplace le sol de leurs cases par un plancher) : on contrôle le même plan
            -- construit sans eux, où chaque voisine a encore le sol que la piste a vu ; ses autres sols sont les mêmes
            local savedBld = P.stepBuildings
            P.stepBuildings = nil
            local okE, errE = pcall(function() checkTrackEdges(P.build(spot.id, size, want, {}), route, tag, edgeSt) end)
            P.stepBuildings = savedBld
            if not okE then error(errE, 0) end
            local even, odd = 0, 0
            for k2, op in pairs(plan.squares) do
                local f = op.floor
                if f and CRATER_MAT[f.kind] and f.kind ~= "halo" then
                    if (op.x + op.y) % 2 == 0 then even = even + 1 else odd = odd + 1 end
                end
                -- rien d'autre qu'un objet du site sur une case réservée ; pas de zombie dessus
                if op.reserved then
                    check(not op.zombies, tag .. " : zombie sur une case réservée")
                    if op.reserved ~= "saucer" then
                        -- 0.1.3 : la guérite et le mirador ont leurs meubles et leurs pieds sur leurs cases (bld)
                        for _, o in ipairs(op.objs or {}) do
                            check(o.edge or o.sign or (op.reserved == "building" and o.bld), tag .. " : objet sur une case réservée " .. o.sprite)
                        end
                    end
                end
                for _, o in ipairs(op.objs or {}) do
                    check(GAME_TILES == nil or GAME_TILES[o.sprite], tag .. " : tuile inconnue du jeu " .. o.sprite)
                end
                if f then
                    for _, o in ipairs(f.overlays) do check(GAME_TILES == nil or GAME_TILES[o], tag .. " : fondu inconnu " .. o) end
                    check(f.base == nil or GAME_TILES == nil or GAME_TILES[f.base], tag .. " : sol inconnu")
                end
            end
            check(even > 0.4 * (even + odd) and odd > 0.4 * (even + odd), tag .. " : cratère sur les deux parités")
            -- le cratère : un petit coeur brûlé, de l'argile, de la terre, des mottes et des objets ; plus grand en M, en L
            check((nf.burnt or 0) >= 8 and (nf.clay or 0) >= 25 and (nf.dirt or 0) >= 80 and nf.blobs >= 20 and nf.decor >= 20
                and nf.haloBlobs >= 10 and nf.craterGrass >= 20,
                tag .. " : cratère (brûlé " .. tostring(nf.burnt) .. ", argile " .. tostring(nf.clay) .. ", terre " ..
                tostring(nf.dirt) .. ", mottes " .. nf.blobs .. " dont " .. nf.haloBlobs .. " sur l'herbe, objets " .. nf.decor ..
                ", herbe d'origine sur " .. nf.craterGrass .. ")")
            craterSize[size] = math.max(craterSize[size] or 0, (nf.burnt or 0) + (nf.clay or 0) + (nf.dirt or 0))
            -- la forme dans le repère du plan : la même aux 9 endroits (4 côtés, miroir du poste compris)
            local sig = craterSignature(plan)
            shapes[size] = shapes[size] or sig
            check(shapes[size] == sig, tag .. " : forme du cratère différente selon l'endroit ou le côté")
            sides[size] = sides[size] or {}
            sides[size][route.side] = true
            -- l'aire (M et L) : 7 x 7 cases ; grille au milieu (5 x 5), anneau de terre au bord, coins coupés en biais
            local pad = layout.floor.helipad
            if pad then
                local corners = 0
                for i = 1, #pad - 1, 2 do
                    local x, y = plan.world(pad[i], pad[i + 1])
                    local f = plan.squares[x .. "," .. y].floor
                    check(f and f.kind == "helipad" and f.base:find("^blends_natural_01_") and tonumber(f.base:match("(%d+)$")) >= 64,
                        tag .. " : aire = terre")
                    local inner = true
                    for _, d in pairs(NB4) do
                        if floorKind(plan, x + d[1], y + d[2]) ~= "helipad" then inner = false end
                    end
                    local grate = false
                    for _, o in ipairs(f.overlays) do if o == "industry_01_38" then grate = true end end
                    check(grate == inner, tag .. " : grille au milieu seulement (" .. pad[i] .. "," .. pad[i + 1] .. ")")
                    check(inner == (#f.grass == 0), tag .. " : herbe au bord de l'aire seulement")
                    for _, g in ipairs(f.grass) do if g >= 1 and g <= 4 then corners = corners + 1 end end
                end
                check(#pad == 98 and nf.grate == 25 and corners == 4 and nf.mud >= 8,
                    tag .. " : aire 7 x 7, grille 5 x 5, 4 coins en biais, boue (" .. nf.grate .. "/" .. corners .. "/" .. nf.mud .. ")")
            end
            -- les sols des listes du plan (piste du camp, aire) : chaque case a son sol (pas de damier)
            for kind, list in pairs(layout.floor) do
                for i = 1, #list - 1, 2 do
                    local x, y = plan.world(list[i], list[i + 1])
                    check(kind == "roadedge" or floorKind(plan, x, y), tag .. " : case du plan sans sol (" .. kind .. ")")
                end
            end
            -- même plan si on le refait (même machine) : rien d'aléatoire
            if spot.id == "I" then check(planText(plan) == planText(P.build(spot.id, size, want, {})), tag .. " : plan refait différent") end
            -- bords : pas deux fois le même bord d'une case (N, W ; un coin compte pour les deux), un poteau au plus
            for k2, op in pairs(plan.squares) do
                local c = {}
                for _, o in ipairs(op.objs or {}) do
                    if o.edge and not o.over then   -- over : grille ou crasse sur un mur de la guérite (0.1.3)
                        for sd in ((o.edge == "NW") and "NW" or o.edge):gmatch(".") do
                            check(not c[sd], tag .. " : bord en double en " .. k2 .. " (" .. o.sprite .. ")")
                            c[sd] = true
                        end
                    end
                end
            end
            -- unités : caisse K-7 avec plusieurs cases possibles, camions selon la taille, direction tournée
            local trucks, k7 = 0, nil
            for _, u in ipairs(plan.units) do
                if u.kind == "vehicle" and not u.rb then      -- 0.4.0 : les véhicules du barrage : scénario « barrage »
                    trucks = trucks + 1
                    check(u.dir == P.rotDir(route.side, "N"), tag .. " : camion mal tourné")
                elseif u.kind == "k7" then k7 = u end
            end
            check(trucks == ({ S = 2, M = 3, L = 4 })[size], tag .. " : camions " .. trucks)   -- 0.4.0 : l'ambulance du jeu à la place de l'épave brûlée en M et L
            check(k7 and #k7.keys >= 3, tag .. " : cases possibles de la caisse K-7")
            -- zombies : le nombre demandé, 63 % de l'armée, 37 % de combinaisons (0.4.0 : plus de civils)
            check(plan.zombiePlaced == want, tag .. " : zombies " .. plan.zombiePlaced .. "/" .. want)
            local army = plan.zombieByCat.army or 0
            check(army >= 0.60 * want and army <= 0.66 * want, tag .. " : part de l'armée " .. army)
            check((plan.zombieByCat.hazmat or 0) >= 0.33 * want, tag .. " : combinaisons autour de la soucoupe")
            local civil = 0
            for _, op in pairs(plan.squares) do
                for _, z in ipairs(op.zombies or {}) do
                    -- 0.4.0 : les 2 policiers du barrage de police (z.rb) ne sont pas des zombies du camp
                    if not z.rb and not W.SITE[z[1]] then civil = civil + 1 end
                end
            end
            check(civil == 0, tag .. " : que des soldats et des combinaisons (" .. civil .. " autres)")
            -- 0.4.0, tous les types de militaires (P.MIX) : le même plan sans mélange ne diffère que par les tenues
            -- mélangées, à la même case, même rang, mêmes femmes ; parts exactes ; jaunes au plus près de la soucoupe ;
            -- masques à gaz mêlés aux soldats en casque (pas regroupés)
            local savedMix = P.MIX
            P.MIX = {}
            local base = P.build(spot.id, size, want, {})
            P.MIX = savedMix
            local cnt, changed = {}, 0
            local yellowMax, khakiMin, masks, helmets = -1, math.huge, {}, {}
            for k2, op in pairs(plan.squares) do
                local bop = base.squares[k2]
                check(#(op.zombies or {}) == #((bop and bop.zombies) or {}), tag .. " : mélange : zombies déplacés en " .. k2)
                for zi, z in ipairs(op.zombies or {}) do
                  if not z.rb then   -- 0.4.0 : les zombies du barrage de police ne sont pas dans le mélange du camp
                    local bz = bop.zombies[zi]
                    cnt[z[1]] = (cnt[z[1]] or 0) + 1
                    check(bz[2] == z[2], tag .. " : mélange : femmes changées (" .. bz[1] .. " " .. bz[2] .. " -> " .. z[1] .. " " .. z[2] .. ")")
                    if bz[1] ~= z[1] then
                        changed = changed + 1
                        check(W.MIXED[bz[1] .. ">" .. z[1]], tag .. " : mélange : " .. bz[1] .. " devenu " .. z[1])
                    end
                    local d = (op.x - plan.x) * (op.x - plan.x) + (op.y - plan.y) * (op.y - plan.y)
                    if z[1] == "HazardSuit" then yellowMax = math.max(yellowMax, d)
                    elseif z[1] == "KV_HazmatArmy" then khakiMin = math.min(khakiMin, d)
                    elseif z[1] == "ArmyCamoGreen" then helmets[#helmets + 1] = d end
                  end
                end
            end
            for o, c in pairs(cnt) do
                check((plan.zombieByOutfit or {})[o] == c, tag .. " : compte de " .. o .. " dans le plan (" .. tostring((plan.zombieByOutfit or {})[o]) .. "/" .. c .. ")")
            end
            local nHaz = (cnt.HazardSuit or 0) + (cnt.KV_HazmatArmy or 0)
            check(cnt.KV_ArmyNBC == nil and cnt.KV_ArmyCombat == nil and (cnt.KV_HazmatArmy or 0) == W.round(nHaz * 22 / 37),
                tag .. " : plus de KV_ArmyCombat ni de KV_ArmyNBC (0.4.1), combinaisons kaki 22/37 des combinaisons (" ..
                tostring(cnt.KV_HazmatArmy) .. "/" .. nHaz .. ")")
            check(changed == (cnt.KV_HazmatArmy or 0), tag .. " : mélange : changements comptés")
            shareSum[size] = shareSum[size] or { n = 0 }
            for o, sh in pairs(W.SHARES) do
                local c = (cnt[o] or 0) + (o == "ArmyCamoGreen" and (cnt.ArmyServiceUniform or 0) or 0)
                check(c > 0 and math.abs(c / want - sh / 100) <= 0.025, tag .. " : part de " .. o .. " " .. c .. "/" .. want .. " (" .. sh .. " % voulus)")
                shareSum[size][o] = (shareSum[size][o] or 0) + (cnt[o] or 0)
            end
            shareSum[size].n = shareSum[size].n + want
            shareSum[size].ArmyServiceUniform = (shareSum[size].ArmyServiceUniform or 0) + (cnt.ArmyServiceUniform or 0)
            check(yellowMax >= 0 and khakiMin < math.huge and yellowMax <= khakiMin,
                tag .. " : combinaisons jaunes au plus près de la soucoupe, kaki autour (" .. yellowMax .. " / " .. khakiMin .. ")")
            check(#helmets > 0 and #masks == 0, tag .. " : soldats dans la tenue de base du jeu, aucun masque à gaz (0.4.1)")
            parts[size] = plan.count
        end
    end
    local postMasks = 0
    -- D15 (0.5.0, B « le cordon seul », choix du joueur du 03/12/2026) : le long du cordon du camp (côté v = 27 du poste,
    -- u = 7 à 24), le grillage du poste est retiré ; deux raccords (u = 7 et u = 25, v = 25 et 26, côté W) referment le
    -- poste contre le cordon ; le reste du grillage ne bouge pas (u = 25 à 28 sur v = 27, tout v = 47, côtés W).
    do
        local doubled, joins, north47 = 0, 0, 0
        for _, f in ipairs(Site.POST.fences) do
            if f[1] == "fence_cl" and f[3] == 27 and f[4] == "N" and f[2] <= 24 then doubled = doubled + 1 end
            if f[1] == "fence_cl" and f[4] == "W" and (f[2] == 7 or f[2] == 25) and (f[3] == 25 or f[3] == 26) then joins = joins + 1 end
            if f[1] == "fence_cl" and f[3] == 47 and f[4] == "N" then north47 = north47 + 1 end
        end
        check(doubled == 0 and joins == 4 and north47 == 22,
            "poste (D15) : plus de grillage le long du cordon (" .. doubled .. "), 4 raccords (" .. joins .. "), côté v = 47 entier (" .. north47 .. ")")
    end
    -- le poste d'écoute (taille L) aux 9 endroits : miroir à A, 60 zombies (presque tous des soldats en tenue de combat),
    -- 3 véhicules en plus, baraque fermée par ses murs, grillage, place du camion réservée
    for _, spot in ipairs(Site.SPOTS) do
        local pl = P.build(spot.id, "L", 120, { post = true, postZombies = 60 })
        local tag = spot.id .. " poste"
        check(pl.post and pl.post.mirror == (spot.id == "A"), tag .. " : miroir seulement à A")
        check(pl.zombiePlaced == 120 and pl.postZombiePlaced == 60, tag .. " : 120 + 60 zombies")
        local zo, vehicles, walls, fence, propSq = {}, 0, 0, 0, 0
        local pillars, interior = {}, {}
        for _, op in pairs(pl.squares) do
            for _, z in ipairs(op.zombies or {}) do zo[z[1]] = (zo[z[1]] or 0) + 1 end
            for _, o in ipairs(op.objs or {}) do
                check(GAME_TILES == nil or GAME_TILES[o.sprite], tag .. " : tuile inconnue " .. o.sprite)
                check(o.bld or not o.sprite:find("^industry_trucks_01_"), tag .. " : paroi blanche de remorque (0.1.1) " .. o.sprite)
                if o.sprite:find("^location_military_tent_01_") then
                    if o.sprite == "location_military_tent_01_3" then pillars[#pillars + 1] = op else walls = walls + 1 end
                end
                if o.sprite:find("^fencing_01_5") or o.sprite:find("^fencing_01_6") then fence = fence + 1 end
            end
            if op.floor and op.floor.kind == "interior" and not op.bld then interior[op.x .. "," .. op.y] = op end   -- pas la guérite (0.1.3)
            if op.reserved == "convoy" then propSq = propSq + 1; check(not op.objs and not op.zombies, tag .. " : place du convoi occupée") end
            if op.floor then check(op.floor.base == nil or GAME_TILES == nil or GAME_TILES[op.floor.base], tag .. " : sol inconnu") end
        end
        for _, u in ipairs(pl.units) do if u.kind == "vehicle" and not u.rb then vehicles = vehicles + 1 end end
        check(vehicles == 6, tag .. " : 4 + 2 véhicules (ambulance comprise), sans épave (" .. vehicles .. ")")
        check(walls == 19 and fence >= 60 and propSq >= 60, tag .. " : baraque (19 murs), grillage, place du camion (" .. walls .. "/" .. fence .. "/" .. propSq .. ")")
        -- la baraque (0.1.2, B) : panneaux olive, fenêtre et porte ; pilier au coin sud-est DU MONDE ; toit sur l'intérieur
        local nIn, xmax, ymax = 0, -math.huge, -math.huge
        for _, op in pairs(interior) do nIn = nIn + 1; xmax = math.max(xmax, op.x); ymax = math.max(ymax, op.y) end
        check(nIn == 25 and #pillars == 1 and pillars[1].x == xmax + 1 and pillars[1].y == ymax + 1,
            tag .. " : pilier WallSE au coin sud-est de l'intérieur (" .. #pillars .. ", côté " .. pl.side .. ")")
        local wins, doors = 0, 0
        for _, op in pairs(pl.squares) do
            for _, o in ipairs(op.objs or {}) do
                if o.sprite == "location_military_tent_01_8" or o.sprite == "location_military_tent_01_9" then wins = wins + 1 end
                if o.sprite == "location_military_tent_01_10" or o.sprite == "location_military_tent_01_11" then doors = doors + 1 end
            end
        end
        check(wins == 1 and doors == 1, tag .. " : une fenêtre et une porte de tente militaire")
        local roofs = {}
        for _, u in ipairs(pl.units) do if u.kind == "roof" and not u.bld then roofs[#roofs + 1] = u end end   -- pas la guérite
        local roof = roofs[1]
        check(#roofs == 1 and roof.z == 1 and roof.sprite == "industry_trucks_01_38" and #roof.keys == 25,
            tag .. " : une unité « toit », à z = 1, 25 cases")
        check(TILE_PROPS[roof.sprite] == nil or TILE_PROPS[roof.sprite].solidfloor, tag .. " : toit en tuile de sol (solidfloor)")
        local xmin, ymin = xmax - 4, ymax - 4
        for _, k in ipairs(roof.keys) do
            check(interior[k], tag .. " : toit hors de l'intérieur en " .. k)
            local x, y = interior[k].x, interior[k].y
            for _, g in ipairs(roof.grime[k]) do
                check(g:find("^overlay_grime_floor_01_%d+$") and (GAME_TILES == nil or GAME_TILES[g]), tag .. " : suie du toit " .. g)
                local SOOT = { overlay_grime_floor_01_0 = x == xmin, overlay_grime_floor_01_1 = y == ymin,
                               overlay_grime_floor_01_8 = y == ymax, overlay_grime_floor_01_9 = x == xmax }
                check(SOOT[g] ~= false, tag .. " : suie de bord loin du bord (" .. g .. " en " .. k .. ")")
            end
        end
        -- la glissade : le brûlé du cratère, ses voisines tournées vers lui (0.4.0 : plus de dortoir brûlé, 38 -> 13 cases)
        local nf = checkPlanFloors(pl, tag)
        check(nf.skid == 13 and (nf.fringe or 0) >= 6, tag .. " : glissade brûlée, voisines (" ..
            tostring(nf.skid) .. "/" .. tostring(nf.fringe) .. ")")
        check((zo.ArmyCamoGreen or 0) >= 100 and zo.KV_ArmyCombat == nil and zo.KV_ArmyNBC == nil and
            (zo.ArmyServiceUniform or 0) >= 4 and zo.Ghillie, tag .. " : soldats en tenue de combat, opérateurs radio, officiers")
        -- 0.4.0 : le poste a son propre mélange (P.MIX) : masques à gaz parmi ses soldats en casque, ses 3 combinaisons
        -- (LA CHARGE, loin du cratère) : 2 kaki, 1 jaune ; ni les opérateurs radio ni le Ghillie ne changent
        local po, so = pl.postZombieByOutfit or {}, pl.zombieByOutfit or {}
        local rbz = {}   -- 0.4.0 : les zombies du barrage de police (z.rb), comptés à part
        for _, op in pairs(pl.squares) do
            for _, z in ipairs(op.zombies or {}) do if z.rb then rbz[z[1]] = (rbz[z[1]] or 0) + 1 end end
        end
        for o, c in pairs(zo) do
            check((so[o] or 0) + (po[o] or 0) + (rbz[o] or 0) == c, tag .. " : comptes du site, du poste et du barrage = zombies du plan (" .. o .. ")")
            check(W.POST[o] or rbz[o] == c, tag .. " : tenue inattendue " .. o)
        end
        check(po.KV_ArmyNBC == nil and po.KV_ArmyCombat == nil, tag .. " : poste : aucun masque à gaz, aucune tenue KV_ArmyCombat (0.4.1)")
        check(po.KV_HazmatArmy == 2 and po.HazardSuit == 1 and (po.ArmyCamoGreen or 0) >= 30 and po.Ghillie == 2,
            tag .. " : poste : 2 combinaisons kaki, 1 jaune, ses soldats et opérateurs radio en tenue de base, 2 Ghillie (" ..
            tostring(po.KV_HazmatArmy) .. "/" .. tostring(po.HazardSuit) .. "/" .. tostring(po.ArmyCamoGreen) .. "/" .. tostring(po.Ghillie) .. ")")
        check(pl.truck == "debris", tag .. " : sans convoi ni soucoupe, des débris à la place du camion")
    end
    check(P.build("B", "M", 80, { post = false }).postZombiePlaced == 0, "pas de poste hors de la taille L")
    local pct = {}   -- 0.4.0 : parts par taille sur les 9 endroits (casque = casque + officiers)
    for _, size in ipairs({ "S", "M", "L" }) do
        local t = shareSum[size]
        pct[#pct + 1] = string.format("%s soldats %.0f %% (officiers %.0f), kaki %.0f, jaune %.0f", size,
            100 * (t.ArmyCamoGreen + t.ArmyServiceUniform) / t.n, 100 * t.ArmyServiceUniform / t.n,
            100 * t.KV_HazmatArmy / t.n, 100 * t.HazardSuit / t.n)
    end
    -- le cratère : 4 côtés vus, même forme (repère du plan), plus grand de S à L
    for _, size in ipairs({ "S", "M", "L" }) do
        check(sides[size].N and sides[size].E and sides[size].S and sides[size].W, size .. " : les 4 rotations essayées")
    end
    check(craterSize.S < craterSize.M and craterSize.M < craterSize.L, "cratère S < M < L (" .. craterSize.S .. "/" ..
        craterSize.M .. "/" .. craterSize.L .. ")")
    check(shapes.S ~= shapes.M, "S et M : formes différentes")
    -- même plan sur une autre machine (un autre processus : le serveur, ou un serveur redémarré)
    local other = newProcess("server", "autre machine"):boot()
    local P2 = other.env.KnoxVisitor.Site.Plan
    for _, spot in ipairs({ "A", "D", "I" }) do
        for _, size in ipairs({ "S", "L" }) do
            local opt = { post = size == "L", postZombies = 60 }
            check(planText(P.build(spot, size, 0, opt)) == planText(P2.build(spot, size, 0, opt)), spot .. size .. " : plan différent sur une autre machine")
        end
    end
    -- 0.4.0 : les diagonales (endroit I, 3 tailles) ont leurs bords en demi-cases d'herbe : 43 + 38 + 13 pas, deux bords
    check(edgeSt.diagEdges >= 150 and edgeSt.diagHalves == edgeSt.diagEdges and edgeSt.halves >= edgeSt.diagHalves,
        "bords des diagonales de la piste : " .. edgeSt.diagHalves .. " demi-cases sur " .. edgeSt.diagEdges .. " cases du bord")
    -- I en L : piste redressée par l'étude du poste (elle ne traverse plus le poste)
    local rI = Site.ROUTES.I.L.road
    check(#rI == 4 and rI[2][1] == 7661 and rI[3][2] == 10816, "I : piste redressée")
    -- entrée à l'est (A) : les tentes sont couchées (4 x 2 : camping_04_112 à _119, conteneur sur _119)
    local pa, we, ns = P.build("A", "L", 0, {}), 0, 0
    for _, op in pairs(pa.squares) do
        for _, o in ipairs(op.objs or {}) do
            local nb = tonumber(o.sprite:match("^camping_04_(%d+)$") or "")
            if nb and nb >= 112 and nb <= 119 then we = we + 1 elseif nb and nb >= 96 and nb <= 103 then ns = ns + 1 end
        end
    end
    check(we == 40 and ns == 0, "entrée à l'est : tentes vertes couchées (" .. we .. "/" .. ns .. ")")
    -- D : centre déplacé en M et L (un étang)
    check(Site.ROUTES.D.L.x ~= 6832 and P.build("D", "L", 0, {}).x == 6821, "D : centre déplacé en L")
    -- 300 zombies, 0 zombie
    check(P.build("A", "L", 300, {}).zombiePlaced == 300 and P.build("A", "S", 0, {}).zombiePlaced == 0, "300 et 0 zombies")
    local p300 = P.build("B", "M", 300, {})
    local combat, nbc = 0, 0
    for _, op in pairs(p300.squares) do
        for _, z in ipairs(op.zombies or {}) do
            if z[1] == "ArmyCamoGreen" then combat = combat + 1 elseif z[1] == "KV_ArmyNBC" or z[1] == "KV_ArmyCombat" then nbc = nbc + 1 end
        end
    end
    check(combat >= 150 and nbc == 0, "les soldats portent la tenue de base du jeu (0.4.1) (" .. combat ..
        " + " .. nbc .. "/300)")
    ok("plan : 27 plans (9 endroits x S/M/L) : emprise nettoyée, piste continue, cratère sans damier, barbelés sans " ..
        "doublon, K-7 et camions, zombies 40/80/120 (63 % armée) ; bords tournés ; D décalé ; " .. parts.S .. "/" .. parts.M .. "/" .. parts.L .. " cases ; " ..
        "bords de la piste en demi-cases vanilla (" .. edgeSt.halves .. " demi-cases, " .. edgeSt.diagHalves .. "/" .. edgeSt.diagEdges ..
        " bords de diagonale), diagonale de 4 rangées dont 2 de terre pleine")
    ok("tous les types de militaires (0.4.0) : 27 plans, mêmes cases et mêmes femmes que sans mélange ; " ..
        table.concat(pct, " ; ") .. " ; jaunes au plus près de la soucoupe, masques mêlés aux casques ; poste : " ..
        postMasks .. " masques sur 9 x 60, 2 kaki + 1 jaune")
    ok("cratère « terre retournée » (0.1.2) : même forme aux 9 endroits et dans les 4 rotations (repère du plan), S < M < L (" ..
        craterSize.S .. "/" .. craterSize.M .. "/" .. craterSize.L .. " cases) ; brûlé jamais tourné vers une case non brûlée ; " ..
        "aucune case isolée ; brûlé = terre + brûlé plein ; mottes, objets hors des cases réservées ; 8 fondus au plus")
    ok("aire « plaques d'atterrissage » (M, L) : terre, grille 5 x 5 au milieu, anneau de terre, coins en biais, boue ; " ..
        "baraque « panneaux olive » : 19 murs, fenêtre, porte, pilier au coin sud-est du monde (9 endroits, miroir à A), " ..
        "unité toit à z = 1 sur les 25 cases intérieures, suie de bord au bord ; glissade et dortoir brûlés avec leurs voisines")
end)

scenario("solo L : construit au fil du chargement, case par case, jamais deux fois", function()
    resetWorld()
    local solo = newProcess("solo", "solo")
    forceSpot(solo, "G")
    solo:boot()
    local S = srvOf(solo)
    local plan = planOf(solo)
    local d = siteOf(solo)
    check(plan and plan.size == "L" and plan.side == "S", "taille L par défaut, endroit G (entrée au sud)")
    -- la route existante sous le premier point de la piste : un sol de route, jamais changé
    local rx, ry = solo.env.KnoxVisitor.Site.ROUTES.G.L.road[1][1], solo.env.KnoxVisitor.Site.ROUTES.G.L.road[1][2]
    FLOOR_AT = function(x, y) if x == rx and y == ry then return "blends_street_01_80" end end
    solo.players = { newPlayer(solo, "solo", plan.x + 400, plan.y, 0, 0) }
    solo:advance(30)
    check(not d.started and #solo.zombies == 0, "rien tant que rien n'est chargé")
    -- le centre seulement (0.4.0 : autour de la case à zombies la plus proche du centre ; les zombies du site ne sont
    -- plus forcément dans le carré de 13 cases du centre depuis que les civils sont devenus des combinaisons)
    local zx, zy, zd = plan.x, plan.y, nil
    for _, op in pairs(plan.squares) do
        if op.zombies and #op.zombies > 0 then
            local dd = math.max(math.abs(op.x - plan.x), math.abs(op.y - plan.y))
            if zd == nil or dd < zd or (dd == zd and (op.y < zy or (op.y == zy and op.x < zx))) then zx, zy, zd = op.x, op.y, dd end
        end
    end
    check(zd and zd <= 12, "des zombies près du centre (" .. tostring(zd) .. " cases)")
    loadArea(solo, zx, zy, 6)
    solo:advance(3)
    check(d.started and d.size == "L" and d.zombies == 120 and d.postZombies == 60, "commencé à la première case : taille et zombies figés")
    local m1 = marked(solo, plan)
    check(m1 > 100 and m1 < 200, "seules les cases chargées sont construites (" .. m1 .. ")")
    local z1 = #solo.zombies
    check(z1 > 0 and z1 < 180, "les zombies des cases chargées seulement (" .. z1 .. ")")
    check(not solo.vehicles, "pas de camion tant que ses cases ne sont pas chargées")
    -- un objet construit par un joueur et une culture dans l'emprise : laissés (cases chargées, pas encore construites)
    local px, py = plan.world(-21, -12)
    loadRect(solo, px, py, px, py)
    local psq = sqAt(solo, px, py)
    for i = #psq._objects, 2, -1 do table.remove(psq._objects, i) end
    local blocker = newObject(solo, psq, "carpentry_01_16"); blocker._solid = true
    table.insert(psq._objects, blocker)
    local cx2, cy2 = plan.world(19, -2)
    loadRect(solo, cx2, cy2, cx2, cy2)
    local csq = sqAt(solo, cx2, cy2)
    local crop = newObject(solo, csq, "vegetation_farming_01_5")
    table.insert(csq._objects, crop)
    -- tout le reste
    loadPlan(solo, plan, 3)
    check(S.queueSize() > 2000, "file longue après le chargement de tout le site (" .. S.queueSize() .. ")")
    solo:advance(12)
    check(marked(solo, plan) == plan.count, "toutes les cases du plan construites (" .. marked(solo, plan) .. "/" .. plan.count .. ")")
    -- revue M-3 : la file se vide par son indice de tête, jamais par table.remove(file, 1) (N²/2 décalages dans Kahlua)
    check(S.queueSize() == 0 and S.qhead == 1 and S.qtail == 0 and (solo.headRemovals or 0) == 0,
        "file vidée par l'indice de tête, remise à zéro (" .. tostring(solo.headRemovals) .. " retraits en tête)")
    check(#solo.zombies == 184, "120 zombies au site, 60 au poste, 4 au barrage de police (" .. #solo.zombies .. ")")
    local outfits = {}
    for _, z in ipairs(solo.zombies) do
        local o = z._outfit or "(sans tenue : nu)"   -- 0.4.0 : pas de version de la tenue pour son sexe
        outfits[o] = (outfits[o] or 0) + 1
    end
    check(not outfits["(sans tenue : nu)"], "aucun zombie sans tenue (" .. tostring(outfits["(sans tenue : nu)"]) .. " nus)")
    local others = 0
    for o, c in pairs(outfits) do if not W.POST[o] and o ~= "PoliceState" then others = others + c end end   -- + les 2 policiers du barrage
    check((outfits.PoliceState or 0) == 2, "les 2 policiers du barrage de police (" .. tostring(outfits.PoliceState) .. ")")
    check((outfits.ArmyCamoGreen or 0) + (outfits.ArmyServiceUniform or 0) >= 120 and
        (outfits.HazardSuit or 0) + (outfits.KV_HazmatArmy or 0) >= 44 and others == 0,
        "que des soldats et des combinaisons de protection (0.4.0 : plus de civils)")
    check(outfits.KV_ArmyNBC == nil and outfits.KV_ArmyCombat == nil and (outfits.KV_HazmatArmy or 0) >= 20 and
        (outfits.HazardSuit or 0) >= 10 and (outfits.ArmyCamoGreen or 0) >= 60,
        "soldats en tenue de base du jeu, combinaisons kaki et jaunes, plus de masques à gaz (0.4.1) (" ..
        tostring(outfits.ArmyCamoGreen) .. "/" .. tostring(outfits.KV_HazmatArmy) .. "/" .. tostring(outfits.HazardSuit) .. ")")
    check(logged(solo, "zombie outfits: site ") and logged(solo, "ArmyCamoGreen ") and logged(solo, "KV_HazmatArmy "),
        "journal : compte des zombies par tenue (site et poste)")
    -- véhicules : 4 au site, 3 au poste, sans clé (scripts)
    check(solo.vehicles and #solo.vehicles == 10, "10 véhicules : 4 du site (ambulance comprise), 2 du poste, le convoi, " ..
        "2 au barrage de police (0.4.0 : plus d'épaves)")
    local scripts = {}
    for _, v in ipairs(solo.vehicles) do scripts[v._script] = (scripts[v._script] or 0) + 1; check(v._md.KV_site, "camion marqué") end
    check(scripts["Base.KV_PickUpVanCamo"] == 2 and scripts["Base.KV_PickUpTruckCamo"] == 4 and not scripts["Base.PickUpVanBurnt"]
        and not scripts["Base.PickupBurnt"] and scripts["Base.KV_VanAmbulance"] == 1 and scripts["Base.KV_CarLightsKST"] == 1,
        "fourgons et pick-ups camouflés sans clé, l'ambulance du jeu, la voiture de la police d'État, aucune épave brûlée")
    -- 0.7.2 : chacun au milieu de la bande que le plan lui garde, droit (le lacet au hasard du jeu remis)
    local straight = 0
    for _, u in ipairs(plan.units) do
        if u.kind == "vehicle" then
            local band = {}
            for _, k in ipairs(u.keys) do band[k] = true end
            for _, v in ipairs(solo.vehicles) do
                if v._sx == u.x and v._sy == u.y then
                    straight = straight + 1
                    for x = v._x0, v._x1 do for y = v._y0, v._y1 do
                        check(band[x .. "," .. y], u.id .. " (" .. u.script .. ") : déborde de sa bande en " .. x .. "," .. y)
                    end end
                    check(v._yaw % 90 == 0, u.id .. " : de travers (" .. tostring(v._yaw) .. ")")
                end
            end
        end
    end
    check(straight == 8, "les 8 véhicules hors convoi vus (" .. straight .. ")")
    -- le poste : caisse J-07 de la salle radio (note de l'armée), casiers fouillés
    local j07, lockers = nil, 0
    for _, o in ipairs(siteObjects(solo, plan)) do
        for _, c in ipairs(o._containers) do
            if c._type == "militarylocker" then lockers = lockers + 1; check(c._explored, "casier fouillé") end
            if countType(c, "KnoxVisitor.ArmyMemo") == 1 then j07 = c end
        end
    end
    check(j07 and j07._explored and lockers == 3, "caisse J-07 avec la note de l'armée, 3 casiers (2 au poste, 1 dans la guérite)")
    -- 0.5.0 : le cahier de l'opérateur radio, seulement dans la caisse J-07 (KnoxVisitor.SITE_LORE_ITEMS, where = "J07")
    local logs = 0
    for _, o in ipairs(siteObjects(solo, plan)) do
        for _, c in ipairs(o._containers) do logs = logs + countType(c, "KnoxVisitor.RadioLog") end
    end
    check(j07 and countType(j07, "KnoxVisitor.RadioLog") == 1 and logs == 1, "le cahier de l'opérateur radio dans la caisse J-07, et nulle part ailleurs (" .. logs .. ")")
    -- caisse K-7
    check(d.k7 and k7Container(solo) and k7Container(solo)._explored, "caisse K-7 posée et fouillée")
    -- plus d'arbre dans l'emprise ; dehors, la forêt reste
    local L = solo.env.KnoxVisitor.Site.LAYOUTS.L
    for u = -L.half, L.half do
        for v = -L.half, L.half do
            local x, y = plan.world(u, v)
            for _, o in ipairs(sqAt(solo, x, y)._objects) do check(not instanceOf(o, "IsoTree"), "arbre resté dans l'emprise") end
        end
    end
    local trees = 0
    for _, sq in pairs(solo.world.squares) do for _, o in ipairs(sq._objects) do if instanceOf(o, "IsoTree") then trees = trees + 1 end end end
    check(trees > 50, "la forêt autour reste")
    -- objet du joueur et culture : laissés, rien posé dessus, sol inchangé
    local left = false
    for i, o in ipairs(psq._objects) do
        if o == blocker then left = true elseif i > 1 then check(not o._md.KV_site, "rien posé sur la case d'un joueur") end
    end
    check(left and psq._md.KV_sq == 2 and psq._objects[1]._sprite._name:find("^blends_natural_01_"), "objet du joueur laissé, case passée")
    local cropLeft = false
    for _, o in ipairs(csq._objects) do if o == crop then cropLeft = true end end
    check(cropLeft, "culture du joueur laissée")
    -- sols (0.1.2) : brûlé = terre + brûlé plein ; argile ; herbe d'origine en décalages de son bloc (16 ici) ; aire :
    -- terre et grille ; piste en terre ; route existante intacte ; érosion coupée
    local burntOk, clayOk, grassOk, grateOk, roadOk, tasCendre = 0, 0, 0, 0, 0, 0
    for _, op in pairs(plan.squares) do
        local sq = sqAt(solo, op.x, op.y)
        local fl = sq._objects[1]
        local f = op.floor
        if f and (f.kind == "burnt" or f.kind == "skid") and sq._md.KV_sq == 1 then
            check(fl._sprite._name == f.base and fl._sprite._name:find("^blends_natural_01_") and fl._anims[1] == "floors_burnt_01_25"
                and fl._anims[2] == "floors_burnt_01_24", "case brûlée : terre + brûlé plein")
            burntOk = burntOk + 1
        end
        if f and f.kind == "clay" and sq._md.KV_sq == 1 then
            check(fl._sprite._name == f.base, "argile posée")
            clayOk = clayOk + 1
        end
        if f and f.base and #f.grass > 0 and sq._md.KV_sq == 1 and not (op.x == rx and op.y == ry) then
            local a = fl._anims or {}
            for i, g in ipairs(f.grass) do
                check(a[#a - #f.grass + i] == "blends_natural_01_" .. (16 + g), "herbe d'origine (bloc 16) + décalage " .. g)
            end
            grassOk = grassOk + 1
        end
        if f and f.kind == "helipad" and sq._md.KV_sq == 1 then
            for _, a in ipairs(fl._anims or {}) do if a == "industry_01_38" then grateOk = grateOk + 1 end end
        end
        if op.floor and op.floor.kind == "road" and sq._md.KV_sq == 1 and not (op.x == rx and op.y == ry) then
            check(fl._sprite._name:match("^blends_natural_01_(%d+)$") and tonumber(fl._sprite._name:match("(%d+)$")) >= 64, "piste en terre")
            roadOk = roadOk + 1
        end
        for i, o in ipairs(sq._objects) do
            if i > 1 and spriteName(o):find("^floors_burnt_01_[12]$") then tasCendre = tasCendre + 1 end
        end
        check(sq._erosionOff or sq._md.KV_sq == 2, "érosion coupée sur le site")
        if op.floor and op.floor.base and sq._md.KV_sq == 1 then
            for i, o in ipairs(sq._objects) do
                check(i == 1 or not spriteName(o):find("^blends_grassoverlays"), "herbe rase laissée sur un sol changé")
            end
        end
    end
    check(burntOk >= 30 and clayOk >= 50 and grassOk >= 100 and grateOk == 25 and roadOk >= 60 and tasCendre <= 5,
        "brûlé " .. burntOk .. ", argile " .. clayOk .. ", herbe " .. grassOk .. ", grille " .. grateOk .. ", piste " .. roadOk ..
        ", tas de cendres " .. tasCendre)
    -- le toit de la baraque : 25 tuiles à z = 1, posées après la baraque (caisse J-07 dedans, cases du dessous plus dehors)
    checkRoof(solo, plan, 25, "solo")
    for _, u in ipairs(plan.units) do
        if u.kind == "roof" then
            for _, k in ipairs(u.keys) do
                local op = plan.squares[k]
                local below = sqAt(solo, op.x, op.y)
                check(below._md.KV_sq == 1 and below._md.KV_roof and below._outside == false, "case sous le toit : construite, marquée, couverte")
            end
        end
    end
    check(sqAt(solo, rx, ry)._objects[1]._sprite._name == "blends_street_01_80", "la chaussée de la route existante reste")
    -- bandes d'herbe au bord de la piste (bloc d'herbe du sol d'origine)
    local edges = 0
    for _, op in pairs(plan.squares) do
        local fl = sqAt(solo, op.x, op.y)._objects[1]
        for _, a in ipairs(fl._anims or {}) do
            local nb = tonumber(a:match("^blends_natural_01_(%d+)$") or "")
            if nb and nb >= 24 and nb <= 27 then edges = edges + 1 end
        end
    end
    check(edges > 50, "fondus d'herbe sur les bords de la terre (" .. edges .. ")")
    local nObj, nZ, nV = #siteObjects(solo, plan), #solo.zombies, #solo.vehicles
    -- encore 40 minutes : rien de plus
    solo:advance(40)
    check(#siteObjects(solo, plan) == nObj and #solo.zombies == nZ and #solo.vehicles == nV and #roofTiles(solo) == 25, "rien de reposé")
    ok("solo L : construit au fil du chargement (centre, puis tout) : " .. plan.count .. " cases, " .. nObj ..
        " objets, 120 + 60 + 4 zombies, 10 véhicules (convoi, ambulance et barrage de police compris), poste d'écoute ; forêt rasée dans l'emprise ; objet et culture du joueur " ..
        "laissés ; cratère (brûlé, argile, herbe d'origine), aire, piste, route existante intacte ; toit de 25 tuiles ; rien de reposé")

    -- 0.4.0 : le balayage du site rhabille chaque minute les zombies nus du site, les nôtres (nu malgré un nom de tenue)
    -- comme ceux de la région (sans tenue), et laisse les morts et ceux du dehors
    local zIn = solo.zombies[1]
    zIn._bare = true
    local bb = plan.bbox
    local nat = solo:realizeZombie(bb.x0 + 2, bb.y0 + 2, 0, 0)
    nat._visual, nat._id = nil, 0
    local far = solo:realizeZombie(bb.x1 + 40, bb.y1 + 40, 0, 0)
    far._visual, far._id = nil, 0
    local dead = solo:realizeZombie(bb.x0 + 3, bb.y0 + 3, 0, 0)
    dead._visual, dead._id, dead._dead = nil, 0, true
    -- 0.7.2 : un joueur mort presque nu, relevé en zombie sur le site
    local risen = solo:realizeZombie(bb.x0 + 4, bb.y0 + 4, 0, 0)
    risen._visual, risen._id, risen._player = nil, 0, true
    solo:advance(2)
    check(risen._visual == nil and (risen._resets or 0) == 0, "balayage : un joueur relevé en zombie n'est pas rhabillé en soldat")
    check(not zIn._bare and zIn._visual ~= nil and (zIn._resets or 0) > 0, "balayage : notre zombie nu malgré son nom de tenue est rhabillé (même tenue)")
    check(nat._visual == "ArmyCamoGreen" or nat._visual == "HazardSuit" or nat._visual == "KV_HazmatArmy", "balayage : le zombie de la région sans tenue reçoit une tenue militaire (" .. tostring(nat._visual) .. ")")
    check(far._visual == nil and dead._visual == nil, "balayage : rien hors du site, rien sur un mort")
    check(logged(solo, "site sweep:"), "balayage : une ligne dans le journal")
    -- 0.4.1, vu en jeu le 03/12/2026 (journal : « KV_ArmyNBC without its piece Hat_NBCmask; visible clothes:
    -- Base.Briefs_SmallTrunks_WhiteTINT ») : un zombie d'une sauvegarde, né dans une tenue retirée (KV_ArmyCombat,
    -- KV_ArmyNBC), en sous-vêtements seulement, est rhabillé dans la tenue de base du jeu ; un zombie déjà habillé n'est
    -- pas touché (même numéro, pas de remise du modèle)
    do
        -- (relecture 0.4.1) d'abord sa propre tenue, complète depuis que ses vêtements du jeu sont déclarés (et c'est
        -- ce que les joueurs habillent par le numéro) ; la tenue de base du jeu seulement si elle le laisse nu
        local good = solo:realizeZombie(bb.x0 + 7, bb.y0 + 4, 0, 0)
        local gid = pickOutfitId(solo, "KV_ArmyNBC", false)
        while (gid % 65536) % 3 == 0 do gid = gid + 1 end   -- une graine qui habille
        good._id, good._outfit, good._visual, good._record, good._undies = gid, "KV_ArmyNBC", "KV_ArmyNBC", gid, true
        -- (banc 0.6.0) le masque n'est jamais vu (sigHidden) : après sa propre tenue, D.reseed tire D.RESEED nouvelles
        -- graines de la même tenue. Ces tirages du jeu (IsoGameCharacter.dressInPersistentOutfit -> pickOutfit) sont
        -- écrits d'avance pour ces deux zombies : le cas ne dépend plus des tirages faits ailleurs avant lui (peinture
        -- et chargement du convoi, 0.6.0). good : le dernier tirage laisse nu -> retour à son propre numéro, le premier
        -- tirage habillé ; good2 : le dernier tirage habille -> gardé.
        local RESEED = solo.env.KnoxVisitor.Dress.RESEED
        local function scripted(z, lastNaked)
            local calls, n = {}, 0
            z.dressInPersistentOutfitID = function(self, id)
                table.insert(calls, id)
                return Zombie.methods.dressInPersistentOutfitID(self, id)
            end
            z.dressInPersistentOutfit = function(self, name)
                check(name == "KV_ArmyNBC", "balayage (0.4.1) : rhabillé dans la même tenue, autre graine (" .. tostring(name) .. ")")
                n = n + 1
                local k = 3 * n + 1                                        -- une graine qui habille
                if lastNaked and n == RESEED then k = 3 * n end            -- une graine qui laisse nu (badSeed du faux jeu)
                self:dressInPersistentOutfitID(OUTFIT_INDEX[name] * 65536 + k)
            end
            return calls
        end
        local goodCalls = scripted(good, true)
        local good2 = solo:realizeZombie(bb.x0 + 7, bb.y0 + 6, 0, 0)
        local gid2 = OUTFIT_INDEX["KV_ArmyNBC"] * 65536 + 101                -- 101 : une graine qui habille
        good2._id, good2._outfit, good2._visual, good2._record, good2._undies = gid2, "KV_ArmyNBC", "KV_ArmyNBC", gid2, true
        local good2Calls = scripted(good2, false)
        -- une tenue du jeu faite pour les sous-vêtements (Naked) : jamais rhabillée
        local nk = solo:realizeZombie(bb.x0 + 8, bb.y0 + 4, 0, 0)
        local nid = pickOutfitId(solo, "Naked", false)
        nk._id, nk._outfit, nk._visual, nk._record, nk._undies = nid, "Naked", "Naked", nid, true
        local old = solo:realizeZombie(bb.x0 + 4, bb.y0 + 4, 0, 0)
        local oid = pickOutfitId(solo, "KV_ArmyNBC", false)
        while (oid % 65536) % 3 ~= 0 do oid = oid + 1 end   -- une graine qui laisse nu (badSeed du faux jeu)
        old._id, old._outfit, old._visual, old._record, old._undies = oid, "KV_ArmyNBC", "KV_ArmyNBC", oid, true
        local kept = solo:realizeZombie(bb.x0 + 5, bb.y0 + 4, 0, 0)
        local kid = pickOutfitId(solo, "ArmyCamoGreen", false)
        kept._id, kept._outfit, kept._visual, kept._record = kid, "ArmyCamoGreen", "ArmyCamoGreen", kid
        local r0 = kept._resets or 0
        -- un soldat d'une sauvegarde en KV_ArmyCombat, habillé, dont le gilet n'est pas vu : laissé tel quel, une ligne
        local kc = solo:realizeZombie(bb.x0 + 6, bb.y0 + 4, 0, 0)
        local cid = pickOutfitId(solo, "KV_ArmyCombat", false)
        while (cid % 65536) % 3 == 0 do cid = cid + 1 end   -- une graine qui habille (badSeed du faux jeu)
        kc._id, kc._outfit, kc._visual, kc._record = cid, "KV_ArmyCombat", "KV_ArmyCombat", cid
        local c0 = kc._resets or 0
        solo.sigHidden = true
        solo.syncClothes = true   -- vêtements déjà chargés (le cas d'une partie en cours)
        solo:advance(2)
        solo.syncClothes = nil
        solo.sigHidden = nil
        check(kc._id == cid and (kc._resets or 0) == c0 and kc._outfit == "KV_ArmyCombat",
            "balayage (0.4.1) : soldat d'une sauvegarde habillé sans gilet visible laissé tel quel")
        check(logged(solo, "without its piece Vest_BulletArmy; visible clothes:"), "balayage (0.4.1) : une ligne au journal avec ses vêtements visibles")
        check(not old._undies and old._outfit == "ArmyCamoGreen" and old._visual ~= nil and not old._bare,
            "balayage (0.4.1) : un zombie en sous-vêtements d'une tenue retirée rhabillé dans la tenue de base du jeu (" ..
            tostring(old._outfit) .. ")")
        check(kept._id == kid and (kept._resets or 0) == r0, "balayage (0.4.1) : un soldat habillé laissé tel quel")
        check(not good._undies and good._outfit == "KV_ArmyNBC" and good._id == gid and good._visual ~= nil and not good._bare,
            "balayage (0.4.1) : un zombie en culotte d'une sauvegarde rhabillé d'abord dans sa propre tenue (même numéro)")
        check(goodCalls[1] == gid and #goodCalls == RESEED + 2 and goodCalls[#goodCalls] == gid,
            "balayage (0.4.1) : sa propre tenue d'abord, " .. RESEED .. " autres graines, dernière nue : retour à son numéro (" ..
            #goodCalls .. " habillages)")
        local last2 = OUTFIT_INDEX["KV_ArmyNBC"] * 65536 + 3 * RESEED + 1
        check(good2Calls[1] == gid2 and #good2Calls == RESEED + 1 and good2._id == last2 and not good2._undies and
            good2._outfit == "KV_ArmyNBC" and good2._visual ~= nil and not good2._bare,
            "balayage (0.4.1) : dernière graine habillée (sans masque vu) gardée, jamais nu (" .. #good2Calls .. " habillages)")
        check(nid ~= 0 and nk._undies and nk._id == nid and (nk._resets or 0) == 0,
            "balayage (0.4.1) : une tenue du jeu faite pour les sous-vêtements (Naked) jamais rhabillée")
    end
    -- 0.5.6 (trouvé par pz-modkit 0.4.2) : la tenue d'un zombie lue à son NUMÉRO. Un objet zombie réutilisé par le jeu
    -- garde le nom de tenue de l'ancien zombie (IsoZombie.resetForReuse ne vide pas le HumanVisual) : un zombie Naked
    -- dont l'objet a porté une combinaison kaki n'est pas rhabillé en combinaison (avant : son propre numéro, puis un
    -- nouveau tirage de KV_HazmatArmy, la tenue du nom périmé, faute de sa pièce obligatoire)
    do
        local st = solo:realizeZombie(bb.x0 + 9, bb.y0 + 4, 0, 0)
        local sid = pickOutfitId(solo, "Naked", false)
        st._id, st._outfit, st._record, st._undies = sid, "Naked", sid, true
        st._visual = "KV_HazmatArmy"                         -- le nom de l'ancien zombie de cet objet
        local r0 = st._resets or 0
        solo.syncClothes = true
        solo:advance(2)
        solo.syncClothes = nil
        check(st._id == sid and st._outfit == "Naked" and (st._resets or 0) == r0,
            "balayage (0.5.6) : un zombie Naked au nom de tenue périmé (KV_HazmatArmy) laissé tel quel (" ..
            tostring(st._outfit) .. ")")
        -- une femme (numéro négatif) et une tenue d'homme seulement (Ghillie), nues dans le site : rhabillées
        local fz = solo:realizeZombie(bb.x0 + 10, bb.y0 + 4, 0, 0)
        local fid = pickOutfitId(solo, "ArmyCamoGreen", true)
        fz._id, fz._outfit, fz._visual, fz._record, fz._undies, fz._female = fid, "ArmyCamoGreen", "ArmyCamoGreen", fid, true, true
        local gz = solo:realizeZombie(bb.x0 + 11, bb.y0 + 4, 0, 0)
        local ghid = pickOutfitId(solo, "Ghillie", false)
        gz._id, gz._outfit, gz._visual, gz._record, gz._undies, gz._female = ghid, "Ghillie", "Ghillie", ghid, true, false
        solo.syncClothes = true
        solo:advance(2)
        solo.syncClothes = nil
        check(fid < 0 and not fz._undies and fz._outfit == "ArmyCamoGreen",
            "balayage (0.5.6) : une femme nue (numéro négatif) rhabillée dans sa tenue")
        check(ghid ~= 0 and not gz._undies and gz._outfit == "Ghillie",
            "balayage (0.5.6) : un Ghillie nu (tenue d'homme seulement) rhabillé dans sa tenue")
        check((solo.newZombies or 0) == 1, "numéros des tenues calculés une fois (IsoZombie.new : " ..
            tostring(solo.newZombies) .. ")")
        check(logged(solo, "outfit numbers: KV_Pilot"), "une ligne au journal avec le numéro du pilote")
    end
    -- rechargement : même ModData, même carte (et ses véhicules), tout a été pris ou cassé
    local saved = deepcopy(solo.moddata)
    local world, vehicles = solo.world, solo.vehicles
    for _, sq in pairs(world.squares) do
        for i = #sq._objects, 2, -1 do if sq._objects[i]._md.KV_site then table.remove(sq._objects, i) end end
        sq._items = {}
    end
    local again = newProcess("solo", "rechargé")
    again.moddata, again.world, again.vehicles = saved, world, vehicles
    for _, sq in pairs(world.squares) do sq._proc = again end
    again:boot()
    again:advance(30)
    check(#siteObjects(again, planOf(again)) == 0 and #again.zombies == 0 and #again.vehicles == nV and nV == 10,
        "rien ne se recrée après rechargement (ni tuile, ni zombie, ni véhicule, barrage compris)")
    -- une case déchargée puis rechargée (LoadGridsquare à nouveau) : pas reconstruite
    for _, sq in pairs(world.squares) do again:fire("LoadGridsquare", sq) end
    again:advance(10)
    check(#siteObjects(again, planOf(again)) == 0 and #again.zombies == 0, "cases rechargées : pas reconstruites (marque)")
    check(#roofTiles(again) == 25, "toit : pas reposé après rechargement")
    ok("rechargement : rien ne se recrée (marque de chaque case, camions vus sur place, toit une fois)")
end)

scenario("jerrycan (0.6.1) : au pied des fûts des deux points de carburant, 0 à 5 L d'essence, posé une fois", function()
    resetWorld()
    local solo = newProcess("solo", "solo")
    forceSpot(solo, "G")
    solo:boot()
    local plan = planOf(solo)
    check(plan and plan.size == "L", "taille L (point de carburant du site et du poste)")
    local cans = {}
    for _, op in pairs(plan.squares) do if op.fluids then table.insert(cans, op) end end
    check(#cans == 2, "deux jerrycans au plan (site et poste) : " .. #cans)
    for _, op in ipairs(cans) do
        check(#op.fluids == 1, "un seul jerrycan par case")
        local f = op.fluids[1]
        check(f[1] == "Base.JerryCan" and f[2] == "Petrol" and f[3] == 5, "jerrycan de l'armée, essence, 5 L au plus")
        for _, o in ipairs(op.objs or {}) do
            check(o.sprite ~= "location_military_generic_01_14" and o.sprite ~= "industry_03_105", "jerrycan sous un fût")
        end
        local near = false
        for dx = -1, 1 do for dy = -1, 1 do
            local n = plan.squares[(op.x + dx) .. "," .. (op.y + dy)]
            for _, o in ipairs(n and n.objs or {}) do
                if o.sprite == "location_military_generic_01_14" or o.sprite == "industry_03_105" then near = true end
            end
        end end
        check(near, "jerrycan loin des fûts (" .. op.x .. "," .. op.y .. ")")
    end
    solo.players = { newPlayer(solo, "solo", plan.x + 400, plan.y, 0, 0) }
    local seen = {}
    for round = 1, 2 do
        for _, op in ipairs(cans) do loadArea(solo, op.x, op.y, 4) end
        solo:advance(3)
        for _, op in ipairs(cans) do
            local sq = sqAt(solo, op.x, op.y)
            local n, litres = 0, nil
            for _, it in ipairs(sq and sq._items or {}) do
                if it._fullType == "Base.JerryCan" then
                    n = n + 1
                    local fc = it:getFluidContainer()
                    litres = fc:getAmount()
                    check(litres == 0 or fc._fluid == "Petrol", "autre liquide que l'essence")
                end
            end
            check(n == 1, "un jerrycan sur sa case (tour " .. round .. ") : " .. n)
            check(litres >= 0 and litres <= 5, "de 0 à 5 L : " .. tostring(litres))
            if round == 1 then seen[op] = litres else check(seen[op] == litres, "jerrycan refait au 2e chargement") end
        end
    end
    ok("jerrycan : deux, au pied des fûts, " .. tostring(seen[cans[1]]) .. " et " .. tostring(seen[cans[2]]) .. " L, une fois")
end)

scenario("nettoyage des objets au sol (0.7.3) : rien de ce que le site pose n'est effacé", function()
    resetWorld()
    local solo = newProcess("solo", "solo")
    forceSpot(solo, "G")
    solo:boot()
    local plan = planOf(solo)
    loadPlan(solo, plan)
    local p = newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0)
    solo.players = { p }
    solo:advance(10)
    -- la caisse K-7 a disparu avant d'être ouverte : les objets du Visiteur vont au sol
    local d = siteOf(solo)
    local sq = solo.world.squares[key(d.k7.x, d.k7.y, d.k7.z)]
    for i = #sq._objects, 1, -1 do if sq._objects[i]._md and sq._objects[i]._md.KV_K7 then table.remove(sq._objects, i) end end
    p._x, p._y = d.k7.x + 2.5, d.k7.y + 0.5
    solo:advance(2)
    local n, lost, relics = 0, {}, 0
    for _, s in pairs(solo.world.squares) do
        for _, it in ipairs(s._items) do
            n = n + 1
            if it._fullType:find("^KnoxVisitor%.Visitor") then relics = relics + 1 end
            if not (it._ground and it._ground._kept) then lost[it._fullType] = (lost[it._fullType] or 0) + 1 end
        end
    end
    local t = {}
    for k, v in pairs(lost) do t[#t + 1] = v .. " " .. k end
    check(relics >= 2, "sans caisse, les objets du Visiteur sont au sol : " .. relics)
    check(#t == 0, "effacés par le nettoyage : " .. table.concat(t, ", "))
    ok("nettoyage : " .. n .. " objets au sol, tous gardés, dont " .. relics .. " du Visiteur")
end)

scenario("arrêt brutal : la carte enregistrée, pas le ModData global", function()
    resetWorld()
    local solo = newProcess("solo", "solo")
    forceSpot(solo, "A")
    SANDBOX.SiteSize = 1
    solo:boot()
    local before = deepcopy(solo.moddata)       -- endroit tiré, rien de construit
    local plan = planOf(solo)
    loadPlan(solo, plan)
    local p = newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0)
    solo.players = { p }
    solo:advance(10)
    local d = siteOf(solo)
    check(d.started and d.k7 and #solo.zombies == 44, "construit (S : 40 zombies, et 4 au barrage de police)")
    p._x, p._y = d.k7.x + 2.5, d.k7.y + 0.5
    solo:advance(1)
    local gun
    for _, it in ipairs(k7Container(solo)._items) do if it._fullType == "KnoxVisitor.VisitorRay" then gun = it end end
    check(gun and gun._md.KV_owner == "world", "rayon dans la K-7, à son nom")
    p._inv:AddItem(gun)
    local nObj = #siteObjects(solo, plan)
    -- le pire cas : le morceau de carte de la caisse a été enregistré avant la remise (sa note « déjà donné », revue I-2,
    -- est perdue aussi), le joueur après : seuls les contrôles « il en a déjà un » restent
    local crateObj = k7Container(solo)._owner
    -- 0.7.2 : la case de la caisse garde la même note, dans le même morceau de carte
    local function forget()
        crateObj._md.KV_given = nil
        solo.world.squares[key(d.k7.x, d.k7.y, d.k7.z)]._md.KV_given = nil
    end
    forget()
    -- la partie reprend : la carte enregistrée se recharge APRÈS le démarrage (LoadGridsquare, case par case)
    local q = newProcess("solo", "après plantage")
    q.moddata, q.vehicles = deepcopy(before), solo.vehicles
    q:boot()
    local qp = newPlayer(q, "solo", d.k7.x + 1.5, d.k7.y + 0.5, 0, 0)
    qp._inv:AddItem(gun)
    q.players = { qp }
    q:advance(2)
    for k, sq in pairs(solo.world.squares) do
        sq._proc = q
        q.world.squares[k] = sq
        q:fire("LoadGridsquare", sq)
    end
    q:advance(5) -- avant le balayage des 10 minutes : la case rechargée suffit à reconnaître le site
    check(siteOf(q).started and siteOf(q).k7, "site reconnu dès le rechargement de ses cases")
    q:advance(5)
    local dq = siteOf(q)
    check(#siteObjects(q, planOf(q)) == nObj and #q.zombies == 0 and #q.vehicles == 4,
        "rien de reposé, ni zombie ni camion en plus (2 camions du site, 2 véhicules du barrage)")
    check(dq.k7 and dq.k7.x == d.k7.x and dq.k7.y == d.k7.y and logged(q, "K-7 crate already there"), "caisse K-7 retrouvée")
    check(countType(k7Container(q), "KnoxVisitor.VisitorRay") == 0 and countType(qp._inv, "KnoxVisitor.VisitorRay") == 1, "pas de 2e rayon")
    k7Container(q):AddItem(gun)
    forget()
    local q2 = newProcess("solo", "rayon resté dans la caisse")
    q2.moddata, q2.world, q2.vehicles = deepcopy(before), solo.world, solo.vehicles
    for _, sq in pairs(q2.world.squares) do sq._proc = q2 end
    q2:boot()
    q2.players = { newPlayer(q2, "solo", d.k7.x + 1.5, d.k7.y + 0.5, 0, 0) }
    q2:advance(5)
    check(countType(k7Container(q2), "KnoxVisitor.VisitorRay") == 1, "rayon à son nom resté dans la caisse : pas de 2e")
    ok("arrêt brutal : cases marquées, camions sur place, caisse K-7 retrouvée ; rien de reposé, pas de 2e rayon")
end)

scenario("options : taille, zombies, site coupé ; figées une fois le site commencé", function()
    resetWorld()
    SANDBOX.SiteSize = 2
    local m = newProcess("solo", "M"); forceSpot(m, "D"); m:boot()
    local pm = planOf(m)
    check(pm.size == "M" and pm.zombieTotal == 80 and pm.x == 6830, "M : 80 zombies, centre de D déplacé")
    SANDBOX.SiteZombies = 300
    check(planOf(m).zombieTotal == 300, "avant la construction, l'option compte (300)")
    SANDBOX.SiteZombies = 0
    loadPlan(m, planOf(m))
    m:advance(8)
    check(#m.zombies == 0 and siteOf(m).zombies == 0, "0 zombie")
    SANDBOX.SiteSize = 3
    SANDBOX.SiteZombies = 200
    check(planOf(m).size == "M" and planOf(m).zombieTotal == 0, "site commencé : taille et zombies figés")
    resetWorld()
    SANDBOX.PostZombies = 20
    local l2 = newProcess("solo", "L, poste 20"); forceSpot(l2, "C"); l2:boot()
    check(planOf(l2).postZombieTotal == 20 and planOf(l2).postZombiePlaced == 20, "option PostZombies (20)")
    SANDBOX.PostZombies = 500
    check(planOf(l2).postZombieTotal == 100, "poste : 100 zombies au plus")
    SANDBOX.PostZombies = nil
    check(planOf(l2).postZombieTotal == 60, "poste : 60 par défaut")
    ok("options : taille M (80), 300 puis 0 zombies avant la construction ; figées ensuite ; poste 60 (0 à 100)")

    resetWorld()
    SANDBOX.SiteEnabled = false
    local off = newProcess("solo", "désactivé"):boot()
    check(siteOf(off) == nil or siteOf(off).spot == nil, "option désactivée : pas d'endroit")
    off.players = { newPlayer(off, "solo", 0, 0, 0, 0) }
    check(off.env.KnoxVisitor.Site.revealOnMap(off.players[1]) == false, "désactivé : rien sur la carte")
    check(#off.players[1]._said == 1 and off.players[1]._said[1] == "IGUI_KV_SiteNone", "le personnage dit que le rapport ne mène nulle part")
    -- coupée APRÈS le début : la construction continue, la caisse et la carte marchent
    resetWorld()
    SANDBOX.SiteSize = 1
    local s3 = newProcess("solo", "coupée après"); forceSpot(s3, "H"); s3:boot()
    local p3 = planOf(s3)
    loadArea(s3, p3.x, p3.y, 3)
    s3:advance(2)
    SANDBOX.SiteEnabled = false
    loadPlan(s3, p3)
    s3:advance(10)
    check(marked(s3, p3) == p3.count and siteOf(s3).k7, "site commencé puis option coupée : la construction continue")
    local pl = newPlayer(s3, "solo", siteOf(s3).k7.x + 0.5, siteOf(s3).k7.y + 2.5, 0, 0)
    s3.players = { pl }
    s3:advance(1)
    check(countType(k7Container(s3), "KnoxVisitor.VisitorRay") == 1, "la caisse donne encore le rayon")
    check(s3.env.KnoxVisitor.Site.revealOnMap(pl) == true and #pl._said == 0, "et le rapport marque encore la carte")
    ok("option « site » : coupée avant = pas de site (le personnage le dit) ; coupée après = le site se finit et marche")

    -- l'endroit du site de Retro Ray Gun 0.3.0 (même liste) n'est jamais repris
    resetWorld()
    local seenA = false
    for sd = 1, 120 do
        local q = newProcess("solo", "tirage")
        q.seed = sd * 7919
        q.moddata.RetroRayGun_Site = { spot = "A", built = true }
        q:boot()
        if siteOf(q).spot == "A" then seenA = true end
    end
    check(not seenA, "l'endroit du site de Retro Ray Gun 0.3.0 est évité")
    ok("le site de Retro Ray Gun 0.3.0 (même endroit possible) n'est jamais recouvert")
end)

-- Morceaux de soucoupe (KV_saucer) ou de props (KV_prop) posés sur la carte d'un processus : liste et compte par
-- (case, modèle) ; un même modèle deux fois sur une case = une case construite deux fois.
local function pieces(proc, mark)
    local out, seen, twice = {}, {}, 0
    for k, sq in pairs(proc.world.squares) do
        for _, o in ipairs(sq._objects) do
            if o._md and o._md[mark] ~= nil then
                table.insert(out, o)
                local id = k .. "|" .. tostring(o._spriteModel)
                if seen[id] then twice = twice + 1 end
                seen[id] = true
            end
        end
    end
    return out, twice
end
-- 0.2.0 : sans les scripts du convoi (KV_Convoy.txt absent) : le repli, l'accessoire statique « truckV1 ».
local CONVOY_SCRIPTS = { "Base.KV_ArmyTractor", "Base.KV_ArmyLowboyTrailer" }
local function withoutConvoyScripts(f)
    local saved = {}
    for _, n in ipairs(CONVOY_SCRIPTS) do saved[n] = MOD_VEHICLES[n]; MOD_VEHICLES[n] = nil end
    local ok2, err = pcall(f)
    for _, n in ipairs(CONVOY_SCRIPTS) do MOD_VEHICLES[n] = saved[n] end
    if not ok2 then error(err, 0) end
end
-- Les véhicules du convoi d'un processus (posés dans le monde) : tracteur, remorque.
local function convoyOf(proc)
    local tr, tl = {}, {}
    for _, v in ipairs(proc.vehicles or {}) do
        if v._script == "Base.KV_ArmyTractor" then table.insert(tr, v) end
        if v._script == "Base.KV_ArmyLowboyTrailer" then table.insert(tl, v) end
    end
    return tr, tl
end
-- Un joueur voit-il le convoi attelé ? Les deux véhicules reçus (paquet complet), et la paire dans sa table des
-- attelages (VehicleTowingAttach, ou VehicleTowingState à la connexion) : son jeu refait alors la liaison
-- (BaseVehicle.update -> tryReconnectToTowedVehicle, branche joueur : VehicleManager.getTowedVehicleID).
local function clientSeesHitched(cl)
    local tr, tl = convoyOf(cl)
    if #tr ~= 1 or #tl ~= 1 then return false, #tr .. " tracteur(s), " .. #tl .. " remorque(s)" end
    local ok2 = cl.towed ~= nil and cl.towed[tr[1]._id] == tl[1]._id and tr[1]._towingId == tl[1]._id
    return ok2, ok2 and "attelés" or ("pas attelés : table " .. tostring(cl.towed and cl.towed[tr[1]._id]) .. ", paquet " ..
        tostring(tr[1]._towingId) .. ", remorque " .. tostring(tl[1]._id))
end
-- Connexion d'un joueur qui arrive plus tard : GameServer.sendInitialWorldState (VehicleTowingState : la table des
-- attelages du serveur) puis VehicleManager.sendVehicles (paquet complet de chaque véhicule proche).
local function connectLate(server, cl)
    table.insert(CLIENTS, cl)
    local map = {}
    for k, v in pairs(server.towed or {}) do map[k] = v end
    table.insert(cl.inbox, { kind = "towingState", map = map })
    for _, v in ipairs(server.vehicles or {}) do
        if v._geom then table.insert(cl.inbox, { kind = "vehicle", script = v._script, ref = v }) end
    end
end

-- Morceaux attendus d'un groupe de soucoupe ou d'un prop (données du lot « soucoupe ») : { « x,y » = { modèles } }.
local function expectedPieces(list, x, y, r, prefix)
    local out, n = {}, 0
    local function rotate(dx, dy)
        if r == 90 then return -dy, dx elseif r == 180 then return -dx, -dy elseif r == 270 then return dy, -dx end
        return dx, dy
    end
    for _, pc in ipairs(list) do
        local dx, dy = rotate(pc.dx, pc.dy)
        local k = (x + dx) .. "," .. (y + dy)
        out[k] = out[k] or {}
        out[k][prefix .. pc.model .. "_r" .. r] = true
        n = n + 1
    end
    return out, n
end

scenario("soucoupe : lot « soucoupe » case par case, groupes au choix ; repli en bâches", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    local solo = newProcess("solo", "soucoupe")
    forceSpot(solo, "A") -- entrée à l'est : la scène tourne de 270 degrés
    solo:boot()
    local KVs = solo.env.KnoxVisitor
    local plan = planOf(solo)
    check(plan.saucer == "model" and plan.saucerRot == 270, "soucoupe du lot : rotation du site (270 pour une entrée à l'est)")
    loadPlan(solo, plan)
    solo:advance(10)
    -- les vrais morceaux (KV_SaucerData.lua) : A + B + D en S, chacun sur sa case, avec son modèle tourné de 270
    local want, wantN = {}, 0
    for _, g in ipairs({ "A", "B", "D" }) do
        local ox, oy = KVs.Saucer.pairOffset(g, 270)
        local e, n2 = expectedPieces(KVs.SaucerData.groups[g], plan.x + ox, plan.y + oy, 270, "KnoxVisitor.")
        for k, models in pairs(e) do want[k] = want[k] or {}; for m in pairs(models) do want[k][m] = true end end
        wantN = wantN + n2
    end
    local got, twice = pieces(solo, "KV_saucer")
    check(#got == wantN and twice == 0, "A, B et D posés, chaque morceau une fois (" .. #got .. "/" .. wantN .. ")")
    for _, o in ipairs(got) do
        local k = o._sq._x .. "," .. o._sq._y
        check(want[k] and want[k][o._spriteModel], "morceau à sa place : " .. tostring(o._spriteModel) .. " en " .. k)
        local op = plan.squares[k]
        check(op and op.reserved == "saucer" and not op.objs and not op.zombies, "case de soucoupe réservée")
        check(o._name == "KnoxVisitorSaucer" and o._md.KV_site, "objet de la soucoupe marqué KV_site")
    end
    -- taille L, sans l'accessoire du camion : la moitié B est posée au sol au poste, pas au cratère
    resetWorld()
    local sl = newProcess("solo", "L : B au poste")
    forceSpot(sl, "G")
    sl:boot()
    sl.env.KnoxVisitor.Props = nil      -- comme si KV_Props.lua manquait : repli
    local pl
    withoutConvoyScripts(function()     -- et sans les scripts du convoi
        pl = planOf(sl)
        check(pl.truck == "saucerB", "sans accessoire : la moitié B posée au sol à la place du camion")
        loadPlan(sl, pl)
        sl:advance(12)
    end)
    local bPost, bCrater = 0, 0
    for _, o in ipairs((pieces(sl, "KV_saucer"))) do
        if o._md.KV_saucer == "B" then
            if o._sq._y > pl.y + 25 then bPost = bPost + 1 else bCrater = bCrater + 1 end
        end
    end
    check(bPost == #sl.env.KnoxVisitor.SaucerData.groups.B and bCrater == 0,
        "la moitié B est au poste, pas au cratère (" .. bPost .. "/" .. bCrater .. ")")
    -- taille L avec l'accessoire (KV_Props.lua), sans les scripts du convoi (0.2.0 : le repli) : le camion du poste,
    -- son pare-chocs sur la case du poste, case par case
    withoutConvoyScripts(function()
    for _, spot in ipairs({ "A", "G" }) do
        resetWorld()
        local sp = newProcess("solo", "L : camion " .. spot)
        forceSpot(sp, spot)
        sp:boot()
        local KVp = sp.env.KnoxVisitor
        local pp = planOf(sp)
        check(pp.truck == "props" and pp.convoy, spot .. " : convoi = l'accessoire du camion (pas de véhicules du mod)")
        -- pare-chocs : case (-6, 49) du poste (front -5,50 / 50,00, vers le sud, garé sur le bas-côté ouest de la piste :
        -- revue M-6 ; 0.6.0 : deux colonnes de la piste et au bout du poste, le convoi fait 22 cases) ; en miroir à A :
        -- case (6, 49) ; tournée avec le site ; 0.6.0 (sortie du convoi) : décalée à A de 2 cases vers l'extérieur
        -- (truck.shift, avant le miroir : case (8, 49))
        local P = KVp.Site.Plan
        local sh = KVp.Site.POST.truck.shift and KVp.Site.POST.truck.shift[spot] or { 0, 0 }
        check(spot ~= "A" or (sh[1] == -2 and sh[2] == 0), "A : place du convoi décalée de 2 cases (sortie du convoi)")
        local fx, fy = pp.world(spot == "A" and 6 - sh[1] or -6 + sh[1], 49 + sh[2])
        check(pp.convoy.front[1] == fx and pp.convoy.front[2] == fy, spot .. " : pare-chocs sur la case du poste")
        check(pp.convoy.heading == P.rotDir(pp.side, "S"), spot .. " : le camion regarde la route (sud du poste)")
        check(KVp.Props.heading("truckV1", pp.convoy.rot) == pp.convoy.heading, spot .. " : rotation = sens de marche (Props.rotFor)")
        loadPlan(sp, pp)
        sp:advance(12)
        local e, n2 = expectedPieces(KVp.PropsData.truckV1.pieces, pp.convoy.x, pp.convoy.y, pp.convoy.rot, "KnoxVisitor.")
        local got2, twice2 = pieces(sp, "KV_prop")
        check(#got2 == n2 and twice2 == 0, spot .. " : camion et moitié B posés, chaque morceau une fois (" .. #got2 .. "/" .. n2 .. ")")
        check(srvOf(sp).stats.props == n2, spot .. " : chaque morceau posé par un seul appel (" .. tostring(srvOf(sp).stats.props) .. "/" .. n2 .. ")")
        local bumper = false
        for _, o in ipairs(got2) do
            local k = o._sq._x .. "," .. o._sq._y
            check(e[k] and e[k][o._spriteModel], spot .. " : morceau du camion à sa place : " .. tostring(o._spriteModel))
            check(pp.squares[k].reserved == "convoy", spot .. " : case du camion réservée")
            if k == fx .. "," .. fy and o._spriteModel:find("TruckV1_E0S9_r", 1, true) then bumper = true end
        end
        check(bumper, spot .. " : le morceau du pare-chocs avant (E0S9) est sur la case du poste")
        -- au cratère : A et D seulement (la moitié B est sur la remorque)
        local gs = {}
        for _, o in ipairs((pieces(sp, "KV_saucer"))) do gs[o._md.KV_saucer] = (gs[o._md.KV_saucer] or 0) + 1 end
        check(gs.A == #KVp.SaucerData.groups.A and gs.D == #KVp.SaucerData.groups.D and not gs.B,
            spot .. " : cratère = moitié A + débris, sans B")
        if spot == "G" then
            -- arrêt brutal : rien n'est reposé (cases marquées, construites une seule fois)
            local again2 = newProcess("solo", "L : camion, rechargé")
            again2.moddata, again2.world, again2.vehicles = deepcopy(sp.moddata), sp.world, sp.vehicles
            again2.moddata.KnoxVisitor_Site.units = {}
            for _, sq in pairs(sp.world.squares) do sq._proc = again2 end
            again2:boot()
            again2:advance(12)
            local got3, twice3 = pieces(again2, "KV_prop")
            check(#got3 == n2 and twice3 == 0, "accessoire déjà là : pas reposé")
        end
    end
    end)
    -- 0.2.0 : avec nos véhicules (KV_Convoy.txt) : tracteur et remorque conduisibles, sans accessoire
    resetWorld()
    local sv = newProcess("solo", "L : convoi conduisible")
    forceSpot(sv, "G")
    sv:boot()
    local pv = planOf(sv)
    loadPlan(sv, pv)
    sv:advance(12)
    -- arrêt brutal (liste des unités perdue) : le convoi n'est pas reposé (véhicules vus sur place)
    local sv2 = newProcess("solo", "L : convoi conduisible, rechargé")
    sv2.moddata, sv2.world, sv2.vehicles = deepcopy(sv.moddata), sv.world, sv.vehicles
    sv2.moddata.KnoxVisitor_Site.units = {}
    for _, sq in pairs(sv.world.squares) do sq._proc = sv2 end
    sv2:boot()
    sv2:advance(12)
    local tr2, tl2 = convoyOf(sv2)
    check(#tr2 == 1 and #tl2 == 1, "convoi conduisible pas reposé après un arrêt brutal (" .. #tr2 .. " + " .. #tl2 .. ")")
    for _, sq in pairs(sv.world.squares) do sq._proc = sv end
    local tr, tl = convoyOf(sv)
    check(pv.truck == "vehicles" and #(pieces(sv, "KV_prop")) == 0, "véhicules du mod : pas d'accessoire")
    local hS = sv.env.KnoxVisitor.Site.server.HEADINGS[pv.convoy.heading]
    check(#tr == 1 and #tl == 1 and (tr[1]._x - tl[1]._x) * hS[1] + (tr[1]._y - tl[1]._y) * hS[2] == 9,
        "tracteur devant (vers la route), remorque 9 cases derrière (0.6.0 ; 5 jusqu'à la 0.5)")
    -- la moitié B ailleurs : seulement A et D au cratère (CRATER_GROUPS)
    resetWorld()
    SANDBOX.SiteSize = 1
    local s2 = newProcess("solo", "A et D")
    forceSpot(s2, "G")
    s2:boot()
    srvOf(s2).CRATER_GROUPS = { "A", "D" }
    local p2 = planOf(s2)
    loadPlan(s2, p2)
    s2:advance(10)
    local g2 = {}
    for _, o in ipairs((pieces(s2, "KV_saucer"))) do g2[o._md.KV_saucer] = true end
    check(g2.A and g2.D and not g2.B, "CRATER_GROUPS = A, D : la moitié B n'est pas au cratère")
    -- sans le lot « soucoupe » : abris en bâche (vides, fouillés)
    resetWorld()
    SANDBOX.SiteSize = 1
    local s3 = newProcess("solo", "repli"); forceSpot(s3, "G")
    s3.without = { "KV_Saucer", "KV_Props" }
    s3:boot()
    local p3 = planOf(s3)
    check(p3.saucer == "fallback", "sans le lot : repli")
    loadPlan(s3, p3)
    s3:advance(10)
    local shelters = 0
    for _, o in ipairs(siteObjects(s3, p3)) do
        for _, c in ipairs(o._containers) do
            if c._type == "shelter" then shelters = shelters + 1; check(c._explored and #c._items == 0, "abri vide et fouillé") end
        end
    end
    check(shelters == 8, "8 cases d'abris en bâche (" .. shelters .. ")")
    ok("soucoupe : les vrais morceaux posés un par un avec le site (Saucer.placeOne), tournés avec lui ; en L, le camion " ..
        "du poste (Props.placeOne, pare-chocs sur la case du poste) et le cratère A + D ; sinon véhicules du mod, ou la " ..
        "moitié B au sol ; sans le lot, les abris en bâche")
end)

scenario("caisse K-7 : Rayon et Lame du Visiteur par compte, histoire, mods amis, butin en plus", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    check(MOD_ITEMS["KnoxVisitor.VisitorBlade"] and MOD_ITEMS["KnoxVisitor.VisitorCore"], "la Lame et le Coeur sont dans les scripts du mod")
    -- mods amis actifs : leurs cellules existent (noms vérifiés dans leurs scripts)
    MOD_ITEMS["RetroRayGun.EnergyCell"] = {}
    MOD_ITEMS["PlasmaSaber.SaberCell"] = {}
    MOD_ITEMS["RayGenerator.RayCell"] = {}
    MOD_ITEMS["RaySaber.SaberCell"] = {}          -- ancien nom supposé : ne doit plus servir
    local prepared, cores = {}, {}
    local solo = newProcess("solo", "K-7"); forceSpot(solo, "C")
    solo:boot()
    local env = solo.env
    -- les vraies fonctions des lots « lame » et « coeur », espionnées
    local realBlade, realCore = env.KnoxVisitor.Blade.prepareNew, env.KnoxVisitor.Core.prepareNew
    env.KnoxVisitor.Blade.prepareNew = function(item, now) table.insert(prepared, { item, now }); return realBlade(item, now) end
    env.KnoxVisitor.Core.prepareNew = function(item) table.insert(cores, item); return realCore(item) end
    local extra = {}
    env.KnoxVisitor.Site.addExtraLoot(function(c, info) table.insert(extra, info); c:AddItem("Base.Battery") end)
    env.KnoxVisitor.Site.addExtraLoot(function() error("panne volontaire") end)
    local plan = planOf(solo)
    local first
    for _, u in ipairs(plan.units) do if u.kind == "k7" then first = plan.squares[u.keys[1]] end end
    loadRect(solo, first.x, first.y, first.x, first.y)
    playerBuilt(solo, first.x, first.y)          -- un joueur a posé quelque chose sur la 1re case de la caisse
    loadPlan(solo, plan)
    local p1 = newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0)
    local p2 = newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 1)
    solo.players = { p1, p2 }
    solo:advance(10)
    MOD_ITEMS["RetroRayGun.EnergyCell"] = nil
    MOD_ITEMS["PlasmaSaber.SaberCell"] = nil
    MOD_ITEMS["RayGenerator.RayCell"] = nil
    MOD_ITEMS["RaySaber.SaberCell"] = nil
    local d = siteOf(solo)
    check(d.k7 and not (d.k7.x == first.x and d.k7.y == first.y), "1re case occupée : caisse K-7 sur une autre case possible")
    local k7 = k7Container(solo)
    check(countType(k7, "KnoxVisitor.VisitorJournal") == 1 and countType(k7, "KnoxVisitor.NameBadge") == 1, "papiers dans la K-7")
    local cells = countType(k7, "RetroRayGun.EnergyCell")
    check(cells >= 3 and cells <= 5, "Retro Ray Gun actif : 3 à 5 cellules (" .. cells .. ")")
    local gcells = countType(k7, "RayGenerator.RayCell")
    check(gcells >= 1 and gcells <= 2, "Ray Generator actif : 1 ou 2 cellules (" .. gcells .. ")")
    local scells = countType(k7, "PlasmaSaber.SaberCell")
    check(scells >= 1 and scells <= 2 and countType(k7, "RaySaber.SaberCell") == 0,
        "Ray Saber actif : 1 ou 2 cellules PlasmaSaber.SaberCell (" .. scells .. ")")
    check(#extra == 1 and extra[1].spot == "C" and extra[1].size == "S" and countType(k7, "Base.Battery") == 1
        and logged(solo, "extra loot error"), "butin en plus : appelé une fois, une panne est notée sans gêner")
    check(countType(k7, "KnoxVisitor.VisitorRay") == 0 and countType(k7, "KnoxVisitor.VisitorBlade") == 0, "rien tant que personne n'est venu")
    p1._x, p1._y = d.k7.x + 2.5, d.k7.y + 0.5
    solo:advance(1)
    check(countType(k7, "KnoxVisitor.VisitorRay") == 1 and countType(k7, "KnoxVisitor.VisitorBlade") == 1, "le rayon et la lame arrivent")
    check(#prepared == 1 and prepared[1][1]._md.KV_owner == "world" and prepared[1][2] == solo.hours,
        "KnoxVisitor.Blade.prepareNew(objet, heures) appelée pour la lame")
    local blade = prepared[1][1]
    check(blade._md.KV_bladeCharge == 1 and blade._md.KV_bladeT == solo.hours and not blade:isActivated()
        and blade._wsprite == "KnoxVisitor.KV_Blade", "la vraie Lame : pleine, éteinte, horloge, modèle éteint")
    check(countType(k7, "KnoxVisitor.VisitorCore") == 1 and #cores == 1 and siteOf(solo).givenCore.world,
        "le Coeur du Visiteur : un, préparé par KnoxVisitor.Core.prepareNew, noté dans le ModData du site")
    check(cores[1]._md.fuel == 10 and cores[1]._md.KV_core == true and cores[1]._cond == cores[1]._condMax,
        "le vrai Coeur : plein (10), état au maximum")
    local taken = {}
    for _, it in ipairs(k7._items) do
        if it._fullType == "KnoxVisitor.VisitorRay" or it._fullType == "KnoxVisitor.VisitorBlade" then table.insert(taken, it) end
    end
    for _, it in ipairs(taken) do p1._inv:AddItem(it) end
    p2._x, p2._y = p1._x, p1._y
    solo:advance(5)
    check(countType(k7, "KnoxVisitor.VisitorRay") == 0 and countType(k7, "KnoxVisitor.VisitorBlade") == 0, "un seul de chaque par monde en solo")
    check(countType(k7, "KnoxVisitor.VisitorCore") == 1 and #cores == 1, "un seul Coeur")
    -- tente médicale : objets « tent » de l'histoire (forme { type, where = "tent" })
    ok("caisse K-7 : papiers, cellules des mods amis (Retro Ray Gun, Ray Saber, Ray Generator), butin en plus (crochet) ; " ..
        "rayon et vraie lame, un de chaque par monde ; un seul vrai Coeur du Visiteur")

    -- sans l'objet de la lame ni celui du coeur (contrôle doux : script absent) : ni lame ni coeur, pas d'erreur
    local savedBlade, savedCore = MOD_ITEMS["KnoxVisitor.VisitorBlade"], MOD_ITEMS["KnoxVisitor.VisitorCore"]
    MOD_ITEMS["KnoxVisitor.VisitorBlade"] = nil
    MOD_ITEMS["KnoxVisitor.VisitorCore"] = nil
    resetWorld()
    SANDBOX.SiteSize = 1
    local s2 = newProcess("solo", "sans lame"); forceSpot(s2, "C"); s2:boot()
    local p = planOf(s2)
    loadPlan(s2, p)
    s2:advance(10)
    local pl = newPlayer(s2, "solo", siteOf(s2).k7.x + 0.5, siteOf(s2).k7.y + 2.5, 0, 0)
    s2.players = { pl }
    s2:advance(1)
    MOD_ITEMS["KnoxVisitor.VisitorBlade"], MOD_ITEMS["KnoxVisitor.VisitorCore"] = savedBlade, savedCore
    check(countType(k7Container(s2), "KnoxVisitor.VisitorRay") == 1 and countType(k7Container(s2), "KnoxVisitor.VisitorBlade") == 0
        and countType(k7Container(s2), "KnoxVisitor.VisitorCore") == 0, "sans l'objet de la lame ni du coeur : le rayon seul")
    -- objets de l'histoire posés dans la tente médicale
    resetWorld()
    SANDBOX.SiteSize = 1
    local s3 = newProcess("solo", "tente"); forceSpot(s3, "B"); s3:boot()
    s3.env.KnoxVisitor.SITE_LORE_ITEMS = { "Base.Clipboard", { type = "Base.Notebook", where = "tent" }, "Base.ObjetQuiNExistePas" }
    local p4 = planOf(s3)
    loadPlan(s3, p4)
    s3:advance(10)
    local notebook = 0
    for _, o in ipairs(siteObjects(s3, p4)) do
        for _, c in ipairs(o._containers) do
            check(c._explored, "conteneur fouillé : " .. spriteName(o))
            if c._type == "tent" then notebook = notebook + countType(c, "Base.Notebook") end
        end
    end
    check(notebook == 1 and countType(k7Container(s3), "Base.Clipboard") == 1, "objet de l'histoire dans la tente médicale et la K-7")
    -- revue M-4 : la tente médicale a son matériel de premiers soins (objets du jeu), même sans papier « tent »
    local med = { ["Base.Bandage"] = 2, ["Base.AlcoholWipes"] = 1, ["Base.SutureNeedle"] = 1, ["Base.Gloves_Surgical"] = 1 }
    local medTents = 0
    for _, o in ipairs(siteObjects(s3, p4)) do
        for _, c in ipairs(o._containers) do
            if c._type == "tent" and countType(c, "Base.Notebook") == 1 then
                medTents = medTents + 1
                for t, want in pairs(med) do
                    check(GAME_ITEMS == nil or GAME_ITEMS[t], "objet médical inconnu du jeu : " .. t)
                    check(countType(c, t) == want, "tente médicale : " .. t .. " x" .. want .. " (" .. countType(c, t) .. ")")
                end
            elseif c._type == "tent" then
                check(countType(c, "Base.Bandage") == 0, "une tente ordinaire reste vide")
            end
        end
    end
    check(medTents == 1, "une tente médicale (" .. medTents .. ")")
    ok("sans le lot « lame » : le rayon seul ; papiers dans la tente médicale ; conteneurs fouillés ; objet inconnu ignoré")
end)

scenario("solo : le Rayon du Visiteur (charges, recharge, pas d'usure)", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    local solo = newProcess("solo", "solo"); forceSpot(solo, "E"); solo:boot()
    local plan = planOf(solo)
    loadPlan(solo, plan)
    local p1 = newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0)
    solo.players = { p1 }
    solo:advance(10)
    local d = siteOf(solo)
    p1._x, p1._y = d.k7.x + 2.5, d.k7.y + 0.5
    solo:advance(1)
    local k7 = k7Container(solo)
    local gun
    for _, it in ipairs(k7._items) do if it._fullType == "KnoxVisitor.VisitorRay" then gun = it end end
    check(gun and gun._ammo == 6 and gun._maxAmmo == 6, "6 charges, pleines")
    p1._inv:AddItem(gun)
    local env = solo.env
    check(env.KnoxVisitor.isRayWeapon(gun), "reconnu comme rayon (un tir tue, squelette)")
    local zb = { h = 3.5, md = {}, __class = Zombie }
    function zb:getHealth() return self.h end
    function zb:setHealth(v) self.h = v end
    function zb:isDead() return false end
    function zb:getModData() return self.md end
    function zb:hasModData() return true end
    function zb:getOnlineID() return 1 end
    solo:fire("OnWeaponHitCharacter", p1, zb, gun, 0.9)   -- tous les crochets (Lame et Rayon), comme le jeu
    check(zb.h < 0.001, "un tir du rayon tue (santé descendue)")
    for _ = 1, 6 do shoot(solo, gun) end
    check(gun._ammo == 0, "6 tirs, plus de charge")
    solo:advance(10)
    check(gun._ammo == 0, "rien après 10 minutes")
    solo:advance(10)
    check(gun._ammo == 1, "une charge après 20 minutes (" .. gun._ammo .. ")")
    solo:advance(60)
    check(gun._ammo == 4, "4 charges après 80 minutes (" .. gun._ammo .. ")")
    solo:advance(600)
    check(gun._ammo == 6, "jamais plus de 6")
    SANDBOX.VisitorRayRechargeMinutes = 60
    for _ = 1, 6 do shoot(solo, gun) end
    solo:advance(50)
    check(gun._ammo == 0, "option 60 min : rien après 50 min")
    solo:advance(10)
    check(gun._ammo == 1, "option 60 min : une charge par heure")
    SANDBOX.VisitorRayRechargeMinutes = nil
    local bag = makeItem(solo, "Base.Bag_ALICEpack_Army") or makeItem(solo, "Base.Bag_Schoolbag")
    bag._inv = newContainer(solo, "bag", bag)
    p1._inv:AddItem(bag)
    bag._inv:AddItem(gun)
    gun._ammo = 2
    solo:advance(40)
    check(gun._ammo == 4, "recharge dans un sac")
    gun._cond = 3
    solo:advance(10)
    check(gun._cond == gun._condMax, "état remis au maximum")
    local script = MOD_ITEMS["KnoxVisitor.VisitorRay"]
    check(tonumber(script.ConditionLowerChanceOneIn) >= 100000, "ne s'use presque jamais au tir (script)")
    check(tonumber(script.MaxAmmo) == env.KnoxVisitor.RAY_MAX, "MaxAmmo du script = 6 du mod")
    check(script.AmmoType == "knoxvisitor:visitor_ray_charge" and script.AmmoBox == nil, "pas de cellules")
    check(env.ISUnloadBulletsFromFirearm.isValid({ gun = gun }) == false, "décharger : refusé")
    check(env.ISRackFirearm.isValid({ gun = gun }) == false, "retirer une munition : refusé")
    local other = makeItem(solo, "Base.Pistol") or makeItem(solo, "KnoxVisitor.VisitorRayCharge")
    check(env.ISUnloadBulletsFromFirearm.isValid({ gun = other }) == true, "décharger une autre arme : permis")
    -- 0.5.1 (audit multijoueur M-3) : le serveur n'appelle pas isValid ; serverStart, animEvent et complete refusent aussi
    for _, cls in ipairs({ env.ISUnloadBulletsFromFirearm, env.ISRackFirearm }) do
        local a = { gun = gun }
        cls.serverStart(a); cls.animEvent(a, "unloadFinished")
        check(not a.started and not a.unloaded and cls.complete(a) == false, "serveur : décharger le Rayon refusé (serverStart, animEvent, complete)")
        local b = { gun = other }
        cls.serverStart(b); cls.animEvent(b, "unloadFinished")
        check(b.started and b.unloaded and cls.complete(b) == true, "serveur : décharger une autre arme permis")
    end
    p1._inv:AddItem(gun)
    gun._ammo = 3
    gun._md.KV_chargeT = solo.hours
    p1._inv:AddItem(makeItem(solo, "KnoxVisitor.VisitorRayCharge"))
    p1._inv:AddItem(makeItem(solo, "KnoxVisitor.VisitorRayCharge"))
    solo:advance(1)
    check(countType(p1._inv, "KnoxVisitor.VisitorRayCharge") == 0 and gun._ammo == 5, "charges sorties : rentrées")
    local k7c = k7Container(solo)
    k7c:AddItem(gun)
    gun._ammo = 1
    gun._md.KV_chargeT = solo.hours
    solo:advance(300)
    check(gun._ammo == 1, "pas de recharge hors de l'inventaire d'un joueur")
    p1._inv:AddItem(gun)
    solo:advance(1)
    check(gun._ammo == 6, "repris : rattrape son retard, 6 au plus (" .. gun._ammo .. ")")
    ok("Rayon du Visiteur : un tir tue, 6 charges, +1 toutes les 20 min (option), même dans un sac, ne s'use pas, " ..
        "pas de cellules, décharger refusé")
end)

scenario("solo : la marque sur la carte (centre du site)", function()
    resetWorld()
    local solo = newProcess("solo", "solo"); forceSpot(solo, "D"); solo:boot()
    local pl = newPlayer(solo, "solo", 100, 100, 0, 0)
    solo.players = { pl }
    check(solo.env.KnoxVisitor.Site.revealOnMap(pl) == true, "revealOnMap rend vrai")
    local tex, txt
    for _, s in ipairs(solo.mapItem._symbols) do if s._kind == "texture" then tex = s else txt = s end end
    check(tex and tex._x == 6821 and tex._y == 7360, "symbole au centre du site L de D (déplacé)")
    check(txt and txt._text == "IGUI_KV_MapNote" and txt:getTranslatedText() == "<traduit:IGUI_KV_MapNote>",
        "note : la clé, traduite à l'affichage (addUntranslatedText)")
    check(#pl._halo == 1, "message au joueur")
    solo.env.KnoxVisitor.Site.revealOnMap(pl)
    check(#solo.mapItem._symbols == 2, "pas de doublon si on relit le rapport")
    -- 0.7.2 : un symbole du joueur au même endroit ne passe pas pour la marque du site
    resetWorld()
    local own = newProcess("solo", "symbole du joueur"); forceSpot(own, "D"); own:boot()
    own.players = { newPlayer(own, "solo", 100, 100, 0, 0) }
    local mapApi = own.env.KnoxVisitor.Site.symbolsApi()
    local red = own.env.KnoxVisitor.Site.MAP_RED
    mapApi:addTexture("Target", 6821, 7360):setRGBA(red[1], red[2], red[3], 1)
    mapApi:addTexture(own.env.KnoxVisitor.Site.MAP_SYMBOL, 6822, 7361):setRGBA(0, 0, 0, 1)
    own.env.KnoxVisitor.Site.revealOnMap(own.players[1])
    check(#own.mapItem._symbols == 4, "symboles du joueur au centre du site : la marque est ajoutée quand même")
    own.env.KnoxVisitor.Site.revealOnMap(own.players[1])
    check(#own.mapItem._symbols == 4, "et une seule fois")
    resetWorld()
    MAP_ALLOWED = false
    local nomap = newProcess("solo", "sans carte"):boot()
    local p2 = newPlayer(nomap, "solo", 0, 0, 0, 0)
    nomap.players = { p2 }
    nomap.env.KnoxVisitor.Site.revealOnMap(p2)
    check(#p2._said == 1 and p2._said[1]:find("IGUI_KV_SiteDesc_" .. siteOf(nomap).spot, 1, true), "sans carte : le personnage décrit l'endroit")
    ok("carte (solo) : symbole et note « Zone Juliette » au centre du site, sans doublon ; sans carte : description")
end)

do -- 0.6.1 : marque C (aides locales au bloc : le fichier est à la limite des 200 variables locales)
-- 0.6.1 : marque C, choisie par le joueur le 17/12/2026 (remarque d'un joueur : l'ancienne marque verte, dont la taille
-- suivait le zoom, disparaissait dès qu'on dézoomait).
local function mapRed(sym) return math.abs(sym:getRed() - 0.72) < 0.01 and math.abs(sym:getGreen() - 0.10) < 0.01 end
local OLD_GREEN = { 0.15, 0.55, 0.2 }
-- Une marque telle que la posaient les versions d'avant la 0.6.1 (symbole au point, note 14 cases dessous, tailles qui
-- suivent le zoom).
local function oldMark(proc, x, y, rgb)
    local api = proc.env.KnoxVisitor.Site.symbolsApi()
    local a = api:addTexture("Exclamation", x, y)
    a:setRGBA(rgb[1], rgb[2], rgb[3], 1.0); a:setAnchor(0.5, 0.5); a:setScale(0.666)
    local b = api:addUntranslatedText("IGUI_KV_MapNote", "text-note", x, y + 14)
    b:setRGBA(rgb[1], rgb[2], rgb[3], 1.0); b:setAnchor(0.5, 0.0); b:setScale(0.666)
    return a, b
end

scenario("carte : marque rouge à taille fixe, cercle à chaque ouverture, marques vertes d'avant refaites", function()
    resetWorld()
    local solo = newProcess("solo", "solo"); forceSpot(solo, "D"); solo:boot()
    local pl = newPlayer(solo, "solo", 100, 100, 0, 0)
    solo.players = { pl }
    solo.env.KnoxVisitor.Site.revealOnMap(pl)
    local tex, txt
    for _, sym in ipairs(solo.mapItem._symbols) do if sym._kind == "texture" then tex = sym else txt = sym end end
    check(tex._id == "Exclamation" and mapRed(tex) and tex._applyZoom == false and tex._anchor[2] == 1.0
        and tex._scale == 2.0, "symbole rouge, taille fixe à l'écran, posé au-dessus du point")
    check(mapRed(txt) and txt._applyZoom == false and txt._anchor[2] == 0.0 and txt._x == tex._x and txt._y == tex._y,
        "note rouge, taille fixe, sous le symbole, au même point")
    -- le cercle : à l'ouverture de la carte, autour du site, sans clignoter, jamais en double
    solo.env.ISWorldMap.ShowWorldMap(0)
    local mk = solo.env.ISWorldMap_instance.mapAPI._markers._list
    check(#mk == 1 and mk[1]._x == 6821 and mk[1]._y == 7360 and mk[1]._r == 40 and mk[1]._blink == false
        and mk[1]._minPx == 36 and mk[1]._rgba[1] > 0.7, "un cercle rouge de 40 cases autour du site, 36 px au moins, fixe")
    solo.env.ISWorldMap.ShowWorldMap(0); solo.env.ISWorldMap.ShowWorldMap(0)
    check(#mk == 1, "trois ouvertures : un seul cercle (" .. #mk .. ")")
    solo.env.KnoxVisitor.Site.revealOnMap(pl)
    check(#mk == 1 and #solo.mapItem._symbols == 2, "rapport relu carte ouverte : ni cercle ni marque en double")
    for i = #solo.mapItem._symbols, 1, -1 do
        if solo.mapItem._symbols[i]._kind == "text" then table.remove(solo.mapItem._symbols, i) end
    end
    solo.env.ISWorldMap.ShowWorldMap(0)
    check(#mk == 0, "note effacée par le joueur : plus de cercle")

    -- une partie d'avant la 0.6.1 : la marque verte est refaite au début de la partie
    resetWorld()
    local old = newProcess("solo", "partie d'avant"); forceSpot(old, "D"); old:boot()
    local a, b = oldMark(old, 6821, 7360, OLD_GREEN)
    local api = old.env.KnoxVisitor.Site.symbolsApi()
    local mine = api:addTexture("Target", 6822, 7360); mine:setRGBA(OLD_GREEN[1], OLD_GREEN[2], OLD_GREEN[3], 1.0)
    local far = api:addTexture("Exclamation", 6900, 7360); far:setRGBA(OLD_GREEN[1], OLD_GREEN[2], OLD_GREEN[3], 1.0)
    old:fire("OnGameStart")
    check(not mapRed(a), "rien avant le premier instant de jeu")
    old:advance(1)
    check(mapRed(a) and a._applyZoom == false and a._anchor[2] == 1.0 and a._scale == 2.0,
        "ancien symbole refait en rouge, taille fixe, au premier instant de la partie")
    check(mapRed(b) and b._applyZoom == false and b._x == 6821 and b._y == 7360,
        "ancienne note refaite et remontée au point du site")
    check(not mapRed(mine) and mine:isApplyZoom() and not mapRed(far) and far:isApplyZoom(),
        "symboles du joueur (autre symbole au site, Exclamation loin du site) laissés tels quels")
    local pl2 = newPlayer(old, "solo", 100, 100, 0, 0); old.players = { pl2 }
    old.env.KnoxVisitor.Site.revealOnMap(pl2)
    check(#old.mapItem._symbols == 4, "rapport relu : pas de doublon (" .. #old.mapItem._symbols .. ")")
    old.env.ISWorldMap.ShowWorldMap(0)
    local mk2 = old.env.ISWorldMap_instance.mapAPI._markers._list
    check(#mk2 == 1 and mk2[1]._x == 6821 and mk2[1]._y == 7360, "cercle autour du site")

    -- marque d'avant recolorée par le joueur : laissée telle quelle, cercle quand même autour du site
    resetWorld()
    local blue = newProcess("solo", "marque recolorée"); forceSpot(blue, "D"); blue:boot()
    local a3, b3 = oldMark(blue, 6821, 7360, { 0.1, 0.2, 0.9 })
    blue.env.ISWorldMap.ShowWorldMap(0)
    check(not mapRed(a3) and a3:isApplyZoom() and not mapRed(b3) and b3._y == 7374, "marque recolorée : laissée")
    local mk3 = blue.env.ISWorldMap_instance.mapAPI._markers._list
    check(#mk3 == 1 and mk3[1]._x == 6821 and mk3[1]._y == 7360, "cercle au site (note d'avant, 14 cases dessous)")

    -- carte ouverte d'abord, marque d'avant refaite à l'ouverture (sans attendre le début de partie)
    resetWorld()
    local late = newProcess("solo", "carte d'abord"); forceSpot(late, "D"); late:boot()
    local a4 = oldMark(late, 6821, 7360, OLD_GREEN)
    late.env.ISWorldMap.ShowWorldMap(0)
    check(mapRed(a4) and a4._applyZoom == false, "marque d'avant refaite à l'ouverture de la carte")

    -- sans carte du monde (option du serveur) : la carte ne s'ouvre pas, aucun cercle, aucune erreur
    resetWorld()
    MAP_ALLOWED = false
    local nomap = newProcess("solo", "sans carte"); forceSpot(nomap, "D"); nomap:boot()
    nomap.env.ISWorldMap.ShowWorldMap(0)
    check(nomap.env.ISWorldMap_instance == nil, "sans carte : rien")
    MAP_ALLOWED = true
    ok("carte : marque rouge à taille fixe (symbole au-dessus, note dessous), cercle de 40 cases reposé à chaque "
        .. "ouverture sans doublon ni clignotement, marques vertes d'avant refaites (début de partie, ouverture), "
        .. "celles du joueur laissées")
end)

scenario("carte en multijoueur : marque partagée refaite seulement si ce joueur peut la modifier, puis envoyée", function()
    resetWorld()
    local srv = newProcess("server", "serveur"); SERVER = srv; srv:boot()
    local c = newProcess("client", "joueur A"); c.user = "alice"; CLIENTS = { c }; c:boot()
    local a1, b1 = oldMark(c, 6821, 7360, OLD_GREEN)   -- partagée par ce joueur
    a1._shared, b1._shared = true, true
    local a2, b2 = oldMark(c, 9904, 10672, OLD_GREEN)  -- partagée par un autre joueur
    a2._shared, b2._shared, a2._canModify, b2._canModify = true, true, false, false
    local a3, b3 = oldMark(c, 4864, 5920, OLD_GREEN)   -- à lui seul
    check(c.env.KnoxVisitor.Site.upgradeMarks() == 4, "4 symboles refaits (2 marques)")
    check(mapRed(a1) and mapRed(b1) and a1._sent == 1 and b1._sent == 1, "marque partagée par lui : refaite et envoyée")
    check(not mapRed(a2) and not mapRed(b2) and a2._sent == nil, "marque partagée par un autre : laissée")
    check(mapRed(a3) and mapRed(b3) and a3._sent == nil and b3._sent == nil, "marque à lui seul : refaite, rien d'envoyé")
    c.env.ISWorldMap.ShowWorldMap(0)
    local mk = c.env.ISWorldMap_instance.mapAPI._markers._list
    check(#mk == 3, "un cercle par note « Zone Juliette » (" .. #mk .. ")")
    ok("carte en multijoueur : marques partagées refaites et envoyées seulement si ce joueur peut les modifier")
end)
end

scenario("Rayon rangé plein, repris et vidé d'un trait (0.7.2) : les charges ne reviennent pas d'un coup", function()
    for _, kind in ipairs({ "solo", "server" }) do
        resetWorld()
        local proc = newProcess(kind, "Rayon " .. kind); SERVER = kind == "server" and proc or nil
        proc:boot()
        local Ray = proc.env.KnoxVisitor.Ray
        local p = newPlayer(proc, "solo", 0, 0, 0, 0)
        proc.players = { p }
        local gun = makeItem(proc, "KnoxVisitor.VisitorRay")
        Ray.prepareNew(gun, proc.hours)
        local function fire()
            shoot(proc, gun)
            proc:fire("OnWeaponSwingHitPoint", p, gun)
        end
        proc.hours = proc.hours + 10                    -- dix heures dans une caisse
        p._inv:AddItem(gun)
        for n = 1, 6 do fire(); check(gun._ammo == 6 - n, kind .. " : tir " .. n .. ", reste " .. gun._ammo) end
        proc:advance(1)
        check(gun._ammo == 0, kind .. " : charges revenues d'un coup : " .. gun._ammo)
        proc:advance(20)
        check(gun._ammo == 1, kind .. " : une charge par intervalle (" .. gun._ammo .. ")")
        -- rangé à 1 charge pendant dix heures : pleine quand on la reprend, même avant la minute suivante
        proc.hours = proc.hours + 10
        fire()
        check(gun._ammo == 5, kind .. " : tir après dix heures, reste " .. gun._ammo)
        -- munitions illimitées (mode debug) : la charge n'est pas retirée
        gun._ammo = 6
        proc:fire("OnWeaponSwingHitPoint", p, gun)
        check(gun._ammo == 6, kind .. " : munitions illimitées, " .. gun._ammo)
        proc:fire("OnWeaponSwingHitPoint", p, makeItem(proc, "Base.Pistol"))
        check(not logged(proc, "ERROR") and not logged(proc, "error:"), kind .. " : erreur dans le journal")
    end
    ok("solo et serveur : six tirs après une longue absence, rien rendu avant l'intervalle")
end)

scenario("éclair vert du tir d'un autre joueur : pas quand il pousse en visant (0.7.2)", function()
    resetWorld()
    local server = newProcess("server", "serveur"); SERVER = server
    local a = newProcess("client", "joueur A"); a.user = "alice"
    CLIENTS = { a }
    server:boot(); a:boot()
    local bob = newPlayer(a, "bob", 40, 40, 2)
    bob.isLocalPlayer = function() return false end
    local aim, gun = true, makeItem(a, "KnoxVisitor.VisitorRay")
    bob.isAiming = function() return aim end
    a.env.getTimestampMs = function() return (a.tick or 0) * 100 end   -- chez un joueur, l'horloge du banc est à l'arrêt
    local function lamps(shove)
        a.lamps, bob._doShove = 0, shove
        a.tick = (a.tick or 0) + 100                      -- dix secondes : l'éclair d'avant est éteint
        a:fire("OnTick")
        a:fire("OnWeaponSwing", bob, gun)
        return a.lamps
    end
    check(lamps(false) == 1, "tir vu : éclair")
    check(lamps(true) == 0, "il pousse en visant : pas d'éclair")
    check(lamps(false) == 1, "nouveau tir : nouvel éclair")
    aim = false
    check(lamps(false) == 0, "il ne vise pas : pas d'éclair")
    ok("éclair au tir seulement")
end)

scenario("multijoueur : le serveur seul construit, les joueurs voient tout, chaque compte a son rayon", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    local server = newProcess("server", "serveur")
    SERVER = server
    forceSpot(server, "I")
    server:boot()
    local d = siteOf(server)
    local plan = planOf(server)
    local a = newProcess("client", "joueur A"); a.user = "alice"
    local b = newProcess("client", "joueur B"); b.user = "bob"
    CLIENTS = { a, b }
    a:boot(); b:boot()
    check(a.env.KnoxVisitor.Site.server == nil and b.env.KnoxVisitor.Site.server == nil, "server/KV_SiteServer.lua s'arrête chez les joueurs")
    check(siteOf(a) == nil or siteOf(a).spot == nil, "les joueurs ne tirent rien")
    local sa = newPlayer(server, "alice", plan.x, plan.y - 25, 11)
    local sb = newPlayer(server, "bob", plan.x + 25, plan.y, 12)
    server.players = { sa, sb }
    a.players = { newPlayer(a, "alice", plan.x, plan.y - 25, 11) }
    b.players = { newPlayer(b, "bob", plan.x + 25, plan.y, 12) }
    loadPlan(a, plan); loadPlan(b, plan)
    a:advance(20); b:advance(20)
    check(#clientObjects(a, plan) == 0 and #a.zombies == 0 and not a.vehicles, "rien chez un joueur tant que le serveur n'a rien fait")
    loadPlan(server, plan)
    server:advance(10)
    flush()
    local so, ao, bo = siteObjects(server, plan), clientObjects(a, plan), clientObjects(b, plan)
    check(#so > 100 and #ao == #so and #bo == #so, "les joueurs voient la même scène (" .. #so .. "/" .. #ao .. "/" .. #bo .. ")")
    local ghosts = 0
    for _, z in ipairs(a.zombies) do if z._ghost then ghosts = ghosts + 1 end end
    -- 0.4.0 : + 4 zombies et la voiture de police du barrage (à I en S, le pick-up du barrage ne tient pas : la piste
    -- tourne en diagonale sous sa place)
    check(#server.zombies == 44 and #a.zombies == 44 and ghosts == 0, "zombies du serveur, pas de fantôme")
    check(a.vehicles and #a.vehicles == 3 and #server.vehicles == 3, "camions du serveur vus par les joueurs")
    -- sols et arbres chez le joueur ; érosion coupée chez lui aussi
    local floorsSame, erosion = true, 0
    for _, op in pairs(plan.squares) do
        local ssq, asq = sqAt(server, op.x, op.y), sqAt(a, op.x, op.y)
        if ssq._objects[1]._sprite._name ~= asq._objects[1]._sprite._name then floorsSame = false end
        for _, o in ipairs(asq._objects) do
            if op.clear and ssq._md.KV_sq == 1 then check(not instanceOf(o, "IsoTree"), "arbre enlevé aussi chez le joueur") end
        end
        if asq._erosionOff then erosion = erosion + 1 end
        check(not asq._md.KV_sq, "le joueur ne construit rien lui-même")
    end
    check(floorsSame, "même sol (terre, brûlé) chez les joueurs")
    check(erosion >= plan.count - 5, "érosion coupée chez le joueur aussi (" .. erosion .. "/" .. plan.count .. ")")
    ok("multijoueur : le serveur seul tire et construit ; les joueurs reçoivent objets, sols, zombies, camions, érosion coupée")

    -- revue I-3 : en multijoueur, le Rayon et la Lame vont directement dans l'inventaire de leur propriétaire (un autre
    -- joueur ne peut pas les prendre dans la caisse commune) ; le Coeur, unique, reste dans la caisse
    local RAY, BLADE, CORE = "KnoxVisitor.VisitorRay", "KnoxVisitor.VisitorBlade", "KnoxVisitor.VisitorCore"
    local pa, pb = a.players[1], b.players[1]
    sa._x, sa._y = d.k7.x + 0.5, d.k7.y + 2.5
    server:advance(1); flush()
    local sk7, ak7 = k7Container(server), k7Container(a)
    check(countType(sa._inv, RAY) == 1 and countType(pa._inv, RAY) == 1 and countType(sa._inv, BLADE) == 1
        and countType(pa._inv, BLADE) == 1, "un Rayon et une Lame dans l'inventaire de A, envoyés à son jeu")
    check(countType(sk7, RAY) == 0 and countType(sk7, BLADE) == 0 and countType(ak7, RAY) == 0,
        "rien pour A dans la caisse commune")
    check(countType(sk7, CORE) == 1 and countType(ak7, CORE) == 1 and countType(sa._inv, CORE) == 0,
        "le Coeur reste dans la caisse (premier arrivé), vu par A")
    check(#pa._halo == 2 and pa._halo[1] == "IGUI_KV_FoundRay" and pa._halo[2] == "IGUI_KV_FoundBlade" and #pb._halo == 0,
        "« Vous trouvez ... dans la caisse K-7 » chez A seul")
    local gunA
    for _, it in ipairs(sa._inv._items) do if it._fullType == RAY then gunA = it end end
    check(gunA._md.KV_owner == "user:alice" and gunA._ammo == 6, "le Rayon de A : à son nom, chargé")
    server:advance(5); flush()
    check(countType(sa._inv, RAY) == 1 and countType(sa._inv, BLADE) == 1 and #pa._halo == 2, "A n'en reçoit pas un deuxième")
    sb._x, sb._y = d.k7.x - 1.5, d.k7.y + 0.5
    server:advance(1); flush()
    check(countType(sb._inv, RAY) == 1 and countType(pb._inv, RAY) == 1 and countType(sb._inv, BLADE) == 1
        and countType(sk7, RAY) == 0 and #pb._halo == 2, "B reçoit les siens dans son inventaire")
    check(countType(sk7, CORE) == 1 and countType(sb._inv, CORE) == 0 and siteOf(server).givenCore.world
        and not siteOf(server).givenCore["user:bob"], "un seul Coeur pour tout le serveur")
    check(siteOf(server).given["user:alice"] and siteOf(server).given["user:bob"], "liste par compte sur le serveur")
    local gunB
    for _, it in ipairs(sb._inv._items) do if it._fullType == RAY then gunB = it end end
    local sc = newPlayer(server, "carol", d.k7.x + 0.5, d.k7.y - 1.5, 13)
    sc._inv:AddItem(gunB)
    server.players = { sa, sb, sc }
    server:advance(1); flush()
    check(countType(sc._inv, RAY) == 2 and siteOf(server).given["user:carol"], "carol porte celui de bob : le sien arrive")
    server.players = { sa, sb }
    local saved, world = deepcopy(server.moddata), server.world
    local server2 = newProcess("server", "serveur redémarré")
    server2.moddata, server2.world, server2.vehicles = saved, world, server.vehicles
    for _, sq in pairs(world.squares) do sq._proc = server2 end
    server2.hours, server2.minute = server.hours, server.minute
    SERVER = server2
    server2:boot()
    local s2a = newPlayer(server2, "alice", d.k7.x, d.k7.y + 1, 11)
    s2a._inv:AddItem(gunA)
    server2.players = { s2a }
    server2:advance(5); flush()
    check(countType(s2a._inv, RAY) == 1 and countType(k7Container(server2), RAY) == 0, "après redémarrage, A n'en a pas d'autre")
    ok("multijoueur : un rayon par compte (A, B, carol), un Coeur pour le serveur, même après un redémarrage du serveur")

    local aGun = findItemById(a, gunA._id)
    for _ = 1, 3 do shoot(server2, gunA); shoot(a, aGun) end
    check(gunA._ammo == 3 and aGun._ammo == 6, "le tir retire la charge sur le serveur seulement")
    gunA._ammo = 3
    a:advance(60)
    check(aGun._ammo == 6, "rien ne change chez le joueur tout seul")
    aGun._ammo = 3
    server2:advance(20); flush()
    check(gunA._ammo == 4 and aGun._ammo == 4, "recharge du serveur envoyée au joueur (" .. gunA._ammo .. "/" .. aGun._ammo .. ")")
    gunA._cond = 2
    server2:advance(1); flush()
    check(aGun._cond == aGun._condMax, "état remis au maximum, envoyé au joueur")
    ok("multijoueur : charges et état tenus par le serveur et envoyés au joueur")

    local pa, pb = a.players[1], b.players[1]
    local function marker(proc)
        for _, s in ipairs(proc.mapItem._symbols) do if s._kind == "texture" then return s end end
    end
    a.env.KnoxVisitor.Site.revealOnMap(pa)
    flush()
    check(marker(a) == nil, "sans le rapport dans son inventaire (sur le serveur), pas de réponse")
    s2a._inv:AddItem(makeItem(server2, "KnoxVisitor.JulietReport"))
    a.env.KnoxVisitor.Site.revealOnMap(pa)
    flush()
    check(marker(a) and marker(a)._x == plan.x and marker(a)._y == plan.y, "A : symbole posé à la réponse du serveur")
    check(marker(b) == nil, "B : rien")
    server2.players = { s2a, newPlayer(server2, "bob", 0, 0, 12) }
    server2.env.KnoxVisitor.Site.revealOnMap(server2.players[2])
    flush()
    check(marker(b) and marker(b)._x == plan.x, "appel côté serveur : la carte de B est marquée")
    a.env.KnoxVisitor.Site.revealOnMap(pa); flush()
    local texA = 0
    for _, s in ipairs(a.mapItem._symbols) do if s._kind == "texture" then texA = texA + 1 end end
    check(texA == 1, "pas de doublon")
    -- pas de site : le serveur répond « siteNone »
    resetWorld()
    SANDBOX.SiteEnabled = false
    local srv3 = newProcess("server", "serveur sans site")
    SERVER = srv3
    srv3:boot()
    local c3 = newProcess("client", "joueur A"); c3.user = "alice"
    CLIENTS = { c3 }
    c3:boot()
    local s3a = newPlayer(srv3, "alice", 0, 0, 11)
    s3a._inv:AddItem(makeItem(srv3, "KnoxVisitor.JulietReport"))
    srv3.players = { s3a }
    c3.players = { newPlayer(c3, "alice", 0, 0, 11) }
    c3.env.KnoxVisitor.Site.revealOnMap(c3.players[1])
    flush()
    check(#c3.players[1]._said == 1 and c3.players[1]._said[1] == "IGUI_KV_SiteNone", "multijoueur sans site : le personnage le dit")
    ok("multijoueur : chacun voit le site sur sa propre carte ; pas de site : le personnage le dit")
end)

scenario("infobulle du Rayon du Visiteur : charges et minutes avant la prochaine charge (solo, joueur MP)", function()
    resetWorld()
    local solo = newProcess("solo", "solo"):boot()
    local env = solo.env
    local p1 = newPlayer(solo, "solo", 0, 0, 0, 0)
    solo.players = { p1 }
    local gun = makeItem(solo, "KnoxVisitor.VisitorRay")
    env.KnoxVisitor.Ray.prepareNew(gun, solo.hours)
    p1._inv:AddItem(gun)
    local function show(proc, item)
        local tip = TooltipC.make({ _h = 0, _rows = {} })
        local ui = { item = item, tooltip = tip }
        proc.env.ISToolTipInv.render(ui)
        check(ui.item == item, "l'objet de l'infobulle est remis après le dessin")
        return tip
    end
    local t = show(solo, gun)
    check(t._gameLines == 2, "les lignes du jeu sont dessinées (mesure et dessin)")
    check(#t._rows == 2 and t._rows[1].label == "Tooltip_KV_RayCharges" and t._rows[1].value == "6 / 6"
        and t._rows[2].label == "Tooltip_KV_RayFull", "plein : « Charges 6 / 6 » et « Charges au maximum »")
    check(t._rows[1].y == 95 and t:getHeight() == 100 + 2 * 14, "nos lignes sous celles du jeu, hauteur agrandie")
    solo:advance(3) -- tir hors des multiples de 10 minutes : la charge revient à la minute près
    for _ = 1, 2 do shoot(solo, gun) end
    solo:advance(5)
    t = show(solo, gun)
    check(t._rows[1].value == "4 / 6" and t._rows[2].label == "Tooltip_KV_RayNextCharge"
        and t._rows[2].value == "Tooltip_KV_RayMinutes(15)", "4 charges, prochaine dans 15 min (" .. tostring(t._rows[2].value) .. ")")
    solo:advance(15)
    t = show(solo, gun)
    check(t._rows[1].value == "5 / 6" and t._rows[2].value == "Tooltip_KV_RayMinutes(20)", "une charge revenue à la minute près")
    -- une autre arme : rien d'ajouté ; un autre mod qui enveloppe aussi render (la Lame) : les deux marchent
    local other = makeItem(solo, "Base.Pistol") or makeItem(solo, "KnoxVisitor.VisitorRayCharge")
    check(#show(solo, other)._rows == 0, "autre objet : infobulle du jeu seulement")
    local inner = env.ISToolTipInv.render
    local seen = nil
    env.ISToolTipInv.render = function(self, ...)
        seen = self.item:getFullType()
        return inner(self, ...)
    end
    t = show(solo, gun)
    check(seen == "KnoxVisitor.VisitorRay" and #t._rows == 2, "un autre mod qui enveloppe render : les deux marchent")
    env.ISToolTipInv.render = inner
    -- 0.7.2 : une bibliothèque (Starlit) remplace DoTooltip dans la table de méthodes de l'objet le temps du dessin
    local relay = env.KnoxVisitor.Ray.tooltip.relay(gun)
    local methods = getmetatable(relay).__index
    check(type(methods) == "table" and type(methods.DoTooltip) == "function", "relais : table de méthodes, comme un objet du jeu")
    methods.DoTooltip = function() error("l'infobulle de la bibliothèque ne connaît pas nos lignes") end
    local tip = TooltipC.make({ _h = 0, _rows = {} })
    relay:DoTooltip(tip)
    check(tip._gameLines == 1 and #tip._rows == 2, "bibliothèque d'infobulles : lignes du jeu et les nôtres")
    check(relay:getFullType() == "KnoxVisitor.VisitorRay", "relais : les autres méthodes passent au vrai rayon")
    ok("infobulle (solo) : « Charges 6 / 6 », puis « 4 / 6, prochaine dans 15 min de jeu » ; autres objets intacts ; " ..
        "chaînage avec un autre mod")

    -- multijoueur : le joueur voit les charges et l'horloge envoyées par le serveur (syncHandWeaponFields + ModData)
    resetWorld()
    local server = newProcess("server", "serveur")
    SERVER = server
    server:boot()
    local a = newProcess("client", "joueur A"); a.user = "alice"
    CLIENTS = { a }
    a:boot()
    local sa = newPlayer(server, "alice", 0, 0, 11)
    server.players = { sa }
    a.players = { newPlayer(a, "alice", 0, 0, 11) }
    local sg = makeItem(server, "KnoxVisitor.VisitorRay")
    server.env.KnoxVisitor.Ray.prepareNew(sg, server.hours)
    sa._inv:AddItem(sg)
    local cg = makeItem(a, "KnoxVisitor.VisitorRay"); cg._id = sg._id; cg._ammo = 6; cg._md = deepcopy(sg._md)
    a.players[1]._inv:AddItem(cg)
    for _ = 1, 3 do shoot(server, sg) end
    server:advance(25); a:advance(25); flush()
    local tc = show(a, cg)
    check(cg._ammo == sg._ammo and tc._rows[1].value == "4 / 6", "joueur : charges du serveur (" .. tostring(tc._rows[1].value) .. ")")
    check(tc._rows[2].label == "Tooltip_KV_RayNextCharge", "joueur : prochaine charge annoncée")
    ok("infobulle (multijoueur) : le joueur voit les charges et l'attente tenues par le serveur")
end)

---------------------------------------------------------------------------------------------------
-- Contrôles des fichiers : options, traductions, chaînes ASCII, syntaxe Kahlua.
local function parseJson(path)
    local s = readFile(path)
    check(s ~= nil, "fichier absent : " .. path)
    local t, i = {}, 1
    local function ws() i = s:find("[^%s]", i) or #s + 1 end
    local function str()
        check(s:sub(i, i) == '"', "JSON : chaîne attendue (" .. path .. " @" .. i .. ")")
        local j, out = i + 1, {}
        while true do
            local c = s:sub(j, j)
            check(c ~= "", "JSON : chaîne non fermée (" .. path .. ")")
            if c == '"' then break end
            if c == "\\" then
                local e = s:sub(j + 1, j + 1)
                local map = { n = "\n", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
                if e == "u" then table.insert(out, "?"); j = j + 6
                else check(map[e] ~= nil, "JSON : échappement inconnu (" .. path .. ")"); table.insert(out, map[e]); j = j + 2 end
            else
                table.insert(out, c); j = j + 1
            end
        end
        i = j + 1
        return table.concat(out)
    end
    ws(); check(s:sub(i, i) == "{", "JSON : { attendu (" .. path .. ")"); i = i + 1
    ws()
    if s:sub(i, i) == "}" then return t end
    while true do
        ws(); local k = str(); ws()
        check(s:sub(i, i) == ":", "JSON : « : » attendu (" .. path .. ")"); i = i + 1
        ws(); local v = str()
        check(t[k] == nil, "JSON : clé en double " .. k .. " (" .. path .. ")")
        t[k] = v
        ws()
        local c = s:sub(i, i); i = i + 1
        if c == "}" then break end
        check(c == ",", "JSON : « , » attendue (" .. path .. ")")
    end
    ws()
    check(i > #s, "JSON : texte après la fin (" .. path .. ")")
    return t
end

-- Chaînes littérales d'un fichier Lua (hors commentaires).
local function luaStrings(src)
    local out, i = {}, 1
    while i <= #src do
        local c = src:sub(i, i)
        if src:sub(i, i + 1) == "--" then
            local lvl = src:match("^%-%-%[(=*)%[", i)
            if lvl then
                local e = src:find("]" .. lvl .. "]", i, true)
                i = (e or #src) + #lvl + 2
            else
                i = (src:find("\n", i, true) or #src) + 1
            end
        elseif c == '"' or c == "'" then
            local j = i + 1
            while j <= #src and src:sub(j, j) ~= c do
                if src:sub(j, j) == "\\" then j = j + 1 end
                j = j + 1
            end
            table.insert(out, { s = src:sub(i + 1, j - 1), line = select(2, src:sub(1, i):gsub("\n", "")) + 1 })
            i = j + 1
        elseif src:match("^%[=*%[", i) then
            local lvl = src:match("^%[(=*)%[", i)
            local e = src:find("]" .. lvl .. "]", i, true) or #src
            table.insert(out, { s = src:sub(i + #lvl + 2, e - 1), line = select(2, src:sub(1, i):gsub("\n", "")) + 1 })
            i = e + #lvl + 2
        else
            i = i + 1
        end
    end
    return out
end

local function luaCode(src) -- le code sans chaînes ni commentaires
    local s = src:gsub("%-%-%[(=*)%[.-%]%1%]", ""):gsub("%-%-[^\n]*", "")
    s = s:gsub('"[^"\n]*"', '""'):gsub("'[^'\n]*'", "''")
    return s
end

---------------------------------------------------------------------------------------------------
-- Intégration 0.1.0 : les quatre lots ensemble (port, lame, soucoupe, coeur), avec leurs vrais fichiers.
local function noErrorLogged(proc, tag)
    for _, l in ipairs(proc.logs) do
        local low = l:lower()
        check(not low:find("error", 1, true) and not low:find("unknown prop", 1, true) and not low:find("bad rotation", 1, true),
            tag .. " : erreur dans le journal : " .. l)
    end
end

-- La guérite et le mirador (0.1.3) sur la carte d'un processus : chaque objet du plan (bld) une fois sur sa case au sol ;
-- le toit de la guérite (une tuile de sol roofs_03_55 à z = 1 sur chaque case de l'intérieur) ; chaque morceau du
-- mirador une fois sur sa case et à son niveau, ses sols en premier objet ; une case au-dessus de chaque marche.
-- Rend le nombre de tuiles vues.
local function checkBuildings(proc, plan, tag)
    local want, floors = {}, {}
    local function add(x, y, z, spr)
        local k = key(x, y, z)
        want[k] = want[k] or {}
        want[k][spr] = (want[k][spr] or 0) + 1
    end
    for _, op in pairs(plan.squares) do
        for _, o in ipairs(op.objs or {}) do if o.bld then add(op.x, op.y, plan.z, o.sprite) end end
    end
    local tower, roofG
    for _, u in ipairs(plan.units) do
        if u.kind == "building" then tower = u elseif u.id == "roofGuard" then roofG = u end
    end
    check(roofG and (tower ~= nil) == (plan.size ~= "S"), tag .. " : guérite (et mirador en M, L) dans le plan")
    for _, pt in ipairs(tower and tower.parts or {}) do
        if pt.kind == "F" then floors[key(pt.x, pt.y, pt.z)] = pt.sprite else add(pt.x, pt.y, pt.z, pt.sprite) end
    end
    for _, k in ipairs(roofG.keys) do
        local op = plan.squares[k]
        floors[key(op.x, op.y, roofG.z)] = roofG.sprite
    end
    local n = 0
    for k, sprites in pairs(want) do
        local sq = proc.world.squares[k]
        check(sq, tag .. " : case du bâtiment absente " .. k)
        local have = {}
        for _, o in ipairs(sq._objects) do have[spriteName(o)] = (have[spriteName(o)] or 0) + 1 end
        for spr, c in pairs(sprites) do
            check(have[spr] == c, tag .. " : " .. spr .. " en " .. k .. " (" .. tostring(have[spr]) .. " au lieu de " .. c .. ")")
            n = n + c
        end
    end
    for k, spr in pairs(floors) do
        local sq = proc.world.squares[k]
        local c = 0
        for _, o in ipairs(sq and sq._objects or {}) do if spriteName(o) == spr then c = c + 1 end end
        check(sq and sq._objects[1] and sq._objects[1]._floor and sq._objects[1]._sprite._name == spr and c == 1,
            tag .. " : sol " .. spr .. " en " .. k .. " (une fois, en premier objet)")
        n = n + 1
    end
    -- la case au-dessus de chaque marche (sur le serveur ou en solo : chez le joueur, le jeu crée les cases voisines en
    -- recevant les objets, IsoObject.loadFromRemoteBuffer -> IsoCell.EnsureSurroundNotNull)
    for _, pt in ipairs(tower and tower.parts or {}) do
        if pt.kind == "S" and proc.kind ~= "client" then
            check(proc.world.squares[key(pt.x, pt.y, pt.z + 1)], tag .. " : pas de case au-dessus de la marche")
        end
    end
    return n
end

-- Un site L entier : chaque case une fois, le cratère A + D, le camion du poste avec la moitié B, le poste.
local function checkFullL(proc, plan, tag)
    local KVp = proc.env.KnoxVisitor
    local S = srvOf(proc)
    check(plan.size == "L" and plan.saucer == "model" and plan.truck == "vehicles" and plan.post, tag .. " : plan L avec la soucoupe, le convoi et le poste")
    check(marked(proc, plan) == plan.count and S.stats.squares == plan.count,
        tag .. " : chaque case construite une seule fois (" .. S.stats.squares .. "/" .. plan.count .. ")")
    -- cratère : A + D, chaque morceau à sa place, une fois ; pas de B au cratère
    local want, wantN = {}, 0
    for _, g in ipairs({ "A", "D" }) do
        local ox, oy = KVp.Saucer.pairOffset(g, plan.saucerRot)
        -- 0.2.0 : la moitié A seule au cratère garde sa coupe face à la caméra (Saucer.groupRot)
        local grot = KVp.Saucer.groupRot(g, plan.saucerRot, { "A", "D" })
        check(grot == (g == "A" and 0 or plan.saucerRot), tag .. " : rotation du groupe " .. g)
        local e, n2 = expectedPieces(KVp.SaucerData.groups[g], plan.x + ox, plan.y + oy, grot, "KnoxVisitor.")
        for k, models in pairs(e) do want[k] = want[k] or {}; for m in pairs(models) do want[k][m] = true end end
        wantN = wantN + n2
    end
    local sp, twice = pieces(proc, "KV_saucer")
    check(#sp == wantN and twice == 0, tag .. " : cratère A + D, chaque morceau une fois (" .. #sp .. "/" .. wantN .. ")")
    for _, o in ipairs(sp) do
        check(o._md.KV_saucer ~= "B", tag .. " : pas de moitié B au cratère")
        check(want[o._sq._x .. "," .. o._sq._y][o._spriteModel], tag .. " : morceau de soucoupe à sa place")
    end
    -- 0.2.0 : le convoi du poste en véhicules (tracteur + remorque avec la moitié B), attelé ; plus d'accessoire statique
    local pp = pieces(proc, "KV_prop")
    local tr, tl = convoyOf(proc)
    check(#pp == 0 and #tr == 1 and #tl == 1 and tr[1]:getVehicleTowing() == tl[1],
        tag .. " : convoi attelé, pas de camion statique (" .. #pp .. " morceaux, " .. #tr .. " + " .. #tl .. " véhicules)")
    check(S.stats.props == nil and S.stats.saucer == wantN, tag .. " : chaque morceau posé par un seul appel (" ..
        tostring(S.stats.props) .. ", " .. tostring(S.stats.saucer) .. "/" .. wantN .. ")")
    -- finition (0.1.2) : sur une case, le serveur pose les bords d'abord, puis les objets, puis les panneaux (ordre des
    -- tuiles de la carte du jeu : grillage puis gabion, Louisville 12504,4238)
    local ordered = 0
    for k, op in pairs(plan.squares) do
        if op.objs and #op.objs > 1 then
            local rank = {}
            for _, o in ipairs(op.objs) do rank[o.sprite] = math.max(rank[o.sprite] or 0, (o.edge and 1) or (o.sign and 3) or 2) end
            local sqo = proc.world.squares[k .. ",0"]
            local last = 0
            for _, o in ipairs(sqo and sqo._objects or {}) do
                local r = o._md.KV_site and rank[spriteName(o)]
                if r then
                    check(r >= last, tag .. " : " .. spriteName(o) .. " posé après un objet qu'il devrait précéder en " .. k)
                    last = r
                end
            end
            ordered = ordered + 1
        end
    end
    check(ordered > 20, tag .. " : cases à plusieurs objets (" .. ordered .. ")")
    -- la tuile appliances_misc_01_1 est réservée au générateur de Ray Generator : jamais posée par Knox Visitor
    for _, sq in pairs(proc.world.squares) do
        for _, o in ipairs(sq._objects) do
            check(spriteName(o) ~= "appliances_misc_01_1", tag .. " : tuile réservée à Ray Generator posée")
        end
    end
    -- le poste : baraque, grillage, véhicules (4 du site + 3 du poste), zombies (120 + 60)
    local walls, fence = 0, 0
    for _, o in ipairs(siteObjects(proc, plan)) do
        local nm = spriteName(o)
        if nm:find("^location_military_tent_01_") then walls = walls + 1 end
        if nm:find("^fencing_01_5") or nm:find("^fencing_01_6") then fence = fence + 1 end
    end
    check(walls == 20 and fence >= 60, tag .. " : le poste (baraque " .. walls .. " = 19 murs + pilier, grillage " .. fence .. ")")
    checkRoof(proc, plan, 25, tag)
    checkBuildings(proc, plan, tag)
    local vehicles = 0
    for _, v in ipairs(proc.vehicles or {}) do if v._md.KV_site then vehicles = vehicles + 1 end end
    local rbn = rbCount(plan)          -- 0.4.0 : le barrage de police (2 véhicules et 4 zombies, sauf raccord à l'étroit)
    check(vehicles == 8 + rbn.vehicles, tag .. " : 8 véhicules : 4 du site (ambulance comprise), 2 du poste, le convoi ; + " ..
        rbn.vehicles .. " du barrage (" .. vehicles .. ")")
    check(#proc.zombies == 180 + rbn.zombies, tag .. " : 120 + 60 zombies, + " .. rbn.zombies .. " du barrage (" .. #proc.zombies .. ")")
end

-- La caisse K-7 : contenu par type.
local function k7Has(c, ray, blade, core)
    return countType(c, "KnoxVisitor.VisitorRay") == ray and countType(c, "KnoxVisitor.VisitorBlade") == blade
        and countType(c, "KnoxVisitor.VisitorCore") == core
end

scenario("intégration 0.1.0 : site L entier, soucoupe A + D, camion avec la moitié B, poste, caisse K-7 (solo, serveur + 2 joueurs)", function()
    -- solo
    resetWorld()
    local solo = newProcess("solo", "solo L")
    forceSpot(solo, "D")
    solo:boot()
    local plan = planOf(solo)
    local p1 = newPlayer(solo, "solo", plan.x + 200, plan.y, 0, 0)
    solo.players = { p1 }
    loadPlan(solo, plan, 3)
    solo:advance(12)
    loadPlan(solo, plan, 3)                 -- recharger les mêmes cases ne reconstruit rien
    solo:advance(12)
    checkFullL(solo, plan, "solo")
    local d = siteOf(solo)
    p1._x, p1._y = d.k7.x + 0.5, d.k7.y + 2.5
    solo:advance(1)
    local k7 = k7Container(solo)
    check(k7Has(k7, 1, 1, 1), "solo : la caisse K-7 donne le Rayon, la Lame et le Coeur")
    local blade, core
    for _, it in ipairs(k7._items) do
        if it._fullType == "KnoxVisitor.VisitorBlade" then blade = it elseif it._fullType == "KnoxVisitor.VisitorCore" then core = it end
    end
    check(blade._md.KV_bladeCharge == 1 and not blade:isActivated() and core._md.fuel == 10, "solo : Lame pleine et éteinte, Coeur plein")
    solo:advance(30)
    check(k7Has(k7, 1, 1, 1), "solo : un de chaque, pas de second")
    noErrorLogged(solo, "solo")
    -- ordre de chargement inverse dans chaque dossier : même résultat (pas d'appel d'un fichier à l'autre au chargement)
    resetWorld()
    local rev = newProcess("solo", "solo L, ordre inverse")
    rev.reverse = true
    forceSpot(rev, "D")
    rev:boot()
    local prev = planOf(rev)
    loadPlan(rev, prev, 3)
    rev:advance(12)
    checkFullL(rev, prev, "ordre inverse")
    noErrorLogged(rev, "ordre inverse")
    -- aux 9 endroits et dans les 3 tailles (poste compris) : jamais la tuile du générateur de Ray Generator
    local P = solo.env.KnoxVisitor.Site.Plan
    for _, spot in ipairs(solo.env.KnoxVisitor.Site.SPOTS) do
        for _, size in ipairs({ "S", "M", "L" }) do
            local pl = P.build(spot.id, size, 0, { post = size == "L", postZombies = 0 })
            for _, op in pairs(pl.squares) do
                for _, o in ipairs(op.objs or {}) do
                    check(o.sprite ~= "appliances_misc_01_1", spot.id .. " " .. size .. " : tuile réservée à Ray Generator dans le plan")
                end
            end
        end
    end
    ok("intégration (solo) : site L entier, chaque case une fois ; cratère A + D ; camion du poste avec la moitié B ; " ..
        "poste ; K-7 = Rayon + Lame + Coeur ; même chose avec les fichiers chargés dans l'ordre inverse")

    -- serveur dédié + 2 joueurs
    resetWorld()
    local server = newProcess("server", "serveur L")
    SERVER = server
    forceSpot(server, "D")
    server:boot()
    local splan = planOf(server)
    local a = newProcess("client", "joueur A"); a.user = "alice"
    local b = newProcess("client", "joueur B"); b.user = "bob"
    CLIENTS = { a, b }
    a:boot(); b:boot()
    check(a.env.KnoxVisitor.Saucer == nil and a.env.KnoxVisitor.Props == nil and a.env.KnoxVisitor.Site.server == nil,
        "joueur : les fichiers de server/ s'arrêtent (soucoupe, props, site)")
    local sa = newPlayer(server, "alice", splan.x + 200, splan.y, 11)
    local sb = newPlayer(server, "bob", splan.x + 210, splan.y, 12)
    server.players = { sa, sb }
    a.players = { newPlayer(a, "alice", splan.x + 200, splan.y, 11) }
    b.players = { newPlayer(b, "bob", splan.x + 210, splan.y, 12) }
    loadPlan(a, splan, 3); loadPlan(b, splan, 3)
    a:advance(12); b:advance(12)
    loadPlan(server, splan, 3)
    server:advance(12)
    flush()
    checkFullL(server, splan, "serveur")
    for _, cl in ipairs({ a, b }) do
        local sSa, sPr = pieces(server, "KV_saucer"), pieces(server, "KV_prop")
        local cSa, tw1 = pieces(cl, "KV_saucer")
        local cPr, tw2 = pieces(cl, "KV_prop")
        check(#cSa == #sSa and #cPr == #sPr and tw1 == 0 and tw2 == 0,
            cl.name .. " : voit la soucoupe et le camion du serveur (" .. #cSa .. "/" .. #sSa .. ", " .. #cPr .. "/" .. #sPr .. ")")
        for _, o in ipairs(cPr) do check(o._spriteModel and o._spriteModel:find("^KnoxVisitor%.TruckV1"), cl.name .. " : modèle du camion reçu") end
        for _, o in ipairs(cSa) do check(o._spriteModel and o._spriteModel:find("^KnoxVisitor%.Saucer[AD]_"), cl.name .. " : modèle de la soucoupe reçu") end
        check(#cl.zombies == 180 + rbCount(splan).zombies, cl.name .. " : les zombies du serveur (" .. #cl.zombies .. ")")
        local seen, why = clientSeesHitched(cl)
        check(seen, cl.name .. " : voit le convoi attelé du serveur (" .. why .. ")")
        for _, op in pairs(splan.squares) do
            local sq = sqAt(cl, op.x, op.y)
            check(sq and not sq._md.KV_sq, cl.name .. " : le joueur ne construit rien lui-même")
        end
        checkRoof(cl, splan, 25, cl.name .. " (connecté)")
        checkBuildings(cl, splan, cl.name .. " (connecté)")
        for _, sq in pairs(cl.world.squares) do check(not sq._md.KV_bld, cl.name .. " : le joueur ne pose rien du mirador") end
    end
    -- un joueur qui arrive plus tard : le serveur lui envoie les morceaux de carte (tous les niveaux, objets, fondus,
    -- ModData), comme le jeu ; il voit le même toit
    local late = newProcess("client", "joueur C (arrivé plus tard)"); late.user = "carol"
    table.insert(CLIENTS, late)
    late:boot()
    for k, ssq in pairs(server.world.squares) do
        local csq = newSquare(late, ssq._x, ssq._y, ssq._z)
        csq._outside, csq._md = ssq._outside, deepcopy(ssq._md)
        for _, o in ipairs(ssq._objects) do
            local c = newObject(late, csq, spriteName(o))
            c._id, c._md, c._anims, c._floor, c._spriteModel = o._id, deepcopy(o._md), deepcopy(o._anims), o._floor, o._spriteModel
            table.insert(csq._objects, c)
        end
        late.world.squares[k] = csq
    end
    flush()
    checkRoof(late, splan, 25, "joueur arrivé plus tard")
    checkBuildings(late, splan, "joueur arrivé plus tard")
    local sd = siteOf(server)
    sa._x, sa._y = sd.k7.x + 0.5, sd.k7.y + 2.5
    server:advance(1); flush()
    local sk7, ak7, bk7 = k7Container(server), k7Container(a), k7Container(b)
    -- revue I-3 : le Rayon et la Lame d'alice dans son inventaire (et chez son jeu) ; le Coeur dans la caisse, vu par tous
    check(k7Has(sk7, 0, 0, 1) and k7Has(ak7, 0, 0, 1) and k7Has(bk7, 0, 0, 1) and k7Has(sa._inv, 1, 1, 0)
        and k7Has(a.players[1]._inv, 1, 1, 0) and k7Has(b.players[1]._inv, 0, 0, 0),
        "serveur : alice arrive, son Rayon et sa Lame dans son inventaire, le Coeur dans la caisse, vu par les deux joueurs")
    -- bob arrive : un Rayon et une Lame pour lui, pas de second Coeur
    sb._x, sb._y = sd.k7.x - 1.5, sd.k7.y + 0.5
    server:advance(2); flush()
    check(k7Has(sk7, 0, 0, 1) and k7Has(sb._inv, 1, 1, 0) and k7Has(b.players[1]._inv, 1, 1, 0) and k7Has(sa._inv, 1, 1, 0),
        "serveur : bob reçoit son Rayon et sa Lame, le Coeur reste unique")
    check(sd.given["user:alice"] and sd.given["user:bob"] and sd.givenBlade["user:alice"] and sd.givenBlade["user:bob"]
        and sd.givenCore.world and not sd.givenCore["user:bob"], "listes par compte (Rayon, Lame), Coeur par monde")
    noErrorLogged(server, "serveur")
    noErrorLogged(a, "joueur A")
    ok("intégration (serveur + 2 joueurs) : le serveur seul construit ; les joueurs reçoivent soucoupe A + D, camion et " ..
        "moitié B avec leurs modèles ; un Rayon et une Lame par compte, un seul Coeur")
    ok("toit de la baraque (0.1.2) en multijoueur : posé par le serveur à z = 1 et envoyé (fondus de suie compris) ; vu par " ..
        "les deux joueurs connectés et par un joueur arrivé après la construction")
end)

scenario("intégration 0.1.0 : infobulles Rayon + Lame enchaînées une fois, menu [KV debug] unique, rechargement", function()
    resetWorld()
    local solo = newProcess("solo", "solo")
    solo:boot()
    local env = solo.env
    local p1 = newPlayer(solo, "solo", 0, 0, 0, 0)
    solo.players = { p1 }
    local gun = makeItem(solo, "KnoxVisitor.VisitorRay")
    env.KnoxVisitor.Ray.prepareNew(gun, solo.hours)
    local blade = makeItem(solo, "KnoxVisitor.VisitorBlade")
    env.KnoxVisitor.Blade.prepareNew(blade, solo.hours)
    local plain = makeItem(solo, "KnoxVisitor.VisitorRayCharge")
    local function show(item)
        local tip = TooltipC.make({ _h = 0, _rows = {} })
        local ui = { item = item, tooltip = tip }
        env.ISToolTipInv.render(ui)
        check(ui.item == item and env.KnoxVisitor.tooltipRelay == nil, "objet remis, relais effacé après le dessin")
        return tip
    end
    local function labels(t)
        local out = {}
        for _, r in ipairs(t._rows) do table.insert(out, r.label) end
        return table.concat(out, ",")
    end
    local function checkAll(tag)
        local tr, tb, tp = show(gun), show(blade), show(plain)
        check(labels(tr) == "Tooltip_KV_RayCharges,Tooltip_KV_RayFull" and tr._gameLines == 2, tag .. " : rayon, ses 2 lignes une fois (" .. labels(tr) .. ")")
        check(labels(tb) == "Tooltip_KV_BladeCharge,Tooltip_KV_BladeFull" and tb._gameLines == 2, tag .. " : lame, ses 2 lignes une fois (" .. labels(tb) .. ")")
        check(#tp._rows == 0 and tp._gameLines == 2, tag .. " : autre objet, infobulle du jeu seulement")
    end
    checkAll("chargement")
    check(env.ISToolTipInv.KV_rayTooltip and env.ISToolTipInv.KV_bladeTooltip, "les deux enveloppes posées")
    local render = env.ISToolTipInv.render
    local activate = env.ISInventoryPaneContextMenu.onActivateItem
    -- rechargement des fichiers (debug) : pas de seconde enveloppe
    for _, k in ipairs({ "client/KnoxVisitor/KV_RayTooltip.lua", "client/KnoxVisitor/KV_BladeClient.lua", "client/KnoxVisitor/KV_DebugMenu.lua",
                         "client/KnoxVisitor/KV_SaucerClient.lua", "client/KnoxVisitor/KV_ConvoyClient.lua" }) do
        solo.loaded[k] = nil
        solo:loadFile(k)
    end
    check(env.ISToolTipInv.render == render and env.ISInventoryPaneContextMenu.onActivateItem == activate,
        "rechargement : ISToolTipInv.render et onActivateItem pas enveloppés deux fois")
    checkAll("rechargé")
    -- menu de debug : un seul « [KV debug] » (sous-menus Saucer et Visitor's Core), -debug ou administrateur
    local function fill(proc)
        local menu = newMenu()
        proc:fire("OnFillWorldObjectContextMenu", 0, menu, {}, false)
        return menu
    end
    check(#fill(solo)._options == 0, "sans -debug ni administrateur : pas de menu de debug")
    solo.debug = true
    local m = fill(solo)
    check(#m._options == 1 and m._options[1].name == "[KV debug]" and m._options[1].subMenu, "-debug : un seul menu [KV debug]")
    local sub = m._options[1].subMenu._options
    check(#sub == 3 and sub[1].name == "Saucer" and sub[2].name == "Convoy" and sub[3].name == "Visitor's Core"
        and sub[1].subMenu and sub[2].subMenu and sub[3].subMenu, "[KV debug] > Saucer, Convoy, Visitor's Core")
    check(#sub[1].subMenu._options == 12 and #sub[2].subMenu._options == 7 and #sub[3].subMenu._options == 2,
        "options de la soucoupe (12), du convoi (7 : 4 sens, tracteur seul, remorque seule, s'asseoir au volant ; 0.4.0 : plus de remorques d'essai) et du Coeur (2)")
    -- multijoueur : un administrateur (sans -debug) demande, le serveur vérifie et agit
    resetWorld()
    local server = newProcess("server", "serveur")
    SERVER = server
    server:boot()
    server.debug = true
    local c = newProcess("client", "admin"); c.user = "root"; c.admin = true
    CLIENTS = { c }
    c:boot()
    loadArea(server, 100, 100, 20); loadArea(c, 100, 100, 20)
    local root = newPlayer(server, "root", 100, 100, 7)
    root._caps = { AddItem = true, UseBrushToolManager = true }      -- droits d'administrateur (rôle du serveur)
    local srvBob = newPlayer(server, "bob", 102, 100, 8)              -- joueur ordinaire, sur le même serveur -debug
    server.players = { root, srvBob }
    c.players = { newPlayer(c, "root", 100, 100, 7) }
    -- revue M-5 : serveur lancé avec -debug, joueur ordinaire (client modifié) : le serveur refuse tout
    local bobC = newProcess("client", "bob"); bobC.user = "bob"; bobC.debug = true
    table.insert(CLIENTS, bobC)
    bobC:boot()
    loadArea(bobC, 100, 100, 20)
    bobC.players = { newPlayer(bobC, "bob", 102, 100, 8) }
    bobC.env.sendClientCommand(bobC.players[1], "KnoxVisitor", "coreDebug", { action = "spawn" })
    bobC.env.sendClientCommand(bobC.players[1], "KnoxVisitor", "saucerDebug", { action = "crater", x = 102, y = 100, rot = 0 })
    flush()
    check(#srvBob._inv._items == 0 and #pieces(server, "KV_saucer") == 0 and logged(server, "debug command refused for bob"),
        "serveur -debug : un joueur sans droit n'a ni Coeur ni soucoupe (" .. #srvBob._inv._items .. ")")
    local cm = fill(c)
    check(#cm._options == 1, "administrateur : le menu [KV debug]")
    local crater
    for _, o in ipairs(cm._options[1].subMenu._options[1].subMenu._options) do if o.name:find("crater") then crater = o end end
    crater.onSelect(crater.target, table.unpack(crater.params))
    flush()
    local sp = pieces(server, "KV_saucer")
    local cp = pieces(c, "KV_saucer")
    local KVs = server.env.KnoxVisitor
    check(#sp == #KVs.SaucerData.groups.A + #KVs.SaucerData.groups.D and #cp == #sp, "cratère de debug posé par le serveur, vu par le joueur (" .. #sp .. ")")
    check(#c.players[1]._said == 1, "réponse du serveur dite par le personnage")
    ok("intégration : infobulles du Rayon et de la Lame enchaînées, une série de lignes chacune, rien en double après " ..
        "un rechargement ; un seul menu [KV debug] (Saucer, Convoy, Visitor's Core) pour -debug ou administrateur")
end)

scenario("arrêt brutal (revue I-1) : l'endroit vient du monde (graine, sinon nom de la sauvegarde), jamais d'un nouveau tirage", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    local solo = newProcess("solo", "graine Knox-1993")
    solo.worldSeed = "Knox-1993"
    solo:boot()
    local d = siteOf(solo)
    local first = d.spot
    check(first and logged(solo, "(from seed)"), "endroit calculé depuis la graine du monde")
    local plan = planOf(solo)
    loadPlan(solo, plan)
    solo.players = { newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0) }
    solo:advance(10)
    check(d.started and d.k7, "site construit, caisse K-7 posée")
    local nObj = #siteObjects(solo, plan)
    local function k7Crates(proc)
        local n = 0
        for _, sq in pairs(proc.world.squares) do
            for _, o in ipairs(sq._objects) do if o._md.KV_K7 then n = n + 1 end end
        end
        return n
    end
    -- arrêt brutal : le ModData global n'a jamais été enregistré (vide), la carte si ; un autre hasard à chaque démarrage
    for round = 1, 4 do
        local q = newProcess("solo", "après plantage " .. round)
        q.worldSeed = "Knox-1993"
        q.seed = 1000 + 7919 * round
        q.world, q.vehicles = solo.world, solo.vehicles
        for _, sq in pairs(q.world.squares) do sq._proc = q end
        q:boot()
        check(siteOf(q).spot == first, "plantage " .. round .. " : même endroit (" .. tostring(siteOf(q).spot) .. "/" .. first .. ")")
        q.players = { newPlayer(q, "solo", plan.x, plan.y - 30, 0, 0) }
        q:advance(12)
        check(siteOf(q).started and #siteObjects(q, planOf(q)) == nObj and #q.zombies == 0 and k7Crates(q) == 1,
            "plantage " .. round .. " : site reconnu, rien de construit ailleurs ni en double, une seule caisse K-7")
    end
    -- d'un monde à l'autre : la graine change l'endroit (au moins 6 des 9 endroits sur 40 graines)
    local seen, nSeen = {}, 0
    for i = 1, 40 do
        local w = newProcess("solo", "graine " .. i)
        w.worldSeed = "monde-" .. i
        w:boot()
        local sp = siteOf(w).spot
        if not seen[sp] then seen[sp] = true; nSeen = nSeen + 1 end
    end
    check(nSeen >= 6, "la graine fait varier l'endroit (" .. nSeen .. " endroits sur 40 mondes)")
    -- sans graine : le nom de la sauvegarde, toujours le même pour une sauvegarde donnée
    local function spotFor(seedStr, saveName, rrgSpot)
        local w = newProcess("solo", "sans graine")
        w.worldSeed, w.saveName = seedStr, saveName
        if rrgSpot then w.moddata.RetroRayGun_Site = { built = true, spot = rrgSpot } end
        w:boot()
        return siteOf(w).spot, w
    end
    local s1, w1 = spotFor("", "Sauvegarde-A")
    local s2 = spotFor("", "Sauvegarde-A")
    check(s1 and s1 == s2 and logged(w1, "(from save)"), "sans graine : le nom de la sauvegarde décide, toujours pareil")
    local variety = {}
    for i = 1, 12 do variety[spotFor("", "save-" .. i)] = true end
    local nv = 0
    for _ in pairs(variety) do nv = nv + 1 end
    check(nv >= 3, "le nom de la sauvegarde fait varier l'endroit (" .. nv .. ")")
    local s3, w3 = spotFor("", "")
    check(s3 and logged(w3, "(from random)"), "ni graine ni nom : tirage au hasard en dernier recours")
    -- le site de Retro Ray Gun 0.3.0 est évité, et le résultat reste le même à chaque démarrage
    local avoided = spotFor("Knox-1993", "x", first)
    local avoided2 = spotFor("Knox-1993", "y", first)
    check(avoided ~= first and avoided == avoided2, "endroit de Retro Ray Gun évité, résultat stable (" .. tostring(avoided) .. ")")
    ok("arrêt brutal : l'endroit est calculé depuis la graine du monde (ou le nom de la sauvegarde) ; après 4 plantages " ..
        "sans ModData global, même endroit, rien de reconstruit ; " .. nSeen .. " endroits sur 40 graines")
end)

scenario("mods de carte (0.2.0) : un endroit où un mod de carte a mis des bâtiments est écarté, la carte vanilla ne change rien", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    local SiteM = nil
    local function boot(rooms, opts)
        local w = newProcess("solo", "carte")
        w.worldSeed = "Knox-1993"
        w.mapRooms = rooms
        for k, v in pairs(opts or {}) do w[k] = v end
        w:boot()
        SiteM = SiteM or w.env.KnoxVisitor.Site
        return w, siteOf(w) and siteOf(w).spot
    end
    local function spotXY(id)
        local sp = SiteM.spotById(id)
        return sp.x, sp.y
    end
    -- carte vanilla : aucune pièce près des 9 endroits (dev/cartes/verif_endroits.py) : même endroit qu'avant
    local w0, first = boot({})
    check(first and not logged(w0, "skipped") and (w0.roomQueries or 0) >= 1, "vanilla : endroit tiré, rien d'écarté, carte lue")
    local R = SiteM.FREE_ROOM_R
    check(R == 60, "rayon du contrôle : 60 cases (" .. tostring(R) .. ")")
    -- un mod de carte met une ville sur cet endroit : un autre endroit, le même à chaque démarrage
    local fx, fy = spotXY(first)
    local town = { { x = fx + 12, y = fy - 20 }, { x = fx - 3, y = fy + 5 } }
    local w1, s1 = boot(town)
    local _, s1b = boot(town)
    check(s1 and s1 ~= first and s1 == s1b and logged(w1, "spot " .. first .. " skipped (map mod?): 2 building room(s)"),
        "ville d'un mod sur l'endroit : écarté, autre endroit stable (" .. tostring(s1) .. ")")
    local sx, sy = spotXY(s1)
    check(math.abs(sx - fx) > R or math.abs(sy - fy) > R, "l'endroit pris est loin de la ville")
    -- bord du carré : une pièce à 60 cases écarte, à 61 non (carré centre ± R)
    local _, sEdge = boot({ { x = fx + R, y = fy - R } })
    local _, sOut = boot({ { x = fx + R + 1, y = fy } })
    local _, sOut2 = boot({ { x = fx, y = fy - R - 1 } })
    check(sEdge ~= first and sOut == first and sOut2 == first, "pièce à 60 cases : écarté ; à 61 : gardé")
    -- tous les endroits pris par des mods : on garde le choix normal (mieux qu'aucun site)
    local all = {}
    for _, sp in ipairs(SiteM.SPOTS) do table.insert(all, { x = sp.x, y = sp.y }) end
    local wAll, sAll = boot(all)
    check(sAll == first and logged(wAll, "every spot looks taken by a map mod"), "tout est pris : choix normal gardé")
    -- la carte ne se lit pas : rien n'est écarté
    local _, sErr = boot(town, { metaGridError = true })
    check(sErr == first, "grille illisible : choix normal")
    -- l'événement OnLoadedMapZones ne vient pas : rien de choisi trop tôt, rattrapé à la première minute de jeu
    local wLate = boot(town, { noMapZonesEvent = true })
    local early = wLate.env.KnoxVisitor.Site.server.info()      -- un joueur lit le rapport avant la fin du chargement
    check(early == nil and (siteOf(wLate) == nil or siteOf(wLate).spot == nil), "pas d'endroit avant que la carte soit lue")
    wLate:advance(1)
    check(siteOf(wLate).spot == s1, "première minute : endroit choisi, la ville écartée (" .. tostring(siteOf(wLate).spot) .. ")")
    -- l'endroit noté ne change plus, même si un mod de carte arrive ensuite sur la sauvegarde
    local wKeep = newProcess("solo", "mod ajouté plus tard")
    wKeep.worldSeed = "Knox-1993"
    wKeep.moddata = deepcopy(w0.moddata)
    wKeep.mapRooms = town
    wKeep:boot()
    check(siteOf(wKeep).spot == first, "endroit déjà noté : gardé")
    -- multijoueur : seul le serveur tire, avec la carte du serveur
    local srv = newProcess("server", "serveur")
    srv.worldSeed = "Knox-1993"
    srv.mapRooms = town
    srv:boot()
    local cli = newProcess("client", "joueur")
    cli.mapRooms = {}
    cli:boot()
    check(siteOf(srv).spot == s1 and (siteOf(cli) == nil or siteOf(cli).spot == nil), "serveur : même écart ; joueur : ne tire rien")
    ok("mods de carte : endroit avec des bâtiments à moins de 60 cases écarté (" .. first .. " -> " .. s1 ..
        "), stable ; bord exact ; tout pris = choix normal ; grille illisible ; choix après le chargement de la carte, " ..
        "rattrapé à la première minute ; endroit déjà noté gardé ; serveur seul")
end)

scenario("caisse K-7 (revue I-2) : « déjà donné » noté aussi dans la caisse, retrouvé après un arrêt brutal", function()
    local RAY, BLADE, CORE = "KnoxVisitor.VisitorRay", "KnoxVisitor.VisitorBlade", "KnoxVisitor.VisitorCore"
    -- solo : le joueur prend tout, pose le Coeur chez lui (plus d'objet d'inventaire), range le Rayon et la Lame dans un
    -- coffre de sa base ; le jeu plante : le ModData global revient à l'état d'avant la remise
    resetWorld()
    SANDBOX.SiteSize = 1
    local solo = newProcess("solo", "solo"); forceSpot(solo, "E"); solo:boot()
    local plan = planOf(solo)
    loadPlan(solo, plan)
    local p = newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0)
    solo.players = { p }
    solo:advance(10)
    local before = deepcopy(solo.moddata)          -- dernière sauvegarde : caisse posée, rien de donné
    local d = siteOf(solo)
    p._x, p._y = d.k7.x + 2.5, d.k7.y + 0.5
    solo:advance(1)
    local k7 = k7Container(solo)
    check(k7Has(k7, 1, 1, 1), "la caisse reçoit le Rayon, la Lame et le Coeur")
    local crate = k7._owner
    local box = crate._md.KV_given
    check(type(box) == "table" and box.given.world and box.givenBlade.world and box.givenCore.world,
        "« déjà donné » écrit dans le ModData de la caisse (Rayon, Lame, Coeur)")
    check((solo.modDataSent or 0) >= 1, "solo : caisse marquée pour un enregistrement anticipé (transmitModData -> flagForHotSave)")
    local chest = newContainer(solo, "crate", nil)
    for i = #k7._items, 1, -1 do
        local it = k7._items[i]
        if it._fullType == RAY or it._fullType == BLADE then chest:AddItem(it)
        elseif it._fullType == CORE then k7:DoRemoveItem(it) end      -- posé chez lui : devenu un générateur
    end
    local q = newProcess("solo", "après plantage")
    q.moddata, q.world, q.vehicles = deepcopy(before), solo.world, solo.vehicles
    for _, sq in pairs(q.world.squares) do sq._proc = q end
    q:boot()
    check(not (siteOf(q).given or {}).world and not (siteOf(q).givenCore or {}).world, "ModData global d'avant la remise")
    q.players = { newPlayer(q, "solo", d.k7.x + 1.5, d.k7.y + 0.5, 0, 0) }
    q:advance(5)
    check(k7Has(k7Container(q), 0, 0, 0) and k7Has(q.players[1]._inv, 0, 0, 0), "rien de redonné : ni Rayon, ni Lame, ni Coeur")
    check(siteOf(q).given.world and siteOf(q).givenBlade.world and siteOf(q).givenCore.world,
        "les listes du ModData global reprises de la caisse")
    -- l'inverse : la caisse a perdu sa note (ancienne sauvegarde), le ModData global la lui redonne
    crate._md.KV_given = nil
    q:advance(1)
    check(k7Has(k7Container(q), 0, 0, 0) and crate._md.KV_given and crate._md.KV_given.givenCore.world,
        "la caisse reprend les listes du ModData global")
    ok("solo : « déjà donné » dans la caisse K-7 et dans le ModData global ; après un arrêt brutal (Coeur posé, armes " ..
        "rangées ailleurs), rien de redonné")

    -- serveur : alice a reçu les siens puis les a rangés ; le serveur plante ; alice revient, bob arrive pour la 1re fois
    resetWorld()
    SANDBOX.SiteSize = 1
    local server = newProcess("server", "serveur")
    SERVER = server
    forceSpot(server, "H")
    server:boot()
    local splan = planOf(server)
    local a = newProcess("client", "joueur A"); a.user = "alice"
    CLIENTS = { a }
    a:boot()
    loadPlan(server, splan); loadPlan(a, splan)
    local sa = newPlayer(server, "alice", splan.x, splan.y - 25, 11)
    server.players = { sa }
    a.players = { newPlayer(a, "alice", splan.x, splan.y - 25, 11) }
    server:advance(10); flush()
    local sbefore = deepcopy(server.moddata)
    local sd = siteOf(server)
    sa._x, sa._y = sd.k7.x + 0.5, sd.k7.y + 2.5
    server:advance(1); flush()
    check(k7Has(sa._inv, 1, 1, 0) and k7Has(k7Container(server), 0, 0, 1), "alice : Rayon et Lame dans son inventaire")
    local scrate = k7Container(server)._owner
    check(scrate._md.KV_given.given["user:alice"] and scrate._md.KV_given.givenBlade["user:alice"], "caisse : alice notée")
    check(k7Container(a)._owner._md.KV_given and k7Container(a)._owner._md.KV_given.given["user:alice"],
        "le ModData de la caisse est renvoyé aux joueurs (transmitModData)")
    for i = #sa._inv._items, 1, -1 do sa._inv:DoRemoveItem(sa._inv._items[i]) end   -- rangés dans un coffre de sa base
    local server2 = newProcess("server", "serveur redémarré")
    server2.moddata, server2.world, server2.vehicles = deepcopy(sbefore), server.world, server.vehicles
    for _, sq in pairs(server.world.squares) do sq._proc = server2 end
    SERVER = server2
    server2:boot()
    local s2a = newPlayer(server2, "alice", sd.k7.x + 0.5, sd.k7.y + 1.5, 11)
    local s2b = newPlayer(server2, "bob", sd.k7.x - 1.5, sd.k7.y + 0.5, 12)
    server2.players = { s2a, s2b }
    server2:advance(3); flush()
    check(k7Has(s2a._inv, 0, 0, 0), "après le plantage du serveur, alice n'en reçoit pas d'autres")
    check(k7Has(s2b._inv, 1, 1, 0) and k7Has(k7Container(server2), 0, 0, 1), "bob reçoit les siens ; le Coeur reste unique")
    ok("serveur : « déjà donné » par compte retrouvé dans la caisse après un plantage ; renvoyé aux joueurs")
end)

scenario("jour en temps réel (0.7.3) : une minute de jeu dure 60 s, le site et la caisse K-7 n'attendent pas la suivante", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    local solo = newProcess("solo", "temps réel"); forceSpot(solo, "E"); solo:boot()
    solo.env.getTimestampMs = function() return (solo.tick or 0) * 100 end   -- l'horloge du banc, à l'arrêt ailleurs
    local plan = planOf(solo)
    loadPlan(solo, plan)
    local p = newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0)
    solo.players = { p }
    local function seconds(n)     -- des images sans qu'une minute de jeu passe (10 ticks par seconde réelle)
        for _ = 1, n * 10 do
            for _, z in ipairs(solo.zombies or {}) do z._shown = true end
            solo.tick = (solo.tick or 0) + 1
            solo:fire("OnTick")
        end
    end
    seconds(30)
    local d = siteOf(solo)
    check(d.k7 ~= nil and #(solo.vehicles or {}) > 0, "site : caisse K-7 et véhicules posés en 30 s, sans une minute de jeu")
    p._x, p._y = d.k7.x + 2.5, d.k7.y + 0.5
    seconds(3)
    seconds(2)
    check(k7Has(k7Container(solo), 1, 1, 1), "caisse K-7 : le Rayon, la Lame et le Coeur en 5 s sur place")
    -- jour ordinaire : le rythme reste celui des minutes de jeu
    local n, add = 0, solo.env.KnoxVisitor.everyMinute
    add(function() n = n + 1 end)
    solo:advance(20)
    check(n == 20, "jour ordinaire : une fois par minute de jeu, rien de plus (" .. n .. ")")
    -- horloge de l'ordinateur reculée d'une heure : pas de passage à chaque image, et le rythme repart
    solo.tick = solo.tick - 36000
    n = 0
    seconds(9)
    check(n == 2, "horloge reculée : le rythme reprend aussitôt (" .. n .. " en 9 s)")
    ok("jour en temps réel : site posé et caisse K-7 donnée au rythme d'un jour ordinaire ; jour ordinaire inchangé")
end)

scenario("caisse K-7 (revue M-7) : toutes ses cases prises par un joueur : nouvel essai toutes les 10 minutes", function()
    resetWorld()
    SANDBOX.SiteSize = 1
    local solo = newProcess("solo", "K-7 bloquée"); forceSpot(solo, "C"); solo:boot()
    local plan = planOf(solo)
    local unit
    for _, u in ipairs(plan.units) do if u.kind == "k7" then unit = u end end
    local blockers = {}
    for _, k in ipairs(unit.keys) do
        local op = plan.squares[k]
        loadRect(solo, op.x, op.y, op.x, op.y)
        table.insert(blockers, playerBuilt(solo, op.x, op.y))
    end
    loadPlan(solo, plan)
    solo.players = { newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0) }
    local srv, done = solo.env.KnoxVisitor.Site.server, 0
    local run0 = srv.runUnit
    srv.runUnit = function(p, u, data) if u.id == unit.id then done = done + 1 end return run0(p, u, data) end
    solo:advance(10)
    local d = siteOf(solo)
    local function tries() return done end
    check(d.started and not d.k7 and not d.units.k7 and tries() == 1, "toutes les cases prises : pas de caisse, un essai (" .. tries() .. ")")
    -- 0.7.3 : une seule ligne dans le journal, combien que dure l'attente
    solo:advance(30)
    local lines = 0
    for _, l in ipairs(solo.logs) do if l:find("no free square for the K-7 crate yet", 1, true) then lines = lines + 1 end end
    check(tries() == 4 and lines == 1, "30 minutes plus tard : " .. tries() .. " essais (4 attendus), " .. lines .. " ligne au journal (1 attendue)")
    -- le joueur enlève ce qu'il avait posé sur une case
    local b = blockers[2]
    for i, o in ipairs(b._sq._objects) do if o == b then table.remove(b._sq._objects, i) break end end
    solo:advance(10)
    check(d.k7 and d.units.k7 and d.k7.x == b._sq._x and d.k7.y == b._sq._y and tries() <= 5,
        "nouvel essai 10 minutes plus tard : la caisse posée sur la case libérée (" .. tries() .. " essais)")
    solo.players[1]._x, solo.players[1]._y = d.k7.x + 2.5, d.k7.y + 0.5
    solo:advance(1)
    check(k7Has(k7Container(solo), 1, 1, 1), "puis le Rayon, la Lame et le Coeur")
    solo:advance(30)
    check(tries() <= 5, "plus d'essai une fois posée")
    ok("caisse K-7 sans case libre : réessayée toutes les 10 minutes, posée dès qu'une case se libère")
end)

-- 0.7.2 : la place du convoi occupée par la voiture d'un joueur (mod ajouté à une partie en cours).
scenario("convoi (0.7.2) : un véhicule intact sur sa place : nouvel essai toutes les 10 minutes, jamais sur un joueur", function()
    resetWorld()
    local solo = newProcess("solo", "convoi bloqué"); forceSpot(solo, "G"); solo:boot()
    local plan = planOf(solo)
    local unit
    for _, u in ipairs(plan.units) do if u.kind == "convoy" then unit = u end end
    local op = plan.squares[unit.keys[math.floor(#unit.keys / 2) + 1]]
    local car = { _script = "Base.CarNormal", _md = {}, _id = newId(), _x0 = op.x, _x1 = op.x, _y0 = op.y, _y1 = op.y }
    function car.getModData(self) return self._md end
    function car.getScriptName(self) return self._script end
    function car.permanentlyRemove() error("le mod a enlevé la voiture d'un joueur") end
    solo.vehicles = { car }
    solo.players = { newPlayer(solo, "solo", unit.fx + 200, unit.fy, 0, 0) }
    loadPlan(solo, plan)
    solo:advance(12)
    local d = siteOf(solo)
    local function convoys()
        local n = 0
        for _, v in ipairs(solo.vehicles) do if v._script:find("KV_Army", 1, true) then n = n + 1 end end
        return n
    end
    local function tries()
        local n = 0
        for _, l in ipairs(solo.logs) do if l:find("convoy: a vehicle is already there", 1, true) then n = n + 1 end end
        return n
    end
    check(convoys() == 0 and not d.units.convoy and tries() >= 1 and tries() <= 2, "place prise : pas de convoi, pas clos (" .. tries() .. " essais)")
    solo:advance(30)
    check(tries() <= 5 and convoys() == 0, "un essai toutes les 10 minutes (" .. tries() .. ")")
    -- le joueur sort sa voiture : pas de convoi tant qu'il est là, puis le convoi
    for i = #solo.vehicles, 1, -1 do if solo.vehicles[i] == car then table.remove(solo.vehicles, i) end end
    solo.players[1]._x, solo.players[1]._y = unit.fx + 6, unit.fy + 6
    solo:advance(25)
    check(convoys() == 0 and not d.units.convoy, "place libre, le joueur dessus : on attend")
    solo.players[1]._x = unit.fx + 60
    solo:advance(12)
    check(convoys() == 2 and d.units.convoy, "le joueur parti : le convoi arrive (" .. convoys() .. ")")
    local n = tries()
    solo:advance(25)
    check(convoys() == 2 and tries() == n, "posé une fois")
    ok("convoi : place prise par la voiture d'un joueur, réessayé toutes les 10 minutes, posé une fois libre et sans joueur à 25 cases")
end)

scenario("véhicule du site (0.7.2) : jamais posé sur un joueur ; posé une fois la place libre", function()
    resetWorld()
    local solo = newProcess("solo", "dessus"); forceSpot(solo, "C"); solo:boot()
    local plan, unit = planOf(solo), nil
    for _, u in ipairs(plan.units) do if u.kind == "vehicle" and not u.rb and not unit then unit = u end end
    local pl = newPlayer(solo, "solo", unit.x + 0.5, unit.y + 0.5, 0, 0)
    solo.players = { pl }
    loadPlan(solo, plan)
    local function near() local n = 0 for _, v in ipairs(solo.vehicles) do if math.abs(v._x - pl._x) < 3 and math.abs(v._y - pl._y) < 3 then n = n + 1 end end return n end
    solo:advance(25)
    local d = siteOf(solo)
    check(near() == 0 and not d.units[unit.id], "un véhicule du site posé sur un joueur (" .. unit.id .. ")")
    check(#solo.vehicles == 9, "les autres véhicules n'attendent pas (" .. #solo.vehicles .. ")")
    pl._x = pl._x + 40; solo:advance(12)
    check(#solo.vehicles == 10 and d.units[unit.id], "le joueur parti : véhicule jamais posé (" .. #solo.vehicles .. ")")
    solo:advance(25)
    check(#solo.vehicles == 10, "posé une seule fois")
    ok("le véhicule attend que le joueur s'écarte, les autres sont posés")
end)

scenario("véhicule du site (0.7.2) : le joueur bâtit sur la place pendant l'attente ; jamais posé dessus", function()
    resetWorld()
    local solo = newProcess("solo", "dessus"); forceSpot(solo, "C"); solo:boot()
    local plan, unit = planOf(solo), nil
    for _, u in ipairs(plan.units) do if u.kind == "vehicle" and not u.rb and not unit then unit = u end end
    local pl = newPlayer(solo, "solo", unit.x + 0.5, unit.y + 0.5, 0, 0)
    solo.players = { pl }
    loadPlan(solo, plan)
    solo:advance(25)
    local d = siteOf(solo)
    check(not d.units[unit.id] and #solo.vehicles == 9, "le véhicule attend, le joueur est là")
    local op = plan.squares[unit.keys[1]]
    local wall = playerBuilt(solo, op.x, op.y)
    pl._x = pl._x + 40; solo:advance(25)
    check(not d.units[unit.id] and #solo.vehicles == 9, "véhicule posé sur la construction d'un joueur (" .. #solo.vehicles .. ")")
    local sq = solo.env.getCell():getGridSquare(op.x, op.y, 0)
    for i = #sq._objects, 1, -1 do if sq._objects[i] == wall then table.remove(sq._objects, i) end end
    solo:advance(12)
    check(d.units[unit.id] and #solo.vehicles == 10, "construction enlevée : véhicule jamais posé (" .. #solo.vehicles .. ")")
    ok("place bâtie pendant l'attente : le véhicule attend, puis arrive une fois la place libre")
end)

scenario("option « Site du crash » coupée à la création du monde, rallumée en pleine partie (0.7.2) : le site se construit", function()
    resetWorld()
    SANDBOX.SiteEnabled = false
    local solo = newProcess("solo", "rallumee"); solo:boot()
    solo:advance(25)
    check(siteOf(solo).spot == nil, "coupée : un endroit choisi quand même")
    SANDBOX.SiteEnabled = true
    solo:advance(11)
    local d = siteOf(solo)
    check(d.spot ~= nil, "rallumée : aucun endroit choisi")
    local plan = d.spot and planOf(solo)
    if plan then
        solo.players = { newPlayer(solo, "solo", plan.x, plan.y - 30, 0, 0) }
        loadPlan(solo, plan); solo:advance(25)
        check(d.started and #solo.vehicles == 10, "rallumée : le site ne se construit pas (" .. #solo.vehicles .. " véhicules)")
    end
    SANDBOX.SiteEnabled = nil
    ok("endroit choisi dans les 10 minutes de jeu, site construit")
end)

-- 0.7.2 : vu en jeu le 27/12/2026 (serveur dédié tué net) : les véhicules d'avant le plantage reviennent sur les nouveaux
scenario("véhicules revenus d'avant un plantage (0.7.2) : le double sans marque retiré, jamais un véhicule occupé ou ailleurs", function()
    resetWorld()
    local solo = newProcess("solo", "revenants"); forceSpot(solo, "C"); solo:boot()
    local plan = planOf(solo)
    local pl = newPlayer(solo, "solo", plan.x, plan.y - 20, 0, 0)
    solo.players = { pl }
    loadPlan(solo, plan)
    solo:advance(12)
    local d, real = siteOf(solo), {}
    for _, v in ipairs(solo.vehicles) do real[#real + 1] = v end
    check(#real == 10 and d.placed and d.placed.convoy and d.placed.vehicle1
        and d.placed.convoy["Base.KV_ArmyTractor"] and d.placed.convoy["Base.KV_ArmyLowboyTrailer"], "site construit : 8 véhicules du site et 2 du barrage (" .. #real .. ")")
    local function ghosts(only)
        local out = {}
        for _, v in ipairs(real) do
            if only == nil or v._script == only then
                local g = {}
                for k, x in pairs(v) do g[k] = x end
                g._md, g._id, g._keyId, g._towing, g._towedBy, g._seats = {}, newId(), 5000000 + newId(), nil, nil, nil
                setmetatable(g, getmetatable(v))
                table.insert(solo.vehicles, g); out[#out + 1] = g
            end
        end
        return out
    end
    local function still(g) for _, v in ipairs(solo.vehicles) do if v == g then return true end end return false end
    ghosts()
    check(#solo.vehicles == 20, "revenants en place")
    solo:advance(1)
    check(#solo.vehicles == 10, "les 10 revenants partis à la minute suivante (" .. #solo.vehicles .. ")")
    for _, v in ipairs(real) do check(still(v), "le nôtre reste : " .. v._script) end
    -- le convoi emmené, puis son revenant à la place d'origine : un deuxième convoi
    local tr = { "Base.KV_ArmyTractor", "Base.KV_ArmyLowboyTrailer" }
    for _, v in ipairs(real) do if v._script == tr[1] or v._script == tr[2] then v._homeX = v._x; v._x = v._x + 300 end end
    local g1, g2 = ghosts(tr[1])[1], ghosts(tr[2])[1]
    g1._x, g2._x = g1._homeX, g2._homeX
    d.placed.convoy[tr[2]] = nil        -- une remorque sans numéro de clé : la session suffit
    local far = ghosts(tr[1])[1]; far._x = far._homeX + 40
    local full = ghosts("Base.KV_VanAmbulance")[1]; full._seats = { [0] = pl }
    solo:advance(1)
    check(not still(g1) and not still(g2), "convoi emmené : son revenant ne donne pas un deuxième convoi")
    check(still(far) and still(full), "un véhicule sans marque ailleurs, ou occupé : gardé")
    full._seats = nil; far._x = far._homeX + 40
    -- partie rechargée : le numéro de clé gardé par le site reconnaît encore le double du convoi emmené
    local S = solo.env.KnoxVisitor.Site.server
    S.placedNow = {}
    local g5 = ghosts(tr[1])[1]; g5._x = g5._homeX
    solo:advance(1)
    check(not still(g5), "partie rechargée : le double d'un convoi emmené part (autre numéro de clé)")
    -- le nôtre, revenu sans sa marque (sauvegarde du monde, puis serveur tué) : gardé, et marqué
    local lone
    for _, v in ipairs(real) do if v._script == "Base.KV_VanAmbulance" then lone = v end end
    for i = #solo.vehicles, 1, -1 do if solo.vehicles[i] == full then table.remove(solo.vehicles, i) end end
    lone._md = {}
    solo:advance(1)
    check(still(lone) and lone._md.KV_site == true, "le seul exemplaire, sans marque, même numéro : gardé et marqué")
    full = ghosts("Base.KV_VanAmbulance")[1]
    -- données perdues encore une fois : seul un double collé au nôtre se reconnaît
    d.placed = nil
    local g3, g4 = ghosts("Base.KV_CarLightsKST")[1], ghosts(tr[1])[1]
    g4._x = g4._homeX
    solo:advance(1)
    check(not still(g3) and not still(full), "sans les données : le double collé à notre véhicule part")
    check(still(g4) and g4._md.KV_site, "sans les données ni double : dans le doute, gardé")
    ok("revenants : 10 doubles sur 10 retirés, convoi emmené pas doublé ; occupé, ailleurs, seul ou à nous : gardé")
end)

-- 0.7.2, relecture : ce que la suppression des revenants ne doit jamais prendre à un joueur
scenario("revenants (0.7.2) : garés côte à côte à la base, chargés par un joueur, empilés", function()
    local function build(name)
        resetWorld()
        local solo = newProcess("solo", name); forceSpot(solo, "C"); solo:boot()
        local plan = planOf(solo)
        solo.players = { newPlayer(solo, "solo", plan.x, plan.y - 20, 0, 0) }
        loadPlan(solo, plan)
        solo:advance(12)
        return solo, solo.env.KnoxVisitor.Site.server
    end
    local function find(solo, script) for _, v in ipairs(solo.vehicles) do if v._script == script then return v end end end
    local function still(solo, g) for _, v in ipairs(solo.vehicles) do if v == g then return true end end return false end
    local function clone(solo, v)
        local g = {}
        for k, x in pairs(v) do g[k] = x end
        g._md, g._id, g._keyId = {}, newId(), 5000000 + newId()
        g._parts = { VPart.make({ _id = "TruckBed", _cond = 100, _container = newContainer(solo, "TruckBed", v) }) }
        setmetatable(g, getmetatable(v))
        table.insert(solo.vehicles, g)
        return g
    end
    local sc = "Base.KV_VanAmbulance"
    -- 1. deux des nôtres emmenés à la base et garés presque à se toucher ; l'un a perdu sa marque dans un plantage
    local solo = build("garés")
    local v = find(solo, sc)
    local g = clone(solo, v)
    v._x, v._y = v._x + 300, v._y + 300
    g._x, g._y = v._x + 1.8, v._y
    solo:advance(3)
    check(still(solo, v) and still(solo, g), "garés côte à côte loin du site : gardés tous les deux")
    -- 2. site d'avant la 0.7.2 (rien de noté), doublé par un plantage : l'exemplaire qui contient quelque chose reste
    local S
    solo, S = build("chargé")
    v = find(solo, sc)
    siteOf(solo).placed = nil; S.placedNow = {}
    g = clone(solo, v)
    g._parts[1]._container:AddItem("Base.Axe")
    solo:advance(2)
    check(still(solo, v) and still(solo, g) and g._md.KV_site, "les affaires d'un joueur dedans : gardé, et marqué")
    g._parts[1]._container = newContainer(solo, "TruckBed", g)
    solo:advance(2)
    check(still(solo, g), "vidé ensuite : toujours gardé")
    -- 3. deux plantages : le nôtre emmené, deux revenants empilés à sa place : un seul reste
    solo, S = build("empilés")
    v = find(solo, sc)
    siteOf(solo).placed = nil; S.placedNow = {}
    local g1, g2 = clone(solo, v), clone(solo, v)
    v._x = v._x + 300
    solo:advance(3)
    check(still(solo, v) and still(solo, g1) ~= still(solo, g2), "deux revenants empilés : un seul reste")
    -- 4. le nôtre a perdu sa marque pendant la session de sa pose : même numéro de clé, gardé
    solo = build("même numéro")
    v = find(solo, sc)
    v._md = {}
    solo:advance(2)
    check(still(solo, v) and v._md.KV_site, "même numéro de clé dans la même session : gardé et marqué")
    ok("revenants : garés à la base, chargés, empilés, même numéro : rien de pris à un joueur")
end)

-- 0.7.2, relecture : la place du convoi qui a attendu, aux neuf endroits
scenario("convoi qui attend (0.7.2) : ni sur une construction, ni près d'un joueur, ni aux dépens de son épave", function()
    for _, spot in ipairs({ "A", "B", "C", "D", "E", "F", "G", "H", "I" }) do
        resetWorld()
        local solo = newProcess("solo", "attente " .. spot); forceSpot(solo, spot); solo:boot()
        local plan = planOf(solo)
        local unit, exitOp
        for _, u in ipairs(plan.units) do if u.kind == "convoy" then unit = u end end
        local here = {}
        for _, k in ipairs(unit.keys) do here[k] = true end
        for k, op in pairs(plan.squares) do
            if op.exit and not here[k] and (exitOp == nil or op.y * 10000 + op.x < exitOp.y * 10000 + exitOp.x) then exitOp = op end
        end
        local function fake(script, o)
            local c = { _script = script, _md = {}, _id = newId(), _x0 = o.x, _x1 = o.x, _y0 = o.y, _y1 = o.y }
            function c.getModData(self) return self._md end
            function c.getScriptName(self) return self._script end
            function c.permanentlyRemove() error("le mod a enlevé le véhicule d'un joueur") end
            return c
        end
        local function take(c) for i, v in ipairs(solo.vehicles) do if v == c then table.remove(solo.vehicles, i) break end end end
        local function convoys()
            local n = 0
            for _, v in ipairs(solo.vehicles) do if v._script:find("KV_Army", 1, true) then n = n + 1 end end
            return n
        end
        local car = fake("Base.CarNormal", plan.squares[unit.keys[math.floor(#unit.keys / 2) + 1]])
        solo.vehicles = { car }
        solo.players = { newPlayer(solo, "solo", unit.fx + 200, unit.fy, 0, 0) }
        loadPlan(solo, plan)
        solo:advance(12)
        check(siteOf(solo).convoyWaited, spot .. " : place prise, on attend")
        -- une épave remorquée par le joueur sur le passage, un mur construit sur la place
        local wreck = exitOp and fake("Base.CarNormalBurnt", exitOp)
        if wreck then table.insert(solo.vehicles, wreck) end
        solo:advance(12)
        take(car)
        local at = plan.squares[unit.keys[20]]
        local wall = playerBuilt(solo, at.x, at.y)
        solo:advance(25)
        check(convoys() == 0, spot .. " : un mur du joueur sur la place : pas de convoi dessus")
        local sq = solo.env.getCell():getGridSquare(at.x, at.y, 0)
        for i = #sq._objects, 1, -1 do if sq._objects[i] == wall then table.remove(sq._objects, i) end end
        -- le joueur derrière la remorque, à 25,5 cases de l'avant du tracteur
        local h = solo.env.KnoxVisitor.Site.server.HEADINGS[unit.heading]
        solo.players[1]._x, solo.players[1]._y = unit.fx - h[1] * 25.5, unit.fy - h[2] * 25.5
        solo:advance(25)
        check(convoys() == 0, spot .. " : le joueur juste derrière la remorque : pas de convoi")
        solo.players[1]._x, solo.players[1]._y = unit.fx + 200, unit.fy
        solo:advance(12)
        check(convoys() == 2, spot .. " : place libre et joueur loin : le convoi arrive (" .. convoys() .. ")")
    end
    ok("convoi qui attend : mur, joueur derrière, épave du joueur respectés aux neuf endroits, puis posé")
end)

-- 0.7.2, relecture du 27/12/2026 : le mod arrive dans une partie en cours, ou quelque chose traîne sur la place
do
local function start(name)
    resetWorld()
    local solo = newProcess("solo", name); forceSpot(solo, "G"); solo:boot()
    local plan, unit = planOf(solo), nil
    for _, u in ipairs(plan.units) do if u.kind == "convoy" then unit = u end end
    solo.vehicles = {}
    solo.players = { newPlayer(solo, "solo", unit.fx + 200, unit.fy, 0, 0) }
    return solo, plan, unit
end
local function park(solo, script, x, y)
    local c = { _script = script, _md = {}, _id = newId(), _x0 = x, _x1 = x, _y0 = y, _y1 = y }
    function c.getModData(self) return self._md end
    function c.getScriptName(self) return self._script end
    function c.permanentlyRemove(self) for i, v in ipairs(solo.vehicles) do if v == self then table.remove(solo.vehicles, i) end end end
    table.insert(solo.vehicles, c)
    return c
end

scenario("véhicule du site (0.7.5) : place prise par la voiture ou le coffre d'un joueur dès le premier passage", function()
    for _, kind in ipairs({ "voiture", "coffre", "le nôtre" }) do
        resetWorld()
        local solo = newProcess("solo", "prise"); forceSpot(solo, "C"); solo:boot()
        local plan, unit = planOf(solo), nil
        for _, u in ipairs(plan.units) do if u.kind == "vehicle" and not u.rb and not unit then unit = u end end
        solo.players = { newPlayer(solo, "solo", unit.x + 40.5, unit.y + 0.5, 0, 0) }
        local q, bb = plan.squares[unit.keys[1]], plan.bbox
        solo.vehicles = solo.vehicles or {}
        loadRect(solo, bb.x0 - 5, bb.y0 - 5, bb.x1 + 5, bb.y1 + 5)
        local car, chest
        if kind == "coffre" then chest = playerBuilt(solo, q.x, q.y)
        elseif kind == "voiture" then car = park(solo, "Base.CarNormal", q.x, q.y)
        else car = solo.env.addVehicleDebug(unit.script, solo.env.IsoDirections.N, nil, solo.env.getCell():getGridSquare(unit.x, unit.y, 0)) end
        loadPlan(solo, plan); solo:advance(25)
        local d = siteOf(solo)
        local n = #solo.vehicles - (car and 1 or 0)
        check(n == 9, kind .. " sur la place : " .. n .. " véhicules du site au lieu de 9")
        check((d.units[unit.id] == true) == (kind == "le nôtre"), kind .. " : unité notée " .. tostring(d.units[unit.id]))
        if car then car:permanentlyRemove() end
        if chest then
            local sq = solo.env.getCell():getGridSquare(q.x, q.y, 0)
            for i = #sq._objects, 1, -1 do if sq._objects[i] == chest then table.remove(sq._objects, i) end end
        end
        solo:advance(12)
        check(#solo.vehicles == (kind == "le nôtre" and 9 or 10), kind .. " parti : " .. #solo.vehicles .. " véhicules")
        solo:advance(25)
        check(#solo.vehicles == (kind == "le nôtre" and 9 or 10), kind .. " : posé une seule fois")
    end
    ok("la voiture ou le coffre d'un joueur : le véhicule attend et arrive une fois la place libre ; le nôtre d'avant un plantage : rien de plus")
end)
local function there(solo, c) for _, v in ipairs(solo.vehicles) do if v == c then return true end end return false end
local function convoys(solo)
    local n = 0
    for _, v in ipairs(solo.vehicles) do if v._script:find("KV_Army", 1, true) then n = n + 1 end end
    return n
end

scenario("convoi (0.7.2) : jamais sur une base bâtie avant le mod, même sans voiture", function()
    local solo, plan, unit = start("base")
    local bb = plan.bbox
    loadRect(solo, bb.x0 - 5, bb.y0 - 5, bb.x1 + 5, bb.y1 + 5)
    local walls = {}
    for i = 10, 60, 5 do
        local o = plan.squares[unit.keys[i]]
        walls[#walls + 1] = { playerBuilt(solo, o.x, o.y), o }
    end
    local w = plan.squares[unit.keys[70]]
    local wreck = park(solo, "Base.CarNormalBurnt", w.x, w.y)
    loadPlan(solo, plan); solo:advance(40)
    check(convoys(solo) == 0, "des murs sur la place : pas de convoi (" .. convoys(solo) .. ")")
    check(there(solo, wreck), "l'épave dans la base : pas touchée")
    for _, e in ipairs(walls) do
        local sq = solo.env.getCell():getGridSquare(e[2].x, e[2].y, 0)
        for i = #sq._objects, 1, -1 do if sq._objects[i] == e[1] then table.remove(sq._objects, i) end end
    end
    wreck:permanentlyRemove()
    solo:advance(12)
    check(convoys(solo) == 2, "la base partie : le convoi arrive")
    -- personne sur sa tête, même au premier essai
    local b, plan2, unit2 = start("debout")
    local o = plan2.squares[unit2.keys[30]]
    b.players[1]._x, b.players[1]._y = o.x + 0.5, o.y + 0.5
    loadPlan(b, plan2); b:advance(12)
    check(convoys(b) == 0, "le joueur debout sur la place : pas de convoi")
    b.players[1]._x = unit2.fx + 200
    b:advance(12)
    check(convoys(b) == 2, "le joueur parti : le convoi arrive")
    -- vu de près sans être sur la place : posé tout de suite, comme avant
    local c, plan3, unit3 = start("près")
    c.players[1]._x, c.players[1]._y = unit3.fx + 12, unit3.fy + 12
    loadPlan(c, plan3); c:advance(12)
    check(convoys(c) == 2, "un joueur à 12 cases au premier essai : posé")
    ok("base bâtie avant le mod respectée, puis convoi posé une fois la place libre")
end)

scenario("site (0.7.2) : un objet au sol ne tient pas une place", function()
    local solo, plan, unit = start("sol")
    local o = plan.squares[unit.keys[5]]
    local car = park(solo, "Base.CarNormal", o.x, o.y)
    -- un objet au sol sur une case de chaque véhicule du camp, avant la construction
    local bb = plan.bbox
    loadRect(solo, bb.x0 - 5, bb.y0 - 5, bb.x1 + 5, bb.y1 + 5)
    local camp = 0
    for _, u in ipairs(plan.units) do
        if u.kind == "vehicle" then
            camp = camp + 1
            local q = plan.squares[u.keys[1]]
            solo.env.getCell():getGridSquare(q.x, q.y, 0):AddWorldInventoryItem("Base.Plank", 0.5, 0.5, 0)
        end
    end
    loadPlan(solo, plan); solo:advance(12)
    check(camp > 0 and #solo.vehicles == camp + 1, "véhicules du camp posés malgré une planche au sol : " .. (#solo.vehicles - 1) .. "/" .. camp)
    local q = plan.squares[unit.keys[20]]
    local sq = solo.env.getCell():getGridSquare(q.x, q.y, 0)
    sq:AddWorldInventoryItem("Base.Plank", 0.5, 0.5, 0)
    car:permanentlyRemove()
    solo:advance(25)
    check(convoys(solo) == 2, "la voiture partie, une planche au sol : le convoi arrive")
    local planks = 0
    for _, it in ipairs(sq._items) do if it._fullType == "Base.Plank" then planks = planks + 1 end end
    check(planks == 1, "la planche du joueur est toujours là")
    ok("objets au sol : ni le camp ni le convoi n'en dépendent")
end)

scenario("convoi (0.7.2) : une épave du jeu derrière une voiture part aussi, celle au pied des rampes reste après l'attente", function()
    for _, reload in ipairs({ false, true }) do
    local solo, plan, unit = start("épaves")
    local a, b = plan.squares[unit.keys[5]], plan.squares[unit.keys[70]]
    local car = park(solo, "Base.CarNormal", a.x, a.y)
    local wreck = park(solo, "Base.CarNormalBurnt", b.x, b.y)
    loadPlan(solo, plan); solo:advance(12)
    check(not there(solo, wreck) and there(solo, car), "l'épave du jeu enlevée au premier essai, la voiture laissée")
    local S = solo.env.KnoxVisitor.Site.server
    local L = S.convoyLayout(unit.fx, unit.fy, unit.heading)
    local mine = park(solo, "Base.CarNormalBurnt", math.floor(L.trailer[1] - L.h[1] * S.RAMP_FOOT_BACK) - L.h[1] * 2,
        math.floor(L.trailer[2] - L.h[2] * S.RAMP_FOOT_BACK) - L.h[2] * 2)
    car:permanentlyRemove()
    if reload then                                       -- partie quittée puis reprise pendant l'attente
        local again = newProcess("solo", "épaves, rechargé")
        again.moddata, again.world, again.vehicles = deepcopy(solo.moddata), solo.world, solo.vehicles
        for _, sq in pairs(again.world.squares) do sq._proc = again end
        again:boot()
        again.players = { newPlayer(again, "solo", unit.fx + 200, unit.fy, 0, 0) }
        solo = again
    end
    solo:advance(25)
    check(convoys(solo) == 2 and there(solo, mine), "convoi posé après l'attente, l'épave remorquée derrière lui gardée"
        .. (reload and " (partie rechargée)" or ""))
    end
    ok("épaves : celles du jeu enlevées toutes ensemble, celle du joueur gardée")
end)

scenario("convoi (0.7.2) : une épave du jeu part aussi quand un joueur était debout sur la place au premier essai", function()
    local solo, plan, unit = start("épave et joueur")
    local S = solo.env.KnoxVisitor.Site.server
    local note, marked = S.notePlaced, nil
    S.notePlaced = function(d, u, a, b)
        if u.kind == "convoy" then marked = a._md.KV_site == true and b ~= nil and b._md.KV_site == true end
        return note(d, u, a, b)
    end
    local a, b = plan.squares[unit.keys[30]], plan.squares[unit.keys[70]]
    local wreck = park(solo, "Base.CarNormalBurnt", b.x, b.y)
    solo.players[1]._x, solo.players[1]._y = a.x + 0.5, a.y + 0.5
    loadPlan(solo, plan); solo:advance(45)
    check(convoys(solo) == 0 and not there(solo, wreck), "joueur sur la place : l'épave du jeu enlevée, le convoi attend")
    local lines = 0
    for _, l in ipairs(solo.logs) do if l:find("convoy: a player is too close", 1, true) then lines = lines + 1 end end
    check(lines == 1, "l'attente notée une fois dans le journal (" .. lines .. ")")
    solo.players[1]._x = unit.fx + 200
    solo:advance(12)
    check(convoys(solo) == 2 and marked == true, "le joueur parti : le convoi arrive, marqué dès sa pose")
    ok("épave du jeu enlevée au premier essai, joueur présent ou non")
end)

-- 0.7.2 : un site fini par une version d'avant la 0.6.0 (autre sortie, autre barrage) et rechargé par celle-ci ; le même
-- monde, un bloc jamais chargé ; puis l'option de taille changée entre un arrêt brutal et le redémarrage.
scenario("site fini, puis mis à jour (0.7.2) : rien de neuf dessus ; taille gardée après un arrêt brutal", function()
    local function restart(old, moddata, name)
        local q = newProcess(old.kind, name)
        if old.kind == "server" then SERVER = q end
        q.moddata, q.world, q.vehicles = deepcopy(moddata), old.world, old.vehicles
        for _, sq in pairs(old.world.squares) do sq._proc = q end
        q:boot()
        return q
    end
    local function block(op) return math.floor(op.x / 8) .. "," .. math.floor(op.y / 8) end
    resetWorld()
    local a = newProcess("solo", "site fini"); forceSpot(a, "I"); a:boot()
    local plan = planOf(a)
    loadPlan(a, plan); a:advance(12)
    check(siteOf(a).rev == a.env.KnoxVisitor.Site.server.REV and siteOf(a).units.convoy, "site neuf noté, convoi posé")
    -- ce que la version d'avant n'avait pas : le barrage et la sortie, dans des blocs où il reste des cases construites
    local kept, bare, wreckAt = {}, {}, nil
    for _, op in pairs(plan.squares) do if not (op.rb or op.exit) then kept[block(op)] = true end end
    local function undo(op)
        local sq = sqAt(a, op.x, op.y)
        sq._md = {}
        for i = #sq._objects, 2, -1 do if sq._objects[i]._md and sq._objects[i]._md.KV_site then table.remove(sq._objects, i) end end
    end
    local reserved = {}
    for _, u in ipairs(plan.units) do for _, k in ipairs(u.keys or {}) do reserved[k] = true end end
    local nRb, nExit = 0, 0
    for k, op in pairs(plan.squares) do
        if (op.rb or op.exit) and kept[block(op)] and not reserved[k] then
            undo(op)
            for _, o in ipairs(op.objs or {}) do if o.rb then nRb = nRb + 1 end end
            if op.exit then
                nExit = nExit + 1
                if wreckAt == nil or op.y * 100000 + op.x < wreckAt.y * 100000 + wreckAt.x then wreckAt = op end
            end
        end
    end
    -- un bloc entier jamais chargé, avec des zombies : celui-là se construit comme avant
    for _, op in pairs(plan.squares) do
        if op.zombies and not op.rb and (bare.id == nil or block(op) < bare.id) then
            local clean = true
            for _, k in ipairs(plan.blocks[block(op)]) do
                local o = plan.squares[k]
                if reserved[k] or o.rb or o.exit or o.bld or o.saucer or o.props then clean = false end
            end
            if clean then bare.id = block(op) end
        end
    end
    check(nRb > 0 and nExit > 10 and wreckAt and bare.id, "de quoi essayer (" .. nRb .. ", " .. nExit .. ")")
    local want = 0
    for _, k in ipairs(plan.blocks[bare.id]) do
        want = want + #(plan.squares[k].zombies or {})
        undo(plan.squares[k])
    end
    for i = #a.vehicles, 1, -1 do
        if a.vehicles[i]._script == "Base.KV_CarLightsKST" or a.vehicles[i]._sy == 10812 then table.remove(a.vehicles, i) end
    end
    for _, sq in pairs(a.world.squares) do
        sq._md.KV_unit_roadblock_police, sq._md.KV_unit_roadblock_army, sq._md.KV_size = nil, nil, nil
    end
    local d = siteOf(a)
    d.rev, d.units.roadblock_police, d.units.roadblock_army = nil, nil, nil
    local wreck = park(a, "Base.CarNormalBurnt", wreckAt.x, wreckAt.y)
    local nV, nO = #a.vehicles, #siteObjects(a, plan)
    local b = restart(a, a.moddata, "site fini, mis à jour")
    b:advance(12)
    check(#b.zombies == want and want > 0, "seulement les zombies du bloc jamais chargé (" .. #b.zombies .. "/" .. want .. ")")
    check(there(b, wreck), "l'épave garée sur la nouvelle sortie reste")
    check(#b.vehicles == nV and logged(b, "this site was finished before the roadblock moved"), "pas de voiture de police neuve ("
        .. #b.vehicles .. "/" .. nV .. ")")
    for _, op in pairs(plan.squares) do
        for _, o in ipairs(op.objs or {}) do
            if o.rb and kept[block(op)] and not reserved[op.x .. "," .. op.y] then
                for _, there in ipairs(sqAt(b, op.x, op.y)._objects) do
                    check(not (there._md and there._md.KV_site and spriteName(there) == o.sprite), "bout de barrage neuf en " .. op.x .. "," .. op.y)
                end
            end
        end
    end
    noErrorLogged(b, "site mis à jour")
    -- même perte, sur un site commencé par cette version : tout est reposé (une carte à moitié enregistrée)
    resetWorld()
    local c = newProcess("solo", "site neuf, blocs perdus"); forceSpot(c, "I"); c:boot()
    local pc = planOf(c)
    loadPlan(c, pc); c:advance(12)
    a = c
    local lost = 0
    for _, op in pairs(pc.squares) do if op.zombies and op.rb then undo(op); lost = lost + #op.zombies end end
    local c2 = restart(c, c.moddata, "site neuf, rechargé")
    c2:advance(12)
    check(lost > 0 and #c2.zombies == lost, "site de cette version : ce qui manque est reposé (" .. #c2.zombies .. "/" .. lost .. ")")

    -- la taille construite, pas celle de l'option d'après le plantage : tout le site chargé d'un coup
    for _, t in ipairs({ { 3, 1, "L" }, { 1, 3, "S" }, { 2, 3, "M" }, { 3, 3, "L" } }) do
        resetWorld()
        SANDBOX.SiteSize = t[1]
        local s = newProcess("server", "taille " .. t[3]); SERVER = s; forceSpot(s, "G"); s:boot()
        local fresh = deepcopy(s.moddata)
        loadPlan(s, planOf(s), 30); s:advance(12)
        local n, z, pz = #s.vehicles, siteOf(s).zombies, siteOf(s).postZombies
        SANDBOX.SiteSize = t[2]
        local q = restart(s, fresh, "taille " .. t[3] .. ", option changée")
        q:advance(12)
        local crates = 0
        for _, sq in pairs(q.world.squares) do for _, o in ipairs(sq._objects) do if o._md and o._md.KV_K7 then crates = crates + 1 end end end
        local e = siteOf(q)
        check(e.size == t[3] and e.zombies == z and e.postZombies == pz and crates == 1 and #q.vehicles == n and #q.zombies == 0
            and e.rev ~= nil, "taille " .. t[3] .. " gardée : " .. tostring(e.size) .. ", " .. crates .. " caisse(s), " .. #q.vehicles .. "/" .. n)
    end
    -- la même, carte chargée par morceaux de 8 x 8 cases, comme quand on arrive à pied (relecture du 27/12/2026) : la première
    -- case du nouveau plan arrive avant les cases construites. Le dernier nombre : les arrêts brutaux de suite (au second, les
    -- cases du bord bâties par erreur au premier retour sont les premières trouvées)
    for _, t in ipairs({ { 1, 3, "S", "G", 0, -1, 2 }, { 1, 2, "S", "A", 1, 0, 1 }, { 2, 3, "M", "C", -1, 0, 2 },
        { 3, 1, "L", "G", 0, 1, 1 }, { 1, 1, "S", "A", 0, 1, 1 } }) do
        resetWorld()
        SANDBOX.SiteSize = t[1]
        local s = newProcess("server", "morceaux " .. t[3]); SERVER = s; forceSpot(s, t[4]); s:boot()
        local fresh = deepcopy(s.moddata)
        local pl = planOf(s)
        loadPlan(s, pl, 30); s:advance(12)
        local z, pz = siteOf(s).zombies, siteOf(s).postZombies
        SANDBOX.SiteSize = t[2]
        for crash = 1, t[7] do
        local q = newProcess("server", "morceaux, option changée"); SERVER = q
        q.moddata, q.vehicles = deepcopy(fresh), s.vehicles
        q:boot()
        local loaded = {}
        for step = 24, 0, -1 do
            local ccx, ccy = math.floor((pl.x + t[5] * step * 8) / 8), math.floor((pl.y + t[6] * step * 8) / 8)
            for cx = ccx - 6, ccx + 6 do for cy = ccy - 6, ccy + 6 do
                if not loaded[cx .. "," .. cy] then
                    loaded[cx .. "," .. cy] = true
                    for x = cx * 8, cx * 8 + 7 do for y = cy * 8, cy * 8 + 7 do
                        local sq = s.world.squares[key(x, y, 0)]
                        if sq then sq._proc = q; q.world.squares[key(x, y, 0)] = sq; q:fire("LoadGridsquare", sq)
                        else loadRect(q, x, y, x, y); s.world.squares[key(x, y, 0)] = q.world.squares[key(x, y, 0)] end
                    end end
                end
            end end
            q:advance(1)
        end
        q:advance(12)
        local crates = 0
        for _, sq in pairs(q.world.squares) do for _, o in ipairs(sq._objects) do if o._md and o._md.KV_K7 then crates = crates + 1 end end end
        local e = siteOf(q)
        check(e.size == t[3] and e.zombies == z and e.postZombies == pz and crates == 1, "par morceaux, " .. t[4] .. " " .. t[3]
            .. " gardée (arrêt " .. crash .. ") : " .. tostring(e.size) .. ", " .. crates .. " caisse(s)")
        check(t[1] ~= t[2] or #q.zombies == 0, "même taille : aucun zombie neuf (" .. #q.zombies .. ")")
        noErrorLogged(q, "carte par morceaux")
        end
    end
    ok("site fini avant la 0.6.0 : ni second barrage, ni zombies, ni voiture, l'épave de la sortie reste ; bloc jamais chargé " ..
        "construit ; site de cette version complété ; taille gardée quand l'option change après un plantage")
end)

-- 0.7.2 : un site commencé par la 0.7.1, vu seulement de loin (aucun véhicule posé), puis la mise à jour et l'arrivée à pied :
-- le convoi se pose d'abord, et le barrage n'était plus jamais posé (S.lateSquare croyait le site fini).
scenario("site aperçu de loin, puis mis à jour (0.7.2) : complet à l'arrivée", function()
    local seen = 0
    for _, t in ipairs({ { "A", 0, 1 }, { "A", 1, 0 }, { "B", 0, 1 }, { "B", -1, 0 }, { "E", 1, 0 }, { "E", 0, -1 }, { "I", 0, 1 } }) do
        resetWorld()
        SANDBOX.SiteSize = 3
        local a = newProcess("solo", "aperçu"); forceSpot(a, t[1]); a:boot()
        local pl = planOf(a)
        local zombies = 0
        for _, op in pairs(pl.squares) do zombies = zombies + #(op.zombies or {}) end
        -- arrivée par morceaux de 8 x 8 cases, 6 morceaux autour du joueur ; stop : à combien de morceaux du centre il s'arrête
        local loaded = {}
        local function walk(p, stop)
            for step = 24, stop, -1 do
                local ccx, ccy = math.floor((pl.x + t[2] * step * 8) / 8), math.floor((pl.y + t[3] * step * 8) / 8)
                for cx = ccx - 6, ccx + 6 do for cy = ccy - 6, ccy + 6 do
                    if not loaded[cx .. "," .. cy] then
                        loaded[cx .. "," .. cy] = true
                        loadRect(p, cx * 8, cy * 8, cx * 8 + 7, cy * 8 + 7)
                    end
                end end
                p:advance(1)
                if p == a and siteOf(p).started then break end
            end
        end
        walk(a, 0)
        a:advance(3)
        local d = siteOf(a)
        check(d.started and not d.units.convoy, t[1] .. " : cas pas atteint, convoi déjà posé")
        d.rev = nil                                             -- comme la 0.7.1 l'a laissé
        for _, sq in pairs(a.world.squares) do sq._md.KV_size = nil end
        local nZ = #a.zombies
        local b = newProcess("solo", "aperçu, mis à jour")
        b.moddata, b.vehicles, b.world = deepcopy(a.moddata), a.vehicles or {}, a.world
        for _, sq in pairs(b.world.squares) do sq._proc = b end
        b:boot()
        walk(b, 0)
        b:advance(5)
        loadPlan(b, pl); b:advance(20)                          -- le tour du site : le reste de la carte
        local missing = {}
        for _, u in ipairs(pl.units) do
            if not siteOf(b).units[u.id] then table.insert(missing, u.id) end
        end
        for _, l in ipairs(b.logs) do if l:find("not placed", 1, true) then table.insert(missing, l) end end
        check(#missing == 0, t[1] .. " " .. t[2] .. "," .. t[3] .. " : " .. table.concat(missing, " ; "))
        check(nZ + #b.zombies == zombies, t[1] .. " " .. t[2] .. "," .. t[3] .. " : " .. nZ .. " + " .. #b.zombies .. " zombies sur " .. zombies)
        noErrorLogged(b, "site aperçu, mis à jour")
        seen = seen + 1
    end
    ok("site commencé de loin en 0.7.1, fini par cette version : " .. seen .. " arrivées, tous les véhicules et tous les zombies")
end)

scenario("revenants (0.7.2) : la remorque remplie par le mod part, celle d'un joueur reste", function()
    for _, extra in ipairs({ false, true, "sac" }) do
        local solo, plan, unit = start("remorque")
        loadPlan(solo, plan); solo:advance(12)
        local S = solo.env.KnoxVisitor.Site.server
        siteOf(solo).placed = nil; S.placedNow = {}          -- site construit par une version d'avant : rien de noté
        local ghost
        for _, v in ipairs(solo.vehicles) do
            if v._script == S.CONVOY.trailer then
                ghost = {}
                for k, x in pairs(v) do ghost[k] = x end
                ghost._md, ghost._id, ghost._keyId, ghost._towing, ghost._towedBy, ghost._seats = {}, newId(), 5000000, nil, nil, nil
                ghost._parts = {}
                for i, pt in ipairs(v._parts) do
                    local q = {}
                    for k, x in pairs(pt) do q[k] = x end
                    q._vehicle = q._vehicle and ghost or nil
                    if q._container then q._container = newContainer(solo, q._container._type or q._id, ghost) end
                    ghost._parts[i] = setmetatable(q, getmetatable(pt))
                end
                setmetatable(ghost, getmetatable(v))
            end
        end
        table.insert(solo.vehicles, ghost)
        solo.env.KnoxVisitor.ConvoyCargoPart.fillOnce(ghost)     -- la version d'avant la remplissait à son retour
        local trunk = ghost:getPartById("TrailerTrunk"):getItemContainer()
        check(#trunk._items == 4, "revenante remplie par le mod")
        -- les boîtes de munitions sont des sacs (InventoryContainer) : la boîte de .308 du mod dedans, et ce qu'un joueur y met
        local known = solo.env.instanceof
        solo.env.instanceof = function(o, name)
            if name == "InventoryContainer" and type(o) == "table" and rawget(o, "_bag") then return true end
            return known(o, name)
        end
        for i, it in ipairs(trunk._items) do
            if it:getFullType() == "Base.Bag_AmmoBox_308" then
                local bag = newContainer(solo, "Bag_AmmoBox_308", ghost)
                bag:AddItem("Base.308Box")
                rawset(it, "_bag", bag); rawset(it, "getItemContainer", function() return bag end)
                if extra == "sac" and i > 2 then bag:AddItem("Base.Plank") end
            end
        end
        if extra == true then trunk:AddItem("Base.Plank") end
        solo:advance(5)
        check(there(solo, ghost) == (extra ~= false), extra and "une planche du joueur dedans : gardée (" .. tostring(extra) .. ")"
            or "seulement notre chargement : retirée")
    end
    ok("remorque revenante : retirée avec notre chargement, gardée avec les affaires d'un joueur")
end)
end

-- 0.7.2 : trouvés par une relecture le 27/12/2026 avec ce banc, avant toute publication
do
local function afterCrash(old, moddata, name)
    local q = newProcess("solo", name)
    q.moddata, q.world, q.vehicles = deepcopy(moddata), old.world, {}
    for _, v in ipairs(old.vehicles) do q.vehicles[#q.vehicles + 1] = v end
    for _, sq in pairs(old.world.squares) do sq._proc = q end
    return q
end
local function convoyUnit(plan)
    for _, u in ipairs(plan.units) do if u.kind == "convoy" then return u end end
end

for _, marked in ipairs({ true, false }) do
scenario("convoi d'une version d'avant, données du site perdues (0.7.2) : jamais un second convoi quand il part"
    .. (marked and "" or ", véhicules sans marque"), function()
    resetWorld()
    local a = newProcess("solo", "avant"); forceSpot(a, "G"); a:boot()
    local fresh = deepcopy(a.moddata)
    local plan = planOf(a); loadPlan(a, plan); a:advance(12)
    local unit = convoyUnit(plan)
    for _, sq in pairs(a.world.squares) do      -- les marques de cases n'existaient pas
        for k in pairs(sq._md or {}) do if k:sub(1, 8) == "KV_unit_" then sq._md[k] = nil end end
    end
    if not marked then for _, v in ipairs(a.vehicles) do v._md = {} end end
    local q = afterCrash(a, fresh, "après l'arrêt brutal")
    q:boot()
    q.players = { newPlayer(q, "solo", unit.fx + 6, unit.fy + 6, 0, 0) }
    q:advance(12)
    local tr, tl = convoyOf(q)
    check(#tr == 1 and #tl == 1 and siteOf(q).units.convoy, "le convoi resté là : reconnu, unité close")
    tr[1]._x, tl[1]._x = tr[1]._x + 300, tl[1]._x + 300
    q.players[1]._x = unit.fx + 300
    q:advance(12)
    tr, tl = convoyOf(q)
    check(#tr == 1 and #tl == 1, "emmené à 300 cases : pas de second convoi (" .. #tr .. " tracteurs, " .. #tl .. " remorques)")
    ok("convoi gardé après un arrêt brutal" .. (marked and "" or " sans sa marque") .. " : reconnu à son script, jamais doublé")
end)
end

scenario("convoi en attente (0.7.2) : la partie rechargée ne le pose pas sur le joueur", function()
    resetWorld()
    local a = newProcess("solo", "avant"); forceSpot(a, "G"); a:boot()
    local plan = planOf(a)
    local unit = convoyUnit(plan)
    local op = plan.squares[unit.keys[math.floor(#unit.keys / 2) + 1]]
    local car = { _script = "Base.CarNormal", _md = {}, _id = newId(), _x0 = op.x, _x1 = op.x, _y0 = op.y, _y1 = op.y }
    function car.getModData(self) return self._md end
    function car.getScriptName(self) return self._script end
    a.vehicles = { car }
    a.players = { newPlayer(a, "solo", unit.fx + 6, unit.fy, 0, 0) }
    loadPlan(a, plan); a:advance(12)
    for i = #a.vehicles, 1, -1 do if a.vehicles[i] == car then table.remove(a.vehicles, i) end end
    local q = afterCrash(a, a.moddata, "rechargé")
    q.players = { newPlayer(q, "solo", op.x + 0.5, op.y + 0.5, 0, 0) }
    q:boot(); q:advance(12)
    check(#convoyOf(q) == 0 and siteOf(q).convoyWaited == true, "joueur sur la place : le convoi attend encore")
    q.players[1]._x = unit.fx + 60
    q:advance(12)
    check(#convoyOf(q) == 1 and siteOf(q).convoyWaited == nil, "le joueur parti : le convoi arrive, l'attente effacée")
    ok("convoi en attente : l'attente suit la partie, jamais posé sur le joueur après un rechargement")
end)
end

-- 0.2.0 : le convoi qui roule (KV_Convoy.txt, S.placeConvoy). Le jeu simulé suit le jeu : addVehicleDebug pose au coin
-- de la case avec un écart de lacet au hasard et refuse une place où la boîte touche un autre véhicule ;
-- canAttachTrailer contrôle attaches, alignement, distance ; addPointConstraint sur le serveur envoie l'attelage aux
-- joueurs ; un joueur qui arrive plus tard reçoit la table des attelages à sa connexion.
local function convoyUnit(plan)
    for _, u in ipairs(plan.units) do if u.kind == "convoy" then return u end end
end
local function convoyState(tag, T, R)
    local function inRange(v, a, b) return type(v) == "number" and v >= a - 1e-9 and v <= b + 1e-9 end
    local tank, bat = T:getPartById("GasTank"), T:getPartById("Battery")
    check(inRange(tank._amount / tank._capacity, 0.10, 0.25), tag .. " : essence du tracteur entre 10 et 25 % (" .. tank._amount .. ")")
    check(inRange(bat._item._delta, 0.55, 0.80), tag .. " : batterie qui marche (" .. bat._item._delta .. ")")
    for _, v in ipairs({ T, R }) do
        local n = 0
        for _, part in ipairs(v._parts) do
            if part._item then
                n = n + 1
                check(inRange(part._cond, 55, 80), tag .. " : pièce " .. part._id .. " usée mais utilisable (" .. part._cond .. ")")
            end
        end
        -- 0.6.0 : rouille de 5 à 15 % (20 à 40 % jusqu'à l'essai du 14/12/2026, S.CONVOY.rust)
        check(n > 0 and inRange(v._rust, 0.05, 0.15), tag .. " : " .. v._script .. " : pièces et rouille réglées")
        check(v._transmits and v._transmits.condition == n and v._transmits.rust == 1, tag .. " : changements envoyés aux joueurs")
    end
    for _, id in ipairs({ "DoorFrontLeft", "DoorFrontRight" }) do
        local d = T:getPartById(id)._door
        check(d._locked == false and d._open == false and d._broken == false, tag .. " : " .. id .. " fermée, pas verrouillée")
    end
    check(T._alarmed == false and T._transmits.modData == 1 and T._transmits.usedDelta == 1 and T._transmits.door == 2,
        tag .. " : pas d'alarme ; essence, batterie et portes envoyées")
    -- 0.6.0 : une seule peinture tirée pour les deux (S.pickLivery, S.applyLivery), envoyée une fois à chacun
    check(T._skin ~= nil and T._skin == R._skin and T._transmits.skin == 1 and R._transmits.skin == 1,
        tag .. " : même peinture pour les deux, envoyée (" .. tostring(T._skin) .. ", " .. tostring(R._skin) .. ")")
    check(T:getModData().KV_livery ~= nil and T:getModData().KV_livery == R:getModData().KV_livery,
        tag .. " : nom de la peinture noté")
    -- 0.6.1 : convoi neuf, la rampe gauche baissée, la droite relevée (choix du joueur du 16/12/2026, KV_ConvoyRamps.lua),
    -- dans le ModData de la remorque, au même tick que la création : rien n'est envoyé à part (le véhicule neuf part entier)
    check(R:getModData().KV_rampL == true and R:getModData().KV_rampR == false and (R._transmits.vehicleModData or 0) == 0,
        tag .. " : rampe gauche baissée, droite relevée, sans envoi à part")
    -- 0.6.0 : le chargement dans le coffre de la remorque (S.CONVOY.cargo), une seule fois
    local trunk = R:getPartById("TrailerTrunk")
    local got = {}
    for _, it in ipairs(trunk and trunk._container and trunk._container._items or {}) do
        got[it._fullType] = (got[it._fullType] or 0) + 1
    end
    check(got["Base.Generator"] == 1 and got["Base.Bag_AmmoBox_308"] == 2 and got["Base.Bag_ProtectiveCaseMilitary_Tools"] == 1,
        tag .. " : chargement dans le coffre de la remorque (générateur 1, munitions 2, mallette 1)")
    local gen = trunk and trunk._container and trunk._container._items[1]
    check(gen and gen._fullType == "Base.Generator" and type(gen._md.fuel) == "number" and gen._md.fuel >= 0 and gen._md.fuel <= 3,
        tag .. " : générateur avec 0 à 3 de carburant (sur 10)")
end
local function footprintInLane(tag, proc, unit, vehicles)
    local lane = {}
    for _, k in ipairs(unit.keys) do lane[k] = true end
    for _, v in ipairs(vehicles) do
        local c = vehicleCorners(v)
        local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
        for _, q in ipairs(c) do x0 = math.min(x0, q[1]); y0 = math.min(y0, q[2]); x1 = math.max(x1, q[1]); y1 = math.max(y1, q[2]) end
        for x = math.floor(x0), math.floor(x1) do
            for y = math.floor(y0), math.floor(y1) do
                if insidePoly(c, x + 0.5, y + 0.5) then
                    check(lane[x .. "," .. y], tag .. " : " .. v._script .. " hors de la voie réservée en " .. x .. "," .. y)
                end
            end
        end
    end
end

scenario("convoi 0.2.0 : posé, tourné juste, attelé par le serveur, état de départ ; replis ; multijoueur, joueur en retard ; menu de debug", function()
    -- 1. solo, site L : le convoi du poste
    for k in pairs(VEHICLE_ERRORS) do VEHICLE_ERRORS[k] = nil end
    for _, spot in ipairs({ "A", "G" }) do        -- A : poste en miroir
        resetWorld()
        local solo = newProcess("solo", "convoi " .. spot)
        forceSpot(solo, spot)
        solo:boot()
        local S = srvOf(solo)
        local plan = planOf(solo)
        local unit = convoyUnit(plan)
        check(plan.truck == "vehicles" and unit and unit.fx == math.floor(unit.fx) and unit.fy == math.floor(unit.fy)
            and S.HEADINGS[unit.heading], spot .. " : unité convoy, pare-chocs sur un coin de case, sens de marche")
        loadPlan(solo, plan)
        solo:advance(12)
        local tr, tl = convoyOf(solo)
        check(#tr == 1 and #tl == 1, spot .. " : un tracteur et une remorque (" .. #tr .. " + " .. #tl .. ")")
        local T, R = tr[1], tl[1]
        local h = S.HEADINGS[unit.heading]
        local L = S.convoyLayout(unit.fx, unit.fy, unit.heading)
        check(T._x == L.tractor[1] and T._y == L.tractor[2] and R._x == L.trailer[1] and R._y == L.trailer[2], spot .. " : posés aux coins prévus")
        check(T._yaw == h[4] and R._yaw == h[4] and T._setAngles == 1 and R._setAngles == 1, spot .. " : lacet exact (setAngles)")
        check(T:getVehicleTowing() == R and R:getVehicleTowedBy() == T and T._towAtt[1] == "trailer" and T._towAtt[2] == "trailer",
            spot .. " : attelés par le serveur, sellette sur pivot")
        check(T._md.KV_site and R._md.KV_site and logged(solo, "hitched"), spot .. " : marqués KV_site ; « hitched » dans le journal")
        local front = (T._x * h[1] + T._y * h[2]) + S.CONVOY.front
        local line = unit.fx * h[1] + unit.fy * h[2]
        check(front <= line + 1e-9 and front > line - 1, spot .. " : l'avant du tracteur au plus sur la ligne du pare-chocs")
        footprintInLane(spot, solo, unit, { T, R })
        convoyState(spot, T, R)
        -- pas d'accessoire statique, pas de seconde moitié B
        local bPieces = 0
        for _, o in ipairs((pieces(solo, "KV_saucer"))) do if o._md.KV_saucer == "B" then bPieces = bPieces + 1 end end
        check(#(pieces(solo, "KV_prop")) == 0 and bPieces == 0, spot .. " : ni camion statique (truckV1) ni moitié B au sol")
    end
    check(#VEHICLE_ERRORS == 0, "appels interdits : " .. table.concat(VEHICLE_ERRORS, ", "))
    ok("convoi (solo, A en miroir et G) : remorque puis tracteur aux coins prévus, lacet exact, attelés par le serveur, " ..
        "dans la voie réservée ; essence 10-25 %, batterie, pièces usées 55-80 %, portes ouvertes, pas d'alarme ; pas de truckV1")

    -- 2. le jeu refuse l'attelage : dételés, alignés, attaches l'une sur l'autre (un clic dans le menu), journal
    resetWorld()
    HITCH_REFUSED = true
    local sr = newProcess("solo", "attelage refusé")
    forceSpot(sr, "G")
    sr:boot()
    local pr = planOf(sr)
    loadPlan(sr, pr)
    local okR, errR = pcall(function() sr:advance(12) end)
    HITCH_REFUSED = false
    if not okR then error(errR, 0) end
    local tr, tl = convoyOf(sr)
    check(#tr == 1 and #tl == 1 and tr[1]:getVehicleTowing() == nil and logged(sr, "not hitched"),
        "attelage refusé : les deux véhicules posés, dételés, et le journal le dit")
    local x1, y1, h1 = attachWorld(tr[1], "trailer")
    local x2, y2, h2 = attachWorld(tl[1], "trailer")
    check((x1 - x2) ^ 2 + (y1 - y2) ^ 2 + (h1 - h2) ^ 2 < 1e-9 and tr[1]._yaw == tl[1]._yaw and tr[1]:canAttachTrailer(tl[1], "trailer", "trailer"),
        "attelage refusé : alignés, attaches l'une sur l'autre : le menu du jeu peut les atteler")
    -- 3. la remorque ne peut pas être posée (place non valide) : l'accessoire statique à la place, rien en double
    resetWorld()
    INVALID_PLACE["Base.KV_ArmyLowboyTrailer"] = true
    local si = newProcess("solo", "place non valide")
    forceSpot(si, "G")
    si:boot()
    local pi2 = planOf(si)
    loadPlan(si, pi2)
    local okI, errI = pcall(function() si:advance(12) end)
    INVALID_PLACE["Base.KV_ArmyLowboyTrailer"] = nil
    if not okI then error(errI, 0) end
    local tr3, tl3 = convoyOf(si)
    local n85 = 0
    for _ in pairs(si.env.KnoxVisitor.PropsData.truckV1.pieces) do n85 = n85 + 1 end
    check(#tr3 == 0 and #tl3 == 0 and #(pieces(si, "KV_prop")) == n85 and logged(si, "static truck instead"),
        "remorque impossible à poser : le camion statique et sa moitié B à la place (" .. #(pieces(si, "KV_prop")) .. "/" .. n85 .. ")")
    -- 4. un monde commencé en 0.1.0 (site commencé, sans d.convoy) : il garde son camion statique, même avec les scripts
    resetWorld()
    local sl = newProcess("solo", "monde 0.1.0")
    forceSpot(sl, "G")
    sl.moddata.KnoxVisitor_Site.started = true
    sl.moddata.KnoxVisitor_Site.size, sl.moddata.KnoxVisitor_Site.zombies, sl.moddata.KnoxVisitor_Site.postZombies = "L", 120, 60
    sl:boot()
    local pl = planOf(sl)
    loadPlan(sl, pl)
    sl:advance(12)
    local trL, tlL = convoyOf(sl)
    check(pl.truck == "props" and #trL == 0 and #tlL == 0 and #(pieces(sl, "KV_prop")) == n85,
        "monde commencé en 0.1.0 : le camion statique, pas de véhicules")
    -- 4b. 0.7.3 : l'option du jeu « Véhicules » coupée. Site neuf : le camion statique, aucun véhicule. Site commencé avec
    -- ses véhicules par une version d'avant : il garde son convoi (jamais un camion statique par-dessus)
    -- (le « Taux d'apparition des véhicules » sur « Aucun » dit la même chose)
    for i, old in ipairs({ false, true, false }) do
        VEHICLES_ON, CAR_RATE = i == 3, i == 3 and 1 or 3
        resetWorld()
        local so = newProcess("solo", old and "sans véhicules, site d'avant" or "sans véhicules")
        forceSpot(so, "G")
        if old then
            local g = so.moddata.KnoxVisitor_Site
            g.started, g.size, g.zombies, g.postZombies, g.convoy = true, "L", 120, 60, "vehicles"
        end
        so:boot()
        local po = planOf(so)
        loadPlan(so, po)
        so:advance(12)
        local trO, tlO = convoyOf(so)
        local nv = #(so.vehicles or {})
        if old then
            check(po.truck == "vehicles" and #trO == 1 and #tlO == 1 and nv == 2 and #(pieces(so, "KV_prop")) == 0,
                "option « Véhicules » coupée, site d'avant : son convoi, sans camion statique (" .. nv .. " véhicules)")
        else
            check(po.truck == "props" and nv == 0 and #(pieces(so, "KV_prop")) == n85
                and so.moddata.KnoxVisitor_Site.convoy == "props",
                "option « Véhicules » coupée : aucun véhicule, le camion statique (" .. nv .. " véhicules)")
        end
    end
    VEHICLES_ON, CAR_RATE = true, 3
    ok("replis : attelage refusé (dételés, alignés, attaches l'une sur l'autre, journal) ; remorque impossible à poser " ..
        "(le camion statique) ; monde commencé en 0.1.0 (garde son camion statique) ; scripts absents (voir « soucoupe »)")

    -- 5. serveur + 2 joueurs : le serveur pose et attelle ; les joueurs le voient attelé ; un 3e joueur arrive après
    resetWorld()
    local server = newProcess("server", "serveur convoi")
    SERVER = server
    forceSpot(server, "G")
    server:boot()
    local sp = planOf(server)
    local a = newProcess("client", "joueur A"); a.user = "alice"
    local b = newProcess("client", "joueur B"); b.user = "bob"
    CLIENTS = { a, b }
    a:boot(); b:boot()
    loadPlan(server, sp); loadPlan(a, sp); loadPlan(b, sp)
    server:advance(12)
    -- 0.6.0 (banc du 14/12/2026) : le chargement part avec la remorque neuve (paquet complet du véhicule) ; un
    -- sendAddItemToContainer du même tick arrive chez le joueur avant le véhicule (« sendItemsToContainer: invalid
    -- vehicle id », une ligne par objet)
    local early, _, tl0 = 0, convoyOf(server)
    for _, m in ipairs(a.inbox) do if m.kind == "addItem" and tl0[1] and m.owner == tl0[1] then early = early + 1 end end
    check(tl0[1] and early == 0, "chargement : aucun envoi objet par objet vers le coffre de la remorque neuve (" .. early .. ")")
    flush()
    local trS, tlS = convoyOf(server)
    check(#trS == 1 and #tlS == 1 and trS[1]:getVehicleTowing() == tlS[1] and server.towed[trS[1]._id] == tlS[1]._id,
        "serveur : convoi posé et attelé (table des attelages du serveur)")
    for _, cl in ipairs({ a, b }) do
        local seen, why = clientSeesHitched(cl)
        check(seen, cl.name .. " : voit le convoi attelé (" .. why .. ")")
        check(#(convoyOf(cl)) == 1 and #(pieces(cl, "KV_prop")) == 0, cl.name .. " : pas de camion statique")
    end
    local late = newProcess("client", "joueur C, plus tard"); late.user = "carol"
    late:boot()
    loadPlan(late, sp)
    connectLate(server, late)
    flush()
    local seenC, whyC = clientSeesHitched(late)
    check(seenC, "joueur arrivé plus tard : voit le convoi attelé (" .. whyC .. ")")
    check(#VEHICLE_ERRORS == 0, "appels interdits : " .. table.concat(VEHICLE_ERRORS, ", "))
    noErrorLogged(server, "serveur convoi")
    ok("multijoueur : le serveur seul pose et attelle ; les deux joueurs reçoivent les véhicules et l'attelage ; un joueur " ..
        "qui arrive plus tard reçoit la table des attelages à sa connexion et voit le convoi attelé")

    -- 6. menu de debug « Convoy » : solo -debug, administrateur sur un serveur, joueur ordinaire refusé
    resetWorld()
    local sd = newProcess("solo", "debug convoi")
    sd:boot()
    sd.debug = true
    loadArea(sd, 100, 100, 25)
    local pd = newPlayer(sd, "solo", 100, 100, 0, 0)
    sd.players = { pd }
    -- en solo, la commande va quand même au « serveur » du même jeu (SinglePlayerClient.sendClientCommand ->
    -- SinglePlayerServer.receiveClientCommand -> OnClientCommand, au passage suivant : comme dev/test_saucer.lua)
    local queued = {}
    sd.env.sendClientCommand = function(player, module, cmd, args)
        table.insert(queued, { player, module, cmd, netcopy(args) })
    end
    local menu = newMenu()
    sd:fire("OnFillWorldObjectContextMenu", 0, menu, { { getSquare = function() return sqAt(sd, 100, 100) end } }, false)
    local conv
    for _, o in ipairs(menu._options[1].subMenu._options) do if o.name == "Convoy" then conv = o end end
    check(conv and #conv.subMenu._options == 7, "[KV debug] > Convoy : 4 sens de marche, tracteur seul, remorque seule, s'asseoir au volant")
    local south
    for _, o in ipairs(conv.subMenu._options) do if o.name:find("south") then south = o end end
    south.onSelect(south.target, table.unpack(south.params))
    for _, q in ipairs(queued) do sd:fire("OnClientCommand", q[2], q[3], q[1], q[4]) end
    sd:advance(1)
    local trD, tlD = convoyOf(sd)
    check(#trD == 1 and #tlD == 1 and trD[1]:getVehicleTowing() == tlD[1] and trD[1]._x == 100 and trD[1]._y == 95
        and tlD[1]._y == 86, "debug (solo) : convoi attelé, l'avant du tracteur à la case visée, vers le sud")
    check(#pd._said == 1 and pd._said[1]:find("hitched", 1, true), "debug (solo) : le personnage dit le résultat")
    -- 0.4.0 : le tracteur seul, puis la remorque seule (essai de conduite)
    local alone = {}
    for _, o in ipairs(conv.subMenu._options) do
        if o.name:find("tractor alone", 1, true) then alone.tractor = o elseif o.name:find("trailer alone", 1, true) then alone.trailer = o end
    end
    queued = {}
    alone.tractor.onSelect(alone.tractor.target, table.unpack(alone.tractor.params))
    for _, q in ipairs(queued) do sd:fire("OnClientCommand", q[2], q[3], q[1], q[4]) end
    sd:advance(1)
    local trA, tlA = convoyOf(sd)
    check(#trA == 2 and #tlA == 1 and trA[2]:getVehicleTowing() == nil and logged(sd, "convoy: tractor alone at"),
        "debug (solo) : le tracteur seul, sans remorque attelée")
    check(trA[2]._hotwired == true and trA[2]._hotwiredBroken == false and trA[1]._hotwired == true,
        "debug (solo) : les tracteurs posés par le menu de debug sont démarrés aux fils (0.4.0)")
    queued = {}
    alone.trailer.onSelect(alone.trailer.target, table.unpack(alone.trailer.params))
    for _, q in ipairs(queued) do sd:fire("OnClientCommand", q[2], q[3], q[1], q[4]) end
    sd:advance(1)
    local trB, tlB = convoyOf(sd)
    check(#trB == 2 and #tlB == 2 and logged(sd, "convoy: trailer alone at"), "debug (solo) : la remorque seule")
    -- 0.4.0, ESSAI : s'asseoir au volant du tracteur qui tire la remorque proche, sans passer par la porte
    local sit
    for _, o in ipairs(conv.subMenu._options) do if o.name:find("sit at the wheel", 1, true) then sit = o end end
    sd.env.ISTimedActionQueue = sd.env.ISTimedActionQueue or { clear = function() end }
    local entered = {}
    sd.env.triggerEvent = sd.env.triggerEvent or function(name, chr) table.insert(entered, name) end
    pd._near = tlD[1]
    sit.onSelect(sit.target, table.unpack(sit.params))
    check(trD[1]._seats and trD[1]._seats[0] == pd and pd._vehicle == trD[1] and trD[1]._charPos == "inside"
        and entered[1] == "OnEnterVehicle" and logged(sd, "convoy enter: debug sit -> true"),
        "debug : assis au volant du tracteur qui tire la remorque proche (comme ISEnterVehicle)")
    local said = #pd._said
    sit.onSelect(sit.target, table.unpack(sit.params))
    check(#pd._said == said, "debug : déjà dans un véhicule : rien")
    pd._vehicle, trD[1]._seats, pd._near = nil, nil, nil
    sit.onSelect(sit.target, table.unpack(sit.params))
    check(pd._said[#pd._said] == "No army tractor within 4 squares", "debug : pas de tracteur proche : le personnage le dit")
    resetWorld()
    local srv = newProcess("server", "serveur debug convoi")
    SERVER = srv
    srv:boot()
    srv.debug = true
    local adm = newProcess("client", "admin"); adm.user = "root"
    local bobC = newProcess("client", "bob"); bobC.user = "bob"; bobC.debug = true
    CLIENTS = { adm, bobC }
    adm:boot(); bobC:boot()
    loadArea(srv, 100, 100, 25); loadArea(adm, 100, 100, 25); loadArea(bobC, 100, 100, 25)
    local root = newPlayer(srv, "root", 100, 100, 7)
    root._caps = { UseBrushToolManager = true }
    local sBob = newPlayer(srv, "bob", 102, 100, 8)
    srv.players = { root, sBob }
    adm.players = { newPlayer(adm, "root", 100, 100, 7) }
    bobC.players = { newPlayer(bobC, "bob", 102, 100, 8) }
    bobC.env.sendClientCommand(bobC.players[1], "KnoxVisitor", "convoyDebug", { x = 102, y = 100, heading = "S" })
    flush()
    check(#(convoyOf(srv)) == 0 and logged(srv, "debug command refused for bob"), "serveur -debug : un joueur sans droit ne pose pas de convoi")
    adm.env.sendClientCommand(adm.players[1], "KnoxVisitor", "convoyDebug", { x = 100, y = 100, heading = "E" })
    flush()
    local trA, tlA = convoyOf(srv)
    check(#trA == 1 and #tlA == 1 and trA[1]:getVehicleTowing() == tlA[1] and trA[1]._x == 95 and tlA[1]._x == 86 and trA[1]._yaw == 90,
        "debug (administrateur) : convoi attelé vers l'est, posé par le serveur")
    local seenA = clientSeesHitched(adm)
    check(seenA and #adm.players[1]._said == 1, "debug (administrateur) : son jeu voit le convoi attelé et dit la réponse")
    check(#VEHICLE_ERRORS == 0, "appels interdits : " .. table.concat(VEHICLE_ERRORS, ", "))
    ok("menu [KV debug] > Convoy : convoi attelé près du joueur (solo -debug, administrateur), refusé à un joueur ordinaire " ..
        "même sur un serveur -debug")
end)

-- 0.7.2 : relecture du 26/12/2026 par situations de jeu. Ce qui a quitté sa place avant l'arrêt brutal n'est pas reposé.
scenario("arrêt brutal (0.7.2) : convoi emmené, véhicules partis et caisse K-7 enlevée pas reposés ; joueur mort près de la caisse", function()
    local function units(proc)
        local out = {}
        for _, sq in pairs(proc.world.squares) do
            for k in pairs(sq._md or {}) do if k:sub(1, 8) == "KV_unit_" then out[k] = (out[k] or 0) + 1 end end
        end
        return out
    end
    local function crates(proc)
        local n = 0
        for _, sq in pairs(proc.world.squares) do
            for _, o in ipairs(sq._objects) do if o._md and o._md.KV_K7 then n = n + 1 end end
        end
        return n
    end
    -- le même monde (carte enregistrée), un autre ModData global, ces véhicules seulement
    local function restart(old, moddata, vehicles)
        local q = newProcess(old.kind, old.kind .. " : après l'arrêt brutal")
        if old.kind == "server" then SERVER = q end
        q.moddata, q.world, q.vehicles = deepcopy(moddata), old.world, vehicles
        for _, sq in pairs(old.world.squares) do sq._proc = q end
        q:boot()
        q:advance(12)
        return q
    end
    for _, kind in ipairs({ "solo", "server" }) do
        resetWorld()
        local a = newProcess(kind, kind .. " : avant")
        if kind == "server" then SERVER = a end
        forceSpot(a, "G")
        a:boot()
        local fresh = deepcopy(a.moddata)
        local plan = planOf(a)
        loadPlan(a, plan)
        a:advance(12)
        local d = siteOf(a)
        local nV, marks = #a.vehicles, units(a)
        local kx, ky = d.k7.x, d.k7.y
        local nUnits = 0
        for _, u in ipairs(plan.units) do
            local m = marks["KV_unit_" .. u.id]
            if u.kind == "convoy" or u.kind == "vehicle" or u.kind == "k7" then
                nUnits = nUnits + 1
                check(m == #u.keys, kind .. " : " .. u.id .. " marqué sur ses " .. #u.keys .. " cases (" .. tostring(m) .. ")")
            else
                check(m == nil, kind .. " : " .. u.id .. " (" .. u.kind .. ") a déjà sa propre marque")
            end
        end
        check(nV > 2 and nUnits >= 3, kind .. " : convoi, véhicules et caisse posés (" .. nV .. ", " .. nUnits .. ")")
        -- 1. le convoi emmené loin : il ne revient pas, les autres véhicules non plus
        local tr, tl = convoyOf(a)
        local left = {}
        for _, v in ipairs(a.vehicles) do if v ~= tr[1] and v ~= tl[1] then table.insert(left, v) end end
        check(#left == nV - 2, kind .. " : convoi emmené")
        local q = restart(a, fresh, left)
        check(#q.vehicles == nV - 2 and #(convoyOf(q)) == 0, kind .. " : convoi pas reposé (" .. #q.vehicles .. "/" .. (nV - 2) .. ")")
        check(logged(q, "convoy placed before, gone since"), kind .. " : dit dans le journal")
        -- 2. une seule case marquée enregistrée (les autres morceaux de carte revenus d'avant) : elle suffit
        for _, u in ipairs(plan.units) do
            for i, k in ipairs(u.keys) do
                local op = plan.squares[k]
                if i > 1 then a.world.squares[key(op.x, op.y, plan.z or 0)]._md["KV_unit_" .. u.id] = nil end
            end
        end
        q = restart(a, fresh, {})
        check(#q.vehicles == 0, kind .. " : une case marquée suffit (" .. #q.vehicles .. " véhicules reposés)")
        -- 3. site d'avant la 0.7.2 (aucune marque) : arrêt brutal, tout encore sur place : rien en double, et marqué
        local function unmark()
            for _, sq in pairs(a.world.squares) do
                for k in pairs(sq._md or {}) do if k:sub(1, 8) == "KV_unit_" then sq._md[k] = nil end end
            end
        end
        unmark()
        local all = {}
        for _, v in ipairs(a.vehicles) do table.insert(all, v) end
        q = restart(a, fresh, all)
        check(#q.vehicles == nV and crates(q) == 1, kind .. " : site d'avant, tout sur place : rien en double (" .. #q.vehicles .. "/" .. nV .. ")")
        check(logged(q, "convoy already there") or logged(q, "convoy: a vehicle is already there"), kind .. " : convoi vu sur place")
        -- ModData global intact : marqué au chargement, puis arrêt brutal
        unmark()
        q = restart(a, a.moddata, left)
        local again = units(q)
        for k, n in pairs(marks) do check(again[k] == n, kind .. " : site d'avant, " .. k .. " marqué au chargement") end
        q = restart(a, fresh, left)
        check(#q.vehicles == nV - 2, kind .. " : site d'avant, convoi pas reposé")
        for _, u in ipairs(plan.units) do
            if u.kind == "convoy" or u.kind == "vehicle" or u.kind == "k7" then
                for _, k in ipairs(u.keys) do
                    local op = plan.squares[k]
                    check(a.world.squares[key(op.x, op.y, plan.z or 0)]._hot, kind .. " : " .. u.id .. " : marque enregistrée sans attendre")
                end
            end
        end
        -- 3 bis. le morceau de carte de la caisse perdu (ni caisse ni marque « crate »), une marque simple d'à côté gardée : la
        -- caisse est reposée (sans elle, plus jamais de Rayon, de Lame ni de Coeur dans ce monde)
        do
            local csq0 = a.world.squares[key(kx, ky, plan.z or 0)]
            local objects, mark = {}, csq0._md.KV_unit_k7
            check(mark == "crate", kind .. " : marque de la caisse sur sa case")
            for i, o in ipairs(csq0._objects) do objects[i] = o end
            for i = #csq0._objects, 1, -1 do if csq0._objects[i]._md and csq0._objects[i]._md.KV_K7 then table.remove(csq0._objects, i) end end
            csq0._md.KV_unit_k7 = nil
            q = restart(a, fresh, left)
            check(crates(q) == 1 and siteOf(q).k7 ~= nil, kind .. " : morceau de la caisse perdu : caisse reposée (" .. crates(q) .. ")")
            for _, sq in pairs(a.world.squares) do
                for i = #sq._objects, 1, -1 do if sq._objects[i]._md and sq._objects[i]._md.KV_K7 then table.remove(sq._objects, i) end end
                if sq._md and sq._md.KV_unit_k7 then sq._md.KV_unit_k7 = true end
            end
            csq0._md.KV_unit_k7 = "crate"
            csq0._objects = objects
        end
        -- 3 ter. site d'avant la 0.7.2, caisse déjà enlevée, objets déjà donnés, personne ne passe à côté avant l'arrêt brutal
        do
            local csq0 = a.world.squares[key(kx, ky, plan.z or 0)]
            local objects, given = {}, csq0._md.KV_given
            for i, o in ipairs(csq0._objects) do objects[i] = o end
            for i = #csq0._objects, 1, -1 do if csq0._objects[i]._md and csq0._objects[i]._md.KV_K7 then table.remove(csq0._objects, i) end end
            unmark()
            csq0._md.KV_given = nil
            local old = deepcopy(a.moddata)
            for _, t in pairs(old) do if type(t) == "table" and t.k7 then t.givenCore = { world = true } end end
            q = restart(a, old, left)
            check(csq0._md.KV_given and csq0._md.KV_given.givenCore and csq0._md.KV_given.givenCore.world,
                kind .. " : site d'avant : « déjà donné » noté sur la case sans passage d'un joueur")
            csq0._md.KV_given = given
            csq0._objects = objects
        end
        q = restart(a, fresh, left)
        -- 4. la caisse vidée puis enlevée du monde : ni caisse, ni 2e Rayon, Lame ou Coeur ; un nouveau compte a les siens
        local p = newPlayer(q, "alice", kx + 1.5, ky + 0.5, 3, 0)
        q.players = { p }
        p._dead = true
        q:advance(2)
        check(k7Has(k7Container(q), 0, 0, 0) and k7Has(p._inv, 0, 0, 0) and not next(siteOf(q).given),
            kind .. " : rien à un joueur mort près de la caisse, rien de noté")
        p._dead = false
        q:advance(2)
        local where = kind == "solo" and k7Container(q) or p._inv
        check(countType(where, "KnoxVisitor.VisitorRay") == 1 and countType(where, "KnoxVisitor.VisitorBlade") == 1
            and countType(k7Container(q), "KnoxVisitor.VisitorCore") == 1, kind .. " : vivant, il reçoit les siens")
        local csq = q.world.squares[key(kx, ky, plan.z or 0)]
        for i = #csq._objects, 1, -1 do if csq._objects[i]._md and csq._objects[i]._md.KV_K7 then table.remove(csq._objects, i) end end
        check(crates(q) == 0, kind .. " : caisse enlevée")
        q = restart(q, fresh, left)
        check(crates(q) == 0, kind .. " : caisse pas reposée")
        local k7 = siteOf(q).k7
        check(k7 ~= nil and k7.x == kx and k7.y == ky, kind .. " : sa place retrouvée")
        local p2 = newPlayer(q, "alice", kx + 1.5, ky + 0.5, 3, 0)
        q.players = { p2 }
        q:advance(3)
        check(k7Has(p2._inv, 0, 0, 0) and countType({ _items = csq._items or {} }, "KnoxVisitor.VisitorRay") == 0 and crates(q) == 0, kind .. " : rien de redonné à alice")
        if kind == "server" then
            local bob = newPlayer(q, "bob", kx + 1.5, ky + 0.5, 4, 0)
            q.players = { bob }
            q:advance(2)
            check(k7Has(bob._inv, 1, 1, 0), "server : bob, nouveau, reçoit son Rayon et sa Lame, pas de 2e Coeur")
        end
    end
    SERVER = nil
    ok("arrêt brutal, ModData global perdu : convoi emmené, véhicules partis et caisse K-7 enlevée pas reposés (marque " ..
        "KV_unit_ des cases, une seule suffit ; site d'avant la 0.7.2 marqué au chargement) ; « déjà donné » gardé par la case ; joueur mort ignoré")
end)

scenario("toit de la baraque (0.1.2) : après la baraque, une seule fois, le plancher d'un joueur reste, arrêt brutal", function()
    resetWorld()
    local solo = newProcess("solo", "toit")
    solo:boot()
    local plan = planOf(solo)
    check(plan.spot == "B" and plan.side == "N" and plan.size == "L", "endroit B (graine du banc), entrée au nord : plan tourné")
    local roof
    for _, u in ipairs(plan.units) do if u.kind == "roof" and u.sprite == ROOF_TILE then roof = u end end
    -- un joueur a déjà un plancher à l'étage, au-dessus d'une case de la baraque
    local op1 = plan.squares[roof.keys[1]]
    local up = newSquare(solo, op1.x, op1.y, 1)
    local mine = newObject(solo, up, "carpentry_02_57")
    mine._floor = true
    up._objects[1] = mine
    solo.world.squares[key(op1.x, op1.y, 1)] = up
    -- la baraque chargée en partie seulement : ses cases chargées se construisent, le toit attend
    local op2 = plan.squares[roof.keys[25]]
    loadRect(solo, op2.x - 1, op2.y - 1, op2.x + 1, op2.y + 1)
    solo:advance(5)
    check(sqAt(solo, op2.x, op2.y)._md.KV_sq == 1 and #roofTiles(solo) == 0, "baraque pas toute construite : pas encore de toit")
    loadPlan(solo, plan, 3)
    solo:advance(12)
    checkRoof(solo, plan, 24, "toit")
    check(up._objects[1] == mine and #up._objects == 1, "le plancher du joueur reste, rien par-dessus")
    for _, k in ipairs(roof.keys) do
        local below = sqAt(solo, plan.squares[k].x, plan.squares[k].y)
        check(below._md.KV_roof, "case du bas marquée KV_roof")
    end
    local rebuilt, inRoof = 0, {}
    for _, k in ipairs(roof.keys) do inRoof[k] = true end
    for _, sq in pairs(solo.world.squares) do if sq._z == 1 and sq._recalc and inRoof[sq._x .. "," .. sq._y] then rebuilt = rebuilt + 1 end end
    check(rebuilt == 24, "voisins recalculés après chaque tuile (RecalcAllWithNeighbours)")
    -- le joueur démonte une tuile ; arrêt brutal : le ModData global est perdu, la carte (et ses marques) reste
    local tiles = roofTiles(solo)
    table.remove(tiles[1]._sq._objects, 1)
    local world, vehicles = solo.world, solo.vehicles
    local again = newProcess("solo", "après un arrêt brutal")
    again.world, again.vehicles = world, vehicles
    for _, sq in pairs(world.squares) do sq._proc = again end
    again:boot()
    for _, sq in pairs(world.squares) do again:fire("LoadGridsquare", sq) end
    again:advance(15)
    local after, perSquare = roofTiles(again)
    check(siteOf(again).units.roof1 and #after == 23 and perSquare == 1, "arrêt brutal : rien de reposé, la tuile démontée " ..
        "ne revient pas (" .. #after .. ")")
    ok("toit (0.1.2) : posé quand toute la baraque est construite (pas avant), à z = 1, une tuile par case ; le plancher " ..
        "d'un joueur à l'étage reste ; après un arrêt brutal (ModData global perdu), rien de reposé (marque KV_roof)")
end)

scenario("piste libre (revue M-6) : 3 cases pour les véhicules, 9 endroits, en miroir ou non, taille L", function()
    -- 0.6.5 : ce que la réserve des rampes baissées (P.RAMP_LANDING, plan.convoy.landing) retire d'un plan. build() refait
    -- le même plan ; refait sans la réserve, il est comparé case par case : une case qui change doit être sous les rampes,
    -- et n'y perdre que des bords heras ou de sacs de sable, des gabions (P.HESCO) et des panneaux ; rien n'y reste. Renvoie les objets, bords
    -- et panneaux retirés (comptés comme le test de la piste) et la liste des fautes.
    local function landingDrop(P, plan, build)
        local saved = P.RAMP_LANDING
        P.RAMP_LANDING = 0
        local bare = build()
        P.RAMP_LANDING = saved
        local land, drop = {}, { objs = 0, fence = 0, signs = 0, n = 0, bad = {} }
        for _, k in ipairs(plan.convoy and plan.convoy.landing or {}) do land[k] = true end
        local ok = {}
        for _, s in ipairs(P.EDGES.heras.N) do ok[s] = true end
        for _, s in ipairs(P.EDGES.heras.W) do ok[s] = true end
        ok[P.EDGES.heras.corner] = true
        for _, s in ipairs(P.EDGES.sandbag.N) do ok[s] = true end
        for _, s in ipairs(P.EDGES.sandbag.W) do ok[s] = true end
        ok[P.EDGES.sandbag.corner] = true
        for _, s in ipairs(P.HESCO) do ok[s] = true end
        for _, kind in pairs(P.SIGNS) do for _, list in pairs(kind) do for _, s in ipairs(list) do ok[s] = true end end end
        local function sig(op)
            local t = {}
            for _, o in ipairs(op and op.objs or {}) do table.insert(t, o.sprite .. ":" .. tostring(o.edge)) end
            table.sort(t)
            return table.concat(t, ";")
        end
        for k, op in pairs(bare.squares) do
            local now = plan.squares[k]
            if land[k] then
                if now and now.objs then table.insert(drop.bad, k .. " : " .. now.objs[1].sprite .. " reste sous les rampes") end
                for _, o in ipairs(op.objs or {}) do
                    drop.n = drop.n + 1
                    if not ok[o.sprite] then table.insert(drop.bad, k .. " : " .. o.sprite .. " retiré sous les rampes") end
                    if o.edge then
                        if o.edge ~= "P" and not o.bld then drop.fence = drop.fence + #o.edge end
                    elseif o.sign then drop.signs = drop.signs + 1
                    elseif not o.sprite:find("^d_generic_1_") then drop.objs = drop.objs + 1 end
                end
            elseif sig(op) ~= sig(now) then
                -- l'autre moitié d'une pancarte de 2 cases (posée en entier ou pas du tout), sur une case voisine
                local near, only = false, true
                for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                    if land[(op.x + d[1]) .. "," .. (op.y + d[2])] then near = true end
                end
                local keep = {}
                for _, o in ipairs(op.objs or {}) do
                    if o.sign then
                        drop.signs = drop.signs + 1
                        drop.n = drop.n + 1
                    else table.insert(keep, o) end
                end
                if sig({ objs = keep }) ~= sig(now) then only = false end
                if not (near and only) then
                    table.insert(drop.bad, k .. " : change hors des rampes (" .. sig(op) .. " -> " .. sig(now) .. ")")
                end
            end
        end
        return drop
    end
    resetWorld()
    local solo = newProcess("solo", "piste"):boot()
    local KVp = solo.env.KnoxVisitor
    local P = KVp.Site.Plan
    local ref = nil
    local combos = 0
    local landingDrops, landingSpots = 0, {}
    for _, spot in ipairs(KVp.Site.SPOTS) do
        for _, mirror in ipairs({ false, true }) do
            for _, convoy in ipairs({ "props", "vehicles", "none" }) do
                local saved = P.POST_MIRROR[spot.id]
                P.POST_MIRROR[spot.id] = mirror
                local plan = P.build(spot.id, "L", 120, { saucer = KVp.Saucer, post = true, postZombies = 60, props = KVp.Props, convoy = convoy })
                P.POST_MIRROR[spot.id] = saved
                local tag = spot.id .. (mirror and " miroir " or " ") .. convoy
                check(plan.post.mirror == mirror, tag .. " : miroir")
                -- la piste : 3 cases de large (losange en diagonale, plus la rangée du côté (sy, -sx) depuis la 0.4.0 :
                -- bords de la piste, version A), comme le plan (KV_SitePlan.lua, « onRoad ») ; la 4e rangée reste libre aussi
                local road = KVp.Site.ROUTES[spot.id].L.road
                local band, nBand = {}, 0
                local function add(x, y) local k = x .. "," .. y; if not band[k] then band[k] = true; nBand = nBand + 1 end end
                for i = 1, #road - 1 do
                    local ax, ay, bx, by = road[i][1], road[i][2], road[i + 1][1], road[i + 1][2]
                    local sx = (bx > ax and 1) or (bx < ax and -1) or 0
                    local sy = (by > ay and 1) or (by < ay and -1) or 0
                    for st = 0, math.max(math.abs(bx - ax), math.abs(by - ay)) do
                        local px, py = ax + sx * st, ay + sy * st
                        for o = -1, 1 do
                            if sx ~= 0 and sy ~= 0 then add(px + o, py); add(px, py + o); add(px + sy, py - sx)
                            elseif sx ~= 0 then add(px, py + o)
                            else add(px + o, py) end
                        end
                    end
                end
                local unitOf = {}
                for _, u in ipairs(plan.units) do for _, k in ipairs(u.keys) do unitOf[k] = u.kind end end
                for k in pairs(band) do
                    local op = plan.squares[k]
                    check(op and op.floor and op.floor.base, tag .. " : piste sans terre en " .. k)
                    -- 0.4.0 : les cônes du barrage de police sont sur la bouche de la piste, voulus : un véhicule les
                    -- renverse (HitByCar, ni solid ni StopCar : scénario « barrage ») ; rien d'autre
                    local objs = nil
                    for _, o in ipairs(op.objs or {}) do
                        if not (o.rb and o.sprite:find("^street_decoration_01_2[67]$")) then objs = objs or {}; table.insert(objs, o) end
                    end
                    check(not objs and not op.props and not op.saucer and not op.reserved and not unitOf[k],
                        tag .. " : piste bouchée en " .. k .. " (" .. tostring(objs and objs[1].sprite or op.props and "camion" or
                        op.saucer and "soucoupe" or op.reserved or unitOf[k]) .. ")")
                end
                -- aucun véhicule du plan sur la place du camion ; rien de supprimé en silence (mêmes objets partout)
                for _, u in ipairs(plan.units) do
                    if u.kind == "vehicle" then
                        for _, k in ipairs(u.keys) do
                            check(not plan.squares[k].props and plan.squares[k].reserved ~= "convoy", tag .. " : véhicule sur le camion en " .. k)
                        end
                    end
                end
                -- objets (hors bords et panneaux), bords comptés par côté (un coin = 2 : selon la rotation, deux bords
                -- d'une case deviennent un coin), panneaux ; les poteaux seuls dépendent de la rotation (règle des points)
                local objs, fence, gate, signs = 0, 0, 0, 0
                for _, op in pairs(plan.squares) do
                    for _, o in ipairs(op.objs or {}) do
                        if o.rb then                     -- 0.4.0 : le barrage (sauté à A, où le poste va jusqu'à la route)
                        elseif o.edge then
                            if o.edge ~= "P" and not o.bld then fence = fence + #o.edge end   -- guérite : selon la rotation
                        elseif o.sign then signs = signs + 1
                        elseif not o.sprite:find("^d_generic_1_") then objs = objs + 1 end   -- décor du cratère : selon l'endroit
                        if o.sprite:find("^fixtures_doors_fences_01_") then gate = gate + 1 end
                    end
                end
                -- 0.6.5 : sous les rampes baissées du convoi en véhicules, des morceaux du cordon retirés exprès
                if convoy == "vehicles" then
                    local drop = landingDrop(P, plan, function()
                        P.POST_MIRROR[spot.id] = mirror
                        local p2 = P.build(spot.id, "L", 120, { saucer = KVp.Saucer, post = true, postZombies = 60, props = KVp.Props,
                            convoy = convoy })
                        P.POST_MIRROR[spot.id] = saved
                        return p2
                    end)
                    check(#drop.bad == 0, tag .. " : sous les rampes, " .. tostring(drop.bad[1]))
                    check(#(plan.convoy.landing or {}) == 12, tag .. " : 12 cases sous les rampes (" .. #(plan.convoy.landing or {}) .. ")")
                    objs, fence, signs = objs + drop.objs, fence + drop.fence, signs + drop.signs
                    landingDrops = landingDrops + drop.n
                    if drop.n > 0 then table.insert(landingSpots, tag) end
                end
                ref = ref or { objs = objs, fence = fence, signs = signs }
                check(gate == 2 and fence == ref.fence and objs == ref.objs and signs == ref.signs,
                    tag .. " : bords, portail, panneaux et objets au complet (" .. objs .. "/" .. ref.objs .. ", bords " .. fence ..
                    "/" .. ref.fence .. ", panneaux " .. signs .. "/" .. ref.signs .. ", portail " .. gate .. ")")
                if convoy == "props" then
                    check(plan.truck == "props" and plan.convoy and plan.convoy.squares > 60, tag .. " : camion posé")
                elseif convoy == "vehicles" then
                    -- 0.2.0 : les deux véhicules (boîtes des scripts, lacet exact) dans la voie réservée, jamais sur la piste
                    local unit = convoyUnit(plan)
                    local S = srvOf(solo)
                    local L = S.convoyLayout(unit.fx, unit.fy, unit.heading)
                    local yaw = S.HEADINGS[unit.heading][4]
                    local fake = { { _script = "Base.KV_ArmyTractor", _x = L.tractor[1], _y = L.tractor[2], _yaw = yaw },
                                   { _script = "Base.KV_ArmyLowboyTrailer", _x = L.trailer[1], _y = L.trailer[2], _yaw = yaw } }
                    footprintInLane(tag, solo, unit, fake)
                    for _, v in ipairs(fake) do
                        local c = vehicleCorners(v)
                        for k in pairs(band) do
                            local bx, by = k:match("^(-?%d+),(-?%d+)$")
                            bx, by = tonumber(bx), tonumber(by)
                            check(not insidePoly(c, bx + 0.5, by + 0.5), tag .. " : " .. v._script .. " sur la piste en " .. k)
                        end
                    end
                end
                combos = combos + 1
            end
        end
    end
    ok("piste libre : 3 cases sans rien dessus de la route à l'entrée, " .. combos .. " plans L (9 endroits, miroir ou non, " ..
        "camion en accessoire, en véhicules ou moitié B au sol) ; grillage, portail et objets au complet ; le convoi en " ..
        "véhicules tient dans sa voie, hors de la piste ; sous ses rampes baissées (0.6.5), " .. landingDrops ..
        " morceau(x) du cordon retiré(s) exprès (" .. (#landingSpots > 0 and table.concat(landingSpots, ", ") or "aucun") ..
        "), rien d'autre")
end)

---------------------------------------------------------------------------------------------------
-- Finition du camp (0.1.2) : version B « Grillage de Louisville » choisie par le joueur le 01/12/2026, ses 14
-- corrections (C1 à C14 de l'étude finition/R_finition.md) et la demande du joueur, qui passe avant : l'entrée est une
-- porte de chantier grande ouverte (battants rabattus le long de la clôture), un couloir libre d'au moins 5 cases va de
-- la piste au cratère, avec des ornières de terre ; rien dedans (ni chicane, ni nid, ni gabion, ni cône, ni panneau).
local FENCE_FAM = { heras = true, wire = true, fence_cl = true, fence_cl_burnt = true, gate_cl = true, sandbag = true }
local CROSS_FAM = { heras = true, wire = true }          -- clôtures qui ne passent jamais sous un grand objet (C12)
local DESORDRE = { "^trash_01_", "^trashcontainers_01_2[467]$", "^construction_01_5$", "^location_military_knox_01_0$",
                   "^location_business_machinery_01_4[08]$" }
local function anyMatch(s, list) for _, pt in ipairs(list) do if s:find(pt) then return true end end return false end
-- case du monde -> repère local du plan (inverse de P.rot)
local function toLocal(plan, x, y)
    local dx, dy = x - plan.x, y - plan.y
    if plan.side == "N" then return -dx, -dy elseif plan.side == "E" then return -dy, dx elseif plan.side == "W" then return dy, -dx end
    return dx, dy
end
-- la famille du bord entre deux cases voisines du monde (N : case du sud ; W : case de l'est)
local function edgeBetween(plan, x1, y1, x2, y2)
    local x, y, sd = math.max(x1, x2), math.max(y1, y2), (x1 == x2) and "N" or "W"
    local op = plan.squares[x .. "," .. y]
    return op and op.edges and op.edges[sd]
end
local function localEdge(plan, u1, v1, u2, v2)
    local x1, y1 = plan.world(u1, v1)
    local x2, y2 = plan.world(u2, v2)
    return edgeBetween(plan, x1, y1, x2, y2)
end
local function what(op, unit)
    if not op then return "case absente" end
    return tostring(op.objs and op.objs[1].sprite or op.reserved or op.props and "camion" or op.saucer and "soucoupe" or unit)
end

-- Tous les contrôles d'un plan. st : cumuls (largeurs, zombies, poteaux...). natural : endroit et côté d'origine (la
-- piste du monde arrive au bout du couloir).
local function finitionChecks(P, Site, plan, tag, st, natural)
    -- 0.6.5 : un bord entre deux cases du repère local dont l'une est sous les rampes baissées du convoi (plan.convoy.landing) :
    -- le cordon y est ouvert exprès (KV_SitePlan.lua, réserve « ramps »)
    local function underRamps(plan, u1, v1, u2, v2)
        local land = plan.convoy and plan.convoy.landing
        if not land then return false end
        local x1, y1 = plan.world(u1, v1)
        local x2, y2 = plan.world(u2, v2)
        for _, k in ipairs(land) do
            if k == x1 .. "," .. y1 or k == x2 .. "," .. y2 then return true end
        end
        return false
    end
    local layout = Site.LAYOUTS[plan.size]
    local c, cor, sq = layout.cordon, layout.corridor, plan.squares
    local unitOf = {}
    for _, un in ipairs(plan.units) do for _, k in ipairs(un.keys) do unitOf[k] = un.kind end end
    local function L(u, v) local x, y = plan.world(u, v); return sq[x .. "," .. y], x .. "," .. y end
    -- 1. le couloir : de la piste au cratère, au moins 5 cases, rien dessus, en ornières de terre
    check(cor and cor[3] - cor[1] + 1 >= 5 and cor[4] == c + 2 and cor[1] + cor[3] == 0, tag .. " : couloir de 5 cases, dans l'axe, jusqu'à la piste")
    for v = cor[2], cor[4] do
        for u = cor[1], cor[3] do
            local op, k = L(u, v)
            check(op and op.clear and not op.objs and not op.reserved and not op.props and not op.saucer and not unitOf[k],
                tag .. " : couloir encombré en (" .. u .. "," .. v .. ") : " .. what(op, unitOf[k]))
            check(op.floor and op.floor.kind == "ruts" and op.floor.base, tag .. " : couloir sans ornières en (" .. u .. "," .. v .. ")")
        end
    end
    -- aucune clôture en travers ni le long, ni aux deux bouts (cratère, piste) ; la piste devant l'entrée : ni objet
    -- ni clôture (plus de chicane)
    for v = cor[2] - 1, cor[4] do
        for u = cor[1], cor[3] do
            local e = localEdge(plan, u, v, u, v + 1)
            check(not e, tag .. " : " .. tostring(e) .. " en travers du couloir en (" .. u .. "," .. v .. ")")
            if u < cor[3] and v >= cor[2] then
                e = localEdge(plan, u, v, u + 1, v)
                check(not e, tag .. " : " .. tostring(e) .. " dans le couloir en (" .. u .. "," .. v .. ")")
            end
        end
    end
    for v = cor[4] + 1, c + 10 do
        for u = -1, 1 do
            local op, k = L(u, v)
            check(op and not op.objs and not op.reserved and not unitOf[k], tag .. " : piste bouchée devant l'entrée en (" .. u .. "," .. v .. ") : " .. what(op, unitOf[k]))
            check(not localEdge(plan, u, v - 1, u, v) and (u == 1 or not localEdge(plan, u, v, u + 1, v)),
                tag .. " : clôture en travers de la piste (chicane) en (" .. u .. "," .. v .. ")")
        end
    end
    -- largeur libre obtenue (sur tout le couloir, symétrique autour de l'axe de la piste)
    local function freeCol(u)
        for v = cor[2], cor[4] do
            local op, k = L(u, v)
            if not op or op.objs or op.reserved or op.props or op.saucer or unitOf[k] then return false end
        end
        return true
    end
    local kk = 0
    while kk < 8 and freeCol(-kk - 1) and freeCol(kk + 1) do kk = kk + 1 end
    st.width = math.min(st.width or 99, 2 * kk + 1)
    -- 2. la porte du cordon : un seul trou, dans l'axe de la piste, aussi large que le couloir ; le reste du cordon
    -- complet (C2) ; les battants rabattus le long de la clôture, dehors
    local lo, hi = 0, 0
    check(not localEdge(plan, 0, c, 0, c + 1), tag .. " : porte fermée")
    -- 0.6.5 : le trou des rampes baissées du convoi, s'il touche la porte, n'en fait pas partie
    while lo > -c and not localEdge(plan, lo - 1, c, lo - 1, c + 1) and not underRamps(plan, lo - 1, c, lo - 1, c + 1) do lo = lo - 1 end
    while hi < c and not localEdge(plan, hi + 1, c, hi + 1, c + 1) and not underRamps(plan, hi + 1, c, hi + 1, c + 1) do hi = hi + 1 end
    check(lo == -hi and hi - lo + 1 >= cor[3] - cor[1] + 1, tag .. " : porte de " .. (hi - lo + 1) .. " cases, de " .. lo .. " à " .. hi)
    st.gate = math.min(st.gate or 99, hi - lo + 1)
    local function heras(u1, v1, u2, v2)
        if localEdge(plan, u1, v1, u2, v2) == "heras" then return true end
        if underRamps(plan, u1, v1, u2, v2) then st.landing = (st.landing or 0) + 1; return true end
        return false
    end
    for i = -c, c do
        check(heras(i, -c - 1, i, -c) and heras(-c - 1, i, -c, i) and heras(c, i, c + 1, i), tag .. " : cordon troué en " .. i)
        check((i >= lo and i <= hi) or heras(i, c, i, c + 1), tag .. " : cordon troué au sud en " .. i)
    end
    for _, u in ipairs({ lo - 3, lo - 2, lo - 1, hi + 1, hi + 2, hi + 3 }) do
        check(heras(u, c + 1, u, c + 2), tag .. " : battant de la porte pas rabattu en u = " .. u)
    end
    if layout.walls then
        local inner = false
        for _, w in ipairs(layout.walls) do if w[1] == "wire" then inner = true end end
        if inner then   -- anneau du cratère (L) : sa porte dans l'axe, au moins aussi large que le couloir (vu plus haut)
            local a, b = 0, 0
            while not localEdge(plan, a - 1, 11, a - 1, 12) do a = a - 1 end
            while not localEdge(plan, b + 1, 11, b + 1, 12) do b = b + 1 end
            check(a == -b and b - a + 1 >= cor[3] - cor[1] + 1, tag .. " : porte de l'anneau du cratère (" .. a .. ".." .. b .. ")")
        end
    end
    if natural then   -- la piste du monde arrive au bout du couloir, dans son axe
        local road = Site.ROUTES[plan.spot][plan.size].road
        local x0, y0 = plan.world(0, c + 2)
        check(road[#road][1] == x0 and road[#road][2] == y0, tag .. " : piste et couloir pas alignés")
    end
    -- 3. chaque case : C1 à C14
    local pts, nSigns, radios, ruts, fringe = {}, 0, 0, 0, 0
    for k, op in pairs(sq) do
        local u, v = toLocal(plan, op.x, op.y)
        local fenceHere, nonEdge, tableHere = false, false, false
        for _, f in pairs(op.edges or {}) do if FENCE_FAM[f] then fenceHere = true end end
        for _, o in ipairs(op.objs or {}) do
            if not o.edge and not o.sign then nonEdge = true end
            if o.sprite:find("^furniture_tables_high_") then tableHere = true end
        end
        if op.floor and op.floor.kind == "ruts" then
            ruts = ruts + 1
            if u < cor[1] or u > cor[3] then fringe = fringe + 1 end
        end
        for sd, f in pairs(op.edges or {}) do
            local E = P.EDGES[f]
            check(E ~= nil, tag .. " : famille de bord inconnue " .. tostring(f))
            if E.post or E.postN then           -- C1 : les points des familles à poteaux
                local function add(px, py, dir)
                    local pk = px .. "," .. py .. ":" .. f
                    local p = pts[pk] or { x = px, y = py, f = f, n = 0 }
                    p.n = p.n + 1; p[dir] = true; pts[pk] = p
                end
                if sd == "N" then add(op.x, op.y, "h"); add(op.x + 1, op.y, "h") else add(op.x, op.y, "v"); add(op.x, op.y + 1, "v") end
            end
            -- C12 : une clôture ne passe jamais sous une tente ni sur la place d'un véhicule
            if CROSS_FAM[f] then
                local ox, oy = (sd == "W") and op.x - 1 or op.x, (sd == "N") and op.y - 1 or op.y
                for _, other in ipairs({ op, sq[ox .. "," .. oy] }) do
                    check(other.reserved ~= "vehicle" and other.reserved ~= "convoy", tag .. " : clôture sur la place d'un véhicule en " .. k)
                    for _, o in ipairs(other.objs or {}) do check(not o.sprite:find("^camping_04_"), tag .. " : clôture sous une tente en " .. k) end
                end
            end
        end
        for _, o in ipairs(op.objs or {}) do
            local spr = o.sprite
            local num = tonumber(spr:match("_(%d+)$") or "")
            -- C1 : bonnes tuiles par côté ; coin de grillage = fencing_01_92 ; barbelé : poteau toutes les 3 cases au plus
            if o.edge and o.edge ~= "P" and not o.bld then   -- la guérite et le mirador : scénario « bâtiments » (0.1.3)
                for sd in o.edge:gmatch(".") do check(op.edges[sd], tag .. " : tuile de bord sans bord noté en " .. k) end
                local E = P.EDGES[op.edges[o.edge:sub(1, 1)]]
                if o.edge == "NW" then check(spr == E.corner, tag .. " : coin " .. spr .. " en " .. k) end
                if o.edge == "N" or o.edge == "W" then
                    local okT = spr == E.postN or spr == E.postW
                    for _, t in ipairs(E[o.edge]) do if t == spr then okT = true end end
                    check(okT, tag .. " : tuile " .. spr .. " sur un bord " .. o.edge .. " de " .. op.edges[o.edge])
                end
                if op.edges.N and op.edges.N == op.edges.W and E.corner then check(o.edge == "NW", tag .. " : deux bords sans coin en " .. k) end
                if op.edges[o.edge:sub(1, 1)] == "wire" and (spr == "fencing_01_21" or spr == "fencing_01_20") then
                    local dx, dy = (o.edge == "N") and 1 or 0, (o.edge == "W") and 1 or 0
                    local a, b = sq[(op.x - dx) .. "," .. (op.y - dy)], sq[(op.x + dx) .. "," .. (op.y + dy)]
                    local function plain(n2)
                        for _, o2 in ipairs(n2 and n2.objs or {}) do
                            if o2.edge == o.edge and (o2.sprite == "fencing_01_21" or o2.sprite == "fencing_01_20") then return true end
                        end
                        return false
                    end
                    check(not (plain(a) and plain(b)), tag .. " : barbelé sans poteau sur plus de 3 cases en " .. k)
                end
            end
            -- propriétés des tuiles du jeu (si le jeu est installé) : une tuile de bord N n'a aucune propriété de bord W ni
            -- de coin (et l'inverse), un coin a les deux, un poteau seul aucune ; un panneau est un objet mural tourné vers
            -- l'extérieur du bord (Facing S sur un bord N, Facing E sur un bord W)
            local pr = TILE_PROPS[spr]
            if pr and o.edge then
                local hasN = pr.WallN or pr.WallNTrans or pr.HoppableN or pr.DoorWallN
                local hasW = pr.WallW or pr.WallWTrans or pr.HoppableW or pr.DoorWallW
                local hasNW = pr.WallNW or pr.WallNWTrans or (pr.HoppableN and pr.HoppableW)
                check((o.edge == "N" and not hasW and not hasNW) or (o.edge == "W" and not hasN and not hasNW) or
                    (o.edge == "NW" and hasNW) or (o.edge == "P" and not hasN and not hasW and not hasNW),
                    tag .. " : tuile " .. spr .. " posée en bord " .. o.edge .. " (propriétés du jeu)")
            end
            if pr and o.sign then
                check(pr.MoveType == "WallObject" and pr.Facing == ((o.sign == "N") and "S" or "E"), tag .. " : panneau " .. spr .. " (propriétés du jeu)")
            end
            if o.edge == "P" then
                check(not op.reserved, tag .. " : poteau sur une case réservée " .. k)
                for _, o2 in ipairs(op.objs) do check(o2.edge or o2.sign or o2.decor, tag .. " : poteau seul sur une case occupée " .. k) end
            end
            -- C3 : sacs de sable = tuiles de bord seulement
            if spr:find("^carpentry_02_1[2-5]$") then check(o.edge, tag .. " : sacs de sable posés en objet (tas) en " .. k) end
            -- C4 : panneau accroché à un bord de son côté, tuile du bon sens (Facing S sur N, Facing E sur W)
            if o.sign then
                nSigns = nSigns + 1
                for _, set in pairs(P.SIGNS) do   -- pancarte de 2 cases : se lit vers +x (bord N) ou +y (bord W) du monde
                    local pair = set[o.sign]
                    if #pair == 2 and spr == pair[1] then
                        local nb = sq[(op.x + ((o.sign == "N") and 1 or 0)) .. "," .. (op.y + ((o.sign == "W") and 1 or 0))]
                        local okP = false
                        for _, o2 in ipairs(nb and nb.objs or {}) do if o2.sprite == pair[2] then okP = true end end
                        check(okP, tag .. " : pancarte " .. spr .. " coupée ou à l'envers en " .. k)
                    end
                end
                check(op.edges and op.edges[o.sign], tag .. " : panneau sans clôture en " .. k)
                check((o.sign == "N" and num >= 16 and num <= 21) or (o.sign == "W" and num >= 24 and num <= 29),
                    tag .. " : panneau " .. spr .. " mal tourné sur un bord " .. o.sign)
            end
            check(not (spr:find("^location_military_generic_01_") and num and ((num >= 16 and num <= 21) or (num >= 24 and num <= 29))) or o.sign,
                tag .. " : panneau posé seul " .. spr)
            -- C5 : projecteurs, fûts, cônes, tentes, tables, chaises jamais sur une case de clôture
            if not o.edge and not o.sign and (spr:find("^lighting_outdoor_01_") or spr:find("^street_decoration_") or
                spr:find("^camping_04_") or spr:find("^furniture_") or spr:find("^location_military_generic_01_1?[456]$")) then
                check(not fenceHere, tag .. " : " .. spr .. " sur une clôture en " .. k .. " (" .. u .. "," .. v .. ")")
            end
            -- C6 : plus de blocs de béton ; C9 : plus de comptoir, d'évier, de table de pique-nique
            check(not spr:find("^street_decoration_01_2[89]$"), tag .. " : bloc de béton " .. k)
            check(not spr:find("^location_restaurant_") and not spr:find("^fixtures_sinks_"), tag .. " : comptoir, évier ou pique-nique " .. spr)
            check(not spr:find("^furniture_tables_high_02_") or v > c + 1, tag .. " : longue table blanche dans le camp " .. k)
            -- C7 : petits cônes seulement le long de la piste, dehors (0.4.0 : ceux du barrage de police, en travers de la
            -- bouche de la piste au raccord sur la route : scénario « barrage »)
            if spr == "street_decoration_01_26" and not o.rb then
                check(v > c + 1 and math.abs(u) <= 3 and math.abs(u) >= 2, tag .. " : cône hors de l'approche en (" .. u .. "," .. v .. ")")
            end
            -- C8 : radio sur une table
            if spr == "appliances_com_01_10" then radios = radios + 1; check(tableHere, tag .. " : radio par terre en " .. k) end
            -- C13 : caisses (4 tuiles), fûts (3 tuiles)
            if spr:find("^location_military_generic_01_[0-9]$") and num ~= 6 then
                check(num == 0 or num == 1 or num == 8 or num == 9, tag .. " : caisse " .. spr)
                st["crate" .. num] = (st["crate" .. num] or 0) + 1
            end
            -- C14 : le désordre contre une structure (2 cases au plus), jamais sur une clôture
            if anyMatch(spr, DESORDRE) then
                check(not (op.edges and (CROSS_FAM[op.edges.N or ""] or CROSS_FAM[op.edges.W or ""])), tag .. " : désordre sur une clôture en " .. k)
                local near = false
                for ddx = -2, 2 do
                    for ddy = -2, 2 do
                        local n2 = sq[(op.x + ddx) .. "," .. (op.y + ddy)]
                        if n2 and n2 ~= op and (n2.reserved or n2.edges) then near = true end
                        for _, o2 in ipairs(n2 and n2 ~= op and n2.objs or {}) do
                            if not anyMatch(o2.sprite, DESORDRE) and not o2.sprite:find("^d_generic_1_") then near = true end
                        end
                    end
                end
                check(near, tag .. " : désordre au milieu de rien en (" .. u .. "," .. v .. ")")
                st.desordre = (st.desordre or 0) + 1
            end
        end
    end
    check(fringe > 0 and ruts > fringe, tag .. " : ornières sans bord irrégulier (" .. ruts .. "/" .. fringe .. ")")
    -- C13 : les fûts du plan (sorte barrel ; pas le carburant), vert clair (_6) ou vert foncé (_14, _15)
    for _, o in ipairs(layout.objects) do
        if o.kind == "barrel" then
            local op = L(o.u, o.v)
            for _, ob in ipairs(op and op.objs or {}) do
                local nb = tonumber(ob.sprite:match("^location_military_generic_01_(%d+)$") or "")
                if nb == 6 then st.barrelLight = (st.barrelLight or 0) + 1
                elseif nb == 14 or nb == 15 then st.barrelDark = (st.barrelDark or 0) + 1 end
            end
        end
    end
    -- 0.6.6 : les tas de caisses au bord du cratère (pile = true) sont tous posés, à chaque endroit et dans chaque
    -- rotation, avec le lot complet des autres caisses (crate1 à crate3) ; les trois lots y sont
    local piles, pileLots = 0, {}
    for _, o in ipairs(layout.objects) do
        if o.pile then
            local op, k = L(o.u, o.v)
            local found
            for _, ob in ipairs(op and op.objs or {}) do
                if ob.sprite:find("^location_military_generic_01_[0189]$") then found = ob end
            end
            check(found ~= nil and o.kind == "crate", tag .. " : caisse du tas absente en (" .. o.u .. "," .. o.v .. ") " .. k)
            if found then
                piles = piles + 1
                check(found.fill == "crate1" or found.fill == "crate2" or found.fill == "crate3",
                    tag .. " : caisse du tas sans le lot complet (" .. tostring(found.fill) .. ") en " .. k)
                pileLots[found.fill or "?"] = true
            end
        end
    end
    check(piles == ({ S = 4, M = 8, L = 12 })[plan.size], tag .. " : " .. piles .. " caisses dans les tas")
    check(pileLots.crate1 and pileLots.crate2 and pileLots.crate3, tag .. " : les trois lots dans les tas")
    st.piles = st.piles or {}
    st.piles[plan.size] = piles
    -- la trace est la même dans les 4 rotations et aux 9 endroits (repère local), et les abords de la porte nettoyés
    local sig = {}
    for v = cor[2], cor[4] do
        for u = cor[1] - 3, cor[3] + 3 do
            local op = L(u, v)
            sig[#sig + 1] = (op and op.floor and op.floor.kind == "ruts") and "r" or "."
            if math.abs(u) <= hi + 1 and v >= c then check(op and op.clear, tag .. " : abords de la porte pas nettoyés en (" .. u .. "," .. v .. ")") end
        end
    end
    st.rutSig = st.rutSig or {}
    st.rutSig[plan.size] = st.rutSig[plan.size] or table.concat(sig)
    check(st.rutSig[plan.size] == table.concat(sig), tag .. " : ornières différentes selon l'endroit ou la rotation")
    -- C1 : chaque bout et chaque coin d'une famille à poteaux a son poteau (sauf sur une case occupée)
    for pk, p in pairs(pts) do
        if p.n == 1 or (p.h and p.v) then
            local E = P.EDGES[p.f]
            local op = sq[p.x .. "," .. p.y]
            local has, busy = false, op ~= nil and op.reserved ~= nil
            for _, o in ipairs(op and op.objs or {}) do
                if not o.edge and not o.sign and not o.decor then busy = true end
                if (o.edge == "P" and o.sprite == E.post) or (o.edge == "NW" and op.edges.N == p.f) then has = true end
                if (o.edge == "N" or o.edge == "W") and op.edges[o.edge] == p.f and (E.postN == nil or o.sprite == E.postN or o.sprite == E.postW) then has = true end
            end
            check(has or busy, tag .. " : bout ou coin sans poteau (" .. p.f .. ") en " .. pk)
            st.points = (st.points or 0) + 1
            if not has then st.busyPoints = (st.busyPoints or 0) + 1 end
        end
    end
    -- C4 : tous les panneaux des données sont posés
    local want = 0
    for _, sg in ipairs(layout.signs or {}) do want = want + #P.SIGNS[sg[4]].N end
    if plan.post then for _, sg in ipairs(Site.POST.signs or {}) do want = want + #P.SIGNS[sg[4]].N end end
    -- 0.6.5 : sauf une pancarte dont une case est sous les rampes baissées du convoi (son bord n'y est pas posé)
    local land = {}
    for _, k in ipairs(plan.convoy and plan.convoy.landing or {}) do land[k] = true end
    local signLists = { layout.signs or {} }
    if plan.post then table.insert(signLists, P.postLayer(Site.POST, plan.post.mirror, plan.spot).signs or {}) end
    for _, list in ipairs(signLists) do
        for _, sg in ipairs(list) do
            local n2, hit = #P.SIGNS[sg[4]].N, false
            for i2 = 1, n2 do
                local du, dv = 0, 0
                if sg[3] == "N" then du = i2 - 1 else dv = i2 - 1 end
                local wx, wy = P.rotEdge(plan.side, sg[1] + du, sg[2] + dv, sg[3])
                if land[(plan.x + wx) .. "," .. (plan.y + wy)] then hit = true end
            end
            if hit then want = want - n2; st.landingSigns = (st.landingSigns or 0) + n2 end
        end
    end
    check(nSigns == want, tag .. " : panneaux " .. nSigns .. "/" .. want)
    st.signs = (st.signs or 0) + nSigns
    check(radios == ((plan.size == "S") and 0 or 1) + (plan.post and 1 or 0) + 1, tag .. " : radios sur leur table " .. radios .. " (dont la guérite)")
end

scenario("finition du camp (0.1.2, B « Grillage de Louisville ») : entrée grande ouverte, couloir libre, C1 à C14", function()
    resetWorld()
    local solo = newProcess("solo", "finition"):boot()
    local KVp = solo.env.KnoxVisitor
    local Site, P = KVp.Site, KVp.Site.Plan
    local st = {}
    local function opts(size, convoy) return { saucer = KVp.Saucer, props = KVp.Props, convoy = convoy or "props", post = size == "L", postZombies = 60 } end
    local nPlans = 0
    -- les 27 plans (9 endroits x S, M, L) à leur côté, avec le poste en L ; L en miroir ou non, convoi en accessoire ou
    -- en véhicules
    for _, spot in ipairs(Site.SPOTS) do
        for _, size in ipairs({ "S", "M", "L" }) do
            local plan = P.build(spot.id, size, P.DEFAULT_ZOMBIES[size], opts(size))
            finitionChecks(P, Site, plan, spot.id .. size, st, true)
            nPlans = nPlans + 1
        end
        for _, mirror in ipairs({ false, true }) do
            local saved = P.POST_MIRROR[spot.id]
            P.POST_MIRROR[spot.id] = mirror
            local plan = P.build(spot.id, "L", 120, opts("L", "vehicles"))
            P.POST_MIRROR[spot.id] = saved
            finitionChecks(P, Site, plan, spot.id .. "L" .. (mirror and " miroir" or "") .. " véhicules", st, true)
        end
    end
    -- les 4 rotations pour chaque taille (endroit I, côté forcé)
    local edgeRot = { halves = 0, diagEdges = 0, diagHalves = 0 }
    for _, size in ipairs({ "S", "M", "L" }) do
        local r = Site.ROUTES.I[size]
        local saved = r.side
        for _, sd in ipairs({ "N", "E", "S", "W" }) do
            r.side = sd
            local okB, plan = pcall(P.build, "I", size, P.DEFAULT_ZOMBIES[size], opts(size))
            -- 0.4.0 : bords de la piste (version A) dans les 4 rotations, sur le plan sans guérite ni mirador (voir le
            -- scénario « plan »)
            local savedBld = P.stepBuildings
            P.stepBuildings = nil
            local okE, errE = pcall(function()
                checkTrackEdges(P.build("I", size, P.DEFAULT_ZOMBIES[size], opts(size)), r, "I" .. size .. " côté " .. sd, edgeRot)
            end)
            P.stepBuildings = savedBld
            r.side = saved
            if not okE then error(errE, 0) end
            check(okB and plan, "I" .. size .. " côté " .. sd .. " : " .. tostring(plan))
            check(plan.side == sd, "côté forcé")
            finitionChecks(P, Site, plan, "I" .. size .. " côté " .. sd, st, false)
        end
    end
    check(st.width >= 5 and st.gate >= 5, "couloir " .. st.width .. " cases, porte " .. st.gate .. " cases")
    check(edgeRot.diagEdges >= 4 * 150 and edgeRot.diagHalves == edgeRot.diagEdges,
        "bords de la piste à I dans les 4 rotations : " .. edgeRot.diagHalves .. "/" .. edgeRot.diagEdges .. " demi-cases")
    -- C10 : aucun zombie contre un véhicule, le convoi ou la soucoupe, sauf si toute sa zone y touche
    local near, total = 0, 0
    for _, spot in ipairs(Site.SPOTS) do
        for _, size in ipairs({ "S", "M", "L" }) do
            local plan = P.build(spot.id, size, P.DEFAULT_ZOMBIES[size], opts(size))
            local sq = plan.squares
            local function big(x, y)
                for ddx = -1, 1 do for ddy = -1, 1 do
                    local r = sq[(x + ddx) .. "," .. (y + ddy)] and sq[(x + ddx) .. "," .. (y + ddy)].reserved
                    if r == "vehicle" or r == "convoy" or r == "saucer" then return true end
                end end
                return false
            end
            local zones = {}
            for _, z in ipairs(Site.LAYOUTS[size].zones) do table.insert(zones, { z[2], z[3], z[4], z[5] }) end
            if plan.post then
                for _, z in ipairs(P.postLayer(Site.POST, plan.post.mirror, plan.spot).zones) do table.insert(zones, { z[2], z[3], z[4], z[5] }) end
            end
            local farOf = {}
            local function farCount(zi)
                if farOf[zi] then return farOf[zi] end
                local z, n2 = zones[zi], 0
                for u = z[1], z[3] do for v = z[2], z[4] do
                    local x, y = plan.world(u, v)
                    local op = sq[x .. "," .. y]
                    if op and op.clear and not op.reserved and not op.objs and not big(x, y) then n2 = n2 + 1 end
                end end
                farOf[zi] = n2
                return n2
            end
            for _, op in pairs(sq) do
                if op.zombies then
                    total = total + #op.zombies
                    if big(op.x, op.y) then
                        near = near + #op.zombies
                        local u, v = toLocal(plan, op.x, op.y)
                        local excuse = false
                        for zi, z in ipairs(zones) do
                            if u >= z[1] and u <= z[3] and v >= z[2] and v <= z[4] and farCount(zi) == 0 then excuse = true end
                        end
                        check(excuse, spot.id .. size .. " : zombie contre un véhicule en (" .. u .. "," .. v .. ")")
                    end
                end
            end
            check(plan.zombiePlaced == P.DEFAULT_ZOMBIES[size], spot.id .. size .. " : zombies " .. plan.zombiePlaced)
        end
    end
    -- 0.1.3 (comme v0.2/convoi, règle C10) : la zone « LA CHARGE » du poste couvre u = -7 à 0 : ses zombies ne naissent
    -- plus contre le camion et la moitié B (en 0.1.2 : 32 zombies sur les 27 plans, en dernier recours). 0.6.0 : la place
    -- du convoi est de u = -7 à -4 : la zone va de u = -10 à -1, des deux côtés de la remorque
    check(near == 0, "aucun zombie contre un véhicule, le camion ou la soucoupe sur les 27 plans (" .. near .. ")")
    local zc = {}
    for _, z in ipairs(Site.POST.zones) do if z[7] == "LA CHARGE" then zc[#zc + 1] = z end end
    check(#zc == 2 and zc[1][2] == -10 and zc[1][4] == -1 and zc[2][2] == -10 and zc[2][4] == -1, "zone « LA CHARGE » de u = -10 à -1")
    -- C10, dernier recours : une zone dont toutes les cases touchent un véhicule (ici, la colonne à l'ouest de la
    -- camionnette du plan S) a quand même ses zombies
    local zs = Site.LAYOUTS.S.zones
    P.ZOMBIE.KV_TestMarker = { cat = "army", outfit = "KV_TestMarker", female = 0 }   -- tenue repère, banc seulement
    table.insert(zs, { "KV_TestMarker", 9, 5, 9, 7, 2 })
    local pZ = P.build("G", "S", 40, opts("S"))
    table.remove(zs)
    P.ZOMBIE.KV_TestMarker = nil
    local mech = 0
    for _, op in pairs(pZ.squares) do for _, z in ipairs(op.zombies or {}) do if z[1] == "KV_TestMarker" then mech = mech + 1 end end end
    check(pZ.zombiePlaced == 40 and mech > 0, "zone contre un véhicule : zombies en dernier recours (" .. pZ.zombiePlaced .. ", " .. mech .. ")")
    -- C4 : un panneau sans clôture n'est pas posé (règle du plan)
    local sgs = Site.LAYOUTS.S.signs
    table.insert(sgs, { 0, 0, "N", "warning" })
    local pS = P.build("G", "S", 0, opts("S"))
    table.remove(sgs)
    local x0, y0 = pS.world(0, 0)
    for _, o in ipairs(pS.squares[x0 .. "," .. y0].objs or {}) do check(not o.sign, "panneau posé sans clôture") end
    -- C3, C11, C13, C14 (données) : plus de sacs posés en objet ; 2 colonnes de plus nettoyées à l'ouest du convoi
    -- (0.6.0 : place du convoi de u = -7 à -4 et jusqu'à v = 49, nettoyée de u = -10 à 3 et de v = 26 à 49) ;
    -- caisses grises et vertes, fûts surtout vert foncé ; tentes du nord de L en quinconce
    check(P.FACED.sandbag == nil, "sacs de sable en objet tourné")
    -- C1 : barbelé sur piquets de la carte (13985,4707) : poteau toutes les 3 cases, coin, poteau de bout ; montant du
    -- grillage du poste ; pilier de la cabine de WC
    check(P.EDGES.heras.corner == "fencing_01_92" and P.EDGES.sandbag.corner == "carpentry_02_14" and
        P.EDGES.potty.corner == "fixtures_bathroom_02_22", "coins du grillage, des murets, des cabines")
    local wire = P.EDGES.wire
    check(wire.postN == "fencing_01_17" and wire.postW == "fencing_01_16" and wire.corner == "fencing_01_18" and
        wire.post == "fencing_01_19" and wire.every == 3, "barbelé : poteaux, coin, poteau de bout")
    check(P.EDGES.fence_cl.post == "fencing_01_61" and P.EDGES.fence_cl_burnt.post == "fencing_burnt_01_53" and
        P.EDGES.potty.post == "fixtures_bathroom_02_23", "montants du grillage du poste, pilier des cabines")
    local cl = Site.POST.clear[2]
    check(cl[1] == -10 and cl[2] == 26 and cl[3] == 3 and cl[4] == 49, "convoi : 2 colonnes de plus nettoyées")
    local pI = P.build("I", "L", 0, opts("L"))
    for v = 26, 49 do for u = -10, -9 do
        local x, y = pI.world(u, v)
        check(pI.squares[x .. "," .. y] and pI.squares[x .. "," .. y].clear, "convoi dans les herbes en (" .. u .. "," .. v .. ")")
    end end
    check((st.crate8 or 0) + (st.crate9 or 0) > 0 and (st.crate0 or 0) + (st.crate1 or 0) > 0, "caisses grises et vertes")
    check((st.barrelDark or 0) > (st.barrelLight or 0), "fûts surtout vert foncé (" .. tostring(st.barrelDark) .. "/" .. tostring(st.barrelLight) .. ")")
    local north = {}
    for _, o in ipairs(Site.LAYOUTS.L.objects) do if o.kind == "tent_green" and o.v <= -21 then north[o.u] = o.v end end
    check(north[-4] and north[0] and north[-4] ~= north[0] and north[4] ~= north[0] and north[8] ~= north[4], "tentes du nord en quinconce")
    -- C8 : deux cabines de WC (L), WC tourné vers la porte
    local pots, toilets = 0, 0
    for _, op in pairs(pI.squares) do
        for _, f in pairs(op.edges or {}) do if f == "potty" or f == "potty_door" then pots = pots + 1 end end
        for _, o in ipairs(op.objs or {}) do
            if o.sprite:find("^fixtures_bathroom_02_") and not o.edge then
                toilets = toilets + 1
                check(o.sprite == "fixtures_bathroom_02_" .. ({ S = 4, E = 5, W = 14, N = 15 })[P.rotDir(pI.side, "W")], "WC tourné vers la porte")
            end
        end
    end
    check(pots == 8 and toilets == 2, "deux cabines de WC (" .. pots .. " bords, " .. toilets .. " WC)")
    ok("finition B, demande du joueur : porte de chantier de " .. st.gate .. " cases grande ouverte, dans l'axe de la piste, " ..
        "battants rabattus dehors ; couloir libre de " .. st.width .. " cases au moins de la piste au cratère (ni objet, ni " ..
        "clôture, ni véhicule), en ornières à bord irrégulier ; piste dégagée devant (pas de chicane) ; anneau du cratère " ..
        "ouvert dans l'axe ; " .. nPlans .. " plans + L en miroir et en véhicules + 4 rotations par taille (bords de la piste " ..
        "à I : " .. edgeRot.diagHalves .. " demi-cases d'herbe sur " .. edgeRot.diagEdges .. " bords de diagonale)")
    ok("finition C1 à C14 : poteaux à chaque bout et coin (" .. st.points .. " points, " .. (st.busyPoints or 0) ..
        " sur une case occupée), cordon complet, sacs en murets, " .. st.signs .. " panneaux tous accrochés et tournés, " ..
        "rien sur une clôture, gabions sans bloc de béton, cônes le long de la piste, WC en cabines, radios sur leur table, " ..
        "tables et chaises pliantes, " .. near .. " zombies sur " .. total .. " contre un véhicule (zone sans autre case), " ..
        "convoi dégagé, clôtures jamais sous une tente, caisses grises et vertes, " .. st.desordre .. " objets de désordre " ..
        "contre une structure")
end)

---------------------------------------------------------------------------------------------------
-- 0.2.0 + 0.1.2 : le convoi qui roule et le camp « Grillage de Louisville » vont ensemble. Le convoi (mode
-- « vehicles ») est garé dehors, au bord de la piste, à l'ouest de l'entrée en L (à l'est quand le poste est en
-- miroir). Ses deux boîtes (extents de KV_Convoy.txt, lacet exact, comme S.placeConvoy) ne recouvrent ni la porte, ni
-- ses battants, ni le couloir et ses abords, ni la piste ; sa place reste libre (ni clôture, ni gabion, ni cône, ni nid,
-- ni panneau, ni décor, ni autre véhicule, ni zombie) ; rien ne passe sous le tracteur ni sous la remorque ; aucun
-- zombie ne naît contre lui, sauf si toute sa zone y touche (C10). Les 9 endroits, chacun dans les 4 rotations, poste
-- en miroir ou non. Cases sous une boîte : celles dont l'intérieur touche la boîte (séparation sur les axes).
local function convoyAndCamp(P, Site, S, plan, tag, st)
    local layout = Site.LAYOUTS.L
    local c, cor, sq = layout.cordon, layout.corridor, plan.squares
    local unit = nil
    local unitOf = {}
    for _, un in ipairs(plan.units) do
        if un.kind == "convoy" then unit = un else for _, k in ipairs(un.keys) do unitOf[k] = un.kind end end
    end
    check(plan.truck == "vehicles" and unit and unit.fx and unit.heading, tag .. " : convoi en véhicules")
    local lane = {}
    for _, k in ipairs(unit.keys) do
        lane[k] = true
        local op = sq[k]
        -- sa place : réservée, nettoyée, libre
        check(op and op.clear and op.reserved == "convoy" and not op.objs and not op.edges and not op.props and not op.saucer
            and not op.zombies and not op.items and not unitOf[k], tag .. " : place du convoi pas libre en " .. k .. " : " ..
            what(op, unitOf[k]) .. (op and op.edges and " (clôture)" or "") .. (op and op.zombies and " (zombie)" or ""))
    end
    -- rien des données n'est retiré pour lui : le plan ne pose rien sur sa place (P.build : free, stepEdges), donc un
    -- objet (cône, gabion, nid, tente, véhicule...) ou une clôture des données du camp ou du poste qui tomberait dessus
    -- disparaîtrait en silence
    local mirror = plan.post.mirror
    local post = P.postLayer(Site.POST, mirror, plan.spot)
    local objs = {}
    for _, o in ipairs(layout.objects) do
        if mirror and o.v > layout.half then table.insert(objs, { kind = o.kind, u = -(o.u + o.w - 1), v = o.v, w = o.w, h = o.h })
        else table.insert(objs, o) end
    end
    for _, o in ipairs(post.objects) do table.insert(objs, o) end
    for _, o in ipairs(objs) do
        local dx, dy, w, h = P.rotRect(plan.side, o.u, o.v, o.w, o.h)
        for ix = 0, w - 1 do
            for iy = 0, h - 1 do
                check(not lane[(plan.x + dx + ix) .. "," .. (plan.y + dy + iy)], tag .. " : " .. o.kind .. " (" .. o.u .. "," .. o.v ..
                    ") des données sur la place du convoi : retiré en silence")
            end
        end
    end
    local edges = {}
    for _, wd in ipairs(layout.walls or {}) do table.insert(edges, { wd[2], wd[3], wd[4], wd[1] }) end
    for _, e in ipairs(post.edges) do table.insert(edges, e) end
    for _, e in ipairs(edges) do
        local wx, wy = P.rotEdge(plan.side, e[1], e[2], e[3])
        check(not lane[(plan.x + wx) .. "," .. (plan.y + wy)], tag .. " : " .. e[4] .. " (" .. e[1] .. "," .. e[2] .. "," .. e[3] ..
            ") des données sur la place du convoi : retiré en silence")
    end
    -- les deux véhicules, posés comme S.placeConvoy les pose (coins de case, lacet exact)
    local L = S.convoyLayout(unit.fx, unit.fy, unit.heading)
    local yaw = S.HEADINGS[unit.heading][4]
    local under = {}
    for _, v in ipairs({ { _script = "Base.KV_ArmyTractor", _x = L.tractor[1], _y = L.tractor[2], _yaw = yaw },
                         { _script = "Base.KV_ArmyLowboyTrailer", _x = L.trailer[1], _y = L.trailer[2], _yaw = yaw } }) do
        local cs = vehicleCorners(v)
        local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
        for _, q in ipairs(cs) do x0 = math.min(x0, q[1]); y0 = math.min(y0, q[2]); x1 = math.max(x1, q[1]); y1 = math.max(y1, q[2]) end
        local n = 0
        for x = math.floor(x0), math.floor(x1) do
            for y = math.floor(y0), math.floor(y1) do
                if polysOverlap(cs, { { x, y }, { x + 1, y }, { x + 1, y + 1 }, { x, y + 1 } }) then
                    local k = x .. "," .. y
                    local u, w = toLocal(plan, x, y)
                    local where = v._script .. " en (" .. u .. "," .. w .. ")"
                    under[k] = true
                    n = n + 1
                    check(lane[k], tag .. " : " .. where .. " hors de sa place")
                    check(not (w >= c and w <= c + 2 and math.abs(u) <= 7), tag .. " : " .. where .. " sur la porte ou ses battants")
                    check(not (w >= cor[2] and w <= cor[4] and u >= cor[1] - 2 and u <= cor[3] + 2), tag .. " : " .. where .. " sur le couloir")
                    check(math.abs(u) >= 2 and w > c + 2, tag .. " : " .. where .. " sur la piste ou dans le camp")
                    -- rien dessous : ni clôture (bord de la case : la boîte couvre les deux côtés ou le bord est à sa
                    -- limite), ni gabion, cône, nid, panneau, décor, objet, autre véhicule, soucoupe, camion, zombie
                    local op = sq[k]
                    check(op and not op.objs and not op.edges and not op.props and not op.saucer and not op.zombies and not unitOf[k],
                        tag .. " : quelque chose sous le convoi en (" .. u .. "," .. w .. ") : " .. what(op, unitOf[k]))
                    st.convoyGap = math.min(st.convoyGap or 99, w - (c + 2))
                    st.convoyRoad = math.min(st.convoyRoad or 99, math.abs(u) - 1)
                end
            end
        end
        check(n > 10, tag .. " : " .. v._script .. " : " .. n .. " cases sous la boîte")
    end
    -- C10 avec le convoi : aucun zombie sur une case qui touche sa place ou ses boîtes (8 voisines), sans exception
    -- (0.2.0 : la zone « LA CHARGE » du poste a des cases plus loin ; en 0.1.2, ses 4 zombies naissaient contre la
    -- remorque en dernier recours) ; tous les zombies du camp et du poste posés
    for _, op in pairs(sq) do
        if op.zombies then
            st.zombies = (st.zombies or 0) + #op.zombies
            for ddx = -1, 1 do
                for ddy = -1, 1 do
                    local k2 = (op.x + ddx) .. "," .. (op.y + ddy)
                    if lane[k2] or under[k2] then
                        local u, w = toLocal(plan, op.x, op.y)
                        check(false, tag .. " : " .. #op.zombies .. " zombie(s) contre le convoi en (" .. u .. "," .. w .. ") : " .. op.zombies[1][1])
                    end
                end
            end
        end
    end
    check(plan.zombiePlaced == 120 and plan.postZombiePlaced == 60, tag .. " : zombies " .. plan.zombiePlaced .. " + " .. plan.postZombiePlaced)
    return lane, under
end

-- Le convoi et les bâtiments de la 0.1.3 ensemble (0.2.0 + 0.1.3) : la guérite et le mirador (cases réservées, murs,
-- grilles, lampe, pilier, meubles, pieds, marches et étages, toit de la guérite) ne touchent ni la place du convoi ni
-- ses deux boîtes (pas même une case voisine), ni le couloir, ni la porte de 7 cases et ses battants ; le convoi est le
-- même avec ou sans eux (place, pare-chocs, sens) ; aucun zombie sur leurs cases, et ceux qu'ils déplacent (comparés au
-- même plan sans bâtiments) ne naissent pas contre le convoi. base : le même plan, options.buildings = false.
local function convoyAndBuildings(P, Site, plan, base, lane, under, tag, st)
    local layout = Site.LAYOUTS.L
    local c, cor, sq = layout.cordon, layout.corridor, plan.squares
    local bu = layout.buildings
    check(bu and bu.guard and bu.tower and plan.guard and plan.tower, tag .. " : la guérite et le mirador dans le plan L en véhicules")
    local cells, solid = {}, {}
    for k, op in pairs(sq) do
        if op.reserved == "building" or op.bld then cells[k] = "case réservée"; solid[k] = true end
        for _, o in ipairs(op.objs or {}) do
            if o.bld then
                cells[k] = cells[k] or o.sprite
                if not o.edge and o.sprite ~= "industry_trucks_01_3" then solid[k] = true end
            end
        end
    end
    local nParts = 0
    for _, un in ipairs(plan.units) do
        if un.kind == "building" or un.bld then
            for _, k in ipairs(un.keys) do cells[k] = cells[k] or un.id; solid[k] = true end
            for _, pt in ipairs(un.parts or {}) do
                local k = pt.x .. "," .. pt.y
                cells[k] = cells[k] or pt.sprite; solid[k] = true
                nParts = nParts + 1
            end
        end
    end
    check(nParts == 150, tag .. " : mirador de 150 morceaux (" .. nParts .. ")")
    local n = 0
    for k, w2 in pairs(cells) do
        n = n + 1
        local op = sq[k]
        local u, v = toLocal(plan, op.x, op.y)
        local where = w2 .. " en (" .. u .. "," .. v .. ")"
        check(not lane[k] and not under[k], tag .. " : " .. where .. " sur la place du convoi")
        for ddx = -1, 1 do
            for ddy = -1, 1 do
                local k2 = (op.x + ddx) .. "," .. (op.y + ddy)
                check(not lane[k2] and not under[k2], tag .. " : " .. where .. " contre la place du convoi")
            end
        end
        for lk in pairs(lane) do
            local lx, ly = lk:match("^(-?%d+),(-?%d+)$")
            local dd = math.max(math.abs(tonumber(lx) - op.x), math.abs(tonumber(ly) - op.y))
            if dd < (st.bldGap or 99) then st.bldGap = dd end
        end
        check(not (u >= cor[1] and u <= cor[3] and v >= cor[2] and v <= cor[4]), tag .. " : " .. where .. " dans le couloir")
        check(not (v >= c and v <= c + 2 and math.abs(u) <= 7), tag .. " : " .. where .. " dans la porte ou ses battants")
        check(not (solid[k] and u >= -3 and u <= 3 and v >= c - 1 and v <= c + 1), tag .. " : " .. where .. " dans la porte")
    end
    check(n > 40, tag .. " : cases des bâtiments (" .. n .. ")")
    -- le convoi ne bouge pas pour eux
    local cu, cb
    for _, un in ipairs(plan.units) do if un.kind == "convoy" then cu = un end end
    for _, un in ipairs(base.units) do if un.kind == "convoy" then cb = un end end
    check(cu and cb and cu.fx == cb.fx and cu.fy == cb.fy and cu.heading == cb.heading and #cu.keys == #cb.keys
        and table.concat(cu.keys, ";") == table.concat(cb.keys, ";"), tag .. " : le convoi change avec les bâtiments")
    -- sa réserve est sa place, rien de plus (une case des bâtiments réservée « convoy » éloignerait les zombies (C10) et
    -- les clôtures sans raison)
    for k, op in pairs(sq) do
        if op.reserved == "convoy" then check(lane[k], tag .. " : case réservée au convoi hors de sa place en " .. k .. " : " .. tostring(cells[k])) end
    end
    -- leurs zombies : aucun sur leurs cases ; ceux qu'ils déplacent pas contre le convoi ; tous posés
    local moved = 0
    for k, op in pairs(sq) do
        local nz = op.zombies and #op.zombies or 0
        local b = base.squares[k]
        local nb = b and b.zombies and #b.zombies or 0
        if nz > 0 then check(not cells[k], tag .. " : " .. nz .. " zombie(s) sur une case des bâtiments " .. k) end
        if nz > nb then
            moved = moved + nz - nb
            for ddx = -1, 1 do
                for ddy = -1, 1 do
                    local k2 = (op.x + ddx) .. "," .. (op.y + ddy)
                    check(not lane[k2] and not under[k2], tag .. " : zombie déplacé par les bâtiments contre le convoi en " .. k)
                end
            end
        end
    end
    check(plan.zombiePlaced == base.zombiePlaced and plan.postZombiePlaced == base.postZombiePlaced,
        tag .. " : zombies avec et sans bâtiments (" .. plan.zombiePlaced .. "/" .. base.zombiePlaced .. ")")
    st.bldMoved = (st.bldMoved or 0) + moved
    st.bldCells = math.max(st.bldCells or 0, n)
end

scenario("convoi d'avant la 0.6.0 : coffre de la remorque rempli une seule fois au premier chargement (serveur, solo), jamais chez un joueur", function()
    -- choix du joueur du 15/12/2026. Une remorque posée avant la 0.6.0 reçoit au chargement la pièce TrailerTrunk sans
    -- objet, coffre vide : son init (KV_ConvoyCargoPart.lua) pose l'objet, puis, un peu plus tard, une seule fois, le
    -- chargement ; un convoi neuf (marqué à la pose) et un coffre déjà garni ne sont pas touchés.
    check(VEHICLE_GEOM["Base.KV_ArmyLowboyTrailer"] and VEHICLE_GEOM["Base.KV_ArmyLowboyTrailer"].trunkInit,
        "KV_Convoy.txt : la pièce TrailerTrunk de la remorque appelle KnoxVisitor.ConvoyCargoPart.init")
    local function cargoCount(v)
        local trunk = v:getPartById("TrailerTrunk")
        local got, n = {}, 0
        for _, it in ipairs(trunk._container._items) do got[it._fullType] = (got[it._fullType] or 0) + 1; n = n + 1 end
        return n, got
    end
    local function fullCargo(v)
        local n, got = cargoCount(v)
        return n == 4 and got["Base.Generator"] == 1 and got["Base.Bag_AmmoBox_308"] == 2
            and got["Base.Bag_ProtectiveCaseMilitary_Tools"] == 1
    end
    -- la remorque telle qu'un monde d'avant la 0.6.0 la recharge : pièce du coffre sans objet, coffre vide, pas de marque
    local function makeOld(v)
        local trunk = v:getPartById("TrailerTrunk")
        trunk._item = nil
        trunk._container._items = {}
        v._md.KV_cargo = nil
        v._transmits = {}
    end
    local function withPartItems(proc)
        -- VehicleUtils.createPartInventoryItem (Vehicles.lua du jeu) : pose l'objet de la pièce et le rend
        proc.env.VehicleUtils = { createPartInventoryItem = function(part)
            part._item = PartItem.make({ _delta = 1, _fullType = "Base.TrailerTrunk" })
            return part._item
        end }
    end
    local function addItemsTo(cl, v)
        local n = 0
        for _, m in ipairs(cl.inbox) do
            if m.kind == "addItem" and m.owner == v then n = n + 1 end
        end
        return n
    end

    -- 1. serveur dédié et deux joueurs
    resetWorld()
    local server = newProcess("server", "serveur, monde d'avant la 0.6.0")
    SERVER = server
    forceSpot(server, "G")
    server:boot()
    local sp = planOf(server)
    local a = newProcess("client", "joueur A"); a.user = "alice"
    local b = newProcess("client", "joueur B"); b.user = "bob"
    CLIENTS = { a, b }
    a:boot(); b:boot()
    loadPlan(server, sp); loadPlan(a, sp); loadPlan(b, sp)
    server:advance(12)
    flush()
    local _, tls = convoyOf(server)
    local tl = tls[1]
    check(tl and fullCargo(tl) and tl._md.KV_cargo == true, "convoi neuf : chargement mis et remorque marquée à la pose")
    withPartItems(server)
    local P = server.env.KnoxVisitor.ConvoyCargoPart
    check(P ~= nil and type(P.init) == "function", "KnoxVisitor.ConvoyCargoPart.init existe sur le serveur")
    -- convoi neuf rechargé : rien de plus
    a.inbox = {}
    P.init(tl, tl:getPartById("TrailerTrunk"))
    server:advance(15)
    check(fullCargo(tl) and addItemsTo(a, tl) == 0, "convoi neuf rechargé : coffre inchangé, rien envoyé")
    flush()
    -- l'init appelé dans le tick de la pose, avant le chargement (ordre possible du jeu) : rien en double
    makeOld(tl)
    P.init(tl, tl:getPartById("TrailerTrunk"))
    srvOf(server).fillConvoyCargo(tl)
    server:advance(15)
    check(fullCargo(tl), "init avant le chargement de la pose : pas de chargement en double (" .. cargoCount(tl) .. ")")
    -- remorque d'avant la 0.6.0
    makeOld(tl)
    a.inbox, b.inbox = {}, {}
    P.init(tl, tl:getPartById("TrailerTrunk"))
    check(tl:getPartById("TrailerTrunk")._item ~= nil and tl._transmits.partItem == 1,
        "remorque d'avant la 0.6.0 : objet de la pièce du coffre posé et envoyé aux joueurs")
    server:advance(1)
    check(cargoCount(tl) == 0, "pas tout de suite : les joueurs n'ont peut-être pas encore la remorque")
    server:advance(14)
    local sentA, sentB = addItemsTo(a, tl), addItemsTo(b, tl)
    flush()
    check(fullCargo(tl) and tl._md.KV_cargo == true and tl._transmits.vehicleModData == 1,
        "remorque d'avant la 0.6.0 : coffre rempli (générateur 1, munitions 2, mallette 1), marquée, marque envoyée")
    check(sentA == 4 and sentB == 4, "chaque objet envoyé aux deux joueurs (" .. sentA .. ", " .. sentB .. ")")
    -- rechargée encore : une seule fois
    a.inbox = {}
    P.init(tl, tl:getPartById("TrailerTrunk"))
    server:advance(15)
    check(fullCargo(tl) and addItemsTo(a, tl) == 0, "rechargée : pas rempli une deuxième fois, rien envoyé")
    -- coffre vidé par un joueur puis rechargé : toujours rien
    tl:getPartById("TrailerTrunk")._container._items = {}
    P.init(tl, tl:getPartById("TrailerTrunk"))
    server:advance(15)
    check(cargoCount(tl) == 0, "coffre vidé par un joueur : pas rempli de nouveau")
    -- coffre d'avant la 0.6.0 qui contient déjà quelque chose : seulement marqué
    makeOld(tl)
    tl:getPartById("TrailerTrunk")._container:AddItem("Base.Hammer")
    P.init(tl, tl:getPartById("TrailerTrunk"))
    server:advance(15)
    check(cargoCount(tl) == 1 and tl._md.KV_cargo == true, "coffre déjà garni : rien ajouté, remorque marquée")
    -- zone déchargée avant l'heure : rien, puis rempli au chargement suivant
    makeOld(tl)
    P.init(tl, tl:getPartById("TrailerTrunk"))
    tl._removed = true
    server:advance(15)
    check(cargoCount(tl) == 0 and tl._md.KV_cargo == nil, "remorque déchargée avant l'heure : ni remplie ni marquée")
    tl._removed = nil
    P.init(tl, tl:getPartById("TrailerTrunk"))
    server:advance(15)
    check(fullCargo(tl), "rechargée ensuite : remplie")
    -- jeu d'un joueur (le jeu appelle aussi init chez lui) : rien ; la même remorque, en état d'avant la 0.6.0
    withPartItems(a)
    makeOld(tl)
    a.env.KnoxVisitor.ConvoyCargoPart.init(tl, tl:getPartById("TrailerTrunk"))
    a:advance(15)
    check(tl:getPartById("TrailerTrunk")._item == nil and cargoCount(tl) == 0 and tl._md.KV_cargo == nil
        and #a.env.KnoxVisitor.ConvoyCargoPart.pending == 0,
        "jeu d'un joueur : ni objet posé, ni chargement, ni attente (le serveur s'en charge)")
    check(#VEHICLE_ERRORS == 0, "appels interdits : " .. table.concat(VEHICLE_ERRORS, ", "))
    noErrorLogged(server, "serveur, coffre d'avant la 0.6.0")
    SERVER, CLIENTS = nil, {}

    -- 2. solo
    resetWorld()
    local solo = newProcess("solo", "solo, monde d'avant la 0.6.0")
    forceSpot(solo, "G")
    solo:boot()
    local plan = planOf(solo)
    loadPlan(solo, plan)
    solo:advance(12)
    local _, tlo = convoyOf(solo)
    local so = tlo[1]
    check(so and fullCargo(so), "solo : convoi neuf chargé")
    withPartItems(solo)
    makeOld(so)
    solo.env.KnoxVisitor.ConvoyCargoPart.init(so, so:getPartById("TrailerTrunk"))
    solo:advance(15)
    check(fullCargo(so) and so._md.KV_cargo == true and so:getPartById("TrailerTrunk")._item ~= nil
        and (so._transmits.partItem or 0) == 0 and (so._transmits.vehicleModData or 0) == 0 and (solo.sendAdds or 0) == 0,
        "solo : objet de la pièce et chargement mis une fois, rien envoyé (pas de joueurs)")
    noErrorLogged(solo, "solo, coffre d'avant la 0.6.0")
    ok("convoi d'avant la 0.6.0 : objet du coffre posé et chargement mis une seule fois, un peu après le chargement de la "
        .. "remorque, envoyé aux joueurs ; convoi neuf, coffre garni ou vidé, remorque déchargée : pas touchés ; rien chez un joueur")
end)

scenario("convoi d'avant la 0.6.0 garé n'importe où : tracteur jamais perdu ; convoi neuf dételé, tracteur reculé sous le col de cygne : pas touché", function()
    -- 28/12/2026. Le banc d'au-dessus laisse le vieux convoi à la place du site, sur des coins de case : conduit puis garé
    -- ailleurs, la place arrondie du tracteur neuf touchait la remorque une fois sur trois, l'ancien était déjà enlevé.
    math.randomseed(29)
    resetWorld()
    local server = newProcess("server", "serveur, vieux convoi garé ailleurs")
    SERVER = server
    forceSpot(server, "G")
    server:boot()
    loadPlan(server, planOf(server))
    server:advance(12)
    server.env.VehicleUtils = { createPartInventoryItem = function(part)
        part._item = PartItem.make({ _delta = 1, _fullType = "Base.TrailerTrunk" })
        return part._item
    end }
    local S = srvOf(server)
    local x0, y0, yaw0
    local function glove(v) for _, part in ipairs(v._parts) do if part._id == "GloveBox" then return part._container end end end
    -- tracteur à dist cases devant la remorque, position et cap quelconques ; rend l'ancien, le neuf et son contenu
    local function park(dist)
        local trs, tls = convoyOf(server)
        local tr, tl = trs[1], tls[1]
        if x0 == nil then x0, y0, yaw0 = tl._x, tl._y, tl._yaw end
        tr._towing, tl._towedBy = nil, nil
        if server.towed then server.towed[tr._id] = nil end
        local yaw = yaw0 + (math.random() - 0.5) * 10
        local t = math.rad(yaw)
        tl._yaw, tr._yaw = yaw, yaw
        tl._x, tl._y = x0 + math.random() - 0.5, y0 + math.random() - 0.5
        tl._sq = sqAt(server, math.floor(tl._x), math.floor(tl._y))
        tr._x, tr._y = tl._x + dist * math.sin(t), tl._y + dist * math.cos(t)
        tr._sq = sqAt(server, math.floor(tr._x), math.floor(tr._y))
        glove(tr)._items = {}
        local item = glove(tr):AddItem("Base.Screwdriver")
        server.env.KnoxVisitor.ConvoyCargoPart.init(tl, tl:getPartById("TrailerTrunk"))
        server:advance(15)
        local after = convoyOf(server)[1]
        return tr, after, tl, after ~= nil and glove(after)._items[1] == item
    end
    local hitched = 0
    for k = 1, 60 do
        local old, now, tl, kept = park(5)
        check(now ~= nil and now ~= old, "vieux convoi garé ailleurs, essai " .. k .. " : tracteur remplacé, pas perdu")
        check(kept, "vieux convoi garé ailleurs, essai " .. k .. " : contenu gardé")
        if now._towing == tl then hitched = hitched + 1 end
    end
    check(hitched == 60, "vieux convoi garé ailleurs : attelé à chaque fois (" .. hitched .. " sur 60)")
    for k = 1, 40 do
        local old, now = park(9 - 1 - math.random() * 0.84)
        check(now == old, "convoi neuf dételé, tracteur trop reculé, essai " .. k .. " : gardé")
    end
    -- aucun des quatre coins ne va : plus loin devant, dételé, avec son contenu
    local real, calls = S.spawnConvoyVehicle, 0
    S.spawnConvoyVehicle = function(...)
        calls = calls + 1
        if calls <= 4 * S.REFIT_TRIES then return nil end
        return real(...)
    end
    local old, now, tl, kept = park(5)
    S.spawnConvoyVehicle = real
    check(now ~= nil and now ~= old and kept, "quatre coins refusés : tracteur posé plus loin devant, contenu gardé")
    check(now._towing == nil, "posé plus loin : pas attelé")
    noErrorLogged(server, "serveur, vieux convoi garé ailleurs")
    ok("vieux convoi garé ailleurs : 60 tracteurs sur 60 remplacés, attelés, avec leur contenu ; 40 convois neufs dételés laissés ; "
        .. "quatre coins refusés : posé plus loin devant")
end)

scenario("convoi d'avant la 0.6.0 : le tracteur avance de 4 cases, garde son état et s'attelle (serveur, solo) ; pas avec quelqu'un dans la cabine, moteur en marche, clé sur le contact, sans place devant ; convoi neuf, remorque pliée ou tirée par un autre, tracteur qui tire autre chose : pas touchés", function()
    -- 15/12/2026. Jusqu'à la 0.5, la remorque était à 5 cases du tracteur ; la 0.6.0 les veut à 9 : rechargés, le pivot
    -- de la remorque est 4 cases devant la sellette, dans la cabine, et le jeu ne les rattelle pas (banc du 15/12/2026).
    -- S.refitOldConvoy (appelé par KV_ConvoyCargoPart.lua) remplace le tracteur à sa place de la 0.6.0 et l'attelle.
    local function withPartItems(proc)
        proc.env.VehicleUtils = { createPartInventoryItem = function(part)
            part._item = PartItem.make({ _delta = 1, _fullType = "Base.TrailerTrunk" })
            return part._item
        end }
    end
    local function partOf(v, id) for _, p in ipairs(v._parts) do if p._id == id then return p end end end
    local function firstTire(v) for _, p in ipairs(v._parts) do if p._id:find("^Tire") then return p end end end
    local function countLogs(proc, text)
        local n = 0
        for _, l in ipairs(proc.logs) do if l:find(text, 1, true) then n = n + 1 end end
        return n
    end
    -- un convoi de la 0.6.0 mis dans l'état d'un convoi d'avant : dételé, tracteur reculé de 4 cases (sa sellette 4
    -- cases derrière le pivot), avec un état bien à lui à reprendre
    local function makeOld(proc, tr, tl)
        tr._towing, tl._towedBy = nil, nil
        if proc.towed then proc.towed[tr._id] = nil end
        local x0, y0, yaw0 = tr._x, tr._y, tr._yaw
        local t = math.rad(tr._yaw)
        tr._x, tr._y = math.floor(tr._x - 4 * math.sin(t) + 0.5), math.floor(tr._y - 4 * math.cos(t) + 0.5)
        tr._sq = sqAt(proc, tr._x, tr._y)
        tr._rust, tr._skin, tr._engine, tr._keyId = 0.33, 2, { 77, 40, 900 }, 1234
        tr._hotwired, tr._hotwiredBroken = true, false
        tr._md.KV_test = 7
        partOf(tr, "GasTank")._amount = 42
        partOf(tr, "Engine")._cond = 61
        local tire = firstTire(tr)
        tire._item = nil
        local glove = partOf(tr, "GloveBox")._container
        glove._items = {}
        local g1, g2 = glove:AddItem("Base.Screwdriver"), glove:AddItem("Base.Wrench")
        return { x = x0, y = y0, yaw = yaw0, battery = partOf(tr, "Battery")._item, tire = tire._id, glove = { g1, g2 } }
    end
    local function stateKept(nt, old, tag)
        local glove = partOf(nt, "GloveBox")._container._items
        check(nt._x == old.x and nt._y == old.y and math.abs(nt._yaw - old.yaw) < 0.01,
            tag .. " : tracteur neuf à sa place de la 0.6.0, 4 cases devant, même cap (" .. nt._x .. "," .. nt._y .. ", " .. nt._yaw .. ")")
        check(nt._rust == 0.33 and nt._skin == 2 and nt._engine[1] == 77 and nt._engine[2] == 40 and nt._engine[3] == 900
            and nt._keyId == 1234 and nt._hotwired == true and nt._hotwiredBroken == false,
            tag .. " : rouille, peinture, moteur, numéro de clé et fils repris")
        check(nt._md.KV_test == 7 and nt._md.KV_site == true and nt._md.KV_livery == "sable", tag .. " : ModData repris")
        check(partOf(nt, "Battery")._item == old.battery and partOf(nt, "GasTank")._amount == 42
            and partOf(nt, "Engine")._cond == 61 and partOf(nt, old.tire)._item == nil,
            tag .. " : objets et état des pièces repris (batterie, essence, moteur ; pneu enlevé par un joueur : toujours enlevé)")
        check(#glove == 2 and glove[1] == old.glove[1] and glove[2] == old.glove[2],
            tag .. " : boîte à gants : le contenu de l'ancien, sans le butin du neuf (" .. #glove .. ")")
        check(not partOf(nt, "DoorFrontLeft")._door._locked and not partOf(nt, "DoorFrontRight")._door._locked and not nt._alarmed,
            tag .. " : portes déverrouillées, pas d'alarme")
    end

    -- 1. serveur dédié et un joueur
    resetWorld()
    local server = newProcess("server", "serveur, tracteur d'avant la 0.6.0")
    SERVER = server
    forceSpot(server, "G")
    server:boot()
    local sp = planOf(server)
    local a = newProcess("client", "joueur A"); a.user = "alice"
    CLIENTS = { a }
    a:boot()
    loadPlan(server, sp); loadPlan(a, sp)
    server:advance(12)
    flush()
    local trs, tls = convoyOf(server)
    local tr, tl = trs[1], tls[1]
    check(tr and tl and tr._towing == tl, "convoi neuf posé et attelé")
    withPartItems(server)
    local C = srvOf(server).CONVOY
    check(C.width == VEHICLE_GEOM["Base.KV_ArmyTractor"].extents[1],
        "S.CONVOY.width = largeur du tracteur dans KV_Convoy.txt (" .. tostring(C.width) .. ")")
    local P = server.env.KnoxVisitor.ConvoyCargoPart
    local function reload()
        P.init(tl, tl:getPartById("TrailerTrunk"))
        server:advance(15)
    end
    -- convoi neuf rechargé, attelé puis dételé (le jeu a pu refuser l'attelage : sellette sous le pivot) : rien
    reload()
    check(convoyOf(server)[1] == tr and tr._towing == tl, "convoi neuf attelé rechargé : tracteur gardé")
    tr._towing, tl._towedBy = nil, nil
    reload()
    check(convoyOf(server)[1] == tr and not tr._removed and countLogs(server, "from before 0.6.0 (tractor") == 0,
        "convoi neuf dételé, sellette sous le pivot : tracteur gardé, rien dans le journal")
    local nCargo = #tl:getPartById("TrailerTrunk")._container._items
    local old = makeOld(server, tr, tl)
    Vehicle.gloveboxLoot = "Base.Hammer"
    -- pas maintenant : quelqu'un dans la cabine, moteur en marche, clé sur le contact
    tr._seats = { [0] = Player.make({}) }
    reload()
    check(not tr._removed and countLogs(server, "someone in the cab, not moved now") == 1, "quelqu'un dans la cabine : pas maintenant")
    tr._seats = nil
    tr._engineRunning = true
    reload()
    check(not tr._removed and countLogs(server, "engine running or key in the ignition") == 1, "moteur en marche : pas maintenant")
    tr._engineRunning = nil
    tr._keysIn = true
    reload()
    check(not tr._removed and countLogs(server, "engine running or key in the ignition") == 2, "clé sur le contact : pas maintenant")
    tr._keysIn = nil
    -- pas de place devant : une voiture, une case pleine, une case pas chargée (sur le passage du tracteur neuf)
    local t = math.rad(tr._yaw)
    local fx, fy = math.floor(math.sin(t) + 0.5), math.floor(math.cos(t) + 0.5)
    local ax, ay = math.floor(tr._x + fx * 6.5), math.floor(tr._y + fy * 6.5)
    local car = server.env.addVehicleDebug("Base.CarNormal", server.env.IsoDirections.N, nil, sqAt(server, ax, ay))
    reload()
    check(not tr._removed and countLogs(server, "no room ahead of the tractor (a vehicle at") == 1, "une voiture devant : pas remplacé")
    for i, o in ipairs(server.vehicles) do if o == car then table.remove(server.vehicles, i); break end end
    local bsq = sqAt(server, ax, ay)
    local blocker = newObject(server, bsq, "carpentry_01_16"); blocker._solid = true
    table.insert(bsq._objects, blocker)
    reload()
    check(not tr._removed and countLogs(server, "blocked), left as it is") == 1, "une case pleine devant : pas remplacé")
    table.remove(bsq._objects)
    local k = key(ax, ay, 0)
    server.world.squares[k] = nil
    reload()
    check(not tr._removed and countLogs(server, "not loaded), left as it is") == 1, "une case pas chargée devant : pas remplacé")
    server.world.squares[k] = bsq
    -- tracteur qui tire autre chose, remorque pliée : pas touchés
    tr._towing = Vehicle.make({ _script = "Base.TrailerCover", _md = {} })
    reload()
    check(not tr._removed, "tracteur qui tire une autre remorque : pas touché")
    tr._towing = nil
    tl._towedBy = Vehicle.make({ _script = "Base.PickUpTruck", _md = {} })
    reload()
    check(not tr._removed, "remorque tirée par un autre véhicule : pas touchée")
    tl._towedBy = nil
    -- remorque pliée de 20 degrés autour de son pivot (le pivot reste dans la cabine) : pas touchée
    local yaw, tx0, ty0 = tl._yaw, tl._x, tl._y
    local px, py = tx0 + 6.95 * math.sin(math.rad(yaw)), ty0 + 6.95 * math.cos(math.rad(yaw))
    tl._yaw = (yaw + 20) % 360
    tl._x, tl._y = px - 6.95 * math.sin(math.rad(tl._yaw)), py - 6.95 * math.cos(math.rad(tl._yaw))
    reload()
    check(not tr._removed, "remorque pliée de 20 degrés autour de son pivot : pas touchée")
    tl._yaw, tl._x, tl._y = yaw, tx0, ty0
    -- remplacé, un peu après le chargement
    a.inbox = {}
    P.init(tl, tl:getPartById("TrailerTrunk"))
    server:advance(1)
    check(not tr._removed, "pas tout de suite : le jeu rattelle et charge d'abord ce qu'il peut")
    server:advance(14)
    local trs2 = convoyOf(server)
    local nt = trs2[1]
    check(#trs2 == 1 and nt ~= tr and tr._removed == true, "ancien tracteur enlevé, un seul tracteur (" .. #trs2 .. ")")
    stateKept(nt, old, "serveur")
    check(nt._towing == tl and tl._towedBy == nt, "tracteur neuf attelé à la remorque")
    check(#tl:getPartById("TrailerTrunk")._container._items == nCargo, "remorque gardée, coffre inchangé")
    check(logged(server, "moved 4.0 squares ahead") and logged(server, "hitched, 2 items carried"), "journal : 4 cases, attelé, 2 objets")
    flush()
    local seen, gone = clientSeesHitched(a)
    check(seen, "le joueur voit le tracteur neuf attelé (" .. tostring(gone) .. ")")
    for _, v in ipairs(a.vehicles or {}) do check(v._id ~= tr._id, "le joueur ne voit plus l'ancien tracteur") end
    -- rechargé : rien de plus
    reload()
    check(convoyOf(server)[1] == nt and nt._towing == tl, "rechargé : tracteur neuf gardé, attelé")
    check(#VEHICLE_ERRORS == 0, "appels interdits : " .. table.concat(VEHICLE_ERRORS, ", "))
    noErrorLogged(server, "serveur, tracteur d'avant la 0.6.0")
    Vehicle.gloveboxLoot = nil
    SERVER, CLIENTS = nil, {}

    -- 2. solo, convoi est-ouest (le tracteur avance en x)
    local solo, so, sr
    for _, spot in ipairs(server.env.KnoxVisitor.Site.SPOTS) do
        resetWorld()
        solo = newProcess("solo", "solo, tracteur d'avant la 0.6.0, endroit " .. spot.id)
        forceSpot(solo, spot.id)
        solo:boot()
        local plan = planOf(solo)
        local unit
        for _, u in ipairs(plan.units) do if u.kind == "convoy" then unit = u end end
        if unit and (unit.heading == "E" or unit.heading == "W") then
            loadPlan(solo, plan)
            solo:advance(12)
            local a2, b2 = convoyOf(solo)
            sr, so = a2[1], b2[1]
            break
        end
        solo = nil
    end
    check(solo and sr and so and sr._towing == so, "solo : un endroit où le convoi roule est-ouest, convoi posé")
    withPartItems(solo)
    local oldS = makeOld(solo, sr, so)
    Vehicle.gloveboxLoot = "Base.Hammer"
    solo.env.KnoxVisitor.ConvoyCargoPart.init(so, so:getPartById("TrailerTrunk"))
    solo:advance(15)
    Vehicle.gloveboxLoot = nil
    local ntS = convoyOf(solo)[1]
    check(ntS ~= sr and sr._removed == true and ntS._towing == so, "solo : tracteur remplacé et attelé")
    stateKept(ntS, oldS, "solo")
    check((solo.sendAdds or 0) == 0, "solo : rien envoyé (" .. tostring(solo.sendAdds) .. ")")
    noErrorLogged(solo, "solo, tracteur d'avant la 0.6.0")
    ok("convoi d'avant la 0.6.0 : tracteur remplacé 4 cases plus en avant (nord-sud sur le serveur, est-ouest en solo), "
        .. "attelé, avec son état (pièces, essence, boîte à gants, peinture, rouille, moteur, fils, clé, ModData) ; vu par "
        .. "le joueur ; pas maintenant avec quelqu'un dans la cabine, moteur en marche ou clé sur le contact ; pas sans "
        .. "place devant (voiture, case pleine, case pas chargée) ; convoi neuf, attelé ou non, remorque pliée ou tirée "
        .. "par un autre véhicule, tracteur qui tire autre chose : pas touchés")
end)

scenario("convoi et camp (0.2.0 + 0.1.2 + 0.1.3) : le convoi garé hors de la porte, du couloir et de la piste ; sa place libre, rien dessous, pas de zombie contre lui ; la guérite et le mirador loin de lui ; 9 endroits x 4 rotations", function()
    resetWorld()
    local solo = newProcess("solo", "convoi et camp"):boot()
    local KVp = solo.env.KnoxVisitor
    local Site, P, S = KVp.Site, KVp.Site.Plan, srvOf(solo)
    local st, nPlans = {}, 0
    for _, spot in ipairs(Site.SPOTS) do
        local r = Site.ROUTES[spot.id].L
        local natural = r.side
        for _, sd in ipairs({ "N", "E", "S", "W" }) do
            for _, mirror in ipairs({ false, true }) do
                local savedM = P.POST_MIRROR[spot.id]
                P.POST_MIRROR[spot.id] = mirror
                r.side = sd
                local okB, plan = pcall(P.build, spot.id, "L", 120, { saucer = KVp.Saucer, props = KVp.Props, post = true,
                                                                     postZombies = 60, convoy = "vehicles" })
                local okN, base = pcall(P.build, spot.id, "L", 120, { saucer = KVp.Saucer, props = KVp.Props, post = true,
                                                                     postZombies = 60, convoy = "vehicles", buildings = false })
                r.side = natural
                P.POST_MIRROR[spot.id] = savedM
                local tag = spot.id .. "L côté " .. sd .. (mirror and " miroir" or "") .. " véhicules"
                check(okB and plan and plan.side == sd and plan.post.mirror == mirror, tag .. " : plan (" .. tostring(plan) .. ")")
                -- toute la finition avec le convoi (porte, battants, couloir, piste devant l'entrée, C1 à C14) ; la piste du
                -- monde arrive au bout du couloir quand le côté est celui de l'endroit
                finitionChecks(P, Site, plan, tag, st, sd == natural)
                local lane, under = convoyAndCamp(P, Site, S, plan, tag, st)
                -- 0.1.3 : la guérite et le mirador avec le convoi
                check(okN and base and base.guard == nil and base.tower == nil, tag .. " : plan sans bâtiments (" .. tostring(base) .. ")")
                convoyAndBuildings(P, Site, plan, base, lane, under, tag, st)
                nPlans = nPlans + 1
            end
        end
    end
    check(st.width >= 5 and st.gate >= 7, "couloir " .. st.width .. " cases, porte " .. st.gate .. " cases")
    -- 0.6.0 : le convoi fait 22 cases ; entre l'entrée du site L (grillage en v = 26) et le bout du poste, il n'en reste
    -- pas de plus : les rampes de la remorque (boîte extents, z -8,62) sont dans la rangée qui suit celle des battants,
    -- sans les toucher (0,39 case) ; jusqu'à la 0.5, deux rangées au moins
    check(st.convoyGap >= 1 and st.convoyRoad >= 1, "convoi à " .. st.convoyGap .. " rangées des battants, " .. st.convoyRoad .. " de la piste")
    ok("convoi et camp : " .. nPlans .. " plans L en véhicules (9 endroits x 4 rotations, poste en miroir ou non) : " ..
        "tracteur et remorque dans leur place, hors de la porte de " .. st.gate .. " cases, de ses battants, du couloir de " ..
        st.width .. " cases et de la piste (" .. (st.convoyGap - 1) .. " rangées libres au moins entre les battants et le convoi) ; " ..
        "place libre, rien dessous, rien des données retiré pour lui ; aucun des " .. st.zombies .. " zombies contre lui ; " ..
        "la finition entière vérifiée sur chaque plan ; la guérite et le mirador (" .. st.bldCells .. " cases, 150 morceaux " ..
        "du mirador) hors de sa place, de ses boîtes, du couloir et de la porte, " .. (st.bldGap - 1) .. " cases libres au " ..
        "moins entre eux et sa place ; convoi identique sans eux ; aucun zombie sur leurs cases, " .. st.bldMoved .. " déplacés par eux, aucun " ..
        "contre le convoi")
end)

scenario("fichiers : options, traductions FR/EN, chaînes ASCII, syntaxe Kahlua, objets", function()
    -- options
    local so = readFile(MEDIA .. "/sandbox-options.txt")
    local opts = {}
    for name, body in so:gmatch("option%s+KnoxVisitor%.([%w_]+)%s*(%b{})") do
        local o = {}
        for k, v in body:gmatch("([%w_]+)%s*=%s*([^,}]+)") do o[k] = v:gsub("%s+$", "") end
        opts[name] = o
    end
    local function opt(name, typ, def, mn, mx)
        local o = opts[name]
        check(o, "option absente : " .. name)
        check(o.type == typ and o.default == def, "option " .. name .. " : type ou défaut")
        if mn then check(o.min == mn and o.max == mx, "option " .. name .. " : bornes") end
        check(o.page == "KnoxVisitor" and o.translation == "KnoxVisitor_" .. name, "option " .. name .. " : page, traduction")
    end
    opt("SiteEnabled", "boolean", "true")
    opt("SiteSize", "enum", "3")
    check(opts.SiteSize.numValues == "3" and opts.SiteSize.valueTranslation == "KnoxVisitor_SiteSize", "option SiteSize : 3 choix traduits")
    opt("SiteZombies", "integer", "-1", "-1", "300")
    opt("PostZombies", "integer", "60", "0", "100")
    opt("RayDisintegrateChance", "integer", "10", "0", "100")
    opt("LoreLoot", "double", "1.0", "0.0", "5.0")
    opt("VisitorRayRechargeMinutes", "integer", "20", "5", "240")
    resetWorld()
    local q = newProcess("solo", "options"):boot()
    check(q.env.KnoxVisitor.Site.zombieCount() == 120 and q.env.KnoxVisitor.Site.zombieCount("S") == 40
        and q.env.KnoxVisitor.Site.zombieCount("M") == 80 and q.env.KnoxVisitor.Site.size() == "L"
        and q.env.KnoxVisitor.Ray.intervalMinutes() == 20 and q.env.KnoxVisitor.disintegrateChance() == 10
        and q.env.KnoxVisitor.Site.enabled() == true, "défauts du Lua = défauts des options")
    SANDBOX.SiteZombies = 999
    check(q.env.KnoxVisitor.Site.zombieCount() == 300, "300 zombies au plus")
    SANDBOX.SiteZombies = nil
    ok("options de partie : site activé, nombre de zombies, recharge (défauts identiques dans le Lua)")
    -- traductions
    -- tous les fichiers de traduction du mod (ceux des autres lots compris), mêmes clés en FR et en EN ; les clés du
    -- jeu (IG_UI.json du jeu installé : IGUI_PowerConsumption pour la fenêtre du Coeur) comptent aussi
    local T, mine = {}, {}
    for _, lang in ipairs({ "EN", "FR" }) do
        T[lang], mine[lang] = {}, {}
        -- Mod.json (langues, 04/12/2026) traduit la description de mod.info, pas des clés du jeu : FR seulement
        local pj = io.popen('find "' .. MEDIA .. '/lua/shared/Translate/' .. lang .. '" -name "*.json" -not -name Mod.json | sort')
        for path in pj:lines() do
            for k, v in pairs(parseJson(path)) do
                check(mine[lang][k] == nil, lang .. " : clé de traduction en double " .. k)
                T[lang][k] = v
                mine[lang][k] = true
            end
        end
        pj:close()
        local game = readFile(GAME .. "/lua/shared/Translate/" .. lang .. "/IG_UI.json")
        if game then
            for k in game:gmatch('"(IGUI_[%w_]+)"%s*:') do T[lang][k] = T[lang][k] or true end
        else
            T[lang].IGUI_PowerConsumption = true   -- sans le jeu installé : clé vanilla connue
        end
        -- 0.4.0 : infobulles du jeu reprises par nos objets (la combinaison NBC : Tooltip_item_SCBA_NoBackpack)
        local gameTips = readFile(GAME .. "/lua/shared/Translate/" .. lang .. "/Tooltip.json")
        if gameTips then
            for k in gameTips:gmatch('"(Tooltip_[%w_]+)"%s*:') do T[lang][k] = T[lang][k] or true end
        else
            T[lang].Tooltip_item_SCBA_NoBackpack = true   -- sans le jeu installé : clé vanilla connue
        end
        -- 0.6.1 : la tranche « Atteler » du jeu, reprise pour la paire du convoi (KV_ConvoyHitch.lua)
        local gameMenu = readFile(GAME .. "/lua/shared/Translate/" .. lang .. "/ContextMenu.json")
        if gameMenu then
            for k in gameMenu:gmatch('"(ContextMenu_[%w_]+)"%s*:') do T[lang][k] = T[lang][k] or true end
        else
            T[lang].ContextMenu_Vehicle_AttachTrailer = true   -- sans le jeu installé : clé vanilla connue
        end
    end
    for k in pairs(mine.EN) do check(mine.FR[k], "clé EN sans FR : " .. k) end
    for k in pairs(mine.FR) do check(mine.EN[k], "clé FR sans EN : " .. k) end
    local needed = {}
    for name in pairs(opts) do
        needed["Sandbox_KnoxVisitor_" .. name] = true
        needed["Sandbox_KnoxVisitor_" .. name .. "_tooltip"] = true
    end
    for full, s in pairs(MOD_ITEMS) do
        needed[full] = true
        if s.Tooltip then needed[s.Tooltip] = true end
    end
    for _, spot in ipairs(q.env.KnoxVisitor.Site.SPOTS) do needed["IGUI_KV_SiteDesc_" .. spot.id] = true end
    needed["IGUI_ContainerTitle_KV_K7"] = true
    for i = 1, 3 do needed["Sandbox_KnoxVisitor_SiteSize_option" .. i] = true end
    for full in pairs(MOD_VEHICLES) do needed["IGUI_VehicleName" .. full:match("%.(.+)$")] = true end
    needed[q.env.KnoxVisitor.Site.MAP_NOTE] = true
    for k in pairs(TRANSLATIONS_USED) do if k:find("^IGUI_") or k:find("^Tooltip_") then needed[k] = true end end
    for _, f in ipairs(FILE_ORDER) do
        for k in source(f.key):gmatch('getText%("([%w_]+)"') do needed[k] = true end
    end
    local missing = {}
    for k in pairs(needed) do
        for _, lang in ipairs({ "EN", "FR" }) do
            if not T[lang][k] then table.insert(missing, lang .. ":" .. k) end
        end
    end
    table.sort(missing)
    check(#missing == 0, "traductions manquantes : " .. table.concat(missing, ", "))
    ok("traductions FR/EN : JSON valides ; options, objets, infobulles, caisse K-7, carte, " ..
        #q.env.KnoxVisitor.Site.SPOTS .. " descriptions")
    -- la tuile du générateur de Ray Generator (appliances_misc_01_1) n'apparaît dans aucun fichier du mod
    local pr = io.popen('grep -rlE "appliances_misc_01_1([^0-9]|$)" "' .. MEDIA .. '" "' .. MEDIA .. '/../../common" 2>/dev/null')
    local hits = pr:read("a"); pr:close()
    check(hits == "", "tuile réservée à Ray Generator citée : " .. hits)
    -- chaînes ASCII et syntaxe Kahlua
    local nonAscii = {}
    for _, f in ipairs(FILE_ORDER) do
        for _, s in ipairs(luaStrings(source(f.key))) do
            if s.s:find("[\128-\255]") then table.insert(nonAscii, f.key .. ":" .. s.line) end
        end
        local code = luaCode(source(f.key))
        check(not code:find("goto%s") and not code:find("//") and not code:find("[^%w_:.]next%s*%(") and
            not code:find("math%.random"), "Kahlua : goto, //, next ou math.random dans " .. f.key)
        check(not code:find("[^~=<>]~[^=]") and not code:find("[%w%)]%s*&%s*[%w%(]") and not code:find("<<") and
            not code:find(">>"), "Kahlua : opérateur binaire de Lua 5.3 dans " .. f.key)
    end
    check(#nonAscii == 0, "chaînes non ASCII dans le code Lua : " .. table.concat(nonAscii, ", "))
    ok("code Lua : aucune chaîne non ASCII, rien que Kahlua n'a pas (goto, //, next, math.random, opérateurs binaires)")
    -- le Rayon du Visiteur : les réglages de tir du pistolet à rayons de Retro Ray Gun (valeurs de son script 0.3.0)
    local c = MOD_ITEMS["KnoxVisitor.VisitorRay"]
    local RRG_RAYGUN = { MinDamage = "0.9", MaxDamage = "1.4", HitChance = "90", MaxRange = "16.0", SoundRadius = "50",
        CriticalChance = "20.0", CritDmgMultiplier = "4.0", StopPower = "8.0", JamGunChance = "0", SwingSound = "KV_RayShoot" }
    for k, v in pairs(RRG_RAYGUN) do
        check(c[k] == v, "Rayon du Visiteur : " .. k .. " = " .. tostring(c[k]) .. " (" .. v .. " attendu)")
    end
    check(c.Researchablerecipes == nil, "pas de recette à apprendre")
    for _, f in ipairs(FILE_ORDER) do
        check(not source(f.key):find("ProceduralDistributions.list[^\n]*VisitorRay"), "pas de butin au hasard pour le rayon")
    end
    local reg = readFile(MEDIA .. "/registries.lua") or ""
    check(reg:find('AmmoType%.register%("knoxvisitor:visitor_ray_charge", "KnoxVisitor%.VisitorRayCharge"%)') and
        c.AmmoType == "knoxvisitor:visitor_ray_charge", "munition déclarée dans registries.lua")
    -- modèle 3D « Goutte » : le bloc du modèle, ses fichiers, ses trois points d'attache
    local models = readFile(MEDIA .. "/scripts/KnoxVisitor/KV_Models.txt") or ""
    local block = models:match("model%s+VisitorRay%s*(%b{})")
    check(c.WeaponSprite == "KnoxVisitor.VisitorRay" and block ~= nil, "modèle 3D VisitorRay absent")
    block = block or ""
    local mesh, tex = block:match("mesh%s*=%s*([%w_/]+)"), block:match("texture%s*=%s*([%w_/]+)")
    check(mesh == "KnoxVisitor/VisitorRay" and tex == "KnoxVisitor/VisitorRay",
        "le modèle doit être celui du rayon « Goutte » (mesh " .. tostring(mesh) .. ", texture " .. tostring(tex) .. ")")
    local x = readFile(MEDIA .. "/models_X/" .. tostring(mesh) .. ".x") or ""
    check(x:sub(1, 16) == "xof 0303txt 0032" and x:find("Mesh") ~= nil, "fichier du maillage absent ou illisible : " .. tostring(mesh))
    local function pngSize(p)
        local s = readFile(p)
        if not s or s:sub(2, 4) ~= "PNG" then return nil end
        local function u32(i) local a, b, c2, d = s:byte(i, i + 3); return ((a * 256 + b) * 256 + c2) * 256 + d end
        return u32(17), u32(21), s
    end
    local tw, th = pngSize(MEDIA .. "/textures/" .. tostring(tex) .. ".png")
    check(tw == 128 and th == 128, "texture du rayon : 128 x 128 attendu")
    for _, a in ipairs({ "muzzle", "world", "Bip01_Prop2" }) do
        check(block:find("attachment%s+" .. a .. "%s*{") ~= nil, "point d'attache absent : " .. a)
    end
    -- icônes : images 32 x 32 du mod ; la charge a son modèle (maillage du jeu, texture du mod)
    local iw, ih, icon = pngSize(MEDIA .. "/textures/Item_" .. c.Icon .. ".png")
    local ch = MOD_ITEMS["KnoxVisitor.VisitorRayCharge"]
    local cw, chh, cicon = pngSize(MEDIA .. "/textures/Item_" .. ch.Icon .. ".png")
    check(iw == 32 and ih == 32 and cw == 32 and chh == 32, "icônes du rayon et de la charge : 32 x 32 attendu")
    check(icon ~= cicon, "icône du rayon identique à celle de la charge")
    local cblock = models:match("model%s+VisitorRayCharge%s*(%b{})") or ""
    local ctex = cblock:match("texture%s*=%s*([%w_/]+)")
    check(ch.WorldStaticModel == "KnoxVisitor.VisitorRayCharge" and pngSize(MEDIA .. "/textures/" .. tostring(ctex) .. ".png"),
        "modèle de la charge : texture du mod absente")
    -- sons : chaque son du script existe, et chaque fichier .wav cité est dans le mod
    local sounds = readFile(MEDIA .. "/scripts/KnoxVisitor/KV_Sounds.txt") or ""
    for _, k in ipairs({ "AimReleaseSound", "BringToBearSound", "ClickSound", "EquipSound", "ShellFallSound",
                         "SwingSound", "UnequipSound" }) do
        check(sounds:find("sound%s+" .. c[k] .. "%s*{"), "son absent de KV_Sounds.txt : " .. tostring(c[k]))
    end
    for f in sounds:gmatch("file%s*=%s*media/sound/([%w_]+%.wav)") do
        check(readFile(MEDIA .. "/sound/" .. f) ~= nil, "fichier son absent : " .. f)
    end
    -- camions : copies des camouflés du jeu, sans clé (neverSpawnKey après template!, qui recharge le modèle)
    local nv = 0
    for full, body in pairs(MOD_VEHICLES) do
        nv = nv + 1
        if VEHICLE_GEOM[full] then
            check(full:find("^Base%.KV_") and VEHICLE_GEOM[full].neverSpawnKey, "véhicule du convoi " .. full .. " : sans clé (neverSpawnKey)")
        else
            local t, k = body:find("template!%s*=%s*[%w_]+"), body:find("neverSpawnKey%s*=%s*true")
            if full == "Base.KV_VanAmbulance" then
                -- 0.4.0 : copie entière de VanAmbulance du jeu (pas un modèle « template vehicle ») + neverSpawnKey
                check(t and k and k > t, "ambulance : neverSpawnKey = true après son template!")
                local game = readFile(GAME .. "/scripts/generated/vehicles/vehicle_van_ambulance.txt")
                if game then
                    local norm = function(x) return (x:gsub("%s+", " ")) end
                    local gb = game:match("vehicle VanAmbulance%s*(%b{})")
                    local mine = body:gsub("%s*neverSpawnKey%s*=%s*true,%s*/%*.-%*/", "", 1):gsub("%s*neverSpawnKey%s*=%s*true,", "", 1)
                        :gsub("%s*carMechanicsOverlay%s*=%s*[%w_.]+,", "", 1)
                    check(gb and norm(mine):find(norm(gb:sub(2, -2)), 1, true), "ambulance : copie exacte de VanAmbulance du jeu")
                end
            elseif full == "Base.KV_CarLightsKST" then
                -- 0.4.0, le barrage de police : copie entière de CarLightsKST du jeu, qui n'a pas de template! (rien ne
                -- recharge le véhicule après neverSpawnKey ; les « template = » ne copient que pièces, places, zones,
                -- sons, roues et physique : VehicleScript.LoadTemplate) ; la seule ligne en plus : neverSpawnKey = true
                check(k and not t and select(2, body:gsub("neverSpawnKey", "")) == 1, "voiture de police : neverSpawnKey = true, pas de template!")
                local game = readFile(GAME .. "/scripts/generated/vehicles/regionalPoliceVehicles/vehicle_car_lights_kst.txt")
                if game then
                    local norm = function(x) return (x:gsub("%s+", " ")) end
                    local gb = game:match("vehicle CarLightsKST%s*(%b{})")
                    local mine = body:gsub("%s*neverSpawnKey%s*=%s*true,", "", 1):gsub("%s*carMechanicsOverlay%s*=%s*[%w_.]+,", "", 1)
                    check(gb and norm(mine) == norm(gb), "voiture de police : copie exacte de CarLightsKST du jeu")
                end
            else
                check(full:find("^Base%.KV_") and t and k and k > t, "véhicule " .. full .. " : neverSpawnKey = true après template!")
            end
            -- 0.7.2 : schéma de mécanique et butin rangés par nom de script : ceux de l'original
            local model = ({ ["Base.KV_VanAmbulance"] = "VanAmbulance", ["Base.KV_CarLightsKST"] = "CarLightsKST",
                             ["Base.KV_PickUpTruckCamo"] = "PickUpTruck_Camo", ["Base.KV_PickUpVanCamo"] = "PickUpVan_Camo" })[full]
            local o, at = body:match("carMechanicsOverlay%s*=%s*([%w_.]+),"), body:find("carMechanicsOverlay", 1, true)
            check(model and o == "Base." .. model and (t == nil or at > t), "véhicule " .. full .. " : schéma de mécanique de " .. tostring(model))
            local loot = newProcess("server", "butin des véhicules")
            SERVER = loot; loot:boot()
            local dist = loot.env.VehicleDistributions[1]
            check(dist[full:gsub("^Base%.", "")] ~= nil and dist[full:gsub("^Base%.", "")] == dist[model], "véhicule " .. full .. " : butin de " .. model)
            SERVER = nil
        end
    end
    -- 0.4.0 : un modèle entier (« template = X » sans « / ») recopie aussi la physique du modèle et efface nos boîtes
    -- (VehicleScript.LoadTemplate @537 -> copyPhysicsFrom @1-44) : aucune ligne de ce genre après la première boîte
    local convoyTxt = (mediaFile("scripts/KnoxVisitor/KV_Convoy.txt") or ""):gsub("/%*.-%*/", "")
    local convoyBodies = {}
    for name, body in convoyTxt:gmatch("\n%s*vehicle%s+([%w_]+)%s*(%b{})") do convoyBodies["Base." .. name] = body end
    check(convoyBodies["Base.KV_ArmyTractor"] ~= nil, "KV_Convoy.txt relu (avec les mutations de données)")
    do
        local loot = newProcess("server", "butin du tracteur")
        SERVER = loot; loot:boot()
        local V = loot.env.VehicleDistributions
        check(V[1].KV_ArmyTractor and V[1].KV_ArmyTractor.Normal == V.ArmyHeavy, "tracteur : butin du camion lourd de l'armée")
        SERVER = nil
    end
    for full, body in pairs(convoyBodies) do
        local fb = body:find("physics%s+box")
        local fu = body:find("useChassisPhysicsCollision%s*=%s*false")
        if fu and (not fb or fu < fb) then fb = fu end   -- le drapeau aussi est remis à vrai par un modèle entier
        if fb then
            local late
            for st, nm in body:gmatch("()template%s*=%s*([%w_]+)%s*,") do
                if st > fb then late = nm end
            end
            check(late == nil, "véhicule " .. full .. " : « template = " .. tostring(late) .. " » après les boîtes de collision ou leur drapeau (effacés)")
            check(body:find("useChassisPhysicsCollision%s*=%s*false") ~= nil, "véhicule " .. full .. " : boîtes sans useChassisPhysicsCollision = false")
        end
    end
    -- 0.4.0 (essai du 02/12/2026, nuit) : chaque roue du moteur physique porte au plus environ 6 000 N ; au-delà de
    -- 1,8 t de masse en jeu sur 4 roues la caisse s'affaisse (attelé, le tracteur penchait de 5°, posé sur sa boîte)
    local function scriptMass(full)
        local b = convoyBodies[full]
        return b and tonumber(b:match("\n%s*mass%s*=%s*([%d%.]+)"))
    end
    check((scriptMass("Base.KV_ArmyTractor") or 1e9) <= 1300,
        "tracteur : masse du script au plus 1 300 (environ 1,6 t en jeu avec ses pièces ; roues arrière sous leur plafond une fois attelé)")
    for full in pairs(convoyBodies) do
        if full:find("Trailer", 1, true) then
            check((scriptMass(full) or 1e9) <= 500, "remorque " .. full .. " : masse du script au plus 500 (charge du pivot sur le tracteur)")
        end
    end
    -- 0.4.0 (même essai) : la marche jusqu'au siège vise l'étage plancher(origine.y / 2,449), sans marge
    -- (PathFindBehavior2.pathToVehicleSeat @506-526) : l'origine du tracteur doit rester bien au-dessus du sol même
    -- penché. Hauteur au repos = rayon - (roue.y + model.y) (VehicleScript.toBullet @218-254 : attache de la roue à
    -- roue.y + model.y + repos, roue au bout du ressort au repos) ; les véhicules du jeu : 0,21 à 0,46.
    local tb = convoyBodies["Base.KV_ArmyTractor"] or ""
    local mb = tb:match("\n%s*model%s*(%b{})") or ""
    local my = tonumber((mb:match("offset%s*=%s*[%-%d%.]+%s+([%-%d%.]+)"))) or 0
    local originH = 1e9
    for wb in tb:gmatch("\n%s*wheel%s+[%w_]+%s*(%b{})") do
        local wy = tonumber((wb:match("offset%s*=%s*[%-%d%.]+%s+([%-%d%.]+)")))
        local r = tonumber((wb:match("radius%s*=%s*([%d%.]+)")))
        if wy and r and r - (wy + my) < originH then originH = r - (wy + my) end
    end
    check(originH >= 0.30 and originH < 1e9,
        "tracteur : origine au moins 0,30 au-dessus du sol au repos (" .. tostring(originH) .. ") : attelé et penché, la marche jusqu'au siège ne vise pas l'étage -1")
    check(nv == 6 and MOD_VEHICLES["Base.KV_PickUpTruckCamo"] and MOD_VEHICLES["Base.KV_PickUpVanCamo"]
        and MOD_VEHICLES["Base.KV_VanAmbulance"] and MOD_VEHICLES["Base.KV_CarLightsKST"] and VEHICLE_GEOM["Base.KV_ArmyTractor"] and VEHICLE_GEOM["Base.KV_ArmyLowboyTrailer"]
        and VEHICLE_GEOM["Base.KV_ArmyLowboyTrailerT1"] == nil,
        "deux camions camouflés, l'ambulance et la voiture de police (0.4.0), le convoi, sans clé ; plus de remorques d'essai (retirées avant la 0.4.0)")
    -- 0.2.0, le convoi (KV_Convoy.txt) : la remorque a « Trailer » dans son nom, le tracteur non ; les modèles, textures
    -- et briques de pièces cités existent (mod ou jeu) ; une attache « trailer » de chaque côté, à 9 cases d'écart
    -- (0.6.0, M1070 + M1000 ; 5 jusqu'à la 0.5)
    check(not ("Base.KV_ArmyTractor"):find("Trailer") and ("Base.KV_ArmyLowboyTrailer"):find("Trailer"), "« Trailer » dans le nom de la remorque seulement")
    local conv = readFile(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt"):gsub("/%*.-%*/", "")
    -- le jeu cherche un modèle par son nom, sans l'extension : un seul fichier (.fbx, .x ou .glb) par nom
    for mesh in conv:gmatch("mesh%s*=%s*vehicles/([%w_]+)") do
        local found = 0
        for _, ext in ipairs({ ".fbx", ".x", ".glb" }) do
            if readFile(MEDIA .. "/models_X/vehicles/" .. mesh .. ext) then found = found + 1 end
        end
        check(found >= 1, "modèle du convoi absent : " .. mesh)
        check(found <= 1, "modèle du convoi en double (même nom, deux extensions) : " .. mesh)
    end
    for tex in conv:gmatch("Vehicles/([%w_]+)") do
        local mine = readFile(MEDIA .. "/textures/Vehicles/" .. tex .. ".png")
        local game = readFile(GAME .. "/textures/Vehicles/" .. tex .. ".png")
        check(mine or game or GAME_ITEMS == nil, "texture du convoi absente : " .. tex)   -- Veh_* : celles du jeu
    end
    local templates = {}
    do
        local pt = io.popen('find "' .. GAME .. '/scripts" -type f -name "template_*.txt" 2>/dev/null')
        for path in pt:lines() do for tn in (readFile(path) or ""):gmatch("template%s+vehicle%s+([%w_]+)") do templates[tn] = true end end
        pt:close()
    end
    for tn in conv:gmatch("\n%s*template%s*=%s*([%w_]+)") do
        check(next(templates) == nil or templates[tn], "brique de pièces inconnue du jeu : " .. tn)
    end
    local gT, gL = VEHICLE_GEOM["Base.KV_ArmyTractor"].att.trailer, VEHICLE_GEOM["Base.KV_ArmyLowboyTrailer"].att.trailer
    check(gT and gL and gL.offset[3] - gT.offset[3] == 9 and gT.offset[2] == gL.offset[2], "sellette et pivot : même hauteur, 9 cases d'écart")
    for _, sz in ipairs({ "S", "M", "L" }) do
        for _, o in ipairs(q.env.KnoxVisitor.Site.LAYOUTS[sz].objects) do
            if o.script then
                check(MOD_VEHICLES[o.script] or GAME_VEHICLES == nil or GAME_VEHICLES[o.script], "véhicule du plan inconnu : " .. o.script)
            end
        end
    end
    -- tenue des soldats : ArmyCamoGreen du jeu + casque et gilet pare-balles toujours (homme et femme)
    local HELMET, VEST = "9709be80-dbd9-4f98-90a6-aaab8e87cd28", "1a437dbb-cee9-4013-8e8a-e158acf98b62"
    local combat = MOD_OUTFITS.KV_ArmyCombat
    check(combat and combat.Male and combat.Female, "tenue KV_ArmyCombat (homme et femme) dans media/clothing/clothing.xml")
    for sex, body in pairs(combat or {}) do
        for _, g in ipairs({ HELMET, VEST }) do
            local item = body:match("<m_items>%s*<itemGUID>" .. g:gsub("%-", "%%-") .. "</itemGUID>%s*</m_items>")
            check(item, sex .. " : casque et gilet toujours portés (sans probabilité, sans remplaçant)")
        end
    end
    local guidTable = readFile(GAME .. "/fileGuidTable.xml")
    if guidTable then
        check(guidTable:find("Hat_Army.xml</path>%s*<guid>" .. HELMET:gsub("%-", "%%-")) and
              guidTable:find("Vest_BulletArmy.xml</path>%s*<guid>" .. VEST:gsub("%-", "%%-")), "GUID du casque et du gilet du jeu")
        for sex, body in pairs(combat or {}) do
            for g in body:gmatch("<itemGUID>([^<]+)</itemGUID>") do
                check(guidTable:find("<guid>" .. g:gsub("%-", "%%-") .. "</guid>"), sex .. " : objet de tenue inconnu " .. g)
            end
        end
    end
    ok("Rayon du Visiteur : réglages de tir du pistolet à rayons, munition à part déclarée, ni recette ni butin ; " ..
        "modèle « Goutte » (maillage, texture 128 px, 3 attaches), icônes 32 px, sons présents ; camions sans clé ; " ..
        "tenue de combat des soldats (casque et gilet du jeu)")
end)

---------------------------------------------------------------------------------------------------
-- La guérite et le mirador (0.1.3, version A « Barrage de Louisville », choisie par le joueur le 02/12/2026 ; étude
-- R_batiments.md, § 4.5 et § 5.5) : escaliers complets, rien dans le couloir ni dans la porte, toits seulement sur
-- l'intérieur, posés une seule fois (même après un arrêt brutal), vus par un joueur arrivé plus tard (scénario
-- d'intégration : checkBuildings), déterministes aux 9 endroits, dans les 3 tailles et les 4 rotations.
-- sols refusés sous un bâtiment : le cratère (terre, argile, brûlé), l'aire, la glissade. La cour de terre de l'entrée
-- (layout.floor.road, dans le cordon) peut porter la guérite : la piste du monde, elle, est hors du cordon ou dans le couloir.
local BLD_BAD_FLOOR = { dirt = true, clay = true, burnt = true, helipad = true, skid = true }
local STAIR_TYPE = { fixtures_stairs_01_3 = "stairsBW", fixtures_stairs_01_4 = "stairsMW", fixtures_stairs_01_5 = "stairsTW" }

-- Ce que les bâtiments mettent dans un plan, en texte (déterminisme).
local function buildingText(plan)
    local t = {}
    local keys = {}
    for k in pairs(plan.squares) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local op = plan.squares[k]
        for _, o in ipairs(op.objs or {}) do if o.bld then t[#t + 1] = k .. ":" .. o.sprite .. ":" .. tostring(o.edge) end end
        if op.bld and op.floor then t[#t + 1] = k .. ":F:" .. tostring(op.floor.base) .. ":" .. table.concat(op.floor.overlays, ",") end
    end
    for _, u in ipairs(plan.units) do
        if u.kind == "building" or u.bld then
            t[#t + 1] = u.id .. ":" .. table.concat(u.keys, ";")
            for _, pt in ipairs(u.parts or {}) do t[#t + 1] = pt.x .. "," .. pt.y .. "," .. pt.z .. ":" .. pt.kind .. ":" .. pt.sprite .. ":" .. tostring(pt.edge) end
        end
    end
    return table.concat(t, "\n")
end

-- Tous les contrôles du plan d'une taille à un endroit ; base : le même plan sans bâtiments (options.buildings = false).
local function buildingPlanChecks(P, Site, plan, base, tag, st)
    local layout = Site.LAYOUTS[plan.size]
    local c, cor, sq = layout.cordon, layout.corridor, plan.squares
    local g = layout.buildings.guard
    local roofG, tower
    for _, u in ipairs(plan.units) do
        if u.id == "roofGuard" then roofG = u elseif u.kind == "building" then tower = u end
    end
    check(plan.guard and roofG and g, tag .. " : la guérite")
    check((tower ~= nil) == (plan.size ~= "S") and (plan.tower ~= nil) == (plan.size ~= "S"), tag .. " : un mirador en M et L, pas en S")
    -- 1. rien dans le couloir du convoi ni dans la porte de 7 cases, tout dans le cordon ; ni sur le sol du cratère, de
    -- l'aire ou de la piste, ni sur une autre réserve (soucoupe, véhicule, convoi, K-7)
    -- (un mur sur un bord de case ou le pilier WallSE de la guérite ne prend pas la case : seul le couloir les refuse)
    local cells, solid = {}, {}
    for k, op in pairs(sq) do
        if op.reserved == "building" then cells[k] = "case réservée"; solid[k] = true end
        for _, o in ipairs(op.objs or {}) do
            if o.bld then
                cells[k] = o.sprite
                if not o.edge and o.sprite ~= "industry_trucks_01_3" then solid[k] = true end
            end
        end
    end
    for _, pt in ipairs(tower and tower.parts or {}) do cells[pt.x .. "," .. pt.y] = pt.sprite; solid[pt.x .. "," .. pt.y] = true end
    for k, w2 in pairs(cells) do
        local op = sq[k]
        local u, v = toLocal(plan, op.x, op.y)
        check(not (u >= cor[1] and u <= cor[3] and v >= cor[2] and v <= cor[4]), tag .. " : " .. w2 .. " dans le couloir en (" .. u .. "," .. v .. ")")
        check(not (solid[k] and u >= -3 and u <= 3 and v >= c - 1 and v <= c + 1), tag .. " : " .. w2 .. " dans la porte en (" .. u .. "," .. v .. ")")
        check(math.abs(u) <= c and math.abs(v) <= c, tag .. " : " .. w2 .. " hors du cordon en (" .. u .. "," .. v .. ")")
        local b = base.squares[k]
        check(not (b and b.reserved), tag .. " : " .. w2 .. " sur une réserve " .. tostring(b and b.reserved) .. " en " .. k)
        local bad = b and b.floor and BLD_BAD_FLOOR[b.floor.kind]
        check(not bad, tag .. " : " .. w2 .. " sur le sol " .. tostring(b and b.floor and b.floor.kind) .. " en " .. k)
    end
    -- 2. rien du plan perdu (le décor du cratère cède sa place), aucun bord changé, tous les zombies
    local function objSet(p2)
        local set = {}
        for k, op in pairs(p2.squares) do
            for _, o in ipairs(op.objs or {}) do
                if not o.bld and not o.sprite:find("^d_generic_1_") then
                    local id = k .. "|" .. o.sprite .. "|" .. tostring(o.edge or o.sign)
                    set[id] = (set[id] or 0) + 1
                end
            end
        end
        return set
    end
    local s1, s2 = objSet(base), objSet(plan)
    for id, n2 in pairs(s1) do check(s2[id] == n2, tag .. " : objet du plan perdu " .. id) end
    for id, n2 in pairs(s2) do check(s1[id] == n2, tag .. " : objet du plan en plus " .. id) end
    for k, op in pairs(base.squares) do
        local e1, e2 = op.edges, sq[k] and sq[k].edges
        check(tostring(e1 and e1.N) == tostring(e2 and e2.N) and tostring(e1 and e1.W) == tostring(e2 and e2.W), tag .. " : bord du plan changé en " .. k)
    end
    check(plan.zombiePlaced == base.zombiePlaced and plan.zombiePlaced == plan.zombieTotal, tag .. " : zombies " .. plan.zombiePlaced)
    -- 3. la guérite : intérieur 3 x 2 réservé, au bon endroit du repère local ; dix segments fermés en panneaux gris ; une
    -- porte côté couloir sur la case la plus proche de l'entrée, la case devant libre (la lampe est au-dessus) ; trois
    -- fenêtres, grillagées dehors ; crasse sur les murs ; pilier au sud-est du monde ; meubles dedans
    local G = plan.guard
    local inside = {}
    for x = G.x0, G.x0 + G.w - 1 do
        for y = G.y0, G.y0 + G.h - 1 do
            local k = x .. "," .. y
            local op = sq[k]
            inside[k] = true
            check(op and op.reserved == "building" and op.bld and op.floor and op.floor.base == "floors_interior_tilesandwood_01_18",
                tag .. " : intérieur de la guérite en " .. k)
            local u, v = toLocal(plan, x, y)
            check(u >= g.u and u < g.u + g.w and v >= g.v and v < g.v + g.h, tag .. " : intérieur hors de sa place (" .. u .. "," .. v .. ")")
        end
    end
    check(G.w * G.h == 6, tag .. " : intérieur de 6 cases")
    local wall, overs = {}, {}
    for _, op in pairs(sq) do
        for _, o in ipairs(op.objs or {}) do
            if o.bld and o.edge and o.edge ~= "P" then
                for sd in o.edge:gmatch(".") do
                    local ek = op.x .. "," .. op.y .. "," .. sd
                    if o.over then
                        overs[ek] = overs[ek] or {}
                        table.insert(overs[ek], o.sprite)
                    else
                        check(not wall[ek], tag .. " : deux murs sur le bord " .. ek)
                        wall[ek] = o.sprite
                    end
                end
            end
        end
    end
    local boundary = {}
    for x = G.x0, G.x0 + G.w - 1 do
        table.insert(boundary, { x, G.y0, "N", true }); table.insert(boundary, { x, G.y0 + G.h, "N", false })
    end
    for y = G.y0, G.y0 + G.h - 1 do
        table.insert(boundary, { G.x0, y, "W", true }); table.insert(boundary, { G.x0 + G.w, y, "W", false })
    end
    local nDoor, nWin, doorSeg = 0, 0, nil
    for _, b in ipairs(boundary) do
        local ek = b[1] .. "," .. b[2] .. "," .. b[3]
        local spr = wall[ek]
        check(spr, tag .. " : guérite ouverte sur le bord " .. ek)
        local num = tonumber(spr:match("^industry_trucks_01_(%d+)$") or "")
        check(num and (num <= 3 or (num >= 8 and num <= 11)), tag .. " : mur de la guérite " .. spr .. " (panneaux gris)")
        local ov = {}
        for _, o in ipairs(overs[ek] or {}) do ov[o] = true end
        if num == 10 or num == 11 then
            nDoor = nDoor + 1; doorSeg = b
        elseif num ~= 2 then   -- le coin nord-ouest (une seule tuile pour deux bords) n'a pas de crasse
            check(ov["overlay_grime_wall_01_" .. (b[4] and ((b[3] == "N") and 17 or 16) or ((b[3] == "N") and 41 or 40))],
                tag .. " : mur sans crasse en " .. ek)
        end
        if num == 8 or num == 9 then
            nWin = nWin + 1
            local bars = ov["location_shop_mall_01_19"] or ov["location_shop_mall_01_18"]
            check((bars ~= nil) == (not b[4]), tag .. " : grille de fenêtre (dehors seulement) en " .. ek)
        end
    end
    check(#boundary == 10 and nDoor == 1 and nWin == 3, tag .. " : une porte et trois fenêtres (" .. nDoor .. ", " .. nWin .. ")")
    local ox, oy = doorSeg[1], doorSeg[2]
    if doorSeg[3] == "W" then ox = ox - 1 else oy = oy - 1 end
    local inX, inY, outX, outY = doorSeg[1], doorSeg[2], ox, oy
    if not inside[inX .. "," .. inY] then inX, inY, outX, outY = ox, oy, doorSeg[1], doorSeg[2] end
    local iu, iv = toLocal(plan, inX, inY)
    local ou, ov2 = toLocal(plan, outX, outY)
    check(inside[inX .. "," .. inY] and iu == g.u and iv == g.v + g.h - 1 and ou == g.u - 1 and ov2 == iv,
        tag .. " : porte côté couloir, près de l'entrée (" .. iu .. "," .. iv .. " -> " .. ou .. "," .. ov2 .. ")")
    local front = sq[outX .. "," .. outY]
    check(front and not front.reserved, tag .. " : la case devant la porte")
    local lamps = 0
    for _, o in ipairs(front.objs or {}) do
        if o.bld and o.sprite:find("^lighting_outdoor_01_3[2367]$") then lamps = lamps + 1
        else check(o.edge or o.sign, tag .. " : case devant la porte encombrée par " .. o.sprite) end
    end
    check(lamps == 1, tag .. " : une lampe au-dessus de la porte")
    local pillar = sq[(G.x0 + G.w) .. "," .. (G.y0 + G.h)]
    local okP = false
    for _, o in ipairs(pillar and pillar.objs or {}) do if o.bld and o.sprite == "industry_trucks_01_3" then okP = true end end
    check(okP, tag .. " : pilier au coin sud-est du monde")
    local furn = { table = 0, chair = 0, radio = 0, locker = 0 }
    for k, op in pairs(sq) do
        local hasTable = false
        for _, o in ipairs(op.objs or {}) do if o.bld and o.sprite:find("^furniture_tables_high_01_") then hasTable = true end end
        for _, o in ipairs(op.objs or {}) do
            local kind = (o.sprite:find("^furniture_tables_high_01_") and "table") or (o.sprite:find("^furniture_seating_indoor_01_") and "chair")
                or (o.sprite == "appliances_com_01_10" and "radio") or (o.sprite:find("^location_military_generic_01_") and "locker")
            if o.bld and kind then
                furn[kind] = furn[kind] + 1
                check(inside[k], tag .. " : " .. o.sprite .. " hors de la guérite en " .. k)
                if kind == "radio" then check(hasTable, tag .. " : radio de la guérite par terre") end
            end
        end
    end
    check(furn.table == 2 and furn.chair == 1 and furn.radio == 1 and furn.locker == 1, tag .. " : meubles de la guérite")
    -- le toit de la guérite : sur les 6 cases de l'intérieur seulement, à z = 1, tuile de sol
    check(roofG.kind == "roof" and roofG.bld and roofG.z == plan.z + 1 and roofG.sprite == "roofs_03_55" and #roofG.keys == 6,
        tag .. " : toit de la guérite (unité « roof », 6 cases, z = 1)")
    check(TILE_PROPS[roofG.sprite] == nil or TILE_PROPS[roofG.sprite].solidfloor, tag .. " : toit en tuile de sol")
    for _, k in ipairs(roofG.keys) do
        check(inside[k], tag .. " : toit de la guérite hors de l'intérieur en " .. k)
        for _, gname in ipairs(roofG.grime[k]) do
            check(gname:find("^overlay_grime_floor_01_") and (GAME_TILES == nil or GAME_TILES[gname]), tag .. " : crasse du toit " .. gname)
        end
    end
    -- 4. le mirador (M, L) : bloc de 5 x 6 réservé, niveaux 0 à 3, morceaux triés par niveau (sols d'abord), 2 volées
    -- complètes (chaque marche du haut a son palier, chaque marche du bas ses deux marches à l'ouest et une arrivée :
    -- au sol, une case libre ; à l'étage, un sol), toit de 25 cases sur la cabine seulement, près du cratère
    if tower then
        local T = plan.tower
        check(#tower.keys == 30, tag .. " : bloc du mirador de 5 x 6 cases")
        for _, k in ipairs(tower.keys) do
            local op = sq[k]
            check(op and op.reserved == "building" and op.bld, tag .. " : case du mirador pas réservée " .. k)
            for _, o in ipairs(op.objs or {}) do check(o.bld, tag .. " : objet du plan sur le mirador " .. o.sprite) end
        end
        local F, S, levels = {}, {}, {}
        local lastZ, lastF, roofN, steps = -1, 0, 0, 0
        for _, pt in ipairs(tower.parts) do
            local k3 = pt.x .. "," .. pt.y .. "," .. pt.z
            check(pt.x >= T.x0 and pt.x <= T.x0 + 4 and pt.y >= T.y0 and pt.y <= T.y0 + 5, tag .. " : morceau du mirador hors de son bloc " .. k3)
            check(pt.z >= lastZ, tag .. " : morceaux du mirador pas triés par niveau")
            if pt.z > lastZ then lastZ, lastF = pt.z, 0 end
            local isObj = (pt.kind == "F") and 0 or 1
            check(isObj >= lastF, tag .. " : un sol posé après un objet du même niveau (" .. k3 .. ")")
            lastF = isObj
            levels[pt.z] = true
            check(GAME_TILES == nil or GAME_TILES[pt.sprite], tag .. " : tuile inconnue du jeu " .. pt.sprite)
            if pt.kind == "F" then
                F[k3] = true
                check(TILE_PROPS[pt.sprite] == nil or TILE_PROPS[pt.sprite].solidfloor, tag .. " : sol plein " .. pt.sprite)
                if pt.z == plan.z + 3 then
                    roofN = roofN + 1
                    check(pt.y <= T.y0 + 4, tag .. " : toit du mirador hors de la cabine en " .. k3)
                end
            elseif pt.kind == "S" then
                S[k3] = pt.sprite
                steps = steps + 1
                local pr = TILE_PROPS[pt.sprite]
                check(STAIR_TYPE[pt.sprite] and (pr == nil or pr[STAIR_TYPE[pt.sprite]]), tag .. " : marche d'escalier " .. pt.sprite)
            end
        end
        check(steps == 6 and levels[plan.z] and levels[plan.z + 1] and levels[plan.z + 2] and levels[plan.z + 3] and not levels[plan.z + 4],
            tag .. " : deux volées (" .. steps .. " marches), niveaux 0 à 3")
        check(roofN == 25, tag .. " : toit du mirador de 25 cases (" .. roofN .. ")")
        for k3, spr in pairs(S) do
            local x, y, z = k3:match("^(-?%d+),(-?%d+),(-?%d+)$")
            x, y, z = tonumber(x), tonumber(y), tonumber(z)
            if spr == "fixtures_stairs_01_5" then
                check(F[(x - 1) .. "," .. y .. "," .. (z + 1)], tag .. " : marche du haut sans palier en " .. k3)
            elseif spr == "fixtures_stairs_01_3" then
                check(S[(x - 1) .. "," .. y .. "," .. z] == "fixtures_stairs_01_4" and S[(x - 2) .. "," .. y .. "," .. z] == "fixtures_stairs_01_5",
                    tag .. " : volée incomplète en " .. k3)
                if z == plan.z then
                    local e = sq[(x + 1) .. "," .. y]
                    check(e and e.reserved == "building" and not e.objs and e.floor, tag .. " : pied de l'escalier encombré en " .. k3)
                else
                    check(F[(x + 1) .. "," .. y .. "," .. z], tag .. " : pied de la 2e volée sans sol en " .. k3)
                end
            end
        end
        local d = math.sqrt((T.x0 + 2 - plan.x) ^ 2 + (T.y0 + 2 - plan.y) ^ 2)
        check(d <= 24, tag .. " : mirador loin du cratère")
        st.towerDist = math.max(st.towerDist or 0, d)
    end
    -- 5. toutes les tuiles existent dans le jeu installé
    for _, op in pairs(sq) do
        for _, o in ipairs(op.objs or {}) do
            if o.bld then check(GAME_TILES == nil or GAME_TILES[o.sprite], tag .. " : tuile inconnue du jeu " .. o.sprite) end
        end
        if op.bld and op.floor then
            for _, o in ipairs(op.floor.overlays) do check(GAME_TILES == nil or GAME_TILES[o], tag .. " : fondu inconnu " .. o) end
            check(op.floor.base == nil or GAME_TILES == nil or GAME_TILES[op.floor.base], tag .. " : sol inconnu " .. tostring(op.floor.base))
        end
    end
    st.plans = (st.plans or 0) + 1
end

scenario("bâtiments (0.1.3, A « Barrage de Louisville ») : guérite et mirador dans le plan, 9 endroits, 3 tailles, 4 rotations", function()
    resetWorld()
    local solo = newProcess("solo", "bâtiments, plan"):boot()
    local KVp = solo.env.KnoxVisitor
    local Site, P = KVp.Site, KVp.Site.Plan
    local function opts(size, b)
        return { saucer = KVp.Saucer, props = KVp.Props, convoy = "props", post = size == "L", postZombies = 60, buildings = b }
    end
    local st = {}
    for _, spot in ipairs(Site.SPOTS) do
        for _, size in ipairs({ "S", "M", "L" }) do
            local plan = P.build(spot.id, size, P.DEFAULT_ZOMBIES[size], opts(size))
            local base = P.build(spot.id, size, P.DEFAULT_ZOMBIES[size], opts(size, false))
            buildingPlanChecks(P, Site, plan, base, spot.id .. size, st)
            check(buildingText(plan) == buildingText(P.build(spot.id, size, P.DEFAULT_ZOMBIES[size], opts(size))),
                spot.id .. size .. " : bâtiments différents d'une construction à l'autre")
        end
    end
    local texts = {}
    for _, size in ipairs({ "S", "M", "L" }) do
        local r = Site.ROUTES.I[size]
        local saved = r.side
        for _, sd in ipairs({ "N", "E", "S", "W" }) do
            r.side = sd
            local okB, plan = pcall(P.build, "I", size, P.DEFAULT_ZOMBIES[size], opts(size))
            local okC, base = pcall(P.build, "I", size, P.DEFAULT_ZOMBIES[size], opts(size, false))
            r.side = saved
            check(okB and okC and plan and base and plan.side == sd, "I" .. size .. " côté " .. sd .. " : " .. tostring(plan))
            buildingPlanChecks(P, Site, plan, base, "I" .. size .. " côté " .. sd, st)
            texts[size .. sd] = buildingText(plan)
        end
        check(texts[size .. "N"] ~= texts[size .. "E"], size .. " : la guérite tourne avec le plan")
    end
    -- aucun bord du plan sur un mur de la guérite ni sur une case réservée (deux murets ajoutés pour l'essai)
    local function sandbags(pl)
        local n2 = 0
        for _, op in pairs(pl.squares) do for _, o in ipairs(op.objs or {}) do if o.sprite:find("^carpentry_02_1[234]$") then n2 = n2 + 1 end end end
        return n2
    end
    local ref = sandbags(P.build("G", "S", 0, opts("S")))
    local walls = Site.LAYOUTS.S.walls
    table.insert(walls, { "sandbag", 7, 9, "W" })    -- sur le mur est de la guérite
    table.insert(walls, { "sandbag", 5, 10, "W" })   -- dans la guérite
    local okW, pW = pcall(P.build, "G", "S", 0, opts("S"))
    table.remove(walls); table.remove(walls)
    check(okW and sandbags(pW) == ref, "bord du plan posé sur la guérite (" .. tostring(okW and sandbags(pW)) .. "/" .. ref .. ")")
    -- les données : la guérite à côté du couloir, le mirador seulement en M et L, le nid de sacs retiré
    check(Site.LAYOUTS.S.buildings.tower == nil and Site.LAYOUTS.M.buildings.tower and Site.LAYOUTS.L.buildings.tower,
        "données : mirador en M et L seulement")
    ok("bâtiments : " .. st.plans .. " plans (9 endroits x S, M, L ; 4 rotations de chaque taille) : guérite fermée, porte côté " ..
        "couloir, meubles dedans, toit sur ses 6 cases seulement ; mirador en M et L, 2 volées complètes (paliers, pieds " ..
        "libres), niveaux 0 à 3 triés, toit de 25 cases sur la cabine, à " .. string.format("%.1f", st.towerDist) .. " cases au " ..
        "plus du cratère ; rien dans le couloir, la porte, le cratère, l'aire ou une réserve ; rien du plan perdu ; " ..
        "aucun bord du plan sur la guérite ; déterministe")
end)

scenario("bâtiments (0.1.3) : posés par le serveur une seule fois, arrêt brutal, case bloquée, monde d'avant la 0.1.3", function()
    -- 1. solo L : rien avant que le bloc soit construit, puis tout ; marques par case
    resetWorld()
    local solo = newProcess("solo", "bâtiments"):boot()
    local plan = planOf(solo)
    local tower, roofG
    for _, u in ipairs(plan.units) do if u.kind == "building" then tower = u elseif u.id == "roofGuard" then roofG = u end end
    check(plan.size == "L" and tower and roofG, "plan L avec la guérite et le mirador")
    local op1 = plan.squares[tower.keys[1]]
    loadRect(solo, op1.x - 1, op1.y - 1, op1.x + 1, op1.y + 1)
    solo:advance(5)
    local d = siteOf(solo)
    check(not d.units.tower, "mirador : rien avant que tout son bloc soit construit")
    for _, sq in pairs(solo.world.squares) do check(sq._z == 0, "rien à l'étage avant le mirador") end
    loadPlan(solo, plan, 3)
    solo:advance(12)
    local nAll = checkBuildings(solo, plan, "solo")
    check(d.units.tower and d.units.roofGuard, "guérite et mirador notés « faits »")
    for _, pt in ipairs(tower.parts) do
        check(solo.world.squares[key(pt.x, pt.y, pt.z)]._md.KV_bld, "marque KV_bld sur chaque case du mirador")
    end
    for _, k in ipairs(roofG.keys) do check(sqAt(solo, plan.squares[k].x, plan.squares[k].y)._md.KV_bsq, "marque KV_bsq") end
    -- 2. arrêt brutal, la carte enregistrée mais pas le ModData global : rien de reposé
    d.units.tower, d.units.roofGuard = nil, nil
    solo:advance(3)
    check(d.units.tower and checkBuildings(solo, plan, "après un arrêt brutal") == nAll, "arrêt brutal : rien en double")
    -- 3. arrêt brutal, le morceau de carte de la moitié ouest du mirador pas enregistré (il revient d'avant la pose) :
    -- l'autre moitié n'est pas reposée, celle-ci l'est
    local T = plan.tower
    local partsAt = {}
    for _, pt in ipairs(tower.parts) do
        local k3 = key(pt.x, pt.y, pt.z)
        partsAt[k3] = partsAt[k3] or {}
        partsAt[k3][pt.sprite] = true
    end
    local reverted = 0
    for k3, sprites in pairs(partsAt) do
        local sqx = solo.world.squares[k3]
        if sqx._x <= T.x0 + 1 then
            if sqx._z == plan.z then
                for i = #sqx._objects, 1, -1 do
                    if sprites[sqx._objects[i]._sprite._name] then table.remove(sqx._objects, i) end
                end
                sqx._md.KV_bld = nil
            else
                solo.world.squares[k3] = nil
            end
            reverted = reverted + 1
        end
    end
    d.units.tower = nil
    solo:advance(3)
    check(reverted >= 10 and checkBuildings(solo, plan, "morceau de carte revenu d'avant") == nAll,
        "arrêt brutal, une moitié du mirador perdue : reposée, l'autre pas en double (" .. reverted .. " cases)")
    noErrorLogged(solo, "bâtiments")
    -- 4. une case du bloc bloquée par un joueur avant la construction : pas de mirador (ni étage, ni marche)
    resetWorld()
    local s2 = newProcess("solo", "bâtiments, case bloquée"):boot()
    local p2 = planOf(s2)
    local t2
    for _, u in ipairs(p2.units) do if u.kind == "building" then t2 = u end end
    local b2 = p2.squares[t2.keys[7]]
    loadRect(s2, b2.x - 1, b2.y - 1, b2.x + 1, b2.y + 1)
    playerBuilt(s2, b2.x, b2.y)
    loadPlan(s2, p2, 3)
    s2:advance(12)
    check(sqAt(s2, b2.x, b2.y)._md.KV_sq == 2 and siteOf(s2).units.tower and logged(s2, "tower: square"), "case bloquée : mirador refusé, noté")
    for _, sq in pairs(s2.world.squares) do
        for _, o in ipairs(sq._objects) do check(not spriteName(o):find("^fixtures_stairs_01_"), "case bloquée : aucune marche posée") end
        if sq._z > 0 then
            for _, o in ipairs(sq._objects) do check(spriteName(o) ~= "industry_01_38", "case bloquée : aucun étage du mirador") end
        end
    end
    -- 5. un monde commencé avant la 0.1.3 (cases construites sans la marque KV_bsq) : ni toit de guérite ni mirador
    -- sur l'ancien nid de sacs ; le toit de la baraque, lui, est posé
    resetWorld()
    local s3 = newProcess("solo", "bâtiments, monde de la 0.1.2"):boot()
    local p3 = planOf(s3)
    loadPlan(s3, p3, 3)
    srvOf(s3).drain(100000)
    check(marked(s3, p3) == p3.count, "monde de la 0.1.2 : tout construit")
    for _, sq in pairs(s3.world.squares) do sq._md.KV_bsq = nil end
    s3:advance(3)
    local roofsG, upper = 0, 0
    for _, sq in pairs(s3.world.squares) do
        if sq._z > 0 then
            for _, o in ipairs(sq._objects) do
                if spriteName(o) == "roofs_03_55" then roofsG = roofsG + 1 end
                if spriteName(o) ~= ROOF_TILE then upper = upper + 1 end
            end
        end
    end
    check(roofsG == 0 and upper == 0 and #roofTiles(s3) == 25 and logged(s3, "built before 0.1.3"),
        "monde de la 0.1.2 : ni toit de guérite ni mirador (" .. roofsG .. ", " .. upper .. "), toit de la baraque posé")
    ok("bâtiments (serveur) : mirador posé quand tout son bloc est construit, chaque morceau une fois à son niveau, " ..
        "marque KV_bld par case ; arrêt brutal (ModData global perdu, ou une moitié du mirador revenue d'avant) : rien en " ..
        "double, la moitié perdue reposée ; case bloquée : pas de mirador ; monde d'avant la 0.1.3 : ni toit de guérite ni " ..
        "mirador sur l'ancien nid")
end)

---------------------------------------------------------------------------------------------------
-- 0.4.0 : les tenues de nos zombies, leur habillage, et la zone KV_Site des zombies de la région.

scenario("tenues (0.4.0) : chaque tenue tirée existe pour le sexe tiré (site, poste, pilote, zone KV_Site)", function()
    resetWorld()
    local solo = newProcess("solo", "tenues"):boot()
    local Site = solo.env.KnoxVisitor.Site
    local P = Site.Plan
    -- { tenue, femmes %, d'où } : une femme dans une tenue sans version femme reste nue (pickOutfitFemale @12-17 rend 0,
    -- IsoZombie.dressInPersistentOutfitID @24-28), un homme de même sans version homme
    local uses = {}
    for k, z in pairs(P.ZOMBIE) do uses[#uses + 1] = { z.outfit, z.female, "P.ZOMBIE." .. k } end
    for k, o in pairs(P.POST_OUTFIT) do uses[#uses + 1] = { o, P.POST_FEMALE[o] or 20, "P.POST_OUTFIT." .. k } end
    for o, f in pairs(P.POST_FEMALE) do uses[#uses + 1] = { o, f, "P.POST_FEMALE." .. o } end
    -- 0.4.0 : le mélange (P.MIX) met la tenue « to » à un zombie de la tenue « from », avec ses femmes
    check(type(P.MIX) == "table" and #P.MIX == 1 and P.MIX[1].to == "KV_HazmatArmy", "P.MIX : combinaisons kaki seulement (0.4.1 : plus de masques à gaz)")
    for _, m in ipairs(P.MIX) do
        for k, z in pairs(P.ZOMBIE) do
            if z.outfit == m.from then uses[#uses + 1] = { m.to, z.female, "P.MIX " .. m.from .. " -> " .. m.to .. " (" .. k .. ")" } end
        end
        uses[#uses + 1] = { m.to, P.POST_FEMALE[m.from] or 20, "P.MIX " .. m.to .. " (poste)" }
    end
    check(Site.Pilot and Site.Pilot.OUTFIT, "pilote chargé (server/KnoxVisitor/KV_PilotServer.lua)")
    uses[#uses + 1] = { Site.Pilot.OUTFIT, Site.Pilot.FEMALE_CHANCE, "pilote" }
    check(#uses >= 20, "tenues lues (" .. #uses .. ")")
    for _, u in ipairs(uses) do
        local sx = outfitSexes(u[1])
        check(sx ~= nil, u[3] .. " : tenue inconnue des deux clothing.xml : " .. tostring(u[1]))
        check(type(u[2]) == "number" and u[2] >= 0 and u[2] <= 100, u[3] .. " : femmes de 0 à 100 %")
        if sx then
            check(u[2] <= 0 or sx.Female, u[3] .. " : " .. u[1] .. " à " .. u[2] .. " % de femmes, sans version femme (zombie nu)")
            check(u[2] >= 100 or sx.Male, u[3] .. " : " .. u[1] .. " avec des hommes, sans version homme (zombie nu)")
        end
    end
    check(GAME_OUTFIT_SEX == nil or (GAME_OUTFIT_SEX.Ghillie and GAME_OUTFIT_SEX.Ghillie.Male and not GAME_OUTFIT_SEX.Ghillie.Female),
        "jeu : Ghillie en homme seulement (sinon revoir ce contrôle)")
    -- la définition de zone du mod
    check(Site.ZONE_TYPE == "ZombiesType" and Site.ZONE_NAME == "KV_Site", "zone : type ZombiesType, nom KV_Site")
    local defs = solo.env.ZombiesZoneDefinition
    local def = defs and defs[Site.ZONE_NAME]
    check(type(def) == "table", "ZombiesZoneDefinition." .. tostring(Site.ZONE_NAME) .. " définie")
    local total, n, chances = 0, 0, {}
    for _, o in pairs(def or {}) do
        if type(o) == "table" then
            n = n + 1
            total = total + (tonumber(o.chance) or 0)
            chances[o.name] = (chances[o.name] or 0) + (tonumber(o.chance) or 0)
            check(W.SHARES[o.name], "zone : seulement des soldats et des combinaisons (" .. tostring(o.name) .. ")")
            local sx = outfitSexes(o.name)
            check(sx and ((sx.Male and sx.Female) or o.gender), "zone : " .. tostring(o.name) ..
                " sans les deux sexes ni gender (tenue ordinaire au hasard : applyDefinition @38-50)")
            check(o.room == nil and o.mandatory == nil, "zone : ni pièce ni tenue obligatoire")
        end
    end
    check(n >= 2 and total > 100, "zone : total des chances " .. total .. " > 100 (sinon tiré sur 100 : getRandomOutfitInSetList @36-61)")
    -- 0.4.0 : les parts du site (P.SHARES, P.MIX) : casque 45, masque 18, kaki 22, jaune 15
    local want = { ArmyCamoGreen = P.SHARES.army * 100, HazardSuit = P.SHARES.hazmat * 100 }   -- 0.4.1
    for _, m in ipairs(P.MIX) do
        want[m.to] = m.share
        want[m.from] = want[m.from] - m.share
    end
    for o, sh in pairs(W.SHARES) do
        check(math.abs((want[o] or 0) - sh) < 0.01, "plan : part de " .. o .. " " .. tostring(want[o]) .. " (" .. sh .. " voulus)")
        check(math.abs((chances[o] or 0) / total * 100 - sh) < 0.01, "zone : part de " .. o .. " " ..
            tostring(chances[o]) .. "/" .. total .. " (" .. sh .. " % voulus, comme le site)")
    end
    check(def and def.chanceToSpawn == nil and def.toSpawn == nil, "zone : toujours appliquée (chanceToSpawn absent = -1)")
    check(GAME_ZZD == nil or (defs.Army and defs.Default), "définitions du jeu chargées (Army, Default)")
    ok("tenues : " .. #uses .. " usages (site, poste, mélange, pilote) existent pour le sexe tiré ; zone KV_Site : " .. n ..
        " tenues militaires des deux sexes, total " .. total .. " > 100, parts du site (63/22/15)")
end)

-- 0.4.0 : la combinaison NBC de l'armée (vêtement, objet, GUID, texture, icône) et les tenues KV_ArmyNBC, KV_HazmatArmy.
local X = {}
function X.png(path)
    local d = readFile(path)
    if not d or d:sub(1, 8) ~= "\137PNG\r\n\26\n" then return nil end
    local function u32(k) local a, b, c, e = d:byte(k, k + 3); return ((a * 256 + b) * 256 + c) * 256 + e end
    return u32(17), u32(21)
end
function X.tag(x, tag) return x and x:match("<" .. tag .. ">([^<]*)</" .. tag .. ">") end
function X.all(x, tag)
    local t = {}
    for v in (x or ""):gmatch("<" .. tag .. ">([^<]*)</" .. tag .. ">") do t[#t + 1] = v end
    return t
end
function X.noComments(x) return ((x or ""):gsub("<!%-%-.-%-%->", "")) end
function X.esc(g) return (g:gsub("%-", "%%-")) end
function X.always(body, g)   -- objet toujours porté : son <m_items> sans probabilité ni remplaçant
    return body:match("<m_items>%s*<itemGUID>" .. X.esc(g) .. "</itemGUID>%s*</m_items>") ~= nil
end
-- emplacements exclus par le masque NBC (BodyLocations.lua:129-135 : FULL_HAT exclut HAT, MASK, MASK_EYES, MASK_FULL,
-- RIGHT_EYE, LEFT_EYE, EYES)
X.FULL_HAT = { ["base:hat"] = true, ["base:mask"] = true, ["base:maskeyes"] = true, ["base:maskfull"] = true,
               ["base:righteye"] = true, ["base:lefteye"] = true, ["base:eyes"] = true }

scenario("vêtements (0.4.0) : combinaison NBC de l'armée (vêtement, objet, GUID, texture, icône), tenues KV_ArmyNBC et KV_HazmatArmy", function()
    local SUIT, MASK = "747d7c8a-65c8-4826-af78-117fd23399a2", "3ecbd0ed-beef-4532-9823-c2a9437e8484"
    local HELMET, VEST = "9709be80-dbd9-4f98-90a6-aaab8e87cd28", "1a437dbb-cee9-4013-8e8a-e158acf98b62"
    -- 1. le fileGuidTable du mod : chaque vêtement existe, GUID = son m_GUID, neuf (absent du jeu), unique
    local gameGuids = readFile(GAME .. "/fileGuidTable.xml")
    local entries = {}
    for path, guid in X.noComments(mediaFile("fileGuidTable.xml")):gmatch("<path>([^<]+)</path>%s*<guid>([^<]+)</guid>") do
        entries[#entries + 1] = { path = path, guid = guid }
    end
    check(#entries >= 1, "media/fileGuidTable.xml du mod : au moins un vêtement")
    local modGuid, declared, vanilla = {}, {}, 0
    for _, e in ipairs(entries) do
        local rel = e.path:match("^media/(clothing/clothingItems/[%w_]+%.xml)$")
        check(rel, "fileGuidTable : chemin " .. e.path)
        check(not declared[e.guid], "fileGuidTable : GUID en double " .. e.guid)
        declared[e.guid] = true
        local gameEntry = gameGuids and gameGuids:find("<path>" .. e.path .. "</path>%s*<guid>" .. e.guid:gsub("%-", "%%-") .. "</guid>")
        if gameEntry then
            -- 0.4.1 : un vêtement du jeu utilisé par nos tenues, redéclaré avec son chemin et son GUID du jeu (la
            -- version 42 cherche les vêtements d'une tenue de mod avec le préfixe du mod)
            vanilla = vanilla + 1
        else
            local x = X.noComments(mediaFile(rel))
            check(x:find("<clothingItem>", 1, true), "fileGuidTable : vêtement absent " .. e.path)
            check(X.tag(x, "m_GUID") == e.guid, "fileGuidTable : GUID de " .. e.path .. " différent de son m_GUID")
            check(gameGuids == nil or not gameGuids:find(e.guid, 1, true), "fileGuidTable : GUID déjà pris par le jeu " .. e.guid)
            modGuid[e.guid] = rel:match("([%w_]+)%.xml$")
        end
    end
    -- 0.4.1 (essai du joueur du 03/12/2026 : des zombies en sous-vêtements) : chaque vêtement de nos tenues est déclaré
    -- dans le fileGuidTable du mod (OutfitManager.parse -> ClothingItemReference.setModID : « KnoxVisitor-<guid> »)
    local missing = {}
    for g in X.noComments(mediaFile("clothing/clothing.xml")):gmatch("<itemGUID>([^<]+)</itemGUID>") do
        if not declared[g] then missing[#missing + 1] = g end
    end
    check(#missing == 0, "fileGuidTable du mod : chaque vêtement de nos tenues déclaré (" .. #missing .. " absents : " ..
        table.concat(missing, ", "):sub(1, 120) .. ")")
    check(gameGuids == nil or vanilla == 34, "fileGuidTable du mod : les 34 vêtements du jeu de nos tenues (" .. vanilla .. ")")
    check(modGuid[SUIT] == "KV_HazmatSuitArmy", "la combinaison NBC de l'armée dans le fileGuidTable du mod")
    -- 2. le vêtement : maillage et masques du corps de HazmatSuit du jeu ; texture du mod (le jeu la cherche à
    -- "media/textures/" .. textureChoices .. ".png", sans tenir compte des majuscules : ZomboidFileSystem.getString)
    local ci = X.noComments(mediaFile("clothing/clothingItems/KV_HazmatSuitArmy.xml"))
    local gci = readFile(GAME .. "/clothing/clothingItems/HazmatSuit.xml")
    if gci then
        for _, tag in ipairs({ "m_MaleModel", "m_FemaleModel", "m_AltMaleModel", "m_AltFemaleModel", "m_Static",
                               "m_AllowRandomHue", "m_AllowRandomTint", "m_AttachBone" }) do
            check(X.tag(ci, tag) == X.tag(gci, tag), "vêtement : " .. tag .. " comme HazmatSuit du jeu")
        end
        check(table.concat(X.all(ci, "m_Masks"), ",") == table.concat(X.all(gci, "m_Masks"), ","), "vêtement : masques du corps de HazmatSuit")
    end
    local tex = {}
    local pf = io.popen('find "' .. MEDIA .. '/textures" -type f -name "*.png" 2>/dev/null')
    for path in pf:lines() do tex[path:sub(#MEDIA + 2):lower()] = path end
    pf:close()
    local choices = X.all(ci, "textureChoices")
    check(#choices == 1, "vêtement : une texture (" .. #choices .. ")")
    local rel = "textures/" .. (choices[1] or ""):gsub("\\", "/") .. ".png"
    local texPath = tex[rel:lower()]
    check(texPath, "vêtement : texture introuvable dans le mod (media/" .. rel .. ")")
    local tw, th = X.png(texPath)
    local gw, gh = X.png(GAME .. "/textures/Clothes/Hazmat/Hazmat_Yellow.png")
    check(tw == 256 and th == 256 and (gw == nil or (gw == tw and gh == th)), "vêtement : texture 256 x 256, comme celle du jeu")
    -- 3. l'objet : le seul relié au vêtement ; copie de HazmatSuit du jeu sauf ClothingItem et Icon ; icône 32 x 32
    local users = {}
    for full, it in pairs(MOD_ITEMS) do if it.ClothingItem == "KV_HazmatSuitArmy" then users[#users + 1] = full end end
    check(#users == 1 and users[1] == "KnoxVisitor.HazmatSuitArmy", "un seul objet relie le vêtement KV_HazmatSuitArmy (" ..
        table.concat(users, ", ") .. ")")
    local it = MOD_ITEMS["KnoxVisitor.HazmatSuitArmy"] or {}
    local iw, ih = X.png(MEDIA .. "/textures/Item_" .. tostring(it.Icon) .. ".png")
    check(iw == 32 and ih == 32, "objet : icône Item_" .. tostring(it.Icon) .. ".png de 32 x 32")
    local GAME_CLOTHING, LOC = nil, nil   -- objets du jeu ; vêtement -> emplacement (BodyLocation ou CanBeEquipped)
    local pi = io.popen('find "' .. GAME .. '/scripts/generated/items" -type f -name "*.txt" 2>/dev/null')
    for path in pi:lines() do
        GAME_CLOTHING, LOC = GAME_CLOTHING or {}, LOC or {}
        for full, g in pairs(parseItems(readFile(path) or "")) do
            GAME_CLOTHING[full] = g
            if g.ClothingItem then LOC[g.ClothingItem] = g.BodyLocation or g.CanBeEquipped end
        end
    end
    pi:close()
    if GAME_CLOTHING then
        local v = GAME_CLOTHING["Base.HazmatSuit"]
        check(v, "jeu : objet Base.HazmatSuit")
        local keys = {}
        for k in pairs(v) do keys[k] = true end
        for k in pairs(it) do keys[k] = true end
        for k in pairs(keys) do
            if k ~= "ClothingItem" and k ~= "Icon" then
                check(it[k] == v[k], "objet : " .. k .. " = " .. tostring(it[k]) .. " (HazmatSuit du jeu : " .. tostring(v[k]) .. ")")
            end
        end
        for full, g in pairs(GAME_CLOTHING) do check(g.ClothingItem ~= "KV_HazmatSuitArmy", "jeu : " .. full .. " a notre vêtement") end
    end
    -- 4. les tenues du mod : deux sexes, même GUID neuf pour les deux, objets connus
    local gameCx = readFile(GAME .. "/clothing/clothing.xml")
    local outfitGuid = {}
    for _, name in ipairs({ "KV_ArmyCombat", "KV_ArmyNBC", "KV_HazmatArmy", "KV_Pilot" }) do
        check(MOD_OUTFITS[name] and MOD_OUTFITS[name].Male and MOD_OUTFITS[name].Female, "tenue " .. name .. " : homme et femme")
    end
    for name, sexes in pairs(MOD_OUTFITS) do
        local g = X.tag(sexes.Male or sexes.Female, "m_Guid")
        check(g and X.tag(sexes.Female or sexes.Male, "m_Guid") == g, "tenue " .. name .. " : même GUID homme et femme")
        check(not outfitGuid[g], "tenue " .. name .. " : GUID déjà pris par " .. tostring(outfitGuid[g]))
        outfitGuid[g] = name
        check(gameCx == nil or not gameCx:find(g, 1, true), "tenue " .. name .. " : GUID déjà pris par une tenue du jeu")
        for sex, body in pairs(sexes) do
            for ig in body:gmatch("<itemGUID>([^<]+)</itemGUID>") do
                check(modGuid[ig] or gameGuids == nil or gameGuids:find("<guid>" .. ig .. "</guid>", 1, true),
                    "tenue " .. name .. " (" .. sex .. ") : objet inconnu " .. ig)
            end
        end
    end
    -- 5. KV_ArmyNBC = KV_ArmyCombat, masque NBC au lieu du casque, sans ce que le masque exclut (lunettes)
    local byGuid = {}   -- GUID -> nom du vêtement du jeu
    for nm, g in (gameGuids or ""):gmatch("<path>media/clothing/clothingItems/([%w_]+)%.xml</path>%s*<guid>([^<]+)</guid>") do byGuid[g] = nm end
    local function excluded(entry)   -- un <m_items> dont un objet irait sur un emplacement exclu par le masque
        for g in entry:gmatch("<itemGUID>([^<]+)</itemGUID>") do
            if LOC and byGuid[g] and X.FULL_HAT[LOC[byGuid[g]] or ""] then return byGuid[g] end
        end
        return nil
    end
    local function items(b)
        local t = {}
        for e in b:gmatch("<m_items>(.-)</m_items>") do t[#t + 1] = (e:gsub("%s+", "")) end
        return t
    end
    local function flags(b)
        return (b:gsub("<m_items>.-</m_items>", ""):gsub("<m_Name>[^<]*</m_Name>", ""):gsub("<m_Guid>[^<]*</m_Guid>", ""):gsub("%s+", ""))
    end
    local dropped = 0
    for _, sex in ipairs({ "Male", "Female" }) do
        local body, combat = (MOD_OUTFITS.KV_ArmyNBC or {})[sex] or "", (MOD_OUTFITS.KV_ArmyCombat or {})[sex] or ""
        check(X.always(body, MASK) and X.always(body, VEST), sex .. " : KV_ArmyNBC : masque NBC et gilet pare-balles toujours portés")
        check(not body:find(HELMET, 1, true), sex .. " : KV_ArmyNBC : pas de casque (le masque NBC l'exclut)")
        for _, e in ipairs(items(body)) do
            local bad = excluded(e:gsub(X.esc(MASK), ""))
            check(bad == nil, sex .. " : KV_ArmyNBC : " .. tostring(bad) .. " avec le masque NBC (emplacement exclu)")
        end
        if LOC then
            local want = {}
            for _, e in ipairs(items(combat)) do
                local e2 = e:gsub(X.esc(HELMET), MASK)
                if excluded(e2:gsub(X.esc(MASK), "")) then dropped = dropped + 1 else want[#want + 1] = e2 end
            end
            check(table.concat(want, "|") == table.concat(items(body), "|"), sex .. " : KV_ArmyNBC = KV_ArmyCombat au masque et aux lunettes près")
        end
        check(flags(body) == flags(combat), sex .. " : KV_ArmyNBC : réglages de KV_ArmyCombat")
    end
    check(LOC == nil or dropped == 2, "KV_ArmyNBC : les lunettes de KV_ArmyCombat retirées (homme et femme : " .. dropped .. ")")
    -- 6. KV_HazmatArmy = HazardSuit du jeu (la combinaison seule) avec notre combinaison
    local gameHaz = {}
    for sex, b in (gameCx or ""):gmatch("<m_(%a+)Outfits>(.-)</m_%a+Outfits>") do
        if X.tag(b, "m_Name") == "HazardSuit" then gameHaz[sex] = b end
    end
    for _, sex in ipairs({ "Male", "Female" }) do
        local body = (MOD_OUTFITS.KV_HazmatArmy or {})[sex] or ""
        local ig = X.all(body, "itemGUID")
        check(#ig == 1 and X.always(body, SUIT), sex .. " : KV_HazmatArmy : la combinaison NBC de l'armée seule, toujours")
        if gameHaz[sex] then
            check(flags(body) == flags(gameHaz[sex]), sex .. " : KV_HazmatArmy : réglages de la tenue HazardSuit du jeu")
        end
    end
    ok("vêtements : combinaison NBC de l'armée (GUID neuf dans le fileGuidTable du mod = m_GUID, maillage et masques de " ..
        "HazmatSuit, texture du mod " .. tw .. " x " .. th .. " trouvée par textureChoices, objet copie de Base.HazmatSuit sauf vêtement et " ..
        "icône 32 x 32, seul relié au vêtement) ; tenues du mod homme et femme, GUID neufs ; KV_ArmyNBC = KV_ArmyCombat " ..
        "avec le masque NBC sans casque ni lunettes ; KV_HazmatArmy = HazardSuit du jeu avec notre combinaison")
end)

-- Les zombies d'un processus (les nôtres) : nus, fiche différente de la tenue, comptes par tenue.
local function dressReport(zs, skip)
    local r = { n = 0, naked = 0, badRecord = 0, outfits = {}, female = 0 }
    for _, z in ipairs(zs) do
        if z ~= skip then
            r.n = r.n + 1
            if z._visual == nil then r.naked = r.naked + 1 end
            -- (une graine qui laisse nu, changée après la fiche par la surveillance ou le balayage : le jeu remet la fiche à
            -- jour au déchargement du morceau, ZombiePopulationManager.removeChunkFromWorld @277)
            if z._record ~= z._id and not badSeed(z._record) then r.badRecord = r.badRecord + 1 end
            r.outfits[tostring(z._outfit)] = (r.outfits[tostring(z._outfit)] or 0) + 1
            if z._female then r.female = r.female + 1 end
        end
    end
    return r
end
local function loggedCount(proc, pat)
    local best = 0
    for _, l in ipairs(proc.logs) do
        local v = tonumber(l:match(pat))
        if v and v > best then best = v end
    end
    return best
end

scenario("habillage (0.4.0) : nos zombies habillés avant leur fiche, rhabillés s'ils naissent nus (solo, serveur)", function()
    -- 1. solo, taille L à l'endroit I (le champ près de Rosewood) : les vêtements arrivent 5 ticks après la 1re demande
    resetWorld()
    local solo = newProcess("solo", "habillage")
    forceSpot(solo, "I")
    solo:boot()
    local plan = planOf(solo)
    local D = solo.env.KnoxVisitor.Dress
    check(D and type(D.spawn) == "function", "KnoxVisitor.Dress chargé")
    -- 0.4.0, vu en jeu le 02/12/2026 (soir) : des graines de KV_ArmyCombat et KV_ArmyNBC qui laissent nu (badSeed).
    -- Vêtements déjà chargés (le cas vu en jeu : « dressed at birth ») : un nouveau tirage à la naissance, avant la
    -- fiche ; aucun zombie nu, fiches justes
    do
        solo.syncClothes = true
        local made, bad0 = {}, 0
        for i = 1, 90 do
            local lst = D.spawn(plan.x + 400 + (i % 9), plan.y + 3 + math.floor(i / 9), 0, i % 2 == 0 and "KV_ArmyCombat" or "KV_ArmyNBC", 15)
            made[#made + 1] = lst:get(0)
        end
        local nk, rec = 0, 0
        for _, z in ipairs(made) do
            if z._bare or z._visual == nil then nk = nk + 1 end
            if z._record ~= z._id then rec = rec + 1 end
        end
        check(nk == 0 and rec == 0, "graines qui laissent nu : retirées à la naissance (" .. nk .. " nus, " .. rec .. " fiches différentes sur 90)")
        -- 0.4.1, vu en jeu le 03/12/2026 (journal et vidéos du joueur) : le gilet et le masque jamais vus ; chaque tirage
        -- était jugé raté et le 8e gardé, nu une fois sur trois. Maintenant : jamais nu, fiche juste
        solo.sigHidden = true
        local nk2, rec2 = 0, 0
        for i = 1, 90 do
            local z = D.spawn(plan.x + 410 + (i % 9), plan.y + 3 + math.floor(i / 9), 0, i % 2 == 0 and "KV_ArmyCombat" or "KV_ArmyNBC", 15):get(0)
            made[#made + 1] = z
            if z._bare or z._visual == nil then nk2 = nk2 + 1 end
            if z._record ~= z._id then rec2 = rec2 + 1 end
        end
        solo.sigHidden = nil
        check(nk2 == 0 and rec2 == 0, "pièce obligatoire jamais vue (0.4.1) : aucun nu à la naissance (" .. nk2 .. " nus, " .. rec2 .. " fiches différentes sur 90)")
        -- le pilote : un tirage raté lui laisse un haut au hasard (pas nu) ; sa combinaison de vol manque : nouveau tirage
        local topOnly = 0
        for i = 1, 30 do
            local z = D.spawn(plan.x + 420 + (i % 6), plan.y + 3 + math.floor(i / 6), 0, "KV_Pilot", 15):get(0)
            made[#made + 1] = z
            if z._topOnly or z._bare then topOnly = topOnly + 1 end
        end
        check(topOnly == 0, "pilote : jamais sans sa combinaison de vol (" .. topOnly .. " sur 30)")
        for _, z in ipairs(made) do
            for k = #solo.zombies, 1, -1 do if solo.zombies[k] == z then table.remove(solo.zombies, k) end end
        end
        solo.syncClothes = nil
        solo.clothesAt = nil
    end
    solo.players = { newPlayer(solo, "solo", plan.x + 400, plan.y, 0, 0) }
    loadPlan(solo, plan, 3)
    solo:advance(1)
    local early = {}
    for _, z in ipairs(solo.zombies) do if z._visual == nil then early[#early + 1] = z end end
    check(#early > 0 and #D.watch > 0, "des zombies nés nus pendant le chargement des vêtements (" .. #early .. ")")
    -- un objet zombie réutilisé par le jeu pour un autre zombie avant le contrôle (createZombieOutsideWorld @173-230) :
    -- pas touché
    local reused = D.watch[1].z
    local otherId = pickOutfitId(solo, "Generic01", reused._female == true)
    reused._id, reused._outfit, reused._visual, reused._record = otherId, "Generic01", "Generic01", otherId
    solo:advance(12)
    check(#solo.zombies == 180 + rbCount(plan).zombies, "120 + 60 zombies, et ceux du barrage (" .. #solo.zombies .. ")")
    local r = dressReport(solo.zombies, reused)
    check(r.naked == 0, "aucun zombie nu (" .. r.naked .. " sur " .. r.n .. ")")
    check(r.badRecord == 0, "fiche de la réserve = tenue du zombie (" .. r.badRecord .. " différentes)")
    local mil = 0
    for o, c in pairs(r.outfits) do if W.POST[o] then mil = mil + c end end
    -- 0.4.0 : et les 2 policiers du barrage de police (tenue PoliceState du jeu)
    check(mil + (r.outfits.PoliceState or 0) == r.n and (r.outfits.PoliceState or 0) == 2,
        "que des tenues militaires et des combinaisons, et les 2 policiers du barrage (" .. mil .. "/" .. r.n .. ")")
    check((r.outfits.ArmyCamoGreen or 0) > 0 and (r.outfits.KV_HazmatArmy or 0) > 0 and r.outfits.KV_ArmyNBC == nil, "soldats en tenue de base et combinaisons kaki habillés (0.4.1)")
    check(reused._outfit == "Generic01" and reused._id == otherId, "objet réutilisé : pas rhabillé dans notre tenue")
    local resets = 0
    for _, z in ipairs(early) do if z ~= reused and (z._resets or 0) >= 1 then resets = resets + 1 end end
    -- (>= : le balayage du site, 0.4.0, rhabille aussi tout zombie resté nu dans le site, avec son propre numéro)
    check(resets >= #early - 1, "rhabillés avec resetModelNextFrame (" .. resets .. "/" .. (#early - 1) .. ")")
    -- 0.4.0 : chaque rhabillage d'un zombie déjà affiché (surveillance ou balayage) a son propre resetModelNextFrame
    local pending = 0
    for _, z in ipairs(solo.zombies) do if z._needReset then pending = pending + 1 end end
    check(pending == 0, "aucun zombie rhabillé sans resetModelNextFrame (" .. pending .. ")")
    -- la surveillance seule (un zombie hors du balayage du site, déjà affiché, nu) : rhabillé avec son numéro ET
    -- resetModelNextFrame (ici le balayage passe d'habitude avant elle et cachait l'oubli : mutation survivante)
    local lone = Zombie.make({ _proc = solo, _x = plan.x - 300, _y = plan.y - 300, _z = 0, _female = false, _md = {},
        _id = pickOutfitId(solo, "ArmyCamoGreen", false), _shown = true })   -- 0.4.1 : une tenue des soldats du site
    lone._outfit = outfitIdName(lone._id)
    table.insert(D.watch, { z = lone, id = lone._id, due = D.tick, tries = 0 })
    D.onTick()
    check(lone._init == true and lone._needReset == nil and (lone._resets or 0) == 1 and #D.watch == 0,
        "surveillance : zombie nu rhabillé avec son numéro et resetModelNextFrame")
    check(#D.watch == 0, "liste de surveillance vidée")
    check(r.female > 0 and r.female < r.n * 0.4, "des femmes, pas trop (" .. r.female .. "/" .. r.n .. ")")
    -- le journal : une ligne par minute de jeu
    check(logged(solo, "dress: ") and loggedCount(solo, "(%d+) waiting for clothes") > 0 and
        loggedCount(solo, "(%d+) re%-dressed") > 0 and loggedCount(solo, "(%d+) lost") >= 1,
        "journal : nés nus, rhabillés, objet réutilisé")
    -- retour de la réserve par la fiche (partie enregistrée pendant qu'ils étaient réels, ⏳ code natif) : même tenue,
    -- même sexe
    local same = 0
    for _, z in ipairs(solo.zombies) do
        if z ~= reused then
            local back = solo:realizeZombie(z._x, z._y, z._z, z._record)
            if back._outfit == z._outfit and back._female == z._female then same = same + 1 end
        end
    end
    check(same == r.n, "revenus de la réserve : même tenue, même sexe (" .. same .. "/" .. r.n .. ")")

    -- 2. serveur et un joueur : la fiche a notre tenue (pas celle de la zone tirée à la création) ; le joueur reçoit
    -- le numéro et voit des zombies habillés
    resetWorld()
    local server = newProcess("server", "serveur")
    SERVER = server
    forceSpot(server, "I")
    server:boot()
    local sp = planOf(server)
    local a = newProcess("client", "joueur A"); a.user = "alice"
    CLIENTS = { a }
    a:boot()
    check(a.env.KnoxVisitor.Dress == nil, "server/KV_Dress.lua s'arrête chez un joueur")
    server.players = { newPlayer(server, "alice", sp.x, sp.y - 40, 11) }
    a.players = { newPlayer(a, "alice", sp.x, sp.y - 40, 11) }
    loadPlan(server, sp)
    server:advance(12)
    flush()
    local rs = dressReport(server.zombies)
    local nz = 180 + rbCount(sp).zombies      -- 0.4.0 : et les 4 du barrage de police
    check(#server.zombies == nz and rs.naked == 0 and rs.badRecord == 0,
        "serveur : " .. nz .. " zombies, aucun nu, fiches justes (" .. rs.naked .. ", " .. rs.badRecord .. ")")
    local ra = dressReport(a.zombies)
    check(#a.zombies == nz and ra.naked == 0, "joueur : " .. nz .. " zombies habillés (" .. ra.naked .. " nus)")
    local sameA = 0
    for i, z in ipairs(server.zombies) do
        local c = a.zombies[i]
        if c and c._outfit == z._outfit and c._female == z._female then sameA = sameA + 1 end
    end
    check(sameA == nz, "joueur : même tenue et même sexe que le serveur (" .. sameA .. ")")
    ok("habillage : " .. r.n .. " zombies en solo (" .. #early .. " nés nus, rhabillés par le même numéro, " ..
        "resetModelNextFrame), fiche = tenue, retour de la réserve identique ; objet réutilisé pas touché ; journal ; " ..
        "serveur et joueur : " .. nz .. " habillés (barrage compris), même tenue chez le joueur")
end)

-- Nos zones KV_Site d'un processus.
local function kvZones(proc, name)
    local t = {}
    for _, zn in ipairs(proc.world.zones) do
        if zn._name == (name or "KV_Site") and zn._type == "ZombiesType" then t[#t + 1] = zn end
    end
    return t
end
local function zoneRect(plan, m)
    local bb = plan.bbox
    return bb.x0 - m, bb.y0 - m, bb.x1 - bb.x0 + 1 + 2 * m, bb.y1 - bb.y0 + 1 + 2 * m
end
local function reboot(proc, name)
    local q = newProcess(proc.kind, name)
    q.moddata, q.world = deepcopy(proc.moddata), proc.world
    for _, sq in pairs(proc.world.squares) do sq._proc = q end
    q:boot()
    return q
end

scenario("zone KV_Site (0.4.0) : les zombies de la région en tenue de l'armée sur le site ; une seule zone ; site coupé", function()
    resetWorld()
    local solo = newProcess("solo", "zone")
    forceSpot(solo, "I")
    solo:boot()
    local Site = solo.env.KnoxVisitor.Site
    local plan = planOf(solo)
    local m = Site.ZONE_MARGIN
    local zs = kvZones(solo)
    check(#zs == 1 and solo.zoneRegistrations == 1, "nouveau monde : une zone KV_Site (" .. #zs .. ")")
    local zn = zs[1]
    local x, y, w, h = zoneRect(plan, m)
    check(zn and zn._x == x and zn._y == y and zn._w == w and zn._h == h and zn._z == 0 and m >= 4,
        "zone : rectangle du plan (camp et poste) agrandi de " .. tostring(m) .. " cases")
    check(logged(solo, "zone KV_Site at"), "zone notée dans le journal")
    -- les zombies de la région : dans la zone, des soldats et des combinaisons ; dehors, des tenues ordinaires
    local ins = { n = 0, army = 0, hazmat = 0, female = 0, by = {} }
    for _ = 1, 1500 do
        local z1 = solo:realizeZombie(x + solo:rand(w), y + solo:rand(h), 0, 0)
        ins.n = ins.n + 1
        ins.by[z1._outfit or "?"] = (ins.by[z1._outfit or "?"] or 0) + 1
        if z1._outfit == "ArmyCamoGreen" then ins.army = ins.army + 1   -- 0.4.1 : la tenue de base du jeu
        elseif z1._outfit == "HazardSuit" or z1._outfit == "KV_HazmatArmy" then ins.hazmat = ins.hazmat + 1 end
        if z1._female then ins.female = ins.female + 1 end
    end
    check(ins.army + ins.hazmat == ins.n, "zone : que des soldats et des combinaisons (" .. (ins.army + ins.hazmat) .. "/" .. ins.n .. ")")
    check(math.abs(ins.army / ins.n - 0.63) <= 0.05, "zone : environ 63 % de soldats (" .. ins.army .. "/" .. ins.n .. ")")
    -- 0.4.0 : tous les types de militaires, aux parts du site (45/18/22/15 %), à 4 points près
    for o, sh in pairs(W.SHARES) do
        check(math.abs((ins.by[o] or 0) / ins.n * 100 - sh) <= 4, "zone : " .. o .. " " .. tostring(ins.by[o]) .. "/" .. ins.n ..
            " (" .. sh .. " % voulus)")
    end
    check(ins.female > ins.n * 0.08 and ins.female < ins.n * 0.25, "zone : environ 15 % de femmes (" .. ins.female .. "/" .. ins.n .. ")")
    local civ = 0
    for _ = 1, 300 do
        local z2 = solo:realizeZombie(x - 40 - solo:rand(100), y + solo:rand(h), 0, 0)
        if z2._outfit == "Generic01" then civ = civ + 1 end
    end
    check(civ == 300, "hors de la zone : tenues ordinaires (" .. civ .. "/300)")
    -- un des nôtres puis un zombie de la région : notre OnZombieCreate ne touche que le nôtre
    local D = solo.env.KnoxVisitor.Dress
    D.spawn(x - 60, y, 0, "KV_ArmyCombat", 15)
    local after = solo:realizeZombie(x - 61, y, 0, 0)
    check(solo.zombies[#solo.zombies]._outfit == "KV_ArmyCombat" and after._outfit == "Generic01",
        "zombie de la région juste après un des nôtres : pas habillé par nous")
    -- déjà vu ailleurs (fiche en tenue ordinaire) puis entré dans la zone : garde sa tenue (limite connue)
    local seenId = pickOutfitId(solo, "Generic01", false)
    local seen = solo:realizeZombie(x + 3, y + 3, 0, seenId)
    check(seen._outfit == "Generic01", "zombie déjà vu : garde sa tenue (seuls ceux jamais vus prennent celle de la zone)")
    -- la zone Army du jeu ne suffirait pas : surtout des tenues ordinaires (total des chances 15 sur 100)
    if GAME_ZZD then
        local army = ZoneC.make({ _name = "Army", _type = "ZombiesType", _x = 0, _y = 0, _z = 0, _w = 10, _h = 10 })
        table.insert(solo.world.zones, army)
        local armyCiv = 0
        for _ = 1, 300 do if solo:realizeZombie(solo:rand(10), solo:rand(10), 0, 0)._outfit == "Generic01" then armyCiv = armyCiv + 1 end end
        table.remove(solo.world.zones)
        check(armyCiv > 200, "zone Army du jeu : surtout des tenues ordinaires (" .. armyCiv .. "/300)")
    end

    -- rechargement : la zone revient avec la carte (map_zone.bin) ; rien de posé en plus
    local again = reboot(solo, "zone rechargée")
    check(#kvZones(again) == 1 and (again.zoneRegistrations or 0) == 0, "rechargement : la zone gardée, pas de doublon (" ..
        #kvZones(again) .. ", " .. tostring(again.zoneRegistrations) .. ")")
    local again2 = reboot(again, "zone rechargée 2")
    check(#kvZones(again2) == 1, "deuxième rechargement : toujours une zone")
    -- taille changée avant le début : l'ancienne retirée, la nouvelle posée
    SANDBOX.SiteSize = 1
    local s = reboot(again2, "zone taille S")
    local ps = planOf(s)
    local zs2 = kvZones(s)
    local sx, sy, sw, sh = zoneRect(ps, m)
    check(ps.size == "S" and #zs2 == 1 and zs2[1]._x == sx and zs2[1]._y == sy and zs2[1]._w == sw and zs2[1]._h == sh,
        "taille S avant le début : une zone, aux bornes du plan S")
    check(logged(s, "old zone(s) removed"), "ancienne zone retirée (journal)")
    -- site coupé avant le début : plus de zone
    SANDBOX.SiteEnabled = false
    local off = reboot(s, "zone site coupé")
    check(#kvZones(off) == 0 and logged(off, "(site off)"), "site coupé avant le début : pas de zone")
    local off2 = reboot(off, "zone site coupé 2")
    check(#kvZones(off2) == 0 and (off2.zoneRegistrations or 0) == 0, "site coupé : rien de posé ensuite")
    -- site commencé, puis coupé : la zone reste
    SANDBOX.SiteEnabled = nil
    SANDBOX.SiteSize = nil
    local on = reboot(off2, "zone site rallumé")
    local pon = planOf(on)
    check(#kvZones(on) == 1, "site rallumé : la zone revient")
    for _, op in pairs(pon.squares) do
        if op.zombies and #op.zombies > 0 then loadArea(on, op.x, op.y, 2); break end
    end
    on:advance(2)
    check(siteOf(on).started, "site commencé")
    SANDBOX.SiteEnabled = false
    local late = reboot(on, "zone coupée après le début")
    check(#kvZones(late) == 1 and (late.zoneRegistrations or 0) == 0, "site commencé puis coupé : la zone reste")
    SANDBOX.SiteEnabled = nil

    -- serveur et joueur : la zone sur le serveur seulement ; un zombie de la région né dans la zone a une tenue
    -- militaire dès sa création (pickPersistentOutfit) et le joueur la reçoit avec lui
    resetWorld()
    local server = newProcess("server", "zone serveur")
    SERVER = server
    forceSpot(server, "I")
    server:boot()
    local b = newProcess("client", "joueur B"); b.user = "bob"
    CLIENTS = { b }
    b:boot()
    check(#kvZones(server) == 1 and #kvZones(b) == 0 and (b.zoneRegistrations or 0) == 0, "zone sur le serveur, pas chez le joueur")
    local px, py, pw, ph = zoneRect(planOf(server), m)
    local mil = 0
    for _ = 1, 200 do
        local z3 = server:realizeZombie(px + server:rand(pw), py + server:rand(ph), 0, 0)
        if W.SHARES[z3._outfit or "?"] and z3._record == z3._id then mil = mil + 1 end
    end
    check(mil == 200, "serveur : zombies de la région en tenue militaire dès leur fiche (" .. mil .. "/200)")
    ok("zone KV_Site : posée à OnLoadedMapZones sur le plan + " .. m .. " cases ; 1500 zombies de la région dedans : " ..
        ins.army .. " soldats (" .. tostring(ins.by.KV_ArmyNBC) .. " en masque à gaz), " .. ins.hazmat .. " combinaisons (" ..
        tostring(ins.by.KV_HazmatArmy) .. " kaki), " .. ins.female .. " femmes ; dehors : ordinaires ; " ..
        "déjà vus : gardent leur tenue ; une seule zone après rechargement ; taille changée : remplacée ; site coupé avant " ..
        "le début : retirée ; commencé : gardée ; serveur seulement")
end)

---------------------------------------------------------------------------------------------------
-- Lancement
---------------------------------------------------------------------------------------------------
-- 0.4.0 : le barrage de police à l'entrée de la piste (variante C « Contrôle mixte police-armée », choisie par le joueur
-- le 02/12/2026 ; shared/KnoxVisitor/KV_SiteRoadblock.lua). La carte vanilla autour des 9 raccords (dev/cartes/
-- raccords_carte.lua, écrit par dev/cartes/raccords.py depuis les .lotpack du jeu) : R route goudronnée, D chemin de
-- terre, W eau, B objet qui bloque, T arbre, . herbe.
-- (dans un bloc do ... end : les aides du barrage ne comptent pas dans les 200 variables locales du fichier)
do
    local RACCORDS = nil
    do
        local f = loadfile((arg[0]:gsub("test_site%.lua$", "")) .. "cartes/raccords_carte.lua")
        if f then RACCORDS = f() end
    end
    local RB_CONES = { street_decoration_01_26 = true, street_decoration_01_27 = true }
    -- boîte d'un véhicule du jeu (extents et centerOfMassOffset x échelle du modèle : VehicleScript.Loaded @0-43), lue dans
    -- son script (le nôtre s'il le contient, sinon celui du jeu installé, sinon les valeurs de 42.22.2)
    local function vehicleBox(full)
        local body = MOD_VEHICLES[full] or ""
        local base = { ["Base.KV_PickUpTruckCamo"] = { "vehicle_pickuptruck.txt", "PickUpTruck", { 0.8681, 2.1868, 0.0, 1.82 } },
                       ["Base.KV_CarLightsKST"] = { "regionalPoliceVehicles/vehicle_car_lights_kst.txt", "CarLightsKST", { 0.8901, 2.6044, 0.0, 1.82 } } }
        local b = base[full]
        if not body:find("\n%s*extents%s*=") and b then
            local g = readFile(GAME .. "/scripts/generated/vehicles/" .. b[1])
            body = g and (g:match("vehicle " .. b[2] .. "%s*(%b{})") or "") or ""
        end
        local ext = numbers(body:match("\n%s*extents%s*=%s*([^,\n]+),"))
        local com = numbers(body:match("\n%s*centerOfMassOffset%s*=%s*([^,\n]+),"))
        local scale = tonumber(body:match("model%s*%b{}") and body:match("model%s*(%b{})"):match("scale%s*=%s*([%d%.]+)") or "")
        if #ext == 3 and #com == 3 and scale then return { ext[1] * scale, ext[3] * scale, com[3] * scale } end
        return b and { b[3][1] * b[3][4], b[3][2] * b[3][4], b[3][3] * b[3][4] } or nil
    end
    -- coins d'une boîte (largeur w, longueur l, décalage avant cz) posée en (x, y), lacet en degrés (0 : l'avant vers le sud)
    local function boxCorners(x, y, yaw, w, l, cz)
        local t = math.rad(yaw)
        local out = {}
        for _, c in ipairs({ { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } }) do
            local lx, lz = c[1] * w / 2, cz + c[2] * l / 2
            table.insert(out, { x + lx * math.cos(t) + lz * math.sin(t), y - lx * math.sin(t) + lz * math.cos(t) })
        end
        return out
    end
    local function squarePoly(x, y) return { { x, y }, { x + 1, y }, { x + 1, y + 1 }, { x, y + 1 } } end
    local DIR_YAW = { N = 180, W = 270, S = 0, E = 90 }   -- comme addVehicleDebug (toAngle + pi) : lacet de l'avant
    local DXY = { N = { 0, -1 }, S = { 0, 1 }, E = { 1, 0 }, W = { -1, 0 } }
    local OPP = { N = "S", S = "N", E = "W", W = "E" }

    -- Contrôles d'un plan : le barrage dans le repère de la piste, rien sur la route, voie de 5 cases libre, convoi réel
    -- qui passe ; rend { placed, skipped, vehicles = { [id] = unité }, zombies = { tenue = n } }.
    local function roadblockPlanChecks(P, Site, S, plan, tag, st)
        local rb = plan.roadblock
        local road = Site.ROUTES[plan.spot][plan.size].road
        check(rb and rb.x == road[1][1] and rb.y == road[1][2], tag .. " : barrage au raccord de la piste sur la route")
        local tx, ty = road[2][1] - road[1][1], road[2][2] - road[1][2]
        tx = (tx > 0 and 1) or (tx < 0 and -1) or 0
        ty = (ty > 0 and 1) or (ty < 0 and -1) or 0
        check(tx == 0 or ty == 0, tag .. " : premier segment droit")
        local toward = (tx == -1 and "W") or (tx == 1 and "E") or (ty == -1 and "N") or "S"
        check(rb.toward == toward and rb.side == OPP[toward], tag .. " : repère tourné selon la piste (" .. tostring(rb.toward) .. ")")
        local nx, ny = -ty, tx
        local jx, jy = rb.x, rb.y
        local function frame(x, y) local dx, dy = x - jx, y - jy; return dx * tx + dy * ty, dx * nx + dy * ny end
        -- continu : a depuis le bord de la route (bord de la case du raccord côté piste), l depuis l'axe de la piste
        local function frameC(x, y)
            local dx, dy = x - (jx + 0.5), y - (jy + 0.5)
            return dx * tx + dy * ty - 0.5, dx * nx + dy * ny
        end
        local J = RACCORDS and RACCORDS.junctions[jx .. "," .. jy]
        local function mapAt(x, y)
            if not J then return "." end
            local row = J.rows[y - jy + RACCORDS.R + 1]
            local c = row and row:sub(x - jx + RACCORDS.R + 1, x - jx + RACCORDS.R + 1) or ""
            return (c == "") and " " or c
        end
        local function onMapOk(x, y, what)
            local c = mapAt(x, y)
            check(c == "." or c == "T", tag .. " : " .. what .. " sur la route existante ou un obstacle de la carte (« " .. c ..
                " ») en " .. x .. "," .. y)
        end
        -- la bande de la piste (P.roadBand) : 5 cases de large sur un segment droit, 5 x 5 autour d'un point de diagonale,
        -- comme le nettoyage de la piste (stepClasses) ; toutes ses cases sont nettoyées dans le plan
        local band = P.roadBand(road)
        for kb in pairs(band) do check(plan.squares[kb] and plan.squares[kb].clear, tag .. " : bande de la piste pas nettoyée en " .. kb) end
        local segLen = math.max(math.abs(road[2][1] - road[1][1]), math.abs(road[2][2] - road[1][2]))
        for a = 0, segLen do
            for l = -3, 3 do
                local bx, by = jx + tx * a + nx * l, jy + ty * a + ny * l
                if math.abs(l) <= 2 then check(band[bx .. "," .. by], tag .. " : bande de la piste trop étroite en (" .. a .. "," .. l .. ")")
                elseif a < segLen - 2 then check(not band[bx .. "," .. by], tag .. " : bande de la piste trop large en (" .. a .. "," .. l .. ")") end
            end
        end
        for i = 2, #road - 1 do
            if road[i + 1][1] ~= road[i][1] and road[i + 1][2] ~= road[i][2] then
                for _, c in ipairs({ { -2, -2 }, { 2, -2 }, { -2, 2 }, { 2, 2 } }) do
                    check(band[(road[i][1] + c[1]) .. "," .. (road[i][2] + c[2])], tag .. " : bande d'une diagonale sans ses coins")
                end
            end
        end
        -- 0.6.0 (sortie du convoi, KV_SitePlan.lua étape 5b) : avec plan.exit, murets, barrières et véhicules vont du côté
        -- extérieur du virage du convoi (rb.out = côté, u compté vers lui ; rb.push : repoussés hors des cases de passage),
        -- ou restent à leur place d'origine si elle est libre ; jamais sur une case de passage (op.exit), jamais du côté
        -- intérieur : celui où le convoi tourne, vu de sa place (cas 1) ou de l'axe de la piste (cas 2, I)
        local ex = plan.exit
        local oSide, push = rb.out, rb.push or 0
        check((ex == nil) == (oSide == nil) and (oSide == nil or oSide == -ex.side), tag .. " : barrage tourné vers le côté extérieur de la sortie")
        local function sideOk(l, lo, hi)
            return (math.abs(l) >= 3 and math.abs(l) <= 4) or (oSide ~= nil and l * oSide >= lo + push and l * oSide <= hi + push)
        end
        local laneL = nil
        for _, u in ipairs(plan.units) do
            if u.kind == "convoy" then
                local sum = 0
                for _, k in ipairs(u.keys) do local _, l = frame(plan.squares[k].x, plan.squares[k].y); sum = sum + l end
                laneL = sum / #u.keys
            end
        end
        local function outerOk(op, what)
            if not ex then return end
            local _, l = frame(op.x, op.y)
            local outer = (ex.case == 1) and ((l - laneL) * ex.side < 0) or (l * ex.side < 0)
            check(outer and not op.exit, tag .. " : " .. what .. " du côté intérieur du virage du convoi ou sur son passage (" ..
                op.x .. "," .. op.y .. ")")
            st.outer = (st.outer or 0) + 1
        end
        local unitOf = {}
        local out = { placed = rb.placed, skipped = #rb.skipped, vehicles = {}, zombies = {}, cones = 0, sandbags = 0, barriers = 0 }
        for _, u in ipairs(plan.units) do
            for _, k in ipairs(u.keys) do unitOf[k] = u end
            if u.rb then out.vehicles[u.id] = u end
        end
        local blocking = {}         -- carrés et bords qui bloquent un véhicule : { poly }
        local lane0 = 0
        for k, op in pairs(plan.squares) do
            local a, l = frame(op.x, op.y)
            local rbHere = false
            for _, o in ipairs(op.objs or {}) do
                if o.rb then
                    rbHere = true
                    check(a >= 1, tag .. " : " .. o.sprite .. " sur la route (a = " .. a .. ")")
                    onMapOk(op.x, op.y, o.sprite)
                    local pr = TILE_PROPS[o.sprite]
                    if RB_CONES[o.sprite] then
                        out.cones = out.cones + 1
                        check(a == 1 and math.abs(l) <= 2, tag .. " : cône hors de la bouche de la piste (" .. a .. "," .. l .. ")")
                        check(pr == nil or (pr.HitByCar and not pr.solid and not pr.solidtrans and not pr.StopCar and not pr.WallN
                            and not pr.WallW), tag .. " : un cône qui bloque les véhicules " .. o.sprite)
                        check(o.sprite == ((math.abs(l) == 2) and "street_decoration_01_27" or "street_decoration_01_26"),
                            tag .. " : petits cônes sur la piste, cônes hauts sur les bas-côtés")
                    elseif o.edge then
                        out.sandbags = out.sandbags + 1
                        check(o.sprite == P.EDGES.sandbag[o.edge][1] and op.edges and op.edges[o.edge] == "sandbag",
                            tag .. " : muret de sacs " .. o.sprite .. " sur un bord " .. o.edge)
                        -- l'autre case du bord : celle du nord (bord N) ou de l'ouest (bord W) ; le bord est entre a = 1 et 2
                        local ox, oy = op.x - ((o.edge == "W") and 1 or 0), op.y - ((o.edge == "N") and 1 or 0)
                        local a2, l2 = frame(ox, oy)
                        check(math.min(a, a2) == 1 and math.max(a, a2) == 2 and l == l2 and sideOk(l, 3, 6),
                            tag .. " : muret de sacs hors des bas-côtés (" .. a .. "/" .. a2 .. "," .. l .. ")")
                        outerOk(op, "muret de sacs")
                        outerOk(plan.squares[ox .. "," .. oy] or { x = ox, y = oy }, "muret de sacs (case voisine)")
                        onMapOk(ox, oy, "muret (case voisine)")
                        local poly = (o.edge == "N") and { { op.x, op.y - 0.05 }, { op.x + 1, op.y - 0.05 }, { op.x + 1, op.y + 0.05 }, { op.x, op.y + 0.05 } }
                            or { { op.x - 0.05, op.y }, { op.x + 0.05, op.y }, { op.x + 0.05, op.y + 1 }, { op.x - 0.05, op.y + 1 } }
                        table.insert(blocking, { poly = poly, what = o.sprite })
                    else
                        out.barriers = out.barriers + 1
                        local face = DXY[OPP[toward]]
                        check(a == 2 and (math.abs(l) == 3 or (oSide ~= nil and (l * oSide == 3 + push or l * oSide == 6 + push)))
                            and o.sprite == ((face[1] == 0) and "construction_01_8" or "construction_01_9"),
                            tag .. " : barrière " .. o.sprite .. " hors de sa place ou pas tournée vers la route (" .. a .. "," .. l .. ")")
                        outerOk(op, "barrière")
                        check(pr == nil or pr.solidtrans ~= nil, tag .. " : barrière « Road Block » (solidtrans)")
                        table.insert(blocking, { poly = squarePoly(op.x, op.y), what = o.sprite })
                    end
                    -- la voie de 5 cases (l = -2 à 2) : rien qui bloque, des cônes seulement
                    if math.abs(l) <= 2 and a <= 10 then check(RB_CONES[o.sprite], tag .. " : " .. o.sprite .. " sur la voie des véhicules") end
                    if a == 1 and math.abs(l) <= 2 then lane0 = lane0 + 1 end
                end
            end
            for _, z in ipairs(op.zombies or {}) do
                if z.rb then
                    rbHere = true
                    out.zombies[z[1]] = (out.zombies[z[1]] or 0) + 1
                    check(a >= 2 and math.abs(l) <= 1, tag .. " : zombie du barrage hors de la piste derrière les cônes (" .. a .. "," .. l .. ")")
                    onMapOk(op.x, op.y, "zombie")
                    check(hasSex(z[1], false) and (z[2] == 0 or hasSex(z[1], true)), tag .. " : tenue " .. z[1] .. " sans version pour un sexe tiré")
                    check((z[1] == "PoliceState" and z[2] == 20) or (z[1] == "ArmyCamoGreen" and z[2] == 15), tag .. " : tenue du barrage " .. z[1])
                    for ddx = -1, 1 do
                        for ddy = -1, 1 do
                            local nb = plan.squares[(op.x + ddx) .. "," .. (op.y + ddy)]
                            check(not (nb and (nb.reserved == "vehicle" or nb.reserved == "convoy" or nb.reserved == "saucer")),
                                tag .. " : zombie du barrage contre un véhicule en " .. k)
                        end
                    end
                end
            end
            -- une case du barrage n'a rien du camp (objet, zombie, soucoupe, camion) ; le barrage n'a rien pris au camp
            if rbHere then
                for _, o in ipairs(op.objs or {}) do check(o.rb, tag .. " : objet du camp sous le barrage en " .. k .. " : " .. o.sprite) end
                check(not op.saucer and not op.props and not op.items and not op.bld and (op.reserved == nil), tag .. " : case du camp prise par le barrage " .. k)
            end
        end
        check(lane0 == out.cones and out.cones <= 5, tag .. " : les cônes sur les 5 cases de la bouche (" .. lane0 .. ")")
        -- les véhicules : copies sans clé, l'avant vers la route, garés à 3,5 cases de l'axe, place hors de la piste ; leur
        -- boîte (lacet de addVehicleDebug +-0,2 radian) ne touche ni la route ni la voie des véhicules
        local parked = {}
        for id, u in pairs(out.vehicles) do
            check(MOD_VEHICLES[u.script] and MOD_VEHICLES[u.script]:find("neverSpawnKey%s*=%s*true"), tag .. " : " .. id .. " : véhicule du mod sans clé")
            check(u.dir == OPP[toward], tag .. " : " .. id .. " : l'avant pas vers la route (" .. tostring(u.dir) .. ")")
            local ac, lc = frameC(u.x, u.y)
            -- place d'origine : à 3,5 cases de l'axe, la police à gauche (l > 0) ; dehors (0.6.0) : les deux du côté
            -- extérieur, la police contre la piste (3,5 + push), le pick-up à côté (6,5 + push)
            local police = id == "roadblock_police"
            local want = (u.out and oSide) and (oSide * ((police and 3.5 or 6.5) + push)) or (police and 3.5 or -3.5)
            check(u.out == nil or oSide ~= nil, tag .. " : " .. id .. " dehors sans sortie du convoi")
            check(ac == 5 and lc == want, tag .. " : " .. id .. " posé au point (" .. ac .. "," .. lc .. ") au lieu de (5, " .. want .. ")")
            check((u.script == "Base.KV_CarLightsKST") == police and (u.script == "Base.KV_PickUpTruckCamo") == (id == "roadblock_army"),
                tag .. " : " .. id .. " : véhicule")
            check(#u.keys == 12, tag .. " : " .. id .. " : place de 2 x 6 cases")
            for _, k in ipairs(u.keys) do
                local op = plan.squares[k]
                local a, l = frame(op.x, op.y)
                check(op.reserved == "vehicle" and op.rb and a >= 3 and a <= 8 and math.abs(l - want) <= 0.5,
                    tag .. " : " .. id .. " : case de sa place " .. k)
                outerOk(op, id)
                check(not op.objs and not op.zombies, tag .. " : quelque chose sur la place de " .. id)
                onMapOk(op.x, op.y, id)
            end
            local box = vehicleBox(u.script)
            check(box, tag .. " : boîte de " .. u.script)
            for _, dyaw in ipairs({ -11.46, 0, 11.46 }) do
                local c = boxCorners(u.x, u.y, DIR_YAW[u.dir] + dyaw, box[1], box[2], box[3])
                table.insert(parked, { poly = c, what = id })
                for _, q in ipairs(c) do
                    local qa, ql = frameC(q[1], q[2])
                    check(qa > 1.5 and math.abs(ql) > 2.2, tag .. " : " .. id .. " : un coin dans la voie ou près de la route (" ..
                        string.format("%.2f, %.2f", qa, ql) .. ")")
                    st.minLat = math.min(st.minLat or 99, math.abs(ql))
                end
                if J then
                    for y = jy - RACCORDS.R, jy + RACCORDS.R do
                        for x = jx - RACCORDS.R, jx + RACCORDS.R do
                            local m = mapAt(x, y)
                            if m ~= "." and m ~= "T" then
                                check(not polysOverlap(c, squarePoly(x, y)), tag .. " : " .. id .. " déborde sur la route ou un obstacle (« " ..
                                    m .. " ») en " .. x .. "," .. y)
                            end
                        end
                    end
                end
            end
        end
        -- le convoi de l'armée (tracteur M-994 + remorque M-377 avec la moitié B, 3,45 cases de large : boîtes de
        -- KV_Convoy.txt) sort par la piste : centré sur l'axe à +-0,4 case près, l'avant vers la route, de a = 14 jusque
        -- sur la route ; il ne touche aucune barrière, aucun muret, aucun véhicule garé
        local yaw = DIR_YAW[OPP[toward]]
        local passes = 0
        for _, off in ipairs({ -0.4, 0, 0.4 }) do
            for step = -6, 28 do
                local a0 = step / 2
                -- origine du tracteur à a0 de la route (côté piste), sur l'axe décalé de off ; la remorque 5 cases derrière
                local function at(aa)
                    return jx + 0.5 + tx * (aa + 0.5) + nx * off, jy + 0.5 + ty * (aa + 0.5) + ny * off
                end
                local x1, y1 = at(a0)
                local x2, y2 = at(a0 + S.CONVOY.gap)
                for _, v in ipairs({ { _script = "Base.KV_ArmyTractor", _x = x1, _y = y1, _yaw = yaw },
                                     { _script = "Base.KV_ArmyLowboyTrailer", _x = x2, _y = y2, _yaw = yaw } }) do
                    local c = vehicleCorners(v)
                    for _, bl in ipairs(blocking) do
                        check(not polysOverlap(c, bl.poly), tag .. " : le convoi touche " .. bl.what .. " (décalé de " .. off .. ")")
                    end
                    for _, pk in ipairs(parked) do
                        check(not polysOverlap(c, pk.poly), tag .. " : le convoi touche " .. pk.what .. " (décalé de " .. off .. ")")
                    end
                end
                passes = passes + 1
            end
        end
        st.convoyPasses = (st.convoyPasses or 0) + passes
        return out
    end

    scenario("barrage de police (0.4.0, C « Contrôle mixte police-armée ») : 9 endroits x 3 tailles, tourné selon la piste, jamais sur la route, voie du convoi libre ; serveur une seule fois, monde d'avant la 0.4.0, arrêt brutal, route élargie ; multijoueur, joueur en retard", function()
        resetWorld()
        local solo = newProcess("solo", "barrage"):boot()
        local KVp = solo.env.KnoxVisitor
        local Site, P, S = KVp.Site, KVp.Site.Plan, srvOf(solo)
        check(RACCORDS and RACCORDS.junctions, "carte des raccords (dev/cartes/raccords_carte.lua) lue")
        -- 1. les 27 plans, comme le serveur les fait (soucoupe, poste et convoi en L)
        local st, totals, seenSides = {}, { placed = 0, skipped = 0 }, {}
        -- raccords à l'étroit (carte vanilla) : à A en L, le poste d'écoute et son convoi vont jusqu'au bord de la route
        -- (le pick-up de l'armée et un soldat sautés ; 0.6.0 : le convoi, plus long, est aussi à deux colonnes de la
        -- piste, la voiture de police tient de nouveau) ; à I en S, la piste tourne en diagonale à 7 cases de la route,
        -- sous la place du pick-up de l'armée
        local SKIPPED = { AL = { "vehicle army", "zombie" }, IS = { "vehicle army" } }
        for _, spot in ipairs(Site.SPOTS) do
            for _, size in ipairs({ "S", "M", "L" }) do
                local tag = spot.id .. size
                local plan = P.build(spot.id, size, P.DEFAULT_ZOMBIES[size], { saucer = KVp.Saucer, post = size == "L", postZombies = 60,
                    props = KVp.Props, convoy = (size == "L") and "vehicles" or "none" })
                local r = roadblockPlanChecks(P, Site, S, plan, tag, st)
                seenSides[plan.roadblock.toward] = true
                local want = SKIPPED[tag] or {}
                check(#plan.roadblock.skipped == #want and r.placed == 17 - #want,
                    tag .. " : morceaux " .. r.placed .. ", sautés : " .. table.concat(plan.roadblock.skipped, "; "))
                for i, w in ipairs(want) do
                    check(plan.roadblock.skipped[i]:sub(1, #w) == w, tag .. " : sauté " .. plan.roadblock.skipped[i] .. " au lieu de " .. w)
                end
                if #want == 0 then
                    check(r.cones == 5 and r.sandbags == 4 and r.barriers == 2 and r.vehicles.roadblock_police and r.vehicles.roadblock_army
                        and r.zombies.PoliceState == 2 and r.zombies.ArmyCamoGreen == 2,
                        tag .. " : 5 cônes, 4 murets, 2 barrières, 2 véhicules, 2 policiers, 2 soldats")
                end
                -- le reste du site ne change pas avec le barrage
                local base = P.build(spot.id, size, P.DEFAULT_ZOMBIES[size], { saucer = KVp.Saucer, post = size == "L", postZombies = 60,
                    props = KVp.Props, convoy = (size == "L") and "vehicles" or "none", roadblock = false })
                check(base.roadblock == nil and base.zombiePlaced == plan.zombiePlaced and base.postZombiePlaced == plan.postZombiePlaced
                    and #base.units == #plan.units - rbCount(plan).vehicles, tag .. " : plan sans barrage (options.roadblock = false)")
                local nb = 0
                for k, op in pairs(base.squares) do
                    local o2 = plan.squares[k]
                    local function nonRb(list) local n = 0; for _, o in ipairs(list or {}) do if not o.rb then n = n + 1 end end; return n end
                    if nonRb(op.objs) ~= nonRb(o2.objs) or #(op.zombies or {}) ~= nonRb(o2.zombies) then nb = nb + 1 end
                end
                check(nb == 0, tag .. " : le barrage a changé " .. nb .. " case(s) du camp")
                totals.placed, totals.skipped = totals.placed + r.placed, totals.skipped + r.skipped
            end
        end
        check(seenSides.N and seenSides.S and seenSides.E and seenSides.W, "barrage : les 4 sens de piste essayés")
        -- l'option « Zombies du site » à 0 : pas de zombie au barrage non plus ; même plan sur une autre machine
        local p0 = P.build("B", "M", 0, {})
        check(rbCount(p0).zombies == 0 and rbCount(p0).vehicles == 2 and p0.roadblock.noZombies, "0 zombie du site : pas de zombie au barrage")
        local other = newProcess("server", "barrage, autre machine"):boot()
        check(planText(other.env.KnoxVisitor.Site.Plan.build("I", "L", 120, { post = true })) == planText(P.build("I", "L", 120, { post = true })),
            "barrage : même plan sur une autre machine")
        ok("barrage (plan) : 27 plans (9 endroits x S/M/L, les 4 sens de piste) : " .. totals.placed .. " morceaux, " .. totals.skipped ..
            " sautés (A en L : le poste d'écoute et son convoi au bord de la route ; I en S : la piste tourne sous le pick-up) ; " ..
            "rien sur la route existante (carte vanilla des raccords : route goudronnée, chemin de terre, eau, obstacles), cônes " ..
            "seulement sur les 5 cases de la bouche, murets et barrières sur les bas-côtés, véhicules sans clé l'avant vers la " ..
            "route, à " .. string.format("%.2f", st.minLat) .. " case au moins de l'axe ; convoi réel (" .. st.convoyPasses ..
            " positions, décalé de +-0,4) sans rien toucher ; le camp inchangé")

        -- 2. serveur solo, I en L (l'endroit de l'essai du joueur) : tout posé une fois, au bon endroit
        resetWorld()
        local s1 = newProcess("solo", "barrage I L")
        forceSpot(s1, "I")
        s1:boot()
        local plan = planOf(s1)
        local rb = plan.roadblock
        check(plan.size == "L" and rb and rb.placed == 17 and logged(s1, "roadblock at 7698,10803 (track toward W): 17 pieces"),
            "plan du serveur avec le barrage, noté dans le journal")
        loadPlan(s1, plan, 3)
        s1:advance(12)
        local d = siteOf(s1)
        check(d.started and d.roadblock == true, "site commencé avec le barrage (d.roadblock)")
        local tiles, want = {}, {}
        for _, op in pairs(plan.squares) do
            for _, o in ipairs(op.objs or {}) do if o.rb then want[op.x .. "," .. op.y .. ":" .. o.sprite] = true end end
            local sq = sqAt(s1, op.x, op.y)
            check(sq._md.KV_rb == true, "marque KV_rb sur chaque case construite")
            for i, o in ipairs(sq._objects) do
                if i > 1 and o._md.KV_site and (RB_CONES[spriteName(o)] or spriteName(o):find("^construction_01_[89]$")
                    or (op.rb and spriteName(o):find("^carpentry_02_1[23]$"))) then
                    local k = op.x .. "," .. op.y .. ":" .. spriteName(o)
                    check(not tiles[k], "morceau du barrage posé deux fois " .. k)
                    tiles[k] = true
                end
            end
        end
        local nT, nW = 0, 0
        for k in pairs(want) do nW = nW + 1; if tiles[k] then nT = nT + 1 end end
        check(nW == 11 and nT == 11, "les 11 tuiles du barrage posées chacune une fois sur sa case (" .. nT .. "/" .. nW .. ")")
        local police, army = nil, nil
        -- 0.6.0 (sortie du convoi) : les deux au sud de la piste, côté extérieur du virage du convoi vers le nord sur le
        -- chemin de terre, repoussés de 2 cases hors du balayage de la queue de la remorque (avant : police au nord en
        -- 7693,10800, armée au sud en 7693,10807)
        for _, v in ipairs(s1.vehicles) do
            if v._sx == 7693 and v._sy == 10809 then police = v end
            if v._sx == 7693 and v._sy == 10812 then army = v end
        end
        check(police and police._script == "Base.KV_CarLightsKST" and police._dir == "E" and police._md.KV_site,
            "voiture de la police d'État au sud de la piste, contre elle, l'avant vers la route (à l'est)")
        check(army and army._script == "Base.KV_PickUpTruckCamo" and army._dir == "E" and army._md.KV_site,
            "pick-up camouflé de l'armée au sud de la piste, à côté de la police, l'avant vers la route")
        for _, v in ipairs({ police, army }) do
            check(MOD_VEHICLES[v._script]:find("neverSpawnKey%s*=%s*true"), v._script .. " : sans clé (neverSpawnKey du script)")
            -- 0.6.0 : cap exact (E = 90°), sans l'écart au hasard d'addVehicleDebug, une seule fois
            check(v._yaw == 90 and v._setAngles == 1, v._script .. " : cap exact vers l'est (setAngles 0, 90, 0 une fois ; " ..
                tostring(v._yaw) .. ", " .. tostring(v._setAngles) .. ")")
        end
        local zs = {}
        for _, z in ipairs(s1.zombies) do
            if z._x >= 7690 and z._x <= 7697 and z._y >= 10800 and z._y <= 10806 then zs[z._outfit] = (zs[z._outfit] or 0) + 1 end
        end
        check(zs.PoliceState == 2 and zs.ArmyCamoGreen == 2, "2 policiers (PoliceState) et 2 soldats (ArmyCamoGreen, 0.4.1) au barrage")
        check(sqAt(s1, 7698, 10803)._objects[1]._sprite._name:find("^blends_natural_01_") and #sqAt(s1, 7698, 10803)._objects >= 1,
            "rien posé sur le raccord (la route)")
        for _, o in ipairs(sqAt(s1, 7698, 10803)._objects) do check(not o._md.KV_site, "objet du site sur le chemin de terre existant") end
        local nV, nZ, nObj = #s1.vehicles, #s1.zombies, #siteObjects(s1, plan)
        s1:advance(40)
        check(#s1.vehicles == nV and #s1.zombies == nZ and #siteObjects(s1, plan) == nObj, "une seule fois : rien de reposé")
        -- arrêt brutal : les unités du barrage oubliées par le ModData global : pas de 2e voiture (place déjà prise)
        d.units.roadblock_police, d.units.roadblock_army = nil, nil
        s1:advance(3)
        check(#s1.vehicles == nV and logged(s1, "vehicle roadblock_police: placed before, not placed again"), "arrêt brutal : pas de 2e voiture")
        -- rechargement (même carte, même ModData) : rien de plus
        local s1b = reboot(s1, "barrage, rechargé")
        s1b.vehicles = s1.vehicles
        s1b:advance(20)
        check(#s1b.zombies == 0 and #s1b.vehicles == nV and #siteObjects(s1b, planOf(s1b)) == nObj, "rechargé : rien de reposé")
        noErrorLogged(s1, "barrage I L")

        -- 3. arrêt brutal, ModData global perdu : la marque KV_rb des cases retrouve le barrage ; rien en double
        local s1c = newProcess("solo", "barrage, ModData perdu")
        s1c.world, s1c.vehicles = s1.world, s1.vehicles
        for _, sq in pairs(s1.world.squares) do sq._proc = s1c end
        forceSpot(s1c, "I")
        s1c:boot()
        s1c:advance(12)
        check(siteOf(s1c).started and siteOf(s1c).roadblock == true and #s1c.zombies == 0 and #s1c.vehicles == nV,
            "ModData perdu, site de la 0.4.0 : barrage retrouvé (KV_rb), rien en double")

        -- 4. un monde dont le site a commencé avant la 0.4.0 : pas de barrage, même sur les cases encore jamais construites
        resetWorld()
        local old = newProcess("solo", "monde de la 0.3.0")
        old.moddata.KnoxVisitor_Site = { spot = "I", x = 7648, y = 10864, z = 0, started = true, startedAt = 100, size = "L",
            zombies = 120, postZombies = 60, convoy = "vehicles", units = {}, given = {}, givenBlade = {} }
        old:boot()
        local po = planOf(old)
        check(po.roadblock == nil and rbCount(po).objs == 0 and not logged(old, "roadblock at"), "site d'avant la 0.4.0 : plan sans barrage")
        loadPlan(old, po, 3)
        old:advance(12)
        for _, v in ipairs(old.vehicles or {}) do check(v._script ~= "Base.KV_CarLightsKST", "site d'avant la 0.4.0 : voiture de police posée") end
        for _, z in ipairs(old.zombies) do check(z._outfit ~= "PoliceState", "site d'avant la 0.4.0 : policier posé") end
        for x = 7689, 7697 do
            for y = 10798, 10808 do
                for i, o in ipairs((sqAt(old, x, y) or { _objects = {} })._objects) do
                    check(i == 1 or not (RB_CONES[spriteName(o)] or spriteName(o):find("^construction_01_")), "site d'avant la 0.4.0 : tuile du barrage en " .. x .. "," .. y)
                end
                check(sqAt(old, x, y) == nil or not sqAt(old, x, y)._md.KV_rb, "site d'avant la 0.4.0 : marque KV_rb")
            end
        end
        -- le même monde, arrêt brutal et ModData perdu : les cases déjà construites (sans KV_rb) disent « pas de barrage »
        resetWorld()
        local o2 = newProcess("solo", "0.3.0, centre construit")
        forceSpot(o2, "I")
        o2:boot()
        local po2 = planOf(o2)
        loadArea(o2, po2.x, po2.y, 10)
        o2:advance(3)
        for _, sq in pairs(o2.world.squares) do sq._md.KV_rb = nil end            -- construites par la 0.3.0
        local o3 = newProcess("solo", "0.3.0, ModData perdu")
        o3.world = o2.world
        for _, sq in pairs(o2.world.squares) do sq._proc = o3 end
        forceSpot(o3, "I")
        o3:boot()
        -- le raccord se charge en premier (le joueur arrive par la route) : la file commence par la case du cône du milieu,
        -- pas encore construite ; le centre, construit par la 0.3.0, est déjà chargé
        check(planOf(o3).roadblock ~= nil, "0.3.0, ModData perdu : avant la 1re case, le plan croit à un nouveau site")
        loadRect(o3, 7697, 10803, 7697, 10803)
        o3:advance(1)
        loadArea(o3, 7694, 10803, 4)
        o3:advance(1)
        loadPlan(o3, planOf(o3), 3)
        o3:advance(12)
        local d3 = siteOf(o3)
        check(d3.started and d3.roadblock == false and planOf(o3).roadblock == nil, "0.3.0, ModData perdu : pas de barrage (marque KV_rb absente)")
        for _, v in ipairs(o3.vehicles or {}) do check(v._script ~= "Base.KV_CarLightsKST", "0.3.0, ModData perdu : voiture de police posée") end
        for _, z in ipairs(o3.zombies) do check(z._outfit ~= "PoliceState", "0.3.0, ModData perdu : policier posé") end
        for x = 7689, 7697 do
            for y = 10798, 10808 do
                for i, o in ipairs((sqAt(o3, x, y) or { _objects = {} })._objects) do
                    check(i == 1 or not (RB_CONES[spriteName(o)] or spriteName(o):find("^construction_01_")),
                        "0.3.0, ModData perdu : tuile du barrage en " .. x .. "," .. y)
                end
            end
        end
        check(sqAt(o3, 7697, 10803)._md.KV_sq == 1, "0.3.0, ModData perdu : la case du raccord construite sans le barrage")

        -- 5. une route élargie par un mod de carte : la chaussée sous un cône et sous la voiture de police : rien dessus, une
        -- seule ligne dans le journal
        resetWorld()
        local s5 = newProcess("solo", "route élargie")
        forceSpot(s5, "I")
        s5:boot()
        local p5 = planOf(s5)
        FLOOR_AT = function(x, y)
            -- 0.6.0 : la voiture de police est au sud de la piste (sortie du convoi), sur 7690 à 7695 x 10809 à 10810
            if (x == 7697 and y == 10803) or (x == 7693 and y == 10809) then return "blends_street_01_80" end
        end
        loadPlan(s5, p5, 3)
        s5:advance(12)
        local cone = false
        for _, o in ipairs(sqAt(s5, 7697, 10803)._objects) do if RB_CONES[spriteName(o)] then cone = true end end
        local car = false
        for _, v in ipairs(s5.vehicles) do if v._script == "Base.KV_CarLightsKST" then car = true end end
        local lines = 0
        for _, l in ipairs(s5.logs) do if l:find("roadblock: ", 1, true) then lines = lines + 1 end end
        check(not cone and not car and lines == 1 and (srvOf(s5).stats.rbSkipped or 0) == 2 and sqAt(s5, 7697, 10803)._md.KV_sq == 1,
            "route sous un cône et sous la voiture : ni l'un ni l'autre posé, une ligne au journal (" .. lines .. " lignes, " ..
            tostring(srvOf(s5).stats.rbSkipped) .. " sautés)")
        local others = 0
        for _, o in ipairs(sqAt(s5, 7697, 10802)._objects) do if RB_CONES[spriteName(o)] then others = others + 1 end end
        check(others == 1, "les autres morceaux posés")
        FLOOR_AT = nil

        -- 6. multijoueur : le serveur seul pose le barrage ; un joueur connecté le voit ; un joueur qui arrive plus tard
        -- reçoit les morceaux de carte (tuiles et leurs ModData), les véhicules et les zombies, et ne construit rien
        resetWorld()
        local server = newProcess("server", "serveur barrage")
        SERVER = server
        forceSpot(server, "G")
        server:boot()
        local sp = planOf(server)
        local a = newProcess("client", "joueur A"); a.user = "alice"
        CLIENTS = { a }
        a:boot()
        check(a.env.KnoxVisitor.Site.server == nil, "le joueur ne construit rien (server/ s'arrête chez lui)")
        loadPlan(server, sp, 3); loadPlan(a, sp, 3)
        server:advance(12)
        flush()
        local function rbTiles(proc)
            local n = 0
            for _, op in pairs(sp.squares) do
                if op.rb then
                    for i, o in ipairs((sqAt(proc, op.x, op.y) or { _objects = {} })._objects) do
                        local nm = spriteName(o)
                        if i > 1 and (RB_CONES[nm] or nm:find("^construction_01_[89]$") or nm:find("^carpentry_02_1[23]$")) then n = n + 1 end
                    end
                end
            end
            return n
        end
        local function rbVehicles(proc)
            local n = 0
            for _, v in ipairs(proc.vehicles or {}) do
                if v._script == "Base.KV_CarLightsKST" or (v._script == "Base.KV_PickUpTruckCamo" and v._y0 and v._y0 >= 11850) then n = n + 1 end
            end
            return n
        end
        local function police(proc)
            local n = 0
            for _, z in ipairs(proc.zombies) do if z._outfit == "PoliceState" then n = n + 1 end end
            return n
        end
        check(rbTiles(server) == 11 and rbTiles(a) == 11 and rbVehicles(server) == 2 and rbVehicles(a) == 2 and police(a) == 2,
            "serveur et joueur connecté : 11 tuiles, 2 véhicules, 2 policiers (" .. rbTiles(a) .. ", " .. rbVehicles(a) .. ", " .. police(a) .. ")")
        local late = newProcess("client", "joueur B, plus tard"); late.user = "bob"
        late:boot()
        loadPlan(late, sp, 3)
        table.insert(CLIENTS, late)
        -- à sa connexion, le joueur reçoit les morceaux de carte comme le serveur les a enregistrés (tuiles, ModData), les
        -- véhicules et les zombies qui y sont (ServerMap / VehicleManager / ZombiePacket)
        for _, op in pairs(sp.squares) do
            local ssq = sqAt(server, op.x, op.y)
            for i, o in ipairs(ssq._objects) do
                if i > 1 and o._md.KV_site then
                    table.insert(late.inbox, { kind = "addObject", x = op.x, y = op.y, id = o._id,
                        data = { sprite = spriteName(o), md = o._md, anims = o._anims, containers = {} } })
                end
            end
        end
        for _, v in ipairs(server.vehicles) do
            if v._geom then table.insert(late.inbox, { kind = "vehicle", script = v._script, ref = v })
            else table.insert(late.inbox, { kind = "vehicle", script = v._script, x0 = v._x0, y0 = v._y0, x1 = v._x1, y1 = v._y1 }) end
        end
        for _, z in ipairs(server.zombies) do table.insert(late.inbox, { kind = "zombie", x = z._x, y = z._y, ref = z }) end
        flush()
        late:advance(10)
        flush()
        check(rbTiles(late) == 11 and rbVehicles(late) == 2 and police(late) == 2 and rbTiles(server) == 11 and rbVehicles(server) == 2,
            "joueur arrivé plus tard : le même barrage, rien en double (" .. rbTiles(late) .. ", " .. rbVehicles(late) .. ", " .. police(late) .. ")")
        for _, op in pairs(sp.squares) do
            local sq = sqAt(late, op.x, op.y)
            check(sq and not sq._md.KV_sq and not sq._md.KV_rb, "joueur arrivé plus tard : ne construit rien lui-même")
        end
        noErrorLogged(server, "serveur barrage")
        ok("barrage (serveur) : I en L posé une fois (11 tuiles, voiture de la police d'État et pick-up de l'armée sans clé, " ..
            "l'avant vers la route, 2 policiers et 2 soldats), marque KV_rb, rien sur le chemin de terre ; arrêt brutal et " ..
            "rechargement : rien en double ; ModData perdu : retrouvé ; monde d'avant la 0.4.0 (et ModData perdu) : aucun " ..
            "barrage ; route élargie : rien sur la chaussée, une ligne au journal ; multijoueur : joueur connecté et joueur " ..
            "arrivé plus tard voient le même barrage, ne construisent rien")
    end)

    -- 0.6.0, sortie du convoi (essai du routier du 14/12/2026 ; KV_SitePlan.lua étape 5b, KV_SitePost.lua truck.shift,
    -- KV_SiteRoadblock.lua côté extérieur). Le convoi (22 cases) part cap vers la route, sans manœuvre, et la rejoint :
    -- balayage cinématique du tracteur et de la remorque (boîtes et attaches de KV_Convoy.txt ; essieux effectifs du
    -- modèle du routier : tracteur z -2,2, remorque z -2,6, d'où 9,55 cases du pivot à l'essieu, pliage de 57 degrés
    -- dans un virage à 90 degrés de rayon 6,5 comme en jeu), boîtes grossies de 0,15 case, rayons 6,5 (le plus serré,
    -- en jeu à 8 km/h), 8, 10 et 12. Cas 1 (A à H) : tout droit puis virage vers plan.exit.side jusqu'au milieu de la
    -- route, puis tout droit (24 cases au plus). Cas 2 (I) : tout droit à travers la piste, virage sur son axe, la piste
    -- jusqu'au chemin de terre, virage à gauche (nord). Chaque case touchée, côté site (a >= 1) : nettoyée par le plan,
    -- marquée pour la sortie (op.exit) ou sur la place du convoi ou dans la bande de la piste, sans objet (les cônes,
    -- renversés au passage, exceptés), bord, réservation ni objet bloquant de la carte ; côté route (a <= 0, dans la
    -- carte des raccords) : route, chemin de terre ou case nettoyée, rien qui bloque. Le couloir fait 5 cases (voie +
    -- une colonne), le coin intérieur au moins 10 x 10, aucun véhicule du barrage touché ni du côté intérieur.
    scenario("sortie du convoi (0.6.0) : 9 endroits en L, cap vers la route sans manœuvre, couloir de 5 cases, coin intérieur dégagé, barrage du côté extérieur", function()
        local EXIT_RA, EXIT_AXLE, EXIT_INFL, EXIT_TAIL = -2.2, -2.60, 0.15, 24
        -- obstacles fixes de la carte (lettres B et W des raccords : poteaux, panneaux, murs ; le serveur ne les enlève
        -- pas) : à une demi-case au moins des boîtes (un conducteur ne suit pas le tracé au centimètre ; à C, le poteau
        -- 8749,8999 est à 0,9 case de la queue avec la place décalée de 5, à 0,1 avec 4)
        local EXIT_MAP_INFL = 0.5
        -- objets de la carte (lettre B des raccords) qu'un véhicule traverse : vérifiés dans les définitions des tuiles
        local EXIT_PASSABLE = { ["4959,5930"] = "street_roadsigns_01_8 (ni solid, ni solidtrans, ni StopCar)" }
        resetWorld()
        local solo = newProcess("solo", "sortie"):boot()
        local KVp = solo.env.KnoxVisitor
        local Site, P = KVp.Site, KVp.Site.Plan
        check(RACCORDS and RACCORDS.junctions, "carte des raccords (dev/cartes/raccords_carte.lua) lue")
        local gT, gR = VEHICLE_GEOM["Base.KV_ArmyTractor"], VEHICLE_GEOM["Base.KV_ArmyLowboyTrailer"]
        check(gT and gR and gT.att.trailer and gR.att.trailer, "géométrie du convoi (KV_Convoy.txt)")
        local T = { zf = gT.com[3] + gT.extents[3] / 2, zr = gT.com[3] - gT.extents[3] / 2, w = gT.extents[1], hitch = gT.att.trailer.offset[3] }
        local pivot = gR.att.trailer.offset[3]
        local Rb = { zf = gR.com[3] + gR.extents[3] / 2 - pivot, zr = gR.com[3] - gR.extents[3] / 2 - pivot, w = gR.extents[1],
                     lt = pivot - EXIT_AXLE }
        local HEAD = { N = { 0, -1 }, S = { 0, 1 }, E = { 1, 0 }, W = { -1, 0 } }
        local tot = { squares = 0, runs = 0, keep = 0, corner = 99999, maxArt = 0, minArt = 180, outer = 0, mapNear = 0 }
        for _, spot in ipairs(Site.SPOTS) do
            local tag = spot.id .. "L"
            local plan = P.build(spot.id, "L", P.DEFAULT_ZOMBIES.L, { saucer = KVp.Saucer, post = true, postZombies = 60,
                props = KVp.Props, convoy = "vehicles" })
            local ex = plan.exit
            check(ex and ex.case == ((spot.id == "I") and 2 or 1) and (ex.side == 1 or ex.side == -1) and ex.keep > 300,
                tag .. " : sortie du convoi dans le plan (" .. tostring(ex and ex.case) .. ")")
            local road = Site.ROUTES[spot.id].L.road
            local jx, jy = road[1][1], road[1][2]
            local tx, ty = road[2][1] - jx, road[2][2] - jy
            tx = (tx > 0 and 1) or (tx < 0 and -1) or 0
            ty = (ty > 0 and 1) or (ty < 0 and -1) or 0
            local nx, ny = -ty, tx
            local seg = math.abs(road[2][1] - jx) + math.abs(road[2][2] - jy)
            local J = RACCORDS.junctions[jx .. "," .. jy]
            local function mapAt(x, y)
                local row = J and J.rows[y - jy + RACCORDS.R + 1]
                local c = row and row:sub(x - jx + RACCORDS.R + 1, x - jx + RACCORDS.R + 1) or ""
                return (c ~= "") and c or nil
            end
            local function sqAL(a, l) return jx + tx * a + nx * l, jy + ty * a + ny * l end
            local function localOf(x, y) local dx, dy = x - jx, y - jy; return dx * tx + dy * ty, dx * nx + dy * ny end
            -- largeur de la route au raccord : lettres R ou D sur 10 cases vers l'autre côté (I : un trou d'herbe)
            local W = 0
            for k = 0, 9 do
                local m = mapAt(sqAL(-k, 0))
                if m == "R" or m == "D" then W = W + 1 end
            end
            check(W == 5 or W == 8, tag .. " : route de " .. W .. " cases au raccord")
            -- le convoi : origine du tracteur (S.convoyLayout, coin nord-ouest de la case : addVehicleDebug), cap
            local cu = nil
            for _, u in ipairs(plan.units) do if u.kind == "convoy" then cu = u end end
            local L = srvOf(solo).convoyLayout(cu.fx, cu.fy, cu.heading)
            local ox, oy = L.tractor[1], L.tractor[2]
            local oa = (ox - (jx + 0.5)) * tx + (oy - (jy + 0.5)) * ty
            local ol = (ox - (jx + 0.5)) * nx + (oy - (jy + 0.5)) * ny
            local h = HEAD[cu.heading]
            local h0 = { h[1] * tx + h[2] * ty, h[1] * nx + h[2] * ny }
            check((ex.case == 1 and h0[1] == -1) or (ex.case == 2 and h0[1] == 0), tag .. " : convoi cap vers la route ou en travers de la piste")
            -- la voie du convoi dans le repère du raccord
            local a0, a1, l0, l1 = 99999, -99999, 99999, -99999
            for _, k in ipairs(cu.keys) do
                local a, l = localOf(plan.squares[k].x, plan.squares[k].y)
                a0, a1, l0, l1 = math.min(a0, a), math.max(a1, a), math.min(l0, l), math.max(l1, l)
            end
            -- un parcours : liste d'étapes { "line", f(a, l) } ou { "arc", R, cap visé } ; rend les cases touchées
            local function drive(steps)
                local fa, fl = h0[1], h0[2]
                local ra, rl = oa + EXIT_RA * fa, ol + EXIT_RA * fl
                local hx, hy = oa + T.hitch * fa, ol + T.hitch * fl
                local ax, ay = hx - Rb.lt * fa, hy - Rb.lt * fl
                local hit, near, si, after, art, n, ds = {}, {}, 1, 0, 0, 0, 0.05
                local function box(into, cx, cy, ga, gl, zf, zr, w)
                    local pa, pl = -gl, ga
                    local nz, nw = math.floor((zf - zr) / 0.25) + 2, math.floor(w / 0.25) + 2
                    for i = 0, nz do
                        local z = zr + (zf - zr) * i / nz
                        for j = 0, nw do
                            local q = -w / 2 + w * j / nw
                            local a, l = cx + ga * z + pa * q, cy + gl * z + pl * q
                            local x = math.floor(jx + 0.5 + tx * a + nx * l)
                            local y = math.floor(jy + 0.5 + ty * a + ny * l)
                            into[x .. "," .. y] = { x, y }
                        end
                    end
                end
                for _ = 1, 40000 do
                    local stp = steps[si]
                    ra, rl = ra + fa * ds, rl + fl * ds
                    if stp == nil then
                        after = after + ds
                        if after > EXIT_TAIL then break end
                    elseif stp[1] == "line" then
                        if stp[2](ra, rl) then si = si + 1 end
                    else
                        local ta, tl = stp[3][1], stp[3][2]
                        local sg = (fa * tl - fl * ta > 0) and 1 or -1
                        local c, sn = math.cos(sg * ds / stp[2]), math.sin(sg * ds / stp[2])
                        fa, fl = fa * c - fl * sn, fa * sn + fl * c
                        if fa * ta + fl * tl > math.cos(ds / stp[2]) or (fa * tl - fl * ta) * sg < 0 then fa, fl, si = ta, tl, si + 1 end
                    end
                    local ca, cl = ra - EXIT_RA * fa, rl - EXIT_RA * fl
                    hx, hy = ca + T.hitch * fa, cl + T.hitch * fl
                    local dx, dy = hx - ax, hy - ay
                    local d = math.sqrt(dx * dx + dy * dy)
                    ax, ay = hx - Rb.lt * dx / d, hy - Rb.lt * dy / d
                    local ga, gl = dx / d, dy / d
                    art = math.max(art, math.deg(math.acos(math.max(-1, math.min(1, ga * fa + gl * fl)))))
                    n = n + 1
                    if n % 4 == 0 then
                        box(hit, ca, cl, fa, fl, T.zf + EXIT_INFL, T.zr - EXIT_INFL, T.w + 2 * EXIT_INFL)
                        box(hit, hx, hy, ga, gl, Rb.zf + EXIT_INFL, Rb.zr - EXIT_INFL, Rb.w + 2 * EXIT_INFL)
                        box(near, ca, cl, fa, fl, T.zf + EXIT_MAP_INFL, T.zr - EXIT_MAP_INFL, T.w + 2 * EXIT_MAP_INFL)
                        box(near, hx, hy, ga, gl, Rb.zf + EXIT_MAP_INFL, Rb.zr - EXIT_MAP_INFL, Rb.w + 2 * EXIT_MAP_INFL)
                        -- fin : la remorque a quitté le côté site (tous ses coins en a < 0,5)
                        if si > #steps then
                            local off = true
                            for _, cz in ipairs({ Rb.zf, Rb.zr }) do
                                for _, cw in ipairs({ -Rb.w / 2, Rb.w / 2 }) do
                                    if hx + ga * cz - gl * cw >= 0.5 then off = false end
                                end
                            end
                            if off then break end
                        end
                    end
                end
                return hit, art, near
            end
            local rbKeys = {}
            for _, u in ipairs(plan.units) do if u.rb then for _, k in ipairs(u.keys) do rbKeys[k] = u.id end end end
            for _, R in ipairs({ 6.5, 8, 10, 12 }) do
                local steps
                if ex.case == 1 then
                    steps = { { "line", function(a) return a <= -W / 2 + R end }, { "arc", R, { 0, ex.side } } }
                else
                    steps = { { "line", function(_, l) return (l + h0[2] * R) * h0[2] >= 0 end }, { "arc", R, { -1, 0 } },
                              { "line", function(a) return a <= -W / 2 + R end }, { "arc", R, { 0, ex.side } } }
                end
                local hit, art, near = drive(steps)
                for k, xy in pairs(near) do
                    local m = mapAt(xy[1], xy[2])
                    if m == "B" or m == "W" then
                        tot.mapNear = tot.mapNear + 1
                        check(EXIT_PASSABLE[k], tag .. " R " .. R .. " : " .. k .. " : obstacle de la carte (« " .. m .. " ») à moins d'une demi-case du convoi")
                    end
                end
                tot.runs = tot.runs + 1
                tot.maxArt, tot.minArt = math.max(tot.maxArt, art), math.min(tot.minArt, art)
                for k, xy in pairs(hit) do
                    local x, y = xy[1], xy[2]
                    local a, l = localOf(x, y)
                    local op, m = plan.squares[k], mapAt(x, y)
                    local where = tag .. " R " .. R .. " : " .. k .. " (a " .. a .. ", l " .. l .. ")"
                    tot.squares = tot.squares + 1
                    check(not rbKeys[k], where .. " : le convoi touche " .. tostring(rbKeys[k]))
                    if op then
                        for _, o in ipairs(op.objs or {}) do check(RB_CONES[o.sprite], where .. " : le convoi touche " .. tostring(o.sprite)) end
                        check(not op.edges and not op.props and not op.saucer and not op.bld and (op.reserved == nil or op.reserved == "convoy"),
                            where .. " : le convoi touche un bord, un objet ou une place (" .. tostring(op.reserved) .. ")")
                    end
                    check(m == nil or (m ~= "B" and m ~= "W") or EXIT_PASSABLE[k], where .. " : obstacle de la carte (« " .. tostring(m) .. " »)")
                    if a >= 1 then
                        local band = a <= seg and math.abs(l) <= 2
                        check(op and op.clear and (op.exit or op.reserved == "convoy" or band),
                            where .. " : pas dégagée pour la sortie (" .. tostring(m) .. ")")
                    elseif m ~= nil then
                        check(m == "R" or m == "D" or (op and op.clear), where .. " : hors de la route et pas nettoyée (« " .. m .. " »)")
                    end
                end
            end
            -- couloir de 5 cases : la voie et la colonne du côté du virage, marquées jusqu'à la route (cas 1)
            if ex.case == 1 then
                local outer = (ex.side > 0) and l1 or l0
                for a = 1, a0 - 1 do
                    for l = math.min(l0, outer + ex.side), math.max(l1, outer + ex.side) do
                        local op = plan.squares[(jx + tx * a + nx * l) .. "," .. (jy + ty * a + ny * l)]
                        check(op and op.exit and op.clear, tag .. " : couloir de 5 cases coupé en (" .. a .. ", " .. l .. ")")
                    end
                end
            end
            -- coin intérieur : 10 x 10 cases marquées (a de 1 à 10), au-delà de la voie (cas 1) ou de la piste (cas 2)
            local from = (ex.case == 1) and (((ex.side > 0) and l1 or l0) + ex.side) or (3 * ex.side)
            local corner = 0
            for a = 1, 10 do
                for i = 0, 9 do
                    local l = from + i * ex.side
                    local op = plan.squares[(jx + tx * a + nx * l) .. "," .. (jy + ty * a + ny * l)]
                    if op and op.exit and op.clear and not op.objs and not op.edges and not op.reserved then corner = corner + 1 end
                end
            end
            check(corner == 100, tag .. " : coin intérieur dégagé " .. corner .. "/100")
            tot.corner = math.min(tot.corner, corner)
            -- véhicules du barrage : aucun sur une case de passage, du côté extérieur (vérifié aussi par le barrage)
            local laneL = (l0 + l1) / 2
            for k, id in pairs(rbKeys) do
                local op = plan.squares[k]
                local _, l = localOf(op.x, op.y)
                local outer = (ex.case == 1) and ((l - laneL) * ex.side < 0) or (l * ex.side < 0)
                check(outer and not op.exit, tag .. " : " .. id .. " du côté intérieur du virage ou sur le passage du convoi")
                tot.outer = tot.outer + 1
            end
            tot.keep = tot.keep + ex.keep
        end
        ok("sortie du convoi : 9 endroits x 4 rayons (" .. tot.runs .. " parcours, " .. tot.squares .. " cases balayées, pliage " ..
            string.format("%.0f à %.0f", tot.minArt, tot.maxArt) .. " degrés) : rien touché, tout dégagé, obstacles de la carte à " ..
            "une demi-case au moins (" .. tot.mapNear .. " panneau(x) franchissable(s)) ; couloir de 5 cases, " ..
            "coin intérieur 10 x 10 partout ; " .. tot.keep .. " cases marquées ; " .. tot.outer ..
            " cases de véhicules du barrage du côté extérieur")
    end)

    -- 0.6.0, épaves du jeu (essai du routier du 14/12/2026 : Base.VanSeatsBurnt sur la route de C, juste où le convoi
    -- s'engage) : S.clearWreck enlève une épave (script *Burnt / *Smashed*) sur la place du convoi ou sur une case de
    -- sortie (op.exit), avant la pose ; un véhicule intact (peut-être celui d'un joueur) reste, noté au journal.
    scenario("épaves du jeu (0.6.0) : enlevées de la place et de la sortie du convoi, véhicule intact laissé et noté", function()
        resetWorld()
        local solo = newProcess("solo", "épaves")
        forceSpot(solo, "G")
        solo:boot()
        local plan = planOf(solo)
        local cu = convoyUnit(plan)
        check(cu and plan.exit, "G : unité convoy et sortie dans le plan")
        local onPlace = {}
        for _, k in ipairs(cu.keys) do onPlace[k] = true end
        local reserved = {}
        for _, u in ipairs(plan.units) do for _, k in ipairs(u.keys or {}) do reserved[k] = true end end
        -- deux cases de sortie hors de toute unité, assez loin l'une de l'autre ; une case de la place du convoi
        local exits = {}
        local keys = {}
        for k, op in pairs(plan.squares) do if op.exit and not reserved[k] then table.insert(keys, k) end end
        table.sort(keys)
        for _, k in ipairs(keys) do
            local op = plan.squares[k]
            local far = true
            for _, e in ipairs(exits) do if math.abs(e.x - op.x) + math.abs(e.y - op.y) < 6 then far = false end end
            if far then table.insert(exits, op) end
            if #exits == 2 then break end
        end
        local placeKey = cu.keys[math.floor(#cu.keys / 2) + 1]
        local place = plan.squares[placeKey]
        check(#exits == 2 and place, "deux cases de sortie libres et une case de la place du convoi")
        solo.vehicles = solo.vehicles or {}
        local removed = {}
        local function wreck(op, script)
            local v = { _script = script, _md = {}, _id = newId(), _x0 = op.x, _x1 = op.x, _y0 = op.y, _y1 = op.y }
            function v.getModData(self) return self._md end
            function v.getScriptName(self) return self._script end
            function v.permanentlyRemove(self)
                for i, o in ipairs(solo.vehicles) do if o == self then table.remove(solo.vehicles, i); break end end
                removed[self._script] = (removed[self._script] or 0) + 1
            end
            table.insert(solo.vehicles, v)
            return v
        end
        wreck(place, "Base.CarNormalBurnt")
        wreck(exits[1], "Base.VanSeatsBurnt")
        -- 0.6.1 : une épave au pied des rampes (porte du coffre), sur une case hors de la place et de la sortie
        local S = srvOf(solo)
        local L = S.convoyLayout(cu.fx, cu.fy, cu.heading)
        local footX = math.floor(L.trailer[1] - L.h[1] * 10)
        local footY = math.floor(L.trailer[2] - L.h[2] * 10)
        local foot
        for d = 0, 2 do
            for _, o in ipairs({ { d, 0 }, { -d, 0 }, { 0, d }, { 0, -d } }) do
                local x, y = footX + o[1], footY + o[2]
                local op = plan.squares[x .. "," .. y]
                if foot == nil and not onPlace[x .. "," .. y] and not (op and op.exit) then foot = { x = x, y = y } end
            end
        end
        check(foot ~= nil, "une case du pied des rampes hors de la place et de la sortie")
        wreck(foot, "Base.SportsCarBurnt")
        local car = wreck(exits[2], "Base.CarNormal")
        loadPlan(solo, plan)
        solo:advance(12)
        check(removed["Base.CarNormalBurnt"] == 1 and logged(solo, "exit: wreck Base.CarNormalBurnt removed"),
            "épave sur la place du convoi : enlevée une fois, avant la pose ; journal")
        check(removed["Base.VanSeatsBurnt"] == 1 and logged(solo, "exit: wreck Base.VanSeatsBurnt removed"),
            "épave sur une case de sortie : enlevée une fois ; journal")
        check(removed["Base.SportsCarBurnt"] == 1, "épave au pied des rampes : enlevée à la pose du convoi")
        local still = false
        for _, v in ipairs(solo.vehicles) do if v == car then still = true end end
        local noted = 0
        for _, l in ipairs(solo.logs) do
            if l:find("exit: vehicle Base.CarNormal left on the convoy's way", 1, true) then noted = noted + 1 end
        end
        check(still and not removed["Base.CarNormal"] and noted == 1,
            "véhicule intact sur la sortie : laissé, noté une seule fois au journal (" .. noted .. " lignes)")
        local tr, tl = convoyOf(solo)
        check(#tr == 1 and #tl == 1, "le convoi est posé malgré l'épave sur sa place (" .. #tr .. " + " .. #tl .. ")")
        noErrorLogged(solo, "épaves")
        ok("épaves (solo, G) : épave sur la place du convoi, sur la sortie et au pied des rampes enlevées, une fois, journal ; " ..
            "véhicule intact laissé et noté ; convoi posé")
    end)

    -- 0.6.5 (choix A du joueur, banc du 19/12/2026 : les rampes baissées de la remorque du site traversaient le cordon
    -- heras et le vantail plié du portail, endroit H) : un site construit avant la 0.6.5 (plan sans la réserve « ramps »)
    -- perd ces objets au chargement de sa remorque, une fois ; mêmes cases que la réserve du plan neuf.
    scenario("rampes et cordon (0.6.5) : grillage, gabion et panneau sous les rampes retirés une fois, objets d'un joueur gardés", function()
        resetWorld()
        -- 1. le site construit par une version d'avant la 0.6.5
        local before = newProcess("solo", "avant 0.6.5")
        forceSpot(before, "H")
        before.noMapZonesEvent = true            -- le plan se fait à OnLoadedMapZones : d'abord l'ancienne réserve
        before:boot()
        before.env.KnoxVisitor.Site.Plan.RAMP_LANDING = 0
        before:fire("OnLoadedMapZones")
        local old = planOf(before)
        check(old.size == "L" and convoyUnit(old) and old.truck == "vehicles" and not old.convoy.landing,
            "H en L : convoi en véhicules, plan sans réserve des rampes")
        loadPlan(before, old)
        before:advance(12)
        local _, tl0 = convoyOf(before)
        check(#tl0 == 1, "remorque posée")
        tl0[1]._md.KV_rampLanding = nil         -- une version d'avant la 0.6.5 ne marque pas
        -- 2. le même monde chargé par la 0.6.5
        local solo = newProcess("solo", "rampes")
        solo.moddata, solo.world, solo.vehicles = deepcopy(before.moddata), before.world, before.vehicles
        for _, sq in pairs(solo.world.squares) do
            sq._proc = solo
            for _, o in ipairs(sq._objects) do o._proc = solo end
        end
        for _, v in ipairs(solo.vehicles) do v._proc = solo end
        solo.hours, solo.minute = before.hours, before.minute
        solo:boot()
        local KVr = solo.env.KnoxVisitor
        local S = srvOf(solo)
        local fresh = planOf(solo)
        check(fresh.convoy and fresh.convoy.landing and #fresh.convoy.landing == 12, "plan de la 0.6.5 : 12 cases sous les rampes")
        local land = {}
        for _, k in ipairs(fresh.convoy.landing) do land[k] = true end
        -- les sortes à retirer, prises dans le plan (pas dans S.rampLandingSprites, qui est essayée)
        local sprites, Pl = {}, KVr.Site.Plan
        for _, e in ipairs({ Pl.EDGES.heras, Pl.EDGES.sandbag }) do
            for _, l in ipairs({ e.N, e.W, { e.corner } }) do for _, sp in ipairs(l) do sprites[sp] = true end end
        end
        for _, sp in ipairs(Pl.HESCO) do sprites[sp] = true end
        for _, kind in pairs(Pl.SIGNS) do for _, l in pairs(kind) do for _, sp in ipairs(l) do sprites[sp] = true end end end
        local function fenceOn()
            local n = 0
            for k in pairs(land) do
                local x, y = k:match("^(%-?%d+),(%-?%d+)$")
                local sq = sqAt(solo, tonumber(x), tonumber(y))
                for i, o in ipairs(sq and sq._objects or {}) do
                    if i > 1 and o._md.KV_site and sprites[spriteName(o)] then n = n + 1 end
                end
            end
            return n
        end
        local want = fenceOn()
        check(want >= 5, "le site d'avant la 0.6.5 a du cordon sous les rampes (" .. want .. " objets)")
        local _, tl = convoyOf(solo)
        local trailer = tl[1]
        local cells = S.rampLandingSquares(trailer)
        local same = type(cells) == "table" and #cells == 12
        for _, c in ipairs(type(cells) == "table" and cells or {}) do if not land[c[1] .. "," .. c[2]] then same = false end end
        check(same, "S.rampLandingSquares : la réserve du plan, remorque à sa place")
        -- chargement de la remorque : l'init de la pièce du coffre, puis fillOnce une centaine de ticks plus tard
        local P = KVr.ConvoyCargoPart
        P.init(trailer, trailer:getPartById("TrailerTrunk"))
        solo:advance(15)
        local md = trailer:getModData()
        check(fenceOn() == 0 and md.KV_rampLanding == true, "chargement de la remorque : plus rien du cordon sous les rampes, " ..
            "remorque marquée (" .. fenceOn() .. " restants)")
        check(logged(solo, want .. " fence piece(s) removed under the ramps of trailer"), "journal : " .. want .. " morceaux retirés")
        -- hors des rampes, le cordon reste
        local sandbags, heras = 0, 0
        for _, sq in pairs(solo.world.squares) do
            for _, o in ipairs(sq._objects) do
                if o._md.KV_site then
                    local nm = spriteName(o)
                    if nm:find("^carpentry_02_1[234]$") then sandbags = sandbags + 1 end
                    if nm:find("^fencing_01_") then heras = heras + 1 end
                end
            end
        end
        check(sandbags > 20 and heras > 50, "le reste du cordon est là (" .. heras .. " heras, " .. sandbags .. " sacs)")
        -- marquée : plus rien n'est retiré
        local k1 = fresh.convoy.landing[1]
        local x1, y1 = k1:match("^(%-?%d+),(%-?%d+)$")
        local sq1 = sqAt(solo, tonumber(x1), tonumber(y1))
        local again = newObject(solo, sq1, "fencing_01_88")
        again._md.KV_site = true
        sq1:AddTileObject(again)
        P.init(trailer, trailer:getPartById("TrailerTrunk"))
        solo:advance(15)
        check(S.clearRampLanding(trailer) == 0 and fenceOn() == 1, "remorque déjà marquée : rien de retiré")
        -- sans la marque : le morceau du site part, celui d'un joueur (sans KV_site) reste
        local mine = newObject(solo, sq1, "fencing_01_89")
        sq1:AddTileObject(mine)
        md.KV_rampLanding = nil
        check(S.clearRampLanding(trailer) == 1 and fenceOn() == 0, "objet du site retiré")
        local kept = false
        for _, o in ipairs(sq1._objects) do if o == mine then kept = true end end
        check(kept, "le grillage posé par un joueur sous les rampes reste")
        -- remorque déplacée : rien de retiré ni de marqué (nouvel essai au prochain chargement)
        md.KV_rampLanding = nil
        again = newObject(solo, sq1, "fencing_01_88")
        again._md.KV_site = true
        sq1:AddTileObject(again)
        trailer._x = trailer._x + 6
        check(S.rampLandingSquares(trailer) == false and S.clearRampLanding(trailer) == 0 and md.KV_rampLanding == nil and
            fenceOn() == 1, "remorque déplacée : rien de retiré ni de marqué")
        trailer._x = trailer._x - 6
        -- case pas chargée : rien de marqué
        local saved = solo.world.squares[key(tonumber(x1), tonumber(y1), 0)]
        solo.world.squares[key(tonumber(x1), tonumber(y1), 0)] = nil
        check(S.clearRampLanding(trailer) == nil and md.KV_rampLanding == nil, "case pas chargée : rien de marqué")
        solo.world.squares[key(tonumber(x1), tonumber(y1), 0)] = saved
        -- une remorque qui n'est pas celle du site (pas KV_site) : rien
        md.KV_site = nil
        check(S.clearRampLanding(trailer) == 0 and md.KV_rampLanding == nil and fenceOn() == 1, "remorque hors du site : rien")
        md.KV_site = true
        check(S.clearRampLanding(trailer) == 1 and fenceOn() == 0 and md.KV_rampLanding == true, "remise à sa place : retiré")
        noErrorLogged(solo, "rampes")
        ok("rampes et cordon (solo, H en L) : site d'avant la 0.6.5 rechargé, " .. want .. " morceaux du cordon sous les rampes " ..
            "retirés au chargement de la remorque (réserve du plan neuf), journal, marque, une seule fois ; objet d'un joueur " ..
            "gardé ; remorque déplacée, case pas chargée, remorque hors du site : rien")
    end)

    -- 0.6.6 (choix B du joueur, 19/12/2026 : plus de caisses militaires dans la zone du crash, butin élevé) : les tas de
    -- caisses au bord du cratère. Un site neuf les pose avec ses cases ; un site construit avant la 0.6.6 les reçoit une
    -- fois, au chargement, sur les cases restées vides.
    scenario("tas de caisses (0.6.6) : posés dans un site neuf, ajoutés une fois à un site d'avant, cases occupées gardées", function()
        resetWorld()
        local PILE_SPR = "^location_military_generic_01_[0189]$"
        local function crateOn(proc, x, y)
            local sq, found, n = sqAt(proc, x, y), nil, 0
            for i, o in ipairs(sq and sq._objects or {}) do
                if i > 1 and o._md.KV_site and spriteName(o):find(PILE_SPR) then found = o; n = n + 1 end
            end
            return found, n
        end
        local function pileCells(plan)
            local out = {}
            for k, op in pairs(plan.squares) do
                for _, def in ipairs(op.objs or {}) do
                    if def.pile then table.insert(out, { x = op.x, y = op.y, k = k, fill = def.fill }) end
                end
            end
            table.sort(out, function(a, b) return a.k < b.k end)
            return out
        end
        -- 1. le site construit par une version d'avant la 0.6.6 (dispositions sans les tas)
        local before = newProcess("solo", "avant 0.6.6")
        forceSpot(before, "H")
        before.noMapZonesEvent = true
        before:boot()
        for _, lay in pairs(before.env.KnoxVisitor.Site.LAYOUTS) do
            local keep = {}
            for _, o in ipairs(lay.objects) do if not o.pile then table.insert(keep, o) end end
            lay.objects = keep
        end
        before:fire("OnLoadedMapZones")
        local old = planOf(before)
        check(old.size == "L" and #pileCells(old) == 0, "H en L : plan d'avant sans tas de caisses")
        loadPlan(before, old)
        before:advance(12)
        -- 2. le même monde chargé par la 0.6.6
        local solo = newProcess("solo", "tas")
        solo.moddata, solo.world, solo.vehicles = deepcopy(before.moddata), before.world, before.vehicles
        for _, sq in pairs(solo.world.squares) do
            sq._proc = solo
            for _, o in ipairs(sq._objects) do o._proc = solo end
        end
        for _, v in ipairs(solo.vehicles) do v._proc = solo end
        solo.hours, solo.minute = before.hours, before.minute
        solo:boot()
        local fresh = planOf(solo)
        local cells = pileCells(fresh)
        check(#cells == 12, "plan de la 0.6.6 : 12 caisses en tas (" .. #cells .. ")")
        local built = 0
        for _, c in ipairs(cells) do
            local sq = sqAt(solo, c.x, c.y)
            if sq and sq._md.KV_sq == 1 and not sq._md.KV_pile and crateOn(solo, c.x, c.y) == nil then built = built + 1 end
        end
        check(built == 12, "site d'avant : les 12 cases des tas construites, vides, sans marque (" .. built .. ")")
        -- une case prise par un joueur (une chaise pliante : ne rend pas la case occupée pour isFree), une par un objet du
        -- site qui bloque, une avec un objet par terre
        local cMine, cSite, cItem = cells[1], cells[2], cells[3]
        local mine = newObject(solo, sqAt(solo, cMine.x, cMine.y), "furniture_seating_indoor_01_60")
        sqAt(solo, cMine.x, cMine.y):AddTileObject(mine)
        local siteBlock = newObject(solo, sqAt(solo, cSite.x, cSite.y), "location_military_generic_01_6")
        siteBlock._solid = true
        siteBlock._md.KV_site = true
        sqAt(solo, cSite.x, cSite.y):AddTileObject(siteBlock)
        sqAt(solo, cItem.x, cItem.y):AddWorldInventoryItem("Base.ScrapMetal", 0.5, 0.5, 0)
        for _, sq in pairs(solo.world.squares) do solo:fire("LoadGridsquare", sq) end   -- le site rechargé
        solo:advance(3)
        local added, lots, loot = 0, {}, true
        for _, c in ipairs(cells) do
            local o, n = crateOn(solo, c.x, c.y)
            check(sqAt(solo, c.x, c.y)._md.KV_pile == true, "case du tas marquée en " .. c.k)
            check(n <= 1, "une seule caisse en " .. c.k)
            if o then
                added = added + 1
                lots[c.fill] = true
                local items = 0
                for _, ct in ipairs(o._containers) do items = items + #ct._items end
                if items < 5 then loot = false end
            end
        end
        check(added == 10 and crateOn(solo, cMine.x, cMine.y) == nil and crateOn(solo, cSite.x, cSite.y) == nil and
            crateOn(solo, cItem.x, cItem.y) ~= nil, "site d'avant : 10 caisses ajoutées, pas sur la chaise d'un joueur ni sur un " ..
            "objet du site qui bloque, posée à côté d'un objet par terre (" .. added .. ")")
        check(loot and lots.crate1 and lots.crate2 and lots.crate3, "caisses ajoutées avec le lot complet, les trois lots")
        local lines = 0
        local twice = false
        for _, l in ipairs(solo.logs) do
            if l:find("site: 1 pile crate(s) added at", 1, true) then lines = lines + 1 end
            if l:find("site: site:", 1, true) then twice = true end   -- banc du 19/12/2026 : préfixe du journal en double
        end
        check(lines == 10 and not twice, "journal : une ligne par caisse ajoutée (" .. lines .. "), préfixe une seule fois")
        check(logged(solo, "square " .. cMine.x .. "," .. cMine.y .. " of a crate pile is taken"), "journal : case occupée")
        -- une seule fois : une caisse prise par un joueur ne revient pas, la case libérée non plus
        local gone = crateOn(solo, cells[4].x, cells[4].y)
        sqAt(solo, cells[4].x, cells[4].y):transmitRemoveItemFromSquare(gone)
        sqAt(solo, cMine.x, cMine.y):transmitRemoveItemFromSquare(mine)
        for _, sq in pairs(solo.world.squares) do solo:fire("LoadGridsquare", sq) end   -- le site rechargé
        solo:advance(3)
        local again = 0
        for _, c in ipairs(cells) do if crateOn(solo, c.x, c.y) then again = again + 1 end end
        check(again == 9 and crateOn(solo, cells[4].x, cells[4].y) == nil and crateOn(solo, cMine.x, cMine.y) == nil,
            "rechargé : rien de reposé (" .. again .. " caisses)")
        noErrorLogged(solo, "tas d'avant")
        -- 3. un site neuf : les tas avec les cases, marqués, jamais en double
        resetWorld()
        local neuf = newProcess("solo", "tas neufs")
        forceSpot(neuf, "H")
        neuf:boot()
        local np = planOf(neuf)
        loadPlan(neuf, np)
        neuf:advance(12)
        local nc, marked = 0, 0
        for _, c in ipairs(pileCells(np)) do
            local o, n = crateOn(neuf, c.x, c.y)
            if o and n == 1 then nc = nc + 1 end
            if sqAt(neuf, c.x, c.y)._md.KV_pile then marked = marked + 1 end
        end
        check(nc == 12 and marked == 12, "site neuf : 12 caisses en tas, une par case, cases marquées (" .. nc .. "/" .. marked .. ")")
        for _, sq in pairs(neuf.world.squares) do neuf:fire("LoadGridsquare", sq) end
        neuf:advance(3)
        nc = 0
        for _, c in ipairs(pileCells(np)) do local o, n = crateOn(neuf, c.x, c.y); if o and n == 1 then nc = nc + 1 end end
        check(nc == 12 and not logged(neuf, "pile crate(s) added at"), "site neuf rechargé : toujours 12, rien d'ajouté")
        noErrorLogged(neuf, "tas neufs")
        ok("tas de caisses (solo, H en L) : site neuf, 12 caisses en tas posées avec leurs cases ; site d'avant la 0.6.6 " ..
            "rechargé : 10 ajoutées (lot complet), case d'un joueur et case bloquée gardées, journal ; une seule fois")
    end)
end

local function runAll(quiet)
    local failures = {}
    loadModItems()       -- 0.4.0 : fichiers de données relus (une mutation « media/... » les change)
    loadModOutfits()
    for _, sc in ipairs(SCENARIOS) do
      if ONLY_SCENARIO == nil or sc.name:find(ONLY_SCENARIO, 1, true) then
        CURRENT = sc.name
        ALL_PROCS = {}
        if not quiet then print("== " .. sc.name) end
        local okRun, err = pcall(sc.f)
        if not okRun then
            local msg = type(err) == "table" and err.msg or tostring(err)
            table.insert(failures, msg)
            if not quiet then
                print("ÉCHEC : " .. msg)
                for _, pr in ipairs(ALL_PROCS) do
                    if pr.name ~= "tirage" then for i = math.max(1, #pr.logs - 3), #pr.logs do print("    [" .. pr.name .. "] " .. pr.logs[i]) end end
                end
            end
        end
      end
    end
    return failures
end

local savedPrint = print
if not RUN_MUTATIONS then
    local failures = runAll(false)
    if #failures > 0 then
        print("test_site : " .. #failures .. " échec(s)")
        os.exit(1)
    end
    print("test_site : " .. n .. " cas OK")
    os.exit(0)
end

-- Mutations : chaque version cassée du mod doit faire échouer le banc.
local MUTATIONS = {
    { "0.7.5 : véhicule du site abandonné, voiture d'un joueur sur sa place", "server/KnoxVisitor/KV_SiteServer.lua", 'another vehicle is on its place, not placed yet")\n                return "retry"', 'another vehicle is on its place, not placed yet")\n                return false' },
    { "0.7.5 : case bloquée au premier passage, jamais regardée de nouveau", "server/KnoxVisitor/KV_SiteServer.lua", "if not squareUsable(sq) or not sq:isOutside()", "if sq:getModData().KV_sq ~= 1 or not sq:isOutside()" },
    { "0.7.5 : notre véhicule d'avant un plantage pris pour un autre", "server/KnoxVisitor/KV_SiteServer.lua", "if there and there:getScriptName() == unit.script then", "if false then" },
    { "0.7.2 : véhicule du site posé sur une construction", "server/KnoxVisitor/KV_SiteServer.lua", "            if not squareUsable(sq) or not sq:isOutside() or not clearSquare(sq, false) then\n", "            if false then\n" },
    { "0.7.2 : véhicule du site posé sur un joueur", "server/KnoxVisitor/KV_SiteServer.lua", '                logOnce(unit, "vehicle " .. unit.id .. ": a player is standing there, not placed yet")\n                return "retry"\n', "" },
    { "0.7.2 : véhicule du site abandonné si un joueur est là", "server/KnoxVisitor/KV_SiteServer.lua", 'a player is standing there, not placed yet")\n                return "retry"', 'a player is standing there, not placed yet")\n                return false' },
    { "0.7.2 : option rallumée, pas de site", "server/KnoxVisitor/KV_SiteServer.lua", "    if S.mapReady and data().spot == nil and Site.enabled() then S.choose() end\n", "" },
    -- 27/12/2026 : site fini par une version d'avant, puis mis à jour ; taille gardée après un plantage
    { "0.7.2 mise à jour : cases neuves construites sur un site fini", "server/KnoxVisitor/KV_SiteServer.lua", "        S.lateBlocks[bk] = false\n", "        do return false end\n" },
    { "0.7.2 mise à jour : bloc jamais chargé pris pour un site fini", "server/KnoxVisitor/KV_SiteServer.lua", "            if q and q:hasModData() and q:getModData().KV_sq then\n                S.late", "            if q then\n                S.late" },
    { "0.7.2 mise à jour : site de cette version pris pour un vieux", "server/KnoxVisitor/KV_SiteServer.lua", "    if d.rev ~= nil or not d.units.convoy", "    if not d.units.convoy" },
    { "0.7.2 mise à jour : site vu de loin cru fini dès que son convoi est posé", "server/KnoxVisitor/KV_SiteServer.lua", "    if d.rev == nil and not d.units.convoy then d.rev = S.REV end\n", "" },
    { "0.7.2 mise à jour : site fini pris pour un site vu de loin", "server/KnoxVisitor/KV_SiteServer.lua", "if d.rev == nil and not d.units.convoy then", "if d.rev == nil then" },
    { "0.7.2 mise à jour : épave de la nouvelle sortie enlevée", "server/KnoxVisitor/KV_SiteServer.lua", "    if op.exit and not late then", "    if op.exit then" },
    { "0.7.2 mise à jour : bout de second barrage", "server/KnoxVisitor/KV_SiteServer.lua", "not op.rb or (not late and S.roadblockGround(sq))", "not op.rb or S.roadblockGround(sq)" },
    { "0.7.2 mise à jour : zombies neufs sur un site fini", "server/KnoxVisitor/KV_SiteServer.lua", "    if op.zombies and not late then", "    if op.zombies then" },
    { "0.7.2 mise à jour : voiture de police neuve", "server/KnoxVisitor/KV_SiteServer.lua", "        if unit.rb and S.lateUnit(d, squares) then", "        if false then" },
    { "0.7.2 taille : celle de l'option après un plantage", "server/KnoxVisitor/KV_SiteServer.lua", "    local built = found and sq and sq:hasModData() and sq:getModData().KV_size\n", "    local built = nil\n" },
    { "0.7.2 taille : pas notée sur les cases", "server/KnoxVisitor/KV_SiteServer.lua", "    md.KV_size = d.size ", "    md.KV_none = d.size " },
    -- 15/12/2026 : convoi d'avant la 0.6.0, tracteur remplacé (S.refitOldConvoy)
    { "vieux convoi pas remplacé", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    if S ~= nil and type(S.refitOldConvoy) == \"function\" then S.refitOldConvoy(vehicle) end\n", "" },
    { "remorque attelée prise pour un vieux convoi", "server/KnoxVisitor/KV_SiteServer.lua", "    if trailer == nil or trailer:getVehicleTowedBy() ~= nil then return nil end\n", "    if trailer == nil then return nil end\n" },
    { "tracteur qui tire autre chose pris", "server/KnoxVisitor/KV_SiteServer.lua", " or tractor:getVehicleTowing() ~= nil then return nil end", " then return nil end" },
    { "remorque pliée prise", "server/KnoxVisitor/KV_SiteServer.lua", " or fx * rx + fy * ry < C.refitAlign then return nil end", " then return nil end" },
    { "convoi neuf dételé pris (sellette sous le pivot)", "server/KnoxVisitor/KV_SiteServer.lua", "    if along < C.refitMin or along > C.gap", "    if along > C.gap" },
    { "convoi neuf dételé, tracteur trop reculé, pris", "server/KnoxVisitor/KV_SiteServer.lua", "    refitMin = 2.5, ", "    refitMin = 1, " },
    { "vieux convoi : une seule place essayée", "server/KnoxVisitor/KV_SiteServer.lua", "        if new ~= nil then break end\n", "        break\n" },
    { "vieux convoi : un seul coin essayé", "server/KnoxVisitor/KV_SiteServer.lua", "ipairs({ math.floor(ex), math.floor(ex) + 1 })", "ipairs({ math.floor(ex + 0.5) })" },
    { "vieux convoi : pas de dernier recours", "server/KnoxVisitor/KV_SiteServer.lua", "S.REFIT_FAR = 6", "S.REFIT_FAR = 0" },
    { "vieux convoi : coins pas triés", "server/KnoxVisitor/KV_SiteServer.lua", "    table.sort(near, function(a, b) return a[3] < b[3] end)\n", "    table.sort(near, function(a, b) return a[3] > b[3] end)\n" },
    { "tracteur remplacé avec quelqu'un dans la cabine", "server/KnoxVisitor/KV_SiteServer.lua", "            log(tag .. \"someone in the cab, not moved now\")\n            return nil\n", "" },
    { "tracteur remplacé moteur en marche", "server/KnoxVisitor/KV_SiteServer.lua", "    if tractor:isEngineRunning() or tractor:isKeysInIgnition() then\n", "    if tractor:isKeysInIgnition() then\n" },
    { "tracteur remplacé clé sur le contact", "server/KnoxVisitor/KV_SiteServer.lua", "    if tractor:isEngineRunning() or tractor:isKeysInIgnition() then\n", "    if tractor:isEngineRunning() then\n" },
    { "place devant pas regardée", "server/KnoxVisitor/KV_SiteServer.lua", "    if not room then\n", "    if false then\n" },
    { "véhicule devant ignoré", "server/KnoxVisitor/KV_SiteServer.lua", "if v ~= nil and v ~= tractor and v ~= trailer then return false, \"a vehicle at \"", "if false then return false, \"a vehicle at \"" },
    { "case pleine devant ignorée", "server/KnoxVisitor/KV_SiteServer.lua", "and not sq:isFree(false) then", "and false then" },
    { "case pas chargée devant ignorée", "server/KnoxVisitor/KV_SiteServer.lua", "if sq == nil then return false, \"square \"", "if sq == nil then return true, \"square \"" },
    { "objets des pièces pas repris", "server/KnoxVisitor/KV_SiteServer.lua", "            part:setInventoryItem(e.item)         -- nil : pièce enlevée par un joueur, enlevée aussi\n", "" },
    { "état des pièces pas repris", "server/KnoxVisitor/KV_SiteServer.lua", "                part:setCondition(e.cond)\n", "" },
    { "essence pas reprise", "server/KnoxVisitor/KV_SiteServer.lua", "                part:setContainerContentAmount(math.min(e.amount, cap))\n", "" },
    { "boîte à gants pas reprise", "server/KnoxVisitor/KV_SiteServer.lua", "                for _, item in ipairs(e.items) do cont:AddItem(item); moved = moved + 1 end\n", "" },
    { "butin du tracteur neuf gardé", "server/KnoxVisitor/KV_SiteServer.lua", "                cont:removeAllItems()             -- le butin tiré à la création du neuf\n", "" },
    { "ModData du tracteur perdu", "server/KnoxVisitor/KV_SiteServer.lua", "    for k, val in pairs(st.md) do v:getModData()[k] = val end\n", "" },
    { "peinture du tracteur perdue", "server/KnoxVisitor/KV_SiteServer.lua", "    S.applyLivery(v, st.skin)\n", "" },
    { "rouille du tracteur perdue", "server/KnoxVisitor/KV_SiteServer.lua", "    v:setRust(st.rust)\n", "" },
    { "moteur du tracteur perdu", "server/KnoxVisitor/KV_SiteServer.lua", "    v:setEngineFeature(st.engine[1], math.floor(st.engine[2] * 2.7) + 1, st.engine[3])\n", "" },
    { "bruit du moteur réduit deux fois", "server/KnoxVisitor/KV_SiteServer.lua", "math.floor(st.engine[2] * 2.7) + 1", "st.engine[2]" },
    { "numéro de clé perdu", "server/KnoxVisitor/KV_SiteServer.lua", "    v:setKeyId(st.keyId)\n", "" },
    { "fils du tracteur perdus", "server/KnoxVisitor/KV_SiteServer.lua", "    if st.hotwired then v:cheatHotwire(true, st.hotwiredBroken) end\n", "" },
    -- 0.6.5 : rien sous les rampes baissées de la remorque du site (réserve « ramps » du plan, S.clearRampLanding)
    { "rampes : pas de réserve dans le plan", "shared/KnoxVisitor/KV_SitePlan.lua", "        if d[1] == 0 and P.RAMP_LANDING > 0 then\n", "        if false then\n" },
    { "rampes : grillage posé sur la réserve", "shared/KnoxVisitor/KV_SitePlan.lua", " and res ~= \"ramps\" and ", " and " },
    { "rampes : réserve d'une rangée de moins", "shared/KnoxVisitor/KV_SitePlan.lua", "P.RAMP_LANDING = 3\n", "P.RAMP_LANDING = 2\n" },
    { "rampes : réserve devant la place", "shared/KnoxVisitor/KV_SitePlan.lua", "(d[2] > 0) and (v0 - P.RAMP_LANDING) or (v0 + t.length)", "(d[2] > 0) and (v0 + t.length) or (v0 - P.RAMP_LANDING)" },
    { "rampes : cordon pas retiré au chargement", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    if S ~= nil and type(S.clearRampLanding) == \"function\" then S.clearRampLanding(vehicle) end\n", "" },
    { "rampes : objet d'un joueur retiré", "server/KnoxVisitor/KV_SiteServer.lua", "if name and sprites[name] and obj:hasModData() and obj:getModData().KV_site then", "if name and sprites[name] then" },
    { "rampes : retiré à chaque chargement", "server/KnoxVisitor/KV_SiteServer.lua", "    if md[S.RAMP_LANDING_MARK] or not md.KV_site then return 0 end\n", "    if not md.KV_site then return 0 end\n" },
    { "rampes : remorque hors du site nettoyée", "server/KnoxVisitor/KV_SiteServer.lua", "    if md[S.RAMP_LANDING_MARK] or not md.KV_site then return 0 end\n", "    if md[S.RAMP_LANDING_MARK] then return 0 end\n" },
    { "rampes : case pas chargée marquée", "server/KnoxVisitor/KV_SiteServer.lua", "        if sq == nil then return nil end\n        table.insert(squares, sq)\n", "        if sq ~= nil then table.insert(squares, sq) end\n" },
    { "rampes : remorque déplacée nettoyée", "server/KnoxVisitor/KV_SiteServer.lua", "    if not atPlace then return false end\n", "" },
    { "rampes : remorque déplacée marquée", "server/KnoxVisitor/KV_SiteServer.lua", "    if cells == false then return 0 end\n", "    if cells == false then cells = {} end\n" },
    { "rampes : pas de journal", "server/KnoxVisitor/KV_SiteServer.lua", "    if n > 0 then log(\"convoy: \" .. n", "    if false then log(\"convoy: \" .. n" },
    { "rampes : sacs de sable laissés", "server/KnoxVisitor/KV_SiteServer.lua", " sandbag.N, sandbag.W, { sandbag.corner },", "" },
    { "rampes : panneaux laissés", "server/KnoxVisitor/KV_SiteServer.lua", "    for _, kind in pairs(Plan.SIGNS) do\n", "    for _, kind in pairs({}) do\n" },
    { "rampes : gabions laissés", "server/KnoxVisitor/KV_SiteServer.lua", ", { sandbag.corner }, Plan.HESCO }) do", ", { sandbag.corner } }) do" },
    -- 0.6.6 : tas de caisses au bord du cratère (KV_SiteLayouts.lua, pile ; S.addPileLate pour un site d'avant)
    { "tas : une caisse sous la soucoupe (jamais posée)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{ kind = \"crate\", u = -8, v = -7, w = 1, h = 1, facing = \"\", pile = true }", "{ kind = \"crate\", u = 0, v = 0, w = 1, h = 1, facing = \"\", pile = true }" },
    { "tas : une caisse de moins en M", "shared/KnoxVisitor/KV_SiteLayouts.lua", "            { kind = \"crate\", u = 6, v = 7, w = 1, h = 1, facing = \"\", pile = true },\n", "" },
    { "tas : caisses vides", "shared/KnoxVisitor/KV_SitePlan.lua", "fill = \"crate\" .. ((crateN - 1) % 3 + 1),\n                pile = o.pile or nil", "fill = o.pile and \"empty\" or (\"crate\" .. ((crateN - 1) % 3 + 1)),\n                pile = o.pile or nil" },
    { "tas : drapeau perdu dans le plan", "shared/KnoxVisitor/KV_SitePlan.lua", "                pile = o.pile or nil } })", "                pile = nil } })" },
    { "tas : jamais ajoutés à un site d'avant", "server/KnoxVisitor/KV_SiteServer.lua", "        if op then S.addPileLate(sq, op) end\n", "" },
    { "tas : ajoutés à chaque chargement", "server/KnoxVisitor/KV_SiteServer.lua", "    if md[S.PILE_MARK] or md.KV_sq ~= 1 then return 0 end\n", "    if md.KV_sq ~= 1 then return 0 end\n" },
    { "tas : posés sur l'objet d'un joueur", "server/KnoxVisitor/KV_SiteServer.lua", " and kindOf(obj, false) ~= \"keep\" then return false end", " and false then return false end" },
    { "tas : posés sur un objet du site qui bloque", "server/KnoxVisitor/KV_SiteServer.lua", "    if not sq:isFree(false) or sq:getVehicleContainer() ~= nil then return false end\n", "    if sq:getVehicleContainer() ~= nil then return false end\n" },
    { "tas : case occupée pas marquée (caisse posée plus tard)", "server/KnoxVisitor/KV_SiteServer.lua", "    md[S.PILE_MARK] = true\n    if not S.pileSquareFree(sq) then", "    if not S.pileSquareFree(sq) then" },
    { "tas : case d'un site neuf pas marquée (caisse en double)", "server/KnoxVisitor/KV_SiteServer.lua", "    if pileDefs(op) then md[S.PILE_MARK] = true end", "" },
    { "tas : pas de journal", "server/KnoxVisitor/KV_SiteServer.lua", "    log(#defs .. \" pile crate(s) added at \" .. sq:getX() .. \",\" .. sq:getY() .. \" (square built before 0.6.6)\")\n", "" },
    { "alarme du tracteur neuf", "server/KnoxVisitor/KV_SiteServer.lua", "    v:setAlarmed(false)\n    return moved\n", "    return moved\n" },
    { "ancien tracteur gardé", "server/KnoxVisitor/KV_SiteServer.lua", "    tractor:permanentlyRemove()\n", "" },
    { "tracteur neuf pas attelé", "server/KnoxVisitor/KV_SiteServer.lua", "    local hitched = S.hitchConvoy(new, trailer)\n", "    local hitched = false\n" },
    { "portes du tracteur neuf verrouillées", "server/KnoxVisitor/KV_SiteServer.lua", "    S.unlockCabDoors(new)\n    log(string.format(\"%smoved", "    log(string.format(\"%smoved" },
    { "tracteur neuf une case trop loin en x", "server/KnoxVisitor/KV_SiteServer.lua", "refitPlaces(tractor:getX() + dx,", "refitPlaces(tractor:getX() + dx + 1," },
    { "tracteur neuf pas avancé en y", "server/KnoxVisitor/KV_SiteServer.lua", "tractor:getY() + dy, fx, fy)", "tractor:getY(), fx, fy)" },
    { "cap du tracteur neuf faux", "server/KnoxVisitor/KV_SiteServer.lua", "{ h[1], h[2], h[3], yaw }", "{ h[1], h[2], h[3], yaw + 5 }" },
    -- 15/12/2026 : coffre d'un convoi d'avant la 0.6.0 (KV_ConvoyCargoPart.lua)
    { "coffre d'avant la 0.6.0 jamais rempli", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    table.insert(P.pending, { v = vehicle, left = P.DELAY_TICKS })\n", "" },
    { "coffre rempli à chaque chargement", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    if md[P.MARK] then return end                  -- convoi neuf", "    if false then return end                  -- convoi neuf" },
    { "remorque pas marquée à la pose", "server/KnoxVisitor/KV_SiteServer.lua", "    trailer:getModData()[C.cargoMark] = true\n", "" },
    -- 16/12/2026 : rampes d'un convoi neuf (KV_ConvoyRamps.lua, R.markNew)
    { "rampes d'un convoi neuf pas marquées", "server/KnoxVisitor/KV_SiteServer.lua", "    S.markNewRamps(trailer)\n", "" },
    { "pied des rampes pas dégagé", "server/KnoxVisitor/KV_SiteServer.lua", "    if not keepWrecks then S.clearRampFoot(L.trailer, L.h, z) end\n    local tractor", "    local tractor" },
    { "pied des rampes : une case trop loin", "server/KnoxVisitor/KV_SiteServer.lua", "S.RAMP_FOOT_BACK = 10", "S.RAMP_FOOT_BACK = 14" },
    { "convoi neuf : rampe gauche relevée", "shared/KnoxVisitor/KV_ConvoyRamps.lua", "    md[R.KEY.L] = true\n", "    md[R.KEY.L] = false\n" },
    { "objets du coffre pas envoyés aux joueurs", "server/KnoxVisitor/KV_SiteServer.lua", "                if send then sendAddItemToContainer(cont, item) end\n", "" },
    { "objets envoyés aussi pour une remorque neuve", "server/KnoxVisitor/KV_SiteServer.lua", "                if send then sendAddItemToContainer(cont, item) end\n", "                if true then sendAddItemToContainer(cont, item) end\n" },
    { "coffre déjà garni rempli quand même", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    if not cont:isEmpty() then", "    if false then" },
    { "coffre rempli tout de suite", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "P.DELAY_TICKS = 100", "P.DELAY_TICKS = 1" },
    { "objet de la pièce du coffre pas posé", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "        if VehicleUtils.createPartInventoryItem(part) ~= nil and isServer() then vehicle:transmitPartItem(part) end\n", "" },
    { "objet de la pièce pas envoyé aux joueurs", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", " and isServer() then vehicle:transmitPartItem(part) end", " and false then vehicle:transmitPartItem(part) end" },
    { "coffre rempli chez un joueur", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    if isClient() then return end\n    if vehicle == nil", "    if vehicle == nil" },
    { "remorque déchargée remplie quand même", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    if not stillThere(vehicle) then return end", "    if false then return end" },
    { "marque pas envoyée aux joueurs", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "    local n = S.fillConvoyCargo(vehicle, isServer())\n    if isServer() then vehicle:transmitModData() end", "    local n = S.fillConvoyCargo(vehicle, isServer())" },
    { "objets envoyés en solo", "shared/KnoxVisitor/KV_ConvoyCargoPart.lua", "S.fillConvoyCargo(vehicle, isServer())", "S.fillConvoyCargo(vehicle, true)" },
    { "server/ ne s'arrête plus chez les joueurs", "server/KnoxVisitor/KV_SiteServer.lua", "if isClient() then return end", "" },
    { "un objet à chaque passage", "server/KnoxVisitor/KV_SiteServer.lua", "    if given[key] then return nil end\n", "" },
    { "un seul objet pour tout le serveur", "server/KnoxVisitor/KV_SiteServer.lua", "if isServer() then return \"user:\" .. tostring(player:getUsername()) end", "" },
    { "objets posés sans être envoyés", "server/KnoxVisitor/KV_SiteServer.lua", "    obj:transmitCompleteItemToClients()\n", "" },
    { "arme mise dans la caisse sans prévenir les joueurs", "server/KnoxVisitor/KV_SiteServer.lua", "sendAddItemToContainer(container, item)", "" },
    { "conteneurs non marqués fouillés", "server/KnoxVisitor/KV_SiteServer.lua", "        c:setExplored(true)\n", "" },
    { "caisse K-7 sans son type", "server/KnoxVisitor/KV_SiteServer.lua", "if kind then c:setType(kind) end", "" },
    { "on rase aussi ce qu'un joueur a construit", "server/KnoxVisitor/KV_SiteServer.lua", "return \"block\"\nend", "return \"remove\"\nend" },
    { "état jamais remis", "server/KnoxVisitor/KV_SiteServer.lua", "if Ray.repair(gun) then", "if false then" },
    { "recharge non envoyée au joueur", "server/KnoxVisitor/KV_SiteServer.lua", "if Ray.recharge(gun, now) then syncHandWeaponFields(player, gun) end", "Ray.recharge(gun, now)" },
    { "0.7.2 : éclair quand un autre joueur pousse en visant", "client/KnoxVisitor/KV_ClientFX.lua", "    if character:isDoShove() then return end", "" },
    { "option de recharge ignorée", "shared/KnoxVisitor/KV_Ray.lua", "Ray.intervalMinutes() / 60", "20 / 60" },
    { "plus de 6 charges", "shared/KnoxVisitor/KV_Ray.lua", "if add > max - ammo then add = max - ammo end", "" },
    { "décharger permis", "shared/KnoxVisitor/KV_Ray.lua", "refuseForRay(ISUnloadBulletsFromFirearm)", "" },
    { "0.5.1 : serveur : serverStart et animEvent du Rayon permis", "shared/KnoxVisitor/KV_Ray.lua", "                    if isServer() and self.netAction then self.netAction:forceComplete() end\n                    return\n", "" },
    { "0.5.1 : serveur : complete() du Rayon permis", "shared/KnoxVisitor/KV_Ray.lua", "            if self.gun ~= nil and Ray.isRay(self.gun) then return false end\n            return originalComplete", "            return originalComplete" },
    { "retirer une munition permis", "shared/KnoxVisitor/KV_Ray.lua", "refuseForRay(ISRackFirearm)", "" },
    { "le Rayon du Visiteur ne tue plus d'un tir", "shared/KnoxVisitor/KV_Effect.lua", "KV.RAY_WEAPONS = { [KV.RAY] = true }", "KV.RAY_WEAPONS = {}" },
    { "joueur multijoueur : la demande au serveur oubliée", "shared/KnoxVisitor/KV_Site.lua", "sendClientCommand(player, Site.MODULE, \"siteReveal\", {})", "" },
    { "marque en double", "client/KnoxVisitor/KV_SiteClient.lua", "if not hasMarker(api, x, y) then", "if true then" },
    { "cellules des mods amis oubliées", "server/KnoxVisitor/KV_SiteServer.lua", "            S.addFriendCells(c)\n", "" },
    { "recharge toutes les 10 minutes seulement", "server/KnoxVisitor/KV_SiteServer.lua", "    S.serviceAll()\nend", "end\nEvents.EveryTenMinutes.Add(S.serviceAll)" },
    { "infobulle : prochaine charge fausse", "shared/KnoxVisitor/KV_Ray.lua", "local left = math.ceil(interval - (nowHours - last) * 60 - 0.000001)", "local left = interval" },
    { "infobulle : table de méthodes remplacée par une fonction", "client/KnoxVisitor/KV_RayTooltip.lua", "    return setmetatable(relay, { __index = methods })\n", "    return setmetatable(relay, { __index = function(_, k) return methods[k] end })\n" },
    { "infobulle : l'objet d'origine pas remis", "client/KnoxVisitor/KV_RayTooltip.lua", "        self.item = item\n", "" },
    { "infobulle : un autre objet reçoit nos lignes", "client/KnoxVisitor/KV_RayTooltip.lua", "if item == nil or item == KV.tooltipRelay or not Ray.isRay(item) then", "if item == nil or item == KV.tooltipRelay then" },
    { "chaîne non ASCII", "server/KnoxVisitor/KV_SiteServer.lua", "log(\"chosen spot \"", "log(\"endroit tir\195\169 \"" },
    { "endroit retiré à chaque démarrage", "server/KnoxVisitor/KV_SiteServer.lua", "if d.spot ~= nil then return d end", "" },
    { "mods de carte : endroit jamais écarté", "server/KnoxVisitor/KV_SiteServer.lua", "local why = Site.spotProblem(s, grid)", "local why = nil" },
    { "mods de carte : carré réduit au centre", "shared/KnoxVisitor/KV_Site.lua", "2 * r + 1, 2 * r + 1)", "1, 1)" },
    { "mods de carte : carré trop petit d'une case", "shared/KnoxVisitor/KV_Site.lua", "grid:countRoomsIntersecting(spot.x - r, spot.y - r, 2 * r + 1, 2 * r + 1)", "grid:countRoomsIntersecting(spot.x - r + 1, spot.y - r + 1, 2 * r - 1, 2 * r - 1)" },
    { "mods de carte : zéro pièce compte comme une ville", "shared/KnoxVisitor/KV_Site.lua", "if n and n > 0 then", "if n and n >= 0 then" },
    { "mods de carte : tout pris = aucun endroit", "server/KnoxVisitor/KV_SiteServer.lua", "    if #free > 0 then\n        list = free\n", "    if true then\n        list = free\n" },
    { "mods de carte : choix avant la lecture de la carte", "server/KnoxVisitor/KV_SiteServer.lua", "Events.OnLoadedMapZones.Add(S.onMapReady)", "Events.OnInitGlobalModData.Add(function() S.mapReady = true; S.onMapReady() end)" },
    { "mods de carte : endroit choisi avant que la carte soit lue", "server/KnoxVisitor/KV_SiteServer.lua", "    if not S.mapReady then return d end       -- carte pas encore chargée : on ne choisirait pas en connaissance de cause\n", "" },
    { "mods de carte : pas de rattrapage à la première minute", "server/KnoxVisitor/KV_SiteServer.lua", "        if not S.ready then S.onMapReady() end\n", "" },
    { "option « site » ignorée", "server/KnoxVisitor/KV_SiteServer.lua", "    if not Site.enabled() then return d end\n", "" },
    { "arme donnée sans être préparée (charges)", "server/KnoxVisitor/KV_SiteServer.lua", "    relic.prepare(item, nowHours())\n", "" },
    { "charges sorties gardées", "server/KnoxVisitor/KV_SiteServer.lua", "from:DoRemoveItem(charge)", "" },
    { "le serveur envoie l'endroit à tout le monde", "server/KnoxVisitor/KV_SiteServer.lua", "sendServerCommand(player, Site.MODULE, \"siteReveal\", info)", "sendServerCommand(Site.MODULE, \"siteReveal\", info)" },
    { "sans carte du monde, rien n'est dit", "client/KnoxVisitor/KV_SiteClient.lua", "if mapAllowed and api then", "if true then" },
    { "note de carte affichée telle quelle (clé)", "client/KnoxVisitor/KV_SiteClient.lua", "api:addUntranslatedText(Site.MAP_NOTE", "api:addTranslatedText(Site.MAP_NOTE" },
    { "0.6.1 marque : symbole qui suit encore le zoom", "client/KnoxVisitor/KV_SiteClient.lua", "    s:setScale(Site.MAP_SYMBOL_SCALE)\n    s:setApplyZoom(false)\n", "    s:setScale(Site.MAP_SYMBOL_SCALE)\n" },
    { "0.6.1 marque : note qui suit encore le zoom", "client/KnoxVisitor/KV_SiteClient.lua", "    s:setScale(Site.MAP_NOTE_SCALE)\n    s:setApplyZoom(false)\n", "    s:setScale(Site.MAP_NOTE_SCALE)\n" },
    { "0.6.1 marque : encore verte", "client/KnoxVisitor/KV_SiteClient.lua", "Site.MAP_RED = { 0.72, 0.10, 0.10 }", "Site.MAP_RED = { 0.15, 0.55, 0.2 }" },
    { "0.6.1 marque : symbole sur la note (ancre au centre)", "client/KnoxVisitor/KV_SiteClient.lua", "    s:setAnchor(0.5, 1.0)\n", "    s:setAnchor(0.5, 0.5)\n" },
    { "0.6.1 marque : note 14 cases sous le site", "client/KnoxVisitor/KV_SiteClient.lua", "styleNote(api:addUntranslatedText(Site.MAP_NOTE, \"text-note\", x, y))", "styleNote(api:addUntranslatedText(Site.MAP_NOTE, \"text-note\", x, y + 14))" },
    { "0.6.1 cercle : pas posé à l'ouverture de la carte", "client/KnoxVisitor/KV_SiteClient.lua", "        ringOnOpen()\n", "" },
    { "0.6.1 cercle : clignote", "client/KnoxVisitor/KV_SiteClient.lua", "mk:setBlink(false)", "mk:setBlink(true)" },
    { "0.6.1 cercle : en double à chaque ouverture", "client/KnoxVisitor/KV_SiteClient.lua", "        for _, mk in ipairs(ring.list) do markers:removeMarker(mk) end\n", "" },
    { "0.6.1 cercle : sans taille minimale", "client/KnoxVisitor/KV_SiteClient.lua", "        mk:setMinScreenRadius(Site.MAP_RING_MIN_PX)\n", "" },
    { "0.6.1 cercle : décalé sous une note d'avant", "client/KnoxVisitor/KV_SiteClient.lua", "            if s:isApplyZoom() then dy = Site.MAP_OLD_NOTE_DY end\n", "" },
    { "0.6.1 marques d'avant : pas refaites au début de la partie", "client/KnoxVisitor/KV_SiteClient.lua", "    local okUp, err = pcall(Site.upgradeMarks)\n", "    local okUp, err = true, nil\n" },
    { "0.6.1 marques d'avant : pas refaites à l'ouverture de la carte", "client/KnoxVisitor/KV_SiteClient.lua", "    Site.upgradeMarks(api)\n    local c = Site.MAP_RED", "    local c = Site.MAP_RED" },
    { "0.6.1 marques d'avant : note recolorée par le joueur refaite", "client/KnoxVisitor/KV_SiteClient.lua", "        if note:isApplyZoom() and isOldGreen(note) and canRedo(note) then", "        if note:isApplyZoom() and canRedo(note) then" },
    { "0.6.1 marques d'avant : symbole recoloré par le joueur refait", "client/KnoxVisitor/KV_SiteClient.lua", " and s:isApplyZoom() and isOldGreen(s)\n", " and s:isApplyZoom()\n" },
    { "0.6.1 marques d'avant : autre symbole du joueur au site refait", "client/KnoxVisitor/KV_SiteClient.lua", "s:getSymbolID() == Site.MAP_SYMBOL and ", "" },
    { "0.6.1 marques d'avant : symbole loin du site refait", "client/KnoxVisitor/KV_SiteClient.lua", "\n                and math.abs(s:getWorldX() - m.x) < 3 and math.abs(s:getWorldY() - m.y) < 3 and canRedo(s) then", " and canRedo(s) then" },
    { "0.6.1 marques d'avant : note pas remontée au site", "client/KnoxVisitor/KV_SiteClient.lua", "            note:setPosition(m.x, m.y)\n", "" },
    { "0.6.1 multijoueur : marque partagée d'un autre refaite", "client/KnoxVisitor/KV_SiteClient.lua", "    return not (isClient() and s:isShared() and not s:canClientModify())", "    return true" },
    { "0.6.1 multijoueur : marque partagée pas envoyée", "client/KnoxVisitor/KV_SiteClient.lua", "    if isClient() and s:isShared() then api:sendModifySymbol(s) end", "" },
    { "0.6.1 multijoueur : marque à lui seul envoyée au serveur", "client/KnoxVisitor/KV_SiteClient.lua", "    if isClient() and s:isShared() then api:sendModifySymbol(s) end", "    if isClient() then api:sendModifySymbol(s) end" },
    { "objets du site sans marque", "server/KnoxVisitor/KV_SiteServer.lua", "    obj:getModData().KV_site = true      -- reconnu", "    -- reconnu" },
    { "2e arme après un arrêt brutal (portée)", "server/KnoxVisitor/KV_SiteServer.lua", "if inv and ownedBy(inv:getAllTypeRecurse(fullType), key) then return true end", "" },
    { "2e arme après un arrêt brutal (restée dans la caisse)", "server/KnoxVisitor/KV_SiteServer.lua", "if container and ownedBy(container:getAllTypeRecurse(fullType), key) then return true end", "" },
    { "l'arme d'un autre compte compte", "server/KnoxVisitor/KV_SiteServer.lua", "it:getModData().KV_owner == key then return true end", "true then return true end" },
    { "arme sans nom de compte", "server/KnoxVisitor/KV_SiteServer.lua", "    item:getModData().KV_owner = key\n", "" },
    { "endroit envoyé sans le rapport", "server/KnoxVisitor/KV_SiteServer.lua", "if inv and inv:containsTypeRecurse(S.REPORT) then", "if true then" },
    { "caisse K-7 : une seule case possible", "server/KnoxVisitor/KV_SiteServer.lua", "        for _, sq in ipairs(squares) do\n            if k7SquareFree(sq) then", "        for _, sq in ipairs({ squares[1] }) do\n            if k7SquareFree(sq) then" },
    { "plantes du joueur rasées", "server/KnoxVisitor/KV_SiteServer.lua", "\"vegetation_foliage\", \"vegetation_groundcover\", \"vegetation_trees\"", "\"vegetation_\"" },
    { "site commencé oublié quand l'option est coupée", "server/KnoxVisitor/KV_SiteServer.lua", "    if not d.started then\n        if not Site.enabled() then return nil end", "    if true then\n        if not Site.enabled() then return nil end" },
    { "pas de site : rien n'est dit (solo)", "shared/KnoxVisitor/KV_Site.lua", "if Site.sayNoSite then Site.sayNoSite(player) end", "" },
    { "pas de site : pas de réponse (multijoueur)", "server/KnoxVisitor/KV_SiteServer.lua", "sendServerCommand(player, Site.MODULE, \"siteNone\", { onlineID = player:getOnlineID() })", "" },
    { "une case construite deux fois", "server/KnoxVisitor/KV_SiteServer.lua", "    if sq:hasModData() and sq:getModData().KV_sq then\n        local old", "    if false then\n        local old" },
    { "case construite sans marque", "server/KnoxVisitor/KV_SiteServer.lua", "    md.KV_sq = 1\n", "" },
    { "chargement des cases ignoré (balayage seulement)", "server/KnoxVisitor/KV_SiteServer.lua", "Events.LoadGridsquare.Add(S.onLoadGridsquare)", "" },
    { "site déjà construit pas reconnu après un arrêt brutal", "server/KnoxVisitor/KV_SiteServer.lua", "        if not d.started then S.markStarted(d, true, sq) else S.trustSquare(d, sq) end\n", "" },
    { "emprise nettoyée en partie seulement (l'arbre de la 0.3.0)", "shared/KnoxVisitor/KV_SitePlan.lua", "    for u = -half, half do", "    for u = -10, 10 do" },
    { "sols du plan une case sur deux (damier)", "shared/KnoxVisitor/KV_SitePlan.lua", "            for i = 1, #list - 1, 2 do\n                local x, y = world(list[i], list[i + 1])", "            for i = 1, #list - 1, 4 do\n                local x, y = world(list[i], list[i + 1])" },
    { "piste trouée", "shared/KnoxVisitor/KV_SitePlan.lua", "        for s = 0, steps do", "        for s = 0, steps, 2 do" },
    { "la route existante change de sol", "server/KnoxVisitor/KV_SiteServer.lua", "if not name or string.sub(name, 1, 18) ~= \"blends_natural_01_\" then return false end", "if not name then return false end" },
    { "sol jamais changé (brûlé posé par-dessus)", "server/KnoxVisitor/KV_SiteServer.lua", "        floor:setSprite(s)\n", "" },
    { "herbe rase laissée sur la terre", "server/KnoxVisitor/KV_SiteServer.lua", "if startsWithAny(name, SOFT) then return changingFloor and \"remove\" or \"keep\" end", "if startsWithAny(name, SOFT) then return \"keep\" end" },
    { "érosion pas coupée", "server/KnoxVisitor/KV_SiteServer.lua", "    sq:disableErosion()\n    table.insert", "    table.insert" },
    { "érosion pas coupée chez les joueurs (serveur)", "server/KnoxVisitor/KV_SiteServer.lua", "sendServerCommand(Site.MODULE, \"erosionOff\", { z = 0, list = S.erosionBatch })", "" },
    { "érosion pas coupée chez les joueurs (joueur)", "client/KnoxVisitor/KV_SiteClient.lua", "            sq:disableErosion()\n", "" },
    { "sol changé sans prévenir les joueurs", "server/KnoxVisitor/KV_SiteServer.lua", "    floor:transmitUpdatedSpriteToClients()\n", "" },
    { "camion reposé après un arrêt brutal", "server/KnoxVisitor/KV_SiteServer.lua", "            if sq:getVehicleContainer() then\n                log(\"vehicle \"", "            if false then\n                log(\"vehicle \"" },
    { "unité posée avant que ses cases soient chargées", "server/KnoxVisitor/KV_SiteServer.lua", "elseif S.unitReady(p, unit) and not waiting(unit) then", "elseif not waiting(unit) then" },
    { "0.7.2 convoi emmené reposé après un arrêt brutal", "server/KnoxVisitor/KV_SiteServer.lua", "        if unitMark(squares, unit) then\n            log(\"convoy placed", "        if false then\n            log(\"convoy placed" },
    { "0.7.2 véhicule parti reposé après un arrêt brutal", "server/KnoxVisitor/KV_SiteServer.lua", "        if unitMark(squares, unit) then\n            log(\"vehicle \"", "        if false then\n            log(\"vehicle \"" },
    { "0.7.2 caisse K-7 enlevée reposée après un arrêt brutal", "server/KnoxVisitor/KV_SiteServer.lua", "        if at ~= nil then\n", "        if false then\n" },
    { "0.7.2 caisse K-7 : une marque d'à côté suffit", "server/KnoxVisitor/KV_SiteServer.lua", "        local _, at = unitMark(squares, unit)\n        if at ~= nil then\n", "        local any, at = unitMark(squares, unit)\n        at = at or (any and squares[1])\n        if at ~= nil then\n" },
    { "0.7.2 marques pas enregistrées tout de suite", "server/KnoxVisitor/KV_SiteServer.lua", "            sq:flagForHotSave()      --", "            --" },
    { "0.7.2 « déjà donné » pas noté sans passage", "server/KnoxVisitor/KV_SiteServer.lua", "        if crate then S.mergeGiven(d, nil, sq) end\n", "" },
    { "0.7.2 convoi bloqué : clos pour toujours", "server/KnoxVisitor/KV_SiteServer.lua", "                return convoyWaits(d, \"a vehicle is already there\")\n", "                return false\n" },
    { "0.7.2 convoi bloqué : posé sur le joueur", "server/KnoxVisitor/KV_SiteServer.lua", "            if S.playerWithin(sq:getX() + 0.5, sq:getY() + 0.5, waited and S.CONVOY_CLEAR or 1) then", "            if false then" },
    { "0.7.2 convoi bloqué : distance prise de l'avant du tracteur", "server/KnoxVisitor/KV_SiteServer.lua", "S.playerWithin(sq:getX() + 0.5, sq:getY() + 0.5, waited and S.CONVOY_CLEAR or 1)", "S.playerWithin(unit.fx, unit.fy, waited and S.CONVOY_CLEAR or 1)" },
    { "0.7.2 convoi bloqué : posé sur un mur du joueur", "server/KnoxVisitor/KV_SiteServer.lua", "            if not sq:isOutside() or not clearSquare(sq, false) then\n                return convoyWaits", "            if false then\n                return convoyWaits" },
    { "0.7.2 convoi : base respectée après une attente seulement", "server/KnoxVisitor/KV_SiteServer.lua", "            if not sq:isOutside() or not clearSquare(sq, false) then\n                return convoyWaits", "            if waited and not clearSquare(sq, false) then\n                return convoyWaits" },
    { "0.7.2 convoi : attente pas gardée avec le site", "server/KnoxVisitor/KV_SiteServer.lua", "    d.convoyWaited = true\n    if not S.convoyNoted", "    if not S.convoyNoted" },
    { "0.7.2 convoi : attente notée à chaque essai", "server/KnoxVisitor/KV_SiteServer.lua", "        S.convoyNoted[why] = true\n", "" },
    { "0.7.2 revenante : boîtes du chargement pas regardées", "server/KnoxVisitor/KV_SiteServer.lua", "        if instanceof(item, \"InventoryContainer\") and not onlyOurCargo", "        if false and not onlyOurCargo" },
    { "0.7.2 marque : un symbole du joueur pris pour elle", "client/KnoxVisitor/KV_SiteClient.lua", "s:isTexture() and s:getSymbolID() == Site.MAP_SYMBOL and math.abs(s:getWorldX() - x) < 3", "s:isTexture() and math.abs(s:getWorldX() - x) < 3" },
    { "0.7.2 marque : la couleur du joueur ne compte pas", "client/KnoxVisitor/KV_SiteClient.lua", " and (isOldGreen(s)\n                or (close(s:getRed(), c[1]) and close(s:getGreen(), c[2]) and close(s:getBlue(), c[3]))) then", " then" },
    { "0.7.2 convoi : 25 cases sans joueur dès le premier essai", "server/KnoxVisitor/KV_SiteServer.lua", "waited and S.CONVOY_CLEAR or 1)", "S.CONVOY_CLEAR)" },
    { "0.7.2 objet au sol pris pour un mur", "server/KnoxVisitor/KV_SiteServer.lua", "        if instanceof(obj, class) then return \"keep\" end\n", "" },
    { "0.7.2 épave derrière la voiture laissée", "server/KnoxVisitor/KV_SiteServer.lua", "            for _, sq in ipairs(squares) do S.clearWreck(sq) end\n", "" },
    { "0.7.2 épave du joueur au pied des rampes enlevée", "server/KnoxVisitor/KV_SiteServer.lua", "    if not keepWrecks then S.clearRampFoot(L.trailer, L.h, z) end\n    local tractor", "    S.clearRampFoot(L.trailer, L.h, z)\n    local tractor" },
    { "0.7.2 remorque revenante gardée pour notre chargement", "server/KnoxVisitor/KV_SiteServer.lua", "part:getId() == S.CONVOY.cargoPart and onlyOurCargo(cont)", "false" },
    { "0.7.2 remorque revenante retirée avec les affaires d'un joueur", "server/KnoxVisitor/KV_SiteServer.lua", "        if (left[t] or 0) < 1 then return false end\n", "" },
    { "0.7.2 convoi bloqué : épave du joueur enlevée", "server/KnoxVisitor/KV_SiteServer.lua", "        if not waited then\n            for _, op", "        if true then\n            for _, op" },
    { "0.7.2 convoi en attente : oubliée au rechargement", "server/KnoxVisitor/KV_SiteServer.lua", "local waited = d.convoyWaited\n", "local waited = S.unitWait[unit.id]\n" },
    { "0.7.2 convoi d'avant le plantage pris pour une voiture", "server/KnoxVisitor/KV_SiteServer.lua", "                log(\"convoy already there, kept from before a crash\")\n                return false\n", "                return \"retry\"\n" },
    { "0.7.2 véhicules de travers", "server/KnoxVisitor/KV_SiteServer.lua", "            if S.HEADINGS[unit.dir] then v:setAngles", "            if unit.rb then v:setAngles" },
    { "0.7.2 véhicules à côté de leur bande", "shared/KnoxVisitor/KV_SitePlan.lua", "x = cx + dx + math.floor(w / 2), y = cy + dy + math.floor(h / 2), z = 0", "x = cx + dx + math.floor((w - 1) / 2), y = cy + dy + math.floor((h - 1) / 2), z = 0" },
    { "0.7.2 tracteur sans butin", "server/KnoxVisitor/KV_VehicleLoot.lua", "{ Normal = VehicleDistributions.ArmyHeavy }", "nil" },
    { "0.7.2 véhicules sans butin", "server/KnoxVisitor/KV_VehicleLoot.lua", "        if tables[ours] == nil then tables[ours] = tables[theirs] end\n", "" },
    { "0.7.2 caisse K-7 enlevée : place perdue", "server/KnoxVisitor/KV_SiteServer.lua", "            d.k7 = { x = at:getX(), y = at:getY(), z = at:getZ() }\n            log(\"K-7 crate placed", "            log(\"K-7 crate placed" },
    { "0.7.2 site d'avant la 0.7.2 jamais marqué", "server/KnoxVisitor/KV_SiteServer.lua", "                S.markUnit(p, unit, d)\n            end\n        elseif", "            end\n        elseif" },
    { "0.7.2 une seule case marquée", "server/KnoxVisitor/KV_SiteServer.lua", "    for _, sq in ipairs(unitSquares(p, unit)) do\n        local crate = unit.kind", "    for i, sq in ipairs(unitSquares(p, unit)) do\n        if i > 1 then break end\n        local crate = unit.kind" },
    { "0.7.2 « déjà donné » pas gardé par la case", "server/KnoxVisitor/KV_SiteServer.lua", "    if mergeWith(d, sq) then sq:flagForHotSave() end\n    local changed = mergeWith(d, crate)\n", "    local changed = mergeWith(d, crate)\n" },
    { "0.7.2 objets donnés à un joueur mort", "server/KnoxVisitor/KV_SiteServer.lua", "if not p:isDead() and math.floor(p:getZ()) == d.k7.z then", "if math.floor(p:getZ()) == d.k7.z then" },
    { "0.7.2 revenants jamais retirés", "server/KnoxVisitor/KV_SiteServer.lua", "    if p then S.dropOrphans(p, d) end\n", "" },
    { "0.7.2 revenant : véhicule occupé retiré", "server/KnoxVisitor/KV_SiteServer.lua", "        if double and not occupied(v) then\n", "        if double then\n" },
    { "0.7.2 revenant : la pose pas notée", "server/KnoxVisitor/KV_SiteServer.lua", "    d.placed[unit.id] = keys\n", "" },
    { "0.7.2 revenant : la session oubliée", "server/KnoxVisitor/KV_SiteServer.lua", "    return S.placedNow[home.id] == true\n", "    return false\n" },
    { "0.7.2 revenant : le nôtre sans marque retiré", "server/KnoxVisitor/KV_SiteServer.lua", "    if key ~= nil then return key ~= v:getKeyId() end\n", "    if key ~= nil then return true end\n" },
    { "0.7.2 revenant : le nôtre reste sans marque", "server/KnoxVisitor/KV_SiteServer.lua", "            v:getModData().KV_site = true\n            table.insert(ours, v) ", "            table.insert(ours, v) " },
    { "0.7.2 revenant : cherché partout", "server/KnoxVisitor/KV_SiteServer.lua", "return math.abs(ox - x) <= S.ORPHAN_NEAR and math.abs(oy - y) <= S.ORPHAN_NEAR end", "return true end" },
    { "0.7.2 revenant : double collé pas reconnu", "server/KnoxVisitor/KV_SiteServer.lua", "                if o:getScriptName() == script and near(o:getX(), o:getY()) then double = true end\n", "" },
    { "0.7.2 revenant : garé à la base, retiré", "server/KnoxVisitor/KV_SiteServer.lua", "        if home and not double and not holdsItems(v) then", "        if not double and not holdsItems(v) then" },
    { "0.7.2 revenant : retiré avec les affaires d'un joueur", "server/KnoxVisitor/KV_SiteServer.lua", "        if home and not double and not holdsItems(v) then", "        if home and not double then" },
    { "0.7.2 revenants empilés : gardés tous les deux", "server/KnoxVisitor/KV_SiteServer.lua", "            table.insert(ours, v)                    -- un deux", "            -- un deux" },
    { "0.7.2 revenant : le nôtre retiré aussi", "server/KnoxVisitor/KV_SiteServer.lua", "table.insert(v:getModData().KV_site and ours or bare, v)", "table.insert(bare, v)" },
    { "0.7.2 joueur relevé en zombie rhabillé", "server/KnoxVisitor/KV_Dress.lua", " and not zb:isReanimatedPlayer() then", " then" },
    { "peu de soldats", "shared/KnoxVisitor/KV_SitePlan.lua", "P.SHARES = { army = 0.63,", "P.SHARES = { army = 0.10," },
    { "scientifiques civils revenus (0.4.0)", "shared/KnoxVisitor/KV_SitePlan.lua", "MadScientist = { cat = \"hazmat\", outfit = \"HazardSuit\"", "MadScientist = { cat = \"hazmat\", outfit = \"MadScientist\"" },
    { "plus de combinaisons (0.4.0)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.CAT_ORDER = { \"army\", \"hazmat\" }", "P.CAT_ORDER = { \"army\" }" },
    { "soldats du site de nouveau en KV_ArmyCombat (0.4.1 : tenue qui laissait en culotte)", "shared/KnoxVisitor/KV_SitePlan.lua", "ArmyCamoGreen = { cat = \"army\", outfit = \"ArmyCamoGreen\"", "ArmyCamoGreen = { cat = \"army\", outfit = \"KV_ArmyCombat\"" },
    { "zombies : la taille ignorée", "shared/KnoxVisitor/KV_Site.lua", "if n < 0 then return Site.DEFAULT_ZOMBIES[size or Site.size()] or 120 end", "if n < 0 then return 120 end" },
    { "zombies : plus de 300", "shared/KnoxVisitor/KV_Site.lua", "if n > Site.MAX_ZOMBIES then n = Site.MAX_ZOMBIES end", "" },
    { "option de taille ignorée", "shared/KnoxVisitor/KV_Site.lua", "return Site.SIZES[i] or \"L\"", "return \"L\"" },
    { "options pas figées une fois le site commencé", "server/KnoxVisitor/KV_SiteServer.lua", "    if d.started and d.size then return d.size, tonumber(d.zombies) or 0, tonumber(d.postZombies) or 0 end\n", "" },
    { "le site de Retro Ray Gun 0.3.0 recouvert", "server/KnoxVisitor/KV_SiteServer.lua", "if s.id ~= avoid then table.insert(list, s) end", "table.insert(list, s)" },
    { "soucoupe jamais posée", "server/KnoxVisitor/KV_SiteServer.lua", "if op.saucer and KV.Saucer and type(KV.Saucer.placeOne) == \"function\" then", "if false then" },
    { "soucoupe pas tournée avec le site", "shared/KnoxVisitor/KV_SitePlan.lua", "        local rot = P.SIDE_ANGLE[side]", "        local rot = 0" },
    { "groupes de la soucoupe imposés", "shared/KnoxVisitor/KV_SitePlan.lua", "local groups = options.saucerGroups or (post and P.CRATER_WITH_POST) or P.SAUCER_GROUPS", "local groups = P.SAUCER_GROUPS" },
    { "cratère sans B : la moitié A tournée avec le site (coupe de dos)", "shared/KnoxVisitor/KV_SitePlan.lua", "table.insert(op.saucer, { g, gx, gy, grot })", "table.insert(op.saucer, { g, gx, gy, rot })" },
    { "cratère sans B : empreinte de A tournée avec le site", "shared/KnoxVisitor/KV_SitePlan.lua", "local okF, fp = pcall(saucer.footprint, g, grot)", "local okF, fp = pcall(saucer.footprint, g, rot)" },
    { "lame jamais donnée", "server/KnoxVisitor/KV_SiteServer.lua", "{ id = \"blade\", type = \"KnoxVisitor.VisitorBlade\"", "{ id = \"blade\", type = \"KnoxVisitor.VisitorBladeX\"" },
    { "lame pas préparée", "server/KnoxVisitor/KV_SiteServer.lua", "if blade and type(blade.prepareNew) == \"function\" then blade.prepareNew(item, now) end", "" },
    { "butin en plus jamais appelé", "server/KnoxVisitor/KV_SiteServer.lua", "            S.extraLoot(c, def.info or {})\n", "" },
    { "butin en plus : une panne casse la caisse", "server/KnoxVisitor/KV_SiteServer.lua", "local ok, err = pcall(fn, container, info)", "local ok, err = true, fn(container, info)" },
    { "barbelés : bord mal tourné", "shared/KnoxVisitor/KV_SitePlan.lua", "return math.floor((RX + 1) / 2), math.floor(RY / 2), \"W\"", "return math.floor((RX + 1) / 2), math.floor(RY / 2), \"N\"" },
    { "tentes jamais couchées", "shared/KnoxVisitor/KV_SitePlan.lua", "            local we = w > h", "            local we = false" },
    { "camions pas tournés", "shared/KnoxVisitor/KV_SitePlan.lua", "dir = P.rotDir(side, o.facing)", "dir = o.facing" },
    { "pas de poste en L", "server/KnoxVisitor/KV_SiteServer.lua", "post = size == \"L\", postZombies", "post = false, postZombies" },
    { "poste jamais en miroir", "shared/KnoxVisitor/KV_SitePlan.lua", "P.POST_MIRROR = { A = true }", "P.POST_MIRROR = {}" },
    { "zombies du poste : option ignorée", "shared/KnoxVisitor/KV_Site.lua", "local n = math.floor(tonumber(sandbox(\"PostZombies\", Site.DEFAULT_POST_ZOMBIES)) or Site.DEFAULT_POST_ZOMBIES)", "local n = 60" },
    { "zombies du poste : plus de 100", "shared/KnoxVisitor/KV_Site.lua", "if n > Site.MAX_POST_ZOMBIES then n = Site.MAX_POST_ZOMBIES end", "" },
    { "soldats du poste de nouveau en KV_ArmyCombat (0.4.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "ArmyCamoGreen = \"ArmyCamoGreen\", ArmyServiceUniform", "ArmyCamoGreen = \"KV_ArmyCombat\", ArmyServiceUniform" },
    { "moitié B au cratère malgré le poste", "shared/KnoxVisitor/KV_SitePlan.lua", "(post and P.CRATER_WITH_POST)", "(false and P.CRATER_WITH_POST)" },
    { "convoi : véhicules du mod ignorés", "server/KnoxVisitor/KV_SiteServer.lua", "    if ok and v then return \"vehicles\" end\n", "" },
    { "convoi : accessoire ignoré", "server/KnoxVisitor/KV_SiteServer.lua", "    if S.propsReady() then return \"props\" end\n", "" },
    { "convoi reposé après un arrêt brutal", "server/KnoxVisitor/KV_SiteServer.lua", "        if hasMarked(squares, \"KV_site\") then\n            log(\"convoy already there\")\n            return false\n        end\n        if unitMark(squares, unit) then", "        if false then" },
    { "épaves : jamais enlevées", "server/KnoxVisitor/KV_SiteServer.lua", "function S.clearWreck(sq)\n    local v = sq:getVehicleContainer()", "function S.clearWreck(sq)\n    do return false end\n    local v = sq:getVehicleContainer()" },
    { "épave notée mais laissée", "server/KnoxVisitor/KV_SiteServer.lua", "        v:permanentlyRemove()\n", "" },
    { "véhicule intact enlevé comme une épave", "server/KnoxVisitor/KV_SiteServer.lua", "if name:find(\"Burnt\", 1, true) or name:find(\"Smashed\", 1, true) then", "if true then" },
    { "chargement envoyé objet par objet avant la remorque", "server/KnoxVisitor/KV_SiteServer.lua", "                if send then sendAddItemToContainer(cont, item) end\n", "                sendAddItemToContainer(cont, item)\n" },
    { "véhicule intact noté à chaque case", "server/KnoxVisitor/KV_SiteServer.lua", "    if not S.wayNoted[v] then\n", "    if true then\n" },
    { "place du convoi : épave pas enlevée avant la pose", "server/KnoxVisitor/KV_SiteServer.lua", "            for _, sq in ipairs(squares) do S.clearWreck(sq) end\n", "" },
    { "barrage : cap au hasard d'addVehicleDebug", "server/KnoxVisitor/KV_SiteServer.lua", "            if S.HEADINGS[unit.dir] then v:setAngles(0, S.HEADINGS[unit.dir][4], 0) end\n", "" },
    { "un Coeur par compte", "server/KnoxVisitor/KV_SiteServer.lua", "local key = relic.perWorld and \"world\" or accountKey(player)", "local key = accountKey(player)" },
    { "Coeur pas préparé", "server/KnoxVisitor/KV_SiteServer.lua", "if core and type(core.prepareNew) == \"function\" then core.prepareNew(item) end", "" },
    { "cellules de Ray Generator sous un autre nom", "server/KnoxVisitor/KV_SiteServer.lua", "{ types = { \"RayGenerator.RayCell\" }", "{ types = { \"RayGenerator.GeneratorCell\" }" },
    -- intégration 0.1.0
    { "cellules de Ray Saber sous le nom supposé", "server/KnoxVisitor/KV_SiteServer.lua", "{ types = { \"PlasmaSaber.SaberCell\" }", "{ types = { \"RaySaber.SaberCell\" }" },
    { "cellules de Retro Ray Gun sous un autre nom", "server/KnoxVisitor/KV_SiteServer.lua", "{ types = { \"RetroRayGun.EnergyCell\" }", "{ types = { \"RetroRayGun.RayCell\" }" },
    { "camion jamais posé", "server/KnoxVisitor/KV_SiteServer.lua", "if op.props and KV.Props and type(KV.Props.placeOne) == \"function\" then", "if false then" },
    { "camion : rotation oubliée à la pose", "server/KnoxVisitor/KV_SiteServer.lua", "pcall(KV.Props.placeOne, g[1], g[2], g[3], sq:getZ(), g[4],", "pcall(KV.Props.placeOne, g[1], g[2], g[3], sq:getZ(), 0," },
    { "camion : case centre = case du pare-chocs", "shared/KnoxVisitor/KV_SitePlan.lua", "local px, py = fx - fdx, fy - fdy", "local px, py = fx, fy" },
    { "camion : demi-case du pare-chocs oubliée", "shared/KnoxVisitor/KV_SitePlan.lua", "local frontV = math.floor(t.front[2] - d[2] * 0.5)", "local frontV = math.floor(t.front[2])" },
    { "camion : sens de marche pas tourné avec le site", "shared/KnoxVisitor/KV_SitePlan.lua", "local heading = P.rotDir(side, t.heading)", "local heading = t.heading" },
    { "camion : rotation par l'ancienne règle (avant à l'ouest)", "shared/KnoxVisitor/KV_SitePlan.lua", "local okR, rot = pcall(props.rotFor, t.prop, heading)", "local okR, rot = true, (P.HEADING_ANGLE[t.heading] + P.SIDE_ANGLE[side]) % 360" },
    { "camion : une case à deux morceaux appelée deux fois", "shared/KnoxVisitor/KV_SitePlan.lua", "                    if not op.props then                      -- une case peut porter deux morceaux : un seul appel\n                        reserve(x, y, \"convoy\")\n                        op.props = { { t.prop, px, py, rot } }", "                    if true then\n                        reserve(x, y, \"convoy\")\n                        op.props = op.props or {}\n                        table.insert(op.props, { t.prop, px, py, rot })" },
    { "cratère avec la moitié B", "shared/KnoxVisitor/KV_SitePlan.lua", "P.CRATER_WITH_POST = { \"A\", \"D\" }", "P.CRATER_WITH_POST = { \"A\", \"B\", \"D\" }" },
    { "générateur du poste sur la tuile de Ray Generator", "shared/KnoxVisitor/KV_SitePlan.lua", "generator = FACING4(\"appliances_misc_01_\", 4, 5, 6, 7)", "generator = FACING4(\"appliances_misc_01_\", 1, 1, 1, 1)" },
    { "props : morceaux pas envoyés aux joueurs", "server/KnoxVisitor/KV_Props.lua", "    obj:transmitCompleteItemToClients()\n", "" },
    { "props : modèle de sprite oublié", "server/KnoxVisitor/KV_Props.lua", "    obj:setSpriteModelName(E.spriteModelName(p.model, r))\n", "" },
    { "props : toute la liste posée sur une case", "server/KnoxVisitor/KV_Props.lua", "        if x + dx == sx and y + dy == sy then", "        if true then" },
    { "lame : vraie préparation sans charge", "shared/KnoxVisitor/KV_Blade.lua", "    md[B.KEY_CHARGE] = 1\n", "    md[B.KEY_CHARGE] = 0\n" },
    { "coeur : vraie préparation sans plein", "shared/KnoxVisitor/KV_VisitorCore.lua", "    md.fuel = Core.MAX_FUEL\n", "" },
    { "infobulle de la lame enveloppée à chaque chargement", "client/KnoxVisitor/KV_BladeClient.lua", "if not ISToolTipInv or ISToolTipInv.KV_bladeTooltip then return false end", "if not ISToolTipInv then return false end" },
    { "infobulle du rayon enveloppée à chaque chargement", "client/KnoxVisitor/KV_RayTooltip.lua", "if not ISToolTipInv or ISToolTipInv.KV_rayTooltip then return false end", "if not ISToolTipInv then return false end" },
    { "relais du rayon jamais effacé", "client/KnoxVisitor/KV_RayTooltip.lua", "        KV.tooltipRelay = before\n", "" },
    { "allumer / éteindre enveloppé à chaque chargement", "client/KnoxVisitor/KV_BladeClient.lua", "if not ISInventoryPaneContextMenu.KV_bladeActivate then", "if true then" },
    { "menu de debug sans -debug ni administrateur", "client/KnoxVisitor/KV_DebugMenu.lua", "if test or #DM.entries == 0 or not DM.canDebug() then return end", "if test or #DM.entries == 0 then return end" },
    { "menu de debug inscrit à chaque chargement", "client/KnoxVisitor/KV_DebugMenu.lua", "if not DM.installed then", "if true then" },
    { "sous-menu de debug en double au rechargement", "client/KnoxVisitor/KV_DebugMenu.lua", "        if DM.entries[i].name == name then table.remove(DM.entries, i) end\n", "" },
    { "le Coeur garde son propre menu de debug", "client/KnoxVisitor/KV_VisitorCoreClient.lua", "KV.DebugMenu.register(\"Visitor's Core\", 20,", "Events.OnFillWorldObjectContextMenu.Add(function(n, ctx, w, t) if not t then ctx:addOption(\"[KV debug] Visitor's Core\") end end); KV.DebugMenu.register(\"Visitor's Core\", 20," },
    { "caisse J-07 sans la note", "server/KnoxVisitor/KV_SiteServer.lua", "J07 = { { \"KnoxVisitor.ArmyMemo\", 1 }", "J07 = { { \"KnoxVisitor.ArmyMemoX\", 1 }" },
    { "caisse J-07 sans le cahier de l'opérateur (0.5.0)", "server/KnoxVisitor/KV_SiteServer.lua", "        if def.fill == \"J07\" then addLore(c, \"J07\") end", "" },
    { "cahier de l'opérateur dans la caisse K-7 au lieu de la J-07", "shared/KnoxVisitor/KV_Lore.lua", "{ type = \"KnoxVisitor.RadioLog\", where = \"J07\" }", "{ type = \"KnoxVisitor.RadioLog\", where = \"k7\" }" },
    { "baraque sans murs", "shared/KnoxVisitor/KV_SitePlan.lua", "if o.kind == \"hut\" or o.kind == \"hut_burnt\" then", "if false then" },
    { "I : piste d'origine (traverse le poste)", "shared/KnoxVisitor/KV_SiteRoutes.lua", "{ 7661, 10803 }, { 7648, 10816 }", "{ 7679, 10803 }, { 7648, 10834 }" },
    -- revue de code 0.1.0 (I-1 à M-7)
    { "endroit tiré au hasard, pas calculé depuis le monde (revue I-1)", "server/KnoxVisitor/KV_SiteServer.lua", "index = KV.hash(n, #list, 1993) % #list + 1", "index = ZombRand(#list) + 1" },
    { "graine du monde ignorée", "server/KnoxVisitor/KV_SiteServer.lua", "    if ok and n then return n, \"seed\" end\n", "" },
    { "nom de la sauvegarde ignoré", "server/KnoxVisitor/KV_SiteServer.lua", "    if ok2 and h then return h, \"save\" end\n", "" },
    { "caisse K-7 pas lue avant de donner (revue I-2)", "server/KnoxVisitor/KV_SiteServer.lua", "    S.mergeGiven(d, crate, sq)\n    local given = d[relic.list]", "    local given = d[relic.list]" },
    { "note de la caisse K-7 pas reprise dans le ModData global", "server/KnoxVisitor/KV_SiteServer.lua", "            if v and not g[k] then g[k] = true end", "" },
    { "rien noté dans la caisse K-7", "server/KnoxVisitor/KV_SiteServer.lua", "            if v and not b[k] then b[k] = true; changed = true end", "" },
    { "note de la caisse pas renvoyée aux joueurs ni enregistrée tout de suite", "server/KnoxVisitor/KV_SiteServer.lua", "if changed then crate:transmitModData() end", "" },
    { "multijoueur : Rayon et Lame dans la caisse commune (revue I-3)", "server/KnoxVisitor/KV_SiteServer.lua", "if isServer() and not relic.perWorld then", "if false then" },
    { "multijoueur : le Coeur aussi dans l'inventaire", "server/KnoxVisitor/KV_SiteServer.lua", "if isServer() and not relic.perWorld then", "if isServer() then" },
    { "multijoueur : inventaire pas envoyé au joueur", "server/KnoxVisitor/KV_SiteServer.lua", "        sendAddItemToContainer(inv, item)\n", "" },
    { "multijoueur : pas de message", "server/KnoxVisitor/KV_SiteServer.lua", "        sendServerCommand(player, Site.MODULE, \"relicFound\", { onlineID = player:getOnlineID(), relic = relic.id })\n", "" },
    { "multijoueur : message envoyé à tous", "server/KnoxVisitor/KV_SiteServer.lua", "sendServerCommand(player, Site.MODULE, \"relicFound\"", "sendServerCommand(Site.MODULE, \"relicFound\"" },
    { "multijoueur : message jamais affiché", "client/KnoxVisitor/KV_SiteClient.lua", "    HaloTextHelper.addGoodText(player, getText(key))\n", "" },
    { "file vidée par table.remove(file, 1) (revue M-3)", "server/KnoxVisitor/KV_SiteServer.lua", "        local k = S.queue[S.qhead]\n        S.queue[S.qhead] = nil\n        S.qhead = S.qhead + 1\n", "        local k = table.remove(S.queue, 1)\n        S.qtail = S.qtail - 1\n" },
    { "tente médicale vide (revue M-4)", "server/KnoxVisitor/KV_SiteServer.lua", "    tent_medical = { ", "    tent_medicalX = { " },
    { "debug : le -debug du serveur suffit pour le Coeur (revue M-5)", "server/KnoxVisitor/KV_VisitorCoreServer.lua", "local function debugAllowed(player)\n    if isServer() then", "local function debugAllowed(player)\n    if getDebug() then return true end\n    if isServer() then" },
    { "debug : le -debug du serveur suffit pour la soucoupe", "server/KnoxVisitor/KV_Saucer.lua", "local function debugAllowed(player)\n    if isServer() then", "local function debugAllowed(player)\n    if getDebug() then return true end\n    if isServer() then" },
    { "camion du poste sur la piste, comme avant la revue (M-6)", "shared/KnoxVisitor/KV_SitePost.lua", "front = { -5.50, 50.00 }", "front = { -1.50, 50.00 }" },
    { "camion du poste à l'est, sur le grillage et le portail", "shared/KnoxVisitor/KV_SitePost.lua", "front = { -5.50, 50.00 }", "front = { 2.50, 50.00 }" },
    { "contrôle de l'entrée pas en miroir avec le poste", "shared/KnoxVisitor/KV_SitePlan.lua", "if postMirror and o.v > half then", "if false then" },
    { "moitié B au sol sur la piste (repli ; 0.6.0 : la place du convoi est à 4 cases de la piste, la mutation la remet au milieu)", "shared/KnoxVisitor/KV_SitePlan.lua", "                tx, ty = world(t.u + (t.away or 0), t.v)\n", "                tx, ty = world(0, t.v)\n" },
    { "caisse K-7 bloquée : une ligne au journal à chaque essai (0.7.3)", "server/KnoxVisitor/KV_SiteServer.lua", "    S.unitNoted[key] = true\n", "" },
    { "jour en temps réel : rien entre deux minutes de jeu (0.7.3)", "shared/KnoxVisitor/KV_Core.lua", "if now - last >= KV.MINUTE_MS then run() end", "" },
    { "jour en temps réel : site encore à la minute de jeu", "server/KnoxVisitor/KV_SiteServer.lua", "KV.everyMinute(S.everyMinute)", "Events.EveryOneMinute.Add(S.everyMinute)" },
    { "rythme : la minute de jeu ne compte pas (deux passages)", "shared/KnoxVisitor/KV_Core.lua", "        last = getTimestampMs()\n        fn()", "        fn()" },
    { "rythme : horloge reculée", "shared/KnoxVisitor/KV_Core.lua", "if last == nil or now < last then last = now end", "if last == nil then last = now end" },
    { "caisse K-7 jamais réessayée (revue M-7)", "server/KnoxVisitor/KV_SiteServer.lua", "                d.units[unit.id] = nil                   -- pas posée", "                -- pas posée" },
    { "caisse K-7 réessayée à chaque minute", "server/KnoxVisitor/KV_SiteServer.lua", "S.unitWait[unit.id] = S.RETRY_MINUTES - 1", "S.unitWait[unit.id] = 0" },
    { "case de la K-7 bloquée à la construction jamais revue", "server/KnoxVisitor/KV_SiteServer.lua", "    if md.KV_sq == 2 then\n        if sq:getFloor()", "    if md.KV_sq == 2 then\n        if true or sq:getFloor()" },
    -- 0.2.0 : le convoi qui roule (S.placeConvoy, KV_SitePlan, menu de debug « Convoy »)
    { "convoi : lacet au hasard gardé (pas de setAngles)", "server/KnoxVisitor/KV_SiteServer.lua", "    v:setAngles(0, h[4], 0)", "    -- v:setAngles(0, h[4], 0)" },
    { "convoi : pas attelé", "server/KnoxVisitor/KV_SiteServer.lua", "    local ok, err = pcall(function() tractor:addPointConstraint(nil, trailer, a, a) end)", "    local ok, err = true, nil" },
    { "convoi : attelé à l'envers (la remorque tire)", "server/KnoxVisitor/KV_SiteServer.lua", "tractor:addPointConstraint(nil, trailer, a, a)", "trailer:addPointConstraint(nil, tractor, a, a)" },
    { "convoi : attelé par un joueur", "server/KnoxVisitor/KV_SiteServer.lua", "tractor:addPointConstraint(nil, trailer, a, a)", "tractor:addPointConstraint(tractor, trailer, a, a)" },
    { "convoi : attelé malgré le refus du jeu", "server/KnoxVisitor/KV_SiteServer.lua", "    if not okCan or not can then\n", "    if false then\n" },
    { "convoi : 8 cases entre les origines", "server/KnoxVisitor/KV_SiteServer.lua", "    gap = 9,", "    gap = 8," },
    { "convoi : réservoir plein", "server/KnoxVisitor/KV_SiteServer.lua", "    fuel = { 10, 25 },", "    fuel = { 100, 100 }," },
    { "convoi : batterie pas réglée", "server/KnoxVisitor/KV_SiteServer.lua", "            battery:getInventoryItem():setUsedDelta(between(C.battery) / 100)\n", "" },
    { "convoi : portes verrouillées", "server/KnoxVisitor/KV_SiteServer.lua", "                door:setLocked(false)", "                door:setLocked(true)" },
    { "convoi : portes laissées comme à la création", "server/KnoxVisitor/KV_SiteServer.lua", "                door:setLocked(false)\n", "" },
    { "convoi : alarme laissée", "server/KnoxVisitor/KV_SiteServer.lua", "        v:setAlarmed(false)\n", "" },
    { "convoi : pièces neuves", "server/KnoxVisitor/KV_SiteServer.lua", "            part:setCondition(between(C.condition))\n", "" },
    { "convoi : état des pièces pas envoyé", "server/KnoxVisitor/KV_SiteServer.lua", "            v:transmitPartCondition(part)\n", "" },
    { "convoi : camion statique en plus des véhicules", "server/KnoxVisitor/KV_SiteServer.lua", "        if res == \"failed\" and S.propsReady()", "        if res ~= \"none\" and S.propsReady()" },
    { "convoi : pas de repli si la remorque ne peut pas être posée", "server/KnoxVisitor/KV_SiteServer.lua", "        if res == \"failed\" and S.propsReady()", "        if false and S.propsReady()" },
    { "convoi : place non valide pas vue", "server/KnoxVisitor/KV_SiteServer.lua", "    if v:getId() < 0 or v:getSquare() == nil then\n", "    if v:getSquare() == nil then\n" },
    { "convoi : monde de la 0.1.0 passé aux véhicules", "server/KnoxVisitor/KV_SiteServer.lua", "    local frozen = d.convoy or \"props\"", "    local frozen = d.convoy or \"vehicles\"" },
    { "convoi : mode pas figé au début du site", "server/KnoxVisitor/KV_SiteServer.lua", "    d.convoy = S.convoyMode()            -- 0.2.0", "    -- d.convoy = S.convoyMode()            -- 0.2.0" },
    { "convoi : angle du sud faux", "server/KnoxVisitor/KV_SiteServer.lua", "S = { 0, 1, \"S\", 0 }", "S = { 0, 1, \"S\", 180 }" },
    { "convoi : avant du tracteur au-delà du pare-chocs", "server/KnoxVisitor/KV_SiteServer.lua", "    local back = math.ceil(S.CONVOY.front)", "    local back = math.floor(S.CONVOY.front)" },
    { "convoi : ModData KV_site oublié", "server/KnoxVisitor/KV_SiteServer.lua", "    v:getModData().KV_site = true          -- même tick", "    -- v:getModData().KV_site = true          -- même tick" },
    { "convoi : voie décentrée (plan)", "shared/KnoxVisitor/KV_SitePlan.lua", "pu, pv = t.u - 1 + t.width / 2,", "pu, pv = t.u + t.width / 2," },
    { "convoi : sens de marche du plan, pas du monde", "shared/KnoxVisitor/KV_SitePlan.lua", "heading = heading, pfx = fx", "heading = t.heading, pfx = fx" },
    { "convoi : debug sans contrôle des droits", "server/KnoxVisitor/KV_SiteServer.lua", "    if player == nil or not debugAllowed(player) then", "    if player == nil then" },
    { "convoi : commande de debug pas reçue", "server/KnoxVisitor/KV_SiteServer.lua", "    if command == S.DEBUG_CONVOY then\n        S.onConvoyDebug(player, args)\n    elseif", "    if false then\n        S.onConvoyDebug(player, args)\n    elseif" },
    { "convoi : le menu de debug n'envoie rien", "client/KnoxVisitor/KV_ConvoyClient.lua", "    sendClientCommand(player, Client.MODULE, Client.COMMAND, args)\n", "" },
    { "convoi : réponse du debug jamais dite (multijoueur)", "client/KnoxVisitor/KV_ConvoyClient.lua", "player:Say(args.text)", "print(args.text)" },
    -- 0.1.2 : cratère « terre retournée », glissade, aire « plaques d'atterrissage », baraque « panneaux olive » et son toit
    { "cratère : bruit tiré au hasard (pas le même à chaque chargement)", "shared/KnoxVisitor/KV_SitePlan.lua", "local D = d + (craterNoise(a, b, 31) - 0.5) * st.edgeNoise", "local D = d + (ZombRand(1000) / 1000 - 0.5) * st.edgeNoise" },
    { "cratère : forme dans le repère du monde (ne tourne pas avec le site)", "shared/KnoxVisitor/KV_SitePlan.lua", "local a, b = u + 0.5, v + 0.5", "local a, b = P.rot(B.side, u, v)" },
    { "cratère : cases isolées pas nettoyées (losanges)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.CRATER_PASSES = 2", "P.CRATER_PASSES = 0" },
    { "cratère : brûlé tourné vers la terre (dents noires de la 0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "elseif any and k == 3 then", "elseif any and k >= 2 then" },
    { "cratère : brûlé plein de la 0.1.1 (quatre moitiés)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.BURNT_FULL = { \"floors_burnt_01_25\", \"floors_burnt_01_24\" }", "P.BURNT_FULL = { \"floors_burnt_01_24\", \"floors_burnt_01_25\", \"floors_burnt_01_26\", \"floors_burnt_01_27\" }" },
    { "cratère : la même taille en S, M et L", "shared/KnoxVisitor/KV_SitePlan.lua", "local cr = B.layout.crater", "local cr = Site.LAYOUTS.L.crater" },
    { "cratère : pas de mottes d'argile sur l'herbe", "shared/KnoxVisitor/KV_SitePlan.lua", "            clayBlobs(sides, h2, f.overlays)                       -- mottes d'argile projetées sur l'herbe\n", "" },
    { "cratère : l'herbe d'origine ne mord plus sur l'argile ni la terre", "shared/KnoxVisitor/KV_SitePlan.lua", "            blendOffsets(sides, h4, f.grass)                       -- l'herbe d'origine mord sur l'argile, la terre\n", "" },
    { "cratère : bourrelet en terre (pas d'argile)", "shared/KnoxVisitor/KV_SitePlan.lua", "if m == 1 then f.base = P.CLAY[h1 % 4 + 1]", "if m == 1 then f.base = P.DIRT[h1 % 4 + 1]" },
    { "cratère : objets sur une case réservée (soucoupe, véhicules)", "shared/KnoxVisitor/KV_SitePlan.lua", "if c.decor and B.free(c.x, c.y) then", "if c.decor then" },
    { "cratère : objets jamais posés", "shared/KnoxVisitor/KV_SitePlan.lua", "    stepCraterDecor(B)   -- 6b\n", "" },
    { "cratère : la piste recouverte par le cratère", "shared/KnoxVisitor/KV_SitePlan.lua", "if kind == nil or kind == \"roadedge\" then\n            local f = craterSquare(B, c)", "if true then\n            local f = craterSquare(B, c)" },
    { "glissade : pas de brûlé du cratère (dalle de la 0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "if kind == \"skid\" then\n        -- glissade", "if false then\n        -- glissade" },
    { "glissade : voisines sans brûlé tourné vers elle", "shared/KnoxVisitor/KV_SitePlan.lua", "                    todo[nk] = \"fringe\"\n", "" },
    { "aire : gravier clair de la 0.1.1", "shared/KnoxVisitor/KV_SitePlan.lua", "    f.base = P.DIRT[h % 4 + 1]\n    if nGrass == 0 then table.insert(f.overlays, P.HELIPAD_GRATE) end", "    f.base = \"blends_street_01_48\"\n    if nGrass == 0 then table.insert(f.overlays, P.HELIPAD_GRATE) end" },
    { "aire : grille posée en sol (noir sous la maille)", "shared/KnoxVisitor/KV_SitePlan.lua", "if nGrass == 0 then table.insert(f.overlays, P.HELIPAD_GRATE) end", "if nGrass == 0 then f.base = P.HELIPAD_GRATE end" },
    { "aire : grille aussi sur l'anneau de terre", "shared/KnoxVisitor/KV_SitePlan.lua", "if nGrass == 0 then table.insert(f.overlays, P.HELIPAD_GRATE) end", "table.insert(f.overlays, P.HELIPAD_GRATE)" },
    { "aire : coins carrés (pas de moitiés d'herbe)", "shared/KnoxVisitor/KV_SitePlan.lua", "    for _, hf in ipairs(P.BLEND_HALF) do                             -- coins coupés en biais", "    for _, hf in ipairs({}) do                             -- coins coupés en biais" },
    { "aire : sans boue", "shared/KnoxVisitor/KV_SitePlan.lua", "        table.insert(f.overlays, P.MUD[h2 % #P.MUD + 1])            -- boue\n", "" },
    { "aire : carré net sans herbe au bord (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "\n        helipadFloor(f, x, y, h, grassSides, nGrass)", "\n        helipadFloor(f, x, y, h, {}, nGrass)" },
    { "baraque : parois blanches de remorque (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "wall_canvas = { N = { \"location_military_tent_01_1\" }", "wall_canvas = { N = { \"industry_trucks_01_5\" }" },
    { "baraque : pas de pilier au coin sud-est", "shared/KnoxVisitor/KV_SitePlan.lua", "            table.insert(op.objs, 1, { sprite = fam.se })\n", "" },
    { "baraque : pilier au coin sud-est du plan, pas du monde", "shared/KnoxVisitor/KV_SitePlan.lua", "local px, py = x0 + w, y0 + h", "local px, py = B.world(hut.u + hut.w, hut.v + hut.h)" },
    { "toit : jamais posé", "server/KnoxVisitor/KV_SiteServer.lua", "    if unit.kind == \"roof\" then\n        if unit.bld", "    if false then\n        if unit.bld" },
    { "toit : au niveau du sol (plan)", "shared/KnoxVisitor/KV_SitePlan.lua", "z = B.plan.z + 1", "z = B.plan.z" },
    { "toit : au niveau du sol (serveur)", "server/KnoxVisitor/KV_SiteServer.lua", "local z = unit.z or (p.z + 1)", "local z = p.z" },
    { "toit : une rangée de trop (sur le mur sud)", "shared/KnoxVisitor/KV_SitePlan.lua", "            for iy = 0, h - 1 do\n                for ix = 0, w - 1 do\n                    local k = B.key(x0 + ix, y0 + iy)", "            for iy = 0, h do\n                for ix = 0, w - 1 do\n                    local k = B.key(x0 + ix, y0 + iy)" },
    { "toit : pas envoyé aux joueurs", "server/KnoxVisitor/KV_SiteServer.lua", "                    roof:transmitCompleteItemToClients()\n", "" },
    { "toit : reposé après un arrêt brutal", "server/KnoxVisitor/KV_SiteServer.lua", "if md and md.KV_sq == 1 and not md.KV_roof then", "if md and md.KV_sq == 1 then" },
    { "toit : posé par-dessus le plancher d'un joueur", "server/KnoxVisitor/KV_SiteServer.lua", "if up and up:getFloor() == nil then", "if up then" },
    { "toit : case de l'étage jamais créée", "server/KnoxVisitor/KV_SiteServer.lua", "if up == nil and getWorld():isValidSquare(op.x, op.y, z) then up = cell:createNewGridSquare(op.x, op.y, z, true) end", "" },
    { "toit : posé avant que la baraque soit construite", "server/KnoxVisitor/KV_SiteServer.lua", "        elseif S.unitReady(p, unit) and not waiting(unit) then", "        elseif (unit.kind == \"roof\" or S.unitReady(p, unit)) and not waiting(unit) then" },
    { "toit : sans suie", "server/KnoxVisitor/KV_SiteServer.lua", "                        if s then roof:AttachExistingAnim(s, 0, 0, false, 0, false, 0.0) end\n", "" },
    { "toit : voisins pas recalculés", "server/KnoxVisitor/KV_SiteServer.lua", "                    up:RecalcAllWithNeighbours(true)\n", "" },
    { "herbe notée en côtés comme en 0.1.1 (le serveur plante)", "server/KnoxVisitor/KV_SiteServer.lua", "getSprite(\"blends_natural_01_\" .. (grassBase + off))", "getSprite(\"blends_natural_01_\" .. (grassBase + Plan.GRASS_BAND[off]))" },
    -- 0.1.2 : finition du camp (version B « Grillage de Louisville ») et demande du joueur (entrée ouverte, couloir libre)
    { "finition, demande du joueur : chicane sur la piste (étude B)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"heras\",-12,-12,\"N\"}", "{\"heras\",-12,-12,\"N\"}, {\"heras\",-1,16,\"N\"}, {\"heras\",0,16,\"N\"}" },
    { "finition, demande du joueur : porte de 3 cases (étude B)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"heras\",-12,-12,\"N\"}", "{\"heras\",-12,-12,\"N\"}, {\"heras\",-3,13,\"N\"}, {\"heras\",-2,13,\"N\"}, {\"heras\",2,13,\"N\"}, {\"heras\",3,13,\"N\"}" },
    { "finition, demande du joueur : porte décalée de l'axe de la piste", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"heras\",4,13,\"N\"},", "" },
    { "finition, demande du joueur : battant fermé sur la porte", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"heras\",-6,14,\"N\"}", "{\"heras\",-3,13,\"N\"}" },
    { "finition, demande du joueur : un fût dans le couloir", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{ kind = \"drum\", u = 4, v = 13,", "{ kind = \"drum\", u = 2, v = 13," },
    { "finition, demande du joueur : anneau du cratère ouvert sur 3 cases", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"wire\",-4,12,\"N\"}", "{\"wire\",-4,12,\"N\"}, {\"wire\",-3,12,\"N\"}, {\"wire\",-2,12,\"N\"}, {\"wire\",2,12,\"N\"}, {\"wire\",3,12,\"N\"}" },
    { "finition, demande du joueur : couloir sans ornières", "shared/KnoxVisitor/KV_SitePlan.lua", "    local cor = layout.corridor\n    if cor then\n", "    local cor = nil\n    if cor then\n" },
    { "finition, demande du joueur : ornières au bord droit", "shared/KnoxVisitor/KV_SitePlan.lua", "P.RUTS_EDGE = { 34, 10 }", "P.RUTS_EDGE = { 0, 0 }" },
    { "finition, demande du joueur : ornières tirées dans le repère du monde", "shared/KnoxVisitor/KV_SitePlan.lua", "hash(u, v, 71)", "hash(world(u, v), 71)" },
    { "finition, demande du joueur : abords de la porte pas nettoyés", "shared/KnoxVisitor/KV_SitePlan.lua", "                    at(world(u, v)).clear = true                -- abords nettoyés : la porte fait 7 cases\n", "" },
    { "finition C1 : barbelé sans poteau (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "postN = \"fencing_01_17\", postW = \"fencing_01_16\",", "" },
    { "finition C1 : poteau seul jamais posé", "shared/KnoxVisitor/KV_SitePlan.lua", "            if not busy then put(p.x, p.y, { sprite = f.post, edge = \"P\" }) end\n", "" },
    { "finition C1 : deux bords d'une case sans tuile de coin", "shared/KnoxVisitor/KV_SitePlan.lua", "if fN and e.N == e.W and fN.corner then", "if false then" },
    { "finition C1 : barbelé sans poteau toutes les 3 cases", "shared/KnoxVisitor/KV_SitePlan.lua", " or (e.x + e.y) % (f.every or 3) == 0)", ")" },
    { "finition C1 : coin du grillage oublié", "shared/KnoxVisitor/KV_SitePlan.lua", "corner = \"fencing_01_92\" },", "}," },
    { "finition C2 : cordon troué", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"heras\",-12,-12,\"N\"}", "{\"heras\",-12,-11,\"N\"}" },
    { "finition C3 : sacs en tas (tuile de coin sur un bord N)", "shared/KnoxVisitor/KV_SitePlan.lua", "sandbag = { N = { \"carpentry_02_13\" }", "sandbag = { N = { \"carpentry_02_15\" }" },
    { "finition C3 : sacs posés en objet tourné (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.FACED_FILL = { locker = \"locker\" }", "P.FACED.sandbag = FACING4(\"carpentry_02_\", 14, 15, 12, 13)\nP.FACED_FILL = { locker = \"locker\" }" },
    { "finition C4 : panneau tourné comme sur un bord N", "shared/KnoxVisitor/KV_SitePlan.lua", "warning = { N = { \"location_military_generic_01_21\" }, W = { \"location_military_generic_01_29\" } },", "warning = { N = { \"location_military_generic_01_21\" }, W = { \"location_military_generic_01_21\" } }," },
    { "finition C4 : panneau posé sans clôture", "shared/KnoxVisitor/KV_SitePlan.lua", "                if not (e and e[side2]) then ok = false end\n", "" },
    { "finition C4 : pancarte de 2 cases à l'envers selon la rotation", "shared/KnoxVisitor/KV_SitePlan.lua", "                table.sort(spots, function(a, b) return a.x + a.y < b.x + b.y end)\n", "" },
    { "finition C5 : projecteur sur le grillage du poste (0.1.1)", "shared/KnoxVisitor/KV_SitePost.lua", "{ kind = \"flood\", u = 25, v = 45,", "{ kind = \"flood\", u = 27, v = 46," },
    { "finition C6 : blocs de béton (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.HESCO = { \"fencing_01_96\", ", "P.HESCO = { \"street_decoration_01_28\", " },
    { "finition C7 : cônes dans le camp", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{ kind = \"cone_line\", u = -3, v = 16,", "{ kind = \"cone_line\", u = -3, v = 9," },
    { "finition C8 : cabine de WC ouverte", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"potty\",23,8,\"W\"}", "{\"sandbag\",23,8,\"W\"}" },
    { "finition C8 : radio par terre (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "            if o.onTable then\n", "            if false then\n" },
    { "finition C9 : pas de table pliante", "shared/KnoxVisitor/KV_SitePlan.lua", "elseif kind == \"ftable\" then", "elseif kind == \"ftableX\" then" },
    { "finition C10 : zombies contre les véhicules (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "                            table.insert(B.nearBig(op.x, op.y) and near or cand, op)\n", "                            table.insert(cand, op)\n" },
    { "finition C10 : zombies du poste contre le convoi", "shared/KnoxVisitor/KV_SitePlan.lua", "                    if op and op.clear and not op.reserved and not op.objs then\n                        table.insert(B.nearBig(op.x, op.y) and near or cand, op)", "                    if op and op.clear and not op.reserved and not op.objs then\n                        table.insert(cand, op)" },
    { "finition C10 : zones contre un véhicule sans zombie (pas de dernier recours)", "shared/KnoxVisitor/KV_SitePlan.lua", "                if #cand == 0 then cand = near end\n", "" },
    { "finition C11 : convoi dans les hautes herbes (0.1.1)", "shared/KnoxVisitor/KV_SitePost.lua", "clear = { { 4, 26, 29, 47 }, { -10, 26, 3, 49 } },", "clear = { { 4, 26, 29, 47 }, { -8, 26, 3, 49 } }," },
    { "finition C12 : barbelé sous la tente jaune (0.1.1)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"wire\",-8,12,\"N\"}", "{\"wire\",-8,12,\"N\"}, {\"wire\",-7,12,\"N\"}" },
    { "finition C12 : poteau seul sur une case occupée", "shared/KnoxVisitor/KV_SitePlan.lua", "if not o.edge and not o.sign and not o.decor then busy = true end", "" },
    { "finition C13 : caisses toutes vertes et neuves (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.CRATES[hash(x0, y0, 5) % #P.CRATES + 1]", "P.CRATES[1]" },
    { "finition C13 : fûts vert clair (0.1.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.BARRELS = { \"location_military_generic_01_6\", \"location_military_generic_01_14\", \"location_military_generic_01_15\" }", "P.BARRELS = { \"location_military_generic_01_6\" }" },
    { "finition C14 : désordre au milieu de rien", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{ kind = \"trash\", u = 8, v = -8,", "{ kind = \"trash\", u = 0, v = -9," },
    { "finition : serveur : panneaux et objets posés avant leur clôture", "server/KnoxVisitor/KV_SiteServer.lua", "local which = (def.edge and 1) or (def.sign and 3) or 2", "local which = 2" },
    -- 0.2.0 + 0.1.2 : le convoi qui roule et le camp « Grillage de Louisville » ensemble (cas « convoi et camp »)
    { "convoi et camp : C10 ne compte plus le convoi (zombies contre lui)", "shared/KnoxVisitor/KV_SitePlan.lua", "if r == \"vehicle\" or r == \"convoy\" or r == \"saucer\" then return true end", "if r == \"vehicle\" or r == \"saucer\" then return true end" },
    { "convoi et camp : place du convoi pas réservée en véhicules", "shared/KnoxVisitor/KV_SitePlan.lua", "                    reserve(x, y, \"convoy\")\n                    table.insert(laneKeys, k)", "                    if mode ~= \"vehicles\" then reserve(x, y, \"convoy\") end\n                    table.insert(laneKeys, k)" },
    { "convoi et camp : pare-chocs tourné autour du coin de la case (pas de son milieu)", "shared/KnoxVisitor/KV_SitePlan.lua", "    local x, y = P.rot(side, pu - 0.5, pv - 0.5)\n    return x + 0.5, y + 0.5", "    return P.rot(side, pu, pv)" },
    { "convoi et camp : convoi garé vers la porte (hors de sa place)", "shared/KnoxVisitor/KV_SitePlan.lua", "t.frontV + 0.5 + d[2] * 0.5", "t.frontV + 0.5 - d[2] * 13.5" },
    { "épave brûlée revenue à la place de l'ambulance (0.4.0)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{ kind = \"truck\", u = 4, v = 29, w = 2, h = 5, facing = \"N\", script = \"Base.KV_VanAmbulance\" },", "{ kind = \"truck\", u = 4, v = 29, w = 2, h = 5, facing = \"N\", script = \"Base.PickUpVanBurnt\" }," },
    { "santé : 1,0 au lieu de celle du jeu (0.7.1)", "server/KnoxVisitor/KV_Dress.lua", "D.gameHealth())", "1.0)" },
    { "santé : forme courte de addZombiesInOutfit (0.7.1)", "server/KnoxVisitor/KV_Dress.lua", "female and 100 or 0,\n        false, false, false, false, false, false, D.gameHealth())", "female and 100 or 0)" },
    { "santé : Résistance pas lue (0.7.1)", "server/KnoxVisitor/KV_Dress.lua", "return opt and opt:getValue() or 2", "return 2" },
    { "balayage : nu malgré le nom de tenue pas vu (0.4.0)", "server/KnoxVisitor/KV_Dress.lua", "    return ok and v == true\n", "    return false\n" },
    { "balayage : zombie de la région laissé nu (0.4.0)", "server/KnoxVisitor/KV_Dress.lua", "zb:dressInPersistentOutfit(pick)", "local _ = 0" },
    { "balayage : hors du site aussi (0.4.0)", "server/KnoxVisitor/KV_Dress.lua", "if x >= x0 and x < x1 and y >= y0 and y < y1 and not zb:isDead()", "if not zb:isDead()" },
    { "template entier après les boîtes du tracteur (0.4.0 : les efface)", "media/scripts/KnoxVisitor/KV_Convoy.txt", "        useChassisPhysicsCollision = false,\n        physics box\n        {\n            /* châssis, réservoir", "        useChassisPhysicsCollision = false,\n        template = Radio,\n        physics box\n        {\n            /* châssis, réservoir" },
    { "habillage : pas de nouveau tirage pour une graine qui laisse nu (0.4.0)", "server/KnoxVisitor/KV_Dress.lua", "D.RESEED = 8\n", "D.RESEED = 0\n" },
    { "habillage : pièce obligatoire pas regardée (pilote en débardeur, 0.4.0)", "server/KnoxVisitor/KV_Dress.lua", "    return sig ~= nil and not D.hasItem(zb, sig)\n", "    return false\n" },
    { "debug : tracteur seul ignoré (0.4.0)", "server/KnoxVisitor/KV_SiteServer.lua", "local only = (args.only == \"tractor\" or args.only == \"trailer\") and args.only or nil", "local only = nil" },
    { "convoi et camp : cône sur la place du convoi (retiré en silence)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{ kind = \"cone_line\", u = 3, v = 27,", "{ kind = \"cone_line\", u = -5, v = 30," },
    { "convoi et camp : grillage sur la place du convoi (retiré en silence)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "{\"heras\",-5,26,\"N\"}", "{\"heras\",-5,26,\"N\"}, {\"heras\",-4,30,\"W\"}" },
    { "convoi et camp : gabion du barrage sur la place du convoi (retiré en silence)", "shared/KnoxVisitor/KV_SitePost.lua", "{ kind = \"hesco\", u = 2, v = 46,", "{ kind = \"hesco\", u = -3, v = 44," },
    { "convoi et camp : zone LA CHARGE collée à la place du convoi (0.1.2 : zombies contre la remorque)", "shared/KnoxVisitor/KV_SitePost.lua", "{ \"HazardSuit\", -10, 31, -1, 41, 3, \"LA CHARGE\" },", "{ \"HazardSuit\", -8, 31, -3, 41, 3, \"LA CHARGE\" }," },
    { "convoi et camp : zombies du poste sur la place du convoi (comptée comme libre)", "shared/KnoxVisitor/KV_SitePlan.lua", "                    local op = squares[key(cx + dx + ix, cy + dy + iy)]\n                    if op and op.clear and not op.reserved and not op.objs then\n                        table.insert(B.nearBig(op.x, op.y) and near or cand, op)", "                    local op = squares[key(cx + dx + ix, cy + dy + iy)]\n                    if op and op.clear and (op.reserved == \"convoy\" or not op.reserved) and not op.objs then\n                        table.insert((op.reserved ~= \"convoy\" and B.nearBig(op.x, op.y)) and near or cand, op)" },
    -- 0.1.3 : la guérite et le mirador (version A « Barrage de Louisville »)
    { "bâtiments : escalier incomplet (marche du milieu de la 2e volée)", "shared/KnoxVisitor/KV_SiteBuildings.lua", "add(t, 2, 0, 1, \"S\", \"fixtures_stairs_01_4\"); ", "" },
    { "bâtiments : palier de la 1re volée sans sol", "shared/KnoxVisitor/KV_SiteBuildings.lua", "add(t, 0, 0, 1, \"F\", \"industry_01_38\"); ", "" },
    { "bâtiments : la guérite dans le couloir (S)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "guard = { u = 4, v = 9,", "guard = { u = 1, v = 9," },
    { "bâtiments : le mirador dans la porte (L)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "tower = { u = 13, v = 5 }", "tower = { u = -3, v = 18 }" },
    { "bâtiments : un mirador en S", "shared/KnoxVisitor/KV_SiteLayouts.lua", "buildings = { guard = { u = 4, v = 9, w = 3, h = 2, door = \"W\" } },", "buildings = { guard = { u = 4, v = 9, w = 3, h = 2, door = \"W\" }, tower = { u = -11, v = -4 } }," },
    { "bâtiments : toit de la guérite d'une rangée de trop (hors de l'intérieur)", "shared/KnoxVisitor/KV_SiteBuildings.lua", "    for iy = 0, h - 1 do\n        for ix = 0, w - 1 do\n            local x, y = x0 + ix, y0 + iy", "    for iy = 0, h do\n        for ix = 0, w - 1 do\n            local x, y = x0 + ix, y0 + iy" },
    { "bâtiments : toit du mirador qui déborde de la cabine", "shared/KnoxVisitor/KV_SiteBuildings.lua", "for dx = 0, 4 do for dy = 0, 4 do add(t, dx, dy, 3, \"F\"", "for dx = 0, 4 do for dy = 0, 5 do add(t, dx, dy, 3, \"F\"" },
    { "bâtiments : porte de la guérite côté cratère (plus de porte)", "shared/KnoxVisitor/KV_SiteBuildings.lua", "setRole(du, g.v + g.h - 1, \"W\", \"door\")", "setRole(du, g.v, \"W\", \"door\")" },
    { "bâtiments : meubles hors de la guérite (prototype, entrée à l'est ou à l'ouest)", "shared/KnoxVisitor/KV_SiteBuildings.lua", "    local side, w, h = B.side, g.w, g.h\n", "    local side = B.side\n    local _, _, w, h = P.rotRect(side, g.u, g.v, g.w, g.h)\n" },
    { "bâtiments : morceaux du mirador pas triés par niveau", "shared/KnoxVisitor/KV_SiteBuildings.lua", "    table.sort(unit.parts, function(a, b)", "    local unsorted = (function(a, b)" },
    { "bâtiments : bord du plan posé sur un mur de la guérite", "shared/KnoxVisitor/KV_SitePlan.lua", " and not (B.bldEdges and B.bldEdges[k .. \":\" .. side2])", "" },
    { "bâtiments : bord du plan posé dans la guérite", "shared/KnoxVisitor/KV_SitePlan.lua", "and res ~= \"building\"\n            and not (B.bldEdges", "and not (B.bldEdges" },
    { "bâtiments : mirador reposé après un arrêt brutal (pas de marque par case)", "server/KnoxVisitor/KV_SiteServer.lua", "skip = sq == nil or (sq:hasModData() and sq:getModData().KV_bld == true)", "skip = sq == nil" },
    { "bâtiments : étages du mirador pas envoyés aux joueurs", "server/KnoxVisitor/KV_SiteServer.lua", "                        f:transmitCompleteItemToClients()\n", "" },
    { "bâtiments : étages jamais créés (rien à voir, ni pour un joueur arrivé plus tard)", "server/KnoxVisitor/KV_SiteServer.lua", "        if sq == nil and getWorld():isValidSquare(x, y, z) then sq = cell:createNewGridSquare(x, y, z, true) end\n", "" },
    { "bâtiments : mirador posé sur une case bloquée par un joueur", "server/KnoxVisitor/KV_SiteServer.lua", "if not md or md.KV_sq ~= 1 or not md.KV_bsq then", "if not md or md.KV_sq == nil or not md.KV_bsq then" },
    { "bâtiments : mirador posé dans un monde d'avant la 0.1.3 (sans pieds)", "server/KnoxVisitor/KV_SiteServer.lua", " or md.KV_sq ~= 1 or not md.KV_bsq then", " or md.KV_sq ~= 1 then" },
    { "bâtiments : toit de la guérite posé sur l'ancien nid de sacs", "server/KnoxVisitor/KV_SiteServer.lua", "        if unit.bld and not S.builtWithBuildings(p, unit) then return false end   -- toit de la guérite\n", "" },
    { "bâtiments : marque KV_bsq jamais posée", "server/KnoxVisitor/KV_SiteServer.lua", "    if op.bld then md.KV_bsq = true end\n", "" },
    { "C10 (0.1.3) : zone « LA CHARGE » de la 0.1.2 (ses zombies contre le camion)", "shared/KnoxVisitor/KV_SitePost.lua", "        { \"HazardSuit\", -10, 31, -1, 41, 3, \"LA CHARGE\" },\n        { \"ArmyServiceUniform\", -10, 31, -1, 41, 1, \"LA CHARGE\" },\n", "        { \"HazardSuit\", -8, 31, -3, 41, 3, \"LA CHARGE\" },\n        { \"ArmyServiceUniform\", -8, 31, -3, 41, 1, \"LA CHARGE\" },\n" },
    { "bâtiments : mirador jamais posé par le serveur", "server/KnoxVisitor/KV_SiteServer.lua", "    elseif unit.kind == \"building\" then\n        return S.placeBuilding(p, unit)\n", "\n" },
    -- 0.2.0 + 0.1.3 : le convoi qui roule avec la guérite et le mirador (cas « convoi et camp »)
    { "convoi et bâtiments : mirador contre la place du convoi (L)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "tower = { u = 13, v = 5 }", "tower = { u = -11, v = 27 }" },
    { "convoi et bâtiments : guérite dehors, contre le convoi du poste en miroir (L)", "shared/KnoxVisitor/KV_SiteLayouts.lua", "guard = { u = 4, v = 21, w = 3, h = 2, door = \"W\" }", "guard = { u = 6, v = 26, w = 3, h = 2, door = \"W\" }" },
    { "convoi et bâtiments : guérite et mirador posés après les zombies (zombies sur leurs cases)", "shared/KnoxVisitor/KV_SitePlan.lua", "    stepConvoy(B)\n    stepExit(B)          -- 5b : la sortie du convoi (0.6.0)\n    if P.stepBuildings then P.stepBuildings(B) end   -- 5c : guérite et mirador (KV_SiteBuildings.lua, 0.1.3)\n    stepUnits(B)\n    stepObjects(B)       -- 6\n    stepCraterDecor(B)   -- 6b\n    stepEdges(B)         -- 7, 8\n    stepHuts(B)          -- 7b\n    stepZombies(B)       -- 9\n    stepPostZombies(B)   -- 9b\n", "    stepConvoy(B)\n    stepExit(B)          -- 5b : la sortie du convoi (0.6.0)\n    stepUnits(B)\n    stepObjects(B)       -- 6\n    stepCraterDecor(B)   -- 6b\n    stepEdges(B)         -- 7, 8\n    stepHuts(B)          -- 7b\n    stepZombies(B)       -- 9\n    stepPostZombies(B)   -- 9b\n    if P.stepBuildings then P.stepBuildings(B) end\n" },
    { "convoi et bâtiments : la guérite réservée comme le convoi", "shared/KnoxVisitor/KV_SiteBuildings.lua", "            B.reserve(x, y, \"building\")\n            B.at(x, y).bld = true\n        end\n    end\n    B.bldEdges", "            B.reserve(x, y, \"convoy\")\n            B.at(x, y).bld = true\n        end\n    end\n    B.bldEdges" },
    -- 0.4.0 : tenues, habillage de nos zombies (KV_Dress.lua), zone KV_Site des zombies de la région (KV_SiteZone.lua)
    { "tenues : Ghillie à 10 % de femmes (nues)", "shared/KnoxVisitor/KV_SitePlan.lua", "HazardSuit = 40, Ghillie = 0,", "HazardSuit = 40, Ghillie = 10," },
    { "habillage : plus d'OnZombieCreate (fiche en tenue 0)", "server/KnoxVisitor/KV_Dress.lua", "Events.OnZombieCreate.Add(D.onZombieCreate)\n", "" },
    { "habillage : second tirage du sexe par le jeu", "server/KnoxVisitor/KV_Dress.lua", "outfit, female and 100 or 0,", "outfit, femalePct," },
    { "habillage : numéro de la fiche pas remis après l'appel", "server/KnoxVisitor/KV_Dress.lua", "    if zb:getPersistentOutfitID() ~= id then zb:dressInPersistentOutfitID(id) end\n", "" },
    { "habillage : pas de contrôle différé (zombies nus)", "server/KnoxVisitor/KV_Dress.lua", "Events.OnTick.Add(D.onTick)\n", "" },
    { "habillage : rhabille sans comparer le numéro (objet réutilisé)", "server/KnoxVisitor/KV_Dress.lua", "        elseif zb:getPersistentOutfitID() ~= w.id then\n            st.lost = st.lost + 1", "        elseif false then\n            st.lost = st.lost + 1" },
    { "habillage : pas de resetModelNextFrame", "server/KnoxVisitor/KV_Dress.lua", "            zb:resetModelNextFrame()\n", "" },
    -- 0.5.6 : tenues reconnues à leur numéro (pz-modkit 0.4.2)
    { "numéro : balayage par le nom de tenue (périmé sur un objet réutilisé)", "server/KnoxVisitor/KV_Dress.lua", "            local name = D.outfitOf(zb)", "            local name = zb:getOutfitName()" },
    { "numéro : bit 31 (femme) pas retiré", "server/KnoxVisitor/KV_Dress.lua", "    return math.floor(id / 65536) % 32768", "    return math.floor(id / 65536)" },
    { "numéro : calculé à chaque appel", "server/KnoxVisitor/KV_Dress.lua", "    D.numbers, D.names = numbers, names\n", "" },
    { "numéro : un seul sexe essayé (tenue d'homme seulement sans numéro)", "server/KnoxVisitor/KV_Dress.lua", "for _, female in ipairs({ false, true }) do", "for _, female in ipairs({ true }) do" },
    { "habillage : pas de ligne dans le journal", "server/KnoxVisitor/KV_Dress.lua", "function D.everyMinuteAll()\n    D.everyMinute()\n", "function D.everyMinuteAll()\n" },
    { "site : zombies sans KV_Dress (addZombiesInOutfit direct)", "server/KnoxVisitor/KV_SiteServer.lua", "KV.Dress.spawn(sq:getX(), sq:getY(), sq:getZ(), z[1], z[2])", "addZombiesInOutfit(sq:getX(), sq:getY(), sq:getZ(), 1, z[1], z[2])" },
    { "zone : total des chances 99 (des tenues ordinaires)", "shared/KnoxVisitor/KV_SiteZone.lua", "ArmyCamoGreen = { name = \"ArmyCamoGreen\", chance = 126 },", "ArmyCamoGreen = { name = \"ArmyCamoGreen\", chance = 25 }," },
    { "zone : la définition Army du jeu", "shared/KnoxVisitor/KV_SiteZone.lua", "Site.ZONE_NAME = \"KV_Site\"", "Site.ZONE_NAME = \"Army\"" },
    { "zone : une tenue sans version femme dans la définition", "shared/KnoxVisitor/KV_SiteZone.lua", "    HazardSuit = { name = \"HazardSuit\", chance = 30 },", "    HazardSuit = { name = \"HazardSuit\", chance = 30 },\n    Ghillie = { name = \"Ghillie\", chance = 10 }," },
    { "zone : sans marge", "shared/KnoxVisitor/KV_SiteZone.lua", "Site.ZONE_MARGIN = 8", "Site.ZONE_MARGIN = 0" },
    { "zone : en double à chaque chargement", "server/KnoxVisitor/KV_SiteServer.lua", "    if want and kept == nil then\n        kept = getWorld():registerZone", "    if want then\n        kept = getWorld():registerZone" },
    { "zone : posée même site coupé", "server/KnoxVisitor/KV_SiteServer.lua", "local want = d.started == true or Site.enabled()", "local want = true" },
    { "zone : ancienne taille gardée", "server/KnoxVisitor/KV_SiteServer.lua", "if want and kept == nil and zn:getX() == x and zn:getY() == y and zn:getWidth() == w and zn:getHeight() == h then", "if want and kept == nil then" },
    { "zone : jamais posée", "server/KnoxVisitor/KV_SiteServer.lua", "function S.safeZone(p)\n", "function S.safeZone(p)\n    do return end\n" },
    -- 0.4.0, « tous les types de militaires » : le mélange des tenues (P.MIX), la zone, les fichiers de la combinaison
    -- NBC de l'armée et des tenues KV_ArmyNBC, KV_HazmatArmy (mutations « media/... » : fichiers de données)
    { "mélange : masques à gaz de retour (0.4.1)", "shared/KnoxVisitor/KV_SitePlan.lua", "P.MIX = {\n", "P.MIX = {\n    { cat = \"army\", from = \"ArmyCamoGreen\", to = \"KV_ArmyNBC\", share = 18, pick = \"hash\" },\n" },
    { "mélange : plus de combinaisons kaki", "shared/KnoxVisitor/KV_SitePlan.lua", "    { cat = \"hazmat\", from = \"HazardSuit\", to = \"KV_HazmatArmy\", share = 22, pick = \"far\" },\n", "" },
    { "mélange : combinaisons jaunes loin de la soucoupe", "shared/KnoxVisitor/KV_SitePlan.lua", "if a.key ~= b.key then return a.key > b.key end", "if a.key ~= b.key then return a.key < b.key end" },
    { "balayage 0.4.1 : tenues retirées gardées (zombie en culotte rhabillé dans la même tenue)", "server/KnoxVisitor/KV_Dress.lua", "D.RETIRED = { KV_ArmyCombat = \"ArmyCamoGreen\", KV_ArmyNBC = \"ArmyCamoGreen\" }", "D.RETIRED = {}" },
    { "habillage 0.4.1 : une culotte seule comptée comme un vêtement", "server/KnoxVisitor/KV_Dress.lua", "if t == nil or not D.isUnderwear(tostring(t)) then return false end", "if true then return false end" },
    { "mélange : sexe changé (masques à gaz en hommes)", "shared/KnoxVisitor/KV_SitePlan.lua", "for i = 1, want do cand[i].z[1] = m.to end", "for i = 1, want do cand[i].z[1] = m.to; cand[i].z[2] = 0 end" },
    { "mélange : poste sans mélange", "shared/KnoxVisitor/KV_SitePlan.lua", "        plan.postZombieByOutfit = mixOutfits(placed, cx, cy, 2)", "        plan.postZombieByOutfit = {}" },
    { "journal : pas de compte par tenue", "server/KnoxVisitor/KV_SiteServer.lua", "        log(\"zombie outfits: site \" .. S.outfitText(planCache.zombieByOutfit) .. \"; post \" ..\n            S.outfitText(planCache.postZombieByOutfit))", "" },
    { "zone : de nouveau KV_ArmyCombat (0.4.1)", "shared/KnoxVisitor/KV_SiteZone.lua", "    ArmyCamoGreen = { name = \"ArmyCamoGreen\", chance = 126 },", "    KV_ArmyCombat = { name = \"KV_ArmyCombat\", chance = 126 }," },
    { "zone : plus de combinaisons kaki que le site", "shared/KnoxVisitor/KV_SiteZone.lua", "chance = 44 }", "chance = 88 }" },
    { "zone : une tenue civile", "shared/KnoxVisitor/KV_SiteZone.lua", "    HazardSuit = { name = \"HazardSuit\", chance = 30 },", "    HazardSuit = { name = \"HazardSuit\", chance = 30 },\n    Doctor = { name = \"Doctor\", chance = 5 }," },
    { "vêtement : GUID du fileGuidTable différent du vêtement", "media/fileGuidTable.xml", "<guid>747d7c8a-65c8-4826-af78-117fd23399a2</guid>", "<guid>747d7c8a-65c8-4826-af78-117fd23399a3</guid>" },
    { "vêtement : texture absente du mod (chemin)", "media/clothing/clothingItems/KV_HazmatSuitArmy.xml", "<textureChoices>Clothes\\Hazmat\\KV_HazmatSuitArmy</textureChoices>", "<textureChoices>Clothes\\KV_HazmatSuitArmy</textureChoices>" },
    { "vêtement : la texture jaune du jeu", "media/clothing/clothingItems/KV_HazmatSuitArmy.xml", "<textureChoices>Clothes\\Hazmat\\KV_HazmatSuitArmy</textureChoices>", "<textureChoices>clothes\\hazmat\\hazmat_yellow</textureChoices>" },
    { "vêtement : autre maillage que HazmatSuit", "media/clothing/clothingItems/KV_HazmatSuitArmy.xml", "Kate_Hazmat.X", "Kate_Boilersuit.X" },
    { "objet : sans vêtement (« Could not find item type »)", "media/scripts/KnoxVisitor/KV_Clothing.txt", "        ClothingItem = KV_HazmatSuitArmy,\n", "" },
    { "objet : défense différente de HazmatSuit", "media/scripts/KnoxVisitor/KV_Clothing.txt", "BiteDefense = 5,", "BiteDefense = 50," },
    { "objet : icône introuvable", "media/scripts/KnoxVisitor/KV_Clothing.txt", "Icon = KV_HazmatSuitArmy,", "Icon = KV_HazmatSuit," },
    { "objet : nom affiché sans traduction", "media/scripts/KnoxVisitor/KV_Clothing.txt", "    item HazmatSuitArmy\n", "    item HazmatSuitKhaki\n" },
    { "tenue : KV_ArmyNBC sans version femme", "media/clothing/clothing.xml", "<m_FemaleOutfits>\n\t\t<m_Name>KV_ArmyNBC</m_Name>", "<m_FemaleOutfits>\n\t\t<m_Name>KV_ArmyNBC_F</m_Name>" },
    { "tenue : KV_HazmatArmy sans version homme", "media/clothing/clothing.xml", "<m_MaleOutfits>\n\t\t<m_Name>KV_HazmatArmy</m_Name>", "<m_MaleOutfits>\n\t\t<m_Name>KV_HazmatArmyM</m_Name>" },
    { "tenue : casque et masque NBC ensemble", "media/clothing/clothing.xml", "<itemGUID>3ecbd0ed-beef-4532-9823-c2a9437e8484</itemGUID>\n\t\t</m_items>", "<itemGUID>3ecbd0ed-beef-4532-9823-c2a9437e8484</itemGUID>\n\t\t</m_items>\n\t\t<m_items>\n\t\t\t<itemGUID>9709be80-dbd9-4f98-90a6-aaab8e87cd28</itemGUID>\n\t\t</m_items>" },
    { "tenue : masque NBC à 50 % seulement", "media/clothing/clothing.xml", "\t\t<m_items>\n\t\t\t<itemGUID>3ecbd0ed-beef-4532-9823-c2a9437e8484</itemGUID>", "\t\t<m_items>\n\t\t\t<probability>0.5</probability>\n\t\t\t<itemGUID>3ecbd0ed-beef-4532-9823-c2a9437e8484</itemGUID>" },
    { "tenue : KV_HazmatArmy en combinaison jaune du jeu", "media/clothing/clothing.xml", "<itemGUID>747d7c8a-65c8-4826-af78-117fd23399a2</itemGUID>", "<itemGUID>430fb60d-a1be-48bd-a6c7-3a19b3116fe5</itemGUID>" },
    { "tenue : GUID d'une tenue du jeu (HazardSuit)", "media/clothing/clothing.xml", "<m_Guid>b104ff8f-61db-44d5-88a0-ff8a8e2886e6</m_Guid>", "<m_Guid>6f6534b3-927d-41f0-b422-ce1f72b7fbe9</m_Guid>" },
    -- 0.4.0 : le barrage de police à l'entrée de la piste (KV_SiteRoadblock.lua ; scénario « barrage »)
    { "barrage : jamais posé (étape du plan oubliée)", "shared/KnoxVisitor/KV_SitePlan.lua", "    if P.stepRoadblock then P.stepRoadblock(B) end   -- 9c", "    -- 9c" },
    { "barrage : une case trop près, sur la route", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "        local x, y = P.rot(side, u, -a)", "        local x, y = P.rot(side, u, 1 - a)" },
    { "barrage : pas tourné selon la piste (toujours le même sens)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "toward = toward, side = P.RB_OPPOSITE[toward] }", "toward = toward, side = \"S\" }" },
    { "barrage : posé du côté de la route (sens de la piste inversé)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "toward = toward, side = P.RB_OPPOSITE[toward] }", "toward = toward, side = toward }" },
    { "barrage : véhicule sur la piste (bande pas regardée)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "                if band[k] then why = why or \"on the track\" end\n", "" },
    { "barrage : bande de la piste trop étroite (diagonale de I en S)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "            for ox = -2, 2 do\n                for oy = -2, 2 do", "            for ox = -1, 1 do\n                for oy = -1, 1 do" },
    { "barrage : véhicule sur une case du camp (A en L)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "if taken(k) or (mine[k] and (mine[k].obj or mine[k].vehicle or mine[k].zombie)) then return \"square taken\" end", "if (mine[k] and (mine[k].obj or mine[k].vehicle or mine[k].zombie)) then return \"square taken\" end" },
    { "barrage : véhicules tournés vers le site", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "    local facing = P.rotDir(side, \"S\")", "    local facing = P.rotDir(side, \"N\")" },
    { "barrage : voiture garée dans la voie du convoi (axe à 2,5 cases)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "corner = { 4, 5 }, out = 3 }", "corner = { 3, 5 }, out = 3 }" },
    { "barrage : voiture de police du jeu (avec sa clé)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "script = \"Base.KV_CarLightsKST\", u0 = 3", "script = \"Base.CarLightsKST\", u0 = 3" },
    { "barrage : un bloc de béton au lieu d'un cône (bloque le convoi)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "{ kind = \"cone\", u = 0, a = 1, sprite = \"street_decoration_01_26\" },", "{ kind = \"cone\", u = 0, a = 1, sprite = \"street_decoration_01_28\" }," },
    { "barrage : murets de sacs posés en tas (objet)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "edge = s2, rb = true })", "rb = true })" },
    { "barrage : murets du côté de la route", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "P.rotEdge(side, q.u, -q.a, \"N\")", "P.rotEdge(side, q.u, 1 - q.a, \"N\")" },
    { "barrage : policier en soldat", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "{ kind = \"zombie\", u = 1, a = 2, outfit = \"PoliceState\", female = 20 },", "{ kind = \"zombie\", u = 1, a = 2, outfit = \"KV_ArmyCombat\", female = 20 }," },
    { "barrage : zombies malgré l'option « 0 zombie »", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "            if (plan.zombieTotal or 0) <= 0 then", "            if false then" },
    { "barrage : posé dans un monde d'avant la 0.4.0", "server/KnoxVisitor/KV_SiteServer.lua", "    return d.roadblock == true\n", "    return true\n" },
    { "barrage : retrouvé après un arrêt brutal même d'avant la 0.4.0", "server/KnoxVisitor/KV_SiteServer.lua", "        d.roadblock = sq ~= nil and sq:hasModData() and sq:getModData().KV_rb == true", "        d.roadblock = true" },
    { "barrage : marque KV_rb jamais posée", "server/KnoxVisitor/KV_SiteServer.lua", "    if d.roadblock then md.KV_rb = true end", "" },
    { "barrage : cases déjà construites pas cherchées au début (arrêt brutal)", "server/KnoxVisitor/KV_SiteServer.lua", "        local b = S.builtSquare(planCache)\n", "        local b = nil\n" },
    { "barrage : case construite sur le plan d'avant", "server/KnoxVisitor/KV_SiteServer.lua", "    if planCache ~= before then", "    if false then" },
    { "barrage : plan pas refait quand le barrage change", "server/KnoxVisitor/KV_SiteServer.lua", "        tostring(roadblock) }, \"|\")", "        \"\" }, \"|\")" },
    { "barrage : morceau posé sur la chaussée (sol pas regardé)", "server/KnoxVisitor/KV_SiteServer.lua", "    local rbOk = not op.rb or (not late and S.roadblockGround(sq))", "    local rbOk = true" },
    { "barrage : véhicule posé sur la chaussée", "server/KnoxVisitor/KV_SiteServer.lua", "            if unit.rb and not S.roadblockGround(sq) then", "            if false then" },
    { "barrage : tout sol accepté (route comprise)", "server/KnoxVisitor/KV_SiteServer.lua", "return type(name) == \"string\" and string.sub(name, 1, 18) == \"blends_natural_01_\"", "return type(name) == \"string\"" },
    { "barrage : une ligne de journal par morceau sauté", "server/KnoxVisitor/KV_SiteServer.lua", "    if S.rbLogged then return end\n", "" },
    { "barrage : pas de ligne au journal pour le plan", "server/KnoxVisitor/KV_SiteServer.lua", "        S.logRoadblock(planCache)\n", "" },
    { "convoi, essai : « sit at the wheel » n'entre pas dans le tracteur", "client/KnoxVisitor/KV_ConvoyClient.lua", "    local ok = v:enter(0, player)", "    local ok = true" },
    { "convoi, essai : la remorque proche pas suivie jusqu'au tracteur", "client/KnoxVisitor/KV_ConvoyClient.lua", "        v = v:getVehicleTowedBy()", "        v = v" },
    { "convoi : tracteur de nouveau trop lourd (1 800 : roues arrière au plafond une fois attelé)", "media/scripts/KnoxVisitor/KV_Convoy.txt", "        mass = 1200,", "        mass = 1800," },
    { "convoi : remorque de nouveau trop lourde (1 400)", "media/scripts/KnoxVisitor/KV_Convoy.txt", "        mass = 500,", "        mass = 1400," },   -- 0.5.0 : remorque 200 (virages) ; 0.6.0 : 500 (M2)
    { "convoi : origine du tracteur de nouveau au ras du sol (étage -1 une fois penché)", "media/scripts/KnoxVisitor/KV_Convoy.txt", "            offset = 0.0 -0.40 0.0,", "            offset = 0.0 0.0 0.0," },
    -- 0.4.0 : les bords de la piste (version A « demi-cases vanilla », choisie par le joueur le 03/12/2026)
    { "bords de la piste : bandes seules comme en 0.3.x (bords en escalier)", "shared/KnoxVisitor/KV_SitePlan.lua", "        grassEdges(grassSides, f.grass)        -- 0.4.0", "        for _, s in ipairs(P.SIDES) do if grassSides[s] then table.insert(f.grass, P.GRASS_BAND[s]) end end        -- 0.4.0" },
    { "bords de la piste : diagonale de 3 rangées (terre visible trop étroite pour le camion)", "shared/KnoxVisitor/KV_SitePlan.lua", " or (ox == sy and oy == -sx)", "" },
    { "bords de la piste : demi-case une fois sur deux", "shared/KnoxVisitor/KV_SitePlan.lua", "-- coins coupés en biais\n        if left[hf[1]] and left[hf[2]] then", "-- coins coupés en biais\n        if left[hf[1]] and left[hf[2]] and hf[3] % 2 == 0 then" },
    { "bords de la piste : demi-cases tournées du mauvais côté", "shared/KnoxVisitor/KV_SitePlan.lua", "-- coins coupés en biais\n        if left[hf[1]] and left[hf[2]] then\n            table.insert(out, hf[3])", "-- coins coupés en biais\n        if left[hf[1]] and left[hf[2]] then\n            table.insert(out, hf[3] % 4 + 1)" },
    { "bords de la piste : bande en plus de la demi-case (deux morceaux sur un côté)", "shared/KnoxVisitor/KV_SitePlan.lua", "            table.insert(out, hf[3])\n            left[hf[1]], left[hf[2]] = nil, nil\n        end\n    end\n    for _, s in ipairs(P.SIDES) do\n        if left[s] then table.insert(out, P.GRASS_BAND[s]) end", "            table.insert(out, hf[3])\n        end\n    end\n    for _, s in ipairs(P.SIDES) do\n        if left[s] then table.insert(out, P.GRASS_BAND[s]) end" },
    -- 0.6.0 : la sortie du convoi (essai du routier du 14/12/2026 ; scénario « sortie du convoi », barrage du côté extérieur)
    { "sortie du convoi : pas de sortie (étape 5b retirée)", "shared/KnoxVisitor/KV_SitePlan.lua", "    stepExit(B)          -- 5b : la sortie du convoi (0.6.0)\n", "" },
    { "sortie du convoi : coin intérieur de 8 colonnes", "shared/KnoxVisitor/KV_SitePlan.lua", "corner = 22,", "corner = 8," },
    { "sortie du convoi : couloir de 4 cases (sans la colonne du côté du virage)", "shared/KnoxVisitor/KV_SitePlan.lua", "        rect(-E.beyond, a0 - 1, outer + s, outer + s, true)\n", "" },
    { "sortie du convoi : coin commencé une colonne plus loin", "shared/KnoxVisitor/KV_SitePlan.lua", "        rect(-E.beyond, E.cornerFrom, outer + s, outer + E.corner * s, true)", "        rect(-E.beyond, E.cornerFrom, outer + 2 * s, outer + E.corner * s, true)" },
    { "sortie du convoi : coin seulement jusqu'à 6 cases de la route", "shared/KnoxVisitor/KV_SitePlan.lua", "cornerFrom = 12,", "cornerFrom = 6," },
    { "sortie du convoi : queue de la remorque pas prévue (bande retirée)", "shared/KnoxVisitor/KV_SitePlan.lua", "        rect(1, E.swing, inner - s, inner - 2 * s, true)\n", "" },
    { "sortie du convoi : couloir arrêté au bord de la route", "shared/KnoxVisitor/KV_SitePlan.lua", "beyond = 9,", "beyond = 0," },
    { "sortie du convoi : bande de la piste marquée (cônes sautés)", "shared/KnoxVisitor/KV_SitePlan.lua", "        if aa >= 0 and aa <= seg and math.abs(ll) <= 2 then keep = false end", "        if false then keep = false end" },
    { "sortie du convoi, I : pas de coin à l'embouchure", "shared/KnoxVisitor/KV_SitePlan.lua", "        rect(-E.beyond, E.cornerFrom, -s * 3, -s * E.mouth, true)\n", "" },
    { "sortie du convoi, I : couloir arrêté sur l'axe de la piste", "shared/KnoxVisitor/KV_SitePlan.lua", "past = 5,", "past = 0," },
    { "sortie du convoi, I : arrière du tracteur pas prévu", "shared/KnoxVisitor/KV_SitePlan.lua", "        rect(a1 + 1, a1 + 2, (s > 0) and l1 or l0, -s * E.past, true)", "        rect(a1 + 1, a1 + 1, (s > 0) and l1 or l1, -s * E.past, true)" },
    { "sortie du convoi, I : la remorque qui coupe le long de la piste pas prévue", "shared/KnoxVisitor/KV_SitePlan.lua", "        rect(1, a0 - 2, s * 3, s * 4, true)\n", "" },
    { "taille 0.7.2 : carte par morceaux, site cru neuf jamais démenti", "server/KnoxVisitor/KV_SiteServer.lua", "S.markStarted(d, true, sq) else S.trustSquare(d, sq) end", "S.markStarted(d, true, sq) end" },
    { "taille 0.7.2 : cases du bord laissées à la mauvaise taille", "server/KnoxVisitor/KV_SiteServer.lua", "q:getModData().KV_size == d.size then q:getModData().KV_size = built end", "q:getModData().KV_size == d.size then local _ = built end" },
    { "Rayon 0.7.2 : horloge pas réglée au tir", "server/KnoxVisitor/KV_SiteServer.lua", "    if Ray.shot(weapon, nowHours()) then syncHandWeaponFields(player, weapon) end\n", "" },
    { "sortie du convoi : place du convoi pas décalée à C (poteau)", "shared/KnoxVisitor/KV_SitePost.lua", "C = { -5, 0 }", "C = { 0, 0 }" },
    { "sortie du convoi : place du convoi décalée de 4 seulement à C (poteau)", "shared/KnoxVisitor/KV_SitePost.lua", "C = { -5, 0 }", "C = { -4, 0 }" },
    { "sortie du convoi : place du convoi pas décalée à A (voiture de police)", "shared/KnoxVisitor/KV_SitePost.lua", "A = { -2, 0 }", "A = { 0, 0 }" },
    { "barrage : sortie du convoi ignorée (barrage d'origine)", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "    local o = plan.exit and plan.exit.side and -plan.exit.side or nil", "    local o = nil" },
    { "barrage : du côté intérieur du virage", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "    local o = plan.exit and plan.exit.side and -plan.exit.side or nil", "    local o = plan.exit and plan.exit.side or nil" },
    { "barrage : places du côté extérieur pas repoussées hors du passage", "shared/KnoxVisitor/KV_SiteRoadblock.lua", "            local out = p0.out + push", "            local out = p0.out" },
    { "0.7.3 : le convoi posé dans un monde sans véhicules", "server/KnoxVisitor/KV_SiteServer.lua", '    if S.vehiclesOff() then return S.propsReady() and "props" or "none" end\n', "" },
    { "0.7.3 : le taux de véhicules « Aucun » oublié", "server/KnoxVisitor/KV_SiteServer.lua", " or SandboxVars.CarSpawnRate == 1)", ")" },
    { "0.7.3 : objets du Visiteur effacés par le nettoyage du serveur", "server/KnoxVisitor/KV_SiteServer.lua", "        KV.layDown(sq, item, 0.5, 0.5)", "        sq:AddWorldInventoryItem(item, 0.5, 0.5, 0)" },
    { "0.7.3 : rien n'est gardé au sol", "shared/KnoxVisitor/KV_Core.lua", "    KV.keepOnGround(item:getWorldItem())\n", "" },
    { "0.7.3 : les autres véhicules du site posés dans un monde sans véhicules", "server/KnoxVisitor/KV_SiteServer.lua", "        if S.vehiclesOff() then\n            logOnce(d,", "        if false then\n            logOnce(d," },
    { "0.7.3 : un site d'avant, sans véhicules, reçoit un camion statique", "server/KnoxVisitor/KV_SiteServer.lua", "    if not (d and d.started) then return S.newConvoyMode() end\n", "    if not (d and d.started) or S.vehiclesOff() then return S.newConvoyMode() end\n" },
    { "convoi : rouille de nouveau tirée jusqu'à 60 % (0.6.0 : 5 à 15 %)", "server/KnoxVisitor/KV_SiteServer.lua", "    rust = { 5, 15 },", "    rust = { 20, 60 }," },
    -- (pas de mutation pour « op.exit » dans taken() du barrage : garde-fou que les 9 endroits n'atteignent pas, les places
    -- « out » étant déjà repoussées hors des cases de passage, push ; la mutation survivait)
    -- D15 (0.5.0) : le grillage du poste ne double plus le cordon du camp
    { "D15 : un raccord du poste oublié", "shared/KnoxVisitor/KV_SitePost.lua", '{"fence_cl",7,25,"W"}, ', "" },
    { "D15 : le grillage du poste double encore le cordon", "shared/KnoxVisitor/KV_SitePost.lua", '{"fence_cl",7,47,"N"}, {"fence_cl",8,47,"N"},', '{"fence_cl",7,27,"N"}, {"fence_cl",7,47,"N"}, {"fence_cl",8,47,"N"},' },
    -- 0.4.1 : pièce obligatoire jamais vue en jeu (gilet, masque) : jamais nu, pas de rhabillage en boucle
    { "habillage 0.4.1 : le dernier tirage gardé, même nu", "server/KnoxVisitor/KV_Dress.lua", "    if dressedId ~= nil and dressedId ~= 0 and D.isNaked(zb) then\n        zb:dressInPersistentOutfitID(dressedId)\n    end\n", "" },
    { "balayage 0.4.1 : rhabille aussi les habillés sans leur pièce", "server/KnoxVisitor/KV_Dress.lua", "            if D.isManaged(name) and D.isNaked(zb) then\n                naked = naked + 1", "            if D.isManaged(name) and (D.isNaked(zb) or (name ~= nil and D.badSeed(zb, name))) then\n                naked = naked + 1" },
    { "balayage 0.4.1 : pas de ligne sur les vêtements visibles", "server/KnoxVisitor/KV_Dress.lua", "if not D.sigLogged then D.sigLogged = true; log(D.visualsText(zb, name)) end", "" },
    { "fileGuidTable 0.4.1 : le gilet du jeu pas déclaré par le mod", "media/fileGuidTable.xml", "<path>media/clothing/clothingItems/Vest_BulletArmy.xml</path>", "<path>media/clothing/clothingItems/Vest_BulletArmyX.xml</path>" },
    { "balayage 0.4.1 : rhabille aussi les tenues du jeu faites pour les sous-vêtements", "server/KnoxVisitor/KV_Dress.lua", "if D.isManaged(name) and D.isNaked(zb) then", "if D.isNaked(zb) then" },
    { "balayage 0.4.1 : tenue retirée remplacée sans essayer la sienne", "server/KnoxVisitor/KV_Dress.lua", "if newName ~= nil and D.isNaked(zb) then", "if newName ~= nil then" },
}

-- 0.4.0 : la boucle des mutations dans sa propre fonction (le bloc principal du banc approchait la limite de 200
-- variables locales de Lua après la réunion des branches zone, tenues, barrage et camion)
local function runMutations()
print("== mutations : chaque version cassée doit faire échouer le banc")
local alive = 0
for i, m in ipairs(MUTATIONS) do
  if ONLY_MUTATION == nil or ONLY_MUTATION == i then
    PATCHED, PATCHED_MEDIA = nil, nil         -- chaque mutation part des fichiers du mod
    local media = m[2]:match("^media/(.+)$")   -- 0.4.0 : fichier de données (clothing.xml, scripts, fileGuidTable...)
    local src = (media and mediaFile(media) or SOURCES[m[2]]) or ""
    local a, b = src:find(m[3], 1, true)
    if not a then
        print("  MUTATION " .. i .. " introuvable dans " .. m[2] .. " : " .. m[1])
        alive = alive + 1
    else
        local patched = src:sub(1, a - 1) .. m[4] .. src:sub(b + 1)
        if media then PATCHED_MEDIA = { [media] = patched } else PATCHED = { [m[2]] = patched } end
        n = 0
        print = function() end
        local failures = runAll(true)
        print = savedPrint
        if #failures == 0 then
            alive = alive + 1
            print("  SURVIT " .. i .. " : " .. m[1])
        else
            print("  tuée " .. i .. " : " .. m[1] .. "  ->  " .. failures[1]:sub(1, 110))
        end
    end
  end
end
PATCHED, PATCHED_MEDIA = nil, nil
if alive > 0 then
    print("mutations : " .. alive .. " survivante(s)")
    os.exit(1)
end
print("mutations : " .. (ONLY_MUTATION and 1 or #MUTATIONS) .. " tuée(s) sur " .. (ONLY_MUTATION and 1 or #MUTATIONS))
end
runMutations()
