"""Générateur du plateau de la M1000 refait d'après celui du jeu (19/12/2026, demande du joueur : « J'aimerais que le
générateur qui est dans le convoi ressemble au générateur dans le jeu »).

Le générateur du jeu (objet Base.Generator) n'a pas de modèle 3D déclaré : posé, c'est la tuile appliances_misc_01_0
à _3 (rouge). Les fichiers du jeu contiennent pourtant un modèle 3D, media/models_X/WorldItems/Generator.fbx, et sa
texture, cités par aucun script. Essai en jeu du 19/12/2026 (solo, convoi posé, générateur dans le coffre) : un
modèle de pièce de véhicule qui pointe vers ce maillage avec « shader = vehicle » prend la forme du jeu, mais il est
peint avec la texture de la remorque (le jeu donne la texture du véhicule à tous ses modèles à ce shader) ; avec
« vehiclewheel », il lirait ses uv à l'attribut 3 (dev/check_vehicles.py, règle 8) alors que ce FBX n'a qu'une couche.
Le convoi ne peut donc pas s'en servir sans le copier ; on ne copie rien du jeu : ce module le refait, de zéro, avec
les formes qu'on voit sur la tuile et le modèle du jeu :
  - un capot rouge fermé, aux arêtes du dessus arrondies, posé sur un moteur gris ;
  - deux arceaux de tube noir cintré, un à chaque bout, reliés en bas par deux longerons ;
  - des ouïes noires à lamelles à un bout et sur les longs côtés, un panneau de commande sombre (deux prises, un
    cadran, un interrupteur) vers les rampes, une étiquette claire de l'autre côté, un bouchon noir sur le dessus.

Versions (convoi.py --generateur=A|B|C ; m1000.GEN_STYLE) :
  A « Le rouge du jeu »          le générateur seul, à la place de celui de la 0.6.1 ;
  B « Sanglé »                   le même, tenu au plateau par deux sangles orange à cliquet (elles partent avec lui) ;
  C « Celui du coffre »          le même modèle ici (rouge) ; dans le jeu, sa couleur et sa forme suivraient le
                                 générateur posé dans le coffre (rouge, jaune, bleu, ancien) : maquette des quatre
                                 dans rendus_generateurs.py, faite seulement si le joueur choisit C.
Le joueur a choisi A le 19/12/2026 (page de choix) : c'est le générateur de la 0.6.7, posé par défaut par convoi.py.

Repère : celui de m1000.generateur (milieu du pied à GEN, x en travers, y vers le haut, -z vers les rampes). Modèle du
jeu (g.hi faux) : volumes simples, le détail est cuit dans la texture ; détaillé : panneaux, lamelles, prises.
Comme en 0.6.1 : aucune face dans le plan du plateau (dessous non fait), tubes de demi-côtés différents (les longerons
0,019, les arceaux 0,017 : aucune face de l'un dans le plan de l'autre).
"""
import itertools
import math

VERSIONS = {
    "A": "Le rouge du jeu",
    "B": "Sanglé",
    "C": "Celui du coffre",
}
L, W = 0.355, 0.225          # axes des arceaux (x) et des longerons (z)
H = 0.64                     # haut des arceaux (dessus du tube)
R_BEND = 0.075               # rayon des cintrages des arceaux
TA, TL = 0.017, 0.019        # demi-côtés (rayons) des tubes : arceaux, longerons
CAPOT = (0.300, 0.195, 0.135, 0.560, 0.035)   # demi-longueur, demi-largeur, bas, haut, chanfrein du dessus
DIM = (2 * (L + TA), H, 2 * (W + TL))         # x, hauteur, z hors tout (sans sangles)

# matières en plus de m1000.CATS_GEN (teintes fixes, jamais repeintes par la livrée) ; id 29 : sans rouille ni boue
CATS = {
    "gen_sangle": (29, (186, 110, 36), True),     # B : sangles à cliquet, orange
}
EDGE = {"gen_sangle": 0.003}


def bv(b, h):
    """Biseau d'une boîte de demi-côtés h, borné à 30 % du plus petit (voir _tube : faces fermées par le biseau)."""
    return min(b, 0.3 * min(h))


def _box(g, c, h, mat, **kw):
    """g.box au biseau borné (bv)."""
    if kw.get("bevel"):
        kw["bevel"] = bv(kw["bevel"], h)
    return g.box(c, h, mat, **kw)


def _cyl(g, a, b, r, mat, **kw):
    """g.cyl au biseau borné : 30 % du rayon et de la demi-longueur (le biseau par défaut, 0,25 r, fermait les
    cylindres courts : cadran, col du bouchon)."""
    long = math.dist(a, b)
    kw["bevel"] = min(kw.get("bevel", min(0.02, 0.25 * r)), 0.3 * min(r, long / 2))
    return g.cyl(a, b, r, mat, **kw)


def _arc(cy, cz, r, a0, a1, n):
    return [(cz + r * math.cos(a0 + (a1 - a0) * k / n), cy + r * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


def _arceau_zy(n):
    """Ligne médiane d'un arceau dans le plan (z, y) : montant -z, cintrage, traverse du haut, cintrage, montant +z."""
    yt = H - TA
    pts = [(-W, TL)]
    pts += _arc(yt - R_BEND, -W + R_BEND, R_BEND, math.pi, math.pi / 2, n)
    pts += _arc(yt - R_BEND, W - R_BEND, R_BEND, math.pi / 2, 0.0, n)
    pts.append((W, TL))
    return pts


def _tube(g, T, pts, r, mat):
    """Tube le long de pts (points du repère local) : carré (4 côtés) dans le modèle du jeu, rond dans le détaillé."""
    # détaillé : 16 côtés (22,5° entre deux faces) et sans biseau. À 12 côtés (30°), convoi_commun.make_object
    # biseautait chaque arête (au-delà de 25°) de 4 mm sur des faces de 9 mm : les faces se fermaient et celles du
    # biseau prenaient la 1re matière de la remorque (camouflage), cuite à la place du noir (construction du 19/12/2026)
    n = 16 if g.hi else 4
    rr = r if g.hi else r * math.sqrt(2.0)        # carré : r est le demi-côté (coins en diagonale, phase 0,5)
    for a, b in itertools.pairwise(pts):
        _cyl(g, T(a), T(b), rr, mat, n=n, caps=(False, False), phase=0.5, bevel=0.0)


def cadre(g, T):
    """Deux arceaux cintrés (x = ±L) et deux longerons (z = ±W) posés sur le plateau."""
    nb = 4 if g.hi else 1                 # segments par cintrage
    for sx in (1, -1):
        _tube(g, T, [(sx * L, y, z) for z, y in _arceau_zy(nb)], TA, "gen_cadre")
    for sz in (1, -1):
        if g.hi:
            _tube(g, T, [(-L - TA, TL, sz * W), (L + TA, TL, sz * W)], TL, "gen_cadre")
        else:                                     # dessous non fait : rien dans le plan du plateau
            _box(g, T((0.0, TL, sz * W)), (L + TA, TL, TL), "gen_cadre", skip=("-y", "+x", "-x"), bevel=0.0)


def capot(g, T):
    """Capot rouge : prisme en travers, arêtes du dessus chanfreinées (arrondies dans le détaillé)."""
    hx, hz, y0, y1, c = CAPOT
    if g.hi:
        prof = [(-hz, y0), (hz, y0)]
        prof += [(z, y) for z, y in _arc(y1 - c, hz - c, c, 0.0, math.pi / 2, 4)]
        prof += [(z, y) for z, y in _arc(y1 - c, -hz + c, c, math.pi / 2, math.pi, 4)]
    else:
        prof = [(-hz, y0), (hz, y0), (hz, y1 - c), (hz - c, y1), (-hz + c, y1), (-hz, y1 - c)]
    ox, oy, oz = T((0, 0, 0))
    g.prism_x([(oz + z, oy + y) for z, y in prof], ox - hx, ox + hx, "gen_rouge", skip_edges=(0,),
              bevel=0.006 if g.hi else 0.0)


def moteur(g, T):
    """Moteur gris sous le capot, entre les longerons ; lanceur et pot d'échappement."""
    _box(g, T((0.0, 0.070, 0.0)), (0.265, 0.066, 0.165), "gen_moteur", skip=("-y", "+y"), bevel=0.008)
    if not g.hi:
        return
    _box(g, T((-0.180, 0.075, -0.168)), (0.060, 0.045, 0.004), "gen_cadran", bevel=0.003)     # carter du lanceur
    _box(g, T((-0.180, 0.075, -0.176)), (0.030, 0.008, 0.006), "gen_cadre", bevel=0.003)      # poignée en T
    _cyl(g, T((0.235, 0.060, 0.120)), T((0.235, 0.060, 0.200)), 0.018, "gen_pot", n=12)        # sortie du pot


def _ouies(g, T, c, half, face, n=5):
    """Grille noire à lamelles grises sur une face (face : '+x', '-x', '+z', '-z') ; c : centre, half : (largeur,
    hauteur) de la grille dans le plan de la face."""
    ax = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+z": (0, 0, 1), "-z": (0, 0, -1)}[face]
    w, h = half
    if face in ("+x", "-x"):
        _box(g, T((c[0] + ax[0] * 0.002, c[1], c[2])), (0.002, h, w), "gen_cadre", bevel=0.0015)
    else:
        _box(g, T((c[0], c[1], c[2] + ax[2] * 0.002)), (w, h, 0.002), "gen_cadre", bevel=0.0015)
    for k in range(n):
        y = c[1] - h + (k + 0.5) * 2 * h / n
        if face in ("+x", "-x"):
            _box(g, T((c[0] + ax[0] * 0.005, y, c[2])), (0.002, h / n * 0.35, w * 0.92), "gen_moteur", bevel=0.001)
        else:
            _box(g, T((c[0], y, c[2] + ax[2] * 0.005)), (w * 0.92, h / n * 0.35, 0.002), "gen_moteur", bevel=0.001)


def details(g, T):
    """Détaillé seulement (cuit dans la texture) : ouïes, panneau de commande, étiquette, bouchon."""
    hx, hz, _y0, y1, _c = CAPOT
    if g.hi:
        _ouies(g, T, (-hx, 0.300, 0.0), (0.150, 0.120), "-x", n=6)                  # bout gauche
        _ouies(g, T, (-0.190, 0.300, -hz), (0.080, 0.110), "-z")                    # côté des rampes
        _ouies(g, T, (0.190, 0.300, hz), (0.080, 0.110), "+z")                      # côté des caisses
        zf = -hz - 0.004                                                            # panneau de commande
        _box(g, T((0.110, 0.300, zf)), (0.120, 0.100, 0.004), "gen_panneau", bevel=0.003)
        for x in (0.040, 0.120):                                                    # deux prises
            _cyl(g, T((x, 0.255, zf - 0.004)), T((x, 0.255, zf - 0.010)), 0.026, "gen_prise", n=20, bevel=0.002)
            for dx in (-0.008, 0.008):
                _box(g, T((x + dx, 0.259, zf - 0.0105)), (0.0018, 0.007, 0.0008), "trou", bevel=0.0)
        _cyl(g, T((0.185, 0.335, zf - 0.004)), T((0.185, 0.335, zf - 0.009)), 0.030, "gen_cadre", n=20)   # cadran
        _cyl(g, T((0.185, 0.335, zf - 0.009)), T((0.185, 0.335, zf - 0.010)), 0.024, "gen_cadran", n=20)
        _box(g, T((0.190, 0.340, zf - 0.0105)), (0.010, 0.0012, 0.0005), "gen_rouge", bevel=0.0)          # aiguille
        _box(g, T((0.050, 0.345, zf - 0.008)), (0.016, 0.022, 0.006), "gen_cadre", bevel=0.002)           # interrupteur
        _box(g, T((0.040, 0.420, hz + 0.003)), (0.110, 0.034, 0.002), "gen_cadran", bevel=0.0)            # étiquette
        _box(g, T((0.040, 0.446, hz + 0.004)), (0.110, 0.008, 0.002), "gen_cadre", bevel=0.0)             # son bandeau
        _box(g, T((hx + 0.002, 0.420, 0.0)), (0.002, 0.040, 0.090), "gen_cadran", bevel=0.0)              # plaque du bout
    # bouchon du réservoir (aussi dans le modèle du jeu : il dépasse du capot)
    if g.hi:
        _cyl(g, T((-0.150, y1 - 0.004, 0.030)), T((-0.150, y1 + 0.012, 0.030)), 0.050, "gen_cadre", n=24)
        _cyl(g, T((-0.150, y1 + 0.012, 0.030)), T((-0.150, y1 + 0.034, 0.030)), 0.042, "gen_cadre", n=24, bevel=0.006)
    else:
        _cyl(g, T((-0.150, y1 - 0.004, 0.030)), T((-0.150, y1 + 0.034, 0.030)), 0.046, "gen_cadre", n=6,
              caps=(False, True))


def sangles(g, T):
    """B : deux sangles orange à cliquet par-dessus le capot, accrochées au plateau de part et d'autre (en z)."""
    _hx, hz, _y0, y1, c = CAPOT
    for x in (-0.205, 0.205):
        e = 0.006                                  # au-dessus du capot, de ses chanfreins et de l'arceau
        path = [(x, 0.004, -0.345), (x, y1 - c - 0.02, -hz - e), (x, y1 + e, -hz + c - 0.005),
                (x, y1 + e, hz - c + 0.005), (x, y1 - c - 0.02, hz + e), (x, 0.004, 0.345)]
        P = [T(p) for p in path]
        g.ribbon(P, 0.024, (1, 0, 0), "gen_sangle", T((x, 0.25, 0.0)))
        _box(g, T((x, 0.215, -0.282)), (0.034, 0.030, 0.016), "gen_pot", skip=("-y",), bevel=0.004)   # cliquet
        for z in (-0.352, 0.352):                                                                   # crochets
            _box(g, T((x, 0.012, z)), (0.030, 0.012, 0.012), "acier2", skip=("-y",), bevel=0.003)


# Poids des îles d'uv (« uvk » en %, convoi_commun.unwrap) des pièces fines : à 1,25 (UV_GEN, le poids des matières
# du générateur), les tubes du cadre n'avaient que 2 px de large dans la texture de 1 024 ; 5 px avec 3,5.
UVK = {"cadre": 350, "details": 300}


def build(g, T, style):
    """Le générateur de la version style dans g (faces au repère de T) ; rend le bilan des triangles par morceau."""
    bil = {}
    for nom, f in (("cadre", cadre), ("capot", capot), ("moteur", moteur), ("details", details)):
        t, n = g.tris(), len(g.parts)
        f(g, T)
        bil[nom] = g.tris() - t
        if nom in UVK:
            for P in g.parts[n:]:
                P["uvk"] = UVK[nom]
    if style == "B":
        t = g.tris()
        sangles(g, T)
        bil["sangles"] = g.tris() - t
    return bil


# ------------------------------------------------------------------ version C : maquette des quatre générateurs
# Version C : le modèle suit le générateur posé dans le coffre (KV_ConvoyCargoView.lua lirait son type). Les quatre
# générateurs du jeu, d'après leurs tuiles (appliances_misc_01_0, _8, _12, _4) : le rouge et le jaune ont la même
# forme ; le bleu est un petit groupe compact à poignée ; l'ancien a un cadre ouvert, un moteur à nu et un gros tambour
# jaune. Teintes : médianes des pixels saturés des tuiles, éclaircies comme gen_rouge (dessin du jeu ombré).
CATS_C = {
    "gen_jaune": (29, (196, 146, 62), True),      # Generator_Yellow (Premium Technologies)
    "gen_bleu": (29, (44, 82, 140), True),        # Generator_Blue (ValuTech), boîtier
    "gen_tambour": (29, (180, 164, 100), True),   # Generator_Old : tambour de l'alternateur, jaune passé
    "gen_vieux": (29, (84, 86, 80), True),        # Generator_Old : moteur et réservoir, gris sombre
}
LOOKS = {   # nom : (objet du jeu, tuile, fonction, couleur du capot)
    "rouge": ("Base.Generator", "appliances_misc_01_0", "jeu", "gen_rouge"),
    "jaune": ("Base.Generator_Yellow", "appliances_misc_01_8", "jeu", "gen_jaune"),
    "bleu": ("Base.Generator_Blue", "appliances_misc_01_12", "bleu", None),
    "ancien": ("Base.Generator_Old", "appliances_misc_01_4", "ancien", None),
}


def bleu(g, T):
    """Generator_Blue : boîtier bleu compact aux arêtes arrondies, socle et poignée noirs, panneau au bout."""
    _box(g, T((0.0, 0.028, 0.0)), (0.258, 0.024, 0.168), "gen_cadre", skip=("-y",), bevel=0.008)          # socle
    hx, hz, y0, y1, c = 0.250, 0.160, 0.050, 0.400, 0.060
    prof = [(-hz, y0), (hz, y0)]
    prof += _arc(y1 - c, hz - c, c, 0.0, math.pi / 2, 4 if g.hi else 1)
    prof += _arc(y1 - c, -hz + c, c, math.pi / 2, math.pi, 4 if g.hi else 1)
    ox, oy, oz = T((0, 0, 0))
    g.prism_x([(oz + z, oy + y) for z, y in prof], ox - hx, ox + hx, "gen_bleu", skip_edges=(0,),
              bevel=0.02 if g.hi else 0.0)
    for x in (-0.140, 0.140):                                                                         # poignée
        _box(g, T((x, y1 + 0.030, 0.0)), (0.022, 0.032, 0.028), "gen_cadre", skip=("-y",), bevel=0.006)
    _box(g, T((0.0, y1 + 0.070, 0.0)), (0.165, 0.012, 0.030), "gen_cadre", bevel=0.008)
    if g.hi:
        _box(g, T((hx + 0.004, 0.210, 0.0)), (0.004, 0.110, 0.120), "gen_panneau", bevel=0.003)      # panneau du bout
        for z in (-0.060, 0.050):
            _cyl(g, T((hx + 0.008, 0.170, z)), T((hx + 0.014, 0.170, z)), 0.026, "gen_prise", n=20, bevel=0.002)
        _box(g, T((hx + 0.009, 0.270, 0.0)), (0.003, 0.025, 0.060), "gen_cadran", bevel=0.0)          # afficheur
        _ouies(g, T, (-0.120, 0.230, -hz), (0.080, 0.090), "-z", n=6)
        _ouies(g, T, (-0.120, 0.230, hz), (0.080, 0.090), "+z", n=6)
        _box(g, T((0.090, 0.300, -hz - 0.003)), (0.090, 0.022, 0.002), "gen_cadran", bevel=0.0)       # étiquette


def ancien(g, T):
    """Generator_Old : cadre ouvert gris, moteur et réservoir sombres, gros tambour jaune à un bout."""
    nb = 4 if g.hi else 1
    for sx in (1, -1):                                                                                # cadre
        _tube(g, T, [(sx * L, y * 0.74, z) for z, y in _arceau_zy(nb)], TA, "acier")
    for sz in (1, -1):
        if g.hi:
            _tube(g, T, [(-L - TA, TL, sz * W), (L + TA, TL, sz * W)], TL, "acier")
        else:
            _box(g, T((0.0, TL, sz * W)), (L + TA, TL, TL), "acier", skip=("-y", "+x", "-x"), bevel=0.0)
    _box(g, T((-0.090, 0.170, 0.0)), (0.170, 0.135, 0.150), "gen_vieux", skip=("-y",), bevel=0.012)    # moteur
    _box(g, T((-0.090, 0.355, 0.0)), (0.160, 0.050, 0.140), "gen_vieux", skip=("-y",), bevel=0.020)    # réservoir
    _cyl(g, T((0.090, 0.200, 0.0)), T((0.300, 0.200, 0.0)), 0.180, "gen_tambour", n=24 if g.hi else 8)  # tambour
    if g.hi:
        _cyl(g, T((0.300, 0.200, 0.0)), T((0.308, 0.200, 0.0)), 0.120, "gen_cadre", n=24, bevel=0.003)  # flasque
        _cyl(g, T((-0.150, 0.405, 0.020)), T((-0.150, 0.430, 0.020)), 0.035, "gen_cadre", n=16)        # bouchon
        _cyl(g, T((-0.200, 0.250, -0.150)), T((-0.200, 0.250, -0.200)), 0.060, "gen_cadre", n=20)      # filtre
        _box(g, T((-0.090, 0.170, -0.153)), (0.120, 0.080, 0.004), "acier2", bevel=0.003)             # carter


def build_look(g, T, nom):
    """Version C : le générateur nom (LOOKS) dans g. Rend la matière à repeindre (ou None)."""
    _objet, _tuile, forme, teinte = LOOKS[nom]
    if forme == "jeu":
        build(g, T, "A")
        return teinte
    {"bleu": bleu, "ancien": ancien}[forme](g, T)
    return None
