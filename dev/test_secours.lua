-- Banc hors jeu de la roue de secours du tracteur M1070 (Knox Visitor 0.6.1) :
--   shared/KnoxVisitor/KV_ConvoySpare.lua   la roue donnée une seule fois (marque KV_spare dans le ModData du tracteur) ;
--   client/KnoxVisitor/KV_ConvoySpareClient.lua  « Gonfler » et « Dégonfler » retirés du menu de la pièce (fenêtre de
--                                           mécanique) : le jeu appellerait setTireInflation(-1), qui lève une exception ;
--   scripts/KnoxVisitor/KV_Convoy.txt       la pièce KV_SpareTire, sa zone, son modèle ;
--   lua/shared/Translate/*/IG_UI.json       son nom dans les 9 langues du mod.
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode ou une globale absente plante avec son nom), d'après le
-- jeu 42.23 (media/lua/server/Vehicles/Vehicles.lua : Vehicles.Create.Tire pose le pneu et son air ;
-- VehicleUtils.createPartInventoryItem ; BaseVehicle : getModData, getId, transmitPartItem, transmitPartModData ;
-- VehiclePart : getInventoryItem, setInventoryItem, setContainerContentAmount) :
--   - un serveur dédié (isServer vrai), le jeu d'un joueur (isClient vrai) ou une partie solo (les deux faux) ;
--   - transmitPartItem et transmitPartModData chez un joueur ou en solo : faute (rien à envoyer) ;
--   - le remplacement du tracteur d'un convoi d'avant la 0.6.0 (KV_SiteServer.lua, giveState) recopie le ModData du
--     véhicule et l'objet de chaque pièce : le banc le refait.
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_secours.lua [dossier media du mod]               tous les cas
--   lua dev/test_secours.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end

local LANGS = { "EN", "FR", "ES", "ES_CL", "ES_MX", "AR", "PTBR", "RU", "CN" }
local ORIG = {
    lua = readAll(MEDIA .. "/lua/shared/KnoxVisitor/KV_ConvoySpare.lua"),
    client = readAll(MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoySpareClient.lua"),
    script = readAll(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt"),
}
for _, l in ipairs(LANGS) do ORIG["tr_" .. l] = readAll(MEDIA .. "/lua/shared/Translate/" .. l .. "/IG_UI.json") end
local SRC = ORIG

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : absent " .. tostring(k), 2) end })
end

-- Le texte entre « <début> { » et son accolade fermante.
local function block(text, pattern)
    local a, b = text:find(pattern)
    if not a then return nil end
    local depth, i = 0, b
    while i <= #text do
        local c = text:sub(i, i)
        if c == "{" then depth = depth + 1 elseif c == "}" then
            depth = depth - 1
            if depth == 0 then return text:sub(a, i) end
        end
        i = i + 1
    end
    return nil
end
local function stripComments(t) return (t:gsub("/%*.-%*/", "")) end

-- ---------------------------------------------------------------- faux jeu
local TIRES = { "Base.OldTire2", "Base.NormalTire2", "Base.ModernTire2" }

-- kind : "server", "client", "solo" ; opts.item : objet déjà sur la pièce ; opts.md : ModData du tracteur
local function newGame(kind, opts)
    opts = opts or {}
    local G = { faults = {}, sent = {}, logs = {}, gave = 0 }
    local function fault(msg) table.insert(G.faults, msg) end
    local item = opts.item
    local part
    part = strict("VehiclePart", {
        getInventoryItem = function() return item end,
        setInventoryItem = function(_, it) item = it end,
        getContainerCapacity = function() return 30 end,
        setContainerContentAmount = function(_, n) G.air = n end,
        getId = function() return "KV_SpareTire" end,
    })
    G.part = part
    local md = opts.md or {}
    G.md = md
    local vehicle = strict("BaseVehicle", {
        getModData = function() return md end,
        getId = function() return opts.id or 254 end,
        transmitPartItem = function(_, p)
            if kind ~= "server" then fault("transmitPartItem hors du serveur") end
            if p ~= part then fault("transmitPartItem : autre pièce") end
            table.insert(G.sent, "item")
        end,
        transmitPartModData = function(_, p)
            if kind ~= "server" then fault("transmitPartModData hors du serveur") end
            if p ~= part then fault("transmitPartModData : autre pièce") end
            table.insert(G.sent, "air")
        end,
        transmitModData = function() fault("transmitModData : la marque n'est lue que par le serveur") end,
    })
    G.vehicle = vehicle
    local function newItem(full)
        return strict("InventoryItem", { getFullType = function() return full end })
    end
    local env = {
        print = function(s) table.insert(G.logs, s) end,
        tostring = tostring, type = type, pairs = pairs, ipairs = ipairs,
        isServer = function() return kind == "server" end,
        isClient = function() return kind == "client" end,
    }
    if not opts.noCreateTire then
        env.Vehicles = strict("Vehicles", { Create = strict("Vehicles.Create", {
            Tire = function(v, p)
                if v ~= vehicle or p ~= part then fault("Create.Tire : autre véhicule ou pièce") end
                G.gave = G.gave + 1
                if p:getInventoryItem() == nil then p:setInventoryItem(newItem(TIRES[1])) end
                p:setContainerContentAmount(25)
            end,
        }) })
    end
    env.VehicleUtils = strict("VehicleUtils", {
        createPartInventoryItem = function(p)
            G.gave = G.gave + 1
            if p:getInventoryItem() == nil then p:setInventoryItem(newItem(TIRES[2])) end
            return p:getInventoryItem()
        end,
    })
    env.KnoxVisitor = {}
    -- une globale absente se lit nil dans le jeu ; le mod ne lit ainsi que Vehicles (Lua du serveur), testée avant
    setmetatable(env, { __index = function(_, k)
                            if k == "Vehicles" then return nil end
                            error("globale absente : " .. tostring(k), 2)
                        end,
                        __newindex = function(t, k, v) rawset(t, k, v) end })
    local chunk, err = load(SRC.lua, "=KV_ConvoySpare.lua", "t", env)
    if not chunk then error("chargement : " .. tostring(err)) end
    chunk()
    G.P = env.KnoxVisitor.ConvoySpare
    G.init = function() G.P.init(vehicle, part) end
    G.item = function() return item end
    G.newItem = newItem
    return G
end

local function noFault(G) expect(#G.faults == 0, "fautes : " .. table.concat(G.faults, " ; ")) end

-- giveState de KV_SiteServer.lua : l'objet de chaque pièce et le ModData du véhicule passent au tracteur neuf.
local function refit(old, kind)
    local md = {}
    for k, v in pairs(old.md) do md[k] = v end
    local new = newGame(kind, { md = {}, item = old.item(), id = 255 })
    for k, v in pairs(md) do new.md[k] = v end
    return new
end

-- ---------------------------------------------------------------- cas
case("tracteur neuf : la roue de create reste, marque posée, rien d'autre", function()
    local G = newGame("server", { item = "pneu de create" })
    G.init()
    noFault(G)
    expect(G.item() == "pneu de create", "objet changé")
    expect(G.md.KV_spare == true, "marque KV_spare absente du ModData du tracteur")
    expect(G.gave == 0 and #G.sent == 0, "roue redonnée ou envoyée à un tracteur neuf")
end)

case("tracteur d'avant la 0.6.1 (dédié) : pneu robuste et air, envoyés, une fois", function()
    local G = newGame("server")
    G.init()
    noFault(G)
    expect(G.item() ~= nil and G.item():getFullType() == "Base.OldTire2", "pas de pneu")
    expect(G.air == 25, "pas d'air (Vehicles.Create.Tire pas appelé)")
    expect(G.sent[1] == "item" and G.sent[2] == "air", "objet et air pas envoyés : " .. table.concat(G.sent, ","))
    expect(G.md.KV_spare == true, "marque absente")
    expect(#G.logs == 1 and G.logs[1]:find("given once", 1, true), "journal : " .. tostring(G.logs[1]))
    G.init()                                   -- chargement suivant
    expect(G.gave == 1 and #G.sent == 2, "roue donnée deux fois")
end)

case("roue prise par un joueur : ne revient pas au chargement suivant", function()
    local G = newGame("server")
    G.init()
    G.part:setInventoryItem(nil)               -- démontée (ISUninstallVehiclePart)
    G.init()
    noFault(G)
    expect(G.item() == nil, "la roue est revenue")
    expect(G.gave == 1, "roue redonnée")
end)

case("roue prise puis tracteur remplacé (convoi d'avant la 0.6.0) : pas de roue neuve", function()
    local old = newGame("server")
    old.init()
    old.part:setInventoryItem(nil)
    local new = refit(old, "server")
    new.init()
    noFault(new)
    expect(new.item() == nil, "roue neuve après le remplacement")
    expect(new.gave == 0, "Create.Tire appelé")
end)

case("roue gardée puis tracteur remplacé : la même roue, pas une deuxième", function()
    local old = newGame("server")
    old.init()
    local tyre = old.item()
    local new = refit(old, "server")
    new.init()
    noFault(new)
    expect(new.item() == tyre and new.gave == 0, "roue changée ou redonnée")
end)

case("jeu d'un joueur : ne fait rien (le serveur donne et envoie)", function()
    local G = newGame("client")
    G.init()
    noFault(G)
    expect(G.item() == nil and G.gave == 0, "roue posée chez un joueur")
    expect(G.md.KV_spare == nil, "marque posée chez un joueur")
end)

case("solo : roue et air, sans rien envoyer", function()
    local G = newGame("solo")
    G.init()
    noFault(G)
    expect(G.item() ~= nil and G.air == 25, "pas de roue ou pas d'air en solo")
    expect(#G.sent == 0, "envoyé en solo")
    expect(G.md.KV_spare == true, "marque absente en solo")
end)

case("repli sans Vehicles.Create.Tire : l'objet du jeu", function()
    local G = newGame("server", { noCreateTire = true })
    G.init()
    noFault(G)
    expect(G.item() ~= nil and G.item():getFullType() == "Base.NormalTire2", "pas d'objet par le repli")
end)

case("script : la pièce KV_SpareTire, sa zone, ses tables, son modèle", function()
    local text = stripComments(SRC.script)
    local tractor = block(text, "vehicle%s+KV_ArmyTractor%s*{")
    expect(tractor ~= nil, "véhicule KV_ArmyTractor introuvable")
    local p = block(tractor, "part%s+KV_SpareTire%s*{")
    expect(p ~= nil, "pièce KV_SpareTire absente")
    expect(p:find("category%s*=%s*tire%s*,"), "catégorie tire")
    expect(p:find("area%s*=%s*KV_SpareTire%s*,"), "zone de la pièce")
    expect(block(tractor, "area%s+KV_SpareTire%s*{") ~= nil, "zone KV_SpareTire pas déclarée")
    expect(p:find("contentType%s*=%s*Air"), "pas d'air : la roue sortirait à plat")
    expect(p:find("create%s*=%s*Vehicles%.Create%.Tire%s*,"), "create")
    expect(p:find("init%s*=%s*KnoxVisitor%.ConvoySpare%.init%s*,"), "init")
    for _, bad in ipairs({ "update%s*=", "checkOperate%s*=", "complete%s*=", "Init%.Tire", "requireInstalled", "Base%.Jack" }) do
        expect(not p:find(bad), "la pièce ne doit pas avoir " .. bad .. " (roue d'indice -1, ou cric)")
    end
    for _, t in ipairs({ "install", "uninstall" }) do
        local tb = block(p, "table%s+" .. t .. "%s*{")
        expect(tb ~= nil, "table " .. t)
        expect(tb:find("tags%s*=%s*base:lugwrench"), t .. " : clé en croix")
        expect(tb:find("skills%s*=%s*Mechanics:1%s*,"), t .. " : Mécanique 1")
        expect(tb:find("time%s*=%s*400%s*,"), t .. " : 400")
    end
    local m = block(p, "model%s+Default%s*{")
    expect(m ~= nil and m:find("file%s*=%s*KV_ArmyTractorWheel%s*,"), "modèle : la roue du tracteur")
    expect(not tractor:find("part%s+Tire[%w_]*Spare"), "un id en Tire* hériterait du gabarit des pneus")
end)

case("traductions : le nom de la pièce dans les 9 langues", function()
    for _, l in ipairs(LANGS) do
        local v = SRC["tr_" .. l]:match('"IGUI_VehiclePartKV_SpareTire"%s*:%s*"([^"]*)"')
        expect(v ~= nil and v ~= "", "nom absent en " .. l)
    end
end)

-- ---------------------------------------------------------------- menu de la fenêtre de mécanique (jeu d'un joueur)
local TEXTS = { IGUI_InflateTire = "Gonfler le pneu", IGUI_DeflateTire = "Dégonfler le pneu", IGUI_Uninstall = "Retirer" }

-- Un jeu de joueur : ISVehicleMechanics.doPartContextMenu du jeu (un menu par appel, choix selon la pièce),
-- ISContextMenu (getOptionFromName, removeOptionByName), Events.OnGameStart.
local function newClient()
    local G = { started = {}, calls = 0 }
    local function newContext()
        local ctx = { options = {} }
        function ctx:addOption(name) local o = { name = name }; table.insert(self.options, o); return o end
        function ctx:getOptionFromName(name)
            for _, o in ipairs(self.options) do if o.name == name then return o end end
            return nil
        end
        function ctx:removeOptionByName(name)
            for i, o in ipairs(self.options) do if o.name == name then table.remove(self.options, i); return end end
        end
        return strict("ISContextMenu", ctx)
    end
    local M = {}
    M.doPartContextMenu = function(self, part, x, y)
        G.calls = G.calls + 1
        self.context = newContext()
        self.context:addOption(TEXTS.IGUI_Uninstall)
        if part.air then
            self.context:addOption(TEXTS.IGUI_InflateTire)
            self.context:addOption(TEXTS.IGUI_DeflateTire)
        end
        return "résultat du jeu"
    end
    G.M = M
    local env = {
        print = function(s) G.printed = s end,
        tostring = tostring, type = type, pairs = pairs, ipairs = ipairs, pcall = pcall,
        getText = function(k) return TEXTS[k] or k end,
        ISVehicleMechanics = M,
        Events = { OnGameStart = { Add = function(f) table.insert(G.started, f) end } },
        KnoxVisitor = {},
    }
    setmetatable(env, { __index = function(_, k) error("globale absente : " .. tostring(k), 2) end })
    local chunk, err = load(SRC.client, "=KV_ConvoySpareClient.lua", "t", env)
    if not chunk then error("chargement : " .. tostring(err)) end
    chunk()
    G.C = env.KnoxVisitor.ConvoySpareClient
    G.menu = function(id, air)
        local part = { air = air }
        part.getId = function() return id end
        local ui = {}
        local r = M.doPartContextMenu(ui, strict("VehiclePart", part), 10, 10)
        local names = {}
        for _, o in ipairs(ui.context.options) do table.insert(names, o.name) end
        return table.concat(names, ","), r
    end
    return G
end

case("menu : la roue de secours sans « Gonfler » ni « Dégonfler », les pneus intacts", function()
    local G = newClient()
    local spare, r = G.menu("KV_SpareTire", true)
    expect(spare == "Retirer", "menu de la roue de secours : " .. spare)
    expect(r == "résultat du jeu", "résultat du menu du jeu perdu")
    local tire = G.menu("TireFrontLeft", true)
    expect(tire == "Retirer,Gonfler le pneu,Dégonfler le pneu", "menu d'un pneu changé : " .. tire)
    expect(G.calls == 2, "menu du jeu pas appelé une fois par menu")
end)

case("menu : enveloppé une seule fois (chargement et début de partie)", function()
    local G = newClient()
    local first = G.M.doPartContextMenu
    for _, f in ipairs(G.started) do f() end
    G.C.install()
    expect(G.M.doPartContextMenu == first, "enveloppe posée une deuxième fois")
    G.menu("KV_SpareTire", true)
    expect(G.calls == 1, "menu du jeu appelé " .. G.calls .. " fois")
    expect(#G.started == 1, "début de partie ajouté plusieurs fois")
end)

case("menu : une erreur du tri ne casse pas le menu du jeu", function()
    local G = newClient()
    local ui = {}
    local part = strict("VehiclePart", { air = false, getId = function() error("pièce cassée") end })
    local r = G.M.doPartContextMenu(ui, part, 0, 0)
    expect(r == "résultat du jeu", "le menu du jeu a planté")
    expect(G.printed and G.printed:find("spare: menu failed", 1, true), "erreur pas écrite au journal")
end)

local function runAll(quiet)
    local fails = 0
    for _, c in ipairs(CASES) do
        local ok, err = pcall(c.fn)
        if ok then
            if not quiet then print("  ok : " .. c.name) end
        else
            fails = fails + 1
            if not quiet then print("  ÉCHEC : " .. c.name .. "\n    " .. tostring(err)) end
        end
    end
    return fails
end

-- { nom, fichier, texte, remplacement } : la première occurrence est remplacée
local MUTATIONS = {
    { "roue posée chez un joueur", "lua", "    if isClient() then return end\n", "" },
    { "roue redonnée à chaque chargement", "lua", "    if md[P.MARK] then return end", "" },
    { "marque jamais posée", "lua", "    md[P.MARK] = true\n", "" },
    { "marque sous un autre nom", "lua", 'P.MARK = "KV_spare"', 'P.MARK = "KV_spareTire"' },
    { "deuxième roue sur un tracteur neuf", "lua", "    if part:getInventoryItem() ~= nil then return end", "" },
    { "objet pas envoyé", "lua", "        vehicle:transmitPartItem(part)\n", "" },
    { "air pas envoyé", "lua", "        vehicle:transmitPartModData(part)\n", "" },
    { "envoyé en solo", "lua", "    if isServer() then\n        vehicle:transmitPartItem", "    if true then\n        vehicle:transmitPartItem" },
    { "pas d'air (objet seul)", "lua", "Vehicles.Create ~= nil and type(Vehicles.Create.Tire) == \"function\"", "false" },
    { "marque posée après le don seulement", "lua", "    md[P.MARK] = true\n    if part:getInventoryItem() ~= nil then return end",
      "    if part:getInventoryItem() ~= nil then return end\n    md[P.MARK] = true" },
    { "script : sans init", "script", "                init = KnoxVisitor.ConvoySpare.init,\n", "" },
    { "script : pneu à plat", "script", "                test = Vehicles.ContainerAccess.Tire,\n                contentType = Air,",
      "                test = Vehicles.ContainerAccess.Tire," },
    { "script : update des pneus", "script", "                init = KnoxVisitor.ConvoySpare.init,",
      "                init = KnoxVisitor.ConvoySpare.init,\n                update = Vehicles.Update.Tire," },
    { "script : zone absente", "script", "        area KV_SpareTire\n", "        area KV_SpareTireX\n" },
    { "traduction absente (RU)", "tr_RU", '"IGUI_VehiclePartKV_SpareTire"', '"IGUI_VehiclePartKV_Spare"' },
    { "menu : « Gonfler » gardé", "client", 'C.HIDDEN = { "IGUI_InflateTire", "IGUI_DeflateTire" }', 'C.HIDDEN = { "IGUI_DeflateTire" }' },
    { "menu : « Dégonfler » gardé", "client", 'C.HIDDEN = { "IGUI_InflateTire", "IGUI_DeflateTire" }', 'C.HIDDEN = { "IGUI_InflateTire" }' },
    { "menu : trié pour toutes les pièces", "client", " or part:getId() ~= C.PART then return 0 end", " then return 0 end" },
    { "menu : enveloppé deux fois", "client", " or M.KV_convoySpare then return false end", " then return false end" },
    { "menu : sans pcall", "client", "        local ok, err = pcall(C.trim, part, self.context)\n", "        local ok, err = true, C.trim(part, self.context)\n" },
    { "menu : résultat du jeu perdu", "client", "        return result\n", "        return nil\n" },
}

print("== test_secours : roue de secours du M1070 (KV_ConvoySpare.lua, KV_Convoy.txt, Translate)")
local fails = runAll(false)
if fails > 0 then
    print("test_secours : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_secours : " .. #CASES .. " cas OK")
if WANT_MUT then
    local caught = 0
    for _, m in ipairs(MUTATIONS) do
        local text = ORIG[m[2]]
        local a, b = text:find(m[3], 1, true)
        if not a then
            print("  mutation introuvable : " .. m[1])
            os.exit(1)
        end
        SRC = {}
        for k, v in pairs(ORIG) do SRC[k] = v end
        SRC[m[2]] = text:sub(1, a - 1) .. m[4] .. text:sub(b + 1)
        local f = runAll(true)
        SRC = ORIG
        if f > 0 then
            caught = caught + 1
            print("  attrapée : " .. m[1])
        else
            print("  PAS ATTRAPÉE : " .. m[1])
        end
    end
    print(string.format("mutations : %d/%d attrapées", caught, #MUTATIONS))
    if caught < #MUTATIONS then os.exit(1) end
end
