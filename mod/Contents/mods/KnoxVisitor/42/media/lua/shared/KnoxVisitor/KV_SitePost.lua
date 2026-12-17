-- Knox Visitor : le poste d'écoute de l'armée (« mini base », variante V1 choisie par le joueur), à côté du site L.
-- DONNÉES SEULEMENT. Généré depuis l'étude du poste (scratchpad crash_v2/base/bases.lua, bases_def.py, rapport
-- B_base.md) par gen_post.lua. Repère du plan L (u vers l'est, v vers le sud, entrée du site au sud), rangées
-- v = 26 à 47, côté piste ; le plan tourne avec le site (KV_SitePlan.lua) et se pose en miroir (u -> -u) là où la
-- route existante gêne (étude : seulement à A).
--   clear = { u0, v0, u1, v1 } : rectangles nettoyés ; floors.<sorte> = { u1, v1, ... } ;
--   objects = { kind, u, v, w, h, facing } ; fences = { sorte, u, v, côté } (N = bord nord, W = bord ouest) ;
--   walls = { famille, u, v, côté } (murets de sacs, comme fences) ; signs = { u, v, côté, sorte } (panneaux accrochés au
--   grillage, P.SIGNS de KV_SitePlan.lua) ;
--   la baraque radio (kind = "hut") : walls = famille de ses murs dans P.EDGES (« canvas » : panneaux militaires olive de
--   la grande tente du jeu, version B choisie par le joueur le 01/12/2026), roof = tuile de sol de son toit plat, posée
--   à z = 1 sur ses cases intérieures (KV_SitePlan.lua, unité « roof ») ;
--   truck = le camion à remorque (accessoire 3D du lot « soucoupe », avec la moitié B sur le plateau) : front = milieu
--   du pare-chocs avant, heading = sens de la marche, length = longueur en cases ;
--   zones = { tenue, u0, v0, u1, v1, n, rôle } (n = part de la zone pour 60 zombies).
-- 0.1.0, revue M-6 (retouché à la main) : la piste (u = -1 à 1) reste libre sur 3 cases pour les véhicules, aux
--   9 endroits, en miroir ou non (banc : dev/test_site.lua, « piste libre »). Le camion est garé sur le bas-côté ouest
--   (avant en u = -3,5 au lieu de 0,5 : ses morceaux vont de u = -6 à -2) ; le pick-up camouflé et sa plaque de terre
--   passent à l'est (u = 3 et 4, terre u = 2 à 5), les deux caisses à u = 5 ; la zone « LA CHARGE » suit la moitié B.
--   Pas à l'est pour le camion : il fait 5 cases de large (morceaux de la moitié B qui dépassent) et le bord ouest de la
--   colonne u = 7 (grillage, portail) appartient, une fois tourné, à la case u = 6 (P.rotEdge) : le grillage et le
--   portail y auraient été supprimés.
-- 0.1.2 (finition du camp, version B) : sacs, panneaux posés seuls, blocs de béton et cônes retirés ; murets de sacs
--   derrière le grillage de part et d'autre du portail ; panneaux sur le grillage ; barrage du bout de la piste en
--   gabions et fûts (rien devant le pare-chocs du camion) ; radio SUR la table de la baraque ; projecteur (27, 46)
--   descendu du grillage en (25, 45) ; désordre ; 2 colonnes de plus nettoyées à l'ouest du camion (clear[2], u = -8 au
--   lieu de -6 : il touchait les hautes herbes). Le camion et sa place ne changent pas.
-- 0.2.0 (avec la 0.1.2, règle C10) : la zone « LA CHARGE » prend une colonne de plus de chaque côté (u = -7 à 0 au
--   lieu de -6 à -1). Avant, toutes ses cases touchaient la place du convoi (u = -5 à -2) : ses 4 zombies naissaient
--   contre la remorque, en dernier recours ; maintenant ils naissent à 2 cases au moins (banc : « convoi et camp »).
-- 0.4.0 (essai du joueur du 02/12/2026 : « une zone militaire très sécurisée ») : plus de dortoir brûlé (ses murs
--   et ses deux tas de cendres), plus de pick-up brûlé dans le parc, le grillage nord est réparé (plus de morceaux
--   brûlés là où la moitié B a glissé ; la trace de la glissade reste) ; la zone du dortoir devient « COUR ».
-- 0.6.0 (convoi refait : M1070 + M1000, 22,2 cases attelé au lieu de 14,9) : la place du convoi passe de 18 à 23 cases,
--   v = 27 à 49 au lieu de 27 à 44 : au nord, l'entrée du site L (grillage en v = 26) ne laisse rien de plus ; le
--   pare-chocs avance donc de 45 à 50, au bout de la piste, l'avant vers la route (décision du joueur du 13/12/2026 :
--   le convoi est posé cap vers la route, sans manœuvre). Elle s'écarte aussi de la piste (u = -7 à -4 au lieu de -5
--   à -2) : à I, la piste tourne en diagonale vers l'ouest à v = 48 et passait sous l'avant du tracteur ; à A (en
--   miroir), le barrage de police garde sa voiture. Le bas-côté ouest est nettoyé de u = -10 à 3 et jusqu'à v = 49
--   (clear[2]). La moitié B est vers v = 33 à 40 : la zone « LA CHARGE » la suit, des deux côtés de la remorque
--   (u = -10 à -1, v = 31 à 41) ; la zone « CONVOI » couvre la nouvelle place.
-- 0.6.0, sortie du convoi (essai du routier du 14/12/2026 ; KV_SitePlan.lua, étape 5b) : truck.shift = { du, dv }
--   décale la place du convoi à un endroit (avant le miroir ; dv < 0 : en arrière). Dans un virage à 90 degrés, la
--   queue de la remorque (6 cases derrière son essieu) balaie jusqu'à 1,5 case du côté opposé au virage.
--   - A (en miroir, cap vers l'est, virage vers le nord) : la queue de la remorque balayait la voiture de police
--     garée entre la place et la piste. Place écartée de 2 cases vers le nord (y = 10662 à 10665 au lieu de 10664 à
--     10667, x = 9931 à 9953 sans changement) : voiture de police à 0,6 à 0,8 case de la queue dans le virage le plus
--     serré. La place n'est pas reculée : le pare-chocs est déjà à 0,66 case de la route (avant à 4,341 du centre,
--     KV_SiteServer.lua) ; reculée d'une case, son arrière toucherait le grillage et le portail de l'entrée du
--     site L (v = 26, x = 9930) : le banc le refuse (« convoi et camp », battants du portail).
--   - C : un poteau de la carte (appliances_com_01_88 : PhysicsShape Tree, StopCar ; 8749,8999) est à 3 cases du
--     bord de la route, sous la colonne de la voie côté piste (u = -7) : le convoi le heurtait en allant tout droit
--     vers la route. Décalé de 5 cases vers l'ouest (u = -12 à -9), la queue de la remorque passe à plus d'une case
--     du poteau en tournant vers le sud.

KnoxVisitor = KnoxVisitor or {}
KnoxVisitor.Site = KnoxVisitor.Site or {}

KnoxVisitor.Site.POST = {
    name = "listening_post", zombies = 60,
    clear = { { 4, 26, 29, 47 }, { -10, 26, 3, 49 } },
    floors = {
        ruts = { 8,36,8,37,9,36,9,37,10,36,10,37,11,36,11,37,12,36,12,37,13,36,13,37,14,36,14,37,15,36,15,37,16,36,16,37,17,36,17,37 },
        road = { 2,38,2,39,2,40,2,41,2,42,2,43,2,44,3,38,3,39,3,40,3,41,3,42,3,43,3,44,4,38,4,39,4,40,4,41,4,42,4,43,4,44,5,38,5,39,5,40,5,41,5,42,5,43,5,44 },
        skid = { 14,27,14,28,15,28,15,29,15,30,16,30,16,31,16,32,17,32,17,33,17,34,18,35,18,36 },
        skid_edge = { 13,27,13,28,14,29,14,30,15,26,15,27,15,31,16,28,16,29,16,33,17,30,17,31,17,35,18,33,18,34,19,35 },
    },
    objects = {
        { kind = "hut", u = 9, v = 29, w = 5, h = 5, facing = "S", walls = "canvas", roof = "industry_trucks_01_38" },
        { kind = "table", u = 10, v = 30, w = 1, h = 3, facing = "E" },
        { kind = "radio", u = 10, v = 31, w = 1, h = 1, facing = "", onTable = true },
        { kind = "locker", u = 13, v = 30, w = 1, h = 1, facing = "W" },
        { kind = "loot", u = 12, v = 32, w = 1, h = 1, facing = "", role = "J07" },
        { kind = "dish", u = 22, v = 28, w = 1, h = 1, facing = "S" },
        { kind = "dish", u = 24, v = 28, w = 1, h = 1, facing = "S" },
        { kind = "generator", u = 14, v = 31, w = 1, h = 1, facing = "E" },
        { kind = "fuel", u = 15, v = 43, w = 1, h = 1, facing = "" },
        { kind = "fuel", u = 16, v = 43, w = 1, h = 1, facing = "" },
        { kind = "fuel", u = 15, v = 44, w = 1, h = 1, facing = "" },
        { kind = "fuel", u = 16, v = 44, w = 1, h = 1, facing = "", propane = true },
        { kind = "jerrycan", u = 17, v = 44, w = 1, h = 1, facing = "" },     -- 0.6.1 : au pied des fûts
        { kind = "tent_green", u = 21, v = 30, w = 2, h = 4, facing = "" },
        { kind = "tent_green", u = 24, v = 30, w = 2, h = 4, facing = "" },
        { kind = "tent_crushed", u = 18, v = 36, w = 2, h = 4, facing = "" },
        { kind = "van_camo", u = 24, v = 38, w = 2, h = 5, facing = "N", script = "Base.KV_PickUpVanCamo" },
        { kind = "crate", u = 26, v = 44, w = 1, h = 1, facing = "" },
        { kind = "crate", u = 27, v = 44, w = 1, h = 1, facing = "" },
        { kind = "crate", u = 26, v = 45, w = 1, h = 1, facing = "" },
        { kind = "crate", u = 27, v = 45, w = 1, h = 1, facing = "" },
        { kind = "locker", u = 27, v = 41, w = 1, h = 1, facing = "W" },
        { kind = "flood", u = 8, v = 28, w = 1, h = 1, facing = "E" },
        { kind = "flood", u = 27, v = 28, w = 1, h = 1, facing = "W" },
        { kind = "flood", u = 8, v = 45, w = 1, h = 1, facing = "N" },
        { kind = "flood", u = 25, v = 45, w = 1, h = 1, facing = "N" },
        { kind = "truck_camo", u = 3, v = 39, w = 2, h = 5, facing = "S", script = "Base.KV_PickUpTruckCamo" },
        { kind = "crate", u = 5, v = 39, w = 1, h = 1, facing = "", role = "fallen" },
        { kind = "crate", u = 5, v = 40, w = 1, h = 1, facing = "" },
        { kind = "hesco", u = 2, v = 46, w = 1, h = 1, facing = "" },
        { kind = "hesco", u = 3, v = 46, w = 1, h = 1, facing = "" },
        { kind = "hesco", u = 4, v = 46, w = 1, h = 1, facing = "" },
        { kind = "drum", u = 2, v = 44, w = 1, h = 1, facing = "" },
        { kind = "drum", u = 2, v = 42, w = 1, h = 1, facing = "" },
        { kind = "trash", u = 15, v = 35, w = 1, h = 1, facing = "" },
        { kind = "box", u = 20, v = 34, w = 1, h = 1, facing = "" },
        { kind = "trashbag", u = 26, v = 43, w = 1, h = 1, facing = "" },
        { kind = "pallet", u = 25, v = 44, w = 1, h = 1, facing = "" },
        { kind = "trash", u = 9, v = 38, w = 1, h = 1, facing = "" },
        { kind = "tires", u = 23, v = 37, w = 1, h = 1, facing = "" },
        { kind = "trash", u = 16, v = 41, w = 1, h = 1, facing = "" },
    },
    walls = {   -- murets de sacs : { famille, u, v, côté }, comme fences
        {"sandbag",8,33,"W"}, {"sandbag",8,34,"W"}, {"sandbag",8,35,"W"}, {"sandbag",8,38,"W"}, {"sandbag",8,39,"W"}, {"sandbag",8,40,"W"},
    },
    signs = {   -- panneaux accrochés au grillage : { u, v, côté, sorte }
        {7,31,"W","restricted"}, {7,41,"W","army"}, {18,47,"N","warning"},
    },
    fences = {
        {"fence_cl",7,25,"W"}, {"fence_cl",7,26,"W"}, {"fence_cl",25,25,"W"}, {"fence_cl",25,26,"W"},
        {"fence_cl",7,47,"N"}, {"fence_cl",8,47,"N"}, {"fence_cl",9,47,"N"}, {"fence_cl",10,47,"N"},
        {"fence_cl",11,47,"N"}, {"fence_cl",12,47,"N"}, {"fence_cl",13,47,"N"}, {"fence_cl",14,47,"N"},
        {"fence_cl",15,47,"N"}, {"fence_cl",16,47,"N"}, {"fence_cl",17,47,"N"}, {"fence_cl",18,47,"N"},
        {"fence_cl",19,47,"N"}, {"fence_cl",20,47,"N"}, {"fence_cl",21,47,"N"}, {"fence_cl",22,47,"N"},
        {"fence_cl",23,47,"N"}, {"fence_cl",24,47,"N"}, {"fence_cl",25,27,"N"}, {"fence_cl",25,47,"N"}, {"fence_cl",26,27,"N"}, {"fence_cl",26,47,"N"},
        {"fence_cl",27,27,"N"}, {"fence_cl",27,47,"N"}, {"fence_cl",28,27,"N"}, {"fence_cl",28,47,"N"}, {"fence_cl",7,27,"W"}, {"fence_cl",29,27,"W"}, {"fence_cl",7,28,"W"}, {"fence_cl",29,28,"W"},
        {"fence_cl",7,29,"W"}, {"fence_cl",29,29,"W"}, {"fence_cl",7,30,"W"}, {"fence_cl",29,30,"W"}, {"fence_cl",7,31,"W"}, {"fence_cl",29,31,"W"}, {"fence_cl",7,32,"W"}, {"fence_cl",29,32,"W"},
        {"fence_cl",7,33,"W"}, {"fence_cl",29,33,"W"}, {"fence_cl",7,34,"W"}, {"fence_cl",29,34,"W"}, {"fence_cl",7,35,"W"}, {"fence_cl",29,35,"W"}, {"gate_cl",7,36,"W"}, {"fence_cl",29,36,"W"},
        {"gate_cl",7,37,"W"}, {"fence_cl",29,37,"W"}, {"fence_cl",7,38,"W"}, {"fence_cl",29,38,"W"}, {"fence_cl",7,39,"W"}, {"fence_cl",29,39,"W"}, {"fence_cl",7,40,"W"}, {"fence_cl",29,40,"W"},
        {"fence_cl",7,41,"W"}, {"fence_cl",29,41,"W"}, {"fence_cl",7,42,"W"}, {"fence_cl",29,42,"W"}, {"fence_cl",7,43,"W"}, {"fence_cl",29,43,"W"}, {"fence_cl",7,44,"W"}, {"fence_cl",29,44,"W"},
        {"fence_cl",7,45,"W"}, {"fence_cl",29,45,"W"}, {"fence_cl",7,46,"W"}, {"fence_cl",29,46,"W"}
    },
    truck = { prop = "truckV1", front = { -5.50, 50.00 }, heading = "S", length = 23, width = 4, shift = { A = { -2, 0 }, C = { -5, 0 } } },
    zones = {
        { "ArmyCamoGreen", -10, 27, 6, 47, 10, "CONVOI" },
        { "HazardSuit", -10, 31, -1, 41, 3, "LA CHARGE" },
        { "ArmyServiceUniform", -10, 31, -1, 41, 1, "LA CHARGE" },
        { "ArmyCamoGreen", -6, 45, 6, 47, 5, "BARRAGE" },
        { "ArmyCamoGreen", 5, 33, 9, 41, 6, "PORTAIL DU POSTE" },
        { "ArmyServiceUniform", 9, 28, 14, 34, 3, "SALLE RADIO" },
        { "ArmyCamoGreen", 9, 28, 14, 34, 2, "SALLE RADIO" },
        { "ArmyCamoGreen", 20, 28, 28, 35, 8, "TENTES" },
        { "ArmyCamoGreen", 14, 34, 22, 40, 7, "IMPACT" },
        { "ArmyCamoGreen", 8, 39, 15, 46, 6, "COUR" },
        { "ArmyCamoGreen", 19, 37, 28, 46, 5, "PARC" },
        { "Ghillie", 4, 26, 29, 47, 2, "TOUT LE POSTE" },
        { "ArmyCamoGreen", 4, 26, 29, 47, 2, "TOUT LE POSTE" },
    },
}
