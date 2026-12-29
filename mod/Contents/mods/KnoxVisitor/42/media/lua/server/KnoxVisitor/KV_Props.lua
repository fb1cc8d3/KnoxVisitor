-- Knox Visitor 0.1 : objets 3D statiques (« props ») en modèles de sprite, un morceau par case (serveur et solo).
--
-- Même chaîne que la soucoupe (validée en jeu le 30/11) : chaque morceau est un IsoObject posé sur sa case avec une
-- tuile vanilla (collision) et un modèle 3D donné par setSpriteModelName("KnoxVisitor.<morceau>_r<rotation>"), un
-- bloc « spriteModel » de media/scripts/KnoxVisitor/KV_Prop*.txt (généré par dev/soucoupe/decoupe_props.py).
-- Ce fichier contient aussi le moteur commun (KnoxVisitor.PropEngine) dont se sert KV_Saucer.lua.
--
-- Interface :
--   KnoxVisitor.Props.place(name, x, y, z, rot) : pose le prop (case centre en x, y, z ; rot = 0, 90, 180, 270,
--     sens des aiguilles vu de dessus). Objets marqués getModData().KV_site = true et KV_prop = name, envoyés aux
--     joueurs ; reposer au même endroit ne double rien. Retourne le nombre d'objets posés.
--   KnoxVisitor.Props.footprint(name, rot) : cases occupées { {dx, dy}, ... } (aussi .dx, .dy, .solid ; une case
--     peut apparaître deux fois si deux morceaux s'y trouvent, une seule fois avec solid = true).
--   KnoxVisitor.Props.placeOne(name, x, y, z, rot, sx, sy) : seulement les morceaux de la case (sx, sy), pour
--     construire au fil du chargement des cases ; retourne le nombre posé (0, 1 ou 2).
--   KnoxVisitor.Props.heading(name, rot) : sens de marche ("N", "E", "S", "W") ; rotFor(name, heading) : l'inverse.
--   KnoxVisitor.Props.frontOffset(name, rot) : case du pare-chocs avant depuis la case centre.
--   KnoxVisitor.Props.placeFront(name, fx, fy, z, heading) : pose le prop pour que son pare-chocs avant soit sur la
--     case (fx, fy) et qu'il regarde heading ; retourne nombre posé, x, y (case centre), rot.
--   KnoxVisitor.Props.clear(x, y, z, radius) : enlève les morceaux de props autour.
-- Props : « truckV1 » = camion remorque du poste V1 avec la moitié B de la soucoupe sanglée sur le plateau ; rot 0 :
-- l'avant regarde le sud (comme rendu_camion_v1.png vu par la caméra du jeu).
--
-- Appels du jeu et tuiles : voir KV_Saucer.lua et docs/soucoupe.md (mêmes appels, mêmes tuiles).

if isClient() then return end

require "KnoxVisitor/KV_PropsData"

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

---------------------------------------------------------------------------------------------------
-- Moteur commun (soucoupe et props).
local E = KV.PropEngine or {}
KV.PropEngine = E

E.MODULE = "KnoxVisitor"
E.SPRITE_SOLID = "boulders_0"              -- case bloquante : solidtrans, ni ramassable, ni minerai
E.SPRITE_FREE = "street_decoration_01_48"  -- case libre : seulement MaterialType

local function log(msg)
    print("[KnoxVisitor] props: " .. msg)
end

-- 0, 90, 180, 270 (ou -90, 360...) ; nil pour un autre angle.
function E.normRot(rot)
    rot = tonumber(rot)
    if rot == nil then return nil end
    rot = math.floor(rot + 0.5) % 360
    if rot < 0 then rot = rot + 360 end          -- 0.7.5 : dans le jeu, -90 % 360 donne -90 (reste de Java)
    if rot == 0 or rot == 90 or rot == 180 or rot == 270 then return rot end
    return nil
end

-- Tourne une case (dx vers l'est, dy vers le sud) de rot degrés dans le sens des aiguilles (vu de dessus) :
-- 90 envoie le nord vers l'est et l'est vers le sud.
function E.rotate(dx, dy, rot)
    if rot == 90 then return -dy, dx end
    if rot == 180 then return -dx, -dy end
    if rot == 270 then return dy, -dx end
    return dx, dy
end

function E.spriteModelName(model, rot)
    return E.MODULE .. "." .. model .. "_r" .. string.format("%d", rot)
end

function E.footprint(list, rot)
    local r = E.normRot(rot)
    local out = {}
    if list == nil or r == nil then return out end
    for i = 1, #list do
        local p = list[i]
        local dx, dy = E.rotate(p.dx, p.dy, r)
        out[#out + 1] = { dx, dy, dx = dx, dy = dy, solid = p.solid }
    end
    return out
end

-- Morceau de soucoupe ou de prop ?
function E.isPiece(obj)
    if obj == nil or not obj:hasModData() then return false end
    local md = obj:getModData()
    return md.KV_saucer ~= nil or md.KV_prop ~= nil
end

-- Enlève de la case les morceaux marqués key (= value si value n'est pas nil) ; key nil : tous les morceaux.
function E.removeTagged(sq, key, value)
    local found = {}
    local objects = sq:getObjects()
    for i = objects:size() - 1, 0, -1 do
        local obj = objects:get(i)
        if obj:hasModData() then
            local md = obj:getModData()
            local hit
            if key == nil then
                hit = md.KV_saucer ~= nil or md.KV_prop ~= nil
            else
                hit = md[key] ~= nil and (value == nil or md[key] == value)
            end
            if hit then found[#found + 1] = obj end
        end
    end
    for i = 1, #found do sq:transmitRemoveItemFromSquare(found[i]) end
    return #found
end

-- Pose un morceau p (entrée des données) tourné de r sur la case sq ; faux si la case manque ou n'a pas de sol.
-- clean : enlever d'abord les morceaux de la même marque (une seule fois par case quand deux morceaux s'y posent).
function E.placePiece(sq, key, value, p, r, objectName, clean)
    if sq == nil or sq:getFloor() == nil then return false end
    if clean then E.removeTagged(sq, key, value) end   -- poser deux fois au même endroit ne double rien
    local obj = IsoObject.new(sq, p.solid and E.SPRITE_SOLID or E.SPRITE_FREE, objectName)
    obj:setSpriteModelName(E.spriteModelName(p.model, r))
    local md = obj:getModData()
    md.KV_site = true
    md[key] = value
    sq:AddTileObject(obj)
    obj:transmitCompleteItemToClients()
    return true
end

-- Pose une liste de morceaux, case centre en x, y, z, rotation r (déjà normalisée). Retourne posés, manquants.
function E.placeList(list, key, value, x, y, z, r, objectName)
    x, y, z = math.floor(x), math.floor(y), math.floor(z or 0)
    local cell = getCell()
    local placed, missing = 0, 0
    local cleaned = {}
    for i = 1, #list do
        local p = list[i]
        local dx, dy = E.rotate(p.dx, p.dy, r)
        local k = dx .. "," .. dy
        if E.placePiece(cell:getGridSquare(x + dx, y + dy, z), key, value, p, r, objectName, not cleaned[k]) then
            placed = placed + 1
        else
            missing = missing + 1
        end
        cleaned[k] = true
    end
    if missing > 0 then
        log(string.format("%s %s at %d,%d,%d rot %d: %d squares not loaded or without floor", key, tostring(value), x, y, z, r, missing))
    end
    return placed, missing
end

-- Seulement les morceaux de la case (sx, sy).
function E.placeOneFromList(list, key, value, x, y, z, r, sx, sy, objectName)
    x, y, z, sx, sy = math.floor(x), math.floor(y), math.floor(z or 0), math.floor(sx), math.floor(sy)
    local placed, first = 0, true
    for i = 1, #list do
        local p = list[i]
        local dx, dy = E.rotate(p.dx, p.dy, r)
        if x + dx == sx and y + dy == sy then
            if E.placePiece(getCell():getGridSquare(sx, sy, z), key, value, p, r, objectName, first) then
                placed = placed + 1
            end
            first = false
        end
    end
    return placed
end

-- Enlève autour les morceaux marqués key (tous les morceaux si key est nil).
function E.clear(x, y, z, radius, key)
    x, y, z = math.floor(x), math.floor(y), math.floor(z or 0)
    radius = math.floor(radius or 16)
    local cell = getCell()
    local removed = 0
    for yy = y - radius, y + radius do
        for xx = x - radius, x + radius do
            local sq = cell:getGridSquare(xx, yy, z)
            if sq ~= nil then removed = removed + E.removeTagged(sq, key, nil) end
        end
    end
    return removed
end

---------------------------------------------------------------------------------------------------
-- Props
local Props = KV.Props or {}
KV.Props = Props
local Data = KV.PropsData

Props.OBJECT_NAME = "KnoxVisitorProp"
local CYCLE = { "N", "E", "S", "W" }       -- sens des aiguilles

local function prop(name)
    if type(name) ~= "string" then return nil end
    local d = Data[name]
    if type(d) ~= "table" or type(d.pieces) ~= "table" then return nil end
    return d
end

function Props.exists(name)
    return prop(name) ~= nil
end

function Props.names()
    local out = {}
    for name in pairs(Data) do
        if prop(name) then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

function Props.place(name, x, y, z, rot)
    local d = prop(name)
    local r = E.normRot(rot)
    if d == nil then
        log("place: unknown prop " .. tostring(name))
        return 0
    end
    if r == nil then
        log("place: bad rotation " .. tostring(rot))
        return 0
    end
    local placed = E.placeList(d.pieces, "KV_prop", name, x, y, z, r, Props.OBJECT_NAME)
    return placed
end

function Props.footprint(name, rot)
    local d = prop(name)
    if d == nil then return {} end
    return E.footprint(d.pieces, rot)
end

function Props.placeOne(name, x, y, z, rot, sx, sy)
    local d = prop(name)
    local r = E.normRot(rot)
    if d == nil or r == nil then return 0 end
    return E.placeOneFromList(d.pieces, "KV_prop", name, x, y, z, r, sx, sy, Props.OBJECT_NAME)
end

local function cycleIndex(h)
    for i = 1, 4 do if CYCLE[i] == h then return i end end
    return nil
end

function Props.heading(name, rot)
    local d = prop(name)
    local r = E.normRot(rot)
    if d == nil or r == nil then return nil end
    local i = cycleIndex(d.heading)
    if i == nil then return nil end
    return CYCLE[math.floor((i - 1 + r / 90) % 4) + 1]
end

function Props.rotFor(name, heading)
    for _, r in ipairs({ 0, 90, 180, 270 }) do
        if Props.heading(name, r) == heading then return r end
    end
    return nil
end

function Props.frontOffset(name, rot)
    local d = prop(name)
    local r = E.normRot(rot)
    if d == nil or r == nil or d.front == nil then return nil, nil end
    return E.rotate(d.front.dx, d.front.dy, r)
end

function Props.placeFront(name, fx, fy, z, heading)
    local r = Props.rotFor(name, heading)
    if r == nil then
        log("placeFront: unknown prop or heading " .. tostring(name) .. " " .. tostring(heading))
        return 0
    end
    local fdx, fdy = Props.frontOffset(name, r)
    local x, y = math.floor(fx) - fdx, math.floor(fy) - fdy
    return Props.place(name, x, y, z, r), x, y, r
end

function Props.clear(x, y, z, radius)
    return E.clear(x, y, z, radius, "KV_prop")
end
