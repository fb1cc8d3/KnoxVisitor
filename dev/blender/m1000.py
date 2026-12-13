"""Semi-remorque porte-char M1000 (1993), refaite d'après des photos de la vraie remorque (13/12/2026, refonte du
convoi : docs/het.md). Elle va avec le tracteur M1070A0 de m1070.py, version B « En mission » (choisie le 13/12/2026).

Photos regardées (Wikimedia Commons, domaine public sauf mention) : profil à vide attelée à un M1070 (« The 257th TC
conducts Heavy Equipment Transport training », 2015), trois-quarts arrière à vide (« APS-2 Convoy preparation »,
2020), col de cygne de trois-quarts arrière (« Watch out here comes a HET », 2015), profils chargés (char, véhicule
NBC). Ce qu'elles montrent :
  - un **col de cygne** haut et court posé sur la sellette, avec, dessus, une roue de secours debout à l'avant et un
    **cadre tubulaire** ; il plonge à pic vers le tablier, porté par deux gros vérins sur ses flancs ;
  - un **tablier plat** de 3,05 m de large, dessus à 43 pouces (1,10 m), long d'environ 10,5 m ;
  - **cinq lignes d'essieux** également espacées sous le tablier, à petites roues jumelées (40 pneus en tout) ;
  - à l'arrière, **deux rampes relevées** presque debout, aux bords du tablier, et une barre de feux.
Cotes publiques : 15,8 m hors tout, tablier 3,05 m, dessus du tablier 1,10 m. Rien n'est copié d'un modèle existant :
les formes sont reconstruites ici, sans marque ni logo.

Chargement : la moitié B de la soucoupe sur ses cales, sous quatre chaînes, et la cage aux trois chapeaux (0.2.1)
derrière elle. docs/het.md dit la moitié B « sanglée en travers » ; en travers, ses 6,09 m dépassent le tablier de
1,5 m de chaque côté : les deux sens sont proposés (configure(..., travers=True)).

Trois versions à faire choisir (configure) :
  A « Fidèle »            la remorque des photos, avec son chargement ;
  B « En mission »        A et ce que porte un convoi en route, comme le tracteur B : caisse à outils, jerricans et
                          filet roulé sur le col, caisses de munitions et sacs de sable sur le tablier ;
  C « Lisible en jeu »    mêmes proportions, traits accentués pour la vue lointaine du jeu (rampes, cadre, chaînes,
                          feux, plaque).

Repère du script : mètres, +X à gauche, +Y en haut, +Z vers l'avant, origine au sol au milieu de la remorque. Le
pivot d'attelage (dessous du col) est en z KINGPIN_Z, y KINGPIN_Y ; écart avec la sellette du M1070 : 9 cases.

    blender -b --factory-startup -P dev/blender/m1000.py      construit A, B et C, imprime triangles, boîtes et
                                                              le contrôle du col en virage
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import convoi_commun as C  # noqa: E402

VARIANT = "A"
VARIANTS = {"A": "Fidèle", "B": "En mission", "C": "Lisible en jeu"}
TRAVERS = False                         # moitié B en travers (6,09 m de large) au lieu d'en long

# ------------------------------------------------------------------ cotes
Z_FRONT, Z_REAR = 7.70, -8.10           # 15,8 m hors tout
KINGPIN_Z, KINGPIN_Y = 6.95, 1.55       # pivot : 9,00 cases devant la sellette du M1070 (z -2,05), dessus à 1,55
HALF = 1.525                            # tablier : 3,05 m
DECK_Y, DECK_B = 1.10, 0.80             # dessus et dessous du tablier
Z_DECK0 = 2.60                          # avant du tablier (pied du col)
NECK_Y = 2.10                           # dessus du col
Z_NECK1 = 4.40                          # arrière du haut du col (puis la pente)
Z_NARROW = 6.30                         # devant ce z, le col se rétrécit (passage des treuils du M1070 en virage)
NECK_X, NECK_XN = 1.20, 0.95            # demi-largeurs du col et de son avant
R, TW, GAP = 0.40, 0.20, 0.03           # pneus de la remorque : rayon, largeur, écart des jumelés
X_OUT = 1.385                           # milieu d'une paire jumelée : flanc extérieur à 1,60
Z_AXLES = (1.00, -0.80, -2.60, -4.40, -6.20)   # cinq lignes, 1,80 m d'écart
# Roues physiques (4 au plus) : la 1re ligne (une paire jumelée par côté), la 3e et la 5e (lignes entières) ;
# les lignes 2 et 4 sont dans la caisse (elles ne tournent pas).
PHYS = {
    "FrontLeft": (X_OUT, Z_AXLES[0], "Wheel", 0.0),
    "FrontRight": (-X_OUT, Z_AXLES[0], "Wheel", 0.0),
    "RearLeft": (X_OUT, Z_AXLES[2], "Axle", -X_OUT),
    "RearRight": (-X_OUT, Z_AXLES[4], "Axle", X_OUT),
}
STATIC_AXLES = (Z_AXLES[1], Z_AXLES[3])
HB_Y0 = DECK_Y + 0.14                   # dessus des cales
HB_Z = -0.65                            # milieu de la moitié B en long (de z 2,40 à -3,70)
HB_ZT = -1.05                           # milieu de la moitié B en travers
CAGE_Z = -5.70
RAMP_Z = Z_REAR + 0.12                  # charnière des rampes


def configure(v, travers=False):
    global VARIANT, TRAVERS
    if v not in VARIANTS:
        raise SystemExit("version M1000 inconnue : %s (A, B, C)" % v)
    VARIANT, TRAVERS = v, bool(travers)


def E(k=1.0):
    """Facteur d'accent de la version C (k : force de l'accent pour cette pièce)."""
    return 1.0 + (0.30 * k if VARIANT == "C" else 0.0)


def mv(dx=0.0, dy=0.0, dz=0.0):
    return lambda p: (p[0] + dx, p[1] + dy, p[2] + dz)


# ------------------------------------------------------------------ roues
def dual(g, xc, M=None, n_lo=12):
    """Paire jumelée centrée en x = xc (flanc extérieur visible des deux côtés : le même modèle sert à gauche et à
    droite)."""
    from convoi_tracteur import tire
    d = (TW + GAP) / 2
    tire(g, xc + d, TW, R, outer=(1,), n_lo=n_lo, M=M)
    tire(g, xc - d, TW, R, outer=(-1,), n_lo=n_lo, M=M)


def build_wheel(g):
    dual(g, 0.0)


def axle_line(g, M=None):
    """Une ligne d'essieux : paires jumelées extérieures, deux demi-essieux oscillants, leur pivot."""
    T = M or (lambda p: p)
    for s in (1, -1):
        dual(g, s * X_OUT, M=M)
    inner = X_OUT - TW - GAP / 2 - 0.01
    g.cyl(T((-inner, 0, 0)), T((inner, 0, 0)), 0.075, "acier2", n=12 if g.hi else 6, caps=(False, False))
    g.box(T((0, 0.22, 0)), (0.30, 0.16, 0.16), "od2", skip=("-y",))                  # pivot d'oscillation
    if g.hi:
        for s in (1, -1):                                                              # paires intérieures (cachées)
            dual(g, s * 0.62, M=M)


def build_axle(g):
    axle_line(g)


# ------------------------------------------------------------------ caisse
def neck(g):
    """Col de cygne : haut du col (avant rétréci), pente à pic vers le tablier, vérins, pivot."""
    top = {"+y": "tole"}
    g.box((0, (KINGPIN_Y + NECK_Y) / 2, (Z_NARROW + Z_FRONT) / 2), (NECK_XN, (NECK_Y - KINGPIN_Y) / 2,
          (Z_FRONT - Z_NARROW) / 2), "camo", skip=("-y", "-z"), mats=top, bevel=0.04)
    g.box((0, (KINGPIN_Y + NECK_Y) / 2, (Z_NECK1 + Z_NARROW) / 2), (NECK_X, (NECK_Y - KINGPIN_Y) / 2,
          (Z_NARROW - Z_NECK1) / 2), "camo", skip=("-y",), mats=top, bevel=0.03)
    prof = [(Z_NECK1, NECK_Y), (Z_DECK0, DECK_Y), (Z_DECK0, DECK_B), (3.20, DECK_B), (Z_NECK1, KINGPIN_Y)]
    g.prism_x(prof, -NECK_XN, NECK_XN, "camo", skip_edges=(1, 4), mats={0: "tole"})
    # vérins sur les flancs de la pente (tige brillante en haut)
    for s in (1, -1):
        x = s * (NECK_XN + 0.11)
        g.cyl((x, DECK_Y + 0.05, Z_DECK0 + 0.35), (x, 1.62, 3.85), 0.10 * E(0.5), "od2", n=12 if g.hi else 6)
        g.cyl((x, 1.62, 3.85), (x, 1.92, 4.32), 0.05, "acier", n=10 if g.hi else 5, caps=(False, True))
    if g.hi:
        g.cyl((0, KINGPIN_Y - 0.05, KINGPIN_Z), (0, KINGPIN_Y, KINGPIN_Z), 0.06, "acier", n=12)      # pivot
        g.box((0, KINGPIN_Y + 0.01, KINGPIN_Z), (0.60, 0.012, 0.60), "graisse")                     # plaque
        for s in (1, -1):                                                                            # flexibles
            g.cyl((s * 0.55, 1.62, Z_NECK1 - 0.05), (s * 0.55, DECK_Y + 0.02, Z_DECK0 + 0.10), 0.018, "noir", n=6)
    # feux de gabarit à l'avant du col
    e = E(1.0)
    for s in (1, -1):
        g.box((s * (NECK_XN - 0.08), NECK_Y - 0.08, Z_FRONT + 0.01), (0.055 * e, 0.03 * e, 0.012), "ambre",
              bevel=0.004)


def neck_top(g):
    """Sur le col : roue de secours debout à l'avant, sur son support ; cadre tubulaire."""
    from convoi_tracteur import tire
    tire(g, 0.45, TW + 0.02, R, outer=(1, -1), n_lo=12, M=mv(0, NECK_Y + R + 0.02, 7.10))
    g.box((0.45, NECK_Y + 0.10, 7.10), (0.16, 0.10, 0.22), "od2", skip=("-y",), bevel=0.01)
    t = 0.045 * E(0.8)                                                    # demi-côté des tubes
    zf, zb, yt = 5.40, 4.75, NECK_Y + 1.05 * E(0.3)
    for s in (1, -1):
        x = s * 0.88
        g.box((x, (NECK_Y + yt) / 2, zf), (t, (yt - NECK_Y) / 2, t), "od2", skip=("-y",), bevel=0.01)
        a, b = (x, yt, zf), (x, NECK_Y, zb)                               # jambe de force en arrière
        g.cyl(a, b, t * 1.05, "od2", n=8 if g.hi else 4, caps=(False, False))
    for y in (yt, NECK_Y + 0.55):
        g.box((0, y, zf), (0.88 + t, t, t), "od2", bevel=0.01)


def deck(g):
    """Tablier, poutres dessous, bords à poches de ridelles et anneaux d'arrimage."""
    zc, hz = (Z_DECK0 + Z_REAR) / 2, (Z_DECK0 - Z_REAR) / 2
    g.box((0, (DECK_Y + DECK_B) / 2, zc), (HALF, (DECK_Y - DECK_B) / 2, hz), "camo", skip=("-y",),
          mats={"+y": "tole"}, bevel=0.03)
    for s in (1, -1):
        g.box((s * 0.52, 0.64, zc - 0.10), (0.12, 0.16, hz - 0.40), "od2", skip=("-y",))
    if g.hi:
        n = 11
        for k in range(n):
            z = Z_DECK0 - 0.45 - k * (Z_DECK0 - Z_REAR - 0.9) / (n - 1)
            for s in (1, -1):
                g.box((s * (HALF + 0.015), DECK_Y - 0.10, z), (0.015, 0.07, 0.06), "od2", bevel=0.004)
                g.cyl((s * (HALF - 0.04), DECK_Y + 0.004, z - 0.12), (s * (HALF - 0.04), DECK_Y + 0.004, z + 0.12),
                      0.018, "acier2", n=6)
        for s in (1, -1):                                                 # feux de gabarit latéraux
            for z in (Z_DECK0 - 0.2, -2.7, Z_REAR + 0.4):
                g.box((s * (HALF + 0.004), DECK_Y - 0.06, z), (0.003, 0.02, 0.04), "ambre")
    for z in STATIC_AXLES:                                                # lignes 2 et 4 (fixes)
        axle_line(g, M=mv(0, R, z))


def rear(g):
    """Barre de feux, plaque OVERSIZE LOAD, rampes relevées et leurs ressorts, fanions."""
    e = E(1.0)
    g.box((0, 0.70, Z_REAR + 0.05), (1.60, 0.10, 0.05), "od2", bevel=0.015)
    for s in (1, -1):
        side = "L" if s > 0 else "R"
        g.box((s * 1.36, 0.70, Z_REAR - 0.004), (0.08 * e, 0.045 * e, 0.01), "feu", zones={"-z": "tail_" + side})
        g.box((s * 1.18, 0.70, Z_REAR - 0.004), (0.06 * e, 0.045 * e, 0.01), "feu", zones={"-z": "stop_" + side})
    g.box((0, 0.96, Z_REAR - 0.02), (0.62 * e, 0.09 * e, 0.012), "jaune", bevel=0.004)
    h = 2.30 * E(0.4)
    tilt = math.radians(12)

    def M(p):                                                             # penche vers l'arrière autour de la charnière
        dy = p[1] - DECK_Y
        return (p[0], DECK_Y + dy * math.cos(tilt), p[2] - dy * math.sin(tilt))
    for s in (1, -1):
        x = s * 1.05
        g.box((x, DECK_Y + h / 2, RAMP_Z), (0.40, h / 2, 0.05), "camo", skip=("-y",), M=M, bevel=0.02)
        if g.hi:
            for k in range(9):                                            # barreaux antidérapants (face intérieure)
                y = DECK_Y + 0.18 + k * (h - 0.3) / 8
                g.box((x, y, RAMP_Z + 0.06), (0.36, 0.012, 0.012), "acier2", M=M, bevel=0.003)
            g.cyl((x, DECK_Y + 0.02, RAMP_Z + 0.25), (x, DECK_Y + 0.95, RAMP_Z + 0.02), 0.035, "acier2", n=10)
        g.cyl((x - s * 0.36, DECK_Y, RAMP_Z), (x + s * 0.36, DECK_Y, RAMP_Z), 0.05, "od2", n=10 if g.hi else 5)
        # fanion rouge sur un mât court au coin extérieur du haut de la rampe, tourné vers l'intérieur
        fx, fy = x + s * 0.38, DECK_Y + h
        g.cyl(M((fx, fy, RAMP_Z - 0.06)), M((fx, fy + 0.42 * e, RAMP_Z - 0.06)), 0.012, "acier2",
              n=6 if g.hi else 3, caps=(False, False))
        g.quad([M((fx, fy + 0.42 * e, RAMP_Z - 0.065)), M((fx - s * 0.36 * e, fy + 0.42 * e, RAMP_Z - 0.065)),
                M((fx - s * 0.36 * e, fy + 0.12 * e, RAMP_Z - 0.065)), M((fx, fy + 0.12 * e, RAMP_Z - 0.065))],
               (0, 0, -1), "rouge")
        g.quad([M((fx, fy + 0.42 * e, RAMP_Z - 0.055)), M((fx - s * 0.36 * e, fy + 0.42 * e, RAMP_Z - 0.055)),
                M((fx - s * 0.36 * e, fy + 0.12 * e, RAMP_Z - 0.055)), M((fx, fy + 0.12 * e, RAMP_Z - 0.055))],
               (0, 0, 1), "rouge")


# ------------------------------------------------------------------ chargement
def half_b():
    """Triangles de la moitié B dans le repère de la remorque : [(3 points, 3 uv du .x)] ; en long, la coupe (les
    bobines) regarde la gauche (+X) comme sur l'ancienne remorque ; en travers, elle regarde l'avant."""
    from lecture_modeles import read_x
    import convoi_remorque as RE
    v, f, n, nf, uv = read_x(RE.DEMI_B)
    xs = [p[0] for p in v]; zs = [p[2] for p in v]; ymin = min(p[1] for p in v)
    xc = (min(xs) + max(xs)) / 2; zc = (min(zs) + max(zs)) / 2
    if TRAVERS:
        def T(p):
            return (p[0] - xc, p[1] - ymin + HB_Y0, (p[2] - zc) + HB_ZT)
    else:
        def T(p):
            return (p[2] - zc, p[1] - ymin + HB_Y0, -(p[0] - xc) + HB_Z)
    V = [T(p) for p in v]
    tris = []
    for face in f:
        for k in range(1, len(face) - 1):
            ids = (face[0], face[k], face[k + 1])
            tris.append((tuple(V[i] for i in ids), tuple(uv[i] for i in ids)))
    return tris


def chains(g, hb):
    """Cales sous la moitié B, quatre chaînes par-dessus, tendeurs aux points d'arrimage."""
    import convoi_remorque as RE
    hw = 0.022 * E(1.0)
    ya = DECK_Y + 0.04
    if not TRAVERS:
        for dz in (-2.1, -0.2, 1.9):
            g.box((0, DECK_Y + 0.07, HB_Z + dz), (0.92, 0.07, 0.14), "cale", skip=("-y",))
        for dz in (-2.0, -0.7, 0.8, 2.1):
            z = HB_Z + dz
            path = RE.chain_path(hb, z, a=(HALF - 0.06, ya), b=(-HALF + 0.06, ya), maxpts=10 if not g.hi else 40)
            g.ribbon(path, hw, (0, 0, 1), "chaine", (0, 2.0, z))
            for s in (1, -1):
                g.box((s * (HALF - 0.05), ya + 0.06, z), (0.035, 0.08, 0.035), "acier2", skip=("-y",))
        return
    # en travers : cales le long du tablier, chaînes de l'avant à l'arrière (coupe par des plans x = constante)
    for dx in (-1.0, 0.0, 1.0):
        g.box((dx, DECK_Y + 0.07, HB_ZT), (0.14, 0.07, 1.30), "cale", skip=("-y",))
    sw = [(tuple((p[2], p[1], p[0]) for p in P3), U) for P3, U in hb]       # repère échangé x <-> z
    for x in (-1.10, -0.40, 0.40, 1.10):
        za, zb = HB_ZT + 2.05, HB_ZT - 2.05
        path = RE.chain_path(sw, x, a=(za, ya), b=(zb, ya), maxpts=10 if not g.hi else 40)
        path = [(q[2], q[1], q[0]) for q in path]
        g.ribbon(path, hw, (1, 0, 0), "chaine", (x, 2.0, HB_ZT))
        for z in (za, zb):
            g.box((x, ya + 0.06, z), (0.035, 0.08, 0.035), "acier2", skip=("-y",))


def cage(g):
    """La cage aux trois chapeaux (0.2.1, indice muet) derrière la moitié B."""
    import convoi_cage as CG
    keep = (CG.Y0, CG.XC, CG.ZC)
    CG.Y0, CG.XC, CG.ZC = DECK_Y, -0.35, CAGE_Z
    try:
        CG.build_cage(g)
    finally:
        CG.Y0, CG.XC, CG.ZC = keep


def mission_load(g):
    """Version B : le chargement d'un convoi en route, comme sur le tracteur B."""
    # sur le col, derrière la roue de secours : caisse à outils et deux jerricans ; filet roulé derrière le cadre
    g.box((-0.45, NECK_Y + 0.12, 6.75), (0.30, 0.12, 0.42), "od", skip=("-y",), bevel=0.012)
    g.box((-0.45, NECK_Y + 0.245, 6.75), (0.31, 0.008, 0.43), "od2", bevel=0.006)
    for k, z in enumerate((6.05, 5.80)):
        g.box((0.55, NECK_Y + 0.24, z), (0.085, 0.24, 0.08), "od", skip=("-y",), bevel=0.012)
    g.cyl((-0.95, NECK_Y + 0.16, 4.58), (0.95, NECK_Y + 0.16, 4.58), 0.16, "od2", n=16 if g.hi else 8)
    if g.hi:
        for x in (-0.6, 0.0, 0.6):
            g.cyl((x - 0.03, NECK_Y + 0.16, 4.58), (x + 0.03, NECK_Y + 0.16, 4.58), 0.165, "noir", n=16,
                  caps=(False, False))
    # sur le tablier, devant la cage : caisses de munitions ; sacs de sable aux coins arrière
    for y, z in ((DECK_Y + 0.13, -4.55), (DECK_Y + 0.13, -4.95), (DECK_Y + 0.39, -4.75)):
        g.box((0.85, y, z), (0.16, 0.13, 0.11), "od2", skip=("-y",), bevel=0.01)
    for s in (1, -1):
        for dz in (0.0, -0.42):
            g.box((s * 1.20, DECK_Y + 0.09, Z_REAR + 1.15 + dz), (0.20, 0.09, 0.15), "cale",
                  skip=("-y", "+z", "-z"), bevel=0.03)


def build_body(g, hb=None):
    neck(g)
    neck_top(g)
    deck(g)
    rear(g)
    if hb is None:
        hb = half_b()
    chains(g, hb)
    cage(g)
    if VARIANT == "B":
        mission_load(g)


def build_decals(g):
    """Pochoirs : OVERSIZE LOAD sur la plaque (lue de l'arrière), U.S. ARMY sur les flancs du col, numéros d'unité
    sur la barre arrière. Ni marque ni logo."""
    e = E(1.0)
    g.text("OVERSIZE LOAD", (0.55 * e, 1.005 + 0.04 * (e - 1), Z_REAR - 0.033), (-1, 0, 0), (0, -1, 0), 0.095 * e,
           (0, 0, -1), "pochoir")
    for s in (1, -1):
        A = (s * (NECK_X + 0.001), NECK_Y - 0.14, 6.05 if s > 0 else 4.60)
        g.text("U.S. ARMY", A, (0, 0, -s), (0, -1, 0), 0.11, (s, 0, 0), "pochoir_clair")
    g.text("3-69", (0.95, 0.76, Z_REAR - 0.001), (-1, 0, 0), (0, -1, 0), 0.07, (0, 0, -1), "pochoir_clair")
    g.text("HQ 12", (-0.70, 0.76, Z_REAR - 0.001), (-1, 0, 0), (0, -1, 0), 0.07, (0, 0, -1), "pochoir_clair")


# ------------------------------------------------------------------ contrôle du col en virage
def neck_clearance(step=5.0, yaw=80.0):
    """Points du tracteur M1070B au-dessus du dessous du col (y > KINGPIN_Y), hors sellette, que le col balaie pour
    un lacet de -yaw à +yaw : rend (nombre de points dedans, pire enfoncement, lacet du pire)."""
    import m1070
    keep = m1070.VARIANT
    m1070.configure("B")
    gt = C.Geo(False)
    m1070.build_body(gt)
    m1070.configure(keep)
    pts = []
    for P in gt.parts:
        for f, mat, _ in P["faces"]:
            if mat == "graisse":
                continue
            for k in range(1, len(f) - 1):
                a, b, c = f[0], f[k], f[k + 1]
                for i in range(5):
                    for j in range(5 - i):
                        u, v = i / 4, j / 4
                        q = tuple(a[t] + (b[t] - a[t]) * u + (c[t] - a[t]) * v for t in range(3))
                        if q[1] > KINGPIN_Y + 0.005:
                            pts.append(q)
    gn = C.Geo(False)
    neck(gn); neck_top(gn)
    boxes = []
    for P in gn.parts:
        xs = [p[0] for f in P["faces"] for p in f[0]]; ys = [p[1] for f in P["faces"] for p in f[0]]
        zs = [p[2] for f in P["faces"] for p in f[0]]
        if max(zs) > Z_NECK1 - 0.01:                                       # le haut du col et ce qu'il porte
            boxes.append((min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))
    worst, wa, n_in = 0.0, 0.0, 0
    a = -yaw
    while a <= yaw + 1e-9:
        cs, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
        for x, y, z in pts:
            dz = z - m1070.FIFTH_Z
            u = x * cs + dz * sn
            w = -x * sn + dz * cs + KINGPIN_Z
            for x0, x1, y0, y1, z0, z1 in boxes:
                d = min(u - x0, x1 - u, y - y0, y1 - y, w - z0, z1 - w)
                if d > 1e-3:
                    n_in += 1
                    if d > worst:
                        worst, wa = d, a
        a += step
    return n_in, round(worst, 3), wa


def main():
    for v in VARIANTS:
        for tr in (False, True):
            configure(v, tr)
            hb = half_b()
            out = {}
            for name, fn in (("body", lambda g: build_body(g, hb)), ("wheel", build_wheel), ("axle", build_axle)):
                g = C.Geo(False)
                fn(g)
                out[name] = g
            P = [p for P_ in out["body"].parts for f in P_["faces"] for p in f[0]] + [p for P3, _ in hb for p in P3]
            box = [(round(min(p[i] for p in P), 2), round(max(p[i] for p in P), 2)) for i in range(3)]
            print("M1000 %s %s : caisse %d (+ moitié B %d), roue %d, essieu %d ; boîte %s"
                  % (v, "en travers" if tr else "en long", out["body"].tris(), len(hb), out["wheel"].tris(),
                     out["axle"].tris(), box))
    configure("A")
    print("col en virage (-80 à +80°) : points du M1070B dans le col, enfoncement, lacet :", neck_clearance())


if __name__ == "__main__":
    main()
