-- Banc hors jeu du réattelage du convoi (Knox Visitor 0.6.0, client/KnoxVisitor/KV_ConvoyHitch.lua) : le menu
-- d'attelage du jeu trouve la remorque du convoi à 9 cases (le jeu ne cherche qu'à 6), seulement pour nos deux
-- véhicules, sans rien changer pour les autres.
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode absente plante avec son nom), d'après le jeu 42.22.2 :
--   - client/Vehicles/ISVehicleTrailerUtils.lua : getTowableVehicleNear(case, véhicule, attacheA, attacheB) parcourt
--     les cases à +-6 de la case donnée, getMovingObjects() de chacune, garde le premier BaseVehicle autre que le
--     véhicule pour qui canAttachTrailer(autre, attacheA, attacheB) est vrai (recopié ici en faux, même règle) ;
--   - IsoGridSquare : getX, getY, getZ, getMovingObjects (ArrayList : size, get(i) depuis 0) ; getCell():getGridSquare ;
--   - BaseVehicle : getScriptName (« Base.<nom> »), canAttachTrailer ; instanceof(objet, "BaseVehicle") ;
--   - Events.OnGameStart.Add.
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
            _list = list,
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
    G.utils = { getTowableVehicleNear = vanilla }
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

-- ---------------------------------------------------------------- lancement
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
