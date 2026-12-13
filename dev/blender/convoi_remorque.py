"""La remorque surbaissée M-377 (design B) : caisse, paire jumelée, essieu entier, et la moitié B de la soucoupe ;
0.2.1 : la cage aux trois chapeaux sur le plateau arrière (convoi_cage.py), dans le maillage de la caisse.
Repère du script (+X gauche, +Y haut, +Z avant, en cases) ; l'origine est 3,30 cases derrière le pivot. Mesures ★ dans
convoi_mesures.py. Formes inventées : rien n'est repris d'un véhicule réel, d'un jeu ou d'un mod.

Petites pièces sombres dans la caisse (0.4.0, pneus du 03/12/2026 ; la petite roue de support paraissait beige en jeu) :
  - en jeu, l'atlas 1 024 x 512 est réduit à 512 x 256 (option maxVehicleTextureSize, 512 par défaut :
    TextureID.limitMaxSize @31-105, moyenne 2 x 2) ; ni mipmaps ni compression par défaut, filtre bilinéaire
    (TextureID.generateHwId @66-264). La caisse a donc environ 30 texels par case en jeu (61 dans le fichier), 15 avec
    l'option 256 ; au zoom 1 (90 px par case), un texel fait 3 px et le bilinéaire mélange un texel de chaque bord ;
  - la bande sombre la plus fine doit faire au moins 2 texels en jeu : 0,07 case, 4 px dans le fichier (0,13 case
    pour l'option 256). L'anneau de pneu de la roue de support (0,34 x 0,15 = 0,05 case) est en dessous ;
  - pas de boue sur le caoutchouc : la peinture (convoi_commun.paint) pousse le bas de la caisse vers la boue
    (98, 84, 63), jusqu'à 68 % sous y = 0,12 ; les modèles de roue en reçoivent moins (kv_h = 0,55,
    convoi.bake_vehicle). Îles du pneu de support : moyenne 67, 62, 49 (roues : 61, 58, 48), beige-brun en jeu
    (photo : 111, 93, 72) ;
  - le shader vehicle mêle Veh_Rust (lu avec nos uv) à toute la caisse, caoutchouc compris, selon la rouille du
    véhicule (20 à 40 % à la pose, KV_SiteServer.lua) ; les modèles au shader vehiclewheel ne rouillent pas ;
  - le plus sûr pour un pneu noir : un modèle à part au shader vehiclewheel (deux couches d'uv, convoi_commun.export_fbx),
    comme les roues ; sinon, dans la caisse : bande sombre de 0,07 case ou plus, caoutchouc sans boue, et contrôle sur
    un rendu « comme le jeu » (texture 512 x 256, bilinéaire sans mipmaps, rouille).

0.5 (branche v0.5/remorqueB) : peintures de la remorque, à faire choisir au joueur, assorties au tracteur B « Peinture
d'époque » (convoi.py -- remorque --peinture=actuel|otan|vert --sortie=<dossier> ; images : rendus_remorque.py) :
  actuel  la remorque d'aujourd'hui (0.4.0), inchangée : le défaut ;
  otan    « Tout en OTAN » : le métal peint (caisse, col de cygne, bords, rampes, béquilles, cage, et les jantes en vert
          383 uni comme celles du tracteur B) au camouflage OTAN trois tons du tracteur B (mêmes teintes, même échelle,
          mêmes bords nets : convoi_tracteur_variantes.otan_nodes) et en CARC mate (convoi_commun.paint, carc_ids) ;
  vert    « OTAN discret » : le même métal peint en vert 383 uni (le vert CARC du tracteur B), passé, poussiéreux, usé.
Plancher en bois, tôle larmée, acier, caoutchouc, chaînes, moitié B, fanions, plaque OVERSIZE LOAD, bandes, pochoirs :
inchangés. Géométrie inchangée (mêmes triangles, mêmes uv) : seules les rampes changent de matière (tôle -> peinte).
"""
import math, os
import convoi_mesures as CM
import convoi_commun as C
from convoi_commun import add, sub, mul, newell
from convoi_tracteur import tire
from lecture_modeles import read_x
import convoi_cage as CG

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCES = os.path.join(os.path.dirname(HERE), "soucoupe", "sources")
DEMI_B = os.path.join(SOURCES, "demi_b_v1.x")          # la moitié B du cratère (même modèle Blender, même échelle)
SAUCER_PNG = os.path.join(SOURCES, "soucoupe.png")
R = CM.TRAILER_R
HB_Z = -1.725           # milieu de la moitié B en z
HB_Y0 = 0.76            # dessus des cales
CHAINS_DZ = (-2.0, -0.7, 0.8, 2.1)


# ------------------------------------------------------------------ peintures (0.5, branche v0.5/remorqueB)
PEINTURES = {"actuel": "Aujourd'hui (0.4.0)", "otan": "Tout en OTAN", "vert": "OTAN discret"}
PEINT = "actuel"
RAMPE = "tole"                  # matière des rampes relevées : tôle (actuel) ; peintes comme la caisse sinon
PEINTES = ("camo", "od2", "jambe", "od_peint")      # métal peint de la remorque (cage comprise) : CAMO_FN
CARC_IDS = (1, 2, 3, 23)        # ids de ces matières (3 : jambe et od, les jantes) : CARC mate (convoi_commun.paint)
VERT_SEED = 31.0


def vert_nodes(nt, P):
    """Vert 383 uni (le vert CARC du tracteur B) : passé par grandes plages (soleil), quelques retouches un peu plus
    sombres et plus fraîches à bord net (peinture refaite au pinceau) ; aucun motif."""
    import convoi_tracteur_variantes as VA
    g = VA.OTAN_TONES[0]
    n = C._noise(nt, P, 0.9, 3.0, 0.55, w=VERT_SEED, distortion=0.3)
    col = C._mix(nt, C._smooth(nt, 0.35, 0.65, n), C._c(tuple(v * 0.95 for v in g)), C._c(tuple(v * 1.05 for v in g)))
    r = C._noise(nt, P, 1.7, 2.0, 0.5, w=VERT_SEED + 5.0, distortion=0.35)
    return C._mix(nt, C._smooth(nt, 0.665, 0.672, r), col, C._c((68, 80, 58)))


def configure(peinture="actuel"):
    """Règle la peinture de la remorque (avant toute construction ; convoi.py remet d'abord les matières d'origine).
    Rend les ids peints en CARC (pour convoi_commun.paint) : vide pour la remorque d'aujourd'hui."""
    global PEINT, RAMPE
    if peinture not in PEINTURES:
        raise SystemExit("peinture de la remorque inconnue : %s (peintures : %s)" % (peinture, ", ".join(PEINTURES)))
    PEINT = peinture
    RAMPE = "tole" if peinture == "actuel" else "camo"
    if peinture == "actuel":
        return ()
    import convoi_tracteur_variantes as VA
    C.CATS["od"] = (C.CATS["od"][0], VA.OTAN_CATS["od"], C.CATS["od"][2])     # jantes : vert 383 uni du tracteur B
    C.CAMO_FN = VA.otan_nodes if peinture == "otan" else vert_nodes
    C.CAMO_CATS = set(PEINTES)
    return CARC_IDS


# ------------------------------------------------------------------ moitié B
M1000 = None           # 13/12/2026 : version de la M1000 refaite d'après photos (m1000.py) : "A", "B", "C" ou None


def half_b():
    if M1000:
        import m1000
        return m1000.half_b()
    """Triangles de la moitié B dans le repère du script : [(3 points, 3 uv du .x (v vers le bas))].
    Le .x est dans le repère du camion statique (x vers l'arrière, y haut, z gauche) : on le tourne (sans miroir)
    pour que la coupe (les bobines) regarde la gauche (+X), comme le prototype B choisi."""
    v, f, n, nf, uv = read_x(DEMI_B)
    xs = [p[0] for p in v]; zs = [p[2] for p in v]; ymin = min(p[1] for p in v)
    xc = (min(xs) + max(xs)) / 2; zc = (min(zs) + max(zs)) / 2

    def T(p):
        return (p[2] - zc, p[1] - ymin + HB_Y0, -(p[0] - xc) + HB_Z)
    V = [T(p) for p in v]
    tris = []
    for face in f:
        for k in range(1, len(face) - 1):
            ids = (face[0], face[k], face[k + 1])
            tris.append((tuple(V[i] for i in ids), tuple(uv[i] for i in ids)))
    return tris


def section(tris, z):
    pts = []
    for P3, _ in tris:
        for i in range(3):
            p, q = P3[i], P3[(i + 1) % 3]
            if (p[2] - z) * (q[2] - z) < 0:
                t = (z - p[2]) / (q[2] - p[2])
                pts.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return pts


def hull(points):
    P = sorted(set((round(a, 4), round(b, 4)) for a, b in points))
    if len(P) < 3:
        return P

    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in P:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(P):
        while len(up) >= 2 and cr(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def chain_path(tris, z, a=(1.0, 0.64), b=(-1.0, 0.64), lift=0.025, maxpts=10):
    """Chaîne tendue d'un bord du plateau à l'autre, par-dessus la moitié B (enveloppe convexe de la coupe)."""
    H = hull(section(tris, z) + [a, b])
    ra = (round(a[0], 4), round(a[1], 4)); rb = (round(b[0], 4), round(b[1], 4))
    ia, ib = H.index(ra), H.index(rb)
    n = len(H)
    p1 = [H[(ia + k) % n] for k in range((ib - ia) % n + 1)]
    p2 = [H[(ia - k) % n] for k in range((ia - ib) % n + 1)]
    best = p1 if max(q[1] for q in p1) > max(q[1] for q in p2) else p2
    # simplifie : garde les points qui changent le plus la direction
    while len(best) > maxpts:
        worst, wi = None, None
        for i in range(1, len(best) - 1):
            a0, a1, a2 = best[i - 1], best[i], best[i + 1]
            d = abs((a1[0] - a0[0]) * (a2[1] - a0[1]) - (a1[1] - a0[1]) * (a2[0] - a0[0]))
            if worst is None or d < worst:
                worst, wi = d, i
        best.pop(wi)
    cx = sum(q[0] for q in best) / len(best)
    return [(q[0] + (lift if q[0] > cx else -lift) * 0.3, q[1] + lift, z) for q in best]


# 0.4.0, version A « béquilles à roues jumelées » (03/12/2026). Les petites roues de support (idée du joueur) étaient
# « très très mal faites » : pneu beige, support en fil de fer, jouet collé sous le plateau, à peine visible. Ici : deux
# béquilles télescopiques comme celles d'une semi-remorque, aux coins avant du plateau bas, un peu en dehors de ses
# flancs (x ±1,00 à ±1,10 : lisibles à la caméra du jeu) ; tube extérieur carré, tube intérieur plus étroit, traverse
# entre les deux, boîte de manivelle et manivelle repliée côté droit (-X, le trottoir aux États-Unis) ; au pied, deux
# petites roues pleines jumelées sur un axe court (caoutchouc noir, moyeu acier). Bas des roues à y = -0,03 (3 cm
# au-dessus de la route attelée ; dételée, la remorque s'y pose presque à plat) : boîte « appui avant » de KV_Convoy.txt.
LEG_X, LEG_Z = 1.05, 0.99           # axe des béquilles (avant du tube extérieur à z 1,04, avant du plateau à 1,05)
LEG_H, LEG_IN = 0.05, 0.035         # demi-côtés des tubes extérieur et intérieur
LEG_Y0, LEG_Y1 = 0.29, 0.63         # bas et haut du tube extérieur (dessous du plateau à 0,36, dessus à 0,64)
SW_R, SW_W, SW_GAP = 0.14, 0.08, 0.045      # roues pleines : rayon, largeur, demi-écart (le tube intérieur passe entre)
SW_Y = SW_R - 0.03                  # axe des roues ; leur bas (y -0,03) est le point le plus bas de la remorque
CROSS_Y, CROSS_H = 0.323, 0.03      # traverse entre les béquilles, sous le plateau (milieu, demi-côté)
CRANK = -1                          # côté de la boîte de manivelle et de la manivelle repliée
GEAR_Y = 0.555                      # axe de la boîte de manivelle


# ------------------------------------------------------------------ roues
def build_wheel(g):
    if M1000:
        import m1000
        return m1000.build_wheel(g)
    if HET:
        import het_remorque
        return het_remorque.build_wheel(g)
    """Une paire jumelée (1er essieu, une roue physique de chaque côté) : jantes sur les deux flancs extérieurs."""
    w, gap = CM.TRAILER_DUAL_W, CM.DUAL_GAP
    tire(g, (w + gap) / 2, w, R, outer=(1,), n_lo=12)
    tire(g, -(w + gap) / 2, w, R, outer=(-1,), n_lo=12)


def build_axle(g):
    if M1000:
        import m1000
        return m1000.build_axle(g)
    if HET:
        import het_remorque
        return het_remorque.build_axle(g)
    w, gap, tr = CM.TRAILER_DUAL_W, CM.DUAL_GAP, CM.TRAILER_TRACK
    for s in (1, -1):
        tire(g, s * (tr + (w + gap) / 2), w, R, outer=(s,), n_lo=12)
        tire(g, s * (tr - (w + gap) / 2), w, R, outer=(), rim=False, n_lo=12)
    inner = tr - w - gap / 2 - 0.01
    g.cyl((-inner, 0, 0), (inner, 0, 0), 0.055, "acier2", n=6 if not g.hi else 16, caps=(False, False))


# ------------------------------------------------------------------ caisse
HET = False            # 13/12/2026 : la remorque est la M1000 (het_remorque.py)


def build_body(g, hb):
    if M1000:
        import m1000
        return m1000.build_body(g, hb)
    if HET:
        import het_remorque
        return het_remorque.build_body(g)
    hi = g.hi
    # ---- col de cygne (plateau haut) et col incliné
    g.box((0, 1.14, 2.80), (1.00, 0.12, 1.05), "camo", skip=("-y",), mats={"+y": "tole"})
    g.prism_x([(1.05, 0.36), (1.35, 0.36), (1.80, 1.02), (1.80, 1.26), (1.53, 1.26), (1.05, 0.64)], -0.70, 0.70,
              "camo", skip_edges=(0, 1, 2, 5))
    # ---- 0.4.0 : béquilles à roues jumelées à l'avant du plateau bas (version A, voir LEG_X) ; leurs îles d'uv sont
    # rangées ensemble dans un bloc à fond sombre (convoi.py : unwrap(block=...), dark_block), sauf la traverse
    n0 = len(g.parts)
    support(g)
    for P in g.parts[n0:]:
        P["appui"] = not P.get("hors_bloc")
    # ---- puits (plancher en bois), pente arrière, plateau arrière
    g.box((0, 0.50, HB_Z), (1.00, 0.14, 2.775), "camo", skip=("-y",), mats={"+y": "bois"})
    g.prism_x([(-4.70, 0.71), (-4.70, 0.97), (-4.47, 0.64), (-4.47, 0.36)], -1.00, 1.00, "camo",
              skip_edges=(0, 2, 3), mats={1: "tole"})
    g.box((0, 0.84, -5.60), (1.00, 0.13, 0.90), "camo", skip=("-y",), mats={"+y": "tole", "-z": "bandes"})
    # ---- feux stop, plaque, rampes relevées, fanions
    for sg in (1, -1):
        g.box((sg * 0.85, 0.875, -6.515), (0.07, 0.06, 0.015), "od2", skip=("-y",))
    g.box((0, 0.53, -6.52), (0.62, 0.085, 0.015), "jaune", skip=("-y",))
    for sg in (1, -1):
        piv = (sg * 0.55, 0.97, -6.45)
        g.box((sg * 0.55, 0.97 + 0.55, -6.45), (0.19, 0.55, 0.025), RAMPE, skip=("-y",),
              M=lambda p, piv=piv: rot_x14(p, piv))
        g.cyl((sg * 0.97, 0.97, -6.43), (sg * 0.97, 1.95, -6.43), 0.012, "acier2", n=4 if not hi else 8, caps=(False, False))
        for o in (1, -1):
            flag(g, sg, o, hi)
    # ---- cales sous la moitié B
    for dz in (-2.1, -0.2, 1.9):
        g.box((0, 0.69, HB_Z + dz), (0.92, 0.07, 0.14), "cale", skip=("-y",))
    # ---- chaînes par-dessus la moitié B et tendeurs
    for dz in CHAINS_DZ:
        z = HB_Z + dz
        path = chain_path(hb, z, maxpts=10 if not hi else 40)
        g.ribbon(path, 0.022, (0, 0, 1), "chaine", (0, 1.4, z))
        for sg in (1, -1):
            g.box((sg * 1.02, 0.70, z), (0.03, 0.08, 0.035), "acier2", skip=("-y", "-x" if sg > 0 else "+x"))
    # ---- 0.2.1 : la cage ouverte et les trois petits chapeaux, sur le plateau arrière (aucun texte)
    CG.build_cage(g)
    if hi:
        details(g)
    import convoi_remorque_militaire as MB   # 12/12/2026 : le kit militaire (caisse, roue, bidons, filet, sacs, feux)
    MB.grand(g)


def _drop_down_faces(P):
    """Retire les faces tournées vers le bas (jamais vues d'une caméra au-dessus du sol : face posée sur la route)."""
    keep = []
    for f in P["faces"]:
        n = newell(f[0]); ln = math.sqrt(sum(c * c for c in n)) or 1.0
        if n[1] / ln > -0.99:
            keep.append(f)
    P["faces"] = keep


def solid_wheel(g, xc, outer):
    """Roue pleine d'axe X centrée en (xc, SW_Y, LEG_Z) ; outer : côté du moyeu visible (+1 = +X). Léger : octogone
    circonscrit à la roue détaillée (bas à y SW_Y - SW_R), sans la face du dessous ; bande de roulement dépliée en une
    seule bande, flancs à part. Détaillé : épaules arrondies, flancs, moyeu d'acier, boulons, écrou d'axe."""
    a, b = xc - SW_W / 2, xc + SW_W / 2
    if not g.hi:
        n = 8; r = SW_R / math.cos(math.pi / n)
        P = g.cyl((a, SW_Y, LEG_Z), (b, SW_Y, LEG_Z), r, "caoutchouc", n=n, caps=(False, False), strip=True)
        _drop_down_faces(P)
        ring = [(SW_Y - r * math.sin(2 * math.pi * (i + 0.5) / n), LEG_Z + r * math.cos(2 * math.pi * (i + 0.5) / n))
                for i in range(n)]
        for x, s in ((a, -1), (b, 1)):
            g.quad([(x, y, z) for y, z in ring], (s, 0, 0), "caoutchouc")
        return
    n = 32
    prof = [(-SW_W / 2, SW_R * 0.62), (-SW_W / 2, SW_R * 0.88), (-SW_W / 2 + 0.008, SW_R * 0.965),
            (-SW_W / 2 + 0.02, SW_R), (SW_W / 2 - 0.02, SW_R), (SW_W / 2 - 0.008, SW_R * 0.965),
            (SW_W / 2, SW_R * 0.88), (SW_W / 2, SW_R * 0.62)]

    def T(dx, rr, ang):
        return (xc + dx, SW_Y + rr * math.sin(ang), LEG_Z + rr * math.cos(ang))
    P = g.part(0.0)
    for i in range(n):
        a0 = 2 * math.pi * i / n; a1 = 2 * math.pi * (i + 1) / n; am = (a0 + a1) / 2
        for k in range(len(prof) - 1):
            (xa, ra), (xb, rb) = prof[k], prof[k + 1]
            q = [T(xa, ra, a0), T(xb, rb, a0), T(xb, rb, a1), T(xa, ra, a1)]
            g.face(P, q, sub(T((xa + xb) / 2, ra + rb, am), T((xa + xb) / 2, 0, 0)), "caoutchouc")
    for s in (-1, 1):
        x = xc + s * SW_W / 2
        Q = g.part(0.0)
        for i in range(n):
            a0 = 2 * math.pi * i / n; a1 = 2 * math.pi * (i + 1) / n
            q = [T(s * SW_W / 2, SW_R * 0.62, a0), T(s * SW_W / 2, SW_R * 0.62, a1),
                 T(s * SW_W / 2, SW_R * 0.44, a1), T(s * SW_W / 2, SW_R * 0.44, a0)]
            g.face(Q, q, (s, 0, 0), "caoutchouc")
        # moyeu d'acier (disque un peu en relief), boulons et écrou d'axe du côté visible
        g.cyl((x - s * 0.01, SW_Y, LEG_Z), (x + s * 0.005, SW_Y, LEG_Z), SW_R * 0.46, "moyeu", n=24,
              caps=(False, True) if s > 0 else (True, False), bevel=0.003)
        if s == outer:
            for k in range(4):
                an = 2 * math.pi * (k + 0.5) / 4
                c = (SW_Y + 0.036 * math.sin(an), LEG_Z + 0.036 * math.cos(an))
                g.cyl((x + s * 0.004, c[0], c[1]), (x + s * 0.011, c[0], c[1]), 0.0075, "acier2", n=6,
                      caps=(False, True) if s > 0 else (True, False), bevel=0.0015)
            g.cyl((x + s * 0.004, SW_Y, LEG_Z), (x + s * 0.017, SW_Y, LEG_Z), 0.017, "acier2", n=6,
                  caps=(False, True) if s > 0 else (True, False), bevel=0.002)


def support(g):
    """Les deux béquilles (voir LEG_X). Léger : 156 triangles (tubes sans les faces cachées, roues sans le dessous)."""
    hi = g.hi
    for sg in (1, -1):
        x = sg * LEG_X
        inner = "-x" if sg > 0 else "+x"                 # face du tube contre le flanc du plateau
        yc, hy = (LEG_Y0 + LEG_Y1) / 2, (LEG_Y1 - LEG_Y0) / 2
        # tube extérieur : en U (dehors, avant, arrière ; une bande) et dessus à part ; détaillé : tube entier, collier
        # du bas, plaque du haut, goupille, pattes boulonnées sur le flanc (arrière) et sur l'avant du plateau
        if not hi:
            g.box((x, yc, LEG_Z), (LEG_H, hy, LEG_H), "jambe", skip=("-y", "+y", inner), strip=True)
            g.box((x, yc, LEG_Z), (LEG_H, hy, LEG_H), "jambe", skip=("-y", "-x", "+x", "-z", "+z"))
        else:
            g.box((x, yc, LEG_Z), (LEG_H, hy, LEG_H), "jambe", bevel=0.006)
            g.box((x, LEG_Y0 + 0.016, LEG_Z), (LEG_H + 0.007, 0.016, LEG_H + 0.007), "jambe", bevel=0.004)
            g.box((x, LEG_Y1 + 0.005, LEG_Z), (LEG_H + 0.006, 0.005, LEG_H + 0.006), "jambe", bevel=0.002)
            g.cyl((x + sg * (LEG_H + 0.007), LEG_Y0 + 0.016, LEG_Z), (x + sg * (LEG_H + 0.030), LEG_Y0 + 0.016, LEG_Z),
                  0.008, "jambe_acier", n=8, bevel=0.002)
            g.box((sg * 1.006, 0.50, LEG_Z - LEG_H - 0.036), (0.006, 0.115, 0.036), "jambe", bevel=0.003)
            for yy in (0.42, 0.50, 0.58):
                g.cyl((sg * 1.012, yy, LEG_Z - LEG_H - 0.036), (sg * 1.019, yy, LEG_Z - LEG_H - 0.036), 0.009,
                      "acier2", n=6, bevel=0.002)
            g.box((sg * 0.90, 0.50, 1.056), (0.10, 0.115, 0.006), "jambe", bevel=0.003)
            for yy in (0.42, 0.58):
                for xx in (0.84, 0.94):
                    g.cyl((sg * xx, yy, 1.062), (sg * xx, yy, 1.069), 0.009, "acier2", n=6, bevel=0.002)
        # tube intérieur : sort du tube extérieur et descend entre les roues jusqu'à l'axe (acier nu, graissé)
        yb, yt = SW_Y - (0.0 if not hi else 0.02), LEG_Y0 + 0.05
        g.box((x, (yb + yt) / 2, LEG_Z), (LEG_IN, (yt - yb) / 2, LEG_IN), "jambe_acier",
              skip=("-y", "+y") if not hi else ("+y",), strip=True, bevel=0.004)
        if hi:
            # chape du pied (autour de l'axe), axe, trou de réglage du tube intérieur
            g.box((x, SW_Y + 0.012, LEG_Z), (SW_GAP - 0.006, 0.05, 0.048), "jambe", bevel=0.006)
            g.cyl((x - SW_GAP - SW_W - 0.012, SW_Y, LEG_Z), (x + SW_GAP + SW_W + 0.012, SW_Y, LEG_Z), 0.016,
                  "acier2", n=12, bevel=0.002)
            g.box((x + sg * LEG_IN, 0.268, LEG_Z), (0.002, 0.008, 0.008), "trou", bevel=0.0)
        # deux roues pleines jumelées, de part et d'autre du tube intérieur
        for s in (-1, 1):
            solid_wheel(g, x + s * (SW_GAP + SW_W / 2), outer=s)
    # traverse entre les deux tubes extérieurs, sous le plateau (hors du bloc : île longue et fine, olive)
    P = g.box((0, CROSS_Y, LEG_Z), (1.0, CROSS_H, CROSS_H), "jambe",
              skip=("-y", "-x", "+x") if not hi else (), strip=True, bevel=0.005)
    P["hors_bloc"] = True
    if hi:
        for sg in (1, -1):
            g.box((sg * 0.975, CROSS_Y, LEG_Z), (0.012, CROSS_H + 0.012, CROSS_H + 0.012), "jambe", bevel=0.004)
    # boîte de manivelle (dehors du tube, en haut) et manivelle repliée, accrochée le long du tube
    x0 = CRANK * (LEG_X + LEG_H)                        # face extérieure du tube
    gx = x0 + CRANK * 0.0275
    if not hi:
        g.box((gx, GEAR_Y, LEG_Z), (0.0275, 0.055, 0.055), "jambe", skip=("-y", "+y", "-x" if CRANK > 0 else "+x"),
              strip=True)
        g.box((gx, GEAR_Y, LEG_Z), (0.0275, 0.055, 0.055), "jambe", skip=("-y", "-x", "+x", "-z", "+z"))
    else:
        g.box((gx, GEAR_Y, LEG_Z), (0.0275, 0.055, 0.055), "jambe", bevel=0.007)
        g.box((gx + CRANK * 0.031, GEAR_Y, LEG_Z), (0.004, 0.045, 0.045), "jambe", bevel=0.002)
        for dy in (-0.032, 0.032):
            for dz in (-0.032, 0.032):
                g.cyl((gx + CRANK * 0.035, GEAR_Y + dy, LEG_Z + dz), (gx + CRANK * 0.041, GEAR_Y + dy, LEG_Z + dz),
                      0.006, "acier2", n=6, bevel=0.0015)
        g.cyl((gx + CRANK * 0.035, GEAR_Y, LEG_Z), (gx + CRANK * 0.058, GEAR_Y, LEG_Z), 0.011, "acier2", n=10,
              bevel=0.002)
    ax = gx + CRANK * 0.0435                              # bras de la manivelle, replié vers le bas contre la boîte
    ya, yb2 = 0.32, GEAR_Y + 0.012
    g.box((ax, (ya + yb2) / 2, LEG_Z), (0.008, (yb2 - ya) / 2, 0.015), "jambe_acier",
          skip=("-y", "+y", "-x" if CRANK > 0 else "+x") if not hi else (), strip=True, bevel=0.003)
    if hi:
        g.cyl((ax + CRANK * 0.008, 0.335, LEG_Z), (ax + CRANK * 0.062, 0.335, LEG_Z), 0.013, "jambe_acier", n=10,
              bevel=0.004)
        g.box(((x0 + ax) / 2, 0.37, LEG_Z), (abs(ax - x0) / 2, 0.008, 0.012), "jambe", bevel=0.002)


def rot_x14(p, c):
    a = math.radians(14.0)
    q = sub(p, c)
    return add(c, (q[0], q[1] * math.cos(a) - q[2] * math.sin(a), q[1] * math.sin(a) + q[2] * math.cos(a)))


def flag(g, sg, o, hi):
    """Fanion rouge (deux faces : une de chaque côté). Modèle détaillé : un peu ondulé."""
    x = sg * 0.97
    if not hi:
        xo = x + o * 0.002           # deux faces écartées : jamais confondues
        g.quad([(xo, 1.95, -6.43), (xo, 1.95, -6.17), (xo, 1.78, -6.17), (xo, 1.78, -6.43)], (o, 0, 0), "rouge")
        return
    P = g.part(0.0)
    n = 8
    for i in range(n):
        za, zb = -6.43 + 0.26 * i / n, -6.43 + 0.26 * (i + 1) / n
        xa = x + 0.012 * math.sin(i * 1.3) * (i / n); xb = x + 0.012 * math.sin((i + 1) * 1.3) * ((i + 1) / n)
        g.face(P, [(xa + o * 0.003, 1.95, za), (xb + o * 0.003, 1.95, zb), (xb + o * 0.003, 1.78, zb), (xa + o * 0.003, 1.78, za)],
               (o, 0, 0), "rouge")


def details(g):
    # col de cygne : feux de gabarit orange, pare-chocs de col
    for sg in (1, -1):
        g.box((sg * 0.85, 1.20, 3.853), (0.05, 0.025, 0.004), "ambre", bevel=0.003)
    g.box((0, 1.05, 3.858), (0.95, 0.02, 0.008), "od2", bevel=0.004)
    # bords de plateau, poches de ridelles (puits)
    for sg in (1, -1):
        g.box((sg * 1.008, 0.58, HB_Z), (0.008, 0.022, 2.775), "od2", bevel=0.004)
        for k in range(7):
            g.box((sg * 1.02, 0.52, HB_Z + 2.4 - k * 0.80), (0.02, 0.05, 0.045), "od2", bevel=0.005)
    # feux stop : glaces
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        g.quad([(sg * 0.79, 0.825, -6.5305), (sg * 0.91, 0.825, -6.5305), (sg * 0.91, 0.925, -6.5305), (sg * 0.79, 0.925, -6.5305)],
               (0, 0, -1), "feu", zone="stop_" + side)
    # plaque : attaches
    for sg in (1, -1):
        g.box((sg * 0.45, 0.66, -6.515), (0.03, 0.05, 0.008), "acier2", bevel=0.003)
    # rampes : charnières et nervures
    for sg in (1, -1):
        g.cyl((sg * 0.55 - 0.18, 0.985, -6.45), (sg * 0.55 + 0.18, 0.985, -6.45), 0.022, "acier2", n=12)
        for k in range(5):
            piv = (sg * 0.55, 0.97, -6.45)
            g.box((sg * 0.55, 0.97 + 0.15 + 0.2 * k, -6.45 - 0.027), (0.18, 0.008, 0.004), RAMPE, bevel=0.002,
                  M=lambda p, piv=piv: rot_x14(p, piv))


def build_decals(g):
    if M1000:
        import m1000
        return m1000.build_decals(g)
    """Pochoirs : « M-377 » sur le côté gauche du col, « OVERSIZE LOAD » sur la plaque (lue de l'arrière : vers -X)."""
    g.text("M-377", (1.00, 1.215, 3.60), (0, 0, -1), (0, -1, 0), 0.08, (1, 0, 0), "pochoir")
    g.text("OVERSIZE LOAD", (0.55, 0.585, -6.535), (-1, 0, 0), (0, -1, 0), 0.095, (0, 0, -1), "pochoir")
