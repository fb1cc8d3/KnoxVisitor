-- Knox Visitor 0.3.0 : le pilote, côté serveur (et solo).
--
-- UN zombie par monde, un aviateur de l'armée (tenue KV_Pilot de media/clothing/clothing.xml : combinaison de vol,
-- casque de vol, plaque d'identité ; objets du jeu seulement), pas très loin du site du crash. À sa mort, son
-- inventaire contient UN parachute de Knox Parachute, plié et prêt à servir (KnoxParachute.Parachute).
-- Seulement avec Knox Parachute (lien doux : Knox Visitor marche seul) : sans lui, le pilote n'est pas créé (rien à
-- lui donner) ; le contrôle reste en attente, à peu de frais, et le pilote vient si Knox Parachute est ajouté plus tard
-- à la partie.
--
-- En multijoueur, les fichiers de server/ tournent aussi chez les joueurs : ce fichier s'arrête tout de suite chez
-- eux. Le serveur choisit la case, crée le zombie et ajoute le parachute à sa mort ; le jeu envoie le reste :
--   - le zombie : addZombiesInOutfit sur le serveur, comme pour les soldats du site (0.7.1 : forme longue, avec la santé du jeu)
--     (KV_SiteServer.lua, S.processSquare) ; les joueurs le reçoivent avec son numéro de tenue (ZombiePacket :
--     outfitId = getPersistentOutfitID) ; 0.4.0 : par KnoxVisitor.Dress.spawn (server/KnoxVisitor/KV_Dress.lua), comme
--     les soldats : habillé AVANT sa fiche de réserve (sinon la fiche garde la tenue 0 en solo, celle de la zone sur un
--     serveur, et un pilote revenu de la réserve par elle n'est plus un pilote), et rhabillé s'il naît nu (sinon
--     getOutfitName() rend nil à sa mort pendant la session : pas de parachute) ;
--   - la mort, sur le serveur et en solo (vérifié avec dev/jdis.py, jeu 42.22.2) : IsoGameCharacter.die @15-27
--     appelle Kill -> IsoZombie.onKilled, qui remplit l'inventaire avec les vêtements de la tenue (DoZombieInventory,
--     @38-45, sauf chez un joueur ; sur un serveur, il habille d'abord le zombie dans sa tenue s'il ne l'est pas
--     encore : DoZombieInventory @15-33, dressInPersistentOutfitID) PUIS lance OnZombieDead (@48-52) : la tenue
--     est donc connue quand l'événement part ; ensuite die @56 fait le cadavre (becomeCorpse),
--     qui reprend cet inventaire (IsoDeadBody.<init> @697-702) ; les joueurs reçoivent le cadavre avec son inventaire
--     (DeadCharacterPacket.writeCharacterInventory @12 -> IsoDeadBody.writeInventory). Le parachute ajouté dans
--     OnZombieDead est donc sur le cadavre, chez tous ;
--   - un zombie qui brûle lance OnZombieDead une fois de plus (IsoGameCharacter.ReduceHealthWhenBurning @229-251),
--     avant DoZombieInventory, qui vide l'inventaire (@36-40) : le parachute n'est ajouté que s'il n'y est pas déjà.
-- 0.5.6 : on reconnaît le pilote au NUMÉRO de sa tenue (KV_Dress.lua, D.isIn), plus à getOutfitName : un objet
-- zombie réutilisé par le jeu garde le nom de tenue de l'ancien zombie, et un habillage en attente de vêtements le laisse
-- vide (trouvé par pz-modkit 0.4.2 ; voir D.numberOfId).
-- On reconnaît le pilote à sa tenue, pas à sa ModData : quand sa case se décharge, le zombie part dans la réserve de
-- la population avec son numéro de tenue (ZombiePopulationManager.removeChunkFromWorld @275-297 et @364-382 :
-- n_addZombie(..., getPersistentOutfitID(), ...)) mais sans sa ModData ; au retour, il est rhabillé dans la même tenue
-- (ZombiePopulationManager.addZombieStanding @210-220 -> VirtualZombieManager.createRealZombieAlways @0-16 ->
-- PersistentOutfits.applyOutfit @64-70 : dressInNamedOutfit(nom de la tenue)), et getOutfitName (le nom de la tenue
-- de son HumanVisual) rend toujours "KV_Pilot".
--
-- Une seule fois par monde :
--   - d.pilot, dans le ModData global du site (KV_SiteServer.lua, S.data), est posé AVANT addZombiesInOutfit ;
--   - la case choisie reçoit la marque KV_pilot dans sa ModData (enregistrée avec la carte : IsoGridSquare.save), AVANT
--     aussi : si le ModData global est perdu dans un arrêt brutal (il n'est enregistré qu'aux sauvegardes complètes),
--     une case marquée dans la fenêtre suffit : rien n'est refait ;
--   - un pilote disparu n'est jamais recréé (la réserve de zombies ne se lit pas en Lua, et le serveur peut supprimer
--     un zombie loin des joueurs).
--
-- La place, « pas très loin de la zone du crash » : une fenêtre de 13 x 13 cases centrée sur le point (-36, -36) du
-- repère du plan du site (u vers l'est, v vers le sud, entrée au sud), tourné comme le site (KV_SitePlan.lua, P.rot,
-- côté de l'entrée de la taille L, le même en S et M) à partir du centre de base de l'endroit (Site.SPOTS) : derrière
-- le site par rapport à l'entrée, à la piste et au poste d'écoute, toujours hors de l'emprise L (contrôlé sur les 27
-- plans par dev/test_pilote.lua). Dans cette fenêtre, la première case qui convient, dans un ordre fixe en spirale
-- depuis le centre : le même choix partout. Toute la fenêtre doit être chargée, sinon on attend la minute suivante.
-- Kahlua : pas de next(), pas de goto, pas de math.random ; chaînes ASCII seulement.

if isClient() then return end

require "KnoxVisitor/KV_Site"
require "KnoxVisitor/KV_SitePlan"
require "KnoxVisitor/KV_SiteRoutes"
require "KnoxVisitor/KV_Dress"

local KV = KnoxVisitor
local Site = KV.Site

local P = {}
Site.Pilot = P

P.OUTFIT = "KV_Pilot"                         -- tenue du zombie (media/clothing/clothing.xml)
P.PARACHUTE = "KnoxParachute.Parachute"       -- Knox Parachute (mod KnoxParachute) : le parachute plié, prêt à servir
P.FEMALE_CHANCE = 15                          -- femmes (%), comme les soldats du site (KV_SitePlan.lua P.ZOMBIE)
P.ZONE_U, P.ZONE_V = -36, -36                 -- centre de la fenêtre, repère local du plan
P.ZONE_HALF = 6                               -- fenêtre de 13 x 13 cases
-- Ce qui peut rester sur la case du pilote : herbe, buissons, plantes, feuilles, branches et cailloux (comme le
-- nettoyage du site, KV_SiteServer.lua REMOVE et SOFT, mais sans les arbres ni les rochers). Tout autre objet (arbre,
-- rocher, minerai, clôture, ce qu'un joueur a posé...) rend la case impropre.
P.VEGETATION = { "vegetation_foliage", "vegetation_groundcover", "e_", "f_bushes", "d_plants", "d_generic",
                 "blends_grassoverlays", "blends_natural", "d_floorleaves" }

local function log(msg)
    print("[KnoxVisitor] pilot: " .. tostring(msg))
end
P.log = log

local function startsWithAny(name, list)
    for _, p in ipairs(list) do
        if string.sub(name, 1, #p) == p then return true end
    end
    return false
end

-- Knox Parachute est-il là ? Son objet suffit (getScriptManager():FindItem rend nil sans le mod). La liste des mods
-- ne change pas en cours de partie : sans Knox Parachute, ce contrôle d'une minute à l'autre ne coûte presque rien.
function P.kpActive()
    return getScriptManager():FindItem(P.PARACHUTE) ~= nil
end

---------------------------------------------------------------------------------------------------
-- 1. La fenêtre et l'ordre des cases.

-- La fenêtre d'un endroit : { x, y, z, half } (centre en coordonnées du monde), ou nil.
function P.zone(spotId)
    local spot = Site.spotById and Site.spotById(spotId)
    local routes = Site.ROUTES and Site.ROUTES[spotId]
    if not spot or not routes or not routes.L or not Site.Plan then return nil end
    local dx, dy = Site.Plan.rot(routes.L.side, P.ZONE_U, P.ZONE_V)
    return { x = spot.x + dx, y = spot.y + dy, z = spot.z or 0, half = P.ZONE_HALF }
end

-- Les décalages de la fenêtre, du centre vers les bords (spirale) ; à distance égale, par dy puis dx : ordre fixe.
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
P.SPIRAL = spiralOffsets(P.ZONE_HALF)

---------------------------------------------------------------------------------------------------
-- 2. Lire une case.
--   nil     : pas chargée (on attend) ;
--   "ours"  : déjà marquée par le pilote (il est déjà venu) ;
--   "ok"    : le pilote peut y naître : sol naturel (herbe, terre) en plein air, hors d'une pièce, pas d'eau, pas une
--             case du site (marque KV_sq), aucun arbre, rien d'autre que de la végétation basse, aucun véhicule ;
--   "no"    : sinon.
function P.look(x, y, z)
    local sq = getCell():getGridSquare(x, y, z)
    if sq == nil then return nil end
    local md = sq:hasModData() and sq:getModData() or nil
    if md and md.KV_pilot then return "ours" end
    if md and md.KV_sq then return "no" end
    local floor = sq:getFloor()
    if floor == nil or not sq:isOutside() or sq:getRoom() ~= nil or sq:isWaterSquare() then return "no" end
    local fs = floor:getSprite()
    local fname = fs and fs:getName()
    if not fname or string.sub(fname, 1, 15) ~= "blends_natural_" then return "no" end
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local obj = objects:get(i)
        if obj ~= floor then
            if instanceof(obj, "IsoTree") then return "no" end
            local s = obj:getSprite()
            local n = s and s:getName()
            if not n or not startsWithAny(n, P.VEGETATION) then return "no" end
        end
    end
    if sq:getVehicleContainer() ~= nil then return "no" end
    return "ok"
end

-- Choisit la case. look(x, y, z) comme P.look ; planSquares = cases du plan du site (« x,y »), jamais prises.
-- Rend { x, y, z } ; ou nil, "wait" (une case de la fenêtre n'est pas chargée) ; ou nil, "ours" (une case marquée) ;
-- ou nil, "none" (aucune case ne convient).
function P.choose(zone, look, planSquares)
    if not zone then return nil, "none" end
    local states = {}
    for i, o in ipairs(P.SPIRAL) do
        local s = look(zone.x + o[1], zone.y + o[2], zone.z)
        if s == nil then return nil, "wait" end
        if s == "ours" then return nil, "ours" end
        states[i] = s
    end
    for i, o in ipairs(P.SPIRAL) do
        local x, y = zone.x + o[1], zone.y + o[2]
        if states[i] == "ok" and not (planSquares and planSquares[x .. "," .. y]) then
            return { x = x, y = y, z = zone.z }
        end
    end
    return nil, "none"
end

---------------------------------------------------------------------------------------------------
-- 3. Créer le pilote : marque et drapeau AVANT le zombie (jamais deux pilotes).
function P.spawn(d, spot, zone)
    local sq = getCell():getGridSquare(spot.x, spot.y, spot.z)
    if sq == nil then return false end
    d.pilot = { done = true, x = spot.x, y = spot.y, z = spot.z, at = getGameTime():getWorldAgeHours() }
    sq:getModData().KV_pilot = true
    local made = KV.Dress.spawn(spot.x, spot.y, spot.z, P.OUTFIT, P.FEMALE_CHANCE)   -- KV_Dress.lua (0.4.0)
    local n = made and made:size() or 0
    d.pilot.made = n
    log(string.format("pilot at %d,%d (window %d,%d): %d zombie", spot.x, spot.y, zone.x, zone.y, n))
    return true
end

-- Chaque minute de jeu : une fois le site commencé (taille figée, plan connu), avec Knox Parachute, et tant que rien
-- n'est fait.
function P.tryPlace()
    local S = Site.server
    if not S or type(S.data) ~= "function" then return end
    local d = S.data()
    if d.pilot ~= nil or not d.started or d.spot == nil then return end
    if not P.kpActive() then return end
    local zone = P.zone(d.spot)
    if not zone then return end
    local plan = type(S.plan) == "function" and S.plan() or nil
    local spot, why = P.choose(zone, P.look, plan and plan.squares)
    if spot then
        P.spawn(d, spot, zone)
    elseif why == "ours" then
        d.pilot = { done = true, recovered = true }
        log("already in the world (marked square in the window): nothing placed")
    elseif why == "none" then
        d.pilot = { done = true, none = true }
        log(string.format("no free square in the window around %d,%d: no pilot", zone.x, zone.y))
    end
end

P.errorLogged = false
function P.everyMinute()
    local ok, err = pcall(P.tryPlace)
    if not ok and not P.errorLogged then
        P.errorLogged = true
        log("error: " .. tostring(err))
    end
end

---------------------------------------------------------------------------------------------------
-- 4. Sa mort (serveur et solo) : UN parachute de Knox Parachute dans son inventaire, qui passe au cadavre. Rejouable
-- sans doublon (zombie qui brûle : l'événement part deux fois, l'inventaire vidé entre les deux).
function P.onZombieDead(zombie)
    if not KV.Dress.isIn(zombie, P.OUTFIT) then return end
    if not P.kpActive() then return end
    local inv = zombie:getInventory()
    if inv == nil or inv:containsTypeRecurse(P.PARACHUTE) then return end
    inv:AddItem(P.PARACHUTE)
    log("pilot down: parachute in his inventory")
end

Events.EveryOneMinute.Add(P.everyMinute)
Events.OnZombieDead.Add(P.onZombieDead)
