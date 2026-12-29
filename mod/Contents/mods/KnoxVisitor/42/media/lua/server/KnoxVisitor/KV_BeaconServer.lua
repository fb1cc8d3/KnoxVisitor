-- Knox Visitor 0.5.0 : la balise de détresse du copilote de WHIPPOORWILL 2, côté serveur (et solo). Partie commune et
-- radios qui vont jusqu'à 243,0 MHz : shared/KnoxVisitor/KV_Beacon.lua ; le « chaud et froid » : client/KnoxVisitor/
-- KV_BeaconClient.lua.
--
-- En multijoueur, les fichiers de server/ tournent aussi chez les joueurs : ce fichier s'arrête tout de suite chez eux.
-- Le serveur décide de tout ; les joueurs ne font qu'afficher.
--
-- 1. La chaîne de radio (vérifié avec dev/jdis.py, jeu 42.22.2). Comme la chaîne d'urgence du jeu
--    (media/lua/server/radio/ISDynamicRadio.lua) : à l'événement OnLoadRadioScripts, une DynamicRadioChannel (nom,
--    243000, ChannelCategory.Military, uuid fixe) est ajoutée par RadioScriptManager.AddChannel(chaîne, false) (qui ne
--    fait rien si la fréquence est déjà prise : @4-24 ; on relit donc la chaîne par getRadioChannel(uuid)).
--    - L'événement part dans ZomboidRadio.Init (@327-347) sur le serveur et en solo, à CHAQUE chargement d'un monde
--      (nouveau ou non : le second argument dit seulement « nouveau ») ; chez un joueur en multijoueur, Init s'arrête
--      avant (@57-93 : il demande les noms des chaînes au serveur). Les chaînes ne sont pas dans la sauvegarde
--      (ZomboidRadio.Load / RadioScriptManager.Load ne lisent que l'état des chaînes déjà enregistrées, et
--      DynamicRadioChannel.LoadAiringBroadcast ne fait rien) : une partie commencée avant la 0.5.0 a la chaîne dès son
--      prochain chargement.
--    - Diffusion : RadioChannel.update (@0-293) lit la ligne suivante de son RadioBroadCast et l'envoie par
--      ZomboidRadio.SendTransmission : en solo aux appareils du joueur, sur un serveur à ses appareils ET à tous les
--      joueurs (GameServer.sendIsoWaveSignal @39-111, paquet WaveSignal, que chaque joueur distribue à ses propres
--      appareils réglés sur 243000 : WaveSignalPacket.processClient -> DistributeTransmission). Après la dernière ligne,
--      la chaîne n'a plus d'émission (@42-67) : le serveur en pose une nouvelle chaque minute de jeu s'il n'y en a pas.
--    - Une ligne dure longueur / 10 secondes, entre 1,5 et 5 (RadioChannel.update @201-277, minmod 1,5, maxmod 5).
--    - Le nom vient du serveur, dans sa langue (en solo, celle du joueur) : traduction du jeu, sinon nos fichiers
--      Translate lus par le serveur (0.5.4), sinon texte anglais de repli (0.5.2, S.text). La chaîne n'est créée que
--      si l'option « Site du crash » est active au chargement (les options sont lues avant : IsoWorld.init @2154,
--      ZomboidRadio.Init @2839 ; le ModData global, lui, vient après, @2863).
-- 2. La place du copilote, une par monde : à 250 à 500 cases du centre du site, choisie parmi les points vérifiés sur la
--    carte vanilla par dev/cartes/balise.py (KV_BeaconSpots.lua, jusqu'à 8 par endroit), selon le nombre du monde
--    (KnoxVisitor.Site.server.worldNumber : graine, sinon nom de la sauvegarde) : le même à chaque chargement, même
--    après un arrêt brutal. Un point qui a des pièces de bâtiment autour de lui (mod de carte) est sauté
--    (IsoMetaGrid.countRoomsIntersecting, comme Site.spotProblem). Pas de site (option coupée avant la construction) :
--    pas de balise.
-- 3. Les objets, posés une fois, quand toute la fenêtre de 13 x 13 cases autour du point est chargée (un joueur
--    passe près) : la première case qui convient dans un ordre fixe en spirale (comme le pilote, KV_PilotServer.lua) ;
--    case propre (herbe, terre, plantes basses) d'abord, sinon une case naturelle avec un arbre ou un buisson. Le
--    drapeau du ModData global et la marque KV_beacon de la case (enregistrée avec la carte) sont posés AVANT les objets :
--    jamais deux fois, même après un arrêt brutal (la marque passe à 2 quand la balise est ramassée : après un arrêt
--    brutal qui a perdu le ModData global, la balise redevient muette dès que la case est relue). AddWorldInventoryItem(objet, x, y, h) les envoie aux joueurs
--    (IsoGridSquare.AddWorldInventoryItem @0-10 -> transmit vrai -> @533-546 transmitCompleteItemToClients).
--    La voile pliée (« Parachute à replier » de Knox Parachute s'il est actif, sinon un drap du jeu), la trousse en rang
--    du plus grand au plus petit, la balise posée sur la voile. Pas de corps, pas de papier.
-- 4. La fin du signal : chaque minute de jeu, le serveur regarde l'inventaire des joueurs (comme le service des Rayons
--    du Visiteur, KV_SiteServer.lua) ; dès qu'un joueur a la balise, elle est « trouvée » pour tout le monde. La pile
--    meurt aussi au bout de l'option « Pile de la balise » (jours de jeu depuis la mise en route de la balise, b.since,
--    en heures getWorldAgeHours). Elle est aussi « trouvée » si elle n'est plus sur sa case chargée (glissée du sol dans
--    un coffre : S.checkGone). Les deux sont définitifs.
-- 5. Multijoueur : l'état public { on, x, y, seq } part à tous les joueurs à chaque changement (seq croissant), et à un
--    joueur qui le demande en arrivant (« beaconHello »). En solo, le joueur le lit directement (B.server.state).
-- Kahlua : pas de next(), pas de goto, pas de math.random ; chaînes ASCII seulement.

if isClient() then return end

require "KnoxVisitor/KV_Site"
require "KnoxVisitor/KV_Beacon"
require "KnoxVisitor/KV_BeaconSpots"

local KV = KnoxVisitor
local Site = KV.Site
local B = KV.Beacon

local S = {}
B.server = S

S.ZONE_HALF = 6                                 -- fenêtre de 13 x 13 cases (comme le pilote)
S.ROOM_R = 30                                   -- pièces de bâtiment cherchées à 30 cases autour d'un point
S.CANOPY_KP = "KnoxParachute.ParachuteUsed"     -- Knox Parachute : « Parachute à replier » (voile en vrac)
S.CANOPY = "Base.Sheet"                         -- sans Knox Parachute : un drap plié du jeu
-- La trousse de survie, du plus grand au plus petit (objets du jeu 42.22.2 : media/scripts/generated/items).
S.KIT = { "Base.FirstAidKit_Military", "Base.CanteenMilitary", "Base.HandTorch", "Base.HuntingKnife",
          "Base.Matches", "Base.Whistle" }
S.KIT_X = { 0.12, 0.27, 0.42, 0.56, 0.70, 0.84 } -- en rang, d'ouest en est, au sud de la case
S.KIT_Y = 0.80
S.CANOPY_AT = { 0.42, 0.36, 0.0 }               -- la voile pliée, au nord de la case
S.BEACON_AT = { 0.42, 0.36, 0.1 }               -- la balise, posée dessus
S.RADIO_LINES = 6                               -- lignes d'une émission de la balise
S.RADIO_COLOR = { 0.75, 0.75, 0.75 }
-- Ce qui peut rester sur une case « propre » (comme le pilote, P.VEGETATION) ; un arbre ou une autre plante haute
-- (SOFT) la rend « seconde chance » ; tout autre objet la rend impropre.
S.VEGETATION = { "vegetation_foliage", "vegetation_groundcover", "e_", "f_bushes", "d_plants", "d_generic",
                 "blends_grassoverlays", "blends_natural", "d_floorleaves" }

local function log(msg)
    print("[KnoxVisitor] beacon: " .. tostring(msg))
end
S.log = log

local function startsWithAny(name, list)
    for _, p in ipairs(list) do
        if string.sub(name, 1, #p) == p then return true end
    end
    return false
end

local function nowHours()
    return getGameTime():getWorldAgeHours()
end

-- 0.5.2 : un serveur dédié n'a pas les textes des mods quand la chaîne est créée (« Missing translation
-- "IGUI_KV_BeaconChannel" » et « "IGUI_KV_BeaconRadio" » dans son journal, essai local du 05/12/2026) : getText rend
-- alors la clé, que les joueurs voyaient telle quelle dans la liste des chaînes et sur la radio. Repli : le texte
-- anglais de Translate/EN/IG_UI.json.
-- 0.5.4 : un serveur (dédié ou hébergé) ne charge JAMAIS les traductions des mods ; le nom de la chaîne et le texte
-- de la radio étaient donc en anglais pour tout le monde. Comme Dragon Bloodline 0.10.0 (DBL_Radio.lua, Radio.text,
-- vérifié sur serveur dédié et en partie hébergée le 06/12/2026) : le serveur lit lui-même nos fichiers
-- Translate/<langue>/IG_UI.json (getModFileReader, chemin depuis le dossier 42 du mod). La langue d'un serveur dédié
-- est celle de Java (-Duser.language=fr -Duser.country=FR), pas options.ini ; en partie hébergée, celle de l'hôte.
-- Tous les joueurs voient la chaîne dans la langue du serveur (le nom part du serveur : ZomboidRadio.Init @57-93).
-- Une langue que nous n'avons pas : anglais. dev/test_balise.lua vérifie que S.LANGS est la liste de nos dossiers
-- Translate.
S.MOD_ID = "KnoxVisitor"
S.TRANSLATE = "media/lua/shared/Translate/"
S.LANGS = { EN = true, FR = true, ES = true, ES_CL = true, ES_MX = true, AR = true, PTBR = true, RU = true, CN = true }

-- La langue de cette machine (Translator.getLanguage : « FR », « ES_MX »…), « EN » si on ne la connaît pas.
function S.lang()
    local ok, l = pcall(function() return tostring(Translator.getLanguage():name()) end)
    if ok and type(l) == "string" and l ~= "" and l ~= "nil" then return l end
    return "EN"
end

-- Un objet JSON plat « { "clé": "texte", … } » (nos fichiers de traduction) en table. Comprend \" \\ \n \t.
function S.parseJson(s)
    local t, i = {}, 1
    while true do
        local _, b, k = s:find('"([^"\\]+)"%s*:%s*"', i)
        if not b then break end
        local parts, j = {}, b + 1
        while true do
            local q = s:find('[\\"]', j)
            if not q then return t end
            parts[#parts + 1] = s:sub(j, q - 1)
            if s:sub(q, q) == '"' then j = q + 1; break end
            local e = s:sub(q + 1, q + 1)
            parts[#parts + 1] = (e == "n" and "\n") or (e == "t" and "\t") or e
            j = q + 2
        end
        t[k] = table.concat(parts)
        i = j
    end
    return t
end

-- Nos textes d'une langue, lus une fois dans le fichier du mod, ou nil si le fichier manque.
function S.own(lang)
    S.OWN = S.OWN or {}
    if S.OWN[lang] == nil then
        local ok, t = pcall(function()
            local r = getModFileReader(S.MOD_ID, S.TRANSLATE .. lang .. "/IG_UI.json", false)
            if not r then return nil end
            local lines = {}
            while true do
                local l = r:readLine()
                if l == nil then break end
                lines[#lines + 1] = l
            end
            r:close()
            return S.parseJson(table.concat(lines, "\n"))
        end)
        S.OWN[lang] = (ok and type(t) == "table") and t or false
    end
    return S.OWN[lang] or nil
end

-- Le texte d'une clé : la traduction chargée par le jeu (solo ; getTextOrNull n'écrit pas « Missing translation »),
-- sinon nos fichiers dans la langue de cette machine (serveur), sinon le texte anglais de repli.
function S.text(key, fallback)
    local ok, t = pcall(function() return getTextOrNull(key) end)
    if ok and type(t) == "string" and t ~= "" and t ~= key then return t end
    local lang = S.lang()
    if lang ~= "EN" and S.LANGS[lang] then
        local own = S.own(lang)
        if own and type(own[key]) == "string" and own[key] ~= "" then return own[key] end
    end
    return fallback
end

-- Le ModData global du site (KV_SiteServer.lua, S.data) ; la balise y vit dans d.beacon. KV_SiteServer.lua est chargé
-- après ce fichier (ordre alphabétique) : on ne le lit qu'au moment où il sert.
function S.siteData()
    local srv = Site.server
    if not srv or type(srv.data) ~= "function" then return nil end
    return srv.data()
end

-- Y a-t-il un site ? Comme KnoxVisitor.Site.server.info : un endroit tiré, et le site commencé ou l'option active.
function S.allowed(d)
    return d ~= nil and d.spot ~= nil and (d.started == true or Site.enabled())
end

---------------------------------------------------------------------------------------------------
-- 1. La chaîne de radio.
S.channel = nil
S.broadcasts = 0

-- 0.5.1 : la chaîne est créée même si l'option « Site du crash » est coupée : un site déjà commencé garde sa balise
-- (S.allowed) et doit pouvoir émettre ; sans site, la chaîne reste muette (S.updateRadio(S.active(d))).
function S.registerChannel(scriptManager)
    local ch = DynamicRadioChannel.new(S.text("IGUI_KV_BeaconChannel", "Distress beacon"), B.FREQ, ChannelCategory.Military, B.UUID)
    scriptManager:AddChannel(ch, false)
    local got = scriptManager:getRadioChannel(B.UUID)
    if got then
        S.channel = got
        log("channel 243.0 MHz registered (" .. B.UUID .. ")")
    else
        S.channel = nil
        log("243.0 MHz already used by another channel: no beacon channel (the hot and cold still works)")
    end
    return S.channel
end

function S.onLoadRadioScripts(scriptManager, isNewGame)
    local ok, err = pcall(S.registerChannel, scriptManager)
    if not ok then log("channel error: " .. tostring(err)) end
end

function S.makeBroadcast()
    S.broadcasts = S.broadcasts + 1
    local bc = RadioBroadCast.new("KV-BCN-" .. tostring(S.broadcasts), -1, -1)
    local text = S.text("IGUI_KV_BeaconRadio", "beep... ... beep... ... beep...")
    local c = S.RADIO_COLOR
    for _ = 1, S.RADIO_LINES do
        bc:AddRadioLine(RadioLine.new(text, c[1], c[2], c[3]))
    end
    return bc
end

-- Une émission tant que la balise bipe ; plus rien dès qu'elle se tait.
function S.updateRadio(on)
    local ch = S.channel
    if ch == nil then return end
    if on then
        if ch:getAiringBroadcast() == nil then ch:setAiringBroadcast(S.makeBroadcast()) end
    elseif ch:getAiringBroadcast() ~= nil then
        ch:setAiringBroadcast(nil)
    end
end

---------------------------------------------------------------------------------------------------
-- 2. La place du copilote.

-- Les points possibles d'un endroit (dev/cartes/balise.py), ou nil.
function S.candidates(spotId)
    local all = KV.BeaconSpots
    return all and all[spotId] or nil
end

-- Des pièces de bâtiment autour du point ? (mod de carte) ; grille absente ou lecture impossible : non.
function S.roomsNear(grid, c)
    if grid == nil then return false end
    local r = S.ROOM_R
    local ok, n = pcall(function()
        return grid:countRoomsIntersecting(c.x - r, c.y - r, 2 * r + 1, 2 * r + 1)
    end)
    n = ok and tonumber(n) or nil
    return n ~= nil and n > 0
end

-- Le point du monde : le premier sans pièces de bâtiment, en partant de celui que donne le nombre du monde. Rend le
-- point et son numéro, ou nil.
function S.pickTarget(d)
    local list = S.candidates(d.spot)
    if not list or #list == 0 then return nil end
    local srv = Site.server
    local n = srv and type(srv.worldNumber) == "function" and srv.worldNumber() or nil
    local start = 1
    if n then start = KV.hash(n, string.byte(tostring(d.spot), 1) or 0, 243) % #list + 1 end
    local grid = srv and type(srv.metaGrid) == "function" and srv.metaGrid() or nil
    for k = 0, #list - 1 do
        -- pz-modkit: ignore kahlua-modulo -- start vaut 1 à #list + 1 et k va de 0 à #list - 1 : la somme n'est jamais négative
        local i = (start - 1 + k) % #list + 1
        if not S.roomsNear(grid, list[i]) then return list[i], i end
        log(string.format("spot %s point %d (%d,%d) skipped: building rooms around (map mod?)", tostring(d.spot), i,
            list[i].x, list[i].y))
    end
    log("every point has building rooms around: first one kept")
    return list[start], start
end

-- Le point, choisi une fois (et retrouvé le même après un arrêt brutal : même monde, même calcul).
function S.ensureTarget(d)
    local b = d.beacon
    if b and b.tx then return b end
    local c, i = S.pickTarget(d)
    if not c then
        log("no point for spot " .. tostring(d.spot))
        return nil
    end
    d.beacon = b or {}
    b = d.beacon
    b.spot, b.index, b.tx, b.ty, b.tz = d.spot, i, c.x, c.y, 0
    b.seq = b.seq or 0
    b.since = b.since or nowHours()
    log(string.format("copilot's point for spot %s: %d,%d (point %d of %d, %d squares from the site)", tostring(d.spot),
        c.x, c.y, i, #S.candidates(d.spot), c.d or 0))
    return b
end

---------------------------------------------------------------------------------------------------
-- 3. Les objets.

-- Les décalages de la fenêtre, du centre vers les bords ; à distance égale, par dy puis dx : ordre fixe.
local function spiralOffsets(half)
    local list = {}
    for dy = -half, half do
        for dx = -half, half do
            table.insert(list, { dx, dy, dx * dx + dy * dy })
        end
    end
    table.sort(list, function(a, b)
        if a[3] ~= b[3] then return a[3] < b[3] end
        if a[2] ~= b[2] then return a[2] < b[2] end
        return a[1] < b[1]
    end)
    return list
end
S.SPIRAL = spiralOffsets(S.ZONE_HALF)

-- Lire une case : nil (pas chargée) ; "ours" (déjà marquée) ; "ok" (sol naturel en plein air, hors d'une pièce, pas
-- d'eau, pas une case du site, rien que de la végétation basse, pas de véhicule) ; "tree" (pareil, mais avec un arbre
-- ou une plante haute) ; "no" (sinon).
function S.look(x, y, z)
    local sq = getCell():getGridSquare(x, y, z)
    if sq == nil then return nil end
    local md = sq:hasModData() and sq:getModData() or nil
    if md and md.KV_beacon then return "ours" end
    if md and md.KV_sq then return "no" end
    local floor = sq:getFloor()
    if floor == nil or not sq:isOutside() or sq:getRoom() ~= nil or sq:isWaterSquare() then return "no" end
    local fs = floor:getSprite()
    local fname = fs and fs:getName()
    if not fname or string.sub(fname, 1, 15) ~= "blends_natural_" then return "no" end
    local state = "ok"
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local obj = objects:get(i)
        if obj ~= floor then
            local s = obj:getSprite()
            local n = s and s:getName()
            if instanceof(obj, "IsoTree") or (n and string.sub(n, 1, 16) == "vegetation_trees") then
                state = "tree"
            elseif not n or not startsWithAny(n, S.VEGETATION) then
                return "no"
            end
        end
    end
    if sq:getVehicleContainer() ~= nil then return "no" end
    return state
end

-- Choisit la case autour de (cx, cy). Rend { x, y, z } ; ou nil, "wait" (une case pas chargée) ; ou nil, "ours", case
-- marquée ; ou nil, "none" (aucune case).
function S.choose(cx, cy, cz, look)
    local states = {}
    for i, o in ipairs(S.SPIRAL) do
        local s = look(cx + o[1], cy + o[2], cz)
        if s == nil then return nil, "wait" end
        if s == "ours" then return nil, "ours", { x = cx + o[1], y = cy + o[2], z = cz } end
        states[i] = s
    end
    for _, want in ipairs({ "ok", "tree" }) do
        for i, o in ipairs(S.SPIRAL) do
            if states[i] == want then return { x = cx + o[1], y = cy + o[2], z = cz } end
        end
    end
    return nil, "none"
end

S.REAL = "KV_copilot"
local function addAt(sq, fullType, pos)
    local item = instanceItem(fullType)
    if not item then return nil end
    if fullType == B.ITEM then item:getModData()[S.REAL] = true end
    KV.layDown(sq, item, pos[1], pos[2], pos[3])
    return item
end

-- Pose la voile, la trousse et la balise : drapeau et marque AVANT les objets.
-- S.REAL : la balise du copilote (S.checkFound ne croit qu'elle).
function S.place(d, spot)
    local sq = getCell():getGridSquare(spot.x, spot.y, spot.z)
    if sq == nil then return false end
    local b = d.beacon
    b.placed, b.x, b.y, b.z, b.placedAt = true, spot.x, spot.y, spot.z, nowHours()
    sq:getModData().KV_beacon = 1
    local canopy = getScriptManager():FindItem(S.CANOPY_KP) and S.CANOPY_KP or S.CANOPY
    local n = 0
    if addAt(sq, canopy, S.CANOPY_AT) then n = n + 1 end
    for i, t in ipairs(S.KIT) do
        if addAt(sq, t, { S.KIT_X[i], S.KIT_Y, 0 }) then n = n + 1 end
    end
    if addAt(sq, B.ITEM, S.BEACON_AT) then n = n + 1 end
    b.items = n
    log(string.format("copilot's things at %d,%d (window %d,%d): canopy %s, %d kit items, beacon; %d objects", spot.x,
        spot.y, b.tx, b.ty, canopy, #S.KIT, n))
    return true
end

function S.tryPlace(d)
    local b = d.beacon
    if not b or b.placed or not b.tx then return end
    local spot, why, at = S.choose(b.tx, b.ty, b.tz or 0, S.look)
    if spot then
        S.place(d, spot)
    elseif why == "ours" then
        b.placed, b.recovered, b.x, b.y, b.z = true, true, at.x, at.y, at.z
        log(string.format("copilot's things already in the world at %d,%d (marked square): nothing placed", at.x, at.y))
        -- marque 2 : la balise avait été ramassée (S.markFound) avant que le ModData global soit perdu
        local sq = getCell():getGridSquare(at.x, at.y, at.z)
        if sq and sq:getModData().KV_beacon == 2 and not b.found then
            b.found, b.foundBy = true, "?"
            log("the marked square says the beacon was already picked up: silent")
        end
    elseif why == "none" then
        b.placed, b.none = true, true
        log(string.format("no free square in the window around %d,%d: nothing placed", b.tx, b.ty))
    end
end

---------------------------------------------------------------------------------------------------
-- 4. La fin du signal.

function S.markFound(d, player)
    local b = d.beacon
    if b.found then return end
    b.found, b.foundAt = true, nowHours()
    b.foundBy = player and tostring(player:getUsername()) or "?"
    local x, y, z = b.x or b.tx, b.y or b.ty, b.z or 0
    local sq = getCell():getGridSquare(x, y, z)
    if sq then sq:getModData().KV_beacon = 2 end
    log("beacon picked up by " .. b.foundBy .. ": the signal stops for everyone")
end

-- Un joueur a la balise dans son inventaire (ou dans un sac qu'il porte) ? 0.7.5 : celle du copilote, marquée à la pose.
-- Une balise créée par un administrateur, à l'autre bout de la carte, éteignait la vraie pour toujours. Celle posée par
-- une version d'avant n'a pas la marque : S.checkGone la lui donne, ou voit qu'elle est partie.
function S.checkFound(d)
    local srv = Site.server
    if not srv or type(srv.players) ~= "function" then return end
    for _, p in ipairs(srv.players()) do
        local inv = p:getInventory()
        local l = inv and inv:getAllTypeRecurse(B.ITEM)
        for i = 0, l and l:size() - 1 or -1 do
            if l:get(i):getModData()[S.REAL] then return S.markFound(d, p) end
        end
    end
end

-- 0.5.1 : la pile compte depuis la mise en route de la balise (b.since), pas depuis le début de la partie : une
-- sauvegarde plus vieille que l'option quand la balise arrive (mise à jour en 0.5.0) l'avait déjà morte. Une balise
-- d'avant la 0.5.1 n'a pas b.since : on le pose à son premier contrôle.
-- 0.5.1 : la balise n'est plus sur sa case (glissée du sol directement dans un coffre, une caisse ou une autre
-- case : ISTransferAction ne la fait jamais passer par un inventaire). Seulement quand la case est chargée, où ses
-- objets au sol le sont aussi.
function S.checkGone(d)
    local b = d.beacon
    if not b.placed or b.none or b.x == nil then return end
    local sq = getCell():getGridSquare(b.x, b.y, b.z or 0)
    if sq == nil then return end
    local objs = sq:getWorldObjects()
    for i = 0, objs:size() - 1 do
        local item = objs:get(i):getItem()
        if item and item:getFullType() == B.ITEM then
            item:getModData()[S.REAL] = true              -- posée avant la 0.7.5
            return KV.keepOnGround(objs:get(i))           -- posée avant la 0.7.3
        end
    end
    log("beacon no longer on its square: taken away")
    S.markFound(d, nil)
end

function S.checkBattery(d)
    local b = d.beacon
    if b.since == nil then b.since = nowHours() end
    local days = B.batteryDays()
    if days <= 0 then return end
    if nowHours() - (tonumber(b.since) or 0) >= days * 24 then
        d.beacon.dead, d.beacon.deadAt = true, nowHours()
        log(string.format("battery dead after %d days (option): the signal stops", days))
    end
end

---------------------------------------------------------------------------------------------------
-- 5. L'état public et le réseau.

-- La balise bipe-t-elle ?
function S.active(d)
    local b = d and d.beacon
    return b ~= nil and b.tx ~= nil and not b.found and not b.dead and S.allowed(d)
end

-- { on, x, y, seq } : ce que les joueurs reçoivent (la place exacte une fois les objets posés).
function S.publicState(d)
    local b = d and d.beacon
    local seq = b and b.seq or 0
    if not S.active(d) then return { on = false, seq = seq } end
    return { on = true, x = b.x or b.tx, y = b.y or b.ty, seq = seq }
end

-- Pour le joueur en solo (client/KnoxVisitor/KV_BeaconClient.lua).
function S.state()
    return S.publicState(S.siteData())
end

S.lastKey = nil
local function stateKey(st)
    return tostring(st.on) .. "|" .. tostring(st.x) .. "|" .. tostring(st.y)
end

-- Un changement : seq + 1 (enregistré avec le site), envoyé à tous les joueurs.
function S.publish(d)
    local st = S.publicState(d)
    local key = stateKey(st)
    if key == S.lastKey then return end
    local first = S.lastKey == nil
    S.lastKey = key
    if d.beacon and not (first and not st.on) then
        d.beacon.seq = (d.beacon.seq or 0) + 1
        st.seq = d.beacon.seq
    end
    if isServer() then sendServerCommand(Site.MODULE, B.CMD_STATE, st) end
end

---------------------------------------------------------------------------------------------------
-- Chaque minute de jeu.
function S.update()
    local d = S.siteData()
    if d == nil or d.spot == nil then return end
    if S.allowed(d) then
        local b = S.ensureTarget(d)
        if b then
            if not b.found then S.checkFound(d) end
            if not b.found then S.checkGone(d) end
            if not b.found and not b.dead then S.checkBattery(d) end
            if not b.placed then S.tryPlace(d) end
        end
    end
    S.publish(d)
    S.updateRadio(S.active(d))
end

S.errorLogged = false
function S.everyMinute()
    local ok, err = pcall(S.update)
    if not ok and not S.errorLogged then
        S.errorLogged = true
        log("error: " .. tostring(err))
    end
end

-- « beaconHello » : un joueur qui arrive demande l'état ; réponse à lui seul.
function S.onClientCommand(module, command, player, args)
    if module ~= Site.MODULE or command ~= B.CMD_HELLO or player == nil then return end
    sendServerCommand(player, Site.MODULE, B.CMD_STATE, S.publicState(S.siteData()))
end

Events.OnLoadRadioScripts.Add(S.onLoadRadioScripts)
KV.everyMinute(S.everyMinute)
Events.OnClientCommand.Add(S.onClientCommand)
