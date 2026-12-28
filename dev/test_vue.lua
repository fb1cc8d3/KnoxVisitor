-- Banc hors jeu du générateur qu'on voit sur le plateau de la remorque (Knox Visitor 0.7.2,
-- client/KnoxVisitor/KV_ConvoyCargoView.lua) : dessiné tant qu'un générateur est dans le coffre, y compris quand la
-- remorque revient avec le même numéro (objet neuf, modèle visible par défaut : KV_Convoy.txt) ou que l'objet de la
-- pièce arrive après elle. Faux objets STRICTS : une méthode absente plante avec son nom.
--
-- Usage : lua dev/test_vue.lua [dossier media du mod] [--mutations]

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end
local f = assert(io.open(MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyCargoView.lua", "rb"))
local SRC = f:read("a"); f:close()

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : méthode absente " .. tostring(k), 2) end })
end

-- Une remorque : types = contenu du coffre ; r.shown = ce qui est dessiné, r.calls = appels de setModelVisible.
local function trailer(id, types, script)
    local r = { shown = true, calls = 0, types = types, item = {} }
    local items = strict("ArrayList", {
        size = function() return #r.types end,
        get = function(_, i) return strict("InventoryItem", { getFullType = function() return r.types[i + 1] end }) end })
    local part = strict("VehiclePart", {
        getInventoryItem = function() return r.item end,
        setModelVisible = function(_, model, on)
            assert(model == "Default" and type(on) == "boolean"); r.shown, r.calls = on, r.calls + 1
        end })
    local trunk = strict("VehiclePart", { getItemContainer = function()
        return strict("ItemContainer", { getItems = function() return items end }) end })
    r.v = strict("BaseVehicle", {
        getId = function() return id end,
        getScriptName = function() return script or "Base.KV_ArmyLowboyTrailer" end,
        getPartById = function(_, p) return p == "KV_CargoGenerator" and part or p == "TrailerTrunk" and trunk or nil end })
    return r
end

local function run(src)
    local env = setmetatable({}, { __index = _G })
    assert(load(src, "=KV_ConvoyCargoView", "t", env))()
    local V, n = env.KnoxVisitor.ConvoyCargoView, 0
    local function tick(...)
        local list = {}
        for i, r in ipairs({ ... }) do list[i] = { v = r.v } end
        V.tick(list)
    end
    local function check(ok, what) if not ok then error(what, 0) end n = n + 1 end
    local a = trailer(7, { "Base.Wrench", "Base.Generator_Yellow" })
    tick(a); check(a.shown, "un générateur dans le coffre : dessiné")
    a.types = { "Base.Wrench" }
    tick(a); check(not a.shown, "pris : plus dessiné")
    local calls = a.calls
    for _ = 1, 50 do tick(a) end
    check(a.calls == calls, "rien n'a changé : le modèle n'est plus touché")
    a.types = { "Base.Generator" }
    tick(a); check(a.shown, "remis : dessiné")
    a.types = {}
    tick(a)
    local b = trailer(7, {})
    tick(b); check(not b.shown, "remorque revenue aussitôt, même numéro : pas de générateur fantôme")
    a.item, b.item = nil, nil
    tick(a); b.shown = true
    tick(b); check(not b.shown, "pareil quand l'objet de la pièce n'est pas encore là")
    b.item, b.shown = {}, true
    tick(b); check(not b.shown, "objet de la pièce arrivé après la remorque : pas de fantôme")
    tick()
    b.shown = true
    tick(b); check(not b.shown, "remorque déchargée puis revenue : relue")
    local c, other = trailer(8, { "Base.Generator" }), trailer(9, {}, "Base.Trailer")
    tick(b, c, other); check(c.shown and not b.shown and other.calls == 0, "deux remorques, et celle du jeu pas touchée")
    return n
end

local okRun, res = pcall(run, SRC)
if not okRun then print("test_vue : ÉCHEC : " .. tostring(res)); os.exit(1) end
print("test_vue : " .. res .. " contrôles OK")

if WANT_MUT then
    local M = {
        { "l'objet véhicule oublié", "s.v == vehicle and ", "" },
        { "l'objet de la pièce oublié", "s.item == item and ", "" },
        { "l'état oublié", " and s.want == want", "" },
        { "remis à chaque passage", "    if s ~= nil and s.v == vehicle", "    if false and s.v == vehicle" },
        { "remorque déchargée pas oubliée", "if not seen[id] then V.shown[id] = nil end", "" },
        { "toutes les remorques", " and v:getScriptName() == V.TRAILER", "" },
        { "générateurs jaunes ignorés", "\"^Base%.Generator\"", "\"^Base%.Generator$\"" },
    }
    local alive = 0
    for _, m in ipairs(M) do
        local a, b = SRC:find(m[2], 1, true)
        local dead = a ~= nil and not pcall(run, SRC:sub(1, a - 1) .. m[3] .. SRC:sub(b + 1))
        if not dead then alive = alive + 1 end
        print((dead and "  attrapée : " or a and "  PAS ATTRAPÉE : " or "  introuvable : ") .. m[1])
    end
    print("mutations : " .. (#M - alive) .. "/" .. #M)
    if alive > 0 then os.exit(1) end
end
