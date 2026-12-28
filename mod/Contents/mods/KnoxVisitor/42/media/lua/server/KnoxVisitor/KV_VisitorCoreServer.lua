-- Knox Visitor 0.1 (lot « coeur ») : le serveur garde le Coeur du Visiteur plein, neuf et sans fumées (serveur et solo).
--
-- En multijoueur, les fichiers de server/ tournent aussi chez les joueurs : ce fichier s'arrête tout de suite chez
-- eux. Le serveur décide de tout ; les joueurs ne font qu'afficher.
--
-- Ce que fait le jeu (42.22.2, détails dans docs/coeur.md) :
--   - IsoGenerator.update (serveur ou solo) brûle chaque heure (0,02 + appareils) x GeneratorFuelConsumption litres,
--     use l'état, et rend le bâtiment toxique (setToxic) s'il est allumé à l'intérieur ; une longue absence est
--     rattrapée d'un coup et peut le vider et l'éteindre ;
--   - setFuel, setCondition, setActivated, setToxic envoient chacun un paquet : on ne les appelle que si la valeur
--     change ; setTotalPowerUsing ne fait que changer le champ (pas de paquet) ;
--   - les coeurs chargés sont dans getCell():getProcessIsoObjects() (IsoGenerator.addToWorld) ;
--   - OnObjectAboutToBeRemoved est lancé avant qu'un objet du monde soit enlevé (IsoGridSquare.RemoveTileObject en
--     solo, RemoveItemFromSquarePacket.removeItemFromMap sur un serveur), feu compris (IsoGridSquare.BurnWalls).
--
-- Toutes les 10 minutes de jeu, pour chaque coeur chargé :
--   1. chien de garde : s'il était allumé (KV_on) et que le jeu l'a éteint vide ou cassé, il est rallumé ;
--      s'il est éteint avec de l'énergie, c'est le joueur : KV_on est effacé ;
--   2. charge comptée à 0 (setTotalPowerUsing) : le calcul par heure ne brûle plus rien ;
--   3. plein (10 L) et état 100, seulement si besoin.
-- Fumées (0.5.12, voir aussi shared/KnoxVisitor/KV_VisitorCore.lua) :
--   1. le jeu ne les pose plus à l'heure pleine : la case de chaque coeur allumé est marquée « extérieur » de
--      EveryHours jusqu'à deux ticks plus tard (masque horaire, plus bas) ;
--   2. celles qui viendraient quand même (allumage, rallumage, rattrapage au chargement) sont effacées
--      (setToxic(false)) dès qu'un joueur allume un coeur (ISActivateGenerator.complete), au rallumage, à chaque tick
--      et chaque minute, sauf si un vrai générateur à essence tourne aussi dans le bâtiment ;
--   3. chaque personnage est protégé juste avant sa mise à jour (OnPlayerUpdate, fichier partagé).
-- Sur un serveur, le 3 ne vaut que dans le jeu de chaque joueur : le serveur ne lance pas OnPlayerUpdate, et sa
-- copie du joueur, qu'il blesse lui-même, a perdu 11,9 points au haut du torse à chaque heure pleine (le serveur
-- n'efface qu'à la fin du tick), jusqu'à la mort (42.23.0, 15/12/2026, vitesse 40). D'où le 1.
-- Feu : le coeur ne brûle pas. Si le jeu l'enlève (feu, ou toute autre cause que le ramassage), le serveur le note
-- dans le ModData global « KnoxVisitor_Core » et le repose sur sa case une fois le feu éteint, débranché et éteint.

if isClient() then return end

require "KnoxVisitor/KV_VisitorCore"

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
local Core = KV.Core

Core.GLOBAL = "KnoxVisitor_Core"
Core.FUEL_EPS = 0.0001
Core.DEBUG_COMMAND = "coreDebug"
Core.DEBUG_REPLY = "coreDebugDone"

local log = Core.log

local function globalData()
    return ModData.getOrCreate(Core.GLOBAL)
end

-- Entretien d'un coeur. Retourne le nombre d'appels qui envoient un paquet.
function Core.service(gen)
    local md = gen:getModData()
    local sent = 0
    local fuel, cond = gen:getFuel(), gen:getCondition()
    local restart = false
    if gen:isActivated() then
        if md.KV_on ~= true then md.KV_on = true end
    elseif md.KV_on == true then
        if (fuel <= Core.FUEL_EPS or cond <= 0) and gen:isConnected() then
            restart = true
        else
            md.KV_on = nil
        end
    end
    if gen:getTotalPowerUsing() > 0 then gen:setTotalPowerUsing(0) end
    if fuel < Core.MAX_FUEL - Core.FUEL_EPS then
        gen:setFuel(Core.MAX_FUEL)
        sent = sent + 1
    end
    if cond < 100 then
        gen:setCondition(100)
        sent = sent + 1
    end
    if restart then
        gen:setActivated(true)
        sent = sent + 1
        local sq = gen:getSquare()
        if Core.clearBuilding(sq:getBuilding()) then sent = sent + 1 end   -- l'allumage rend toxique (0.5.12)
        log(string.format("restarted at %d,%d,%d", sq:getX(), sq:getY(), sq:getZ()))
    end
    return sent
end

function Core.everyTenMinutes()
    Core.restorePending()
    if not Core.enabled() then return end
    local cores = Core.loadedCores()
    for i = 1, #cores do Core.service(cores[i]) end
end

---------------------------------------------------------------------------------------------------
-- Fumées

-- Efface les fumées des bâtiments des coeurs donnés. Retourne le nombre de bâtiments rendus sains.
local function clearAll(cores)
    local seen, n = {}, 0
    for i = 1, #cores do
        local gen = cores[i]
        local sq = gen:getSquare()
        local b = sq ~= nil and sq:getBuilding() or nil
        if b ~= nil and not seen[b] and gen:isActivated() then
            seen[b] = true
            if Core.clearBuilding(b) then n = n + 1 end
        end
    end
    return n
end

-- Chaque minute de jeu : relit les coeurs chargés, puis efface.
function Core.clearFumes()
    if not Core.enabled() then return 0 end
    return clearAll(Core.loadedCores())
end

-- Masque horaire. Le générateur du jeu ne rend son bâtiment toxique que si sa case n'est pas « extérieur »
-- (IsoGenerator.update lit IsoGridSquare.getProperties():has(IsoFlagType.exterior)). Ordre mesuré (solo et serveur) :
-- EveryHours tourne dans l'image N, le générateur passe l'heure dans l'image N+1. La case de chaque coeur allumé
-- d'un bâtiment est marquée « extérieur » à EveryHours, puis rendue deux ticks plus tard : le drapeau n'est plus posé
-- du tout (ni paquet, ni icône, ni blessure, même sur la copie du joueur que tient le serveur).
-- Une case déjà « extérieur » n'est pas touchée. Un vrai générateur garde ses fumées : sa case n'est pas marquée, même
-- s'il la partage avec un coeur (0.7.2 : ses fumées finissaient par disparaître).
Core.MASK_TICKS = 2
Core.masked = {}
Core.maskLeft = 0

function Core.unmaskSquares()
    local n = #Core.masked
    for i = 1, n do Core.masked[i]:getProperties():unset(IsoFlagType.exterior) end
    Core.masked = {}
    Core.maskLeft = 0
    return n
end

-- Un vrai générateur tourne-t-il sur cette case ?
local function smokesOn(sq)
    local objs = sq:getObjects()
    for i = 0, objs:size() - 1 do
        if Core.smokes(objs:get(i)) then return true end
    end
    return false
end

-- Retourne le nombre de cases marquées.
function Core.maskSquares()
    Core.unmaskSquares()
    if not Core.enabled() then return 0 end
    local cores = Core.loadedCores()
    for i = 1, #cores do
        local gen = cores[i]
        local sq = gen:getSquare()
        if gen:isActivated() and sq:getBuilding() ~= nil then
            local props = sq:getProperties()
            if not props:has(IsoFlagType.exterior) and not smokesOn(sq) then
                props:set(IsoFlagType.exterior)
                Core.masked[#Core.masked + 1] = sq
            end
        end
    end
    if #Core.masked > 0 then Core.maskLeft = Core.MASK_TICKS end
    return #Core.masked
end

-- Chaque tick : rend les cases masquées au bon moment, puis efface, pour les coeurs connus seulement (peu
-- nombreux) ; un drapeau posé malgré tout ne survit pas au tick.
function Core.onTick()
    if Core.maskLeft > 0 then
        Core.maskLeft = Core.maskLeft - 1
        if Core.maskLeft == 0 then Core.unmaskSquares() end
    end
    if not Core.enabled() then return 0 end
    return clearAll(Core.known)
end

-- Un joueur allume un coeur (action du jeu ISActivateGenerator, exécutée par le serveur) : le jeu rend le bâtiment
-- toxique tout de suite, le coeur est connu et ses fumées effacées dans la foulée.
function Core.wrapActivateGenerator()
    if ISActivateGenerator == nil or Core.wrappedActivate then return end
    local original = ISActivateGenerator.complete
    ISActivateGenerator.complete = function(self)
        local r = original(self)
        local gen = self.generator
        -- 0.7.2 : noté tout de suite pour le chien de garde (Core.service), pas à la dizaine de minutes suivante : le
        -- joueur parti entre-temps retrouvait son Coeur éteint après une longue absence
        if Core.isCore(gen) then gen:getModData().KV_on = gen:isActivated() == true or nil end
        if Core.enabled() and Core.isCore(gen) and gen:isActivated() then
            Core.remember(gen)
            local sq = gen:getSquare()
            if sq ~= nil then Core.clearBuilding(sq:getBuilding()) end
        end
        return r
    end
    Core.wrappedActivate = true
end

---------------------------------------------------------------------------------------------------
-- Ramassage, feu, masse

-- 0.7.3 : le jeu fait la liste « tuile -> objet » des générateurs une seule fois par lancement (IsoGenerator, liste privée,
-- faite au premier générateur allumé ou ramassé), et changer de mods depuis le menu ne la refait pas. Après une partie sans
-- le mod, un coeur ramassé devenait un générateur rouge ; il n'y en a qu'un par monde. L'objet rendu est corrigé ici.
local function takeAsCore(original, self)
    local wrong = self.generator:getGeneratorItemType()
    if wrong == Core.ITEM then return original(self) end
    log("the game was not restarted since a save without the mod: the core is given back as itself, not as " .. tostring(wrong))
    local real = instanceItem
    instanceItem = function(name, ...) return real(name == wrong and Core.ITEM or name, ...) end
    local ok, r = pcall(original, self)
    instanceItem = real
    if not ok then error(r) end
    return r
end

-- Le ramassage (action du jeu ISTakeGenerator, exécutée par le serveur) marque le coeur : son retrait n'est pas une
-- destruction.
function Core.wrapTakeGenerator()
    if ISTakeGenerator == nil or Core.wrappedTake then return end
    local original = ISTakeGenerator.complete
    ISTakeGenerator.complete = function(self)
        local gen = self.generator
        local mine = Core.isCore(gen)
        if not mine then return original(self) end
        if gen:getObjectIndex() == -1 then return false end     -- déjà ramassé par un autre joueur : un seul coeur par monde
        gen:getModData().KV_taking = true
        local ok, r = pcall(takeAsCore, original, self)
        -- encore posé (ramassage raté ou refusé) : un feu qui le détruirait doit pouvoir le faire revenir
        if gen:getObjectIndex() ~= -1 then gen:getModData().KV_taking = nil end
        if not ok then error(r) end
        return r
    end
    Core.wrappedTake = true
end

function Core.onObjectAboutToBeRemoved(obj)
    if not Core.isCore(obj) then return end
    if obj:getModData().KV_taking then return end
    local sq = obj:getSquare()
    if sq == nil then return end
    local g = globalData()
    if g.pending == nil then g.pending = {} end
    table.insert(g.pending, { x = sq:getX(), y = sq:getY(), z = sq:getZ() })
    log(string.format("core removed at %d,%d,%d (fire?): it will come back", sq:getX(), sq:getY(), sq:getZ()))
end

local function burning(sq)
    local objs = sq:getObjects()
    for i = 0, objs:size() - 1 do
        if instanceof(objs:get(i), "IsoFire") then return true end
    end
    return false
end

-- Repose les coeurs enlevés par le feu, une fois leur case chargée et sans feu. Retourne le nombre reposé.
function Core.restorePending()
    local g = globalData()
    local pending = g.pending
    if pending == nil or #pending == 0 then return 0 end
    local keep, n = {}, 0
    for _, p in ipairs(pending) do
        local sq = getCell():getGridSquare(p.x, p.y, p.z)
        if sq == nil or burning(sq) then
            table.insert(keep, p)
        else
            local item = instanceItem(Core.ITEM)
            Core.prepareNew(item)
            -- tag base:generator + WorldObjectSprite : le jeu en fait tout de suite un IsoGenerator, envoyé aux joueurs
            sq:AddWorldInventoryItem(item, 0.5, 0.5, 0)
            n = n + 1
            log(string.format("core back at %d,%d,%d", p.x, p.y, p.z))
        end
    end
    g.pending = keep
    return n
end

-- La masse ne casse pas un coeur (le curseur des joueurs ne le propose pas : client/KV_VisitorCoreClient.lua).
function Core.protectFromSledgehammer()
    if ISDestroyStuffAction == nil or Core.wrappedDestroy then return end
    local original = ISDestroyStuffAction.isValid
    ISDestroyStuffAction.isValid = function(self)
        if Core.isCore(self.item) then return false end
        return original(self)
    end
    -- 0.5.1 : le serveur n'appelle pas isValid, seulement complete() (NetTimedAction.perform)
    local originalComplete = ISDestroyStuffAction.complete
    if originalComplete then
        ISDestroyStuffAction.complete = function(self, ...)
            if Core.isCore(self.item) then return false end
            return originalComplete(self, ...)
        end
    end
    Core.wrappedDestroy = true
end

---------------------------------------------------------------------------------------------------
-- Commande de debug (premier essai en jeu) : le menu du clic droit (client/KnoxVisitor/KV_VisitorCoreClient.lua)
-- l'envoie. Sur un serveur, exécutée seulement si le joueur a le droit d'ajouter des objets (Capability.AddItem,
-- comme la commande vanilla d'ajout d'objet), MÊME si le serveur tourne en mode -debug (sinon un client modifié
-- obtiendrait des Coeurs à volonté). En solo, le mode -debug suffit.

local function debugAllowed(player)
    if isServer() then
        if player == nil then return false end
        local role = player:getRole()
        if role ~= nil and role:hasCapability(Capability.AddItem) then return true end
        return false
    end
    return getDebug() == true
end
Core.debugAllowed = debugAllowed

local function reply(player, text)
    log(text)
    if isServer() then
        sendServerCommand(player, Core.MODULE, Core.DEBUG_REPLY, { text = text })
    elseif player ~= nil then
        player:Say(text)   -- solo : le joueur du serveur est le joueur local
    end
end

function Core.onClientCommand(module, command, player, args)
    if module ~= Core.MODULE or command ~= Core.DEBUG_COMMAND then return end
    local who = player ~= nil and tostring(player:getUsername()) or "?"
    if player == nil or not debugAllowed(player) then
        log("debug command refused for " .. who)
        return
    end
    local action = type(args) == "table" and args.action or nil
    if action == "spawn" then
        local item = instanceItem(Core.ITEM)
        if item == nil then return end
        Core.prepareNew(item)
        local inv = player:getInventory()
        inv:AddItem(item)
        sendAddItemToContainer(inv, item)
        reply(player, "KV debug: Visitor's Core added to your inventory")
    elseif action == "service" then
        local cores = Core.loadedCores()
        local sent = 0
        for i = 1, #cores do sent = sent + Core.service(cores[i]) end
        local restored = Core.restorePending()
        reply(player, string.format("KV debug: %d core(s) serviced, %d update(s), %d restored", #cores, sent, restored))
    else
        log("debug command refused for " .. who .. ": unknown action " .. tostring(action))
    end
end

Core.wrapTakeGenerator()
Core.wrapActivateGenerator()
Core.protectFromSledgehammer()
Events.EveryTenMinutes.Add(Core.everyTenMinutes)
Events.EveryOneMinute.Add(Core.clearFumes)
Events.EveryHours.Add(Core.maskSquares)
Events.OnTick.Add(Core.onTick)
Events.OnObjectAboutToBeRemoved.Add(Core.onObjectAboutToBeRemoved)
Events.OnClientCommand.Add(Core.onClientCommand)
