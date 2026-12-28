-- Knox Visitor : où trouver les papiers de l'histoire (repris de Retro Ray Gun 0.3.0, RRG_LoreLoot.lua).
--
-- Chaque ligne : { poids, "NomDeLaListe" } (media/lua/server/Items/ProceduralDistributions.lua du jeu). Le jeu tire
-- chaque objet d'une liste à part : chance ~ poids % par tirage x réglage de rareté de la catégorie de l'objet
-- (options de partie : « Littérature »), et un meuble fait « rolls » tirages (4 pour la plupart de ces listes, 2 pour
-- PoliceDesk). Ces papiers sont rares : poids de 0,1 à 2.
-- Chaque liste ci-dessous est vraiment tirée par des pièces de la carte du jeu 42.22.2 (vérifié pour Retro Ray Gun
-- avec ~/.claude/skills/pz-mod-docs/scripts/pz_where.py --loot et loot_chance.py, et par dev/test_lore.lua).
--
-- Le badge de Junior n'est pas du butin : il n'est que dans la caisse du site, avec le journal du visiteur
-- (KnoxVisitor.SITE_LORE_ITEMS, lua/shared/KnoxVisitor/KV_Lore.lua).
--
-- L'option de partie « Papiers de l'histoire dans le butin » (KnoxVisitor.LoreLoot) multiplie tous ces poids
-- (0 = jamais, 1 = normal). Elle ne change pas la caisse du site.
--
-- Ce fichier tourne partout (serveur, solo, et chez chaque joueur en multijoueur, comme tout fichier de
-- media/lua/server) ; le butin n'est tiré que par le serveur (ou en solo) : chez un joueur, les listes modifiées ne
-- servent à rien et ne gênent pas.

require "Items/ProceduralDistributions"
require "KnoxVisitor/KV_Lore"

local KV = KnoxVisitor
local Lore = KV.Lore

Lore.LOOT = {
    -- Programme télé de 1954 : vieilles affaires de famille, magasins de BD, comptoirs des cinémas (dont le snack du
    -- ciné-parc Onyx de Rosewood, où l'Oncle Fusée est venu en 1954).
    ["KnoxVisitor.TVListing1954"] = {
        { 0.3, "Antiques" },                -- souvenirs : cartons des greniers, placards, couloirs, salons, vitrines
        { 1,   "ComicStoreDisplayComics" }, -- vitrines des magasins de BD (les collectionneurs)
        { 1,   "ComicStoreMagazines" },     -- étagères à revues des magasins de BD
        { 1,   "TheatreLiterature" },       -- comptoirs des cinémas et du snack du ciné-parc Onyx (Rosewood)
    },
    -- Reçu du prêteur sur gages : chez les prêteurs, et dans le coffre à armes du prêteur de Louisville.
    ["KnoxVisitor.PawnTicket"] = {
        { 1, "PawnShopCases" },             -- étagères des prêteurs sur gages
        { 2, "PawnShopGunsSpecial" },       -- coffre à armes du bureau du prêteur de Louisville
    },
    -- Note du 6 juillet 1993 : l'armée.
    ["KnoxVisitor.ArmyMemo"] = {
        { 1,   "ControlRoomCounter" },      -- comptoirs des réserves de l'armée et des salles de contrôle
        { 0.5, "ArmyStorageGuns" },         -- armurerie de l'armée (là où dormaient les XM-58)
        { 0.3, "LockerArmyBedroom" },       -- casiers des tentes de l'armée
    },
    -- Rapport de la Zone Juliette : l'armée, et la police (une copie pour les barrages).
    ["KnoxVisitor.JulietReport"] = {
        { 1.5, "ControlRoomCounter" },
        { 0.5, "LockerArmyBedroom" },       -- les soldats du cordon sont rentrés au camp
        { 0.5, "PoliceDesk" },              -- bureaux des commissariats
    },
    -- Le carnet de bord du visiteur et le badge de Junior : seulement dans la caisse K-7 du site (KnoxVisitor.SITE_LORE_ITEMS,
    -- KV_Lore.lua). 0.1.3 : la copie rare des laboratoires (TestingLab, 0,1) est retirée, avec l'accord du joueur.
}

local touched = {}
local appliedMultiplier = nil

function Lore.lootMultiplier()
    local m = tonumber(KV.sandbox("LoreLoot", 1.0)) or 1.0
    if m < 0 then m = 0 end
    return m
end

local function insertLoot(multiplier)
    if multiplier <= 0 then return 0 end
    if not ProceduralDistributions or not ProceduralDistributions.list then return 0 end
    local n = 0
    for fullType, entries in pairs(Lore.LOOT) do
        for _, e in ipairs(entries) do
            local list = ProceduralDistributions.list[e[2]]
            if list and list.items then
                table.insert(list.items, fullType)
                table.insert(list.items, e[1] * multiplier)
                touched[list] = true
                n = n + 1
            else
                print("[KnoxVisitor] lore loot list not found: " .. tostring(e[2]))
            end
        end
    end
    return n
end

-- Retire nos papiers des listes (nom de l'objet suivi de son poids : on retire les deux). Seulement les nôtres.
local function removeLoot()
    for list in pairs(touched) do
        local items = list.items
        for i = #items - 1, 1, -1 do
            if type(items[i]) == "string" and Lore.LOOT[items[i]] ~= nil then
                table.remove(items, i + 1)
                table.remove(items, i)
            end
        end
    end
    touched = {}
end

-- Les listes sont remplies au chargement du jeu, avant que les options de la sauvegarde soient connues ; on les
-- remplit à nouveau quand elles le sont, si l'option a changé, puis le serveur relit les listes (ItemPickerJava.Parse).
function Lore.onPreDistributionMerge()
    appliedMultiplier = Lore.lootMultiplier()
    insertLoot(appliedMultiplier)
end

function Lore.onInitGlobalModData()
    if not ProceduralDistributions or not ProceduralDistributions.list then return end
    local m = Lore.lootMultiplier()
    if m == appliedMultiplier then return end
    removeLoot()
    appliedMultiplier = m
    insertLoot(m)
    if not isClient() and ItemPickerJava and ItemPickerJava.Parse then
        ItemPickerJava.Parse()
    end
    print("[KnoxVisitor] lore loot multiplier from the save options: " .. tostring(m))
end

Events.OnPreDistributionMerge.Add(Lore.onPreDistributionMerge)
Events.OnInitGlobalModData.Add(Lore.onInitGlobalModData)
-- 0.7.2 : l'option changée sur un serveur en marche ne comptait qu'au redémarrage suivant : relue toutes les 10 minutes de jeu
if not isClient() then Events.EveryTenMinutes.Add(Lore.onInitGlobalModData) end
