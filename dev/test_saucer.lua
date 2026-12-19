-- Banc hors jeu de la soucoupe V2 de Knox Visitor 0.1 (lot « soucoupe ») : scripts et modèles 3D, découpe par
-- case, empreinte et rotations, pose en solo et en multijoueur, commande de debug, protection contre la masse.
--
-- Le jeu est remplacé par un jeu simulé strict qui suit ce qui a été vérifié dans le code du jeu 42.22.2
-- (classes du jar lues avec KnoxVisitor-RayGun/dev/jdis.py, fichiers media/ ; détails dans docs/soucoupe.md) :
--   - chaque processus (solo, serveur, joueur) a son environnement Lua, comme Kahlua : ni next, ni goto, ni
--     math.random ; ordre de chargement : solo et joueur = shared/, client/, server/ ; serveur = shared/, server/ ;
--   - classes strictes : une méthode que le jeu n'a pas (ou que ce banc n'a pas vérifiée) plante avec son nom ;
--   - sendClientCommand : du joueur au serveur ; en solo aussi (SinglePlayerClient.sendClientCommand ->
--     SinglePlayerServer.receiveClientCommand -> OnClientCommand), au passage suivant ; sendServerCommand ne fait
--     rien en solo ; table vide -> nil ;
--   - un objet posé n'arrive chez les joueurs que par transmitCompleteItemToClients (IsoObject.save/load : sprite,
--     nom du modèle de sprite, ModData) ; transmitRemoveItemFromSquare enlève et prévient (serveur) ou enlève (solo) ;
--   - IsoObject.getSpriteModel : le nom donné par setSpriteModelName doit être un bloc spriteModel des scripts,
--     sinon la tuile 2D s'affiche (ici : échec) ;
--   - tuiles : propriétés lues dans media/tile_definitions du jeu installé (s'il est là).
-- Les fichiers du mod (scripts, .x, données) sont relus ici : noms, rotations, repère des morceaux, sens des faces.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_saucer.lua [dossier media]               tous les cas
--   lua dev/test_saucer.lua [dossier media] --mutations   chaque version cassée doit faire échouer le banc
--   lua dev/test_saucer.lua [dossier media] --placements  liste les objets posés (pour dev/soucoupe/controle_soucoupe.py)

local MEDIA = "mod/Contents/mods/KnoxVisitor/42/media"
local RUN_MUTATIONS, PLACEMENTS = false, false
for _, a in ipairs(arg) do
    if a == "--mutations" then RUN_MUTATIONS = true
    elseif a == "--placements" then PLACEMENTS = true
    elseif a:sub(1, 2) ~= "--" then MEDIA = a end
end
MEDIA = MEDIA:gsub("/$", "")

local GAME = (os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media"

---------------------------------------------------------------------------------------------------
-- Outils
local function readFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("a"); f:close()
    return s
end

local function listFiles(dir, pattern)
    local out = {}
    local p = io.popen('find "' .. dir .. '" -type f -name "' .. pattern .. '" 2>/dev/null | sort')
    for line in p:lines() do table.insert(out, line) end
    p:close()
    return out
end

local function deepcopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[deepcopy(k)] = deepcopy(x) end
    return t
end

-- Copie réseau des arguments (table vide -> nil, fonctions et objets du jeu retirés).
local function netcopy(v)
    if type(v) ~= "table" then
        if type(v) == "function" or type(v) == "userdata" then return nil end
        return v
    end
    if getmetatable(v) ~= nil then return nil end
    local t, n = {}, 0
    for k, x in pairs(v) do
        local c = netcopy(x)
        if c ~= nil then t[k] = c; n = n + 1 end
    end
    if n == 0 then return nil end
    return t
end

local CURRENT = "?"
local function check(cond, msg)
    if not cond then error({ bench = true, msg = CURRENT .. " : " .. msg }, 2) end
end

-- Fichiers du mod : lus une fois, une version modifiée remplace l'original pendant une mutation.
local FILECACHE = {}
local PATCHED = nil
local function modFile(rel)
    if PATCHED and PATCHED[rel] then return PATCHED[rel] end
    if FILECACHE[rel] == nil then FILECACHE[rel] = readFile(MEDIA .. "/" .. rel) or false end
    return FILECACHE[rel] or nil
end

-- Sources Lua du lot (seulement KV_Saucer*.lua et KV_Prop*.lua : les autres lots ont leurs bancs), plus le menu de
-- debug commun du mod (KV_DebugMenu.lua, intégration 0.1.0), dans l'ordre alphabétique de chaque dossier.
local SOURCES, FILE_ORDER = {}, {}
for _, dir in ipairs({ "shared", "client", "server" }) do
    local rels = {}
    for _, pat in ipairs({ "KV_Saucer*.lua", "KV_Prop*.lua", "KV_DebugMenu.lua" }) do
        for _, path in ipairs(listFiles(MEDIA .. "/lua/" .. dir, pat)) do
            rels[#rels + 1] = "lua/" .. dir .. "/" .. path:sub(#(MEDIA .. "/lua/" .. dir .. "/") + 1)
        end
    end
    table.sort(rels)
    for _, rel in ipairs(rels) do
        SOURCES[rel] = true
        table.insert(FILE_ORDER, { dir = dir, rel = rel, name = rel:sub(#("lua/" .. dir .. "/") + 1):gsub("%.lua$", "") })
    end
end

---------------------------------------------------------------------------------------------------
-- Données vérifiées du jeu installé : propriétés des tuiles.
local GAME_TILES = nil     -- { nom = { propriété = valeur } }
do
    local files = listFiles(GAME .. "/tile_definitions", "*.tiles.txt")
    if #files > 0 then
        GAME_TILES = {}
        for _, f in ipairs(files) do
            local s = readFile(f) or ""
            for name, body in s:gmatch("//%s*([%w_%-]+)%s*\n%s*tile%s*(%b{})") do
                local props = GAME_TILES[name] or {}
                for line in body:gmatch("[^\n]+") do
                    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
                    if k and k ~= "xy" then props[k] = v end
                end
                GAME_TILES[name] = props
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- Scripts du mod (KV_Saucer{A,B,D}.txt) et données (KV_SaucerData.lua).
local GROUPS = { "A", "B", "D" }
local ROTS = { 0, 90, 180, 270 }
local EXPECT_ROTATE_Y = { [0] = 0, [90] = 270, [180] = 180, [270] = 90 }

-- Java String.split(" ") : trois nombres séparés par UN espace (SpriteModel.parseVector3f).
local function vec3(s)
    if type(s) ~= "string" then return nil end
    local parts = {}
    for p in (s .. " "):gmatch("([^ ]*) ") do parts[#parts + 1] = p end
    if #parts ~= 3 then return nil end
    local v = {}
    for i = 1, 3 do
        v[i] = tonumber(parts[i])
        if v[i] == nil then return nil end
    end
    return v
end

-- Props du lot : script, dossier des maillages, parties (préfixe du nom -> texture du script et du .x).
local PROP_SPECS = {
    truckV1 = { script = "scripts/KnoxVisitor/KV_PropTruckV1.txt", meshDir = "KnoxVisitor/Props/TruckV1",
                heading = "S",
                parts = { TruckV1 = { tex = "KnoxVisitor/TruckV1", xtex = "TruckV1.png" },
                          -- 0.7.0 : une texture par morceau (KnoxVisitor/Saucer/<morceau>)
                          TruckV1B = { texDir = "KnoxVisitor/Saucer" } } },
}

local function parseScripts()
    local models, sprites = {}, {}
    local files = {}
    for _, g in ipairs(GROUPS) do files[#files + 1] = { rel = "scripts/KnoxVisitor/KV_Saucer" .. g .. ".txt", group = g } end
    for name, spec in pairs(PROP_SPECS) do files[#files + 1] = { rel = spec.script, prop = name } end
    for _, file in ipairs(files) do
        local rel, g, prop = file.rel, file.group, file.prop
        local src = modFile(rel)
        check(src ~= nil, "script absent : " .. rel)
        src = src:gsub("/%*.-%*/", "")
        local body = src:match("^%s*module%s+KnoxVisitor%s*(%b{})%s*$")
        check(body ~= nil, rel .. " : un seul bloc « module KnoxVisitor { ... } » attendu")
        body = body:sub(2, -2)
        check(body:find("imports%s*{%s*Base%s*}") ~= nil, rel .. " : imports { Base } attendu")
        body = body:gsub("imports%s*%b{}", "")
        for kind, name, b in body:gmatch("([%a]+)%s+([%w_]+)%s*(%b{})") do
            local kv = {}
            local inner = b:sub(2, -2)
            for line in inner:gmatch("[^\n]+") do
                if line:find("%S") then
                    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*,%s*$")
                    check(k ~= nil, rel .. " : ligne illisible dans " .. name .. " : " .. line)
                    kv[k] = v
                end
            end
            local full = "KnoxVisitor." .. name
            if kind == "model" then
                check(models[full] == nil, "modèle en double : " .. full)
                models[full] = { name = name, kv = kv, group = g, prop = prop }
            elseif kind == "spriteModel" then
                check(sprites[full] == nil, "spriteModel en double : " .. full)
                sprites[full] = { name = name, kv = kv, group = g, prop = prop }
            else
                check(false, rel .. " : bloc inconnu « " .. kind .. " »")
            end
        end
    end
    return models, sprites
end

-- Lecture d'un .x texte du mod : sommets, triangles, normales, uv, nom de texture.
local function parseX(rel)
    local src = modFile(rel)
    if not src then return nil end
    local m = { tex = src:match('TextureFilename%s*{%s*"([^"]+)"') }
    local ms = nil
    for pos in src:gmatch("()\n%s*Mesh%s+[%w_]+%s*{") do ms = ms or pos end
    if not ms then return nil end
    local mn = src:find("MeshNormals%s*{", ms)
    local ml = src:find("MeshMaterialList%s*{", ms)
    local mt = src:find("MeshTextureCoords[%w_ ]*{", ms)
    if not (mn and ml and mt) then return nil end
    local function nums(a, b)
        local seg = src:sub(a, b)
        seg = seg:gsub("^[^{]*{", "")
        local t = {}
        for x in seg:gmatch("%-?%d+%.?%d*") do t[#t + 1] = tonumber(x) end
        return t
    end
    local t, i = nums(ms, mn - 1), 1
    local function take() local v = t[i]; i = i + 1; return v end
    local nv = take()
    m.V = {}
    for k = 1, nv do m.V[k] = { take(), take(), take() } end
    local nf = take()
    m.F = {}
    for k = 1, nf do
        local c = take()
        if c ~= 3 then return nil end
        m.F[k] = { take() + 1, take() + 1, take() + 1 }
    end
    t, i = nums(mn, ml - 1), 1
    local nn = take()
    m.N = {}
    for k = 1, nn do m.N[k] = { take(), take(), take() } end
    t, i = nums(mt, #src), 1
    local nu = take()
    m.UV = {}
    for k = 1, nu do m.UV[k] = { take(), take() } end
    return m
end

local function loadData()
    local src = modFile("lua/server/KnoxVisitor/KV_SaucerData.lua")
    check(src ~= nil, "KV_SaucerData.lua absent")
    local env = {}
    local chunk = load(src, "@KV_SaucerData", "t", env)
    check(chunk ~= nil, "KV_SaucerData.lua illisible")
    chunk()
    return env.KnoxVisitor and env.KnoxVisitor.SaucerData
end

local function loadPropsData()
    local src = modFile("lua/server/KnoxVisitor/KV_PropsData.lua")
    check(src ~= nil, "KV_PropsData.lua absent")
    local env = {}
    local chunk = load(src, "@KV_PropsData", "t", env)
    check(chunk ~= nil, "KV_PropsData.lua illisible")
    chunk()
    return env.KnoxVisitor and env.KnoxVisitor.PropsData
end

-- Ce qu'un modèle doit être : dossier du maillage, texture du script, texture citée par le .x, hauteur maximale.
local function expectOf(m)
    if m.group then
        return { mesh = "KnoxVisitor/Saucer/" .. m.name, tex = "KnoxVisitor/Saucer/" .. m.name, xtex = m.name .. ".png",
                 hmax = 2.6 }
    end
    local spec = PROP_SPECS[m.prop]
    local prefix = m.name:match("^(.-)_[EW]%d+[NS]%d+$")
    local part = prefix and spec.parts[prefix]
    check(part ~= nil, "modèle de prop au nom inattendu : " .. m.name)
    if part.texDir then
        return { mesh = spec.meshDir .. "/" .. m.name, tex = part.texDir .. "/" .. m.name, xtex = m.name .. ".png", hmax = 4.0 }
    end
    return { mesh = spec.meshDir .. "/" .. m.name, tex = part.tex, xtex = part.xtex, hmax = 4.0 }
end

local function tagOf(dx, dy)
    return (dx >= 0 and ("E" .. dx) or ("W" .. -dx)) .. (dy >= 0 and ("S" .. dy) or ("N" .. -dy))
end

---------------------------------------------------------------------------------------------------
-- Classes strictes du jeu simulé.
local function Class(name, parent)
    local c = { name = name, methods = {}, parent = parent }
    c.mt = {
        __index = function(o, k)
            if type(k) == "string" and k:sub(1, 1) == "_" then return nil end
            local cls = c
            while cls do
                local mth = cls.methods[k]
                if mth ~= nil then return mth end
                cls = cls.parent
            end
            error("API absente du jeu simulé : " .. name .. ":" .. tostring(k), 2)
        end,
    }
    function c.make(fields)
        fields = fields or {}
        fields.__class = c
        return setmetatable(fields, c.mt)
    end
    return c
end

local ArrayList = Class("ArrayList")
function ArrayList.methods:size() return #self.t end
function ArrayList.methods:get(i)
    if type(i) ~= "number" or i < 0 or i >= #self.t then error("ArrayList.get hors limites : " .. tostring(i), 2) end
    return self.t[i + 1]
end
local function list(t) return ArrayList.make({ t = t or {} }) end

local NET = { toServer = {} }
local CLIENTS = {}
local NEXT_ID = 0
local function newId() NEXT_ID = NEXT_ID + 1; return NEXT_ID end

local Sprite = Class("IsoSprite")
function Sprite.methods:getName() return self._name end

local IsoObject = Class("IsoObject")
local function newObject(proc, sq, sprite, name)
    return IsoObject.make({ _proc = proc, _sq = sq, _sprite = Sprite.make({ _name = sprite }), _name = name,
        _md = {}, _id = newId() })
end
function IsoObject.methods:getSprite() return self._sprite end
function IsoObject.methods:getSquare() return self._sq end
function IsoObject.methods:getModData() return self._md end
function IsoObject.methods:hasModData()
    for _ in pairs(self._md) do return true end -- IsoObject.hasModData : table non vide
    return false
end
function IsoObject.methods:setSpriteModelName(n)
    check(type(n) == "string", "setSpriteModelName(chaîne) attendu")
    self._smn = n
end
function IsoObject.methods:transmitCompleteItemToClients()
    local proc = self._proc
    if proc.kind ~= "server" then return end -- ne fait rien en solo ni chez un joueur
    check(self._sq._objectsSet[self], "transmitCompleteItemToClients avant AddTileObject")
    proc.transmitted = (proc.transmitted or 0) + 1
    local sq = self._sq
    for _, cl in ipairs(CLIENTS) do
        table.insert(cl.inbox, { kind = "addObject", x = sq._x, y = sq._y, z = sq._z, id = self._id,
            sprite = self._sprite._name, smn = self._smn, md = deepcopy(self._md), name = self._name })
    end
end

local Square = Class("IsoGridSquare")
local function newSquare(proc, x, y, z)
    local sq = Square.make({ _proc = proc, _x = x, _y = y, _z = z, _objects = {}, _objectsSet = {} })
    local floor = newObject(proc, sq, "blends_natural_01_16", "")
    floor._isFloor = true
    sq._objects[1] = floor; sq._objectsSet[floor] = true
    return sq
end
function Square.methods:getX() return self._x end
function Square.methods:getY() return self._y end
function Square.methods:getZ() return self._z end
function Square.methods:getFloor()
    local o = self._objects[1]
    if o and o._isFloor then return o end
    return nil
end
function Square.methods:getObjects() return list(self._objects) end
function Square.methods:AddTileObject(obj)
    check(rawget(obj, "__class") == IsoObject, "AddTileObject : objet attendu")
    check(obj._sq == self, "AddTileObject : objet créé pour une autre case")
    check(self._proc.kind ~= "client", "AddTileObject chez un joueur : l'objet n'existerait que chez lui")
    table.insert(self._objects, obj)
    self._objectsSet[obj] = true
end
function Square.methods:transmitRemoveItemFromSquare(obj)
    local proc = self._proc
    check(proc.kind ~= "client", "transmitRemoveItemFromSquare appelé chez un joueur")
    for i, o in ipairs(self._objects) do
        if o == obj then
            table.remove(self._objects, i)
            self._objectsSet[obj] = nil
            if proc.kind == "server" then
                for _, cl in ipairs(CLIENTS) do
                    table.insert(cl.inbox, { kind = "removeObject", x = self._x, y = self._y, z = self._z, id = obj._id })
                end
            end
            return
        end
    end
    check(false, "transmitRemoveItemFromSquare : objet absent de la case")
end

local Role = Class("Role")
function Role.methods:hasCapability(cap)
    check(cap ~= nil, "hasCapability(nil)")
    return self._caps[cap] == true
end

local Player = Class("IsoPlayer")
local function newPlayer(proc, user, x, y, opts)
    opts = opts or {}
    return Player.make({ _proc = proc, _user = user, _x = x + 0.5, _y = y + 0.5, _z = 0, _said = {},
        _role = Role.make({ _caps = opts.caps or {} }), _admin = opts.admin or false })
end
function Player.methods:getX() return self._x end
function Player.methods:getY() return self._y end
function Player.methods:getZ() return self._z end
function Player.methods:getUsername() return self._user end
function Player.methods:getRole() return self._role end
function Player.methods:Say(text)
    check(type(text) == "string", "Say(chaîne) attendu")
    table.insert(self._said, text)
end

-- Menu contextuel (ISContextMenu) : options avec cible et fonction, sous-menus.
local Menu = Class("ISContextMenu")
local function newMenu() return Menu.make({ _options = {} }) end
function Menu.methods:addOption(name, target, fn, ...)
    check(type(name) == "string", "addOption : nom attendu")
    local o = { name = name, target = target, onSelect = fn, params = { ... } }
    table.insert(self._options, o)
    return o
end
function Menu.methods:addSubMenu(option, sub) option.subMenu = sub end
function Menu.methods:getNew(parent) return newMenu() end

---------------------------------------------------------------------------------------------------
-- Processus
local Process = {}
Process.__index = Process
local ALL_PROCS = {}

local function key(x, y, z) return x .. "," .. y .. "," .. z end

local function newProcess(kind, name, opts)
    opts = opts or {}
    local p = setmetatable({ kind = kind, name = name, handlers = {}, squares = {}, players = {}, logs = {},
        inbox = {}, loaded = {}, debug = opts.debug or false, admin = opts.admin or false, localQueue = {} }, Process)
    table.insert(ALL_PROCS, p)
    return p
end

-- Cases chargées autour de (cx, cy), rayon r.
function Process:loadArea(cx, cy, r)
    for x = cx - r, cx + r do
        for y = cy - r, cy + r do
            local k = key(x, y, 0)
            if not self.squares[k] then self.squares[k] = newSquare(self, x, y, 0) end
        end
    end
end

function Process:fire(event, ...)
    for _, f in ipairs(self.handlers[event] or {}) do f(...) end
end

local KNOWN_EVENTS = { OnClientCommand = true, OnServerCommand = true, OnFillWorldObjectContextMenu = true,
    OnGameStart = true }

function Process:makeEnv()
    local p = self
    local env = {}
    env._G = env
    for _, k in ipairs({ "type", "tonumber", "tostring", "pairs", "ipairs", "select", "error", "assert", "pcall",
                         "setmetatable", "getmetatable", "rawget", "rawset" }) do env[k] = _G[k] end
    env.string = { sub = string.sub, format = string.format, find = string.find, match = string.match,
                   gsub = string.gsub, len = string.len, lower = string.lower, upper = string.upper,
                   rep = string.rep, byte = string.byte, char = string.char, gmatch = string.gmatch }
    env.table = { insert = table.insert, remove = table.remove, concat = table.concat, sort = table.sort }
    env.math = {}
    for k, v in pairs(math) do env.math[k] = v end
    env.math.random, env.math.randomseed = nil, nil -- absents de Kahlua
    env.print = function(...)
        local t = {}
        for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
        table.insert(p.logs, table.concat(t, " "))
    end
    env.isClient = function() return p.kind == "client" end
    env.isServer = function() return p.kind == "server" end
    env.getDebug = function() return p.debug end
    env.Capability = { UseBrushToolManager = "UseBrushToolManager", AddItem = "AddItem" }
    env.Events = setmetatable({}, { __index = function(t, k)
        if not KNOWN_EVENTS[k] then error("événement inconnu du banc (à vérifier dans le jeu) : " .. tostring(k), 2) end
        local e = { Add = function(f)
            check(type(f) == "function", "Events." .. k .. ".Add(fonction) attendu")
            p.handlers[k] = p.handlers[k] or {}
            table.insert(p.handlers[k], f)
        end }
        rawset(t, k, e)
        return e
    end })
    env.getCell = function()
        return { getGridSquare = function(_, x, y, z)
            check(type(x) == "number" and type(y) == "number" and type(z) == "number", "getGridSquare(x, y, z) attendu")
            check(x == math.floor(x) and y == math.floor(y) and z == math.floor(z), "getGridSquare : coordonnées entières attendues")
            return p.squares[key(x, y, z)]
        end }
    end
    env.IsoObject = { new = function(sq, sprite, name)
        check(rawget(sq, "__class") == Square, "IsoObject.new(case, tuile, nom) attendu")
        check(type(sprite) == "string" and type(name) == "string", "IsoObject.new(case, tuile, nom) attendu")
        check(GAME_TILES == nil or GAME_TILES[sprite] ~= nil, "tuile inconnue du jeu : " .. sprite)
        return newObject(p, sq, sprite, name)
    end }
    env.sendClientCommand = function(player, module, cmd, args)
        check(p.kind ~= "server", "sendClientCommand sur le serveur (le jeu lève une erreur)")
        check(rawget(player, "__class") == Player, "sendClientCommand(joueur, module, commande, table) attendu")
        local msg = { from = p, user = player._user, module = module, cmd = cmd, args = netcopy(args) }
        if p.kind == "client" then table.insert(NET.toServer, msg) else table.insert(p.localQueue, msg) end
    end
    env.sendServerCommand = function(a, b, c, d)
        if p.kind ~= "server" then return end -- ne fait rien en solo
        local target, module, cmd, args = nil, a, b, c
        if type(a) == "table" then target, module, cmd, args = a, b, c, d end
        for _, cl in ipairs(CLIENTS) do
            if target == nil or cl.user == target._user then
                table.insert(cl.inbox, { kind = "command", module = module, cmd = cmd, args = netcopy(args) })
            end
        end
    end
    env.getSpecificPlayer = function(i)
        check(p.kind ~= "server", "getSpecificPlayer sur le serveur")
        return p.players[i + 1]
    end
    if p.kind ~= "server" then
        env.isAdmin = function() return p.kind == "client" and p.admin end
        env.ISContextMenu = { getNew = function(_, parent) return newMenu() end }
    end
    -- classes vanilla enveloppées par le mod (protection contre la masse)
    env.ISDestroyStuffAction = { isValid = function(self) return true end, complete = function(self) return true end }
    if p.kind ~= "server" then env.ISDestroyCursor = { canDestroy = function(self, object) return true end } end
    env.require = function(name)
        for _, f in ipairs(FILE_ORDER) do
            if f.name == name then
                if p.kind == "server" and f.dir == "client" then error("require d'un fichier de client/ sur le serveur : " .. name, 2) end
                p:loadFile(f.rel)
                return
            end
        end
        error("require introuvable : " .. tostring(name), 2)
    end
    self.env = env
    return env
end

function Process:loadFile(rel)
    if self.loaded[rel] then return end
    self.loaded[rel] = true
    local src = modFile(rel)
    check(src ~= nil, "fichier absent : " .. rel)
    local chunk, err = load(src, "@" .. rel, "t", self.env)
    if not chunk then error("syntaxe : " .. tostring(err)) end
    chunk()
end

function Process:boot()
    self:makeEnv()
    local dirs = (self.kind == "server") and { "shared", "server" } or { "shared", "client", "server" }
    for _, dir in ipairs(dirs) do
        for _, f in ipairs(FILE_ORDER) do
            if f.dir == dir then self:loadFile(f.rel) end
        end
    end
    if self.kind ~= "server" then self:fire("OnGameStart") end
    return self
end

local function applyToClient(cl, m)
    local sq = m.x and cl.squares[key(m.x, m.y, m.z or 0)]
    if m.kind == "addObject" then
        if not sq then return end
        local o = newObject(cl, sq, m.sprite, m.name)
        o._id = m.id; o._smn = m.smn; o._md = m.md
        table.insert(sq._objects, o); sq._objectsSet[o] = true
    elseif m.kind == "removeObject" then
        if not sq then return end
        for i, o in ipairs(sq._objects) do
            if o._id == m.id then table.remove(sq._objects, i); sq._objectsSet[o] = nil; break end
        end
    elseif m.kind == "command" then
        cl:fire("OnServerCommand", m.module, m.cmd, deepcopy(m.args))
    end
end

-- Un passage réseau : commandes vers le serveur (ou, en solo, vers le même processus), puis envois aux joueurs.
local function pump(server)
    local q = NET.toServer
    NET.toServer = {}
    for _, m in ipairs(q) do
        local pl = nil
        for _, x in ipairs(server.players) do if x._user == m.user then pl = x end end
        if pl then server:fire("OnClientCommand", m.module, m.cmd, pl, deepcopy(m.args)) end
    end
    for _, cl in ipairs(CLIENTS) do
        local inbox = cl.inbox
        cl.inbox = {}
        for _, m in ipairs(inbox) do applyToClient(cl, m) end
    end
end

local function pumpSolo(solo)
    local q = solo.localQueue
    solo.localQueue = {}
    for _, m in ipairs(q) do solo:fire("OnClientCommand", m.module, m.cmd, solo.players[1], deepcopy(m.args)) end
end

-- Objets de soucoupe d'un processus : { [clé de case] = { objets } }.
local function saucerObjects(proc)
    local out, n = {}, 0
    for k, sq in pairs(proc.squares) do
        for _, o in ipairs(sq._objects) do
            if o._md.KV_saucer ~= nil then
                out[k] = out[k] or {}
                table.insert(out[k], o)
                n = n + 1
            end
        end
    end
    return out, n
end

local function clickMenu(proc, playerNum, sq, label)
    local menu = newMenu()
    local worldobjects = sq and { sq._objects[1] } or {}
    proc:fire("OnFillWorldObjectContextMenu", playerNum, menu, worldobjects, false)
    local found = nil
    -- menu de debug commun du mod (KV_DebugMenu.lua, intégration 0.1.0) : [KV debug] > Saucer > options
    for _, o in ipairs(menu._options) do
        if o.name == "[KV debug]" and o.subMenu then
            for _, so in ipairs(o.subMenu._options) do
                if so.name == "Saucer" and so.subMenu then
                    for _, it in ipairs(so.subMenu._options) do if it.name == label then found = it end end
                end
            end
        end
    end
    if found then found.onSelect(found.target, table.unpack(found.params)) end
    return found ~= nil, menu
end

---------------------------------------------------------------------------------------------------
-- Cas
local CASES = {}
local n = 0
local function case(name, f) table.insert(CASES, { name = name, f = f }) end
local function ok() n = n + 1 end

local MODELS, SPRITES, DATA, PDATA = nil, nil, nil, nil
local function fixtures()
    MODELS, SPRITES = parseScripts()
    DATA = loadData()
    check(DATA ~= nil and DATA.groups ~= nil and DATA.pair ~= nil, "KnoxVisitor.SaucerData incomplet")
    PDATA = loadPropsData()
    check(PDATA ~= nil, "KnoxVisitor.PropsData absent")
end

case("scripts : blocs model et spriteModel du mod, lisibles par le jeu", function()
    fixtures()
    local nm = 0
    for full, m in pairs(MODELS) do
        nm = nm + 1
        local kv = m.kv
        local want = expectOf(m)
        check(kv.mesh == want.mesh, full .. " : mesh attendu " .. want.mesh)
        check(modFile("models_X/" .. kv.mesh .. ".x") ~= nil, full .. " : fichier absent models_X/" .. kv.mesh .. ".x")
        check(kv.texture == want.tex, full .. " : texture " .. want.tex .. " attendue")
        local png = readFile(MEDIA .. "/textures/" .. kv.texture .. ".png")
        check(png ~= nil, full .. " : texture absente " .. kv.texture)
        if kv.texture:find("^KnoxVisitor/Saucer/") then
            -- 0.7.0 : le jeu réduit à 256 px les textures des objets du monde (option maxTextureSize, 1 par défaut)
            local w, h = string.unpack(">I4I4", png, 17)
            check(png:sub(2, 4) == "PNG" and w == h and w <= 256 and (w & (w - 1)) == 0,
                full .. " : texture de morceau carrée, puissance de 2, au plus 256 px attendue (" .. w .. " x " .. h .. ")")
        end
        check(kv.static == "true", full .. " : static = true attendu")
        check(kv.undoCoreScale == "true", full .. " : undoCoreScale = true attendu (sinon 1,5 fois trop grand)")
        check(kv.scale == nil, full .. " : pas de scale (ModelScript.scale x 2/3 avec undoCoreScale)")
        for r, _ in pairs(EXPECT_ROTATE_Y) do
            check(SPRITES[full .. "_r" .. r] ~= nil, full .. " : spriteModel _r" .. r .. " absent")
        end
    end
    check(readFile(MEDIA .. "/textures/KnoxVisitor/Saucer.png") == nil,
        "textures/KnoxVisitor/Saucer.png : la grande texture d'avant la 0.7.0 ne doit plus être dans le mod")
    local ns = 0
    for full, s in pairs(SPRITES) do
        ns = ns + 1
        local kv = s.kv
        local model, rot = s.name:match("^(.+)_r(%d+)$")
        check(model ~= nil and EXPECT_ROTATE_Y[tonumber(rot)] ~= nil, full .. " : nom <morceau>_r<0|90|180|270> attendu")
        -- SpriteModels.fromScriptManager relie un bloc « <jeu>_<entier> » à la tuile <jeu>_<entier>
        check(math.tointeger(tonumber(s.name:match("_([^_]*)$"))) == nil, full .. " : nom qui finit par _<entier>")
        check(kv.modelScript == "KnoxVisitor." .. model, full .. " : modelScript KnoxVisitor." .. model .. " attendu")
        check(MODELS[kv.modelScript] ~= nil, full .. " : modelScript inconnu " .. tostring(kv.modelScript))
        local t, r, sc = vec3(kv.translate), vec3(kv.rotate), tonumber(kv.scale)
        check(t ~= nil, full .. " : translate illisible (trois nombres séparés par UN espace) : " .. tostring(kv.translate))
        check(r ~= nil, full .. " : rotate illisible : " .. tostring(kv.rotate))
        check(sc ~= nil, full .. " : scale absent (SpriteModel.Load le lit toujours)")
        check(t[1] == 0 and t[2] == 0 and t[3] == 0, full .. " : translate 0 0 0 attendu (morceau centré sur sa case)")
        check(r[1] == 0 and r[3] == 0 and r[2] == EXPECT_ROTATE_Y[tonumber(rot)],
            full .. " : rotate 0 " .. EXPECT_ROTATE_Y[tonumber(rot)] .. " 0 attendu")
        check(sc == 1, full .. " : scale 1 attendu")
    end
    check(ns == 4 * nm, "4 spriteModel par morceau attendus")
    ok()
end)

case("noms : les morceaux posés par les versions d'avant gardent leur modèle et leur case centre (0.7.0)", function()
    -- le nom du spriteModel est sauvé avec chaque objet du monde (IsoObject.save) : un nom disparu donnerait la tuile 2D,
    -- une case centre déplacée le morceau d'une autre case (en 0.7.0, les piquets de la version C élargissaient A)
    fixtures()
    local src = readFile("dev/soucoupe/morceaux_poses.txt")
    check(src ~= nil, "dev/soucoupe/morceaux_poses.txt absent")
    local nb = 0
    for line in src:gmatch("[^\n]+") do
        if not line:find("^#") then
            nb = nb + 1
            check(MODELS["KnoxVisitor." .. line] ~= nil, "morceau d'une version d'avant sans bloc model : " .. line)
        end
    end
    check(nb == 70, "70 noms attendus dans morceaux_poses.txt (" .. nb .. ")")
    local want = { A = { -2, 2 }, B = { 1, -3 }, D = { -3, -2 } }
    for g, w in pairs(want) do
        local p = DATA.pair[g]
        check(p ~= nil and p.dx == w[1] and p.dy == w[2], "pair." .. g .. " : case centre déplacée")
    end
    ok()
end)

case("données : chaque case a son morceau, noms et groupes cohérents", function()
    fixtures()
    local seen = {}
    local total = 0
    for _, g in ipairs(GROUPS) do
        local list = DATA.groups[g]
        check(type(list) == "table" and #list > 0, "groupe " .. g .. " vide")
        local cells = {}
        for _, p in ipairs(list) do
            local full = "KnoxVisitor." .. p.model
            check(MODELS[full] ~= nil, "morceau sans bloc model : " .. p.model)
            check(MODELS[full].group == g, p.model .. " : déclaré dans le script d'un autre groupe")
            check(p.model == "Saucer" .. g .. "_" .. tagOf(p.dx, p.dy), p.model .. " : nom différent de sa case")
            local c = p.dx .. "," .. p.dy
            check(not cells[c], "groupe " .. g .. " : deux morceaux sur la case " .. c)
            cells[c] = true
            check(type(p.solid) == "boolean", p.model .. " : solid booléen attendu")
            check(g ~= "D" or p.solid == false, p.model .. " : un débris au sol ne bloque pas")
            seen[full] = true
            total = total + 1
        end
        check(cells["0,0"] ~= nil, "groupe " .. g .. " : pas de morceau sur sa case centre")
        check(DATA.pair[g] ~= nil, "pair." .. g .. " absent")
    end
    for name, d in pairs(PDATA) do
        check(PROP_SPECS[name] ~= nil, "prop inconnu du banc : " .. name)
        for _, p in ipairs(d.pieces) do seen["KnoxVisitor." .. p.model] = true end
    end
    for full in pairs(MODELS) do check(seen[full], "bloc model sans case dans les données : " .. full) end
    check(total >= 40 and total <= 120, "nombre de morceaux inattendu : " .. total)
    -- les moitiés bloquent là où la coque se tient
    local solidA, solidB = 0, 0
    for _, p in ipairs(DATA.groups.A) do if p.solid then solidA = solidA + 1 end end
    for _, p in ipairs(DATA.groups.B) do if p.solid then solidB = solidB + 1 end end
    check(solidA >= 10 and solidB >= 10, "trop peu de cases bloquantes")
    ok()
end)

case("modèles .x : chaque morceau tient dans sa case, faces dans le bon sens", function()
    fixtures()
    local tris, ptris = 0, 0
    for full, m in pairs(MODELS) do
        local want = expectOf(m)
        local x = parseX("models_X/" .. m.kv.mesh .. ".x")
        check(x ~= nil, full .. " : .x illisible")
        check(x.tex == want.xtex, full .. " : texture du .x : " .. want.xtex .. " attendue")
        check(#x.V > 0 and #x.F > 0, full .. " : maillage vide")
        check(#x.N == #x.V and #x.UV == #x.V, full .. " : normales ou uv incomplètes")
        local e = 1e-5
        for _, v in ipairs(x.V) do
            check(v[1] >= -0.5 - e and v[1] <= 0.5 + e and v[3] >= -0.5 - e and v[3] <= 0.5 + e,
                full .. " : sommet hors de la case (" .. v[1] .. ", " .. v[3] .. ")")
            check(v[2] >= -e and v[2] <= want.hmax, full .. " : hauteur hors de 0 .. " .. want.hmax .. " m : " .. v[2])
        end
        for _, uv in ipairs(x.UV) do check(uv[1] >= 0 and uv[1] <= 1 and uv[2] >= 0 and uv[2] <= 1, full .. " : uv hors de 0..1") end
        local good, counted = 0, 0
        for _, f in ipairs(x.F) do
            for _, i in ipairs(f) do check(i >= 1 and i <= #x.V, full .. " : indice de sommet hors limites") end
            local a, b, c = x.V[f[1]], x.V[f[2]], x.V[f[3]]
            local u = { b[1] - a[1], b[2] - a[2], b[3] - a[3] }
            local w = { c[1] - a[1], c[2] - a[2], c[3] - a[3] }
            local gn = { u[2] * w[3] - u[3] * w[2], u[3] * w[1] - u[1] * w[3], u[1] * w[2] - u[2] * w[1] }
            local len = math.sqrt(gn[1] ^ 2 + gn[2] ^ 2 + gn[3] ^ 2)
            if len > 1e-5 then
                local s = { 0, 0, 0 }
                for _, i in ipairs(f) do for k = 1, 3 do s[k] = s[k] + x.N[i][k] end end
                counted = counted + 1
                if gn[1] * s[1] + gn[2] * s[2] + gn[3] * s[3] > 0 then good = good + 1 end
            end
        end
        -- repère .x du jeu : ordre des sommets qui donne la normale extérieure (comme les .x vanilla)
        check(counted == 0 or good >= 0.9 * counted, full .. " : faces à l'envers (" .. good .. "/" .. counted .. ")")
        if m.group then tris = tris + #x.F else ptris = ptris + #x.F end
    end
    -- Style C « Sous la bâche » (choix du joueur, 01/12/2026) : la bâche ajoute ~1 100 triangles (8 385 au total après découpe).
    check(tris >= 3000 and tris <= 10000, "soucoupe : nombre total de triangles inattendu : " .. tris)
    check(ptris >= 3000 and ptris <= 9000, "props : nombre total de triangles inattendu : " .. ptris)
    ok()
end)

case("tuiles vanilla : bloquante et libre, sans action qui enlèverait un morceau", function()
    if GAME_TILES == nil then ok(); return end -- jeu non installé : rien à relire
    local solid = GAME_TILES["boulders_0"]
    local free = GAME_TILES["street_decoration_01_48"]
    check(solid ~= nil and free ~= nil, "tuiles boulders_0 ou street_decoration_01_48 absentes du jeu")
    check(solid.solidtrans ~= nil or solid.solid ~= nil, "boulders_0 ne bloque pas le passage")
    for _, k in ipairs({ "IsMoveAble", "container", "CustomName", "IsSurfaceOffset", "CanBreak", "canBeRemoved",
                         "solidfloor", "vegitation", "PickUpTool", "CustomItem" }) do
        check(solid[k] == nil, "boulders_0 a la propriété " .. k)
    end
    for k in pairs(free) do
        check(k == "MaterialType", "street_decoration_01_48 a la propriété " .. k .. " (seulement MaterialType attendu)")
    end
    ok()
end)

-- Monde solo prêt : un joueur en mode debug (ou non) au milieu de cases chargées.
local function solo(opts)
    opts = opts or {}
    CLIENTS = {}
    NET.toServer = {}
    local p = newProcess("solo", "solo", { debug = opts.debug })
    p:loadArea(100, 100, 30)
    p:boot()
    p.players = { newPlayer(p, "joueur", 100, 100) }
    return p
end

case("empreinte : rotation des cases, quatre quarts de tour reviennent au départ", function()
    fixtures()
    local p = solo()
    local S = p.env.KnoxVisitor.Saucer
    check(S ~= nil and type(S.place) == "function" and type(S.footprint) == "function", "KnoxVisitor.Saucer.place/footprint absents")
    for _, g in ipairs(GROUPS) do
        local base = S.footprint(g, 0)
        check(#base == #DATA.groups[g], g .. " : empreinte incomplète")
        for i, c in ipairs(base) do
            check(c[1] == DATA.groups[g][i].dx and c[2] == DATA.groups[g][i].dy, g .. " : empreinte 0 différente des données")
            check(c.dx == c[1] and c.dy == c[2] and c.solid == DATA.groups[g][i].solid, g .. " : champs dx, dy, solid")
        end
        local r90, r180, r270 = S.footprint(g, 90), S.footprint(g, 180), S.footprint(g, 270)
        for i, c in ipairs(base) do
            -- sens des aiguilles vu de dessus (y vers le sud) : le nord (0, -1) va à l'est (1, 0)
            check(r90[i][1] == -c[2] and r90[i][2] == c[1], g .. " : rotation 90 fausse")
            check(r180[i][1] == -c[1] and r180[i][2] == -c[2], g .. " : rotation 180 fausse")
            check(r270[i][1] == c[2] and r270[i][2] == -c[1], g .. " : rotation 270 fausse")
        end
        local m90 = S.footprint(g, -270)
        for i in ipairs(base) do check(m90[i][1] == r90[i][1] and m90[i][2] == r90[i][2], g .. " : -270 = 90 attendu") end
    end
    check(#S.footprint("C", 0) == 0, "groupe inconnu : empreinte vide attendue")
    check(#S.footprint("A", 45) == 0, "rotation 45 : empreinte vide attendue")
    local nx, ny = S.rotate(0, -1, 90)
    check(nx == 1 and ny == 0, "rotate(0, -1, 90) : le nord doit aller à l'est")
    ok()
end)

-- Rotation attendue (indépendante du mod) : sens des aiguilles vu de dessus, x vers l'est, y vers le sud.
local function brot(dx, dy, r)
    if r == 90 then return -dy, dx elseif r == 180 then return -dx, -dy elseif r == 270 then return dy, -dx end
    return dx, dy
end

-- Vérifie les objets d'un groupe posé en (x, y) avec la rotation rot ; renvoie le nombre trouvé.
local function checkPlaced(proc, g, x, y, rot, label)
    local objs = saucerObjects(proc)
    local found = 0
    for _, p in ipairs(DATA.groups[g]) do
        local dx, dy = brot(p.dx, p.dy, rot)
        local list = objs[key(x + dx, y + dy, 0)] or {}
        local mine = {}
        for _, o in ipairs(list) do if o._md.KV_saucer == g then mine[#mine + 1] = o end end
        check(#mine == 1, label .. " : " .. #mine .. " morceau(x) " .. g .. " sur la case " .. (x + dx) .. "," .. (y + dy))
        local o = mine[1]
        local want = "KnoxVisitor." .. p.model .. "_r" .. rot
        check(o._smn == want, label .. " : modèle " .. tostring(o._smn) .. " au lieu de " .. want)
        check(SPRITES[o._smn] ~= nil, label .. " : spriteModel inconnu des scripts : " .. tostring(o._smn))
        local rr = vec3(SPRITES[o._smn].kv.rotate)
        check(rr[2] == EXPECT_ROTATE_Y[rot], label .. " : rotation du spriteModel")
        check(o._md.KV_site == true, label .. " : marque KV_site absente")
        local spr = o._sprite._name
        check(spr == (p.solid and "boulders_0" or "street_decoration_01_48"), label .. " : tuile " .. spr .. " pour " .. p.model)
        check(o._name == "KnoxVisitorSaucer", label .. " : nom d'objet")
        found = found + 1
    end
    return found
end

case("solo : pose d'une moitié dans les quatre rotations, reposer ne double rien", function()
    fixtures()
    for _, rot in ipairs(ROTS) do
        for _, g in ipairs({ "A", "B" }) do
            local p = solo()
            local S = p.env.KnoxVisitor.Saucer
            local cnt = S.place(g, 100, 100, 0, rot)
            check(cnt == #DATA.groups[g], g .. " rot " .. rot .. " : " .. cnt .. " objets posés au lieu de " .. #DATA.groups[g])
            check(checkPlaced(p, g, 100, 100, rot, g .. " rot " .. rot) == cnt, "objets manquants")
            local _, total = saucerObjects(p)
            check(total == cnt, g .. " rot " .. rot .. " : objets en trop")
            local again = S.place(g, 100, 100, 0, rot)
            local _, total2 = saucerObjects(p)
            check(again == cnt and total2 == cnt, g .. " rot " .. rot .. " : reposer double les morceaux")
            check(p.transmitted == nil, "solo : transmitCompleteItemToClients ne fait rien")
        end
    end
    local p = solo()
    local S = p.env.KnoxVisitor.Saucer
    check(S.place("A", 100, 100, 0, 45) == 0 and S.place("Z", 100, 100, 0, 0) == 0, "rotation ou groupe invalides : rien")
    local _, total = saucerObjects(p)
    check(total == 0, "rotation ou groupe invalides : objets posés")
    -- cases non chargées : comptées comme non posées, pas d'erreur
    local far = S.place("A", 1000, 1000, 0, 0)
    check(far == 0, "cases non chargées : 0 attendu")
    ok()
end)

case("solo : pose case par case (placeOne), comme une construction au fil du chargement", function()
    fixtures()
    for _, rot in ipairs(ROTS) do
        local p = solo()
        local S = p.env.KnoxVisitor.Saucer
        check(type(S.placeOne) == "function", "KnoxVisitor.Saucer.placeOne absent")
        local total = 0
        for sy = 90, 110 do
            for sx = 90, 110 do total = total + S.placeOne("B", 100, 100, 0, rot, sx, sy) end
        end
        check(total == #DATA.groups.B, "placeOne rot " .. rot .. " : " .. total .. " au lieu de " .. #DATA.groups.B)
        checkPlaced(p, "B", 100, 100, rot, "placeOne B rot " .. rot)
        for sy = 90, 110 do for sx = 90, 110 do S.placeOne("B", 100, 100, 0, rot, sx, sy) end end
        local _, again = saucerObjects(p)
        check(again == #DATA.groups.B, "placeOne : reposer double les morceaux")
        check(S.placeOne("B", 100, 100, 0, 45, 100, 100) == 0 and S.placeOne("Q", 100, 100, 0, 0, 100, 100) == 0,
            "placeOne : rotation ou groupe invalides")
    end
    ok()
end)

case("solo : scène entière (placePair), moitiés voisines, puis nettoyage limité aux morceaux", function()
    fixtures()
    for _, rot in ipairs(ROTS) do
        local p = solo()
        local S = p.env.KnoxVisitor.Saucer
        -- un objet du joueur sur une case de la scène : il doit rester
        local sq = p.squares[key(100, 100, 0)]
        local mine = newObject(p, sq, "boulders_8", "player")
        mine._md.owner = "joueur"   -- objet du joueur avec ses propres données
        table.insert(sq._objects, mine); sq._objectsSet[mine] = true
        local total = S.placePair(100, 100, 0, rot)
        local want = #DATA.groups.A + #DATA.groups.B + #DATA.groups.D
        check(total == want, "placePair rot " .. rot .. " : " .. total .. " au lieu de " .. want)
        for _, g in ipairs(GROUPS) do
            local ox, oy = brot(DATA.pair[g].dx, DATA.pair[g].dy, rot)
            checkPlaced(p, g, 100 + ox, 100 + oy, rot, "placePair " .. g .. " rot " .. rot)
        end
        local removed = S.clear(100, 100, 0, 16)
        check(removed == want, "clear : " .. removed .. " enlevés au lieu de " .. want)
        local _, left = saucerObjects(p)
        check(left == 0, "clear : morceaux restants")
        check(sq._objectsSet[mine] and sq:getFloor() ~= nil, "clear a enlevé un objet qui n'est pas de la soucoupe")
    end
    ok()
end)

case("solo : menu de debug seulement en mode -debug ; la commande passe par OnClientCommand", function()
    fixtures()
    local p = solo({ debug = false })
    local shown = clickMenu(p, 0, p.squares[key(104, 103, 0)], "Place saucer here, rotation 90")
    check(not shown, "menu de debug visible sans -debug")
    -- même forcée, la commande est refusée hors debug
    p.env.sendClientCommand(p.players[1], "KnoxVisitor", "saucerDebug", { action = "place", x = 104, y = 103, rot = 90 })
    pumpSolo(p)
    local _, n0 = saucerObjects(p)
    check(n0 == 0, "commande de debug acceptée sans -debug")
    local q = solo({ debug = true })
    shown = clickMenu(q, 0, q.squares[key(104, 103, 0)], "Place saucer here, rotation 90")
    check(shown, "menu de debug absent en -debug")
    local _, before = saucerObjects(q)
    check(before == 0, "rien ne doit être posé avant le passage du serveur solo")
    pumpSolo(q)
    local _, n1 = saucerObjects(q)
    local want = #DATA.groups.A + #DATA.groups.B + #DATA.groups.D
    check(n1 == want, "debug solo : " .. n1 .. " morceaux au lieu de " .. want)
    local S = q.env.KnoxVisitor.Saucer
    local ox, oy = brot(DATA.pair.A.dx, DATA.pair.A.dy, 90)
    checkPlaced(q, "A", 104 + ox, 103 + oy, 90, "debug solo A")
    check(#q.players[1]._said == 1, "debug solo : le personnage doit dire le résultat")
    -- reposer au même endroit remplace la scène
    clickMenu(q, 0, q.squares[key(104, 103, 0)], "Place saucer here, rotation 0")
    pumpSolo(q)
    local _, n2 = saucerObjects(q)
    check(n2 == want, "debug solo : reposer double la scène")
    clickMenu(q, 0, q.squares[key(104, 103, 0)], "Remove saucer pieces near here")
    pumpSolo(q)
    local _, n3 = saucerObjects(q)
    check(n3 == 0, "debug solo : nettoyage incomplet")
    -- une seule moitié
    clickMenu(q, 0, q.squares[key(98, 97, 0)], "Place half B only here")
    pumpSolo(q)
    local _, n4 = saucerObjects(q)
    check(n4 == #DATA.groups.B, "debug solo : moitié B seule")
    checkPlaced(q, "B", 98, 97, 0, "debug solo B")
    ok()
end)

-- Multijoueur : un serveur, un administrateur et un joueur.
local function mp(opts)
    opts = opts or {}
    CLIENTS = {}
    NET.toServer = {}
    local server = newProcess("server", "serveur", { debug = opts.serverDebug })
    server:loadArea(100, 100, 60)
    server:boot()
    local admin = newProcess("client", "admin", { admin = true })
    admin.user = "admin"
    local guest = newProcess("client", "joueur", {})
    guest.user = "joueur"
    for _, cl in ipairs({ admin, guest }) do
        cl:loadArea(100, 100, 60)
        cl:boot()
        cl.players = { newPlayer(cl, cl.user, 100, 100) }
        table.insert(CLIENTS, cl)
    end
    server.players = {
        newPlayer(server, "admin", 100, 100, { caps = { UseBrushToolManager = true } }),
        newPlayer(server, "joueur", 100, 100),
    }
    return server, admin, guest
end

case("multijoueur : le serveur pose et envoie, les joueurs reçoivent le modèle et la marque", function()
    fixtures()
    local server, admin, guest = mp()
    check(admin.env.KnoxVisitor.Saucer == nil, "server/ doit s'arrêter chez les joueurs (KnoxVisitor.Saucer défini)")
    check(admin.env.KnoxVisitor.Props == nil and admin.env.KnoxVisitor.PropEngine == nil,
        "server/ doit s'arrêter chez les joueurs (KnoxVisitor.Props défini)")
    local S = server.env.KnoxVisitor.Saucer
    local total = S.placePair(100, 100, 0, 180)
    local want = #DATA.groups.A + #DATA.groups.B + #DATA.groups.D
    check(total == want and server.transmitted == want, "serveur : chaque objet posé doit être envoyé")
    pump(server)
    for _, cl in ipairs({ admin, guest }) do
        local objs, nObj = saucerObjects(cl)
        check(nObj == want, cl.name .. " : " .. nObj .. " morceaux reçus au lieu de " .. want)
        for _, g in ipairs(GROUPS) do
            local ox, oy = brot(DATA.pair[g].dx, DATA.pair[g].dy, 180)
            checkPlaced(cl, g, 100 + ox, 100 + oy, 180, cl.name .. " " .. g)
        end
    end
    S.clear(100, 100, 0, 16)
    pump(server)
    local _, left = saucerObjects(guest)
    check(left == 0, "joueur : morceaux enlevés par le serveur encore là")
    ok()
end)

case("multijoueur : commande de debug vérifiée par le serveur (droits, distance, rotation)", function()
    fixtures()
    local want = 0
    local server, admin, guest = mp()
    want = #DATA.groups.A + #DATA.groups.B + #DATA.groups.D
    -- le joueur ordinaire n'a pas le menu ; une demande forgée est refusée
    local shown = clickMenu(guest, 0, guest.squares[key(105, 105, 0)], "Place saucer here, rotation 0")
    check(not shown, "menu de debug visible pour un joueur ordinaire")
    guest.env.sendClientCommand(guest.players[1], "KnoxVisitor", "saucerDebug", { action = "place", x = 105, y = 105, rot = 0 })
    pump(server)
    local _, n0 = saucerObjects(server)
    check(n0 == 0, "demande de debug d'un joueur ordinaire acceptée")
    -- l'administrateur : menu, pose par le serveur, réponse
    shown = clickMenu(admin, 0, admin.squares[key(105, 105, 0)], "Place saucer here, rotation 270")
    check(shown, "menu de debug absent pour l'administrateur")
    local _, nc = saucerObjects(admin)
    check(nc == 0, "le joueur ne doit rien poser lui-même")
    pump(server)
    local _, n1 = saucerObjects(server)
    check(n1 == want, "debug administrateur : " .. n1 .. " morceaux au lieu de " .. want)
    local _, n2 = saucerObjects(guest)
    check(n2 == want, "debug administrateur : les autres joueurs doivent voir la soucoupe")
    check(#admin.players[1]._said == 1, "debug multijoueur : réponse du serveur non dite")
    check(#guest.players[1]._said == 0, "debug multijoueur : réponse envoyée à tout le monde")
    -- trop loin, mauvaise rotation, action inconnue : refusés
    server.env.KnoxVisitor.Saucer.clear(105, 105, 0, 20)
    pump(server)
    for _, args in ipairs({ { action = "place", x = 100 + 45, y = 100, rot = 0 }, { action = "place", x = 101, y = 101, rot = 45 },
                            { action = "explode", x = 101, y = 101, rot = 0 }, { action = "half", half = "D", x = 101, y = 101 } }) do
        admin.env.sendClientCommand(admin.players[1], "KnoxVisitor", "saucerDebug", args)
        pump(server)
        local _, k = saucerObjects(server)
        check(k == 0, "demande de debug invalide acceptée (" .. tostring(args.action) .. ", rot " .. tostring(args.rot) .. ")")
    end
    -- revue M-5 : serveur lancé en -debug : un joueur ordinaire (client modifié) est refusé quand même ; l'administrateur
    -- garde son droit
    local s2, a2, g2 = mp({ serverDebug = true })
    g2.env.sendClientCommand(g2.players[1], "KnoxVisitor", "saucerDebug", { action = "half", half = "A", x = 102, y = 99 })
    pump(s2)
    local _, n3 = saucerObjects(s2)
    check(n3 == 0, "serveur -debug : la demande d'un joueur ordinaire est acceptée")
    a2.env.sendClientCommand(a2.players[1], "KnoxVisitor", "saucerDebug", { action = "half", half = "A", x = 102, y = 99 })
    pump(s2)
    local _, n4 = saucerObjects(s2)
    check(n4 == #DATA.groups.A, "serveur -debug : moitié A attendue pour l'administrateur")
    ok()
end)

case("la masse ne casse pas un morceau (curseur du joueur et action du serveur)", function()
    fixtures()
    local p = solo()
    local S = p.env.KnoxVisitor.Saucer
    S.place("A", 100, 100, 0, 0)
    local objs = saucerObjects(p)
    local piece = nil
    for _, l in pairs(objs) do piece = l[1] end
    local sq = p.squares[key(90, 90, 0)]
    local other = newObject(p, sq, "boulders_8", "x")
    check(p.env.ISDestroyCursor.canDestroy({}, piece) == false, "curseur de la masse : morceau proposé")
    check(p.env.ISDestroyCursor.canDestroy({}, other) == true, "curseur de la masse : objet ordinaire refusé")
    check(p.env.ISDestroyStuffAction.isValid({ item = piece }) == false, "action de la masse : morceau accepté")
    check(p.env.ISDestroyStuffAction.isValid({ item = other }) == true, "action de la masse : objet ordinaire refusé")
    local server = mp()
    check(server.env.ISDestroyStuffAction.isValid({ item = piece }) == false, "serveur : action de la masse sur un morceau")
    -- 0.5.1 (audit multijoueur M-3) : le serveur n'appelle que complete()
    check(server.env.ISDestroyStuffAction.complete({ item = piece }) == false, "serveur : complete() de la masse sur un morceau")
    ok()
end)

-- Objets de props d'un processus : { [clé de case] = { objets } }.
local function propObjects(proc, name)
    local out, n = {}, 0
    for k, sq in pairs(proc.squares) do
        for _, o in ipairs(sq._objects) do
            if o._md.KV_prop ~= nil and (name == nil or o._md.KV_prop == name) then
                out[k] = out[k] or {}
                table.insert(out[k], o)
                n = n + 1
            end
        end
    end
    return out, n
end

local HEAD_CYCLE = { N = "E", E = "S", S = "W", W = "N" }   -- un quart de tour dans le sens des aiguilles
local function headingAfter(h, rot)
    for _ = 1, rot / 90 do h = HEAD_CYCLE[h] end
    return h
end

-- Vérifie les objets d'un prop posé en (x, y) avec la rotation rot.
local function checkPropPlaced(proc, name, x, y, rot, label)
    local d = PDATA[name]
    local objs = propObjects(proc, name)
    local want, total = {}, 0
    for _, p in ipairs(d.pieces) do
        local dx, dy = brot(p.dx, p.dy, rot)
        local k = key(x + dx, y + dy, 0)
        want[k] = (want[k] or 0) + 1
        local found = nil
        for _, o in ipairs(objs[k] or {}) do
            if o._smn == "KnoxVisitor." .. p.model .. "_r" .. rot then found = o end
        end
        check(found ~= nil, label .. " : morceau " .. p.model .. " absent de la case " .. (x + dx) .. "," .. (y + dy))
        check(SPRITES[found._smn] ~= nil, label .. " : spriteModel inconnu des scripts : " .. found._smn)
        check(found._md.KV_site == true, label .. " : marque KV_site absente")
        check(found._sprite._name == (p.solid and "boulders_0" or "street_decoration_01_48"), label .. " : tuile de " .. p.model)
        check(found._name == "KnoxVisitorProp", label .. " : nom d'objet")
        total = total + 1
    end
    for k, l in pairs(objs) do
        check(#l == (want[k] or 0), label .. " : " .. #l .. " objets sur la case " .. k .. " au lieu de " .. tostring(want[k] or 0))
    end
    return total
end

case("props : données du camion remorque (cases, collision, pare-chocs, sens de marche)", function()
    fixtures()
    for name, spec in pairs(PROP_SPECS) do
        local d = PDATA[name]
        check(d ~= nil and type(d.pieces) == "table" and #d.pieces > 0, name .. " : données absentes")
        check(d.heading == spec.heading, name .. " : sens de marche " .. tostring(d.heading))
        local perTile, solidTiles, seenModel = {}, 0, {}
        local center, frontOk = false, false
        for _, p in ipairs(d.pieces) do
            local full = "KnoxVisitor." .. p.model
            check(MODELS[full] ~= nil and MODELS[full].prop == name, name .. " : morceau sans bloc model : " .. p.model)
            local prefix = p.model:match("^(.-)_[EW]%d+[NS]%d+$")
            check(prefix ~= nil and spec.parts[prefix] ~= nil and p.model == prefix .. "_" .. tagOf(p.dx, p.dy),
                name .. " : nom différent de sa case : " .. p.model)
            check(not seenModel[p.model], name .. " : morceau en double : " .. p.model)
            seenModel[p.model] = true
            local k = p.dx .. "," .. p.dy
            perTile[k] = perTile[k] or { n = 0, solid = 0 }
            perTile[k].n = perTile[k].n + 1
            if p.solid then perTile[k].solid = perTile[k].solid + 1; solidTiles = solidTiles + 1 end
            check(type(p.solid) == "boolean" and type(p.h) == "number" and p.h <= 4.0, name .. " : solid ou h de " .. p.model)
            if p.dx == 0 and p.dy == 0 then center = true end
            if d.front and p.dx == d.front.dx and p.dy == d.front.dy and prefix == "TruckV1" then frontOk = true end
        end
        for k, t in pairs(perTile) do
            check(t.solid <= 1, name .. " : deux tuiles bloquantes sur la case " .. k)
            check(t.n <= #(function() local l = {} for x in pairs(spec.parts) do l[#l + 1] = x end return l end)(),
                name .. " : trop de morceaux sur la case " .. k)
        end
        check(center, name .. " : pas de morceau sur la case centre")
        check(frontOk, name .. " : la case du pare-chocs avant n'a pas de morceau du camion")
        check(solidTiles >= 30, name .. " : trop peu de cases bloquantes (" .. solidTiles .. ")")
        -- le camion fait environ 17,5 x 3,9 m : 18 cases de long, 4 à 5 de large (rotation 0 : il regarde le sud)
        local minx, maxx, miny, maxy = 99, -99, 99, -99
        for _, p in ipairs(d.pieces) do
            minx = math.min(minx, p.dx); maxx = math.max(maxx, p.dx); miny = math.min(miny, p.dy); maxy = math.max(maxy, p.dy)
        end
        check(maxy - miny + 1 >= 17 and maxy - miny + 1 <= 19 and maxx - minx + 1 <= 6,
            name .. " : emprise inattendue " .. (maxx - minx + 1) .. " x " .. (maxy - miny + 1))
        check(d.front.dy == maxy, name .. " : le pare-chocs avant doit être au bout sud (rotation 0)")
    end
    ok()
end)

case("props : empreinte, sens de marche et pare-chocs dans les quatre rotations", function()
    fixtures()
    local p = solo()
    local P = p.env.KnoxVisitor.Props
    check(P ~= nil and type(P.place) == "function" and type(P.footprint) == "function" and type(P.placeOne) == "function",
        "KnoxVisitor.Props.place/footprint/placeOne absents")
    local names = P.names()
    check(#names == 1 and names[1] == "truckV1", "Props.names : { truckV1 } attendu")
    check(P.exists("truckV1") and not P.exists("truckV9") and not P.exists(nil), "Props.exists")
    local d = PDATA.truckV1
    for _, rot in ipairs(ROTS) do
        local fp = P.footprint("truckV1", rot)
        check(#fp == #d.pieces, "empreinte incomplète rot " .. rot)
        for i, c in ipairs(fp) do
            local wx, wy = brot(d.pieces[i].dx, d.pieces[i].dy, rot)
            check(c[1] == wx and c[2] == wy and c.dx == wx and c.dy == wy and c.solid == d.pieces[i].solid,
                "empreinte fausse rot " .. rot)
        end
        local h = P.heading("truckV1", rot)
        check(h == headingAfter("S", rot), "sens de marche rot " .. rot .. " : " .. tostring(h))
        check(P.rotFor("truckV1", h) == rot, "rotFor(" .. h .. ")")
        local fx, fy = P.frontOffset("truckV1", rot)
        local wx, wy = brot(d.front.dx, d.front.dy, rot)
        check(fx == wx and fy == wy, "pare-chocs rot " .. rot)
    end
    check(#P.footprint("truckV9", 0) == 0 and #P.footprint("truckV1", 45) == 0, "prop ou rotation invalides : empreinte vide")
    check(P.heading("truckV1", 45) == nil and P.rotFor("truckV1", "X") == nil, "sens de marche invalide")
    ok()
end)

case("props : pose du camion dans les quatre rotations, case par case, par le pare-chocs", function()
    fixtures()
    local d = PDATA.truckV1
    for _, rot in ipairs(ROTS) do
        local p = solo()
        local P = p.env.KnoxVisitor.Props
        local cnt = P.place("truckV1", 100, 100, 0, rot)
        check(cnt == #d.pieces, "rot " .. rot .. " : " .. cnt .. " objets au lieu de " .. #d.pieces)
        check(checkPropPlaced(p, "truckV1", 100, 100, rot, "camion rot " .. rot) == cnt, "objets manquants")
        local again = P.place("truckV1", 100, 100, 0, rot)
        local _, n2 = propObjects(p, "truckV1")
        check(again == cnt and n2 == cnt, "rot " .. rot .. " : reposer double les morceaux")
        -- case par case
        local q = solo()
        local Q = q.env.KnoxVisitor.Props
        local total = 0
        for sy = 85, 115 do for sx = 85, 115 do total = total + Q.placeOne("truckV1", 100, 100, 0, rot, sx, sy) end end
        check(total == #d.pieces, "placeOne rot " .. rot .. " : " .. total .. " au lieu de " .. #d.pieces)
        checkPropPlaced(q, "truckV1", 100, 100, rot, "placeOne rot " .. rot)
        for sy = 85, 115 do for sx = 85, 115 do Q.placeOne("truckV1", 100, 100, 0, rot, sx, sy) end end
        local _, n3 = propObjects(q, "truckV1")
        check(n3 == #d.pieces, "placeOne : reposer double les morceaux")
    end
    -- par le pare-chocs : l'avant sur la case demandée, dans le sens demandé
    for _, h in ipairs({ "N", "E", "S", "W" }) do
        local p = solo()
        local P = p.env.KnoxVisitor.Props
        local n, x, y, rot = P.placeFront("truckV1", 104, 98, 0, h)
        check(n == #d.pieces and P.heading("truckV1", rot) == h, "placeFront " .. h)
        checkPropPlaced(p, "truckV1", x, y, rot, "placeFront " .. h)
        local fx, fy = brot(d.front.dx, d.front.dy, rot)
        check(x + fx == 104 and y + fy == 98, "placeFront " .. h .. " : pare-chocs hors de la case demandée")
    end
    local p = solo()
    local P = p.env.KnoxVisitor.Props
    check(P.place("truckV9", 100, 100, 0, 0) == 0 and P.place("truckV1", 100, 100, 0, 30) == 0, "prop ou rotation invalides")
    check(P.placeFront("truckV1", 100, 100, 0, "Q") == 0, "placeFront : sens invalide")
    local _, n0 = propObjects(p)
    check(n0 == 0, "prop ou rotation invalides : objets posés")
    ok()
end)

case("cratère : moitié A et débris sans la moitié B ; soucoupe et camion ne s'effacent pas", function()
    fixtures()
    for _, rot in ipairs(ROTS) do
        local p = solo()
        local S = p.env.KnoxVisitor.Saucer
        check(type(S.placeCrater) == "function", "Saucer.placeCrater absent")
        local n = S.placeCrater(100, 100, 0, rot)
        check(n == #DATA.groups.A + #DATA.groups.D, "cratère rot " .. rot .. " : " .. n .. " objets")
        -- 0.2.0 : au cratère sans B, la moitié A garde la rotation 0 (coupe face à la caméra), sa place tourne
        check(S.groupRot("A", rot, { "A", "D" }) == 0 and S.groupRot("D", rot, { "A", "D" }) == rot
            and S.groupRot("A", rot) == rot and S.groupRot("A", rot, { "A", "B", "D" }) == rot,
            "groupRot : A fixe seulement sans B")
        for _, g in ipairs({ "A", "D" }) do
            local ox, oy = brot(DATA.pair[g].dx, DATA.pair[g].dy, rot)
            checkPlaced(p, g, 100 + ox, 100 + oy, g == "A" and 0 or rot, "cratère " .. g .. " rot " .. rot)
        end
        local objs, total = saucerObjects(p)
        check(total == n, "cratère : objets en trop")
        for _, l in pairs(objs) do for _, o in ipairs(l) do check(o._md.KV_saucer ~= "B", "cratère : la moitié B est posée") end end
        -- empreinte de la scène = cases des objets posés
        local fp = S.footprintPair(rot, { "A", "D" })
        check(#fp == n, "footprintPair : nombre de cases")
        for _, c in ipairs(fp) do
            local l = objs[key(100 + c[1], 100 + c[2], 0)]
            check(l ~= nil, "footprintPair : case sans objet " .. c[1] .. "," .. c[2])
        end
        check(#S.footprintPair(rot) == #DATA.groups.A + #DATA.groups.B + #DATA.groups.D, "footprintPair sans liste : A + B + D")
    end
    -- le camion posé par-dessus le cratère n'enlève pas la soucoupe, et inversement ; chaque nettoyage garde l'autre
    local p = solo()
    local S, P = p.env.KnoxVisitor.Saucer, p.env.KnoxVisitor.Props
    local nc = S.placeCrater(100, 100, 0, 0)
    local nt = P.place("truckV1", 100, 100, 0, 0)
    local _, ns = saucerObjects(p)
    local _, np = propObjects(p)
    check(ns == nc and np == nt, "soucoupe et camion sur les mêmes cases : un des deux a été effacé")
    S.placeCrater(100, 100, 0, 0)
    local _, np2 = propObjects(p)
    check(np2 == nt, "reposer le cratère a effacé le camion")
    check(P.clear(100, 100, 0, 16) == nt, "Props.clear : morceaux du camion seulement")
    local _, ns3 = saucerObjects(p)
    local _, np3 = propObjects(p)
    check(np3 == 0 and ns3 == nc, "Props.clear a enlevé la soucoupe ou laissé le camion")
    P.place("truckV1", 100, 100, 0, 0)
    check(S.clear(100, 100, 0, 16) == nc, "Saucer.clear : morceaux de soucoupe seulement")
    local _, np4 = propObjects(p)
    check(np4 == nt, "Saucer.clear a enlevé le camion")
    ok()
end)

case("debug : camion et cratère par le menu (solo et multijoueur), la masse ne casse pas le camion", function()
    fixtures()
    local d = PDATA.truckV1
    local q = solo({ debug = true })
    local shown = clickMenu(q, 0, q.squares[key(104, 103, 0)], "Place army truck with half B here, rotation 90")
    check(shown, "menu : entrée du camion absente")
    pumpSolo(q)
    local _, n1 = propObjects(q, "truckV1")
    check(n1 == #d.pieces, "debug solo : camion " .. n1 .. " morceaux au lieu de " .. #d.pieces)
    checkPropPlaced(q, "truckV1", 104, 103, 90, "debug solo camion")
    check(#q.players[1]._said == 1, "debug solo : réponse du camion")
    clickMenu(q, 0, q.squares[key(104, 103, 0)], "Place crater (half A + debris) here")
    pumpSolo(q)
    local _, ns = saucerObjects(q)
    local _, np = propObjects(q)
    check(ns == #DATA.groups.A + #DATA.groups.D and np == 0, "debug solo : le cratère remplace ce qui était là, sans B")
    clickMenu(q, 0, q.squares[key(104, 103, 0)], "Place army truck with half B here, rotation 0")
    pumpSolo(q)
    clickMenu(q, 0, q.squares[key(104, 103, 0)], "Remove saucer pieces near here")
    pumpSolo(q)
    local _, ns2 = saucerObjects(q)
    local _, np2 = propObjects(q)
    check(ns2 == 0 and np2 == 0, "debug solo : le nettoyage doit enlever soucoupe et camion")
    -- la masse
    q.env.KnoxVisitor.Props.place("truckV1", 100, 100, 0, 0)
    local objs = propObjects(q)
    local piece = nil
    for _, l in pairs(objs) do piece = l[1] end
    check(q.env.ISDestroyCursor.canDestroy({}, piece) == false, "curseur de la masse : morceau du camion proposé")
    check(q.env.ISDestroyStuffAction.isValid({ item = piece }) == false, "action de la masse : morceau du camion accepté")
    -- multijoueur : seul l'administrateur, prop connu seulement
    local server, admin, guest = mp()
    guest.env.sendClientCommand(guest.players[1], "KnoxVisitor", "saucerDebug", { action = "prop", name = "truckV1", x = 101, y = 101 })
    pump(server)
    local _, g0 = propObjects(server)
    check(g0 == 0, "demande du camion d'un joueur ordinaire acceptée")
    admin.env.sendClientCommand(admin.players[1], "KnoxVisitor", "saucerDebug", { action = "prop", name = "truckV9", x = 101, y = 101 })
    pump(server)
    local _, g1 = propObjects(server)
    check(g1 == 0, "prop inconnu accepté")
    clickMenu(admin, 0, admin.squares[key(101, 101, 0)], "Place army truck with half B here, rotation 180")
    pump(server)
    local _, g2 = propObjects(server)
    local _, g3 = propObjects(guest, "truckV1")
    check(g2 == #d.pieces and g3 == #d.pieces, "debug administrateur : camion posé par le serveur et vu des joueurs")
    checkPropPlaced(guest, "truckV1", 101, 101, 180, "camion chez un joueur")
    ok()
end)

case("Lua du lot : ni next, ni goto, ni math.random, chaînes en ASCII", function()
    for _, f in ipairs(FILE_ORDER) do
        local src = modFile(f.rel)
        local code = src:gsub("%-%-[^\n]*", "")
        check(not code:find("%f[%w_]next%s*%("), f.rel .. " : next() n'existe pas dans Kahlua")
        check(not code:find("%f[%w_]goto%f[^%w_]"), f.rel .. " : goto n'existe pas dans Kahlua")
        check(not code:find("math%.random"), f.rel .. " : math.random n'existe pas dans Kahlua")
        for s in code:gmatch('"([^"\n]*)"') do
            check(not s:find("[\128-\255]"), f.rel .. " : chaîne non ASCII (le jeu affiche « ? ») : " .. s)
        end
    end
    ok()
end)

---------------------------------------------------------------------------------------------------
-- Lancement
local function runAll(quiet)
    local failures = {}
    for _, c in ipairs(CASES) do
        CURRENT = c.name
        ALL_PROCS = {}
        if not quiet then print("== " .. c.name) end
        local okRun, err = pcall(c.f)
        if not okRun then
            local msg = type(err) == "table" and err.msg or tostring(err)
            table.insert(failures, msg)
            if not quiet then
                print("ÉCHEC : " .. msg)
                for _, pr in ipairs(ALL_PROCS) do
                    for i = math.max(1, #pr.logs - 3), #pr.logs do print("    [" .. pr.name .. "] " .. pr.logs[i]) end
                end
            end
        end
    end
    return failures
end

if PLACEMENTS then
    -- Objets posés par le vrai code du mod (solo), pour le contrôle visuel : groupe, rotation, case, tuile, modèle.
    CURRENT = "placements"
    fixtures()
    local cases = { { "pair", 0 }, { "pair", 90 }, { "pair", 180 }, { "pair", 270 }, { "crater", 0 } }
    for _, g in ipairs({ "A", "B" }) do for _, r in ipairs(ROTS) do table.insert(cases, { g, r }) end end
    for name in pairs(PROP_SPECS) do for _, r in ipairs(ROTS) do table.insert(cases, { name, r, prop = true }) end end
    for _, c in ipairs(cases) do
        local p = solo()
        local S, P = p.env.KnoxVisitor.Saucer, p.env.KnoxVisitor.Props
        if c.prop then P.place(c[1], 100, 100, 0, c[2])
        elseif c[1] == "pair" then S.placePair(100, 100, 0, c[2])
        elseif c[1] == "crater" then S.placeCrater(100, 100, 0, c[2])
        else S.place(c[1], 100, 100, 0, c[2]) end
        local objs = c.prop and propObjects(p, c[1]) or saucerObjects(p)
        local keys = {}
        for k in pairs(objs) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do
            for _, o in ipairs(objs[k]) do
                print(string.format("%s %d %d %d %d %s %s", c[1], c[2], o._sq._x, o._sq._y, o._sq._z, o._sprite._name, o._smn))
            end
        end
    end
    os.exit(0)
end

local savedPrint = print
if not RUN_MUTATIONS then
    local failures = runAll(false)
    if #failures > 0 then
        print("test_saucer : " .. #failures .. " échec(s)")
        os.exit(1)
    end
    print("test_saucer : " .. n .. " cas OK")
    os.exit(0)
end

-- Mutations : chaque version cassée du mod doit faire échouer le banc.
local SRV = "lua/server/KnoxVisitor/KV_Saucer.lua"
local PRP = "lua/server/KnoxVisitor/KV_Props.lua"
local CLI = "lua/client/KnoxVisitor/KV_SaucerClient.lua"
local DAT = "lua/server/KnoxVisitor/KV_SaucerData.lua"
local PDAT = "lua/server/KnoxVisitor/KV_PropsData.lua"
local SCA = "scripts/KnoxVisitor/KV_SaucerA.txt"
local SCB = "scripts/KnoxVisitor/KV_SaucerB.txt"
local SCT = "scripts/KnoxVisitor/KV_PropTruckV1.txt"
local function firstX(dir)
    local p = io.popen('ls "' .. MEDIA .. '/models_X/' .. dir .. '/" | sort | head -1')
    local f = p:read("l"); p:close()
    return "models_X/" .. dir .. "/" .. f
end
local XF = firstX("KnoxVisitor/Saucer")
local XT = firstX("KnoxVisitor/Props/TruckV1")

-- Faces d'un .x retournées (ordre des sommets) : le miroir sans l'inversion.
local function flipFaces(src)
    local function flip(section)
        return section:gsub("3;(%d+),(%d+),(%d+);", "3;%1,%3,%2;")
    end
    local a = src:find("\n%s*Mesh%s+[%w_]+%s*{")
    local b = src:find("MeshMaterialList%s*{", a)
    return src:sub(1, a - 1) .. flip(src:sub(a, b - 1)) .. src:sub(b)
end

-- Données du camion : le morceau de la moitié B d'une case déjà bloquée par le camion devient bloquant aussi.
local function twoSolid(src)
    local solidTruck = {}
    for dx, dy in src:gmatch('{ dx = (%-?%d+), dy = (%-?%d+), model = "TruckV1_[%w]+", solid = true') do solidTruck[dx .. "," .. dy] = true end
    for line in src:gmatch("[^\n]+") do
        local dx, dy = line:match('{ dx = (%-?%d+), dy = (%-?%d+), model = "TruckV1B_[%w]+", solid = false')
        if dx and solidTruck[dx .. "," .. dy] then
            local a, b = src:find(line, 1, true)
            return src:sub(1, a - 1) .. line:gsub("solid = false", "solid = true") .. src:sub(b + 1)
        end
    end
    return src
end

local MUTATIONS = {
    -- moteur commun (KV_Props.lua)
    { "moteur : server/ ne s'arrête plus chez les joueurs", PRP, "if isClient() then return end", "" },
    { "rotation dans le mauvais sens", PRP, "if rot == 90 then return -dy, dx end", "if rot == 90 then return dy, -dx end" },
    { "rotation 270 oubliée", PRP, "if rot == 270 then return dy, -dx end", "" },
    { "empreinte non tournée", PRP, "local dx, dy = E.rotate(p.dx, p.dy, r)\n        out[#out + 1]",
        "local dx, dy = p.dx, p.dy\n        out[#out + 1]" },
    { "objets sans la marque KV_site", PRP, "md.KV_site = true", "md.KV_siteX = true" },
    { "objets sans leur groupe ou leur prop", PRP, "md[key] = value", "md[key] = true" },
    { "objets posés sans être envoyés", PRP, "obj:transmitCompleteItemToClients()", "" },
    { "objets sans modèle 3D", PRP, "    obj:setSpriteModelName(E.spriteModelName(p.model, r))\n", "" },
    { "pose case par case : morceau non tourné", PRP, "if x + dx == sx and y + dy == sy then", "if x + p.dx == sx and y + p.dy == sy then" },
    { "pose case par case : rien n'est posé", PRP,
        "            if E.placePiece(getCell():getGridSquare(sx, sy, z), key, value, p, r, objectName, first) then\n                placed = placed + 1\n            end\n", "" },
    { "nom de modèle sans la rotation", PRP, '"_r" .. string.format("%d", rot)', '""' },
    { "nom de modèle sans le module", PRP, 'return E.MODULE .. "." .. model', "return model" },
    { "toutes les cases bloquent", PRP, "p.solid and E.SPRITE_SOLID or E.SPRITE_FREE", "E.SPRITE_SOLID" },
    { "aucune case ne bloque", PRP, "p.solid and E.SPRITE_SOLID or E.SPRITE_FREE", "E.SPRITE_FREE" },
    { "tuile bloquante ramassable", PRP, 'E.SPRITE_SOLID = "boulders_0"', 'E.SPRITE_SOLID = "camping_04_1"' },
    { "reposer double les morceaux", PRP, "    if clean then E.removeTagged(sq, key, value) end", "" },
    { "reposer efface les autres groupes et props", PRP, "if clean then E.removeTagged(sq, key, value) end",
        "if clean then E.removeTagged(sq, nil, nil) end" },
    { "camion : le 2e morceau d'une case efface le 1er", PRP, "objectName, not cleaned[k])", "objectName, true)" },
    { "rotation 45 acceptée", PRP, "if rot == 0 or rot == 90 or rot == 180 or rot == 270 then return rot end", "if true then return rot end" },
    { "nettoyage de tout ce qui a des données", PRP, "hit = md[key] ~= nil and (value == nil or md[key] == value)",
        "hit = value == nil or md[key] == value" },
    { "math.random (absent de Kahlua)", PRP, "x, y, z = math.floor(x), math.floor(y), math.floor(z or 0)\n    local cell",
        "x, y, z = math.floor(x), math.floor(y), math.floor(z or 0) + math.random(0)\n    local cell" },
    { "la masse casse les props (serveur)", PRP, "return md.KV_saucer ~= nil or md.KV_prop ~= nil", "return md.KV_saucer ~= nil" },
    -- props
    { "sens de marche tourné à l'envers", PRP, 'local CYCLE = { "N", "E", "S", "W" }', 'local CYCLE = { "N", "W", "S", "E" }' },
    { "pare-chocs non tourné", PRP, "return E.rotate(d.front.dx, d.front.dy, r)", "return d.front.dx, d.front.dy" },
    { "placeFront à l'envers", PRP, "local x, y = math.floor(fx) - fdx, math.floor(fy) - fdy", "local x, y = math.floor(fx) + fdx, math.floor(fy) + fdy" },
    { "props marqués comme soucoupe", PRP, 'E.placeList(d.pieces, "KV_prop", name', 'E.placeList(d.pieces, "KV_saucer", name' },
    { "props avec le nom d'objet de la soucoupe", PRP, 'Props.OBJECT_NAME = "KnoxVisitorProp"', 'Props.OBJECT_NAME = "KnoxVisitorSaucer"' },
    { "Props.clear enlève aussi la soucoupe", PRP, 'return E.clear(x, y, z, radius, "KV_prop")', "return E.clear(x, y, z, radius, nil)" },
    -- soucoupe (KV_Saucer.lua)
    { "server/ ne s'arrête plus chez les joueurs", SRV, "if isClient() then return end", "" },
    { "placePair sans tourner la place des groupes", SRV, "return E.rotate(o.dx, o.dy, r)", "return o.dx, o.dy" },
    { "placePair oublie les débris", SRV, 'Saucer.GROUPS = { "A", "B", "D" }', 'Saucer.GROUPS = { "A", "B" }' },
    { "cratère avec la moitié B", SRV, 'Saucer.CRATER_GROUPS = { "A", "D" }', 'Saucer.CRATER_GROUPS = { "A", "B", "D" }' },
    { "cratère sans les débris", SRV, 'Saucer.CRATER_GROUPS = { "A", "D" }', 'Saucer.CRATER_GROUPS = { "A" }' },
    { "cratère : A tourne avec le site", SRV, "    return Saucer.CAMERA_ROT", "    return rot" },
    { "cratère : A posée sans sa rotation propre", SRV, "z, Saucer.groupRot(half, r, groups))", "z, r)" },
    { "cratère : empreinte de A sans sa rotation propre", SRV, "Saucer.footprint(half, Saucer.groupRot(half, r, groups))", "Saucer.footprint(half, r)" },
    { "Saucer.clear enlève aussi le camion", SRV, 'radius or Saucer.DEBUG_CLEAR_RADIUS, "KV_saucer")', "radius or Saucer.DEBUG_CLEAR_RADIUS, nil)" },
    { "debug permis à tous (solo sans -debug)", SRV, "    return getDebug() == true\nend\nSaucer.debugAllowed", "    return true\nend\nSaucer.debugAllowed" },
    { "debug : le -debug du serveur suffit (revue M-5)", SRV, "local function debugAllowed(player)\n    if isServer() then", "local function debugAllowed(player)\n    if getDebug() then return true end\n    if isServer() then" },
    { "droit d'administrateur ignoré", SRV, "if role ~= nil and role:hasCapability(Capability.UseBrushToolManager) then return true end", "" },
    { "debug sans contrôle de distance", SRV, "if math.abs(x - px) > Saucer.DEBUG_RANGE or math.abs(y - py) > Saucer.DEBUG_RANGE then",
        "if false then" },
    { "réponse du debug à tout le monde", SRV, "sendServerCommand(player, Saucer.MODULE, Saucer.DEBUG_REPLY",
        "sendServerCommand(Saucer.MODULE, Saucer.DEBUG_REPLY" },
    { "pas de réponse en solo", SRV, "        player:Say(text)", "" },
    { "debug : le cratère pose aussi B", SRV, "local n = Saucer.placeCrater(x, y, pz, r)", "local n = Saucer.placePair(x, y, pz, r)" },
    { "debug : pas de camion", SRV, 'elseif action == "prop" and KV.Props.exists(args.name) then', 'elseif action == "prop" and false then' },
    { "debug : le nettoyage oublie le camion", SRV, "local n = E.clear(x, y, pz, Saucer.DEBUG_CLEAR_RADIUS, nil)",
        'local n = E.clear(x, y, pz, Saucer.DEBUG_CLEAR_RADIUS, "KV_saucer")' },
    { "action de la masse non protégée", SRV, "Saucer.protectFromSledgehammer()\nEvents", "Events" },
    { "0.5.1 : complete() de la masse non protégé", SRV, "            if E.isPiece(self.item) then return false end\n            return originalComplete", "            return originalComplete" },
    { "chaîne non ASCII", SRV, '"KV debug: %d saucer and prop pieces removed"', '"KV debug : morceaux enlev\195\169s %d"' },
    -- joueur (KV_SaucerClient.lua)
    { "menu de debug pour tout le monde", "lua/client/KnoxVisitor/KV_DebugMenu.lua", "    if isClient() then return isAdmin() end\n    return getDebug()", "    return true" },
    { "menu : le joueur pose lui-même", CLI, "sendClientCommand(player, MODULE, COMMAND, args)",
        "KnoxVisitor.Saucer.placePair(args.x, args.y, 0, args.rot or 0)" },
    { "menu : mauvais nom de prop", CLI, 'action = "prop", name = "truckV1"', 'action = "prop", name = "truckV2"' },
    { "curseur de la masse non protégé", CLI, "Events.OnGameStart.Add(Client.protectFromSledgehammer)", "" },
    { "curseur de la masse : props non protégés", CLI, "return md.KV_saucer ~= nil or md.KV_prop ~= nil", "return md.KV_saucer ~= nil" },
    { "réponse du serveur non dite", CLI, "player:Say(args.text)", "local _ = args.text" },
    -- scripts, données, modèles
    { "script : rotation 90 dans le mauvais sens", SCA, "rotate = 0.0 270.0 0.0,", "rotate = 0.0 90.0 0.0," },
    { "script : deux espaces dans translate", SCB, "translate = 0.0 0.0 0.0,", "translate = 0.0  0.0 0.0," },
    { "script : undoCoreScale oublié", SCA, "        undoCoreScale = true,\n", "" },
    { "script : modelScript sans module", SCB, "modelScript = KnoxVisitor.", "modelScript = " },
    { "script : nom de spriteModel en _<entier>", SCA, "_r90\n", "_90\n" },
    { "script du camion : mauvaise texture", SCT, "texture = KnoxVisitor/TruckV1,", "texture = KnoxVisitor/Saucer," },
    { "script du camion : rotation 270 fausse", SCT, "rotate = 0.0 90.0 0.0,", "rotate = 0.0 270.0 0.0," },
    { "données : un morceau sans bloc model", DAT, 'model = "SaucerA_E0S0"', 'model = "SaucerA_E0S9"' },
    { "données : la case centre décalée", DAT, '{ dx = 0, dy = 0, model = "SaucerB_E0S0"', '{ dx = 0, dy = 1, model = "SaucerB_E0S0"' },
    { "données : un débris bloquant", DAT, '{ dx = 0, dy = 0, model = "SaucerD_E0S0", solid = false',
        '{ dx = 0, dy = 0, model = "SaucerD_E0S0", solid = true' },
    { "données du camion : sens de marche faux", PDAT, 'heading = "S"', 'heading = "N"' },
    { "données du camion : pare-chocs décalé", PDAT, "front = { dx = 0, dy = 9 }", "front = { dx = 0, dy = 8 }" },
    { "données du camion : deux tuiles bloquantes sur une case", PDAT, nil, twoSolid },
    { "données du camion : rien ne bloque", PDAT, nil, function(src) return (src:gsub("solid = true", "solid = false")) end },
    { "modèle .x : faces retournées", XF, nil, flipFaces },
    { "modèle .x : un sommet hors de la case", XF, "\n  0.", "\n  0.7" },
    { "modèle .x du camion : faces retournées", XT, nil, flipFaces },
    { "modèle .x du camion : plus haut que 4 m", XT, "\n  0.", "\n  0.1;9.9;0.1;,\n  0." },
}

print("== mutations : chaque version cassée doit faire échouer le banc")
local alive = 0
for i, m in ipairs(MUTATIONS) do
    PATCHED = nil
    local src = modFile(m[2])
    local patched = nil
    if type(m[4]) == "function" then
        patched = m[4](src)
    else
        local a, b = src:find(m[3], 1, true)
        if a then patched = src:sub(1, a - 1) .. m[4] .. src:sub(b + 1) end
    end
    if not patched or patched == src then
        print("  MUTATION " .. i .. " introuvable dans " .. m[2] .. " : " .. m[1])
        alive = alive + 1
    else
        PATCHED = { [m[2]] = patched }
        n = 0
        print = function() end
        local failures = runAll(true)
        print = savedPrint
        if #failures == 0 then
            alive = alive + 1
            print("  SURVIT " .. i .. " : " .. m[1])
        else
            print("  tuée " .. i .. " : " .. m[1] .. "  ->  " .. failures[1]:sub(1, 110))
        end
    end
end
PATCHED = nil
if alive > 0 then
    print("mutations : " .. alive .. " survivante(s)")
    os.exit(1)
end
print("mutations : " .. #MUTATIONS .. " tuées sur " .. #MUTATIONS)
