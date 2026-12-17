-- Banc hors jeu du gyrophare sans sirène du tracteur M1070 (Knox Visitor 0.6.1) :
--   server/KnoxVisitor/KV_ConvoySirenServer.lua   la sirène d'un tracteur remise à 0 par le serveur ;
--   client/KnoxVisitor/KV_ConvoyLightbarClient.lua la fenêtre « Contrôle des gyrophares » sans boutons de sirène dans
--                                                  le tracteur, inchangée dans les autres véhicules ;
--   lua/shared/Translate/*/IG_UI.json              « Pas de sirène sur ce camion. » dans les 9 langues du mod.
-- Pourquoi : la sirène d'un véhicule sans soundSiren ne fait aucun bruit mais attire les zombies (banc du 17/12/2026).
--
-- Le jeu est remplacé par de faux objets STRICTS (une méthode ou une globale absente plante avec son nom), d'après le
-- jeu 42.23 : server/Vehicles/VehicleCommands.lua (Commands.setLightbarSirenMode : setLightbarSirenMode puis
-- setSirenStartTime, gestionnaire OnClientCommand du module « vehicle ») ; client/Vehicles/ISUI/ISLightbarUI.lua
-- (createChildren, prerender, boutons btn_snd*, lightsKnob, close, insertNewLineOfButtons) ;
-- client/ISUI/ISPanelJoypad.lua (joypadButtonsY, prerender).
--
-- Usage (Lua 5.4 ou 5.5, depuis la racine du dépôt) :
--   lua dev/test_sirene.lua [dossier media du mod]               tous les cas
--   lua dev/test_sirene.lua [dossier media] --mutations          chaque version cassée doit faire échouer le banc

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
    server = readAll(MEDIA .. "/lua/server/KnoxVisitor/KV_ConvoySirenServer.lua"),
    client = readAll(MEDIA .. "/lua/client/KnoxVisitor/KV_ConvoyLightbarClient.lua"),
}
for _, l in ipairs(LANGS) do ORIG["tr_" .. l] = readAll(MEDIA .. "/lua/shared/Translate/" .. l .. "/IG_UI.json") end
local SRC = ORIG

local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end
local function expect(cond, msg) if not cond then error(msg, 2) end end

local function strict(name, t)
    return setmetatable(t, { __index = function(_, k) error(name .. " : absent " .. tostring(k), 2) end })
end

-- Environnement d'un fichier du mod : une globale absente plante, sauf KnoxVisitor (nil au premier chargement).
local function modEnv(name, t)
    return setmetatable(t, { __index = function(_, k)
        if k == "KnoxVisitor" then return nil end
        error(name .. " : globale absente " .. tostring(k), 2)
    end })
end

local function newEvents()
    local E = { handlers = {} }
    local function ev(name)
        E.handlers[name] = {}
        return strict("Events." .. name, { Add = function(f) table.insert(E.handlers[name], f) end })
    end
    E.Events = strict("Events", { OnClientCommand = ev("OnClientCommand"), OnTick = ev("OnTick") })
    return E
end

local function loadInto(src, chunk, env)
    local f = assert(load(src, "=" .. chunk, "t", env))
    return f()
end

-- ---------------------------------------------------------------- serveur
local function newVehicle(script)
    local v = { siren = 0, lights = 0, sets = 0 }
    return strict("BaseVehicle", {
        state = v,
        getScriptName = function() return script end,
        getLightbarSirenMode = function() return v.siren end,
        setLightbarSirenMode = function(_, m) v.siren = m; v.sets = v.sets + 1 end,
        getLightbarLightsMode = function() return v.lights end,
        setLightbarLightsMode = function(_, m) v.lights = m end,
        setSirenStartTime = function() end,
    })
end

local function newPlayer(vehicle)
    return strict("IsoPlayer", { getVehicle = function() return vehicle end })
end

-- kind : "server", "client", "solo" ; gameFirst : le gestionnaire du jeu ajouté avant celui du mod (ordre réel)
local function newServer(kind, gameFirst)
    local E = newEvents()
    local G = { E = E }
    local function gameHandler(module, command, player, args)
        if module ~= "vehicle" then return end
        local v = player:getVehicle()
        if not v then return end
        local mode = tonumber(args.mode)
        if command == "setLightbarSirenMode" then
            v:setLightbarSirenMode(mode)
            v:setSirenStartTime(0)
        elseif command == "setLightbarLightsMode" then
            v:setLightbarLightsMode(mode)
        end
    end
    if gameFirst ~= false then E.Events.OnClientCommand.Add(gameHandler) end
    G.env = modEnv("_ENV serveur", {
        isClient = function() return kind == "client" end,
        isServer = function() return kind == "server" end,
        Events = E.Events, ipairs = ipairs,
    })
    G.load = function() loadInto(SRC.server, "KV_ConvoySirenServer.lua", G.env) end
    G.load()
    if gameFirst == false then E.Events.OnClientCommand.Add(gameHandler) end
    G.command = function(player, command, mode)
        for _, f in ipairs(E.handlers.OnClientCommand) do f("vehicle", command, player, { mode = mode }) end
    end
    G.tick = function() for _, f in ipairs(E.handlers.OnTick) do f() end end
    return G
end

case("serveur dédié : la sirène du tracteur revient à 0 dans le même échange (gestionnaire du jeu avant)", function()
    local G = newServer("server")
    local t = newVehicle("Base.KV_ArmyTractor")
    for _, m in ipairs({ 1, 2, 3 }) do
        G.command(newPlayer(t), "setLightbarSirenMode", m)
        expect(t.state.siren == 0, "mode " .. m .. " : sirène " .. t.state.siren .. " avant le tick")
    end
end)

case("ordre inverse (gestionnaire du mod avant celui du jeu) : sirène à 0 au tick suivant", function()
    local G = newServer("server", false)
    local t = newVehicle("Base.KV_ArmyTractor")
    G.command(newPlayer(t), "setLightbarSirenMode", 2)
    expect(t.state.siren == 2, "le faux jeu n'a pas posé le mode (banc faux)")
    G.tick()
    expect(t.state.siren == 0, "sirène " .. t.state.siren .. " après le tick")
    G.tick()
    expect(t.state.siren == 0, "sirène remise après un second tick")
end)

case("solo (ni serveur ni joueur) : même chose", function()
    local G = newServer("solo")
    local t = newVehicle("Base.KV_ArmyTractor")
    G.command(newPlayer(t), "setLightbarSirenMode", 1)
    expect(t.state.siren == 0, "sirène " .. t.state.siren)
end)

case("jeu d'un joueur : rien d'ajouté (le serveur décide)", function()
    local G = newServer("client")
    expect(#G.E.handlers.OnClientCommand == 1, "gestionnaire ajouté chez un joueur")
    expect(#G.E.handlers.OnTick == 0, "tick ajouté chez un joueur")
end)

case("police, rangers : la sirène des autres véhicules ne change pas", function()
    local G = newServer("server")
    local v = newVehicle("Base.CarLightsPolice")
    G.command(newPlayer(v), "setLightbarSirenMode", 3)
    G.tick()
    expect(v.state.siren == 3, "sirène d'une voiture de police coupée")
end)

case("les feux du tracteur ne changent pas ; aucune écriture quand la sirène est déjà à 0", function()
    local G = newServer("server")
    local t = newVehicle("Base.KV_ArmyTractor")
    G.command(newPlayer(t), "setLightbarLightsMode", 2)
    G.tick()
    expect(t.state.lights == 2, "feux " .. t.state.lights)
    G.command(newPlayer(t), "setLightbarSirenMode", 0)
    local before = t.state.sets
    G.tick()
    expect(t.state.sets == before, "setLightbarSirenMode appelé sur une sirène déjà à 0")
end)

case("joueur à pied, joueur absent, autre module : rien, sans erreur", function()
    local G = newServer("server")
    G.command(newPlayer(nil), "setLightbarSirenMode", 1)
    G.E.handlers.OnClientCommand[2]("vehicle", "setLightbarSirenMode", nil, { mode = 1 })   -- celui du mod seul
    local t = newVehicle("Base.KV_ArmyTractor")
    t.state.siren = 1
    for _, f in ipairs(G.E.handlers.OnClientCommand) do f("KnoxVisitor", "setLightbarSirenMode", newPlayer(t), {}) end
    G.tick()
    expect(t.state.siren == 1, "commande d'un autre module prise pour celle du jeu")
end)

case("deux chargements du fichier serveur : un seul gestionnaire et un seul tick", function()
    local G = newServer("server")
    G.load()
    expect(#G.E.handlers.OnClientCommand == 2, "gestionnaires : " .. #G.E.handlers.OnClientCommand .. " (jeu + mod attendus)")
    expect(#G.E.handlers.OnTick == 1, "ticks : " .. #G.E.handlers.OnTick)
end)

-- ---------------------------------------------------------------- fenêtre
local function newButton(name)
    local b = { visible = true }
    return strict("ISButton " .. name, { state = b, setVisible = function(_, v) b.visible = v end })
end

local function newClient(script)
    local C = { gameCreate = 0, gamePrerender = 0, drawn = {}, rects = 0 }
    local UI = {}
    UI.createChildren = function(self)
        C.gameCreate = C.gameCreate + 1
        self.btn_sndStandby, self.btn_sndYelp = newButton("standby"), newButton("yelp")
        self.btn_sndWall, self.btn_sndAlarm = newButton("wall"), newButton("alarm")
        self.close = newButton("close")
        self.lightsKnob = strict("ISKnob", {
            value = 0, dragging = false,
            getValue = function(k) return k.value end,
            setKnobPosition = function(k, v) k.value = v end,
        })
        self:insertNewLineOfButtons(self.btn_sndStandby, self.btn_sndYelp, self.lightsKnob)
        self:insertNewLineOfButtons(self.btn_sndWall, self.btn_sndAlarm, self.lightsKnob)
        self:insertNewLineOfButtons(self.close)
    end
    UI.prerender = function() C.gamePrerender = C.gamePrerender + 1 end
    C.UI = UI
    local panel = strict("ISPanelJoypad", { prerender = function() C.panel = (C.panel or 0) + 1 end })
    C.env = modEnv("_ENV jeu", {
        require = function() end, ISLightbarUI = UI, ISPanelJoypad = panel, ipairs = ipairs,
        getText = function(k) return "<" .. k .. ">" end,
        UIFont = strict("UIFont", { Small = "small", Medium = "medium" }),
    })
    C.load = function() loadInto(SRC.client, "KV_ConvoyLightbarClient.lua", C.env) end
    C.load()
    C.window = function()
        local vehicle = newVehicle(script)
        vehicle.state.lights = 2
        local w = { vehicle = vehicle, joypadButtonsY = {}, backgroundColor = { a = 1 } }
        w.insertNewLineOfButtons = function(self, ...) table.insert(self.joypadButtonsY, { ... }) end
        w.getWidth = function() return 430 end
        w.drawTextCentre = function(_, text) table.insert(C.drawn, text) end
        w.drawRect = function() C.rects = C.rects + 1 end
        setmetatable(w, { __index = UI })
        return w
    end
    return C
end

case("fenêtre dans le tracteur : 4 boutons de sirène cachés, manette = molette puis Fermer", function()
    local C = newClient("Base.KV_ArmyTractor")
    local w = C.window()
    w:createChildren()
    expect(C.gameCreate == 1, "createChildren du jeu appelé " .. C.gameCreate .. " fois")
    for _, k in ipairs({ "btn_sndStandby", "btn_sndYelp", "btn_sndWall", "btn_sndAlarm" }) do
        expect(w[k].state.visible == false, k .. " encore visible")
    end
    expect(w.close.state.visible, "bouton Fermer caché")
    expect(#w.joypadButtonsY == 2, "lignes de manette : " .. #w.joypadButtonsY)
    expect(w.joypadButtonsY[1][1] == w.lightsKnob and #w.joypadButtonsY[1] == 1, "1re ligne : pas la molette seule")
    expect(w.joypadButtonsY[2][1] == w.close and #w.joypadButtonsY[2] == 1, "2e ligne : pas Fermer seul")
end)

case("fenêtre dans le tracteur : titre et « pas de sirène », ni voyant ni nom de sirène, molette sur le mode lu", function()
    local C = newClient("Base.KV_ArmyTractor")
    local w = C.window()
    w:createChildren()
    w:prerender()
    expect(C.gamePrerender == 0, "prerender du jeu appelé (il dessine les voyants de sirène)")
    expect(C.panel == 1, "fond du panneau pas dessiné")
    local seen = table.concat(C.drawn, " ")
    expect(seen:find("<IGUI_VehicleLightbar_Title>", 1, true), "titre absent")
    expect(seen:find("<IGUI_KV_NoSiren>", 1, true), "ligne « pas de sirène » absente")
    expect(not seen:find("STANDBY", 1, true) and not seen:find("ALARM", 1, true), "nom de bouton de sirène dessiné")
    expect(C.rects == 0, "voyant de sirène dessiné")
    expect(w.lightsKnob.value == 2, "molette pas replacée sur le mode des feux")
    expect(w.backgroundColor.a == 0.7, "fond pas réglé comme le jeu")
end)

case("fenêtre dans une voiture de police : celle du jeu, inchangée", function()
    local C = newClient("Base.CarLightsPolice")
    local w = C.window()
    w:createChildren()
    w:prerender()
    expect(w.btn_sndAlarm.state.visible and w.btn_sndStandby.state.visible, "bouton de sirène caché")
    expect(#w.joypadButtonsY == 3, "manette changée : " .. #w.joypadButtonsY .. " lignes")
    expect(C.gamePrerender == 1, "prerender du jeu pas appelé")
    expect(#C.drawn == 0, "texte du mod dessiné")
end)

case("deux chargements du fichier client : fonctions du jeu enveloppées une seule fois", function()
    local C = newClient("Base.KV_ArmyTractor")
    C.load()
    local w = C.window()
    w:createChildren()
    expect(C.gameCreate == 1, "createChildren du jeu appelé " .. C.gameCreate .. " fois")
end)

case("« Pas de sirène sur ce camion. » dans les 9 langues", function()
    for _, l in ipairs(LANGS) do
        local v = SRC["tr_" .. l]:match('"IGUI_KV_NoSiren"%s*:%s*"([^"]+)"')
        expect(v and #v > 3, "IGUI_KV_NoSiren absent en " .. l)
    end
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
    { "serveur : chez un joueur aussi", "server", "if isClient() then return end\n", "" },
    { "serveur : pas remis à 0 tout de suite", "server", "    SS.silence(vehicle)\n    SS.pending", "    SS.pending" },
    { "serveur : pas revu au tick", "server", "    SS.pending[#SS.pending + 1] = vehicle\n", "" },
    { "serveur : tick vide", "server", "    for i = 1, #list do SS.silence(list[i]) end\n", "" },
    { "serveur : tous les véhicules", "server", "    return vehicle ~= nil and vehicle:getScriptName() == SS.TRACTOR", "    return vehicle ~= nil" },
    { "serveur : mauvais nom de tracteur", "server", 'SS.TRACTOR = "Base.KV_ArmyTractor"', 'SS.TRACTOR = "KV_ArmyTractor"' },
    { "serveur : écrit même à 0", "server", " or vehicle:getLightbarSirenMode() == 0 then return false end", " then return false end" },
    { "serveur : coupe aussi les feux", "server", 'SS.MODULE, SS.COMMAND = "vehicle", "setLightbarSirenMode"', 'SS.MODULE, SS.COMMAND = "vehicle", "setLightbarLightsMode"' },
    { "serveur : autre module accepté", "server", "    if module ~= SS.MODULE or command", "    if command" },
    { "serveur : ajouté deux fois", "server", "if not SS.installed then", "if true then" },
    { "serveur : joueur nil", "server", " or player == nil then return end", " then return end" },
    { "fenêtre : un bouton oublié", "client", '"btn_sndWall", ', "" },
    { "fenêtre : boutons pas cachés", "client", "        if button then button:setVisible(false) end\n", "" },
    { "fenêtre : manette inchangée", "client", "    ui.joypadButtonsY = {}\n", "" },
    { "fenêtre : prerender du jeu toujours", "client", "    if not LU.isTractor(ui) then return LU.gamePrerender(ui) end", "    do return LU.gamePrerender(ui) end" },
    { "fenêtre : pas de ligne « pas de sirène »", "client", '    ui:drawTextCentre(getText("IGUI_KV_NoSiren")', '    local _ = (getText("IGUI_KV_NoSiren")' },
    { "fenêtre : molette figée", "client", "        ui.lightsKnob:setKnobPosition(lights)\n", "" },
    { "fenêtre : tous les véhicules", "client", "    return vehicle ~= nil and vehicle:getScriptName() == LU.TRACTOR", "    return vehicle ~= nil" },
    { "fenêtre : enveloppée deux fois", "client", "if not LU.installed then", "if true then" },
    { "fenêtre : sans fond", "client", "    ISPanelJoypad.prerender(ui)\n", "" },
    { "traduction absente (CN)", "tr_CN", '"IGUI_KV_NoSiren"', '"IGUI_KV_NoSirenX"' },
}

print("== test_sirene : gyrophare sans sirène du M1070 (KV_ConvoySirenServer.lua, KV_ConvoyLightbarClient.lua, Translate)")
local fails = runAll(false)
if fails > 0 then
    print("test_sirene : " .. fails .. " cas en échec")
    os.exit(1)
end
print("test_sirene : " .. #CASES .. " cas OK")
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
