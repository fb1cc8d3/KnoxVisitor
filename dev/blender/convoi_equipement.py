"""Équipement du convoi M1070 + M1000 (19/12/2026, point 6 de la demande du joueur : « améliorer le modèle 3D du
convoi avec Blender »), d'après les photos du vrai camion (Wikimedia Commons, domaine public : v061/capot/photos).

Les deux modèles étaient justes en cotes mais lisses vus de la caméra du jeu : grand toit plat, calandre plate dans le
modèle du jeu (ses fentes n'étaient que peintes), tablier nu. Trois versions, chacune ajoute à la précédente ; tout
est dans le modèle du jeu ET dans le modèle détaillé (la cuisson peint le relief fin de l'un sur l'autre) :

  A « L'essentiel »   ce qui change la forme vue par la caméra du jeu. Tracteur : calandre en creux à montants (moins
                      profonde que la portée des rayons de cuisson), trappe de toit, phares de travail aux coins
                      arrière du toit, petits rétroviseurs bombés sous les grands, poignées de montée devant les
                      portes, chapes du pare-chocs, coffre à outils derrière le réservoir. Remorque : poches de
                      ridelles le long du tablier, bavettes derrière la dernière ligne, coffre à chaînes sur le col,
                      prises d'air et d'éclairage au nez du col.
  B « Complet »       A + les petites pièces : grilles d'aération devant les portes, sangles du réservoir, deux
                      antennes, flexibles d'air spiralés derrière la cabine ; remorque : anneaux d'arrimage sur le
                      tablier, flexibles d'air le long du col.
  C « En campagne »   B + le paquetage d'un convoi en route : filet de camouflage roulé sur le toit, bidons sur une
                      tablette derrière la cabine, pelle et hache ; remorque : bâche roulée et bidons sur le col.

convoi.py --equipement=A|B|C ; le joueur a choisi B (page de choix du 19/12/2026) : version par défaut depuis la 0.6.9 ;
--equipement=0.6.8 : le convoi d'avant (plan B).

Règles tenues (voir docs/convoi.md) : rien ne gêne la porte (70° autour de sa charnière) ni les volets du capot ; rien
du bloc des treuils derrière m1070.Z_BLOC ; rien de la remorque sous y 1,42 à moins de 3,15 m du pivot (RULE) ; rien
dans le balayage des rampes ; petites pièces à faible poids d'uv (« uvk ») pour garder la densité de la caisse."""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import convoi_commun as C  # noqa: E402

VERSIONS = {"A": "L'essentiel", "B": "Complet", "C": "En campagne"}
EQUIPEMENT = None
PROF_CALANDRE = 0.03        # creux de la calandre du modèle du jeu (portée des rayons de cuisson : 0,035)
BILAN = {}                  # triangles du modèle du jeu, par véhicule et par morceau (rempli à la construction)


def configure(v):
    global EQUIPEMENT
    if v is not None and v not in VERSIONS:
        raise SystemExit("équipement inconnu : %s (%s)" % (v, ", ".join(VERSIONS)))
    EQUIPEMENT = v


def vider(g, prefixe):
    """Au début d'une caisse du jeu : efface son bilan (prefixe « t. » : tracteur, « r. » : remorque)."""
    if not g.hi:
        for k in [k for k in BILAN if k.startswith(prefixe)]:
            BILAN.pop(k)


def niveau():
    return "ABC".index(EQUIPEMENT) + 1 if EQUIPEMENT else 0


def _n(g, hi, lo):
    return hi if g.hi else lo


def _uvk(g, n0, k):
    for P in g.parts[n0:]:
        P.setdefault("uvk", k)


def _compte(g, cle, t0):
    if not g.hi:
        BILAN[cle] = BILAN.get(cle, 0) + g.tris() - t0


def tube(g, pts, r, mat, n=4):
    """Tuyau le long de pts : un cylindre par tronçon, bouché aux deux bouts seulement."""
    for i in range(len(pts) - 1):
        g.cyl(pts[i], pts[i + 1], r, mat, n=n, caps=(i == 0, i == len(pts) - 2), bevel=0.0)


def helice(c, rx, rz, y0, y1, tours, pas_tour):
    """Points d'une spirale d'axe vertical (flexible d'air enroulé) : centre c (x, z), rayons rx, rz, de y0 à y1."""
    n = max(2, int(tours * pas_tour))
    return [(c[0] + rx * math.cos(2 * math.pi * k / pas_tour), y0 + (y1 - y0) * k / n,
             c[1] + rz * math.sin(2 * math.pi * k / pas_tour)) for k in range(n + 1)]


def bidon(g, c, ax="z", mat="od"):
    """Bidon de 20 l debout (0,34 x 0,47 x 0,16) ; c : milieu du pied ; ax : sens de sa petite épaisseur."""
    x, y, z = c
    hx, hz = (0.17, 0.08) if ax == "z" else (0.08, 0.17)
    g.box((x, y + 0.235, z), (hx, 0.235, hz), mat, skip=("-y",), bevel=0.012)
    g.box((x, y + 0.49, z), (hx * 0.55, 0.02, hz * 0.45), mat, skip=("-y",), bevel=0.004)       # poignées
    if not g.hi:
        return
    for s in (1, -1):                                                             # croix embouties
        for a0, a1, b0, b1 in ((-0.12, 0.06, 0.12, 0.40), (0.12, 0.06, -0.12, 0.40)):
            if ax == "z":
                pa, pb = (x + a0, y + a1, z + s * (hz + 0.002)), (x + b0, y + b1, z + s * (hz + 0.002))
            else:
                pa, pb = (x + s * (hx + 0.002), y + a1, z + a0), (x + s * (hx + 0.002), y + b1, z + b0)
            g.cyl(pa, pb, 0.008, mat, n=6, bevel=0.0)
    bx, bz = (x + 0.11, z) if ax == "z" else (x, z + 0.11)
    g.cyl((bx, y + 0.47, bz), (bx, y + 0.51, bz), 0.025, "od2", n=12, caps=(False, True))        # bouchon


def rouleau(g, a, b, r, mat="od_peint", sangles=2):
    """Rouleau (filet, bâche) d'axe a -> b, avec ses sangles noires (détaillé : cuites)."""
    g.cyl(a, b, r, mat, n=_n(g, 20, 10), bevel=0.03)
    if g.hi:
        for k in range(sangles):
            t = (k + 1) / (sangles + 1)
            m = C.add(a, C.mul(C.sub(b, a), t))
            ax = C.norm(C.sub(b, a))
            g.cyl(C.sub(m, C.mul(ax, 0.02)), C.add(m, C.mul(ax, 0.02)), r + 0.008, "noir", n=20,
                  caps=(False, False), bevel=0.0)
        # plis du tissu : quatre bourrelets en long
        for k in range(4):
            t = 2 * math.pi * (k + 0.3) / 4
            ax = C.norm(C.sub(b, a))
            tmp = (0, 1, 0) if abs(ax[1]) < 0.9 else (1, 0, 0)
            u = C.norm(C.cross(ax, tmp))
            v = C.cross(ax, u)
            d = C.add(C.mul(u, (r - 0.01) * math.cos(t)), C.mul(v, (r - 0.01) * math.sin(t)))
            g.cyl(C.add(C.add(a, d), C.mul(ax, 0.04)), C.sub(C.add(b, d), C.mul(ax, 0.04)), 0.02, mat, n=6,
                  bevel=0.0)


# ------------------------------------------------------------------ tracteur (m1070.py)
def calandre_jeu(g, front):
    """Modèle du jeu (A et plus) : la calandre en vrai creux de PROF_CALANDRE, six montants et quatorze lames en relief,
    le rebord du dessus, au lieu de la face plate (fentes peintes) de la 0.6.8. Le modèle détaillé garde sa calandre
    (creux de 0,05, 13 lames) ; les lames du jeu sont à sa place : la cuisson les peint."""
    import m1070 as T
    import convoi_tracteur_variantes as VA
    t0 = g.tris()
    gx, gy0, gy1 = T.GRILLE
    d = PROF_CALANDRE
    P = VA.recess(g, front, (-gx, gx, gy0, gy1), T.Z_GRILLE, d, "camo", "noir")
    # parois et fond du creux (les 5 dernières faces) : presque cachés derrière les lames, peu de texels ; le cadre
    # (face avant du nez) garde les siens
    Q = g.part(0.0)
    Q["faces"], P["faces"] = P["faces"][-5:], P["faces"][:-5]
    Q["uvk"] = 40
    n0 = len(g.parts)
    cols, post = 5, 0.045
    cw = (2 * gx - (cols + 1) * post) / cols
    zf = T.Z_GRILLE - 0.004
    for k in range(cols + 1):
        x = -gx + post / 2 + k * (cw + post)
        g.box((x, (gy0 + gy1) / 2, (zf + T.Z_GRILLE - d) / 2), (post / 2, (gy1 - gy0) / 2, (zf - T.Z_GRILLE + d) / 2),
              "camo", skip=("-z", "+y", "-y"))
    # 14 lames horizontales en relief (comme celles du détaillé, et la calandre du vrai camion) : sans elles, le fond
    # du creux sortait tout noir à la cuisson (19/12/2026, rendu de la version C : des barreaux, pas une calandre)
    rows = 13
    pitch = (gy1 - gy0) / rows
    for k in range(rows + 1):
        y = min(max(gy0 + k * pitch, gy0 + pitch * 0.24), gy1 - pitch * 0.24)
        g.box((0, y, (zf + T.Z_GRILLE - d) / 2), (gx, pitch * 0.24, (zf - T.Z_GRILLE + d) / 2), "camo",
              skip=("-z", "+x", "-x"))
    _uvk(g, n0, 50)             # lames et montants : le relief fait la forme, la peinture compte moins
    g.box((0, gy1 + 0.035, T.Z_GRILLE + 0.006), (gx + 0.03, 0.012, 0.006), "camo", skip=("-z",))
    _compte(g, "t.calandre", t0)


def toit(g):
    """Trappe d'observation (côté droit) ; phares de travail aux deux coins arrière, tournés vers l'arrière."""
    import m1070 as T
    yR = T.Y_ROOF
    n0, t0 = len(g.parts), g.tris()
    g.box((-0.50, yR + 0.03, 1.55), (0.30, 0.03, 0.30), "camo", skip=("-y",), bevel=0.012)
    if g.hi:
        g.box((-0.50, yR + 0.072, 1.55), (0.26, 0.012, 0.26), "camo", bevel=0.008)                 # couvercle
        g.cyl((-0.78, yR + 0.075, 1.36), (-0.78, yR + 0.075, 1.74), 0.016, "acier2", n=8)          # charnière
        g.box((-0.26, yR + 0.09, 1.55), (0.012, 0.012, 0.08), "acier2", bevel=0.004)               # poignée
    for sg in (1, -1):
        c = (sg * 0.92, yR + 0.065, T.Z_CAB0 + 0.10)
        g.box(c, (0.09, 0.065, 0.05), "od2", skip=("-y",), mats={"-z": "phare"} if not g.hi else None,
              bevel=0.01)
        if g.hi:
            g.cyl((c[0], c[1], c[2] - 0.05), (c[0], c[1], c[2] - 0.058), 0.05, "phare", n=16, caps=(False, True))
            g.box((c[0], c[1] + 0.07, c[2] - 0.02), (0.095, 0.006, 0.05), "od2", bevel=0.003)       # visière
    _uvk(g, n0, 60)
    _compte(g, "t.toit", t0)


def retros(g):
    """Petits rétroviseurs bombés sous les grands (photo p10c), tenus par une patte."""
    n0, t0 = len(g.parts), g.tris()
    for sg in (1, -1):
        g.box((sg * 1.56, 2.53, 2.66), (0.028, 0.08, 0.075), "od2", bevel=0.008)
        g.box((sg * 1.56, 2.62, 2.66), (0.012, 0.012, 0.012), "acier2", skip=("+y", "-y"))
        if g.hi:
            g.cyl((sg * 1.56, 2.53, 2.583), (sg * 1.56, 2.53, 2.578), 0.062, "vitre", n=16, caps=(False, True))
    _uvk(g, n0, 50)
    _compte(g, "t.retros", t0)


def poignees(g):
    """Poignées de montée verticales devant les portes (photo p10c), sur le flanc du coin du pare-brise."""
    import m1070 as T
    n0, t0 = len(g.parts), g.tris()
    for sg in (1, -1):
        x, z = sg * (T.CAB_X + 0.04), 2.84
        g.cyl((x, 1.74, z), (x, 2.40, z), 0.016, "acier2", n=_n(g, 8, 4))
        for y in (1.78, 2.36):
            g.box((sg * (T.CAB_X + 0.02), y, z), (0.02, 0.012, 0.012), "acier2", skip=("+x", "-x"))
    _uvk(g, n0, 40)
    _compte(g, "t.poignees", t0)


def chapes(g):
    """Les chapes du pare-chocs dans le modèle du jeu (le détaillé les a depuis la 0.6.0, avec leurs manilles)."""
    import m1070 as T
    if g.hi:
        return
    t0 = g.tris()
    for sx in (0.70, -0.70):
        g.box((sx, 0.86, T.Z_FRONT + 0.02), (0.08, 0.07, 0.025), "od2", skip=("-z",))
    _compte(g, "t.chapes", t0)


def coffre_outils(g):
    """Coffre à outils à gauche, derrière le réservoir (z -0,05 à 0,55 : devant la 1re roue arrière, sous le
    plateau)."""
    n0, t0 = len(g.parts), g.tris()
    c, h = (0.95, 0.95, 0.25), (0.28, 0.20, 0.30)
    g.box(c, h, "od", skip=("-y", "-x"), bevel=0.015)
    if g.hi:
        x = c[0] + h[0] + 0.003
        g.box((x, c[1] + 0.12, c[2]), (0.003, 0.006, h[2] - 0.02), "noir", bevel=0.0)              # joint du couvercle
        for dz in (-0.16, 0.16):
            g.box((x + 0.008, c[1] + 0.06, c[2] + dz), (0.008, 0.03, 0.022), "acier2", bevel=0.003)  # loquets
    _uvk(g, n0, 70)
    _compte(g, "t.coffre", t0)


def aerations(g):
    """B : grilles d'aération sur le flanc, devant la porte (photo p10c) : cadre en relief ; lames cuites."""
    import m1070 as T
    n0, t0 = len(g.parts), g.tris()
    for sg in (1, -1):
        x = sg * (T.CAB_X + 0.006)
        g.box((x, 1.90, 2.75), (0.006, 0.20, 0.045), "od2", skip=("-x",) if sg > 0 else ("+x",), bevel=0.003)
        if g.hi:
            for k in range(8):
                y = 1.73 + k * 0.047
                g.box((sg * (T.CAB_X + 0.014), y, 2.75), (0.006, 0.012, 0.036), "noir", bevel=0.002)
    _uvk(g, n0, 40)
    _compte(g, "t.aerations", t0)


def sangles_reservoir(g):
    """B : les deux sangles du réservoir dans le modèle du jeu (le détaillé les a déjà)."""
    if g.hi:
        return
    t0 = g.tris()
    x, y, r, z0, z1 = 0.92, 0.90, 0.37, 0.64, 2.12
    for z in (z0 + 0.25, z1 - 0.25):
        g.cyl((x, y, z - 0.025), (x, y, z + 0.025), r + 0.008, "acier2", n=10, caps=(False, False))
    _compte(g, "t.sangles", t0)


def antennes(g):
    """B : deux antennes fouet sur les coins arrière du toit, devant les phares de travail."""
    import m1070 as T
    yR = T.Y_ROOF
    n0, t0 = len(g.parts), g.tris()
    for sg in (1, -1):
        x, z = sg * 1.06, T.Z_CAB0 + 0.30
        g.cyl((x, yR, z), (x, yR + 0.10, z), 0.035, "od2", n=_n(g, 10, 6), caps=(False, True))
        g.cyl((x, yR + 0.10, z), (x, yR + 1.30, z - 0.05), _n(g, 0.010, 0.014), "noir", n=_n(g, 6, 4),
              caps=(False, True))
    _uvk(g, n0, 25)
    _compte(g, "t.antennes", t0)


def flexibles(g):
    """B : flexibles d'air (rouge) et d'éclairage (noir) enroulés, pendus à l'arrière de la cabine, entre elle et le
    bloc des treuils (z 0,41 à 0,52, au-dessus du bâti) : rangés comme quand la remorque est dételée."""
    import m1070 as T
    n0, t0 = len(g.parts), g.tris()
    zc = (T.Z_CAB0 + 0.38) / 2
    for xc, mat in ((-0.30, "rouge"), (-0.53, "noir")):
        pts = helice((xc, zc), 0.085, 0.05, 2.28, 1.86, 2.0 if not g.hi else 3.0, 8 if not g.hi else 14)
        tube(g, [(xc, 2.40, zc + 0.04)] + pts, 0.017, mat, n=_n(g, 8, 4))
        g.box((xc, 2.40, T.Z_CAB0 - 0.015), (0.05, 0.02, 0.015), "od2", skip=("+z",))             # crochet
    _uvk(g, n0, 40)
    _compte(g, "t.flexibles", t0)


def paquetage_tracteur(g):
    """C : filet de camouflage roulé sur le toit (devant la trappe), deux bidons sur une tablette contre l'arrière de
    la cabine (côté gauche, à côté du filtre à air), pelle et hache au-dessus, sur le dos de la cabine."""
    import m1070 as T
    yR = T.Y_ROOF
    n0, t0 = len(g.parts), g.tris()
    rouleau(g, (-0.95, yR + 0.16, 1.00), (0.70, yR + 0.16, 1.00), 0.16)
    zc = (T.Z_CAB0 + 0.38) / 2
    g.box((0.46, 1.735, zc), (0.38, 0.012, 0.085), "od2", skip=("+z",))                          # tablette
    for x in (0.27, 0.65):
        bidon(g, (x, 1.747, zc), ax="z")
    zw = T.Z_CAB0 - 0.012                         # couchées sur le dos de la cabine, au-dessus des bidons (2,26)
    g.box((0.36, 2.85, zw), (0.40, 0.016, 0.010), "bois", bevel=0.004)                            # manche de pelle
    g.box((0.88, 2.85, zw), (0.12, 0.10, 0.008), "acier2", bevel=0.004)                           # pelle
    g.box((0.42, 2.50, zw), (0.32, 0.016, 0.010), "bois", bevel=0.004)                            # manche de hache
    g.box((0.12, 2.50, zw), (0.05, 0.09, 0.008), "acier2", bevel=0.004)                           # fer de hache
    _uvk(g, n0, 55)
    _compte(g, "t.paquetage", t0)


def tracteur(g):
    """Ajoute l'équipement de la version choisie à la caisse du M1070 (m1070.build_body)."""
    if not EQUIPEMENT:
        return
    n = niveau()
    toit(g)
    retros(g)
    poignees(g)
    chapes(g)
    coffre_outils(g)
    if n >= 2:
        aerations(g)
        sangles_reservoir(g)
        antennes(g)
        flexibles(g)
    if n >= 3:
        paquetage_tracteur(g)


# ------------------------------------------------------------------ remorque (m1000.py)
def poches(g):
    """A : poches de ridelles le long du tablier dans le modèle du jeu, aux places du détaillé (m1000.deck)."""
    import m1000 as R
    if g.hi:
        return
    t0 = g.tris()
    n = 11
    for k in range(n):
        z = R.Z_DECK0 - 0.45 - k * (R.Z_DECK0 - R.Z_REAR - 0.9) / (n - 1)
        for s in (1, -1):
            g.box((s * (R.HALF + 0.015), R.DECK_Y - 0.10, z), (0.015, 0.07, 0.06), "od2",
                  skip=("-x",) if s > 0 else ("+x",))["uvk"] = 30
    _compte(g, "r.poches", t0)


def bavettes(g):
    """A : bavettes derrière la dernière ligne d'essieux, tenues par une barre sous le tablier."""
    import m1000 as R
    n0, t0 = len(g.parts), g.tris()
    z = R.Z_AXLES[-1] - R.R - 0.10
    for s in (1, -1):
        g.box((s * R.X_OUT, 0.54, z), (0.22, 0.26, 0.008), "noir")
        g.box((s * R.X_OUT, R.DECK_B - 0.02, z + 0.02), (0.22, 0.02, 0.02), "od2", skip=("+y",))
    _uvk(g, n0, 25)
    _compte(g, "r.bavettes", t0)


def coffre_col(g):
    """A : coffre à chaînes sur le dessus du col, derrière le pivot (repère m1000.col_T : penché comme le bras)."""
    import m1000 as R
    T = R.col_T()
    n0, t0 = len(g.parts), g.tris()
    g.box((0, 0.20, -0.95), (0.45, 0.20, 0.30), "od", skip=("-y",), M=T, bevel=0.015)
    if g.hi:
        g.box((0, 0.403, -0.95), (0.46, 0.006, 0.31), "od", M=T, bevel=0.004)                       # couvercle
        for x in (-0.25, 0.25):
            g.box((x, 0.30, -0.95 + 0.305), (0.03, 0.035, 0.008), "acier2", M=T, bevel=0.003)       # loquets
    _uvk(g, n0, 45)
    _compte(g, "r.coffre", t0)


def prises(g):
    """A : prises au nez du col : deux têtes d'accouplement (air) et la prise d'éclairage ronde."""
    import m1000 as R
    n0, t0 = len(g.parts), g.tris()
    zf = R.Z_FRONT
    for x, mat in ((0.24, "rouge"), (0.10, "noir")):
        g.box((x, 1.76, zf + 0.025), (0.045, 0.035, 0.025), mat, skip=("-z",), bevel=0.006)
    g.cyl((-0.20, 1.76, zf), (-0.20, 1.76, zf + 0.05), 0.045, "noir", n=_n(g, 16, 6), caps=(False, True))
    _uvk(g, n0, 30)
    _compte(g, "r.prises", t0)


def anneaux(g):
    """B : anneaux d'arrimage sur le tablier dans le modèle du jeu (le détaillé les a : barres rondes)."""
    import m1000 as R
    if g.hi:
        return
    t0 = g.tris()
    n = 11
    for k in range(n):
        z = R.Z_DECK0 - 0.45 - k * (R.Z_DECK0 - R.Z_REAR - 0.9) / (n - 1)
        for s in (1, -1):
            g.box((s * (R.HALF - 0.04), R.DECK_Y + 0.011, z), (0.018, 0.011, 0.12), "acier2",
                  skip=("-y",))["uvk"] = 25
    _compte(g, "r.anneaux", t0)


def flexibles_col(g):
    """B : flexibles d'air et câble d'éclairage le long du flanc gauche du bras du col, du nez à la charnière, en bas
    du flanc (le pochoir U.S. ARMY est en haut) ; au-dessus de y 1,42 (m1000.RULE_Y)."""
    import m1000 as R
    n0, t0 = len(g.parts), g.tris()
    x = R.NECK_XA + 0.02
    for dy, mat in ((0.11, "rouge"), (0.06, "noir")):
        pts = [(x, R.arm_bottom(z) + dy, z) for z in (R.Z_FRONT - 0.10, R.Z_FLAT, R.Z_HINGE + 0.15)]
        tube(g, pts, 0.016, mat, n=_n(g, 8, 4))
    for z in (6.9, R.Z_FLAT - 1.2):                                                                  # colliers
        g.box((x - 0.005, R.arm_bottom(z) + 0.085, z), (0.008, 0.05, 0.015), "od2", skip=("-x",))
    _uvk(g, n0, 30)
    _compte(g, "r.flexibles", t0)


def paquetage_remorque(g):
    """C : bâche roulée et trois bidons sur le col, derrière le coffre à chaînes (avant le garde-corps)."""
    import m1000 as R
    T = R.col_T()
    n0, t0 = len(g.parts), g.tris()
    rouleau(g, T((-0.50, 0.17, -1.55)), T((0.50, 0.17, -1.55)), 0.17)
    for x in (-0.36, 0.0, 0.36):
        q = T((x, 0.0, -2.05))
        bidon(g, q, ax="z")
    _uvk(g, n0, 50)
    _compte(g, "r.paquetage", t0)


def remorque(g):
    """Ajoute l'équipement de la version choisie à la caisse de la M1000 (m1000.build_body)."""
    if not EQUIPEMENT:
        return
    n = niveau()
    poches(g)
    bavettes(g)
    coffre_col(g)
    prises(g)
    if n >= 2:
        anneaux(g)
        flexibles_col(g)
    if n >= 3:
        paquetage_remorque(g)
