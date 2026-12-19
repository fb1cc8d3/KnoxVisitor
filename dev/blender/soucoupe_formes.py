"""Formes de la soucoupe V2 « La Brisée », version « Sous la bâche », refaite dans Blender (Knox Visitor 0.2.0).

Importé par soucoupe.py (lancé par Blender). Tout est construit par script, depuis zéro, deux fois : le modèle du jeu
(léger) et le modèle détaillé (plus de segments, biseaux, bosses) qui ne sert qu'à la cuisson des textures.

Repère des moitiés (Blender, en mètres) : axe de la soucoupe = Z, équateur à z = 0, cassure le long de X.
La moitié A (grande moitié, dôme fendu) garde y < f(x) (son corps est vers -Y, sa cassure regarde +Y) ; la moitié B
garde y > f(x) (corps vers +Y, cassure vers -Y). Les deux moitiés viennent de la même coque coupée par la même
ligne : leurs bords se répondent. Mesures de la coque : celles de la V2 (make_saucer.py, PROF_*), 6,1 m de diamètre.

Ce qui rend la cassure lisible depuis la caméra du jeu, dans les quatre rotations du site :
  - la peau du dessus est arrachée sur une bande de 0,3 à 0,8 m le long de la cassure : de haut, on voit la
    structure (membrures, pont, anneau de cuivre, bobines, câbles), même quand la cassure tourne le dos à la caméra ;
  - lèvres de tôle déchirée et deux ou trois plaques retroussées le long de la bande (silhouette dentelée) ;
  - dôme de A brisé : verre en dents de scie, armature tordue, cabine ouverte vue de dessus ; chicot sur B ;
  - épaisseur de la tôle visible sur chaque bord déchiré (matière « tranche »).
"""
import math, random
import bpy, bmesh
from mathutils import Vector, Matrix

TAU = 2 * math.pi

# version de l'ovni (page de choix du 19/12/2026, soucoupe.py --ovni=, le joueur a choisi C) : "0" la soucoupe de la
# 0.6.9 ; "A" « Nette » (même modèle, peinture seule : joints, hublots remontés, bobines) ; "B" « Lisible » (A, plus
# anneaux de tôle plus sombres vers le bord, bord gris acier, hublots cerclés, cordons de soudure, rivets, spires des
# bobines : modèle détaillé, cuits dans la texture) ; "C" « Inventoriée » (B, plus ce que l'armée a fait sur l'épave :
# numéros au pochoir, étiquettes, panneau découpé pour analyse, cordon sur piquets autour de A)
OVNI = "C"


def detaillee():
    return OVNI in ("B", "C")


def inventoriee():
    return OVNI == "C"


def boss(x, y, seed):
    """Bosses et coups des peaux du modèle détaillé (soucoupe.bosses) : décalage le long de la normale, en mètres.
    Les détails posés sur la peau (rivets, soudures, cadres, pochoirs) suivent le même décalage."""
    n = math.sin(x * 2.3 + seed) * math.sin(y * 2.9 - seed) + 0.5 * math.sin(x * 6.1 + y * 5.3 + 2 * seed)
    return 0.007 * n

# ------------------------------------------------------------------ profils (r, z) de la coque, en mètres
TOP = [(1.30, 0.77), (1.65, 0.71), (2.10, 0.60), (2.55, 0.46), (2.92, 0.30), (3.005, 0.28), (2.99, 0.225), (3.05, 0.0)]
BOT = [(3.05, 0.0), (2.99, -0.225), (3.005, -0.28), (2.92, -0.30), (2.55, -0.47), (2.05, -0.60), (1.45, -0.69),
       (0.85, -0.74), (0.42, -0.77), (0.0, -0.78)]
DOME = [(1.22, 0.74), (1.25, 0.92), (1.21, 1.13), (1.08, 1.36), (0.86, 1.60), (0.58, 1.83), (0.30, 2.02),
        (0.10, 2.14), (0.0, 2.17)]
COLLAR = [(1.40, 0.70), (1.41, 0.80), (1.33, 0.875), (1.22, 0.89)]
DECK_Z = -0.40
CABIN_Z = 0.77
HULL_R = 3.05


def prof_z(prof, r):
    """z du profil au rayon r (profil à r décroissant ou croissant)."""
    pts = sorted(prof, key=lambda p: p[0])
    if r <= pts[0][0]:
        return pts[0][1]
    for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
        if r0 <= r <= r1:
            t = (r - r0) / ((r1 - r0) or 1.0)
            return z0 + (z1 - z0) * t
    return pts[-1][1]


def z_top(r):
    return prof_z([p for p in TOP[:5]], r) if r <= 2.92 else 0.30


def z_bot(r):
    return prof_z([p for p in BOT[3:]], r) if r <= 2.92 else -0.30


def resample(prof, step):
    """Profil rééchantillonné (pas maximal step) : le modèle détaillé a des courbes plus fines."""
    out = [prof[0]]
    for a, b in zip(prof, prof[1:]):
        n = max(1, int(math.ceil(math.dist(a, b) / step)))
        for k in range(1, n + 1):
            t = k / n
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


# ------------------------------------------------------------------ bruit et lignes de cassure
def vnoise1(x, seed):
    """Bruit de valeur 1D lissé (0..1), sans aléatoire caché : même résultat à chaque lancement."""
    def h(i):
        n = (i * 374761393 + seed * 668265263) & 0xFFFFFFFF
        n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0
    i = math.floor(x); f = x - i
    f = f * f * (3 - 2 * f)
    return h(i) + (h(i + 1) - h(i)) * f


def fracture_line(seed=11):
    """Ligne de la cassure (plan x, y), de x = -4,2 à 4,2 : grande courbe en S + dents irrégulières (5 à 35 cm)."""
    rng = random.Random(seed)
    pts = []
    x = -4.2
    k = 0
    while x < 4.2:
        y = 0.10 + 0.20 * math.sin(0.85 * x + 0.6) + 0.07 * math.sin(2.1 * x + 2.0)
        amp = rng.uniform(0.04, 0.17)
        if k % 2:
            amp = -amp
        if abs(x - 1.15) < 0.25:
            amp += 0.30                 # une grande dent de B qui mord dans A (B reste dans la largeur du convoi)
        if abs(x + 1.75) < 0.22:
            amp += 0.26                 # et une dent de A dans B
        pts.append((x, y + amp))
        x += rng.uniform(0.16, 0.34)
        k += 1
    pts.append((4.2, pts[-1][1]))
    return pts


def band_line(base, side, seed, wmin=0.34, wmax=1.05):
    """Bord de la peau du dessus, arrachée sur une bande le long de la cassure (vers le corps de la moitié).
    side = -1 (A, corps vers -Y) ou +1 (B)."""
    rng = random.Random(seed)
    out = []
    x = base[0][0]
    k = 0
    while x < base[-1][0]:
        y0 = line_y(base, x)
        w = wmin + (wmax - wmin) * vnoise1(x * 0.9 + 3.0, seed)
        r = abs(x)
        if r > 2.3:
            w *= max(0.30, 1.0 - (r - 2.3) / 0.8)     # la bande se resserre au bord (le bourrelet tient mieux)
        t = rng.uniform(0.02, 0.11) * (1 if k % 2 else -1)
        out.append((x, y0 + side * (w + t)))           # vers le corps de la moitié (A : y < f ; B : y > f)
        x += rng.uniform(0.12, 0.26)
        k += 1
    out.append((base[-1][0], line_y(base, base[-1][0]) + side * wmin))
    return out


def line_y(line, x):
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / ((x1 - x0) or 1.0)
            return y0 + (y1 - y0) * t
    return line[0][1] if x < line[0][0] else line[-1][1]


def offset_line(line, dy):
    return [(x, y + dy) for x, y in line]


# ------------------------------------------------------------------ objets Blender
def link(ob, coll):
    coll.objects.link(ob)
    return ob


def new_object(name, bm, coll, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    for m in mats:
        ob.data.materials.append(material(m))
    return link(ob, coll)


def material(cat):
    m = bpy.data.materials.get(cat)
    if m is None:
        m = bpy.data.materials.new(cat)
        m["cat"] = cat
    return m


def orient(bm, faces, out_fn):
    """Tourne chaque face vers l'extérieur donné par out_fn(centre) -> vecteur."""
    for f in faces:
        c = f.calc_center_median()
        if f.normal.length < 1e-12:
            f.normal_update()
        if f.normal.dot(Vector(out_fn(c))) < 0:
            f.normal_flip()


def revolve(bm, prof, nseg, a0=0.0, a1=TAU, mat=0, out_fn=None, phase=0.0):
    """Surface de révolution autour de Z ; prof = [(r, z)]. Renvoie les faces."""
    closed = abs((a1 - a0) - TAU) < 1e-9
    nang = nseg if closed else nseg + 1
    angs = [a0 + (a1 - a0) * (k + phase) / nseg for k in range(nang)]
    rings = []
    for r, z in prof:
        if r < 1e-9:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v] * nang)
        else:
            rings.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for a in angs])
    faces = []
    for i in range(len(prof) - 1):
        A, B = rings[i], rings[i + 1]
        for k in range(nseg):
            k1 = (k + 1) % nang if closed else k + 1
            vs = [A[k], A[k1], B[k1], B[k]]
            uniq = []
            for v in vs:
                if v not in uniq:
                    uniq.append(v)
            if len(uniq) < 3:
                continue
            f = bm.faces.new(uniq)
            f.material_index = mat
            faces.append(f)
    if out_fn:
        orient(bm, faces, out_fn)
    return faces


def apply_modifiers(ob):
    """Applique la pile de modificateurs (maillage évalué)."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    me.name = old.name
    bpy.data.meshes.remove(old)
    return ob


def prune(ob, fn):
    """Enlève les faces que la caméra du jeu ne voit jamais (fn(face) vrai) : elle regarde toujours d'en haut, à 30°."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bm.normal_update()
    dead = [f for f in bm.faces if fn(f)]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(ob.data); bm.free()
    return ob


def solidify(ob, thick, offset=-1.0, rim=True):
    m = ob.modifiers.new("epaisseur", "SOLIDIFY")
    m.thickness = thick; m.offset = offset; m.use_even_offset = True; m.use_rim = rim
    m.material_offset = 1; m.material_offset_rim = 2
    return apply_modifiers(ob)


def boolean(ob, cutter, op="DIFFERENCE"):
    m = ob.modifiers.new("coupe", "BOOLEAN")
    m.object = cutter; m.operation = op; m.solver = "EXACT"; m.use_hole_tolerant = True
    return apply_modifiers(ob)


def prism(name, poly_lo, poly_hi, zlo, zhi, coll, mat="tranche"):
    """Solide fermé entre le polygone poly_lo (à z = zlo) et poly_hi (à z = zhi), même nombre de points."""
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, zlo)) for x, y in poly_lo]
    hi = [bm.verts.new((x, y, zhi)) for x, y in poly_hi]
    bm.faces.new(lo[::-1]); bm.faces.new(hi)
    n = len(lo)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([lo[i], lo[j], hi[j], hi[i]])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    ob = new_object(name, bm, coll, [mat])
    ob.hide_render = True
    return ob


def cutter_beyond(name, line, side, coll, line_hi=None, zlo=-2.5, zhi=4.0):
    """Découpeur : tout ce qui est au-delà de la ligne, du côté side (+1 : y > ligne ; -1 : y < ligne)."""
    far = 7.0 * side

    def poly(l):
        p = list(l) + [(l[-1][0], far), (l[0][0], far)]
        if side < 0:
            p = p[::-1]
        return p
    return prism(name, poly(line), poly(line_hi or line), zlo, zhi, coll)


# ------------------------------------------------------------------ petites pièces
def tube(bm, path, r, n, mat, caps=True):
    """Tube le long de path (câble, corde, armature) ; faces vers l'extérieur."""
    faces = []
    rings = []
    for i, p in enumerate(path):
        p = Vector(p)
        a = Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])
        a.normalize()
        ref = Vector((0, 0, 1)) if abs(a.z) < 0.9 else Vector((1, 0, 0))
        u = a.cross(ref).normalized(); v = a.cross(u).normalized()
        rings.append([bm.verts.new(p + (u * math.cos(TAU * k / n) + v * math.sin(TAU * k / n)) * r) for k in range(n)])
    for i in range(len(rings) - 1):
        A, B = rings[i], rings[i + 1]
        c = (Vector(path[i]) + Vector(path[i + 1])) / 2
        for k in range(n):
            f = bm.faces.new([A[k], A[(k + 1) % n], B[(k + 1) % n], B[k]])
            f.material_index = mat
            faces.append(f)
            if f.normal.dot(f.calc_center_median() - c) < 0:
                f.normal_flip()
    if caps:
        for ring, d in ((rings[0], -1), (rings[-1], 1)):
            f = bm.faces.new(ring)
            f.material_index = mat
            p0 = Vector(path[0]) if d < 0 else Vector(path[-1])
            p1 = Vector(path[1]) if d < 0 else Vector(path[-2])
            if f.normal.dot(p0 - p1) < 0:
                f.normal_flip()
            faces.append(f)
    return faces


def cylinder(bm, a, b, r, n, mat, caps=(True, True), r1=None):
    a, b = Vector(a), Vector(b)
    ax = (b - a).normalized()
    ref = Vector((0, 0, 1)) if abs(ax.z) < 0.9 else Vector((1, 0, 0))
    u = ax.cross(ref).normalized(); v = ax.cross(u).normalized()
    r1 = r if r1 is None else r1
    A = [bm.verts.new(a + (u * math.cos(TAU * k / n) + v * math.sin(TAU * k / n)) * r) for k in range(n)]
    B = [bm.verts.new(b + (u * math.cos(TAU * k / n) + v * math.sin(TAU * k / n)) * r1) for k in range(n)]
    faces = []
    c = (a + b) / 2
    for k in range(n):
        f = bm.faces.new([A[k], A[(k + 1) % n], B[(k + 1) % n], B[k]]); f.material_index = mat
        if f.normal.dot(f.calc_center_median() - c) < 0:
            f.normal_flip()
        faces.append(f)
    for ring, end, d in ((A, a, -ax), (B, b, ax)):
        if (caps[0] if ring is A else caps[1]):
            f = bm.faces.new(ring); f.material_index = mat
            if f.normal.dot(d) < 0:
                f.normal_flip()
            faces.append(f)
    return faces


def annulus(bm, c, n, t, ro, ri, h, seg, mat):
    """Anneau en relief (cadre de hublot) : centre c sur la surface, normale n, sort de h ; paroi extérieure, face
    avant, paroi intérieure, faces vers l'extérieur de la matière."""
    n = n.normalized(); t = t.normalized(); b = n.cross(t).normalized()
    back, front = c - n * 0.006, c + n * h
    ring = lambda o, r: [bm.verts.new(o + (t * math.cos(TAU * k / seg) + b * math.sin(TAU * k / seg)) * r)  # noqa: E731
                         for k in range(seg)]
    bo, fo, fi, bi = ring(back, ro), ring(front, ro), ring(front, ri), ring(back, ri)
    for k in range(seg):
        j = (k + 1) % seg
        d = (t * math.cos(TAU * (k + 0.5) / seg) + b * math.sin(TAU * (k + 0.5) / seg))
        for quad, want in (([bo[k], bo[j], fo[j], fo[k]], d), ([fo[k], fo[j], fi[j], fi[k]], n),
                           ([fi[k], fi[j], bi[j], bi[k]], -d)):
            f = bm.faces.new(quad); f.material_index = mat
            if f.normal.dot(want) < 0:
                f.normal_flip()


def box(bm, c, h, mat, M=None):
    """Pavé de centre c, demi-tailles h, tourné par la matrice 3x3 M."""
    M = M or Matrix.Identity(3)
    c = Vector(c)
    ids = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]
    V = [bm.verts.new(c + M @ Vector((s[0] * h[0], s[1] * h[1], s[2] * h[2]))) for s in ids]
    faces = []
    for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        f = bm.faces.new([V[i] for i in q]); f.material_index = mat
        if f.normal.dot(f.calc_center_median() - c) < 0:
            f.normal_flip()
        faces.append(f)
    return faces


def plate(bm, pts, mat, up=None):
    """Plaque fine (une face) ; up : vecteur vers lequel la face regarde."""
    vs = [bm.verts.new(p) for p in pts]
    f = bm.faces.new(vs); f.material_index = mat
    if up is not None and f.normal.dot(Vector(up)) < 0:
        f.normal_flip()
    return f


# ------------------------------------------------------------------ une moitié
class Half:
    """Une moitié de la soucoupe (side -1 : A, +1 : B), modèle léger (hi=False) ou détaillé (hi=True)."""

    def __init__(self, side, hi, coll, seed):
        self.side, self.hi, self.coll, self.seed = side, hi, coll, seed
        self.name = "A" if side < 0 else "B"
        self.line = fracture_line()
        self.band = band_line(self.line, side, seed)
        self.objs = []
        self.cutters = []

    # découpeurs : tout ce qui est au-delà de la cassure (côté de l'autre moitié), ou au-delà de la bande arrachée
    def cut_main(self, extra=0.0):
        line = offset_line(self.line, self.side * -extra)
        c = cutter_beyond("decoupe_%s_%d" % (self.name, len(self.cutters)), line, -self.side, self.coll,
                          line_hi=[(x, y - self.side * 0.06 * math.sin(3.1 * x)) for x, y in line])
        self.cutters.append(c)
        return c

    def cut_band(self):
        c = cutter_beyond("bande_%s" % self.name, self.band, -self.side, self.coll)
        self.cutters.append(c)
        return c

    def tears(self):
        """Déchirures de la peau du dessus : (angle, rayon, largeur, profondeur), côté du corps de la moitié."""
        if self.side < 0:
            return [(math.radians(-98), 2.05, 1.35, 0.85), (math.radians(-152), 2.35, 0.80, 0.55)]
        return [(math.radians(68), 2.15, 1.05, 0.70)]

    def tear_cutter(self, a, rr, w, h):
        """Trou dentelé dans la peau : contour irrégulier (bruit lent + petites dents) autour du point (angle a,
        rayon rr), allongé le long du bord."""
        rng = random.Random(int(a * 1000) + self.seed)
        c = Vector((rr * math.cos(a), rr * math.sin(a)))
        t = Vector((-math.sin(a), math.cos(a)))           # le long du bord
        n = Vector((math.cos(a), math.sin(a)))            # vers le bord
        pts = []
        K = 26
        ph = rng.uniform(0, 10)
        for k in range(K):
            th = TAU * k / K
            rad = 0.62 + 0.45 * vnoise1(k * 0.45 + ph, self.seed + 21)
            rad *= (1.0 if k % 2 else 0.80) * rng.uniform(0.9, 1.05)
            p = c + t * (math.cos(th) * w / 2 * rad) + n * (math.sin(th) * h / 2 * rad)
            pts.append((p.x, p.y))
        ob = prism("dechirure_%s_%d" % (self.name, len(self.cutters)), pts, pts, 0.0, 1.5, self.coll)
        self.cutters.append(ob)
        return ob

    def keep(self, x, y, margin=0.0):
        """Le point (x, y) est-il dans la moitié (à margin près de la cassure) ?"""
        return (y - line_y(self.line, x)) * self.side > margin

    def in_band(self, x, y):
        yl, yb = line_y(self.line, x), line_y(self.band, x)
        return min(yl, yb) < y < max(yl, yb)

    def build(self):
        hi = self.hi
        nseg = 144 if hi else 28
        step = 0.06 if hi else 10.0
        mc = self.cut_main()
        bc = self.cut_band()
        # 1. peau du dessus (avec le bourrelet et le haut du bord) : épaisseur 3 cm, coupée à la bande arrachée
        bm = bmesh.new()
        top = resample(TOP, step) if hi else [TOP[0], TOP[2], TOP[3], TOP[4], TOP[5], TOP[7]]
        revolve(bm, top, nseg, out_fn=lambda c: (c.x, c.y, c.z + 0.6))
        ob = new_object("peau_dessus_" + self.name, bm, self.coll, ["coque", "interieur", "tranche"])
        solidify(ob, 0.03)
        boolean(ob, bc)
        if not hi:
            prune(ob, lambda f: f.material_index == 1 and f.normal.z < -0.2)
        # une déchirure de la peau du côté du corps (choc) : on voit la structure par le trou, de tous les côtés
        for (a, rr, w, h) in self.tears():
            boolean(ob, self.tear_cutter(a, rr, w, h))
        if inventoriee() and self.side < 0:
            boolean(ob, self.sample_cutter())
        self.objs.append(ob)
        # 2. peau du dessous (bas du bord, bourrelet, ventre) : coupée à la cassure
        bm = bmesh.new()
        bot = resample(BOT, step) if hi else [BOT[0], BOT[1], BOT[3], BOT[5], BOT[7], BOT[9]]
        revolve(bm, bot, nseg if hi else 24, out_fn=lambda c: (c.x, c.y, c.z - 0.3))
        ob = new_object("peau_dessous_" + self.name, bm, self.coll, ["dessous", "interieur", "tranche"])
        solidify(ob, 0.03)
        boolean(ob, mc)
        if not hi:      # dessous de la peau intérieure caché par le pont
            prune(ob, lambda f: f.material_index == 1 and math.hypot(*f.calc_center_median().xy) < 2.30)
        self.objs.append(ob)
        # 3. pont des machines (z = -0,40) et plancher de la cabine (z = 0,77)
        bm = bmesh.new()
        revolve(bm, [(2.48, DECK_Z), (0.45, DECK_Z)], nseg if hi else 20, out_fn=lambda c: (0, 0, 1))
        ob = new_object("pont_" + self.name, bm, self.coll, ["pont", "interieur", "tranche"])
        solidify(ob, 0.04)
        boolean(ob, mc)
        if not hi:      # dessous, et bord intérieur caché sous la cabine
            prune(ob, lambda f: f.normal.z < -0.5 or math.hypot(*f.calc_center_median().xy) < 0.6)
        self.objs.append(ob)
        bm = bmesh.new()
        revolve(bm, [(1.24, CABIN_Z - 0.005), (0.0, CABIN_Z - 0.005)], nseg // 2 if not hi else nseg,
                out_fn=lambda c: (0, 0, 1))
        ob = new_object("cabine_" + self.name, bm, self.coll, ["plancher", "interieur", "tranche"])
        solidify(ob, 0.04)
        boolean(ob, bc)
        if not hi:
            prune(ob, lambda f: f.normal.z < -0.5)
        self.objs.append(ob)
        # 4. collier au pied du dôme
        bm = bmesh.new()
        revolve(bm, resample(COLLAR, 0.03) if hi else [COLLAR[0], COLLAR[2], COLLAR[3]], nseg if hi else 24,
                out_fn=lambda c: (c.x, c.y, c.z - 0.5))
        ob = new_object("collier_" + self.name, bm, self.coll, ["cuivre", "interieur", "tranche"])
        solidify(ob, 0.02)
        boolean(ob, bc)
        if not hi:
            prune(ob, lambda f: f.material_index == 1)
        self.objs.append(ob)
        # 5. membrures (plaques radiales du pont à la peau du dessus), anneau de cuivre, bobines, câbles
        self.ribs(mc)
        self.ring()
        self.coils()
        self.cables_inside()
        # 6. lèvres de tôle et plaques retroussées le long de la bande
        self.lips()
        # 7. dôme
        self.dome(bc)
        # 8. versions B et C de l'ovni : détails du modèle détaillé (cuits), pochoirs et étiquettes de C
        if self.hi and detaillee():
            self.details()
        if self.hi and inventoriee():
            self.markings()
        return self.objs

    # ------------------------------------------------------------------ versions B et C (19/12/2026)
    SAMPLE = (math.radians(-62), 2.28, 0.46, 0.34)      # panneau découpé de A : angle, rayon, largeur, profondeur

    def sample_cutter(self):
        """Version C : le panneau que l'armée a découpé dans la peau de A pour l'analyser (trou rectangulaire net)."""
        a, rr, w, h = self.SAMPLE
        c = Vector((rr * math.cos(a), rr * math.sin(a)))
        t = Vector((-math.sin(a), math.cos(a))); n = Vector((math.cos(a), math.sin(a)))
        pts = [c + t * (sx * w / 2) + n * (sy * h / 2) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        ob = prism("prelevement_%s" % self.name, [(p.x, p.y) for p in pts], [(p.x, p.y) for p in pts], 0.0, 1.5,
                   self.coll)
        self.cutters.append(ob)
        return ob

    def skin(self):
        """Arbre de la peau du dessus (repère de la moitié) : pour poser des détails seulement sur la tôle restée."""
        from mathutils.bvhtree import BVHTree
        ob = self.objs[0]
        bm = bmesh.new(); bm.from_mesh(ob.data)
        mats = [f.material_index for f in bm.faces]
        tree = BVHTree.FromBMesh(bm); bm.free()

        def on(x, y, tol=0.05):
            loc, _, idx, _ = tree.ray_cast(Vector((x, y, 3.0)), Vector((0, 0, -1)), 6.0)
            return loc is not None and mats[idx] == 0 and abs(loc.z - z_top(math.hypot(x, y))) < tol
        return on

    def details(self):
        """Versions B et C, modèle détaillé seulement (le jeu les voit par la cuisson) : cadres des hublots au-dessus
        de l'équateur, cordons de soudure sur les joints circulaires, rivets le long des joints radiaux, spires des
        bobines."""
        on = self.skin()
        bm = bmesh.new()
        # 1. cadres des hublots peints (un tous les 20°, centre à z = 0,10 sur le bord) : anneau de 14 / 10 cm qui
        #    sort de 2 cm
        zc = 0.10
        rz = 3.05 + (2.99 - 3.05) * zc / 0.225
        for k in range(18):
            a = math.radians(20) * (k + 0.5)
            ca, sa = math.cos(a), math.sin(a)
            if not self.keep(rz * ca, rz * sa, 0.22):
                continue
            n = Vector((0.966 * ca, 0.966 * sa, 0.258)).normalized()
            c = Vector((rz * ca, rz * sa, zc))
            c = c + n * boss(c.x, c.y, self.seed)
            annulus(bm, c, n, Vector((-sa, ca, 0)), 0.14, 0.10, 0.02, 16, 0)
        # 2. cordons de soudure sur les deux joints circulaires de la peau (r = 1,9 et 2,5)
        for rr in (1.9, 2.5):
            seg = []
            for k in range(181):
                a = TAU * k / 180
                x, y = rr * math.cos(a), rr * math.sin(a)
                if on(x, y):
                    seg.append(Vector((x, y, z_top(rr) + 0.004 + boss(x, y, self.seed))))
                    continue
                if len(seg) >= 2:
                    tube(bm, seg, 0.011, 5, 0, caps=False)
                seg = []
            if len(seg) >= 2:
                tube(bm, seg, 0.011, 5, 0, caps=False)
        # 3. rivets le long des joints radiaux (tous les 15°), 3 cm à côté du joint, tous les 11 cm
        for k in range(24):
            a = math.radians(15) * k
            ca, sa = math.cos(a), math.sin(a)
            for i in range(14):
                rr = 1.42 + 0.11 * i
                if rr > 2.92:
                    break
                x, y = rr * ca - 0.03 * sa, rr * sa + 0.03 * ca
                if not on(x, y, 0.03):
                    continue
                z = z_top(rr)
                dz = (z_top(rr + 0.02) - z_top(rr - 0.02)) / 0.04
                nrm = Vector((-dz * ca, -dz * sa, 1.0)).normalized()
                p = Vector((x, y, z)) + nrm * boss(x, y, self.seed)
                cylinder(bm, p - nrm * 0.004, p + nrm * 0.007, 0.012, 6, 1, caps=(False, True), r1=0.008)
        # 4. spires des bobines : un anneau tous les 4,5 cm
        for top in getattr(self, "coil_tops", []):
            zt = top.z - 0.08
            z = DECK_Z + 0.05
            while z < zt:
                circ = [Vector((top.x + 0.164 * math.cos(TAU * j / 18), top.y + 0.164 * math.sin(TAU * j / 18), z))
                        for j in range(19)]
                tube(bm, circ, 0.0075, 5, 2, caps=False)
                z += 0.045
        ob = new_object("details_" + self.name, bm, self.coll, ["cadre", "coque", "cuivre"])
        ob["kv_sans_biseau"] = 1
        self.objs.append(ob)

    def markings(self):
        """Version C, modèle détaillé seulement (cuit) : numéros d'inventaire au pochoir sur la peau du dessus, et une
        étiquette jaune pendue à deux bobines."""
        import sys as _sys
        import os as _os
        _sys.path.insert(0, _os.path.join(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__))), "soucoupe"))
        from font5x7 import text_pixels
        on = self.skin()
        bm = bmesh.new()
        # numéros de la Zone Juliette, au pochoir noir de 40 cm (lisibles de la caméra du jeu)
        # (A : endroits de la peau vus par la caméra du jeu, calculés le 19/12/2026 : vers -140° dans les quatre
        # rotations du site, vers -95° dans trois)
        spots = [("J 07", math.radians(-138), 2.15, 0.40), ("07", math.radians(-95), 2.6, 0.28)] if self.side < 0 \
            else [("J 08", math.radians(105), 2.22, 0.40), ("08", math.radians(40), 2.45, 0.28)]
        for txt, a0, rr, h in spots:
            px, wpx, hpx = text_pixels(txt)
            step = h / 7.0
            for (cx, cy) in px:
                # lecture le long du cercle (sens trigonométrique vu de dessus), haut des lettres vers le centre : on
                # les lit de l'extérieur de la coque, comme la caméra du jeu voit le côté proche
                s0 = (cx - wpx / 2) * step
                r_ = rr - (3.5 - cy) * step
                quad = []
                for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    aa = a0 + (s0 + du * step) / r_
                    r2 = r_ + dv * step
                    quad.append((r2 * math.cos(aa), r2 * math.sin(aa)))
                if not all(on(x, y) for x, y in quad):
                    continue
                vs = [bm.verts.new((x, y, z_top(math.hypot(x, y)) + 0.004 + boss(x, y, self.seed))) for x, y in quad]
                f = bm.faces.new(vs)
                if f.normal.z < 0:
                    f.normal_flip()
        # étiquettes jaunes (8 x 11 cm) pendues au haut de deux bobines, par un fil
        for top in getattr(self, "coil_tops", [])[:2]:
            c = top + Vector((0.17, 0.0, -0.09))
            t = Vector((0.0, 1.0, 0.0)); u = Vector((0.0, 0.0, 1.0))
            vs = [bm.verts.new(c + t * dx + u * dz) for dx, dz in ((-0.04, -0.055), (0.04, -0.055), (0.04, 0.055),
                                                                    (-0.04, 0.055))]
            f = bm.faces.new(vs); f.material_index = 1
            if f.normal.x < 0:
                f.normal_flip()
        ob = new_object("pochoirs_" + self.name, bm, self.coll, ["pochoir", "etiquette"])
        ob["kv_sans_biseau"] = 1
        ob["kv_double"] = 1
        self.objs.append(ob)

    def ribs(self, mc):
        n = 10                          # mêmes membrures dans les deux modèles (cuisson)
        bm = bmesh.new()
        for k in range(n):
            a = TAU * (k + 0.5) / n
            ca, sa = math.cos(a), math.sin(a)
            # profil de la membrure (r, z) : bas sur le pont / le ventre, haut sous la peau du dessus
            rs = [0.55, 1.0, 1.45, 1.9, 2.35, 2.8] if self.hi else [0.55, 1.3, 2.8]
            upper = [(r, (z_top(r) if r > 1.3 else CABIN_Z - 0.045) - 0.035) for r in rs]
            lower = [(r, max(DECK_Z + 0.04, z_bot(r) + 0.035) if r < 2.48 else z_bot(r) + 0.035) for r in rs]
            prof = lower + upper[::-1]
            th = 0.022
            nrm = Vector((-sa, ca, 0))
            P = []
            for r, z in prof:
                P.append(Vector((r * ca, r * sa, z)))
            A = [bm.verts.new(p - nrm * th) for p in P]
            B = [bm.verts.new(p + nrm * th) for p in P]
            fa = bm.faces.new(A[::-1]); fb = bm.faces.new(B)
            faces = [fa, fb]
            for i in range(len(P)):
                j = (i + 1) % len(P)
                faces.append(bm.faces.new([A[i], A[j], B[j], B[i]]))
            cen = sum(P, Vector()) / len(P)
            for f in faces:
                if f.normal.dot(f.calc_center_median() - cen) < 0:
                    f.normal_flip()
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        ob = new_object("membrures_" + self.name, bm, self.coll, ["membrure"])
        boolean(ob, mc)
        self.objs.append(ob)

    def ring(self):
        """Anneau d'entraînement (r = 1,9) : ses bouts dépassent de la cassure de 12 à 20 cm."""
        bm = bmesh.new()
        nmaj = 96 if self.hi else 24
        nmin = 8 if self.hi else 4
        R, r, zc = 1.9, 0.065, DECK_Z + 0.26
        rings = []
        for k in range(nmaj):
            a = TAU * k / nmaj
            c = Vector((R * math.cos(a), R * math.sin(a), zc))
            d = Vector((math.cos(a), math.sin(a), 0))
            rings.append([bm.verts.new(c + (d * math.cos(TAU * j / nmin) + Vector((0, 0, 1)) * math.sin(TAU * j / nmin)) * r)
                          for j in range(nmin)])
        for k in range(nmaj):
            A, B = rings[k], rings[(k + 1) % nmaj]
            for j in range(nmin):
                bm.faces.new([A[j], A[(j + 1) % nmin], B[(j + 1) % nmin], B[j]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        # supports sous l'anneau (modèle détaillé : ils ne font que de l'ombre)
        for k in range(10 if self.hi else 0):
            a = TAU * (k + 0.25) / 10
            box(bm, (R * math.cos(a), R * math.sin(a), DECK_Z + 0.12), (0.05, 0.05, 0.10), 0,
                Matrix.Rotation(a, 3, "Z"))
        ob = new_object("anneau_" + self.name, bm, self.coll, ["cuivre"])
        boolean(ob, self.cut_main(extra=0.16))
        self.objs.append(ob)

    def coils(self):
        """Bobines debout sur le pont, dans la bande arrachée (vues de dessus et par la cassure)."""
        bm = bmesh.new()
        n = 14 if self.hi else 6
        spots = [(-2.35, 0.20), (-1.05, 0.22), (0.95, 0.30), (2.25, 0.18)] if self.side < 0 else \
                [(-2.0, 0.22), (1.5, 0.25), (-0.4, 0.30)]
        self.coil_tops = []
        for x, d in spots:
            y = line_y(self.line, x) + self.side * d        # dans la moitié, sous la bande arrachée
            r = math.hypot(x, y)
            if r > 2.6:
                continue
            ztop = min(DECK_Z + 0.62, (z_top(r) if r > 1.3 else CABIN_Z) - 0.10)
            cylinder(bm, (x, y, DECK_Z), (x, y, ztop), 0.16, n, 0, caps=(False, True))
            if self.hi:
                cylinder(bm, (x, y, ztop), (x, y, ztop + 0.04), 0.12, n, 1, caps=(False, True))
            self.coil_tops.append(Vector((x, y, ztop + 0.04)))
        ob = new_object("bobines_" + self.name, bm, self.coll, ["bobine", "cuivre"])
        self.objs.append(ob)

    def cables_inside(self):
        """Câbles qui sortent par la cassure et pendent sur le bord (la moitié A en a d'autres jusqu'au sol)."""
        rng = random.Random(self.seed + 5)
        bm = bmesh.new()
        n = 6 if self.hi else 4
        self.cable_ends = []
        for i, top in enumerate(self.coil_tops[:3]):
            x = top.x + rng.uniform(-0.15, 0.15)
            y_edge = line_y(self.line, x) + self.side * 0.02
            r = math.hypot(x, y_edge)
            z_edge = DECK_Z + 0.05
            p0 = top + Vector((0, 0, -0.02))
            p1 = Vector((x, (top.y + y_edge) / 2, top.z + 0.06))
            p2 = Vector((x, y_edge, z_edge + 0.10))
            dx = rng.uniform(-0.12, 0.12)
            p3 = Vector((x + dx * 0.5, y_edge - self.side * 0.10, z_edge - 0.12))
            p4 = Vector((x + dx, y_edge - self.side * 0.13, z_edge - 0.30 - 0.12 * (i % 2)))
            p5 = Vector((x + dx * 1.5 + 0.06, y_edge - self.side * 0.08, z_edge - 0.40 - 0.12 * (i % 2)))
            path = [p0, p1, p2, p3, p4, p5]
            if self.hi:
                path = smooth_path(path, 4)
            tube(bm, path, 0.028 if i % 2 else 0.04, n, 0)
            self.cable_ends.append(p5)
        ob = new_object("cables_" + self.name, bm, self.coll, ["cable"])
        self.objs.append(ob)

    def lips(self):
        """Dents de tôle arrachée le long du bord de la peau du dessus (deux faces), plaques retroussées et bouts de
        membrures tordus vers le haut à la cassure : une couronne dentelée qu'on voit de tous les côtés."""
        rng = random.Random(self.seed + 9)
        bm = bmesh.new()
        out = Vector((0, -self.side, 0))          # vers la cassure (hors du corps de la moitié)
        pts = [(x, y) for x, y in self.band if 1.32 < math.hypot(x, y) < 3.0]
        for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
            if rng.random() < 0.22 or math.dist((xa, ya), (xb, yb)) > 0.45:
                continue
            ra, rb = math.hypot(xa, ya), math.hypot(xb, yb)
            pa = Vector((xa, ya, z_top(ra) + 0.005)); pb = Vector((xb, yb, z_top(rb) + 0.005))
            m = (pa + pb) / 2
            ln = rng.uniform(0.07, 0.30) if rng.random() < 0.6 else rng.uniform(0.03, 0.08)
            tip = m + out * ln * rng.uniform(0.0, 0.6) + Vector((0, 0, ln * rng.uniform(0.7, 1.3)))
            tip.x += rng.uniform(-0.06, 0.06)
            plate(bm, [pa, pb, tip], 0, up=(0, -self.side, 1))
        # plaques retroussées : charnière sur le bord de la bande, relevées de 45 à 80 degrés
        spots = (-2.25, -0.45, 1.75) if self.side < 0 else (-1.6, 1.1)
        for x0 in spots:
            w = rng.uniform(0.45, 0.65)
            xa, xb = x0 - w / 2, x0 + w / 2
            ya, yb = line_y(self.band, xa), line_y(self.band, xb)
            ra, rb = math.hypot(xa, ya), math.hypot(xb, yb)
            if max(ra, rb) > 2.9 or min(ra, rb) < 1.35:
                continue
            pa = Vector((xa, ya, z_top(ra) + 0.004)); pb = Vector((xb, yb, z_top(rb) + 0.004))
            # B (aussi sur le camion et la remorque) : plaques plus droites et plus courtes (largeur du convoi)
            ang = math.radians(rng.uniform(45, 80) if self.side < 0 else rng.uniform(68, 84))
            L = rng.uniform(0.38, 0.58) if self.side < 0 else rng.uniform(0.30, 0.42)
            d = (out * math.cos(ang) + Vector((0, 0, math.sin(ang)))) * L
            twist = Vector((rng.uniform(-0.08, 0.08), 0, 0))
            q = [pb + d * rng.uniform(0.85, 1.0) + twist, (pa + pb) / 2 + d * rng.uniform(0.55, 0.75) + Vector((0, 0, 0.04)),
                 pa + d * rng.uniform(0.9, 1.08) - twist]
            plate(bm, [pa, pb] + q, 1, up=(0, -self.side, 0.4))
        ob = new_object("levres_" + self.name, bm, self.coll, ["tranche", "coque"])
        ob["kv_double"] = 1
        self.objs.append(ob)
        # bouts de membrures arrachés : ils sortent de la cassure et se tordent vers le haut (30 à 55 cm)
        bm = bmesh.new()
        n = 6 if self.hi else 4
        for k, x in enumerate((-2.55, -1.55, -0.6, 0.55, 1.6, 2.45) if self.side < 0 else (-2.2, -0.9, 0.9, 2.1)):
            y = line_y(self.line, x)
            r = math.hypot(x, y)
            if r > 2.85:
                continue
            z0 = (z_top(r) if r > 1.3 else CABIN_Z) - 0.08
            # B (aussi sur le camion et la remorque) : bouts plus courts et plus droits, la moitié reste dans sa largeur
            L = rng.uniform(0.24, 0.40) if self.side < 0 else rng.uniform(0.18, 0.28)
            ang = math.radians(rng.uniform(25, 60) if self.side < 0 else rng.uniform(55, 75))
            p0 = Vector((x, y + self.side * 0.20, z0 - 0.05))
            p1 = Vector((x, y - self.side * 0.02, z0))
            p2 = p1 + (out * math.cos(ang) + Vector((rng.uniform(-0.2, 0.2), 0, math.sin(ang)))).normalized() * L
            tube(bm, [p0, p1, p2] if not self.hi else smooth_path([p0, p1, p2], 3), 0.032, n, 0)
        ob = new_object("bouts_" + self.name, bm, self.coll, ["membrure"])
        self.objs.append(ob)

    def dome(self, bc):
        """A : dôme fendu (verre en dents de scie, armature tordue, cabine ouverte) ; B : chicot de verre."""
        rng = random.Random(self.seed + 13)
        hi = self.hi
        # hauteur de cassure du verre à 24 stations (les mêmes pour les deux modèles) : dents de scie ; A garde de
        # grands éclats du côté de son corps (-Y), B un chicot
        N = 24
        hk = []
        for k in range(N):
            a = TAU * k / N
            if self.side < 0:
                h = 0.98 + 0.42 * max(0.0, -math.sin(a)) + 0.16 * vnoise1(k * 0.7, self.seed + 3)
                h += (0.16 if k % 2 == 0 else -0.04) + (0.30 if k in (16, 20) else 0.0)
            else:
                h = 0.84 + 0.12 * vnoise1(k * 0.7, self.seed + 3) + (0.09 if k % 2 == 0 else -0.03)
            hk.append(min(h, 1.82))
        bm = bmesh.new()
        dome_glass(bm, hk, 4 if hi else 1, resample(DOME, 0.05) if hi else [DOME[0], DOME[2], DOME[3], DOME[4], DOME[6], DOME[8]])
        orient(bm, bm.faces[:], lambda c: (c.x, c.y, c.z - 0.9))
        ob = new_object("verre_" + self.name, bm, self.coll, ["verre", "verre_dedans", "tranche"])
        solidify(ob, 0.015)
        boolean(ob, bc)
        self.objs.append(ob)
        if self.side > 0:
            return
        # armature du dôme (A) : 8 montants (certains cassés, un tordu vers l'extérieur) et un cercle partiel
        bm = bmesh.new()
        n = 6 if hi else 4
        for k in range(8):
            a = TAU * (k + 0.5) / 8
            x0, y0 = 1.22 * math.cos(a), 1.22 * math.sin(a)
            if not self.keep(x0, y0, 0.25) or self.in_band(x0, y0):
                continue
            hcut = [1.85, 1.30, 1.70, 1.86, 1.15, 1.80, 1.60, 1.45][k]
            pts = []
            for r, z in (resample(DOME, 0.08) if hi else DOME[::2]):
                if z > hcut:
                    break
                rr = r + 0.012
                pts.append(Vector((rr * math.cos(a), rr * math.sin(a), z)))
            if k == 2 and len(pts) > 3:          # montant tordu vers l'extérieur
                base = pts[2]
                pts = pts[:3] + [base + (p - base).lerp(Vector((math.cos(a), math.sin(a), 0.35)).normalized() * (p - base).length, 0.6)
                                 for p in pts[3:]]
            if len(pts) >= 2:
                tube(bm, pts, 0.028, n, 0)
        # cercle (z = 1,36), seulement l'arc du côté loin de la cassure
        arc = []
        for k in range(48 if hi else 16):
            a = TAU * k / (48 if hi else 16)
            r = 1.10
            x, y = r * math.cos(a), r * math.sin(a)
            if self.keep(x, y, 0.55) and not self.in_band(x, y):
                arc.append(Vector((x, y, 1.36)))
            elif len(arc) >= 2:
                tube(bm, arc, 0.024, n, 0); arc = []
            else:
                arc = []
        if len(arc) >= 2:
            tube(bm, arc, 0.024, n, 0)
        # socle du cristal (vide : le cristal est tombé dans les débris) et pupitre
        cylinder(bm, (0.0, -0.55, CABIN_Z), (0.0, -0.55, 1.10), 0.13, 12 if hi else 8, 1, caps=(False, True))
        cylinder(bm, (0.0, -0.55, 1.10), (0.0, -0.55, 1.16), 0.16, 12 if hi else 8, 2, caps=(True, True))
        box(bm, (0.62, -0.62, CABIN_Z + 0.20), (0.22, 0.10, 0.20), 1, Matrix.Rotation(math.radians(-40), 3, "Z") @
            Matrix.Rotation(math.radians(-18), 3, "X"))
        ob = new_object("armature_" + self.name, bm, self.coll, ["cadre", "socle", "cuivre"])
        self.objs.append(ob)


def dome_glass(bm, hk, nsub, prof):
    """Verre du dôme sous une ligne de cassure en dents de scie : dans le plan (angle, z), chaque bande entre deux
    stations et deux lignes du profil est coupée par la droite de cassure, puis posée sur le dôme."""
    N = len(hk)
    st = []
    for k in range(N):
        for s in range(nsub):
            t = s / nsub
            st.append((TAU * (k + t) / N, hk[k] + (hk[(k + 1) % N] - hk[k]) * t))
    zs = [z for _, z in prof]

    def r_of(z):
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            if z0 <= z <= z1:
                return r0 + (r1 - r0) * (z - z0) / ((z1 - z0) or 1.0)
        return prof[-1][0]
    cache = {}

    def vert(a, z):
        key = (round(a % TAU, 5), round(z, 5))
        if key not in cache:
            r = r_of(z)
            cache[key] = bm.verts.new((r * math.cos(a), r * math.sin(a), z))
        return cache[key]
    for i in range(len(st)):
        a0, h0 = st[i]
        a1, h1 = st[(i + 1) % len(st)]
        if i == len(st) - 1:
            a1 += TAU
        g = lambda p: p[1] - (h0 + (h1 - h0) * (p[0] - a0) / (a1 - a0))  # noqa: E731
        for j in range(len(zs) - 1):
            poly = [(a0, zs[j]), (a1, zs[j]), (a1, zs[j + 1]), (a0, zs[j + 1])]
            out = []
            for m in range(4):
                p, q = poly[m], poly[(m + 1) % 4]
                gp, gq = g(p), g(q)
                if gp <= 0:
                    out.append(p)
                if (gp < 0) != (gq < 0) and abs(gp - gq) > 1e-12:
                    t = gp / (gp - gq)
                    out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
            vs = []
            for p in out:
                v = vert(*p)
                if v not in vs:
                    vs.append(v)
            if len(vs) >= 3:
                try:
                    bm.faces.new(vs)
                except ValueError:
                    pass


def smooth_path(path, k):
    """Chemin adouci (Catmull-Rom) pour le modèle détaillé."""
    P = [Vector(p) for p in path]
    out = []
    for i in range(len(P) - 1):
        p0 = P[max(i - 1, 0)]; p1 = P[i]; p2 = P[i + 1]; p3 = P[min(i + 2, len(P) - 1)]
        for j in range(k):
            t = j / k
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(P[-1])
    return out


def join(objs, name):
    """Joint des objets en un seul (matières gardées)."""
    objs = [o for o in objs if o.type == "MESH" and len(o.data.polygons)]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    # marque des faces à deux côtés (attribut entier par face), avant de joindre
    for o in objs:
        me = o.data
        if me.attributes.get("kv_double") is not None:
            continue                       # déjà marqué (objet déjà joint)
        at = me.attributes.new("kv_double", "INT", "FACE")
        v = int(o.get("kv_double", 0))
        for i in range(len(me.polygons)):
            at.data[i].value = v
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


# ------------------------------------------------------------------ pose dans la scène
# Repère des sources (celui des rendus choisis) : x est, y haut, z sud. Repère de la scène dans Blender : X = x,
# Y = -z (nord), Z = y. Les poses de la V2 (make_saucer.build_v2) sont écrites dans le repère des sources.
P_SRC = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))     # sources -> Blender


def src_rot_x(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return Matrix(((1, 0, 0), (0, c, -s), (0, s, c)))


def src_rot_y(d):
    """Lacet du repère des sources : envoie +x vers (cos, 0, sin) (vers le sud pour 90 degrés)."""
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return Matrix(((c, 0, -s), (0, 1, 0), (s, 0, c)))


def place_src(ob, M_src, lift, t_src):
    """Pose comme make_saucer.place : rotation (repère des sources), point le plus bas à z = lift, puis translation."""
    Mb = P_SRC @ M_src @ P_SRC.transposed()
    ob.matrix_world = Mb.to_4x4()
    bpy.context.view_layer.update()
    zmin = min((ob.matrix_world @ v.co).z for v in ob.data.vertices)
    ob.location = Vector((t_src[0], -t_src[2], lift - zmin))
    bpy.context.view_layer.update()


def clip_below(ob, z=0.0):
    """Rien sous le sol (règle des sources) : coupe le maillage (repère de la scène) au plan z et enlève le dessous."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(ob.data); bm.free()
    return ob


def bake_transform(ob):
    """Applique la transformation de l'objet à ses sommets (l'objet passe dans le repère de la scène)."""
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)


# ------------------------------------------------------------------ bâche (simulation de tissu), piquets, cordes
def tarp_sim(coll, colliders, centre, yaw, axis, pin_r, size=(2.8, 2.35), res=(28, 24), frames=110):
    """Bâche jetée sur la coque : un drap de toile posé sur la coque (projeté sur elle), retenu du côté du dôme (sacs
    de sable : sommets épinglés à moins de pin_r de l'axe), dont le reste glisse par-dessus le bord et tombe au sol
    (simulation Cloth contre un volume plein de la moitié et le sol). Rend l'objet simulé (repère de la scène)."""
    from mathutils.bvhtree import BVHTree
    trees = []
    for c in colliders:
        bmc = bmesh.new(); bmc.from_mesh(c.data); bmc.transform(c.matrix_world)
        trees.append(BVHTree.FromBMesh(bmc)); bmc.free()
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=res[0], y_segments=res[1], size=0.5)
    M = Matrix.Translation(Vector(centre)) @ Matrix.Rotation(yaw, 4, "Z")
    zmax = centre[2] + 0.6
    for v in bm.verts:
        v.co.x *= size[0]; v.co.y *= size[1]
        w = M @ Vector((v.co.x, v.co.y, 0.0))
        best = None
        for t in trees:
            hit = t.ray_cast(Vector((w.x, w.y, zmax + 2.0)), Vector((0, 0, -1)), 6.0)
            if hit[0] is not None and (best is None or hit[0].z > best):
                best = hit[0].z
        z = (best if best is not None else 0.0) + 0.05
        # froissé de départ (léger)
        z += 0.03 * math.sin(w.x * 5.1 + 1.0) * math.sin(w.y * 4.3)
        v.co = Vector((w.x, w.y, max(z, centre[2] - 0.6)))
    ob = new_object("bache_sim", bm, coll, ["bache"])
    vg = ob.vertex_groups.new(name="epingle")
    for v in ob.data.vertices:
        if math.hypot(v.co.x - axis[0], v.co.y - axis[1]) < pin_r:
            vg.add([v.index], 1.0, "REPLACE")
    for c in colliders:
        c.modifiers.new("collision", "COLLISION")
        c.collision.thickness_outer = 0.015
        c.collision.cloth_friction = 40.0
    cl = ob.modifiers.new("toile", "CLOTH")
    s = cl.settings
    s.quality = 10; s.mass = 0.35; s.air_damping = 2.0
    s.tension_stiffness = 18; s.compression_stiffness = 18; s.shear_stiffness = 6; s.bending_stiffness = 0.5
    s.vertex_group_mass = "epingle"
    cl.collision_settings.distance_min = 0.012
    cl.collision_settings.collision_quality = 4
    sc = bpy.context.scene
    sc.frame_start = 1; sc.frame_end = frames
    cl.point_cache.frame_start = 1; cl.point_cache.frame_end = frames
    for f in range(1, frames + 1):
        sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    me.transform(ob.matrix_world)
    out = bpy.data.objects.new("bache", me)
    coll.objects.link(out)
    sc.frame_set(1)
    bpy.data.objects.remove(ob)
    for c in colliders:
        c.modifiers.remove(c.modifiers["collision"])
    return out


def decimated(ob, ratio, name):
    o = ob.copy(); o.data = ob.data.copy(); o.name = name
    for c in ob.users_collection:
        c.objects.link(o)
    m = o.modifiers.new("allege", "DECIMATE")
    m.decimate_type = "COLLAPSE"; m.ratio = ratio; m.use_collapse_triangulate = True
    return apply_modifiers(o)


def hem_points(tarp, n=5):
    """Points du bord de la bâche (arêtes de bord), répartis, pour les cordes et les sacs."""
    me = tarp.data
    bm = bmesh.new(); bm.from_mesh(me)
    bverts = [v.co.copy() for v in bm.verts if v.is_boundary]
    bm.free()
    if not bverts:
        return []
    c = sum(bverts, Vector()) / len(bverts)
    bverts.sort(key=lambda p: math.atan2(p.y - c.y, p.x - c.x))
    step = len(bverts) / n
    return [bverts[int(k * step)] for k in range(n)], c


def stakes_ropes(bm, anchors, centre, hi, mats):
    """Piquets de bois plantés à 45-70 cm du bord, cordes tendues du bord au piquet."""
    rng = random.Random(41)
    n4 = 6 if hi else 4
    for p in anchors:
        d = Vector((p.x - centre.x, p.y - centre.y, 0)).normalized()
        g = Vector((p.x, p.y, 0)) + d * rng.uniform(0.28, 0.40)
        top = g + Vector((0, 0, 0.30)) - d * 0.06
        box(bm, (g + top) / 2 - Vector((0, 0, 0.02)), (0.022, 0.022, 0.17), mats["bois"],
            Matrix.Rotation(math.atan2(d.y, d.x), 3, "Z") @ Matrix.Rotation(math.radians(-12), 3, "Y"))
        a = p + Vector((0, 0, 0.01))
        b = top - Vector((0, 0, 0.04))
        mid = (a + b) / 2 - Vector((0, 0, 0.02))
        tube(bm, [a, mid, b] if not hi else smooth_path([a, mid, b], 3), 0.010, n4, mats["corde"], caps=False)


def sandbag(bm, c, yaw, mat, hi, tilt=0.0):
    """Sac de sable : boule aplatie (8 x 4 segments au modèle léger)."""
    nu, nv = (16, 8) if hi else (6, 3)
    rx, ry, rz = 0.30, 0.19, 0.11
    R = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(tilt, 3, "X")
    c = Vector(c)
    rows = []
    for j in range(nv + 1):
        ph = -math.pi / 2 + math.pi * j / nv
        if j in (0, nv):
            rows.append([bm.verts.new(c + R @ Vector((0, 0, rz * math.sin(ph) * (0.6 if j == 0 else 1.0))))] * nu)
            continue
        row = []
        for i in range(nu):
            th = TAU * i / nu
            z = rz * math.sin(ph)
            z = max(z, -rz * 0.6)                      # dessous aplati
            row.append(bm.verts.new(c + R @ Vector((rx * math.cos(ph) * math.cos(th), ry * math.cos(ph) * math.sin(th), z))))
        rows.append(row)
    for j in range(nv):
        for i in range(nu):
            vs = [rows[j][i], rows[j][(i + 1) % nu], rows[j + 1][(i + 1) % nu], rows[j + 1][i]]
            u = []
            for v in vs:
                if v not in u:
                    u.append(v)
            if len(u) >= 3:
                f = bm.faces.new(u); f.material_index = mat
                if f.normal.dot(f.calc_center_median() - c) < 0:
                    f.normal_flip()


# ------------------------------------------------------------------ débris
def debris(coll, hi, spots, avoid, name=None):
    """Débris au sol, de la cassure vers la glissade : plaques de coque tordues, éclats de verre du dôme, le halo et
    son cristal, une bobine, un bout de membrure, une boucle de câble. spots : [(x, y, sorte, taille, angle)].
    avoid(x, y) : vrai si le point est sous une coque (on n'y pose rien)."""
    rng = random.Random(77)
    bm = bmesh.new()
    mats = ["eclat", "interieur", "tranche", "verre", "cuivre", "cristal", "bobine", "membrure", "cable"]
    M = {m: i for i, m in enumerate(mats)}
    n = 8 if hi else 4
    placed = []
    for (x, y, kind, size, ang) in spots:
        if avoid(x, y):
            print("    débris écarté (sous une coque ou dans le disque de A) :", kind, x, y)
            continue
        placed.append(kind)
        c = Vector((x, y, 0.0))
        R = Matrix.Rotation(ang, 3, "Z")
        if kind == "plaque":
            # tôle courbe, un peu relevée d'un côté, bord dentelé, épaisseur 2 cm (dessus coque, dessous intérieur)
            K = 9
            pts = []
            for k in range(K):
                th = TAU * k / K
                rr = size * (0.55 + 0.45 * rng.random()) * (1.0 if k % 2 else 0.78)
                p = Vector((rr * math.cos(th) * 1.3, rr * math.sin(th) * 0.8, 0))
                lift = 0.10 * size * (p.x / size + 1.2) + 0.15 * size * (p.y / size) ** 2
                pts.append(c + R @ Vector((p.x, p.y, 0.025 + max(0.0, lift) * rng.uniform(0.6, 1.0))))
            vs = [bm.verts.new(p) for p in pts]
            cen = bm.verts.new(c + Vector((0, 0, 0.02 + 0.06 * size)))
            top = []
            for k in range(K):
                f = bm.faces.new([cen, vs[k], vs[(k + 1) % K]]); f.material_index = M["eclat"]
                if f.normal.z < 0:
                    f.normal_flip()
                top.append(f)
            # dessous et tranche : copie descendue de 2 cm
            vs2 = [bm.verts.new(p - Vector((0, 0, 0.02))) for p in pts]
            cen2 = bm.verts.new(cen.co - Vector((0, 0, 0.02)))
            for k in range(K):
                f = bm.faces.new([cen2, vs2[(k + 1) % K], vs2[k]]); f.material_index = M["interieur"]
                if f.normal.z > 0:
                    f.normal_flip()
                f = bm.faces.new([vs[k], vs2[k], vs2[(k + 1) % K], vs[(k + 1) % K]]); f.material_index = M["tranche"]
                if f.normal.dot(f.calc_center_median() - cen.co) < 0:
                    f.normal_flip()
        elif kind == "verre":
            K = 3 + int(rng.random() * 2)
            pts = [c + R @ Vector((size * rng.uniform(0.5, 1.0) * math.cos(TAU * k / K), size * rng.uniform(0.4, 0.9) * math.sin(TAU * k / K),
                                   0.012 + 0.02 * rng.random())) for k in range(K)]
            f = plate(bm, pts, M["verre"], up=(0, 0, 1))
        elif kind == "halo":
            # halo de cuivre tombé (tore aplati, un peu penché) et le cristal mort à côté
            nmaj, nmin = (24, 6) if hi else (12, 4)
            Rr, rr = 0.42, 0.032
            T = R @ Matrix.Rotation(math.radians(8), 3, "X")
            rings = []
            for k in range(nmaj):
                a = TAU * k / nmaj
                cc = c + T @ Vector((Rr * math.cos(a), Rr * math.sin(a), 0.06))
                d = T @ Vector((math.cos(a), math.sin(a), 0))
                rings.append([bm.verts.new(cc + (d * math.cos(TAU * j / nmin) + (T @ Vector((0, 0, 1))) * math.sin(TAU * j / nmin)) * rr)
                              for j in range(nmin)])
            for k in range(nmaj):
                A, B = rings[k], rings[(k + 1) % nmaj]
                for j in range(nmin):
                    f = bm.faces.new([A[j], A[(j + 1) % nmin], B[(j + 1) % nmin], B[j]]); f.material_index = M["cuivre"]
            cr = c + R @ Vector((0.62, 0.15, 0.0))
            ax = R @ Vector((1, 0.3, 0)).normalized()
            p0, pm, p1 = cr - ax * 0.20 + Vector((0, 0, 0.07)), cr + Vector((0, 0, 0.10)), cr + ax * 0.24 + Vector((0, 0, 0.06))
            ring = [bm.verts.new(pm + (Matrix.Rotation(TAU * k / 6, 3, ax) @ Vector((0, 0, 0.09)))) for k in range(6)]
            for k in range(6):
                for tip, flip in ((p0, False), (p1, True)):
                    tv = bm.verts.new(tip)
                    f = bm.faces.new([ring[k], ring[(k + 1) % 6], tv]); f.material_index = M["cristal"]
                    if f.normal.dot(f.calc_center_median() - pm) < 0:
                        f.normal_flip()
        elif kind == "bobine":
            a = c + R @ Vector((-0.25, 0, 0.15)); b = c + R @ Vector((0.25, 0, 0.15))
            cylinder(bm, a, b, 0.15, 10 if hi else 6, M["bobine"])
        elif kind == "membrure":
            p0 = c + R @ Vector((-size, 0, 0.03)); p1 = c + R @ Vector((0, 0.08, 0.05)); p2 = c + R @ Vector((size * 0.8, -0.1, 0.22))
            tube(bm, smooth_path([p0, p1, p2], 3) if hi else [p0, p1, p2], 0.03, n, M["membrure"])
        elif kind == "cable":
            pts = [c + R @ Vector((size * math.cos(t) * (1 + 0.2 * math.sin(3 * t)), size * 0.6 * math.sin(t), 0.025)) for t in
                   [k * 0.7 for k in range(10)]]
            tube(bm, smooth_path(pts, 3) if hi else pts, 0.022, n, M["cable"])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)
    return new_object(name or ("debris_" + ("detail" if hi else "jeu")), bm, coll, mats)
