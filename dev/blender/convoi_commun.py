"""Outils communs des modèles Blender du convoi (Knox Visitor 0.2.0) : géométrie, matières, dépliage, cuisson,
peinture, export. Importé par convoi.py (lancé par Blender), avec convoi_tracteur.py et convoi_remorque.py.

Repère : les pièces sont décrites dans le repère du SCRIPT du jeu (+X gauche, +Y haut, +Z avant, en cases, sol à
y = 0), comme la fiche de docs/convoi.md ; elles sont posées dans Blender par une rotation (pas de miroir) :
Blender (x, y, z) = (-X, Z, Y), c'est-à-dire avant vers +Y, haut vers +Z, gauche vers -X, comme les véhicules vanilla
importés dans Blender et le .blend des développeurs (calibrage.py).
"""
import math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "soucoupe"))
import font5x7  # noqa: E402  (police 5 x 7 du dépôt, pour les pochoirs)


# ------------------------------------------------------------------ petits calculs
def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def mul(a, k): return (a[0] * k, a[1] * k, a[2] * k)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    n = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / n, a[1] / n, a[2] / n)


def newell(pts):
    n = [0.0, 0.0, 0.0]
    for i, p in enumerate(pts):
        q = pts[(i + 1) % len(pts)]
        n[0] += (p[1] - q[1]) * (p[2] + q[2]); n[1] += (p[2] - q[2]) * (p[0] + q[0]); n[2] += (p[0] - q[0]) * (p[1] + q[1])
    return tuple(n)


def rot_x(p, deg, c=(0, 0, 0)):
    a = math.radians(deg); q = sub(p, c)
    return add(c, (q[0], q[1] * math.cos(a) - q[2] * math.sin(a), q[1] * math.sin(a) + q[2] * math.cos(a)))


def to_blender(p):
    """Repère du script -> Blender (rotation : avant +Y, haut +Z, gauche -X)."""
    return (-p[0], p[2], p[1])


# ⏳ Essai en jeu : si l'échappement, le gyrophare et les pochoirs (côté gauche) apparaissent à DROITE, avec le texte à
# l'envers, mettre MIROIR = True et relancer convoi.py : les maillages (pas les roues ni les attaches) sont alors
# retournés en x. Le calibrage sur les FBX vanilla (calibrage.py) dit que c'est inutile.
MIROIR = False


def to_mesh(p):
    q = to_blender(p)
    return (-q[0], q[1], q[2]) if MIROIR else q


# ------------------------------------------------------------------ catégories de matière (peinture)
# id (codé dans la passe « edge »), couleur de base (sRVB 0-255, palette du prototype B et de style-pz.md), peinte ?
CATS = {
    "camo":    (1, (84, 94, 60), True),      # camouflage trois tons (motif 3D dans le nœud)
    "od2":     (2, (66, 70, 54), True),      # olive sombre (châssis, pare-buffle, ailes arrière)
    "od":      (3, (100, 106, 76), True),    # olive uni (jantes, coffres)
    "acier":   (4, (110, 108, 102), False),  # acier nu (treuil, échappement, chaînes d'arrimage)
    "acier2":  (5, (72, 71, 68), False),     # acier sombre
    "noir":    (6, (42, 41, 38), False),     # caoutchouc, joints, bavettes, fond de calandre
    "pneu":    (7, (46, 45, 42), False),     # pneus (sculptures dans le nœud)
    "vitre":   (8, (74, 82, 84), False),     # verre
    "phare":   (9, (148, 146, 132), False),  # glace de phare éteint
    "ambre":   (10, (140, 104, 52), False),  # feux orange éteints
    "feu":     (11, (110, 44, 36), False),   # feux rouges éteints
    "bois":    (12, (120, 94, 66), False),   # plancher en planches
    "tole":    (13, (98, 99, 92), True),     # tôle larmée (motif dans le nœud)
    "jaune":   (14, (166, 142, 72), True),   # plaque jaune passé
    "rouge":   (15, (112, 46, 38), True),    # rouge terni (fanions, bandes)
    "blanc":   (16, (184, 180, 164), True),  # blanc cassé (bandes)
    "chaine":  (17, (84, 82, 78), False),    # chaîne (maillons dans le nœud)
    "graisse": (18, (46, 44, 40), False),    # sellette graissée
    "cale":    (19, (104, 82, 58), False),   # cales en bois
    "pochoir": (20, (40, 40, 36), True),     # pochoirs noirs (passés)
    "pochoir_clair": (21, (150, 146, 128), True),  # pochoirs clairs
    "bandes":  (22, (112, 46, 38), True),    # bandes obliques rouges et blanches (arrière de la remorque)
    # 0.2.1 : la cage aux trois chapeaux (convoi_cage.py). 14/12/2026 : la cage et ses chapeaux quittent la remorque (le
    # joueur : « elle ne sert à rien ») ; leurs matières (ids 24 et 25) passent au chargement, plus bas.
    "od_peint": (23, (90, 95, 68), True),    # vert olive de l'armée, peinture passée sur acier
    "trou":    (26, (34, 33, 30), False),    # trous d'écoulement (sombres, sans poussière)
    # 0.4.0, version A : béquilles à roues jumelées de la remorque (convoi_remorque.support). Même id = même peinture
    # que « od » (3) et « acier » (4) ; matières à part pour des arêtes plus fines (EDGE_R : pièces petites).
    "jambe":       (3, (92, 98, 70), True),      # tubes, boîte de manivelle, traverse : olive peint
    "jambe_acier": (4, (104, 102, 96), False),   # tube intérieur, manivelle : acier nu
    "caoutchouc":  (27, (38, 37, 35), False),    # roues pleines : caoutchouc noir (sans boue : SOLID_IDS)
    "moyeu":       (28, (96, 95, 90), False),    # moyeux des roues pleines : acier (sans boue : pas beige)
    # 14/12/2026, trois livrées en skins du même véhicule : les modèles des roues et des essieux lisent toujours la
    # texture 0 (KV_Convoy.txt) ; leurs jantes prennent donc une teinte neutre, gris-vert foncé, que convoi_livrees ne
    # recolore pas (même id que « od » : même peinture CARC).
    "jante":       (3, (62, 64, 56), True),
    # 14/12/2026 : le chargement de la remorque (convoi_chargement.py), aux couleurs des objets du jeu que le joueur
    # connaît (teintes mesurées par le designer sur les tuiles du jeu, faces de côté) ; jamais recolorées par la livrée,
    # ni rouille ni éclats (CARGO_IDS).
    "caisse_v":    (24, (74, 84, 64), True),     # Military Crate, vert (location_military_generic_01_0)
    "caisse_g":    (25, (92, 89, 78), True),     # Military Crate, gris-olive (location_military_generic_01_8)
    "gen_r":       (29, (144, 68, 58), True),    # Generator, rouge (appliances_misc_01_0)
    "bois_c":      (30, (96, 70, 40), False),    # Crate en bois (carpentry_01_16)
    "fut":         (31, (100, 98, 82), True),    # fût vert clair (location_military_generic_01_6)
    # 16/12/2026 (0.6.0, moyeux sombres : m1070.moyeux, m1000.moyeux) : tambours, moyeux et essieux laissés dans la
    # caisse quand on démonte un pneu. Peints comme le châssis (même id que « od2 », teinte de la livrée :
    # convoi_livrees.configure), sans rivets (convoi_finitions.RIVETES), zone calme de la 2e couche d'uv et noir du
    # masque (convoi_uv_degats.CATS_CALMES) ; leur occlusion est cuite sans les roues (convoi.bake_vehicle).
    "tambour":     (2, (66, 70, 54), True),
}
HOLE_ID, SOLID_ID, HUB_ID = 26, 27, 28
SOLID_IDS = (SOLID_ID, HUB_ID)
CARGO_IDS = (24, 25, 29, 30, 31)    # le chargement : ni rouille, ni éclats, ni boue
# rayon du nœud Bevel de la passe « edge » (usure des arêtes) : 0,025 par défaut ; plus fin sur les petites pièces,
# sinon toute la pièce passe pour une arête et s'éclaircit (la roue de support de la 0.4.0 paraissait beige en jeu)
EDGE_R = {"jambe": 0.008, "jambe_acier": 0.006, "caoutchouc": 0.008, "moyeu": 0.004, "tambour": 0.01}
CAT_BY_ID = {v[0]: k for k, v in CATS.items()}
PAINTED_IDS = {v[0] for v in CATS.values() if v[2]}

# Couleurs du masque (shader vehicle, media/shaders/vehicle.frag : colZone1 à 27, à 0,01 près)
ZONES = {
    "head_L": (192, 0, 0), "head_R": (64, 0, 0),          # Lights L H / R H (phares)
    "tail_L": (0, 64, 0), "tail_R": (0, 192, 0),          # Lights L T / R T (feux arrière)
    "stop_L": (127, 192, 0), "stop_R": (127, 64, 0),      # StopLights L / R
    "door_L": (255, 0, 255), "door_R": (0, 255, 255),     # Door LH / RH (portes avant)
    "win_L": (127, 0, 127), "win_R": (0, 127, 127),       # Window LH / RH (vitres avant)
    "windshield": (0, 127, 0),                            # Window H (pare-brise)
    "hood": (255, 0, 127),                                # Hoot (capot)
    # 16/12/2026 (P2) : panneaux peints, pour que le sang et les bosses du jeu y tombent (convoi_uv_degats.masque)
    "guard_LH": (192, 0, 192), "guard_RH": (0, 192, 192),  # Guard LH / RH (ailes avant)
    "guard_LT": (0, 0, 192), "guard_RT": (192, 192, 0),    # Guard LT / RT (ailes arrière)
    "boot": (0, 255, 127),                                # Boot (coffre, arrière)
    "front": (255, 0, 0),                                 # Head (pare-chocs avant, comme le pick-up du jeu ; pas un feu)
    # 0.6.1 : le gyrophare (rampe de feux du jeu, bloc lightbar du script) : LightBar L = gris 0,25, R = gris 0,75
    # (vehicle_common.frag.h, colZone25 et colZone24), allumés tour à tour par le jeu
    "bar_L": (64, 64, 64), "bar_R": (191, 191, 191),
}
# 0.6.1 : zones posées après la cuisson, face par face (convoi_uv_degats.peindre_exactes), jamais par snap_mask : un gris
# est la couleur la plus proche de pixels de bord mélangés entre deux autres zones (essai du 17/12/2026 : des pixels
# gris « LightBar R » semés sur la caisse, qui auraient clignoté, alors qu'aucune face n'a cette zone) ; la cuisson
# les laisse au fond (mask_nodes)
ZONES_EXACTES = ("bar_L", "bar_R")
MASK_BG = (0, 0, 0)       # « Roof », jamais utilisée par une pièce (comme vehicle_pickuptruck_mask.png)
LIT = {"head": (242, 239, 216), "tail": (196, 44, 34), "stop": (236, 56, 42),
       "bar": (255, 186, 51)}          # 0.6.1 : l'orange de la rampe de feux des rangers du jeu (1,0 ; 0,73 ; 0,2)


# ------------------------------------------------------------------ géométrie (repère du script)
class Geo:
    """Pièces faites de faces (listes de points), chacune avec sa matière et sa zone du masque.
    Une pièce = un morceau fermé ou ouvert ; sa largeur de biseau sert au modèle détaillé."""

    def __init__(self, hi=False):
        self.hi = hi            # modèle détaillé (cuisson) ou léger (jeu)
        self.parts = []

    def part(self, bevel=0.0):
        p = {"faces": [], "bevel": bevel}
        self.parts.append(p)
        return p

    @staticmethod
    def face(part, pts, out, mat, zone=None):
        n = newell(pts)
        if dot(n, out) < 0:
            pts = list(reversed(pts))
        part["faces"].append((list(pts), mat, zone))

    def tris(self):
        return sum(len(f[0]) - 2 for p in self.parts for f in p["faces"])

    # ---- primitives
    def box(self, c, h, mat, skip=(), mats=None, zones=None, bevel=None, M=None, strip=False):
        """Boîte de centre c, demi-tailles h ; skip : faces à ne pas faire ('+x', '-y'...). M : fonction appliquée
        aux points (rotation). strip : pièce fine dépliée en une seule bande (voir unwrap)."""
        mats = mats or {}; zones = zones or {}
        P = self.part(min(0.03, 0.35 * min(h)) if bevel is None else bevel)
        P["strip"] = strip
        x0, x1 = c[0] - h[0], c[0] + h[0]; y0, y1 = c[1] - h[1], c[1] + h[1]; z0, z1 = c[2] - h[2], c[2] + h[2]
        F = {"+x": [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)],
             "-x": [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)],
             "+y": [(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)],
             "-y": [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],
             "+z": [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
             "-z": [(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)]}
        D = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+y": (0, 1, 0), "-y": (0, -1, 0), "+z": (0, 0, 1), "-z": (0, 0, -1)}
        for k, pts in F.items():
            if k in skip:
                continue
            out = D[k]
            if M:
                pts = [M(q) for q in pts]
                out = sub(M(add(c, out)), M(c))
            self.face(P, pts, out, mats.get(k, mat), zones.get(k))
        return P

    def prism_x(self, prof, x0, x1, mat, skip_edges=(), caps=True, mats=None, bevel=None, cap_mat=None, zones=None):
        """Profil (z, y) extrudé de x0 à x1 (le profil peut être concave). skip_edges : indices d'arêtes sautées."""
        mats = mats or {}
        P = self.part(0.025 if bevel is None else bevel)
        area = sum(prof[i][0] * prof[(i + 1) % len(prof)][1] - prof[(i + 1) % len(prof)][0] * prof[i][1] for i in range(len(prof)))
        s = 1.0 if area > 0 else -1.0            # profil dans le sens direct (z, y) : normale extérieure (dy, -dz)
        caps = (caps, caps) if isinstance(caps, bool) else caps     # (bouchon en x0, bouchon en x1)
        if caps[1]:
            self.face(P, [(x1, y, z) for z, y in prof], (1, 0, 0), cap_mat or mat)
        if caps[0]:
            self.face(P, [(x0, y, z) for z, y in prof], (-1, 0, 0), cap_mat or mat)
        for i in range(len(prof)):
            if i in skip_edges:
                continue
            (za, ya), (zb, yb) = prof[i], prof[(i + 1) % len(prof)]
            out = (0, -(zb - za) * s, (yb - ya) * s)
            self.face(P, [(x0, ya, za), (x0, yb, zb), (x1, yb, zb), (x1, ya, za)], out, mats.get(i, mat), (zones or {}).get(i))
        return P

    def prism_z(self, prof, z0, z1, mat, skip_edges=(), caps=True, mats=None, bevel=None, zones=None):
        """Profil (x, y) extrudé de z0 à z1 ; caps : booléen ou (bouchon en z0, bouchon en z1)."""
        mats = mats or {}; zones = zones or {}
        P = self.part(0.025 if bevel is None else bevel)
        area = sum(prof[i][0] * prof[(i + 1) % len(prof)][1] - prof[(i + 1) % len(prof)][0] * prof[i][1] for i in range(len(prof)))
        s = 1.0 if area > 0 else -1.0
        caps = (caps, caps) if isinstance(caps, bool) else caps
        if caps[1]:
            self.face(P, [(x, y, z1) for x, y in prof], (0, 0, 1), mats.get("+z", mat), zones.get("+z"))
        if caps[0]:
            self.face(P, [(x, y, z0) for x, y in prof], (0, 0, -1), mats.get("-z", mat), zones.get("-z"))
        for i in range(len(prof)):
            if i in skip_edges:
                continue
            (xa, ya), (xb, yb) = prof[i], prof[(i + 1) % len(prof)]
            out = ((yb - ya) * s, -(xb - xa) * s, 0)
            self.face(P, [(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], out, mats.get(i, mat), zones.get(i))
        return P

    def cyl(self, a, b, r, mat, n=8, caps=(True, True), phase=0.5, cap_mat=None, bevel=None, r1=None, zone=None,
            strip=False):
        """Cylindre (ou cône si r1) d'axe a -> b ; caps : (bout a, bout b) ; strip : voir box."""
        P = self.part(min(0.02, 0.25 * r) if bevel is None else bevel)
        P["strip"] = strip
        ax = norm(sub(b, a))
        tmp = (1, 0, 0) if abs(ax[0]) < 0.9 else (0, 1, 0)
        u = norm(cross(ax, tmp)); v = cross(ax, u)
        r1 = r if r1 is None else r1
        ring = lambda c, rr: [add(c, add(mul(u, rr * math.cos(2 * math.pi * (i + phase) / n)), mul(v, rr * math.sin(2 * math.pi * (i + phase) / n)))) for i in range(n)]  # noqa: E731
        A, B = ring(a, r), ring(b, r1)
        for i in range(n):
            j = (i + 1) % n
            mid = add(mul(add(A[i], A[j]), 0.5), mul(sub(add(B[i], B[j]), add(A[i], A[j])), 0.5))
            cm = mul(add(a, b), 0.5)
            out = sub(mid, add(cm, mul(ax, dot(sub(mid, cm), ax))))
            self.face(P, [A[i], A[j], B[j], B[i]], out, mat, zone)
        if caps[0]:
            self.face(P, A, mul(ax, -1), cap_mat or mat, zone)
        if caps[1]:
            self.face(P, B, ax, cap_mat or mat, zone)
        return P

    def ribbon(self, path, half_w, side, mat, inside, bevel=0.0):
        """Bande (sangle, chaîne) le long de path, largeur 2*half_w selon side ; faces tournées hors de inside."""
        P = self.part(bevel)
        for i in range(len(path) - 1):
            a, b = path[i], path[i + 1]
            q = [add(a, mul(side, -half_w)), add(b, mul(side, -half_w)), add(b, mul(side, half_w)), add(a, mul(side, half_w))]
            mid = mul(add(a, b), 0.5)
            self.face(P, q, sub(mid, inside), mat)
        return P

    def quad(self, pts, out, mat, zone=None, bevel=0.0):
        P = self.part(bevel)
        self.face(P, pts, out, mat, zone)
        return P

    def text(self, s, A, R, D, h, out, mat="pochoir", lift=0.004):
        """Pochoir en police 5 x 7 : A = coin haut-gauche, R = sens de lecture, D = vers le bas, h = hauteur."""
        px = h / 7.0
        A = add(A, mul(out, lift))
        P = self.part(0.0)
        col = 0
        for ch in s:
            for r, row in enumerate(font5x7_rows(ch)):
                c = 0
                while c < 5:
                    if row[c] == "#":
                        c0 = c
                        while c < 5 and row[c] == "#":
                            c += 1
                        a = add(A, add(mul(R, (col + c0) * px), mul(D, r * px)))
                        b = add(A, add(mul(R, (col + c) * px), mul(D, r * px)))
                        q = [a, b, add(b, mul(D, px)), add(a, mul(D, px))]
                        self.face(P, q, out, mat)
                    else:
                        c += 1
            col += 6
        return P


def font5x7_rows(ch):
    """Lignes de la lettre ch (7 chaînes de 5 caractères '#' ou '.')."""
    F = _font()
    return F.get(ch.upper(), F.get(" ", ["....."] * 7))


_FONT = None


def _font():
    global _FONT
    if _FONT is None:
        _FONT = {}
        for line in font5x7._FONT_SRC.strip("\n").split("\n"):
            if not line.strip():
                continue
            ch, rest = line[0], line[2:].split()
            if len(rest) == 7:
                _FONT[ch] = rest
        _FONT[" "] = ["....."] * 7
        _FONT["-"] = [".....", ".....", ".....", "#####", ".....", ".....", "....."]
    return _FONT


# ------------------------------------------------------------------ objets Blender
def mat_key(cat, zone):
    return "%s|%s" % (cat, zone or "")


def make_object(geo, name, coll, hi=False, smooth_angle=35.0):
    """Crée l'objet Blender d'une Geo : un maillage, une matière par couple (catégorie, zone). En modèle détaillé,
    chaque pièce est biseautée (arêtes vives > 25°)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    keys = []
    # attributs de face : « kv_bande » (0.2.1, pièces fines dépliées en bande), « kv_appui » (0.4.0, pièces dont les
    # îles d'uv sont rangées ensemble dans un bloc à fond sombre : unwrap(block=...))
    flags = [(k, a) for k, a in (("strip", "kv_bande"), ("appui", "kv_appui")) if any(p.get(k) for p in geo.parts)]
    # 0.5 : « kv_uvk » (poids des îles d'uv en %, 0 = selon la matière : unwrap(weights=...)), si une pièce en a un
    if any(p.get("uvk") for p in geo.parts):
        flags.append(("uvk", "kv_uvk"))
    # 14/12/2026 (P1, m1070.porte) : « kv_porte » (1 porte gauche, 2 porte droite, 0 le reste), si une pièce en a
    if any(p.get("porte") for p in geo.parts):
        flags.append(("porte", "kv_porte"))
    # 16/12/2026 (0.6.0, m1000.rear) : « kv_rampe » (1 rampe gauche, 2 rampe droite, 0 le reste) : les faces des rampes,
    # prêtes à quitter la caisse le jour où elles deviendront des pièces animées (comme les portes)
    if any(p.get("rampe") for p in geo.parts):
        flags.append(("rampe", "kv_rampe"))
    # 16/12/2026 (P3, m1070.cheminee) : « kv_piece » (1 la cheminée, 0 le reste) : faces qui quittent la caisse cuite
    # pour devenir le modèle statique d'une pièce (convoi.separer_pieces)
    if any(p.get("piece") for p in geo.parts):
        flags.append(("piece", "kv_piece"))
    # 17/12/2026 (0.6.1, m1070.capot) : « kv_capot » (1 volet gauche, 2 volet droit, 0 le reste) : les volets du capot,
    # séparés de la caisse cuite en un modèle à deux os (convoi.separer_capot)
    if any(p.get("capot") for p in geo.parts):
        flags.append(("capot", "kv_capot"))
    for _, a in flags:
        bm.faces.layers.int.new(a)
    for part in geo.parts:
        pb = bmesh.new()
        lays = [(k, pb.faces.layers.int.new(a)) for k, a in flags]
        vmap = {}
        for pts, cat, zone in part["faces"]:
            vs = []
            for p in (reversed(pts) if MIROIR else pts):
                kp = tuple(round(c, 6) for c in p)
                if kp not in vmap:
                    vmap[kp] = pb.verts.new(to_mesh(p))
                vs.append(vmap[kp])
            if len(set(vs)) < 3:
                continue
            try:
                f = pb.faces.new(vs)
            except ValueError:
                continue
            k = mat_key(cat, zone)
            if k not in keys:
                keys.append(k)
            f.material_index = keys.index(k)
            for k, lay in lays:
                f[lay] = int(part.get(k, 0)) if k in ("uvk", "porte", "rampe", "piece", "capot") else (1 if part.get(k) else 0)
        bmesh.ops.remove_doubles(pb, verts=pb.verts, dist=1e-6)
        if hi and part["bevel"] > 0:
            edges = [e for e in pb.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(25)]
            if edges:
                # 19/12/2026 : material=-1, la matière des faces voisines. Le défaut de bmesh.ops.bevel est 0 : chaque
                # face de biseau prenait la 1re matière de l'objet (« camo » pour la remorque et le tracteur), cuite
                # ensuite sur les arêtes des caisses, du générateur et de toute pièce qui n'est pas en camouflage
                bmesh.ops.bevel(pb, geom=edges, offset=part["bevel"], offset_type='OFFSET', segments=2, profile=0.5,
                                affect='EDGES', clamp_overlap=True, material=-1)
        # ajoute la pièce au maillage commun
        tmp = bpy.data.meshes.new("tmp")
        pb.to_mesh(tmp); pb.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    for k in keys:
        ob.data.materials.append(get_material(k))
    set_sharp(ob, smooth_angle)
    return ob


def set_sharp(ob, angle_deg):
    """Faces lisses, arêtes vives au-delà de angle_deg (normales exportées dans le FBX)."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) != 2 or e.calc_face_angle(0) > math.radians(angle_deg))
    bm.to_mesh(me); bm.free()


def get_material(key):
    m = bpy.data.materials.get(key)
    if m is None:
        m = bpy.data.materials.new(key)
        m.use_nodes = True
        cat, zone = key.split("|")
        m["cat"] = cat; m["zone"] = zone
    return m


# ------------------------------------------------------------------ nœuds des passes de cuisson
def _nodes(m):
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 1.0
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return nt, em


def _c(rgb):
    return (rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0, 1.0)


def _math(nt, op, a, b=None, clamp=False):
    n = nt.nodes.new("ShaderNodeMath"); n.operation = op; n.use_clamp = clamp
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def _mix(nt, fac, c1, c2):
    n = nt.nodes.new("ShaderNodeMix"); n.data_type = "RGBA"
    for v, s in ((fac, n.inputs[0]), (c1, n.inputs[6]), (c2, n.inputs[7])):
        if isinstance(v, (int, float)):
            s.default_value = v
        elif isinstance(v, tuple):
            s.default_value = v
        else:
            nt.links.new(v, s)
    return n.outputs[2]


def _noise(nt, vec, scale, detail=2.0, rough=0.5, w=None, distortion=0.0):
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Distortion"].default_value = distortion
    if w is not None:
        n.noise_dimensions = "4D"; n.inputs["W"].default_value = w
    n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = rough
    nt.links.new(vec, n.inputs["Vector"])
    return n.outputs["Fac"]


def _sep(nt, vec):
    n = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(vec, n.inputs[0])
    return n.outputs


def _comb(nt, r, g, b):
    n = nt.nodes.new("ShaderNodeCombineColor")
    for i, v in enumerate((r, g, b)):
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def _smooth(nt, e0, e1, x):
    n = nt.nodes.new("ShaderNodeMapRange"); n.interpolation_type = "SMOOTHSTEP"
    n.inputs["From Min"].default_value = e0; n.inputs["From Max"].default_value = e1
    nt.links.new(x, n.inputs["Value"])
    return n.outputs[0]


CAMO_TONES = ((94, 104, 66), (112, 92, 62), (54, 54, 46))     # vert olive, brun, noir (ternis)
CAMO_SEED = 7.0
# 0.5 : autre motif de camouflage (fonction (node_tree, coordonnées) -> couleur), réglé par une variante du tracteur
# (convoi_tracteur_variantes.otan_nodes) ; None : le motif ci-dessous (0.2.0 à 0.4.0)
CAMO_FN = None
# 0.5 (branche v0.5/remorqueB) : matières peintes de CAMO_FN (seulement si CAMO_FN est réglé) ; peintures de la remorque
# (convoi_remorque.configure) : aussi les petites pièces peintes (od2, béquilles, cage)
CAMO_CATS = {"camo"}


def albedo_nodes(m):
    """Couleur peinte de la matière (passe « albedo ») : motifs procéduraux en coordonnées d'objet (continus d'une
    île d'uv à l'autre)."""
    nt, em = _nodes(m)
    cat = m["cat"]
    base = CATS[cat][1]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    P = tc.outputs["Object"]
    x, y, z = _sep(nt, P)
    col = _c(base)
    if cat in CAMO_CATS and CAMO_FN is not None:
        col = CAMO_FN(nt, P)
    elif cat == "camo":
        n1 = _noise(nt, P, 1.05, 4.0, 0.6, w=CAMO_SEED, distortion=0.18)
        n2 = _noise(nt, P, 1.30, 4.0, 0.6, w=CAMO_SEED + 11.0, distortion=0.18)
        c = _mix(nt, _smooth(nt, 0.485, 0.515, n1), _c(CAMO_TONES[0]), _c(CAMO_TONES[1]))
        col = _mix(nt, _math(nt, "MULTIPLY", _smooth(nt, 0.555, 0.585, n2), 0.95), c, _c(CAMO_TONES[2]))
    elif cat in ("bois", "cale", "bois_c"):
        # planches le long de l'avant (+Y Blender) : bandes en x, joints sombres, teinte par planche
        k = _math(nt, "DIVIDE", x, {"bois": 0.22, "cale": 0.11, "bois_c": 0.21}[cat])
        fr = _math(nt, "FRACT", k)
        fl = _math(nt, "FLOOR", k)
        wn = nt.nodes.new("ShaderNodeTexWhiteNoise"); wn.noise_dimensions = "1D"
        nt.links.new(fl, wn.inputs["W"])
        tint = _math(nt, "ADD", _math(nt, "MULTIPLY", wn.outputs["Value"], 0.24), 0.86)
        grain = _noise(nt, _comb_vec(nt, _math(nt, "MULTIPLY", x, 9.0), _math(nt, "MULTIPLY", y, 0.7), z), 1.0, 4.0, 0.6)
        c = _mix(nt, _math(nt, "MULTIPLY", grain, 0.25), _c(base), _c((150, 122, 88)))
        c = _mix(nt, _math(nt, "SUBTRACT", 1.0, tint), c, _c((50, 40, 30)))
        joint = _math(nt, "LESS_THAN", _math(nt, "ABSOLUTE", _math(nt, "SUBTRACT", fr, 0.5)), 0.455)
        col = _mix(nt, joint, _c((44, 36, 28)), c)
    elif cat == "tole":
        # tôle larmée : petites larmes en quinconce (coordonnées du plan, assez pour une vue de dessus)
        a = _math(nt, "FRACT", _math(nt, "MULTIPLY", _math(nt, "ADD", x, y), 9.0))
        b = _math(nt, "FRACT", _math(nt, "MULTIPLY", _math(nt, "SUBTRACT", x, y), 9.0))
        t1 = _math(nt, "MULTIPLY", _math(nt, "LESS_THAN", _math(nt, "ABSOLUTE", _math(nt, "SUBTRACT", a, 0.5)), 0.10),
                   _math(nt, "LESS_THAN", _math(nt, "ABSOLUTE", _math(nt, "SUBTRACT", b, 0.25)), 0.22))
        t2 = _math(nt, "MULTIPLY", _math(nt, "LESS_THAN", _math(nt, "ABSOLUTE", _math(nt, "SUBTRACT", b, 0.5)), 0.10),
                   _math(nt, "LESS_THAN", _math(nt, "ABSOLUTE", _math(nt, "SUBTRACT", a, 0.75)), 0.22))
        col = _mix(nt, _math(nt, "MAXIMUM", t1, t2), _c(base), _c((132, 132, 124)))
    elif cat == "pneu":
        # sculptures en chevrons sur la bande de roulement (axe de la roue = x Blender)
        ang = _math(nt, "ARCTAN2", z, y)
        k = _math(nt, "FRACT", _math(nt, "ADD", _math(nt, "MULTIPLY", ang, 18.0 / math.pi),
                                         _math(nt, "MULTIPLY", _math(nt, "ABSOLUTE", x), 7.0)))
        col = _mix(nt, _math(nt, "LESS_THAN", k, 0.42), _c(base), _c((30, 30, 28)))
    elif cat == "vitre":
        band = _math(nt, "FRACT", _math(nt, "MULTIPLY", _math(nt, "ADD", _math(nt, "ADD", x, y), _math(nt, "MULTIPLY", z, 0.9)), 1.3))
        streak = _math(nt, "MULTIPLY", _math(nt, "GREATER_THAN", band, 0.78), _math(nt, "LESS_THAN", band, 0.90))
        top = _smooth(nt, 1.5, 2.2, z)
        c = _mix(nt, top, _c((58, 66, 70)), _c((86, 94, 98)))
        col = _mix(nt, _math(nt, "MULTIPLY", streak, 0.30), c, _c((128, 134, 134)))
    elif cat == "bandes":
        k = _math(nt, "FRACT", _math(nt, "DIVIDE", _math(nt, "ADD", x, z), 0.26))
        col = _mix(nt, _math(nt, "LESS_THAN", k, 0.5), _c((182, 176, 158)), _c((116, 48, 40)))
    elif cat == "chaine":
        k = _math(nt, "FRACT", _math(nt, "MULTIPLY", _math(nt, "ADD", _math(nt, "ADD", x, z), y), 22.0))
        col = _mix(nt, _math(nt, "LESS_THAN", k, 0.45), _c((58, 56, 52)), _c((112, 108, 100)))
    elif cat == "od_peint":
        # peinture olive passée par plaques (la cage)
        n1 = _noise(nt, P, 3.0, 3.0, 0.6, w=61.0)
        col = _mix(nt, n1, _c(tuple(v * 0.90 for v in base)), _c(tuple(v * 1.10 for v in base)))
    elif CATS[cat][0] == HOLE_ID:
        # trous : grain fin (le duvet du tissu des chapeaux de la 0.2.1, gardé pour eux)
        fz = _noise(nt, P, 80.0, 2.0, 0.5, w=43.0)
        col = _mix(nt, fz, _c(tuple(v * 0.95 for v in base)), _c(tuple(min(255, v * 1.05) for v in base)))
    em.inputs["Color"].default_value = col if isinstance(col, tuple) else (0, 0, 0, 1)
    if not isinstance(col, tuple):
        nt.links.new(col, em.inputs["Color"])


def _comb_vec(nt, a, b, c):
    n = nt.nodes.new("ShaderNodeCombineXYZ")
    for i, v in enumerate((a, b, c)):
        nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def edge_nodes(m):
    """Passe « edge » : R = arêtes (normale biseautée par le nœud Bevel contre la vraie normale), G = id / 32."""
    nt, em = _nodes(m)
    bev = nt.nodes.new("ShaderNodeBevel"); bev.samples = 8
    bev.inputs["Radius"].default_value = EDGE_R.get(m["cat"], 0.025)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    d = nt.nodes.new("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs[0], d.inputs[0]); nt.links.new(geo.outputs["Normal"], d.inputs[1])
    e = _math(nt, "MULTIPLY", _math(nt, "SUBTRACT", 1.0, d.outputs["Value"]), 6.0, clamp=True)
    nt.links.new(_comb(nt, e, CATS[m["cat"]][0] / 32.0, 0.0), em.inputs["Color"])


def geo_nodes(m):
    """Passe « geo » : R = normale vers le haut (0..1), G = hauteur / 3 cases, B = taches (bruit moyen)."""
    nt, em = _nodes(m)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    flat = nt.nodes.new("ShaderNodeAttribute"); flat.attribute_type = "OBJECT"; flat.attribute_name = "kv_plat"
    hoff = nt.nodes.new("ShaderNodeAttribute"); hoff.attribute_type = "OBJECT"; hoff.attribute_name = "kv_h"
    nz = _math(nt, "MULTIPLY", _sep(nt, geo.outputs["Normal"])[2], _math(nt, "SUBTRACT", 1.0, flat.outputs["Fac"]))
    h = _math(nt, "ADD", _sep(nt, tc.outputs["Object"])[2], hoff.outputs["Fac"])
    blot = _noise(nt, tc.outputs["Object"], 2.3, 2.0, 0.5, w=21.0)
    nt.links.new(_comb(nt, _math(nt, "ADD", _math(nt, "MULTIPLY", nz, 0.5), 0.5), _math(nt, "DIVIDE", h, 3.0), blot),
                 em.inputs["Color"])


def noise_nodes(m):
    """Passe « noise » : R = rouille (bruit), G = projections de boue, B = éclats (bruit fin)."""
    nt, em = _nodes(m)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    P = tc.outputs["Object"]
    x, y, z = _sep(nt, P)
    r = _noise(nt, P, 3.5, 4.0, 0.6, w=33.0)
    sp = _noise(nt, _comb_vec(nt, _math(nt, "MULTIPLY", x, 5.0), _math(nt, "MULTIPLY", y, 5.0), _math(nt, "MULTIPLY", z, 1.6)),
                1.0, 3.0, 0.6, w=41.0)
    ch = _noise(nt, P, 38.0, 2.0, 0.6, w=55.0)
    nt.links.new(_comb(nt, r, sp, ch), em.inputs["Color"])


def mask_nodes(m):
    nt, em = _nodes(m)
    z = m["zone"]
    em.inputs["Color"].default_value = _c(ZONES[z]) if z and z not in ZONES_EXACTES else _c(MASK_BG)


PASSES = {"albedo": albedo_nodes, "edge": edge_nodes, "geo": geo_nodes, "noise": noise_nodes, "mask": mask_nodes}


def set_pass(objs, pname):
    done = set()
    for ob in objs:
        for m in ob.data.materials:
            if m and m.name not in done and "cat" in m:
                PASSES[pname](m); done.add(m.name)


# ------------------------------------------------------------------ dépliage et rangement des uv
def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def unwrap(objs, margin=0.006, angle=60.0, block=None, weights=None, reserve=None):
    """Smart UV Project sur chaque objet, densité égale, puis rangement de toutes les îles dans [0,1]².
    block (0.4.0) : dict(scale=, pad=, at=) : les faces « kv_appui » (béquilles de la remorque) ont leurs îles agrandies
    (scale) et rangées ensemble dans un bloc, avec pad (uv finales) entre elles et autour ; le bloc est rangé comme
    une seule île, puis (at) épinglé à ce coin uv, les autres îles rangées autour. Rend alors {nom de l'objet : coins
    uv du bloc, nombre d'îles, échelle, écart} (pour peindre le fond du bloc : dark_block).
    weights (0.5, variantes du tracteur) : {catégorie : facteur} ; chaque île est mise à l'échelle par le plus grand
    poids de ses faces (« kv_uvk » de la pièce en %, sinon celui de sa matière, sinon 1) avant le rangement : les
    pièces cachées ou sombres prennent moins de texels, les autres plus. 0.6.0 : la clé « _dessous » met aussi à
    l'échelle les îles tournées vers le bas (normale moyenne, pondérée par l'aire, sous -0,6) : la caméra du jeu ne
    les montre jamais.
    reserve (0.6.0, remorque) : rectangle uv (u0, v0, u1, v1) laissé vide, les îles rangées autour (la moitié B y
    prend son carré de la texture de la soucoupe) ; sans block."""
    select_only(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=0.0, area_weight=0.0, correct_aspect=True,
                             scale_to_bounds=False)
    if _strip_seams(objs):
        # pièces fines (barreaux, montants de la cage, 0.2.1) : une seule bande par pièce, au lieu d'une île par
        # face ; sinon les marges entre les îles mangent la texture (densité de la remorque 68 -> 58 px par case)
        bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.0)
        bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    if weights is not None:
        _weight_islands(objs, weights)
    out = None
    if reserve:
        _reserve_pack(objs, reserve, margin)
    elif block:
        out = _block_pack(objs, block["scale"], block["pad"], margin, block.get("at"))
    else:
        bpy.ops.uv.pack_islands(rotate=True, margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")
    return out


def _reserve_pack(objs, rect, margin):
    """En mode édition : une face provisoire épinglée sur rect (uv), toutes les îles rangées autour, puis la face
    enlevée (voir unwrap(reserve=...))."""
    ob = objs[0]
    bm = bmesh.from_edit_mesh(ob.data); uvl = bm.loops.layers.uv.active
    lay = bm.faces.layers.int.get("kv_res") or bm.faces.layers.int.new("kv_res")
    vs = [bm.verts.new((900.0 + a, 900.0 + b, 900.0)) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
    dummy = bm.faces.new(vs)
    dummy[lay] = 1
    u0, v0, u1, v1 = rect
    for lp, uv in zip(dummy.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        lp[uvl].uv = uv
        lp[uvl].pin_uv = True
    for f in bm.faces:
        f.select_set(True)
    bmesh.update_edit_mesh(ob.data)
    ts = bpy.context.scene.tool_settings
    sync = ts.use_uv_select_sync
    ts.use_uv_select_sync = True
    bpy.ops.uv.pack_islands(rotate=True, margin=margin, pin=True, pin_method="LOCKED")
    ts.use_uv_select_sync = sync
    bm = bmesh.from_edit_mesh(ob.data); uvl = bm.loops.layers.uv.active
    lay = bm.faces.layers.int.get("kv_res")
    dummy = next(f for f in bm.faces if f[lay] == 1)
    got = [tuple(round(c, 4) for c in lp[uvl].uv) for lp in dummy.loops]
    want = [tuple(round(c, 4) for c in uv) for uv in ((u0, v0), (u1, v0), (u1, v1), (u0, v1))]
    if got != want:
        raise SystemExit("unwrap(reserve) : le rectangle réservé a bougé au rangement : %s au lieu de %s" % (got, want))
    bmesh.ops.delete(bm, geom=list(dummy.verts), context="VERTS")
    bm.faces.layers.int.remove(lay)
    for lp in (lp for f in bm.faces for lp in f.loops):
        lp[uvl].pin_uv = False
    bmesh.update_edit_mesh(ob.data)
    # contrôle : aucune île dans le rectangle (marge comprise)
    for o in objs:
        bm = bmesh.from_edit_mesh(o.data); uvl = bm.loops.layers.uv.active
        for f in bm.faces:
            for lp in f.loops:
                u, v = lp[uvl].uv
                if u0 + 1e-4 < u < u1 - 1e-4 and v0 + 1e-4 < v < v1 - 1e-4:
                    raise SystemExit("unwrap(reserve) : une île de %s dans le rectangle réservé (%.4f, %.4f)"
                                     % (o.name, u, v))


def _weight_islands(objs, weights):
    """En mode édition : chaque île d'uv mise à l'échelle (autour de son centre) par le poids de ses faces."""
    for ob in objs:
        bm = bmesh.from_edit_mesh(ob.data); uvl = bm.loops.layers.uv.active
        lay = bm.faces.layers.int.get("kv_uvk")
        mats = ob.data.materials
        for grp in _uv_islands(list(bm.faces), uvl):
            ws = []
            for f in grp:
                if lay is not None and f[lay] > 0:
                    ws.append(f[lay] / 100.0)
                else:
                    m = mats[f.material_index] if f.material_index < len(mats) else None
                    ws.append(weights.get(m.get("cat") if m else None, 1.0))
            k = max(ws)
            if "_dessous" in weights:
                a = sum(f.calc_area() for f in grp)
                nzm = sum(f.normal.z * f.calc_area() for f in grp) / a if a > 0 else 0.0
                if nzm < -0.6:
                    k *= weights["_dessous"]
            if abs(k - 1.0) < 1e-6:
                continue
            loops = [lp for f in grp for lp in f.loops]
            cu = sum(lp[uvl].uv.x for lp in loops) / len(loops)
            cv = sum(lp[uvl].uv.y for lp in loops) / len(loops)
            for lp in loops:
                lp[uvl].uv = (cu + (lp[uvl].uv.x - cu) * k, cv + (lp[uvl].uv.y - cv) * k)
        bmesh.update_edit_mesh(ob.data)


def _uv_islands(faces, uvl):
    """Îles d'uv d'une liste de faces bmesh : faces reliées par une arête dont les deux bouts ont les mêmes uv."""
    idx = {f: i for i, f in enumerate(faces)}
    par = list(range(len(faces)))

    def find(i):
        while par[i] != i:
            par[i] = par[par[i]]; i = par[i]
        return i
    for f in faces:
        for lp in f.loops:
            e = lp.edge
            for g in e.link_faces:
                if g is f or g not in idx:
                    continue
                same = True
                for v in e.verts:
                    uf = next(x[uvl].uv for x in f.loops if x.vert is v)
                    ug = next(x[uvl].uv for x in g.loops if x.vert is v)
                    same = same and (uf - ug).length < 1e-6
                if same:
                    par[find(idx[f])] = find(idx[g])
    groups = {}
    for f in faces:
        groups.setdefault(find(idx[f]), []).append(f)
    return list(groups.values())


def _shelf(sizes, pad):
    """Rangement en étagères (îles triées par hauteur) : rend (largeur, hauteur, positions), le plus carré possible."""
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1])
    area = sum((w + pad) * (h + pad) for w, h in sizes)
    best = None
    for k in range(10, 31):
        W = max(max(w for w, _ in sizes) + 2 * pad, math.sqrt(area) * k / 20.0)
        pos, x, y, rh, xm = {}, pad, pad, 0.0, 0.0
        for i in order:
            w, h = sizes[i]
            if x + w + pad > W + 1e-9 and x > pad:
                x, y, rh = pad, y + rh + pad, 0.0
            pos[i] = (x, y)
            x += w + pad; rh = max(rh, h); xm = max(xm, x)
        bw, bh = xm, y + rh + pad
        if best is None or max(bw, bh) < max(best[0], best[1]):
            best = (bw, bh, pos)
    return best


def _block_pack(objs, scale, pad, margin, at=None):
    """En mode édition, après average_islands_scale : voir unwrap(block=...)."""
    # surface uv de toutes les îles (pour estimer l'échelle finale du rangement, donc l'écart pad avant rangement)
    tot = 0.0
    for ob in objs:
        bm = bmesh.from_edit_mesh(ob.data); uvl = bm.loops.layers.uv.active
        for f in bm.faces:
            pts = [lp[uvl].uv for lp in f.loops]
            tot += abs(sum(pts[i].x * pts[(i + 1) % len(pts)].y - pts[(i + 1) % len(pts)].x * pts[i].y
                           for i in range(len(pts)))) / 2
    plans = {}
    for ob in objs:
        bm = bmesh.from_edit_mesh(ob.data); uvl = bm.loops.layers.uv.active
        lay = bm.faces.layers.int.get("kv_appui")
        if lay is None:
            continue
        faces = [f for f in bm.faces if f[lay] == 1]
        isl = []
        for grp in _uv_islands(faces, uvl):
            loops = [lp for f in grp for lp in f.loops]
            mu = min(lp[uvl].uv.x for lp in loops); mv = min(lp[uvl].uv.y for lp in loops)
            for lp in loops:
                lp[uvl].uv = ((lp[uvl].uv.x - mu) * scale, (lp[uvl].uv.y - mv) * scale)
            w = max(lp[uvl].uv.x for lp in loops); h = max(lp[uvl].uv.y for lp in loops)
            if h > w:                                   # îles debout couchées : bloc plus compact
                for lp in loops:
                    lp[uvl].uv = (h - lp[uvl].uv.y, lp[uvl].uv.x)
                w, h = h, w
            isl.append((w, h, loops))
        sup_area = sum(w * h for w, h, _ in isl) * (1.0 - 1.0 / (scale * scale))   # surface ajoutée (environ)
        s_est = math.sqrt(0.80 / (tot + sup_area))      # échelle probable du rangement (îles ~80 % du carré)
        p = pad / s_est
        for _ in range(2):
            bw, bh, pos = _shelf([(w, h) for w, h, _ in isl], p)
            s_est = math.sqrt(0.80 / (tot + bw * bh))
            p = pad / s_est
        bw, bh, pos = _shelf([(w, h) for w, h, _ in isl], p)
        for i, (w, h, loops) in enumerate(isl):
            x, y = pos[i]
            for lp in loops:
                lp[uvl].uv = (lp[uvl].uv.x + x, lp[uvl].uv.y + y)
        # le bloc, représenté par une face provisoire (rectangle bw x bh) rangée avec les autres îles
        vs = [bm.verts.new((500.0 + a, 500.0 + b, 500.0)) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
        dummy = bm.faces.new(vs)
        dummy[lay] = 2
        for lp, uv in zip(dummy.loops, ((0, 0), (bw, 0), (bw, bh), (0, bh))):
            lp[uvl].uv = uv
        for f in bm.faces:
            f.select_set(f[lay] != 1)
        bmesh.update_edit_mesh(ob.data)
        plans[ob.name] = (bw, bh, len(isl))
    # sélection uv = sélection du maillage (réglage par défaut de Blender 5) : les faces des béquilles, désélectionnées,
    # ne sont pas rangées (un uv.select_all les reprendrait)
    ts = bpy.context.scene.tool_settings
    sync = ts.use_uv_select_sync
    ts.use_uv_select_sync = True
    bpy.ops.uv.pack_islands(rotate=True, margin=margin)
    if at is not None:
        # 2e rangement : le bloc, à sa taille du 1er rangement, est épinglé au coin « at » et les autres îles se rangent
        # autour (0.4.0 : la rouille Veh_Rust du shader suit les mêmes uv ; à ce coin elle est nulle)
        for ob in objs:
            if ob.name not in plans:
                continue
            bw, bh, n = plans[ob.name]
            bm = bmesh.from_edit_mesh(ob.data); uvl = bm.loops.layers.uv.active
            lay = bm.faces.layers.int.get("kv_appui")
            dummy = next(f for f in bm.faces if f[lay] == 2)
            q = [lp[uvl].uv.copy() for lp in dummy.loops]
            k = (q[1] - q[0]).length / bw                # échelle du 1er rangement
            for lp, uv in zip(dummy.loops, ((0, 0), (bw, 0), (bw, bh), (0, bh))):
                lp[uvl].uv = (at[0] + uv[0] * k, at[1] + uv[1] * k)
                lp[uvl].pin_uv = True
            bmesh.update_edit_mesh(ob.data)
        bpy.ops.uv.pack_islands(rotate=True, margin=margin, pin=True, pin_method="LOCKED")
    ts.use_uv_select_sync = sync
    out = {}
    for ob in objs:
        if ob.name not in plans:
            continue
        bw, bh, n = plans[ob.name]
        bm = bmesh.from_edit_mesh(ob.data); uvl = bm.loops.layers.uv.active
        lay = bm.faces.layers.int.get("kv_appui")
        dummy = next(f for f in bm.faces if f[lay] == 2)
        q = [lp[uvl].uv.copy() for lp in dummy.loops]        # coins (0,0), (bw,0), (bw,bh), (0,bh) après rangement
        ex, ey = (q[1] - q[0]) / bw, (q[3] - q[0]) / bh
        for f in bm.faces:
            if f[lay] == 1:
                for lp in f.loops:
                    u, v = lp[uvl].uv.x, lp[uvl].uv.y
                    lp[uvl].uv = q[0] + ex * u + ey * v
        bmesh.ops.delete(bm, geom=list(dummy.verts), context="VERTS")
        for f in bm.faces:
            f.select_set(True)
        bmesh.update_edit_mesh(ob.data)
        out[ob.name] = {"coins": [tuple(c) for c in q], "iles": n, "echelle": ex.length,
                        "pad_uv": pad / s_est * ex.length}
    return out


def _strip_seams(objs):
    """En mode édition : sélectionne les faces « kv_bande » et met une couture sur une arête longue de chaque pièce
    (la boucle de faces se déplie alors en une bande). Rend le nombre de pièces."""
    n = 0
    for ob in objs:
        bm = bmesh.from_edit_mesh(ob.data)
        lay = bm.faces.layers.int.get("kv_bande")
        for f in bm.faces:
            f.select_set(False)
        if lay is None:
            bmesh.update_edit_mesh(ob.data)
            continue
        todo = {f for f in bm.faces if f[lay]}
        while todo:
            comp, stack = set(), [todo.pop()]
            while stack:
                f = stack.pop(); comp.add(f)
                for e in f.edges:
                    for g in e.link_faces:
                        if g in todo:
                            todo.discard(g); stack.append(g)
            inner = [e for f in comp for e in f.edges if all(g in comp for g in e.link_faces) and len(e.link_faces) == 2]
            if inner and len(set(inner)) >= len(comp):
                # boucle fermée (tube) : une couture l'ouvre ; une bande ouverte (0.4.0 : tube en U, bande de roulement
                # sans face du dessous) se déplie déjà telle quelle
                max(inner, key=lambda e: e.calc_length()).seam = True
            for f in comp:
                f.select_set(True)
            n += 1
        bmesh.update_edit_mesh(ob.data)
    return n


def raster_uv(tris, W, H):
    """Masque (H x W, ligne 0 = bas : v = 0, comme Blender) des triangles uv donnés ([(3 points uv)])."""
    m = np.zeros((H, W), bool)
    for P3 in tris:
        xs = [p[0] * W for p in P3]; ys = [p[1] * H for p in P3]
        d = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
        if abs(d) < 1e-12:
            continue
        x0, x1 = max(0, int(math.floor(min(xs)))), min(W - 1, int(math.ceil(max(xs))))
        y0, y1 = max(0, int(math.floor(min(ys)))), min(H - 1, int(math.ceil(max(ys))))
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        l1 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / d
        l2 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / d
        e = -0.02
        m[y0:y1 + 1, x0:x1 + 1] |= (l1 >= e) & (l2 >= e) & (1 - l1 - l2 >= e)
    return m


def dilate(m, k):
    for _ in range(k):
        o = m.copy()
        o[1:] |= m[:-1]; o[:-1] |= m[1:]; o[:, 1:] |= m[:, :-1]; o[:, :-1] |= m[:, 1:]
        m = o
    return m


def dark_block(c, coins, tris, col=(34, 33, 31), keep=2, seed=5):
    """0.4.0 : fond sombre du bloc des béquilles (unwrap(block=...)) : dans le bloc, hors des îles (élargies de keep
    px, qui gardent leur marge cuite), la couleur du caoutchouc. Les îles sombres gardent ainsi leur couleur aux
    niveaux de mipmap (texture réduite) au lieu de prendre celle des îles voisines. c : (h, w, 3) 0-255, ligne 0 = bas."""
    h, w = c.shape[:2]
    q = coins
    region = dilate(raster_uv([(q[0], q[1], q[2]), (q[0], q[2], q[3])], w, h), 1)
    cov = dilate(raster_uv(tris, w, h), keep)
    fill = region & ~cov
    rng = np.random.default_rng(seed)
    g = (rng.random((h, w), dtype=np.float32) - 0.5) * 8.0
    out = c.copy()
    out[fill] = np.asarray(col, np.float32)[None, :] + g[fill][:, None]
    return out, int(fill.sum()), int(region.sum())


# ------------------------------------------------------------------ cuisson
def setup_cycles(samples=64):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = "METAL"; p.get_devices()
        for d in p.devices:
            d.use = True
        sc.cycles.device = "GPU"
    except Exception:
        sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    if sc.world is None:
        sc.world = bpy.data.worlds.new("monde")
    sc.world.light_settings.distance = 0.6


def bake_target(ob, img):
    """Matière de cuisson de l'objet léger : un nœud image actif (cible de la cuisson)."""
    m = bpy.data.materials.get("cuisson") or bpy.data.materials.new("cuisson")
    m.use_nodes = True
    nt = m.node_tree
    node = nt.nodes.get("cible") or nt.nodes.new("ShaderNodeTexImage")
    node.name = "cible"; node.image = img
    nt.nodes.active = node
    ob.data.materials.clear(); ob.data.materials.append(m)


def new_float_image(name, w, h):
    img = bpy.data.images.get(name)
    if img:
        bpy.data.images.remove(img)
    img = bpy.data.images.new(name, w, h, alpha=True, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    return img


def bake(low, highs, ptype, img, samples, extrusion=0.035, ray=0.14, margin=16):
    bake_target(low, img)
    bpy.context.scene.cycles.samples = samples
    select_only(list(highs) + [low], active=low)
    bpy.ops.object.bake(type=ptype, use_selected_to_active=True, cage_extrusion=extrusion, max_ray_distance=ray,
                        margin=margin, margin_type="EXTEND", use_clear=True, target="IMAGE_TEXTURES")
    return img_to_np(img)


def img_to_np(img):
    w, h = img.size
    a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(h, w, 4)          # ligne 0 = bas de l'image (v = 0)


def save_blend(path):
    """Enregistre le .blend (compressé, chemins relatifs, sans copie .blend1) sans dossier personnel dedans.

    L'interface de départ de Blender (--factory-startup) a un navigateur de fichiers dans l'atelier « Shading » ; son
    dossier est celui de l'utilisateur, et Blender l'écrit dans le .blend (vu le 19/12/2026 : le chemin du dossier
    personnel dans les .blend du dépôt depuis la 0.2). Le champ est un tampon de taille fixe : une chaîne plus courte
    laisse la fin de l'ancienne derrière son zéro ; on l'écrase d'abord en entier, puis on le vide.
    """
    for sc in bpy.data.screens:
        for a in sc.areas:
            for sp in a.spaces:
                if sp.type == "FILE_BROWSER" and sp.params:
                    sp.params.directory = b"/" * 1000
                    sp.params.directory = b"//"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=path, compress=True, relative_remap=True)


def save_png(arr, path, alpha=False):
    """arr : (h, w, 3|4) en 0-255, ligne 0 = bas (v = 0) comme Blender. Écrit un PNG 8 bits exact."""
    h, w = arr.shape[:2]
    a = np.clip(np.round(arr), 0, 255).astype(np.float32) / 255.0
    if a.shape[2] == 3:
        a = np.concatenate([a, np.ones((h, w, 1), np.float32)], axis=2)
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=alpha)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(a.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    if alpha:
        img.alpha_mode = "STRAIGHT"
    bpy.context.scene.render.image_settings.color_mode = "RGBA" if alpha else "RGB"
    img.save()
    bpy.data.images.remove(img)


def down2(a):
    """Réduction par 2 (moyenne de 2 x 2)."""
    h, w = a.shape[:2]
    return a.reshape(h // 2, 2, w // 2, 2, -1).mean(axis=(1, 3))


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mixc(c, col, k):
    k = k[..., None] if np.ndim(k) == 2 else k
    return c + (np.asarray(col, np.float32) - c) * k


# ------------------------------------------------------------------ peinture (style du jeu, style-pz.md § 5)
CARC_LUM = 0.82        # 0.5 : peinture CARC de la remorque (carc_ids) : même luminance que le tracteur B (mesurée)


def paint(P, seed=7, dirt=0.75, rust=0.35, wear=1.0, dust_top=0.14, carc_ids=()):
    """Compose la peinture à partir des passes cuites (tableaux h x w) : albedo, ao, edge, geo, noise.
    Lumière peinte, AO, taches, usure des arêtes, éclats, rouille, boue en bas, poussière dessus. Rend 0-255.
    carc_ids (0.5, peintures de la remorque assorties au tracteur B) : ids peints en CARC mate, traités comme la
    peinture d'époque du tracteur (convoi_tracteur_variantes.paint_fini, otan) : usure des arêtes 0,45 au lieu de 0,6,
    éclats sombres (apprêt), voile de poussière sur toute la peinture, plus de poussière dessus ; teinte assombrie
    (CARC_LUM) pour retrouver celle du tracteur B à la même hauteur (paint_fini éclaire moins). Vide : inchangé."""
    c = P["albedo"][..., :3] * 255.0
    ao = P["ao"][..., 0]
    edge = P["edge"][..., 0]
    cid = np.round(P["edge"][..., 1] * 32).astype(int)
    nz = P["geo"][..., 0] * 2 - 1
    h = P["geo"][..., 1] * 3.0
    blot = P["geo"][..., 2]
    rn, sp, chn = P["noise"][..., 0], P["noise"][..., 1], P["noise"][..., 2]
    painted = np.isin(cid, list(PAINTED_IDS))
    glass = np.isin(cid, [CATS["vitre"][0], CATS["phare"][0], CATS["ambre"][0], CATS["feu"][0]])
    metal = np.isin(cid, [CATS["acier"][0], CATS["acier2"][0], CATS["chaine"][0], HUB_ID])
    rubber = np.isin(cid, [CATS["pneu"][0], CATS["noir"][0], SOLID_ID])
    # 0.4.0 : roues pleines des béquilles (caoutchouc, moyeux) : pas de boue, peu de poussière. La boue sur le
    # caoutchouc (jusqu'à 68 % sous y 0,12) faisait la roue de support beige en jeu (avec la rouille Veh_Rust du
    # shader et la texture vue en 512 x 256 : maxVehicleTextureSize)
    solid = np.isin(cid, SOLID_IDS)
    wood = np.isin(cid, [CATS["bois"][0], CATS["cale"][0]])
    soft = np.isin(cid, CARGO_IDS)                         # 14/12/2026 : le chargement : ni rouille, ni éclats, ni boue
    hole = cid == HOLE_ID
    vertical = np.abs(nz) < 0.6
    up = nz >= 0.6
    # lumière peinte : dessus +8 %, dessous -22 %, côtés plus clairs en haut
    light = np.where(vertical, 0.97 + 0.10 * smooth(0.1, 2.2, h), np.where(up, 1.12, 0.80))
    c = c * light[..., None]
    carc = np.isin(cid, list(carc_ids)) if carc_ids else None
    if carc is not None:
        c = np.where(carc[..., None], c * CARC_LUM, c)
    # occlusion ambiante cuite : creux -25 à -40 %, jamais noir
    c = c * (0.64 + 0.36 * np.clip(ao, 0, 1) ** 1.2)[..., None]
    # taches à moyenne échelle (plus douces sur le feutre et le tissu)
    sb = smooth(0.3, 0.7, blot)
    c = c * np.where(soft, 0.95 + 0.10 * sb, 0.90 + 0.24 * sb)[..., None]
    convex = edge * smooth(0.55, 0.9, ao)
    # usure des arêtes : peinture claire et métal qui se voit
    k = np.clip(convex * 1.7, 0, 1) * 0.6 * wear
    if carc is not None:
        k = np.where(carc, k * 0.75, k)
    c = np.where(painted[..., None], mixc(c, (150, 146, 132), k), c)
    c = np.where((metal | rubber)[..., None], mixc(c, (128, 124, 116), np.clip(convex, 0, 1) * 0.28), c)
    c = np.where(felt[..., None], mixc(c, np.clip(c * 1.22, 0, 255), np.clip(convex, 0, 1) * 0.35), c)   # feutre râpé
    # éclats de peinture (apprêt et métal) près des arêtes
    chip = (chn > 0.66) & (convex > 0.12) & painted
    if carc is not None:
        chip = chip & ~carc
        ccarc = (chn > 0.70) & (convex > 0.10) & carc
        c = np.where(ccarc[..., None], mixc(c, (82, 80, 68), np.full(cid.shape, 0.6, np.float32)), c)
    c = np.where(chip[..., None], mixc(c, (104, 100, 92), np.full(cid.shape, 0.6, np.float32)), c)
    # rouille : plus en bas et sur l'acier nu
    lowk = 1.0 - smooth(0.3, 1.6, h)
    thr = 0.66 - 0.10 * rust * lowk - np.where(metal, 0.06, 0.0)
    rk = np.clip((rn - thr) * 3.0, 0, 0.6) * rust * (0.5 + lowk) * (~glass) * (~rubber) * (~wood) * (~soft) * (~hole)
    rk = rk + np.clip(convex, 0, 1) * 0.25 * rust * lowk * painted
    c = mixc(c, (112, 72, 48), np.clip(rk, 0, 0.7))
    # boue sur le tiers bas, projections ; poussière sur le dessus
    kd = smooth(1.05, 0.12, h) * dirt * (0.45 + 0.75 * sp) * (~up) * (~soft) * np.where(solid, 0.0, 1.0)
    c = mixc(c, (98, 84, 63), np.clip(kd, 0, 1) * 0.75 * np.where(glass, 0.5, 1.0))
    if carc is not None:
        # CARC mate : un voile de poussière sur toute la peinture, plus fort en bas et sur le dessus (paint_fini)
        film = (0.10 + 0.10 * smooth(1.3, 0.2, h) + np.where(up, 0.08, 0.0)) * carc
        c = mixc(c, (128, 118, 96), film)
        dust_top = np.where(carc, 0.24, dust_top)
    dk = np.where(glass, 0.6, 1.0) * np.where(soft, 0.7, 1.0) * np.where(hole, 0.0, 1.0) * np.where(solid, 0.25, 1.0)
    c = np.where(up[..., None], mixc(c, (128, 118, 96), dust_top * (0.6 + 0.6 * blot) * dk), c)
    return c


def grain(c, seed=991, amp=5.0):
    rng = np.random.default_rng(seed)
    g = (rng.random(c.shape[:2], dtype=np.float32) - 0.5) * 2 * amp
    out = c + g[..., None] * np.array([1.0, 1.0, 0.9], np.float32)
    return np.clip(out, 0, 255)


def snap_mask(m):
    """Chaque pixel du masque -> la couleur de zone la plus proche (ou le fond), valeurs exactes."""
    cols = np.array([MASK_BG] + [v for k, v in ZONES.items() if k not in ZONES_EXACTES], np.float32)
    d = ((m[..., None, :3] * 255.0 - cols[None, None]) ** 2).sum(-1)
    return cols[d.argmin(-1)]


def lights_from_mask(mask):
    """Texture des feux : couleur allumée sur les zones de feux, transparent ailleurs."""
    h, w = mask.shape[:2]
    out = np.zeros((h, w, 4), np.float32)
    for key, col in ZONES.items():
        kind = key.split("_")[0]
        if kind not in LIT:
            continue
        sel = np.all(mask == np.array(col, np.float32), axis=-1)
        out[sel] = list(LIT[kind]) + [255]
    return out


# ------------------------------------------------------------------ export FBX (réglages du calibrage)
EXPORT = dict(axis_forward="-Z", axis_up="Y", bake_space_transform=True, apply_scale_options="FBX_SCALE_UNITS",
              apply_unit_scale=True, global_scale=1.0, object_types={"MESH"}, use_mesh_modifiers=True,
              mesh_smooth_type="OFF", use_triangles=True, add_leaf_bones=False, bake_anim=False, path_mode="STRIP",
              embed_textures=False, use_custom_props=False, use_selection=True)
# 14/12/2026 : FBX animé (essieux qui tournent en boucle, convoi.export_essieu_anime) : mêmes axes et même échelle que
# les modèles statiques (le maillage tombe aux mêmes coordonnées que celui de l'essieu), plus le squelette (nœud
# racine « Null », sans os de bout) et une seule pile d'animation, cuite image par image, sans simplification
EXPORT_ANIM = dict(EXPORT, object_types={"MESH", "ARMATURE"}, bake_anim=True, bake_anim_use_all_bones=True,
                   bake_anim_use_nla_strips=False, bake_anim_use_all_actions=False,
                   bake_anim_force_startend_keying=True, bake_anim_step=1.0, bake_anim_simplify_factor=0.0,
                   armature_nodetype="NULL", use_armature_deform_only=True, primary_bone_axis="Y",
                   secondary_bone_axis="X")


def export_fbx(ob, path, matname, uv_sets=1, uv1=None):
    """Un fichier = un maillage, une matière, triangulé ; une couche d'uv (caisse, shader vehicle) ou deux couches
    identiques (uv_sets=2 : roues et essieux, shader vehiclewheel).
    uv1 (16/12/2026, chantier P2) : nom d'une couche d'uv de l'objet gardée comme 2e couche du fichier (caisses au
    shader vehicle_multiuv : rouille, bosses et sang lus sur la couche 1, convoi_uv_degats.py) ; la 1re reste l'atlas.

    0.4.0, pneus camouflés en jeu (essai du 03/12/2026) : un FBX statique est chargé avec les attributs 0 position,
    1 normale, 2 + k couche d'uv k, sans tangente (ImportedStaticMesh.processAiScene @35-95, @276-339) ; le shader
    vehiclewheel statique lit ses uv à l'attribut 3 (media/shaders/vehiclewheel_static.vert : « location = 2 is
    tangent », fait pour les roues vanilla en .txt : position, normale, tangente, uv, VertexBufferObject.<init>
    @42-87). Avec une seule couche, l'attribut 3 n'est pas dans notre tampon : il garde le pointeur du dernier modèle
    dessiné qui l'avait (VertexBufferObject.BeginDraw active 0..n-1, FinishDraw ne coupe que les os) et le pneu prend
    des morceaux au hasard de l'atlas (rayures de camouflage, de vitre). La 2e couche, copie de la 1re, tombe à
    l'attribut 3. Les 121 FBX de véhicules vanilla sur 146 ont aussi deux couches d'uv."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    m = bpy.data.materials.get(matname) or bpy.data.materials.new(matname)
    me.materials.clear(); me.materials.append(m)
    for p in me.polygons:
        p.material_index = 0
    if uv1 is not None and uv1 not in me.uv_layers:
        raise SystemExit("export_fbx : %s n'a pas de couche d'uv %s" % (ob.name, uv1))
    for nom in [l.name for l in me.uv_layers][1:]:
        if nom != uv1:
            me.uv_layers.remove(me.uv_layers[nom])
    me.uv_layers.active_index = 0
    me.uv_layers[0].active_render = True
    if uv_sets == 2:
        me.uv_layers.new(name="UVMap_vehiclewheel", do_init=True)     # copie de la couche 0
        me.uv_layers.active_index = 0
        me.uv_layers[0].active_render = True
    select_only([ob])
    bpy.ops.export_scene.fbx(filepath=path, **EXPORT)
    return len(me.polygons)
