"""Fenêtre de mécanique du tracteur M1070 du convoi (KV_ArmyTractor), préfixe kvm1070_ : le schéma vu de dessus.

Brief de la 0.6.1 (brainstorm du convoi, Q14 = C, « le tracteur dessiné ») : une image de base (silhouette, traits,
cadres et icônes) en trois versions de style, et 27 masques de pièces (blanc sur transparent, que le jeu teinte selon
l'état), les MÊMES pour les trois versions, au même placement : le Lua et les rectangles de survol ne dépendent pas de
la version choisie.

Tout est dessiné ici : formes vectorielles tramées avec numpy sur une grille K x K fois plus fine, puis moyennée
(anticrénelage). Aucune image du jeu n'est lue. La version C prend en plus la silhouette et les arêtes du modèle du
jeu (FBX du mod, lecture seule), rendu de dessus en orthographique à la même échelle.

Ce que fait le jeu (Lua de la 42.23.0, lecture seule) :
  - ISVehicleMechanics:renderCarOverlay : <préfixe>base.png à (CarList.x, CarList.y) = (10, 0) dans la fenêtre, puis,
    pour chaque pièce du véhicule présente dans ISCarMechanicsOverlay.PartList, <préfixe><img>.png au même endroit,
    teinte getConditionRGB(état), opacité 0,9 ; une pièce démontée (ou sous 10 %) clignote.
  - isMouseOverPart : x >= x, x <= x2, y > y, y <= y2, en coordonnées de la FENÊTRE (getMouseX) = toile + (10, 0).

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P meca_m1070.py -- \
        [--sortie DOSSIER] [--k 4] [--depot DÉPÔT_KNOXVISITOR]

Sorties dans DOSSIER (par défaut le dossier du script) : sortie/A, sortie/B, sortie/C (kvm1070_base.png + 27 masques),
rects.json, controles.json, planche_meca.png, planche_meca_zoom.png.
"""
import json
import math
import os
import shutil
import sys

sys.dont_write_bytecode = True
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

ICI = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def _opt(nom, defaut):
    return ARGS[ARGS.index(nom) + 1] if nom in ARGS else defaut


_DEPOT_DEFAUT = os.path.dirname(os.path.dirname(ICI)) if os.path.basename(ICI) == "blender" else ""
if not _opt("--depot", _DEPOT_DEFAUT):
    sys.exit("meca_m1070.py : donner --depot DÉPÔT_KNOXVISITOR quand le script n'est pas dans dev/blender")
DEPOT = os.path.abspath(_opt("--depot", _DEPOT_DEFAUT))
if os.path.basename(ICI) == "blender" and "--sortie" not in ARGS:
    sys.exit("meca_m1070.py : donner --sortie DOSSIER (hors du dépôt) quand le script est dans dev/blender")
SORTIE = os.path.abspath(_opt("--sortie", ICI))
K = int(_opt("--k", "6"))
sys.path.insert(0, os.path.join(DEPOT, "dev", "blender"))
import m1070 as T  # noqa: E402  (cotes du tracteur, lecture seule)

MODELES = os.path.join(DEPOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media", "models_X", "vehicles")

# ------------------------------------------------------------------ toile, échelle
W, H = 263, 600                 # taille des images du jeu (truck_*.png : 263 x 600)
PREFIXE = "kvm1070_"
FENETRE = (10, 0)               # CarList.x, CarList.y : où le jeu pose la toile dans la fenêtre
S = 50.0                        # px par case (par mètre) : 9,185 m -> 459 px de haut (pick-up du jeu : ~320 px)
Y0 = 104.0                      # y du pare-chocs avant (T.Z_FRONT) : dessin centré dans la toile
DY = Y0 - 80.0                  # les cotes écrites en px ci-dessous l'ont été pour Y0 = 80


def yv(v):
    """y écrit pour Y0 = 80 -> y de la toile."""
    return v + DY
CX = W / 2.0                    # axe du véhicule
HK, WK = H * K, W * K


def px(x):
    """x du script (+x = gauche du véhicule) -> x de la toile (gauche du véhicule à gauche, avant en haut)."""
    return CX - x * S


def py(z):
    """z du script (+z = avant) -> y de la toile (vers le bas)."""
    return Y0 + (T.Z_FRONT - z) * S


ZA = T.Z_AXLES                  # 3,11 ; -0,83 ; -2,355 ; -3,88


# ------------------------------------------------------------------ formes (tramées sur la grille fine)
class F:
    """Une forme : boîte englobante (px de la toile) et fonction (X, Y) -> booléens (X : 1 x n, Y : m x 1)."""

    def __init__(self, bbox, f):
        self.bbox, self.f = bbox, f


def _zone(x0, y0, x1, y1):
    j0 = max(0, int(math.floor(x0 * K)) - 1)
    j1 = min(WK, int(math.ceil(x1 * K)) + 1)
    i0 = max(0, int(math.floor(y0 * K)) - 1)
    i1 = min(HK, int(math.ceil(y1 * K)) + 1)
    if j1 <= j0 or i1 <= i0:
        return None
    xs = (np.arange(j0, j1) + 0.5) / K
    ys = (np.arange(i0, i1) + 0.5) / K
    return (slice(i0, i1), slice(j0, j1)), xs[None, :], ys[:, None]


def rrect(x0, y0, x1, y1, r=0.0):
    cx, cy, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 - r, (y1 - y0) / 2 - r

    def f(X, Y):
        dx = np.maximum(np.abs(X - cx) - hx, 0.0)
        dy = np.maximum(np.abs(Y - cy) - hy, 0.0)
        return dx * dx + dy * dy <= r * r
    return F((x0, y0, x1, y1), f)


def cadre(x0, y0, x1, y1, r=0.0, w=1.0):
    """Trait de largeur w centré sur le bord d'un rectangle arrondi."""
    a, b = rrect(x0 - w / 2, y0 - w / 2, x1 + w / 2, y1 + w / 2, r + w / 2), \
        rrect(x0 + w / 2, y0 + w / 2, x1 - w / 2, y1 - w / 2, max(0.0, r - w / 2))
    return F(a.bbox, lambda X, Y: a.f(X, Y) & ~b.f(X, Y))


def cercle(cx, cy, r):
    return F((cx - r, cy - r, cx + r, cy + r), lambda X, Y: (X - cx) ** 2 + (Y - cy) ** 2 <= r * r)


def ellipse(cx, cy, rx, ry):
    return F((cx - rx, cy - ry, cx + rx, cy + ry), lambda X, Y: ((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2 <= 1.0)


def anneau(cx, cy, r, w=1.0):
    def f(X, Y):
        d2 = (X - cx) ** 2 + (Y - cy) ** 2
        return (d2 <= (r + w / 2) ** 2) & (d2 >= max(0.0, r - w / 2) ** 2)
    return F((cx - r - w, cy - r - w, cx + r + w, cy + r + w), f)


def seg(a, b, w=1.0, rond=True, tirets=None):
    (ax, ay), (bx, by) = a, b
    L = math.hypot(bx - ax, by - ay) or 1e-6
    ux, uy = (bx - ax) / L, (by - ay) / L

    def f(X, Y):
        t = (X - ax) * ux + (Y - ay) * uy
        if rond:
            tc = np.clip(t, 0.0, L)
            m = (X - (ax + tc * ux)) ** 2 + (Y - (ay + tc * uy)) ** 2 <= (w / 2) ** 2
        else:
            n = -(X - ax) * uy + (Y - ay) * ux
            m = (t >= 0) & (t <= L) & (np.abs(n) <= w / 2)
        if tirets:
            m = m & (np.mod(t, tirets[0] + tirets[1]) < tirets[0])
        return m
    p = w / 2 + 1
    return F((min(ax, bx) - p, min(ay, by) - p, max(ax, bx) + p, max(ay, by) + p), f)


def poly(P):
    P = [tuple(map(float, p)) for p in P]

    def f(X, Y):
        dedans = np.zeros(np.broadcast(X, Y).shape, bool)
        for k in range(len(P)):
            (x1, y1), (x2, y2) = P[k], P[(k + 1) % len(P)]
            if y1 == y2:
                continue
            c = (Y >= min(y1, y2)) & (Y < max(y1, y2))
            xi = x1 + (Y - y1) * (x2 - x1) / (y2 - y1)
            dedans ^= c & (X < xi)
        return dedans
    xs, ys = [p[0] for p in P], [p[1] for p in P]
    return F((min(xs), min(ys), max(xs), max(ys)), f)


def vide():
    return np.zeros((HK, WK), bool)


def trace(M, *formes, val=True):
    for fo in formes:
        if isinstance(fo, (list, tuple)):
            trace(M, *fo, val=val)
            continue
        z = _zone(*fo.bbox)
        if z is None:
            continue
        sl, X, Y = z
        m = fo.f(X, Y)
        if val:
            M[sl] |= m
        else:
            M[sl] &= ~m
    return M


def masque(*formes):
    return trace(vide(), *formes)


def _boite(M, marge):
    lig = np.flatnonzero(M.any(1))
    if len(lig) == 0:
        return None
    col = np.flatnonzero(M.any(0))
    return (slice(max(0, lig[0] - marge), min(M.shape[0], lig[-1] + 1 + marge)),
            slice(max(0, col[0] - marge), min(M.shape[1], col[-1] + 1 + marge)))


def _dil(A, rk):
    n, (h, w) = int(math.floor(rk)), A.shape
    out = A.copy()
    for dy in range(-n, n + 1):
        for dx in range(-n, n + 1):
            if (dy or dx) and dy * dy + dx * dx <= rk * rk + 1e-6:
                out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] |= \
                    A[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    return out


def dilate(M, r):
    rk = r * K
    if rk < 0.5:
        return M.copy()
    out, b = np.zeros_like(M), _boite(M, int(math.ceil(rk)) + 2)
    if b is not None:
        out[b] = _dil(M[b], rk)
    return out


def erode(M, r):
    rk = r * K
    if rk < 0.5:
        return M.copy()
    out, b = np.zeros_like(M), _boite(M, int(math.ceil(rk)) + 2)
    if b is not None:
        out[b] = ~_dil(~M[b], rk)
    return out


def contour(M, w=1.0):
    """Trait de largeur w centré sur le bord de M."""
    return dilate(M, w / 2) & ~erode(M, w / 2)


def tirets(M, plein=3.0, creux=2.0):
    """Pointillés : garde les bandes diagonales (marche pour les traits horizontaux et verticaux)."""
    jj = (np.arange(WK) + 0.5) / K
    ii = (np.arange(HK) + 0.5) / K
    return M & (np.mod(jj[None, :] + ii[:, None], plein + creux) < plein)


class Calque:
    """Image RGBA sur la grille fine, couleur prémultipliée ; peint(M, rgb, a) = « par-dessus »."""

    def __init__(self):
        self.c = np.zeros((HK, WK, 3), np.float32)
        self.a = np.zeros((HK, WK), np.float32)

    def peint(self, M, rgb, a=1.0):
        b = _boite(M, 0)
        if b is None:
            return
        m = M[b].astype(np.float32) * a
        self.c[b] = self.c[b] * (1 - m[..., None]) + np.asarray(rgb, np.float32) * m[..., None]
        self.a[b] = self.a[b] * (1 - m) + m

    def peint_valeurs(self, M, rgb_img, a=1.0):
        """Comme peint, avec une couleur par pixel (rgb_img : HK x WK x 3)."""
        m = M.astype(np.float32) * a
        self.c = self.c * (1 - m[..., None]) + rgb_img.astype(np.float32) * m[..., None]
        self.a = self.a * (1 - m) + m

    def finale(self):
        c = self.c.reshape(H, K, W, K, 3).mean((1, 3))
        a = self.a.reshape(H, K, W, K).mean((1, 3))
        rgb = np.where(a[..., None] > 1e-6, c / np.maximum(a[..., None], 1e-6), 1.0)
        return np.concatenate([np.clip(rgb, 0, 1), a[..., None]], 2)


def finale_masque(M):
    """Masque de pièce : blanc, alpha = part couverte du pixel."""
    a = M.reshape(H, K, W, K).mean((1, 3)).astype(np.float32)
    return np.concatenate([np.ones((H, W, 3), np.float32), a[..., None]], 2)


# ------------------------------------------------------------------ PNG (ligne 0 = haut)
def ecrit_png(arr, chemin):
    h, w = arr.shape[:2]
    img = bpy.data.images.new("png_tmp", w, h, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "STRAIGHT"
    img.pixels.foreach_set(np.ascontiguousarray(arr[::-1], dtype=np.float32).ravel())
    img.filepath_raw = chemin
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def lit_png(chemin):
    img = bpy.data.images.load(chemin)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    info = {"w": w, "h": h, "canaux": img.channels, "bits": img.depth}
    a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(h, w, 4)[::-1].copy(), info


# ------------------------------------------------------------------ régions des pièces sur le véhicule
# Pneus vus de dessus (0,44 x 1,24) : rentrés de 0,03 (bord extérieur à 1,23 au lieu de 1,26) pour laisser 3 px de
# noir entre le pneu et le bord de l'aile ; les trois lignes arrière sont à leur vrai z.
PNEU_EXT, PNEU_INT = 1.23, 0.79


def pneu(cote, z):
    xa, xb = px(cote * PNEU_EXT), px(cote * PNEU_INT)
    return rrect(min(xa, xb), py(z + T.R), max(xa, xb), py(z - T.R), 4.0)


Y_PB0, Y_PB1 = yv(151.0), yv(160.5)         # pare-brise : du bout du capot au bord avant du toit (z 2,92 à 2,73)
Y_CAB1 = py(T.Z_CAB0)               # arrière de la cabine (z 0,55) : 269,55


def _pb(s):     # vitre gauche du pare-brise (s = identité) ou droite (s = miroir), entre les pneus avant
    return poly([(s(94.5), Y_PB0), (s(130.0), Y_PB0), (s(130.0), Y_PB1), (s(94.5), Y_PB1)])


REGIONS = {
    # pneus : chaque pièce dessine les roues que son modèle montre en 3D (voir le rapport)
    "wheel_front_left": [pneu(1, ZA[0])],
    "wheel_front_right": [pneu(-1, ZA[0])],
    "wheel_rear_left": [pneu(1, ZA[1]), pneu(-1, ZA[1])],      # ligne 2 entière (z -0,83)
    "midaxle": [pneu(1, ZA[2]), pneu(-1, ZA[2])],              # ligne 3 entière (z -2,355), essieu animé
    "wheel_rear_right": [pneu(1, ZA[3]), pneu(-1, ZA[3])],     # ligne 4 entière (z -3,88)
    # capot : le dessus du nez, de la calandre (z 4,096) au pare-brise
    "hood": [poly([(px(0.72), py(T.Z_GRILLE)), (px(-0.72), py(T.Z_GRILLE)), (px(-0.74), Y_PB0),
                   (px(0.74), Y_PB0)])],
    "window_windshield": [_pb(lambda x: x), _pb(lambda x: W - x)],
    # porte (bande au bord de la cabine) et sa vitre (bande juste dedans), derrière la roue avant
    "door_front_left": [rrect(71.0, yv(176.0), 78.0, yv(214.0))],
    "door_front_right": [rrect(W - 78.0, yv(176.0), W - 71.0, yv(214.0))],
    "window_front_left": [rrect(78.0, yv(178.5), 88.0, yv(210.5))],
    "window_front_right": [rrect(W - 88.0, yv(178.5), W - 78.0, yv(210.5))],
    # coffre : le plateau derrière la cabine (caisses, jerricans), jusqu'au pneu de la ligne 2
    "trunk": [rrect(px(0.82), yv(272.5), px(-0.82), yv(305.0), 1.5)],
    # phares : le bord avant des boîtiers de phares
    "headlight_left": [rrect(76.5, yv(96.5), 88.5, yv(102.0), 1.0)],
    "headlight_right": [rrect(W - 88.5, yv(96.5), W - 76.5, yv(102.0), 1.0)],
}
RETRAIT = 1.0           # masque = région rétrécie de 1 px : le trait blanc (1 px centré sur le bord) reste visible

# ------------------------------------------------------------------ silhouette (versions A et B)


def silhouette_formes():
    L = []
    L.append(rrect(px(1.22), Y0, px(-1.22), py(T.Z_FRONT - 0.20), 1.5))                   # pare-chocs
    L.append(poly([(px(0.72), yv(89.5)), (px(-0.72), yv(89.5)), (px(-0.74), yv(152.5)), (px(0.74), yv(152.5))]))
    for s in (lambda x: x, lambda x: W - x):
        L.append(rrect(min(s(px(T.HALF)), s(px(0.72))), py(T.Z_FENDER), max(s(px(T.HALF)), s(px(0.72))),
                       py(2.25), 1.5))                                                       # aile avant
        L.append(rrect(min(s(px(1.13)), s(px(0.83))), py(4.016), max(s(px(1.13)), s(px(0.83))),
                       py(T.Z_FENDER) + 1.0, 1.0))                                           # boîtier de phares
        L.append(rrect(min(s(51.5), s(55.0)), yv(160.0), max(s(51.5), s(55.0)), yv(172.0), 1.0))    # rétroviseur
        L.append(seg((s(54.0), yv(169.0)), (s(71.5), yv(174.5)), 1.6))                              # son bras
        L.append(rrect(min(s(px(1.30)), s(px(0.82))), py(-0.13), max(s(px(1.30)), s(px(0.82))),
                       py(Z_AR_AILE), 2.0))                                                  # aile arrière
        L.append(rrect(min(s(px(1.24)), s(px(0.76))), py(T.Z_REAR + 0.06), max(s(px(1.24)), s(px(0.76))),
                       py(T.Z_REAR), 0.5))                                                   # bavette
    L.append(rrect(px(T.CAB_X), Y_PB0, px(-T.CAB_X), Y_CAB1))                               # cabine
    L.append(rrect(px(1.00), Y_CAB1 - 0.5, px(-1.00), py(-1.14)))                           # plateau
    L.append(SECOURS_FORME)                                                                   # roue de secours
    L.append(cercle(*CHEMINEE_XY, 0.15 * S))                                                 # cheminée (écran)
    L.append(cercle(*FILTRE_XY, 0.17 * S))                                                   # filtre à air
    L.append(rrect(px(0.82), py(-0.80), px(-0.82), py(T.Z_REAR)))                           # plancher
    L.append(rrect(px(1.00), py(T.Z_REAR + 0.10), px(-1.00), py(T.Z_REAR)))                 # traverse arrière
    return L


Z_AR_AILE = T.Z_AXLES[3] - T.R - 0.08                   # -4,58 : bout des ailes arrière
CHEMINEE_XY = (px(T.CHEMINEE[0]), py(T.CHEMINEE[2]))    # (184,5 ; 277,05)
FILTRE_XY = (px(1.02), py(0.36))                        # (80,5 ; 279,05)
SELLETTE_XY = (CX, py(T.FIFTH_Z))                       # (131,5 ; 399,55)
# roue de secours debout au flanc droit (axe x) : vue de dessus, un rectangle de 0,44 x 1,24, à moitié sous la cabine
SECOURS_FORME = rrect(px(T.SECOURS[0] + 0.22), py(T.SECOURS[2] + T.R), px(T.SECOURS[0] - 0.22),
                      py(T.SECOURS[2] - T.R), 4.0)

# ------------------------------------------------------------------ icônes (dessinées ici, cadres comme le jeu)


def _icone(fn, cx, cy):
    """Centre l'icône fn(cx, cy) -> (rempli, détails) sur (cx, cy) d'après sa boîte englobante."""
    r0, d0 = fn(0.0, 0.0)
    bb = [f.bbox for f in r0]
    mx = (min(b[0] for b in bb) + max(b[2] for b in bb)) / 2
    my = (min(b[1] for b in bb) + max(b[3] for b in bb)) / 2
    return fn(cx - mx, cy - my)


def ic_moteur(cx, cy):
    """Diesel vu de côté, avant à gauche : bloc, carter, culasse, cache-culbuteurs, admission, distribution, poulies,
    cloche d'embrayage, turbo."""
    def R(x0, y0, x1, y1, r=0.0):
        return rrect(cx + x0, cy + y0, cx + x1, cy + y1, r)

    def p(x, y):
        return (cx + x, cy + y)
    rempli = [poly([p(-25, -6), p(25, -6), p(23, 12), p(-23, 12)]), R(-19, 11, 16, 18.5, 2.5),
              R(-26, -13, 26, -5.5, 1.0), R(-24, -19, 24, -12.5, 3.0), R(-12, -24, 10, -18.5, 2.0),
              R(-31, -15, -24, 12, 2.0), cercle(cx - 33, cy + 6, 6.5), cercle(cx - 33.5, cy - 9, 5.0),
              poly([p(25, -11), p(32, -15), p(32, 15), p(25, 11)]), cercle(cx + 17, cy - 26, 5.5),
              R(15, -22, 19.5, -12)]
    details = [seg(p(-24, -5.8), p(24.5, -5.8), 0.9), seg(p(-22.5, 11.4), p(22.5, 11.4), 0.9),
               seg(p(-23.5, -12.8), p(23.5, -12.8), 0.9),
               cercle(cx - 18, cy - 15.8, 1.1), cercle(cx - 6, cy - 15.8, 1.1), cercle(cx + 6, cy - 15.8, 1.1),
               cercle(cx + 18, cy - 15.8, 1.1),
               anneau(cx - 33, cy + 6, 3.4, 0.9), cercle(cx - 33, cy + 6, 1.2), anneau(cx - 33.5, cy - 9, 2.4, 0.9),
               anneau(cx + 17, cy - 26, 2.6, 0.9),                      # turbo
               cadre(cx - 20, cy - 2.5, cx + 15, cy + 2.0, 1.5, 0.9)]   # collecteur d'échappement
    details += [seg(p(x, -5.6), p(x, -2.9), 1.0) for x in (-15.5, -7, 1.5, 10)]   # ses quatre pipes
    return rempli, details


def ic_batterie(cx, cy):
    """Deux batteries en série (le coffre du M1070 en a plusieurs), bornes, + et -."""
    def R(x0, y0, x1, y1, r=0.0):
        return rrect(cx + x0, cy + y0, cx + x1, cy + y1, r)
    rempli = [R(-16, -6, -1, 9, 1.5), R(1, -6, 16, 9, 1.5),
              R(-13.5, -9, -10.5, -6), R(-6.5, -9, -3.5, -6), R(3.5, -9, 6.5, -6), R(10.5, -9, 13.5, -6)]
    details = []
    for x in (-12, 5):                      # « + » puis « - » sur chaque batterie
        details += [seg((cx + x - 1.6, cy + 2), (cx + x + 1.6, cy + 2), 1.0),
                    seg((cx + x, cy + 0.4), (cx + x, cy + 3.6), 1.0),
                    seg((cx + x + 5.4, cy + 2), (cx + x + 8.6, cy + 2), 1.0)]
    details += [seg((cx - 5, cy - 9.5), (cx - 5, cy - 11), 1.0), seg((cx - 5, cy - 11), (cx + 5, cy - 11), 1.0),
                seg((cx + 5, cy - 11), (cx + 5, cy - 9.5), 1.0)]                 # câble entre les deux
    return rempli, details


def ic_reservoir(cx, cy):
    """Réservoir cylindrique vu de trois quarts : fond en ellipse, deux sangles, goulotte et bouchon."""
    def R(x0, y0, x1, y1, r=0.0):
        return rrect(cx + x0, cy + y0, cx + x1, cy + y1, r)
    sangles = [(-5.6, -3.2), (8.4, 10.8)]
    rempli = [R(-14, -10, 17, 10, 3.0), ellipse(cx - 14, cy, 5.0, 10.0), R(1, -14, 6, -9.5), R(-0.5, -16, 7.5, -13.5, 1.0),
              R(-9, 9.5, -6, 12, 0.8)] + [R(a, -11.3, b, 11.3, 0.6) for a, b in sangles]
    e_ext, e_int = ellipse(cx - 14, cy, 5.45, 10.45), ellipse(cx - 14, cy, 4.55, 9.55)
    details = [F(e_ext.bbox, lambda X, Y: e_ext.f(X, Y) & ~e_int.f(X, Y))] + \
        [cadre(cx + a, cy - 11.3, cx + b, cy + 11.3, 0.6, 0.8) for a, b in sangles] + \
        [seg((cx - 12, cy - 6), (cx - 7, cy - 6), 0.8)]
    return rempli, details


def ic_cheminee(cx, cy):
    """Échappement vertical du M1070 : tuyau coupé en biais, écran ajouré, coude du bas."""
    def R(x0, y0, x1, y1, r=0.0):
        return rrect(cx + x0, cy + y0, cx + x1, cy + y1, r)
    rempli = [R(-7, -14, 7, 11, 2.5), poly([(cx - 3, cy - 19), (cx + 3, cy - 23), (cx + 3, cy + 21), (cx - 3, cy + 21)]),
              R(-15, 16.5, 3, 22, 2.0), R(-5, 12, 5, 14.5, 0.8)]
    details = [cercle(cx + x, cy + y, 0.95) for x in (-3.8, 0.0, 3.8) for y in (-10, -6, -2, 2, 6)]
    details += [seg((cx - 7, cy + 12), (cx + 7, cy + 12), 0.8)]
    return rempli, details


def ic_secours(cx, cy):
    """Roue de secours vue de face : pneu à crampons, jante, moyeu, 8 goujons."""
    r = 19.5
    rempli = [cercle(cx, cy, r)]
    details = [anneau(cx, cy, 10.8, 1.0), anneau(cx, cy, 4.4, 0.9), cercle(cx, cy, 1.3)]
    for k in range(8):
        a = 2 * math.pi * (k + 0.5) / 8
        details.append(cercle(cx + 7.6 * math.cos(a), cy + 7.6 * math.sin(a), 1.0))
    for k in range(18):
        a = 2 * math.pi * k / 18
        details.append(seg((cx + 16.8 * math.cos(a), cy + 16.8 * math.sin(a)),
                           (cx + 20.5 * math.cos(a), cy + 20.5 * math.sin(a)), 1.3, rond=False))
    return rempli, details


def ic_ressort(cx, cy):
    """Ressort à lames (essieux du M1070), en gros traits pour rester lisible à 40 px : trois lames épaisses, deux
    œils, bride et étriers en U, tube d'essieu dessous."""
    Ls, eps = [15.5, 11.0, 6.5], [4.6, 4.0, 3.4]
    c = 3.0 / 15.5 ** 2
    hauts = [-7.0, -7.0 + eps[0], -7.0 + eps[0] + eps[1]]

    def lame(k):
        y0, e, L = hauts[k], eps[k], Ls[k]
        return F((cx - L, cy + y0 - 1, cx + L, cy + y0 + e + 5),
                 lambda X, Y: (np.abs(X - cx) <= L) & (Y - cy >= y0 + c * (X - cx) ** 2) &
                 (Y - cy <= y0 + e + c * (X - cx) ** 2))

    def joint(k):          # trait entre la lame k et la suivante
        y0, L = hauts[k + 1], Ls[k + 1]
        return F((cx - L, cy + y0 - 1, cx + L, cy + y0 + 5),
                 lambda X, Y: (np.abs(X - cx) <= L - 0.8) & (np.abs(Y - cy - y0 - c * (X - cx) ** 2) <= 0.45))
    xe = 16.4
    ye = -7.0 + c * xe ** 2 + 2.1
    bas = hauts[2] + eps[2]                 # dessous de la dernière lame, au milieu
    ya = bas + 3.6                          # centre du tube d'essieu
    rempli = [lame(k) for k in range(3)] + [cercle(cx - xe, cy + ye, 3.2), cercle(cx + xe, cy + ye, 3.2),
                                            rrect(cx - 7.4, cy - 9.0, cx - 5.6, cy + ya),           # étriers en U
                                            rrect(cx + 5.6, cy - 9.0, cx + 7.4, cy + ya),
                                            rrect(cx - 7.4, cy - 9.6, cx + 7.4, cy - 7.6, 0.8),     # bride
                                            cercle(cx, cy + ya, 3.4)]                               # tube d'essieu
    details = [joint(k) for k in range(2)] + [cercle(cx - xe, cy + ye, 1.3), cercle(cx + xe, cy + ye, 1.3)]
    return rempli, details


def ic_frein(cx, cy):
    """Frein à tambour (et à air, comme le M1070) : tambour, moyeu, goujons, cylindre de frein et sa tige."""
    rempli = [cercle(cx, cy + 2, 12.5), cercle(cx + 12, cy - 10, 4.8), seg((cx + 12, cy - 10), (cx + 5, cy - 2), 2.6)]
    details = [anneau(cx, cy + 2, 9.4, 0.9), anneau(cx, cy + 2, 4.0, 0.9), cercle(cx, cy + 2, 1.2),
               anneau(cx + 12, cy - 10, 4.8, 0.9), seg((cx + 9.3, cy - 13.3), (cx + 14.7, cy - 6.7), 0.8)]
    for k in range(6):
        a = 2 * math.pi * k / 6
        details.append(cercle(cx + 6.8 * math.cos(a), cy + 2 + 6.8 * math.sin(a), 0.95))
    return rempli, details


# cadres : traits à x,5 pour tomber sur une colonne de pixels ; colonnes : gauche 3,5..46,5, droite 216,5..259,5
CG, CD = (3.5, 46.5), (216.5, 259.5)


def _boite_roue(col, yc):
    return (col[0], yc - 38.0, col[1], yc + 38.0)


CADRES = {
    # nom : (x0, y0, x1, y1) des traits du cadre
    "moteur": (83.5, yv(14.5), 179.5, yv(70.5)),       # sous la barre de titre (16 px et plus)
    "av_g": _boite_roue(CG, yv(141.5)), "av_d": _boite_roue(CD, yv(141.5)),
    "ar_g": _boite_roue(CG, yv(338.5)), "ar_d": _boite_roue(CD, yv(491.5)),
    "reservoir": (CG[0], yv(204.5), CG[1], yv(250.5)),
    "batterie": (CD[0], yv(200.5), CD[1], yv(230.5)),
    "cheminee": (CD[0], yv(238.5), CD[1], yv(290.5)),
    "secours": (CD[0], yv(298.5), CD[1], yv(350.5)),
}


def _centre(c):
    return ((c[0] + c[2]) / 2, (c[1] + c[3]) / 2)


ICONES = {}     # img -> (rempli, détails)
ICONES["engine"] = _icone(ic_moteur, *_centre(CADRES["moteur"]))
ICONES["battery"] = _icone(ic_batterie, *_centre(CADRES["batterie"]))
ICONES["gastank"] = _icone(ic_reservoir, *_centre(CADRES["reservoir"]))
ICONES["muffler"] = _icone(ic_cheminee, *_centre(CADRES["cheminee"]))
ICONES["spare"] = _icone(ic_secours, *_centre(CADRES["secours"]))
for cle, cote in (("av_g", "front_left"), ("av_d", "front_right"), ("ar_g", "rear_left"), ("ar_d", "rear_right")):
    c = CADRES[cle]
    ym = (c[1] + c[3]) / 2
    ICONES["suspension_" + cote] = _icone(ic_ressort, (c[0] + c[2]) / 2, (c[1] + ym) / 2)
    ICONES["brake_" + cote] = _icone(ic_frein, (c[0] + c[2]) / 2, (ym + c[3]) / 2)

# traits de rappel (cadre -> pièce) et point au bout (ou None)
RAPPELS = [
    ((131.5, yv(70.5)), (131.5, Y0), None),                          # moteur -> pare-chocs (sous le capot)
    ((46.5, yv(141.5)), (px(T.HALF), yv(141.5)), None),               # freins, ressort avant gauche -> roue
    ((216.5, yv(141.5)), (px(-T.HALF), yv(141.5)), None),
    ((46.5, yv(338.5)), (px(1.30), yv(338.5)), None),                 # arrière gauche -> ligne 2
    ((216.5, yv(491.5)), (px(-1.30), yv(491.5)), None),               # arrière droit -> ligne 4
    ((46.5, yv(227.5)), (75.0, yv(227.5)), (75.0, yv(227.5))),        # réservoir (flanc gauche, sous la cabine)
    ((216.5, yv(219.0)), (188.0, yv(219.0)), (188.0, yv(219.0))),     # batteries (flanc droit, sous la cabine)
    ((216.5, yv(270.0)), (193.0, yv(277.0)), (193.0, yv(277.0))),     # cheminée
    ((216.5, yv(312.0)), (189.0, yv(293.0)), (189.0, yv(293.0))),     # roue de secours (flanc droit)
]

# ------------------------------------------------------------------ pièces du jeu -> images
PIECES = [  # (id de la pièce, img, région ou icône)
    ("Battery", "battery"), ("BrakeFrontLeft", "brake_front_left"), ("BrakeFrontRight", "brake_front_right"),
    ("BrakeRearLeft", "brake_rear_left"), ("BrakeRearRight", "brake_rear_right"),
    ("DoorFrontLeft", "door_front_left"), ("DoorFrontRight", "door_front_right"), ("Engine", "engine"),
    ("EngineDoor", "hood"), ("GasTank", "gastank"), ("HeadlightLeft", "headlight_left"),
    ("HeadlightRight", "headlight_right"), ("Muffler", "muffler"),
    ("SuspensionFrontLeft", "suspension_front_left"), ("SuspensionFrontRight", "suspension_front_right"),
    ("SuspensionRearLeft", "suspension_rear_left"), ("SuspensionRearRight", "suspension_rear_right"),
    ("TireFrontLeft", "wheel_front_left"), ("TireFrontRight", "wheel_front_right"),
    ("TireRearLeft", "wheel_rear_left"), ("TireRearRight", "wheel_rear_right"), ("TruckBed", "trunk"),
    ("WindowFrontLeft", "window_front_left"), ("WindowFrontRight", "window_front_right"),
    ("Windshield", "window_windshield"), ("KV_SpareTire", "spare"), ("KV_MidAxle", "midaxle"),
]
CADRE_DE = {"engine": "moteur", "battery": "batterie", "gastank": "reservoir", "muffler": "cheminee",
            "spare": "secours"}
for cle, cote in (("av_g", "front_left"), ("av_d", "front_right"), ("ar_g", "rear_left"), ("ar_d", "rear_right")):
    CADRE_DE["suspension_" + cote] = (cle, "haut")
    CADRE_DE["brake_" + cote] = (cle, "bas")


# ------------------------------------------------------------------ masques des pièces
def masques_pieces():
    M = {}
    for img, formes in REGIONS.items():
        M[img] = erode(masque(*formes), RETRAIT)
    for img, (rempli, details) in ICONES.items():
        M[img] = erode(masque(*rempli), 0.9) & ~dilate(masque(*details), 0.35)
    return M


# ------------------------------------------------------------------ calques communs aux trois versions
BLANC, NOIR, GRIS = (1.0, 1.0, 1.0), (0.0, 0.0, 0.0), (0.52, 0.52, 0.52)


def calques_communs():
    """Traits des régions de pièces, cadres, rappels, icônes : ce qui est au même endroit dans A, B et C."""
    reg = {k: masque(*v) for k, v in REGIONS.items()}
    tout_reg = vide()
    for m in reg.values():
        tout_reg |= m
    traits_reg = vide()
    for m in reg.values():
        traits_reg |= contour(m, 1.0)
    pneus = vide()
    for k in ("wheel_front_left", "wheel_front_right", "wheel_rear_left", "midaxle", "wheel_rear_right"):
        pneus |= reg[k]
    cadres = vide()
    for c in CADRES.values():
        trace(cadres, cadre(*c, 0.0, 1.0))
    for cle in ("av_g", "av_d", "ar_g", "ar_d"):       # séparation pointillée entre ressort et frein
        c = CADRES[cle]
        ym = (c[1] + c[3]) / 2
        trace(cadres, seg((c[0] + 4, ym), (c[2] - 4, ym), 1.0, rond=False, tirets=(2.0, 2.0)))
    rappels, points = vide(), vide()
    for a, b, pt in RAPPELS:
        trace(rappels, seg(a, b, 1.0, rond=False))
        if pt:
            trace(points, cercle(pt[0], pt[1], 1.7))
    ic_rempli, ic_details = vide(), vide()
    for rempli, details in ICONES.values():
        trace(ic_rempli, *rempli)
        trace(ic_details, *details)
    return {"reg": reg, "tout_reg": tout_reg, "traits_reg": traits_reg, "pneus": pneus,
            "traits_pneus": contour(pneus, 1.0), "cadres": cadres, "rappels": rappels, "points": points,
            "ic_rempli": ic_rempli, "ic_contour": contour(ic_rempli, 1.1), "ic_details": ic_details}


def peint_communs(img, C, pneus_tirets=False):
    traits = C["traits_reg"]
    if pneus_tirets:
        traits = (traits & ~C["traits_pneus"]) | tirets(C["traits_pneus"], 3.0, 2.0)
    img.peint(traits, BLANC, 1.0)
    img.peint(C["rappels"], BLANC, 0.55)
    img.peint(C["points"], BLANC, 0.85)
    img.peint(C["cadres"], BLANC, 0.7)
    img.peint(C["ic_rempli"], NOIR, 1.0)
    img.peint(C["ic_contour"], BLANC, 1.0)
    img.peint(C["ic_details"] & dilate(C["ic_rempli"], 1.0), BLANC, 1.0)
    img.peint(C["ic_details"] & ~dilate(C["ic_rempli"], 1.0), BLANC, 0.85)      # câble des batteries


# ------------------------------------------------------------------ version A « comme le jeu »
def lignes_a():
    """Traits intérieurs de A : cabine, ailes, boîtiers de phares, plateau, cheminée, filtre, ailes arrière,
    sellette, traverse et bavettes."""
    cab = masque(rrect(px(T.CAB_X), Y_PB0, px(-T.CAB_X), Y_CAB1))
    L = contour(cab, 1.0)
    for s in (lambda x: x, lambda x: W - x):
        aile = masque(rrect(min(s(px(T.HALF)), s(px(0.72))), py(T.Z_FENDER), max(s(px(T.HALF)), s(px(0.72))),
                            py(2.25), 1.5))
        L |= contour(aile, 1.0) & ~erode(cab, 0.5)
        L |= contour(masque(rrect(min(s(px(1.13)), s(px(0.83))), py(4.016), max(s(px(1.13)), s(px(0.83))),
                                  py(T.Z_FENDER) + 1.0, 1.0)), 1.0)
        aile_ar = masque(rrect(min(s(px(1.30)), s(px(0.82))), py(-0.13), max(s(px(1.30)), s(px(0.82))),
                               py(Z_AR_AILE), 2.0))
        L |= contour(aile_ar, 1.0)
        L |= contour(masque(rrect(min(s(px(1.24)), s(px(0.76))), py(T.Z_REAR + 0.06),
                                  max(s(px(1.24)), s(px(0.76))), py(T.Z_REAR), 0.5)), 1.0)
    ailes_ar = masque(rrect(px(1.30), py(-0.13), px(0.82), py(Z_AR_AILE), 2.0),
                      rrect(px(-0.82), py(-0.13), px(-1.30), py(Z_AR_AILE), 2.0))
    plateau = masque(rrect(px(1.00), Y_CAB1 - 0.5, px(-1.00), py(-1.14)))
    L |= contour(plateau, 1.0) & ~erode(cab, 0.5) & ~erode(ailes_ar, 0.5)
    chem = masque(cercle(*CHEMINEE_XY, 0.15 * S))
    L |= contour(masque(SECOURS_FORME), 1.0) & ~erode(cab, 0.5) & ~erode(chem, 0.5)
    L |= contour(chem, 1.0) | contour(masque(cercle(*FILTRE_XY, 0.17 * S)), 1.0)
    L |= contour(masque(rrect(px(1.00), py(T.Z_REAR + 0.10), px(-1.00), py(T.Z_REAR))), 1.0)
    L |= contour(masque(rrect(px(1.22), Y0, px(-1.22), py(T.Z_FRONT - 0.20), 1.5)), 1.0)    # pare-chocs
    L |= sellette_traits()
    return L


def sellette_traits():
    sx, sy = SELLETTE_XY
    plaque = masque(rrect(px(0.55), py(T.FIFTH_Z + 0.45), px(-0.55), py(T.FIFTH_Z - 0.45), 1.5))
    disque = masque(cercle(sx, sy, 0.55 * S))
    return (contour(plaque, 1.0) & ~disque) | contour(disque, 1.0) | \
        masque(seg((sx, sy + 3), (sx, py(T.FIFTH_Z - 0.55)), 1.4, rond=False))       # fente du pivot


# ------------------------------------------------------------------ version B « plus de détail »
def details_b():
    """Traits gris : 4 lignes d'essieux, calandre et pare-chocs, chanfreins du capot, visière, gyrophare, coffre à
    batteries et réservoir (cachés, en pointillés), treuils, garde-corps, cheminée, filtre, sellette, plancher, feux."""
    G = vide()        # gris plein
    Gt = vide()       # gris en pointillés (caché sous la caisse)
    sx, sy = SELLETTE_XY
    # essieux : poutre entre les pneus, pont au milieu
    for z in ZA:
        y = py(z)
        trace(G, seg((px(PNEU_INT) + 1.5, y), (px(-PNEU_INT) - 1.5, y), 1.6, rond=False))
        trace(G, cadre(CX - 6.5, y - 4.0, CX + 6.5, y + 4.0, 2.0, 1.0))
    # pare-chocs : manilles et plaque
    for x in (0.70, -0.70):
        trace(G, anneau(px(x), Y0 + 1.5, 2.4, 0.9))
    trace(G, seg((px(0.60), Y0 + 5.0), (px(-0.60), Y0 + 5.0), 0.9))
    # capot : chanfreins et grille du dessus
    trace(G, seg((px(0.64), yv(95.5)), (px(0.66), Y_PB0 - 3), 0.9), seg((px(-0.64), yv(95.5)), (px(-0.66), Y_PB0 - 3), 0.9))
    for k in range(5):
        y = yv(99.0) + 3.0 * k
        trace(G, seg((px(0.48), y), (px(-0.48), y), 0.8))
    # ailes avant : rebord de la tablette
    for s in (lambda x: x, lambda x: W - x):
        trace(G, seg((s(px(T.HALF) + 2.5), py(T.Z_FENDER) + 2.5), (s(px(T.HALF) + 2.5), py(2.25) - 2.5), 0.8))
    # toit : bord arrière de la visière, 5 feux de gabarit, gyrophare
    trace(G, seg((px(T.CAB_X) + 1, py(2.39)), (px(-T.CAB_X) - 1, py(2.39)), 0.8))
    for k in range(5):
        x = px(-0.88 + 0.44 * k)
        trace(G, rrect(x - 2.2, yv(162.5), x + 2.2, yv(165.0), 0.6))
    trace(G, anneau(px(0.92), py(1.20), 4.5, 0.9), cercle(px(0.92), py(1.20), 1.6))
    # cachés sous la cabine : réservoir (gauche), coffre à batteries (droite), roue de secours (droite)
    trace(Gt, cadre(px(1.29), py(2.12), px(0.55), py(0.64), 0.37 * S - 0.5, 0.9))
    trace(Gt, cadre(px(-0.74), py(1.88), px(-1.22), py(1.32), 1.0, 0.9))
    sec = masque(cadre(px(-0.80), py(1.17), px(-1.24), py(-0.07), 4.0, 0.9))
    Gt |= sec & masque(rrect(px(T.CAB_X), Y_PB0, px(-T.CAB_X), Y_CAB1 - 0.8))     # la partie sous la cabine
    # derrière la cabine : treuils (tambours, joues, câble), garde-corps
    for z in (0.10, -0.46):
        y0, y1 = py(z + 0.20), py(z - 0.20)
        trace(G, cadre(px(0.68), y0, px(-0.68), y1, 1.0, 0.9))
        for xj in (0.70, -0.70):
            trace(G, rrect(px(xj) - 1.5, y0 - 2.5, px(xj) + 1.5, y1 + 2.5, 0.6))
        for k in range(1, 11):
            x = px(0.68) + k * (px(-0.68) - px(0.68)) / 11
            trace(G, seg((x, y0 + 1.5), (x, y1 - 1.5), 0.55))
    trace(G, cadre(px(0.92), py(0.16), px(-0.92), py(-0.74), 0.0, 0.8))
    # cheminée (tuyau, trous de l'écran), filtre (chapeau)
    cx, cy = CHEMINEE_XY
    trace(G, anneau(cx, cy, 0.07 * S, 0.9))
    for k in range(8):
        a = 2 * math.pi * k / 8
        trace(G, cercle(cx + 5.6 * math.cos(a), cy + 5.6 * math.sin(a), 0.7))
    trace(G, anneau(*FILTRE_XY, 0.12 * S, 0.9), cercle(*FILTRE_XY, 1.4))
    # plancher : longerons, joints, anneaux d'arrimage ; ailes arrière : nervures entre les lignes de roues
    for x in (0.48, -0.48):
        trace(G, seg((px(x), py(-0.80) + 1), (px(x), py(T.Z_REAR + 0.10) - 1), 0.8))
    for z in (-1.40, -3.10, -3.70, -4.30):
        trace(G, seg((px(0.82) + 1.5, py(z)), (px(-0.82) - 1.5, py(z)), 0.7))
    for z in (-1.0, -1.6, -3.3, -4.0, -4.6):
        for x in (0.70, -0.70):
            trace(G, anneau(px(x), py(z), 1.6, 0.7))
    for z in ((ZA[1] + ZA[2]) / 2, (ZA[2] + ZA[3]) / 2):
        for s in (lambda x: x, lambda x: W - x):
            trace(G, seg((s(px(1.27)), py(z) - 1.5), (s(px(0.85)), py(z) - 1.5), 0.8),
                  seg((s(px(1.27)), py(z) + 1.5), (s(px(0.85)), py(z) + 1.5), 0.8))
    # bande de roulement des pneus (sous les masques)
    for img in ("wheel_front_left", "wheel_front_right", "wheel_rear_left", "midaxle", "wheel_rear_right"):
        for f in REGIONS[img]:
            x0, y0, x1, y1 = f.bbox
            for k in range(1, 12):
                y = y0 + k * (y1 - y0) / 12
                trace(G, seg((x0 + 3, y), ((x0 + x1) / 2, y - 1.5), 0.7), seg(((x0 + x1) / 2, y - 1.5), (x1 - 3, y), 0.7))
    # la sellette est au-dessus : les essieux (ligne 3) passent dessous
    G &= ~dilate(masque(cercle(sx, sy, 0.55 * S),
                        rrect(px(0.55), py(T.FIFTH_Z + 0.45), px(-0.55), py(T.FIFTH_Z - 0.45), 1.5)), 1.2)
    # sellette : rainure de graisse, cornes
    trace(G, anneau(sx, sy, 0.44 * S, 0.8))
    for x in (0.22, -0.22):
        trace(G, cadre(px(x) - 6.5, py(T.FIFTH_Z - 0.50), px(x) + 6.5, py(T.FIFTH_Z - 0.76), 1.0, 0.9))
    feux = vide()
    for x, dx in ((0.84, 3.5), (0.68, 2.5)):
        for xx in (x, -x):
            trace(feux, rrect(px(xx) - dx, py(T.Z_REAR) - 2.6, px(xx) + dx, py(T.Z_REAR) - 0.6, 0.5))
    return G, tirets(Gt, 2.5, 2.0), feux


# ------------------------------------------------------------------ version C : le modèle du jeu vu de dessus
def rendu_modele(dossier):
    """Rend le modèle du jeu de dessus (caisse, cheminée, roue de secours, roues et essieux), orthographique, même
    échelle et même axe que la toile, sur la grille fine (un rayon par pixel fin). Renvoie (couverture, hauteur,
    normales) en tableaux HK x WK."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    sc.cycles.use_denoising = False
    sc.cycles.pixel_filter_type = "BOX"
    sc.cycles.filter_width = 0.01
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = WK, HK, 100
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"

    def importe(nom, ou):
        avant = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.join(MODELES, nom + ".fbx"))
        neufs = [o for o in bpy.data.objects if o not in avant]
        for o in neufs:
            if o.parent is None and ou is not None:
                o.location = Vector(ou)
            if o.type == "ARMATURE":        # pièce à os (capot) : pose de repos (fermé), action retirée
                o.animation_data_clear()
                for pb in o.pose.bones:
                    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0)
                    pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
        return [o for o in neufs if o.type == "MESH"]

    def tb(p):         # repère du script -> Blender (convoi_commun.to_blender)
        return (-p[0], p[2], p[1])
    obs = importe("KV_ArmyTractor", None)
    # 0.6.1 (capot C) : les volets du capot sont un FBX à part (pièce EngineDoor), posé à son offset ; sans eux, la
    # vue de dessus montrerait la baie et le moteur
    if os.path.exists(os.path.join(MODELES, "KV_ArmyTractorHood.fbx")):
        obs += importe("KV_ArmyTractorHood", tb(T.CAPOT_OFFSET))
    obs += importe("KV_ArmyTractorMuffler", tb(T.CHEMINEE))
    obs += importe("KV_ArmyTractorWheel", tb(T.SECOURS))
    for x in (T.TRACK, -T.TRACK):
        obs += importe("KV_ArmyTractorWheel", tb((x, T.R, ZA[0])))
    for z in ZA[1:]:
        obs += importe("KV_ArmyTractorAxle", tb((0.0, T.R, z)))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = H / S                    # 600 px = 12 m (la plus grande dimension de l'image)
    z_c = T.Z_FRONT - (H / 2 - Y0) / S              # z du script au milieu de la toile
    cam.location = (0.0, z_c, 50.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.clip_end = 100.0

    def materiau(nom, fabrique):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        nt.links.new(fabrique(nt), em.inputs["Color"])
        return m

    def haut(nt):
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Position"], sep.inputs[0])
        cmb = nt.nodes.new("ShaderNodeCombineXYZ")
        for i in range(3):
            nt.links.new(sep.outputs["Z"], cmb.inputs[i])
        return cmb.outputs[0]

    def normale(nt):
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        vm = nt.nodes.new("ShaderNodeVectorMath")
        vm.operation = "MULTIPLY_ADD"
        nt.links.new(geo.outputs["Normal"], vm.inputs[0])
        vm.inputs[1].default_value = (0.5, 0.5, 0.5)
        vm.inputs[2].default_value = (0.5, 0.5, 0.5)
        return vm.outputs[0]
    res = {}
    for nom, fab in (("hauteur", haut), ("normale", normale)):
        m = materiau(nom, fab)
        for o in obs:
            o.data.materials.clear()
            o.data.materials.append(m)
        chemin = os.path.join(dossier, "modele_%s.exr" % nom)
        sc.render.filepath = chemin
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(chemin)
        img.colorspace_settings.name = "Non-Color"
        a = np.empty(WK * HK * 4, np.float32)
        img.pixels.foreach_get(a)
        bpy.data.images.remove(img)
        res[nom] = a.reshape(HK, WK, 4)[::-1].copy()
    cov = res["hauteur"][..., 3] > 0.5
    return cov, np.where(cov, res["hauteur"][..., 0], 0.0), res["normale"][..., :3] * 2 - 1


def aretes_modele(cov, hauteur, normales, saut=0.10, pli=0.82):
    """Arêtes vives (saut de hauteur > saut m entre deux pixels fins voisins) et plis (cos de l'angle des normales
    < pli), dans la silhouette."""
    sv = np.zeros_like(cov)
    pl = np.zeros_like(cov)
    for ax in (0, 1):
        a, b = [slice(None)] * 2, [slice(None)] * 2
        a[ax], b[ax] = slice(1, None), slice(None, -1)
        a, b = tuple(a), tuple(b)
        both = cov[a] & cov[b]
        d = np.abs(hauteur[a] - hauteur[b]) > saut
        c = (normales[a] * normales[b]).sum(-1) < pli
        # l'arête est posée sur le pixel le plus haut
        haut_a = hauteur[a] >= hauteur[b]
        m = both & d
        sv[a] |= m & haut_a
        sv[b] |= m & ~haut_a
        m2 = both & c & ~d
        pl[a] |= m2
    return sv, pl


# ------------------------------------------------------------------ bases
def base_ab(C, sil, lignes, det=None):
    img = Calque()
    img.peint(sil, NOIR, 1.0)
    if det is not None:
        G, Gt, feux = det
        garde = ~dilate(C["traits_reg"], 0.6)
        img.peint(Gt & garde, GRIS, 0.9)
        img.peint(G & garde, GRIS, 1.0)
        img.peint(feux, (0.80, 0.80, 0.80), 1.0)
    img.peint(contour(sil, 1.2), BLANC, 1.0)
    img.peint(lignes & ~dilate(C["tout_reg"], 0.9), BLANC, 1.0)
    peint_communs(img, C)
    return img


def base_c(C, cov, hauteur, aretes):
    sv, pl = aretes
    img = Calque()
    # fond : noir, à peine éclairci par la hauteur (toit plus clair que le plancher)
    g = (0.015 + 0.075 * np.clip(hauteur / 3.4, 0, 1)).astype(np.float32)
    img.peint_valeurs(cov, np.repeat(g[..., None], 3, axis=2), 1.0)
    garde = ~dilate(C["traits_reg"], 0.6)
    interieur = erode(cov, 0.9)
    img.peint(dilate(pl, 0.3) & interieur & garde, GRIS, 0.9)
    img.peint(dilate(sv, 0.4) & interieur & garde, BLANC, 0.9)
    img.peint(contour(cov, 1.2), BLANC, 1.0)
    peint_communs(img, C, pneus_tirets=True)
    return img


# ------------------------------------------------------------------ rectangles de survol
def rects_de(Mf):
    """Mf : img -> masque final (H x W, alpha). Rectangle de survol par pièce, toile : colonnes j0..j1 -> x, x2 ;
    lignes i0..i1 -> y = i0 - 1, y2 = i1 (le jeu teste y > y1 et y <= y2)."""
    R = {}
    for pid, img in PIECES:
        if img in CADRE_DE:
            c = CADRE_DE[img]
            if isinstance(c, tuple):
                (x0, y0, x1, y1), moitie = CADRES[c[0]], c[1]
                ym = (y0 + y1) / 2
                y0, y1 = (y0, ym) if moitie == "haut" else (ym, y1)
            else:
                x0, y0, x1, y1 = CADRES[c]
            j0, j1 = int(math.floor(x0)), int(math.floor(x1))
            i0, i1 = int(math.floor(y0)), int(math.floor(y1))
            r = {"x": j0, "y": i0 - 1 if (not isinstance(c, tuple) or moitie == "haut") else i0, "x2": j1, "y2": i1}
            zones = [dict(r)]
        else:
            a = Mf[img][..., 3] > 0.02
            pieces = []
            for f in REGIONS[img]:
                sub = masque(f)
                b = sub.reshape(H, K, W, K).any((1, 3)) & a
                ii, jj = np.nonzero(b)
                pieces.append({"x": int(jj.min()) - 1, "y": int(ii.min()) - 2, "x2": int(jj.max()) + 1,
                               "y2": int(ii.max()) + 1})
            r = {"x": min(p["x"] for p in pieces), "y": min(p["y"] for p in pieces),
                 "x2": max(p["x2"] for p in pieces), "y2": max(p["y2"] for p in pieces)}
            zones = pieces
        R[pid] = {"img": img, **r, "zones": zones}
    # bandes voisines (porte | vitre) : le jeu teste x >= x1 et x <= x2, un bord commun compterait deux fois
    for g, d in (("DoorFrontLeft", "WindowFrontLeft"), ("WindowFrontRight", "DoorFrontRight")):
        if R[g]["x2"] >= R[d]["x"]:
            m = (R[g]["x2"] + R[d]["x"]) // 2
            R[g]["x2"], R[d]["x"] = m, m + 1
            R[g]["zones"][0]["x2"], R[d]["zones"][0]["x"] = m, m + 1
    for pid, r in R.items():
        r["fenetre"] = {"x": r["x"] + FENETRE[0], "y": r["y"] + FENETRE[1], "x2": r["x2"] + FENETRE[0],
                        "y2": r["y2"] + FENETRE[1]}
    return R


def _dans(r, j, i):
    return (j >= r["x"]) & (j <= r["x2"]) & (i > r["y"]) & (i <= r["y2"])


# ------------------------------------------------------------------ contrôles
def controles(dossiers, R, sil_c_px):
    rep = {"images": {}, "masques_hors_silhouette": {}, "masques_hors_cadre": {}, "bord_de_toile": {},
           "rects_couvrent": {}, "rects_chevauchent": [], "masques_chevauchent": [], "masques_identiques": True}
    noms = ["base"] + [img for _, img in PIECES]
    lus = {}
    for v, d in dossiers.items():
        for n in noms:
            a, info = lit_png(os.path.join(d, PREFIXE + n + ".png"))
            ok = info["w"] == W and info["h"] == H and info["canaux"] == 4
            rep["images"]["%s/%s" % (v, n)] = {"taille": "%dx%d" % (info["w"], info["h"]), "canaux": info["canaux"],
                                                "bits": info["bits"], "ok": bool(ok)}
            lus[(v, n)] = a
    for _, img in PIECES:
        ref = lus[("A", img)]
        for v in ("B", "C"):
            if not np.array_equal(ref, lus[(v, img)]):
                rep["masques_identiques"] = False
    sil = {v: lus[(v, "base")][..., 3] > 0.5 for v in dossiers}
    sil["C_modele"] = sil_c_px
    jj, ii = np.meshgrid(np.arange(W), np.arange(H))
    for pid, img in PIECES:
        a = lus[("A", img)][..., 3]
        m = a > 0.25
        blanc = bool(np.all(lus[("A", img)][..., :3][a > 0] > 0.999))
        bord = bool(a[:2].any() or a[-2:].any() or a[:, :2].any() or a[:, -2:].any())
        rep["bord_de_toile"][img] = bord
        if img in CADRE_DE:
            c = CADRE_DE[img]
            x0, y0, x1, y1 = CADRES[c[0] if isinstance(c, tuple) else c]
            hors = int((m & ~((jj > x0) & (jj < x1) & (ii > y0) & (ii < y1))).sum())
            rep["masques_hors_cadre"][img] = hors
        else:
            rep["masques_hors_silhouette"][img] = {v: int((m & ~s).sum()) for v, s in sil.items()}
        r = R[pid]
        rep["rects_couvrent"][pid] = {"pixels": int(m.sum()), "hors_rect": int((m & ~_dans(r, jj, ii)).sum()),
                                      "blanc": blanc}
    ids = [p for p, _ in PIECES]
    for k, a in enumerate(ids):
        for b in ids[k + 1:]:
            ra, rb = R[a], R[b]
            if ra["x"] <= rb["x2"] and rb["x"] <= ra["x2"] and ra["y"] < rb["y2"] and rb["y"] < ra["y2"]:
                rep["rects_chevauchent"].append([a, b])
            ma = lus[("A", R[a]["img"])][..., 3] > 0.5
            mb = lus[("A", R[b]["img"])][..., 3] > 0.5
            n = int((ma & mb).sum())
            if n:
                rep["masques_chevauchent"].append([a, b, n])
    return rep


def sens_modele(hauteur):
    """Le rendu C n'est pas retourné : hauteur du modèle au filtre (gauche, haut à 2,70) et à la cheminée (droite,
    3,58), et aux mêmes places de l'autre côté."""
    def h(x, z):
        return round(float(hauteur[int((py(z)) * K), int(px(x) * K)]), 3)
    r = {"filtre_gauche": h(1.02, 0.36), "filtre_cote_droit": h(-1.02, 0.36),
         "cheminee_droite": h(T.CHEMINEE[0], T.CHEMINEE[2]), "cheminee_cote_gauche": h(-T.CHEMINEE[0], T.CHEMINEE[2])}
    r["ok"] = abs(r["filtre_gauche"] - 2.70) < 0.02 and abs(r["cheminee_droite"] - T.Y_EXHAUST) < 0.02
    return r


# ------------------------------------------------------------------ textes et planche
def rendu_textes(w, h, textes, chemin):
    """textes : [(x, y_haut, taille, texte, gris, alignement)] en px (y vers le bas). Rendu Cycles, fond transparent."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(w, h)
    cam.location = (w / 2, -h / 2, 10.0)
    mats = {}
    for x, y, taille, texte, gris, align in textes:
        cu = bpy.data.curves.new("t", "FONT")
        cu.body = texte
        cu.size = taille
        cu.align_x = align
        cu.align_y = "TOP"
        ob = bpy.data.objects.new("t", cu)
        ob.location = (x, -y, 0.0)
        sc.collection.objects.link(ob)
        if gris not in mats:
            m = bpy.data.materials.new("g%.2f" % gris)
            m.use_nodes = True
            nt = m.node_tree
            nt.nodes.clear()
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            em = nt.nodes.new("ShaderNodeEmission")
            em.inputs["Color"].default_value = (gris, gris, gris, 1.0)
            nt.links.new(em.outputs[0], out.inputs["Surface"])
            mats[gris] = m
        cu.materials.append(mats[gris])
    sc.render.filepath = chemin
    bpy.ops.render.render(write_still=True)
    a, _ = lit_png(chemin)
    return a


FOND = np.array([40, 40, 40], np.float32) / 255.0
VERT = np.array([0.26, 0.78, 0.26], np.float32)
ROUGE = np.array([0.86, 0.16, 0.16], np.float32)


def ecran(base, Mf, demontees=()):
    """Ce que montre la fenêtre : fond gris foncé, base, puis chaque masque teint (vert monté, rouge démonté), 0,9."""
    out = np.ones((H, W, 3), np.float32) * FOND
    a = base[..., 3:4]
    out = out * (1 - a) + base[..., :3] * a
    for _, img in PIECES:
        col = ROUGE if img in demontees else VERT
        m = Mf[img][..., 3:4] * 0.9
        out = out * (1 - m) + col * m
    return out


def colle(fond, img, x, y):
    h, w = img.shape[:2]
    if img.shape[2] == 4:
        a = img[..., 3:4]
        fond[y:y + h, x:x + w] = fond[y:y + h, x:x + w] * (1 - a) + img[..., :3] * a
    else:
        fond[y:y + h, x:x + w] = img
    return fond


TITRES = {"A": "A  ·  comme le jeu", "B": "B  ·  plus de détail", "C": "C  ·  tiré du modèle 3D"}
DEMONTEES = ("spare", "gastank", "wheel_rear_left")


def planches(bases, Mf, dossier_tmp):
    marge, ecart_g, ecart_p, haut_t = 20, 30, 10, 74
    gw = 2 * W + ecart_p
    PW = 2 * marge + 3 * gw + 2 * ecart_g
    PH = marge + haut_t + H + 52
    fond = np.ones((PH, PW, 3), np.float32) * (np.array([30, 30, 30], np.float32) / 255.0)
    textes = []
    for k, v in enumerate(("A", "B", "C")):
        x = marge + k * (gw + ecart_g)
        colle(fond, ecran(bases[v], Mf), x, marge + haut_t)
        colle(fond, ecran(bases[v], Mf, DEMONTEES), x + W + ecart_p, marge + haut_t)
        textes.append((x, marge, 20, TITRES[v], 0.92, "LEFT"))
        textes.append((x + W / 2, marge + 34, 13, "tout monté", 0.62, "CENTER"))
        textes.append((x + W + ecart_p + W / 2, marge + 34, 13, "démontés : roue de secours,", 0.62, "CENTER"))
        textes.append((x + W + ecart_p + W / 2, marge + 51, 13, "réservoir, pneu arrière gauche", 0.62, "CENTER"))
    yb = marge + haut_t + H + 12
    textes.append((marge, yb, 13, "Teintes du jeu : vert = pièce montée (état 100 %), rouge = pièce démontée (en jeu, "
                   "elle clignote). Taille réelle : 263 x 600 px.", 0.62, "LEFT"))
    textes.append((marge, yb + 19, 13, "Le pneu arrière gauche dessine toute la ligne 2 (deux roues). Masques et "
                   "placement des pièces : les mêmes dans A, B et C ; seule l'image de base change.", 0.62, "LEFT"))
    t = rendu_textes(PW, PH, textes, os.path.join(dossier_tmp, "textes_planche.png"))
    colle(fond, t, 0, 0)
    ecrit_png(np.concatenate([fond, np.ones((PH, PW, 1), np.float32)], 2), os.path.join(SORTIE, "planche_meca.png"))
    # zoom x2 (pixels doublés) des trois versions tout monté
    Z = 2
    marge2, ecart2, haut2 = 20, 24, 40
    ZW = 2 * marge2 + 3 * W * Z + 2 * ecart2
    ZH = marge2 + haut2 + H * Z + marge2
    fz = np.ones((ZH, ZW, 3), np.float32) * (np.array([30, 30, 30], np.float32) / 255.0)
    tz = []
    for k, v in enumerate(("A", "B", "C")):
        x = marge2 + k * (W * Z + ecart2)
        e = ecran(bases[v], Mf).repeat(Z, 0).repeat(Z, 1)
        colle(fz, e, x, marge2 + haut2)
        tz.append((x, marge2, 22, TITRES[v] + "  (x2, tout monté)", 0.92, "LEFT"))
    t = rendu_textes(ZW, ZH, tz, os.path.join(dossier_tmp, "textes_zoom.png"))
    colle(fz, t, 0, 0)
    ecrit_png(np.concatenate([fz, np.ones((ZH, ZW, 1), np.float32)], 2), os.path.join(SORTIE, "planche_meca_zoom.png"))


# ------------------------------------------------------------------ main
def main():
    tmp = os.path.join(SORTIE, "tmp")
    os.makedirs(tmp, exist_ok=True)
    dossiers = {v: os.path.join(SORTIE, "sortie", v) for v in ("A", "B", "C")}
    for d in dossiers.values():
        os.makedirs(d, exist_ok=True)
    print("MECA masques...")
    M = masques_pieces()
    Mf = {img: finale_masque(m) for img, m in M.items()}
    for img, a in Mf.items():
        ecrit_png(a, os.path.join(dossiers["A"], PREFIXE + img + ".png"))
        for v in ("B", "C"):
            shutil.copyfile(os.path.join(dossiers["A"], PREFIXE + img + ".png"),
                            os.path.join(dossiers[v], PREFIXE + img + ".png"))
    print("MECA calques communs...")
    C = calques_communs()
    sil = masque(*silhouette_formes())
    print("MECA base A, B...")
    la = lignes_a()
    bases = {}
    bases["A"] = base_ab(C, sil, la).finale()
    bases["B"] = base_ab(C, sil, la, details_b()).finale()
    print("MECA modèle (C)...")
    cov, hauteur, normales = rendu_modele(tmp)
    bases["C"] = base_c(C, cov, hauteur, aretes_modele(cov, hauteur, normales)).finale()
    for v, b in bases.items():
        ecrit_png(b, os.path.join(dossiers[v], PREFIXE + "base.png"))
    R = rects_de(Mf)
    cov_px = cov.reshape(H, K, W, K).mean((1, 3)) > 0.5
    rep = controles(dossiers, R, cov_px)
    rep["sens_modele"] = sens_modele(hauteur)
    info = {
        "prefixe": PREFIXE, "toile": {"w": W, "h": H}, "dessin_dans_la_fenetre": {"x": FENETRE[0], "y": FENETRE[1]},
        "echelle": {"px_par_case": S, "y_pare_chocs_avant": Y0, "x_axe": CX,
                    "formule": "x = %.1f - %.0f * x_script ; y = %.0f + (%.3f - z_script) * %.0f" % (
                        CX, S, Y0, T.Z_FRONT, S)},
        "regle_du_jeu": "isMouseOverPart : x >= x, x <= x2, y > y, y <= y2, souris en coordonnées de la fenêtre "
                        "(getMouseX) : utiliser 'fenetre' (toile + 10 en x) dans PartList[...].vehicles['kvm1070_']",
        "pieces": R,
    }
    with open(os.path.join(SORTIE, "rects.json"), "w", encoding="utf-8") as f:
        json.dump(info, f, ensure_ascii=False, indent=1)
    with open(os.path.join(SORTIE, "controles.json"), "w", encoding="utf-8") as f:
        json.dump(rep, f, ensure_ascii=False, indent=1)
    print("MECA planches...")
    planches(bases, Mf, tmp)
    mauvaises = [k for k, v in rep["images"].items() if not v["ok"]]
    print("MECA OK images=%d mauvaises=%s rects_chevauchent=%s masques_chevauchent=%s identiques=%s" % (
        len(rep["images"]), mauvaises, rep["rects_chevauchent"], rep["masques_chevauchent"],
        rep["masques_identiques"]))
    print("MECA hors_silhouette", {k: v for k, v in rep["masques_hors_silhouette"].items() if any(v.values())})
    print("MECA hors_cadre", {k: v for k, v in rep["masques_hors_cadre"].items() if v})
    print("MECA hors_rect", {k: v["hors_rect"] for k, v in rep["rects_couvrent"].items() if v["hors_rect"]})
    print("MECA bord", [k for k, v in rep["bord_de_toile"].items() if v])
    print("MECA sens du modèle", rep["sens_modele"])


if __name__ == "__main__":
    main()
