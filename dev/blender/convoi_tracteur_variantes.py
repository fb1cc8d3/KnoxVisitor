"""Variantes d'aspect du tracteur M-994 (Knox Visitor 0.5, branche v0.5/esthetique) : à faire choisir au joueur.

    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --style=A --sortie=<dossier>
    blender -b --factory-startup -P dev/blender/rendus_variantes.py -- --modeles=<dossier> --sortie=<dossier>

Styles (--style=, par défaut « actuel » : le tracteur de la 0.4.0, inchangé, convoi_tracteur.py) :
  A « Finition »          même silhouette, mieux faite : calandre en creux, pare-chocs à chanfrein, crochets,
                          rétroviseurs sur bras, marchepieds à deux marches, échappement à pare-chaleur et bout coudé,
                          feux de gabarit, joints de portes, charnières, pochoirs ; cuisson avec une passe de creux fins
                          (« cav ») et une peinture plus fouillée (paint_fini) ; même camouflage que la 0.4.0.
  B « Peinture d'époque » le modèle de A, peint comme un camion de l'armée américaine de 1993 : camouflage OTAN trois
                          tons (vert 383, brun 383, noir) de la peinture CARC, mat et poussiéreux ; pochoirs noirs.
  C « Silhouette »        une autre silhouette de gros tracteur : long capot en pente, cabine plus haute à pare-brise
                          incliné, ailes plates à phares dans la face avant, deux cheminées derrière la cabine, filtre
                          à air rond ; même empattement, mêmes roues, même sellette, mêmes boîtes physiques ; détails
                          et peinture de A.
--peinture=fini|otan change la peinture seule (ex. : --style=C --peinture=otan).

Rien ne change hors du tracteur : roues et essieux (mêmes modèles), remorque, script KV_Convoy.txt, physique.
Formes inventées : rien n'est repris d'un véhicule réel, d'un jeu ou d'un mod ; pas d'insigne d'unité réelle (les
numéros des pochoirs sont inventés ; la plaque jaune ronde est la plaque de classe de pont de tous les véhicules de
l'armée, avec un nombre inventé).
"""
import math
import numpy as np
import convoi_mesures as CM
import convoi_commun as C
from convoi_tracteur import tire, seam

R = CM.TRACTOR_R
STYLES = {
    "actuel": dict(geo="actuel", peinture="actuel", nom="Aujourd'hui (0.4.0)"),
    "A": dict(geo="fini", peinture="fini", nom="Finition"),
    "B": dict(geo="fini", peinture="otan", nom="Peinture d'époque"),
    "C": dict(geo="silhouette", peinture="fini", nom="Silhouette"),
    "D": dict(geo="silhouette_detail", peinture="otan", nom="Silhouette détaillée"),
    "HET": dict(geo="het", peinture="otan", nom="M1070 HET (refonte)"),
    # 13/12/2026 : le M1070A0 refait d'après les photos du vrai camion (m1070.py), trois versions à faire choisir
    "M1070A": dict(geo="m1070", peinture="otan", nom="M1070A0 — Fidèle 1992", m1070="A"),
    "M1070B": dict(geo="m1070", peinture="otan", nom="M1070A0 — En mission", m1070="B"),
    "M1070C": dict(geo="m1070", peinture="otan", nom="M1070A0 — Lisible en jeu", m1070="C"),
}
GEO, PEINT = "actuel", "actuel"

# Camouflage OTAN trois tons (CARC, années 1985-1995) : vert 383, brun 383, noir ; à peu près 45 / 45 / 10 %.
# Teintes passées et poussiéreuses (la peinture CARC est mate et blanchit au soleil), éclaircies pour la lumière du
# jeu (style-pz.md : couleur de base de luminance 60 à 150).
OTAN_TONES = ((74, 85, 64), (86, 69, 53), (45, 45, 41))
OTAN_SEED = 23.0
OTAN_CATS = {"od": (72, 82, 62), "od2": (58, 64, 50), "tole": (84, 85, 78)}   # vert 383 uni (jantes, châssis)
FINI_CATS = {"od": (82, 88, 64), "tole": (86, 87, 80)}   # olive uni plus sombre (jantes claires « jouet »), tôle moins claire
# 13/12/2026 : troisième livrée, sable uni (comme les véhicules de l'armée envoyés au désert) ; même maillage, mêmes
# uv : seule la peinture change, donc une cuisson par livrée.
SABLE_CATS = {"od": (160, 141, 108), "od2": (128, 112, 86), "tole": (148, 143, 130)}

# Poids des îles d'uv (convoi_commun.unwrap(weights=...)) : pneus et graisse un peu moins de texels ; les pièces
# cachées (longerons, réservoirs d'air, support) ont leur propre poids (pièce « uvk », en %).
UV_WEIGHTS = {"pneu": 0.90, "graisse": 0.8, "tole": 0.8}   # 12/12/2026 : les pneus prennent plus de texels


def _uni_nodes(nt, P):
    """Peinture unie (livrées 1 et 3) : la teinte de la matière, éclaircie ou assombrie par grandes plages, quelques
    retouches à bord net ; aucun motif de camouflage (13/12/2026 : les trois livrées partageaient le même motif)."""
    base = C.CATS["od"][1]
    lo = C._c(tuple(max(0, v - 9) for v in base))
    hi = C._c(tuple(min(255, v + 9) for v in base))
    n = C._noise(nt, P, 0.9, 3.0, 0.55, w=41.0, distortion=0.3)
    return C._mix(nt, C._smooth(nt, 0.35, 0.65, n), lo, hi)


def configure(style, peinture=None):
    """Règle les modules pour un style (avant toute construction)."""
    global GEO, PEINT
    s = STYLES[style]
    GEO = s["geo"]
    PEINT = peinture or s["peinture"]
    if s.get("m1070"):
        import m1070
        m1070.configure(s["m1070"])
    # le style « actuel » (0.4.0) ne change rien : ni teintes, ni motif
    for k, col in {"otan": OTAN_CATS, "fini": FINI_CATS, "sable": SABLE_CATS}.get(PEINT, {}).items():
        C.CATS[k] = (C.CATS[k][0], col, C.CATS[k][2])
    if PEINT == "otan":
        C.CAMO_FN = otan_nodes
    else:
        C.CAMO_FN = _uni_nodes      # 13/12/2026 : olive et sable sont unis, sans motif
    return GEO, PEINT


def wheel_uvk(g):
    """Poids des îles d'uv des roues et essieux : pneus jumelés intérieurs (en partie cachés) 55 %, tube et pont 70 % ;
    les autres pneus gardent le poids de leurs matières (bande de roulement : UV_WEIGHTS, jante : 1)."""
    for P in g.parts:
        mats = {f[1] for f in P["faces"]}
        xs = [abs(p[0]) for f in P["faces"] for p in f[0]]
        if mats == {"pneu"} and 0.3 < sum(xs) / len(xs) < 0.8:
            P["uvk"] = 55
        elif "pneu" not in mats and len(xs) and sum(xs) / len(xs) < 0.5:
            P["uvk"] = 70


def panel(cat="od"):
    """Tôles peintes de la caisse : motif de camouflage en peinture d'époque (B), olive sinon."""
    return "camo" if PEINT == "otan" else cat


def stencil_dark():
    return "pochoir"


def stencil_light():
    return "pochoir" if PEINT == "otan" else "pochoir_clair"


# ------------------------------------------------------------------ col de cygne de la remorque en virage
# Plateau haut du col de cygne (convoi_remorque.build_body) : x +-1,00, y 1,02 à 1,26, de 1,55 derrière le pivot à 0,55
# devant (coin avant à 1,14 du pivot). Attelé, il tourne autour de la sellette (x 0, z -1,70 du tracteur). Étude des
# virages (branche v0.5/virages, 317bf25, dev/convoi/virages.py, 3e partie) : le joueur a vu le col entrer dans
# l'arrière de la cabine ; dans le tracteur 0.4.0, coffres, roue de secours et ailes arrière sont dans son passage.
NECK = dict(half=1.00, back=1.55, front=0.55, y=1.00, y_haut=1.32, lacet=90)     # y : bande du plateau (1,02-1,26)


def neck_check(g, step=1.0):
    """Points des faces du modèle léger entre y 1,00 et 1,32 (la bande du plateau, hors sellette) que le plateau du
    col de cygne balaie pour un lacet de -90° à +90° (au-dessus, rien de la remorque ne passe : bouts des cheminées). Rend (nombre de points dedans, nombre de points testés, pire enfoncement, pièces)."""
    import math as m
    angs = [m.radians(a) for a in np.arange(-NECK["lacet"], NECK["lacet"] + 1e-9, step)]
    cs = np.cos(angs); sn = np.sin(angs)
    pts, mats = [], []
    for P in g.parts:
        for f, mat, _ in P["faces"]:
            if mat == "graisse" or max(p[1] for p in f) <= NECK["y"] or min(p[1] for p in f) >= NECK["y_haut"]:
                continue
            for k in range(1, len(f) - 1):
                a, b, c = f[0], f[k], f[k + 1]
                n = 6
                for i in range(n + 1):
                    for j in range(n + 1 - i):
                        u, v = i / n, j / n
                        q = tuple(a[t] + (b[t] - a[t]) * u + (c[t] - a[t]) * v for t in range(3))
                        if NECK["y"] < q[1] < NECK["y_haut"]:
                            pts.append(q); mats.append(mat)
    if not pts:
        return 0, 0, 0.0, []
    P = np.array(pts)
    dx = P[:, 0][:, None]; dz = (P[:, 2] - CM.FIFTH_Z)[:, None]
    u = dx * cs[None] + dz * sn[None]          # dans le repère du plateau tourné
    w = -dx * sn[None] + dz * cs[None]
    din = np.minimum(np.minimum(NECK["half"] - np.abs(u), w + NECK["back"]), NECK["front"] - w)
    depth = din.max(axis=1)
    inside = depth > 1e-3
    bad = sorted({mats[i] for i in np.nonzero(inside)[0]})
    return int(inside.sum()), len(pts), round(float(depth.max()), 3) if inside.any() else 0.0, bad


# ------------------------------------------------------------------ peinture d'époque (nœuds de la passe albedo)
def otan_nodes(nt, P):
    """Motif OTAN : grandes taches vert / brun à bord net, noir en taches allongées et en bandes le long d'une partie
    des limites vert-brun (coordonnées d'objet : continu d'une île d'uv à l'autre)."""
    n1 = C._noise(nt, P, 0.78, 3.0, 0.55, w=OTAN_SEED, distortion=0.45)
    brown = C._smooth(nt, 0.502, 0.510, n1)
    n2 = C._noise(nt, P, 1.20, 3.0, 0.55, w=OTAN_SEED + 9.0, distortion=0.45)
    blk = C._smooth(nt, 0.591, 0.599, n2)
    d = C._math(nt, "ABSOLUTE", C._math(nt, "SUBTRACT", n1, 0.506))
    band = C._math(nt, "SUBTRACT", 1.0, C._smooth(nt, 0.010, 0.016, d))
    gate = C._smooth(nt, 0.50, 0.53, C._noise(nt, P, 0.55, 2.0, 0.5, w=OTAN_SEED + 17.0))
    k = C._math(nt, "MAXIMUM", blk, C._math(nt, "MULTIPLY", band, gate))
    col = C._mix(nt, brown, C._c(OTAN_TONES[0]), C._c(OTAN_TONES[1]))
    return C._mix(nt, k, col, C._c(OTAN_TONES[2]))


# ------------------------------------------------------------------ peinture des variantes (sur les passes cuites)
def paint_fini(P, seed=7, peinture="fini", dirt=0.75, rust=0.32, wear=1.0):
    """Comme convoi_commun.paint (même esprit, style-pz.md § 5), plus fouillée :
    - lumière peinte continue d'après la normale du modèle détaillé (les petits reliefs : ouïes, nervures, charnières
      gardent un dessus clair et un dessous sombre), côtés plus clairs en haut ;
    - creux fins (passe « cav » : occlusion à 6 cm) : joints, fentes, pieds des pièces, entre les barreaux ;
    - usure claire sur les arêtes vives hors des creux, éclats ; rouille, boue, poussière comme la 0.4.0 ;
    - peinture d'époque (otan) : CARC mate, film de poussière sur toute la peinture, éclats sombres (apprêt)."""
    otan = peinture == "otan"
    c = P["albedo"][..., :3] * 255.0
    ao = np.clip(P["ao"][..., 0], 0, 1)
    cav = np.clip(P["cav"][..., 0], 0, 1) if "cav" in P else np.ones_like(ao)
    edge = P["edge"][..., 0]
    cid = np.round(P["edge"][..., 1] * 32).astype(int)
    nz = P["geo"][..., 0] * 2 - 1
    h = P["geo"][..., 1] * 3.0
    blot = P["geo"][..., 2]
    rn, sp, chn = P["noise"][..., 0], P["noise"][..., 1], P["noise"][..., 2]
    CA = C.CATS
    painted = np.isin(cid, list(C.PAINTED_IDS))
    glass = np.isin(cid, [CA["vitre"][0], CA["phare"][0], CA["ambre"][0], CA["feu"][0]])
    metal = np.isin(cid, [CA["acier"][0], CA["acier2"][0], CA["chaine"][0], C.HUB_ID])
    rubber = np.isin(cid, [CA["pneu"][0], CA["noir"][0], C.SOLID_ID])
    hole = cid == C.HOLE_ID
    vertical = np.abs(nz) < 0.6
    up = nz >= 0.6
    sm = C.smooth
    # lumière peinte : dessous 0,82, côtés 0,94 (+7 % en haut), dessus 1,08
    light = 0.82 + 0.26 * sm(-0.8, 0.9, nz) + np.where(vertical, 0.07 * sm(0.2, 2.3, h), 0.0)
    c = c * light[..., None]
    c = c * (0.62 + 0.38 * ao ** 1.2)[..., None]
    c = c * (0.56 + 0.44 * sm(0.30, 0.92, cav))[..., None]
    sb = sm(0.3, 0.7, blot)
    c = c * (0.92 + 0.17 * sb)[..., None]
    convex = edge * sm(0.55, 0.9, ao) * sm(0.55, 0.92, cav)
    k = np.clip(convex * 1.8, 0, 1) * (0.45 if otan else 0.60) * wear
    lit = np.clip(c * 1.22 + 10.0, 0, 255)
    c = np.where(painted[..., None], C.mixc(C.mixc(c, lit, k), (150, 146, 132), k * 0.30), c)
    c = np.where((metal | rubber)[..., None], C.mixc(c, (128, 124, 116), np.clip(convex, 0, 1) * 0.26), c)
    chip = (chn > (0.70 if otan else 0.66)) & (convex > 0.10) & painted
    c = np.where(chip[..., None], C.mixc(c, (82, 80, 68) if otan else (104, 100, 92),
                                         np.full(cid.shape, 0.6, np.float32)), c)
    lowk = 1.0 - sm(0.3, 1.6, h)
    thr = 0.66 - 0.10 * rust * lowk - np.where(metal, 0.06, 0.0)
    rk = np.clip((rn - thr) * 3.0, 0, 0.6) * rust * (0.5 + lowk) * (~glass) * (~rubber) * (~hole)
    rk = rk + np.clip(convex, 0, 1) * 0.25 * rust * lowk * painted
    c = C.mixc(c, (112, 72, 48), np.clip(rk, 0, 0.7))
    # coulures fines sous les arêtes des faces verticales (bruit étiré en hauteur), à peine
    streak = sm(0.60, 0.72, sp) * vertical * painted * sm(0.4, 1.6, h)
    c = c * (1.0 - 0.07 * streak)[..., None]
    kd = sm(1.05, 0.12, h) * dirt * (0.45 + 0.75 * sp) * (~up)
    c = C.mixc(c, (98, 84, 63), np.clip(kd, 0, 1) * 0.75 * np.where(glass, 0.5, 1.0))
    if otan:
        # CARC mate : un voile de poussière sur toute la peinture, plus fort en bas et sur le dessus
        film = (0.10 + 0.10 * sm(1.3, 0.2, h) + np.where(up, 0.08, 0.0)) * painted
        c = C.mixc(c, (128, 118, 96), film)
    dt = 0.24 if otan else 0.16
    dk = np.where(glass, 0.6, 1.0) * np.where(hole, 0.0, 1.0)
    c = np.where(up[..., None], C.mixc(c, (128, 118, 96), dt * (0.6 + 0.6 * blot) * dk), c)
    return c


# ------------------------------------------------------------------ petits outils de forme
def faces(g, P, polys, out, mat, zone=None):
    for q in polys:
        g.face(P, q, out, mat, zone)


def recess(g, outer, rect, z1, depth, mat, back_mat, uvk=None, zone=None):
    """Face avant (plan z = z1) percée d'un creux rectangulaire : le cadre (entre le contour extérieur convexe
    outer, [(x, y)] dans le sens direct, et rect = (x0, x1, y0, y1)), 4 parois et un fond à z1 - depth.
    Le cadre est fait de 4 polygones convexes : chaque coin du rectangle est relié au sommet du contour le plus
    proche de lui."""
    x0, x1, y0, y1 = rect
    P = g.part(0.02)
    if uvk:
        P["uvk"] = uvk
    corners = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    near = [min(range(len(outer)), key=lambda i: (outer[i][0] - cx) ** 2 + (outer[i][1] - cy) ** 2) for cx, cy in corners]
    for k in range(4):
        a, b = near[k], near[(k + 1) % 4]
        chain = [outer[a]]
        i = a
        while i != b:
            i = (i + 1) % len(outer)
            chain.append(outer[i])
        poly = [(x, y, z1) for x, y in chain] + [(corners[(k + 1) % 4][0], corners[(k + 1) % 4][1], z1),
                                                 (corners[k][0], corners[k][1], z1)]
        g.face(P, poly, (0, 0, 1), mat, zone)
    zb = z1 - depth
    walls = [([(x0, y0, z1), (x1, y0, z1), (x1, y0, zb), (x0, y0, zb)], (0, 1, 0)),
             ([(x1, y0, z1), (x1, y1, z1), (x1, y1, zb), (x1, y0, zb)], (-1, 0, 0)),
             ([(x1, y1, z1), (x0, y1, z1), (x0, y1, zb), (x1, y1, zb)], (0, -1, 0)),
             ([(x0, y1, z1), (x0, y0, z1), (x0, y0, zb), (x0, y1, zb)], (1, 0, 0))]
    for q, out in walls:
        g.face(P, q, out, mat)
    g.face(P, [(x0, y0, zb), (x1, y0, zb), (x1, y1, zb), (x0, y1, zb)], (0, 0, 1), back_mat)
    return P


def loft_z(g, prof0, prof1, z0, z1, mat, skip_edges=(), zones=None, bevel=0.025):
    """Surface entre deux profils (x, y) de même nombre de points, à z0 et z1 (capot en pente)."""
    zones = zones or {}
    P = g.part(bevel)
    n = len(prof0)
    cx = sum(p[0] for p in prof0) / n; cy = sum(p[1] for p in prof0) / n
    for i in range(n):
        if i in skip_edges:
            continue
        j = (i + 1) % n
        q = [(prof0[i][0], prof0[i][1], z0), (prof0[j][0], prof0[j][1], z0),
             (prof1[j][0], prof1[j][1], z1), (prof1[i][0], prof1[i][1], z1)]
        mx = (prof0[i][0] + prof0[j][0]) / 2; my = (prof0[i][1] + prof0[j][1]) / 2
        g.face(P, q, (mx - cx, my - cy, 0), mat, zones.get(i))
    return P


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def glass_quad(g, pts, out, zone=None, frame=0.022, lift=0.004):
    """Vitre (pts : 4 coins dans le plan, sens quelconque) et son joint de caoutchouc, en vraie matière : quatre barres
    en relief de 10 mm sur 5 mm (13/12/2026 : c'était de la peinture noire, un trait de feutre au gros plan)."""
    o = C.norm(out)
    L = [C.add(p, C.mul(o, lift)) for p in pts]
    g.quad(L, out, "vitre", zone=zone)
    for i in range(4):
        _bar(g, L[i], L[(i + 1) % 4], o, 0.010, 0.005, "noir")


def _bar(g, a, b, out, wide, proud, mat):
    """Barre en relief de a à b : wide de large, proud de haut au-dessus de la face (normale out)."""
    c = C.mul(C.add(a, b), 0.5)
    d = C.sub(b, a)
    o = C.norm(out)
    h = [abs(d[0]) / 2 + 0.0015, abs(d[1]) / 2 + 0.0015, abs(d[2]) / 2 + 0.0015]
    main = 0 if abs(d[0]) >= abs(d[1]) and abs(d[0]) >= abs(d[2]) else (1 if abs(d[1]) >= abs(d[2]) else 2)
    for k in range(3):
        if k != main:
            h[k] = wide / 2 if abs(o[k]) > 0.5 else proud / 2
    c = tuple(c[k] + o[k] * proud / 2 for k in range(3))
    g.box(c, h, mat, bevel=0.0025)


# ------------------------------------------------------------------ pièces communes à A et C
def chassis(g, rear=True):
    """Longerons (seulement les faces vues : dehors et dessus), traverse arrière."""
    for sx in (1, -1):
        P = g.box((sx * 0.38, 0.66, -0.05), (0.07, 0.10, 3.10), "od2",
                  skip=("-y", "+z", "-z", "-x" if sx > 0 else "+x"))
        P["uvk"] = 55
    P = g.box((0, 0.66, -3.10), (0.50, 0.06, 0.05), "od2", skip=("-y",))
    P["uvk"] = 60


def bumper(g, half, z0, z1, y0, y1, cham=0.06, plate=None):
    """Pare-chocs à chanfrein (sans dos ni dessous) ; plate = (x, y) : plaque ronde jaune de classe de pont."""
    prof = [(z0, y0), (z1, y0), (z1, y1 - cham), (z1 - cham, y1), (z0, y1)]
    g.prism_x(prof, -half, half, panel("od2"), skip_edges=(0, 4), caps=True)
    if g.hi:
        for x in (-0.85, -0.42, 0.42, 0.85):
            for y in (y0 + 0.06, y1 - cham - 0.04):
                if plate and abs(x * half - plate[0]) < 0.12:
                    continue
                g.box((x * half, y, z1 + 0.006), (0.016, 0.016, 0.006), "acier2", bevel=0.003)
        if plate:
            bridge_plate(g, (plate[0], plate[1], z1))


def bridge_plate(g, c, r=0.062):
    g.cyl((c[0], c[1], c[2] - 0.002), (c[0], c[1], c[2] + 0.007), r, "jaune", n=24, caps=(False, True))


def tow_hooks(g, x=0.62, y=0.65, z=3.205):
    for sg in (1, -1):
        g.box((sg * x, y, z + 0.045), (0.035, 0.055, 0.045), "acier2", skip=("-y",), bevel=0.01)
        if g.hi:
            # crochet en arc (5 segments) et goupille
            for k in range(5):
                a = math.radians(-60 + 30 * k)
                g.box((sg * x, y + 0.03 * math.sin(a), z + 0.07 + 0.03 * math.cos(a)), (0.02, 0.012, 0.012),
                      "acier", bevel=0.004)
            g.cyl((sg * x - 0.04, y - 0.025, z + 0.06), (sg * x + 0.04, y - 0.025, z + 0.06), 0.009, "acier", n=8)


def winch(g, z=3.25, y=0.66, half=0.34):
    g.cyl((-half, y, z), (half, y, z), 0.09, "acier2", n=16 if g.hi else 6)
    if g.hi:
        g.cyl((-half + 0.08, y, z), (half - 0.08, y, z), 0.093, "chaine", n=24, caps=(False, False))
        for sx in (-1, 1):
            g.cyl((sx * (half - 0.07), y, z), (sx * (half - 0.05), y, z), 0.11, panel("od2"), n=24)
        g.box((0, y - 0.085, z + 0.02), (0.05, 0.012, 0.03), "acier", bevel=0.004)      # guide du câble


def mirrors(g, x_cab, y0, y1, z, head=(0.022, 0.19, 0.06), reach=0.085):
    """Rétroviseurs « grands miroirs » sur deux bras (bras de 4 cm : 2 texels au moins)."""
    for sg in (1, -1):
        xm = sg * (x_cab + reach)
        ym = (y0 + y1) / 2
        g.box((xm, ym, z), head, "od2", bevel=0.008)
        for yy in (y0 + 0.05, y1 - 0.05):
            g.box((sg * (x_cab + reach / 2 - 0.005), yy, z), (reach / 2 - 0.01, 0.02, 0.02), "od2",
                  skip=("+x", "-x"), bevel=0.004)
        if g.hi:
            zg = z - head[2] - 0.003
            g.quad([(xm - head[0] * 0.75, ym - head[1] + 0.025, zg), (xm + head[0] * 0.75, ym - head[1] + 0.025, zg),
                    (xm + head[0] * 0.75, ym + head[1] - 0.025, zg), (xm - head[0] * 0.75, ym + head[1] - 0.025, zg)],
                   (0, 0, -1), "vitre")


def steps(g, x, z, y_top=0.96, y_low=0.74, depth=0.10):
    """Marchepied à deux marches (la basse un peu plus dehors), tôle larmée percée."""
    for sg in (1, -1):
        for yy, xo in ((y_top, 0.0), (y_low, 0.035)):
            P = g.box((sg * (x + xo), yy, z), (0.10, 0.02, depth), "tole", skip=("-y",), bevel=0.006)
            P["uvk"] = 90
            if g.hi:
                for k in (-1, 0, 1):
                    g.box((sg * (x + xo + 0.05 * k), yy + 0.0205, z), (0.012, 0.001, 0.05), "trou", bevel=0.0)
        if g.hi:
            for zz in (z - depth + 0.005, z + depth - 0.005):
                g.box((sg * (x + 0.02), (y_top + y_low) / 2, zz), (0.10, (y_top - y_low) / 2 + 0.02, 0.005), "od2",
                      bevel=0.002)


def exhaust(g, x, z, y0=1.00, y1=2.40, tip=0.12, r=0.065, shield=(1.40, 2.05), side=1, n_lo=8):
    """Cheminée d'échappement debout, bout coudé vers l'arrière, pare-chaleur percé en demi-tube côté dehors."""
    n = 16 if g.hi else n_lo
    g.cyl((x, y0, z), (x, y1, z), r, "acier2", n=n, caps=(False, False))
    g.cyl((x, y1, z), (x, y1 + tip, z - 0.07), r, "acier2", n=16 if g.hi else 6, caps=(False, True))
    # pare-chaleur : demi-tube (4 facettes) au dehors (side = +1 : vers +X)
    P = g.part(0.004)
    rs = r + 0.03
    segs = 4
    for k in range(segs):
        a0 = math.radians(-90 + 180 * k / segs); a1 = math.radians(-90 + 180 * (k + 1) / segs)
        p = lambda a, y: (x + side * rs * math.cos(a), y, z + rs * math.sin(a))  # noqa: E731
        am = (a0 + a1) / 2
        g.face(P, [p(a0, shield[0]), p(a1, shield[0]), p(a1, shield[1]), p(a0, shield[1])],
               (side * math.cos(am), 0, math.sin(am)), "acier")
    if g.hi:
        g.cyl((x, y1 + tip * 0.55, z - 0.0385), (x, y1 + tip + 0.003, z - 0.0718), r * 1.02, "noir", n=16,
              caps=(False, True))
        for i in range(5):
            for j in range(7):
                a = math.radians(-60 + 30 * i)
                yy = shield[0] + 0.06 + (shield[1] - shield[0] - 0.12) * j / 6
                g.box((x + side * (rs + 0.002) * math.cos(a), yy, z + (rs + 0.002) * math.sin(a)),
                      (0.006, 0.010, 0.006), "trou", bevel=0.0)
        for yy in (shield[0] + 0.02, shield[1] - 0.02):
            g.cyl((x, yy, z), (x, yy + 0.025, z), rs + 0.006, "acier2", n=16)
        # collier et patte de fixation
        g.box((x - side * 0.09, y0 + 0.35, z), (0.05, 0.02, 0.02), "od2", bevel=0.004)


def fuel_tank(g, sg, x, y, z0, z1, r, cap_z):
    g.cyl((sg * x, y, z0), (sg * x, y, z1), r, panel("od"), n=24 if g.hi else 10)
    if g.hi:
        for zz in (z0 + 0.15, z1 - 0.15):
            g.cyl((sg * x, y, zz), (sg * x, y, zz + 0.035), r + 0.007, "acier2", n=24)
        g.cyl((sg * x, y + r - 0.01, cap_z), (sg * x, y + r + 0.025, cap_z), 0.05, "acier2", n=12, caps=(False, True))
        g.box((sg * (x + r * 0.9), y - 0.02, (z0 + z1) / 2), (0.01, 0.03, 0.04), "acier2", bevel=0.003)


def toolbox(g, sg, c, h):
    g.box((sg * c[0], c[1], c[2]), h, panel("od"), skip=("-y",))
    if g.hi:
        g.box((sg * c[0], c[1] + h[1] + 0.004, c[2]), (h[0] + 0.01, 0.006, h[2] + 0.01), panel("od"), bevel=0.004)
        g.box((sg * (c[0] + h[0] + 0.004), c[1] + h[1] - 0.06, c[2]), (0.006, 0.025, 0.04), "acier2", bevel=0.002)
        for zz in (c[2] - h[2] * 0.6, c[2] + h[2] * 0.6):
            g.box((sg * (c[0] - h[0] + 0.03), c[1] + h[1] + 0.009, zz), (0.025, 0.004, 0.03), "acier2", bevel=0.002)


def jerrycans(g, xs, z):
    """Bidons de 20 l debout dans un support contre l'arrière de la cabine (0,17 de profondeur : hors du passage du
    col de cygne), faces en X vers l'arrière ; xs : centres en x."""
    for cx in xs:
        g.box((cx, 1.235, z), (0.165, 0.235, 0.085), panel("od"), skip=("-y", "+z"), bevel=0.012)
        if g.hi:
            zf = z - 0.0865
            for a, b in (((cx - 0.14, 1.06, zf), (cx + 0.14, 1.42, zf)), ((cx + 0.14, 1.06, zf), (cx - 0.14, 1.42, zf))):
                seam(g, a, b, (0, 0, -1), w=0.02)
            for xx in (cx - 0.10, cx, cx + 0.10):
                g.box((xx, 1.48, z), (0.03, 0.012, 0.012), panel("od"), bevel=0.004)
            g.cyl((cx + 0.13, 1.47, z), (cx + 0.13, 1.50, z), 0.025, "od2", n=12, caps=(False, True))
    if g.hi:
        x0, x1 = min(xs) - 0.17, max(xs) + 0.17
        for yy in (1.10, 1.36):
            g.box(((x0 + x1) / 2, yy, z - 0.088), ((x1 - x0) / 2, 0.012, 0.006), "od2", bevel=0.003)


def pioneer_tools(g, x0, z_wall, out=-1, top=1.72):
    """Pelle et hache dans leurs supports, sur un mur, sous la lunette (modèle détaillé seulement : cuites)."""
    zf = z_wall + out * 0.012
    g.box((x0, (1.24 + top) / 2, zf), (0.016, (top - 1.24) / 2, 0.010), "bois", bevel=0.004)       # manche de pelle
    g.box((x0, 1.15, zf + out * 0.004), (0.075, 0.09, 0.008), "acier2", bevel=0.006)               # fer de pelle
    g.box((x0 - 0.16, (1.10 + top) / 2, zf), (0.014, (top - 1.10) / 2, 0.010), "bois", bevel=0.004)  # manche de hache
    g.box((x0 - 0.16 + 0.04, top - 0.05, zf + out * 0.004), (0.06, 0.035, 0.008), "acier2", bevel=0.005)
    for yy in (1.32, top - 0.14):
        g.box((x0 - 0.08, yy, zf + out * 0.006), (0.13, 0.012, 0.010), "od2", bevel=0.003)


def battery_box(g, c, h):
    g.box(c, h, panel("od"), skip=("-y",))
    if g.hi:
        g.box((c[0], c[1] + h[1] + 0.004, c[2]), (h[0] + 0.006, 0.006, h[2] + 0.006), panel("od"), bevel=0.003)
        for zz in (c[2] - h[2] * 0.5, c[2] + h[2] * 0.5):
            g.box((c[0] - h[0] - 0.004, c[1] + h[1] - 0.06, zz), (0.004, 0.03, 0.02), "acier2", bevel=0.002)


def spare_tire(g, z=-0.70, yc=1.55):
    P = g.box((0, 1.03, z), (0.30, 0.06, 0.16), "od2", skip=("-y",))
    P["uvk"] = 70
    tire(g, 0.0, 0.36, R, outer=(1, -1), n_lo=12, M=lambda p: (p[2], p[1] + yc, -p[0] + z))
    if g.hi:
        for sx in (-0.25, 0.25):
            g.box((sx, 1.30, z), (0.025, 0.22, 0.02), "od2", bevel=0.005)
        g.cyl((0, yc, z + 0.17), (0, yc, z + 0.21), 0.07, "acier2", n=16)


def air_tanks(g, z0=-0.95, z1=-0.55):
    for sg in (1, -1):
        P = g.cyl((sg * 0.55, 0.78, z0), (sg * 0.55, 0.78, z1), 0.10, "od2", n=16 if g.hi else 6)
        P["uvk"] = 50


def rear(g):
    """Plancher, sellette, ailes arrière, bavettes, feux arrière (★ sellette : convoi_mesures)."""
    g.box((0, 0.875, -1.95), (0.62, 0.105, 1.10), "od2", skip=("-y",), mats={"+y": "tole"})
    g.cyl((0, 0.98, CM.FIFTH_Z), (0, CM.FIFTH_Y, CM.FIFTH_Z), 0.42, "graisse", n=24 if g.hi else 8, caps=(False, True))
    for sg in (1, -1):
        # ailes arrière au ras du plancher (dessus à y 0,995) : le plateau du col de cygne (y 1,02) passe au-dessus
        g.box((sg * 0.86, 0.975, -1.88), (0.22, 0.02, 0.95), panel("od2"), skip=("-y",))
        P = g.box((sg * 0.86, 0.62, -2.98), (0.20, 0.30, 0.01), "noir", skip=("-y",))
        P["uvk"] = 60
        g.box((sg * 0.52, 0.72, -3.16), (0.10, 0.06, 0.03), "od2", skip=("-y",))
    if not g.hi:
        return
    # sellette : fente, rampes, mâchoires, levier
    g.box((0, CM.FIFTH_Y + 0.002, CM.FIFTH_Z - 0.24), (0.045, 0.003, 0.22), "noir", bevel=0.0)
    for sg in (1, -1):
        g.box((sg * 0.25, 1.0, CM.FIFTH_Z - 0.50), (0.10, 0.02, 0.10), "graisse", bevel=0.004)
        g.box((sg * 0.12, CM.FIFTH_Y + 0.004, CM.FIFTH_Z - 0.05), (0.05, 0.004, 0.05), "acier2", bevel=0.002)
    g.box((0.40, 1.00, CM.FIFTH_Z + 0.05), (0.06, 0.012, 0.015), "acier", bevel=0.003)
    # bords du plancher et ailes : rebords ; bavettes : pochoir sombre
    for sg in (1, -1):
        g.box((sg * 0.86, 0.994, -1.88), (0.225, 0.003, 0.955), panel("od2"), bevel=0.002)
        g.box((sg * 1.078, 0.965, -1.88), (0.004, 0.012, 0.95), panel("od2"), bevel=0.002)
    # feux arrière : moitié haute feu arrière, moitié basse feu stop ; catadioptres ; cerclage
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        x0, x1 = sg * 0.44, sg * 0.60
        g.quad([(x0, 0.728, -3.1935), (x1, 0.728, -3.1935), (x1, 0.772, -3.1935), (x0, 0.772, -3.1935)], (0, 0, -1),
               "feu", zone="tail_" + side)
        g.quad([(x0, 0.668, -3.1935), (x1, 0.668, -3.1935), (x1, 0.712, -3.1935), (x0, 0.712, -3.1935)], (0, 0, -1),
               "feu", zone="stop_" + side)
        g.box((sg * 0.86, 0.80, -2.993), (0.05, 0.025, 0.003), "feu", bevel=0.0)


def roof_lights(g, y, z, xs=(-0.30, 0.0, 0.30)):
    if g.hi:
        for sx in xs:
            g.box((sx, y + 0.012, z), (0.045, 0.014, 0.022), "ambre", bevel=0.005)
            g.box((sx, y + 0.002, z), (0.055, 0.004, 0.030), "od2", bevel=0.002)


def beacon(g, x, y, z):
    g.cyl((x, y, z), (x, y + 0.12, z), 0.07, "ambre", n=16 if g.hi else 6, caps=(False, True))
    if g.hi:
        g.cyl((x, y - 0.005, z), (x, y + 0.02, z), 0.085, "od2", n=24, caps=(False, True))
        g.cyl((x, y + 0.04, z), (x, y + 0.05, z), 0.073, "acier2", n=24, caps=(False, False))


def headlight(g, sg, c, r=0.085, out=(0, 0, 1)):
    """Phare rond (cerclage, glace : zone du masque) ; c = centre sur la face, out = normale de la face."""
    side = "L" if sg > 0 else "R"
    o = C.norm(out)
    g.cyl(c, C.add(c, C.mul(o, 0.012)), r, "od2", n=24, caps=(False, True))
    g.cyl(C.add(c, C.mul(o, 0.012)), C.add(c, C.mul(o, 0.018)), r * 0.85, "phare", n=24, caps=(False, True),
          zone="head_" + side)


def door(g, sg, x, z0, z1, y0, y1, win, handle_z, hinge_z):
    """Porte (zone du masque) en relief, vitre (zone), joint, poignée, charnières, gouttière au-dessus."""
    side = "L" if sg > 0 else "R"
    zd = {k: "door_" + side for k in ("+x", "-x", "+y", "-y", "+z", "-z")}
    g.box((sg * (x + 0.006), (y0 + y1) / 2, (z0 + z1) / 2), (0.006, (y1 - y0) / 2, (z1 - z0) / 2), "camo",
          bevel=0.005, zones=zd)
    wz0, wz1, wy0, wy1 = win
    xw = sg * (x + 0.0125)
    glass_quad(g, [(xw, wy0, wz0), (xw, wy0, wz1), (xw, wy1, wz1), (xw, wy1, wz0)], (sg, 0, 0), zone="win_" + side,
               frame=0.026)
    g.box((sg * (x + 0.017), y0 + (y1 - y0) * 0.42, handle_z), (0.006, 0.014, 0.05), "acier2", bevel=0.003,
          zones={k: "door_" + side for k in ("+x", "+y", "+z", "-z")})
    for yy in (y0 + 0.18, y1 - 0.20):
        g.box((sg * (x + 0.016), yy, hinge_z), (0.008, 0.035, 0.025), "od2", bevel=0.003)
    g.box((sg * (x + 0.01), y1 + 0.03, (z0 + z1) / 2), (0.01, 0.008, (z1 - z0) / 2 + 0.04), "od2", bevel=0.003)


def door_seams(g, sg, x, z0, z1, y0, y1):
    """Contour de porte en vraie matière : quatre barres de 9 mm de large, 4 mm en relief, couleur de caisse (l'ombre
    de la marche fait la ligne ; avant le 13/12/2026 c'était de la peinture noire de 26 mm, un trait de feutre)."""
    xs = sg * (x + 0.002)
    for a, b in (((xs, y1, z0), (xs, y1, z1)), ((xs, y0, z0), (xs, y0, z1)),
                 ((xs, y0, z0), (xs, y1, z0)), ((xs, y0, z1), (xs, y1, z1))):
        _bar(g, a, b, (sg, 0, 0), 0.009, 0.004, panel("camo"))


# ------------------------------------------------------------------ A et B : même silhouette, mieux faite
def body_fini(g):
    hi = g.hi
    chassis(g)
    bumper(g, 1.00, 2.96, 3.20, 0.52, 0.84, plate=(-0.475, 0.65))
    winch(g)
    tow_hooks(g)
    # capot à nez plat, calandre en creux (6 cm) ; dessus et chanfreins : zone « hood »
    hood = [(-0.72, 0.84), (0.72, 0.84), (0.72, 1.62), (0.64, 1.70), (-0.64, 1.70), (-0.72, 1.62)]
    g.prism_z(hood, 1.20, 3.00, "camo", skip_edges=(0,), caps=(False, False), zones={2: "hood", 3: "hood", 4: "hood"})
    recess(g, hood, (-0.60, 0.60, 0.92, 1.55), 3.00, 0.06, "camo", "noir")
    # pare-buffle
    for sx in (-0.45, 0.45):
        g.box((sx, 1.22, 3.10), (0.035, 0.40, 0.035), "od2", skip=("-y",))
    g.box((0, 1.58, 3.10), (0.50, 0.035, 0.035), "od2")
    # ailes avant (profil en L) et boîtiers de phares
    for sg in (1, -1):
        x0, x1 = (0.69, 1.03) if sg > 0 else (-1.03, -0.69)
        g.prism_x([(3.03, 0.84), (3.03, 1.12), (2.97, 1.16), (1.36, 1.16), (1.28, 1.10), (2.78, 1.10), (2.80, 0.84)],
                  x0, x1, "camo", skip_edges=(4, 6), caps=(sg < 0, sg > 0))
        g.box((sg * 0.86, 1.25, 2.96), (0.14, 0.10, 0.07), "camo", skip=("-y",))
    # cabine
    g.prism_z([(-0.94, 1.00), (0.94, 1.00), (0.94, 2.16), (0.86, 2.24), (-0.86, 2.24), (-0.94, 2.16)], -0.30, 1.20,
              "camo", skip_edges=(0,))
    g.box((0, 2.21, 1.27), (0.86, 0.015, 0.07), "od2")
    mirrors(g, 0.94, 1.62, 1.98, 1.20)
    steps(g, 0.90, 1.08)
    beacon(g, 0.55, 2.24, 0.90)
    # prise d'air (droite) et échappement (gauche)
    g.cyl((-0.88, 1.16, 1.32), (-0.88, 2.45, 1.32), 0.09, "od", n=16 if hi else 6, caps=(False, False))
    g.box((-0.88, 2.50, 1.32), (0.12, 0.05, 0.12), "od2", skip=("-y",))
    exhaust(g, 0.82, -0.42, side=1)
    # derrière la cabine (hors du passage du col de cygne : NECK) : coffre à gauche, deux bidons à droite, contre la
    # cabine ; plus de roue de secours debout (elle était dans le passage)
    toolbox(g, 1, (0.55, 1.12, -0.42), (0.15, 0.12, 0.12))
    jerrycans(g, (-0.38, -0.72), -0.395)
    for sg in (1, -1):
        fuel_tank(g, sg, 0.76, 0.74, 0.0, 0.92, 0.20, 0.46)
    air_tanks(g)
    battery_box(g, (-0.76, 0.80, -0.20), (0.16, 0.14, 0.14))
    rear(g)
    if hi:
        details_fini(g)


def details_fini(g):
    # calandre (dans le creux) : fond, barreaux, traverse, grillage
    zb = 2.94
    for k in range(11):
        g.box((-0.55 + 0.11 * k, 1.235, zb + 0.012), (0.018, 0.30, 0.012), "od2", bevel=0.004)
    g.box((0, 1.235, zb + 0.026), (0.58, 0.014, 0.008), "od2", bevel=0.003)
    # capot : ouïes (fentes sombres, lames), charnière, attaches en caoutchouc, rivets du panneau
    for sg in (1, -1):
        x = sg * 0.7205
        g.quad([(x, 1.22, 1.30), (x, 1.22, 1.62), (x, 1.56, 1.62), (x, 1.56, 1.30)], (sg, 0, 0), "noir")
        for k in range(6):
            g.box((sg * 0.728, 1.25 + 0.055 * k, 1.46), (0.008, 0.014, 0.15), "camo", bevel=0.003)
        g.box((sg * 0.728, 1.45, 2.975), (0.008, 0.05, 0.016), "noir", bevel=0.004)
        g.box((sg * 0.731, 1.51, 2.975), (0.006, 0.012, 0.026), "acier2", bevel=0.003)
        for k in range(8):
            g.box((sg * 0.7215, 0.90, 1.32 + 0.22 * k), (0.0015, 0.009, 0.009), "acier2", bevel=0.0)
    g.box((0, 1.725, 1.24), (0.70, 0.008, 0.025), "od2", bevel=0.003)
    for sx in (-0.30, 0.30):
        g.box((sx, 1.706, 2.92), (0.06, 0.006, 0.03), "acier2", bevel=0.003)
    # coffre à batteries, phares, clignotants, feux de black-out, feux de gabarit des ailes
    for sg in (1, -1):
        headlight(g, sg, (sg * 0.88, 1.25, 3.03))
        g.box((sg * 0.755, 1.25, 3.034), (0.022, 0.05, 0.005), "ambre", bevel=0.003)
        g.box((sg * 0.80, 1.335, 3.032), (0.035, 0.012, 0.004), "feu" if sg > 0 else "ambre", bevel=0.002)
        g.box((sg * 1.034, 1.14, 2.88), (0.004, 0.016, 0.04), "ambre", bevel=0.002)
        g.box((sg * 1.034, 1.13, 2.12), (0.004, 0.012, 0.80), panel("od2"), bevel=0.002)      # rebord d'aile
    # cabine : portes, pare-brise, lunette, toit à nervures, feux de toit, essuie-glaces, poignées de montée
    for sg in (1, -1):
        door(g, sg, 0.94, 0.10, 1.12, 1.05, 2.15, (0.20, 1.02, 1.62, 2.10), 0.24, 1.10)
        g.cyl((sg * 0.965, 1.15, 0.03), (sg * 0.965, 1.75, 0.03), 0.014, "acier2", n=8)
        for yy in (1.15, 1.75):
            g.box((sg * 0.952, yy, 0.03), (0.012, 0.012, 0.012), "acier2", bevel=0.003)
    for x0, x1 in ((0.05, 0.86), (-0.86, -0.05)):
        glass_quad(g, [(x0, 1.66, 1.2015), (x1, 1.66, 1.2015), (x1, 2.15, 1.2015), (x0, 2.15, 1.2015)], (0, 0, 1),
                   zone="windshield", frame=0.026)
    g.box((0, 1.905, 1.208), (0.045, 0.25, 0.006), "od2", bevel=0.002)
    for sx in (-0.45, 0.45):
        g.box((sx, 1.70, 1.214), (0.26, 0.007, 0.006), "noir", bevel=0.002)
        g.box((sx - 0.24, 1.69, 1.212), (0.012, 0.012, 0.008), "acier2", bevel=0.002)
    glass_quad(g, [(-0.45, 1.75, -0.3015), (-0.45, 2.08, -0.3015), (0.45, 2.08, -0.3015), (0.45, 1.75, -0.3015)],
               (0, 0, -1), frame=0.026)
    roof_lights(g, 2.24, 1.15)
    pioneer_tools(g, 0.24, -0.30)
    for zz in (0.0, 0.45, 0.90):
        g.box((0, 2.246, zz), (0.80, 0.006, 0.022), "camo", bevel=0.003)
    # prise d'air : colliers, chapeau grillagé
    for yy in (1.55, 2.15):
        g.cyl((-0.88, yy, 1.32), (-0.88, yy + 0.03, 1.32), 0.098, "acier2", n=16)
    g.box((-0.88, 2.552, 1.32), (0.10, 0.003, 0.10), "trou", bevel=0.0)


def decals_fini(g):
    """Pochoirs et joints peints (passe de couleur seulement)."""
    st, stl = stencil_dark(), stencil_light()
    # « U.S. ARMY » des deux côtés du capot (lu de l'avant vers l'arrière), numéro d'immatriculation dessous
    g.text("U.S. ARMY", (0.72, 1.55, 2.90), (0, 0, -1), (0, -1, 0), 0.15, (1, 0, 0), st)
    g.text("U.S. ARMY", (-0.72, 1.55, 1.74), (0, 0, 1), (0, -1, 0), 0.15, (-1, 0, 0), st)
    g.text("4C 1187", (0.72, 1.36, 2.80), (0, 0, -1), (0, -1, 0), 0.08, (1, 0, 0), st)
    g.text("4C 1187", (-0.72, 1.36, 2.32), (0, 0, 1), (0, -1, 0), 0.08, (-1, 0, 0), st)
    g.text("M-994", (0.9535, 1.50, 0.98), (0, 0, -1), (0, -1, 0), 0.09, (1, 0, 0), st)
    # joints : portes, panneau du capot, couvercles
    for sg in (1, -1):
        # 13/12/2026 : plus de joint de porte peint — door() le modèle en relief, l'ombre suffit
        xh = sg * 0.7205
        seam(g, (xh, 1.60, 1.24), (xh, 1.60, 2.96), (sg, 0, 0), w=0.02)
        seam(g, (xh, 0.88, 1.24), (xh, 1.60, 1.24), (sg, 0, 0), w=0.02)
        seam(g, (sg * 0.9425, 1.02, -0.28), (sg * 0.9425, 2.14, -0.28), (sg, 0, 0), w=0.018)
    for zz in (1.24, 2.96):
        seam(g, (-0.62, 1.703, zz), (0.62, 1.703, zz), (0, 1, 0), w=0.02)
    seam(g, (0, 1.703, 1.26), (0, 1.703, 2.94), (0, 1, 0), w=0.016)
    # pare-chocs : codes inventés ; capot : petite consigne ; réservoirs : « DIESEL »
    g.text("J-07", (-0.93, 0.73, 3.20), (1, 0, 0), (0, -1, 0), 0.08, (0, 0, 1), stl)
    g.text("HQ-3", (0.55, 0.73, 3.20), (1, 0, 0), (0, -1, 0), 0.08, (0, 0, 1), stl)
    g.text("40", (-0.518, 0.675, 3.2075), (1, 0, 0), (0, -1, 0), 0.05, (0, 0, 1), "pochoir")
    for sg in (1, -1):
        A = (sg * 0.962, 0.80, 0.70) if sg > 0 else (sg * 0.962, 0.80, 0.22)
        g.text("DIESEL", A, (0, 0, -sg), (0, -1, 0), 0.05, (sg, 0, 0), st)
        g.text("NO STEP", (sg * 1.031, 1.15, 2.50 if sg > 0 else 1.90), (0, 0, -sg), (0, -1, 0), 0.035,
               (sg, 0, 0), st)


# ------------------------------------------------------------------ C : autre silhouette
HOOD_C0 = [(-0.66, 0.86), (0.66, 0.86), (0.66, 1.72), (0.58, 1.80), (-0.58, 1.80), (-0.66, 1.72)]     # au pare-brise
HOOD_C1 = [(-0.57, 0.86), (0.57, 0.86), (0.57, 1.62), (0.49, 1.70), (-0.49, 1.70), (-0.57, 1.62)]     # à la calandre
CAB_C = [(-0.45, 1.00), (1.00, 1.00), (1.00, 1.66), (0.93, 2.28), (0.86, 2.36), (-0.37, 2.36), (-0.45, 2.28)]
CAB_C_X = 0.97
HOOD_C_Z = (1.00, 3.04)
WS_C = ((1.00, 1.66), (0.93, 2.28))       # pare-brise : bas (z, y), haut (z, y)


def hood_x(z):
    """Demi-largeur du capot effilé de C à la hauteur z."""
    t = (z - HOOD_C_Z[0]) / (HOOD_C_Z[1] - HOOD_C_Z[0])
    return HOOD_C0[1][0] + (HOOD_C1[1][0] - HOOD_C0[1][0]) * t


def hood_n(sg):
    """Normale du flanc du capot de C (côté sg)."""
    return C.norm((sg * (HOOD_C_Z[1] - HOOD_C_Z[0]), 0, sg * (HOOD_C1[1][0] - HOOD_C0[1][0]) * sg))


def on_hood(sg, y, z, off=0.0):
    n = hood_n(sg)
    return (sg * hood_x(z) + n[0] * off, y, z + n[2] * off)


def ws_point(x, y, off=0.0):
    """Point du pare-brise incliné de C, décollé de off."""
    (za, ya), (zb, yb) = WS_C
    t = (y - ya) / (yb - ya)
    z = za + (zb - za) * t
    n = C.norm((0, za - zb, yb - ya))
    return (x, y + n[1] * off, z + n[2] * off)


def body_silhouette(g):
    hi = g.hi
    chassis(g)
    bumper(g, 1.04, 2.98, 3.22, 0.50, 0.86, cham=0.07, plate=(-0.50, 0.66))
    winch(g, z=3.25, half=0.30)
    tow_hooks(g, x=0.66, z=3.225)
    # long capot en pente (2,04 cases), calandre haute en creux
    z0, z1 = HOOD_C_Z
    loft_z(g, HOOD_C0, HOOD_C1, z0, z1, "camo", skip_edges=(0,), zones={2: "hood", 3: "hood", 4: "hood"})
    recess(g, HOOD_C1, (-0.46, 0.46, 0.94, 1.56), z1, 0.06, "camo", "noir")
    # ailes plates et larges (phares dans la face avant), sans boîtiers
    for sg in (1, -1):
        x0, x1 = (0.66, 1.04) if sg > 0 else (-1.04, -0.66)
        g.prism_x([(3.06, 0.88), (3.06, 1.20), (1.00, 1.20), (1.00, 1.06), (2.80, 1.06), (2.80, 0.88)],
                  x0, x1, "camo", skip_edges=(3, 5), caps=(sg < 0, sg > 0))
    # cabine haute, pare-brise incliné
    g.prism_x(CAB_C, -CAB_C_X, CAB_C_X, "camo", skip_edges=(0,), caps=True)
    g.box((0, 2.34, 0.975), (0.88, 0.012, 0.06), "od2")
    mirrors(g, CAB_C_X, 1.60, 2.04, 0.96, head=(0.022, 0.22, 0.06), reach=0.075)
    steps(g, 0.90, 0.88, depth=0.09)
    beacon(g, 0.60, 2.36, 0.40)
    # filtre à air rond (droite, sur l'aile, contre le capot)
    g.cyl((-0.85, 1.20, 1.20), (-0.85, 1.86, 1.20), 0.14, "od", n=24 if hi else 8, caps=(False, True))
    # deux cheminées derrière la cabine
    for sg in (1, -1):
        exhaust(g, sg * 0.80, -0.62, y0=0.98, y1=2.40, side=sg, n_lo=6)
    for sg in (1, -1):
        fuel_tank(g, sg, 0.78, 0.74, -0.42 if sg > 0 else -0.42, 0.72 if sg > 0 else 0.36, 0.21, 0.30 if sg > 0 else 0.0)
    battery_box(g, (-0.78, 0.82, 0.58), (0.17, 0.15, 0.14))
    air_tanks(g)
    # trompes à air sur le toit (vers l'avant)
    for sx in (-0.22, 0.22):
        g.cyl((sx, 2.40, 0.36), (sx, 2.40, 0.70), 0.028, "acier2", n=12 if hi else 5, r1=0.048, caps=(True, True))
        if hi:
            g.box((sx, 2.375, 0.48), (0.02, 0.02, 0.03), "od2", bevel=0.004)
    rear(g)
    if hi:
        details_silhouette(g)


def details_silhouette(g):
    z0, z1 = HOOD_C_Z
    zb = z1 - 0.06
    # calandre : barreaux, grillage, emblème vide (plaque)
    for k in range(8):
        g.box((-0.42 + 0.12 * k, 1.25, zb + 0.012), (0.02, 0.30, 0.012), "od2", bevel=0.004)
    for yy in (1.04, 1.46):
        g.box((0, yy, zb + 0.026), (0.44, 0.012, 0.008), "od2", bevel=0.003)
    # capot : ouïes longues, charnière, attaches, rivets, nervure centrale
    for sg in (1, -1):
        n = hood_n(sg)
        g.quad([on_hood(sg, 1.22, 1.20, 0.0005), on_hood(sg, 1.22, 1.70, 0.0005), on_hood(sg, 1.52, 1.70, 0.0005),
                on_hood(sg, 1.52, 1.20, 0.0005)], n, "noir")
        for k in range(6):
            g.box(on_hood(sg, 1.25 + 0.055 * k, 1.45, 0.007), (0.008, 0.014, 0.24), "camo", bevel=0.003)
        for zz in (1.10, 2.99):
            g.box(on_hood(sg, 1.40, zz, 0.008), (0.008, 0.05, 0.016), "noir", bevel=0.004)
            g.box(on_hood(sg, 1.46, zz, 0.011), (0.006, 0.012, 0.026), "acier2", bevel=0.003)
        for k in range(9):
            g.box(on_hood(sg, 1.24, 1.10 + 0.22 * k, 0.0015), (0.0015, 0.009, 0.009), "acier2", bevel=0.0)
    g.box((0, 1.81, 1.04), (0.60, 0.008, 0.025), "od2", bevel=0.003)
    # ailes : phares dans la face avant, clignotants, feux de black-out, gabarits, rebords, tôle larmée du dessus
    for sg in (1, -1):
        headlight(g, sg, (sg * 0.86, 1.04, 3.06), r=0.08)
        g.box((sg * 0.71, 1.04, 3.064), (0.025, 0.045, 0.004), "ambre", bevel=0.003)
        g.box((sg * 0.99, 1.14, 3.064), (0.025, 0.012, 0.004), "feu" if sg > 0 else "ambre", bevel=0.002)
        g.box((sg * 1.044, 1.13, 2.92), (0.004, 0.016, 0.04), "ambre", bevel=0.002)
        g.box((sg * 1.044, 1.06, 2.00), (0.004, 0.012, 0.95), panel("od2"), bevel=0.002)
        g.box((sg * 0.85, 1.203, 1.30), (0.17, 0.003, 0.18), "tole", bevel=0.0)
    # cabine : portes, vitres, poignées, pare-brise incliné en deux, lunette, toit, feux de toit
    for sg in (1, -1):
        door(g, sg, CAB_C_X, -0.30, 0.90, 1.05, 2.22, (-0.20, 0.80, 1.64, 2.16), -0.18, 0.88)
        g.cyl((sg * 0.995, 1.15, -0.40), (sg * 0.995, 1.85, -0.40), 0.014, "acier2", n=8)
        g.cyl((sg * 0.995, 1.15, 0.97), (sg * 0.995, 1.60, 0.97), 0.014, "acier2", n=8)
    for x0, x1 in ((0.04, 0.90), (-0.90, -0.04)):
        glass_quad(g, [ws_point(x0, 1.70, 0.0015), ws_point(x1, 1.70, 0.0015), ws_point(x1, 2.20, 0.0015),
                       ws_point(x0, 2.20, 0.0015)], (0, 0.07, 0.58), zone="windshield", frame=0.026)
    g.quad([ws_point(-0.035, 1.68, 0.006), ws_point(0.035, 1.68, 0.006), ws_point(0.035, 2.22, 0.006),
            ws_point(-0.035, 2.22, 0.006)], (0, 0.07, 0.58), "od2")
    for sx in (-0.46, 0.46):
        p = ws_point(sx, 1.73, 0.01)
        g.box(p, (0.27, 0.007, 0.006), "noir", bevel=0.002)
    glass_quad(g, [(-0.50, 1.80, -0.4515), (-0.50, 2.14, -0.4515), (0.50, 2.14, -0.4515), (0.50, 1.80, -0.4515)],
               (0, 0, -1), frame=0.026)
    roof_lights(g, 2.36, 0.80)
    pioneer_tools(g, 0.24, -0.45, top=1.76)
    for zz in (-0.20, 0.20, 0.60):
        g.box((0, 2.366, zz), (0.84, 0.006, 0.022), "camo", bevel=0.003)
    # filtre à air : colliers, chapeau, tuyau vers le capot
    for yy in (1.35, 1.70):
        g.cyl((-0.85, yy, 1.20), (-0.85, yy + 0.03, 1.20), 0.148, "acier2", n=24)
    g.cyl((-0.85, 1.86, 1.20), (-0.85, 1.90, 1.20), 0.10, "od2", n=24, caps=(False, True))
    g.cyl((-0.71, 1.50, 1.20), (-hood_x(1.20) + 0.005, 1.50, 1.20), 0.06, "noir", n=16)


def decals_silhouette(g):
    st, stl = stencil_dark(), stencil_light()
    for sg in (1, -1):
        n = hood_n(sg)
        back = C.norm(C.sub(on_hood(sg, 0, 1.0), on_hood(sg, 0, 3.0)))       # de l'avant vers l'arrière
        R = back if sg > 0 else C.mul(back, -1)
        za = 2.92 if sg > 0 else 1.76
        g.text("U.S. ARMY", on_hood(sg, 1.52, za), R, (0, -1, 0), 0.15, n, st)
        za = 2.92 if sg > 0 else 2.50
        g.text("4C 1187", on_hood(sg, 1.32, za), R, (0, -1, 0), 0.07, n, st)
    g.text("M-994", (CAB_C_X + 0.0135, 1.50, 0.78), (0, 0, -1), (0, -1, 0), 0.09, (1, 0, 0), st)
    for sg in (1, -1):
        # 13/12/2026 : plus de joint de porte peint — door() le modèle en relief, l'ombre suffit
        n = hood_n(sg)
        seam(g, on_hood(sg, 1.56, 1.04, 0.0005), on_hood(sg, 1.56, 3.00, 0.0005), n, w=0.02)
        seam(g, on_hood(sg, 1.21, 1.04, 0.0005), on_hood(sg, 1.56, 1.04, 0.0005), n, w=0.02)
        seam(g, (sg * (CAB_C_X + 0.0025), 1.02, -0.43), (sg * (CAB_C_X + 0.0025), 2.22, -0.43), (sg, 0, 0), w=0.018)
    for zz in (1.04, 3.00):
        t = (zz - HOOD_C_Z[0]) / (HOOD_C_Z[1] - HOOD_C_Z[0])
        yy = 1.80 + (1.70 - 1.80) * t + 0.0035
        xx = 0.58 + (0.49 - 0.58) * t - 0.02
        seam(g, (-xx, yy, zz), (xx, yy, zz), (0, 1, 0.05), w=0.02)
    g.text("J-07", (-0.96, 0.75, 3.22), (1, 0, 0), (0, -1, 0), 0.08, (0, 0, 1), stl)
    g.text("HQ-3", (0.60, 0.75, 3.22), (1, 0, 0), (0, -1, 0), 0.08, (0, 0, 1), stl)
    g.text("40", (-0.53, 0.685, 3.2295), (1, 0, 0), (0, -1, 0), 0.05, (0, 0, 1), "pochoir")
    g.text("DIESEL", (0.992, 0.80, 0.50), (0, 0, -1), (0, -1, 0), 0.05, (1, 0, 0), st)
    g.text("DIESEL", (-0.992, 0.80, -0.10), (0, 0, 1), (0, -1, 0), 0.05, (-1, 0, 0), st)


# ------------------------------------------------------------------ points d'entrée (convoi_tracteur.py)
def build_body(g):
    if GEO == "m1070":                    # 13/12/2026 : le M1070A0 d'après les photos (m1070.py)
        import m1070
        return m1070.build_body(g)
    if GEO == "het":                      # 13/12/2026 : prototype de la refonte M1070 (het_tracteur.py)
        import het_tracteur
        return het_tracteur.build_body(g)
    if GEO == "fini":
        body_fini(g)
        return
    body_silhouette(g)
    if GEO == "silhouette_detail":     # 0.5, style D : la silhouette C et ses détails visibles (convoi_tracteur_detail)
        import convoi_tracteur_detail as DT
        DT.grand(g)


def build_decals(g):
    if GEO == "m1070":
        import m1070
        return m1070.build_decals(g)
    if GEO == "het":
        return
    (decals_fini if GEO == "fini" else decals_silhouette)(g)
