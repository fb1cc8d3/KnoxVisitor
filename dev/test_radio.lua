-- Banc hors jeu de la radio amateur du tracteur M1070 (Knox Visitor 0.6.1) :
--   shared/KnoxVisitor/KV_ConvoyHam.lua      la radio amateur donnée aux tracteurs de la 0.6.0, à la place du poste FM
--                                            (une seule fois, sans marque : une radio enlevée n'est pas rendue) ;
--   server/KnoxVisitor/KV_SiteServer.lua     giveState : un tracteur d'avant la 0.6.0 remplacé garde la radio du neuf ;
--   scripts/KnoxVisitor/KV_Convoy.txt        le gabarit Radio_HAM et la pièce Radio du tracteur ;
--   le jeu (s'il est installé)               la radio que pose Radio_HAM va jusqu'à 243,0 MHz.
-- Le « chaud et froid » de la balise par la radio de bord : dev/test_balise.lua (section 5).
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode ou une globale absente plante avec son nom), d'après le
-- jeu 42.23 (media/lua/server/Vehicles/Vehicles.lua : Vehicles.InstallComplete.Radio règle l'appareil de la pièce
-- d'après l'objet posé et appelle transmitPartItem ; ISInstallVehiclePart:complete pose l'objet avant ; instanceItem ;
-- VehiclePart : getItemType (liste), getInventoryItem, setInventoryItem ; BaseVehicle : getModData, getId,
-- transmitPartItem) :
--   - un serveur dédié (isServer vrai), le jeu d'un joueur (isClient vrai) ou une partie solo (les deux faux) ;
--   - transmitPartItem appelé par le mod lui-même hors du serveur : faute (rien à envoyer).
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_radio.lua [dossier media du mod]               tous les cas
--   lua dev/test_radio.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

local MEDIA = (arg[1] and not arg[1]:match("^%-%-") and arg[1] or "mod/Contents/mods/KnoxVisitor/42/media"):gsub("/+$", "")
local WANT_MUT = false
for _, a in ipairs(arg) do if a == "--mutations" then WANT_MUT = true end end
local GAME = (os.getenv("HOME") or "") ..
    "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media"

local function readAll(p)
    local f = assert(io.open(p, "rb"), "fichier introuvable : " .. p)
    local s = f:read("a")
    f:close()
    return s
end
local function readMaybe(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("a")
    f:close()
    return s
end

local ORIG = {
    lua = readAll(MEDIA .. "/lua/shared/KnoxVisitor/KV_ConvoyHam.lua"),
    site = readAll(MEDIA .. "/lua/server/KnoxVisitor/KV_SiteServer.lua"),
    script = readAll(MEDIA .. "/scripts/KnoxVisitor/KV_Convoy.txt"),
}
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
local HAM_TYPES = { "Base.HamRadio1", "Base.HamRadio2", "Base.HamRadioMakeShift" }   -- template_radio_HAM.txt

local function javaList(t)
    return strict("ArrayList", {
        size = function() return #t end,
        isEmpty = function() return #t == 0 end,
        get = function(_, i)
            if i < 0 or i >= #t then error("ArrayList.get hors limites : " .. tostring(i), 2) end
            return t[i + 1]
        end,
    })
end

local function newItem(full)
    return strict("InventoryItem", { getFullType = function() return full end })
end

-- kind : "server", "client", "solo" ; opts.item : type de l'objet déjà sur la pièce (nil : pas d'objet) ;
-- opts.noInstallComplete : Vehicles.InstallComplete.Radio absent
local function newGame(kind, opts)
    opts = opts or {}
    local G = { faults = {}, sent = {}, logs = {}, completes = 0, made = {} }
    local function fault(msg) table.insert(G.faults, msg) end
    local item = opts.item and newItem(opts.item) or nil
    local part
    part = strict("VehiclePart", {
        getInventoryItem = function() return item end,
        setInventoryItem = function(_, it) item = it end,
        getItemType = function() return javaList(HAM_TYPES) end,
        getId = function() return "Radio" end,
    })
    G.part = part
    local md = {}
    G.md = md
    local inComplete = false
    local vehicle = strict("BaseVehicle", {
        getModData = function() return md end,
        getId = function() return opts.id or 254 end,
        transmitPartItem = function(_, p)
            if kind ~= "server" and not inComplete then fault("transmitPartItem hors du serveur") end
            if p ~= part then fault("transmitPartItem : autre pièce") end
            table.insert(G.sent, inComplete and "item (jeu)" or "item")
        end,
        transmitModData = function() fault("transmitModData : rien à envoyer") end,
    })
    G.vehicle = vehicle
    local env = {
        print = function(s) table.insert(G.logs, s) end,
        tostring = tostring, type = type, pairs = pairs, ipairs = ipairs,
        isServer = function() return kind == "server" end,
        isClient = function() return kind == "client" end,
        instanceItem = function(t)
            table.insert(G.made, t)
            return newItem(t)
        end,
    }
    if not opts.noInstallComplete then
        env.Vehicles = strict("Vehicles", { InstallComplete = strict("Vehicles.InstallComplete", {
            -- le jeu : l'appareil de la pièce réglé d'après l'objet DÉJÀ posé, puis transmitPartItem (même en solo)
            Radio = function(v, p)
                if v ~= vehicle or p ~= part then fault("InstallComplete.Radio : autre véhicule ou pièce") end
                if p:getInventoryItem() == nil then fault("InstallComplete.Radio avant la pose de l'objet") end
                G.completes = G.completes + 1
                G.tunedFor = p:getInventoryItem() and p:getInventoryItem():getFullType()
                inComplete = true
                v:transmitPartItem(p)
                inComplete = false
            end,
        }) })
    end
    env.KnoxVisitor = {}
    -- une globale absente se lit nil dans le jeu ; le mod ne lit ainsi que Vehicles (Lua du serveur), testée avant
    setmetatable(env, { __index = function(_, k)
                            if k == "Vehicles" then return nil end
                            error("globale absente : " .. tostring(k), 2)
                        end,
                        __newindex = function(t, k, v) rawset(t, k, v) end })
    local chunk, err = load(SRC.lua, "=KV_ConvoyHam.lua", "t", env)
    if not chunk then error("chargement : " .. tostring(err)) end
    chunk()
    G.H = env.KnoxVisitor.ConvoyHam
    G.init = function() G.H.init(vehicle, part) end
    G.item = function() return item end
    return G
end

local function noFault(G) expect(#G.faults == 0, "fautes : " .. table.concat(G.faults, " ; ")) end

-- giveState de KV_SiteServer.lua, tiré du fichier et chargé seul, avec un faux tracteur neuf.
local function loadGiveState(H)
    local a = SRC.site:find("\nlocal function giveState%(v, st%)\n")
    expect(a ~= nil, "giveState introuvable dans KV_SiteServer.lua")
    local b = SRC.site:find("\nend\n", a + 1, true)
    local text = SRC.site:sub(a + 1, b + 4) .. "return giveState\n"
    local env = { KV = { ConvoyHam = H }, ipairs = ipairs, pairs = pairs, math = math,
                  S = { applyLivery = function() end } }
    setmetatable(env, { __index = function(_, k) error("giveState : globale absente " .. tostring(k), 2) end })
    local chunk, err = load(text, "=giveState", "t", env)
    expect(chunk ~= nil, "giveState ne se charge pas : " .. tostring(err))
    return chunk()
end

-- parts : { id = objet posé (ou false : aucun) } ; itemless : { id = vrai } pour les pièces qui ne portent jamais
-- d'objet (moteur, chauffage : getItemType rend nil dans le jeu). V.cond[id] : l'état posé ; V.sentCond[id] : envoyé.
local function newTractor(parts, itemless)
    local V = { parts = {}, md = {}, cond = {}, sentCond = {} }
    local function addPart(id, it, never)
        local item = it or nil
        V.parts[id] = strict("VehiclePart", {
            getInventoryItem = function() return item end,
            setInventoryItem = function(_, x)
                if never and x ~= nil then error("objet posé sur une pièce sans objet : " .. id, 2) end
                item = x
            end,
            setCondition = function(_, c) V.cond[id] = c end,
            getContainerCapacity = function() return 0 end,
            getItemContainer = function() return nil end,
            getItemType = function()
                if never then return nil end
                return javaList(id == "Radio" and HAM_TYPES or { "Base.CarBattery1" })
            end,
            getId = function() return id end,
        })
    end
    for id, it in pairs(parts) do addPart(id, it, false) end
    for id in pairs(itemless or {}) do addPart(id, nil, true) end
    V.v = strict("BaseVehicle", {
        getPartById = function(_, id) return V.parts[id] end,
        transmitPartCondition = function(_, p) V.sentCond[p:getId()] = true end,
        getModData = function() return V.md end,
        setRust = function() end, setEngineFeature = function() end, setKeyId = function() end,
        cheatHotwire = function() end, setAlarmed = function() end,
    })
    return V
end
local function oldState(parts)
    local st = { parts = {}, md = {}, skin = 0, rust = 0, engine = { 50, 50, 50 }, keyId = 1 }
    for _, p in ipairs(parts) do table.insert(st.parts, { id = p[1], item = p[2], cond = p[3] or 70 }) end
    return st
end

-- ---------------------------------------------------------------- cas
case("tracteur neuf : la radio amateur de create reste, rien d'autre", function()
    local G = newGame("server", { item = "Base.HamRadio1" })
    local before = G.item()
    G.init()
    noFault(G)
    expect(G.item() == before, "objet changé")
    expect(next(G.md) == nil, "ModData du tracteur changé")
    expect(G.completes == 0 and #G.sent == 0 and #G.made == 0, "radio redonnée ou envoyée à un tracteur neuf")
end)

case("tracteur de la 0.6.0 (dédié) : poste FM remplacé par une HamRadio1, réglée et envoyée, une fois", function()
    local G = newGame("server", { item = "Base.RadioBlack" })
    G.init()
    noFault(G)
    expect(G.item() ~= nil and G.item():getFullType() == "Base.HamRadio1", "pas de radio amateur")
    expect(G.completes == 1 and G.tunedFor == "Base.HamRadio1", "appareil pas réglé d'après la radio amateur")
    expect(#G.sent == 1, "objet envoyé " .. #G.sent .. " fois : " .. table.concat(G.sent, ","))
    expect(#G.logs == 1 and G.logs[1]:find("Base.RadioBlack replaced by Base.HamRadio1", 1, true),
           "journal : " .. tostring(G.logs[1]))
    G.init()                                   -- chargement suivant
    expect(G.completes == 1 and #G.made == 1, "radio donnée deux fois")
end)

case("radio amateur de l'armée posée par un joueur : gardée", function()
    local G = newGame("server", { item = "Base.HamRadio2" })
    G.init()
    noFault(G)
    expect(G.item():getFullType() == "Base.HamRadio2" and G.completes == 0, "HamRadio2 remplacée")
end)

case("radio enlevée par un joueur avant la 0.6.1 : pas rendue", function()
    local G = newGame("server")
    G.init()
    noFault(G)
    expect(G.item() == nil and #G.made == 0, "radio rendue")
end)

case("radio amateur enlevée après le remplacement : ne revient pas", function()
    local G = newGame("server", { item = "Base.RadioRed" })
    G.init()
    G.part:setInventoryItem(nil)               -- démontée (ISUninstallVehiclePart)
    G.init()
    noFault(G)
    expect(G.item() == nil and #G.made == 1, "la radio est revenue")
end)

case("jeu d'un joueur : ne fait rien (le serveur remplace et envoie)", function()
    local G = newGame("client", { item = "Base.RadioBlack" })
    G.init()
    noFault(G)
    expect(G.item():getFullType() == "Base.RadioBlack" and #G.made == 0, "radio changée chez un joueur")
end)

case("solo : radio amateur réglée, rien envoyé par le mod", function()
    local G = newGame("solo", { item = "Base.RadioBlack" })
    G.init()
    noFault(G)
    expect(G.item():getFullType() == "Base.HamRadio1" and G.completes == 1, "pas de radio amateur en solo")
    G.init()
    expect(G.completes == 1 and #G.made == 1, "solo : radio donnée deux fois")
end)

case("repli sans Vehicles.InstallComplete.Radio : objet posé, envoyé par le serveur seulement", function()
    local S = newGame("server", { item = "Base.RadioBlack", noInstallComplete = true })
    S.init()
    noFault(S)
    expect(S.item():getFullType() == "Base.HamRadio1" and S.sent[1] == "item", "serveur : pas posé ou pas envoyé")
    local P = newGame("solo", { item = "Base.RadioBlack", noInstallComplete = true })
    P.init()
    noFault(P)
    expect(P.item():getFullType() == "Base.HamRadio1" and #P.sent == 0, "solo : pas posé, ou envoyé")
end)

case("accepts : la liste itemType de la pièce, rien d'autre", function()
    local G = newGame("server")
    for _, t in ipairs(HAM_TYPES) do expect(G.H.accepts(G.part, newItem(t)), t .. " refusée") end
    for _, t in ipairs({ "Base.RadioBlack", "Base.RadioRed", "Base.RadioMakeShift", "Base.WalkieTalkie5" }) do
        expect(not G.H.accepts(G.part, newItem(t)), t .. " acceptée")
    end
    expect(not G.H.accepts(nil, newItem("Base.HamRadio1")) and not G.H.accepts(G.part, nil), "nil accepté")
end)

case("giveState : le vieux poste FM ne va pas sur la radio amateur du tracteur neuf", function()
    local H = newGame("server").H
    local giveState = loadGiveState(H)
    local ham = newItem("Base.HamRadio1")
    local bat = newItem("Base.CarBattery1")
    local T = newTractor({ Radio = ham, Battery = newItem("Base.CarBattery2") })
    giveState(T.v, oldState({ { "Radio", newItem("Base.RadioBlack") }, { "Battery", bat } }))
    expect(T.parts.Radio:getInventoryItem() == ham, "poste FM recopié sur la radio amateur")
    expect(T.parts.Battery:getInventoryItem() == bat, "les autres pièces ne sont plus recopiées")
    local T2 = newTractor({ Radio = ham })
    local mine = newItem("Base.HamRadio2")
    giveState(T2.v, oldState({ { "Radio", mine } }))
    expect(T2.parts.Radio:getInventoryItem() == mine, "radio amateur du vieux tracteur pas recopiée")
    local T3 = newTractor({ Radio = ham })
    giveState(T3.v, oldState({ { "Radio", nil } }))
    expect(T3.parts.Radio:getInventoryItem() == nil, "radio enlevée sur le vieux : rendue sur le neuf")
end)

case("giveState : l'état des pièces sans objet (moteur, chauffage) passe au neuf ; pas celui d'une pièce démontée", function()
    -- banc en jeu du 17/12/2026 : monde de la 0.5.12 rechargé en 0.6.1, moteur du vieux tracteur à 63, le neuf à 100
    local giveState = loadGiveState(newGame("server").H)
    local T = newTractor({ Battery = newItem("Base.CarBattery2") }, { Engine = true, Heater = true })
    giveState(T.v, oldState({ { "Battery", newItem("Base.CarBattery1"), 55 }, { "Engine", nil, 63 }, { "Heater", nil, 40 } }))
    expect(T.cond.Engine == 63, "moteur : état " .. tostring(T.cond.Engine) .. " au lieu de 63")
    expect(T.cond.Heater == 40, "chauffage : état " .. tostring(T.cond.Heater) .. " au lieu de 40")
    expect(T.cond.Battery == 55, "batterie : état " .. tostring(T.cond.Battery))
    expect(T.sentCond.Engine and T.sentCond.Heater and T.sentCond.Battery, "état pas envoyé")
    local T2 = newTractor({ Battery = newItem("Base.CarBattery2") })
    giveState(T2.v, oldState({ { "Battery", nil, 12 } }))
    expect(T2.parts.Battery:getInventoryItem() == nil, "batterie démontée : rendue")
    expect(T2.cond.Battery == nil and not T2.sentCond.Battery, "état recopié sur une pièce démontée")
end)

case("script : gabarit Radio_HAM et pièce Radio du tracteur (create, init, update)", function()
    local text = stripComments(SRC.script)
    local tractor = block(text, "vehicle%s+KV_ArmyTractor%s*{")
    expect(tractor ~= nil, "véhicule KV_ArmyTractor introuvable")
    expect(tractor:find("template%s*=%s*Radio_HAM%s*,"), "gabarit Radio_HAM absent")
    expect(not tractor:find("template%s*=%s*Radio%s*,"), "gabarit Radio (poste FM) encore là")
    local p = block(tractor, "part%s+Radio%s*{")
    expect(p ~= nil, "pièce Radio absente")
    expect(p:find("create%s*=%s*Vehicles%.Create%.Radio_HAM%s*,"), "create")
    expect(p:find("init%s*=%s*KnoxVisitor%.ConvoyHam%.init%s*,"), "init")
    expect(p:find("update%s*=%s*Vehicles%.Update%.Radio%s*,"), "update (batterie, réglages de l'appareil)")
    expect(not p:find("itemType"), "liste d'objets changée : la radio de l'armée ne se poserait plus")
end)

case("jeu : la radio que pose Radio_HAM va jusqu'à 243,0 MHz", function()
    local tpl = readMaybe(GAME .. "/scripts/generated/vehicles/template_radio_HAM.txt")
    local items = readMaybe(GAME .. "/scripts/generated/items/radio.txt")
    local vl = readMaybe(GAME .. "/lua/server/Vehicles/Vehicles.lua")
    if not (tpl and items and vl) then print("    (jeu absent : cas sauté)"); return end
    expect(tpl:find("itemType%s*=%s*Base%.HamRadio1;Base%.HamRadio2;Base%.HamRadioMakeShift"), "liste du gabarit changée")
    expect(vl:find("function Vehicles.Create.Radio_HAM", 1, true) and vl:find("function Vehicles.InstallComplete.Radio", 1, true),
           "fonctions du jeu absentes")
    local ham = block(items, "item%s+HamRadio1%s*{")
    expect(ham ~= nil, "HamRadio1 absente du jeu")
    local lo, hi = tonumber(ham:match("MinChannel%s*=%s*(%d+)")), tonumber(ham:match("MaxChannel%s*=%s*(%d+)"))
    expect(lo and hi and lo <= 243000 and hi >= 243000, "HamRadio1 ne va pas jusqu'à 243,0 MHz")
    expect(tonumber(ham:match("TransmitRange%s*=%s*(%d+)")) == 7500, "portée de HamRadio1 changée")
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
    { "radio changée chez un joueur", "lua", "    if isClient() then return end\n", "" },
    { "radio rendue après un démontage", "lua", "    if old == nil then return end", "" },
    { "radio amateur remplacée aussi", "lua", "    if H.accepts(part, old) then return end", "" },
    { "autre radio donnée", "lua", 'H.ITEM = "Base.HamRadio1"', 'H.ITEM = "Base.HamRadio2"' },
    { "appareil pas réglé", "lua", 'Vehicles.InstallComplete ~= nil and type(Vehicles.InstallComplete.Radio) == "function"', "false" },
    { "réglé avant la pose", "lua", "    part:setInventoryItem(item)\n    if Vehicles", "    if Vehicles" },
    { "repli : envoyé en solo", "lua", "    elseif isServer() then\n", "    else\n" },
    { "accepts : tout", "lua", "        if types:get(i) == full then return true end", "        return true" },
    { "accepts : rien", "lua", "        if types:get(i) == full then return true end", "" },
    { "giveState : poste FM recopié", "site", " and not ham.accepts(part, e.item) then", " and false then" },
    { "giveState : rien recopié pour la radio", "site", " and not ham.accepts(part, e.item) then", " then" },
    { "giveState : état du moteur perdu (0.6.1)", "site", "if e.item ~= nil or types == nil or types:isEmpty() then", "if e.item ~= nil then" },
    { "giveState : état recopié sur une pièce démontée", "site", "if e.item ~= nil or types == nil or types:isEmpty() then", "if true then" },
    { "script : gabarit FM", "script", "        template = Radio_HAM,\n", "        template = Radio,\n" },
    { "script : sans init", "script", "                init = KnoxVisitor.ConvoyHam.init,\n", "" },
    { "script : sans update", "script", "                init = KnoxVisitor.ConvoyHam.init,\n                update = Vehicles.Update.Radio,\n",
      "                init = KnoxVisitor.ConvoyHam.init,\n" },
    { "script : create FM", "script", "                create = Vehicles.Create.Radio_HAM,\n                init = KnoxVisitor.ConvoyHam",
      "                create = Vehicles.Create.Radio,\n                init = KnoxVisitor.ConvoyHam" },
}

print("== test_radio : radio amateur du M1070 (KV_ConvoyHam.lua, giveState, KV_Convoy.txt, jeu)")
local fails = runAll(false)
if fails > 0 then
    print("test_radio : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_radio : " .. #CASES .. " cas OK")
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
