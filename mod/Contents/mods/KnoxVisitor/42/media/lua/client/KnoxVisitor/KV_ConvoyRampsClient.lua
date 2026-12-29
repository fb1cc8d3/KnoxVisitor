-- Knox Visitor 0.6.1 : les rampes de la semi-remorque M1000, dans le jeu de chaque joueur (et en solo). Rien n'est
-- décidé ici : l'état des rampes est tenu par le serveur dans le ModData de la remorque
-- (server/KnoxVisitor/KV_ConvoyRampsServer.lua ; constantes : shared/KnoxVisitor/KV_ConvoyRamps.lua).
--
-- 1. Le guetteur, dans la boucle des essieux (KV_ConvoyAxle.lua appelle RC.tick à chaque contrôle, environ 6 fois par
--    seconde, et RC.frame à chaque image pour les sons) : pour chaque remorque chargée chez ce joueur, l'état de chaque
--    rampe est lu dans le ModData.
--      - Première vue (ou remorque rechargée) : la pose figée, « Opened » (baissée) ou « Closed » (relevée), sans son.
--      - Changement : l'animation, « Open » (abaisser) ou « Close » (relever), 1,5 s, et les sons de RC.SOUNDS.
--      - Toutes les 5 s, rampe immobile : la pose figée est rejouée (rien ne prouve que le jeu la garde quand il refait
--        le modèle ; il ne la remet que pour une pièce « door », ce que nos rampes ne sont pas).
--    BaseVehicle.playPartAnim ne joue que dans ce jeu, sans message réseau (le jeu le note lui-même :
--    shared/Vehicles/TimedActions/ISOpenVehicleDoor.lua l. 29, « TODO: sync part animation + sound ») : chaque jeu
--    anime d'après ce qu'il reçoit. Celui qui agit n'anime rien à la demande : pas de double animation.
--    Le modèle d'une pièce n'est dessiné qu'avec un objet installé (KV_ConvoyAxle.lua, banc du 14/12/2026) : rien
--    n'est joué avant que l'objet soit arrivé du serveur.
-- 2. Le raclement : une rampe baissée et la remorque à 3 km/h ou plus (vitesse estimée par la boucle des essieux, qui
--    sait lire une remorque tirée par un autre joueur) : le son RC.SOUNDS.scrape, répété, dans chaque jeu qui voit la
--    remorque. Le bruit pour les zombies est fait par le serveur.
-- 3. Le conducteur du tracteur qui tire une remorque aux rampes baissées : « Rampes baissées : relevez-les avant de
--    rouler. » au départ, puis « Les rampes raclent la route ! » quand le raclement commence (HaloTextHelper, comme
--    KV_ConvoyWarn.lua). De nouveau après un arrêt.
-- 4. Le menu radial du véhicule, dehors, près de l'arrière de la remorque : « Abaisser les rampes » (si une rampe est
--    relevée) et « Relever les rampes » (si une rampe est baissée), avec l'icône des portières du jeu. Le joueur va au
--    pied des rampes (ISPathFindAction:pathToVehicleArea, zone KV_RampFoot), puis une action de 1,5 à 3 s, le temps du
--    mouvement : elle demande au serveur au début et n'anime rien. Un refus du serveur (convoi qui roule, rampes qui
--    bougent, trop loin) affiche son texte et arrête l'action. Depuis la 0.6.4, le coffre se fouille au même endroit
--    (zone TruckBed, à l'arrière) : à la fin d'un abaissement, il s'ouvre dans la fenêtre du butin, comme le coffre
--    d'une voiture quand on ouvre son hayon (ISOpenVehicleDoor:selectContainerInLootWindow). Les transferts en
--    multijoueur : KV_ConvoyCargoClient.lua.
--    La touche V au pied des rampes : la rampe baissée dépasse de la forme de la remorque, et le jeu n'y trouve aucun
--    véhicule (getUseableVehicle et getNearVehicle rendent nil : banc du 18/12/2026, le menu restait vide là où le
--    joueur va). ISVehicleMenu.getVehicleToInteractWith est enveloppée : quand le jeu ne trouve rien, la remorque dont
--    le joueur est à l'arrière (zone du coffre ou du pied des rampes) est prise.
-- 5. Aucun refus muet (2e brainstorm du convoi, 17/12/2026) : l'action arrêtée en route (convoi qui démarre pendant
--    que le personnage se tourne, joueur trop loin) dit pourquoi, une fois ; une demande faite convoi en marche est
--    refusée tout de suite, avec son texte ; le chemin impossible jusqu'au pied des rampes a le texte du jeu
--    (IGUI_PlayerText_NoWayToTrailer) ; dans la zone du coffre, rampes relevées : « Le chargement est fermé… », une fois
--    par entrée dans la zone.
--
-- Preuves (jeu 42.23, media/lua) :
--   - client/Vehicles/ISUI/ISVehicleMenu.lua : showRadialMenuOutside (l. 279-378) appelle
--     ISVehicleMenu.doTowingMenu(playerObj, vehicle, menu) (l. 356) pour le véhicule visé, et seulement là ; la
--     fonction est définie deux fois (l. 379 et 564), la seconde compte. Les tranches : menu:addSlice(texte, texture,
--     fonction, arguments...) (client/ISUI/ISRadialMenu.lua l. 44) ; icône des portières
--     « media/ui/vehicles/vehicle_exit.png » (l. 326 et 331) ;
--   - client/Vehicles/TimedActions/ISPathFindAction.lua l. 172 : pathToVehicleArea(personnage, véhicule, zone) ;
--     ISVehicleMenu.onWash (l. 1252-1257) : la marche puis l'action dans ISTimedActionQueue ;
--   - client/Vehicles/TimedActions/ISAttachTrailerToVehicle.lua : action jouée chez le joueur seulement (pas de
--     complete()), qui envoie sa demande par sendClientCommand avec les ids des véhicules, setActionAnim
--     ("VehicleTrailer"), faceLocationF + shouldBeTurning dans waitToStart ;
--   - client/Vehicles/TimedActions/ISStopVehicle.lua : maxTime = -1 et self:forceComplete() dans update() ; l'unité de
--     maxTime n'est pas lisible sans le bytecode : la durée est comptée ici en millisecondes (getTimestampMs) ;
--     shared/Vehicles/TimedActions/ISWashVehicle.lua l. 98 : self:forceStop() dans update() ;
--   - shared/Vehicles/TimedActions/ISOpenVehicleDoor.lua l. 99-136 (selectContainerInLootWindow) :
--     getPlayerLoot(numéro), loot:setForceSelectedContainer(conteneur, 100), loot:setVisible(true) après
--     vehicle:canAccessContainer(index, personnage) ; elle ne le fait que pour TrunkDoor / DoorRear et pas sur un
--     serveur : nous le faisons nous-mêmes, dans le jeu du joueur ;
--   - pz-modkit lua-api (jeu 42.22.2) : IsoWorld.getFreeEmitter(x, y, z) et BaseSoundEmitter.playSound(nom),
--     BaseVehicle.getEmitter, playPartAnim, getVehicleTowing, getDriver, getCurrentSpeedKmHour ;
--     getNumActivePlayers, getSpecificPlayer ; IsoGameCharacter.faceLocationF, shouldBeTurning,
--     isTimedActionInstant ; HaloTextHelper.addBadText est statique (appel avec un point) ;
--   - les sons (scripts/generated/sounds) : TableLegChainDetach et TableLegChainAttach
--     (weapons/sounds_melee_bluntlong.txt l. 6834 et 6825), MetalGateOpen et MetalGateClose
--     (objects/sounds_object_metalgate.txt l. 48 et 21), MetalBarDrop (weapons/sounds_melee_bluntshort.txt l. 1038),
--     GarageDoorOpen (objects/sounds_object_garagedoor.txt l. 48). Le jeu n'a pas de son de métal qui racle la route ;
--     autres essais possibles : CorpseDrag (player/sounds_player_survival.txt l. 122), SharpenBladeGrindstone
--     (player/sounds_player_crafting.txt l. 21), à écouter : peut-être en boucle.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local RC = KV.ConvoyRampsClient or {}
KV.ConvoyRampsClient = RC

-- Les sons (suite C du designer, 16/12/2026), faciles à changer : { nom du son, ms après le départ de la rampe, où :
-- "hinge" la charnière, "tip" le bout de la rampe baissée }.
RC.SOUNDS = {
    lower = {
        { "TableLegChainDetach", 0, "hinge" },    -- la chaîne de retenue décrochée
        { "MetalGateOpen", 250, "hinge" },        -- la descente
        { "MetalBarDrop", 1500, "tip" },          -- le bout touche le sol
    },
    raise = {
        { "MetalGateClose", 0, "hinge" },         -- la montée
        { "TableLegChainAttach", 1500, "hinge" }, -- la chaîne raccrochée, rampe debout
    },
    scrape = "GarageDoorOpen",                    -- le raclement, rejoué toutes les RC.SCRAPE_EVERY_MS
}
RC.SCRAPE_EVERY_MS = 2500
RC.REFRESH_MS = 5000          -- pose figée rejouée toutes les 5 s (rampe immobile)
RC.DRIVER_DOWN_KMH = 1.0      -- conducteur : « Rampes baissées » à partir de 1 km/h...
RC.DRIVER_STOP_KMH = 0.5      -- ... de nouveau possible après un arrêt (moins de 0,5 km/h) ou les rampes relevées
RC.DRIVER_GAP_MS = 2000       -- au moins 2 s entre les deux messages
RC.ICON = "media/ui/vehicles/vehicle_exit.png"

RC.state = RC.state or {}     -- par id de véhicule : { v, shown = { L, R }, moving = { L, R } (fin du mouvement),
                              -- refreshAt, scrapeAt }
RC.queue = RC.queue or {}     -- sons à jouer : { v, name, at, p }
RC.drivers = RC.drivers or {} -- par numéro de joueur local : état des messages au conducteur
RC.atCargo = RC.atCargo or {} -- par numéro de joueur local : { [id de remorque] = vrai } tant qu'il est dans la zone
RC.said = RC.said or {}       -- texte .. joueur local : heure où il a été dit
RC.SAY_GAP_MS = 1500          -- le même texte n'est pas redit dans la seconde et demie

-- Un texte au joueur. Le refus du serveur arrive souvent juste après celui du jeu (joueur qui s'éloigne, convoi qui
-- démarre au moment de la demande) : le même texte n'est pas dit deux fois de suite.
function RC.say(player, key)
    if player == nil or type(key) ~= "string" or key == "bad" then return end
    local k = key .. ":" .. tostring(player:getPlayerNum())
    local now = getTimestampMs()
    local last = RC.said[k]
    if last ~= nil and now - last < RC.SAY_GAP_MS then return end
    RC.said[k] = now
    HaloTextHelper.addBadText(player, getText(key))
end

local R = KV.ConvoyRamps

-- Ce qu'il faut jouer pour une rampe (testé par dev/test_rampes.lua). shown : état déjà montré (nil : jamais) ;
-- target : état lu (true = baissée). Renvoie l'id d'animation et vrai s'il faut les sons, ou nil.
function RC.choose(shown, target)
    if shown == nil then
        if target then return "Opened", false end
        return "Closed", false
    end
    if shown ~= target then
        if target then return "Open", true end
        return "Close", true
    end
    return nil, false
end

-- Les sons d'un mouvement, mis en file avec leur heure.
function RC.queueSounds(v, side, down, now)
    local list = down and RC.SOUNDS.lower or RC.SOUNDS.raise
    for _, s in ipairs(list) do
        local p = s[3] == "tip" and R.TIP[side] or R.HINGE[side]
        table.insert(RC.queue, { v = v, name = s[1], at = now + s[2], p = p })
    end
end

function RC.play(v, name, p)
    if v == nil or v:isRemovedFromWorld() then return end
    local ok, err = pcall(function()
        local x, y, z = R.world(v, p)
        -- 0.7.4 : playSoundImpl, qui ne part pas sur le réseau. Chaque jeu proche joue déjà ces sons d'après l'état reçu ;
        -- playSound les envoyait en plus aux autres : entendus autant de fois qu'il y avait de joueurs.
        getWorld():getFreeEmitter(x, y, z):playSoundImpl(name, false, nil)
    end)
    if not ok and not RC.soundFailed then
        RC.soundFailed = true
        print("[KnoxVisitor] ramps: sound " .. tostring(name) .. " failed: " .. tostring(err))
    end
end

-- À chaque image (boucle des essieux) : les sons dont l'heure est venue.
function RC.frame()
    if #RC.queue == 0 then return end
    local now = getTimestampMs()
    for i = #RC.queue, 1, -1 do
        local s = RC.queue[i]
        if now >= s.at then
            table.remove(RC.queue, i)
            RC.play(s.v, s.name, s.p)
        end
    end
end

local function anim(v, part, id)
    return pcall(function() v:playPartAnim(part, id) end)
end

-- Un contrôle pour une remorque : animations et raclement. kmh : vitesse estimée par la boucle des essieux.
function RC.update(v, now, kmh)
    local key = v:getId()
    local st = RC.state[key]
    if st == nil or st.v ~= v then
        st = { v = v, shown = {}, moving = {} }
        RC.state[key] = st
    end
    if st.off then return end
    local md = v:getModData()
    local refresh = st.refreshAt ~= nil and now >= st.refreshAt
    for _, side in ipairs(R.SIDES) do
        local part = v:getPartById(R.PART[side])
        if part == nil then
            st.off = true
            print("[KnoxVisitor] ramps: no part " .. R.PART[side] .. " on " .. tostring(v:getScriptName()) ..
                ", left as it is")
            return
        end
        -- l'objet d'abord (envoyé par le serveur) : sans lui le modèle n'existe pas et l'animation ne prend pas
        if part:getInventoryItem() ~= nil then
            local target = R.down(md, side)
            local id, sounds = RC.choose(st.shown[side], target)
            if id == nil and refresh and now >= (st.moving[side] or 0) then
                id = target and "Opened" or "Closed"
            end
            if id ~= nil then
                local ok, err = anim(v, part, id)
                if not ok then
                    st.off = true
                    print("[KnoxVisitor] ramps: playPartAnim " .. R.PART[side] .. " " .. id .. " failed: " .. tostring(err))
                    return
                end
                st.shown[side] = target
                if sounds then
                    st.moving[side] = now + R.MOVE_MS
                    RC.queueSounds(v, side, target, now)
                    RC.refreshLoot()
                end
            end
        end
    end
    if refresh or st.refreshAt == nil then st.refreshAt = now + RC.REFRESH_MS end
    if R.anyDown(md) and math.abs(kmh or 0) >= R.SCRAPE_KMH then
        if st.scrapeAt == nil or now >= st.scrapeAt then
            st.scrapeAt = now + RC.SCRAPE_EVERY_MS
            RC.scrape(v)
        end
    else
        st.scrapeAt = nil
    end
end

function RC.scrape(v)
    local ok, err = pcall(function()
        local em = v:getEmitter()
        if em ~= nil then
            em:playSoundImpl(RC.SOUNDS.scrape, false, nil)      -- pour ce jeu seul, comme RC.play
        else
            local x, y, z = R.world(v, { 0, 0, R.TIP.L[3] })
            getWorld():getFreeEmitter(x, y, z):playSoundImpl(RC.SOUNDS.scrape, false, nil)
        end
    end)
    if not ok and not RC.soundFailed then
        RC.soundFailed = true
        print("[KnoxVisitor] ramps: scrape sound failed: " .. tostring(err))
    end
end

-- Messages au conducteur (testé par dev/test_rampes.lua). st : état gardé ; speed : vitesse (valeur absolue) ;
-- down : une rampe baissée. Renvoie la clé du texte à afficher, ou nil.
function RC.driverDecide(st, now, speed, down)
    if not down or speed < RC.DRIVER_STOP_KMH then
        st.warned, st.scraped = nil, nil
        return nil
    end
    if st.warned == nil then
        if speed >= RC.DRIVER_DOWN_KMH then
            st.warned = now
            return R.MSG.down
        end
        return nil
    end
    if st.scraped == nil and speed >= R.SCRAPE_KMH and now - st.warned >= RC.DRIVER_GAP_MS then
        st.scraped = now
        return R.MSG.scrape
    end
    return nil
end

-- La remorque du convoi tirée par le véhicule que ce joueur conduit, ou nil.
function RC.towed(player)
    local v = player:getVehicle()
    if v == nil or v:getDriver() ~= player then return nil, nil end
    local t = v:getVehicleTowing()
    if not R.isOurs(t) then return nil, nil end
    return v, t
end

function RC.driverCheck(now)
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        local v, t = nil, nil
        if player ~= nil then v, t = RC.towed(player) end
        if v == nil then
            RC.drivers[i] = nil
        else
            local st = RC.drivers[i]
            if st == nil then
                st = {}
                RC.drivers[i] = st
            end
            local key = RC.driverDecide(st, now, math.abs(v:getCurrentSpeedKmHour() or 0), R.anyDown(t:getModData()))
            if key ~= nil then
                HaloTextHelper.addBadText(player, getText(key))
                print("[KnoxVisitor] ramps: driver warning " .. key)
            end
        end
    end
end

-- À chaque contrôle de la boucle des essieux : list = { { v, info } } des véhicules du convoi chargés ici. Ce jeu
-- remet aussi la capacité du coffre (R.keepCapacity, KV_ConvoyRamps.lua), comme le serveur.
function RC.tick(list, now)
    local A = KV.ConvoyAxle
    local seen = {}
    for i = 1, #list do
        local v = list[i].v
        if R.isOurs(v) then
            seen[v:getId()] = true
            R.keepCapacity(v)
            local ax = A ~= nil and A.state ~= nil and A.state[v:getId()] or nil
            RC.update(v, now, ax ~= nil and ax.kmh or 0)
        end
    end
    for key, _ in pairs(RC.state) do
        if not seen[key] then RC.state[key] = nil end
    end
    RC.driverCheck(now)
    RC.cargoCheck(list)
end

-- Dans la zone du coffre, rampes relevées : le coffre n'est pas listé (R.containerAccess) ; le dire, une fois par
-- entrée dans la zone. (Décidé par RC.cargoDecide, testé par dev/test_rampes.lua.)
function RC.cargoDecide(seen, id, inside, down)
    if not inside then
        seen[id] = nil
        return false
    end
    if seen[id] then return false end
    seen[id] = true
    return not down
end

function RC.cargoCheck(list)
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        local seen = RC.atCargo[i] or {}
        RC.atCargo[i] = seen
        for j = 1, #list do
            local v = list[j].v
            if R.isOurs(v) then
                local inside = player ~= nil and player:getVehicle() == nil and v:isInArea(R.AREA, player)
                if inside and RC.handlingRamps(player) then
                    -- venu manœuvrer les rampes (0.6.4 : la zone du coffre est à leur pied) : rien à dire pendant ce
                    -- passage, même si la manœuvre est refusée
                    seen[v:getId()] = true
                elseif RC.cargoDecide(seen, v:getId(), inside, R.anyDown(v:getModData())) then
                    RC.say(player, R.MSG.closed)
                end
            end
        end
    end
end

-- Vitesse vue par ce jeu (km/h) : la remorque, son tracteur, l'estimation de la boucle des essieux.
function RC.speed(v)
    local speed = math.abs(v:getCurrentSpeedKmHour() or 0)
    local tractor = v:getVehicleTowedBy()
    if tractor ~= nil then speed = math.max(speed, math.abs(tractor:getCurrentSpeedKmHour() or 0)) end
    local A = KV.ConvoyAxle
    local ax = A ~= nil and A.state ~= nil and A.state[v:getId()] or nil
    if ax ~= nil and ax.kmh ~= nil then speed = math.max(speed, math.abs(ax.kmh)) end
    return speed
end

-- Le joueur peut-il agir sur les rampes de cette remorque (à pied, au pied des rampes, convoi arrêté) ?
-- Pourquoi ce joueur ne peut pas agir, vu de son jeu : la clé du texte (le convoi roule, d'abord ; puis trop loin),
-- "bad" (pas de véhicule, dans un véhicule : rien à dire), nil s'il peut. Même ordre que le serveur (RS.request).
function RC.whyNot(chr, v)
    if chr == nil or v == nil or v:isRemovedFromWorld() or chr:getVehicle() ~= nil then return "bad" end
    if RC.speed(v) >= R.STILL_KMH then return R.MSG.rolling end
    if not R.near(v, chr, R.REACH) then return R.MSG.far end
    return nil
end

function RC.canAct(chr, v)
    return RC.whyNot(chr, v) == nil
end

RC.FACE = { 0, 1.10, -8.0 }   -- le personnage regarde le bout du plateau, entre les deux charnières
function RC.face(chr, v)
    local x, y = R.world(v, RC.FACE)
    chr:faceLocationF(x, y)
end

-- Le joueur a-t-il une action des rampes en cours ou en file ?
function RC.handlingRamps(player)
    local q = ISTimedActionQueue ~= nil and ISTimedActionQueue.getTimedActionQueue(player) or nil
    if q == nil then return false end
    if q.current ~= nil and q.current.KV_convoyRamps then return true end
    for _, a in ipairs(q.queue or {}) do
        if a.KV_convoyRamps then return true end
    end
    return false
end

-- Le coffre ouvert dans la fenêtre du butin, s'il est accessible à ce joueur (comme
-- ISOpenVehicleDoor:selectContainerInLootWindow pour le coffre d'une voiture). 0.7.5 : à la manette, la fenêtre prend la main ;
-- sans cela elle restait à l'écran sans répondre.
function RC.showTrunk(chr, v)
    if chr == nil or v == nil or chr:getVehicle() ~= nil or v:isRemovedFromWorld() then return false end
    local part = v:getPartById(R.CARGO)
    local cont = part ~= nil and part:getItemContainer() or nil
    if cont == nil or not v:canAccessContainer(part:getIndex(), chr) then return false end
    local loot = getPlayerLoot(chr:getPlayerNum())
    if loot == nil then return false end
    loot:setForceSelectedContainer(cont, 100)
    loot:setVisible(true)
    local joypad = getJoypadData(chr:getPlayerNum())
    if joypad then
        joypad.focus = loot
        updateJoypadFocus(joypad)
        chr:setBannedAttacking(true)
    else
        loot.collapseCounter = 0
        if loot.isCollapsed then
            loot.isCollapsed = false
            loot:clearMaxDrawHeight()
            loot.collapseCounter = -30
        end
    end
    RC.refreshLoot()             -- la relecture qui suit lit le choix forcé (le coffre y est mis par RC.addTrunkButton)
    return true
end

-- La remorque dont ce joueur, à pied, est à l'arrière : dans la zone du coffre ou au pied des rampes. Pour la touche V
-- (RC.installPick) quand le jeu ne trouve aucun véhicule.
RC.PICK_REACH = 2.5
function RC.trailerBehind(playerObj)
    if playerObj == nil or playerObj:getVehicle() ~= nil then return nil end
    for _, st in pairs(RC.state) do
        local v = st.v
        if v ~= nil and not v:isRemovedFromWorld() and R.isOurs(v)
            and (v:isInArea(R.AREA, playerObj) or R.near(v, playerObj, RC.PICK_REACH)) then
            return v
        end
    end
    return nil
end

-- Enveloppe ISVehicleMenu.getVehicleToInteractWith (une seule fois) : le véhicule du jeu d'abord ; s'il n'y en a pas,
-- la remorque derrière laquelle est le joueur.
function RC.installPick()
    local M = ISVehicleMenu
    if M == nil or type(M.getVehicleToInteractWith) ~= "function" or M.KV_convoyPick then return false end
    local original = M.getVehicleToInteractWith
    M.KV_convoyPick = true
    M.getVehicleToInteractWith = function(playerObj)
        local v = original(playerObj)
        if v ~= nil then return v end
        local ok, t = pcall(RC.trailerBehind, playerObj)
        if not ok then
            print("[KnoxVisitor] ramps: pick failed: " .. tostring(t))
            return nil
        end
        return t
    end
    return true
end

-- La fenêtre du butin ne relit ses conteneurs que quand le joueur change de case ou de direction
-- (ISInventoryPage:update, jeu 42.23) : sans ceci, le coffre n'y entre pas quand une rampe se baisse et n'en sort pas
-- quand on les relève (banc du 16/12/2026). ISInventoryPage.dirtyUI relit celles de ce jeu, comme le jeu après un
-- transfert.
function RC.refreshLoot()
    if ISInventoryPage ~= nil and type(ISInventoryPage.dirtyUI) == "function" then ISInventoryPage.dirtyUI() end
end

-- La fenêtre du butin ne cherche les véhicules que sur les 3 x 3 cases autour du joueur (ISInventoryPage:refreshBackpacks,
-- gs:getVehicleContainer()) : au pied des rampes, à 2 cases de la caisse, la remorque n'y était pas (banc du 16/12/2026 :
-- accès vrai, coffre absent de la liste). Depuis la 0.6.4 le coffre se fouille de nouveau à l'arrière : c'est ceci qui
-- le met dans la fenêtre (au bout du plateau, le jeu peut le trouver lui-même : pas de doublon, RC.listed).
-- L'événement que le jeu donne aux mods (OnRefreshInventoryWindowContainers,
-- étape « beforeFloor », juste avant le sol) y ajoute le coffre quand le test d'accès l'ouvre à ce joueur et que le jeu
-- ne l'a pas déjà mis, avec les sacs qu'il contient, comme le jeu le fait pour un coffre (même fichier, l. 1766-1788).
function RC.listed(page, cont)
    for _, b in ipairs(page.backpacks or {}) do
        if b.inventory == cont then return true end
    end
    return false
end

function RC.addTrunkButton(page, stage)
    if stage ~= "beforeFloor" or page == nil or page.onCharacter then return end
    local chr = getSpecificPlayer(page.player)
    if chr == nil then return end
    for _, st in pairs(RC.state) do
        local v = st.v
        local part = v ~= nil and not v:isRemovedFromWorld() and v:getPartById(R.CARGO) or nil
        local cont = part ~= nil and part:getItemContainer() or nil
        if cont ~= nil and v:canAccessContainer(part:getIndex(), chr) and not RC.listed(page, cont) then
            local tip = getText("IGUI_VehiclePartTrailerTrunk")     -- le nom que le jeu donne à cette pièce (« Remorque »)
            local b = page:addContainerButton(cont, nil, tip, tip)
            if type(page.checkExplored) == "function" then page:checkExplored(b.inventory, chr) end
            local items = cont:getItems()
            for i = 0, items:size() - 1 do
                local it = items:get(i)
                if it:getCategory() == "Container" then
                    local bag = page:addContainerButton(it:getInventory(), it:getTex(), it:getName(), it:getName())
                    if it:getVisual() and it:getClothingItem() then
                        local tint = it:getVisual():getTint(it:getClothingItem())
                        bag:setTextureRGBA(tint:getRedFloat(), tint:getGreenFloat(), tint:getBlueFloat(), 1.0)
                    end
                end
            end
        end
    end
end

-- L'action, faite à la première demande (ISBaseTimedAction est chargé avant les menus). Jouée dans ce jeu seulement
-- (pas de complete()) : elle n'est qu'un geste du personnage ; la demande part au début, le serveur décide.
function RC.actionClass()
    if RC.Action ~= nil then return RC.Action end
    if ISBaseTimedAction == nil then return nil end
    local Act = ISBaseTimedAction:derive("KV_ConvoyRampsAction")

    -- refus dans le jeu du joueur (le convoi roule, trop loin) : le même texte que celui du serveur, sinon l'action
    -- disparaît sans un mot (banc du 16/12/2026 : alice demandait pendant que bob roulait, rien ne s'affichait)
    function Act:isValidStart()
        local why = RC.whyNot(self.character, self.vehicle)
        if why ~= nil then
            RC.say(self.character, why)
            return false
        end
        return R.plan(self.vehicle:getModData(), self.lower) ~= nil
    end

    -- vu à chaque image, tour d'avant compris. Pas encore commencée (le personnage se tourne), le jeu la retire sans
    -- appeler stop (banc du 18/12/2026, action du coffre refusée avant son début : isValid faux, puis plus rien) : la
    -- raison est dite tout de suite. Commencée, elle est gardée et dite une fois, à l'arrêt (stop).
    function Act:isValid()
        local why = RC.whyNot(self.character, self.vehicle)
        if why == nil then return true end
        if self.started then
            self.stopWhy = why
        else
            RC.say(self.character, why)
        end
        return false
    end

    function Act:waitToStart()
        RC.face(self.character, self.vehicle)
        return self.character:shouldBeTurning()
    end

    function Act:update()
        RC.face(self.character, self.vehicle)
        if self.refused then
            self:forceStop()
            return
        end
        if getTimestampMs() - self.startMs >= self.durationMs then self:forceComplete() end
    end

    function Act:start()
        self:setActionAnim("VehicleTrailer")
        local _, total = R.plan(self.vehicle:getModData(), self.lower)
        self.started = true
        self.startMs = getTimestampMs()
        self.durationMs = math.max(total, R.MOVE_MS)
        if self.character:isTimedActionInstant() then self.durationMs = 0 end
        sendClientCommand(self.character, R.MODULE, R.COMMAND, { vehicle = self.vehicle:getId(), lower = self.lower })
    end

    function Act:stop()
        if self.stopWhy ~= nil and not self.refused then RC.say(self.character, self.stopWhy) end
        ISBaseTimedAction.stop(self)
    end

    -- rampes baissées : le coffre s'ouvre dans la fenêtre du butin (un refus du serveur arrête l'action : stop, pas
    -- perform)
    function Act:perform()
        if self.lower then RC.showTrunk(self.character, self.vehicle) end
        ISBaseTimedAction.perform(self)
    end

    function Act:new(character, vehicle, lower)
        local o = ISBaseTimedAction.new(self, character)
        o.vehicle = vehicle
        o.lower = lower == true
        o.maxTime = -1
        o.startMs = 0
        o.durationMs = R.MOVE_MS
        o.KV_convoyRamps = true
        return o
    end

    RC.Action = Act
    return Act
end

-- Chemin impossible jusqu'au pied des rampes : le texte du jeu pour une remorque.
function RC.onPathFail(playerObj)
    RC.say(playerObj, "IGUI_PlayerText_NoWayToTrailer")
end

-- Tranche choisie : aller au pied des rampes, puis l'action. Convoi en marche : refusé tout de suite, avec son texte.
function RC.onChoose(playerObj, vehicle, lower)
    local Act = RC.actionClass()
    if Act == nil or not R.isOurs(vehicle) then return end
    if RC.speed(vehicle) >= R.STILL_KMH then
        RC.say(playerObj, R.MSG.rolling)
        return
    end
    local walk = ISPathFindAction:pathToVehicleArea(playerObj, vehicle, R.FOOT_AREA)
    walk:setOnFail(RC.onPathFail, playerObj)
    ISTimedActionQueue.add(walk)
    ISTimedActionQueue.add(Act:new(playerObj, vehicle, lower))
end

-- Les tranches du menu radial pour la remorque visée : près du pied des rampes, ou près de la zone du coffre (le
-- joueur qui cherche le chargement les trouve là où il le cherche).
function RC.addSlices(playerObj, vehicle, menu)
    if not R.isOurs(vehicle) or playerObj:getVehicle() ~= nil then return end
    if not R.near(vehicle, playerObj, R.MENU_REACH) then return end      -- le coffre est là aussi (0.6.4)
    local md = vehicle:getModData()
    local icon = getTexture(RC.ICON)
    if R.plan(md, true) ~= nil then
        menu:addSlice(getText(R.MSG.lower), icon, RC.onChoose, playerObj, vehicle, true)
    end
    if R.plan(md, false) ~= nil then
        menu:addSlice(getText(R.MSG.raise), icon, RC.onChoose, playerObj, vehicle, false)
    end
end

-- Enveloppe ISVehicleMenu.doTowingMenu (une seule fois) : le menu du jeu d'abord, nos tranches ensuite.
function RC.installMenu()
    local M = ISVehicleMenu
    if M == nil or type(M.doTowingMenu) ~= "function" or M.KV_convoyRamps then return false end
    local original = M.doTowingMenu
    M.KV_convoyRamps = true
    M.doTowingMenu = function(playerObj, vehicle, menu)
        local result = original(playerObj, vehicle, menu)
        local ok, err = pcall(RC.addSlices, playerObj, vehicle, menu)
        if not ok then print("[KnoxVisitor] ramps: menu failed: " .. tostring(err)) end
        return result
    end
    return true
end

-- Refus du serveur (ou de la partie solo) : son texte au-dessus du joueur, et l'action des rampes arrêtée.
function RC.refused(player, key)
    if player == nil or type(key) ~= "string" then return end
    RC.say(player, key)
    local q = ISTimedActionQueue ~= nil and ISTimedActionQueue.getTimedActionQueue(player) or nil
    local cur = q ~= nil and q.current or nil
    if cur ~= nil and cur.KV_convoyRamps then cur.refused = true end
end

function RC.onServerCommand(module, command, args)
    if module ~= R.MODULE or command ~= R.REPLY or type(args) ~= "table" then return end
    RC.refused(KV.localPlayer(args.onlineID), args.key)
end

if R ~= nil then
    RC.installMenu()
    RC.installPick()
    if not RC.installed then
        RC.installed = true
        Events.OnGameStart.Add(function()
            RC.installMenu()
            RC.installPick()
        end)
        Events.OnServerCommand.Add(function(module, command, args) return RC.onServerCommand(module, command, args) end)
    end
    if not RC.lootHooked and Events.OnRefreshInventoryWindowContainers ~= nil then
        RC.lootHooked = true
        Events.OnRefreshInventoryWindowContainers.Add(function(page, stage) return RC.addTrunkButton(page, stage) end)
    end
end
