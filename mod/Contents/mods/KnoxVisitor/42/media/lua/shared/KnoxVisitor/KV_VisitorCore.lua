-- Knox Visitor 0.1 (lot « coeur ») : le Coeur du Visiteur, source d'énergie extraterrestre sans fin (fichier partagé :
-- serveur, joueurs, solo).
--
-- Le coeur est un vrai générateur du jeu (IsoGenerator) avec SA tuile, « knoxvisitor_core_01_0 », créée ici en Lua
-- quand le jeu charge les tuiles (sans TileZed, sans .pack ni .tiles). Choix et preuves : docs/coeur.md.
--   1. OnInitWorld : la valeur « KV_Core » est ajoutée aux valeurs connues de la propriété GeneratorSound
--      (IsoWorld.PropertyValueMap), avant que le jeu ne fabrique sa table des propriétés
--      (IsoWorld.init : OnInitWorld @2130, puis GenerateTilePropertyLookupTables @2550). Sans cela,
--      PropertyContainer.set donnerait la première valeur connue (« OldGenerator »).
--   2. OnLoadedTileDefinitions (IsoWorld.init @2704, juste après les tuiles du jeu et des mods) :
--      IsoSpriteManager.AddSprite(nom, id) crée la tuile avec un numéro fixe (elle est sauvée par ce numéro,
--      IsoObject.save) ; setName (getGeneratorItemType lit le nom) ; texture 2D de secours ; propriétés
--      GeneratorSound = KV_Core (sons media/sound/KV_Core*.wav) et BlocksPlacement (comme la tuile vanilla).
--   3. Juste après l'événement, IsoWorld.loadedTileDefinitions -> SpriteModelManager.initSprites relie la tuile au
--      modèle 3D par son nom (common/media/spriteModels.txt, comme les radios et les rampes du jeu).
--
-- Interface : KnoxVisitor.Core.prepareNew(item) prépare un coeur neuf (appelé par le lot « port » pour la caisse K-7).
--
-- Kahlua : ni next, ni goto, ni math.random ; aucune chaîne non ASCII (les textes passent par les traductions).

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local Core = KV.Core or {}
KV.Core = Core

Core.MODULE = "KnoxVisitor"                 -- module des scripts et des commandes réseau
Core.ITEM = "KnoxVisitor.VisitorCore"
Core.TILESET = "knoxvisitor_core_01"
Core.SPRITE = "knoxvisitor_core_01_0"
-- Numéro de la tuile = IsoWorld.getSpriteID(fichier, jeu, case) pour un fichier de mod : 1048576 + (fichier - 2) *
-- 262144 + (jeu - 1) * 512 + case. Fichier 7919 (comme un « tiledef » de mod, de 100 à 8189), jeu 512 (le dernier :
-- un autre mod devrait avoir 512 jeux de tuiles avec ce même numéro pour tomber dessus), case 0.
-- Ne jamais le changer : les parties sauvées gardent ce numéro.
Core.TILE_FILE = 7919
Core.TILE_SET = 512
Core.TILE_INDEX = 0
Core.SPRITE_ID = 1048576 + (Core.TILE_FILE - 2) * 262144 + (Core.TILE_SET - 1) * 512 + Core.TILE_INDEX
Core.SOUND_PREFIX = "KV_Core"
Core.TILE_TEXTURE = "media/textures/KnoxVisitor/KV_CoreTile.png"
Core.MAX_FUEL = 10.0                        -- IsoGenerator.getMaxFuel, en dur

local function log(msg)
    print("[KnoxVisitor] core: " .. tostring(msg))
end
Core.log = log

-- Option de partie (page Knox Visitor). Une partie qui ne la connaît pas prend la valeur par défaut.
function Core.sandbox(name, default)
    local vars = SandboxVars and SandboxVars.KnoxVisitor
    if vars and vars[name] ~= nil then return vars[name] end
    return default
end

-- Vrai : énergie sans fin (le serveur garde le coeur plein, neuf et sans fumées). Faux : un générateur discret.
function Core.enabled()
    return Core.sandbox("CoreEnabled", true) ~= false
end

function Core.isCoreSprite(sprite)
    return sprite ~= nil and sprite:getName() == Core.SPRITE
end

-- Un objet du monde est un coeur si c'est un générateur qui porte la tuile du coeur.
function Core.isCore(obj)
    if obj == nil or not instanceof(obj, "IsoGenerator") then return false end
    return Core.isCoreSprite(obj:getSprite())
end

-- Prépare un coeur neuf (objet d'inventaire) : état au maximum, réservoir plein (IsoGenerator.setInfoFromItem lit
-- modData.fuel une fois posé). Retourne vrai si l'objet est bien un coeur.
function Core.prepareNew(item)
    if item == nil or item:getFullType() ~= Core.ITEM then return false end
    item:setCondition(item:getConditionMax())
    local md = item:getModData()
    md.fuel = Core.MAX_FUEL
    md.KV_core = true
    return true
end

---------------------------------------------------------------------------------------------------
-- Fumées (0.5.12). Le jeu rend toxique le bâtiment d'un générateur allumé à l'intérieur, à l'allumage puis à chaque
-- heure pleine (IsoGenerator.update, serveur ou solo ; IsoBuilding.setToxic l'envoie aux joueurs, qui le posent chez
-- eux). Tant que le drapeau est posé, chaque mise à jour du personnage lui ôte de la santé à la tête et au haut du
-- torse (IsoGameCharacter, sauf masque) : mesuré en solo, 0,024 point par image à vitesse 1. Effacé chaque minute
-- (0.5.11 et avant), le drapeau restait une minute de jeu par heure ; sur un serveur, la copie du joueur que tient
-- le serveur en mourait (rapport d'un joueur, 14/12/2026 ; essai au banc le 15/12/2026, docs/coeur.md).
-- Le serveur (et le solo) empêche le jeu de poser le drapeau à l'heure pleine (masque horaire,
-- KV_VisitorCoreServer.lua) et efface ce qui viendrait quand même. Ici, en plus, le personnage est protégé : ordre
-- mesuré dans une image, générateur (drapeau posé), puis mise à jour du personnage (OnPlayerUpdate, PUIS la
-- blessure), puis OnTick. Le drapeau est donc effacé dans OnPlayerUpdate (solo, et chaque joueur pour son
-- personnage ; un serveur dédié ne lance pas OnPlayerUpdate). Jamais si un vrai générateur à essence tourne aussi
-- dans le bâtiment : ses fumées restent.

Core.RESCAN_MS = 1000       -- un bâtiment toxique sans coeur connu fait relire les objets au plus une fois par seconde

Core.known = {}             -- coeurs chargés de ce processus (relus chaque minute de jeu)
Core.knownAt = nil          -- heure (getTimestampMs) de la dernière lecture
Core.fumesUntil = {}        -- [bâtiment] = heure jusqu'à laquelle un vrai générateur y est réputé allumé

-- Les coeurs chargés (serveur : autour de tous les joueurs ; joueur et solo : autour du joueur), gardés dans Core.known.
function Core.loadedCores()
    local out = {}
    local list = getCell():getProcessIsoObjects()
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        if Core.isCore(o) and o:getSquare() ~= nil then out[#out + 1] = o end
    end
    Core.known = out
    Core.knownAt = getTimestampMs()
    return out
end

-- Ajoute un coeur à Core.known (allumé à l'instant, sans attendre la minute suivante).
function Core.remember(gen)
    for i = 1, #Core.known do
        if Core.known[i] == gen then return end
    end
    Core.known[#Core.known + 1] = gen
end

local function knownCoreIn(building)
    for i = 1, #Core.known do
        local g = Core.known[i]
        local sq = g:getSquare()
        if sq ~= nil and g:getObjectIndex() ~= -1 and g:isActivated() and sq:getBuilding() == building then return true end
    end
    return false
end

-- Un coeur allumé dans ce bâtiment ? Un coeur pas encore connu (posé ou chargé depuis la dernière minute) est trouvé
-- en relisant les objets, au plus une fois par seconde.
function Core.coreIn(building)
    if knownCoreIn(building) then return true end
    local now = getTimestampMs()
    if Core.knownAt ~= nil and now - Core.knownAt < Core.RESCAN_MS then return false end
    Core.loadedCores()
    return knownCoreIn(building)
end

-- 0.7.2 : le générateur à rayons (mod Ray Generator) ne fume pas non plus, sauf option décochée : il efface ses fumées
-- lui-même. Pris pour un vrai, il laissait le bâtiment toxique un instant quand un coeur s'y allumait.
-- 0.7.3 : c'est Ray Generator qui le reconnaît. Le type que donne le jeu (getGeneratorItemType) vient d'une liste faite une
-- seule fois par lancement : fausse si une partie sans ce mod a tourné avant. Sans ce mod, sa tuile est un générateur à essence.
function Core.isRayGenerator(obj)
    local RG = RayGenerator
    if RG == nil or RG.isRayGenerator == nil or not RG.isRayGenerator(obj) then return false end
    local vars = SandboxVars and SandboxVars.RayGenerator
    return not (vars ~= nil and vars.NoFumes == false)
end

-- Un vrai générateur (ni un coeur, ni un générateur à rayons) allumé ?
function Core.smokes(o)
    return instanceof(o, "IsoGenerator") and not Core.isCore(o) and o:isActivated() and not Core.isRayGenerator(o)
end

-- Un vrai générateur allumé à l'intérieur de ce bâtiment ?
function Core.otherFumes(building)
    local list = getCell():getProcessIsoObjects()
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        if Core.smokes(o) then
            local sq = o:getSquare()
            if sq ~= nil and sq:getBuilding() == building and not sq:getProperties():has(IsoFlagType.exterior) then return true end
        end
    end
    return false
end

-- Comme otherFumes, mais un « oui » est gardé une seconde : un personnage qui reste près d'un vrai générateur ne
-- fait pas relire les objets à chaque image. Un « non » n'est jamais gardé (il mène à effacer, une seule fois).
function Core.realFumes(building)
    local now = getTimestampMs()
    local untilMs = Core.fumesUntil[building]
    if untilMs ~= nil and now < untilMs then return true end
    if Core.otherFumes(building) then
        Core.fumesUntil[building] = now + Core.RESCAN_MS
        return true
    end
    Core.fumesUntil[building] = nil
    return false
end

-- Efface les fumées d'un bâtiment toxique qui ne viennent que d'un coeur. Retourne vrai si elles sont effacées.
function Core.clearBuilding(building)
    if building == nil or not building:isToxic() then return false end
    if not Core.coreIn(building) or Core.realFumes(building) then return false end
    building:setToxic(false)
    return true
end

-- Juste avant la blessure de la fumée (voir plus haut). Chez un joueur, l'effacement ne vaut que chez lui (pas de
-- paquet) : le serveur efface aussi de son côté, et le renvoie.
function Core.guardPlayer(player)
    if not Core.enabled() then return end
    Core.clearBuilding(player:getCurrentBuilding())
end

---------------------------------------------------------------------------------------------------
-- La tuile du coeur.

function Core.registerSoundValue()
    local map = IsoWorld.PropertyValueMap
    if map == nil then
        log("IsoWorld.PropertyValueMap missing: core sounds will be wrong")
        return
    end
    local values = map:get("GeneratorSound")
    if values == nil then
        values = ArrayList.new()
        map:put("GeneratorSound", values)
    end
    if not values:contains(Core.SOUND_PREFIX) then values:add(Core.SOUND_PREFIX) end
end

function Core.registerTile(manager)
    manager = manager or IsoSpriteManager.instance
    local spr = manager:AddSprite(Core.SPRITE, Core.SPRITE_ID)
    -- AddSprite garde le numéro d'une tuile du même nom déjà créée sans numéro : on remet le nôtre
    if spr:getID() ~= Core.SPRITE_ID then IsoSprite.setSpriteID(manager, Core.SPRITE_ID, spr) end
    spr:setName(Core.SPRITE)
    spr:LoadSingleTexture(Core.TILE_TEXTURE)  -- image 2D si le modèle 3D manque (rien sur un serveur sans écran)
    local props = spr:getProperties()
    props:set("GeneratorSound", Core.SOUND_PREFIX, false)
    props:set("BlocksPlacement", "")
    props:CreateKeySet()
    if props:get("GeneratorSound") ~= Core.SOUND_PREFIX then
        log("GeneratorSound of the core tile is " .. tostring(props:get("GeneratorSound")))
    end
    Core.tileReady = spr:getID() == Core.SPRITE_ID
    log("tile " .. Core.SPRITE .. " id " .. tostring(spr:getID()))
    return spr
end

Events.OnInitWorld.Add(Core.registerSoundValue)
Events.OnLoadedTileDefinitions.Add(Core.registerTile)
Events.OnPlayerUpdate.Add(Core.guardPlayer)
