-- Knox Visitor : le Rayon du Visiteur (ex « pistolet de politesse » de Retro Ray Gun 0.3.0, « pièces à conviction K-7 »).
--
-- Même rayon que le pistolet à rayons (KV_Effect.lua : un tir qui porte tue, squelette, désintégration), mais :
--   - pas de cellules : 6 charges internes (munition KnoxVisitor.VisitorRayCharge, qui n'existe jamais comme objet) ;
--   - les charges reviennent seules : une toutes les VisitorRayRechargeMinutes minutes de jeu (option, 20 par défaut),
--     même quand le rayon est dans un sac ; un rayon posé ailleurs rattrape son retard quand on le reprend ;
--   - il ne s'use pas (ConditionLowerChanceOneIn énorme dans le script, et l'état est remis au maximum).
--
-- Qui fait quoi (règles : pz-mod-docs references/multijoueur.md) :
--   - le serveur (et le jeu en solo) tient les charges : le jeu lui-même ne retire la charge d'un tir que là où
--     isClient() est faux (ISReloadWeaponAction.onShoot), puis envoie l'arme au joueur (syncHandWeaponFields) ; la
--     recharge suit la même règle (KV_SiteServer.lua, chaque minute de jeu) ;
--   - syncHandWeaponFields envoie aussi le ModData de l'arme (SyncHandWeaponFieldsPacket.setData @196-212 :
--     hasModData -> moddata ; processClient @197-256 le recopie chez le joueur) : l'infobulle du joueur connaît donc
--     l'heure de la dernière charge (KV_chargeT) et peut dire quand arrive la suivante ;
--   - décharger le rayon ou « retirer une munition » est refusé ici : sinon les charges sortiraient en objets et on
--     pourrait les entasser pendant que le rayon se recharge. Chez le joueur par isValid ; sur le serveur, qui
--     n'appelle jamais isValid (NetTimedAction.isValid rend faux sans appeler le Lua), par serverStart, animEvent et
--     complete() (0.5.1).

require "TimedActions/ISUnloadBulletsFromFirearm"
require "TimedActions/ISRackFirearm"

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

KV.RAY = KV.RAY or "KnoxVisitor.VisitorRay"
KV.RAY_CHARGE = "KnoxVisitor.VisitorRayCharge"
KV.RAY_MAX = 6                 -- même valeur que MaxAmmo du script VisitorRay (vérifié par dev/test_site.lua)

KV.Ray = KV.Ray or {}
local Ray = KV.Ray

-- L'objet (ou son nom complet) est-il un Rayon du Visiteur ?
function Ray.isRay(item)
    if item == nil then return false end
    if type(item) == "string" then return item == KV.RAY end
    return item:getFullType() == KV.RAY
end

-- Minutes de jeu pour qu'une charge revienne (option de partie, 5 à 240, 20 par défaut).
function Ray.intervalMinutes()
    local m = tonumber(KV.sandbox("VisitorRayRechargeMinutes", 20)) or 20
    if m < 1 then m = 1 end
    return m
end

local function maxCharges(gun)
    local m = gun:getMaxAmmo()
    if m == nil or m <= 0 then m = KV.RAY_MAX end
    return m
end

-- Un rayon neuf : plein, et l'horloge de recharge part de maintenant.
function Ray.prepareNew(gun, nowHours)
    gun:setCurrentAmmoCount(maxCharges(gun))
    gun:getModData().KV_chargeT = nowHours
end

-- Recharge un rayon selon le temps passé. nowHours = heures de jeu depuis le début du monde
-- (getGameTime():getWorldAgeHours()). Le ModData du rayon garde l'heure de la dernière charge rendue (KV_chargeT) :
-- un rayon resté dans une caisse rattrape son retard, sans dépasser le maximum.
-- Retourne vrai si le nombre de charges a changé.
function Ray.recharge(gun, nowHours)
    local md = gun:getModData()
    local max = maxCharges(gun)
    local ammo = gun:getCurrentAmmoCount()
    local last = tonumber(md.KV_chargeT)
    if last == nil or last > nowHours then
        -- rayon jamais vu (créé par un admin) ou horloge revenue en arrière : on part de maintenant
        md.KV_chargeT = nowHours
        return false
    end
    if ammo >= max then
        -- plein : l'horloge repart au premier tir
        md.KV_chargeT = nowHours
        return false
    end
    local step = Ray.intervalMinutes() / 60
    local n = math.floor((nowHours - last) / step + 0.000001)
    if n <= 0 then return false end
    local add = n
    if add > max - ammo then add = max - ammo end
    gun:setCurrentAmmoCount(ammo + add)
    if ammo + add >= max then
        md.KV_chargeT = nowHours
    else
        md.KV_chargeT = last + add * step
    end
    return true
end

-- Un tir vient de partir (0.7.2, KV_SiteServer.lua) : le jeu a déjà retiré la charge. La recharge due jusqu'à ce tir est
-- rendue ici, rayon encore plein de cette charge ; sans cela l'horloge, qui n'avançait qu'à la minute de jeu suivante,
-- comptait tout le temps passé plein dans une caisse, et les 6 charges tirées juste après revenaient d'un coup.
-- Retourne vrai si le rayon a changé (à envoyer au joueur).
function Ray.shot(gun, nowHours)
    local before = gun:getModData().KV_chargeT
    gun:setCurrentAmmoCount(gun:getCurrentAmmoCount() + 1)
    local changed = Ray.recharge(gun, nowHours)
    gun:setCurrentAmmoCount(gun:getCurrentAmmoCount() - 1)
    return changed or gun:getModData().KV_chargeT ~= before
end

-- Ce que montre l'infobulle (client/KnoxVisitor/KV_RayTooltip.lua) : charges, maximum, et minutes de jeu avant la
-- prochaine charge (nil quand le rayon est plein). Ne change rien au rayon. Chez un joueur en multijoueur, les
-- charges et KV_chargeT viennent du serveur (syncHandWeaponFields envoie aussi le ModData) ; le serveur recharge
-- chaque minute de jeu, donc l'attente affichée est au plus d'une minute en avance : on montre au moins 1 minute.
function Ray.status(gun, nowHours)
    local max = maxCharges(gun)
    local ammo = gun:getCurrentAmmoCount()
    if ammo >= max then return ammo, max, nil end
    local interval = Ray.intervalMinutes()
    local last = nil
    if gun:hasModData() then last = tonumber(gun:getModData().KV_chargeT) end
    if last == nil or last > nowHours then return ammo, max, interval end
    local left = math.ceil(interval - (nowHours - last) * 60 - 0.000001)
    if left < 1 then left = 1 end
    if left > interval then left = interval end
    return ammo, max, left
end

-- Ne s'use pas : état remis au maximum. Retourne vrai s'il a changé.
function Ray.repair(gun)
    local max = gun:getConditionMax()
    if gun:getCondition() < max then
        gun:setCondition(max)
        return true
    end
    return false
end

---------------------------------------------------------------------------------------------------
-- Décharger le rayon est refusé (les deux actions du jeu qui sortent une munition en objet : « Décharger » et
-- « Retirer une munition » / armer). isValid chez le joueur ; sur le serveur, qui ne l'appelle pas, serverStart,
-- animEvent et complete() (NetTimedAction) : le même refus y est (0.5.1, contre un jeu modifié qui enverrait l'action).
local function refuseForRay(class)
    if class == nil or class.KV_rayGuard then return end
    local original = class.isValid
    class.isValid = function(self, ...)
        if self.gun ~= nil and Ray.isRay(self.gun) then return false end
        if original then return original(self, ...) end
        return true
    end
    -- Sur le serveur, le déchargement se fait dans serverStart et animEvent (ISUnloadBulletsFromFirearm.lua:37-91,
    -- ISRackFirearm.lua:133-170, « if not isClient() ») : rien n'y est fait pour le Rayon, et l'action est close tout de
    -- suite ; complete() rend faux.
    for _, name in ipairs({ "serverStart", "animEvent" }) do
        local orig = class[name]
        if orig then
            class[name] = function(self, ...)
                if self.gun ~= nil and Ray.isRay(self.gun) then
                    if isServer() and self.netAction then self.netAction:forceComplete() end
                    return
                end
                return orig(self, ...)
            end
        end
    end
    local originalComplete = class.complete
    if originalComplete then
        class.complete = function(self, ...)
            if self.gun ~= nil and Ray.isRay(self.gun) then return false end
            return originalComplete(self, ...)
        end
    end
    class.KV_rayGuard = true
end

refuseForRay(ISUnloadBulletsFromFirearm)
refuseForRay(ISRackFirearm)
