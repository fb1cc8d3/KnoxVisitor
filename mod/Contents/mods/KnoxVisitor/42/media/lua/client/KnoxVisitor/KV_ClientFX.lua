-- Knox Visitor : effets visuels et sonores du Rayon du Visiteur, seulement chez les joueurs (pas sur un serveur).
-- Repris de Retro Ray Gun (RRG_ClientFX.lua).
--
-- - À chaque tir : un bref éclair de lumière verte autour du tireur (à la place de la flamme orange des armes à
--   poudre, absente du script de l'arme).
-- - Quand un zombie tué par le rayon devient squelette : un crépitement et un éclair vert sur lui.
--
-- Les lumières passent par getCell():addLamppost(IsoLightSource.new(...)). Chaque ajout ou retrait recalcule
-- l'éclairage : on réutilise un éclair encore allumé tout près au lieu d'en ajouter un.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local MAX_FLASHES = 6   -- éclairs allumés en même temps, au plus
local SHARE_DIST = 3    -- cases : un éclair aussi proche d'un éclair allumé le prolonge
local flashes = {}

local function addFlash(x, y, z, r, g, b, radius, ms)
    local fx, fy, fz = math.floor(x), math.floor(y), math.floor(z)
    local untilMs = getTimestampMs() + ms
    for _, f in ipairs(flashes) do
        if f.z == fz and math.abs(f.x - fx) <= SHARE_DIST and math.abs(f.y - fy) <= SHARE_DIST then
            if untilMs > f.untilMs then f.untilMs = untilMs end
            return
        end
    end
    if #flashes >= MAX_FLASHES then return end
    local ok, light = pcall(function()
        local l = IsoLightSource.new(fx, fy, fz, r, g, b, radius)
        getCell():addLamppost(l)
        return l
    end)
    if ok and light then
        table.insert(flashes, { light = light, x = fx, y = fy, z = fz, untilMs = untilMs })
    end
end

local function onTick()
    if #flashes == 0 then return end
    local t = getTimestampMs()
    for i = #flashes, 1, -1 do
        local f = flashes[i]
        if t >= f.untilMs then
            pcall(function() getCell():removeLamppost(f.light) end)
            table.remove(flashes, i)
        end
    end
end

-- Un tir (le jeu déclenche cet événement au moment où le coup part).
local function onWeaponSwingHitPoint(character, weapon)
    if not weapon or not KV.isRayWeapon or not KV.isRayWeapon(weapon) then return end
    addFlash(character:getX(), character:getY(), character:getZ(), 0.25, 1.0, 0.35, 5, 140)
end

-- Appelé par KV_Effect.lua quand un zombie tué par le rayon devient squelette.
function KV.onSkeletonized(zombie, disintegrated)
    if isServer() then return end
    -- 0.5.1 : un émetteur libre et playSoundImpl, qui ne part pas sur le réseau (comme le bip de la balise,
    -- KV_BeaconClient.lua). zombie:getEmitter():playSound envoyait le son aux autres joueurs, qui jouent déjà le leur
    -- (chacun reçoit la mort du zombie) : deux crépitements à deux (PlaySoundPacket.processServer).
    local e = getWorld():getFreeEmitter(zombie:getX(), zombie:getY(), zombie:getZ())
    if e then e:playSoundImpl("KV_RayDisintegrate", false, nil) end
    local ms = disintegrated and 380 or 220
    addFlash(zombie:getX(), zombie:getY(), zombie:getZ(), 0.3, 1.0, 0.4, 4, ms)
end

Events.OnTick.Add(onTick)
-- Le tir d'un AUTRE joueur (0.5.2). Chez les autres, le jeu ne déclenche pas OnWeaponSwingHitPoint, seulement
-- OnWeaponSwing (essai local du 05/12/2026) : jusqu'à la 0.5.1, seul le tireur voyait l'éclair. Un joueur qui ne vise
-- pas pousse au lieu de tirer : pas d'éclair. Le tireur lui-même garde l'éclair de onWeaponSwingHitPoint.
local function onWeaponSwing(character, weapon)
    if not instanceof(character, "IsoPlayer") or character:isLocalPlayer() then return end
    if not character:isAiming() or not KV.isRayWeapon(weapon) then return end
    if character:isDoShove() then return end   -- 0.7.2 : on pousse aussi en visant (zombie trop près), sans tirer
    addFlash(character:getX(), character:getY(), character:getZ(), 0.25, 1.0, 0.35, 5, 140)
end

Events.OnWeaponSwingHitPoint.Add(onWeaponSwingHitPoint)
Events.OnWeaponSwing.Add(onWeaponSwing)
