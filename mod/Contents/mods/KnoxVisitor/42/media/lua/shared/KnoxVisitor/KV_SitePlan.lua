-- Knox Visitor : le plan du site du crash, case par case (fichier partagé, sans aucun appel au jeu).
--
-- KnoxVisitor.Site.Plan.build(endroit, taille, zombies, options) rend tout ce que le serveur doit faire, case par case,
-- pour un endroit (A à I), une taille (S, M, L) et un nombre de zombies. Le serveur l'applique au fil du chargement des
-- cases (server/KnoxVisitor/KV_SiteServer.lua). Le plan ne dépend que de ces paramètres : il est le même à chaque
-- partie et sur chaque machine (pas de ZombRand ici, seulement KnoxVisitor.hash).
--
-- 1. Le plan de la taille (KV_SiteLayouts.lua, repère local, entrée au sud) tourne pour que l'entrée regarde la piste
--    (KV_SiteRoutes.lua : côté S -> (u, v) ; N -> (-u, -v) ; E -> (v, -u) ; W -> (-v, u)), puis se pose au centre.
-- 2. Toute l'emprise (le carré de la taille, cordon compris) est nettoyée : arbres, buissons, herbes hautes, rochers
--    (en 0.3.0 seul un disque l'était, et un arbre restait dans le cordon). Les bas-côtés de la piste aussi.
-- 3. Les sols : le sol de la case change de sprite et reçoit des fondus accrochés (pas d'objet posé dessus), comme la
--    carte du jeu et la commande vanilla shovelGround (media/lua/server/ClientCommands.lua, Commands.object.shovelGround).
--    Règle des fondus de la carte du jeu, partout : un fondu accroché ne peut être ni décalé ni teinté case par case
--    (IsoObject.AttachExistingAnim écrit décalage et teinte dans l'IsoSprite partagé) ; on choisit donc des tuiles
--    entières, de la bonne matière, du bon côté : deux côtés qui se suivent -> demi-case (+1 N+W, +2 E+S, +3 S+W,
--    +4 E+N), un côté seul -> bande (+8 N, +9 W, +10 E, +11 S, ou la 2e série +12..+15) ; propriétés FloorAttachment
--    des tuiles (media/tile_definitions 42.22.2).
--    a) Le cratère et son sillon (0.1.2, version B « terre retournée » choisie par le joueur le 01/12/2026 ; en 0.1.1,
--       un disque, un anneau et une bande droite, recouverts d'une dalle de brûlé uni, avec des dents noires) :
--       - forme organique, la même à chaque chargement et chez chacun, calculée dans le repère local du plan (u vers
--         l'est, v vers le sud, soucoupe en (0, 0), sillon venu du nord-ouest : elle tourne avec le site) : champ de
--         distance (ovale étiré vers l'avant, bord ondulé ; sillon dont l'axe ondule et qui s'amincit, bout arrondi)
--         + bruit de valeur fixe (grille de KnoxVisitor.hash lissée, deux échelles : craterNoise) ; réglages
--         layout.crater (KV_SiteLayouts.lua) et P.CRATER_STYLE ; prototype crater_gen.py de l'étude du 01/12/2026 ;
--       - une matière par case : 0 herbe d'origine (le halo), 1 argile (bourrelet projeté surtout devant, plaques),
--         2 terre retournée, 3 brûlé (petit coeur, presque tout sous la soucoupe, et le début du sillon) ;
--       - nettoyage : une case dont les 4 voisines ont une même autre matière prend cette matière (passes dans l'ordre
--         du repère local) : aucune case isolée, aucun losange ;
--       - sols : brûlé = terre blends_natural_01_64/69/70/71 + brûlé plein floors_burnt_01_25 (moitié N+W) et _24
--         (E+S) ; terre = terre ; argile = blends_natural_01_96/101/102/103 ; herbe = le sol de la carte ;
--       - fondus : la case voisine non brûlée reçoit des morceaux de brûlé tournés vers le brûlé seulement (moitiés
--         24 E+S, 25 N+W, 26 S+W, 27 E+N ; bandes 16/20/29 N, 17/21/28 W, 18/22/30 E, 19/23/31 S) : jamais de brûlé
--         tourné vers une case non brûlée (la cause des dents noires de la 0.1.1) ; l'herbe d'origine mord sur
--         l'argile et la terre (f.grass) ; l'argile mord sur la terre (bloc 96) ; sur l'herbe, des mottes d'argile à
--         bord irrégulier tournées vers l'argile (blends_natural_01_120 à _127, une par côté) ; mottes retournées sur
--         34 % des cases de terre ; taches de suie overlay_grime_floor_01_12-15/21-23 (elles ne touchent pas les
--         bords de la case) ;
--       - objets : branches, cailloux, herbe sèche (d_generic_1_*), seulement sur une case libre (ni réservée, ni
--         objet du plan, ni piste).
--    b) La glissade de la moitié B près du poste et le dortoir brûlé (skid) : même brûlé que le cratère (terre + brûlé
--       plein), et ses voisines reçoivent les morceaux tournés vers lui (en 0.1.1 : sol brûlé plein sans fondu).
--    c) L'aire pour hélicoptère (helipad, version C « plaques d'atterrissage ») : terre ; au milieu, la grille
--       d'acier rouillée industry_01_38 accrochée sur la terre (ses trous laissent voir la terre ; posée en sol, on
--       verrait du noir) ; au bord, un anneau de terre, moitiés d'herbe aux coins et bandes ; taches de boue (P.MUD) et
--       d'huile (P.BLOTCH). En 0.1.1 : gravier clair blends_street_01_48/53/54/55, en carré net.
--    d) La piste, le parc et les ornières (road, berm) : terre ; du côté de l'herbe, la règle des chemins de terre de la
--       carte (0.4.0, version A « demi-cases vanilla » choisie par le joueur le 03/12/2026, étude des bords) : deux côtés
--       d'herbe qui se suivent -> la demi-case d'herbe (+1..+4), un côté seul -> la bande (+8..+11) (grassEdges, comme
--       l'aire) ; en 0.3.x, des bandes seulement : chaque case du bord d'une diagonale gardait sa pointe (bords en
--       escalier vus en jeu). Une diagonale de la piste a 4 rangées (une de plus du côté (sy, -sx)) : les demi-cases
--       mangent une demi-rangée de chaque bord, la terre visible garde la largeur des 3 rangées d'avant ; la baraque
--       radio (interior) : plancher.
--    e) Le couloir des véhicules (ruts ; 0.1.2, demande du joueur : « bien laisser l'espace dans l'entrée de la zone,
--       pour vraiment faire croire que le camion a pu charger la moitié de l'OVNI ») : layout.corridor = { u0, v0, u1,
--       v1 }, de la piste (v1, juste devant la porte du cordon) au bord du cratère (v0), 5 cases de large dans l'axe de
--       la piste : ornières de la même terre que la piste, boue sur une case sur cinq (P.RUTS_MUD) ; bords irréguliers
--       (la bande voisine prend une case sur trois, la suivante une sur dix, P.RUTS_EDGE, seulement contre une case de
--       terre), tirés dans le repère local (la même trace dans les 4 rotations) ; ses abords sont nettoyés. Rien n'y est
--       posé : les données (KV_SiteLayouts.lua) n'y mettent ni objet, ni clôture, ni véhicule (dev/test_site.lua).
--    L'herbe est notée en décalages (f.grass : +1..+4, +8..+15) : le serveur les ajoute au bloc d'herbe du sol d'origine
--    (16, 32 ou 48), que le plan ne connaît pas, et ne pose rien si la case n'était pas de l'herbe. Seul un sol naturel
--    (blends_natural_01_*) change : la chaussée de la route existante, un plancher ou une dalle posés par un joueur
--    restent tels quels.
-- 4. Les objets : tentes, caisses, gabions, projecteurs... en tuiles du jeu. Les tuiles orientées changent avec le
--    plan : tente 2 x 4 (camping_04_96 à _103, conteneur sur _100) ou 4 x 2 (camping_04_112 à _119, conteneur sur
--    _119), placées selon leur SpriteGridPos (media/tile_definitions) ; projecteurs, groupe, chaise pliante, WC
--    chimique : une tuile par direction. 0.1.2, finition du camp (version B « Grillage de Louisville », choisie par le
--    joueur le 01/12/2026, d'après le camp vanilla du barrage de la Dixie Highway à Louisville, 12455-12605 x
--    4165-4362) : gabions (P.HESCO) au lieu des blocs de béton, fûts de balisage et petits cônes (P.DECOR), désordre
--    (déchets, cartons, sacs, palettes, pneus) contre les tentes, les caisses et les véhicules, tables et chaises
--    pliantes, caisses grises usées (P.CRATES), fûts surtout vert foncé (P.BARRELS), radio posée SUR sa table (onTable).
--    Les clôtures, murets de sacs, cabines de WC et panneaux sont des bords de case (section 7 de P.build, stepEdges) :
--    layout.walls = { { famille, u, v, côté } } (P.EDGES), layout.signs = { { u, v, côté, sorte } } (P.SIGNS).
--    Le cordon : grillage de chantier à concertina (heras, comme le périmètre de Louisville ; on ne le franchit pas),
--    muret de sacs une rangée derrière sur la face de l'entrée, gabion au bout et toutes les 3 cases, gabion à chaque
--    coin ; l'entrée (demande du joueur) : une porte de chantier de 7 cases grande ouverte dans l'axe de la piste, ses
--    battants rabattus le long de la clôture, dehors, un gabion au bout ; nids de sacs, gabions, cônes et panneaux de
--    part et d'autre, jamais dans le passage ; pas de chicane. En L, un anneau de barbelé sur piquets autour du cratère,
--    avec sa porte de 7 cases dans l'axe du couloir.
-- 5. Les cases réservées : la soucoupe, les véhicules, les cases possibles de la caisse K-7. Rien d'autre n'y est posé.
--    La soucoupe vient du lot « soucoupe » (server/KnoxVisitor/KV_Saucer.lua) : trois groupes, A (grande moitié),
--    B (moitié relevée) et D (débris). La scène est centrée sur le centre du cratère et tourne avec le site
--    (KnoxVisitor.Saucer.pairOffset : case centre de chaque groupe ; footprint : ses cases ; sens des aiguilles vu de
--    dessus). Chaque case de soucoupe garde son morceau à poser (op.saucer) : le serveur le pose avec
--    KnoxVisitor.Saucer.placeOne quand il construit la case, bloc par bloc comme le reste. Les groupes posés au cratère
--    sont dans options.saucerGroups (A, B et D par défaut ; la moitié B ira peut-être sur la remorque de la mini base).
--    Sans le lot « soucoupe » : les abris en bâche de la 0.3.0 au centre, et les débris du plan.
-- 6. Les zombies : beaucoup, surtout des soldats (le butin doit se mériter). Par défaut S 40, M 80, L 120 (option
--    jusqu'à 300). Parts : armée 60 % (soldats en casque et gilet pare-balles : tenue KV_ArmyCombat de
--    media/clothing/clothing.xml ; officiers en uniforme de service), combinaisons 25 % autour de la soucoupe,
--    scientifiques 7 %, soignants 5 %, cuisiniers et mécaniciens 3 % (s'il y a leurs zones). Chaque zombie a sa case
--    dans sa zone : il naît quand sa case est construite, bloc par bloc comme les objets. 0.1.2 : jamais sur une case
--    qui touche un véhicule, le convoi ou la soucoupe (B.nearBig), sauf si toute sa zone y touche.
--    0.4.0 : plus de civils (armée 63 %, combinaisons 37 %), puis « tous les types de militaires » (P.MIX) : soldats
--    en casque 45 % (officiers compris), en masque à gaz 18 % (KV_ArmyNBC), combinaisons kaki de l'armée 22 %
--    (KV_HazmatArmy), combinaisons jaunes du jeu 15 % (HazardSuit, au plus près de la soucoupe).
--    0.4.1 : les soldats portent la tenue du jeu ArmyCamoGreen (casque ou chapeau de brousse, sans gilet pare-balles ni
--    masque à gaz) ; KV_ArmyCombat et KV_ArmyNBC ne servent plus qu'aux anciennes sauvegardes.
--
-- Forme du plan rendu :
--   plan.squares[« x,y »] = { x, y, clear = vrai, floor = { base, overlays = {...}, grass = { décalages }, kind },
--     objs = { { sprite, fill, surface, k7, edge = "N" | "W" | "NW" | "P" (bord, coin, poteau seul), sign = "N" | "W",
--     decor } }, edges = { N = famille, W = famille } (bords posés), items = { type complet }, fluids = { { type complet,
--     liquide, litres au plus } } (0.6.1 : le jerrycan), zombies = { { tenue, femmes % } },
--     saucer = { { groupe, x centre, y centre, rotation } }, props = { { nom, x centre, y centre, rotation } },
--     reserved = "saucer" | "vehicle" | "convoy" | "ramps" (0.6.5 : sous les rampes baissées) | "k7" | "building",
--     bld = vrai (case de la guérite ou du mirador) }
--   plan.blocks[« bx,by »] = { clés des cases } (blocs de 8 x 8 cases du monde, ceux du chargement du jeu)
--   plan.units = { { id, kind = "k7" | "vehicle" | "convoy" | "roof" | "building", keys = {...}, ... } } : ce qui prend
--     plusieurs cases ; le serveur le pose quand toutes ses cases sont chargées et construites. « roof » : un toit plat,
--     { sprite, z = 1, keys = cases intérieures, grime = { [clé] = fondus de suie }, bld } (baraque radio, section 7 ;
--     guérite, section 7c : bld = vrai). « building » : le mirador, { keys = cases du bloc, parts = { { x, y, z, kind =
--     "F" | "O" | "S", sprite, edge } } } (section 7c).
--   plan.bbox = { x0, y0, x1, y1 } ; plan.x, plan.y (centre), plan.side, plan.size, plan.spot, plan.zombieTotal.
--   0.4.0 : plan.zombieByOutfit, plan.postZombieByOutfit = { [tenue] = nombre } (après le mélange P.MIX).
-- 7. Le poste d'écoute de l'armée (« mini base », variante V1 choisie par le joueur ; KV_SitePost.lua), à côté du
--    site L, déjà là avant le crash : grillage haut, salle radio, paraboles, tentes, dortoir brûlé, parc, et
--    le convoi : le camion à remorque qui emportait la moitié B de la soucoupe. En accessoire 3D du lot « soucoupe »
--    (options.props = KnoxVisitor.Props, server/KnoxVisitor/KV_Props.lua) : son pare-chocs avant sur la case du
--    poste (truck.front, truck.heading de KV_SitePost.lua), rotation donnée par Props.rotFor, case centre = case du
--    pare-chocs - Props.frontOffset (comme Props.placeFront) ; chaque case de son emprise (Props.footprint) garde ses
--    morceaux à poser (op.props) et le serveur les pose avec Props.placeOne quand il construit la case, bloc par bloc
--    comme la soucoupe. 0.2.0 : avec nos véhicules conduisibles (options.convoy = "vehicles", scripts de
--    KV_Convoy.txt), unité « convoy » posée par S.placeConvoy : fx, fy = point du pare-chocs avant du tracteur (un coin
--    de case : le milieu de la voie réservée, sur le bord avant de la case du pare-chocs), heading = sens de marche
--    dans le monde ; pfx, pfy, prop = la case du pare-chocs de l'accessoire, pour le repli (véhicules impossibles à
--    poser). Sans accessoire ni véhicules, la moitié B est posée au sol à sa place
--    (lot « soucoupe »), ou des débris. Seulement en taille L
--    (options.post). Mêmes règles que le site : construit case par case, ses zombies (options.postZombies, 60 par
--    défaut) naissent avec leurs cases, presque tous des soldats (ArmyCamoGreen depuis la 0.4.1), quelques
--    officiers et tireurs en Ghillie. Posé en miroir (u -> -u) là où la route existante gêne (P.POST_MIRROR : A, d'après l'étude). Les
--    objets du plan L posés devant l'entrée (v > demi-côté : le contrôle de la piste et la camionnette brûlée) sont dans
--    la zone du poste : ils passent en miroir avec lui, pour que le camion du poste, garé du côté opposé au poste, ne
--    tombe jamais sur eux (revue M-6). La piste (3 cases) reste libre pour les véhicules, en miroir ou non.
--    Les murs (baraque), grillages et murets de sacs (post.walls) sont des tuiles posées sur un bord de case, comme le
--    cordon ; ses panneaux (post.signs) sont accrochés au grillage. 0.1.2 : le convoi est garé dehors, au bord de la
--    piste, du côté opposé au poste : il ne touche ni la piste, ni le couloir, ni la porte du cordon.
--    La baraque radio (0.1.2, version B choisie par le joueur ; en 0.1.1 des parois blanches de remorque, sans toit) :
--    murs en panneaux militaires olive, ceux de la grande tente du jeu (location_military_tent_01_0 W, _1 N, _2 coin,
--    fenêtres _9 N / _8 W, portes _11 N / _10 W) ; le pilier _3 (WallSE) ferme le coin sud-est, calculé dans le repère
--    du monde (après rotation, le coin sud-est du plan n'est plus au sud-est) ; toit plat : la tuile de sol
--    industry_trucks_01_38 (solidfloor) posée à z = 1 sur chaque case intérieure, salie de suie, par l'unité « roof »
--    une fois les cases construites (sinon, sous le toit, elles ne seraient plus « dehors » et resteraient vides). Le
--    jeu B42 cache tout seul un étage construit hors d'un bâtiment de la carte quand il passerait devant le joueur
--    (FBORenderCutaways$OrphanStructures, IsoGridSquare.getPlayerBuiltFloor) ; un toit en pente (tuiles roofs_* ou de
--    tente, sans solidfloor) ne le serait pas.
-- 7c. La guérite et le mirador (0.1.3, version A « Barrage de Louisville », choisie par le joueur le 02/12/2026 ;
--    KV_SiteBuildings.lua, étape 5c P.stepBuildings, avant stepUnits pour que les cases possibles de la K-7 ne prennent
--    pas une case du mirador) : une guérite préfabriquée grise à toit vert à côté du couloir du convoi (jamais dedans),
--    et en M et L le mirador métallique du barrage de Louisville, recopié case par case (deux volées, cabine à z = 2,
--    toit à z = 3), près de l'anneau du cratère. Le plan dit tout, le serveur pose tout : les murs et les meubles avec
--    leurs cases, le toit de la guérite en unité « roof », les marches et les étages du mirador en unité « building »
--    (S.placeBuilding). Leurs cases sont réservées (reserved = "building") et stepEdges ne pose aucun bord sur elles ni
--    sur un mur de la guérite (B.bldEdges).
-- 9c. Le barrage de police (0.4.0, variante C « Contrôle mixte police-armée » choisie par le joueur le 02/12/2026 ;
--    KV_SiteRoadblock.lua, P.stepRoadblock, après tous les zombies) : là où la piste quitte la route existante, des
--    cônes en travers de la bouche (la voie de 5 cases reste ouverte au convoi), murets de sacs et barrières sur les
--    bas-côtés, la voiture de la police d'État et un pick-up de l'armée garés le long de la piste (unités « vehicle »,
--    rb = vrai), 2 policiers et 2 soldats. Ses objets et zombies portent rb = vrai, ses cases op.rb = vrai ; un
--    morceau qui ne tient pas est sauté (plan.roadblock = { x, y, toward, side, placed, skipped, units }) ;
--    options.roadblock == false : pas de barrage (monde commencé avant la 0.4.0).
-- Crochet en plus : options.annex(plan, outils) est appelé avant l'index des blocs ; il peut ajouter des cases
-- (outils.at(x, y)) et des unités (table.insert(plan.units, ...)).

KnoxVisitor = KnoxVisitor or {}
local KV = KnoxVisitor
KV.Site = KV.Site or {}
local Site = KV.Site
-- 0.1.3 : la table est gardée si le fichier est relu (KV_SiteBuildings.lua le demande par require et y ajoute
-- P.stepBuildings et ses données)
local P = Site.Plan or {}
Site.Plan = P

local function hash(a, b, salt)
    if KV.hash then return KV.hash(a, b, salt) end
    local h = ((a or 0) * 73856093 + (b or 0) * 19349663 + (salt or 0) * 83492791) % 1000003
    if h < 0 then h = h + 1000003 end
    return h
end

P.BLOCK = 8
-- Sols (section 3 de l'en-tête ; tuiles et propriétés vérifiées dans media/tile_definitions 42.22.2 :
-- python3 -I dev/pz_tiles.py '<motif>' --props).
local function tileList(prefix, list)
    local out = {}
    for i, n in ipairs(list) do out[i] = prefix .. n end
    return out
end
P.DIRT = tileList("blends_natural_01_", { 64, 69, 70, 71 })     -- terre (FloorMaterial Dirt)
P.CLAY = tileList("blends_natural_01_", { 96, 101, 102, 103 })  -- argile (Clay)
P.CLAY_BLEND = 96                                           -- bloc de fondus de l'argile : 96 + 1..4, 8..15
-- mottes d'argile à bord irrégulier : une tuile par côté (FloorAttachmentN, W, E ou S), deux dessins
P.CLAY_BLOB = { N = tileList("blends_natural_01_", { 120, 124 }), W = tileList("blends_natural_01_", { 121, 125 }),
                E = tileList("blends_natural_01_", { 122, 126 }), S = tileList("blends_natural_01_", { 123, 127 }) }
-- brûlé plein : les deux moitiés douces N+W puis E+S couvrent la case (97 % du losange, étude zone_crash § 1.1)
P.BURNT_FULL = { "floors_burnt_01_25", "floors_burnt_01_24" }
P.BURNT_HALF = { { "N", "W", "floors_burnt_01_25" }, { "E", "S", "floors_burnt_01_24" },
                 { "S", "W", "floors_burnt_01_26" }, { "E", "N", "floors_burnt_01_27" } }
P.BURNT_BAND = { N = tileList("floors_burnt_01_", { 16, 20, 29 }), W = tileList("floors_burnt_01_", { 17, 21, 28 }),
                 E = tileList("floors_burnt_01_", { 18, 22, 30 }), S = tileList("floors_burnt_01_", { 19, 23, 31 }) }
-- petites taches rondes de suie ou d'huile (FloorOverlay ; elles ne touchent pas les bords de la case)
P.BLOTCH = tileList("overlay_grime_floor_01_", { 12, 13, 14, 15, 21, 22, 23 })
P.MUD = tileList("overlay_grime_floor_01_", { 27, 32, 33, 40, 41, 42, 44 })   -- taches de boue brune (aire)
P.HELIPAD_GRATE = "industry_01_38"   -- grille d'acier rouillée, accrochée sur la terre (solidfloor, transparentFloor)
-- un bloc de fondus du jeu : demi-cases (deux côtés qui se suivent) et bandes (un côté)
P.BLEND_HALF = { { "N", "W", 1 }, { "E", "S", 2 }, { "S", "W", 3 }, { "E", "N", 4 } }
P.GRASS_BAND = { N = 8, W = 9, E = 10, S = 11 }   -- + début du bloc d'herbe (16, 32 ou 48) : bande d'herbe de ce côté
-- Le couloir des véhicules (layout.corridor, en-tête 3e) : ornières de terre ; la bande d'à côté en prend une case
-- sur trois, celle d'après une sur dix, à côté d'une case de terre (bords irréguliers) ; boue sur une case sur cinq.
P.RUTS_EDGE = { 34, 10 }
P.RUTS_MUD = 20
P.INTERIOR = "floors_interior_tilesandwood_01_41"
-- objets du cratère (d_generic_1_* : CustomName Twigs, 4Stones, FlatStone, Stone2 ; herbe sèche)
P.DECOR_ROCKS = tileList("d_generic_1_", { 23, 24, 25, 40, 41, 43, 8, 11, 14, 15, 44, 45, 47 })   -- cailloux et branches
P.DECOR_TWIGS = tileList("d_generic_1_", { 8, 11, 14, 15, 44, 45, 47 })
P.DECOR_DRY = tileList("d_generic_1_", { 0, 1, 2, 3, 26, 27, 29, 30, 23, 41 })                    -- herbe sèche, cailloux
-- Le cratère, version B « terre retournée » (réglages de l'étude du 01/12/2026, crater_gen.py, VERSIONS["B"]).
P.CRATER_STYLE = { size = 0.92, core = 0.66, front = 1.2, slideLen = 1.0, slideW = 0.66, slideBurn = 0.35,
                   edgeNoise = 0.6, burnNoise = 0.6, burn = 0.75, ring = 0.24, halo = 0.40, holes = 1.0, clayIn = 0.70,
                   wobble = 1.4 }
P.CRATER_KIND = { [0] = "halo", [1] = "clay", [2] = "dirt", [3] = "burnt" }   -- matière -> floor.kind
P.CRATER_PASSES = 2   -- passes du nettoyage des cases isolées
-- Toit de la baraque : suie le long des bords (dégradés de bord, côté sombre vers l'extérieur)
P.ROOF_SOOT = { W = "overlay_grime_floor_01_0", N = "overlay_grime_floor_01_1", S = "overlay_grime_floor_01_8",
                E = "overlay_grime_floor_01_9" }
-- Tuiles posées sur un bord de case (N ou W), par famille ; corner = une tuile qui fait les deux bords d'une case
-- (media/tile_definitions 42.22.2 ; étude du poste B_base.md § 3). 0.1.2 (finition du camp) : postN / postW = la
-- tuile avec son poteau (au coin nord-ouest de la case, comme le jeu), every = un poteau toutes les n cases, post = le
-- poteau seul (bout de ligne ou coin qui n'est le coin nord-ouest d'aucune tuile de la famille) ; barbelé vanilla en
-- 13985,4707 (poteau toutes les 3 ou 4 cases, coin, bout) ; grillage et murets du camp de Louisville (12455-12605 x
-- 4165-4362) ; cabine de WC bleue en 12458,4227.
P.EDGES = {
    wire = { N = { "fencing_01_21" }, W = { "fencing_01_20" }, postN = "fencing_01_17", postW = "fencing_01_16",
             corner = "fencing_01_18", post = "fencing_01_19", every = 3 },        -- barbelé sur piquets (anneau du cratère)
    heras = { N = { "fencing_01_88", "fencing_01_89" }, W = { "fencing_01_90", "fencing_01_91" },
              corner = "fencing_01_92" },                -- grillage de chantier à concertina (cordon ; CantClimb)
    sandbag = { N = { "carpentry_02_13" }, W = { "carpentry_02_12" }, corner = "carpentry_02_14" },   -- murets de sacs
    fence_cl = { N = { "fencing_01_56", "fencing_01_57" }, W = { "fencing_01_58", "fencing_01_59" }, corner = "fencing_01_60",
                 post = "fencing_01_61" },
    fence_cl_burnt = { N = { "fencing_burnt_01_48", "fencing_burnt_01_49" }, W = { "fencing_burnt_01_50", "fencing_burnt_01_51" },
                       corner = "fencing_burnt_01_52", post = "fencing_burnt_01_53" },
    gate_cl = { N = { "fixtures_doors_fences_01_131" }, W = { "fixtures_doors_fences_01_130" } },   -- portail ouvert
    potty = { N = { "fixtures_bathroom_02_21" }, W = { "fixtures_bathroom_02_20" }, corner = "fixtures_bathroom_02_22",
              post = "fixtures_bathroom_02_23" },        -- cabine de WC bleue
    potty_door = { N = { "fixtures_bathroom_02_11" }, W = { "fixtures_bathroom_02_10" } },   -- son encadrement, sans porte
    -- baraque radio : panneaux militaires olive (WallW, WallN, WallNW, pilier WallSE ; MaterialType Fabric)
    wall_canvas = { N = { "location_military_tent_01_1" }, W = { "location_military_tent_01_0" },
                    corner = "location_military_tent_01_2", se = "location_military_tent_01_3" },
    window_canvas = { N = { "location_military_tent_01_9" }, W = { "location_military_tent_01_8" } },
    door_canvas = { N = { "location_military_tent_01_11" }, W = { "location_military_tent_01_10" } },   -- encadrement ouvert
    wall_burnt = { N = { "walls_burnt_01_1" }, W = { "walls_burnt_01_0" }, corner = "walls_burnt_01_2" },
    door_burnt = { N = { "walls_burnt_01_11" }, W = { "walls_burnt_01_10" } },
}
-- Panneaux muraux (MoveType WallObject) : toujours accrochés à un bord, jamais posés seuls (0.1.1 : panneaux qui
-- flottaient). Un bord N prend les tuiles « Facing S », un bord W les tuiles « Facing E » ; pancarte de 2 cases : la
-- 2e vers +x (bord N) ou +y (bord W) (carte : 19 en x, 20 en x + 1 sur un grillage ; 28 en y, 27 en y + 1, 2542,10948).
P.SIGNS = {
    restricted = { N = { "location_military_generic_01_19", "location_military_generic_01_20" },
                   W = { "location_military_generic_01_28", "location_military_generic_01_27" } },
    army = { N = { "location_military_generic_01_16", "location_military_generic_01_17" },
             W = { "location_military_generic_01_25", "location_military_generic_01_24" } },
    warning = { N = { "location_military_generic_01_21" }, W = { "location_military_generic_01_29" } },
}
-- Gabions « Military Barrier » (solidtrans : bloquent comme une caisse ; Louisville en a 264, aucun bloc de béton)
P.HESCO = { "fencing_01_96", "fencing_01_96", "fencing_01_96", "fencing_01_97", "fencing_01_96", "fencing_01_100" }
-- 0.6.5 : rangées derrière la place du convoi où tombent ses rampes baissées (charnière z -7,98, pied z -10, dans le
-- repère de la remorque : KV_ConvoyRamps.lua) ; rien n'y est posé (stepConvoy, réserve « ramps »)
P.RAMP_LANDING = 3
-- Décor et désordre, une tuile au hasard fixe (tuiles relevées au camp de Louisville)
P.DECOR = {
    drum = { "street_decoration_01_27" },                        -- fût de balisage orange et noir
    cone_line = { "street_decoration_01_26" },                   -- petit cône des lignes de l'approche (1 toutes les 3 cases)
    trash = { "trash_01_0", "trash_01_2", "trash_01_4", "trash_01_5", "trash_01_7", "trash_01_9", "trash_01_11",
              "trash_01_17", "trash_01_25", "trash_01_28", "trash_01_30", "trash_01_31" },
    trashbag = { "trash_01_41", "trash_01_48" },
    box = { "trashcontainers_01_26", "trashcontainers_01_27", "trashcontainers_01_24" },
    pallet = { "construction_01_5", "location_military_knox_01_0" },
    tires = { "location_business_machinery_01_40", "location_business_machinery_01_48" },
    gen_small = { "appliances_misc_01_0" },
}
P.POST_MIRROR = { A = true }   -- étude du poste (place_bases.json) : à A, la route goudronnée gêne à droite
P.POST_OUTFIT = {               -- tenues du poste : soldats en tenue de combat ; la salle radio : opérateurs sans casque
    ArmyCamoGreen = "ArmyCamoGreen", ArmyServiceUniform = "ArmyServiceUniform", HazardSuit = "HazardSuit", Ghillie = "Ghillie",
}
-- 0.4.0 : Ghillie n'existe qu'en homme (clothing.xml du jeu) ; une femme en Ghillie restait nue (pickOutfitFemale
-- @12-17 rend 0, IsoZombie.dressInPersistentOutfitID @24-28 s'arrête). Toute tenue à femmes > 0 doit exister pour
-- les deux sexes (contrôlé par dev/test_site.lua).
-- 0.4.0 : KV_ArmyNBC et KV_HazmatArmy viennent du mélange (P.MIX), avec les femmes de la tenue qu'ils remplacent.
P.POST_FEMALE = { KV_ArmyCombat = 15, ArmyCamoGreen = 15, ArmyServiceUniform = 20, HazardSuit = 40, Ghillie = 0,
                  KV_ArmyNBC = 15, KV_HazmatArmy = 40 }
P.SIDES = { "N", "W", "E", "S" }
local DIR = { N = { 0, -1 }, S = { 0, 1 }, E = { 1, 0 }, W = { -1, 0 } }
P.SIDE_ANGLE = { S = 0, W = 90, N = 180, E = 270 }

-- Zombies : tenue du plan d'origine -> catégorie, tenue posée, femmes (%).
P.ZOMBIE = {
    -- 0.4.1 (essai du joueur du 03/12/2026 : des soldats en culotte au site) : la tenue militaire de base du jeu
    -- (ArmyCamoGreen) remplace nos tenues KV_ArmyCombat et KV_ArmyNBC, qui laissaient des zombies en sous-vetements
    ArmyCamoGreen = { cat = "army", outfit = "ArmyCamoGreen", female = 15 },
    ArmyServiceUniform = { cat = "army", outfit = "ArmyServiceUniform", female = 20 },
    HazardSuit = { cat = "hazmat", outfit = "HazardSuit", female = 40 },
    -- 0.4.0 (essai du joueur du 02/12/2026 : « que des militaires, en combinaison contre les maladies ») : plus de
    -- civils. Les zones des scientifiques, médecins et infirmières du plan d'origine gardent leur place, en combinaison
    -- de protection ; celles du cuisinier et du mécanicien, en soldats.
    MadScientist = { cat = "hazmat", outfit = "HazardSuit", female = 40 },
    Doctor = { cat = "hazmat", outfit = "HazardSuit", female = 50 },
    Nurse = { cat = "hazmat", outfit = "HazardSuit", female = 80 },
    Cook_Generic = { cat = "army", outfit = "ArmyCamoGreen", female = 15 },
    Mechanic = { cat = "army", outfit = "ArmyCamoGreen", female = 15 },
}
-- 0.4.0 : les parts des civils (science 7 %, médecins 5 %, intendance 3 %) rejoignent leurs nouvelles catégories.
P.SHARES = { army = 0.63, hazmat = 0.37 }
P.CAT_ORDER = { "army", "hazmat" }
-- 0.4.0, « tous les types de militaires » (choix du joueur du 02/12/2026 : « J'aimerais beaucoup tous les types de
-- militaires », variantes A + B + C de la page des tenues) : chaque catégorie mélange deux tenues. Parts sur 100 zombies
-- du site : soldats en casque 45 (KV_ArmyCombat ; en M et L, les officiers en uniforme de service en font partie),
-- soldats en masque à gaz 18 (KV_ArmyNBC), combinaisons kaki de l'armée 22 (KV_HazmatArmy), combinaisons jaunes du jeu
-- 15 (HazardSuit). Les zones gardent leur place et leurs nombres ; une fois tous les zombies placés, dans chaque
-- catégorie, round(n x share / part de la catégorie) zombies de la tenue « from » passent à la tenue « to »
-- (mixOutfits) :
--   - pick = "hash" : masques à gaz tirés au hasard fixe parmi les soldats en casque de toutes les zones, chaque
--     patrouille en a ; jamais les officiers, ni les opérateurs radio du poste (tenue ArmyCamoGreen) ;
--   - pick = "far" : les combinaisons les plus loin du centre du cratère deviennent kaki ; les jaunes restent au plus
--     près de la soucoupe (le coeur de la zone du cratère), les kaki autour, et dans les zones des scientifiques et
--     des médecins.
-- Le poste d'écoute (taille L) suit la même règle avec ses propres nombres (catégorie : P.ZOMBIE de la tenue de sa
-- zone ; le Ghillie n'en a pas) : environ 16 masques à gaz sur 60, et ses 3 combinaisons de « LA CHARGE » (loin du
-- cratère) : 2 kaki, 1 jaune. Toutes ces tenues existent pour les deux sexes (dev/test_site.lua, cas « tenues »).
-- 0.4.1 : plus de soldats en masque a gaz (KV_ArmyNBC laissait des zombies en sous-vetements) ; les soldats restent
-- dans la tenue de base du jeu (ArmyCamoGreen).
P.MIX = {
    { cat = "hazmat", from = "HazardSuit", to = "KV_HazmatArmy", share = 22, pick = "far" },
}
P.DEFAULT_ZOMBIES = { S = 40, M = 80, L = 120 }

-- La soucoupe cassée : groupes posés au cratère par défaut (lot « soucoupe » : A, B, D).
P.SAUCER_GROUPS = { "A", "B", "D" }
P.CRATER_WITH_POST = { "A", "D" }     -- avec le poste : la moitié B est sur la remorque du camion du poste
P.HEADING_ANGLE = { W = 0, N = 90, E = 180, S = 270 }   -- véhicules du convoi (S.placeConvoy) : 0 = vers l'ouest
-- Sans le lot « soucoupe » : les abris en bâche de la 0.3.0 au milieu du cratère (deux abris de 2 x 2 cases).
P.FALLBACK_SHELTERS = { { -2, -1, "camping_03_14" }, { -1, -1, "camping_03_15" }, { -2, 0, "camping_03_8" },
                        { -1, 0, "camping_03_9" }, { 0, -1, "camping_03_14" }, { 1, -1, "camping_03_15" },
                        { 0, 0, "camping_03_8" }, { 1, 0, "camping_03_9" } }

---------------------------------------------------------------------------------------------------
-- Rotation du plan.
function P.rot(side, u, v)
    if side == "N" then return -u, -v end
    if side == "E" then return v, -u end
    if side == "W" then return -v, u end
    return u, v
end

function P.rotDir(side, facing)
    local d = DIR[facing]
    if not d then return facing end
    local x, y = P.rot(side, d[1], d[2])
    for k, v in pairs(DIR) do
        if v[1] == x and v[2] == y then return k end
    end
    return facing
end

-- Un point (pas une case) du repère du plan -> point du monde, relatif à la case centre : P.rot tourne les cases
-- autour du milieu de la case (0, 0), c'est-à-dire autour du point (0,5 ; 0,5). Un coin de case reste un coin de case.
function P.rotPoint(side, pu, pv)
    local x, y = P.rot(side, pu - 0.5, pv - 0.5)
    return x + 0.5, y + 0.5
end

-- Rectangle (u, v) de w x h cases -> décalage du coin nord-ouest et taille, après rotation.
function P.rotRect(side, u, v, w, h)
    local x1, y1 = P.rot(side, u, v)
    local x2, y2 = P.rot(side, u + w - 1, v + h - 1)
    return math.min(x1, x2), math.min(y1, y2), math.abs(x2 - x1) + 1, math.abs(y2 - y1) + 1
end

-- Un bord de case (N = bord nord, W = bord ouest) après rotation : la case qui le porte et son côté (N ou W).
-- Calcul en coordonnées doublées (milieu du bord), pour rester en nombres entiers.
function P.rotEdge(side, u, v, edge)
    local X, Y
    if edge == "N" then X, Y = 2 * u, 2 * v - 1 else X, Y = 2 * u - 1, 2 * v end
    local RX, RY = P.rot(side, X, Y)
    if RY % 2 ~= 0 then
        return math.floor(RX / 2), math.floor((RY + 1) / 2), "N"
    end
    return math.floor((RX + 1) / 2), math.floor(RY / 2), "W"
end

---------------------------------------------------------------------------------------------------
-- Les objets du plan : tuiles selon l'orientation (vérifiées dans media/tile_definitions 42.22.2 :
-- SpriteGridPos, Facing, container).
local function tent(nsBase, nsList, weBase, weList, nsContainer, weContainer)
    return { ns = nsList, we = weList, nsContainer = nsContainer, weContainer = weContainer, nsBase = nsBase, weBase = weBase }
end
-- { dx, dy, n } : tuile camping_04_<n> posée à (dx, dy) du coin nord-ouest.
P.TENTS = {
    tent_green = tent(96, { { 0, 3, 96 }, { 0, 2, 97 }, { 0, 1, 98 }, { 0, 0, 99 }, { 1, 3, 100 }, { 1, 2, 101 }, { 1, 1, 102 }, { 1, 0, 103 } },
                      112, { { 0, 0, 112 }, { 1, 0, 113 }, { 2, 0, 114 }, { 3, 0, 115 }, { 0, 1, 116 }, { 1, 1, 117 }, { 2, 1, 118 }, { 3, 1, 119 } },
                      100, 119),
    tent_yellow = tent(0, { { 0, 3, 0 }, { 0, 2, 1 }, { 0, 1, 2 }, { 0, 0, 3 }, { 1, 3, 4 }, { 1, 2, 5 }, { 1, 1, 6 }, { 1, 0, 7 } },
                       16, { { 0, 0, 16 }, { 1, 0, 17 }, { 2, 0, 18 }, { 3, 0, 19 }, { 0, 1, 20 }, { 1, 1, 21 }, { 2, 1, 22 }, { 3, 1, 23 } },
                       4, 23),
}
local FACING4 = function(prefix, e, s, w, n)
    return { E = prefix .. e, S = prefix .. s, W = prefix .. w, N = prefix .. n }
end
P.FACED = {
    flood = FACING4("lighting_outdoor_01_", 48, 49, 50, 51),
    generator = FACING4("appliances_misc_01_", 4, 5, 6, 7),
    locker = FACING4("location_military_generic_01_", 23, 22, 31, 30),   -- casier (militarylocker) : 22 S, 23 E, 30 N, 31 W
}
P.FACED_FILL = { locker = "locker" }
-- caisses militaires : 8 et 9 = grises usées (la plus posée à Louisville), 0 et 1 = vertes
P.CRATES = { "location_military_generic_01_0", "location_military_generic_01_8", "location_military_generic_01_1",
             "location_military_generic_01_9" }
P.BARRELS = { "location_military_generic_01_6", "location_military_generic_01_14", "location_military_generic_01_15" }
-- 0.6.1 : le jerrycan du point de carburant (objet « jerrycan » des plans) : le jerrycan du jeu (20 L, né plein), vidé
-- puis rempli de 0 à « max » litres d'essence par le serveur (KV_SiteServer.lua, S.groundFluid)
P.JERRYCAN = { item = "Base.JerryCan", fluid = "Petrol", max = 5 }
P.K7_SPRITE = "location_military_generic_01_0"

---------------------------------------------------------------------------------------------------
-- Répartition « au plus fort reste » : n en parts proportionnelles aux poids, somme exacte.
local function apportion(n, weights)
    local total = 0
    for _, w in ipairs(weights) do total = total + w end
    local out, rem, used = {}, {}, 0
    for i, w in ipairs(weights) do
        local exact = (total > 0) and (n * w / total) or 0
        out[i] = math.floor(exact)
        rem[i] = { i = i, r = exact - out[i] }
        used = used + out[i]
    end
    table.sort(rem, function(a, b) if a.r == b.r then return a.i < b.i end return a.r > b.r end)
    local k = 1
    while used < n and #rem > 0 do
        out[rem[k].i] = out[rem[k].i] + 1
        used = used + 1
        k = k % #rem + 1
    end
    return out
end
P.apportion = apportion

---------------------------------------------------------------------------------------------------
-- Le poste en coordonnées du plan (miroir u -> -u si besoin) : rectangles nettoyés, sols, objets, bords (grillage,
-- murs de la baraque), zones, camion.
function P.postLayer(post, mirror, spotId)
    local function mu(u) if mirror then return -u end return u end
    local function mrect(u, w) if mirror then return -(u + w - 1) end return u end
    local function mface(f) if not mirror then return f end if f == "E" then return "W" elseif f == "W" then return "E" end return f end
    local function medge(u, side) if mirror and side == "W" then return -u + 1 end return mu(u) end
    local out = { clear = {}, floor = { road = {}, berm = {}, skid = {}, interior = {} }, objects = {}, edges = {}, zones = {},
                  huts = {} }
    for _, r in ipairs(post.clear) do
        local a, b = mu(r[1]), mu(r[3])
        table.insert(out.clear, { math.min(a, b), r[2], math.max(a, b), r[4] })
    end
    local FLOORS = { road = "road", ruts = "berm", skid_edge = "berm", skid = "skid" }
    for kind, list in pairs(post.floors) do
        local into = out.floor[FLOORS[kind] or "berm"]
        for i = 1, #list - 1, 2 do table.insert(into, mu(list[i])); table.insert(into, list[i + 1]) end
    end
    for _, o in ipairs(post.objects) do
        local c = {}
        for k, v in pairs(o) do c[k] = v end
        c.u = mrect(o.u, o.w)
        c.facing = mface(o.facing)
        c.post = true
        if o.kind == "hut" or o.kind == "hut_burnt" then
            -- murs sur les bords : nord et sud (bord nord de la rangée v + h), ouest et est (bord ouest de la colonne u + w) ;
            -- famille des murs : P.EDGES.wall_<walls>, window_<walls>, door_<walls> (dortoir : murs brûlés, sans fenêtre)
            local burnt = o.kind == "hut_burnt"
            local fam = burnt and "burnt" or (o.walls or "canvas")
            local wall = "wall_" .. fam
            local mid = c.u + math.floor(c.w / 2)
            for u = c.u, c.u + c.w - 1 do
                table.insert(out.edges, { u, c.v, "N", (u == mid and not burnt) and ("window_" .. fam) or wall })
                table.insert(out.edges, { u, c.v + c.h, "N", (u == mid) and ("door_" .. fam) or wall })
            end
            -- pilier du coin sud-est et toit plat : posés dans le repère du monde (stepHuts)
            if not burnt then
                table.insert(out.huts, { u = c.u, v = c.v, w = c.w, h = c.h, wall = wall, roof = o.roof })
            end
            for v = c.v, c.v + c.h - 1 do
                table.insert(out.edges, { c.u, v, "W", wall })
                table.insert(out.edges, { c.u + c.w, v, "W", wall })
            end
            for u = c.u, c.u + c.w - 1 do
                for v = c.v, c.v + c.h - 1 do
                    local into = burnt and out.floor.skid or out.floor.interior
                    table.insert(into, u); table.insert(into, v)
                end
            end
        else
            table.insert(out.objects, c)
        end
    end
    -- murets de sacs (walls = { famille, u, v, côté }, comme fences) et panneaux (signs = { u, v, côté, sorte })
    for _, f in ipairs(post.walls or {}) do table.insert(out.edges, { medge(f[2], f[4]), f[3], f[4], f[1] }) end
    out.signs = {}
    for _, g in ipairs(post.signs or {}) do
        local u, set = medge(g[1], g[3]), P.SIGNS[g[4] or "restricted"]
        if mirror and g[3] == "N" and set then u = u - #set.N + 1 end   -- pancarte de 2 cases : elle se lit toujours vers +x
        table.insert(out.signs, { u, g[2], g[3], g[4] })
    end
    for _, f in ipairs(post.fences) do
        table.insert(out.edges, { medge(f[2], f[4]), f[3], f[4], f[1] })
    end
    for _, z in ipairs(post.zones) do
        local a, b = mu(z[2]), mu(z[4])
        table.insert(out.zones, { z[1], math.min(a, b), z[3], math.max(a, b), z[5], z[6], z[7] })
    end
    local t = post.truck
    local d = DIR[t.heading] or DIR.S
    -- 0.6.0 (sortie du convoi) : la place décalée à un endroit (truck.shift = { du, dv }, avant le miroir)
    local shift = (spotId and t.shift and t.shift[spotId]) or { 0, 0 }
    t = { prop = t.prop, front = { t.front[1] + shift[1], t.front[2] + shift[2] }, heading = t.heading, length = t.length,
          width = t.width }
    -- front = point du milieu du pare-chocs avant ; la case u couvre [u, u + 1[ (bases_def.py : centre de case en
    -- u + 0,5). La case du pare-chocs est une demi-case en arrière de ce point ; en miroir, la case u devient -u.
    -- u (milieu du camion), comme frontU : la case u devient -u en miroir. away : le côté du bas-côté où il est garé
    -- (-1 ouest, 1 est), opposé à la piste ; la moitié B posée au sol (repli sans l'accessoire) s'y décale d'une case
    -- pour laisser la piste libre (revue M-6).
    local frontU = math.floor(t.front[1] - d[1] * 0.5)
    local frontV = math.floor(t.front[2] - d[2] * 0.5)
    local midU = math.floor(t.front[1] - d[1] * t.length / 2)
    local away = (t.front[1] < 0) and -1 or 1
    out.truck = { prop = t.prop, u = mirror and -midU or midU, v = math.floor(t.front[2] - d[2] * t.length / 2),
                  heading = mface(t.heading), frontU = mirror and -frontU or frontU, frontV = frontV,
                  length = t.length, width = t.width, away = mirror and -away or away }
    return out
end

---------------------------------------------------------------------------------------------------
-- Le plan.
-- P.build se construit en étapes, une fonction par étape, qui partagent l'état B (le plan, ses cases et les
-- outils at, key, world, reserve, put, free). Pourquoi : en mode debug, Kahlua plante au chargement du fichier
-- (ArrayIndexOutOfBoundsException dans LexState.new_localvar) dès qu'une fonction déclare plus de 200 variables
-- locales en tout, boucles comprises : P.build d'un seul bloc en déclarait 496 (0.1.0). Contrôle :
-- python3 -I dev/kahlua_limits.py mod

-- Étape 3 de P.build : la classe de sol de chaque case (plan, poste, piste).
local function stepClasses(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    -- 3. les sols du plan (classe par case, coordonnées du monde)
    local RANK = { interior = 10, skid = 9, berm = 5, ruts = 5, road = 4, helipad = 3, roadedge = 1 }
    local class = {}
    local function setClass(x, y, kind)
        local k = key(x, y)
        if class[k] == nil or RANK[kind] > RANK[class[k]] then class[k] = kind end
        at(x, y).clear = true
    end
    local floorLists = { layout.floor }
    if post then table.insert(floorLists, post.floor) end
    for _, fl in ipairs(floorLists) do
        for kind, list in pairs(fl) do
            for i = 1, #list - 1, 2 do
                local x, y = world(list[i], list[i + 1])
                setClass(x, y, kind)
            end
        end
    end
    -- la piste jusqu'à la route existante : 3 cases de large (4 rangées en diagonale), bas-côtés nettoyés sur 5
    local road = route.road or {}
    for i = 1, #road - 1 do
        local ax, ay, bx, by = road[i][1], road[i][2], road[i + 1][1], road[i + 1][2]
        local sx = (bx > ax and 1) or (bx < ax and -1) or 0
        local sy = (by > ay and 1) or (by < ay and -1) or 0
        local steps = math.max(math.abs(bx - ax), math.abs(by - ay))
        for s = 0, steps do
            local px, py = ax + sx * s, ay + sy * s
            for ox = -2, 2 do
                for oy = -2, 2 do
                    local onRoad
                    if sx ~= 0 and sy ~= 0 then
                        -- diagonale : losange, pas de damier ; 0.4.0 : plus la rangée du côté (sy, -sx) (en-tête 3d) :
                        -- les demi-cases d'herbe des deux rangées du bord laissent 3 rangées de terre visible
                        onRoad = math.abs(ox) + math.abs(oy) <= 1 or (ox == sy and oy == -sx)
                    elseif sx ~= 0 then
                        onRoad = ox == 0 and math.abs(oy) <= 1
                    else
                        onRoad = oy == 0 and math.abs(ox) <= 1
                    end
                    local nearRoad = (sx ~= 0 and sy ~= 0) or (sx ~= 0 and ox == 0) or (sy ~= 0 and oy == 0) or (sx == 0 and sy == 0)
                    if onRoad then setClass(px + ox, py + oy, "road")
                    elseif nearRoad then at(px + ox, py + oy).clear = true end
                end
            end
        end
    end
    -- 3e. le couloir des véhicules (layout.corridor = { u0, v0, u1, v1 }) : ornières de terre de la piste au cratère
    local cor = layout.corridor
    if cor then
        local rutted = {}
        local function rut(u, v)
            rutted[u .. "," .. v] = true
            local x, y = world(u, v)
            setClass(x, y, "ruts")
        end
        for v = cor[2], cor[4] do
            for u = cor[1], cor[3] do rut(u, v) end
            for ring = 1, #P.RUTS_EDGE do
                for _, sg in ipairs({ -1, 1 }) do
                    local u = (sg < 0) and (cor[1] - ring) or (cor[3] + ring)
                    if rutted[(u - sg) .. "," .. v] and hash(u, v, 71) % 100 < P.RUTS_EDGE[ring] then rut(u, v) end
                    at(world(u, v)).clear = true                -- abords nettoyés : la porte fait 7 cases
                end
            end
        end
    end
    B.class = class
end

---------------------------------------------------------------------------------------------------
-- Les sols (en-tête, section 3).
-- Python h >> n = math.floor(h / 2^n) (h >= 0) : Kahlua n'a pas les opérateurs binaires.
local function shr(h, n) return math.floor(h / 2 ^ n) end

-- Morceaux d'un bloc de fondus blends_natural (décalages, ajoutés à out) vers les côtés « sides » (côté -> vrai) :
-- deux côtés qui se suivent -> une fois sur deux la demi-case (coupe droite), sinon les deux bandes ; bandes +8..+11 ou
-- +12..+15 selon le hash, parfois les deux : les bords partent dans quatre directions, pas d'escalier régulier.
local function blendOffsets(sides, h, out)
    local left = {}
    for s, v in pairs(sides) do left[s] = v end
    for _, hf in ipairs(P.BLEND_HALF) do
        if left[hf[1]] and left[hf[2]] and shr(h, 5 + hf[3]) % 2 == 0 then
            table.insert(out, hf[3])
            left[hf[1]], left[hf[2]] = nil, nil
        end
    end
    for i, s in ipairs(P.SIDES) do
        if left[s] then
            local r = shr(h, 2 * (i - 1)) % 3
            if r ~= 1 then table.insert(out, P.GRASS_BAND[s]) end
            if r ~= 0 then table.insert(out, P.GRASS_BAND[s] + 4) end
        end
    end
    return out
end

-- Brûlé tourné vers les côtés « sides » (des cases brûlées) : demi-cases pour deux côtés qui se suivent, bandes sinon
-- (une des trois séries). Rien d'autre ne pose de morceau de brûlé : jamais de brûlé tourné vers une case non brûlée.
local function burntPieces(sides, h, out)
    local left = {}
    for s, v in pairs(sides) do left[s] = v end
    for _, hf in ipairs(P.BURNT_HALF) do
        if left[hf[1]] and left[hf[2]] then
            table.insert(out, hf[3])
            left[hf[1]], left[hf[2]] = nil, nil
        end
    end
    for i, s in ipairs(P.SIDES) do
        if left[s] then
            local list = P.BURNT_BAND[s]
            table.insert(out, list[shr(h, 2 * (i - 1)) % #list + 1])
        end
    end
end

-- Mottes d'argile sur l'herbe, une par côté tourné vers l'argile.
local function clayBlobs(sides, h, out)
    for i, s in ipairs(P.SIDES) do
        if sides[s] then
            local list = P.CLAY_BLOB[s]
            table.insert(out, list[shr(h, i - 1) % #list + 1])
        end
    end
end

-- Le cratère : bruit de valeur lissé (0..1), une grille de KnoxVisitor.hash interpolée ; rien d'aléatoire, la même
-- valeur sur chaque machine et à chaque chargement.
local function vnoise(a, b, scale, salt)
    local x, y = a / scale, b / scale
    local x0, y0 = math.floor(x), math.floor(y)
    local fx, fy = x - x0, y - y0
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    local g00 = hash(x0, y0, salt) % 1000 / 999
    local g10 = hash(x0 + 1, y0, salt) % 1000 / 999
    local g01 = hash(x0, y0 + 1, salt) % 1000 / 999
    local g11 = hash(x0 + 1, y0 + 1, salt) % 1000 / 999
    local p = g00 + (g10 - g00) * fx
    local q = g01 + (g11 - g01) * fx
    return p + (q - p) * fy
end

local function craterNoise(a, b, salt)          -- deux échelles : 3,2 et 1,6 cases
    return 0.65 * vnoise(a, b, 3.2, salt) + 0.35 * vnoise(a, b, 1.6, salt + 7)
end

-- Au point (a, b) du repère local : d = distance normalisée au bord de la terre (1 au bord), c = au bord du brûlé.
-- along > 0 : devant (sud-est), là où la soucoupe a poussé la terre ; t = -along : le long du sillon.
local R2 = 0.70710678
local function craterShape(a, b, cr, st)
    local along, across = (a + b) * R2, (b - a) * R2
    local th = math.atan2(across, along)
    local stretch = 1.0
    if along > 0 then stretch = st.front end
    local r = math.sqrt((along / stretch) * (along / stretch) + across * across)
    local s = cr.seed
    local dc = r / (cr.edge * st.size * (1 + 0.10 * math.sin(3 * th + s) + 0.07 * math.sin(5 * th + 2 * s)))
    local cc = r / (cr.core * st.core * (1 + 0.15 * math.sin(4 * th + 3 * s)))
    local t = -along
    local ds, cs = 9.0, 9.0
    local L = cr.flen * st.slideLen
    if t > 0 and t < L + 2 then
        local f = math.min(1.0, t / L)
        local axis = st.wobble * math.sin(t * 0.21 + s) * math.min(1.0, t / 6.0)       -- le sillon ondule
        local w = cr.core * st.slideW * (1 - 0.6 * f) + 0.3 * math.sin(t * 0.63 + 2 * s)  -- et s'amincit
        if t > L then w = w * (L + 2 - t) / 2.0 end                                     -- bout arrondi
        if w > 0.15 then
            ds = math.abs(across - axis) / w
            cs = ds / math.max(0.05, st.slideBurn - f)                                  -- brûlé surtout au début
        end
    end
    return math.min(dc, ds), math.min(cc, cs)
end

-- Matière d'une case (en-tête 3a) : 3 brûlé, 2 terre, 1 argile, 0 herbe (halo) ; nil : hors du cratère.
local function craterMaterial(D, C, n3, n4, st)
    if D < 1.0 then
        if C < st.burn and not (n3 > st.holes and C > 0.2) then return 3 end
        if n3 < st.clayIn or D < 0.45 then return 2 end
        return 1
    end
    if D < 1.0 + st.ring then
        if n4 < 0.58 then return 1 end
        return 0
    end
    if D < 1.0 + st.ring + st.halo then return 0 end
    return nil
end

-- Étape 4a de P.build : la matière de chaque case du cratère, dans le repère local (elle tourne avec le site), puis le
-- nettoyage des cases isolées. B.crater[clé du monde] = { x, y, m } ; B.craterOrder : ces clés, dans l'ordre du repère
-- local (v puis u) : le même résultat pour les quatre côtés.
local function stepCraterField(B)
    B.crater, B.craterOrder = {}, {}
    local cr = B.layout.crater
    if not cr then return end
    local st = P.CRATER_STYLE
    local lim = math.floor(cr.flen + 8)
    local far = 1.0 + st.ring + st.halo
    for v = -lim, lim do
        for u = -lim, lim do
            local a, b = u + 0.5, v + 0.5
            local d, c = craterShape(a, b, cr, st)
            if d - 0.5 * st.edgeNoise < far then           -- sinon, même avec le bruit, la case est hors du cratère
                local D = d + (craterNoise(a, b, 31) - 0.5) * st.edgeNoise
                local C = c + (craterNoise(a, b, 57) - 0.5) * st.burnNoise
                local m = craterMaterial(D, C, craterNoise(a, b, 83), craterNoise(a, b, 97), st)
                if m then
                    local x, y = B.world(u, v)
                    local k = B.key(x, y)
                    B.crater[k] = { x = x, y = y, m = m }
                    table.insert(B.craterOrder, k)
                end
            end
        end
    end
    -- une case dont les 4 voisines ont une même autre matière prend cette matière (sinon : un losange net)
    local function mat(x, y)
        local c = B.crater[B.key(x, y)]
        return c and c.m or 0
    end
    for _ = 1, P.CRATER_PASSES do
        for _, k in ipairs(B.craterOrder) do
            local c = B.crater[k]
            local n = mat(c.x, c.y - 1)
            if n ~= c.m and mat(c.x - 1, c.y) == n and mat(c.x + 1, c.y) == n and mat(c.x, c.y + 1) == n then c.m = n end
        end
    end
end

-- Ce qu'une case voisine est, pour les fondus : la piste, l'aire, les ornières et la baraque comptent comme de la
-- terre (2), la glissade comme du brûlé (3) ; sinon la matière du cratère, ou l'herbe (0).
local DIRTLIKE = { berm = true, ruts = true, road = true, helipad = true, interior = true }
local function nbMat(B, x, y)
    local k = B.key(x, y)
    local c = B.class[k]
    if c == "skid" then return 3 end
    if DIRTLIKE[c] then return 2 end
    local cr = B.crater[k]
    return cr and cr.m or 0
end

-- Le sol d'une case du cratère (en-tête 3a) ; c.decor : l'objet à poser si la case est libre (étape 6b).
local function craterSquare(B, c)
    local x, y, m = c.x, c.y, c.m
    local h1, h2, h3, h4 = hash(x, y, 11), hash(x, y, 23), hash(x, y, 37), hash(x, y, 41)
    local f = { kind = P.CRATER_KIND[m], overlays = {}, grass = {} }
    local nb, edge, burntNb = {}, false, false
    for _, s in ipairs(P.SIDES) do
        local d = DIR[s]
        nb[s] = nbMat(B, x + d[1], y + d[2])
        if nb[s] >= 1 then edge = true end
        if nb[s] == 3 then burntNb = true end
    end
    if m == 3 then
        -- brûlé plein (il couvre la case : aucun fondu dessous ne se verrait)
        f.base = P.DIRT[h1 % 4 + 1]
        for _, o in ipairs(P.BURNT_FULL) do table.insert(f.overlays, o) end
        if h2 % 100 < 30 then table.insert(f.overlays, P.BLOTCH[h3 % #P.BLOTCH + 1]) end
        if h3 % 100 < 8 then c.decor = P.DECOR_TWIGS[h2 % #P.DECOR_TWIGS + 1] end
        return f
    end
    if m == 1 then f.base = P.CLAY[h1 % 4 + 1] elseif m == 2 then f.base = P.DIRT[h1 % 4 + 1] end
    -- fondus des matières voisines, de la plus faible à la plus forte
    for k = 0, 3 do
        local sides, any = {}, false
        for _, s in ipairs(P.SIDES) do
            if k ~= m and nb[s] == k then sides[s] = true; any = true end
        end
        if any and k == 0 then
            blendOffsets(sides, h4, f.grass)                       -- l'herbe d'origine mord sur l'argile, la terre
        elseif any and k == 1 and m == 0 then
            clayBlobs(sides, h2, f.overlays)                       -- mottes d'argile projetées sur l'herbe
        elseif any and k == 1 then
            for _, o in ipairs(blendOffsets(sides, shr(h4, 3), {})) do   -- l'argile mord sur la terre
                table.insert(f.overlays, "blends_natural_01_" .. (P.CLAY_BLEND + o))
            end
        elseif any and k == 3 then
            burntPieces(sides, h3, f.overlays)                     -- le brûlé déborde, tourné vers lui
        end
    end
    if m == 2 and not burntNb and h4 % 100 < 34 then              -- mottes retournées
        local list = P.CLAY_BLOB[P.SIDES[shr(h4, 3) % 4 + 1]]
        table.insert(f.overlays, list[shr(h4, 5) % #list + 1])
    end
    if (m == 2 and h2 % 100 < 25) or (m == 0 and h2 % 100 < 18) then
        table.insert(f.overlays, P.BLOTCH[h3 % #P.BLOTCH + 1])
    end
    if m >= 1 and h3 % 100 < 9 then
        c.decor = P.DECOR_ROCKS[h2 % #P.DECOR_ROCKS + 1]
    elseif m == 0 and ((edge and h3 % 100 < 26) or h3 % 100 < 6) then
        c.decor = P.DECOR_DRY[h2 % #P.DECOR_DRY + 1]
    end
    if f.base or #f.overlays > 0 then return f end
    return nil
end

-- Étape 4b de P.build : le sol des cases du cratère. La piste, l'aire, le poste gardent le leur (étape 4).
local function stepCraterFloors(B)
    for _, k in ipairs(B.craterOrder) do
        local c = B.crater[k]
        local kind = B.class[k]
        if kind == nil or kind == "roadedge" then
            local f = craterSquare(B, c)
            if f or c.decor then
                local op = B.at(c.x, c.y)
                op.clear = true
                op.floor = f
            end
        end
    end
end

-- Les bords d'herbe d'une case de terre (piste, parc, ornières, aire ; en-tête 3c et 3d) : deux côtés d'herbe qui se
-- suivent -> la demi-case d'herbe (+1 N+W, +2 E+S, +3 S+W, +4 E+N), un côté seul -> la bande (+8..+11) ; décalages
-- dans out (f.grass : le serveur les ajoute au bloc d'herbe du sol d'origine). La règle des chemins de terre de la
-- carte du jeu (lecture des 4 065 .lotpack de Muldraugh 42.22.2, étude des bords du 03/12/2026) : 343 151 cases de
-- terre (blends_natural_01_64/69/70/71) portent une demi-case d'herbe (17-20, 33-36, 49-52), contre 6 479 cases qui
-- portent une demi-case de terre (65-68) ; chemin en diagonale de la carte en 10012-10026 x 9194-9202 : 64 + 52,
-- 64 + 51... Sur une diagonale, le bord passe ainsi en ligne droite par le milieu des cases, sans dents.
local function grassEdges(grassSides, out)
    local left = {}
    for s, v in pairs(grassSides) do left[s] = v end
    for _, hf in ipairs(P.BLEND_HALF) do                             -- coins coupés en biais
        if left[hf[1]] and left[hf[2]] then
            table.insert(out, hf[3])
            left[hf[1]], left[hf[2]] = nil, nil
        end
    end
    for _, s in ipairs(P.SIDES) do
        if left[s] then table.insert(out, P.GRASS_BAND[s]) end
    end
end

-- L'aire pour hélicoptère (en-tête 3c) : terre ; au milieu la grille accrochée ; taches ; moitiés et bandes d'herbe.
local function helipadFloor(f, x, y, h, grassSides, nGrass)
    f.base = P.DIRT[h % 4 + 1]
    if nGrass == 0 then table.insert(f.overlays, P.HELIPAD_GRATE) end
    local h2 = hash(x, y, 13)
    if nGrass == 0 and h2 % 4 == 0 then
        table.insert(f.overlays, P.BLOTCH[h2 % #P.BLOTCH + 1])      -- huile, suie, au milieu seulement
    elseif h2 % 2 == 0 then
        table.insert(f.overlays, P.MUD[h2 % #P.MUD + 1])            -- boue
    end
    grassEdges(grassSides, f.grass)
end

-- Le sol d'une case de la piste, du poste ou de l'aire (kind), ou d'une case d'herbe voisine de la glissade (nil).
local function squareFloor(B, x, y, kind)
    local f = { kind = kind or "fringe", overlays = {}, grass = {} }
    local h = hash(x, y, 11)
    local grassSides, burntSides, nGrass, nBurnt = {}, {}, 0, 0
    for _, s in ipairs(P.SIDES) do
        local d = DIR[s]
        local m = nbMat(B, x + d[1], y + d[2])
        if m == 0 then grassSides[s] = true; nGrass = nGrass + 1 end
        if m == 3 then burntSides[s] = true; nBurnt = nBurnt + 1 end
    end
    if kind == "skid" then
        -- glissade de la moitié B, dortoir brûlé : le brûlé du cratère (terre + brûlé plein)
        f.base = P.DIRT[h % 4 + 1]
        for _, o in ipairs(P.BURNT_FULL) do table.insert(f.overlays, o) end
        if hash(x, y, 23) % 100 < 30 then table.insert(f.overlays, P.BLOTCH[hash(x, y, 37) % #P.BLOTCH + 1]) end
        return f
    end
    if nBurnt > 0 then burntPieces(burntSides, hash(x, y, 37), f.overlays) end
    if kind == "berm" or kind == "road" or kind == "ruts" then
        f.base = P.DIRT[h % 4 + 1]
        grassEdges(grassSides, f.grass)        -- 0.4.0 : demi-cases d'herbe aux coins (en 0.3.x : bandes seulement)
        local hm = hash(x, y, 73)
        if kind == "ruts" and hm % 100 < P.RUTS_MUD then table.insert(f.overlays, P.MUD[hm % #P.MUD + 1]) end
    elseif kind == "helipad" then
        helipadFloor(f, x, y, h, grassSides, nGrass)
    elseif kind == "interior" then
        f.base = P.INTERIOR                   -- plancher de la baraque radio
    end
    if f.base or #f.overlays > 0 then return f end
    return nil
end

-- Étape 4 de P.build : le sol de chaque case de la piste, du poste et de l'aire, et des cases d'herbe qui touchent la
-- glissade (elles reçoivent le brûlé tourné vers elle).
local function stepFloors(B)
    local squares, class = B.squares, B.class
    local todo = {}
    for k, kind in pairs(class) do
        if kind ~= "roadedge" or not B.crater[k] then todo[k] = kind end
        if kind == "skid" then
            local op = squares[k]
            for _, s in ipairs(P.SIDES) do
                local d = DIR[s]
                local x, y = op.x + d[1], op.y + d[2]
                local nk = B.key(x, y)
                if class[nk] == nil and not B.crater[nk] then
                    B.at(x, y).clear = true
                    todo[nk] = "fringe"
                end
            end
        end
    end
    for k, kind in pairs(todo) do
        local op = squares[k]
        local f = squareFloor(B, op.x, op.y, class[k])
        if f then op.floor = f end
    end
end

-- Étape 5 de P.build (début) : la soucoupe, puis la liste de tous les objets.
local function stepReserved(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    -- 5. cases réservées : soucoupe, véhicules, puis caisse K-7 (cases libres d'objets du plan)
    local saucer = options.saucer
    if saucer and type(saucer.footprint) == "function" and type(saucer.placeOne) == "function"
        and type(saucer.pairOffset) == "function" then
        plan.saucer = "model"
        local rot = P.SIDE_ANGLE[side]
        plan.saucerRot = rot
        local groups = options.saucerGroups or (post and P.CRATER_WITH_POST) or P.SAUCER_GROUPS
        for _, g in ipairs(groups) do
            -- 0.2.0 : rotation propre au groupe (KnoxVisitor.Saucer.groupRot : la moitié A seule au cratère garde sa
            -- coupe face à la caméra) ; sa place dans la scène tourne avec le site
            local grot = rot
            if type(saucer.groupRot) == "function" then
                local okR, r2 = pcall(saucer.groupRot, g, rot, groups)
                if okR and r2 ~= nil then grot = r2 end
            end
            local okO, ox, oy = pcall(saucer.pairOffset, g, rot)
            local okF, fp = pcall(saucer.footprint, g, grot)
            if okO and okF and ox and oy and type(fp) == "table" then
                local gx, gy = cx + ox, cy + oy
                for _, d in ipairs(fp) do
                    local x, y = gx + (d[1] or d.dx or 0), gy + (d[2] or d.dy or 0)
                    reserve(x, y, "saucer")
                    local op = at(x, y)
                    op.saucer = op.saucer or {}
                    table.insert(op.saucer, { g, gx, gy, grot })
                end
            end
        end
    else
        plan.saucer = "fallback"
        for _, s in ipairs(P.FALLBACK_SHELTERS) do
            local x, y = world(s[1], s[2])
            reserve(x, y, "saucer")
            local op = at(x, y)
            op.objs = op.objs or {}
            table.insert(op.objs, { sprite = s[3] })
        end
    end
    -- tous les objets : le plan de la taille, puis le poste
    local allObjects = {}
    local postMirror = post and plan.post.mirror
    for _, o in ipairs(layout.objects) do
        if postMirror and o.v > half then
            -- devant l'entrée, dans la zone du poste : en miroir avec le poste (voir l'en-tête, 2b)
            local c = {}
            for k, v in pairs(o) do c[k] = v end
            c.u = -(o.u + o.w - 1)
            if o.facing == "E" then c.facing = "W" elseif o.facing == "W" then c.facing = "E" end
            table.insert(allObjects, c)
        else
            table.insert(allObjects, o)
        end
    end
    if post then for _, o in ipairs(post.objects) do table.insert(allObjects, o) end end
    B.allObjects = allObjects
end

-- Étape 5 de P.build (suite) : le convoi du poste.
local function stepConvoy(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    local saucer = options.saucer
    -- le convoi du poste (camion à remorque et moitié B) : accessoire 3D case par case, véhicules, ou repli
    if post then
        local t = post.truck
        local tx, ty = world(t.u, t.v)
        local heading = P.rotDir(side, t.heading)            -- sens de marche dans le monde
        local fx, fy = world(t.frontU, t.frontV)              -- case du pare-chocs avant dans le monde
        local mode = options.convoy or "none"
        local props = options.props
        -- sa place, réservée dans tous les cas (rien d'autre n'y est posé) : 4 cases de large sur toute sa longueur
        local laneKeys, seen = {}, {}
        local ldx, ldy, lw, lh = P.rotRect(side, t.u - 1, t.v - math.floor(t.length / 2), t.width, t.length)
        for ix = 0, lw - 1 do
            for iy = 0, lh - 1 do
                local x, y = cx + ldx + ix, cy + ldy + iy
                local k = key(x, y)
                if not seen[k] then
                    seen[k] = true
                    reserve(x, y, "convoy")
                    table.insert(laneKeys, k)
                end
            end
        end
        local function propsReady()
            return props and type(props.footprint) == "function" and type(props.placeOne) == "function"
                and type(props.rotFor) == "function" and type(props.frontOffset) == "function"
        end
        if mode == "props" and propsReady() then
            local okR, rot = pcall(props.rotFor, t.prop, heading)
            local okO, fdx, fdy = false, nil, nil
            if okR and rot then okO, fdx, fdy = pcall(props.frontOffset, t.prop, rot) end
            local okF, fp = false, nil
            if okO and fdx then okF, fp = pcall(props.footprint, t.prop, rot) end
            if okF and type(fp) == "table" and #fp > 0 then
                local px, py = fx - fdx, fy - fdy             -- case centre, comme Props.placeFront
                plan.convoy = { prop = t.prop, x = px, y = py, z = 0, rot = rot, front = { fx, fy }, heading = heading,
                                squares = 0 }
                for _, d in ipairs(fp) do
                    local x, y = px + (d[1] or d.dx or 0), py + (d[2] or d.dy or 0)
                    local op = at(x, y)
                    if not op.props then                      -- une case peut porter deux morceaux : un seul appel
                        reserve(x, y, "convoy")
                        op.props = { { t.prop, px, py, rot } }
                        plan.convoy.squares = plan.convoy.squares + 1
                    end
                end
                plan.truck = "props"
            else
                mode = "none"
            end
        elseif mode == "props" then
            mode = "none"
        end
        if mode == "vehicles" then
            local rot = (P.HEADING_ANGLE[t.heading] + P.SIDE_ANGLE[side]) % 360
            -- pare-chocs avant du tracteur : au milieu de la voie réservée (4 cases : le convoi, 2,14 cases de large et
            -- 3,45 avec la moitié B, y tient sans toucher la piste), sur le bord avant de la case du pare-chocs
            local d = DIR[t.heading] or DIR.S
            local pu, pv
            if d[1] == 0 then
                pu, pv = t.u - 1 + t.width / 2, t.frontV + 0.5 + d[2] * 0.5
            else
                pu, pv = t.frontU + 0.5 + d[1] * 0.5, t.frontV + 0.5
            end
            local wx, wy = P.rotPoint(side, pu, pv)
            local unit = { id = "convoy", kind = "convoy", prop = t.prop, x = tx, y = ty, z = 0, rot = rot, keys = laneKeys,
                           fx = math.floor(cx + wx + 0.5), fy = math.floor(cy + wy + 0.5), heading = heading, pfx = fx, pfy = fy }
            table.insert(plan.units, unit)
            plan.convoy = { fx = unit.fx, fy = unit.fy, heading = heading }
            plan.truck = "vehicles"
            -- 0.6.5 : là où tombent les rampes baissées, P.RAMP_LANDING rangées derrière la place, sur ses 4 colonnes :
            -- ni grillage, ni gabion, ni panneau (banc du 19/12/2026 : les rampes de la remorque du site traversaient le
            -- cordon heras et le vantail plié du portail ; choix A du joueur). Réservé « ramps » : rien du plan n'y est
            -- posé (free, stepEdges) ; pas dans unit.keys (la pose du convoi ne l'attend pas). Un site déjà construit perd
            -- ces objets au chargement de sa remorque (KV_SiteServer.lua, S.clearRampLanding).
            if d[1] == 0 and P.RAMP_LANDING > 0 then
                local v0 = t.v - math.floor(t.length / 2)
                local lv = (d[2] > 0) and (v0 - P.RAMP_LANDING) or (v0 + t.length)
                local rdx, rdy, rw, rh = P.rotRect(side, t.u - 1, lv, t.width, P.RAMP_LANDING)
                plan.convoy.landing = {}
                for ix = 0, rw - 1 do
                    for iy = 0, rh - 1 do
                        local x, y = cx + rdx + ix, cy + rdy + iy
                        reserve(x, y, "ramps")
                        table.insert(plan.convoy.landing, key(x, y))
                    end
                end
            end
        elseif mode ~= "props" then
            -- pas de convoi : la moitié B posée au sol à sa place (lot « soucoupe »), ou des débris
            if plan.saucer == "model" then
                tx, ty = world(t.u + (t.away or 0), t.v)
                local okF, bfp = pcall(saucer.footprint, "B", P.SIDE_ANGLE[side])
                if okF and type(bfp) == "table" then
                    for _, d in ipairs(bfp) do
                        local x, y = tx + (d[1] or d.dx or 0), ty + (d[2] or d.dy or 0)
                        reserve(x, y, "saucer")
                        local op = at(x, y)
                        op.saucer = op.saucer or {}
                        table.insert(op.saucer, { "B", tx, ty, P.SIDE_ANGLE[side] })
                    end
                end
                plan.truck = "saucerB"
            else
                local op = at(tx, ty)
                op.items = op.items or {}
                for _, it in ipairs({ "Base.SheetMetal", "Base.SheetMetal", "Base.Tarp", "Base.ScrapMetal", "Base.Rope" }) do
                    table.insert(op.items, it)
                end
                plan.truck = "debris"
            end
        end
    end
end

-- Étape 5b de P.build (0.6.0, essai du routier du 14/12/2026) : la sortie du convoi, en véhicules seulement. Le convoi
-- (22 cases) est posé cap vers la route, sans manœuvre (décision du joueur du 13/12/2026) ; il va tout droit puis
-- tourne. Ses cases de passage sont nettoyées (arbres du monde et de la carte, herbes hautes : S.processSquare) et
-- marquées op.exit = vrai (P.EXIT : tailles) ; le barrage (KV_SiteRoadblock.lua) les tient pour prises. Balayage
-- vérifié par dev/test_site.lua (« sortie du convoi ») : tracteur et remorque, rayons 6,5 (le plus serré, en jeu) à 12.
-- Repère du raccord, comme le barrage : a = cases depuis la route vers le site (a = 0 : la case du raccord, déjà sur
-- la chaussée), l = de côté (l > 0 : à gauche en regardant le site depuis la route). La bande de la piste (|l| <= 2 sur
-- son premier segment, cônes du barrage) est nettoyée sans marque.
--   1. Cap vers la route (A à H) : couloir dans le prolongement de la place jusqu'à 9 cases au-delà du bord de la route
--      (route de 5 à 8 cases ; le tracteur déborde de l'autre côté d'une route étroite en tournant), plus une colonne
--      du côté du virage (5 cases) et une colonne nettoyée sans marque du côté de la piste ; puis le coin intérieur du
--      virage, 22 colonnes à partir de celle-là, de a = -9 à 12 (la remorque coupe le virage, pliage de 57 degrés au
--      rayon 6,5 ; sur une route de 5 cases, elle reste au bord jusqu'à 27 cases de côté) ; enfin la bande que balaie la
--      queue de la remorque (6 cases derrière son essieu) du côté opposé au virage : 2 colonnes le long de la place, de
--      a = 1 à 22. Le virage se fait du côté de la place (loin de la piste et du poste).
--   2. Cap en travers de la piste (I : la piste tourne en diagonale devant le pare-chocs) : couloir tout droit jusqu'à 5
--      cases au-delà de l'axe du premier segment, 2 colonnes à côté de la place (l'arrière du tracteur et la queue de la
--      remorque débordent en tournant), le coin du virage vers le raccord (22 rangées, de 10 cases en arrière du
--      pare-chocs jusqu'à l'axe) ; le convoi suit ensuite la piste (la remorque coupe d'abord vers son côté : 2 colonnes,
--      l = 3 et 4) et tourne à gauche sur le chemin de terre : coin de l'embouchure (l = 3 à 34, le chemin tourne vers le
--      nord-ouest 25 cases plus loin) et les cases du chemin devant la bouche.
-- plan.exit = { case = 1 | 2, side = côté (l) par où il rejoint la route : 1 = son côté, 2 = le côté opposé à celui
-- d'où il vient ; le barrage met ses murets, barrières et véhicules de l'autre côté, keep = cases marquées }.
P.EXIT = { beyond = 9, corner = 22, cornerFrom = 12, swing = 22, past = 5, back = 10, mouth = 34 }
local function stepExit(B)
    local plan, route, squares, at = B.plan, B.route, B.squares, B.at
    if plan.truck ~= "vehicles" then return end
    local unit = nil
    for _, u in ipairs(plan.units) do if u.kind == "convoy" then unit = u end end
    local road = route.road
    if unit == nil or road == nil or #road < 2 then return end
    local jx, jy = road[1][1], road[1][2]
    local tx, ty = road[2][1] - jx, road[2][2] - jy
    tx = (tx > 0 and 1) or (tx < 0 and -1) or 0
    ty = (ty > 0 and 1) or (ty < 0 and -1) or 0
    if tx ~= 0 and ty ~= 0 then return end                  -- premier segment en diagonale : pas de repère
    local nx, ny = -ty, tx
    local a0, a1, l0, l1 = math.huge, -math.huge, math.huge, -math.huge
    for _, k in ipairs(unit.keys) do
        local op = squares[k]
        local dx, dy = op.x - jx, op.y - jy
        local a, l = dx * tx + dy * ty, dx * nx + dy * ny
        a0, a1, l0, l1 = math.min(a0, a), math.max(a1, a), math.min(l0, l), math.max(l1, l)
    end
    local h = DIR[unit.heading]
    local ha, hl = h[1] * tx + h[2] * ty, h[1] * nx + h[2] * ny
    local s = (l0 + l1 > 0) and 1 or -1                     -- côté de la place
    local E = P.EXIT
    local ex = { case = 0, side = 0, keep = 0 }
    local seg = math.abs(road[2][1] - jx) + math.abs(road[2][2] - jy)
    local function mark(aa, ll, keep)
        local x, y = jx + tx * aa + nx * ll, jy + ty * aa + ny * ll
        local op = at(x, y)
        if op.reserved == "convoy" then return end
        if aa >= 0 and aa <= seg and math.abs(ll) <= 2 then keep = false end   -- la piste et ses bas-côtés : cônes
        op.clear = true
        if keep and not op.exit then
            op.exit = true
            ex.keep = ex.keep + 1
        end
    end
    local function rect(ra0, ra1, rl0, rl1, keep)
        for aa = math.min(ra0, ra1), math.max(ra0, ra1) do
            for ll = math.min(rl0, rl1), math.max(rl0, rl1) do mark(aa, ll, keep) end
        end
    end
    local inner, outer = (s > 0) and l0 or l1, (s > 0) and l1 or l0   -- colonne côté piste, colonne côté virage
    if ha == -1 then
        ex.case, ex.side = 1, s
        rect(-E.beyond, a0 - 1, l0, l1, true)
        rect(-E.beyond, a0 - 1, outer + s, outer + s, true)
        rect(-E.beyond, a0 - 1, inner - s, inner - s, false)
        rect(1, E.swing, inner - s, inner - 2 * s, true)
        rect(-E.beyond, E.cornerFrom, outer + s, outer + E.corner * s, true)
    elseif ha == 0 and hl == -s then
        ex.case, ex.side = 2, -s
        local front = (s > 0) and l0 or l1                  -- rangée du pare-chocs
        rect(a0, a1, front - s, -s * E.past, true)
        rect(a0 - 1, a0 - 1, front + s * E.back, -s * E.past, true)
        rect(a1 + 1, a1 + 2, (s > 0) and l1 or l0, -s * E.past, true)   -- l'arrière du tracteur et la queue débordent
        rect(a0 - 2, a0 - 1 - E.corner, front + s * E.back, -s * E.past, true)
        rect(1, a0 - 2, s * 3, s * 4, true)
        rect(-E.beyond, E.cornerFrom, -s * 3, -s * E.mouth, true)
        rect(-E.beyond, 0, -2, 2, true)
    else
        return
    end
    plan.exit = ex
end

-- Étape 5 de P.build (fin) : véhicules du plan et cases possibles de la caisse K-7.
local function stepUnits(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    local allObjects = B.allObjects
    local vehicleN = 0
    for _, o in ipairs(allObjects) do
        if o.script then
            vehicleN = vehicleN + 1
            local dx, dy, w, h = P.rotRect(side, o.u, o.v, o.w, o.h)
            -- 0.7.2 : addVehicleDebug pose le centre du véhicule au coin nord-ouest de la case donnée : le milieu d'une
            -- bande de 2 cases est le coin de la deuxième, pas de la première. Le véhicule était une demi-largeur à côté :
            -- le pick-up du poste dans une caisse, l'ambulance à travers sa clôture (vu en jeu le 27/12/2026, endroit C).
            local unit = { id = "vehicle" .. vehicleN, kind = "vehicle", script = o.script, dir = P.rotDir(side, o.facing),
                           x = cx + dx + math.floor(w / 2), y = cy + dy + math.floor(h / 2), z = 0, keys = {} }
            for ix = 0, w - 1 do
                for iy = 0, h - 1 do
                    reserve(cx + dx + ix, cy + dy + iy, "vehicle")
                    table.insert(unit.keys, key(cx + dx + ix, cy + dy + iy))
                end
            end
            table.insert(plan.units, unit)
        end
    end
    -- cases que les objets du plan vont prendre (pour placer les cases possibles de la K-7 à côté)
    local planned = {}
    for _, o in ipairs(allObjects) do
        if not o.script and o.kind ~= "saucer" and o.kind ~= "k7" then
            local dx, dy, w, h = P.rotRect(side, o.u, o.v, o.w, o.h)
            for ix = 0, w - 1 do for iy = 0, h - 1 do planned[key(cx + dx + ix, cy + dy + iy)] = true end end
        end
    end
    for _, o in ipairs(layout.objects) do
        if o.kind == "k7" then
            local kx, ky = world(o.u, o.v)
            local unit = { id = "k7", kind = "k7", keys = {} }
            local order = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }
            for _, d in ipairs(order) do
                local x, y = kx + d[1], ky + d[2]
                local k = key(x, y)
                if not occupied[k] and not planned[k] and squares[k] and squares[k].clear then
                    reserve(x, y, "k7")
                    table.insert(unit.keys, k)
                end
            end
            table.insert(plan.units, unit)
        end
    end
end

-- Étape 6 de P.build : les objets.
local function stepObjects(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    local allObjects = B.allObjects
    -- 6. les objets
    local crateN = 0
    for oi, o in ipairs(allObjects) do
        local dx, dy, w, h = P.rotRect(side, o.u, o.v, o.w, o.h)
        local x0, y0 = cx + dx, cy + dy
        local tiles = {}   -- { x, y, obj }
        local kind = o.kind
        if P.TENTS[kind] then
            local t = P.TENTS[kind]
            local we = w > h
            for _, g in ipairs(we and t.we or t.ns) do
                local obj = { sprite = "camping_04_" .. g[3] }
                if g[3] == (we and t.weContainer or t.nsContainer) then
                    obj.fill = (o.role == "medical") and "tent_medical" or "empty"
                end
                table.insert(tiles, { x0 + g[1], y0 + g[2], obj })
            end
        elseif kind == "stretcher" then
            if w > h then
                tiles = { { x0, y0, { sprite = "location_community_medical_01_74", surface = "Base.Sheet" } },
                          { x0 + 1, y0, { sprite = "location_community_medical_01_75" } } }
            else
                tiles = { { x0, y0, { sprite = "location_community_medical_01_73", surface = "Base.Sheet" } },
                          { x0, y0 + 1, { sprite = "location_community_medical_01_72" } } }
            end
        elseif kind == "table" then
            if w > h then
                tiles = { { x0, y0, { sprite = "furniture_tables_high_02_16" } }, { x0 + 1, y0, { sprite = "furniture_tables_high_02_17" } },
                          { x0 + 2, y0, { sprite = "furniture_tables_high_02_18" } } }
            else
                tiles = { { x0, y0, { sprite = "furniture_tables_high_02_21" } }, { x0, y0 + 1, { sprite = "furniture_tables_high_02_20" } },
                          { x0, y0 + 2, { sprite = "furniture_tables_high_02_19" } } }
            end
        elseif kind == "ftable" then
            -- table pliante (2 cases ; Louisville : tables et chaises pliantes près des tentes)
            if w > h then
                tiles = { { x0, y0, { sprite = "furniture_tables_high_01_51" } }, { x0 + 1, y0, { sprite = "furniture_tables_high_01_50" } } }
            else
                tiles = { { x0, y0, { sprite = "furniture_tables_high_01_49" } }, { x0, y0 + 1, { sprite = "furniture_tables_high_01_48" } } }
            end
        elseif kind == "hesco" then
            for ix = 0, w - 1 do
                for iy = 0, h - 1 do
                    table.insert(tiles, { x0 + ix, y0 + iy, { sprite = P.HESCO[hash(x0 + ix, y0 + iy, 21) % #P.HESCO + 1] } })
                end
            end
        elseif P.DECOR[kind] then
            local list = P.DECOR[kind]
            table.insert(tiles, { x0, y0, { sprite = list[hash(x0, y0, 22) % #list + 1] } })
        elseif kind == "chair" or kind == "potty_toilet" then
            -- chaise pliante (60 S, 61 E, 62 N, 63 W) ; WC chimique de la cabine, tourné vers sa porte (4 S, 5 E, 14 W, 15 N)
            local f = P.rotDir(side, (o.facing ~= "" and o.facing) or "S")
            local spr = (kind == "chair") and ("furniture_seating_indoor_01_" .. ({ S = 60, E = 61, N = 62, W = 63 })[f])
                or ("fixtures_bathroom_02_" .. ({ S = 4, E = 5, W = 14, N = 15 })[f])
            table.insert(tiles, { x0, y0, { sprite = spr } })
        elseif P.FACED[kind] then
            local f = P.rotDir(side, (o.facing ~= "" and o.facing) or "S")
            table.insert(tiles, { x0, y0, { sprite = P.FACED[kind][f], fill = P.FACED_FILL[kind] } })
        elseif kind == "dish" then
            local f = P.rotDir(side, (o.facing ~= "" and o.facing) or "S")
            table.insert(tiles, { x0, y0, { sprite = (f == "E" or f == "W") and "appliances_com_01_21" or "appliances_com_01_20" } })
        elseif kind == "loot" then
            table.insert(tiles, { x0, y0, { sprite = P.CRATES[1], fill = "J07" } })   -- caisse J-07 de la salle radio
        elseif kind == "tent_crushed" then
            -- tente écrasée par la moitié B : rien de debout, la toile au sol
            local list = { "Base.TentGreen", "Base.Sheet", "Base.Tarp" }
            for i, it in ipairs(list) do
                local ix, iy = (i - 1) % w, math.floor((i - 1) / w) % h
                local op = at(x0 + ix, y0 + iy)
                op.items = op.items or {}
                table.insert(op.items, it)
            end
        elseif kind == "crate" then
            crateN = crateN + 1
            -- 0.6.6 : pile = caisse d'un tas au bord du cratère (KV_SiteLayouts.lua) ; le serveur la pose aussi, une fois, sur
            -- une case construite par une version d'avant (KV_SiteServer.lua, S.addPileLate)
            table.insert(tiles, { x0, y0, { sprite = P.CRATES[hash(x0, y0, 5) % #P.CRATES + 1], fill = "crate" .. ((crateN - 1) % 3 + 1),
                pile = o.pile or nil } })
        elseif kind == "barrel" then
            table.insert(tiles, { x0, y0, { sprite = P.BARRELS[hash(x0, y0, 6) % #P.BARRELS + 1] } })   -- 1 sur 3 vert clair
        elseif kind == "fuel" then
            table.insert(tiles, { x0, y0, { sprite = o.propane and "industry_03_105" or "location_military_generic_01_14" } })
        elseif kind == "jerrycan" then
            -- 0.6.1 : le jerrycan de l'armée au pied des fûts du point de carburant (choix du joueur, brainstorm du
            -- convoi, Q13 = E). Les fûts sont du décor, sans liquide ; le jerrycan, vide ou presque (P.JERRYCAN), sert à
            -- siphonner ou fait quelques kilomètres. Seulement sur une case libre (pas sous un fût) ; posé par le
            -- serveur (KV_SiteServer.lua, S.groundFluid), qui tire la quantité. Un site déjà construit n'en reçoit pas.
            if free(x0, y0) then
                local op = at(x0, y0)
                op.fluids = op.fluids or {}
                table.insert(op.fluids, { P.JERRYCAN.item, P.JERRYCAN.fluid, P.JERRYCAN.max })
            end
        elseif kind == "radio" then
            table.insert(tiles, { x0, y0, { sprite = "appliances_com_01_10" } })
        elseif kind == "ashpile" then
            table.insert(tiles, { x0, y0, { sprite = (hash(x0, y0, 8) % 2 == 0) and "floors_burnt_01_1" or "floors_burnt_01_2" } })
        end
        -- un objet de plusieurs cases n'est posé que si toutes ses cases sont libres ; onTable : seulement sur une table
        -- déjà posée sur sa case (la radio ; 0.1.1 : posée par terre à côté)
        local ok = #tiles > 0
        for _, t in ipairs(tiles) do
            if o.onTable then
                local onTable = false
                for _, d in ipairs((squares[key(t[1], t[2])] or {}).objs or {}) do
                    if string.sub(d.sprite, 1, 22) == "furniture_tables_high_" then onTable = true end
                end
                if not onTable then ok = false end
            elseif not free(t[1], t[2]) then ok = false end
        end
        if ok then
            for _, t in ipairs(tiles) do
                put(t[1], t[2], t[3])
                occupied[key(t[1], t[2])] = true
            end
        end
    end
end

-- Étapes 7 et 8 de P.build : les bords, puis les objets au sol.
local function stepEdges(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    -- 7. les bords (sur un bord de case : ils ne gênent pas les objets de la case) : cordon, anneau du cratère, murets de
    -- sacs, cabines de WC (layout.walls = { { famille, u, v, côté } }), grillage, portail, murets et murs du poste
    -- (post.edges). Rien sur la place d'un véhicule ou du convoi du poste. Une case qui porte les deux bords d'une
    -- famille à coin prend la tuile du coin. Règle des points (0.1.2) : à chaque coin de case, on compte les bords d'une
    -- même famille qui y arrivent ; un bout de ligne (1 bord) ou un coin (un bord N et un bord W) reçoit un poteau : la
    -- tuile « avec poteau » (postN / postW) si le point est le coin nord-ouest de sa case, sinon le poteau seul (post)
    -- sur la case du point, si elle est libre ; ailleurs, un poteau toutes les « every » cases. Le tout dans le repère
    -- du monde, après rotation. Chaque tuile porte edge = "N", "W", "NW" (coin) ou "P" (poteau seul), et la case
    -- op.edges = { N = famille, W = famille } : le serveur pose les bords en premier (KV_SiteServer.lua).
    local edges = {}
    for _, wdef in ipairs(layout.walls or {}) do table.insert(edges, { wdef[2], wdef[3], wdef[4], wdef[1] }) end
    if post then for _, e in ipairs(post.edges) do table.insert(edges, e) end end
    local onSquare, order = {}, {}
    for _, e in ipairs(edges) do
        local wx, wy, side2 = P.rotEdge(side, e[1], e[2], e[3])
        local x, y = cx + wx, cy + wy
        local k = key(x, y)
        local res = squares[k] and squares[k].reserved
        -- 0.1.3 : ni sur une case de la guérite ou du mirador, ni sur un mur de la guérite (KV_SiteBuildings.lua)
        if res ~= "vehicle" and res ~= "convoy" and res ~= "ramps" and res ~= "building"
            and not (B.bldEdges and B.bldEdges[k .. ":" .. side2])
            and P.EDGES[e[4]] then
            if not onSquare[k] then onSquare[k] = { x = x, y = y }; table.insert(order, k) end
            onSquare[k][side2] = e[4]
        end
    end
    -- les points : combien de bords d'une famille y arrivent, et dans quel sens (h : bord N, v : bord W)
    local pts = {}
    local function addPt(x, y, f, dir)
        local pk = key(x, y) .. ":" .. f
        local p = pts[pk] or { x = x, y = y, f = f, n = 0 }
        p.n = p.n + 1
        p[dir] = true
        pts[pk] = p
    end
    for _, k in ipairs(order) do
        local e = onSquare[k]
        if e.N then addPt(e.x, e.y, e.N, "h"); addPt(e.x + 1, e.y, e.N, "h") end
        if e.W then addPt(e.x, e.y, e.W, "v"); addPt(e.x, e.y + 1, e.W, "v") end
    end
    local function endOrCorner(p) return p ~= nil and (p.n == 1 or (p.h and p.v)) end
    local drawn = {}          -- points qui ont déjà leur poteau (une tuile « avec poteau » le met au coin nord-ouest)
    for _, k in ipairs(order) do
        local e = onSquare[k]
        local op = at(e.x, e.y)
        op.edges = { N = e.N, W = e.W }
        local fN = e.N and P.EDGES[e.N]
        if fN and e.N == e.W and fN.corner then
            put(e.x, e.y, { sprite = fN.corner, edge = "NW" })
            drawn[k .. ":" .. e.N] = true
        else
            for _, sd in ipairs({ "N", "W" }) do
                local fname = e[sd]
                local f = fname and P.EDGES[fname]
                if f then
                    local postT = (sd == "N") and f.postN or f.postW
                    local posted = postT ~= nil and (endOrCorner(pts[k .. ":" .. fname]) or (e.x + e.y) % (f.every or 3) == 0)
                    local list = f[sd]
                    put(e.x, e.y, { sprite = posted and postT or list[(e.x + e.y) % #list + 1], edge = sd })
                    if posted or not postT then drawn[k .. ":" .. fname] = true end
                end
            end
        end
    end
    -- le poteau seul : un bout ou un coin qui n'est le coin nord-ouest d'aucune tuile de sa famille (bout d'une ligne N
    -- vers l'est, d'une ligne W vers le sud, coin sud-est d'un rectangle), sur une case sans objet ni réserve (une
    -- branche ou un caillou du cratère ne compte pas)
    local postKeys = {}
    for pk in pairs(pts) do table.insert(postKeys, pk) end
    table.sort(postKeys)
    for _, pk in ipairs(postKeys) do
        local p = pts[pk]
        local f = P.EDGES[p.f]
        if f.post and endOrCorner(p) and not drawn[pk] then
            local sq = squares[key(p.x, p.y)]
            local busy = sq ~= nil and (sq.reserved == "vehicle" or sq.reserved == "convoy" or sq.reserved == "saucer"
                or sq.reserved == "building" or sq.reserved == "ramps")
            for _, o in ipairs(sq and sq.objs or {}) do
                if not o.edge and not o.sign and not o.decor then busy = true end
            end
            if not busy then put(p.x, p.y, { sprite = f.post, edge = "P" }) end
        end
    end
    -- les panneaux, accrochés à un bord (layout.signs et post.signs = { { u, v, côté, sorte } }) : posés seulement si
    -- chaque case de la pancarte porte un bord de ce côté ; une pancarte de 2 cases se lit vers +x ou +y du monde
    local signLists = { layout.signs or {} }
    if post and post.signs then table.insert(signLists, post.signs) end
    for _, list in ipairs(signLists) do
        for _, sg in ipairs(list) do
            local set = P.SIGNS[sg[4] or "restricted"]
            local spots, ok = {}, set ~= nil
            for i2 = 1, set and #set.N or 0 do
                local du, dv = 0, 0
                if sg[3] == "N" then du = i2 - 1 else dv = i2 - 1 end
                local wx, wy, side2 = P.rotEdge(side, sg[1] + du, sg[2] + dv, sg[3])
                local e = onSquare[key(cx + wx, cy + wy)]
                if not (e and e[side2]) then ok = false end
                table.insert(spots, { x = cx + wx, y = cy + wy, s = side2 })
            end
            if ok then
                table.sort(spots, function(a, b) return a.x + a.y < b.x + b.y end)
                for i2, sp in ipairs(spots) do put(sp.x, sp.y, { sprite = set[sp.s][i2], sign = sp.s }) end
            end
        end
    end

    -- 8. les objets au sol : bûches du sillon, débris de l'épave
    local METAL = { "Base.SheetMetal", "Base.SmallSheetMetal", "Base.ScrapMetal", "Base.ElectronicsScrap", "Base.Wire" }
    for _, it in ipairs(layout.items) do
        local x, y = world(it[2], it[3])
        local op = at(x, y)
        op.items = op.items or {}
        if it[1] == "log" then table.insert(op.items, "Base.Log")
        else table.insert(op.items, METAL[hash(x, y, 9) % #METAL + 1]) end
    end
end

-- Étape 6b de P.build : les objets du cratère (branches, cailloux, herbe sèche), seulement sur une case libre : ni
-- réservée (soucoupe, véhicules, camion, K-7), ni objet du plan ; la piste, l'aire et le poste n'en ont pas (étape 4b).
local function stepCraterDecor(B)
    for _, k in ipairs(B.craterOrder) do
        local c = B.crater[k]
        if c.decor and B.free(c.x, c.y) then B.put(c.x, c.y, { sprite = c.decor, decor = true }) end
    end
end

-- Suie du toit d'une case (x, y) de la baraque (intérieur x0..x0 + w - 1, y0..y0 + h - 1, repère du monde) : dégradé
-- de bord du côté de l'extérieur (deux fois sur trois), petite tache une fois sur trois.
local function roofGrime(x, y, x0, y0, w, h)
    local out = {}
    local hh = hash(x, y, 61)
    local on = { W = x == x0, N = y == y0, E = x == x0 + w - 1, S = y == y0 + h - 1 }
    for i, s in ipairs({ "W", "N", "E", "S" }) do
        if on[s] and shr(hh, i - 1) % 3 ~= 0 then table.insert(out, P.ROOF_SOOT[s]) end
    end
    if hh % 100 < 35 then table.insert(out, P.BLOTCH[shr(hh, 5) % #P.BLOTCH + 1]) end
    return out
end

-- Étape 7b de P.build : la baraque radio dans le repère du monde : le pilier du coin sud-est (case au sud-est de
-- l'intérieur tourné), puis l'unité « roof » (toit plat sur les cases intérieures, posé par le serveur une fois
-- qu'elles sont construites : KV_SiteServer.lua, S.placeRoof).
local function stepHuts(B)
    if not B.post then return end
    for i, hut in ipairs(B.post.huts or {}) do
        local dx, dy, w, h = P.rotRect(B.side, hut.u, hut.v, hut.w, hut.h)
        local x0, y0 = B.cx + dx, B.cy + dy
        local fam = P.EDGES[hut.wall]
        local px, py = x0 + w, y0 + h            -- au sud-est de l'intérieur, dans le repère du MONDE
        local res = B.squares[B.key(px, py)] and B.squares[B.key(px, py)].reserved
        if fam and fam.se and res ~= "vehicle" and res ~= "convoy" then
            -- en premier sur sa case : le pilier est au fond (coin nord-ouest de la case), un objet de la case (le
            -- projecteur quand l'entrée est au nord) se dessine devant lui
            local op = B.at(px, py)
            op.objs = op.objs or {}
            table.insert(op.objs, 1, { sprite = fam.se })
        end
        if hut.roof then
            local unit = { id = "roof" .. i, kind = "roof", sprite = hut.roof, z = B.plan.z + 1, keys = {}, grime = {} }
            for iy = 0, h - 1 do
                for ix = 0, w - 1 do
                    local k = B.key(x0 + ix, y0 + iy)
                    table.insert(unit.keys, k)
                    unit.grime[k] = roofGrime(x0 + ix, y0 + iy, x0, y0, w, h)
                end
            end
            table.insert(B.plan.units, unit)
        end
    end
end

-- 0.4.0 : le mélange des tenues (P.MIX) sur les zombies placés d'un groupe (le site, ou le poste).
-- placed = { { z = entrée { tenue, femmes % } de op.zombies, x, y, cat, n = rang de placement } } ; cx, cy = centre du
-- cratère ; salt : un tirage différent par groupe. Rend le compte par tenue. Déterministe (même plan sur chaque
-- machine) : clés entières, égalités départagées par le rang.
local function mixOutfits(placed, cx, cy, salt)
    local catCount = {}
    for _, pz in ipairs(placed) do
        if pz.cat then catCount[pz.cat] = (catCount[pz.cat] or 0) + 1 end
    end
    for mi, m in ipairs(P.MIX) do
        local cand = {}
        for _, pz in ipairs(placed) do
            if pz.cat == m.cat and pz.z[1] == m.from then
                if m.pick == "far" then
                    pz.key = (pz.x - cx) * (pz.x - cx) + (pz.y - cy) * (pz.y - cy)
                else
                    pz.key = hash(pz.n, salt, 29 + mi)
                end
                table.insert(cand, pz)
            end
        end
        local want = math.floor((catCount[m.cat] or 0) * m.share / (P.SHARES[m.cat] * 100) + 0.5)
        if want > #cand then want = #cand end
        table.sort(cand, function(a, b)
            if a.key ~= b.key then return a.key > b.key end
            return a.n < b.n
        end)
        for i = 1, want do cand[i].z[1] = m.to end
    end
    local count = {}
    for _, pz in ipairs(placed) do count[pz.z[1]] = (count[pz.z[1]] or 0) + 1 end
    return count
end
P.mixOutfits = mixOutfits

-- Étape 9 de P.build : les zombies du site.
local function stepZombies(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    -- 9. les zombies : catégories, zones, puis une case par zombie
    local present, zonesByCat = {}, {}
    for zi, z in ipairs(layout.zones) do
        local info = P.ZOMBIE[z[1]]
        if info then
            present[info.cat] = true
            zonesByCat[info.cat] = zonesByCat[info.cat] or {}
            table.insert(zonesByCat[info.cat], { index = zi, def = z, info = info })
        end
    end
    local cats, weights = {}, {}
    for _, c in ipairs(P.CAT_ORDER) do
        if present[c] then table.insert(cats, c); table.insert(weights, P.SHARES[c]) end
    end
    local perCat = apportion(plan.zombieTotal, weights)
    plan.zombieByCat = {}
    local spawned = 0
    local placed = {}   -- 0.4.0 : pour le mélange des tenues (mixOutfits)
    for ci, c in ipairs(cats) do
        local zl = zonesByCat[c]
        local zw = {}
        for _, z in ipairs(zl) do table.insert(zw, z.def[6]) end
        local perZone = apportion(perCat[ci], zw)
        plan.zombieByCat[c] = perCat[ci]
        for zj, z in ipairs(zl) do
            local n = perZone[zj]
            if n > 0 then
                local dx, dy, w, h = P.rotRect(side, z.def[2], z.def[3], z.def[4] - z.def[2] + 1, z.def[5] - z.def[3] + 1)
                local cand, near = {}, {}   -- near : contre un véhicule, en dernier recours (B.nearBig)
                for iy = 0, h - 1 do
                    for ix = 0, w - 1 do
                        local k = key(cx + dx + ix, cy + dy + iy)
                        local op = squares[k]
                        if op and op.clear and not op.reserved and not op.objs then
                            table.insert(B.nearBig(op.x, op.y) and near or cand, op)
                        end
                    end
                end
                if #cand == 0 then cand = near end
                if #cand > 0 then
                    for i = 1, n do
                        local op = cand[hash(i, z.index, 13) % #cand + 1]
                        op.zombies = op.zombies or {}
                        local e = { z.info.outfit, z.info.female }
                        table.insert(op.zombies, e)
                        spawned = spawned + 1
                        table.insert(placed, { z = e, x = op.x, y = op.y, cat = c, n = spawned })
                    end
                end
            end
        end
    end
    plan.zombiePlaced = spawned
    plan.zombieByOutfit = mixOutfits(placed, cx, cy, 1)   -- 0.4.0 : masques à gaz, combinaisons kaki
end

-- Étape 9b de P.build : les zombies du poste.
local function stepPostZombies(B)
    local plan, options, layout, route, post, squares = B.plan, B.options, B.layout, B.route, B.post, B.squares
    local side, cx, cy, half = B.side, B.cx, B.cy, B.half
    local key, at, world, reserve, put, free, occupied = B.key, B.at, B.world, B.reserve, B.put, B.free, B.occupied
    -- 9b. les zombies du poste : presque tous des soldats (ArmyCamoGreen depuis la 0.4.1) ; la salle radio : officiers
    plan.postZombieTotal, plan.postZombiePlaced = 0, 0
    if post then
        local total = options.postZombies or Site.POST.zombies or 60
        plan.postZombieTotal = total
        local zw = {}
        for _, z in ipairs(post.zones) do table.insert(zw, z[6]) end
        local perZone = apportion(total, zw)
        local placed = {}   -- 0.4.0 : pour le mélange des tenues (mixOutfits)
        for zi, z in ipairs(post.zones) do
            local outfit = P.POST_OUTFIT[z[1]] or z[1]
            local info = P.ZOMBIE[z[1]]   -- catégorie de la zone (le Ghillie n'en a pas : jamais mélangé)
            if z[1] == "ArmyCamoGreen" and z[7] == "SALLE RADIO" then outfit = "ArmyCamoGreen" end   -- opérateurs radio
            local female = P.POST_FEMALE[outfit] or 20
            local dx, dy, w, h = P.rotRect(side, z[2], z[3], z[4] - z[2] + 1, z[5] - z[3] + 1)
            local cand, near = {}, {}   -- near : contre un véhicule, en dernier recours (B.nearBig)
            for iy = 0, h - 1 do
                for ix = 0, w - 1 do
                    local op = squares[key(cx + dx + ix, cy + dy + iy)]
                    if op and op.clear and not op.reserved and not op.objs then
                        table.insert(B.nearBig(op.x, op.y) and near or cand, op)
                    end
                end
            end
            if #cand == 0 then cand = near end
            if #cand > 0 then
                for i = 1, perZone[zi] do
                    local op = cand[hash(i, 100 + zi, 17) % #cand + 1]
                    op.zombies = op.zombies or {}
                    local e = { outfit, female }
                    table.insert(op.zombies, e)
                    plan.postZombiePlaced = plan.postZombiePlaced + 1
                    table.insert(placed, { z = e, x = op.x, y = op.y, cat = info and info.cat, n = plan.postZombiePlaced })
                end
            end
        end
        plan.postZombieByOutfit = mixOutfits(placed, cx, cy, 2)   -- 0.4.0 : même règle, nombres du poste
    end
end

function P.build(spotId, size, zombieTotal, options)
    options = options or {}
    local layout = Site.LAYOUTS and Site.LAYOUTS[size]
    local routes = Site.ROUTES and Site.ROUTES[spotId]
    local route = routes and routes[size]
    if not layout or not route then return nil end
    local cx, cy, side = route.x, route.y, route.side
    local half = layout.half
    local plan = { spot = spotId, size = size, x = cx, y = cy, z = 0, side = side, squares = {}, blocks = {}, units = {},
                   zombieTotal = zombieTotal or 0, half = half }
    local squares = plan.squares

    local function key(x, y) return x .. "," .. y end
    local function at(x, y)
        local k = key(x, y)
        local op = squares[k]
        if not op then
            op = { x = x, y = y }
            squares[k] = op
        end
        return op
    end
    local function world(u, v)
        local dx, dy = P.rot(side, u, v)
        return cx + dx, cy + dy
    end
    plan.at, plan.key, plan.world = at, key, world

    -- 2. l'emprise entière est nettoyée
    for u = -half, half do
        for v = -half, half do
            local x, y = world(u, v)
            at(x, y).clear = true
        end
    end

    -- 2b. le poste (taille L)
    local post = nil
    if options.post and Site.POST then
        post = P.postLayer(Site.POST, P.POST_MIRROR[spotId] == true, spotId)
        plan.post = { mirror = P.POST_MIRROR[spotId] == true }
        for _, r in ipairs(post.clear) do
            for u = r[1], r[3] do
                for v = r[2], r[4] do
                    local x, y = world(u, v)
                    at(x, y).clear = true
                end
            end
        end
    end
    local occupied = {}
    local function reserve(x, y, what)
        local op = at(x, y)
        op.clear = true
        op.reserved = op.reserved or what
        occupied[key(x, y)] = true
    end
    local function put(x, y, obj)
        local op = at(x, y)
        op.objs = op.objs or {}
        table.insert(op.objs, obj)
    end
    local function free(x, y) return not occupied[key(x, y)] end
    local B = { plan = plan, options = options, layout = layout, route = route, post = post, squares = squares,
                side = side, cx = cx, cy = cy, half = half, key = key, at = at, world = world, reserve = reserve,
                put = put, free = free, occupied = occupied }
    -- une case qui touche (8 voisines) un véhicule, le convoi ou la soucoupe : pas de zombie, sauf en dernier recours
    -- (0.1.1 : zombies dans la portière ; le modèle 3D déborde de sa bande de cases : véhicule centré sur une colonne,
    -- tourné de +-0,2 rad par addVehicleDebug)
    function B.nearBig(x, y)
        for ddx = -1, 1 do
            for ddy = -1, 1 do
                local r = squares[key(x + ddx, y + ddy)] and squares[key(x + ddx, y + ddy)].reserved
                if r == "vehicle" or r == "convoy" or r == "saucer" then return true end
            end
        end
        return false
    end
    stepClasses(B)       -- 3
    stepCraterField(B)   -- 4a
    stepFloors(B)        -- 4
    stepCraterFloors(B)  -- 4b
    stepReserved(B)      -- 5
    stepConvoy(B)
    stepExit(B)          -- 5b : la sortie du convoi (0.6.0)
    if P.stepBuildings then P.stepBuildings(B) end   -- 5c : guérite et mirador (KV_SiteBuildings.lua, 0.1.3)
    stepUnits(B)
    stepObjects(B)       -- 6
    stepCraterDecor(B)   -- 6b
    stepEdges(B)         -- 7, 8
    stepHuts(B)          -- 7b
    stepZombies(B)       -- 9
    stepPostZombies(B)   -- 9b
    if P.stepRoadblock then P.stepRoadblock(B) end   -- 9c : barrage de police (KV_SiteRoadblock.lua, 0.4.0)

    -- 10. crochet de la mini base (lot à venir)
    if type(options.annex) == "function" then
        pcall(options.annex, plan, { at = at, key = key, world = world, reserve = reserve })
    end

    -- 11. index des blocs de 8 x 8 et rectangle englobant
    local bb = { x0 = math.huge, y0 = math.huge, x1 = -math.huge, y1 = -math.huge }
    local n = 0
    for k, op in pairs(squares) do
        n = n + 1
        local bk = math.floor(op.x / P.BLOCK) .. "," .. math.floor(op.y / P.BLOCK)
        plan.blocks[bk] = plan.blocks[bk] or {}
        table.insert(plan.blocks[bk], k)
        if op.x < bb.x0 then bb.x0 = op.x end
        if op.y < bb.y0 then bb.y0 = op.y end
        if op.x > bb.x1 then bb.x1 = op.x end
        if op.y > bb.y1 then bb.y1 = op.y end
    end
    for _, list in pairs(plan.blocks) do table.sort(list) end
    plan.bbox = bb
    plan.count = n
    return plan
end
