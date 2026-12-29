-- Knox Visitor 0.6.1 : le treuil du tracteur, côté serveur (et en solo). Il décide de tout ce qui se partage : le câble
-- (ModData du tracteur, recopié chez chaque joueur), qui tire, et le véhicule tiré confié au jeu du joueur qui manœuvre
-- le temps de la traction. Le mouvement lui-même est fait par ce jeu (client/KnoxVisitor/KV_ConvoyWinchClient.lua) ;
-- réglages et règles : shared/KnoxVisitor/KV_ConvoyWinch.lua (avec les mesures du banc).
--
--   - winchHook : le joueur au bout du véhicule ; le tracteur le plus proche dont le treuil l'atteint (20 cases) ; son
--     ModData reçoit l'id du véhicule et le bout (trailer / trailerfront), transmitModData ;
--   - winchPull : le joueur aux commandes, moteur en marche, rien qui roule ; le serveur donne le véhicule à son jeu
--     (authorizationServerOnSeat(joueur, true)), note la traction et répond winchGo ; refus : winchNo et la clé du texte ;
--   - winchDone : fin de la traction (au bout de 5 cases, à 6 cases du treuil, contre un obstacle, ou arrêtée) : le
--     véhicule est rendu au serveur (authorizationServerOnSeat(joueur, false)) ; sans winchDone au bout de 20 s (jeu
--     figé), le serveur la clôt lui-même ; il la clôt tout de suite si le joueur s'est déconnecté, si le tracteur roule,
--     ou si quelqu'un est monté dans le véhicule tiré ; s'il s'agit d'un conducteur, le véhicule n'est pas rendu au
--     serveur (le jeu le donne à celui qui conduit) ; le treuil est arrêté avant de rendre le véhicule, et l'appel est
--     protégé (pcall) : un joueur parti ne peut plus bloquer le treuil jusqu'au redémarrage ; véhicule occupé ou
--     tracteur qui roule (WS.stopEarly) : le treuil s'arrête, le joueur qui tire reçoit winchNo et la raison (son jeu
--     s'arrête même s'il ne voit pas encore ce qui a changé), et le véhicule reste à son jeu 1 s comme après winchDone ;
--   - winchUnhook : au bout du véhicule ou aux commandes : le câble est décroché ;
--   - toutes les 2 s : bruit du treuil qui tourne pour les zombies (addSound, comme les rampes) ; câble décroché si le
--     véhicule a disparu, si le tracteur s'est éloigné au-delà du câble, ou s'il vient d'avant ce démarrage du serveur
--     (les ids des véhicules changent quand leur zone est rechargée).
-- En solo, sendClientCommand déclenche OnClientCommand dans le même Lua : les réponses vont tout droit au client
-- (KnoxVisitor.ConvoyWinchClient), et rien n'est confié : le seul jeu simule tout.
if isClient() then return end

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local W = KV.ConvoyWinch
if W == nil then return end

KV.ConvoyWinchServer = KV.ConvoyWinchServer or {}
local WS = KV.ConvoyWinchServer
WS.jobs = WS.jobs or {}        -- par id du véhicule tiré : { player, tractor, target, at }
WS.hooks = WS.hooks or {}      -- par id de tracteur : le véhicule accroché depuis ce démarrage. L'objet, pas son id
                               -- (0.7.2) : une zone rechargée redonne les mêmes ids dans un autre ordre (VehicleIDMap est
                               -- une pile), et le câble passait à la voiture qui avait repris l'id de l'épave
WS.nextCheck = WS.nextCheck or 0

local function log(text)
    print("[KnoxVisitor] winch: " .. text)
end

function WS.tell(player, key)
    if player == nil or key == nil or key == "bad" then return end
    if isServer() then
        sendServerCommand(player, W.MODULE, W.REPLY.no, { key = key, onlineID = player:getOnlineID() })
        return
    end
    local WC = KV.ConvoyWinchClient
    if WC ~= nil and type(WC.refused) == "function" then WC.refused(player, key) end
end

function WS.go(player, target)
    if isServer() then
        sendServerCommand(player, W.MODULE, W.REPLY.go, { target = target:getId() })
        return
    end
    local WC = KV.ConvoyWinchClient
    if WC ~= nil and type(WC.onGo) == "function" then WC.onGo(target:getId()) end
end

function WS.save(tractor)
    if isServer() then tractor:transmitModData() end
end

function WS.setHook(tractor, target, hookEnd)
    local md = tractor:getModData()
    if target == nil then
        md[W.KEY.target] = nil
        md[W.KEY.hookEnd] = nil
        md[W.KEY.pulling] = nil
        WS.hooks[tractor:getId()] = nil
    else
        md[W.KEY.target] = target:getId()
        md[W.KEY.hookEnd] = hookEnd
        md[W.KEY.pulling] = nil
        WS.hooks[tractor:getId()] = target
    end
    WS.save(tractor)
end

function WS.hook(player, args)
    local v = W.vehicle(tonumber(args.target))
    local why, tractor, hookEnd = W.whyNotHook(player, v)
    if why ~= nil then
        WS.tell(player, why)
        return
    end
    WS.setHook(tractor, v, hookEnd)
    log(string.format("%s hooked %s %d (%s) to tractor %d", tostring(player:getUsername()), v:getScriptName(),
        v:getId(), hookEnd, tractor:getId()))
end

function WS.unhook(player, args)
    local tractor = W.vehicle(tonumber(args.tractor))
    if not W.isTractor(tractor) or W.hooked(tractor) == nil or W.pulling(tractor) then return end
    local v, hookEnd = W.hookedVehicle(tractor)
    local near = false
    local cx, cy = W.controls(tractor)
    if W.dist(player:getX(), player:getY(), cx, cy) <= W.MENU_REACH then near = true end
    if v ~= nil then
        local hx, hy = W.hookPos(v, hookEnd)
        if hx ~= nil and W.dist(player:getX(), player:getY(), hx, hy) <= W.MENU_REACH then near = true end
    end
    if not near then
        WS.tell(player, W.MSG.far)
        return
    end
    WS.setHook(tractor, nil)
    log(string.format("%s unhooked tractor %d", tostring(player:getUsername()), tractor:getId()))
end

-- 0.7.5 : le jeu garantit qu'une commande arrive, pas que deux commandes arrivent dans l'ordre. « Tirer » arrêté aussitôt :
-- « winchDone » lu avant « winchPull », et le treuil tournait 20 s sans personne. Une traction a pour numéro l'heure de son
-- départ dans le jeu du joueur ; finie avant d'avoir commencé, elle ne commence pas.
WS.over = {}      -- [compte] = numéro de la dernière traction finie sans être connue ici

function WS.pull(player, args, now)
    if args.n ~= nil and WS.over[player:getUsername()] == args.n then return end
    local tractor = W.vehicle(tonumber(args.tractor))
    local why, v = W.whyNotPull(player, tractor)
    if why == nil and v:getId() ~= tonumber(args.target) then why = "bad" end
    local old = why == nil and WS.jobs[v:getId()] or nil
    if old ~= nil then
        -- essai du joueur du 17/12/2026 : retiré 1 s après la fin, « Le treuil tourne déjà. » alors que le treuil était
        -- arrêté (la traction d'avant attendait W.RELEASE_MS pour rendre le véhicule). Le même joueur : elle est close
        -- ici, sans rendre le véhicule, que son jeu tient encore et va reprendre ; un autre joueur attend.
        if old.endAt ~= nil and old.player == player and old.result ~= "stalled" then
            WS.jobs[v:getId()] = nil
            log(string.format("pull of %d ended (%s) at %.2f,%.2f, pulled again at once", v:getId(),
                tostring(old.result), v:getX(), v:getY()))
        else
            why = W.MSG.turning
        end
    end
    if why ~= nil then
        WS.tell(player, why)
        return
    end
    tractor:getModData()[W.KEY.pulling] = true
    WS.save(tractor)
    if isServer() then v:authorizationServerOnSeat(player, true) end
    -- id gardé avec la traction : un véhicule retiré du monde (épave démontée au chalumeau) perd le sien (-1)
    WS.jobs[v:getId()] = { id = v:getId(), player = player, tractor = tractor, target = v, at = now, noiseAt = now, n = args.n }
    WS.noise(tractor)
    WS.go(player, v)
    log(string.format("%s pulls %s %d with tractor %d", tostring(player:getUsername()), v:getScriptName(), v:getId(),
        tractor:getId()))
end

-- Le joueur est-il encore connecté ? (serveur : getOnlinePlayers ; solo : toujours)
function WS.online(player)
    if not isServer() then return true end
    local list = getOnlinePlayers()
    if list == nil then return true end
    for i = 0, list:size() - 1 do
        if list:get(i) == player then return true end
    end
    return false
end

-- Fin d'une traction : le treuil arrêté d'abord (le ModData part chez les joueurs), puis le véhicule rendu au serveur,
-- sauf si quelqu'un le conduit maintenant. L'appel est protégé : avec un joueur déconnecté, il pourrait planter.
function WS.close(job, why)
    WS.jobs[job.id] = nil
    if not W.gone(job.tractor) then
        job.tractor:getModData()[W.KEY.pulling] = nil
        WS.save(job.tractor)
    end
    local target = job.target
    if isServer() and not W.gone(target) and target:getDriver() == nil then
        local ok, err = pcall(function() target:authorizationServerOnSeat(job.player, false) end)
        if not ok then log("giving " .. tostring(target:getId()) .. " back failed: " .. tostring(err)) end
    end
    -- fin « n'avance plus » : le jeu du joueur a pu déplacer sa copie après avoir perdu le véhicule (les pas faits
    -- pendant que la nouvelle voyageait) ; le serveur ne renvoie jamais un véhicule garé : il lui dit où il est
    if isServer() and why == "stalled" and not W.gone(target) and WS.online(job.player) then
        sendServerCommand(job.player, W.MODULE, W.REPLY.at, { target = target:getId(), x = target:getX(),
            y = target:getY() })
    end
    log(string.format("pull of %d ended (%s) at %.2f,%.2f", job.id, tostring(why), target:getX(), target:getY()))
end

-- Le serveur arrête lui-même une traction (véhicule occupé, tracteur qui roule) : le treuil s'arrête et le joueur
-- l'apprend tout de suite ; son jeu s'arrête (WC.refused) même s'il ne voit pas encore ce qui a changé (banc du
-- 17/12/2026 : une conductrice invisible pour les autres jeux, la traction continuait chez bob). Le véhicule reste à ce
-- jeu W.RELEASE_MS, comme après winchDone, le temps que sa dernière position arrive (rendu tout de suite, il restait
-- 0,1 case plus loin chez bob que chez le serveur et alice).
function WS.stopEarly(job, why, key, now)
    job.endAt = now + W.RELEASE_MS
    job.result = why
    if not W.gone(job.tractor) then
        job.tractor:getModData()[W.KEY.pulling] = nil
        WS.save(job.tractor)
    end
    WS.tell(job.player, key)
end

function WS.done(player, args)
    local job = WS.jobs[tonumber(args.target)]
    if job == nil or job.player ~= player or job.n ~= args.n then
        WS.over[player:getUsername()] = args.n
        return
    end
    if job.endAt ~= nil then return end
    -- le treuil s'arrête tout de suite (bruit, son du moteur) ; le véhicule reste au jeu du joueur W.RELEASE_MS, le
    -- temps que sa dernière position arrive (WC.settle), puis WS.check le rend au serveur
    job.endAt = getTimestampMs() + W.RELEASE_MS
    job.result = args.result
    if not W.gone(job.tractor) then
        job.tractor:getModData()[W.KEY.pulling] = nil
        WS.save(job.tractor)
    end
end

function WS.noise(tractor)
    local x, y = W.winch(tractor)
    addSound(nil, math.floor(x), math.floor(y), math.floor(tractor:getZ()), W.NOISE[1], W.NOISE[2])
end

function WS.check(now)
    local ended = {}
    local gap = now - (WS.checkedAt or now)              -- 0.7.2 : la pause du solo ne compte pas dans TIMEOUT_MS
    WS.checkedAt = now
    if gap > W.PAUSE_MS then
        for _, job in pairs(WS.jobs) do job.at = job.at + gap end
    end
    for _, job in pairs(WS.jobs) do
        if job.endAt ~= nil then
            if now >= job.endAt or W.gone(job.target) then table.insert(ended, job) end
        elseif W.gone(job.tractor) or W.gone(job.target) or now - job.at > W.TIMEOUT_MS then
            job.result = "timeout"
            table.insert(ended, job)
        elseif not WS.online(job.player) then
            job.result = "player left"
            table.insert(ended, job)
        elseif W.occupied(job.target) then
            WS.stopEarly(job, "occupied", W.MSG.occupied, now)
        elseif W.speed(job.tractor) >= W.STILL_KMH then
            WS.stopEarly(job, "tractor moving", W.MSG.moving, now)
        elseif now - job.noiseAt >= W.CHECK_MS then
            job.noiseAt = now
            WS.noise(job.tractor)
        end
    end
    for _, job in ipairs(ended) do WS.close(job, job.result) end
    -- 0.7.2 : « il tourne » sans traction : le tracteur est parti de la carte pendant qu'il tirait (WS.close n'a pu l'écrire),
    -- puis revenu ; tirer et décrocher étaient refusés pour toujours
    local busy = {}
    for _, job in pairs(WS.jobs) do busy[job.tractor] = true end
    for _, t in ipairs(W.tractors()) do
        if W.pulling(t) and not busy[t] then
            t:getModData()[W.KEY.pulling] = nil
            WS.save(t)
        end
        local id = W.hooked(t)
        if id ~= nil and WS.jobs[id] == nil then
            local v, hookEnd = W.hookedVehicle(t)
            local drop = v == nil or WS.hooks[t:getId()] ~= v
            if not drop then
                local hx, hy = W.hookPos(v, hookEnd)
                local wx, wy = W.winch(t)
                drop = hx == nil or W.dist(hx, hy, wx, wy) > W.CABLE + 1.0
            end
            if drop then
                WS.setHook(t, nil)
                log(string.format("cable of tractor %d dropped", t:getId()))
            end
        end
    end
end

function WS.tick()
    local now = getTimestampMs()
    if now < WS.nextCheck then return end
    WS.nextCheck = now + 500
    WS.check(now)
end

function WS.onClientCommand(module, command, player, args)
    if module ~= W.MODULE or player == nil then return end
    -- une table vide arrive en nil sur un serveur : les commandes du treuil ont toujours un id, sinon refusées plus loin
    if type(args) ~= "table" then args = {} end
    if command == W.CMD.hook then
        WS.hook(player, args)
    elseif command == W.CMD.unhook then
        WS.unhook(player, args)
    elseif command == W.CMD.pull then
        WS.pull(player, args, getTimestampMs())
    elseif command == W.CMD.done then
        WS.done(player, args)
    end
end

if not WS.installed then
    WS.installed = true
    Events.OnClientCommand.Add(function(module, command, player, args)
        return WS.onClientCommand(module, command, player, args)
    end)
    Events.OnTick.Add(function() return WS.tick() end)
end
