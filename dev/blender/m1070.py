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

Repère du script : mètres, +X à gauche (côté conducteur), +Y en haut, +Z vers l'avant, origine au sol au milieu.

    blender -b --factory-startup -P dev/blender/m1070.py      construit A, B et C, imprime triangles et boîtes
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


def configure(v):
    global VARIANT
    if v not in VARIANTS:
        raise SystemExit("version M1070 inconnue : %s (A, B, C)" % v)
    VARIANT = v


def E(k=1.0):
    """Facteur d'accent de la version C (k : force de l'accent pour cette pièce)."""
    return 1.0 + (0.30 * k if VARIANT == "C" else 0.0)


def mirror_x(pts):
    return [(-x, y, z) for x, y, z in pts]


# ------------------------------------------------------------------ roues
def wheel_tire(g, xc, outer, n_lo=22, M=None, w=TW):
    """Un pneu du M1070 : petite jante (RIM_K) à la teinte neutre des trois livrées (les modèles de roue lisent la
    texture 0)."""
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


def nose(g):
    """Le nez (T1) : capot étroit en caisson (1,44 de large, arêtes chanfreinées de 0,08), dessus en pente de 2,31 à
    2,54 (planche Oshkosh) ; la face avant est presque toute prise par la calandre (r08.jpg, r09.jpg)."""
    import convoi_tracteur_variantes as VA
    yt, yr, ch = Y_HOOD0, Y_HOOD1, HOOD_CH
    front = [(-NOSE_X, Y_NOSE0), (NOSE_X, Y_NOSE0), (NOSE_X, yt - ch), (NOSE_X - ch, yt),
             (-NOSE_X + ch, yt), (-NOSE_X, yt - ch)]
    xr = NOSE_XR
    rear = [(-xr, Y_NOSE0), (xr, Y_NOSE0), (xr, yr - ch), (xr - ch, yr), (-xr + ch, yr), (-xr, yr - ch)]
    VA.loft_z(g, front, rear, Z_GRILLE, Z_COWL, "camo", skip_edges=(0,), zones={3: "hood"})
    # calandre : cadre en relief, creux, fond noir
    gx, gy0, gy1 = GRILLE
    depth = 0.05 * E(1.6)
    if not g.hi:
        # modèle du jeu : face plate ; les fentes y sont peintes par la cuisson (un creux plus profond que la portée
        # des rayons de cuisson, 0,035, sortait tout noir)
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
    g.prism_z(prof, Z_CAB0, Z_CAB1, "camo", caps=(True, False))
    # coin avant : du capot au haut du pare-brise (pare-brise penché de 14°)
    ws0, ws1 = (Z_COWL + 0.02, Y_HOOD1), (Z_CAB1, Y_ROOF)
    wedge = [(Z_CAB1, Y_CAB0), (ws0[0], Y_CAB0), ws0, ws1]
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
    g.cyl((0.92, Y_ROOF + 0.06, 1.20), (0.92, Y_ROOF + 0.20, 1.20), 0.07, "ambre", n=16 if g.hi else 8)
    # portes avant (porte z 1,66 à 2,66, y 1,62 à 3,06 ; vitre z 1,74 à 2,58, y 2,52 à 3,00), vitre basse de la porte
    # (côté trottoir sur le vrai camion ; des deux côtés ici, un seul modèle), vitre d'équipage, poignées
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        VA.door(g, sg, CAB_X, 1.66, 2.66, 1.62, 3.06, (1.74, 2.58, 2.52, 3.00), 1.80, 2.62)
        if g.hi:
            VA.door_seams(g, sg, CAB_X, 1.66, 2.66, 1.62, 3.06)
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

    def side(p):           # pneu d'axe X, centré sur le flanc droit, sous l'arrière de la cabine
        return (p[0] - 1.02, p[1] + 0.92, p[2] + 0.55)
    wheel_tire(g, 0.0, (-1,), n_lo=18, M=side, w=TW * 0.95)
    g.box((-0.70, 0.92, 0.55), (0.10, 0.10, 0.10), "od2")                                       # support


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


def build_body(g):
    chassis(g)
    bumper(g)
    nose(g)
    fenders(g)
    cab(g)
    tanks(g)
    behind_cab(g)
    rear(g)
    # 13/12/2026 : l'essieu du milieu du groupe arrière n'a pas de roue physique (le jeu n'en prend que quatre) ; il
    # était dessiné dans la caisse, fixe. 14/12/2026 : c'est une pièce animée (ANIME) ; fixe seulement en plan B.
    if not ANIME:
        build_axle(g, R, Z_ANIME)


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


if __name__ == "__main__":
    main()
