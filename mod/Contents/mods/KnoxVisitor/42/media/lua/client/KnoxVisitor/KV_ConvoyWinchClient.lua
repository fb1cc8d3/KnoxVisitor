-- Knox Visitor 0.6.1 : le treuil du tracteur, dans le jeu de chaque joueur (et en solo). Le serveur décide
-- (server/KnoxVisitor/KV_ConvoyWinchServer.lua) ; réglages, règles et mesures du banc : shared/KnoxVisitor/KV_ConvoyWinch.lua.
--
-- 1. Le menu radial du véhicule, dehors (ISVehicleMenu.doTowingMenu, enveloppé comme pour les rampes) :
--      - sur un véhicule que le treuil d'un tracteur atteint : « Accrocher le câble du treuil » ; le joueur va au bout
--        le plus proche du treuil, puis une action de 2 s ; la demande part à la fin ;
--      - sur le tracteur (ou sa remorque), câble accroché : « Treuil : tirer le véhicule » (le joueur va aux commandes,
--        flanc gauche derrière la cabine) et « Décrocher le câble du treuil » ; sur le véhicule accroché : « Décrocher » ;
--      - le treuil ne sert que tracteur seul : attelé à sa remorque, « Accrocher » et « Tirer » restent au menu mais sont
--        refusés avec la raison (« Détachez d'abord la remorque du tracteur. »), pour que le joueur sache quoi faire.
-- 2. L'action « tirer » : la demande part au début ; quand le serveur a confié le véhicule à ce jeu (winchGo), chaque
--    image le déplace vers le treuil (setWorldTransform, puis updatePhysicsNetwork en multijoueur : les autres le voient
--    glisser), tant que ce jeu le tient (WC.holds). Fin : 5 cases tirées, crochet à 4 cases du treuil, obstacle devant
--    le bord qui avance (mur, arbre, objet plein, autre véhicule, personne), véhicule plus tenu par ce jeu ou coincé
--    (« n'avance plus »), refus du serveur (véhicule occupé, tracteur qui roule), ou action arrêtée ; winchDone part
--    alors au serveur.
-- 3. Pour chaque joueur, chaque câble accroché est dessiné (renderlinef sur l'écran, comme le fil de campagne d'un mod
--    d'essai de pz-modkit) : version C choisie par le joueur le 17/12/2026, « tressé, avec crochet ». Il va du treuil au
--    rouleau du bout du châssis (W.ROLLER), puis descend au crochet ; lâche, il pend en chaînette jusqu'à toucher la
--    route, tendu pendant la traction ; ses torons (fins traits clairs en biais) défilent vers le treuil quand il tire ;
--    son ombre est au sol sous le brin qui descend, et le crochet est dessiné au bout. Avant : deux traits droits du
--    treuil au crochet, en travers du plateau (« pas très ressemblant à un câble », remarque du joueur). Sons :
--    accroché, décroché, et le moteur du treuil qui tourne.
--    Un câble dont le crochet est plus loin que le câble n'est ni dessiné ni entendu (câble d'une autre session) ; le
--    son « accroché » n'est joué que pour un câble posé sous les yeux de ce jeu, pas pour un tracteur qui arrive avec
--    son câble (zone chargée).
-- 4. Aucun refus muet (2e brainstorm du convoi, 17/12/2026) : une traction arrêtée dit pourquoi (W.whyStopPull, le
--    véhicule qui n'avance plus), et une marche impossible jusqu'au crochet ou aux commandes aussi (setOnFail, comme
--    l'attelage du jeu).
--
-- Preuves (jeu 42.23, media/lua) :
--   - client/Vehicles/ISUI/ISVehicleMenu.lua : showRadialMenuOutside appelle doTowingMenu(playerObj, vehicle, menu) pour
--     le véhicule choisi par getVehicleToInteractWith, épaves comprises ;
--   - client/Vehicles/TimedActions/ISPathFindAction.lua l. 122 : pathToLocationF(personnage, x, y, z) ; l. 98
--     setOnFail(fonction, arguments) : appelée quand le chemin échoue, puis la file est vidée (l. 22-32) ;
--   - client/Vehicles/TimedActions/ISAttachTrailerToVehicle.lua : setActionAnim("VehicleTrailer") ;
--   - scripts/generated/sounds : VehicleTowAttach, VehicleTowDetach, GarageDoorOpen ;
--   - lua_api de pz-modkit : isoToScreenX/Y(joueur, x, y, z), getRenderer():renderlinef, IsoGridSquare.isSolid,
--     isSolidTrans, getTree, isBlockedTo, getMovingObjects, getVehicleContainer.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local W = KV.ConvoyWinch

KV.ConvoyWinchClient = KV.ConvoyWinchClient or {}
local WC = KV.ConvoyWinchClient

WC.HOOK_MS = 2000             -- accrocher ou décrocher : 2 s
WC.REFRESH_MS = 250           -- câbles et sons revus 4 fois par seconde
WC.DRAW_RANGE = 60            -- câble dessiné à 60 cases au plus du joueur
WC.ICON = "media/ui/ZoomIn.png"         -- icône des tranches de remorquage du jeu
WC.ICON_OFF = "media/ui/ZoomOut.png"
WC.STEEL = { 0.20, 0.21, 0.22 }         -- acier du câble et du crochet
WC.LIGHT = { 0.70, 0.71, 0.72 }         -- torons et reflet du crochet
WC.SHADOW_ALPHA = 0.22                  -- ombre au sol du brin qui descend
WC.STRAND_PX = 3.5                      -- un toron tous les 3,5 pixels au zoom 1
WC.STRAND_SPEED = 24                    -- défilement des torons pendant la traction, pixels par seconde au zoom 1
WC.STRAND_PERIOD_MS = 60000             -- la phase repart de 0 chaque minute (un nombre petit, jamais l'horloge entière)
WC.STRANDS_MAX = 2000                   -- torons au plus par tronçon du câble
WC.SAG_TAUT = 0.02                      -- flèche tendu : 2 % de la longueur du brin
WC.SAG_SLACK = 0.12                     -- flèche lâche : 12 % de la longueur...
WC.SAG_MAX = 1.4                        -- ... 1,4 m au plus (le câble touche alors la route)

WC.END_MSG = { stuck = W ~= nil and W.MSG.stuck, close = W ~= nil and W.MSG.close,
    stalled = W ~= nil and W.MSG.stalled }      -- fin d'une traction -> texte au joueur

WC.go = WC.go or {}           -- par id du véhicule tiré : vrai quand le serveur l'a confié à ce jeu
WC.cables = WC.cables or {}   -- par id de tracteur : { t, v, hookEnd, pulling, motorAt }
WC.settle = WC.settle or {}   -- par id du véhicule tiré : heure jusqu'à laquelle ce jeu renvoie sa position
WC.known = WC.known or {}     -- par id de tracteur : vu par ce jeu au tour d'avant
WC.nextRefresh = WC.nextRefresh or 0

local function now() return getTimestampMs() end

WC.said = WC.said or {}       -- texte .. joueur local : heure où il a été dit
WC.SAY_GAP_MS = 1500          -- le même texte n'est pas redit dans la seconde et demie

-- Un texte au joueur. L'arrêt vu par ce jeu et la clôture du serveur (véhicule occupé, tracteur qui roule) arrivent
-- souvent ensemble : le même texte n'est pas dit deux fois de suite (comme pour les rampes, RC.say).
function WC.halo(chr, key)
    if chr == nil or key == nil or key == "bad" then return end
    local k = key .. ":" .. tostring(chr:getPlayerNum())
    local t = now()
    local last = WC.said[k]
    if last ~= nil and t - last < WC.SAY_GAP_MS then return end
    WC.said[k] = t
    HaloTextHelper.addBadText(chr, getText(key))
end

-- La marche jusqu'à (x, y, z) ; si le jeu ne trouve pas de chemin, le texte failKey (la file est vidée par le jeu).
function WC.walk(playerObj, x, y, z, failKey)
    local a = ISPathFindAction:pathToLocationF(playerObj, x, y, z)
    a:setOnFail(WC.halo, playerObj, failKey)
    ISTimedActionQueue.add(a)
end

-- ---------------------------------------------------------------- mouvement et obstacles

-- Déplace le véhicule de (dx, dy) cases. Repère physique : x = case x + 64 000, y = hauteur, z = case y + 64 000.
-- Rend ce que l'arrondi a mangé, à ajouter au pas suivant (0.7.5) : ces nombres sont des « float », qui avancent à cette
-- distance par pas de 0,0078 case. À chaque image, la petite part de travers était arrondie à zéro : le véhicule
-- partait droit le long d'un axe au lieu de suivre le câble, jusqu'à 1,3 case à côté.
function WC.moveBy(v, dx, dy)
    local tr = v:getWorldTransform(Transform.new())
    local o = tr:getOrigin()
    local x, z = o:x(), o:z()
    o:set(x + dx, o:y(), z + dy)
    local restX, restY = dx - (o:x() - x), dy - (o:z() - z)
    v:setWorldTransform(tr)
    if isClient() then v:updatePhysicsNetwork() end
    return restX, restY
end

local function closer(ax, ay, x, y, d) return (ax - x) * (ax - x) + (ay - y) * (ay - y) < d * d end

-- Un obstacle devant le bord du véhicule qui avance de d cases dans la direction (ux, uy) ? Sur un flanc (0.7.5), une
-- case que l'épave touche déjà ne compte pas, et un arbre ou une personne compte à sa vraie place : sinon une épave
-- garée le long d'un arbre ne partirait plus.
function WC.blocked(v, ux, uy, d)
    local f = v:getForwardVector(Vector3f.new())
    local ex = v:getScript():getExtents()
    local z = math.floor(v:getZ())
    local cell = getCell()
    local pts = W.leadingPoints(v:getX(), v:getY(), f:x(), f:z(), ex:x(), ex:z(), ux, uy)
    local under = {}
    for _, p in ipairs(pts) do
        p.from = cell:getGridSquare(math.floor(p[1]), math.floor(p[2]), z)
        if p.from ~= nil then under[p.from] = true end
    end
    for _, p in ipairs(pts) do
        local ax, ay, flank, from = p[1] + ux * (d + W.AHEAD), p[2] + uy * (d + W.AHEAD), p[3], p.from
        local sq = cell:getGridSquare(math.floor(ax), math.floor(ay), z)
        if not flank or sq == nil or not under[sq] then
            if sq == nil or sq:isSolid() or sq:isSolidTrans() then return true end
            if from ~= nil and from ~= sq and from:isBlockedTo(sq) then return true end
            local other = sq:getVehicleContainer()
            if other ~= nil and other ~= v then return true end
        end
        if sq ~= nil then
            if sq:getTree() ~= nil and (not flank or closer(ax, ay, sq:getX() + 0.5, sq:getY() + 0.5, W.TRUNK)) then return true end
            local objs = sq:getMovingObjects()
            for i = 0, objs:size() - 1 do
                local o = objs:get(i)
                if instanceof(o, "BaseVehicle") then
                    if o ~= v and not flank then return true end
                elseif instanceof(o, "IsoPlayer") and (not flank or closer(ax, ay, o:getX(), o:getY(), W.BODY)) then
                    return true
                end
            end
        end
    end
    return false
end

-- ---------------------------------------------------------------- réponses du serveur

-- Ce jeu tient-il le véhicule (sa physique, ce que le serveur et les autres voient) ? L'énumération d'autorité n'est
-- pas lisible en Lua : le texte de BaseVehicle.getAuthorizationDescription, « auth=Local » (ou LocalCollide) dans le
-- jeu à qui le serveur l'a confié. Banc du 17/12/2026 : un jeu qui ne le tient plus le déplace quand même chez lui
-- (setWorldTransform), sans que le serveur ni les autres le voient (4 cases d'écart).
function WC.holds(v)
    if not isClient() then return true end
    local d = v:getAuthorizationDescription()
    return d ~= nil and string.find(tostring(d), "auth=Local", 1, true) ~= nil
end

function WC.currentAction(chr)
    local q = ISTimedActionQueue ~= nil and ISTimedActionQueue.getTimedActionQueue(chr) or nil
    local cur = q ~= nil and q.current or nil
    if cur ~= nil and cur.KV_convoyWinch then return cur end
    return nil
end

function WC.refused(chr, key)
    WC.halo(chr, key)
    local cur = chr ~= nil and WC.currentAction(chr) or nil
    if cur ~= nil then cur.refused = true end
end

function WC.onGo(targetId)
    WC.go[targetId] = true
end

-- le serveur dit où il a le véhicule après une fin « n'avance plus » : la copie de ce jeu y revient (si ce jeu ne
-- le tient pas : rien n'est envoyé, seule sa copie bouge)
function WC.onAt(targetId, x, y)
    local v = targetId ~= nil and getVehicleById(targetId) or nil
    if v == nil or x == nil or y == nil or WC.holds(v) then return end
    WC.moveBy(v, x - v:getX(), y - v:getY())
end

function WC.onServerCommand(module, command, args)
    if module ~= W.MODULE or type(args) ~= "table" then return end
    if command == W.REPLY.no then
        WC.refused(KV.localPlayer(args.onlineID), args.key)
    elseif command == W.REPLY.go then
        WC.onGo(tonumber(args.target))
    elseif command == W.REPLY.at then
        WC.onAt(tonumber(args.target), tonumber(args.x), tonumber(args.y))
    end
end

-- ---------------------------------------------------------------- actions

local function face(chr, x, y)
    if x ~= nil then chr:faceLocationF(x, y) end
end

-- accrocher ou décrocher (au bout du véhicule ou aux commandes) : 2 s, la demande part à la fin
function WC.hookClass()
    if WC.HookAction ~= nil then return WC.HookAction end
    if ISBaseTimedAction == nil then return nil end
    local Act = ISBaseTimedAction:derive("KV_ConvoyWinchHook")

    function Act:isValidStart()
        if self.unhook then return W.hooked(self.tractor) ~= nil and not W.pulling(self.tractor) end
        local why = W.whyNotHook(self.character, self.target)
        if why ~= nil then
            WC.halo(self.character, why)
            return false
        end
        return true
    end

    function Act:isValid()
        return self.character:getVehicle() == nil
    end

    function Act:waitToStart()
        face(self.character, self.fx, self.fy)
        return self.character:shouldBeTurning()
    end

    function Act:update()
        face(self.character, self.fx, self.fy)
        if now() - self.startMs >= self.durationMs then self:forceComplete() end
    end

    function Act:start()
        self:setActionAnim("VehicleTrailer")
        self.startMs = now()
        if self.character:isTimedActionInstant() then self.durationMs = 0 end
    end

    function Act:stop()
        ISBaseTimedAction.stop(self)
    end

    function Act:perform()
        if self.unhook then
            sendClientCommand(self.character, W.MODULE, W.CMD.unhook, { tractor = self.tractor:getId() })
        else
            sendClientCommand(self.character, W.MODULE, W.CMD.hook, { target = self.target:getId() })
        end
        ISBaseTimedAction.perform(self)
    end

    function Act:new(character, target, tractor, unhook, fx, fy)
        local o = ISBaseTimedAction.new(self, character)
        o.target, o.tractor, o.unhook = target, tractor, unhook == true
        o.fx, o.fy = fx, fy
        o.maxTime = -1
        o.startMs = 0
        o.durationMs = WC.HOOK_MS
        o.KV_convoyWinch = true
        return o
    end

    WC.HookAction = Act
    return Act
end

-- tirer : la demande part au début ; le véhicule bouge dans ce jeu une fois confié par le serveur
function WC.pullClass()
    if WC.PullAction ~= nil then return WC.PullAction end
    if ISBaseTimedAction == nil then return nil end
    local Act = ISBaseTimedAction:derive("KV_ConvoyWinchPull")

    function Act:isValidStart()
        local why = W.whyNotPull(self.character, self.tractor)
        if why ~= nil then
            WC.halo(self.character, why)
            return false
        end
        return true
    end

    -- vu à chaque image, tour d'avant compris : la raison est gardée et dite une fois (finish, ou stop avant le départ)
    function Act:isValid()
        local why = W.whyStopPull(self.character, self.tractor, self.target)
        if why ~= nil then self.stopWhy = why end
        return why == nil
    end

    function Act:waitToStart()
        face(self.character, W.winch(self.tractor))
        return self.character:shouldBeTurning()
    end

    function Act:start()
        self:setActionAnim("VehicleTrailer")
        self.startMs = now()
        self.goMs = self.startMs
        self.sentN = self.startMs           -- 0.7.5 : le numéro de cette traction (startMs, lui, saute les pauses du solo)
        WC.go[self.target:getId()] = nil
        sendClientCommand(self.character, W.MODULE, W.CMD.pull,
            { tractor = self.tractor:getId(), target = self.target:getId(), n = self.sentN })
    end

    function Act:update()
        face(self.character, W.winch(self.tractor))
        if self.refused then
            self:forceStop()
            return
        end
        local t = now()
        -- 0.7.2 : en solo, l'horloge avance pendant la pause et l'action non : 3 s de pause arrêtaient le treuil
        local gap = t - (self.lastMs or t)
        self.lastMs = t
        if gap > W.PAUSE_MS then
            for _, k in ipairs({ "startMs", "goMs", "goAt", "progMs" }) do
                if self[k] ~= nil then self[k] = self[k] + gap end
            end
        end
        if not self.go then
            if WC.go[self.target:getId()] then
                self.go = true
                self.goMs, self.goAt = t, t
            elseif t - self.startMs > W.GO_WAIT_MS then
                self:forceStop()
            end
            return
        end
        -- ce jeu ne tient plus le véhicule (le serveur l'a repris, un autre joueur l'a heurté), ou ne l'a pas reçu en
        -- 1 s : le déplacer ne changerait que sa copie ; fin, « n'avance plus »
        if WC.holds(self.target) then
            self.held = true
        elseif self.held or t - self.goAt > W.HOLD_WAIT_MS then
            self.result = "stalled"
            self:forceComplete()
            return
        else
            return
        end
        local wx, wy = W.winch(self.tractor)
        local hx, hy = W.hookPos(self.target, self.hookEnd)
        if hx == nil then
            self:forceStop()
            return
        end
        -- le chemin fait se lit sur la position du crochet, pas sur la somme des pas : le jeu allonge ces petits pas
        -- faits à chaque image (vu au banc le 17/12/2026 : 5,77 cases pour 5 demandées en dédié, 1,2 case par seconde
        -- au lieu de 0,8 en partie hébergée ; un seul pas d'une case, lui, fait 1,000 case)
        if self.hx0 == nil then self.hx0, self.hy0 = hx, hy end
        self.moved = W.dist(self.hx0, self.hy0, hx, hy)
        -- le véhicule n'avance plus (coincé : la physique le remet en place) : fin, sans attendre
        if self.progMs == nil or self.moved >= self.progMoved + W.STALL_MIN then
            self.progMs, self.progMoved = t, self.moved
        elseif t - self.progMs > W.STALL_MS then
            self.result = "stalled"
            self:forceComplete()
            return
        end
        -- le pas de cette image : ce qui manque pour 0,8 case par seconde depuis le départ ; 0,1 s au plus, et un jeu
        -- qui a calé ne rattrape pas son retard d'un coup
        local dt = (t - self.goMs) / 1000 - self.moved / W.SPEED
        if dt > 0.1 then
            dt = 0.1
            self.goMs = t - (self.moved / W.SPEED + 0.1) * 1000
        end
        local dx, dy, why = W.step(hx, hy, wx, wy, self.moved, dt)
        if dx == nil then
            self.result = why
            self:forceComplete()
            return
        end
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= 0 then return end
        if WC.blocked(self.target, dx / d, dy / d, d) then
            self.result = "stuck"
            self:forceComplete()
            return
        end
        self.restX, self.restY = WC.moveBy(self.target, dx + (self.restX or 0), dy + (self.restY or 0))
    end

    function Act:finish()
        if self.finished then return end
        self.finished = true
        WC.go[self.target:getId()] = nil
        if isClient() and self.go then WC.settle[self.target:getId()] = now() + W.SETTLE_MS end
        -- la fin de la traction, ou la raison de son arrêt (isValid faux) ; un refus du serveur a déjà son message
        -- (WC.refused)
        local key = WC.END_MSG[self.result]
        if key == nil and not self.refused then key = self.stopWhy end
        WC.halo(self.character, key)
        sendClientCommand(self.character, W.MODULE, W.CMD.done, { tractor = self.tractor:getId(),
            target = self.target:getId(), n = self.sentN, moved = self.moved, result = self.result or self.stopWhy or "stopped" })
    end

    function Act:stop()
        if self.startMs > 0 then
            self:finish()
        elseif not self.refused then
            WC.halo(self.character, self.stopWhy)    -- arrêtée pendant que le personnage se tournait
        end
        ISBaseTimedAction.stop(self)
    end

    function Act:perform()
        self:finish()
        ISBaseTimedAction.perform(self)
    end

    function Act:new(character, tractor, target, hookEnd)
        local o = ISBaseTimedAction.new(self, character)
        o.tractor, o.target, o.hookEnd = tractor, target, hookEnd
        o.maxTime = -1
        o.startMs = 0
        o.moved = 0
        o.KV_convoyWinch = true
        return o
    end

    WC.PullAction = Act
    return Act
end

-- ---------------------------------------------------------------- menu radial

-- un pas plus loin que le point d'attache, dans l'axe du véhicule (on ne marche pas dans le pare-chocs)
function WC.standAt(v, hookEnd)
    local hx, hy = W.hookPos(v, hookEnd)
    local dx, dy = hx - v:getX(), hy - v:getY()
    local n = math.sqrt(dx * dx + dy * dy)
    if n < 0.01 then return hx, hy end
    return hx + dx / n * 0.8, hy + dy / n * 0.8
end

function WC.onHook(playerObj, target)
    local Act = WC.hookClass()
    if Act == nil then return end
    -- le joueur choisit depuis le menu, à quelques cases : seule la distance au crochet attend qu'il y soit
    local why = W.whyNotHook(playerObj, target)
    if why ~= nil and why ~= W.MSG.farHook then return WC.halo(playerObj, why) end
    local t, hookEnd = W.tractorFor(target)
    if t == nil then return WC.halo(playerObj, hookEnd) end
    local x, y = WC.standAt(target, hookEnd)
    local hx, hy = W.hookPos(target, hookEnd)
    WC.walk(playerObj, x, y, target:getZ(), W.MSG.noWayHook)
    ISTimedActionQueue.add(Act:new(playerObj, target, nil, false, hx, hy))
end

function WC.onUnhook(playerObj, tractor, target, hookEnd)
    local Act = WC.hookClass()
    if Act == nil then return end
    local fx, fy
    if target ~= nil and hookEnd ~= nil then
        fx, fy = W.hookPos(target, hookEnd)
        local x, y = WC.standAt(target, hookEnd)
        WC.walk(playerObj, x, y, target:getZ(), W.MSG.noWayHook)
    else
        fx, fy = W.winch(tractor)
        local x, y = W.controls(tractor)
        WC.walk(playerObj, x, y, tractor:getZ(), W.MSG.noWayControls)
    end
    ISTimedActionQueue.add(Act:new(playerObj, target, tractor, true, fx, fy))
end

function WC.onPull(playerObj, tractor)
    local Act = WC.pullClass()
    local v, hookEnd = W.hookedVehicle(tractor)
    if Act == nil or v == nil then return end
    local x, y = W.controls(tractor)
    WC.walk(playerObj, x, y, tractor:getZ(), W.MSG.noWayControls)
    ISTimedActionQueue.add(Act:new(playerObj, tractor, v, hookEnd))
end

-- le tracteur dont il s'agit quand le menu vise le tracteur ou sa remorque
function WC.tractorOf(vehicle)
    if W.isTractor(vehicle) then return vehicle end
    local by = vehicle:getVehicleTowedBy()
    if W.isTractor(by) then return by end
    return nil
end

function WC.addSlices(playerObj, vehicle, menu)
    if playerObj:getVehicle() ~= nil or vehicle == nil then return end
    local px, py = playerObj:getX(), playerObj:getY()
    local tractor = WC.tractorOf(vehicle)
    if tractor ~= nil then
        local v, hookEnd = W.hookedVehicle(tractor)
        local cx, cy = W.controls(tractor)
        if v ~= nil and W.dist(px, py, cx, cy) <= W.MENU_REACH and not W.pulling(tractor) then
            menu:addSlice(getText(W.MSG.pull), getTexture(WC.ICON), WC.onPull, playerObj, tractor)
            menu:addSlice(getText(W.MSG.unhook), getTexture(WC.ICON_OFF), WC.onUnhook, playerObj, tractor, nil, nil)
        end
        return
    end
    if W.NOT_PULLED[vehicle:getScriptName()] then return end
    local holder = W.holder(vehicle)
    if holder ~= nil then
        if not W.pulling(holder) then
            local _, hookEnd = W.hooked(holder)
            menu:addSlice(getText(W.MSG.unhook), getTexture(WC.ICON_OFF), WC.onUnhook, playerObj, holder, vehicle,
                hookEnd)
        end
        return
    end
    -- un tracteur attelé atteint le véhicule : la tranche reste, le refus dira de détacher la remorque
    local t, why = W.tractorFor(vehicle)
    if (t ~= nil or why == W.MSG.hitched) and W.dist(px, py, vehicle:getX(), vehicle:getY()) <= W.MENU_REACH then
        menu:addSlice(getText(W.MSG.hook), getTexture(WC.ICON), WC.onHook, playerObj, vehicle)
    end
end

function WC.installMenu()
    local M = ISVehicleMenu
    if M == nil or type(M.doTowingMenu) ~= "function" or M.KV_convoyWinch then return false end
    local original = M.doTowingMenu
    M.KV_convoyWinch = true
    M.doTowingMenu = function(playerObj, vehicle, menu)
        local result = original(playerObj, vehicle, menu)
        local ok, err = pcall(WC.addSlices, playerObj, vehicle, menu)
        if not ok then print("[KnoxVisitor] winch: menu failed: " .. tostring(err)) end
        return result
    end
    return true
end

-- ---------------------------------------------------------------- câbles et sons, pour chaque joueur

-- 0.7.4 : playSoundImpl, pour ce jeu seul ; chaque jeu proche joue les siens (playSound les envoyait en plus aux autres)
function WC.play(x, y, z, name)
    getWorld():getFreeEmitter(x, y, z):playSoundImpl(name, false, nil)
end

function WC.refresh(t)
    local seen = {}
    for _, tr in ipairs(W.tractors()) do
        local id = tr:getId()
        seen[id] = true
        local v, hookEnd = W.hookedVehicle(tr)
        if v ~= nil and not W.cableOk(tr, v, hookEnd) then v = nil end     -- câble d'une autre session
        local c = WC.cables[id]
        if v ~= nil and c == nil then
            -- le son seulement pour un câble posé sous les yeux de ce jeu : un tracteur qui arrive avec son câble (zone
            -- chargée, joueur qui se connecte) n'en fait pas
            local hx, hy = W.hookPos(v, hookEnd)
            if hx ~= nil and WC.known[id] then WC.play(hx, hy, v:getZ(), W.SOUNDS.hook) end
            c = { motorAt = 0 }
            WC.cables[id] = c
        elseif v == nil and c ~= nil then
            if c.v ~= nil and not W.gone(c.v) then
                local hx, hy = W.hookPos(c.v, c.hookEnd)
                if hx ~= nil then WC.play(hx, hy, c.v:getZ(), W.SOUNDS.unhook) end
            end
            WC.cables[id] = nil
            c = nil
        end
        if c ~= nil then
            c.t, c.v, c.hookEnd = tr, v, hookEnd
            c.pulling = W.pulling(tr)
            if c.pulling and t >= c.motorAt then
                c.motorAt = t + W.MOTOR_EVERY_MS
                local wx, wy = W.winch(tr)
                WC.play(wx, wy, tr:getZ(), W.SOUNDS.motor)
            elseif not c.pulling then
                c.motorAt = 0
            end
        end
    end
    for id, _ in pairs(WC.cables) do
        if not seen[id] then WC.cables[id] = nil end
    end
    WC.known = seen
end

function WC.tick()
    local t = now()
    local over = {}
    for id, untilMs in pairs(WC.settle) do
        local v = getVehicleById(id)
        if t > untilMs or W.gone(v) then table.insert(over, id) else v:updatePhysicsNetwork() end
    end
    for _, id in ipairs(over) do WC.settle[id] = nil end
    if t < WC.nextRefresh then return end
    WC.nextRefresh = t + WC.REFRESH_MS
    WC.refresh(t)
end

-- ---------------------------------------------------------------- dessin du câble (version C)

-- reste de a / b, sans l'opérateur % : au banc (17/12/2026), « phase % step » avec une phase tirée de l'horloge
-- (getTimestampMs, environ 4e10 une fois mise en pixels) a figé le jeu au premier dessin d'une traction ; la boucle des
-- torons partait d'un reste énorme. math.floor sur un nombre réel ne déborde pas.
function WC.rest(a, b)
    return a - math.floor(a / b) * b
end

local function outside(v, p)
    return p[1] < v[1] or p[2] < v[2] or p[1] > v[3] or p[2] > v[4]
end

local function line(r, a, b, col, alpha, w)
    local v = WC.view                 -- écran partagé : rien ne déborde sur la part d'un autre joueur
    if v ~= nil and (outside(v, a) or outside(v, b)) then return end
    r:renderlinef(nil, a[1], a[2], b[1], b[2], col[1], col[2], col[3], alpha, w)
end

-- les points à l'écran d'un brin de P à Q (x, y, hauteur en m), avec une flèche « sag » au milieu ; au sol : l'ombre
function WC.strand(n, base, P, Q, sag, steps, ground)
    local pts = {}
    for i = 0, steps do
        local t = i / steps
        local h = P[3] + (Q[3] - P[3]) * t - sag * 4 * t * (1 - t)
        if h < 0.03 then h = 0.03 end
        if ground then h = 0 end
        local x, y = P[1] + (Q[1] - P[1]) * t, P[2] + (Q[2] - P[2]) * t
        local z = base + h / W.Z_LEVEL
        pts[#pts + 1] = { isoToScreenX(n, x, y, z), isoToScreenY(n, x, y, z) }
    end
    return pts
end

-- le câble le long des points : l'acier, puis les torons en biais, décalés de « phase » pixels
function WC.rope(r, pts, k, phase)
    local w = math.max(1, math.floor(2 * k + 0.5)) + 1
    for i = 1, #pts - 1 do line(r, pts[i], pts[i + 1], WC.STEEL, 1.0, w) end
    local step = WC.STRAND_PX * k
    local hw = w / 2
    for i = 1, #pts - 1 do
        local a, b = pts[i], pts[i + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local len = math.sqrt(dx * dx + dy * dy)
        if len > 0.01 then
            local ux, uy = dx / len, dy / len
            local s = step - WC.rest(phase, step)
            local count = 0
            while s < len and count < WC.STRANDS_MAX do      -- borne : jamais une boucle sans fin dans le dessin
                count = count + 1
                local cx, cy = a[1] + ux * s, a[2] + uy * s
                line(r, { cx + uy * hw - ux * hw * 0.9, cy - ux * hw - uy * hw * 0.9 },
                    { cx - uy * hw + ux * hw * 0.9, cy + ux * hw + uy * hw * 0.9 }, WC.LIGHT, 0.45, 1)
                s = s + step
            end
        end
    end
end

-- le crochet, sous le point d'attache (x, y à l'écran)
function WC.hook(r, x, y, k)
    local s = 3 * k
    local P = { { x, y }, { x, y + 2 * s }, { x - 0.6 * s, y + 3 * s }, { x - 1.6 * s, y + 3 * s },
        { x - 2.2 * s, y + 2.2 * s } }
    local w = math.max(2, math.floor(2 * k))
    for i = 1, #P - 1 do line(r, P[i], P[i + 1], WC.STEEL, 1.0, w) end
    for i = 1, #P - 1 do
        line(r, { P[i][1] + 0.6, P[i][2] - 0.6 }, { P[i + 1][1] + 0.6, P[i + 1][2] - 0.6 }, WC.LIGHT, 0.7, 1)
    end
end

-- Un joueur de ce jeu : son point de vue, son zoom, et sa part de l'écran (écran partagé, 0.7.2 : seul celui du premier
-- joueur montrait le câble).
function WC.drawFor(player)
    local n = player:getPlayerNum()
    local px, py = player:getX(), player:getY()
    local r = getRenderer()
    local k = 1 / math.max(getCore():getZoom(n), 0.25)     -- pixels par pixel du zoom 1
    for _, c in pairs(WC.cables) do
        if c.t ~= nil and c.v ~= nil and not W.gone(c.t) and not W.gone(c.v) then
            local wx, wy, wh = W.winch(c.t)
            local hx, hy, hh = W.hookPos(c.v, c.hookEnd)
            if hx ~= nil and W.dist(px, py, wx, wy) <= WC.DRAW_RANGE then
                local base = c.t:getZ()
                local rx, ry, rh = W.point(c.t, W.ROLLER)
                local Wp, Rp, Hp = { wx, wy, wh }, { rx, ry, rh }, { hx, hy, math.max(hh, 0.05) }
                local L = W.dist(rx, ry, hx, hy)
                local sag = WC.SAG_TAUT * L
                if not c.pulling then sag = math.min(WC.SAG_SLACK * L, WC.SAG_MAX) end
                local shadow = WC.strand(n, base, Rp, Hp, 0, 12, true)
                local sw = math.max(2, math.floor(4 * k))
                for i = 1, #shadow - 1 do line(r, shadow[i], shadow[i + 1], { 0, 0, 0 }, WC.SHADOW_ALPHA, sw) end
                local phase = 0
                if c.pulling then phase = WC.rest(now(), WC.STRAND_PERIOD_MS) / 1000 * WC.STRAND_SPEED * k end
                WC.rope(r, WC.strand(n, base, Wp, Rp, 0, 4, false), k, phase)
                WC.rope(r, WC.strand(n, base, Rp, Hp, sag, 16, false), k, phase)
                local z = c.v:getZ() + Hp[3] / W.Z_LEVEL
                WC.hook(r, isoToScreenX(n, hx, hy, z), isoToScreenY(n, hx, hy, z), k)
            end
        end
    end
end

function WC.draw()
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player ~= nil then
            WC.view = getNumActivePlayers() > 1 and { getPlayerScreenLeft(i), getPlayerScreenTop(i),
                getPlayerScreenLeft(i) + getPlayerScreenWidth(i), getPlayerScreenTop(i) + getPlayerScreenHeight(i) } or nil
            WC.drawFor(player)
        end
    end
    WC.view = nil
end

if W ~= nil then
    WC.installMenu()
    if not WC.installed then
        WC.installed = true
        Events.OnGameStart.Add(function() WC.installMenu() end)
        Events.OnServerCommand.Add(function(module, command, args) return WC.onServerCommand(module, command, args) end)
        Events.OnTick.Add(function() return WC.tick() end)
        Events.OnPreUIDraw.Add(function() return WC.draw() end)
    end
end
