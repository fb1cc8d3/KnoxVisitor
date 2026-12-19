"""Tracteur M1070A0 (1992), refait d'après des photos du vrai camion (13/12/2026, refonte du convoi : docs/het.md).

Le joueur a demandé un modèle inspiré du vrai M1070, vu sous plusieurs angles. Photos regardées (Wikimedia Commons,
domaine public ou CC) : trois-quarts avant des deux côtés, face, profil attelé à la M1000, arrière de cabine. Ce que
montrent les photos et que le prototype du 13/12 (het_tracteur.py) n'avait pas :
  - disposition **classique** : un nez court et carré devant la cabine (le moteur est dessous), pas une cabine avancée ;
  - un **seul essieu avant** et un **groupe de trois essieux arrière** (le dernier directeur), pneus simples partout ;
  - grande calandre à fentes (5 colonnes), phares ronds dans des boîtiers carrés au bout des ailes, pare-chocs massif
    à manilles ; ailes plates ; cabine longue (2 + 4 places), pare-brise en deux vitres plates sous une visière à feux
    de gabarit ; réservoirs sous la cabine ; derrière la cabine : roue de secours debout, deux tambours de treuil,
    échappement vertical ; sellette au-dessus du groupe arrière.
Rien n'est copié d'un modèle existant : les formes sont reconstruites ici, cote par cote, sans marque ni logo.

14/12/2026 (le joueur : « mieux, mais pas encore ça ») : cotes du manuel technique (TM 9-2320-360-10, planche Oshkosh
HET ; rapport du mécanicien) et formes des photos (rapport du designer, ses rangs T1 à T8) :
  - longueur 9,185 (361,6 in) : le nez recule de 0,204 (porte-à-faux avant 1,231 au lieu de 1,425) ; empattement
    5,465 (215 in), essieux arrière à 1,524 m d'écart (60 in), voie de 2,08 (82 in), pneus de 0,44 ; la sellette ne
    bouge pas (z -2,05) : toujours 9 cases entre le tracteur et la remorque ;
  - T1 nez : capot étroit en caisson (1,44 de large) et plus haut (2,31 devant, 2,54 au pare-brise), calandre qui
    remplit l'avant, ailes pleines en tablette (dessus à 1,50) avec une arche autour de la roue, boîtiers de phares
    carrés devant elles ;
  - T2 toit à 3,20, visière qui déborde de 0,20 (bord jusqu'à 3,28, la hauteur du manuel), dessous noir, 5 feux ;
    T3 porte haute et étroite, vitres des photos (vitre basse de porte, vitre d'équipage étroite) ;
  - T4 petites jantes (46 % du rayon) ; T5 treuils en travers sur leur bâti, garde-corps, échappement à 3,58 (141 in)
    avec son écran noir ; T6 réservoir gros et court (Ø 0,74) ; T7 ailes arrière plus hautes, bord avant incliné ;
    T8 plaque OVERSIZE LOAD jaune sur le pare-chocs ;
  - plus de chargement « en mission » (filets, jerricans, caisses, chaînes) : la version B ne diffère plus de A ; la
    roue de secours du flanc droit reste (elle est vraie, r06.jpg).

Trois versions à faire choisir (configure) :
  A « Fidèle 1992 »       le camion tel qu'il est livré ;
  B « En mission »        14/12/2026 : comme A (son chargement de mission est retiré) ; nom gardé (fichiers, atlas) ;
  C « Lisible en jeu »    mêmes proportions, traits accentués pour la vue lointaine du jeu : calandre plus creuse à
                          fentes moins nombreuses et plus grandes, phares, visière, treuils et pare-chocs plus forts.

14/12/2026 au soir, chantier P1 (le joueur veut des portes qui s'ouvrent et un intérieur, comme les grands mods de
véhicules) : convoi.py --portes=A|B|C (PORTES). Chaque porte avant sort de la caisse en objet à part (porte : peau
d'aujourd'hui, caisson qui entre dans l'encadrement, vitres, poignées, charnières ; ses pièces marquées « porte »,
séparées par convoi.py après la cuisson : mêmes uv, mêmes zones du masque) ; la cabine est percée d'un trou de porte
avec son encadrement et a un intérieur (parois tournées vers le dedans) en trois versions à faire choisir :
  A « Sobre »       cavité sombre, deux sièges simples, planche de bord, volant ;
  B « Équipé »      A + deux radios sur la planche, levier de vitesses sur sa console, banquette de l'équipage, tapis ;
  C « En mission »  B + casques, carte pliée (sans texte), gourde, sac, posés et rangés.
Sans --portes (PORTES = None), la caisse est celle d'avant, au point près.

16/12/2026, chantier P3 (pièces qui se démontent, voir P3 plus bas) : la roue de secours debout du flanc droit quitte
la caisse (modèle de la pièce KV_SpareTire : la roue du tracteur) et laisse le support C du designer (support peint et
point clair) ; le haut de l'échappement (écran noir et tuyau) devient le modèle de la pièce Muffler, la caisse garde un
tronçon. convoi.py --pieces-fixes refait la caisse d'avant.

17/12/2026 (0.6.1, choix du joueur : capot C « Papillon ») : le capot s'ouvre en deux volets qui se lèvent depuis une
bande fixe au milieu du dessus (CAPOT, capot) ; dessous, la baie et le moteur. Les volets quittent la caisse cuite en
un modèle à deux os (convoi.py, KV_ArmyTractorHood.fbx). convoi.py --capot-fixe refait le nez d'un bloc.

Repère du script : mètres, +X à gauche (côté conducteur), +Y en haut, +Z vers l'avant, origine au sol au milieu.

    blender -b --factory-startup -P dev/blender/m1070.py      construit A, B et C, imprime triangles et boîtes
    blender -b --factory-startup -P dev/blender/m1070.py -- --portes      et les triangles des portes et des intérieurs
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import convoi_commun as C  # noqa: E402

VARIANT = "A"
VARIANTS = {"A": "Fidèle 1992", "B": "En mission", "C": "Lisible en jeu"}

# ------------------------------------------------------------------ cotes
Z_FRONT, Z_REAR = 4.341, -4.844         # 9,185 m hors tout (TM : 361,6 in) ; avant 1,231 devant l'essieu avant
HALF = 1.295                            # 2,59 m hors tout (ailes)
R = 0.62                                # pneus 16.00 R20 (rayon chargé)
TW = 0.44                               # largeur d'un pneu (fiche du pneu : environ 438 mm)
TRACK = 1.04                            # x du milieu d'un pneu : voie de 2,08 (82 in)
# essieu avant, puis le groupe de trois : empattement 5,465 jusqu'à l'essieu du milieu (215 in), 1,524 m d'écart
# (60 in) ; il reste environ 0,28 m entre deux pneus arrière, comme sur les photos
Z_AXLES = (3.11, -0.83, -2.355, -3.88)
RIM_K = 0.46                            # jante visible : 46 % du rayon (photos : 42 à 46 % ; 16.00 R20)
DZ_NEZ = -0.204                         # 14/12/2026 : l'avant recule de 0,204 (cotes du designer données pour 4,545)
NOSE_X, NOSE_XR = 0.72, 0.74            # demi-largeur du capot, à l'avant et au pare-brise (1,44 de large)
Y_HOOD0, Y_HOOD1 = 2.31, 2.54           # dessus du capot, à l'avant et au pare-brise (planche Oshkosh)
HOOD_CH = 0.08                          # chanfrein des arêtes du capot
Z_GRILLE = 4.096                        # face avant du nez (4,30 du 13/12, reculée de 0,204)
Z_COWL = 2.88                           # bas du pare-brise : fin du capot (0,23 derrière l'essieu avant)
Y_NOSE0 = 0.95
GRILLE = (0.62, 1.10, 2.22)             # calandre : demi-largeur, bas, haut (1,24 x 1,12 : elle remplit l'avant)
CAB_X = 1.21
Z_CAB0, Z_CAB1 = 0.55, 2.74             # arrière de la cabine, haut du pare-brise
Y_CAB0, Y_ROOF = 1.55, 3.20             # bas de la cabine, dessus du toit
Y_VISOR = 3.28                          # haut du bord de la visière : hauteur au toit du manuel (129 in)
VISOR = 0.20                            # débord de la visière devant le haut du pare-brise (0,32 cache le pare-brise)
FENDER_Y = 1.50                         # tablette des ailes avant
Z_FENDER = 4.05 + DZ_NEZ                # front des ailes avant (3,846)
FIFTH_Z, FIFTH_Y = -2.05, 1.55          # sellette : dessus à 1,55 m
Y_EXHAUST = 3.58                        # haut de l'échappement (cheminée : 141 in)
Z_BLOC = -0.78                          # rien du bloc des treuils derrière ce z (le col de la M1000 en virage)
# Roues physiques (4 au plus) pour convoi.wheel_places : essieu avant, premier et dernier essieu du groupe arrière.
# L'essieu du milieu n'a pas de roue physique. 14/12/2026 (« La roue du milieu ne fonctionne pas » : collé à la
# caisse, il ne tournait pas) : c'est une pièce du véhicule animée en boucle (KV_MidAxle), modèle
# KV_ArmyTractorMidAxle.fbx (convoi.ANIMES : le modèle de l'essieu, un os « Axle », l'action « KV_MidAxle_Roll ») ;
# KV_ConvoyAxle.lua la joue selon la vitesse. ANIME = False (convoi.py --essieux-fixes) : il revient, fixe, dans la
# caisse (plan B si le jeu ne joue pas l'animation).
ANIME = True
Z_ANIME = Z_AXLES[2]
PHYS = {
    "FrontLeft": (TRACK, Z_AXLES[0], "Wheel", 0.0),
    "FrontRight": (-TRACK, Z_AXLES[0], "Wheel", 0.0),
    "RearLeft": (TRACK, Z_AXLES[1], "Axle", -TRACK),
    "RearRight": (-TRACK, Z_AXLES[3], "Axle", TRACK),
}
# 16/12/2026 (0.6.0, « moyeux sombres », version B du designer) : ce qui reste d'un essieu quand on a pris ses pneus.
# Le jeu cache le modèle de la roue d'un pneu démonté (InflatedTirePlusWheel) ; RearLeft et RearRight dessinent leur
# essieu entier (deux pneus, tube, pont) : sans un pneu, tout l'essieu disparaissait et le camion flottait. La caisse
# garde donc, à chaque roue physique, ce qui reste sur un vrai camion : tambours (moyeu cuit dans la texture depuis le
# modèle détaillé), tube et pont des essieux 2 et 4, essieu avant. Tout est plus petit que le modèle de la roue et en
# retrait de ses flancs : caché quand la roue est montée (convoi.controle_moyeux). Matière « tambour » : peinte comme le
# châssis, zone calme de la 2e couche d'uv et noir du masque (ni sang, ni bosses, ni rouille du jeu : ce n'est pas de la
# tôle). Avant : la roue braque (0,9 radian au plus, à l'arrêt) autour de la verticale de son centre ; le tambour est
# centré sur la roue et racine(rayon² + demi-largeur²) = 0,210 < 0,22 (demi-largeur du pneu) : il reste dans le pneu
# sous tous les angles. L'essieu animé (Z_ANIME) n'en a pas : sa pièce n'a pas de table uninstall, son modèle est
# toujours dessiné ; un moyeu derrière lui serait toujours caché.
MOYEU_AV = (0.20, 0.065)            # tambour avant : rayon, demi-largeur (centré sur la roue, x TRACK)
MOYEU_AV_CREUX = (0.13, 0.05)       # 19/12/2026 : le même, roues à jante creuse (convoi_roues A et B) : braqué à 0,9 rad,
                                    # il reste derrière le fond de la jante (l'autre sortait de 1 cm par le moyeu)
MOYEU_AR = (0.26, 0.86, 1.22)       # tambour arrière : rayon, x intérieur, x extérieur (pneu : 0,82 à 1,26)
MOYEU_HUB = 0.015                   # saillie du moyeu (détaillé seulement : cuit sur le fond du tambour)
ESSIEU_R = 0.06                     # tube des essieux 2 et 4 (modèle de l'essieu : 0,085, mêmes 6 côtés)
PONT = (0.15, 0.15)                 # pont : rayon, demi-largeur (modèle : 0,21 x 0,20, 8 côtés ; caché à ±5 cm)
POUTRE_AV = 0.055                   # essieu avant : poutre carrée de 0,11 (toujours visible, sous le nez)
MOYEUX = {}                         # triangles du modèle du jeu, par pièce (rempli par moyeux)
UVK_T = (45, 25)                    # poids (%) de leurs îles d'uv : tambours ; tubes, ponts, poutre (cachés,
                                    # sombres ; à 60 et 35 % : 46,8 -> 44,9 px par case peinte, mesuré)

# ------------------------------------------------------------------ portes qui s'ouvrent, intérieur (P1, 14/12/2026)
# None : la caisse d'avant (portes dessinées dedans, pas d'intérieur) ; "A" | "B" | "C" : portes à part + intérieur.
# Une porte = un modèle à squelette (convoi.py, export_porte) : un os à la charnière avant (CHARNIERE, axe vertical),
# une action « fermeture » de la porte ouverte à OUVERTURE jusqu'à fermée, comme les portières des voitures du jeu
# (vehicle_car_modern_martin.txt : DoorFrontLeft_closing ; leur porte s'ouvre à 90°, en 15 images).
PORTES = None
INTERIEURS = {"A": "Sobre", "B": "Équipé", "C": "En mission"}
PORTE = (1.66, 2.66, 1.62, 3.06)        # peau de la porte (la même qu'avant) : z0, z1 (côté charnière), y0, y1
PORTE_VITRE = (1.74, 2.58, 2.52, 3.00)  # sa vitre : z0, z1, y0, y1
PORTE_BASSE = (2.40, 2.58, 1.84, 2.30)  # sa vitre basse : z0, z1, y0, y1
POIGNEE_Z, CHARNIERES_Z = 1.80, 2.62
RECOUVRE = 0.02         # la peau déborde de 2 cm sur l'encadrement tout autour : porte fermée, ni trou ni jour
JEU = 0.005             # jeu entre le caisson de la porte et l'encadrement
EP_PORTE = 0.07         # épaisseur de la porte : peau à CAB_X + 0,012, panneau intérieur à CAB_X - 0,058
MUR = 0.08              # épaisseur des parois de la cabine (encadrement, intérieur)
TROU = (1.68, 2.64, 1.64, 3.04)         # trou de porte (z0, z1, y0, y1) : la peau moins RECOUVRE de chaque côté
CHARNIERE = (1.23, 1.62, 2.67)          # axe des charnières, porte gauche (droite : x opposé) : 2 cm hors de la
                                        # cabine, 1 cm devant la porte, au bas de la porte
OUVERTURE = 70.0        # porte ouverte (degrés)
Y_SOL, Y_PLAFOND = 1.64, 3.12           # plancher au seuil du trou ; plafond (toit 3,20 moins MUR)
# poids des îles d'uv de l'intérieur (%, convoi_commun.unwrap) : on ne le voit que porte ouverte, dans la pénombre
UVK = {"cavite": 45, "meuble": 60, "objet": 70}
# matières de l'intérieur (convoi.py les ajoute à convoi_commun.CATS avec --portes) : l'id d'une matière existante
# (traitement de la peinture, convoi_livrees.paint : 2 = tôle peinte, 6 = caoutchouc, 24, 25, 29, 30, 31 = objets
# sans rouille ni éclats ni boue), une teinte fixe dans les trois livrées ; olive sombre, toile, acier, rien de noir
CATS_INTERIEUR = {
    "int_cab": (2, (66, 70, 56), True),       # parois, plafond, panneaux de porte : olive sombre peint
    "int_sol": (6, (54, 53, 47), False),      # plancher : tôle couverte de caoutchouc gris sombre
    "planche": (2, (60, 62, 54), True),       # planche de bord, console : gris olive
    "siege":   (24, (98, 94, 70), True),      # sièges et banquette : toile olive claire
    "volant":  (6, (48, 47, 43), False),      # volant : caoutchouc
    "tapis":   (6, (74, 68, 52), False),      # tapis de sol : caoutchouc brun
    "radio":   (25, (78, 84, 62), True),      # radios : olive
    "casque":  (29, (86, 90, 62), True),      # casques : olive
    "carte":   (31, (160, 152, 120), True),   # carte pliée : papier passé
    "carte_v": (31, (106, 118, 80), True),    # ses bois (vert), sans texte
    "gourde":  (25, (68, 74, 54), True),      # gourde : olive
    "sac":     (30, (90, 86, 62), False),     # sac : toile
}
# rayon des arêtes de la passe « edge » (convoi_commun.EDGE_R) : petites pièces, arêtes fines
EDGE_INTERIEUR = {"siege": 0.012, "volant": 0.004, "tapis": 0.004, "radio": 0.008, "casque": 0.008,
                  "carte": 0.003, "carte_v": 0.003, "gourde": 0.006, "sac": 0.01}
BILAN = {}              # triangles du modèle du jeu, par bloc (rempli par build_body)

# ------------------------------------------------------------------ pièces qui se démontent (P3, 16/12/2026)
# Roue de secours et cheminée : leur modèle est celui d'une pièce du véhicule, dessiné seulement quand un objet y est
# installé (banc du 16/12/2026 : un modèle statique au shader vehiclewheel, sur une pièce qui n'est pas une roue, est
# dessiné à son offset et disparaît sans objet). Ces modèles lisent toujours la texture 0 (vehiclewheel.frag : la seule
# ligne « texture » du modèle) : rien qu'en couleurs fixes (pneu, jante, acier, noir), que convoi_livrees ne repeint pas.
#   - roue de secours (pièce KV_SpareTire) : le modèle de roue du tracteur (KV_ArmyTractorWheel, aucun FBX de plus),
#     posé en SECOURS, axe x comme les roues (rotate 0) ; la caisse garde le support C du designer (« support peint et
#     point clair », choix du joueur) : poteau, berceau et joues peints (« jambe » : la teinte « od » de la livrée,
#     arêtes fines), plateau de moyeu en acier nu et tête rouillée au centre (zone calme de la couche d'uv 1 : le point
#     clair ne prend pas la rouille du jeu). Plateau, tête et poteau sont dans le volume de la roue montée (cachés) ;
#     berceau et joues dépassent dessous, comme un vrai berceau. La roue n'est pas dans la cuisson : aucune ombre d'elle
#     ne reste peinte sur la caisse quand on la démonte.
#   - cheminée (pièce Muffler du jeu, déjà sur le tracteur) : l'écran noir ajouré et le tuyau de CHEMINEE[1] à
#     Y_EXHAUST (faces « piece » 1) cuits avec la caisse (mêmes uv de l'atlas), puis séparés (convoi.py) en un modèle
#     statique au shader vehiclewheel, KV_ArmyTractorMuffler.fbx, recentré sur CHEMINEE (l'offset de la pièce) ; leurs
#     îles sont recopiées de la livrée 0 dans les autres. La caisse garde un tronçon du tuyau (1,55 à CHEMINEE[1]), bouché
#     d'un disque sombre (« trou »). À la cuisson de l'occlusion, la cheminée est écartée (convoi.ecarter_portes) : son
#     ombre ne reste pas sur le dos de la cabine.
# P3 = False (convoi.py --pieces-fixes) : la caisse d'avant, roue debout et échappement entier dedans (plan B).
P3 = True
SECOURS = (-1.02, 0.92, 0.55)       # centre de la roue de secours (r06.jpg : flanc droit, sous l'arrière de la cabine)
CHEMINEE = (-1.06, 2.30, 0.40)      # axe de l'échappement au pied de la cheminée (haut du tronçon) : offset de Muffler
Y_ECRAN = (2.50, 3.40)              # écran noir ajouré (rayon 0,15)
# matières du support (convoi.py les ajoute à convoi_commun.CATS) : id 4 = acier (traitement du métal nu), teintes fixes
CATS_P3 = {
    "acier_nu": (4, (146, 143, 132), False),     # plateau de moyeu : acier nu, le point clair (designer, version C)
    "rouille":  (4, (128, 78, 50), False),       # tête du plateau : rouille
}
EDGE_P3 = {"acier_nu": 0.006, "rouille": 0.004}
BILAN_P3 = {}           # triangles du modèle du jeu (rempli par support_secours et cheminee)

# ------------------------------------------------------------------ capot qui s'ouvre (0.6.1, 17/12/2026)
# Choix du joueur (17/12/2026), version C « Papillon » des trois proposées : le capot est la pièce EngineDoor du jeu,
# deux volets qui se lèvent ensemble de OUVERTURE_CAPOT depuis une bande fixe de 2 x BANDE au milieu du dessus. Un
# volet = le demi-dessus, son chanfrein et son flanc jusqu'au dessus des ailes (Y_AILE), avec sa doublure à EP_CAPOT
# sous la peau ; ses pièces sont marquées « capot » (1 : volet gauche, +x ; 2 : volet droit), séparées de la caisse
# cuite par convoi.py (comme les portes) et exportées en un modèle à squelette, KV_ArmyTractorHood.fbx : deux os
# (HoodLeft, HoodRight) qu'une seule action, KV_Hood_closing, fait tourner chacun autour de sa charnière, de l'ouverture
# (image 0) au capot fermé (image IMAGES_CAPOT, pose de repos). Les charnières suivent l'arête de la bande, penchées
# comme le dessus du capot (10,7°). Restent sur la caisse : la bande et ses deux tiges de charnière, une bande de
# EP_CAPOT derrière la calandre, la calandre, les flancs bas (cachés par les ailes), la baie (tablier, plancher,
# doublures) et le moteur ; on ne voit la baie et le moteur que capot ouvert ou démonté.
# Les volets commencent à Z_VOLET, devant la face avant de la cabine (Z_COWL + 0,02) : en s'ouvrant, tout point d'un
# volet monte et avance (l'axe est penché vers l'avant), rien ne traverse la cabine.
# CAPOT = False (convoi.py --capot-fixe) : le nez d'avant, d'un bloc (plan B).
CAPOT = True
EP_CAPOT = 0.03                         # épaisseur des volets : la doublure est à 3 cm sous la peau
BANDE = 0.04                            # demi-largeur de la bande fixe du milieu (axes des deux charnières)
Y_AILE = FENDER_Y                       # bas des volets : le dessus des ailes
Z_VOLET = Z_COWL + 0.025                # arrière des volets : 5 mm devant la face avant de la cabine
OUVERTURE_CAPOT = 75.0                  # volets ouverts (degrés)
IMAGES_CAPOT = 48                       # 1,6 s à 30 i/s : ouverture vue 0,8 s (rate 2,0), fermeture 0,64 s (rate 2,5)
CAPOT_OFFSET = (0.0, Y_HOOD1, Z_COWL)   # offset de la pièce EngineDoor (origine du FBX) : la bande, au pied du pare-brise
# matières du capot (convoi.py les ajoute à convoi_commun.CATS) : l'id d'une matière existante (2 = tôle peinte, 4 =
# acier nu, 6 = caoutchouc, 25 = objet sans rouille ni boue) ; teintes de la livrée OTAN, celles de la doublure, des
# tranches, de la baie et du radiateur suivent la livrée (TEINTES_CAPOT, convoi.peinture)
CATS_CAPOT = {
    "capot_dessous": (2, (62, 70, 50), True),      # doublure des volets et de la bande : od de la livrée x 0,80
    "capot_tranche": (2, (82, 92, 66), True),      # tranches (épaisseur des volets, dos de la calandre) : la caisse
    "baie":          (2, (51, 57, 42), True),      # tablier, doublure des flancs bas : od2 x 0,85
    "radiateur":     (2, (51, 57, 42), True),      # cadre du radiateur : comme la baie
    "moteur":        (2, (86, 92, 78), True),      # bloc et rangées du V8 : vert moteur
    "culasse":       (2, (152, 146, 110), True),   # cache-culbuteurs : beige
    "capot_noir":    (6, (40, 39, 36), False),     # faisceau, ventilateur, filtre, durites, plancher, dos de calandre
    "capot_acier":   (4, (130, 128, 120), False),  # soufflante
    "capot_blanc":   (25, (204, 200, 184), True),  # vase d'expansion
    "charniere":     (4, (74, 73, 70), False),     # tiges des charnières, sur le dessus (visibles capot fermé)
}
# teintes qui suivent la livrée : (indice dans convoi_livrees.TEINTES[livrée] : 0 caisse, 1 od, 2 od2 ; facteur)
TEINTES_CAPOT = {"capot_dessous": (1, 0.80), "capot_tranche": (0, 1.0), "baie": (2, 0.85), "radiateur": (2, 0.85)}
# matières vues seulement capot ouvert : leur occlusion est cuite volets ouverts (convoi.recuire_capot), zone calme
# de la 2e couche d'uv et noir du masque (convoi_uv_degats.CATS_CALMES, avec les tiges)
CATS_CAPOT_DEDANS = tuple(k for k in CATS_CAPOT if k != "charniere")
EDGE_CAPOT = {"capot_dessous": 0.01, "capot_tranche": 0.004, "baie": 0.01, "radiateur": 0.008, "moteur": 0.008,
              "culasse": 0.006, "capot_noir": 0.006, "capot_acier": 0.006, "capot_blanc": 0.006, "charniere": 0.003}
# poids des îles d'uv (%) : doublure des volets (grands panneaux tournés vers qui regarde, capot ouvert), baie, moteur.
# Mesuré le 17/12/2026 (infos.json, densite_peinte_px_par_case) : sans capot 45,1 px par case ; 60/45/55 : 41,4 ;
# 45/30/35 : 42,9. Plus bas, presque rien de plus (30/20/25 : +0,9 % ; 1/1/1 : +4 % : les marges des îles du capot
# restent). Dedans, rien que des teintes unies et l'occlusion.
UVK_CAPOT = {"doublure": 45, "baie": 30, "moteur": 35}
BILAN_CAPOT = {}        # triangles du modèle du jeu, par bloc (rempli par capot)


def configure(v):
    global VARIANT
    if v not in VARIANTS:
        raise SystemExit("version M1070 inconnue : %s (A, B, C)" % v)
    VARIANT = v


def configure_portes(v):
    """P1 : portes qui s'ouvrent et intérieur de la version v (A, B, C), ou None (la caisse d'avant)."""
    global PORTES
    if v is not None and v not in INTERIEURS:
        raise SystemExit("intérieur inconnu : %s (A, B, C)" % v)
    PORTES = v


def charniere(sg):
    """Point de l'axe des charnières de la porte du côté sg (1 : gauche, -1 : droite), repère du script."""
    return (sg * CHARNIERE[0], CHARNIERE[1], CHARNIERE[2])


def charniere_capot(k):
    """Charnière du volet k du capot (1 : gauche, +x ; 2 : droit) : (point, axe unitaire, signe), repère du script.
    L'axe suit l'arête de la bande, du pied du pare-brise vers la calandre (penché comme le dessus) ; le volet s'ouvre
    en tournant de signe x l'angle autour de lui (règle de la main droite) : son bord extérieur monte."""
    sg = 1.0 if k == 1 else -1.0
    a = (0.0, Y_HOOD0 - Y_HOOD1, Z_GRILLE - Z_COWL)
    n = math.sqrt(sum(c * c for c in a))
    return (sg * BANDE, Y_HOOD1, Z_COWL), tuple(c / n for c in a), sg


def fermeture_capot(image):
    """Angle (degrés) des volets à l'image image de l'action KV_Hood_closing : OUVERTURE_CAPOT à l'image 0, 0 (fermé,
    pose de repos) à IMAGES_CAPOT ; adoucie aux deux bouts (cosinus, comme les portes). Courbe symétrique : jouée à
    l'envers (anim Open), c'est l'ouverture."""
    v = image / float(IMAGES_CAPOT)
    return OUVERTURE_CAPOT * (1.0 - 0.5 * (1.0 - math.cos(math.pi * v)))


def tourner_capot(p, k, angle):
    """Le point p (repère du script) du volet k tourné de angle degrés (le sens d'ouverture) autour de sa charnière."""
    h, a, sg = charniere_capot(k)
    t = math.radians(angle * sg)
    c, s = math.cos(t), math.sin(t)
    v = [p[i] - h[i] for i in range(3)]
    d = sum(a[i] * v[i] for i in range(3))
    x = (a[1] * v[2] - a[2] * v[1], a[2] * v[0] - a[0] * v[2], a[0] * v[1] - a[1] * v[0])
    return tuple(h[i] + v[i] * c + x[i] * s + a[i] * d * (1.0 - c) for i in range(3))


def E(k=1.0):
    """Facteur d'accent de la version C (k : force de l'accent pour cette pièce)."""
    return 1.0 + (0.30 * k if VARIANT == "C" else 0.0)


def mirror_x(pts):
    return [(-x, y, z) for x, y, z in pts]


# ------------------------------------------------------------------ roues
def wheel_tire(g, xc, outer, n_lo=22, M=None, w=TW):
    """Un pneu du M1070 : petite jante (RIM_K) à la teinte neutre des trois livrées (les modèles de roue lisent la
    texture 0). 19/12/2026 : convoi.py --roues=A|B|C, les roues refaites (convoi_roues.py)."""
    import convoi_roues as CR
    if CR.ROUES:
        CR.tire(g, xc, w, R, outer=outer, n_lo=n_lo, M=M, kind="tracteur")
        return
    from convoi_tracteur import tire
    tire(g, xc, w, R, outer=outer, n_lo=n_lo, M=M, rim_k=RIM_K, rim_mat="jante", hub_mat="jante")


def build_wheel(g):
    """Roue simple (tous les essieux du M1070 en ont) : pneu large, jante des deux côtés."""
    wheel_tire(g, 0.0, (1, -1))


def build_axle(g, y=0.0, z=0.0):
    """Un essieu entier : un pneu de chaque côté (x = +-TRACK), tube et nez de pont. Centré sur (0, y, z) : (0, 0, 0)
    pour le modèle de la pièce, (0, R, z) pour l'essieu fixe dessiné dans la caisse. Tube et pont : matières neutres,
    comme les jantes (même aspect dans les trois livrées que les essieux qui tournent)."""
    def M(p):
        return (p[0], p[1] + y, p[2] + z)
    for s in (1, -1):
        wheel_tire(g, s * TRACK, (s,), M=M)
    inner = TRACK - TW / 2 - 0.02
    g.cyl((-inner, y, z), (inner, y, z), 0.085, "acier2", n=16 if g.hi else 6, caps=(False, False))
    g.cyl((-0.20, y, z), (0.20, y, z), 0.21, "jante", n=24 if g.hi else 8)
    if g.hi:
        g.cyl((-0.20, y, z), (-0.20, y, z + 0.26), 0.07, "jante", n=12)    # entrée de pont


# ------------------------------------------------------------------ caisse
def chassis(g):
    """Longerons, du dos du pare-chocs (Z_FRONT - 0,20) à 4 cm de l'arrière, et traverses."""
    zf, zr = Z_FRONT - 0.20, Z_REAR + 0.04
    for sx in (1, -1):
        g.box((sx * 0.48, 1.12, (zf + zr) / 2), (0.07, 0.13, (zf - zr) / 2), "od2", skip=("-y",))
    for z in (Z_REAR + 0.06, -1.50, 0.55, 2.30):
        g.box((0, 1.10, z), (0.48, 0.07, 0.05), "od2", skip=("-y",))


def bumper(g):
    """Pare-chocs massif à manilles ; 14/12/2026 (T8) : plaque OVERSIZE LOAD jaune de 1,20 x 0,30 au milieu (r11.jpg,
    r06.jpg) : une tache de couleur lisible de loin, la même matière que la plaque de la remorque."""
    e = E(0.8)
    d = 0.10 * e
    g.box((0, 0.715, Z_FRONT - d), (1.22, 0.235, d), "od2", bevel=0.03)
    g.box((0, 0.52, Z_FRONT - 2 * d - 0.10), (1.05, 0.05, 0.10), "od2", skip=("-y",))    # tôle de protection
    g.box((0, 0.715, Z_FRONT + 0.006), (0.60, 0.15, 0.006), "jaune", bevel=0.004)         # plaque OVERSIZE LOAD
    if g.hi:
        for sx in (0.70, -0.70):                                                         # chapes et manilles
            g.box((sx, 0.86, Z_FRONT + 0.02), (0.08, 0.07, 0.025), "od2", bevel=0.01)
            g.cyl((sx - 0.06, 0.86, Z_FRONT + 0.055), (sx + 0.06, 0.86, Z_FRONT + 0.055), 0.022, "acier", n=10)
            g.cyl((sx, 0.80, Z_FRONT + 0.06), (sx, 0.92, Z_FRONT + 0.06), 0.03, "acier", n=10)


# ------------------------------------------------------------------ capot en deux volets (0.6.1, CAPOT)
def _dl(z):
    """Demi-largeur du capot à z (NOSE_XR au pied du pare-brise, NOSE_X à la calandre)."""
    return NOSE_XR + (NOSE_X - NOSE_XR) * (z - Z_COWL) / (Z_GRILLE - Z_COWL)


def _dessus(z):
    """Hauteur du dessus du capot à z (Y_HOOD1 au pied du pare-brise, Y_HOOD0 à la calandre)."""
    return Y_HOOD1 + (Y_HOOD0 - Y_HOOD1) * (z - Z_COWL) / (Z_GRILLE - Z_COWL)


def coque(z, cle):
    """Polyligne (x, y) d'un morceau du profil du capot à z, du côté gauche (+x) vers le droit par le dessus (la baie
    est à gauche du sens de parcours). cle : tout, pap_g / pap_d (volets : flanc au-dessus des ailes, chanfrein,
    demi-dessus), bas_g / bas_d (flancs bas), bande."""
    X, yt, ch, y0 = _dl(z), _dessus(z), HOOD_CH, Y_NOSE0
    return {"tout": [(X, y0), (X, yt - ch), (X - ch, yt), (-X + ch, yt), (-X, yt - ch), (-X, y0)],
            "pap_g": [(X, Y_AILE), (X, yt - ch), (X - ch, yt), (BANDE, yt)],
            "pap_d": [(-BANDE, yt), (-X + ch, yt), (-X, yt - ch), (-X, Y_AILE)],
            "bas_g": [(X, y0), (X, Y_AILE)], "bas_d": [(-X, Y_AILE), (-X, y0)],
            "bande": [(BANDE, yt), (-BANDE, yt)]}[cle]


def _n_int(a, b):
    """Normale (x, y) tournée vers la baie du segment a -> b (le sens de parcours tourné de +90°)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    return (-dy / n, dx / n)


def decaler(pts, e):
    """La polyligne pts décalée de e vers la baie (onglets aux coins, bouts décalés perpendiculairement)."""
    out = []
    for i, p in enumerate(pts):
        if i == 0 or i == len(pts) - 1:
            n = _n_int(pts[0], pts[1]) if i == 0 else _n_int(pts[-2], pts[-1])
            out.append((p[0] + n[0] * e, p[1] + n[1] * e))
        else:
            a, b = _n_int(pts[i - 1], p), _n_int(p, pts[i + 1])
            k = e / (1.0 + a[0] * b[0] + a[1] * b[1])
            out.append((p[0] + (a[0] + b[0]) * k, p[1] + (a[1] + b[1]) * k))
    return out


def peau(g, cle, z0, z1, mat="camo", zones=None, bevel=0.025):
    """La peau d'un morceau du profil, de z0 à z1 : une face par segment, tournée vers le dehors. Rend la pièce."""
    P = g.part(bevel)
    o0, o1 = coque(z0, cle), coque(z1, cle)
    for k in range(len(o0) - 1):
        n = _n_int(o0[k], o0[k + 1])
        g.face(P, [(o0[k][0], o0[k][1], z0), (o0[k + 1][0], o0[k + 1][1], z0), (o1[k + 1][0], o1[k + 1][1], z1),
                   (o1[k][0], o1[k][1], z1)], (-n[0], -n[1], 0.0), mat, (zones or {}).get(k))
    return P


def doublure(g, cle, z0, z1, e=EP_CAPOT, bouts=(True, True), fins=(True, True), mat="capot_dessous",
             mat_t="capot_tranche"):
    """Doublure d'un morceau du profil, de z0 (arrière) à z1 (avant) : faces tournées vers la baie, à e sous la peau ;
    bouts : tranches en z0 et en z1 ; fins : tranches aux deux bouts de la polyligne, le long de z. Rend la pièce."""
    P = g.part()
    o0, o1 = coque(z0, cle), coque(z1, cle)
    i0, i1 = decaler(o0, e), decaler(o1, e)
    for k in range(len(o0) - 1):
        n = _n_int(o0[k], o0[k + 1])
        g.face(P, [(i0[k][0], i0[k][1], z0), (i0[k + 1][0], i0[k + 1][1], z0), (i1[k + 1][0], i1[k + 1][1], z1),
                   (i1[k][0], i1[k][1], z1)], (n[0], n[1], 0.0), mat)
        for z, o, i, s, on in ((z0, o0, i0, -1.0, bouts[0]), (z1, o1, i1, 1.0, bouts[1])):
            if on:
                g.face(P, [(o[k][0], o[k][1], z), (o[k + 1][0], o[k + 1][1], z), (i[k + 1][0], i[k + 1][1], z),
                           (i[k][0], i[k][1], z)], (0.0, 0.0, s), mat_t)
    for k, j, on in ((0, 1, fins[0]), (len(o0) - 1, len(o0) - 2, fins[1])):
        if on:
            d = (o0[k][0] - o0[j][0], o0[k][1] - o0[j][1])          # vers le dehors, au bout de la polyligne
            g.face(P, [(o0[k][0], o0[k][1], z0), (o1[k][0], o1[k][1], z1), (i1[k][0], i1[k][1], z1),
                       (i0[k][0], i0[k][1], z0)], (d[0], d[1], 0.0), mat_t)
    return P


def fond(g, z, e, sens, mat, cle="tout"):
    """Polygone fermé du profil décalé de e, à z, tourné vers sens (+1 : l'avant ; -1 : l'arrière)."""
    P = g.part()
    g.face(P, [(x, y, z) for x, y in decaler(coque(z, cle), e)], (0.0, 0.0, sens), mat)
    return P


def moteur(g):
    """Le moteur sous le capot, peu de triangles : le V8 diesel deux temps du M1070A0 (8V-92TA) : bloc, deux rangées
    de cylindres en V et leurs cache-culbuteurs, soufflante au milieu, filtre à air noir, tuyau d'admission, ventilateur,
    radiateur à l'avant (faisceau noir), vase d'expansion clair, durite. Tout tient dans la baie (x ± 0,69 ; y 0,96 à
    2,28 sous le dessus avant ; z 2,90 à 4,07) et ne touche aucun volet pendant sa course."""
    g.box((0.0, 1.30, 3.20), (0.26, 0.30, 0.30), "moteur", skip=("-y",))                    # bloc
    for sg in (1.0, -1.0):                                                                   # rangées en V
        c = (sg * 0.29, 1.70, 3.20)
        a = math.radians(-30.0 * sg)

        def M(p, c=c, a=a):
            dx, dy = p[0] - c[0], p[1] - c[1]
            return (c[0] + dx * math.cos(a) - dy * math.sin(a), c[1] + dx * math.sin(a) + dy * math.cos(a), p[2])
        g.box(c, (0.12, 0.16, 0.28), "moteur", M=M, skip=("-y",))
        g.box((c[0], c[1] + 0.195, c[2]), (0.095, 0.035, 0.26), "culasse", M=M, skip=("-y",))
    g.box((0.0, 1.80, 3.18), (0.10, 0.09, 0.24), "capot_acier", skip=("-y",))                # soufflante
    g.cyl((-0.47, 1.62, 3.64), (-0.47, 2.10, 3.64), 0.13, "capot_noir", n=8, caps=(False, True))   # filtre à air
    g.cyl((-0.47, 2.06, 3.60), (-0.06, 1.88, 3.30), 0.06, "capot_noir", n=6, caps=(False, False))  # admission
    g.cyl((0.0, 1.55, 3.79), (0.0, 1.55, 3.82), 0.40, "capot_noir", n=8, caps=(True, True))       # ventilateur
    g.box((0.0, 1.57, 3.925), (0.58, 0.55, 0.065), "radiateur", mats={"+z": "capot_noir"})     # radiateur
    g.box((0.50, 1.99, 3.66), (0.08, 0.10, 0.06), "capot_blanc", skip=("-y",))                # vase d'expansion
    g.cyl((0.22, 2.06, 3.86), (0.18, 1.86, 3.47), 0.035, "capot_noir", n=6, caps=(False, False))   # durite


def capot(g):
    """CAPOT : le nez en morceaux. Volets (marqués « capot » 1 et 2) : peau de Z_VOLET à Z_GRILLE - EP_CAPOT (dessus
    en zone « hood » du masque, comme le dessus d'avant ; chanfrein et flanc classés par convoi_uv_degats) et doublure
    avec ses tranches. Sur la caisse : la bande (de Z_COWL, sous la cabine, à la calandre) et ses tiges de charnière,
    la bande de EP_CAPOT derrière la calandre, les flancs bas, la baie et le moteur. La calandre est faite par nose."""
    zr, zf, e = Z_COWL, Z_GRILLE, EP_CAPOT
    n0, t0 = len(g.parts), g.tris()
    for k, cle, top in ((1, "pap_g", 2), (2, "pap_d", 0)):
        n1 = len(g.parts)
        peau(g, cle, Z_VOLET, zf - e, zones={top: "hood"})
        doublure(g, cle, Z_VOLET, zf - e)
        for P in g.parts[n1:]:
            P["capot"] = k
        _uvk(g, n1 + 1, UVK_CAPOT["doublure"])
    t1 = g.tris()
    # peau fixe : bande du milieu, bande de EP_CAPOT derrière la calandre (dessus en « hood », comme avant), flancs bas
    peau(g, "bande", zr, zf, zones={0: "hood"})
    peau(g, "pap_g", zf - e, zf, zones={2: "hood"})
    peau(g, "pap_d", zf - e, zf, zones={0: "hood"})
    peau(g, "bas_g", zr, zf)
    peau(g, "bas_d", zr, zf)
    for sx in (BANDE, -BANDE):                       # tiges des charnières, sur l'arête de la bande
        g.cyl((sx, _dessus(zr + 0.02) + 0.004, zr + 0.02), (sx, _dessus(zf - e) + 0.004, zf - e), 0.012, "charniere",
              n=6, caps=(False, False), strip=True)    # une seule île d'uv par tige (convoi_commun.unwrap)
    t2 = g.tris()
    # baie : tablier devant la face avant de la cabine, plancher, doublures de la bande et des flancs bas, dos de la
    # calandre (une tranche tout autour, tournée vers la baie, et le fond)
    n2 = len(g.parts)
    fond(g, Z_VOLET + 0.003, e + 0.004, 1.0, "baie")
    P = g.part()
    xr, xf, y = _dl(Z_VOLET) - e, _dl(zf - e) - e, Y_NOSE0 + 0.005
    g.face(P, [(xr, y, Z_VOLET), (-xr, y, Z_VOLET), (-xf, y, zf - e), (xf, y, zf - e)], (0, 1, 0), "capot_noir")
    doublure(g, "bas_g", Z_VOLET, zf - e, bouts=(False, False), fins=(False, True), mat="baie")
    doublure(g, "bas_d", Z_VOLET, zf - e, bouts=(False, False), fins=(True, False), mat="baie")
    doublure(g, "bande", Z_VOLET, zf - e, bouts=(True, False), fins=(True, True))
    P = g.part()
    o, i = coque(zf - e, "tout"), decaler(coque(zf - e, "tout"), e)
    for k in range(len(o) - 1):
        g.face(P, [(o[k][0], o[k][1], zf - e), (o[k + 1][0], o[k + 1][1], zf - e), (i[k + 1][0], i[k + 1][1], zf - e),
                   (i[k][0], i[k][1], zf - e)], (0, 0, -1), "capot_tranche")
    fond(g, zf - e, e, -1.0, "capot_noir")
    _uvk(g, n2, UVK_CAPOT["baie"])
    t3 = g.tris()
    n3 = len(g.parts)
    moteur(g)
    _uvk(g, n3, UVK_CAPOT["moteur"])
    if not g.hi:
        BILAN_CAPOT.clear()
        BILAN_CAPOT.update({"volets": t1 - t0, "peau_fixe": t2 - t1, "baie": t3 - t2, "moteur": g.tris() - t3,
                            "volet_1": sum(len(f[0]) - 2 for P in g.parts[n0:] if P.get("capot") == 1
                                           for f in P["faces"]),
                            "volet_2": sum(len(f[0]) - 2 for P in g.parts[n0:] if P.get("capot") == 2
                                           for f in P["faces"])})


def nose(g):
    """Le nez (T1) : capot étroit en caisson (1,44 de large, arêtes chanfreinées de 0,08), dessus en pente de 2,31 à
    2,54 (planche Oshkosh) ; la face avant est presque toute prise par la calandre (r08.jpg, r09.jpg). 0.6.1 (CAPOT) :
    le caisson en morceaux, deux volets qui s'ouvrent (capot) ; la calandre ne change pas."""
    import convoi_tracteur_variantes as VA
    yt, yr, ch = Y_HOOD0, Y_HOOD1, HOOD_CH
    front = [(-NOSE_X, Y_NOSE0), (NOSE_X, Y_NOSE0), (NOSE_X, yt - ch), (NOSE_X - ch, yt),
             (-NOSE_X + ch, yt), (-NOSE_X, yt - ch)]
    xr = NOSE_XR
    rear = [(-xr, Y_NOSE0), (xr, Y_NOSE0), (xr, yr - ch), (xr - ch, yr), (-xr + ch, yr), (-xr, yr - ch)]
    if CAPOT:
        capot(g)
    else:
        VA.loft_z(g, front, rear, Z_GRILLE, Z_COWL, "camo", skip_edges=(0,), zones={3: "hood"})
    # calandre : cadre en relief, creux, fond noir
    gx, gy0, gy1 = GRILLE
    depth = 0.05 * E(1.6)
    if not g.hi:
        # modèle du jeu : face plate ; les fentes y sont peintes par la cuisson (un creux plus profond que la portée
        # des rayons de cuisson, 0,035, sortait tout noir). 19/12/2026 (convoi.py --equipement) : creux de 0,03 et
        # montants en relief (convoi_equipement.calandre_jeu)
        import convoi_equipement as EQ
        if EQ.EQUIPEMENT:
            EQ.calandre_jeu(g, front)
        else:
            g.quad([(x, y, Z_GRILLE) for x, y in front], (0, 0, 1), "camo")
        return
    VA.recess(g, front, (-gx, gx, gy0, gy1), Z_GRILLE, depth, "camo", "noir")
    cols = 4 if VARIANT == "C" else 5
    rows = 9 if VARIANT == "C" else 13
    post = 0.045
    cw = (2 * gx - (cols + 1) * post) / cols
    zf = Z_GRILLE - 0.004
    for k in range(cols + 1):                                   # montants
        x = -gx + post / 2 + k * (cw + post)
        g.box((x, (gy0 + gy1) / 2, zf - depth / 2), (post / 2, (gy1 - gy0) / 2, depth / 2), "camo", bevel=0.004)
    pitch = (gy1 - gy0) / rows
    for k in range(rows + 1):                                   # lames entre les fentes
        y = gy0 + k * pitch
        g.box((0, y, zf - depth / 2), (gx, pitch * 0.24, depth / 2), "camo", bevel=0.004)
    g.box((0, gy1 + 0.035, Z_GRILLE + 0.006), (gx + 0.03, 0.012, 0.006), "camo", bevel=0.003)   # rebord


def fenders(g):
    """Ailes avant (T1) : pleines, en tablette (dessus à 1,50) de part et d'autre du capot étroit, de l'avant (3,85) au
    pied de la porte (2,25) ; arche trapézoïdale autour de la roue, centrée sur l'essieu (0,66 de part et d'autre,
    1,38 en haut : 14 cm au-dessus du pneu). Boîtiers de phares carrés devant les ailes, phare rond, clignotant
    orange au-dessus ; garde-boue derrière la roue, marchepied sous la porte (devant le réservoir)."""
    import convoi_tracteur_variantes as VA
    za, zb = Z_AXLES[0] - 0.66, Z_AXLES[0] + 0.66
    prof = [(Z_FENDER, 1.10), (Z_FENDER, FENDER_Y), (2.25, FENDER_Y), (2.25, 1.12), (za, 1.38), (zb, 1.38)]
    for sg in (1, -1):
        x0, x1 = sg * (NOSE_X + 0.01), sg * HALF
        g.prism_x(prof, min(x0, x1), max(x0, x1), "camo", mats={3: "od2", 4: "od2", 5: "od2"})
        # boîtier de phare : 0,30 x 0,44, devant l'aile ; phare r 0,095 ; clignotant au-dessus
        pod = (0.15 * E(0.8), 0.22, 0.085)
        pc = (sg * 0.98, 1.28, Z_FENDER + pod[2])
        g.box(pc, pod, "od2", bevel=0.012)
        zf = pc[2] + pod[2]
        VA.headlight(g, sg, (pc[0], 1.17, zf), r=0.095 * E(0.9))
        g.box((pc[0], 1.40, zf + 0.004), (0.07 * E(0.6), 0.05 * E(0.6), 0.006), "ambre", bevel=0.004)
        # garde-boue derrière la roue (sous la cabine), marchepied sous la porte, devant le réservoir
        xc, hx = sg * (NOSE_X + HALF) / 2, (HALF - NOSE_X) / 2
        g.box((xc, 1.12, 2.44), (hx, 0.26, 0.012), "od2")
        for yy in (0.70, 1.04):
            g.box((sg * 1.10, yy, 2.30), (0.15, 0.015, 0.10), "tole", skip=("-y",))
        g.box((sg * 1.24, 0.86, 2.30), (0.012, 0.22, 0.10), "od2")


def cab(g):
    """Cabine longue (2 + 4 places) : toit à 3,20 (T2), pare-brise en deux vitres du capot (2,54) au toit, visière qui
    déborde de 0,20, dessous noir et 5 feux ambre sur son bord ; porte haute et étroite (T3), sa vitre plus large que
    haute, sa petite vitre basse, vitre d'équipage étroite derrière ; rétroviseurs sur bras ; gyrophare."""
    import convoi_tracteur_variantes as VA
    prof = [(-CAB_X, Y_CAB0), (CAB_X, Y_CAB0), (CAB_X, Y_ROOF - 0.06), (CAB_X - 0.05, Y_ROOF),
            (-CAB_X + 0.05, Y_ROOF), (-CAB_X, Y_ROOF - 0.06)]
    if PORTES:
        # P1 : les deux flancs (arêtes 1 et 5 du profil) sont refaits autour du trou de porte (flanc_troue)
        P = g.prism_z(prof, Z_CAB0, Z_CAB1, "camo", caps=(True, False), skip_edges=(1, 5))
        for sg in (1, -1):
            flanc_troue(g, P, sg)
    else:
        g.prism_z(prof, Z_CAB0, Z_CAB1, "camo", caps=(True, False))
    # coin avant : du capot au haut du pare-brise (pare-brise penché de 14°)
    ws0, ws1 = (Z_COWL + 0.02, Y_HOOD1), (Z_CAB1, Y_ROOF)
    wedge = [(Z_CAB1, Y_CAB0), (ws0[0], Y_CAB0), ws0, ws1]
    if PORTES:
        # P1 : sans sa face arrière (z 2,74), qui couperait l'intérieur en deux
        g.prism_x(wedge, -CAB_X, CAB_X, "camo", skip_edges=(3,))
    else:
        g.prism_x(wedge, -CAB_X, CAB_X, "camo")

    def ws_z(y):
        return ws0[0] + (ws1[0] - ws0[0]) * (y - ws0[1]) / (ws1[1] - ws0[1])
    n = (0.0, ws1[0] - ws0[0], -(ws1[1] - ws0[1]))
    out = C.norm((0.0, -n[1], -n[2])) if n[2] < 0 else C.norm(n)
    out = (0.0, abs(out[1]), abs(out[2]))
    ya, yb = Y_HOOD1 + 0.06, Y_ROOF - 0.10                       # vitres : de 2,60 à 3,10
    for sg in (1, -1):
        xa, xb = sg * 0.04, sg * 1.15
        VA.glass_quad(g, [(xa, ya, ws_z(ya)), (xb, ya, ws_z(ya)), (xb, yb, ws_z(yb)), (xa, yb, ws_z(yb))], out,
                      zone="windshield")
        if g.hi:                                                     # essuie-glace
            g.box((sg * 0.55, ya + 0.04, ws_z(ya + 0.04) + 0.02), (0.30, 0.008, 0.008), "noir", bevel=0.002)
    g.box((0, (ya + yb) / 2, ws_z((ya + yb) / 2) + 0.01), (0.03, (yb - ya) / 2 + 0.03, 0.012), "od2", bevel=0.004)
    # visière : prisme de 0,35 derrière le haut du pare-brise à VISOR devant ; bord avant de 3,14 à 3,28, dessous noir
    vz0, vz1 = Z_CAB1 - 0.35, Z_CAB1 + VISOR * E(0.5)
    vis = [(vz0, Y_ROOF - 0.01), (vz1, Y_ROOF - 0.06), (vz1, Y_VISOR), (vz0, Y_VISOR)]
    g.prism_x(vis, -CAB_X - 0.03, CAB_X + 0.03, "camo", mats={0: "noir"}, bevel=0.012)
    for k in range(5):                                               # feux de gabarit sur le bord avant
        x = -0.88 + k * 0.44
        g.box((x, Y_VISOR - 0.04, vz1 + 0.006), (0.05 * E(0.8), 0.022 * E(0.8), 0.008), "ambre", bevel=0.003)
    g.cyl((0.92, Y_ROOF, 1.20), (0.92, Y_ROOF + 0.06, 1.20), 0.09, "od2", n=16 if g.hi else 8)
    # gyrophare : 0.6.1, zone LightBar L du masque (convoi_commun.ZONES bar_L) : le jeu l'allume en orange
    g.cyl((0.92, Y_ROOF + 0.06, 1.20), (0.92, Y_ROOF + 0.20, 1.20), 0.07, "ambre", n=16 if g.hi else 8, zone="bar_L")
    # portes avant (porte z 1,66 à 2,66, y 1,62 à 3,06 ; vitre z 1,74 à 2,58, y 2,52 à 3,00), vitre basse de la porte
    # (côté trottoir sur le vrai camion ; des deux côtés ici, un seul modèle), vitre d'équipage, poignées
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        if PORTES:
            porte(g, sg)                    # P1 : la porte (et sa vitre basse), marquée pour être séparée
            gouttiere(g, sg)
        else:
            VA.door(g, sg, CAB_X, 1.66, 2.66, 1.62, 3.06, (1.74, 2.58, 2.52, 3.00), 1.80, 2.62)
        if g.hi:
            VA.door_seams(g, sg, CAB_X, 1.66, 2.66, 1.62, 3.06)
        if not PORTES:
            xw = sg * (CAB_X + 0.0125)
            VA.glass_quad(g, [(xw, 1.84, 2.40), (xw, 1.84, 2.58), (xw, 2.30, 2.58), (xw, 2.30, 2.40)], (sg, 0, 0),
                          zone="win_" + side)
        xw = sg * (CAB_X + 0.004)
        VA.glass_quad(g, [(xw, 2.52, 1.14), (xw, 2.52, 1.33), (xw, 3.00, 1.33), (xw, 3.00, 1.14)], (sg, 0, 0))
        g.box((sg * (CAB_X + 0.03), 2.30, 1.56), (0.015, 0.36, 0.015), "acier2", bevel=0.004)   # poignée de montée
    # rétroviseurs sur bras
    for sg in (1, -1):
        for ya_, yb_ in ((2.62, 2.74), (3.10, 3.00)):
            g.cyl((sg * CAB_X, ya_, 2.60), (sg * 1.54, yb_, 2.66), 0.016, "acier2", n=6)
        g.box((sg * 1.56, 2.87, 2.66), (0.03, 0.24, 0.12), "od2", bevel=0.01)
        if g.hi:
            g.box((sg * 1.56, 2.87, 2.535), (0.024, 0.22, 0.006), "vitre", bevel=0.002)


# ------------------------------------------------------------------ P1 : portes qui s'ouvrent, intérieur
def _ws_z(y):
    """z de la face extérieure du pare-brise à la hauteur y (du capot, 2,54, au toit, 3,20)."""
    z0, y0, z1, y1 = Z_COWL + 0.02, Y_HOOD1, Z_CAB1, Y_ROOF
    return z0 + (z1 - z0) * (y - y0) / (y1 - y0)


def _uvk(g, n0, k):
    """Poids d'uv k (%) des pièces créées depuis la pièce n0 (sauf celles qui en ont déjà un)."""
    for P in g.parts[n0:]:
        P.setdefault("uvk", k)


def flanc_troue(g, P, sg):
    """Flanc de la cabine (x = sg CAB_X) autour du trou de porte : quatre faces de la pièce P de la cabine, à la place
    du flanc plein (devant, derrière, dessous et dessus du trou)."""
    t0, t1, u0, u1 = TROU
    x, y0, y1 = sg * CAB_X, Y_CAB0, Y_ROOF - 0.06
    for q in ([(x, y0, Z_CAB0), (x, y1, Z_CAB0), (x, y1, t0), (x, y0, t0)],
              [(x, y0, t1), (x, y1, t1), (x, y1, Z_CAB1), (x, y0, Z_CAB1)],
              [(x, y0, t0), (x, u0, t0), (x, u0, t1), (x, y0, t1)],
              [(x, u1, t0), (x, y1, t0), (x, y1, t1), (x, u1, t1)]):
        g.face(P, q, (sg, 0, 0), "camo")


def gouttiere(g, sg):
    """Gouttière au-dessus de la porte : sur la cabine (la même que dans VA.door), elle ne bouge pas avec la porte."""
    z0, z1, y0, y1 = PORTE
    g.box((sg * (CAB_X + 0.01), y1 + 0.03, (z0 + z1) / 2), (0.01, 0.008, (z1 - z0) / 2 + 0.04), "od2", bevel=0.003)


def porte(g, sg):
    """Porte avant qui s'ouvre (côté sg : 1 gauche, -1 droite). Dehors, la porte d'avant (VA.door et la vitre basse) :
    peau de 12 mm en relief sur la cabine, zone du masque door_L / door_R, vitre et vitre basse (win_L / win_R) avec
    leurs joints, poignée, deux charnières. En plus : le dessous de la peau en rebord de RECOUVRE autour du caisson
    (porte fermée, il couvre l'encadrement : ni trou ni jour), le caisson (EP_PORTE d'épaisseur en tout) qui entre
    dans le trou avec JEU de jeu, le panneau intérieur peint comme la cabine, les vitres vues du dedans, une poignée
    intérieure et un accoudoir. Toutes ses pièces sont marquées « porte » (1, 2) : convoi.py les sépare de la caisse
    après la cuisson."""
    import convoi_tracteur_variantes as VA
    n0, t0 = len(g.parts), g.tris()
    side = "L" if sg > 0 else "R"
    zd, zw = "door_" + side, "win_" + side
    z0, z1, y0, y1 = PORTE
    xo, xm, xi = CAB_X + 0.012, CAB_X, CAB_X + 0.012 - EP_PORTE
    c0, c1, d0, d1 = TROU[0] + JEU, TROU[1] - JEU, TROU[2] + JEU, TROU[3] - JEU     # caisson : z0, z1, y0, y1
    P = g.part(0.005)

    def F(pts, out, mat="camo"):
        g.face(P, [(sg * x, y, z) for x, y, z in pts], (sg * out[0], out[1], out[2]), mat, zd)
    # peau : dehors et ses quatre chants de 12 mm (la boîte de VA.door)
    F([(xo, y0, z0), (xo, y1, z0), (xo, y1, z1), (xo, y0, z1)], (1, 0, 0))
    F([(xm, y0, z0), (xo, y0, z0), (xo, y0, z1), (xm, y0, z1)], (0, -1, 0))
    F([(xm, y1, z0), (xo, y1, z0), (xo, y1, z1), (xm, y1, z1)], (0, 1, 0))
    F([(xm, y0, z0), (xo, y0, z0), (xo, y1, z0), (xm, y1, z0)], (0, 0, -1))
    F([(xm, y0, z1), (xo, y0, z1), (xo, y1, z1), (xm, y1, z1)], (0, 0, 1))
    # dessous de la peau : le rebord autour du caisson
    for q in ([(xm, y0, z0), (xm, y0, z1), (xm, d0, c1), (xm, d0, c0)],
              [(xm, y1, z0), (xm, y1, z1), (xm, d1, c1), (xm, d1, c0)],
              [(xm, y0, z0), (xm, y1, z0), (xm, d1, c0), (xm, d0, c0)],
              [(xm, y0, z1), (xm, y1, z1), (xm, d1, c1), (xm, d0, c1)]):
        F(q, (-1, 0, 0))
    # caisson : quatre chants dans l'encadrement, panneau intérieur
    F([(xi, d0, c0), (xm, d0, c0), (xm, d0, c1), (xi, d0, c1)], (0, -1, 0))
    F([(xi, d1, c0), (xm, d1, c0), (xm, d1, c1), (xi, d1, c1)], (0, 1, 0))
    F([(xi, d0, c0), (xm, d0, c0), (xm, d1, c0), (xi, d1, c0)], (0, 0, -1))
    F([(xi, d0, c1), (xm, d0, c1), (xm, d1, c1), (xi, d1, c1)], (0, 0, 1))
    F([(xi, d0, c0), (xi, d1, c0), (xi, d1, c1), (xi, d0, c1)], (-1, 0, 0), "int_cab")
    # dehors : vitre et vitre basse avec leurs joints, poignée, charnières (comme avant)
    wz0, wz1, wy0, wy1 = PORTE_VITRE
    bz0, bz1, by0, by1 = PORTE_BASSE
    xw = sg * (CAB_X + 0.0125)
    VA.glass_quad(g, [(xw, wy0, wz0), (xw, wy0, wz1), (xw, wy1, wz1), (xw, wy1, wz0)], (sg, 0, 0), zone=zw,
                  frame=0.026)
    VA.glass_quad(g, [(xw, by0, bz0), (xw, by0, bz1), (xw, by1, bz1), (xw, by1, bz0)], (sg, 0, 0), zone=zw)
    g.box((sg * (CAB_X + 0.017), y0 + (y1 - y0) * 0.42, POIGNEE_Z), (0.006, 0.014, 0.05), "acier2", bevel=0.003,
          zones={k: zd for k in ("+x", "+y", "+z", "-z")})
    for yy in (y0 + 0.18, y1 - 0.20):
        g.box((sg * (CAB_X + 0.016), yy, CHARNIERES_Z), (0.008, 0.035, 0.025), "od2", bevel=0.003)
    # dedans : les vitres vues de la cabine, poignée, accoudoir
    xg = sg * (xi - 0.003)
    for a0, a1, b0, b1 in (PORTE_VITRE, PORTE_BASSE):
        g.quad([(xg, b0, a0), (xg, b0, a1), (xg, b1, a1), (xg, b1, a0)], (-sg, 0, 0), "vitre", zone=zw)
    dedans = ("+x",) if sg > 0 else ("-x",)            # la face collée au panneau
    g.box((sg * (xi - 0.012), 2.30, 1.86), (0.012, 0.016, 0.06), "acier2", bevel=0.003, skip=dedans)
    g.box((sg * (xi - 0.03), 2.22, 2.10), (0.03, 0.025, 0.22), "int_cab", bevel=0.008, skip=dedans)
    for Q in g.parts[n0:]:
        Q["porte"] = 1 if sg > 0 else 2
    if not g.hi:
        BILAN["porte_" + side] = g.tris() - t0


def cavite(g):
    """Intérieur de la cabine : parois de MUR d'épaisseur, faces tournées vers le dedans (porte ouverte, on ne voit pas
    à travers la cabine), plancher au seuil, plafond, l'avant qui suit le pare-brise (vitre vue de l'intérieur, zone
    windshield) ; flancs percés des trous de porte. Puis l'encadrement des trous (montants et haut couleur de caisse,
    seuil en tôle larmée) et les vitres d'équipage vues du dedans."""
    xi, zr, zf, ya = CAB_X - MUR, Z_CAB0 + MUR, Z_COWL + 0.02 - MUR, Y_HOOD1
    ys, yp = Y_SOL, Y_PLAFOND
    zt = _ws_z(yp) - MUR
    t0, t1, u0, u1 = TROU
    P = g.part(0.02)
    P["uvk"] = UVK["cavite"]

    def F(pts, out, mat="int_cab", zone=None):
        g.face(P, pts, out, mat, zone)
    F([(-xi, ys, zr), (xi, ys, zr), (xi, ys, zf), (-xi, ys, zf)], (0, 1, 0), "int_sol")
    F([(-xi, yp, zr), (xi, yp, zr), (xi, yp, zt), (-xi, yp, zt)], (0, -1, 0))
    F([(-xi, ys, zr), (xi, ys, zr), (xi, yp, zr), (-xi, yp, zr)], (0, 0, 1))
    F([(-xi, ys, zf), (xi, ys, zf), (xi, ya, zf), (-xi, ya, zf)], (0, 0, -1))
    F([(-xi, ya, zf), (xi, ya, zf), (xi, yp, zt), (-xi, yp, zt)], (0, -(zf - zt), -(yp - ya)), "vitre", "windshield")
    for sg in (1, -1):
        x, o = sg * xi, (-sg, 0, 0)
        F([(x, ys, zr), (x, yp, zr), (x, yp, t0), (x, ys, t0)], o)
        F([(x, u1, t0), (x, yp, t0), (x, yp, t1), (x, u1, t1)], o)
        F([(x, ys, t1), (x, ys, zf), (x, ya, zf), (x, yp, zt), (x, yp, t1)], o)
    for sg in (1, -1):
        a, b = sg * xi, sg * CAB_X
        Q = g.part(0.01)
        g.face(Q, [(a, u0, t0), (b, u0, t0), (b, u1, t0), (a, u1, t0)], (0, 0, 1), "camo")     # montant arrière
        g.face(Q, [(a, u0, t1), (b, u0, t1), (b, u1, t1), (a, u1, t1)], (0, 0, -1), "camo")    # montant avant
        g.face(Q, [(a, u1, t0), (b, u1, t0), (b, u1, t1), (a, u1, t1)], (0, -1, 0), "camo")    # haut
        g.face(Q, [(a, u0, t0), (b, u0, t0), (b, u0, t1), (a, u0, t1)], (0, 1, 0), "tole")     # seuil
        xg = sg * (xi - 0.003)
        g.quad([(xg, 2.52, 1.14), (xg, 2.52, 1.33), (xg, 3.00, 1.33), (xg, 3.00, 1.14)], (-sg, 0, 0), "vitre")


def tore(g, c, ax, R, r, mat, n=8, m=3):
    """Tore (jante du volant) : centre c, axe ax, rayon R ; section de rayon r à m côtés ; n segments."""
    ax = C.norm(ax)
    tmp = (1, 0, 0) if abs(ax[0]) < 0.9 else (0, 1, 0)
    u = C.norm(C.cross(ax, tmp))
    v = C.cross(ax, u)
    P = g.part(0.0)

    def d(i):
        t = 2 * math.pi * i / n
        return C.add(C.mul(u, math.cos(t)), C.mul(v, math.sin(t)))

    def pt(i, j):
        s = 2 * math.pi * (j + 0.5) / m
        return C.add(c, C.add(C.mul(d(i), R + r * math.cos(s)), C.mul(ax, r * math.sin(s))))
    for i in range(n):
        ring = C.add(c, C.mul(d(i + 0.5), R))
        for j in range(m):
            q = [pt(i, j), pt(i + 1, j), pt(i + 1, j + 1), pt(i, j + 1)]
            mid = C.mul(C.add(C.add(q[0], q[1]), C.add(q[2], q[3])), 0.25)
            g.face(P, q, C.sub(mid, ring), mat)
    return P


def casque(g, c, r=0.13, h=0.15, k=1.12):
    """Casque posé à plat en c : coque en demi-ellipsoïde (rayon r, hauteur h, allongée de k vers l'avant), bord un
    peu évasé, dessous ouvert. Forme simple, sans modèle copié."""
    n = 20 if g.hi else 8
    phis = (0, 15, 30, 45, 60, 75) if g.hi else (0, 45)
    P = g.part(0.0)

    def ring(rr, yy):
        return [(c[0] + rr * math.sin(2 * math.pi * i / n), c[1] + yy, c[2] + k * rr * math.cos(2 * math.pi * i / n))
                for i in range(n)]
    rings = [ring(r * 1.07, 0.0)] + [ring(r * math.cos(math.radians(p)), 0.012 + (h - 0.012) * math.sin(math.radians(p)))
                                     for p in phis]
    top = (c[0], c[1] + h, c[2])
    ctr = (c[0], c[1] + 0.2 * h, c[2])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            q = [a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]]
            mid = C.mul(C.add(C.add(q[0], q[1]), C.add(q[2], q[3])), 0.25)
            g.face(P, q, C.sub(mid, ctr), "casque")
    for i in range(n):
        q = [rings[-1][i], rings[-1][(i + 1) % n], top]
        g.face(P, q, C.sub(C.mul(C.add(C.add(q[0], q[1]), q[2]), 1 / 3), ctr), "casque")
    return P


def planche(g):
    """Planche de bord sur toute la largeur (dessus à 2,50, face des compteurs à z 2,47), bloc des compteurs sombre
    côté conducteur."""
    xi, zf = CAB_X - MUR, Z_COWL + 0.02 - MUR
    g.prism_x([(zf, 2.18), (zf, 2.50), (2.58, 2.50), (2.47, 2.42), (2.47, 2.26), (2.56, 2.18)],
              -xi + 0.005, xi - 0.005, "planche", skip_edges=(0,), bevel=0.015)
    g.quad([(0.28, 2.29, 2.466), (0.78, 2.29, 2.466), (0.78, 2.40, 2.466), (0.28, 2.40, 2.466)], (0, 0, -1), "noir")


def siege(g, x):
    """Siège simple : pied, assise (dessus à 2,12, sous la place du passager du script, z 2,05), dossier penché de
    12° vers l'arrière."""
    zc = 1.98
    g.box((x, (Y_SOL + 2.00) / 2, zc), (0.17, (2.00 - Y_SOL) / 2, 0.17), "int_cab", skip=("-y",))
    g.box((x, 2.06, zc), (0.25, 0.06, 0.25), "siege", bevel=0.02)
    piv = (x, 2.10, zc - 0.22)
    g.box((x, 2.41, zc - 0.28), (0.25, 0.31, 0.06), "siege", bevel=0.02, M=lambda p: C.rot_x(p, -12.0, piv))


def volant(g):
    """Volant du conducteur (gauche) : grande jante penchée vers la planche, trois branches, moyeu, colonne qui entre
    dans la planche."""
    hub, ax = (0.52, 2.50, 2.26), C.norm((0.0, 1.0, -1.0))
    tore(g, hub, ax, 0.22, 0.016, "volant", n=24 if g.hi else 8, m=8 if g.hi else 3)
    g.cyl(C.add(hub, C.mul(ax, -0.025)), C.add(hub, C.mul(ax, 0.015)), 0.05, "volant", n=12 if g.hi else 6)
    u = (1.0, 0.0, 0.0)
    for d in (u, C.mul(u, -1.0), C.cross(ax, u)):
        g.cyl(hub, C.add(hub, C.mul(d, 0.21)), 0.011, "acier2", n=6 if g.hi else 4, caps=(False, False))
    g.cyl(C.add(hub, C.mul(ax, -0.34)), C.add(hub, C.mul(ax, -0.025)), 0.03, "acier2", n=12 if g.hi else 6,
          caps=(False, False))


def console(g):
    """Console entre les sièges (B, C) : le pied des radios et du levier de vitesses."""
    g.box((0.0, (Y_SOL + 1.92) / 2, 2.27), (0.14, (1.92 - Y_SOL) / 2, 0.33), "planche", skip=("-y",), bevel=0.012)


def radios(g):
    """Deux postes radio militaires empilés au milieu de la planche, sur la console : caisson olive, face avant sombre,
    deux boutons chacun ; combiné accroché à côté. Formes simples, sans marque ni texte."""
    for y0, y1 in ((1.92, 2.08), (2.09, 2.25)):
        yc, hy = (y0 + y1) / 2, (y1 - y0) / 2
        g.box((0.0, yc, 2.415), (0.16, hy, 0.055), "radio", bevel=0.006, skip=("+z",))
        g.quad([(-0.14, y0 + 0.02, 2.358), (0.05, y0 + 0.02, 2.358), (0.05, y1 - 0.02, 2.358),
                (-0.14, y1 - 0.02, 2.358)], (0, 0, -1), "noir")
        for xk in (0.09, 0.13):
            g.cyl((xk, yc, 2.36), (xk, yc, 2.337), 0.017, "acier2", n=10 if g.hi else 4, caps=(False, True))
    g.box((0.21, 2.10, 2.40), (0.025, 0.08, 0.02), "noir", bevel=0.008)


def levier(g):
    """Levier de vitesses sur la console, son soufflet et sa boule."""
    base, top = (0.0, 1.92, 2.26), (0.0, 2.24, 2.17)
    g.cyl(base, C.add(base, (0.0, 0.05, -0.01)), 0.05, "noir", n=10 if g.hi else 6, r1=0.022, caps=(False, False))
    g.cyl(base, top, 0.011, "acier2", n=6 if g.hi else 4, caps=(False, False))
    g.cyl(C.add(top, (0.0, -0.02, 0.006)), C.add(top, (0.0, 0.03, -0.009)), 0.024, "noir", n=10 if g.hi else 6)


def banquette(g):
    """Banquette de l'équipage contre la paroi arrière (B, C) : coffre, assise, dossier."""
    xi, zr = CAB_X - MUR, Z_CAB0 + MUR
    hx = xi - 0.04
    g.box((0.0, (Y_SOL + 1.96) / 2, zr + 0.24), (hx, (1.96 - Y_SOL) / 2, 0.22), "int_cab", skip=("-y", "-z"))
    g.box((0.0, 2.02, zr + 0.25), (hx, 0.06, 0.23), "siege", bevel=0.02)
    g.box((0.0, 2.42, zr + 0.06), (hx, 0.30, 0.05), "siege", bevel=0.02, skip=("-z",))


def tapis(g):
    """Tapis de sol en caoutchouc devant les deux sièges (B, C)."""
    for x in (0.52, -0.52):
        g.box((x, Y_SOL + 0.006, 2.42), (0.26, 0.006, 0.17), "tapis", skip=("-y",), bevel=0.004)


def mission(g):
    """Objets de mission (C), posés et rangés, sans texte : carte pliée sur la planche (papier et deux plages de bois),
    un casque sur la console derrière le levier, un sur la banquette, une gourde au pied du siège du conducteur, un sac
    à dos contre la console, devant le siège du passager."""
    y = 2.503
    g.quad([(0.24, y, 2.62), (0.66, y, 2.62), (0.66, y, 2.80), (0.24, y, 2.80)], (0, 1, 0), "carte")
    for x0, x1, z0, z1 in ((0.30, 0.44, 2.65, 2.73), (0.50, 0.62, 2.70, 2.77)):
        g.quad([(x0, y + 0.002, z0), (x1, y + 0.002, z0), (x1, y + 0.002, z1), (x0, y + 0.002, z1)], (0, 1, 0),
               "carte_v")
    casque(g, (0.0, 1.92, 2.04))
    casque(g, (0.55, 2.08, 0.88))
    g.cyl((0.92, Y_SOL, 2.44), (0.92, Y_SOL + 0.21, 2.44), 0.06, "gourde", n=16 if g.hi else 8, caps=(False, True))
    g.cyl((0.92, Y_SOL + 0.21, 2.44), (0.92, Y_SOL + 0.25, 2.44), 0.02, "noir", n=10 if g.hi else 5,
          caps=(False, True))
    g.box((-0.32, Y_SOL + 0.19, 2.32), (0.15, 0.19, 0.10), "sac", bevel=0.03, skip=("-y",))
    g.box((-0.32, Y_SOL + 0.17, 2.205), (0.12, 0.09, 0.025), "sac", bevel=0.015, skip=("+z",))


def interieur(g):
    """L'intérieur de la version PORTES (A, B, C : voir l'en-tête) ; BILAN : ses triangles (modèle du jeu)."""
    n0, t = len(g.parts), g.tris()
    cavite(g)
    bilan = {"trou_encadrement_cavite": g.tris() - t}
    n0, t = len(g.parts), g.tris()
    planche(g)
    siege(g, 0.52)
    siege(g, -0.52)
    volant(g)
    _uvk(g, n0, UVK["meuble"])
    bilan["interieur_A"] = g.tris() - t
    if PORTES in ("B", "C"):
        n0, t = len(g.parts), g.tris()
        console(g)
        radios(g)
        levier(g)
        banquette(g)
        tapis(g)
        _uvk(g, n0, UVK["meuble"])
        bilan["en_plus_B"] = g.tris() - t
    if PORTES == "C":
        n0, t = len(g.parts), g.tris()
        mission(g)
        _uvk(g, n0, UVK["objet"])
        bilan["en_plus_C"] = g.tris() - t
    if not g.hi:
        BILAN.update(bilan)


def penombre_nodes(nt):
    """Facteur de pénombre de l'intérieur (nœuds de la passe de couleur, convoi.py --portes) : le shader du jeu éclaire
    l'intérieur comme le dehors ; la cuisson l'assombrit donc loin des trous de porte : 1 au bord, jusqu'à 0,70 au
    milieu de la largeur et 0,45 au fond de l'équipage. Coordonnées d'objet de Blender = (-X, Z, Y) du script."""
    tc = nt.nodes.new("ShaderNodeTexCoord")
    xb, yb, zb = C._sep(nt, tc.outputs["Object"])
    d = C._math(nt, "SUBTRACT", CAB_X - MUR, C._math(nt, "ABSOLUTE", xb))
    dz = C._math(nt, "MAXIMUM", C._math(nt, "SUBTRACT", TROU[0], yb), C._math(nt, "SUBTRACT", yb, TROU[1]))
    k = C._math(nt, "SUBTRACT", 1.0, C._math(nt, "MULTIPLY", C._smooth(nt, 0.0, 1.0, d), 0.30))
    return C._math(nt, "SUBTRACT", k, C._math(nt, "MULTIPLY", C._smooth(nt, 0.0, 0.8, dz), 0.25))


def tanks(g):
    """Côté gauche (T6) : réservoir gros et court, Ø 0,74 x 1,48 (m14.jpg), et ses sangles. Côté droit : coffre à
    batteries et roue de secours debout au flanc, derrière la porte (r06.jpg : elle est vraie, on la garde) ; son haut
    juste sous la cabine (1,54)."""
    x, y, r, z0, z1 = 0.92, 0.90, 0.37, 0.64, 2.12
    g.cyl((x, y, z0), (x, y, z1), r, "od", n=20 if g.hi else 10)
    if g.hi:
        for z in (z0 + 0.25, z1 - 0.25):
            g.cyl((x, y, z - 0.02), (x, y, z + 0.02), r + 0.006, "acier2", n=20, caps=(False, False))
        g.cyl((x, y + r - 0.02, 1.40), (x, y + r + 0.03, 1.40), 0.06, "acier2", n=12)          # bouchon
    g.box((-0.98, 0.98, 1.60), (0.24, 0.26, 0.28), "od", bevel=0.02)                            # coffre à batteries
    if g.hi:
        g.box((-1.225, 1.10, 1.60), (0.006, 0.05, 0.10), "acier2", bevel=0.003)                 # loquet
    if P3:
        support_secours(g)          # 16/12/2026 : la roue est le modèle de la pièce KV_SpareTire
        return

    def side(p):           # pneu d'axe X, centré sur le flanc droit, sous l'arrière de la cabine
        return (p[0] - 1.02, p[1] + 0.92, p[2] + 0.55)
    wheel_tire(g, 0.0, (-1,), n_lo=18, M=side, w=TW * 0.95)
    g.box((-0.70, 0.92, 0.55), (0.10, 0.10, 0.10), "od2")                                       # support


def roue_secours(g):
    """P3 : la roue de secours telle que le jeu la dessine (le modèle KV_ArmyTractorWheel, build_wheel, posé en
    SECOURS, rotate 0) : pour les contrôles (col de la M1000, support caché) et les aperçus, jamais dans la caisse."""
    x, y, z = SECOURS
    wheel_tire(g, 0.0, (1, -1), M=lambda p: (p[0] + x, p[1] + y, p[2] + z))


def support_secours(g):
    """P3, version C du designer (« support peint et point clair », choix du joueur du 16/12/2026) : ce qui reste au
    flanc droit quand on démonte la roue de secours. Cotes du designer (brainstorm, idée 5) :
      plateau de moyeu   disque de rayon 0,20, x -0,84 à -0,91, centré sur la roue : acier nu (146, 143, 132) ;
      tête du plateau    rayon 0,07, x -0,91 à -0,97 : rouille ;
      poteau             0,07 x 1,04 x 0,07 en x -0,86, y 0,28 à 1,32 : peint ;
      berceau du bas     0,40 x 0,06 x 0,68 en y 0,30 (le pneu y repose) : peint ;
      deux joues         0,40 x 0,20 x 0,05 en z 0,25 et 0,85 : peintes.
    Faces jamais vues ôtées : dedans du plateau (il regarde le châssis), dessus et dessous du poteau (sous le plateau
    arrière ; dans le berceau), dessous du berceau et des joues."""
    t0 = g.tris()
    _, y, z = SECOURS
    g.cyl((-0.84, y, z), (-0.91, y, z), 0.20, "acier_nu", n=24 if g.hi else 8, caps=(False, True))
    g.cyl((-0.91, y, z), (-0.97, y, z), 0.07, "rouille", n=12 if g.hi else 6, caps=(False, True))
    if g.hi:                                                                  # goujons rouillés autour de la tête
        for k in range(6):
            a = 2 * math.pi * (k + 0.5) / 6
            c = (y + 0.12 * math.sin(a), z + 0.12 * math.cos(a))
            g.cyl((-0.91, c[0], c[1]), (-0.935, c[0], c[1]), 0.016, "rouille", n=6, caps=(False, True))
    g.box((-0.86, 0.80, z), (0.035, 0.52, 0.035), "jambe", skip=("+y", "-y"))          # poteau, y 0,28 à 1,32
    g.box((SECOURS[0], 0.30, z), (0.20, 0.03, 0.34), "jambe", skip=("-y",))            # berceau
    for dz in (-0.30, 0.30):                                                           # joues du berceau
        g.box((SECOURS[0], 0.40, z + dz), (0.20, 0.10, 0.025), "jambe", skip=("-y",))
    if not g.hi:
        BILAN_P3["support"] = g.tris() - t0


def cheminee(g):
    """P3 : l'échappement vertical (coin droit, contre le dos de la cabine). Caisse : le tronçon, du pied (1,55) à
    CHEMINEE[1], bouché d'un disque sombre (l'intérieur du tuyau, vu cheminée démontée). Pièce Muffler (faces
    « piece » 1, séparées par convoi.py après la cuisson) : le tuyau de CHEMINEE[1] à Y_EXHAUST et l'écran noir ajouré.
    Mêmes côtés et même phase pour le tronçon et le tuyau : ils se raccordent sans marche."""
    x, yc, z = CHEMINEE
    n = 12 if g.hi else 6
    t0 = g.tris()
    g.cyl((x, 1.55, z), (x, yc, z), 0.07, "acier2", n=n, caps=(False, True), cap_mat="trou")
    t1 = g.tris()
    n0 = len(g.parts)
    g.cyl((x, yc, z), (x, Y_EXHAUST, z), 0.07, "acier2", n=n, caps=(False, True))
    g.cyl((x, Y_ECRAN[0], z), (x, Y_ECRAN[1], z), 0.15, "noir", n=12 if g.hi else 8)
    for P in g.parts[n0:]:
        P["piece"] = 1
    if not g.hi:
        BILAN_P3["troncon"] = t1 - t0
        BILAN_P3["cheminee"] = g.tris() - t1


def behind_cab(g):
    """Derrière la cabine (T5, m14.jpg, r11.jpg) : plateau, bâti haut et deux treuils à tambours en travers, garde-corps
    autour ; échappement haut (3,58) à écran noir, coin droit ; filtre à air, coin gauche. Règle : rien de ce bloc
    derrière Z_BLOC (-0,78) : le nez du col de la M1000 en virage (balayage : m1000.neck_clearance)."""
    g.box((0, 1.36, -0.30), (1.00, 0.02, 0.84), "tole", skip=("-y",))                    # plateau
    g.box((0, 1.57, (Z_BLOC + 0.38) / 2), (0.92, 0.17, (0.38 - Z_BLOC) / 2), "od2", skip=("-y",))   # bâti
    rd = 0.23 * E(0.8)
    yd = 1.98
    for z in (0.10, -0.46):                                                               # tambours en travers
        # bouts dans les joues
        g.cyl((-0.68, yd, z), (0.68, yd, z), rd, "acier", n=20 if g.hi else 10, caps=(False, False))
        for x in (-0.70, 0.70):                                                           # joues
            g.cyl((x - 0.03, yd, z), (x + 0.03, yd, z), rd + 0.08, "od2", n=20 if g.hi else 10)
        if g.hi:                                                                          # spires du câble
            for k in range(11):
                x = -0.60 + k * 0.12
                g.cyl((x - 0.012, yd, z), (x + 0.012, yd, z), rd + 0.012, "acier2", n=20, caps=(False, False))
    # garde-corps : poteaux aux coins du bâti, lisses haute (2,60) et intermédiaire
    for x in (-0.92, 0.92):
        for z in (0.16, -0.74):
            g.cyl((x, 1.74, z), (x, 2.60, z), 0.025, "od2", n=8 if g.hi else 4, caps=(False, False))
        for y in (2.60, 2.17):
            g.cyl((x, y, 0.16 + 0.025), (x, y, -0.74 - 0.025), 0.025, "od2", n=8 if g.hi else 4)
    # échappement vertical (coin droit) et son écran noir ajouré ; filtre à air (coin gauche), contre la cabine
    if P3:
        cheminee(g)             # 16/12/2026 : le haut est le modèle de la pièce Muffler, la caisse garde un tronçon
    else:
        g.cyl((-1.06, 1.55, 0.40), (-1.06, Y_EXHAUST, 0.40), 0.07, "acier2", n=12 if g.hi else 6, caps=(False, True))
        g.cyl((-1.06, 2.50, 0.40), (-1.06, 3.40, 0.40), 0.15, "noir", n=12 if g.hi else 8)
    g.cyl((1.02, 1.45, 0.36), (1.02, 2.62, 0.36), 0.17, "od2", n=16 if g.hi else 8)
    g.cyl((1.02, 2.62, 0.36), (1.02, 2.70, 0.36), 0.12, "od2", n=16 if g.hi else 8)


def rear(g):
    """Ailes du groupe arrière (T7 : de -4,58 à -0,13, essieux ± R ± 0,08 ; dessus à 1,48, bord avant incliné de 0,15),
    sellette, plancher, traverse et feux arrière, bavettes."""
    za, zb = Z_AXLES[3] - R - 0.08, Z_AXLES[1] + R + 0.08
    prof = [(za, 1.45), (za, 1.48), (zb - 0.15, 1.48), (zb, 1.28), (zb - 0.03, 1.27), (zb - 0.16, 1.45)]
    for sg in (1, -1):
        g.prism_x(prof, min(sg * 0.82, sg * 1.30), max(sg * 0.82, sg * 1.30), "od2", bevel=0.01)
        g.box((sg * 1.00, 0.58, Z_REAR + 0.02), (0.24, 0.32, 0.008), "noir")             # bavettes
    zr = Z_REAR + 0.04
    g.box((0, 1.34, (zr - 0.80) / 2), (0.82, 0.02, (-0.80 - zr) / 2), "tole", skip=("-y",))   # plancher
    # sellette : plateau graissé, cornes ouvertes vers l'arrière, support
    g.box((0, 1.42, FIFTH_Z), (0.55, 0.07, 0.45), "od2", skip=("-y",))
    g.cyl((0, 1.48, FIFTH_Z), (0, FIFTH_Y, FIFTH_Z), 0.55, "graisse", n=24 if g.hi else 10, caps=(False, True))
    if g.hi:
        for sx in (0.22, -0.22):
            g.box((sx, FIFTH_Y - 0.03, FIFTH_Z - 0.62), (0.14, 0.03, 0.14), "graisse", bevel=0.01)
        g.box((0, FIFTH_Y + 0.004, FIFTH_Z - 0.20), (0.04, 0.003, 0.36), "noir")           # fente du pivot
    g.box((0, 1.00, Z_REAR + 0.05), (1.00, 0.10, 0.05), "od2", bevel=0.015)
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        g.box((sg * 0.84, 1.00, Z_REAR - 0.004), (0.07, 0.045, 0.01), "feu", zones={"-z": "tail_" + side})
        g.box((sg * 0.68, 1.00, Z_REAR - 0.004), (0.05, 0.045, 0.01), "feu", zones={"-z": "stop_" + side})


def moyeux(g):
    """Moyeux sombres (16/12/2026, voir MOYEU_AV) : ce qui reste à chaque roue physique quand son pneu est démonté.
    Chaque pièce porte « moyeu » = la roue physique qui la cache (convoi.controle_moyeux), ou « visible » (la poutre
    avant, sous le nez : elle n'est pas dans une roue). Modèle du jeu : tambours à 8 côtés fermés côté roue (le dedans
    ne se voit pas : sous la caisse), tube et pont à l'axe du modèle de l'essieu (mêmes côtés, même phase) ; détaillé :
    plus de côtés et le moyeu en saillie, pour la cuisson."""
    t0 = g.tris()
    n_t, n_h = (24, 16) if g.hi else (8, 6)
    kt, ke = UVK_T

    def P(part, roue, uvk):
        part["moyeu"] = roue
        part["uvk"] = uvk
        return part
    # avant : un tambour au centre de chaque roue (qui braque), la poutre de l'essieu entre les deux
    import convoi_roues as CR
    z, (r, e) = Z_AXLES[0], (MOYEU_AV_CREUX if CR.creuses() else MOYEU_AV)
    for s, roue in ((1, "FrontLeft"), (-1, "FrontRight")):
        P(g.cyl((s * (TRACK - e), R, z), (s * (TRACK + e), R, z), r, "tambour", n=n_t, caps=(False, True)), roue, kt)
        if g.hi:
            P(g.cyl((s * (TRACK + e), R, z), (s * (TRACK + e + MOYEU_HUB), R, z), r * 0.5, "tambour", n=n_h), roue, kt)
    P(g.box((0, R, z), (TRACK - 0.05, POUTRE_AV, POUTRE_AV), "tambour", skip=("+x", "-x")), "visible", ke)
    # essieux 2 et 4 (dessinés par RearLeft et RearRight) : tambours, tube, pont
    r, x0, x1 = MOYEU_AR
    if CR.creuses():                # 19/12/2026 : jante creuse : le tambour s'arrête 1 cm derrière son fond
        x1 = min(x1, TRACK + CR.fond("tracteur", TW) - 0.01)
    for z, roue in ((Z_AXLES[1], "RearLeft"), (Z_AXLES[3], "RearRight")):
        for s in (1, -1):
            P(g.cyl((s * x0, R, z), (s * x1, R, z), r, "tambour", n=n_t, caps=(False, True)), roue, kt)
            if g.hi:
                P(g.cyl((s * x1, R, z), (s * (x1 + MOYEU_HUB), R, z), r * 0.5, "tambour", n=n_h), roue, kt)
        P(g.cyl((-(x0 + 0.04), R, z), (x0 + 0.04, R, z), ESSIEU_R, "tambour", n=6, caps=(False, False)), roue, ke)
        P(g.cyl((-PONT[1], R, z), (PONT[1], R, z), PONT[0], "tambour", n=16 if g.hi else 8), roue, ke)
    if not g.hi:
        MOYEUX.clear()
        MOYEUX["tracteur"] = g.tris() - t0
        MOYEUX["pieces"] = [(q["moyeu"], [v for f in q["faces"] for v in f[0]]) for q in g.parts if "moyeu" in q]
        MOYEUX["faces"] = [(q["moyeu"], [f[0] for f in q["faces"]]) for q in g.parts if "moyeu" in q]


def build_body(g):
    if PORTES and not g.hi:
        BILAN.clear()
    if P3 and not g.hi:
        BILAN_P3.clear()
    import convoi_equipement as EQ
    EQ.vider(g, "t.")
    chassis(g)
    bumper(g)
    nose(g)
    fenders(g)
    cab(g)
    tanks(g)
    behind_cab(g)
    rear(g)
    EQ.tracteur(g)            # 19/12/2026 : l'équipement (convoi.py --equipement=A|B|C ; rien par défaut)
    # 13/12/2026 : l'essieu du milieu du groupe arrière n'a pas de roue physique (le jeu n'en prend que quatre) ; il
    # était dessiné dans la caisse, fixe. 14/12/2026 : c'est une pièce animée (ANIME) ; fixe seulement en plan B.
    if not ANIME:
        build_axle(g, R, Z_ANIME)
    moyeux(g)                 # 16/12/2026 : ce qui reste quand les pneus sont démontés (0.6.0)
    if PORTES:
        interieur(g)          # P1 : l'intérieur de la cabine (les portes et le trou sont faits par cab)


def build_decals(g):
    """Pochoirs (modèle détaillé seulement) : OVERSIZE LOAD sur la plaque du pare-chocs, numéro d'unité de part et
    d'autre, étoile sur les portes."""
    zf = Z_FRONT + 0.013
    # vu de face, la gauche du lecteur est la droite du camion (-X) : on écrit vers +X
    g.text("OVERSIZE LOAD", (-0.53, 0.762, zf), (1, 0, 0), (0, -1, 0), 0.095, (0, 0, 1))
    g.text("3-69", (-1.14, 0.90, Z_FRONT + 0.003), (1, 0, 0), (0, -1, 0), 0.05, (0, 0, 1))
    g.text("HQ 12", (0.84, 0.90, Z_FRONT + 0.003), (1, 0, 0), (0, -1, 0), 0.05, (0, 0, 1))
    for sg in (1, -1):
        x = sg * (CAB_X + 0.02)
        R_ = (0, 0, -1) if sg > 0 else (0, 0, 1)
        z0 = 2.38 if sg > 0 else 2.06
        g.text("USA", (x, 1.86, z0), R_, (0, -1, 0), 0.09, (sg, 0, 0))


def main():
    for v in "ABC":
        configure(v)
        for name, fn in (("caisse", build_body), ("roue", build_wheel), ("essieu", build_axle)):
            for hi in (False, True):
                g = C.Geo(hi)
                fn(g)
                pts = [p for P in g.parts for f in P["faces"] for p in f[0]]
                bb = [(min(p[i] for p in pts), max(p[i] for p in pts)) for i in range(3)]
                print("M1070 %s %-7s %-8s triangles %6d  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f"
                      % (v, name, "détail" if hi else "jeu", g.tris(), *bb[0], *bb[1], *bb[2]))
    if "--portes" in sys.argv:
        # P1 : la caisse B avec les portes à part et chaque intérieur (modèle du jeu)
        configure("B")
        for p in "ABC":
            configure_portes(p)
            BILAN.clear()
            g = C.Geo(False)
            build_body(g)
            portes = sum(len(f[0]) - 2 for P in g.parts if P.get("porte") for f in P["faces"])
            print("M1070 B, intérieur %s : caisse %d triangles sans les portes, portes %d, %s"
                  % (p, g.tris() - portes, portes, BILAN))
        configure_portes(None)


if __name__ == "__main__":
    main()
