-- Knox Visitor 0.6.0 : faire tourner l'essieu du milieu du tracteur M1070 et le dernier essieu de la remorque M1000.
-- 0.6.1 : la même boucle fait aussi le guetteur des rampes de la remorque (A.tick, KV_ConvoyRampsClient.lua) et
-- celui du capot et des portières du tracteur (KV_ConvoyDoorsClient.lua).
--
-- Vidéo de l'utilisateur du 14/12/2026 : « la roue du milieu ne fonctionne pas ». Le jeu fait tourner les roues
-- physiques (4 au plus par véhicule) ; les autres essieux étaient dessinés dans la caisse, donc immobiles. Ils sont
-- maintenant des pièces animées, comme les portières des voitures du jeu (vehicle_car_modern_martin.txt) : un modèle à
-- squelette (« static = false ») et des blocs « anim » dans la pièce (KV_Convoy.txt) :
--   - KV_MidAxle (tracteur) et KV_LastAxle (remorque) ;
--   - Stop : immobile (animate = false) ; Roll1 à Roll14 : un tour en boucle (loop = true) de plus en plus vite ;
--     Back1 à Back8 : pareil à l'envers (reverse = true), pour la marche arrière.
-- Le rate d'un palier est la vitesse (m/s) divisée par le tour de roue (3,896 m au tracteur, 2,513 m à la remorque) :
-- la prise dure 1 s (30 images à 30 i/s), donc rate = tours par seconde.
--
-- Ce fichier choisit le palier. Pour chaque véhicule du convoi chargé chez ce joueur, environ 6 fois par seconde : la
-- vitesse (getCurrentSpeedKmHour, négative en marche arrière) ; si elle est presque nulle, une estimation par le
-- déplacement depuis le contrôle précédent (véhicule conduit par un autre joueur, remorque) ; puis le palier le plus
-- proche, avec un écart pour ne pas hésiter entre deux paliers. BaseVehicle.playPartAnim n'est appelée que quand le
-- palier change (comme le jeu à l'ouverture d'une portière, ISOpenVehicleDoor) : elle joue l'animation dans ce jeu
-- seulement, sans message réseau (le jeu le note lui-même : « TODO: sync part animation »). Chaque joueur fait donc
-- tourner les essieux qu'il voit, d'après ce qu'il voit ; le serveur n'en sait rien (dossier client, pas chargé par
-- un serveur dédié).
--
-- Si la pièce manque (véhicule d'une version sans elle) ou si le jeu refuse l'animation, rien ne casse : le véhicule
-- est laissé tel quel, une ligne dans console.txt. Si une animation « loop » ne boucle pas en jeu, mettre
-- KnoxVisitor.ConvoyAxle.relaunch = true (console de débogage) : le palier est alors relancé à chaque tour.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local A = KV.ConvoyAxle or {}
KV.ConvoyAxle = A

-- véhicule -> pièce animée et tour de roue (m)
A.PARTS = {
    ["Base.KV_ArmyTractor"] = { part = "KV_MidAxle", circ = 3.896 },
    ["Base.KV_ArmyLowboyTrailer"] = { part = "KV_LastAxle", circ = 2.513 },
}
A.LEVELS = { 2, 4, 6, 8, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55 }  -- Roll1 à Roll14 (km/h), comme KV_Convoy.txt
A.BACK_LEVELS = { 2, 4, 6, 8, 10, 15, 20, 25 }                       -- Back1 à Back8
A.EVERY = 10              -- un contrôle toutes les 10 images (environ 6 par seconde)
A.SCAN_MS = 2000          -- la liste des véhicules du convoi est refaite toutes les 2 s
A.START_KMH = 1.0         -- à l'arrêt : l'essieu repart au-dessus de cette vitesse (km/h)...
A.STOP_KMH = 0.7          -- ... et s'arrête en dessous de celle-ci
A.MARGIN = 0.5            -- un palier est gardé jusqu'à 0,5 km/h au-delà de la moitié de l'écart avec ses voisins
A.ESTIMATE_BELOW = 0.5    -- vitesse lue sous 0,5 km/h : estimation par le déplacement
A.ESTIMATE_MAX = 150      -- au-delà (km/h), le déplacement est un saut (chargement, téléportation) : ignoré
A.relaunch = A.relaunch or false

-- Le palier pour une vitesse, sans le jeu (testé par dev/test_axle.lua). cur : palier joué (« Stop », « Roll3 »,
-- « Back2 »…) ou nil ; kmh : vitesse (négative en marche arrière). Renvoie l'identifiant de l'animation.
function A.choose(cur, kmh)
    local speed = math.abs(kmh)
    local moving = cur ~= nil and cur ~= "Stop"
    if moving and speed < A.STOP_KMH then return "Stop" end
    if not moving and speed < A.START_KMH then return "Stop" end
    local prefix, levels = "Roll", A.LEVELS
    if kmh < 0 then prefix, levels = "Back", A.BACK_LEVELS end
    local n = #levels
    if cur ~= nil and string.sub(cur, 1, 4) == prefix then
        local j = tonumber(string.sub(cur, 5))
        if j ~= nil and j >= 1 and j <= n then
            local low = (j > 1) and (levels[j - 1] + levels[j]) / 2 - A.MARGIN or 0
            local high = (j < n) and (levels[j] + levels[j + 1]) / 2 + A.MARGIN or 1e9
            if speed >= low and speed <= high then return cur end
        end
    end
    local best = 1
    for i = 2, n do
        if math.abs(levels[i] - speed) < math.abs(levels[best] - speed) then best = i end
    end
    return prefix .. best
end

-- Durée d'un tour au palier id (ms), pour A.relaunch ; nil pour Stop.
function A.cycleMs(info, id)
    local levels = A.LEVELS
    if string.sub(id, 1, 4) == "Back" then levels = A.BACK_LEVELS end
    local k = levels[tonumber(string.sub(id, 5)) or 0]
    if k == nil then return nil end
    return 1000 * info.circ / (k / 3.6)
end

local p0, p1
-- Vitesse du véhicule (km/h, négative en marche arrière). st garde la position du contrôle précédent.
function A.speed(v, st, now)
    local kmh = v:getCurrentSpeedKmHour() or 0
    local x, y = v:getX(), v:getY()
    local px, py, pt = st.x, st.y, st.t
    st.x, st.y, st.t = x, y, now
    if math.abs(kmh) >= A.ESTIMATE_BELOW or px == nil or now <= pt then return kmh end
    local dx, dy = x - px, y - py
    local est = math.sqrt(dx * dx + dy * dy) / ((now - pt) / 1000) * 3.6
    if est > A.ESTIMATE_MAX then return kmh end
    if est > 0 then
        p0 = p0 or Vector3f.new()
        p1 = p1 or Vector3f.new()
        v:getWorldPos(0, 0, 0, p0)
        v:getWorldPos(0, 0, 1, p1)
        if dx * (p1:x() - p0:x()) + dy * (p1:y() - p0:y()) < 0 then est = -est end
    end
    return est
end

local function play(v, part, id)
    return pcall(function() v:playPartAnim(part, id) end)
end

-- Un contrôle pour un véhicule du convoi.
function A.update(v, info, now)
    local key = v:getId()
    local st = A.state[key]
    if st == nil or st.v ~= v then
        st = { v = v }
        A.state[key] = st
    end
    if st.off then return end
    local kmh = A.speed(v, st, now)
    st.kmh = kmh          -- 0.6.1 : lue par les rampes (raclement, KV_ConvoyRampsClient.lua)
    local id = A.choose(st.anim, kmh)
    local again = A.relaunch and st.anim == id and st.next ~= nil and now >= st.next
    if id == st.anim and not again then return end
    local part = v:getPartById(info.part)
    if part == nil then
        st.off = true
        print("[KnoxVisitor] axle: no part " .. info.part .. " on " .. tostring(v:getScriptName()) .. ", left as it is")
        return
    end
    -- 0.6.0 : le modèle n'existe (n'est dessiné) qu'avec l'objet installé (KV_ConvoyAxlePart.lua) ; une anim jouée avant
    -- ne prend pas (banc du 14/12/2026) : attendre l'objet, envoyé par le serveur, sans noter de palier
    if part:getInventoryItem() == nil then return end
    local ok, err = play(v, part, id)
    if not ok then
        st.off = true
        print("[KnoxVisitor] axle: playPartAnim " .. info.part .. " " .. id .. " failed: " .. tostring(err))
        return
    end
    st.anim = id
    local cycle = A.cycleMs(info, id)
    st.next = cycle and now + cycle or nil
end

local function collect(list, seen)
    local cell = getCell()
    if cell == nil then return end
    local it = cell:getVehicles():iterator()
    while it:hasNext() do
        local v = it:next()
        local info = A.PARTS[v:getScriptName()]
        if info ~= nil then
            table.insert(list, { v = v, info = info })
            seen[v:getId()] = true
        end
    end
end

-- La liste des véhicules du convoi chargés chez ce joueur ; l'état des autres est oublié. Si la liste ne peut pas être
-- lue, aucun essieu ne tourne (une ligne dans console.txt, nouvel essai 2 s plus tard).
function A.scan(now)
    A.scanAt = now
    local list = {}
    local seen = {}
    local ok, err = pcall(collect, list, seen)
    if not ok then
        list = {}
        if not A.scanFailed then
            A.scanFailed = true
            print("[KnoxVisitor] axle: no vehicle list (" .. tostring(err) .. "), axles left as they are")
        end
    end
    for key, _ in pairs(A.state) do
        if not seen[key] then A.state[key] = nil end
    end
    A.list = list
end

A.state = A.state or {}
A.count = A.count or 0

-- 0.6.1 : les rampes de la remorque (KV_ConvoyRampsClient.lua, chargé après ce fichier) suivent cette boucle au lieu
-- d'en avoir une : leurs sons à chaque image, leur état à chaque contrôle, après les essieux (vitesse à jour).
function A.tick()
    A.count = A.count + 1
    local RC = KV.ConvoyRampsClient
    if RC ~= nil then RC.frame() end
    if A.count % A.EVERY ~= 0 then return end
    local now = getTimestampMs()
    if A.list == nil or A.scanAt == nil or now - A.scanAt >= A.SCAN_MS then A.scan(now) end
    for i = 1, #A.list do
        local e = A.list[i]
        A.update(e.v, e.info, now)
    end
    if RC ~= nil then RC.tick(A.list, now) end
    local CV = KV.ConvoyCargoView         -- 0.6.1 : le générateur vu sur le plateau (KV_ConvoyCargoView.lua)
    if CV ~= nil then CV.tick(A.list) end
    local DV = KV.ConvoyDoorsClient       -- 0.6.1 : capot et portières vus par les autres joueurs (KV_ConvoyDoorsClient.lua)
    if DV ~= nil then DV.tick(A.list, now) end
end

if not A.installed then
    A.installed = true
    Events.OnTick.Add(function() return A.tick() end)
end
