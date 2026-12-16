-- Knox Visitor 0.5.0 : la balise de détresse du copilote, côté joueur : le « chaud et froid ». Partie commune :
-- shared/KnoxVisitor/KV_Beacon.lua ; le serveur : server/KnoxVisitor/KV_BeaconServer.lua.
--
-- Un joueur dont une radio est allumée et réglée sur 243,0 MHz (dans son inventaire ou en main : objets « Radio » ; ou
-- une radio posée à 3 cases au plus : objets IsoWaveSignal, sauf les télés ; ou, depuis la 0.6.1, la radio de bord du
-- véhicule où il est assis : pièce « Radio », comme la radio amateur du tracteur du convoi) voit un bip au-dessus de sa
-- tête (IsoGameCharacter.addLineChatElement(texte, r, v, b) -> ChatElement.addChatLine : affichage local, rien n'est
-- envoyé) et entend un petit bip pour lui seul (émetteur libre du monde, playSoundImpl(nom, false, nil) : la méthode du
-- bourdonnement de la Lame, KV_BladeClient.lua, vérifiée en jeu). Plus il est près de la balise, plus le bip est serré,
-- clair et fort (KnoxVisitor.Beacon.LEVELS). Pas de direction, seulement la force. Un bip par période (3,5 à 6 secondes
-- réelles selon la distance) et par joueur : jamais plus.
--
-- La place de la balise vient du serveur : en multijoueur, la commande « beaconState » (à chaque changement, et en
-- réponse à « beaconHello », envoyé à l'arrivée puis toutes les 30 secondes tant que rien n'est reçu) ; en solo, le
-- jeu du joueur fait aussi le serveur : lecture directe (KnoxVisitor.Beacon.server.state).
-- Kahlua : pas de next(), pas de goto, pas de math.random ; chaînes ASCII seulement.

require "KnoxVisitor/KV_Beacon"

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local B = KV.Beacon

local C = {}
B.client = C

C.TICK_MS = 1000           -- un contrôle par seconde réelle au plus
C.HELLO_MS = 30000         -- multijoueur : nouvelle demande tant que le serveur n'a rien répondu
C.RANGE = 3                -- radios posées : 3 cases autour du joueur, à son étage
C.VEHICLE_PART = "Radio"   -- 0.6.1 : la pièce radio d'un véhicule (gabarits Radio et Radio_HAM du jeu)
C.SOUND = "KV_BeaconBeep"  -- media/scripts/KnoxVisitor/KV_BeaconSounds.txt
C.MODULE = KV.MODULE or "KnoxVisitor"

C.state = nil              -- multijoueur : le dernier état reçu { on, x, y, seq }
C.nextCheck = nil
C.helloAt = nil
C.nextBeep = {}            -- par joueur local (numéro) : heure du prochain bip

-- L'état de la balise vu par ce jeu, ou nil. En solo, lu chez le serveur du même jeu (une erreur ne doit pas casser
-- OnTick : rien ce coup-ci).
function C.currentState()
    if isClient() then return C.state end
    local srv = B.server
    if not (srv and type(srv.state) == "function") then return nil end
    local ok, st = pcall(srv.state)
    if ok then return st end
    return nil
end

-- Un appareil allumé, réglé sur 243,0 MHz, et pas une télé.
function C.tuned(dd)
    return dd ~= nil and dd:getIsTurnedOn() and not dd:getIsTelevision() and dd:getChannel() == B.FREQ
end

-- Le joueur écoute-t-il la balise ?
function C.listening(player)
    local inv = player:getInventory()
    local items = inv and inv:getItems()
    if items then
        for i = 0, items:size() - 1 do
            local it = items:get(i)
            if instanceof(it, "Radio") and C.tuned(it:getDeviceData()) then return true end
        end
    end
    -- 0.6.1 : la radio de bord du véhicule où le joueur est assis (conducteur ou passager), si elle est posée ; le jeu
    -- envoie son réglage à tous les jeux (DeviceData.transmitDeviceDataState). Radio amateur du tracteur du convoi
    -- (shared/KnoxVisitor/KV_ConvoyHam.lua), ou de tout véhicule qui en a une (police, pompiers, garde forestier).
    local veh = player:getVehicle()
    if veh ~= nil then
        local part = veh:getPartById(C.VEHICLE_PART)
        if part ~= nil and part:getInventoryItem() ~= nil and C.tuned(part:getDeviceData()) then return true end
    end
    local cell = getCell()
    local px, py, pz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    for dy = -C.RANGE, C.RANGE do
        for dx = -C.RANGE, C.RANGE do
            local sq = cell:getGridSquare(px + dx, py + dy, pz)
            if sq then
                local objs = sq:getObjects()
                for i = 0, objs:size() - 1 do
                    local o = objs:get(i)
                    if instanceof(o, "IsoWaveSignal") and C.tuned(o:getDeviceData()) then return true end
                end
            end
        end
    end
    return false
end

-- Le petit bip, pour ce joueur seul.
function C.beep(player, volume)
    local e = getWorld():getFreeEmitter(player:getX(), player:getY(), player:getZ())
    if not e then return end
    local id = e:playSoundImpl(C.SOUND, false, nil)
    if id and id ~= 0 then e:setVolume(id, volume) end
end

-- Un joueur local : un bip si sa période est passée et s'il écoute. Rend le niveau affiché, ou nil.
function C.serve(player, num, st, now)
    local due = C.nextBeep[num]
    if due and now < due then return nil end
    if not C.listening(player) then return nil end
    local dx, dy = player:getX() - st.x, player:getY() - st.y
    local lv = B.level(math.sqrt(dx * dx + dy * dy))
    local L = B.LEVELS[lv]
    player:addLineChatElement(getText(L.text), L.color[1], L.color[2], L.color[3])
    C.beep(player, L.volume)
    C.nextBeep[num] = now + L.period
    return lv
end

function C.hello(now)
    if C.helloAt and now < C.helloAt then return end
    local p = getSpecificPlayer(0)
    if not p then return end
    C.helloAt = now + C.HELLO_MS
    sendClientCommand(p, C.MODULE, B.CMD_HELLO, {})
end

function C.tick()
    local now = getTimestampMs()
    if C.nextCheck and now < C.nextCheck then return end
    C.nextCheck = now + C.TICK_MS
    if isClient() and C.state == nil then C.hello(now) end
    local st = C.currentState()
    if not st or not st.on or not st.x or not st.y then return end
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p and not p:isDead() then C.serve(p, i, st, now) end
    end
end

-- Multijoueur : l'état envoyé par le serveur ; un état plus ancien (seq plus petit) est ignoré.
function C.onServerCommand(module, command, args)
    if module ~= C.MODULE or command ~= B.CMD_STATE or type(args) ~= "table" then return end
    local seq = tonumber(args.seq) or 0
    if C.state and seq < (C.state.seq or 0) then return end
    C.state = { on = args.on == true, x = tonumber(args.x), y = tonumber(args.y), seq = seq }
end

Events.OnTick.Add(C.tick)
Events.OnServerCommand.Add(C.onServerCommand)
