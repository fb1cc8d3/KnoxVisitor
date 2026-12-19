"""Chargement de la semi-remorque M1000 (14/12/2026) : il remplace la cage aux trois chapeaux et la roue de secours du
col, que le joueur trouvait inutiles (« on pourrait mettre genre un générateur ou même des vraies caisses qui sont
disponibles dans le jeu »).

Les objets du jeu dont il s'agit sont des tuiles 2D (sprites), pas des modèles 3D : on modèle ici nos propres formes
simples, à la taille et aux couleurs des objets du jeu (relevées par le designer sur les tuiles, faces de côté), pour
que le joueur les reconnaisse. Rien n'est copié du jeu.

  objet du jeu                  tuiles du jeu                          ici                         matière (CATS)
  Military Crate vert           location_military_generic_01_0 à _5    cube de 0,86                caisse_v
  Military Crate gris-olive     location_military_generic_01_8 à _13   cube de 0,86                caisse_g
  Crate en bois                 carpentry_01_16, _19                   cube de 0,84, coins acier   bois_c
  Generator (rouge)             appliances_misc_01_0 à _3              0,66 x 0,56 x 0,40, cadre   gen_r, noir, acier2
  fût vert clair                location_military_generic_01_6, _7     Ø 0,62 x 0,90               fut
  palette                       location_military_knox_01_0            1,00 x 0,14 x 1,20          bois
Le chargement garde ses couleurs dans les trois livrées (convoi_livrees ne recolore pas ces matières), sans rouille ni
éclats (convoi_commun.CARGO_IDS) ; ses îles d'uv prennent environ 40 % de la densité de la moitié B (convoi.py,
UV_CHARGEMENT) : des faces simples aux couleurs unies.

Chaque fonction pose un objet par son point d'appui au sol p = (x, y, z) (le milieu de son dessous) dans le repère de
la remorque ; T (facultatif) est appliqué ensuite à tous les points (le chargement C posé sur la pente du col :
m1000.col_T). Le mécanicien peut en faire des pièces à part s'il le faut. Modèle du jeu (g.hi faux) : des volumes
simples ; le détail (coins, couvercle, nervure, poignées, cadre, moteur) est cuit dans la texture.

Arrangements (convoi.py --chargement=A|B|C ; défaut A en attendant le choix du joueur) : voir ARRANGEMENTS. Zone du
tablier : z -3,90 à -7,80, x -1,45 à 1,45 (derrière la moitié B et ses cales ; les rampes commencent à -7,93) ;
rangées sur les anneaux d'arrimage z -4,71 et -5,69, l'arrière du tablier reste libre ; deux chaînes en travers
par-dessus, comme celles de la moitié B. Tout reste sous le haut de la moitié B (3,12) : la silhouette ne change pas.
"""
import convoi_commun as C

ARRANGEMENTS = {
    "A": "Caisses de l'armée",          # 9 caisses militaires en gradin, deux teintes du jeu en damier
    "B": "Générateurs et fûts",         # palette, 2 générateurs rouges au milieu, 4 fûts vert clair sur les côtés
    "C": "Le générateur prend la place de la roue",   # 1 générateur sur le col, 4 caisses en bois, 4 militaires
}
MATIERES = ("caisse_v", "caisse_g", "gen_r", "bois_c", "fut")    # matières propres au chargement (poids des îles)
RINGS = (-4.71, -5.69)                  # anneaux d'arrimage du tablier (m1000.deck) : les deux rangées
X3 = (-0.92, 0.0, 0.92)                 # trois caisses côte à côte (0,06 entre elles)
H_MIL, H_BOIS = 0.86, 0.84              # côtés des caisses du jeu
# 19/12/2026 (demande du joueur : les caisses de la remorque comme celles du jeu) : la caisse militaire refaite d'après
# les tuiles location_military_generic_01_0 (verte) et _8 (gris-olive) : couvercle débordant à panneau en relief,
# quatre coins renforcés, socle, nervures (trois en long sur deux faces, deux en hauteur sur les deux autres), deux
# loquets noirs par face sous le couvercle, attaches noires aux coins. None : la caisse de la 0.6.6 (caisse_militaire).
#   A « En relief, vertes »                 couvercle, coins et socle dans le modèle du jeu ; toutes vertes (_0) ;
#   B « En relief, vertes et grises »       la même, en damier des deux teintes du jeu (comme en 0.6.6) ;
#   C « Peintes, vertes et grises »         cube simple, tout le détail cuit dans une texture plus fine.
# convoi.py --caisses=A|B|C ; UV_CAISSES : poids des îles du chargement (convoi.UV_CHARGEMENT, 0,36 en 0.6.6). Mesuré
# le 19/12/2026 (infos.json, texture de 1 024) : à 0,6, A et B font passer le reste de la remorque de 48,5 à 41 px par
# case ; A et B restent donc à 0,36 (le relief est dans la forme) ; C à 1,0 (le détail n'est que peint) : 42,7.
# Le joueur a choisi B le 19/12/2026 : convoi.py la pose par défaut (--caisses=0.6.6 : celles d'avant).
CAISSES = None
VERSIONS_CAISSES = {"A": "En relief, vertes", "B": "En relief, vertes et grises", "C": "Peintes, vertes et grises"}
UV_CAISSES = {"A": 0.36, "B": 0.36, "C": 1.0}


def _id(p):
    return p


def caisse_militaire(g, p, teinte="caisse_v", T=None):
    """Military Crate du jeu : cube de 0,86 ; coins renforcés, bord du couvercle, nervure, poignées noires."""
    T = T or _id
    if CAISSES:
        return caisse_jeu(g, p, teinte, T, relief=CAISSES != "C")
    x, y, z = p
    h = H_MIL / 2
    g.box((x, y + h, z), (h, h, h), teinte, skip=("-y",), M=T, bevel=0.02)
    if not g.hi:
        return
    for sx in (1, -1):                                                         # coins renforcés
        for sz in (1, -1):
            g.box((x + sx * (h - 0.04), y + h, z + sz * (h - 0.04)), (0.052, h + 0.004, 0.052), teinte, M=T,
                  bevel=0.006)
    g.box((x, y + 2 * h - 0.06, z), (h + 0.012, 0.05, h + 0.012), teinte, M=T, bevel=0.006)     # bord du couvercle
    g.box((x, y + 0.30, z), (h + 0.008, 0.025, h + 0.008), teinte, M=T, bevel=0.004)           # nervure
    for sz in (1, -1):                                                         # poignées
        g.box((x, y + 0.55, z + sz * (h + 0.02)), (0.12, 0.02, 0.012), "noir", M=T, bevel=0.004)


def caisse_jeu(g, p, teinte, T, relief=True):
    """19/12/2026 : la caisse militaire d'après les tuiles du jeu (voir CAISSES). Côté 0,86, posée par le milieu de son
    dessous p. relief : couvercle débordant, socle et coins renforcés dans le modèle du jeu (46 triangles) ; sinon un
    cube (10 triangles) et tout le reste cuit. Aucune face de l'un dans le plan d'une face de l'autre : socle 0,425,
    corps 0,415, coins 0,440, couvercle 0,446 (demi-côtés)."""
    x, y, z = p

    def box(c, h, mat, **kw):              # biseau borné à 30 % du plus petit demi-côté (convoi_generateur.bv)
        kw["bevel"] = min(kw.get("bevel", 0.0), 0.3 * min(h))
        return g.box(c, h, mat, **kw)
    if not relief and not g.hi:
        h = H_MIL / 2
        g.box((x, y + h, z), (h, h, h), teinte, skip=("-y",), M=T, bevel=0.02)
        return
    box((x, y + 0.40, z), (0.415, 0.37, 0.415), teinte, skip=("-y", "+y"), M=T, bevel=0.01)          # corps
    box((x, y + 0.025, z), (0.425, 0.025, 0.425), teinte, skip=("-y",), M=T, bevel=0.006)           # socle
    box((x, y + 0.805, z), (0.446, 0.055, 0.446), teinte, skip=("-y",), M=T, bevel=0.014)           # couvercle
    for sx in (1, -1):                                                                                 # coins
        for sz in (1, -1):
            sk = ("-y", "+y", "-x" if sx > 0 else "+x", "-z" if sz > 0 else "+z")
            box((x + sx * 0.395, y + 0.41, z + sz * 0.395), (0.045, 0.34, 0.045), teinte, skip=sk, M=T,
                  bevel=0.008)
    if not g.hi:
        return
    box((x, y + 0.866, z), (0.330, 0.006, 0.330), teinte, M=T, bevel=0.004)                         # panneau
    for k in (0.21, 0.41, 0.61):                                                                       # nervures
        for sx in (1, -1):
            box((x + sx * 0.421, y + k, z), (0.006, 0.052, 0.325), teinte, M=T, bevel=0.005)
    for dx in (-0.115, 0.115):
        for sz in (1, -1):
            box((x + dx, y + 0.41, z + sz * 0.421), (0.040, 0.315, 0.006), teinte, M=T, bevel=0.005)
    for d in (-0.20, 0.20):                                                                            # loquets
        for s in (1, -1):
            box((x + s * 0.452, y + 0.745, z + d), (0.012, 0.042, 0.038), "noir", M=T, bevel=0.004)
            box((x + d, y + 0.745, z + s * 0.452), (0.038, 0.042, 0.012), "noir", M=T, bevel=0.004)
    for sx in (1, -1):                                                                                 # attaches
        for sz in (1, -1):
            for yy in (0.10, 0.68):
                box((x + sx * 0.397, y + yy, z + sz * 0.397), (0.047, 0.018, 0.047), "noir", M=T, bevel=0.004)


def caisse_bois(g, p, T=None):
    """Crate en bois du jeu : cube de 0,84 en planches, coins d'acier."""
    T = T or _id
    x, y, z = p
    h = H_BOIS / 2
    g.box((x, y + h, z), (h, h, h), "bois_c", skip=("-y",), M=T, bevel=0.015)
    if not g.hi:
        return
    for k in (0.28, 0.56):                                                     # joints des planches
        g.box((x, y + k, z), (h + 0.004, 0.008, h + 0.004), "cale", M=T)
    for sx in (1, -1):                                                         # coins
        for sy in (0.06, 2 * h - 0.06):
            for sz in (1, -1):
                g.box((x + sx * (h - 0.05), y + sy, z + sz * (h - 0.05)), (0.065, 0.065, 0.065), "acier", M=T,
                      bevel=0.008)


def generateur(g, p, travers=True, T=None):
    """Generator du jeu (rouge) : 0,66 de long, 0,40 de large, 0,56 de haut ; cadre tubulaire, moteur noir en bas,
    réservoir rouge en haut, bouchon. travers : long côté en x (en travers de la remorque)."""
    T = T or _id
    x, y, z = p
    L, W, H = 0.33, 0.20, 0.56

    def P(a, b, c):
        return (x + (a if travers else c), y + b, z + (c if travers else a))

    def hs(a, b, c):
        return (a, b, c) if travers else (c, b, a)
    if not g.hi:
        # modèle du jeu : un seul volume ; cadre, moteur et réservoir sont cuits dans la texture (rayons de 0,14 :
        # le réservoir est à 3 à 6 cm sous les faces, le moteur à 13 cm au plus)
        g.box(P(0, H / 2, 0), hs(L, H / 2, W), "gen_r", skip=("-y",), M=T)
        return
    for a in (-L, L):                                                          # cadre tubulaire
        for c in (-W, W):
            g.cyl(T(P(a, 0.0, c)), T(P(a, H, c)), 0.018, "acier2", n=8)
    for b in (0.02, H):
        for a0, c0, a1, c1 in ((-L, -W, L, -W), (-L, W, L, W), (-L, -W, -L, W), (L, -W, L, W)):
            g.cyl(T(P(a0, b, c0)), T(P(a1, b, c1)), 0.018, "acier2", n=8)
    g.box(P(-0.04, 0.20, 0), hs(0.24, 0.17, 0.15), "noir", M=T, bevel=0.01)                   # moteur
    g.box(P(0.03, 0.42, 0), hs(0.27, 0.11, 0.17), "gen_r", M=T, bevel=0.03)                   # réservoir
    g.cyl(T(P(0.10, 0.53, -0.06)), T(P(0.10, 0.575, -0.06)), 0.04, "noir", n=10)               # bouchon


def fut(g, p, T=None):
    """Fût du jeu, vert clair : Ø 0,62 x 0,90, deux cerclages, bonde."""
    T = T or _id
    x, y, z = p
    n = 16 if g.hi else 8
    g.cyl(T((x, y, z)), T((x, y + 0.90, z)), 0.31, "fut", n=n, caps=(False, True))
    if g.hi:
        for k in (0.30, 0.60):
            g.cyl(T((x, y + k - 0.015, z)), T((x, y + k + 0.015, z)), 0.318, "fut", n=n, caps=(False, False))
        g.cyl(T((x + 0.12, y + 0.90, z + 0.05)), T((x + 0.12, y + 0.92, z + 0.05)), 0.035, "noir", n=8)


def palette(g, p, wx=1.00, wz=1.20, T=None):
    """Palette de bois : plateau et trois semelles le long de z ; rend la hauteur de son dessus."""
    T = T or _id
    x, y, z = p
    if not g.hi:
        g.box((x, y + 0.07, z), (wx / 2, 0.07, wz / 2), "bois", skip=("-y",), M=T)
        return y + 0.14
    g.box((x, y + 0.128, z), (wx / 2, 0.012, wz / 2), "bois", M=T, bevel=0.004)
    for k in (-1, 0, 1):
        g.box((x + k * (wx / 2 - 0.05), y + 0.058, z), (0.05, 0.058, wz / 2), "bois", M=T, bevel=0.004)
    return y + 0.14


def chaine_par_dessus(g, objets, z, half, deck_y):
    """Chaîne en travers, d'un bord du tablier à l'autre, tendue par-dessus le chargement (enveloppe convexe de sa coupe
    en z, comme les chaînes de la moitié B : convoi_remorque.chain_path) ; tendeurs aux bords. objets : le chargement
    en modèle léger (la même chaîne pour le modèle du jeu et le détaillé)."""
    import convoi_remorque as RE
    tris = []
    for P in objets.parts:
        for f, _, _ in P["faces"]:
            for k in range(1, len(f) - 1):
                tris.append(((f[0], f[k], f[k + 1]), ((0, 0),) * 3))
    ya = deck_y + 0.04
    path = RE.chain_path(tris, z, a=(half - 0.06, ya), b=(-half + 0.06, ya), maxpts=40 if g.hi else 10)
    g.ribbon(path, 0.022, (0, 0, 1), "chaine", (0, 2.0, z))
    for s in (1, -1):
        g.box((s * (half - 0.05), ya + 0.06, z), (0.035, 0.08, 0.035), "acier2", skip=("-y",))


def _poser(g, which, y0):
    """Les objets d'un arrangement sur le tablier (y0 : dessus du tablier) ; rend les z des chaînes."""
    if which == "A":
        # 9 caisses militaires : rang avant (anneau -4,71) sur deux hauteurs, rang arrière d'une seule : un gradin,
        # lisible de dessus ; damier des deux teintes du jeu (une caisse toute verte se fond dans la livrée verte)
        bas = ("caisse_v", "caisse_g", "caisse_v")
        haut = ("caisse_g", "caisse_v", "caisse_g")
        if CAISSES == "A":
            bas = haut = ("caisse_v",) * 3
        for i, x in enumerate(X3):
            caisse_militaire(g, (x, y0, RINGS[0]), bas[i])
            caisse_militaire(g, (x, y0 + H_MIL, RINGS[0]), haut[i])
            caisse_militaire(g, (x, y0, RINGS[1]), haut[i])
        return RINGS
    if which == "B":
        # palette au milieu (z -4,60 à -5,80) et deux générateurs dessus, long côté en travers ; quatre fûts aux bords,
        # sur les anneaux (0,36 entre deux fûts) ; vert clair : le vert foncé du jeu se fond dans le dessus du tablier
        yp = palette(g, (0.0, y0, -5.20))
        for z in (-4.95, -5.45):
            generateur(g, (0.0, yp, z))
        for x in (-1.10, 1.10):
            for z in RINGS:
                fut(g, (x, y0, z))
        return RINGS
    if which == "C":
        # rang avant : 3 caisses en bois et une par-dessus au milieu ; rang arrière : 3 caisses militaires (gris, vert,
        # gris) et une verte par-dessus à gauche
        for i, x in enumerate(X3):
            caisse_bois(g, (x, y0, RINGS[0]))
            caisse_militaire(g, (x, y0, RINGS[1]), ("caisse_g", "caisse_v", "caisse_g")[i])
        caisse_bois(g, (0.0, y0 + H_BOIS, RINGS[0]))
        caisse_militaire(g, (-0.92, y0 + H_MIL, RINGS[1]), "caisse_v")
        return RINGS
    return ()


def sur_le_col(g, which, T):
    """Arrangement C : un générateur rouge sur le col, à la place exacte de la roue de secours (centré sur le pivot),
    posé sur une plaque d'acier de 0,80 x 0,56 et tenu par deux chaînes ; T : repère du dessus du col (m1000.col_T).
    Il tourne avec le pivot (rayon 0,43) : les treuils du tracteur sont à plus de 1,27 m."""
    if which != "C":
        return
    g.box((0, 0.02, 0), (0.40, 0.02, 0.28), "acier2", M=T, bevel=0.006)
    generateur(g, (0.0, 0.04, 0.0), T=T)
    for dz in (-0.14, 0.14):
        path = [T(q) for q in ((0.37, 0.04, dz), (0.355, 0.625, dz), (-0.355, 0.625, dz), (-0.37, 0.04, dz))]
        g.ribbon(path, 0.02, C.sub(T((0, 0, 1)), T((0, 0, 0))), "chaine", T((0, 0.25, dz)))


def build(g, which, deck_y, half, col=None):
    """Le chargement which (ARRANGEMENTS) dans la caisse de la remorque g : objets, chaînes par-dessus ; C : aussi le
    générateur sur le col (col : m1000.col_T())."""
    if not which:
        return
    lo = C.Geo(False)
    zs = _poser(lo, which, deck_y)
    objets = C.Geo(g.hi)
    _poser(objets, which, deck_y)
    for z in zs:
        chaine_par_dessus(g, lo, z, half, deck_y)
    g.parts += objets.parts
    if col is not None:
        sur_le_col(g, which, col)


def tris(which, hi=False, deck_y=1.10, half=1.525, col=None):
    """Triangles du chargement seul (infos.json)."""
    g = C.Geo(hi)
    build(g, which, deck_y, half, col)
    return g.tris()
