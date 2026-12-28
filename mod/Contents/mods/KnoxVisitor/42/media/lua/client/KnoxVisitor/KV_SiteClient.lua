-- Knox Visitor : le site du crash, côté joueur. Repris de Retro Ray Gun 0.3.0 (RRG_SiteClient.lua).
--
-- 1. La marque sur la carte du monde : KnoxVisitor.Site.markMap(joueur, { id, x, y }) pose un symbole et une note
--    traduite (« Zone Juliette ») sur la carte du monde du joueur. API des symboles de la carte du jeu 42.22.2 :
--    UIWorldMap:getAPIv3():getSymbolsAPIv2() (WorldMapSymbolsV2 : addTexture, addUntranslatedText, getSymbolCount,
--    getSymbolByIndex), sur les symboles de MapItem.getSingleton() : ceux de la carte du monde du joueur, que le
--    jeu sauvegarde avec la partie (MapItem.SaveWorldMap). Si la carte est ouverte au moins une fois, on passe par
--    elle (ISWorldMap_instance) ; sinon par une carte cachée, jamais affichée (aucune interface plein écran).
--    Sans carte du monde (option du serveur), le personnage dit une description de l'endroit.
--    La note est posée avec addUntranslatedText : dans le jeu, « untranslated » veut dire « clé de traduction,
--    traduite à l'affichage » (WorldMapTextSymbol.getTranslatedText appelle Translator.getText quand translated
--    est faux), comme les noms de la carte du jeu (media/maps/Muldraugh, KY/worldmap-annotations.lua). Avec
--    addTranslatedText, la carte afficherait la clé IGUI_KV_MapNote telle quelle.
--    Version C de la marque (0.6.1, choisie par le joueur le 17/12/2026 parmi trois essayées au banc, après la remarque
--    d'un joueur : l'ancienne, un « Exclamation » vert foncé dont la taille suivait le zoom, disparaissait dès qu'on
--    dézoomait) : symbole et note en rouge (celui du tampon du rapport), à taille fixe à l'écran (setApplyZoom(false)),
--    au même point, le symbole au-dessus (ancre en bas) et la note dessous (ancre en haut) ; plus un cercle de 40 cases
--    autour du camp (getMarkersAPI():addGridSquareMarker, jamais plus petit que 36 pixels, sans clignoter). Le jeu ne
--    sauvegarde pas les cercles : il est reposé à chaque ouverture de la carte (ISWorldMap.ShowWorldMap, par où passent
--    la lecture de la carte et la touche M), autour de chaque note « Zone Juliette » (note effacée : plus de cercle).
--    Les marques vertes d'avant sont refaites en rouge au début de la partie et à chaque ouverture de la carte :
--    reconnues à leur note (clé IGUI_KV_MapNote, taille qui suit le zoom, 14 cases sous le symbole) et à leur vert ;
--    une marque recolorée par le joueur est laissée telle quelle. Multijoueur : une marque partagée n'est refaite que
--    si ce joueur peut la modifier, puis envoyée au serveur (sendModifySymbol, comme l'outil d'édition du jeu,
--    ISWorldMapSymbols.lua).
-- 2. La réponse du serveur en multijoueur (commande « siteReveal ») : l'endroit, pour ce joueur seul ; « siteNone »
--    s'il n'y a pas de site dans ce monde (option coupée avant la construction).
-- 3. Le titre et l'icône de la caisse « pièces à conviction K-7 » dans la fenêtre de butin.
-- 4. Multijoueur : la commande « erosionOff » du serveur (une liste de cases du site qu'il vient de construire) coupe
--    l'érosion de ces cases chez ce joueur, s'il les a déjà, comme la commande vanilla « erosion disableForSquare »
--    (media/lua/client/ServerCommands.lua, l. 63-67 ; envoyée par buildRecipeCode.lua, l. 428-431). Un morceau de carte
--    reçu plus tard arrive déjà avec les données du serveur.

require "Definitions/ContainerButtonIcons"

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
KV.Site = KV.Site or {}
local Site = KV.Site

-- Caisse K-7 : même icône qu'une caisse militaire (titre : IGUI_ContainerTitle_KV_K7 dans IG_UI.json).
if ContainerButtonIcons and ContainerButtonIcons.militarycrate then
    ContainerButtonIcons[Site.K7_TYPE or "KV_K7"] = ContainerButtonIcons.militarycrate
end

local hiddenMapApi = nil

-- L'API des symboles de la carte du monde (WorldMapSymbolsV2), ou nil.
local function symbolsApi()
    if ISWorldMap_instance and ISWorldMap_instance.mapAPI then
        return ISWorldMap_instance.mapAPI:getSymbolsAPIv2()
    end
    if hiddenMapApi == nil then
        if not (UIWorldMap and MapItem) then return nil end
        local ok, api = pcall(function()
            local ui = UIWorldMap.new({}) -- jamais ajoutée à l'écran
            local a = ui:getAPIv3()
            a:setMapItem(MapItem.getSingleton())
            return a
        end)
        if not ok then return nil end
        hiddenMapApi = api
    end
    return hiddenMapApi:getSymbolsAPIv2()
end
Site.symbolsApi = symbolsApi

-- Marque version C (voir l'en-tête).
Site.MAP_RED = { 0.72, 0.10, 0.10 } -- le rouge du tampon du rapport
Site.MAP_SYMBOL_SCALE = 2.0         -- symbole : 3 fois l'ancienne taille (ISMap.SCALE 0,666), fixe à l'écran
Site.MAP_NOTE_SCALE = 1.1           -- note « Zone Juliette », fixe à l'écran
Site.MAP_OLD_NOTE_DY = 14           -- l'ancienne note était 14 cases sous le symbole
Site.MAP_RING_R = 40                -- cercle autour du camp (le camp L va de -25 à +29 cases autour du centre)
Site.MAP_RING_MIN_PX = 36           -- rayon du cercle à l'écran, au moins, quand on dézoome
local OLD_GREEN = { 0.15, 0.55, 0.2 } -- le vert des marques d'avant la 0.6.1

local function close(a, b) return math.abs(a - b) < 0.02 end
local function isOldGreen(s)
    return close(s:getRed(), OLD_GREEN[1]) and close(s:getGreen(), OLD_GREEN[2]) and close(s:getBlue(), OLD_GREEN[3])
end

local function styleSymbol(s)
    local c = Site.MAP_RED
    s:setRGBA(c[1], c[2], c[3], 1.0)
    s:setAnchor(0.5, 1.0)
    s:setScale(Site.MAP_SYMBOL_SCALE)
    s:setApplyZoom(false)
end

local function styleNote(s)
    local c = Site.MAP_RED
    s:setRGBA(c[1], c[2], c[3], 1.0)
    s:setAnchor(0.5, 0.0)
    s:setScale(Site.MAP_NOTE_SCALE)
    s:setApplyZoom(false)
end

-- Multijoueur : une marque partagée par un autre joueur ne se modifie pas (filtre de l'outil d'édition du jeu).
local function canRedo(s)
    return not (isClient() and s:isShared() and not s:canClientModify())
end

-- Multijoueur : une marque partagée modifiée est envoyée au serveur, qui la renvoie aux joueurs qui la voient.
local function sendIfShared(api, s)
    if isClient() and s:isShared() then api:sendModifySymbol(s) end
end

-- Les notes « Zone Juliette » de la carte : { note, x, y } avec x, y le point du site.
local function siteNotes(api)
    local out = {}
    for i = 0, api:getSymbolCount() - 1 do
        local s = api:getSymbolByIndex(i)
        if s:isText() and s:getUntranslatedText() == Site.MAP_NOTE then
            local dy = 0
            if s:isApplyZoom() then dy = Site.MAP_OLD_NOTE_DY end
            table.insert(out, { note = s, x = s:getWorldX(), y = s:getWorldY() - dy })
        end
    end
    return out
end

-- La marque du site est-elle déjà sur la carte ? Notre symbole dans une de nos couleurs, ou notre note : jusqu'à la 0.7.1,
-- n'importe quel symbole du joueur à moins de 3 cases passait pour elle, et rien n'était ajouté.
local function hasMarker(api, x, y)
    for i = 0, api:getSymbolCount() - 1 do
        local s = api:getSymbolByIndex(i)
        local c = Site.MAP_RED
        if s:isTexture() and s:getSymbolID() == Site.MAP_SYMBOL and math.abs(s:getWorldX() - x) < 3
            and math.abs(s:getWorldY() - y) < 3 and (isOldGreen(s)
                or (close(s:getRed(), c[1]) and close(s:getGreen(), c[2]) and close(s:getBlue(), c[3]))) then
            return true
        end
    end
    for _, m in ipairs(siteNotes(api)) do
        if math.abs(m.x - x) < 3 and math.abs(m.y - y) < 3 then return true end
    end
    return false
end

-- Refait en rouge les marques vertes d'avant la 0.6.1. Retourne le nombre de symboles refaits.
function Site.upgradeMarks(api)
    api = api or symbolsApi()
    if not api then return 0 end
    local n = 0
    for _, m in ipairs(siteNotes(api)) do
        for i = 0, api:getSymbolCount() - 1 do
            local s = api:getSymbolByIndex(i)
            if s:isTexture() and s:getSymbolID() == Site.MAP_SYMBOL and s:isApplyZoom() and isOldGreen(s)
                and math.abs(s:getWorldX() - m.x) < 3 and math.abs(s:getWorldY() - m.y) < 3 and canRedo(s) then
                styleSymbol(s)
                sendIfShared(api, s)
                n = n + 1
            end
        end
        local note = m.note
        if note:isApplyZoom() and isOldGreen(note) and canRedo(note) then
            note:setPosition(m.x, m.y)
            styleNote(note)
            sendIfShared(api, note)
            n = n + 1
        end
    end
    return n
end

-- Le cercle autour du camp, sur la carte du monde ouverte : retire ceux posés avant par le mod, puis en pose un autour
-- de chaque note « Zone Juliette ». Retourne le nombre de cercles.
local ring = { inst = nil, list = {} }
function Site.refreshRing()
    local inst = ISWorldMap_instance
    if not (inst and inst.mapAPI) then return 0 end
    local markers = inst.mapAPI:getMarkersAPI()
    if ring.inst == inst then
        for _, mk in ipairs(ring.list) do markers:removeMarker(mk) end
    end
    ring.inst, ring.list = inst, {}
    local api = inst.mapAPI:getSymbolsAPIv2()
    Site.upgradeMarks(api)
    local c = Site.MAP_RED
    for _, m in ipairs(siteNotes(api)) do
        local mk = markers:addGridSquareMarker(m.x, m.y, Site.MAP_RING_R, c[1], c[2], c[3], 1.0)
        mk:setMinScreenRadius(Site.MAP_RING_MIN_PX)
        mk:setBlink(false)
        table.insert(ring.list, mk)
    end
    return #ring.list
end

function Site.markMap(player, info)
    if not info or not info.x or not info.y then return false end
    local x, y = info.x, info.y
    local api = symbolsApi()
    if api then
        Site.upgradeMarks(api)
        if not hasMarker(api, x, y) then
            styleSymbol(api:addTexture(Site.MAP_SYMBOL, x, y))
            styleNote(api:addUntranslatedText(Site.MAP_NOTE, "text-note", x, y))
        end
        if ISWorldMap_instance and ISWorldMap_instance:isVisible() then Site.refreshRing() end
    end
    local mapAllowed = true
    if ISWorldMap and ISWorldMap.IsAllowed then mapAllowed = ISWorldMap.IsAllowed() end
    if player then
        if mapAllowed and api then
            HaloTextHelper.addGoodText(player, getText("IGUI_KV_SiteMarked"))
        else
            player:Say(getText("IGUI_KV_SiteNoMap", getText(Site.descriptionKey(info.id))))
        end
    end
    return true
end

-- Le cercle à chaque ouverture de la carte du monde (une fois, même si ce fichier est relu).
local function ringOnOpen()
    local okRing, err = pcall(Site.refreshRing)
    if not okRing then print("[KnoxVisitor] map ring: " .. tostring(err)) end
end
if ISWorldMap and ISWorldMap.ShowWorldMap and not ISWorldMap.KV_ringHook then
    local showWorldMap = ISWorldMap.ShowWorldMap
    ISWorldMap.ShowWorldMap = function(...)
        local r = showWorldMap(...)
        ringOnOpen()
        return r
    end
    ISWorldMap.KV_ringHook = true
end

-- Les marques d'avant, refaites dès le début de la partie (premier instant de jeu : la carte du joueur est lue).
local function upgradeOnStart()
    Events.OnTick.Remove(upgradeOnStart)
    local okUp, err = pcall(Site.upgradeMarks)
    if not okUp then print("[KnoxVisitor] map upgrade: " .. tostring(err)) end
end
Events.OnGameStart.Add(function() Events.OnTick.Add(upgradeOnStart) end)

-- Le joueur local qui a cet identifiant réseau (le serveur répond à une connexion, qui peut avoir plusieurs
-- joueurs en écran partagé).
local function localPlayer(onlineID)
    local first = nil
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p then
            first = first or p
            if onlineID == nil or p:getOnlineID() == onlineID then return p end
        end
    end
    return first
end

-- Pas de site dans ce monde : le personnage le dit.
function Site.sayNoSite(player)
    if player then player:Say(getText("IGUI_KV_SiteNone")) end
end

-- Multijoueur : le serveur vient de mettre le Rayon (ou la Lame) du Visiteur dans l'inventaire de ce joueur, à la
-- caisse K-7 : « Vous trouvez ... dans la caisse K-7 » au-dessus de lui (HaloTextHelper, comme IGUI_KV_SiteMarked).
function Site.sayFound(player, relic)
    local key = Site.FOUND_TEXT and Site.FOUND_TEXT[relic]
    if not player or not key then return false end
    HaloTextHelper.addGoodText(player, getText(key))
    return true
end

-- Coupe l'érosion des cases listées (x1, y1, x2, y2, ...) qui sont chargées chez ce joueur.
function Site.erosionOff(args)
    local list = args and args.list
    if type(list) ~= "table" then return 0 end
    local cell = getCell()
    local n = 0
    for i = 1, #list - 1, 2 do
        local sq = cell:getGridSquare(list[i], list[i + 1], args.z or 0)
        if sq then
            sq:disableErosion()
            n = n + 1
        end
    end
    return n
end

local function onServerCommand(module, command, args)
    if module ~= Site.MODULE or type(args) ~= "table" then return end
    if command == "erosionOff" then
        Site.erosionOff(args)
        return
    end
    if command == "siteNone" then
        Site.sayNoSite(localPlayer(args.onlineID))
        return
    end
    if command == "relicFound" then
        Site.sayFound(localPlayer(args.onlineID), args.relic)
        return
    end
    if command ~= "siteReveal" then return end
    if not args.x or not args.y then return end
    Site.known = { id = args.id, x = args.x, y = args.y, z = args.z or 0 }
    Site.markMap(localPlayer(args.onlineID), Site.known)
end

Events.OnServerCommand.Add(onServerCommand)
