-- Banc hors jeu du réattelage du convoi (Knox Visitor 0.6.0, client/KnoxVisitor/KV_ConvoyHitch.lua) : le menu
-- d'attelage du jeu trouve la remorque du convoi à 9 cases (le jeu ne cherche qu'à 6), seulement pour nos deux
-- véhicules, sans rien changer pour les autres ; et, pour « Atteler » / « Dételer » (depuis l'un ou l'autre véhicule,
-- le jeu passe toujours le véhicule qui tire), le joueur est envoyé à côté de la sellette du tracteur, sur une case
-- libre, à moins de 3,5 cases de l'attache ; sinon, le jeu fait comme avant.
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode absente plante avec son nom), d'après le jeu 42.22.2 :
--   - client/Vehicles/ISVehicleTrailerUtils.lua : getTowableVehicleNear(case, véhicule, attacheA, attacheB) parcourt
--     les cases à +-6 de la case donnée, getMovingObjects() de chacune, garde le premier BaseVehicle autre que le
--     véhicule pour qui canAttachTrailer(autre, attacheA, attacheB) est vrai (recopié ici en faux, même règle) ;
--   - IsoGridSquare : getX, getY, getZ, getMovingObjects (ArrayList : size, get(i) depuis 0) ; getCell():getGridSquare ;
--   - BaseVehicle : getScriptName (« Base.<nom> »), canAttachTrailer ; instanceof(objet, "BaseVehicle") ;
--   - Events.OnGameStart.Add.
--   - ISVehicleTrailerUtils.walkToTrailer(joueur, véhicule qui tire, attache, action suivante) : en triche
--     (ISVehicleMechanics.cheat) ajoute l'action ; sinon deux places (getPlayerTrailerWorldPos), halo si aucune,
--     ISPathFindAction:pathToNearest(joueur, { x, y, z, ... }) puis setOnFail(fonction, joueur), ISTimedActionQueue.add
--     de la marche puis de l'action ; ISVehicleTrailerUtils.onTrailerPathFail(joueur) affiche le halo ;
--   - BaseVehicle : getScript():getAttachmentById(id) (nil si absente):getOffset() (Vector3f, z = le long du
--     véhicule) ; getSquare() ; getTowingWorldPos(attache, Vector3f) et getWorldPos(x, y, z, Vector3f) remplissent le
--     vecteur en coordonnées du monde (x, y = le sol) ; IsoGridSquare:isFree(false) ; Vector3f.new, x(), y(), z().
--
-- Usage (Lua 5.4 ou 5.5) :
--   lua dev/test_hitch.lua [dossier media du mod]               tous les cas
--   lua dev/test_hitch.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local FILE = MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyHitch.lua"
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : méthode absente " .. tostring(k), 2) end })
end

-- ---------------------------------------------------------------- faux jeu
local function newGame()
    local G = { squares = {}, starts = {}, vanillaCalls = 0 }
    function G.square(x, y)
        local k = x .. "," .. y
        local sq = G.squares[k]
        if sq then return sq end
        local list = {}
        sq = strict("IsoGridSquare", {
            _list = list, _free = true,
            isFree = function(self, countCharacters)
                if countCharacters ~= false then error("isFree : appelée sans false", 2) end
                G.freeCalls = (G.freeCalls or 0) + 1
                return self._free
            end,
            getX = function() return x end,
            getY = function() return y end,
            getZ = function() return 0 end,
            getMovingObjects = function()
                return strict("ArrayList", { size = function() return #list end, get = function(_, i) return list[i + 1] end })
            end,
        })
        G.squares[k] = sq
        return sq
    end
    -- un véhicule posé à l'origine (x, y) ; hitch = point de son attache « trailer » dans le monde
    function G.vehicle(script, x, y, hx, hy)
        local v = strict("BaseVehicle(" .. script .. ")", {
            _isVehicle = true, _x = x, _y = y, _hx = hx, _hy = hy,
            getScriptName = function(self) return script end,
            canAttachTrailer = function(self, other, a, b)
                if a ~= "trailer" or b ~= "trailer" then return false end
                return math.abs(self._hx - other._hx) < 0.5 and math.abs(self._hy - other._hy) < 0.5
            end,
        })
        table.insert(G.square(x, y)._list, v)
        return v
    end
    local function vanilla(square, ignoreVehicle, attachmentA, attachmentB)       -- le jeu, même règle
        G.vanillaCalls = G.vanillaCalls + 1
        for y = square:getY() - 6, square:getY() + 6 do
            for x = square:getX() - 6, square:getX() + 6 do
                local square2 = G.squares[x .. "," .. y]
                if square2 then
                    for i = 1, square2:getMovingObjects():size() do
                        local obj = square2:getMovingObjects():get(i - 1)
                        if obj._isVehicle and obj ~= ignoreVehicle and ignoreVehicle:canAttachTrailer(obj, attachmentA, attachmentB) then
                            return obj
                        end
                    end
                end
            end
        end
        return nil
    end
    -- un carré de cases de (x0, y0) à (x1, y1)
    function G.grid(x0, y0, x1, y1)
        for y = y0, y1 do for x = x0, x1 do G.square(x, y) end end
    end
    -- un véhicule orienté pour la marche : origine (ox, oy) dans le monde, cap `deg` (avant = (cos, sin)) ; attache
    -- « trailer » du script à (0 ; 0,40 ; -2,05) comme le tracteur M1070 ; opts.noAttachment, opts.noTowingPos
    function G.walkVehicle(script, ox, oy, deg, opts)
        opts = opts or {}
        local a = math.rad(deg or 0)
        local fx, fy, lx, ly = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
        local function world(px, pz, out)
            out._v.x, out._v.y, out._v.z = ox + pz * fx + px * lx, oy + pz * fy + px * ly, 0
            return out
        end
        local t = {
            _isVehicle = true, _o = { ox, oy }, _f = { fx, fy }, _l = { lx, ly },
            getScriptName = function(self) return script end,
            getSquare = function(self) return G.squares[math.floor(ox) .. "," .. math.floor(oy)] end,
            getScript = function(self)
                return strict("VehicleScript", {
                    getAttachmentById = function(_, id)
                        if id ~= "trailer" or opts.noAttachment then return nil end
                        return strict("ModelAttachment", {
                            getOffset = function() return G.vec(0, 0.40, -2.05) end,
                        })
                    end,
                })
            end,
            getWorldPos = function(self, px, py, pz, out)
                if type(pz) ~= "number" or out == nil then error("getWorldPos(x, y, z, Vector3f) attendue", 2) end
                return world(px, pz, out)
            end,
        }
        if not opts.noTowingPos then
            t.getTowingWorldPos = function(self, att, out)
                if att ~= "trailer" then return nil end
                return world(0, -2.05, out)
            end
        end
        return strict("BaseVehicle(" .. script .. ")", t)
    end
    function G.vec(x, y, z)
        return strict("Vector3f", {
            _v = { x = x or 0, y = y or 0, z = z or 0 },
            x = function(self) return self._v.x end,
            y = function(self) return self._v.y end,
            z = function(self) return self._v.z end,
        })
    end
    G.walks, G.queue, G.paths = {}, {}, {}
    local function vanillaWalk(playerObj, vehicle, attachment, nextAction)   -- le jeu (ses places sont refusées)
        table.insert(G.walks, { playerObj, vehicle, attachment, nextAction })
        return "jeu"
    end
    G.utils = { getTowableVehicleNear = vanilla, walkToTrailer = vanillaWalk }
    G.utils.onTrailerPathFail = function(playerObj) end
    G.env = {
        math = math, string = string, table = table, tostring = tostring, tonumber = tonumber, type = type,
        ipairs = ipairs, pairs = pairs, pcall = pcall, error = error, setmetatable = setmetatable, print = function() end,
        getCell = function()
            return strict("IsoCell", { getGridSquare = function(_, x, y, z)
                G.cellCalls = (G.cellCalls or 0) + 1
                return G.squares[x .. "," .. y]
            end })
        end,
        instanceof = function(o, cls) return cls == "BaseVehicle" and type(o) == "table" and o._isVehicle == true end,
        Vector3f = strict("Vector3f", { new = function() return G.vec() end }),
        ISVehicleMechanics = { cheat = false },
        ISPathFindAction = strict("ISPathFindAction", {
            pathToNearest = function(self, character, locations)
                local action = strict("ISPathFindAction(action)", {
                    _character = character, _locations = locations,
                    setOnFail = function(a, fn, arg1) a._onFail, a._onFailArg = fn, arg1 end,
                })
                table.insert(G.paths, action)
                return action
            end,
        }),
        ISTimedActionQueue = strict("ISTimedActionQueue", { add = function(a) table.insert(G.queue, a) end }),
        Events = strict("Events", {
            OnGameStart = strict("OnGameStart", { Add = function(fn) table.insert(G.starts, fn) end }),
        }),
    }
    G.env._G = G.env
    return G
end

local function load(G, src, withUtils)
    if withUtils ~= false then G.env.ISVehicleTrailerUtils = G.utils end
    local chunk = assert(_G.load(src, "=KV_ConvoyHitch.lua", "t", G.env))
    chunk()
end

-- le convoi de la 0.6.0, cap au sud : tracteur à (100, 100), remorque 9 cases derrière, sellette sur pivot
local function convoy(G, gap)
    gap = gap or 9
    local tr = G.vehicle("Base.KV_ArmyTractor", 100, 100, 100, 97.95)
    local tl = G.vehicle("Base.KV_ArmyLowboyTrailer", 100, 100 - gap, 100, 100 - gap + 6.95)
    return tr, tl
end

-- ---------------------------------------------------------------- cas
local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

case("convoi à 9 cases : le jeu seul ne trouve rien ; avec le mod, chacun trouve l'autre", function(src)
    local G = newGame()
    local tr, tl = convoy(G)
    expect(G.utils.getTowableVehicleNear(G.square(100, 100), tr, "trailer", "trailer") == nil, "le jeu seul : rien (le banc est faux)")
    load(G, src)
    local U = G.env.ISVehicleTrailerUtils
    expect(U.getTowableVehicleNear(G.square(100, 100), tr, "trailer", "trailer") == tl, "depuis le tracteur : la remorque")
    expect(U.getTowableVehicleNear(G.square(100, 91), tl, "trailer", "trailer") == tr, "depuis la remorque : le tracteur")
end)

case("rien de plus pour les autres : remorque du jeu à 9 cases, véhicule du jeu devant notre remorque, attaches loin", function(src)
    local G = newGame()
    local tr = G.vehicle("Base.KV_ArmyTractor", 100, 100, 100, 97.95)
    G.vehicle("Base.Trailer", 100, 91, 100, 97.95)
    load(G, src)
    local U = G.env.ISVehicleTrailerUtils
    expect(U.getTowableVehicleNear(G.square(100, 100), tr, "trailer", "trailer") == nil, "une remorque du jeu à 9 cases : pas trouvée")
    local G2 = newGame()
    local car = G2.vehicle("Base.PickUpTruck", 100, 100, 100, 97.95)
    G2.vehicle("Base.KV_ArmyLowboyTrailer", 100, 91, 100, 97.95)
    load(G2, src)
    expect(G2.env.ISVehicleTrailerUtils.getTowableVehicleNear(G2.square(100, 100), car, "trailer", "trailer") == nil,
        "un pick-up du jeu : la recherche du jeu, rien de plus")
    local G3 = newGame()
    local tr3 = G3.vehicle("Base.KV_ArmyTractor", 100, 100, 100, 97.95)
    G3.vehicle("Base.KV_ArmyLowboyTrailer", 100, 91, 103, 97.95)
    load(G3, src)
    expect(G3.env.ISVehicleTrailerUtils.getTowableVehicleNear(G3.square(100, 100), tr3, "trailer", "trailer") == nil,
        "attaches à 3 cases l'une de l'autre : pas d'attelage")
end)

case("au plus 10 cases ; ce que le jeu trouve passe d'abord", function(src)
    local G = newGame()
    local tr = G.vehicle("Base.KV_ArmyTractor", 100, 100, 100, 97.95)
    G.vehicle("Base.KV_ArmyLowboyTrailer", 100, 89, 100, 97.95)
    load(G, src)
    expect(G.env.ISVehicleTrailerUtils.getTowableVehicleNear(G.square(100, 100), tr, "trailer", "trailer") == nil, "à 11 cases : rien")
    local G2 = newGame()
    local tr2 = G2.vehicle("Base.KV_ArmyTractor", 100, 100, 100, 97.95)
    local near = G2.vehicle("Base.Trailer", 103, 100, 100, 97.95)
    G2.vehicle("Base.KV_ArmyLowboyTrailer", 100, 91, 100, 97.95)
    load(G2, src)
    expect(G2.env.ISVehicleTrailerUtils.getTowableVehicleNear(G2.square(100, 100), tr2, "trailer", "trailer") == near,
        "une remorque du jeu à 3 cases : celle que le jeu trouve")
end)

case("enveloppé une seule fois (fichier rechargé, OnGameStart) ; installé au début de la partie si le jeu manquait", function(src)
    local G = newGame()
    local tr = convoy(G, 11)                -- rien à trouver : chaque enveloppe ferait sa recherche
    load(G, src)
    load(G, src)
    for _, fn in ipairs(G.starts) do fn() end
    G.vanillaCalls, G.cellCalls = 0, 0
    G.env.ISVehicleTrailerUtils.getTowableVehicleNear(G.square(100, 100), tr, "trailer", "trailer")
    expect(G.vanillaCalls == 1, "recherche du jeu appelée " .. G.vanillaCalls .. " fois (enveloppée plusieurs fois)")
    expect(G.cellCalls == 21 * 21, "notre recherche : " .. G.cellCalls .. " cases lues au lieu de 441 (enveloppée plusieurs fois)")
    expect(#G.starts == 1, "OnGameStart accroché " .. #G.starts .. " fois")
    local G2 = newGame()
    local tr2, tl2 = convoy(G2)
    load(G2, src, false)                    -- ISVehicleTrailerUtils pas encore chargé
    G2.env.ISVehicleTrailerUtils = G2.utils
    for _, fn in ipairs(G2.starts) do fn() end
    expect(G2.env.ISVehicleTrailerUtils.getTowableVehicleNear(G2.square(100, 100), tr2, "trailer", "trailer") == tl2,
        "installé à OnGameStart")
end)

-- ---------------------------------------------------------------- la marche jusqu'à la sellette
-- places de la marche dans le repère du véhicule : liste de { x local (gauche +), z local (avant +), x, y, z monde }
local function places(v, locs)
    local out = {}
    for i = 1, #locs, 3 do
        local dx, dy = locs[i] - v._o[1], locs[i + 1] - v._o[2]
        table.insert(out, { lx = dx * v._l[1] + dy * v._l[2], lz = dx * v._f[1] + dy * v._f[2],
            x = locs[i], y = locs[i + 1], z = locs[i + 2] })
    end
    return out
end
local PLAYER = strict("IsoPlayer", {})
local NEXT = { name = "ISDetachTrailerFromVehicle" }

-- le tracteur au cap 0 : origine (100,5 ; 100,5), attache à (98,45 ; 100,5) ; places à gauche y 102,8 puis 103,4,
-- à droite y 98,2 puis 97,6 ; le long : x 98,45, puis 97,85, puis 99,05
local function tractorAt0(G)
    G.grid(90, 90, 112, 112)
    return G.walkVehicle("Base.KV_ArmyTractor", 100.5, 100.5, 0)
end
local function block(G, xs, ys)
    for _, y in ipairs(ys) do for _, x in ipairs(xs) do G.squares[x .. "," .. y]._free = false end end
end

case("marche : notre tracteur (cap 30°) envoie le joueur à côté de la sellette, une place de chaque côté", function(src)
    local G = newGame()
    G.grid(85, 85, 115, 115)
    local tr = G.walkVehicle("Base.KV_ArmyTractor", 100.3, 100.7, 30)
    load(G, src)
    local U = G.env.ISVehicleTrailerUtils
    local ret = U.walkToTrailer(PLAYER, tr, "trailer", NEXT)
    expect(ret == true, "valeur rendue : " .. tostring(ret))
    expect(#G.walks == 0, "la marche du jeu a été appelée (places dans la remorque, halo)")
    expect(#G.paths == 1 and #G.queue == 2 and G.queue[1] == G.paths[1] and G.queue[2] == NEXT,
        "file : la marche puis l'action (" .. #G.queue .. " actions)")
    local a = G.paths[1]
    expect(a._character == PLAYER, "marche d'un autre joueur")
    expect(a._onFail == U.onTrailerPathFail and a._onFailArg == PLAYER, "échec de la marche sans le message du jeu")
    local ps = places(tr, a._locations)
    expect(#ps == 2, "places : " .. #ps .. " (attendu 2)")
    expect((ps[1].lx > 0) ~= (ps[2].lx > 0), "les deux places du même côté")
    local hx, hy = 100.3 + -2.05 * math.cos(math.rad(30)), 100.7 + -2.05 * math.sin(math.rad(30))
    for _, q in ipairs(ps) do
        expect(math.abs(q.lx) >= 2.2 and math.abs(q.lx) <= 3.0,
            string.format("place à %.2f du milieu (hors du tracteur, 1,30, et du col de cygne, 1,655)", q.lx))
        expect(math.abs(q.lz + 2.05) <= 0.7, string.format("place à %.2f le long du tracteur (attache : -2,05)", q.lz))
        -- ISDetachTrailerFromVehicle.perform : character:DistTo(x, y) = DistTo(int, int), |dx| + |dy| au coin de la case
        local d = math.abs(q.x - math.floor(hx)) + math.abs(q.y - math.floor(hy))
        expect(d <= 3.7, string.format("place à %.2f de l'attache au sens de DistTo(int, int) (3,7 au plus, le jeu : 4)", d))
        expect(q.z == 0, "niveau : " .. tostring(q.z))
        expect(G.squares[math.floor(q.x) .. "," .. math.floor(q.y)]._free, "place sur une case prise")
    end
end)

case("marche : chaque place passe le dételage du jeu (DistTo(int, int) < 4), quels que soient la case et le cap", function(src)
    -- banc du 14/12/2026 (partie hébergée) : place à 2,34 de l'attache en vraie distance, 4,30 pour le jeu
    -- (|2941,30 - 2938| + |11838,00 - 11837|), dételage refusé sans un mot
    local worst, none, n = 0, 0, 0
    for _, fx in ipairs({ 0.03, 0.31, 0.5, 0.74, 0.97 }) do
        for _, fy in ipairs({ 0.03, 0.31, 0.5, 0.74, 0.97 }) do
            for _, deg in ipairs({ 0, 30, 90, 135, 180, 270, 315 }) do
                local G = newGame()
                G.grid(85, 85, 115, 115)
                local hx0, hy0 = 100 + fx, 100 + fy
                local x, y = hx0 + 2.05 * math.cos(math.rad(deg)), hy0 + 2.05 * math.sin(math.rad(deg))
                local tr = G.walkVehicle("Base.KV_ArmyTractor", x, y, deg)
                load(G, src)
                G.env.ISVehicleTrailerUtils.walkToTrailer(PLAYER, tr, "trailer", NEXT)
                local ps = G.paths[1] and places(tr, G.paths[1]._locations) or {}
                if #ps == 0 then none = none + 1 end
                for _, q in ipairs(ps) do
                    n = n + 1
                    local d = math.abs(q.x - math.floor(hx0)) + math.abs(q.y - math.floor(hy0))
                    if d > worst then worst = d end
                    expect(d < 4, string.format("attache (%.2f ; %.2f) cap %d : place (%.2f ; %.2f) à %.2f pour DistTo(int, int)",
                        hx0, hy0, deg, q.x, q.y, d))
                end
            end
        end
    end
    expect(none == 0, none .. " position(s) sans aucune place (toutes les cases libres)")
    expect(n > 0 and worst <= 3.7 + 1e-9, string.format("pire place : %.2f (3,7 au plus)", worst))
end)

case("marche : case prise, la suivante ; un côté entier pris, l'autre seulement", function(src)
    local G = newGame()
    local tr = tractorAt0(G)
    load(G, src)
    local U = G.env.ISVehicleTrailerUtils
    block(G, { 98 }, { 102 })
    U.walkToTrailer(PLAYER, tr, "trailer", NEXT)
    local ps = places(tr, G.paths[1]._locations)
    local left = ps[1].lx > 0 and ps[1] or ps[2]
    expect(math.abs(left.x - 97.85) < 0.01 and math.abs(left.y - 102.8) < 0.01,
        string.format("gauche : (%.2f ; %.2f), attendu la place suivante (97,85 ; 102,8)", left.x, left.y))
    block(G, { 97, 99 }, { 102 })
    U.walkToTrailer(PLAYER, tr, "trailer", NEXT)
    ps = places(tr, G.paths[2]._locations)
    left = ps[1].lx > 0 and ps[1] or ps[2]
    expect(math.abs(left.y - 103.4) < 0.01, string.format("gauche : y %.2f, attendu la 2e rangée (103,4)", left.y))
    block(G, { 97, 98, 99 }, { 103 })
    U.walkToTrailer(PLAYER, tr, "trailer", NEXT)
    ps = places(tr, G.paths[3]._locations)
    expect(#ps == 1 and ps[1].lx < 0, "gauche entièrement prise : " .. #ps .. " places (attendu 1, à droite)")
    expect(#G.walks == 0, "la marche du jeu a été appelée")
end)

case("marche : tout est pris, ou aucune case chargée, ou places trop loin de l'attache : le jeu fait comme avant", function(src)
    local G = newGame()
    local tr = tractorAt0(G)
    load(G, src)
    local U = G.env.ISVehicleTrailerUtils
    block(G, { 97, 98, 99 }, { 97, 98, 102, 103 })
    local ret = U.walkToTrailer(PLAYER, tr, "trailer", NEXT)
    expect(#G.walks == 1 and G.walks[1][1] == PLAYER and G.walks[1][2] == tr and G.walks[1][3] == "trailer"
        and G.walks[1][4] == NEXT, "tout pris : pas rendu au jeu avec les mêmes arguments")
    expect(ret == "jeu", "valeur du jeu pas rendue : " .. tostring(ret))
    expect(#G.paths == 0 and #G.queue == 0, "une marche ajoutée quand même")
    -- seulement la case du tracteur chargée
    local G2 = newGame()
    G2.square(100, 100)
    local tr2 = G2.walkVehicle("Base.KV_ArmyTractor", 100.5, 100.5, 0)
    load(G2, src)
    G2.env.ISVehicleTrailerUtils.walkToTrailer(PLAYER, tr2, "trailer", NEXT)
    expect(#G2.walks == 1 and #G2.queue == 0, "cases absentes : pas rendu au jeu")
    -- limite de l'attache abaissée à 2,5 : les places à 2,90 du milieu sont trop loin
    local G3 = newGame()
    local tr3 = tractorAt0(G3)
    load(G3, src)
    G3.env.KnoxVisitor.ConvoyHitch.MAX_HITCH = 2.5
    block(G3, { 97, 98, 99 }, { 98, 102 })
    G3.env.ISVehicleTrailerUtils.walkToTrailer(PLAYER, tr3, "trailer", NEXT)
    expect(#G3.walks == 1 and #G3.queue == 0, "places plus loin que la limite de l'attache : gardées")
end)

case("marche : triche de mécanique, pick-up du jeu, remorque, attache absente, erreur : le jeu fait comme avant", function(src)
    local function try(setup, label)
        local G = newGame()
        G.grid(90, 90, 112, 112)
        load(G, src)
        local v = setup(G)
        local ret = G.env.ISVehicleTrailerUtils.walkToTrailer(PLAYER, v, "trailer", NEXT)
        expect(#G.walks == 1 and ret == "jeu" and #G.queue == 0, label .. " : pas rendu au jeu")
    end
    try(function(G)
        G.env.ISVehicleMechanics.cheat = true
        return G.walkVehicle("Base.KV_ArmyTractor", 100.5, 100.5, 0)
    end, "triche de mécanique")
    try(function(G) return G.walkVehicle("Base.PickUpTruck", 100.5, 100.5, 0) end, "pick-up du jeu")
    try(function(G) return G.walkVehicle("Base.KV_ArmyLowboyTrailer", 100.5, 100.5, 0) end, "notre remorque")
    try(function(G) return G.walkVehicle("Base.KV_ArmyTractor", 100.5, 100.5, 0, { noAttachment = true }) end,
        "attache absente du script")
    try(function(G) return G.walkVehicle("Base.KV_ArmyTractor", 100.5, 100.5, 0, { noTowingPos = true }) end,
        "erreur dans le calcul des places")
end)

case("marche : enveloppée une seule fois (fichier rechargé, OnGameStart) ; installée au début de la partie", function(src)
    local G = newGame()
    local orig = G.utils.walkToTrailer
    load(G, src)
    local first = G.env.ISVehicleTrailerUtils.walkToTrailer
    expect(first ~= orig, "marche du jeu pas enveloppée")
    load(G, src)
    for _, fn in ipairs(G.starts) do fn() end
    expect(G.env.ISVehicleTrailerUtils.walkToTrailer == first, "marche enveloppée plusieurs fois")
    local G2 = newGame()
    local tr2 = tractorAt0(G2)
    load(G2, src, false)
    G2.env.ISVehicleTrailerUtils = G2.utils
    for _, fn in ipairs(G2.starts) do fn() end
    G2.env.ISVehicleTrailerUtils.walkToTrailer(PLAYER, tr2, "trailer", NEXT)
    expect(#G2.walks == 0 and #G2.queue == 2, "marche pas installée à OnGameStart")
end)

-- ---------------------------------------------------------------- lancement
-- ---------------------------------------------------------------- serveur qui interdit le remorquage (Q4, 17/12/2026)

-- le menu de remorquage du jeu, les options du serveur, le jeu d'un joueur (G.client) ou le solo
local function towWorld(G)
    G.opts, G.client, G.gameMenu = {}, true, 0
    G.printed = ""
    G.env.print = function(t) G.printed = G.printed .. tostring(t) .. "\n" end
    G.env.isClient = function() return G.client end
    G.env.getServerOptions = function()
        return strict("ServerOptions", { getBoolean = function(_, k) return G.opts[k] == true end })
    end
    G.env.getText = function(k, a, b) return k .. "|" .. tostring(a) .. "|" .. tostring(b) end
    G.env.getTexture = function(path) return path end
    G.env.ISVehicleMenu = {
        doTowingMenu = function() G.gameMenu = G.gameMenu + 1 end,
        getVehicleDisplayName = function(v) return v:getScriptName() end,
        onAttachTrailer = function() end,
    }
end

-- donne à un véhicule du banc ce que le menu lit : attelage, case
local function towable(G, v, x, y)
    v.getVehicleTowing = function(self) return rawget(self, "_towing") end
    v.getVehicleTowedBy = function(self) return rawget(self, "_towedBy") end
    v.getSquare = function() return G.square(x, y) end
    return v
end

local function towMenu(G, v)
    local menu = { slices = {} }
    function menu:addSlice(text, tex, fn, a1, a2, a3, a4)
        table.insert(self.slices, { text = text, tex = tex, fn = fn, args = { a1, a2, a3, a4 } })
    end
    G.env.ISVehicleMenu.doTowingMenu("joueur", v, menu)
    return menu.slices
end

case("serveur qui interdit le remorquage : notre paire se rattelle par la tranche du jeu ; rien d'autre ni ailleurs", function(src)
    local G = newGame()
    towWorld(G)
    local tr, tl = convoy(G)
    towable(G, tr, 100, 100)
    towable(G, tl, 100, 91)
    load(G, src)
    local want = "ContextMenu_Vehicle_AttachTrailer|Base.KV_ArmyLowboyTrailer|Base.KV_ArmyTractor"
    -- options à faux : le jeu offre lui-même l'attelage, rien de plus
    expect(#towMenu(G, tr) == 0 and G.gameMenu == 1, "sans option : rien de plus, le menu du jeu appelé")
    for _, opt in ipairs({ "DisableVehicleTowing", "DisableTrailerTowing" }) do
        G.opts = { [opt] = true }
        for _, v in ipairs({ tr, tl }) do
            local sl = towMenu(G, v)
            expect(#sl == 1 and sl[1].text == want and sl[1].tex == "media/ui/ZoomIn.png", opt .. " : la tranche du jeu (" ..
                tostring(sl[1] and sl[1].text) .. ")")
            expect(sl[1].fn == G.env.ISVehicleMenu.onAttachTrailer and sl[1].args[1] == "joueur" and sl[1].args[2] == tr
                and sl[1].args[3] == "trailer" and sl[1].args[4] == "trailer", opt .. " : l'action du jeu, le tracteur tire")
        end
    end
    G.opts = { DisableBurntTowing = true }
    expect(#towMenu(G, tr) == 0, "épaves interdites seulement : le jeu offre l'attelage lui-même")
    G.opts = { DisableVehicleTowing = true }
    G.client = false
    expect(#towMenu(G, tr) == 0, "solo : le jeu ne lit pas les options, rien de plus")
    G.client = true
    tr._towing, tl._towedBy = tl, tr
    expect(#towMenu(G, tr) == 0 and #towMenu(G, tl) == 0, "déjà attelés : rien (le jeu offre « Dételer »)")
    tr._towing, tl._towedBy = nil, nil
    -- un véhicule du jeu, et notre remorque devant une remorque du jeu : rien
    local pk = towable(G, G.vehicle("Base.PickUpTruck", 100, 80, 100, 82), 100, 80)
    expect(#towMenu(G, pk) == 0, "véhicule du jeu : rien")
    -- enveloppé une seule fois
    G.env.KnoxVisitor.ConvoyHitch.install()
    for _, fn in ipairs(G.starts) do fn() end
    local n = G.gameMenu
    expect(#towMenu(G, tr) == 1 and G.gameMenu == n + 1, "une tranche, le menu du jeu une fois")
    expect(G.printed == "", "erreur dans le menu : " .. G.printed)
end)

local function runAll(src, quiet)
    local fails = 0
    for _, c in ipairs(CASES) do
        local ok, err = pcall(c.fn, src)
        if ok then
            if not quiet then print("  ok : " .. c.name) end
        else
            fails = fails + 1
            if not quiet then print("ÉCHEC : " .. c.name .. " : " .. tostring(err)) end
        end
    end
    return fails
end

local SRC = readAll(FILE)
local MUTATIONS = {
    { "recherche limitée à 6 cases comme le jeu", "H.RANGE = 10", "H.RANGE = 6" },
    { "n'importe quel véhicule trouvé", "and o ~= vehicle and H.ours(o)", "and o ~= vehicle" },
    { "pour tous les véhicules", "if found ~= nil or square == nil or not H.ours(ignoreVehicle) then", "if found ~= nil or square == nil then" },
    { "notre recherche avant celle du jeu", "local found = original(square, ignoreVehicle, attachmentA, attachmentB)",
      "local found = H.findFar(square, ignoreVehicle, attachmentA, attachmentB) or original(square, ignoreVehicle, attachmentA, attachmentB)" },
    { "enveloppé à chaque chargement", "or U.KV_convoyHitch then return false end", "then return false end" },
    { "pas d'installation au début de la partie", "    Events.OnGameStart.Add(function() H.install() end)", "" },
    { "marche changée pour tous les véhicules",
      "if (ISVehicleMechanics ~= nil and ISVehicleMechanics.cheat) or not H.isTractor(vehicle) then",
      "if ISVehicleMechanics ~= nil and ISVehicleMechanics.cheat then" },
    { "triche de mécanique ignorée",
      "if (ISVehicleMechanics ~= nil and ISVehicleMechanics.cheat) or not H.isTractor(vehicle) then",
      "if not H.isTractor(vehicle) then" },
    { "case pas vérifiée", "if sq ~= nil and sq:isFree(false) then return wx, wy end", "if sq ~= nil then return wx, wy end" },
    { "pas de limite autour de l'attache", "if math.abs(wx - fx) + math.abs(wy - fy) <= H.MAX_HITCH then", "if true then" },
    { "vraie distance au lieu de celle du jeu", "if math.abs(wx - fx) + math.abs(wy - fy) <= H.MAX_HITCH then", "if (wx - hx) ^ 2 + (wy - hy) ^ 2 <= 3.5 * 3.5 then" },
    { "places au milieu du tracteur", "local az = att:getOffset():z()", "local az = 0" },
    { "échec de la marche sans message", "action:setOnFail(U.onTrailerPathFail, playerObj)", "" },
    { "action d'atteler oubliée", "if nextAction then ISTimedActionQueue.add(nextAction) end", "" },
    { "marche enveloppée à chaque chargement", "or U.KV_convoyWalk then return false end", "then return false end" },
    { "pas de retour au jeu si tout est pris", "if not ok or type(locations) ~= \"table\" or #locations == 0 then", "if not ok then" },
    { "erreur du calcul pas rattrapée", "local ok, locations = pcall(H.sidePositions, vehicle, attachment)",
      "local ok, locations = true, H.sidePositions(vehicle, attachment)" },
    { "deux places du même côté", "for _, side in ipairs({ 1, -1 }) do", "for _, side in ipairs({ 1, 1 }) do" },
    { "marche pas installée", "    local b = H.installWalk()\n", "    local b = false\n" },
    { "paire jamais rattelée sur un serveur qui l'interdit",
      "return options:getBoolean(\"DisableVehicleTowing\") == true or options:getBoolean(\"DisableTrailerTowing\") == true",
      "return false" },
    { "tranche en double avec celle du jeu",
      "return options:getBoolean(\"DisableVehicleTowing\") == true or options:getBoolean(\"DisableTrailerTowing\") == true",
      "return true" },
    { "tranche aussi en solo", "    if not isClient() then return false end\n    local options = getServerOptions()\n    if options == nil",
      "    local options = getServerOptions()\n    if options == nil" },
    { "tranche même déjà attelés", "    if vehicle:getVehicleTowing() ~= nil or vehicle:getVehicleTowedBy() ~= nil then return false end\n", "" },
    { "menu enveloppé à chaque chargement", "or M.KV_convoyPair then return false end", "then return false end" },
    { "le tracteur ne tire pas", "    if not H.isTractor(tractor) then tractor, trailer = other, vehicle end\n", "" },
}

if WANT_MUT then
    local caught = 0
    for _, m in ipairs(MUTATIONS) do
        local a, b = SRC:find(m[2], 1, true)
        if not a then
            print("mutation introuvable : " .. m[1])
        else
            local mutated = SRC:sub(1, a - 1) .. m[3] .. SRC:sub(b + 1)
            local okLoad = pcall(function() return runAll(mutated, true) end)
            local fails = okLoad and runAll(mutated, true) or 1
            if fails > 0 then caught = caught + 1 else print("mutation pas attrapée : " .. m[1]) end
        end
    end
    print(string.format("mutations : %d/%d attrapées", caught, #MUTATIONS))
    os.exit(caught == #MUTATIONS and 0 or 1)
end

local fails = runAll(SRC, false)
print(fails == 0 and ("test_hitch : " .. #CASES .. " cas OK") or ("test_hitch : " .. fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
