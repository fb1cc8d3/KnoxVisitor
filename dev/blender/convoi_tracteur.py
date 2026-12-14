"""Le tracteur M-994 (design B « Le lourd ») : caisse, roue avant, essieu arrière. Repère du script (+X gauche,
+Y haut, +Z avant, en cases, sol à y = 0) ; mesures ★ dans convoi_mesures.py. Formes inventées : rien n'est repris
d'un véhicule réel, d'un jeu ou d'un mod.

build_body(g) / build_wheel(g) / build_axle(g) remplissent une Geo (convoi_commun) ; g.hi = modèle détaillé (pour la
cuisson : biseaux, calandre, vitres, poignées, pochoirs, sculptures...) ou modèle léger (le jeu).

0.5 (branche v0.5/esthetique) : STYLE choisit l'aspect de la caisse (convoi.py --style=) ; « actuel » (par défaut) est
le tracteur de la 0.4.0, inchangé ; A, B, C sont les variantes de convoi_tracteur_variantes.py. Roues et essieux :
les mêmes pour tous les styles.
"""
import math
import convoi_mesures as CM
from convoi_commun import add, mul, rot_x  # noqa: F401

R = CM.TRACTOR_R
STYLE = "actuel"


def set_style(style, peinture=None):
    """Règle l'aspect (avant toute construction) : « actuel » ou une variante (convoi_tracteur_variantes.STYLES)."""
    global STYLE
    import convoi_tracteur_variantes as VA
    if style not in VA.STYLES:
        raise SystemExit("style inconnu : %s (styles : %s)" % (style, ", ".join(VA.STYLES)))
    STYLE = style
    return VA.configure(style, peinture)


# ------------------------------------------------------------------ roues (axe X, centrées sur l'origine)
def tire(g, xc, w, r, outer=(1, -1), rim=True, n_lo=16, M=None, rim_k=0.66, rim_mat="od", hub_mat="od2"):
    """Un pneu d'axe X centré en x = xc. outer : flancs visibles (+1 = côté +X). Modèle détaillé : pneu arrondi,
    sculptures, jante creuse, moyeu, écrous.
    14/12/2026 : rim_k = rayon de la jante / rayon du pneu (0,66 : les roues d'avant, inchangées ; le M1070 a de petites
    jantes dans de gros pneus 16.00 R20 : 0,46, photos r06, r08, m14) ; le flanc du pneu descend jusqu'à la jante.
    rim_mat, hub_mat : matières de la jante et du moyeu (« jante » : teinte neutre des trois livrées)."""
    T = M or (lambda p: p)
    if not g.hi:
        P = g.cyl(T((xc - w / 2, 0, 0)), T((xc + w / 2, 0, 0)), r, "pneu", n=n_lo,
                  caps=(-1 in outer, 1 in outer), cap_mat=rim_mat, phase=0.5)
        return P
    n = 36
    kf = rim_k + 0.04           # bas du flanc plat du pneu (0,70 avec la jante de 0,66)
    # bande de roulement et épaules (tour du profil)
    prof = [(-w / 2, r * kf), (-w / 2, r * 0.86), (-w / 2 + 0.02, r * 0.965), (-w / 2 + 0.05, r), (w / 2 - 0.05, r),
            (w / 2 - 0.02, r * 0.965), (w / 2, r * 0.86), (w / 2, r * kf)]
    P = g.part(0.0)
    for i in range(n):
        a0 = 2 * math.pi * i / n; a1 = 2 * math.pi * (i + 1) / n
        for k in range(len(prof) - 1):
            (xa, ra), (xb, rb) = prof[k], prof[k + 1]
            q = [T((xc + xa, ra * math.sin(a0), ra * math.cos(a0))), T((xc + xb, rb * math.sin(a0), rb * math.cos(a0))),
                 T((xc + xb, rb * math.sin(a1), rb * math.cos(a1))), T((xc + xa, ra * math.sin(a1), ra * math.cos(a1)))]
            am = (a0 + a1) / 2
            g.face(P, q, sub3(T((xc, (ra + rb) * math.sin(am), (ra + rb) * math.cos(am))), T((xc, 0, 0))), "pneu")
    # sculptures (blocs en chevrons, en quinconce)
    nl = 22
    for i in range(nl):
        for s in (-1, 1):
            a = 2 * math.pi * (i + (0.25 if s > 0 else 0.75)) / nl
            x0, x1 = (0.02, w / 2 - 0.035) if s > 0 else (-w / 2 + 0.035, -0.02)
            ca, sa = math.cos(a), math.sin(a)
            g.box((0, 0, 0), (0.5 * (x1 - x0), 0.006, 0.028), "pneu", skip=("-y",), bevel=0.003,
                  M=lambda p, ca=ca, sa=sa, xm=xc + (x0 + x1) / 2: T((p[0] + xm, (r + p[1]) * ca - p[2] * sa, (r + p[1]) * sa + p[2] * ca)))
    if not rim:
        return P
    for s in outer:
        xf = xc + s * w / 2
        # flanc (anneau) puis jante creuse, moyeu, écrous
        disc(g, T, xf - s * 0.005, r * kf, r * rim_k, s, "pneu")
        disc(g, T, xf - s * 0.035, r * rim_k, 0.0, s, rim_mat)
        g.cyl(T((xf - s * 0.035, 0, 0)), T((xf + s * 0.005, 0, 0)), r * 0.24, hub_mat, n=16, caps=(False, True) if s > 0 else (True, False))
        g.cyl(T((xf + s * 0.005, 0, 0)), T((xf + s * 0.02, 0, 0)), r * 0.10, "acier2", n=12, caps=(False, True) if s > 0 else (True, False))
        for k in range(8):
            a = 2 * math.pi * k / 8
            c = (r * 0.17 * math.sin(a), r * 0.17 * math.cos(a))
            g.cyl(T((xf - s * 0.005, c[0], c[1])), T((xf + s * 0.012, c[0], c[1])), 0.014, "acier2", n=6,
                  caps=(False, True) if s > 0 else (True, False))
        # bord de jante
        ring(g, T, xf - s * 0.03, r * rim_k, r * (rim_k - 0.04), s, rim_mat)
    return P


def sub3(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def disc(g, T, x, r0, r1, s, mat, n=36):
    P = g.part(0.0)
    for i in range(n):
        a0 = 2 * math.pi * i / n; a1 = 2 * math.pi * (i + 1) / n
        if r1 > 0:
            q = [T((x, r0 * math.sin(a0), r0 * math.cos(a0))), T((x, r0 * math.sin(a1), r0 * math.cos(a1))),
                 T((x, r1 * math.sin(a1), r1 * math.cos(a1))), T((x, r1 * math.sin(a0), r1 * math.cos(a0)))]
        else:
            q = [T((x, r0 * math.sin(a0), r0 * math.cos(a0))), T((x, r0 * math.sin(a1), r0 * math.cos(a1))), T((x, 0, 0))]
        g.face(P, q, sub3(T((x + s, 0, 0)), T((x, 0, 0))), mat)


def ring(g, T, x, r0, r1, s, mat="od", n=36):
    """Lèvre de jante : petit anneau en relief."""
    P = g.part(0.0)
    for i in range(n):
        a0 = 2 * math.pi * i / n; a1 = 2 * math.pi * (i + 1) / n
        for (ra, xa), (rb, xb) in (((r0, x), (r0, x + s * 0.02)), ((r0, x + s * 0.02), (r1, x + s * 0.02))):
            q = [T((xa, ra * math.sin(a0), ra * math.cos(a0))), T((xb, rb * math.sin(a0), rb * math.cos(a0))),
                 T((xb, rb * math.sin(a1), rb * math.cos(a1))), T((xa, ra * math.sin(a1), ra * math.cos(a1)))]
            am = (a0 + a1) / 2
            out = (s * 0.3, math.sin(am), math.cos(am))
            g.face(P, q, sub3(T(out), T((0, 0, 0))), mat)


def build_wheel(g):
    """Roue avant simple, jante des deux côtés (même modèle à gauche et à droite)."""
    if STYLE.startswith("M1070"):         # 13/12/2026 : le M1070A0 d'après les photos (m1070.py)
        import m1070
        return m1070.build_wheel(g)
    if STYLE == "HET":                    # 13/12/2026 : la roue du M1070 (rayon 0,62)
        import het_tracteur
        return het_tracteur.build_wheel(g)
    tire(g, 0.0, CM.TRACTOR_FRONT_W, R, outer=(1, -1), n_lo=22)   # 12/12/2026 : silhouette plus ronde


def build_axle(g):
    """Essieu arrière entier : une paire jumelée de chaque côté (x = +-0,80), tube et nez de pont (axe X)."""
    if STYLE.startswith("M1070"):
        import m1070
        return m1070.build_axle(g)
    if STYLE == "HET":
        import het_tracteur
        return het_tracteur.build_axle(g)
    w, gap, tr = CM.TRACTOR_DUAL_W, CM.DUAL_GAP, CM.TRACTOR_TRACK
    for s in (1, -1):
        tire(g, s * (tr + (w + gap) / 2), w, R, outer=(s,), n_lo=22)
        tire(g, s * (tr - (w + gap) / 2), w, R, outer=(), rim=False, n_lo=22)
    inner = tr - w - gap / 2 - 0.01
    g.cyl((-inner, 0, 0), (inner, 0, 0), 0.07, "acier2", n=6 if not g.hi else 16, caps=(False, False))
    g.cyl((-0.16, 0, 0), (0.16, 0, 0), 0.17, "od2", n=8 if not g.hi else 24)
    if g.hi:
        g.cyl((-0.17, 0, 0), (-0.16, 0, 0), 0.18, "od2", n=24)     # brides
        g.cyl((0.16, 0, 0), (0.17, 0, 0), 0.18, "od2", n=24)


# ------------------------------------------------------------------ caisse
def build_body(g):
    if STYLE != "actuel":
        import convoi_tracteur_variantes as VA
        return VA.build_body(g)
    hi = g.hi
    n6 = 16 if hi else 6
    n8 = 24 if hi else 8
    # ---- châssis : longerons, traverse arrière, pare-chocs, treuil, crochets
    for sx in (1, -1):
        g.box((sx * 0.38, 0.66, -0.05), (0.07, 0.10, 3.10), "od2", skip=("-y",))
    g.box((0, 0.66, -3.10), (0.50, 0.06, 0.05), "od2", skip=("-y",))
    g.box((0, 0.68, 3.08), (1.00, 0.16, 0.12), "od2", skip=("-y",))
    g.cyl((-0.34, 0.66, 3.25), (0.34, 0.66, 3.25), 0.09, "acier2", n=n6)
    for sg in (1, -1):
        g.box((sg * 0.62, 0.62, 3.24), (0.05, 0.05, 0.05), "acier2", skip=("-y",))
    # ---- capot à nez plat (profil x, y, arêtes du dessus chanfreinées)
    g.prism_z([(-0.72, 0.84), (0.72, 0.84), (0.72, 1.62), (0.64, 1.70), (-0.64, 1.70), (-0.72, 1.62)], 1.20, 3.00,
              "camo", skip_edges=(0,), caps=(False, True), zones={2: "hood", 3: "hood", 4: "hood"})
    # ---- pare-buffle
    for sx in (-0.45, 0.45):
        g.box((sx, 1.22, 3.10), (0.035, 0.40, 0.035), "od2", skip=("-y",))
    g.box((0, 1.58, 3.10), (0.50, 0.035, 0.035), "od2")
    # ---- ailes avant (profil en L : bloc des phares + dessus de l'aile) et boîtiers de phares
    for sg in (1, -1):
        x0, x1 = (0.69, 1.03) if sg > 0 else (-1.03, -0.69)
        g.prism_x([(3.03, 0.84), (3.03, 1.12), (2.97, 1.16), (1.36, 1.16), (1.28, 1.10), (2.78, 1.10), (2.80, 0.84)],
                  x0, x1, "camo", skip_edges=(4, 6), caps=(sg < 0, sg > 0))
        g.box((sg * 0.86, 1.25, 2.96), (0.14, 0.10, 0.07), "camo", skip=("-y",))
    # ---- cabine (arêtes du toit chanfreinées)
    g.prism_z([(-0.94, 1.00), (0.94, 1.00), (0.94, 2.16), (0.86, 2.24), (-0.86, 2.24), (-0.94, 2.16)], -0.30, 1.20,
              "camo", skip_edges=(0,))
    g.box((0, 2.21, 1.27), (0.86, 0.015, 0.07), "od2")                       # pare-soleil
    # ---- rétroviseurs
    for sg in (1, -1):
        g.box((sg * 1.03, 1.80, 1.22), (0.025, 0.17, 0.08), "od2")
        g.cyl((sg * 0.94, 1.80, 1.22), (sg * 1.005, 1.80, 1.22), 0.012, "od2", n=4 if not hi else 8, caps=(False, False))
    # ---- marchepieds (devant les réservoirs)
    for sg in (1, -1):
        if hi:
            for yy in (0.79, 0.93):
                g.box((sg * 0.90, yy, 1.08), (0.10, 0.012, 0.10), "tole", skip=("-y",))
            for zz in (0.985, 1.175):
                g.box((sg * 0.90, 0.86, zz), (0.10, 0.10, 0.006), "od2")
        else:
            g.box((sg * 0.90, 0.86, 1.08), (0.10, 0.10, 0.10), "od2", skip=("-y",))
    # ---- gyrophare (gauche, éteint)
    g.cyl((0.55, 2.24, 0.90), (0.55, 2.36, 0.90), 0.07, "ambre", n=n6, caps=(False, True))
    # ---- prise d'air (droite) et échappement (gauche)
    g.cyl((-0.88, 1.16, 1.32), (-0.88, 2.45, 1.32), 0.09, "od", n=n6, caps=(False, False))
    g.box((-0.88, 2.50, 1.32), (0.12, 0.05, 0.12), "od2", skip=("-y",))
    g.cyl((0.82, 1.00, -0.42), (0.82, 2.55, -0.42), 0.065, "acier2", n=16 if hi else 8, caps=(False, True))
    g.box((0.895, 1.70, -0.42), (0.012, 0.40, 0.09), "acier", skip=("-y",))
    # ---- coffres, support et roue de secours, réservoirs
    for sg in (1, -1):
        g.box((sg * 0.70, 1.12, -0.72), (0.22, 0.12, 0.22), "od", skip=("-y",))
        g.cyl((sg * 0.76, 0.74, 0.0), (sg * 0.76, 0.74, 0.92), 0.20, "od", n=24 if hi else 10)
        g.cyl((sg * 0.55, 0.78, -0.95), (sg * 0.55, 0.78, -0.55), 0.10, "od2", n=n6)      # réservoirs d'air
    g.box((-0.76, 0.80, -0.20), (0.16, 0.14, 0.14), "od", skip=("-y",))                   # coffre à batteries (droite)
    g.box((0, 1.03, -0.70), (0.30, 0.06, 0.16), "od2", skip=("-y",))
    tire(g, 0.0, 0.36, R, outer=(1, -1), n_lo=12,
         M=lambda p: (p[2], p[1] + 1.55, -p[0] - 0.70))          # debout derrière la cabine, axe Z
    # ---- plancher, sellette, ailes arrière, bavettes, feux arrière
    g.box((0, 0.875, -1.95), (0.62, 0.105, 1.10), "od2", skip=("-y",), mats={"+y": "tole"})
    g.cyl((0, 0.98, CM.FIFTH_Z), (0, CM.FIFTH_Y, CM.FIFTH_Z), 0.42, "graisse", n=n8, caps=(False, True))
    for sg in (1, -1):
        g.box((sg * 0.86, 1.08, -1.88), (0.22, 0.02, 0.95), "od2", skip=("-y",))
        g.box((sg * 0.86, 0.62, -2.98), (0.20, 0.30, 0.01), "noir", skip=("-y",))
        g.box((sg * 0.52, 0.72, -3.16), (0.10, 0.06, 0.03), "od2", skip=("-y",))
    if hi:
        details(g)


def details(g):
    """Ce qui n'existe que dans le modèle détaillé (cuit dans la texture)."""
    # calandre : fond sombre, cadre, barreaux
    g.quad([(-0.60, 0.92, 3.003), (0.60, 0.92, 3.003), (0.60, 1.55, 3.003), (-0.60, 1.55, 3.003)], (0, 0, 1), "noir")
    for k in range(11):
        g.box((-0.55 + 0.11 * k, 1.235, 3.012), (0.016, 0.305, 0.010), "od2", bevel=0.004)
    for c, h in (((0, 1.565, 3.012), (0.62, 0.02, 0.012)), ((0, 0.905, 3.012), (0.62, 0.02, 0.012)),
                 ((0.61, 1.235, 3.012), (0.02, 0.33, 0.012)), ((-0.61, 1.235, 3.012), (0.02, 0.33, 0.012))):
        g.box(c, h, "camo", bevel=0.005)
    # capot : ouïes sur les côtés, charnière
    for sg in (1, -1):
        x = sg * 0.7205
        g.quad([(x, 1.22, 1.30), (x, 1.22, 1.62), (x, 1.56, 1.62), (x, 1.56, 1.30)], (sg, 0, 0), "noir")
        for k in range(6):
            g.box((sg * 0.727, 1.25 + 0.055 * k, 1.46), (0.006, 0.012, 0.15), "camo", bevel=0.003)
    g.box((0, 1.725, 1.24), (0.70, 0.006, 0.02), "od2", bevel=0.003)
    # boulons du pare-chocs
    for x in (-0.85, -0.25, 0.25, 0.85):
        g.box((x, 0.58, 3.205), (0.018, 0.018, 0.006), "acier2", bevel=0.003)
    # coffre à batteries : couvercle et fermoirs
    g.box((-0.76, 0.945, -0.20), (0.165, 0.006, 0.145), "od", bevel=0.003)
    for zz in (-0.28, -0.12):
        g.box((-0.922, 0.86, zz), (0.004, 0.03, 0.02), "acier2", bevel=0.002)
    # phares (glaces, cerclages), clignotants
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        g.cyl((sg * 0.88, 1.25, 3.03), (sg * 0.88, 1.25, 3.042), 0.085, "od2", n=24, caps=(False, True))
        g.cyl((sg * 0.88, 1.25, 3.042), (sg * 0.88, 1.25, 3.048), 0.072, "phare", n=24, caps=(False, True), zone="head_" + side)
        g.box((sg * 0.755, 1.25, 3.034), (0.022, 0.05, 0.005), "ambre", bevel=0.003)
    # cabine : portes, vitres, poignées, charnières, pare-brise, lunette, feux de toit, essuie-glaces
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        x = sg * 0.94
        g.box((sg * 0.946, 1.60, 0.61), (0.006, 0.55, 0.51), "camo", bevel=0.004,
              zones={k: "door_" + side for k in ("+x", "-x", "+y", "-y", "+z", "-z")})
        g.quad([(sg * 0.9535, 1.62, 0.20), (sg * 0.9535, 1.62, 1.02), (sg * 0.9535, 2.10, 1.02), (sg * 0.9535, 2.10, 0.20)],
               (sg, 0, 0), "vitre", zone="win_" + side)
        for c, h in (((sg * 0.955, 2.115, 0.61), (0.004, 0.015, 0.43)), ((sg * 0.955, 1.605, 0.61), (0.004, 0.015, 0.43)),
                     ((sg * 0.955, 1.86, 1.035), (0.004, 0.26, 0.015)), ((sg * 0.955, 1.86, 0.185), (0.004, 0.26, 0.015))):
            g.box(c, h, "noir", bevel=0.002, zones={k: "door_" + side for k in ("+x", "-x", "+y", "-y", "+z", "-z")})
        g.box((sg * 0.957, 1.52, 0.24), (0.006, 0.014, 0.06), "acier2", bevel=0.003,
              zones={k: "door_" + side for k in ("+x", "+y", "+z", "-z")})
        for yy in (1.25, 1.95):
            g.box((sg * 0.955, yy, 1.10), (0.008, 0.04, 0.018), "od2", bevel=0.003)
        # poignée de montée derrière la porte
        g.cyl((sg * 0.965, 1.15, 0.03), (sg * 0.965, 1.75, 0.03), 0.012, "acier2", n=8)
    for x0, x1 in ((0.05, 0.86), (-0.86, -0.05)):
        g.quad([(x0, 1.66, 1.2035), (x1, 1.66, 1.2035), (x1, 2.15, 1.2035), (x0, 2.15, 1.2035)], (0, 0, 1), "vitre", zone="windshield")
    for c, h in (((0, 1.905, 1.206), (0.05, 0.25, 0.005)), ((0, 1.648, 1.206), (0.87, 0.012, 0.005)),
                 ((0, 2.162, 1.206), (0.87, 0.012, 0.005))):
        g.box(c, h, "noir", bevel=0.002)
    for sx in (-0.45, 0.45):
        g.box((sx, 1.69, 1.212), (0.28, 0.006, 0.006), "noir", bevel=0.002)
    g.quad([(-0.45, 1.75, -0.3035), (-0.45, 2.08, -0.3035), (0.45, 2.08, -0.3035), (0.45, 1.75, -0.3035)], (0, 0, -1), "vitre")
    for sx in (-0.30, 0.0, 0.30):
        g.box((sx, 2.25, 1.15), (0.04, 0.012, 0.02), "ambre", bevel=0.004)
    g.box((0, 2.243, 0.45), (0.82, 0.004, 0.66), "camo", bevel=0.003)        # panneau de toit
    # rétroviseurs : glaces
    for sg in (1, -1):
        g.quad([(sg * 1.01, 1.65, 1.1395), (sg * 1.05, 1.65, 1.1395), (sg * 1.05, 1.95, 1.1395), (sg * 1.01, 1.95, 1.1395)],
               (0, 0, -1), "vitre")
    # gyrophare : socle
    g.cyl((0.55, 2.235, 0.90), (0.55, 2.26, 0.90), 0.085, "od2", n=24, caps=(False, True))
    # prise d'air : colliers ; échappement : bout noirci, perforations du pare-chaleur
    for yy in (1.55, 2.15):
        g.cyl((-0.88, yy, 1.32), (-0.88, yy + 0.03, 1.32), 0.098, "acier2", n=16)
    g.cyl((0.82, 2.45, -0.42), (0.82, 2.555, -0.42), 0.068, "noir", n=16, caps=(False, True))
    for i in range(4):
        for j in range(6):
            g.box((0.9075, 1.42 + 0.11 * j, -0.48 + 0.04 * i), (0.002, 0.012, 0.012), "noir", bevel=0.0)
    # coffres : couvercle, fermoirs ; réservoirs : sangles, bouchon
    for sg in (1, -1):
        g.box((sg * 0.70, 1.245, -0.72), (0.23, 0.008, 0.23), "od", bevel=0.004)
        g.box((sg * 0.925, 1.17, -0.72), (0.006, 0.025, 0.04), "acier2", bevel=0.002)
        for zz in (0.20, 0.72):
            g.cyl((sg * 0.76, 0.74, zz), (sg * 0.76, 0.74, zz + 0.035), 0.207, "acier2", n=24)
        g.cyl((sg * 0.76, 0.93, 0.46), (sg * 0.76, 0.965, 0.46), 0.05, "acier2", n=12, caps=(False, True))
    # sellette : fente, rampes
    g.box((0, CM.FIFTH_Y + 0.002, CM.FIFTH_Z - 0.24), (0.045, 0.003, 0.22), "noir", bevel=0.0)
    for sg in (1, -1):
        g.box((sg * 0.25, 1.0, CM.FIFTH_Z - 0.50), (0.10, 0.02, 0.10), "graisse", bevel=0.004)
    # feux arrière : moitié haute feu arrière, moitié basse feu stop
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        x0, x1 = sg * 0.44, sg * 0.60
        g.quad([(x0, 0.728, -3.1935), (x1, 0.728, -3.1935), (x1, 0.772, -3.1935), (x0, 0.772, -3.1935)], (0, 0, -1),
               "feu", zone="tail_" + side)
        g.quad([(x0, 0.668, -3.1935), (x1, 0.668, -3.1935), (x1, 0.712, -3.1935), (x0, 0.712, -3.1935)], (0, 0, -1),
               "feu", zone="stop_" + side)


def seam(g, a, b, out, w=0.009):
    """Joint peint : bande sombre étroite de a à b sur une face de normale out."""
    d = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    L = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2)
    d = (d[0] / L, d[1] / L, d[2] / L)
    s = (out[1] * d[2] - out[2] * d[1], out[2] * d[0] - out[0] * d[2], out[0] * d[1] - out[1] * d[0])
    lift = (out[0] * 0.004, out[1] * 0.004, out[2] * 0.004)
    w = w * 0.55                                    # 13/12/2026 : plus fin (le noir pur faisait un trait de feutre)
    q = [tuple(p[i] + lift[i] + k * s[i] * w / 2 for i in range(3)) for p, k in ((a, -1), (b, -1), (b, 1), (a, 1))]
    g.quad(q, out, "od2")


def build_decals(g):
    """Pochoirs (seulement dans la passe de couleur) : « U.S. ARMY » et « M-994 » à gauche, numéros du pare-chocs."""
    if STYLE != "actuel":
        import convoi_tracteur_variantes as VA
        return VA.build_decals(g)
    # côté gauche (+X) : on lit de l'avant vers l'arrière (-Z), le bas vers -Y
    g.text("U.S. ARMY", (0.72, 1.53, 2.86), (0, 0, -1), (0, -1, 0), 0.13, (1, 0, 0), "pochoir")
    g.text("M-994", (0.952, 1.50, 0.98), (0, 0, -1), (0, -1, 0), 0.09, (1, 0, 0), "pochoir")
    # joints peints sombres : portes (contour), couvercle du capot, coffres
    for sg in (1, -1):
        x = sg * 0.9565
        for a, b in (((x, 2.15, 0.10), (x, 2.15, 1.12)), ((x, 1.05, 0.10), (x, 1.05, 1.12)),
                     ((x, 1.05, 0.10), (x, 2.15, 0.10)), ((x, 1.05, 1.12), (x, 2.15, 1.12))):
            seam(g, a, b, (sg, 0, 0))
        xh = sg * 0.7205
        seam(g, (xh, 1.60, 1.24), (xh, 1.60, 2.96), (sg, 0, 0))
    for zz in (1.24, 2.96):
        seam(g, (-0.62, 1.703, zz), (0.62, 1.703, zz), (0, 1, 0))
    # face avant du pare-chocs (+Z) : on lit vers +X
    g.text("J-07", (-0.93, 0.79, 3.20), (1, 0, 0), (0, -1, 0), 0.08, (0, 0, 1), "pochoir_clair")
    g.text("HQ-3", (0.55, 0.79, 3.20), (1, 0, 0), (0, -1, 0), 0.08, (0, 0, 1), "pochoir_clair")
