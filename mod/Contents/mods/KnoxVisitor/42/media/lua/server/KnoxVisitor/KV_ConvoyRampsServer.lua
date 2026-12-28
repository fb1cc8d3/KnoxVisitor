-- Knox Visitor 0.6.1 : les rampes de la semi-remorque M1000, côté serveur (serveur dédié, serveur d'une partie
-- hébergée, partie solo). Toute la vérité est ici ; le jeu d'un joueur ne fait que demander, animer et jouer les sons
-- (client/KnoxVisitor/KV_ConvoyRampsClient.lua). Constantes et état : shared/KnoxVisitor/KV_ConvoyRamps.lua.
--
-- 1. Demande d'un joueur (commande « convoyRamps », { vehicle = id, lower = vrai pour abaisser }) : refusée si le
--    convoi roule, si le joueur n'est pas à pied au pied des rampes ou si les rampes bougent déjà (un texte revient au
--    joueur, « convoyRampsNo ») ; sinon le plan du mouvement B (R.plan) est appliqué pas à pas : chaque rampe change
--    dans le ModData de la remorque à son heure (la première tout de suite, la seconde 1,5 s plus tard), et chaque
--    changement est envoyé aux joueurs (transmitModData). Chaque jeu voit le changement et joue l'animation et les
--    sons ; personne ne joue rien au moment de la demande, donc pas de double animation chez celui qui agit.
-- 2. Quand une rampe baissée touche le sol (1,5 s après son départ), un petit bruit au bout de la rampe attire les
--    zombies proches (R.NOISE.land, environ 8 cases).
-- 3. Une fois par seconde, pour chaque remorque vue (init de ses rampes, KV_ConvoyRamps.lua) : la vitesse estimée par
--    le déplacement ; une rampe baissée et 3 km/h ou plus : un bruit à l'arrière (R.NOISE.scrape). Ni usure, ni
--    arrachement, ni chute d'objets, ni relève automatique (choix du joueur du 16/12/2026).
-- Un mouvement en cours est gardé en mémoire seulement : si le serveur s'arrête entre les deux rampes, l'état
-- enregistré reste juste (chaque rampe est écrite à son heure) et la seconde ne bouge pas.
--
-- Preuves (jeu 42.23, media/lua, et pz-modkit lua-api) :
--   - en solo, sendClientCommand déclenche OnClientCommand directement (SinglePlayerClient ; KV_ConvoyClient.lua, notes
--     de pz-modkit examples.py) : la même voie partout ;
--   - getVehicleById(id) : l'id d'un véhicule change quand sa zone est rechargée (banc pz-modkit du 08/12/2026) ; il
--     n'est lu que dans l'échange en cours ;
--   - vehicle:transmitModData() sur le serveur envoie le ModData du véhicule aux joueurs (banc pz-modkit du
--     08/12/2026, lintvehicles.py) ;
--   - addSound(source, x, y, z, rayon, volume) : fait sur le serveur, il a attiré les zombies (banc pz-modkit) ; source
--     nil acceptée ; le jeu s'en sert ainsi (rayon 10 volume 5, 20 et 1, 40 et 10) ;
--   - BaseVehicle : getCurrentSpeedKmHour, getVehicleTowedBy, isRemovedFromWorld, getX, getY, getZ, getModData ;
--     sendServerCommand(joueur, module, commande, args) ; HaloTextHelper.addBadText(joueur, texte)
--     (shared/Vehicles/TimedActions/ISUnlockVehicleDoor.lua l. 41) ;
--   - getText d'une clé du mod sur un serveur dédié rend la clé : la clé est envoyée, le joueur la traduit.

if isClient() then return end

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local R = KV.ConvoyRamps
if R == nil then return end

local RS = KV.ConvoyRampsServer or {}
KV.ConvoyRampsServer = RS

RS.CHECK_MS = 1000        -- contrôle du raclement : une fois par seconde
RS.MIN_SAMPLE_MS = 300    -- estimation de la vitesse au moment d'une demande : sur 0,3 s au moins
RS.JUMP_KMH = 150         -- au-delà, le déplacement est un saut (chargement, téléportation) : ignoré
RS.jobs = RS.jobs or {}   -- mouvements en cours : { v, steps, start, i, lands, done }

-- Texte de refus au joueur : envoyé (multijoueur) ou affiché tout de suite (solo, même Lua que le jeu du joueur).
function RS.tell(player, key)
    if player == nil then return end
    if isServer() then
        sendServerCommand(player, R.MODULE, R.REPLY, { key = key, onlineID = player:getOnlineID() })
        return
    end
    local RC = KV.ConvoyRampsClient
    if RC ~= nil and type(RC.refused) == "function" then
        RC.refused(player, key)
    elseif HaloTextHelper ~= nil then
        HaloTextHelper.addBadText(player, getText(key))
    end
end

function RS.busy(v)
    for i = 1, #RS.jobs do
        if RS.jobs[i].v == v and not RS.jobs[i].done then return true end
    end
    return false
end

-- Vitesse estimée par le déplacement depuis le dernier relevé de e (km/h), ou nil si trop tôt ou un saut.
function RS.estimate(e, v, now)
    if e.x == nil or e.t == nil or now - e.t < RS.MIN_SAMPLE_MS then return nil end
    local dx, dy = v:getX() - e.x, v:getY() - e.y
    local kmh = math.sqrt(dx * dx + dy * dy) / ((now - e.t) / 1000) * 3.6
    if kmh > RS.JUMP_KMH then return nil end
    return kmh
end

-- Le convoi roule-t-il ? La vitesse lue par le jeu (remorque et tracteur qui la tire) et l'estimation par le
-- déplacement (la vitesse d'une remorque lue ailleurs que chez son conducteur peut rester à 0 : KV_ConvoyAxle.lua).
function RS.rolling(v, e, now)
    local speed = math.abs(v:getCurrentSpeedKmHour() or 0)
    local tractor = v:getVehicleTowedBy()
    if tractor ~= nil then speed = math.max(speed, math.abs(tractor:getCurrentSpeedKmHour() or 0)) end
    if e.kmh ~= nil then speed = math.max(speed, e.kmh) end
    local est = RS.estimate(e, v, now)
    if est ~= nil then speed = math.max(speed, est) end
    return speed >= R.STILL_KMH
end

-- Une demande d'un joueur. Renvoie ce qui a été fait (pour dev/test_rampes.lua).
function RS.request(player, args, now)
    if player == nil or type(args) ~= "table" or type(args.vehicle) ~= "number" then return "bad" end
    local v = getVehicleById(args.vehicle)
    if not R.isOurs(v) or v:isRemovedFromWorld() then return "bad" end
    if player:getVehicle() ~= nil then return "bad" end
    -- le convoi qui roule d'abord : un joueur qui court après lit « Arrêtez d'abord le convoi », pas « trop loin »
    -- (banc du 16/12/2026)
    local e = R.track(v)
    if RS.rolling(v, e, now) then
        RS.tell(player, R.MSG.rolling)
        return "rolling"
    end
    if not R.near(v, player, R.REACH) then
        RS.tell(player, R.MSG.far)
        return "far"
    end
    if RS.busy(v) then
        RS.tell(player, R.MSG.busy)
        return "busy"
    end
    local lower = args.lower == true
    local steps, total = R.plan(v:getModData(), lower)
    if steps == nil then return "nothing" end
    local job = { v = v, steps = steps, start = now, total = total, i = 1, lands = {} }
    table.insert(RS.jobs, job)
    print(string.format("[KnoxVisitor] ramps: %s by %s on %s %s, %d ramp(s)", lower and "lower" or "raise",
        tostring(player:getUsername()), tostring(v:getScriptName()), tostring(v:getId()), #steps))
    RS.run(job, now)
    return "ok"
end

-- Petit bruit pour les zombies, en un point du repère de la remorque.
function RS.noise(v, p, n)
    local x, y, z = R.world(v, p)
    addSound(nil, math.floor(x), math.floor(y), math.floor(z), n[1], n[2])
end

-- Avance un mouvement : les pas dont l'heure est venue (ModData, puis un seul envoi), puis les rampes qui touchent le
-- sol. Renvoie vrai quand le mouvement est fini.
function RS.run(job, now)
    local v = job.v
    local changed = false
    while job.i <= #job.steps and now - job.start >= job.steps[job.i].at do
        local s = job.steps[job.i]
        v:getModData()[R.KEY[s.side]] = s.down
        changed = true
        if s.down then table.insert(job.lands, { side = s.side, at = s.at + R.MOVE_MS }) end
        job.i = job.i + 1
    end
    if changed and isServer() then v:transmitModData() end
    for k = #job.lands, 1, -1 do
        local land = job.lands[k]
        if now - job.start >= land.at then
            table.remove(job.lands, k)
            RS.noise(v, R.TIP[land.side], R.NOISE.land)
        end
    end
    job.done = job.i > #job.steps and #job.lands == 0 and now - job.start >= job.total
    return job.done
end

-- Une fois par seconde : vitesse de chaque remorque vue, raclement des rampes baissées, capacité du coffre remise
-- (R.keepCapacity : le jeu la recalcule à chaque changement d'état de la pièce).
function RS.check(now)
    for k = #R.trailers, 1, -1 do
        local e = R.trailers[k]
        local v = e.v
        if v == nil or v:isRemovedFromWorld() then
            table.remove(R.trailers, k)
        else
            e.kmh = RS.estimate(e, v, now) or 0
            e.x, e.y, e.t = v:getX(), v:getY(), now
            R.keepCapacity(v)
            if e.kmh >= R.SCRAPE_KMH and R.anyDown(v:getModData()) then
                RS.noise(v, { 0, 0, R.TIP.L[3] }, R.NOISE.scrape)
            end
        end
    end
end

function RS.tick()
    local now = getTimestampMs()
    for k = #RS.jobs, 1, -1 do
        local job = RS.jobs[k]
        if job.v == nil or job.v:isRemovedFromWorld() or RS.run(job, now) then table.remove(RS.jobs, k) end
    end
    if RS.nextCheck ~= nil and now < RS.nextCheck then return end
    RS.nextCheck = now + RS.CHECK_MS
    RS.check(now)
end

function RS.onClientCommand(module, command, player, args)
    if module ~= R.MODULE or command ~= R.COMMAND then return end
    RS.request(player, args, getTimestampMs())
end

if not RS.installed then
    RS.installed = true
    Events.OnClientCommand.Add(function(module, command, player, args)
        return RS.onClientCommand(module, command, player, args)
    end)
    Events.OnTick.Add(function() return RS.tick() end)
end
