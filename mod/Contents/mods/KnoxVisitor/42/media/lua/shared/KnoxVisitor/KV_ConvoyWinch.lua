-- Knox Visitor 0.6.1 : le treuil du tracteur M1070 (les deux tambours derrière la cabine). Il tire un véhicule vers le
-- tracteur, quelques cases à la fois, pour dégager la route : une épave du jeu (brûlée ou accidentée) comme un véhicule
-- normal. Ce fichier : réglages, textes, géométrie et règles, lus par le serveur (KV_ConvoyWinchServer.lua) et par
-- chaque jeu (KV_ConvoyWinchClient.lua).
--
-- Le geste, pour le joueur :
--   0. le tracteur est seul : sa remorque M1000 détachée (choix du joueur du 17/12/2026 : attelé, le câble passerait
--      par la remorque) ; un tracteur attelé refuse d'accrocher et de tirer (« Détachez d'abord la remorque… ») ;
--   1. au bout d'un véhicule (menu radial du véhicule, dehors) : « Accrocher le câble du treuil », si un tracteur a son
--      treuil à 20 cases au plus du point d'attache le plus proche ; le câble se voit chez tous les joueurs ;
--   2. aux commandes du treuil (flanc gauche du tracteur, derrière la cabine ; menu radial du tracteur) : « Treuil :
--      tirer le véhicule », moteur du tracteur en marche ; le véhicule glisse vers le treuil,
--      5 cases au plus par traction, à 0,8 case par seconde, et s'arrête à 4 cases du treuil ou contre un obstacle ;
--   3. « Décrocher le câble du treuil », à un bout ou à l'autre. Le câble se décroche seul quand le tracteur s'éloigne
--      au-delà de sa longueur, quand le véhicule disparaît, ou quand la zone est rechargée (les ids des véhicules
--      changent alors : banc pz-modkit).
--
-- Comment le véhicule bouge (banc du 17/12/2026, serveur dédié, jeu 42.23) :
--   - un véhicule garé dort : le serveur ne le simule pas (auth Server, static) ; ni setPhysicsActive ni addImpulse ne
--     l'ont fait bouger, sur le serveur comme dans le jeu d'un joueur (épave à 16 cases, 90 images à 3 000 et 8 000) ;
--   - BaseVehicle.authorizationServerOnSeat(joueur, true), sur le serveur, donne le véhicule au jeu de ce joueur (auth
--     Local chez lui, Remote chez les autres) ; dans ce jeu, setWorldTransform le déplace (origine du repère physique :
--     x + 64 000, hauteur, y + 64 000) et le serveur le reçoit (bonne case, sauvegardé) ; avec updatePhysicsNetwork à
--     chaque image, les autres le voient glisser avec 0,3 s de retard (sans : un saut quelques secondes après) ;
--     authorizationServerOnSeat(joueur, false) le rend au serveur, à sa nouvelle place ;
--   - authorizationServerCollide (id court) n'est pas appelable depuis Kahlua (« expected argument of type short ») ;
--     setAngles ne tourne pas un véhicule ainsi tenu, et Quaternionf / Matrix4f ne sont pas ouverts au Lua : le véhicule
--     glisse sans tourner, dans l'axe du câble ;
--   - dans le jeu d'un joueur qui ne tient pas le véhicule, setWorldTransform ne fait rien.
--   - de petits pas à chaque image (0,8 case par seconde) sont allongés d'environ 15 % : 5,77 cases pour 5 demandées
--     (un seul pas d'une case fait 1,000 case) ; le jeu qui tire compte donc le chemin sur la position du crochet.
--
-- Preuves (jeu 42.23) :
--   - scripts/generated/vehicles/burntAndSmashedVehicles/*.txt : les épaves ont les points d'attache trailer et
--     trailerfront des voitures ; BaseVehicle.getAttachmentWorldPos(nom, Vector3f) donne leur place (x, y, hauteur) ;
--   - lua_api de pz-modkit : authorizationServerOnSeat(IsoPlayer, boolean), setWorldTransform(Transform),
--     getWorldTransform(Transform), Transform.getOrigin(), updatePhysicsNetwork(), getWorldPos(x, y, z, Vector3f),
--     getForwardVector(Vector3f) (x, hauteur, y), VehicleScript.getExtents() (en cases, échelle du modèle comprise),
--     getCharacter(place), getMaxPassengers(), isEngineRunning(), getVehicleTowing(), getVehicleTowedBy() ;
--   - dev/blender/m1070.py, behind_cab : tambours à y 1,98 du modèle, z 0,10 et -0,46 ; modèle décalé de -0,40
--     (KV_Convoy.txt) : sortie du câble à (0 ; 1,58 ; -0,18), 1,78 de haut une fois posé (banc).

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local W = KV.ConvoyWinch or {}
KV.ConvoyWinch = W

W.MODULE = "KnoxVisitor"                 -- module des commandes réseau (comme les rampes)
W.CMD = {                                -- joueur -> serveur
    hook = "winchHook",                  -- { tractor = id, target = id }
    unhook = "winchUnhook",              -- { tractor = id }
    pull = "winchPull",                  -- { tractor = id, target = id }
    done = "winchDone",                  -- { tractor = id, target = id, moved = cases, result = texte }
}
W.REPLY = {                              -- serveur -> joueur
    no = "winchNo",                      -- refus : { key = clé du texte }
    go = "winchGo",                      -- le véhicule est à ce joueur : { target = id }
}
W.TRACTOR = "Base.KV_ArmyTractor"
W.NOT_PULLED = { ["Base.KV_ArmyTractor"] = true, ["Base.KV_ArmyLowboyTrailer"] = true }
W.WINCH = { 0.0, 1.58, -0.18 }           -- sortie du câble, entre les deux tambours (repère du véhicule)
W.CONTROLS = { 1.80, -0.20 }             -- où se tient le joueur qui manœuvre (x, z) : flanc gauche, derrière la cabine
W.ENDS = { "trailerfront", "trailer" }   -- points d'attache du véhicule tiré
W.CABLE = 20.0                           -- longueur du câble : du treuil au crochet, en cases
W.PULL = 5.0                             -- une traction : 5 cases au plus
W.SPEED = 0.8                            -- cases par seconde
W.CLOSE = 4.0                            -- le crochet s'arrête à 4 cases du treuil
W.REACH = 2.5                            -- joueur : à 2,5 cases au plus des commandes ou du crochet
W.MENU_REACH = 6.0                       -- menu radial : à 6 cases au plus
W.STILL_KMH = 1.0                        -- tracteur et véhicule arrêtés : moins de 1 km/h
W.AHEAD = 0.25                           -- obstacle cherché un peu devant le bord qui avance
W.GO_WAIT_MS = 4000                      -- l'action attend l'accord du serveur au plus 4 s
W.TIMEOUT_MS = 20000                     -- serveur : une traction sans fin au bout de 20 s est close
W.CHECK_MS = 2000                        -- serveur : câbles et bruits revus toutes les 2 s
W.RELEASE_MS = 1000                      -- serveur : le véhicule rendu au serveur 1 s après la fin d'une traction...
W.SETTLE_MS = 800                        -- ... le jeu du joueur renvoie sa position 0,8 s (le serveur et les autres
                                         -- jeux restaient à 0,09 case du jeu qui tirait, vu au banc le 17/12/2026)
W.NOISE = { 20, 20 }                     -- treuil qui tourne : bruit pour les zombies (rayon, volume)
W.Z_LEVEL = 2.44949                      -- hauteur d'un étage, pour dessiner le câble en l'air
W.KEY = {                                -- ModData du tracteur, recopié chez chaque joueur
    target = "KV_winchTarget",           -- id du véhicule accroché
    hookEnd = "KV_winchEnd",             -- trailer ou trailerfront
    pulling = "KV_winchPull",            -- vrai pendant une traction
}
W.SOUNDS = {
    hook = "VehicleTowAttach",
    unhook = "VehicleTowDetach",
    motor = "GarageDoorOpen",            -- moteur et chaîne ; rejoué toutes les W.MOTOR_EVERY_MS
}
W.MOTOR_EVERY_MS = 2500
W.MSG = {
    hook = "IGUI_KV_WinchHook",          -- tranches du menu
    unhook = "IGUI_KV_WinchUnhook",
    pull = "IGUI_KV_WinchPull",
    short = "IGUI_KV_WinchShort",        -- refus
    busy = "IGUI_KV_WinchBusy",
    turning = "IGUI_KV_WinchTurning",
    occupied = "IGUI_KV_WinchOccupied",
    moving = "IGUI_KV_WinchMoving",
    towed = "IGUI_KV_WinchTowed",
    engine = "IGUI_KV_WinchEngine",
    far = "IGUI_KV_WinchFar",            -- loin des commandes du treuil
    farHook = "IGUI_KV_WinchFarHook",    -- loin du bout du véhicule
    noHook = "IGUI_KV_WinchNoHook",
    stuck = "IGUI_KV_WinchStuck",        -- fin d'une traction
    close = "IGUI_KV_WinchClose",
    hitched = "IGUI_KV_WinchHitched",    -- tracteur attelé à sa remorque
}

function W.isTractor(v)
    return v ~= nil and v:getScriptName() == W.TRACTOR
end

local vp
-- point du repère du véhicule -> x, y, hauteur dans le monde
function W.point(v, p)
    vp = vp or Vector3f.new()
    v:getWorldPos(p[1], p[2], p[3], vp)
    return vp:x(), vp:y(), vp:z()
end

function W.winch(tractor)
    return W.point(tractor, W.WINCH)
end

function W.controls(tractor)
    return W.point(tractor, { W.CONTROLS[1], 0, W.CONTROLS[2] })
end

-- point d'attache nommé du véhicule : x, y, hauteur ; nil si le véhicule n'en a pas
function W.hookPos(v, name)
    if v == nil or name == nil then return nil end
    local a = v:getAttachmentWorldPos(name, Vector3f.new())
    if a == nil then return nil end
    return a:x(), a:y(), a:z()
end

function W.dist(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

-- le point d'attache du véhicule le plus proche de (wx, wy) : nom, x, y, distance
function W.bestEnd(v, wx, wy)
    local bestName, bx, by, bd = nil, nil, nil, nil
    for _, name in ipairs(W.ENDS) do
        local x, y = W.hookPos(v, name)
        if x ~= nil then
            local d = W.dist(x, y, wx, wy)
            if bd == nil or d < bd then bestName, bx, by, bd = name, x, y, d end
        end
    end
    return bestName, bx, by, bd
end

-- le tracteur tire une remorque : le treuil ne sert pas (le câble passerait par elle)
function W.hitched(tractor)
    return tractor ~= nil and tractor:getVehicleTowing() ~= nil
end

function W.occupied(v)
    for i = 0, v:getMaxPassengers() - 1 do
        if v:getCharacter(i) ~= nil then return true end
    end
    return false
end

function W.speed(v)
    return math.abs(v:getCurrentSpeedKmHour())
end

function W.gone(v)
    return v == nil or v:isRemovedFromWorld()
end

-- Le véhicule peut-il être tiré ? nil s'il peut, sinon la clé du refus ("bad" : rien à dire).
function W.whyNotTarget(v)
    if W.gone(v) or W.NOT_PULLED[v:getScriptName()] then return "bad" end
    if W.occupied(v) then return W.MSG.occupied end
    if v:getVehicleTowing() ~= nil or v:getVehicleTowedBy() ~= nil then return W.MSG.towed end
    if W.speed(v) >= W.STILL_KMH then return W.MSG.moving end
    return nil
end

-- ce que tient le treuil : id du véhicule accroché et bout, ou nil
function W.hooked(tractor)
    local md = tractor ~= nil and tractor:getModData() or nil
    if md == nil or md[W.KEY.target] == nil then return nil end
    return tonumber(md[W.KEY.target]), md[W.KEY.hookEnd]
end

function W.pulling(tractor)
    local md = tractor ~= nil and tractor:getModData() or nil
    return md ~= nil and md[W.KEY.pulling] == true
end

-- le véhicule d'un id, s'il est chargé dans ce jeu
function W.vehicle(id)
    if id == nil then return nil end
    local v = getVehicleById(id)
    if W.gone(v) or v:getId() ~= id then return nil end
    return v
end

function W.hookedVehicle(tractor)
    local id, hookEnd = W.hooked(tractor)
    return W.vehicle(id), hookEnd
end

-- les tracteurs chargés dans ce jeu (IsoCell.getVehicles rend un ensemble Java, sans get : un itérateur)
function W.tractors()
    local out = {}
    local it = getCell():getVehicles():iterator()
    while it:hasNext() do
        local v = it:next()
        if W.isTractor(v) and not v:isRemovedFromWorld() then table.insert(out, v) end
    end
    return out
end

-- Le tracteur dont le treuil atteint le véhicule (le plus proche), seul et libre ou déjà accroché à lui : tracteur,
-- bout, distance ; ou nil et la clé du refus (les tracteurs assez près sont attelés : W.MSG.hitched ; ils tiennent un
-- autre véhicule : W.MSG.busy ; aucun assez près : W.MSG.short).
function W.tractorFor(v)
    local best, bestEnd, bestD, busy, hitched = nil, nil, nil, false, false
    for _, t in ipairs(W.tractors()) do
        local wx, wy = W.winch(t)
        local name, _, _, d = W.bestEnd(v, wx, wy)
        if name ~= nil and d <= W.CABLE then
            local id = W.hooked(t)
            if W.hitched(t) then
                hitched = true
            elseif id ~= nil and id ~= v:getId() and W.vehicle(id) ~= nil then
                busy = true
            elseif bestD == nil or d < bestD then
                best, bestEnd, bestD = t, name, d
            end
        end
    end
    if best ~= nil then return best, bestEnd, bestD end
    if hitched then return nil, W.MSG.hitched end
    return nil, busy and W.MSG.busy or W.MSG.short
end

-- le tracteur qui tient ce véhicule au bout de son câble, s'il y en a un dans ce jeu
function W.holder(v)
    if v == nil then return nil end
    for _, t in ipairs(W.tractors()) do
        if W.hooked(t) == v:getId() then return t end
    end
    return nil
end

-- Accrocher : nil si le joueur peut, sinon la clé du refus ; le tracteur et le bout en plus quand il peut.
function W.whyNotHook(chr, v)
    if chr == nil or chr:getVehicle() ~= nil then return "bad" end
    local why = W.whyNotTarget(v)
    if why ~= nil then return why end
    local wx0, wy0 = v:getX(), v:getY()
    if W.bestEnd(v, wx0, wy0) == nil then return W.MSG.noHook end
    local t, hookEnd = W.tractorFor(v)
    if t == nil then return hookEnd end
    if W.speed(t) >= W.STILL_KMH then return W.MSG.moving end
    local hx, hy = W.hookPos(v, hookEnd)
    if W.dist(chr:getX(), chr:getY(), hx, hy) > W.REACH then return W.MSG.farHook end
    return nil, t, hookEnd
end

-- Tirer : nil si le joueur peut, sinon la clé du refus ; le véhicule accroché et le bout en plus quand il peut.
function W.whyNotPull(chr, tractor)
    if chr == nil or chr:getVehicle() ~= nil or W.gone(tractor) or not W.isTractor(tractor) then return "bad" end
    local v, hookEnd = W.hookedVehicle(tractor)
    if v == nil then return "bad" end
    if W.pulling(tractor) then return W.MSG.turning end
    if W.hitched(tractor) then return W.MSG.hitched end
    if W.speed(tractor) >= W.STILL_KMH then return W.MSG.moving end
    if not tractor:isEngineRunning() then return W.MSG.engine end
    local cx, cy = W.controls(tractor)
    if W.dist(chr:getX(), chr:getY(), cx, cy) > W.REACH then return W.MSG.far end
    local why = W.whyNotTarget(v)
    if why ~= nil then return why end
    local hx, hy = W.hookPos(v, hookEnd)
    if hx == nil then return W.MSG.noHook end
    local wx, wy = W.winch(tractor)
    if W.dist(hx, hy, wx, wy) > W.CABLE + 0.5 then return W.MSG.short end
    return nil, v, hookEnd
end

-- Un pas de la traction : le crochet en (hx, hy), le treuil en (wx, wy), moved cases déjà tirées, dt secondes.
-- Rend dx, dy (le déplacement du véhicule) ; ou nil, nil et la raison : "pulled" (5 cases faites) ou "close" (crochet
-- à 4 cases du treuil).
function W.step(hx, hy, wx, wy, moved, dt)
    local d = W.dist(hx, hy, wx, wy)
    local left = W.PULL - moved
    local room = d - W.CLOSE
    if room <= 0.01 then return nil, nil, "close" end
    if left <= 0.01 then return nil, nil, "pulled" end
    local s = W.SPEED * dt
    if s > left then s = left end
    if s > room then s = room end
    if s <= 0 then return 0, 0 end
    return (wx - hx) / d * s, (wy - hy) / d * s
end

-- Les points du bord du véhicule qui avance dans la direction (ux, uy) : coins et milieux des côtés de sa boîte
-- (getExtents, en cases), ceux qui sont au plus à 0,3 case du plus avancé.
function W.leadingPoints(cx, cy, fx, fy, width, length, ux, uy)
    local n = math.sqrt(fx * fx + fy * fy)
    if n < 0.0001 then fx, fy, n = 0, 1, 1 end
    fx, fy = fx / n, fy / n
    local rx, ry = -fy, fx
    local hw, hl = width / 2, length / 2
    local pts, best = {}, nil
    for _, a in ipairs({ -1, 0, 1 }) do
        for _, b in ipairs({ -1, 0, 1 }) do
            if a ~= 0 or b ~= 0 then
                local px = cx + fx * hl * a + rx * hw * b
                local py = cy + fy * hl * a + ry * hw * b
                local proj = (px - cx) * ux + (py - cy) * uy
                table.insert(pts, { px, py, proj })
                if best == nil or proj > best then best = proj end
            end
        end
    end
    local out = {}
    for _, p in ipairs(pts) do
        if p[3] >= best - 0.3 then table.insert(out, { p[1], p[2] }) end
    end
    return out
end
