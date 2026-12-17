"""Peinture fine du convoi (chantier P2, 16/12/2026), trois versions à faire choisir, pour chacune des trois livrées :

    blender -b --factory-startup -P dev/blender/convoi.py -- tout --livrees=otan,vert,sable --finition=A \
            --sortie=<dossier> --cache=<dossier>
    (puis --finition=B ou C avec --repeindre et le même cache : seules les peintures changent)

  A « Nette »       traits de panneaux (joints de tôle), rivets et boulons, pochoirs de l'armée plus grands et plus nets
                    (codes de pare-chocs, plaque de charge, NO STEP, numéros, disque de classe de pont), creux et arêtes
                    nets, très peu de saleté ;
  B « En service »  A + poussière en dégradé vers le bas, crasse dans les creux (passes d'occlusion et de creux), arêtes
                    un peu usées (passe d'arêtes), quelques éclats d'apprêt ;
  C « En campagne » B + boue sur les passages de roues et le bas de la remorque, sable sur les dessus, coulures.
Sans --finition, rien ne change (pochoirs, cuisson et peinture d'avant : convoi_livrees.paint).

Pourquoi (le jeu réduit les textures de véhicule à 512 px, 23 à 28 px par case) : un détail doit faire au moins 2 px
à 512. Les traits et les rivets sont donc dessinés gros (trait de 3 cm et reflet de 2 cm, rivet de 5,6 cm tous les
22 cm), les pochoirs à lire font 0,20 à 0,28 de haut (5 à 8 px), les autres (NO STEP, codes) se lisent comme des
blocs. Les détails sont des « décalcomanies » du modèle détaillé (passe de couleur seulement, comme les pochoirs
d'avant) : le modèle du jeu (triangles, uv) ne change pas. Ils sont placés d'après les faces du modèle du jeu
(convoi.build) : rivets le long des arêtes des grands panneaux peints, joints de tôle en travers des panneaux longs.
Saletés : passes cuites (occlusion, creux, arêtes, hauteur, bruits) et une passe « pos » (position dans l'objet,
cuite seulement avec --finition) pour la boue autour des roues et les coulures.
Rien n'imite un vrai document ni une vraie unité : codes inventés (« X-9 », « HQ 7 »), plaque de charge faite de
traits sans texte, numéro « 07 », disque de pont « 70 » (la classe du porte-char, comme sur les vrais) ; aucune marque.
"""
import math
import numpy as np
import convoi_commun as C

FINITIONS = {"A": "Nette", "B": "En service", "C": "En campagne"}
FINITION = None

# catégories des détails (passe de couleur seulement : leur id, celui des pochoirs, ne sert pas)
DECALS = {
    "rivet": (20, (40, 40, 37), True),
    "rivet_clair": (20, (146, 142, 126), True),
    "trait": (20, (36, 36, 33), True),
    "trait_clair": (20, (126, 124, 110), True),
    "plaque": (20, (172, 166, 142), True),
    "plaque_ligne": (20, (64, 62, 56), True),
    "pochoir_net": (20, (30, 30, 28), True),
}
RIVETES = {"camo", "od", "od2", "od_peint", "jambe"}       # panneaux peints qui prennent des rivets
JOINTS = RIVETES | {"tole"}                                # et des joints de tôle
LIFT = 0.005
POS_K = ((3.0, 12.0, 0.0), (1 / 6.0, 1 / 24.0, 1 / 6.0))   # passe « pos » : (p + a) x b, dans [0, 1]
# 0.6.1 (17/12/2026) : le numéro « 07 » du tracteur. Il était peint sur les flancs du capot ; les volets du capot
# (m1070.CAPOT) l'emportent en s'ouvrant, penché de 75°. Places essayées (planche du 17/12/2026), même police, même
# matière : « pare_chocs » (retenue) : sur le pare-chocs avant, à droite de la plaque OVERSIZE LOAD vue de face,
# au-dessus du code HQ 7 ; « bouts » : aux deux bouts du pare-chocs, au-dessus des deux codes ; « capot » : sur les
# flancs du capot, comme avant.
NUMERO_07 = "pare_chocs"
NUMEROS_07 = ("pare_chocs", "bouts", "capot")


def configure(f):
    global FINITION
    if f not in FINITIONS:
        raise SystemExit("finition inconnue : %s (finitions : %s)" % (f, ", ".join(FINITIONS)))
    FINITION = f
    C.CATS.update(DECALS)
    C.PASSES["pos"] = pos_nodes


def pos_nodes(m):
    """Passe « pos » : position dans l'objet (repère de Blender), ramenée dans [0, 1] (POS_K)."""
    nt, em = C._nodes(m)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    a = nt.nodes.new("ShaderNodeVectorMath"); a.operation = "ADD"
    a.inputs[1].default_value = POS_K[0]
    nt.links.new(tc.outputs["Object"], a.inputs[0])
    b = nt.nodes.new("ShaderNodeVectorMath"); b.operation = "MULTIPLY"
    b.inputs[1].default_value = POS_K[1]
    nt.links.new(a.outputs[0], b.inputs[0])
    nt.links.new(b.outputs[0], em.inputs["Color"])


def decode_pos(P):
    """Passe « pos » -> (x, y, z) de Blender (tableaux h x w)."""
    p = P["pos"][..., :3]
    return [p[..., i] / POS_K[1][i] - POS_K[0][i] for i in range(3)]


# ------------------------------------------------------------------ détails (modèle détaillé, passe de couleur)
def _quad(g, O, ea, eb, a0, a1, b0, b1, n, mat, lift=LIFT):
    q = [C.add(C.add(O, C.mul(ea, a)), C.add(C.mul(eb, b), C.mul(n, lift)))
         for a, b in ((a0, b0), (a1, b0), (a1, b1), (a0, b1))]
    g.quad(q, n, mat)


def _rivet(g, P, ea, eb, n, up, r=0.028):
    """Un rivet : point sombre et petit reflet décalé vers la lumière (up : direction du haut dans le plan)."""
    _quad(g, P, ea, eb, -r, r, -r, r, n, "rivet")
    Q = C.add(P, C.mul(up, r * 0.45))
    _quad(g, Q, ea, eb, -r * 0.5, r * 0.5, -r * 0.5, r * 0.5, n, "rivet_clair", LIFT + 0.0015)


def _plan(pts):
    """Base d'une face plane : normale, axe de sa plus longue arête, l'autre axe, origine (coin des mins) et étendues."""
    n = C.norm(C.newell(pts))
    k = max(range(len(pts)), key=lambda i: math.dist(pts[i], pts[(i + 1) % len(pts)]))
    e1 = C.norm(C.sub(pts[(k + 1) % len(pts)], pts[k]))
    e2 = C.norm(C.cross(n, e1))
    A = [C.dot(C.sub(p, pts[0]), e1) for p in pts]
    B = [C.dot(C.sub(p, pts[0]), e2) for p in pts]
    O = C.add(pts[0], C.add(C.mul(e1, min(A)), C.mul(e2, min(B))))
    return n, e1, e2, O, max(A) - min(A), max(B) - min(B)


def _haut(n, e1, e2):
    """Direction « vers la lumière » dans le plan : le haut (+y du script) projeté, sinon vers l'avant (+z)."""
    for ref in ((0, 1, 0), (0, 0, 1), (1, 0, 0)):
        v = C.sub(ref, C.mul(n, C.dot(ref, n)))
        if math.sqrt(C.dot(v, v)) > 0.3:
            return C.norm(v)
    return e2


def details(g, key, gl):
    """Rivets, joints de tôle et pochoirs de la finition sur la Geo détaillée g ; gl : la Geo du modèle du jeu (ses
    faces, repère du script). Rend le nombre de rivets et de joints."""
    nr = nj = 0
    for part in gl.parts:
        for pts, mat, _ in part["faces"]:
            if mat not in JOINTS or len(pts) < 3:
                continue
            n, e1, e2, O, L1, L2 = _plan(pts)
            if n[1] < -0.6:                       # dessous : jamais vu
                continue
            aire = math.sqrt(C.dot(C.newell(pts), C.newell(pts))) / 2
            if aire < 0.5:
                continue
            up = _haut(n, e1, e2)
            rect = aire > 0.9 * L1 * L2
            # joints de tôle en travers des panneaux longs (et une rangée de boulons le long de chaque joint)
            if rect and aire >= 1.5 and L1 >= 1.8:
                k = max(2, round(L1 / 1.4))
                for i in range(1, k):
                    s = L1 * i / k
                    _quad(g, O, e1, e2, s - 0.015, s + 0.015, 0.04, L2 - 0.04, n, "trait")
                    _quad(g, O, e1, e2, s + 0.015, s + 0.035, 0.04, L2 - 0.04, n, "trait_clair")
                    nj += 1
                    if mat in RIVETES:
                        b = 0.12
                        while b < L2 - 0.08:
                            _rivet(g, C.add(O, C.add(C.mul(e1, s - 0.07), C.mul(e2, b))), e1, e2, n, up)
                            nr += 1
                            b += 0.22
            if mat not in RIVETES or not rect:
                continue
            # rivets le long des arêtes longues (une seule rangée au milieu d'une bande étroite)
            if L2 < 0.35:
                if L1 >= 0.6:
                    a = 0.12
                    while a < L1 - 0.08:
                        _rivet(g, C.add(O, C.add(C.mul(e1, a), C.mul(e2, L2 / 2))), e1, e2, n, up)
                        nr += 1
                        a += 0.22
                continue
            for (L, ea, eb, fixe) in ((L1, e1, e2, (0.07, L2 - 0.07)), (L2, e2, e1, (0.07, L1 - 0.07))):
                if L < 0.6:
                    continue
                for f in fixe:
                    a = 0.12
                    while a < L - 0.08:
                        P = C.add(O, C.add(C.mul(ea, a), C.mul(eb, f)))
                        _rivet(g, P, e1, e2, n, up)
                        nr += 1
                        a += 0.22
    pochoirs(g, key)
    return nr, nj


def _disque(g, c, r, R_, D, out, n=16):
    """Disque jaune de classe de pont : un polygone (plaque) et son chiffre."""
    pts = [C.add(c, C.add(C.mul(R_, r * math.cos(2 * math.pi * i / n)), C.mul(D, r * math.sin(2 * math.pi * i / n))))
           for i in range(n)]
    pts = [C.add(p, C.mul(out, LIFT)) for p in pts]
    g.quad(pts, out, "jaune")


def _plaque(g, A, R_, D, w, h, out):
    """Plaque de charge : rectangle clair et quatre lignes de traits sombres (sans texte : rien d'un vrai document)."""
    _quad(g, A, R_, D, 0.0, w, 0.0, h, out, "plaque")
    for i in range(4):
        b = h * (0.18 + 0.2 * i)
        segs = ((0.08, 0.55), (0.62, 0.92)) if i % 2 == 0 else ((0.08, 0.40), (0.48, 0.80))
        for s0, s1 in segs:
            _quad(g, A, R_, D, w * s0, w * s1, b, b + h * 0.08, out, "plaque_ligne", LIFT + 0.0015)


def pochoirs(g, key):
    """Pochoirs de la finition (à la place de ceux de m1070/m1000.build_decals) : mêmes OVERSIZE LOAD, le reste plus
    grand pour se lire à 512 px, codes inventés."""
    if key == "tracteur":
        import m1070 as T
        zf = T.Z_FRONT + 0.013
        g.text("OVERSIZE LOAD", (-0.53, 0.762, zf), (1, 0, 0), (0, -1, 0), 0.095, (0, 0, 1))
        # codes du pare-chocs (vu de face, la gauche du lecteur est la droite du camion, -X)
        g.text("X-9", (-1.16, 0.70, T.Z_FRONT + 0.003), (1, 0, 0), (0, -1, 0), 0.10, (0, 0, 1), "pochoir_clair")
        g.text("HQ 7", (0.78, 0.70, T.Z_FRONT + 0.003), (1, 0, 0), (0, -1, 0), 0.10, (0, 0, 1), "pochoir_clair")
        # numéro 07 sur le pare-chocs (NUMERO_07) : 0,18 de haut (la face du pare-chocs, sous son biseau, n'a que 0,20
        # au-dessus des codes), hors des chapes de manille du modèle détaillé (x 0,62 à 0,78)
        if NUMERO_07 not in NUMEROS_07:
            raise SystemExit("convoi_finitions : NUMERO_07 inconnu : %s (%s)" % (NUMERO_07, ", ".join(NUMEROS_07)))
        if NUMERO_07 in ("pare_chocs", "bouts"):
            for x0 in ((0.84,) if NUMERO_07 == "pare_chocs" else (0.84, -1.15)):
                g.text("07", (x0, 0.905, T.Z_FRONT + 0.003), (1, 0, 0), (0, -1, 0), 0.18, (0, 0, 1), "pochoir_net")
        for sg in (1, -1):
            x = sg * (T.CAB_X + 0.02)
            R_ = (0, 0, -1) if sg > 0 else (0, 0, 1)
            z0 = 2.34 if sg > 0 else 1.88                 # sous la vitre de la porte, devant la vitre basse
            g.text("USA", (x, 2.20, z0), R_, (0, -1, 0), 0.18, (sg, 0, 0), "pochoir_net")
            if NUMERO_07 == "capot":
                # numéro sur les flancs du capot (lu de chaque côté)
                xh = sg * (T.NOSE_XR + 0.006)              # moins de 3,5 cm du flanc (cage de cuisson)
                zh = 3.80 if sg > 0 else 3.30
                g.text("07", (xh, 2.12, zh), R_, (0, -1, 0), 0.26, (sg, 0, 0), "pochoir_net")
            # NO STEP sur les tablettes des ailes avant, lu du dehors
            za = 3.55 if sg > 0 else 2.95                  # haut des lettres vers le capot, pied vers le dehors
            g.text("NO STEP", (sg * 0.98, T.FENDER_Y + 0.004, za), R_, (sg, 0, 0), 0.12, (0, 1, 0), "pochoir_net")
            # plaque de charge derrière la porte, sous la vitre d'équipage
            _plaque(g, (sg * (T.CAB_X + 0.004), 2.10, 0.95 if sg > 0 else 0.65), R_, (0, -1, 0), 0.30, 0.20,
                    (sg, 0, 0))
    else:
        import m1000 as M
        e = M.E(1.0)
        g.text("OVERSIZE LOAD", (0.55 * e, 1.005 + 0.04 * (e - 1), M.Z_REAR - 0.033), (-1, 0, 0), (0, -1, 0),
               0.095 * e, (0, 0, -1), "pochoir")
        for s in (1, -1):
            z0 = 6.17 if s > 0 else 4.63                                 # lu de gauche à droite des deux côtés
            g.text("U.S. ARMY", (s * (M.NECK_XA + 0.004), 2.14, z0), (0, 0, -s), (0, -1, 0), 0.20, (s, 0, 0),
                   "pochoir_clair")
            # plaque de charge sur le flanc du tablier, entre deux poches de ridelle
            z1 = 1.81 if s > 0 else 1.51
            _plaque(g, (s * (M.HALF + 0.004), 1.08, z1), (0, 0, -s), (0, -1, 0), 0.30, 0.16, (s, 0, 0))
            # numéro de la remorque à l'arrière du flanc
            z2 = -6.95 if s > 0 else -7.45
            g.text("07", (s * (M.HALF + 0.004), 1.07, z2), (0, 0, -s), (0, -1, 0), 0.14, (s, 0, 0), "pochoir_net")
        # codes de la barre arrière (lus de l'arrière)
        g.text("X-9", (1.05, 0.765, M.Z_REAR - 0.003), (-1, 0, 0), (0, -1, 0), 0.12, (0, 0, -1), "pochoir_clair")
        g.text("HQ 7", (-0.65, 0.765, M.Z_REAR - 0.003), (-1, 0, 0), (0, -1, 0), 0.12, (0, 0, -1), "pochoir_clair")
        # NO STEP sur le nez du bras (dessus, lu de l'avant)
        yt = M.arm_top(7.38) + 0.006                     # le dessus descend vers le nez : à moins de 3,5 cm
        g.text("NO STEP", (-0.30, yt, 7.38), (1, 0, 0), (0, 0, 1), 0.10, (0, 1, 0), "pochoir_net")
        # disque de classe de pont sur la face avant du bras
        _disque(g, (0.0, 1.80, M.Z_FRONT + 0.004), 0.17, (1, 0, 0), (0, 1, 0), (0, 0, 1))
        g.text("70", (-0.118, 1.875, M.Z_FRONT + 0.008), (1, 0, 0), (0, -1, 0), 0.15, (0, 0, 1), "pochoir_net")


# ------------------------------------------------------------------ peinture
def paint(P, livree, finition, roues=(), rayon=0.6, remorque=False):
    """Compose la peinture d'une finition à partir des passes cuites (tableaux h x w ; ligne 0 = bas) ; rend 0-255.
    Même base que convoi_livrees.paint (lumière peinte, occlusion, creux, taches), plus nette ; puis, selon la finition,
    les saletés. roues : centres des roues (repère de Blender) ; rayon : celui des pneus ; remorque : boue en bas."""
    sm = C.smooth
    B_ = finition in ("B", "C")
    Cf = finition == "C"
    sable = livree == "sable"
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
    soft = np.isin(cid, C.CARGO_IDS)
    hole = cid == C.HOLE_ID
    vertical = np.abs(nz) < 0.6
    up = nz >= 0.6
    # lumière peinte et occlusion (comme les livrées)
    light = 0.84 + 0.22 * sm(-0.8, 0.9, nz) + np.where(vertical, 0.05 * sm(0.2, 2.3, h), 0.0)
    c = c * light[..., None]
    c = c * (0.70 + 0.30 * ao ** 1.1)[..., None]
    # creux nets : une marge étroite du passage (au lieu de 0,30 à 0,92) donne un trait au lieu d'un dégradé
    creux = 1.0 - sm(0.40, 0.72, cav)
    c = c * (1.0 - 0.45 * creux)[..., None]
    sb = sm(0.3, 0.7, blot)
    c = c * (0.97 + 0.05 * sb)[..., None]
    # arêtes vives : un liseré clair net (1 à 2 px à 512)
    convex = edge * sm(0.55, 0.9, ao) * sm(0.55, 0.92, cav)
    k = sm(0.22, 0.50, convex) * 0.34
    lit = np.clip(c * 1.22 + 10.0, 0, 255)
    c = np.where(painted[..., None], C.mixc(c, lit, k), c)
    c = np.where((metal | rubber)[..., None], C.mixc(c, (124, 120, 112), np.clip(convex, 0, 1) * 0.22), c)
    dust = (140, 128, 104) if not sable else (176, 160, 126)
    calme = (~glass) & (~hole) & (~soft) & (~rubber)
    if not B_:
        # A : à peine de poussière (film mat de la peinture CARC), ni boue, ni rouille, ni éclat
        c = C.mixc(c, dust, 0.04 * painted)
        c = np.where(up[..., None], C.mixc(c, dust, 0.06 * calme), c)
        return c
    # B : crasse dans les creux (occlusion et creux fins), brun-gris sombre
    grime = (62, 55, 44) if not sable else (92, 80, 62)
    kg = np.clip(creux * 0.50 + (1.0 - sm(0.40, 0.80, ao)) * 0.30, 0, 0.55) * (~glass) * (~hole)
    c = C.mixc(c, grime, kg)
    # B : arêtes un peu usées (peinture passée, éclats d'apprêt rares)
    use = sm(0.30, 0.70, convex) * (0.5 + 0.5 * sm(0.40, 0.70, chn)) * painted * (~soft)
    c = C.mixc(c, (128, 124, 106) if not sable else (190, 176, 140), use * 0.40)
    chip = (chn > 0.84) & (convex > 0.30) & painted & ~soft
    c = np.where(chip[..., None], C.mixc(c, (74, 70, 60), np.full(cid.shape, 0.5, np.float32)), c)
    # B : poussière en dégradé vers le bas (côtés), voile mat partout, dessus poussiéreux
    kd = sm(1.9, 0.15, h) * (0.40 + 0.16 * blot) * vertical * calme
    kd = kd * np.where(glass, 0.4, 1.0)
    c = C.mixc(c, dust, kd)
    c = C.mixc(c, dust, 0.06 * painted)
    c = np.where(up[..., None], C.mixc(c, dust, (0.18 + 0.10 * sb) * calme), c)
    # un peu de rouille sur l'acier nu, en bas (le jeu ajoute la sienne par la couche d'uv 1)
    lowk = 1.0 - sm(0.3, 1.4, h)
    rk = np.clip((rn - 0.66) * 2.5, 0, 0.5) * 0.10 * (0.3 + lowk) * calme * np.where(metal, 1.0, 0.4)
    c = C.mixc(c, (106, 72, 50), np.clip(rk, 0, 0.3))
    if not Cf:
        return c
    # C : boue autour des roues et, sur la remorque, sur tout le bas ; projections (bruit « sp »)
    mud = (90, 76, 56) if not sable else (136, 114, 82)
    x, y, z = decode_pos(P)
    arche = np.zeros_like(h)
    for (wy, wz) in roues:
        d = np.hypot(y - wy, z - wz)
        arche = np.maximum(arche, sm(rayon + 0.65, rayon + 0.10, d))
    bas = sm(0.95, 0.30, h) * (0.75 if remorque else 0.35)
    km = np.clip(arche * (0.55 + 0.45 * sp) * 0.85 + bas * (0.45 + 0.55 * sp), 0, 0.85)
    km = km * calme * np.where(up, 0.7, 1.0)
    c = C.mixc(c, mud, km)
    # C : sable sur les dessus, par plaques (taches de la passe geo), plus dans les creux du dessus : la livrée reste
    # lisible entre les plaques
    sand = (176, 158, 120) if not sable else (194, 178, 140)
    ks = (0.08 + 0.46 * sm(0.35, 0.75, blot) + 0.20 * creux) * calme
    c = np.where(up[..., None], C.mixc(c, sand, np.clip(ks, 0, 0.62)), c)
    # C : coulures sur les côtés : traits verticaux de 3 à 4 cm, de longueur variable, sous les arêtes du haut
    col = np.floor((x * 0.71 + y * 0.71) / 0.035)
    r1 = np.sin(col * 12.9898) * 43758.5453; r1 = r1 - np.floor(r1)
    r2 = np.sin(col * 78.233 + 4.1) * 43758.5453; r2 = r2 - np.floor(r2)
    t = (z * 1.1 + r2 * 3.0) % 1.0
    long_ = 0.25 + 0.6 * r1
    coul = (r1 > 0.55) * np.clip(1.0 - t / long_, 0, 1) * (t < long_)
    coul = coul * vertical * calme * painted * sm(0.4, 1.0, h)
    c = C.mixc(c, (78, 66, 50) if not sable else (118, 98, 70), coul * 0.32)
    return c
