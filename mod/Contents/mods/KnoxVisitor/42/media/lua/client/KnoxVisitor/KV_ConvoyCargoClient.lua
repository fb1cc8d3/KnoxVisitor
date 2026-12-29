-- Knox Visitor 0.6.4 : le coffre de la semi-remorque M1000 au pied des rampes, en multijoueur (jeu de chaque joueur).
-- Le serveur décide et déplace (server/KnoxVisitor/KV_ConvoyCargoServer.lua) ; règles et zone :
-- shared/KnoxVisitor/KV_ConvoyRamps.lua et l'area TruckBed de scripts/KnoxVisitor/KV_Convoy.txt.
--
-- Choix du joueur du 18/12/2026 (« le coffre devrait être au niveau des rampes ») : le coffre se fouille à l'arrière,
-- là où on baisse les rampes. Mais en multijoueur le jeu refuse tout transfert avec le conteneur d'un véhicule quand le
-- joueur est à plus de 5 cases du centre du véhicule (banc du 17/12/2026 : 4,87 accepté, 5,21 refusé, dans le jeu du
-- joueur et sur le serveur ; isItemTransactionConsistent, appelé par ISInventoryTransferAction:isValid), et l'arrière de
-- la remorque est à 8 à 11 cases. Donc, en multijoueur seulement :
--   1. ISInventoryTransferAction.new est enveloppée : un transfert dont un des deux conteneurs est le coffre d'une de
--      nos remorques devient une action KV_ConvoyCargoTransfer (dérivée de celle du jeu : setOnComplete et les autres
--      méthodes restent là pour les menus qui s'en servent). Toutes les façons de déplacer un objet passent par là :
--      glisser-déposer, « Tout prendre », menu de l'objet (ISInventoryPaneContextMenu, ISInventoryTransferUtil).
--   2. L'action fait le geste du jeu (animation, bruit de fouille), sans transaction du jeu ; au bout du geste elle
--      envoie la demande au serveur (R.CARGO_COMMAND : remorque, id de l'objet, prendre ou ranger, id du sac du joueur
--      s'il s'agit d'un sac) et attend sa réponse (R.CARGO_REPLY). Le serveur vérifie et déplace l'objet lui-même, puis
--      l'envoie à tous les jeux. L'action finit à la réponse : une action mise en file après elle (« Équiper » depuis le
--      coffre) trouve l'objet déjà arrivé. Refus : son texte, et l'action s'arrête.
--   3. Le coffre ne s'échange qu'avec l'inventaire du joueur et les sacs qu'il porte (pas le sol, pas un autre meuble) :
--      sinon « Le chargement s'échange seulement avec votre inventaire. ».
-- Rien n'est déplacé dans le jeu du joueur : pas d'objet en double si le serveur refuse.
-- En solo, le jeu n'a pas la limite des 5 cases : son propre transfert sert (isClient() faux, rien n'est enveloppé).
--
-- Preuves (jeu 42.23, media/lua) :
--   - client/TimedActions/ISInventoryTransferAction.lua : new(personnage, objet, source, destination, durée) l. 764 ;
--     en multijoueur maxTime = -1 et la fin vient de la transaction (update : isItemTransactionDone, l. 161-166) ;
--     startActionAnim, stopLoopingSound, playTransferCompleteSound, forceComplete (client : action:forceComplete) ;
--     setOnComplete / onCompleteFunc rejoué dans perform (l. 545-548) ; aucun code du jeu ne compare le Type
--     « ISInventoryTransferAction » ;
--   - shared/TimedActions/ISTransferAction.lua l. 95-199 : ce que fait le serveur (DoRemoveItem, sendRemoveItemFromContainer,
--     AddItem) ; la pièce de véhicule d'un conteneur : getParent() est le véhicule, getType() l'id de la pièce (l. 191-199) ;
--   - pz-modkit lua-api : ItemContainer getType, getParent, contains, hasRoomFor(IsoGameCharacter, InventoryItem),
--     isInCharacterInventory, getContainingItem ; InventoryItem getID, getActualWeight, isFavorite, setJobDelta ;
--     IsoGameCharacter isEquipped, isEquippedClothing, isTimedActionInstant ; instanceof(objet, nom) ;
--     ISInventoryPage.renderDirty.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local R = KV.ConvoyRamps

local CC = KV.ConvoyCargoClient or {}
KV.ConvoyCargoClient = CC

CC.WAIT_MS = 5000            -- réponse du serveur attendue au plus 5 s, puis l'action s'arrête sans rien déplacer
CC.MS_PER_KG = 800           -- durée du geste : 0,8 s par kilo...
CC.MIN_KG, CC.MAX_KG = 0.3, 3 -- ... entre 0,24 et 2,4 s (le jeu : 50 × le poids borné à 3, en tics)

-- Un texte au joueur (même règle que les rampes : pas deux fois de suite le même).
function CC.say(player, key)
    local RC = KV.ConvoyRampsClient
    if RC ~= nil and type(RC.say) == "function" then
        RC.say(player, key)
    elseif player ~= nil and type(key) == "string" and key ~= "bad" then
        HaloTextHelper.addBadText(player, getText(key))
    end
end

-- La remorque dont ce conteneur est le coffre, ou nil. Un sac rangé dans le coffre (la mallette du chargement) n'en est
-- pas un : le jeu accepte lui-même ses transferts à cette distance (serveur dédié, 27/12/2026, à 9,3 cases du centre).
function CC.trunkVehicle(cont)
    if cont == nil or cont:getType() ~= R.CARGO then return nil end
    local v = cont:getParent()
    if v == nil or not instanceof(v, "BaseVehicle") or not R.isOurs(v) then return nil end
    return v
end

-- L'inventaire du joueur ou un sac qu'il porte ?
function CC.mine(chr, cont)
    return cont ~= nil and (cont == chr:getInventory() or cont:isInCharacterInventory(chr))
end

-- 0.7.2 : les refus muets du jeu en multijoueur (ISInventoryTransferAction:isValid, que notre action remplace) : abri
-- d'autrui (SafehouseAllowLoot, à la case du centre du véhicule), fenêtre d'échange entre joueurs ouverte, ou limite
-- d'objets par conteneur du serveur (ItemNumbersLimitPerContainer).
function CC.serverRefuses(chr, v, item, src, dest)
    if not isClient() then return false end
    if R.forbidden(v, chr) then return true end
    local trade = ISTradingUI.GetUIForPlayer(chr)
    if trade ~= nil and trade:isVisible() then return true end
    local limit = getServerOptions():getInteger("ItemNumbersLimitPerContainer")
    if limit <= 0 or instanceof(dest:getParent(), "IsoGameCharacter") or dest:getItems():isEmpty() then return false end
    local root = luautils.findRootInventory(dest)
    if root == luautils.findRootInventory(src) then return false end
    local moved = 1
    if item:getCategory() == "Container" then moved = luautils.countItemsRecursive({ item:getInventory() }, 1) end
    local total = luautils.countItemsRecursive({ root }, 0)
    if root:getContainingItem() ~= nil then total = total + 1 end
    return total + moved > limit
end

-- Pourquoi ce transfert ne peut pas se faire, vu de ce jeu : la clé du texte ("bad" : rien à dire), ou nil.
-- Un sac rangé dans lui-même ne peut pas arriver ici : un des deux conteneurs est le coffre, l'autre est porté.
function CC.whyNot(chr, v, item, src, dest)
    if chr == nil or v == nil or item == nil or src == nil or dest == nil then return "bad" end
    if v:isRemovedFromWorld() or chr:getVehicle() ~= nil then return "bad" end
    local RC = KV.ConvoyRampsClient
    if RC ~= nil and RC.speed(v) >= R.STILL_KMH then return R.MSG.rolling end
    if not R.anyDown(v:getModData()) then return R.MSG.closed end
    if not v:isInArea(R.AREA, chr) then return R.MSG.far end
    local take = CC.trunkVehicle(src) == v
    if not CC.mine(chr, take and dest or src) then return R.MSG.inventory end
    if src == dest then return "bad" end
    if not take then
        if item:isFavorite() then return "bad" end               -- comme le jeu
        -- 0.7.2 : tenu en main, il se range (comme le jeu) : un objet lourd ramassé au sol (un générateur) va dans les
        -- deux mains et ne peut pas en sortir sans retomber
        if chr:isEquippedClothing(item) or (chr:isEquipped(item) and not chr:isHandItem(item)) then return R.MSG.worn end
    end
    if not dest:hasRoomFor(chr, item) or CC.serverRefuses(chr, v, item, src, dest) then return "bad" end
    return nil
end

-- Durée du geste, en millisecondes. 0.7.5 : Adroit, Maladroit et gants encombrants, comme pour tout transfert du jeu
-- (ISInventoryTransferAction.new, et la transaction du serveur en multijoueur).
function CC.duration(chr, item)
    if chr:isTimedActionInstant() then return 0 end
    local ms = math.max(CC.MIN_KG, math.min(CC.MAX_KG, item:getActualWeight())) * CC.MS_PER_KG
    if chr:hasTrait(CharacterTrait.DEXTROUS) then ms = ms * 0.5 end
    if chr:hasTrait(CharacterTrait.ALL_THUMBS) or chr:isWearingAwkwardGloves() then ms = ms * 2 end
    return ms
end

-- La demande au serveur, au bout du geste. Rend faux si elle ne peut pas partir.
function CC.send(act)
    local chr, v, item = act.character, act.KV_vehicle, act.item
    local take = CC.trunkVehicle(act.srcContainer) == v
    local other = take and act.destContainer or act.srcContainer
    local bag = nil
    if other ~= chr:getInventory() then
        local holder = other:getContainingItem()
        if holder == nil then return false end
        bag = holder:getID()
    end
    act.sentAt = getTimestampMs()
    act.sentId = item:getID()
    sendClientCommand(chr, R.MODULE, R.CARGO_COMMAND, { vehicle = v:getId(), item = act.sentId, take = take, bag = bag })
    return true
end

-- L'action, faite à la première demande (ISInventoryTransferAction est chargé avant les mods).
function CC.actionClass()
    if CC.Action ~= nil then return CC.Action end
    if ISInventoryTransferAction == nil then return nil end
    local Act = ISInventoryTransferAction:derive("KV_ConvoyCargoTransfer")

    -- avant la demande : les règles du coffre, vues à chaque image ; après : on attend la réponse (update).
    -- Refusée avant son début, l'action est retirée par le jeu sans appel de stop (banc du 18/12/2026 : isValid faux
    -- deux fois, puis plus rien) : le texte est dit tout de suite. Commencée, elle est arrêtée par stop, qui le dit.
    function Act:isValid()
        if self.sentAt ~= nil or self.gone then return true end
        -- 0.7.2 : déjà parti du coffre (cliqué deux fois, ou « Tout prendre » pendant qu'il arrive) : sauté, et la suite de
        -- la file continue, comme dontAdd dans l'action du jeu. Refusé, il emportait toute la file avec lui.
        if self.item ~= nil and self.srcContainer ~= nil and not self.srcContainer:contains(self.item) then
            self.gone = true
            return true
        end
        local why = CC.whyNot(self.character, self.KV_vehicle, self.item, self.srcContainer, self.destContainer)
        if why == nil then return true end
        if self.started then
            self.stopWhy = why       -- dit par stop ; « bad » : rien (CC.say)
        else
            CC.say(self.character, why)
        end
        return false
    end

    function Act:waitToStart()
        return false
    end

    function Act:start()
        self.started = true
        self.startMs = getTimestampMs()
        if self.gone then return end
        self.loopSound = self.character:getEmitter():playSound("RummageInInventory")
        self.loopSoundNoTrigger = true
        self:startActionAnim()
    end

    function Act:update()
        if self.gone then return self:forceComplete() end
        local RC = KV.ConvoyRampsClient
        if RC ~= nil then RC.face(self.character, self.KV_vehicle) end      -- 0.7.5 : tourné vers la remorque, comme dans le jeu
        local now = getTimestampMs()
        if self.sentAt == nil then
            self.item:setJobDelta(math.min(1, (now - self.startMs) / math.max(1, self.durationMs)))
            if now - self.startMs >= self.durationMs and not CC.send(self) then self:forceStop() end
            return
        end
        if self.reply ~= nil then
            if self.reply.ok == true then self:forceComplete() else self:forceStop() end
        elseif now - self.sentAt > CC.WAIT_MS then
            self:forceStop()
        end
    end

    function Act:stop()
        self:stopLoopingSound()
        self.item:setJobDelta(0.0)
        if self.stopWhy ~= nil then CC.say(self.character, self.stopWhy) end
        ISBaseTimedAction.stop(self)
        self.started = false
    end

    function Act:perform()
        self:stopLoopingSound()
        self.item:setJobDelta(0.0)
        if not self.gone then self:playTransferCompleteSound(self.item) end
        if self.onCompleteFunc then
            local a = self.onCompleteArgs
            self.onCompleteFunc(a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8])
        end
        ISInventoryPage.renderDirty = true
        local RC = KV.ConvoyRampsClient
        if RC ~= nil then RC.refreshLoot() end
        ISBaseTimedAction.perform(self)
        self.started = false
        -- comme l'action du jeu : une radio rangée ou reprise change les fréquences que le personnage entend
        if instanceof(self.item, "Radio") then self.character:updateEquippedRadioFreq() end
    end

    CC.Action = Act
    return Act
end

-- Enveloppe ISInventoryTransferAction.new (une seule fois) : en multijoueur, un transfert avec le coffre d'une de nos
-- remorques devient notre action ; tout le reste est celui du jeu.
function CC.install()
    local A = ISInventoryTransferAction
    if A == nil or type(A.new) ~= "function" or A.KV_convoyCargo then return false end
    local original = A.new
    A.KV_convoyCargo = true
    A.new = function(self, character, item, src, dest, time)
        if self == A and item ~= nil and isClient() then
            local ok, v = pcall(function() return CC.trunkVehicle(src) or CC.trunkVehicle(dest) end)
            if not ok then print("[KnoxVisitor] cargo: " .. tostring(v)) end
            local Act = ok and v ~= nil and CC.actionClass() or nil
            if Act ~= nil then
                local o = original(Act, character, item, src, dest, time)
                o.KV_cargo = true
                o.KV_vehicle = v
                o.maxTime = -1               -- la fin vient de la réponse du serveur (update)
                o.loopedAction = false
                o.queueList = {}
                o.durationMs = CC.duration(character, item)
                return o
            end
        end
        return original(self, character, item, src, dest, time)
    end
    return true
end

-- Réponse du serveur : à l'action en cours qui l'attend ; un refus sans action (déjà arrêtée) : son texte.
function CC.onServerCommand(module, command, args)
    if R == nil or module ~= R.MODULE or command ~= R.CARGO_REPLY or type(args) ~= "table" then return end
    local p = KV.localPlayer(args.onlineID)
    if p == nil then return end
    local q = ISTimedActionQueue.getTimedActionQueue(p)
    local cur = q ~= nil and q.current or nil
    if cur ~= nil and cur.KV_cargo and cur.sentId == args.item then
        cur.reply = args
        if args.ok ~= true and type(args.key) == "string" then cur.stopWhy = args.key end
    elseif args.ok ~= true and type(args.key) == "string" then
        CC.say(p, args.key)
    end
    local RC = KV.ConvoyRampsClient
    if RC ~= nil then RC.refreshLoot() end
end

if R ~= nil then
    CC.install()
    if not CC.installed then
        CC.installed = true
        Events.OnGameStart.Add(function() CC.install() end)
        Events.OnServerCommand.Add(function(module, command, args) return CC.onServerCommand(module, command, args) end)
    end
end
