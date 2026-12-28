-- Knox Visitor 0.6.4 : le coffre de la semi-remorque M1000 au pied des rampes, côté serveur (serveur dédié, serveur
-- d'une partie hébergée). Le jeu d'un joueur fait le geste et demande (client/KnoxVisitor/KV_ConvoyCargoClient.lua) ;
-- ici on vérifie et on déplace l'objet, puis on l'envoie à tous les jeux. Pourquoi : le jeu refuse en multijoueur tout
-- transfert avec le conteneur d'un véhicule à plus de 5 cases de son centre, et le coffre se fouille à l'arrière, à 8
-- à 11 cases (KV_Convoy.txt, area TruckBed).
--
-- Une demande (R.CARGO_COMMAND, { vehicle = id, item = id de l'objet, take = vrai pour prendre, bag = id d'un sac du
-- joueur ou nil pour son inventaire }) est refusée si le convoi roule, si aucune rampe n'est baissée, si le joueur n'est
-- pas à pied à l'arrière de la remorque, si elle est dans un abri interdit (0.7.2), si l'objet n'est plus là (un autre joueur l'a pris), s'il est porté ou
-- favori (ranger), ou s'il n'y a pas la place. Sinon : DoRemoveItem puis sendRemoveItemFromContainer, AddItem puis
-- sendAddItemToContainer, comme le jeu (shared/TimedActions/ISTransferAction.lua l. 95-199) et ce mod (KV_SiteServer.lua,
-- S.giveRelic). La réponse (R.CARGO_REPLY, { item, ok, key }) dit au jeu du joueur de finir ou d'arrêter son action.
-- Les demandes d'un même joueur arrivent dans l'ordre : deux joueurs qui prennent le même objet, le second reçoit
-- « plus là » et rien ne bouge.
--
-- Preuves (pz-modkit lua-api, jeu 42.23) : ItemContainer getItemWithID(int), getItemWithIDRecursiv(int), DoRemoveItem,
-- AddItem, hasRoomFor(IsoGameCharacter, InventoryItem), getCapacityWeight ; sendRemoveItemFromContainer(conteneur,
-- objet), sendAddItemToContainer(conteneur, objet) ; IsoGameCharacter isEquipped, isEquippedClothing ;
-- VehiclePart.setContainerContentAmount (comme ISTransferAction l. 191-199) ; instanceof(objet, "InventoryContainer").

if isClient() then return end

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local R = KV.ConvoyRamps
if R == nil then return end

local CS = KV.ConvoyCargoServer or {}
KV.ConvoyCargoServer = CS

-- En solo rien ne demande (le transfert du jeu sert) ; si cela arrivait, la réponse passerait par l'événement.
local function answer(player, id, ok, key)
    local args = { item = id, ok = ok, key = key }
    if isServer() then
        args.onlineID = player:getOnlineID()       -- 0.7.2 : deux joueurs sur la même connexion (écran partagé)
        sendServerCommand(player, R.MODULE, R.CARGO_REPLY, args)
    else
        triggerEvent("OnServerCommand", R.MODULE, R.CARGO_REPLY, args)
    end
end

-- Le conteneur du joueur : son inventaire, ou le sac d'id bag qu'il porte.
function CS.mine(player, bag)
    local inv = player:getInventory()
    if bag == nil then return inv end
    if type(bag) ~= "number" then return nil end
    local it = inv:getItemWithIDRecursiv(bag)
    if it == nil or not instanceof(it, "InventoryContainer") then return nil end
    return it:getInventory()
end

-- 0.7.2 : une bougie ou une lanterne allumée se range éteinte, comme ISTransferAction:transferItem.
CS.UNLIT = { CandleLit = "Base.Candle", Lantern_HurricaneLit = "Base.Lantern_Hurricane" }
function CS.unlit(item)
    local off = CS.UNLIT[item:getType()]
    local new = off ~= nil and instanceItem(off) or nil
    if new == nil then return item end
    new:setUsedDelta(item:getCurrentUsesFloat())
    new:setCondition(item:getCondition())
    new:setFavorite(item:isFavorite())
    return new
end

-- Une demande d'un joueur. Renvoie ce qui a été fait (pour dev/test_coffre.lua).
function CS.request(player, args, now)
    if player == nil or type(args) ~= "table" or type(args.vehicle) ~= "number" or type(args.item) ~= "number" then
        return "bad"
    end
    local id = args.item
    local v = getVehicleById(args.vehicle)
    if not R.isOurs(v) or v:isRemovedFromWorld() or player:getVehicle() ~= nil or player:isDead() then
        answer(player, id, false)
        return "bad"
    end
    local RS = KV.ConvoyRampsServer
    if RS ~= nil and RS.rolling(v, R.track(v), now) then
        answer(player, id, false, R.MSG.rolling)
        return "rolling"
    end
    if not R.anyDown(v:getModData()) then
        answer(player, id, false, R.MSG.closed)
        return "closed"
    end
    if not R.nearCargo(v, player, R.CARGO_REACH) then
        answer(player, id, false, R.MSG.far)
        return "far"
    end
    if R.forbidden(v, player) then                 -- 0.7.2 : remorque dans l'abri d'autrui
        answer(player, id, false)
        return "safehouse"
    end
    local part = v:getPartById(R.CARGO)
    local trunk = part ~= nil and part:getItemContainer() or nil
    local mine = CS.mine(player, args.bag)
    if trunk == nil or mine == nil then
        answer(player, id, false)
        return "bad"
    end
    local take = args.take == true
    local src, dest = trunk, mine
    if not take then src, dest = mine, trunk end
    local item = src:getItemWithID(id)
    if item == nil then
        answer(player, id, false)
        return "gone"
    end
    local held = not take and player:isHandItem(item)
    if not take and (item:isFavorite() or player:isEquippedClothing(item) or (player:isEquipped(item) and not held)) then
        answer(player, id, false, not item:isFavorite() and R.MSG.worn or nil)
        return "worn"
    end
    if not dest:hasRoomFor(player, item) then      -- un sac dans lui-même : impossible, l'objet est d'un seul côté
        answer(player, id, false)
        return "full"
    end
    -- 0.7.2 : comme ISTransferAction:removeItemOnCharacter, qui commence par là (arme à la ceinture ou dans le dos)
    if not take then player:removeAttachedItem(item) end
    if held then                                   -- 0.7.2 : comme ISTransferAction:removeItemOnCharacter
        player:removeFromHands(item)
        if isServer() then sendEquip(player) end
    end
    src:DoRemoveItem(item)
    if isServer() then sendRemoveItemFromContainer(src, item) end     -- comme ISTransferAction : serveur seulement
    item = CS.unlit(item)
    if KV.Blade ~= nil and KV.Blade.server ~= nil then KV.Blade.server.putAway(item) end   -- 0.7.2 : la Lame s'éteint aussi
    dest:AddItem(item)
    if isServer() then sendAddItemToContainer(dest, item) end
    part:setContainerContentAmount(trunk:getCapacityWeight())
    answer(player, id, true)
    print(string.format("[KnoxVisitor] cargo: %s %s %s %s trailer %s", tostring(player:getUsername()),
        take and "took" or "stored", tostring(item:getFullType()), take and "from" or "in", tostring(v:getId())))
    return "ok"
end

function CS.onClientCommand(module, command, player, args)
    if module ~= R.MODULE or command ~= R.CARGO_COMMAND then return end
    CS.request(player, args, getTimestampMs())
end

if not CS.installed then
    CS.installed = true
    Events.OnClientCommand.Add(function(module, command, player, args)
        return CS.onClientCommand(module, command, player, args)
    end)
end
