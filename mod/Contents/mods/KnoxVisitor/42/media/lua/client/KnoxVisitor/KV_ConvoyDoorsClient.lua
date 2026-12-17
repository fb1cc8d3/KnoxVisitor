-- Knox Visitor 0.6.1 : le capot et les portières du tracteur M1070 vus s'ouvrir et se fermer par les autres joueurs.
--
-- Banc du 17/12/2026 (serveur dédié, bob et alice) : bob ouvre le capot (deux volets, KV_ArmyTractorHood.fbx) ; chez
-- bob les volets se lèvent ; chez alice, l'état du capot passe bien à « ouvert », mais les volets restent baissés à
-- l'image. Le jeu ne joue l'animation d'une pièce que dans le jeu de celui qui agit : ISOpenVehicleDoor:start et
-- ISCloseVehicleDoor:start appellent BaseVehicle.playPartAnim, qui ne part pas sur le réseau (le jeu le note :
-- shared/Vehicles/TimedActions/ISOpenVehicleDoor.lua l. 29, « TODO: sync part animation + sound »). Les voitures du
-- jeu font pareil (même banc, ModernCar_Martin). Le jeu remet la bonne pose quand il refait le modèle (alice partie
-- puis revenue : capot ouvert à l'image) ; il ne montre pas le geste en direct.
--
-- Ici, dans le jeu de chaque joueur (dossier client : rien sur un serveur dédié), environ 6 fois par seconde, dans la
-- boucle des essieux (KV_ConvoyAxle.lua) : pour chaque tracteur du convoi chargé chez ce joueur, l'état de chaque
-- pièce de DV.PARTS (getDoor():isOpen(), envoyé par le serveur) est comparé à celui déjà vu.
--   - Première vue, pièce sans objet (démontée : pas de modèle) : rien n'est joué, le jeu pose le modèle lui-même.
--   - Changement : l'animation du jeu, « Open » ou « Close » (blocs anim de KV_Convoy.txt), comme l'action du jeu.
--   - Sauf si ce jeu l'a déjà jouée : le début des deux actions du jeu est enveloppé (DV.install) ; il note la pièce et
--     le sens pendant DV.MINE_MS. Pas de double animation chez celui qui agit (ni en solo).
-- Si la pièce manque ou si le jeu refuse l'animation, rien ne casse : le tracteur est laissé tel quel, une ligne dans
-- console.txt.

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor

local DV = KV.ConvoyDoorsClient or {}
KV.ConvoyDoorsClient = DV

DV.PARTS = {
    ["Base.KV_ArmyTractor"] = { "EngineDoor", "DoorFrontLeft", "DoorFrontRight" },
}
DV.MINE_MS = 15000            -- un geste de ce jeu compte pendant 15 s (marche, action, réponse du serveur)

DV.state = DV.state or {}     -- par id de véhicule : { v, shown = { [pièce] = ouvert ou non } }
DV.mine = DV.mine or {}       -- « id:pièce » -> { open, at } : animation déjà jouée par une action de ce jeu

-- Ce qu'il faut jouer pour une pièce (testé par dev/test_portes.lua). shown : état déjà vu (nil : jamais) ; open : état
-- lu ; mine : ce jeu a déjà joué ce mouvement. Renvoie l'id de l'animation, ou nil.
function DV.choose(shown, open, mine)
    if shown == nil or shown == open or mine then return nil end
    if open then return "Open" end
    return "Close"
end

local function key(v, partId)
    return tostring(v:getId()) .. ":" .. partId
end

-- Une action du jeu vient de jouer l'animation de cette pièce dans ce jeu.
function DV.noteMine(v, part, open)
    if v == nil or part == nil or DV.PARTS[v:getScriptName()] == nil then return end
    DV.mine[key(v, part:getId())] = { open = open, at = getTimestampMs() }
end

-- Le geste de ce jeu, s'il est récent et dans ce sens ; oublié une fois lu.
function DV.takeMine(v, partId, open, now)
    local k = key(v, partId)
    local m = DV.mine[k]
    if m == nil then return false end
    DV.mine[k] = nil
    return m.open == open and now - m.at <= DV.MINE_MS
end

function DV.update(v, now)
    local list = DV.PARTS[v:getScriptName()]
    if list == nil then return end
    local id = v:getId()
    local st = DV.state[id]
    if st == nil or st.v ~= v then
        st = { v = v, shown = {} }
        DV.state[id] = st
    end
    if st.off then return end
    for _, partId in ipairs(list) do
        local part = v:getPartById(partId)
        local door = part ~= nil and part:getDoor() or nil
        if door == nil then
            st.off = true
            print("[KnoxVisitor] doors: no door " .. partId .. " on " .. tostring(v:getScriptName()) .. ", left as it is")
            return
        end
        if part:getInventoryItem() == nil then
            st.shown[partId] = nil            -- démontée : remontée, le jeu refait le modèle et sa pose
        else
            local open = door:isOpen()
            local shown = st.shown[partId]
            local anim = nil
            if shown ~= nil and shown ~= open then
                anim = DV.choose(shown, open, DV.takeMine(v, partId, open, now))
            end
            st.shown[partId] = open
            if anim ~= nil then
                local ok, err = pcall(function() v:playPartAnim(part, anim) end)
                if not ok then
                    st.off = true
                    print("[KnoxVisitor] doors: playPartAnim " .. partId .. " " .. anim .. " failed: " .. tostring(err))
                    return
                end
            end
        end
    end
end

-- À chaque contrôle de la boucle des essieux : list = { { v, info } } des véhicules du convoi chargés ici.
function DV.tick(list, now)
    local seen = {}
    for i = 1, #list do
        local v = list[i].v
        if DV.PARTS[v:getScriptName()] ~= nil then
            seen[v:getId()] = true
            DV.update(v, now)
        end
    end
    for id, _ in pairs(DV.state) do
        if not seen[id] then DV.state[id] = nil end
    end
end

-- Enveloppe le début d'une action du jeu (une seule fois) : l'action d'abord, puis la note.
function DV.wrap(cls, open)
    if cls == nil or type(cls.start) ~= "function" or cls.KV_convoyDoors then return false end
    local original = cls.start
    cls.KV_convoyDoors = true
    cls.start = function(self, ...)
        local result = original(self, ...)
        local ok, err = pcall(DV.noteMine, self.vehicle, self.part, open)
        if not ok then print("[KnoxVisitor] doors: note failed: " .. tostring(err)) end
        return result
    end
    return true
end

function DV.install()
    DV.wrap(ISOpenVehicleDoor, true)
    DV.wrap(ISCloseVehicleDoor, false)
end

DV.install()
if not DV.installed then
    DV.installed = true
    Events.OnGameStart.Add(function() DV.install() end)
end
