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

Trois versions à faire choisir (configure) :
  A « Fidèle 1992 »       le camion tel qu'il est livré ;
  B « En mission »        A et le chargement d'un convoi en route : jerricans, filet de camouflage roulé, caisses de
                          munitions, chaînes d'arrimage ;
  C « Lisible en jeu »    mêmes proportions, traits accentués pour la vue lointaine du jeu : calandre plus creuse à
                          fentes moins nombreuses et plus grandes, phares, visière, treuils et pare-chocs plus forts.

Repère du script : mètres, +X à gauche (côté conducteur), +Y en haut, +Z vers l'avant, origine au sol au milieu.
Cotes réelles (Wikipédia, Oshkosh M1070, A0) : 9,09 x 2,59 m ; pneus 16.00 R20 (rayon 0,62).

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
Z_FRONT, Z_REAR = 4.545, -4.545         # 9,09 m hors tout
HALF = 1.295                            # 2,59 m hors tout (ailes)
R = 0.62                                # pneus 16.00 R20
TW = 0.42                               # largeur d'un pneu
TRACK = 0.98                            # x du milieu d'un pneu
Z_AXLES = (3.12, -0.80, -2.20, -3.60)   # essieu avant, puis le groupe de trois (1,40 m d'écart : pneus presque jointifs)
NOSE_X = 0.94                           # demi-largeur du nez à l'avant (1,02 à la cabine) : calandre = 70 % de la largeur
Z_GRILLE = 4.30                         # face avant du nez
Z_COWL = 2.88                           # bas du pare-brise : fin du capot
Y_NOSE0 = 0.95
CAB_X = 1.21
Z_CAB0, Z_CAB1 = 0.55, 2.74             # arrière de la cabine, haut du pare-brise
Y_CAB0, Y_ROOF = 1.40, 3.34
FENDER_Y = 1.50
FIFTH_Z, FIFTH_Y = -2.05, 1.55          # sellette : dessus à 1,55 m
# Roues physiques (4 au plus) pour convoi.wheel_places : essieu avant, premier et dernier essieu du groupe arrière.
# L'essieu du milieu n'a pas de roue physique : il est dessiné, fixe, dans la caisse (build_body).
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
def build_wheel(g):
    """Roue simple (tous les essieux du M1070 en ont) : pneu large, jante des deux côtés."""
    from convoi_tracteur import tire
    tire(g, 0.0, TW, R, outer=(1, -1), n_lo=22)


def build_axle(g, y=0.0, z=0.0):
    """Un essieu entier : un pneu de chaque côté (x = +-TRACK), tube et nez de pont. Centré sur (0, y, z) : (0, 0, 0)
    pour le modèle de la pièce, (0, R, z) pour l'essieu fixe dessiné dans la caisse."""
    from convoi_tracteur import tire

    def M(p):
        return (p[0], p[1] + y, p[2] + z)
    for s in (1, -1):
        tire(g, s * TRACK, TW, R, outer=(s,), n_lo=22, M=M)
    inner = TRACK - TW / 2 - 0.02
    g.cyl((-inner, y, z), (inner, y, z), 0.085, "acier2", n=16 if g.hi else 6, caps=(False, False))
    g.cyl((-0.20, y, z), (0.20, y, z), 0.21, "od2", n=24 if g.hi else 8)
    if g.hi:
        g.cyl((-0.20, y, z), (-0.20, y, z + 0.26), 0.07, "od2", n=12)    # entrée de pont


# ------------------------------------------------------------------ caisse
def chassis(g):
    for sx in (1, -1):
        g.box((sx * 0.48, 1.12, -0.16), (0.07, 0.13, 4.36), "od2", skip=("-y",))
    for z in (Z_REAR + 0.06, -1.50, 0.55, 2.30):
        g.box((0, 1.10, z), (0.48, 0.07, 0.05), "od2", skip=("-y",))


def bumper(g):
    e = E(0.8)
    d = 0.10 * e
    g.box((0, 0.715, Z_FRONT - d), (1.22, 0.235, d), "od2", bevel=0.03)
    g.box((0, 0.52, Z_FRONT - 2 * d - 0.10), (1.05, 0.05, 0.10), "od2", skip=("-y",))    # tôle de protection
    if g.hi:
        for sx in (0.62, -0.62):                                                         # chapes et manilles
            g.box((sx, 0.86, Z_FRONT + 0.02), (0.08, 0.07, 0.025), "od2", bevel=0.01)
            g.cyl((sx - 0.06, 0.86, Z_FRONT + 0.055), (sx + 0.06, 0.86, Z_FRONT + 0.055), 0.022, "acier", n=10)
            g.cyl((sx, 0.80, Z_FRONT + 0.06), (sx, 0.92, Z_FRONT + 0.06), 0.03, "acier", n=10)


def nose(g):
    """Le nez : capot en pente aux arêtes chanfreinées, face avant percée de la calandre."""
    import convoi_tracteur_variantes as VA
    yt = 2.18
    front = [(-NOSE_X, Y_NOSE0), (NOSE_X, Y_NOSE0), (NOSE_X, yt - 0.18), (NOSE_X - 0.18, yt),
             (-NOSE_X + 0.18, yt), (-NOSE_X, yt - 0.18)]
    xr, yr = 1.02, 2.42
    rear = [(-xr, Y_NOSE0), (xr, Y_NOSE0), (xr, yr - 0.20), (xr - 0.20, yr), (-xr + 0.20, yr), (-xr, yr - 0.20)]
    VA.loft_z(g, front, rear, Z_GRILLE, Z_COWL, "camo", skip_edges=(0,), zones={3: "hood"})
    # calandre : cadre en relief, creux, fond noir
    gx, gy0, gy1 = 0.76, 1.02, 2.06
    depth = 0.05 * E(1.6)
    if not g.hi:
        # modèle du jeu : face plate ; les fentes y sont peintes par la cuisson (un creux plus profond que la portée
        # des rayons de cuisson, 0,035, sortait tout noir)
        g.quad([(x, y, Z_GRILLE) for x, y in front], (0, 0, 1), "camo")
        return
    VA.recess(g, front, (-gx, gx, gy0, gy1), Z_GRILLE, depth, "camo", "noir")
    if g.hi:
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
    """Ailes avant plates, de l'avant du nez jusqu'à la cabine, et boîtiers de phares au bout."""
    import convoi_tracteur_variantes as VA
    z0, z1 = 2.90, Z_GRILLE - 0.02          # l'aile s'arrête au pied du pare-brise
    zc, hz = (z0 + z1) / 2, (z1 - z0) / 2
    t = 0.025 * E(1.2)
    for sg in (1, -1):
        xc = sg * (NOSE_X + HALF) / 2
        hx = (HALF - NOSE_X) / 2
        g.box((xc, FENDER_Y, zc), (hx, t, hz), "camo", skip=("-y",))
        g.box((sg * (HALF - 0.012), FENDER_Y - 0.09, zc), (0.012, 0.09, hz), "camo", skip=("-x" if sg > 0 else "+x",))
        g.box((xc, 1.30, z1 - 0.01), (hx, FENDER_Y - 1.30, 0.012), "camo", skip=("-z",))      # tablier avant
        # boîtier de phare carré, phare rond, clignotant orange au-dessus, feu de position
        pod = 0.15 * E(0.8)
        pc = (sg * (NOSE_X + hx), 1.22, z1 + 0.05)
        g.box(pc, (pod, pod, 0.05), "od2", bevel=0.012)
        VA.headlight(g, sg, (pc[0], 1.18, z1 + 0.10), r=0.092 * E(0.9))
        g.box((pc[0], 1.22 + pod + 0.05, z1 + 0.04), (0.06 * E(0.6), 0.035 * E(0.6), 0.03), "ambre", bevel=0.006)
        if g.hi:
            g.box((pc[0] + sg * 0.11, 1.30, z1 + 0.102), (0.025, 0.025, 0.004), "ambre", bevel=0.003)
        # garde-boue sous la cabine, derrière la roue, et marchepied sous la porte
        g.box((xc, 1.12, 2.40), (hx, 0.28, 0.012), "od2")
        for yy in (0.66, 0.98):
            g.box((sg * 1.10, yy, 2.08), (0.15, 0.015, 0.13), "tole", skip=("-y",))
        g.box((sg * 1.24, 0.80, 2.08), (0.012, 0.22, 0.12), "od2")


def cab(g):
    import convoi_tracteur_variantes as VA
    prof = [(-CAB_X, Y_CAB0), (CAB_X, Y_CAB0), (CAB_X, Y_ROOF - 0.08), (CAB_X - 0.06, Y_ROOF),
            (-CAB_X + 0.06, Y_ROOF), (-CAB_X, Y_ROOF - 0.08)]
    g.prism_z(prof, Z_CAB0, Z_CAB1, "camo", caps=(True, False))
    # coin avant : du capot au haut du pare-brise (pare-brise incliné de 9°)
    ws0, ws1 = (2.90, 2.42), (Z_CAB1, Y_ROOF)
    wedge = [(Z_CAB1, Y_CAB0), (2.90, Y_CAB0), ws0, ws1]
    g.prism_x(wedge, -CAB_X, CAB_X, "camo")

    def ws_z(y):
        return ws0[0] + (ws1[0] - ws0[0]) * (y - ws0[1]) / (ws1[1] - ws0[1])
    n = (0.0, ws1[0] - ws0[0], -(ws1[1] - ws0[1]))
    out = C.norm((0.0, -n[1], -n[2])) if n[2] < 0 else C.norm(n)
    out = (0.0, abs(out[1]), abs(out[2]))
    ya, yb = 2.52, 3.18
    for sg in (1, -1):
        xa, xb = sg * 0.06, sg * 1.08
        VA.glass_quad(g, [(xa, ya, ws_z(ya)), (xb, ya, ws_z(ya)), (xb, yb, ws_z(yb)), (xa, yb, ws_z(yb))], out,
                      zone="windshield")
        if g.hi:                                                     # essuie-glace
            g.box((sg * 0.55, ya + 0.04, ws_z(ya + 0.04) + 0.02), (0.30, 0.008, 0.008), "noir", bevel=0.002)
    g.box((0, (ya + yb) / 2, ws_z((ya + yb) / 2) + 0.01), (0.03, (yb - ya) / 2 + 0.03, 0.012), "od2", bevel=0.004)
    # visière et feux de gabarit, gyrophare
    vt = 0.05 * E(1.0)
    g.box((0, Y_ROOF + vt, Z_CAB1 - 0.02), (CAB_X + 0.03, vt, 0.26), "camo", bevel=0.012)
    for k in range(5):
        x = -0.88 + k * 0.44
        g.box((x, Y_ROOF + vt, Z_CAB1 + 0.245), (0.045 * E(0.8), 0.022 * E(0.8), 0.012), "ambre", bevel=0.004)
    g.cyl((0.92, Y_ROOF, 1.20), (0.92, Y_ROOF + 0.06, 1.20), 0.09, "od2", n=16 if g.hi else 8)
    g.cyl((0.92, Y_ROOF + 0.06, 1.20), (0.92, Y_ROOF + 0.20, 1.20), 0.07, "ambre", n=16 if g.hi else 8)
    # portes avant, vitre arrière des places d'équipage, poignées
    for sg in (1, -1):
        VA.door(g, sg, CAB_X, 1.80, 2.64, 1.50, 3.18, (1.88, 2.56, 2.30, 3.10), 1.94, 2.58)
        if g.hi:
            VA.door_seams(g, sg, CAB_X, 1.80, 2.64, 1.50, 3.18)
        xw = sg * (CAB_X + 0.004)
        VA.glass_quad(g, [(xw, 2.40, 0.82), (xw, 2.40, 1.52), (xw, 3.08, 1.52), (xw, 3.08, 0.82)], (sg, 0, 0))
        g.box((sg * (CAB_X + 0.03), 2.30, 1.72), (0.015, 0.36, 0.015), "acier2", bevel=0.004)   # poignée de montée
    # rétroviseurs sur bras
    for sg in (1, -1):
        for ya_, yb_ in ((2.62, 2.74), (3.12, 3.02)):
            g.cyl((sg * CAB_X, ya_, 2.60), (sg * 1.54, yb_, 2.66), 0.016, "acier2", n=6)
        g.box((sg * 1.56, 2.88, 2.66), (0.03, 0.24, 0.12), "od2", bevel=0.01)
        if g.hi:
            g.box((sg * 1.56, 2.88, 2.535), (0.024, 0.22, 0.006), "vitre", bevel=0.002)


def tanks(g):
    """Côté gauche : réservoir cylindrique et ses sangles. Côté droit : coffre à batteries et roue de secours accrochée
    au flanc, sous l'arrière de la cabine (photos : elle se voit derrière la porte, au ras du châssis)."""
    from convoi_tracteur import tire
    x = 0.97
    g.cyl((x, 0.98, 0.70), (x, 0.98, 1.88), 0.29, "od", n=20 if g.hi else 10)
    if g.hi:
        for z in (0.92, 1.66):
            g.cyl((x, 0.98, z - 0.02), (x, 0.98, z + 0.02), 0.296, "acier2", n=20, caps=(False, False))
        g.cyl((x, 1.27, 1.30), (x, 1.31, 1.30), 0.06, "acier2", n=12)                            # bouchon
    g.box((-0.98, 0.98, 1.60), (0.24, 0.26, 0.28), "od", bevel=0.02)                            # coffre à batteries
    if g.hi:
        g.box((-1.225, 1.10, 1.60), (0.006, 0.05, 0.10), "acier2", bevel=0.003)                 # loquet

    def side(p):           # pneu d'axe X, centré sur le flanc droit, sous l'arrière de la cabine
        return (p[0] - 1.02, p[1] + 1.12, p[2] + 0.55)
    tire(g, 0.0, TW * 0.95, R, outer=(-1,), n_lo=18, M=side)
    g.box((-0.70, 1.12, 0.55), (0.10, 0.10, 0.10), "od2")                                       # support


def behind_cab(g):
    """Derrière la cabine : plateau, deux tambours de treuil, échappement vertical, filtre à air."""
    g.box((0, 1.36, -0.30), (1.00, 0.02, 0.84), "tole", skip=("-y",))                    # plateau
    rd = 0.25 * E(0.8)
    yd = 1.62 + rd - 0.25
    for sg in (1, -1):
        x = sg * 0.46
        g.box((x, 1.47, -0.30), (0.26, 0.09, 0.56), "od2", skip=("-y",))                 # bâti
        g.cyl((x, yd, 0.20), (x, yd, -0.80), rd, "acier", n=20 if g.hi else 8)
        for z in (0.22, -0.82):
            g.cyl((x, yd, z - 0.02), (x, yd, z + 0.02), rd + 0.08, "od2", n=20 if g.hi else 8)
        if g.hi:                                                                          # spires du câble
            for k in range(9):
                z = 0.15 - k * 0.11
                g.cyl((x, yd, z - 0.012), (x, yd, z + 0.012), rd + 0.012, "acier2", n=20, caps=(False, False))
    # échappement vertical (coin droit) et filtre à air (coin gauche), contre l'arrière de la cabine
    g.cyl((-1.06, 1.45, 0.40), (-1.06, 3.70, 0.40), 0.07, "acier2", n=12 if g.hi else 6, caps=(False, True))
    g.box((-1.06, 2.50, 0.40), (0.10, 0.46, 0.10), "od2", bevel=0.01)
    g.cyl((1.02, 1.45, 0.36), (1.02, 2.62, 0.36), 0.17, "od2", n=16 if g.hi else 8)
    g.cyl((1.02, 2.62, 0.36), (1.02, 2.70, 0.36), 0.12, "od2", n=16 if g.hi else 8)


def rear(g):
    """Ailes du groupe arrière, sellette, traverse et feux arrière, bavettes."""
    for sg in (1, -1):
        g.box((sg * 1.06, 1.36, -2.20), (0.24, 0.022, 2.12), "od2", skip=("-y",))
        g.box((sg * 1.06, 1.25, -0.08), (0.24, 0.11, 0.012), "od2")
        g.box((sg * 1.00, 0.58, Z_REAR + 0.02), (0.24, 0.32, 0.008), "noir")             # bavettes
    g.box((0, 1.34, -2.60), (0.82, 0.02, 1.80), "tole", skip=("-y",))                    # plancher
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


def mission_load(g):
    """Version B : ce que porte un convoi en route."""
    # jerricans derrière la cabine, à gauche, sur leur râtelier
    for k in range(4):
        z = -0.20 - k * 0.20
        g.box((1.02, 1.62, z), (0.085, 0.24, 0.08), "od", bevel=0.012)
        if g.hi:
            g.box((1.02, 1.89, z), (0.05, 0.03, 0.05), "od2", bevel=0.006)
    g.box((1.02, 1.40, -0.50), (0.12, 0.02, 0.40), "acier2")
    # filet de camouflage roulé sur la visière et le toit, sangles
    g.cyl((-1.05, Y_ROOF + 0.20, 1.55), (1.05, Y_ROOF + 0.20, 1.55), 0.17, "od2", n=16 if g.hi else 8)
    g.cyl((-1.05, Y_ROOF + 0.18, 1.10), (1.05, Y_ROOF + 0.18, 1.10), 0.15, "od", n=16 if g.hi else 8)
    if g.hi:
        for x in (-0.7, 0.0, 0.7):
            g.cyl((x - 0.03, Y_ROOF + 0.20, 1.55), (x + 0.03, Y_ROOF + 0.20, 1.55), 0.175, "noir", n=16,
                  caps=(False, False))
    # caisses de munitions et coffre sur le plateau, à droite
    for k, z in enumerate((-0.32, -0.62)):
        g.box((-1.00, 1.52, z), (0.16, 0.13, 0.11), "od2", bevel=0.01)
    g.box((-0.98, 1.56, -0.98), (0.20, 0.18, 0.16), "od", bevel=0.015)
    # chaînes d'arrimage enroulées sur le plancher arrière
    for sx in (0.55, -0.55):
        g.cyl((sx, 1.36, -3.90), (sx, 1.42, -3.90), 0.16, "chaine", n=14 if g.hi else 8)


def build_body(g):
    chassis(g)
    bumper(g)
    nose(g)
    fenders(g)
    cab(g)
    tanks(g)
    behind_cab(g)
    rear(g)
    # 13/12/2026 : l'essieu du milieu du groupe arrière n'a pas de roue physique (le jeu n'en prend que quatre) ; il est
    # dessiné dans la caisse, fixe, comme les essieux 2 et 4 de la M1000. Sans lui, le jeu montrait un trou entre les
    # deux essieux qui tournent.
    build_axle(g, R, Z_AXLES[2])
    if VARIANT == "B":
        mission_load(g)


def build_decals(g):
    """Pochoirs (modèle détaillé seulement) : « U.S. ARMY » sur le pare-chocs, numéro d'unité, étoile sur les portes."""
    zf = Z_FRONT + 0.003
    # vu de face, la gauche du lecteur est la droite du camion (-X) : on écrit vers +X
    g.text("U.S. ARMY", (-0.27, 0.66, zf), (1, 0, 0), (0, -1, 0), 0.07, (0, 0, 1))
    g.text("3-69", (-1.12, 0.90, zf), (1, 0, 0), (0, -1, 0), 0.05, (0, 0, 1))
    g.text("HQ 12", (0.82, 0.90, zf), (1, 0, 0), (0, -1, 0), 0.05, (0, 0, 1))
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
