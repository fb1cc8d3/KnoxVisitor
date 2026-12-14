-- Knox Visitor 0.4.0 : le barrage de police à l'entrée de la piste du site (variante C « Contrôle mixte police-armée »,
-- choisie par le joueur le 02/12/2026 parmi trois rendus : « À l'entrée du site, sur le bord de la route, il pourrait y
-- avoir un barrage de police pour éviter que les gens viennent voir. »). Fichier PARTAGÉ, sans aucun appel au jeu : il
-- ajoute l'étape 10 de KnoxVisitor.Site.Plan.build (P.stepRoadblock, après les zombies du site et du poste, avant le
-- crochet et l'index des blocs).
--
-- Où : là où la piste du site quitte la route existante, c'est-à-dire au premier point de Site.ROUTES[endroit][taille]
-- .road (KV_SiteRoutes.lua : « déjà sur la chaussée »). Sur la carte vanilla, ce point est toujours la case de la route
-- la plus proche de la piste (bord de la route goudronnée à A, B, C, D, E, F, G, H ; bord ouest du chemin de terre à I :
-- dev/cartes/raccords.py, données dev/cartes/raccords_carte.lua). Le barrage est posé sur la bouche de la piste, à
-- partir de la première case APRÈS ce point : rien sur la route elle-même.
--
-- Repère du barrage (données Site.ROADBLOCK) : u = côté (u = 0 : l'axe de la piste ; la piste fait 3 cases, u = -1 à
-- 1, ses bas-côtés nettoyés u = -2 et 2), a = distance à la route (a = 1 : la première case hors de la route, a = 0 :
-- le point de raccord). Il tourne selon le premier segment de la piste (route.road[1] -> road[2], toujours droit sur
-- les 9 endroits ; une diagonale : pas de barrage, une ligne dans le journal) : repère du plan « route au sud, piste
-- vers le nord », v = -a, tourné par P.rot(roadSide, u, v) où roadSide est le côté où se trouve la route vu de la piste
-- (piste vers l'ouest -> route à l'est : « E »). Les bords (murets de sacs) tournent par P.rotEdge, les sens (barrières,
-- véhicules) par P.rotDir, le point où l'on pose un véhicule par P.rotPoint (KV_SitePlan.lua).
--
-- Le contenu (rendus barrage_C de l'étude du 02/12/2026, posés à I) :
--   - en travers de la bouche (a = 1), sur les 5 cases de la voie (u = -2 à 2) : SEULEMENT des cônes, petits cônes
--     street_decoration_01_26 sur la piste, cônes hauts _27 sur les bas-côtés. Ce sont des « Road Cone » du jeu :
--     HitByCar, MinimumCarSpeedDmg 5, ni solid, ni solidtrans, ni StopCar (media/tile_definitions 42.22.2) : un véhicule
--     les renverse en passant. Le convoi de l'armée (remorque de 3,45 cases de large avec la moitié B) doit pouvoir
--     sortir du site par la piste : aucune tuile qui bloque sur ces 5 cases (banc : dev/test_site.lua, « barrage ») ;
--   - sur les bas-côtés seulement (u = 3 et 4 de chaque côté) : un muret de sacs de sable (carpentry_02_12 / _13, bord
--     côté site de la rangée a = 1 : la rangée a = 1 reste entre le muret et la route) et une barrière de chantier
--     « Road Block » (construction_01_8 face au sud, _9 face à l'est ; solidtrans) tournée vers la route (a = 2, u = 3) ;
--   - garés le long de la piste, l'avant vers la route : la voiture de la police d'État du Kentucky (Base.KV_CarLightsKST,
--     copie exacte sans clé de CarLightsKST du jeu, KV_Vehicles.txt) d'un côté, le pick-up camouflé de l'armée
--     (Base.KV_PickUpTruckCamo) de l'autre ; place réservée de 2 x 6 cases (u = 3 à 4, a = 3 à 8), axe du véhicule sur
--     la limite des deux colonnes : à 3,5 cases de l'axe de la piste. addVehicleDebug pose le véhicule au coin
--     nord-ouest de la case donnée (LuaManager.GlobalObject.addVehicleDebug @130-159) et le tourne de +-0,2 radian au
--     hasard (@60-77) : le bord de la voiture (1,62 x 4,74 cases : extents x modèle 1,82, VehicleScript.Loaded @0-13)
--     reste à plus de 2,2 cases de l'axe, la voie de 5 cases reste libre ;
--   - 2 zombies de la police d'État (tenue PoliceState du jeu, hommes et femmes) et 2 soldats (KV_ArmyCombat, la tenue de
--     combat du mod), sur la piste derrière les cônes, jamais contre un véhicule (8 voisines), habillés par
--     KnoxVisitor.Dress.spawn comme tous nos zombies (server/KnoxVisitor/KV_Dress.lua). Avec l'option « Zombies du
--     site » à 0, pas de zombie au barrage non plus.
--
-- 0.6.0, sortie du convoi (essai du routier du 14/12/2026) : quand le plan a la sortie du convoi (plan.exit, taille L,
-- convoi en véhicules : KV_SitePlan.lua, étape 5b), les murets, barrières et véhicules vont TOUS du côté opposé à
-- celui où le convoi rejoint la route (côté extérieur de son virage), à leur place « out » : voiture de police contre
-- la piste (u = 3 et 4), pick-up de l'armée à côté (u = 6 et 7), murets de sacs u = 3 à 6, barrières devant chaque
-- véhicule (u = 3 et 6), u compté vers ce côté. Un morceau qui n'y tient pas reprend sa place d'origine si elle est
-- libre et hors des cases de passage du convoi (op.exit) : à A, la voiture de police reste entre la place du convoi et
-- la piste, du côté extérieur de son virage vers le nord. Les cônes et les zombies ne bougent pas. Tailles S et M, ou
-- convoi en accessoire : le barrage d'origine.
--
-- Raccord à l'étroit : un morceau qui ne tient pas est sauté, jamais déplacé sur la route, et noté dans
-- plan.roadblock.skipped (le serveur l'écrit une fois dans le journal, avec le plan) :
--   - une case déjà prise par le plan (réservée : véhicule, convoi, soucoupe, bâtiment ; objet, bord, zombie, objet au sol
--     du camp ou du poste) : à A en L, le poste d'écoute et son convoi vont jusqu'à 3 cases de la route ;
--   - pour ce qui bloque (muret, barrière, véhicule) : une case de la bande de la piste (5 cases de large, ou 5 x 5
--     autour de chaque point d'une diagonale, comme le nettoyage de KV_SitePlan.lua stepClasses) : à I en S, la piste
--     tourne en diagonale à 7 cases de la route, sous la place du pick-up ;
--   - zombie contre un véhicule, la soucoupe ou le convoi (B.nearBig).
-- Au moment de construire (KV_SiteServer.lua) : un morceau du barrage (def.rb, z.rb, unité rb) n'est posé que sur un sol
-- naturel de la carte (blends_natural_01_* : herbe, terre), jamais sur la chaussée d'une route (blends_street_*), un
-- trottoir, un plancher ou l'eau (blends_natural_02_*) : un mod de carte qui élargit la route ne reçoit rien dessus.
-- Comme tout le site : rien sur une case où un joueur a construit (KV_sq = 2), les arbres et les herbes hautes enlevés.
--
-- Une seule fois : les tuiles et les zombies avec leur case (marque KV_sq), les véhicules en unités « vehicle » du plan
-- (d.units, et pas de second véhicule sur la place). Mondes d'avant la 0.4.0 (site commencé sans barrage) : PAS de
-- barrage du tout (d.roadblock, KV_SiteServer.lua S.siteRoadblock) : les cases du raccord y sont souvent déjà
-- construites, un joueur peut y avoir garé sa voiture ou construit ; un barrage à moitié posé, ou des véhicules et des
-- zombies qui apparaissent sous ses yeux dans une partie en cours, seraient pires que pas de barrage.
-- options.roadblock == false : pas de barrage (serveur : monde d'avant la 0.4.0 ; bancs).
-- Kahlua : pas de next(), pas de math.random, chaînes ASCII seulement.

require "KnoxVisitor/KV_SitePlan"

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
KV.Site = KV.Site or {}
local Site = KV.Site
local P = Site.Plan

-- Les morceaux, dans le repère du barrage (voir l'en-tête). kind : cone (tuile simple), sandbag (bord côté site de la
-- case), barrier (tuile tournée vers la route), vehicle (unité : place u0..u1 x a0..a1, coin = point de pose { u, a }
-- en coordonnées de coins : u = 4 est la limite entre les colonnes 3 et 4, a = 5 la limite entre les rangées 5 et 6),
-- zombie (tenue, femmes en %).
Site.ROADBLOCK = {
    lane = 2,   -- demi-largeur de la voie laissée aux véhicules : u = -2 à 2 (5 cases), des cônes seulement
    pieces = {
        { kind = "cone", u = -1, a = 1, sprite = "street_decoration_01_26" },
        { kind = "cone", u = 0, a = 1, sprite = "street_decoration_01_26" },
        { kind = "cone", u = 1, a = 1, sprite = "street_decoration_01_26" },
        { kind = "cone", u = -2, a = 1, sprite = "street_decoration_01_27" },
        { kind = "cone", u = 2, a = 1, sprite = "street_decoration_01_27" },
        -- out : place du côté extérieur du virage du convoi (u compté vers ce côté ; 0.6.0)
        { kind = "sandbag", u = 3, a = 1, out = 3 }, { kind = "sandbag", u = 4, a = 1, out = 4 },
        { kind = "sandbag", u = -3, a = 1, out = 5 }, { kind = "sandbag", u = -4, a = 1, out = 6 },
        { kind = "barrier", u = 3, a = 2, out = 3 }, { kind = "barrier", u = -3, a = 2, out = 6 },
        { kind = "vehicle", id = "police", script = "Base.KV_CarLightsKST", u0 = 3, u1 = 4, a0 = 3, a1 = 8, corner = { 4, 5 }, out = 3 },
        { kind = "vehicle", id = "army", script = "Base.KV_PickUpTruckCamo", u0 = -4, u1 = -3, a0 = 3, a1 = 8, corner = { -3, 5 }, out = 6 },
        { kind = "zombie", u = 1, a = 2, outfit = "PoliceState", female = 20 },
        { kind = "zombie", u = 1, a = 4, outfit = "PoliceState", female = 20 },
        { kind = "zombie", u = -1, a = 2, outfit = "ArmyCamoGreen", female = 15 },   -- 0.4.1 : tenue de base du jeu
        { kind = "zombie", u = -1, a = 4, outfit = "ArmyCamoGreen", female = 15 },
    },
}
-- barrière « Road Block » : une tuile face au sud (_8) et une face à l'est (_9) ; elle se lit pareil des deux côtés
P.RB_BARRIER = { N = "construction_01_8", S = "construction_01_8", E = "construction_01_9", W = "construction_01_9" }
P.RB_OPPOSITE = { N = "S", S = "N", E = "W", W = "E" }

-- Les cases de la bande de la piste (comme stepClasses : 5 cases de large sur un segment droit, 5 x 5 autour de chaque
-- point d'une diagonale), clé « x,y » -> vrai.
function P.roadBand(road)
    local band = {}
    for i = 1, #road - 1 do
        local ax, ay, bx, by = road[i][1], road[i][2], road[i + 1][1], road[i + 1][2]
        local sx = (bx > ax and 1) or (bx < ax and -1) or 0
        local sy = (by > ay and 1) or (by < ay and -1) or 0
        for s = 0, math.max(math.abs(bx - ax), math.abs(by - ay)) do
            local px, py = ax + sx * s, ay + sy * s
            for ox = -2, 2 do
                for oy = -2, 2 do
                    if (sx ~= 0 and sy ~= 0) or (sx ~= 0 and ox == 0) or (sy ~= 0 and oy == 0) or (sx == 0 and sy == 0) then
                        band[(px + ox) .. "," .. (py + oy)] = true
                    end
                end
            end
        end
    end
    return band
end

-- Le repère du barrage pour une piste : { x, y (point de raccord), toward (sens de la piste), side (côté de la route) },
-- ou nil si le premier segment n'est pas droit.
function P.roadblockFrame(road)
    if road == nil or #road < 2 then return nil end
    local jx, jy = road[1][1], road[1][2]
    local dx, dy = road[2][1] - jx, road[2][2] - jy
    local toward = nil
    if dy == 0 and dx ~= 0 then toward = (dx < 0) and "W" or "E"
    elseif dx == 0 and dy ~= 0 then toward = (dy < 0) and "N" or "S" end
    if toward == nil then return nil end
    return { x = jx, y = jy, toward = toward, side = P.RB_OPPOSITE[toward] }
end

-- Étape 9c de P.build : le barrage.
function P.stepRoadblock(B)
    if B.options.roadblock == false then return end
    local plan, squares, key, at = B.plan, B.squares, B.key, B.at
    local frame = P.roadblockFrame(B.route.road)
    local rb = { placed = 0, skipped = {}, units = {} }
    plan.roadblock = rb
    if frame == nil then
        table.insert(rb.skipped, "all (first segment of the track not straight)")
        return
    end
    rb.x, rb.y, rb.toward, rb.side = frame.x, frame.y, frame.toward, frame.side
    local side = frame.side
    local band = P.roadBand(B.route.road)
    local function world(u, a)
        local x, y = P.rot(side, u, -a)
        return frame.x + x, frame.y + y
    end
    -- taken : la case était-elle déjà prise par le plan AVANT le barrage (lu une fois, avant d'y toucher) ;
    -- mine[clé] = ce que le barrage y a mis
    local mine, pre = {}, {}
    local function taken(k)
        if pre[k] == nil then
            local op = squares[k]
            pre[k] = op ~= nil and (op.reserved ~= nil or op.objs ~= nil or op.zombies ~= nil or op.saucer ~= nil
                or op.props ~= nil or op.items ~= nil or op.bld ~= nil or op.edges ~= nil or op.exit ~= nil)
        end
        return pre[k]
    end
    local function use(x, y, what)
        local k = key(x, y)
        taken(k)
        local m = mine[k] or {}
        mine[k] = m
        m[what] = true
        local op = at(x, y)
        op.clear = true
        op.rb = true
        return op
    end
    local function skip(p, why)
        table.insert(rb.skipped, p.kind .. (p.id and (" " .. p.id) or "") .. " " .. p.u0 .. "," .. p.a0 .. " (" .. why .. ")")
    end
    local facing = P.rotDir(side, "S")          -- vers la route
    -- 0.6.0 : côté extérieur du virage du convoi (u > 0 ou u < 0), nil sans sortie du convoi : barrage d'origine
    local o = plan.exit and plan.exit.side and -plan.exit.side or nil
    -- les places « out » repoussées vers l'extérieur d'autant de colonnes qu'il faut pour qu'aucune ne soit une case de
    -- passage du convoi (op.exit : à I, la queue de la remorque balaie u = 3 et 4 en tournant au raccord)
    local push = 0
    if o ~= nil then
        for k = 0, 4 do
            local hit = false
            for u = 3 + k, 7 + k do
                for a = 1, 8 do
                    local x, y = world(o * u, a)
                    if squares[key(x, y)] and squares[key(x, y)].exit then hit = true end
                end
            end
            if not hit then
                push = k
                break
            end
        end
        rb.out, rb.push = o, push
    end
    -- les places à essayer, dans l'ordre : la place « out » du côté extérieur, puis la place d'origine
    local function places(p0)
        local list = {}
        if o ~= nil and p0.out then
            local out = p0.out + push
            if p0.kind == "vehicle" then
                local c1, c2 = o * out, o * (out + 1)
                table.insert(list, { u0 = math.min(c1, c2), u1 = math.max(c1, c2), a0 = p0.a0, a1 = p0.a1,
                                     corner = { math.max(c1, c2), p0.corner[2] } })
            else
                table.insert(list, { u = o * out, a = p0.a })
            end
        end
        table.insert(list, p0)
        return list
    end
    -- un mur ou une barrière : nil si la place convient, sinon la raison
    local function barrierWhy(q)
        local x, y = world(q.u, q.a)
        local k = key(x, y)
        if taken(k) then return "square taken" end
        if mine[k] and (mine[k].obj or mine[k].vehicle or mine[k].zombie) then return "square taken" end
        if band[k] then return "on the track" end
        return nil
    end
    local function sandbagAt(q)
        -- le bord côté site de la case (u, a) : bord N de la case (u, -a) du repère, entre les rangées a et a + 1
        local wx, wy, s2 = P.rotEdge(side, q.u, -q.a, "N")
        local x, y = frame.x + wx, frame.y + wy
        local nx, ny = x, y - 1                  -- l'autre case du bord
        if s2 == "W" then nx, ny = x - 1, y end
        return x, y, nx, ny, s2
    end
    local function sandbagWhy(q)
        local x, y, nx, ny, s2 = sandbagAt(q)
        local k, nk = key(x, y), key(nx, ny)
        if taken(k) or (taken(nk) and (squares[nk].reserved ~= nil or squares[nk].exit ~= nil)) then return "square taken" end
        if (mine[k] and (mine[k][s2] or mine[k].vehicle)) or (mine[nk] and mine[nk].vehicle) then return "square taken" end
        if band[k] or band[nk] then return "on the track" end
        return nil
    end
    local function vehicleWhy(q)
        local why = nil
        for u = q.u0, q.u1 do
            for a = q.a0, q.a1 do
                local x, y = world(u, a)
                local k = key(x, y)
                if taken(k) or (mine[k] and (mine[k].obj or mine[k].vehicle or mine[k].zombie)) then return "square taken" end
                if band[k] then why = why or "on the track" end
            end
        end
        return why
    end
    local WHY = { barrier = barrierWhy, sandbag = sandbagWhy, vehicle = vehicleWhy }
    for _, p0 in ipairs(Site.ROADBLOCK.pieces) do
        local p = { kind = p0.kind, id = p0.id, u0 = p0.u0 or p0.u, a0 = p0.a0 or p0.a }
        local q, why = nil, nil
        if WHY[p.kind] then
            for _, c in ipairs(places(p0)) do
                local w = WHY[p.kind](c)
                if w == nil then q = c break end
                why = why or w
            end
        end
        if p.kind == "cone" then
            local x, y = world(p0.u, p0.a)
            local k = key(x, y)
            if taken(k) then skip(p, "square taken")
            elseif mine[k] and (mine[k].obj or mine[k].vehicle or mine[k].zombie) then skip(p, "square taken")
            else
                local op = use(x, y, "obj")
                op.objs = op.objs or {}
                table.insert(op.objs, { sprite = p0.sprite, rb = true })
                rb.placed = rb.placed + 1
            end
        elseif WHY[p.kind] and q == nil then
            skip(p, why)
        elseif p.kind == "barrier" then
            local x, y = world(q.u, q.a)
            local op = use(x, y, "obj")
            op.objs = op.objs or {}
            table.insert(op.objs, { sprite = P.RB_BARRIER[facing], rb = true })
            rb.placed = rb.placed + 1
        elseif p.kind == "sandbag" then
            local x, y, nx, ny, s2 = sandbagAt(q)
            local op = use(x, y, s2)
            use(nx, ny, "beside")
            op.objs = op.objs or {}
            table.insert(op.objs, { sprite = P.EDGES.sandbag[s2][1], edge = s2, rb = true })
            op.edges = op.edges or {}               -- comme stepEdges : les bords posés sur la case
            op.edges[s2] = "sandbag"
            rb.placed = rb.placed + 1
        elseif p.kind == "vehicle" then
            local keys = {}
            for u = q.u0, q.u1 do
                for a = q.a0, q.a1 do
                    local x, y = world(u, a)
                    use(x, y, "vehicle")
                    B.reserve(x, y, "vehicle")
                    table.insert(keys, key(x, y))
                end
            end
            local px, py = P.rotPoint(side, q.corner[1], -q.corner[2])
            local unit = { id = "roadblock_" .. p0.id, kind = "vehicle", rb = true, script = p0.script, dir = facing,
                           x = math.floor(frame.x + px + 0.5), y = math.floor(frame.y + py + 0.5), z = plan.z, keys = keys,
                           out = (q ~= p0) or nil }
            table.insert(plan.units, unit)
            table.insert(rb.units, unit.id)
            rb.placed = rb.placed + 1
        elseif p.kind == "zombie" then
            local x, y = world(p0.u, p0.a)
            local k = key(x, y)
            if (plan.zombieTotal or 0) <= 0 then
                rb.noZombies = true                     -- option « Zombies du site » à 0 : pas de zombie au barrage non plus
            elseif taken(k) or (mine[k] and (mine[k].obj or mine[k].vehicle)) then skip(p, "square taken")
            elseif B.nearBig(x, y) then skip(p, "next to a vehicle")
            else
                local op = use(x, y, "zombie")
                op.zombies = op.zombies or {}
                table.insert(op.zombies, { p0.outfit, p0.female, rb = true })
                rb.placed = rb.placed + 1
            end
        end
    end
    -- les abords des véhicules : arbres et herbes hautes enlevés sur une case autour de leur place, sans rien y poser
    for k, m in pairs(mine) do
        if m.vehicle then
            local op = squares[k]
            for ddx = -1, 1 do
                for ddy = -1, 1 do at(op.x + ddx, op.y + ddy).clear = true end
            end
        end
    end
end
