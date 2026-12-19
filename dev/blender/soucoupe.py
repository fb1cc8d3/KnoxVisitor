"""La soucoupe cassée de Knox Visitor (V2 « La Brisée », version « Sous la bâche »), refaite dans Blender (0.2.0).

    blender -b --factory-startup -P dev/blender/soucoupe.py -- tout        modèles, cuisson, sources, .blend, rendus
    blender -b --factory-startup -P dev/blender/soucoupe.py -- modeles     sans les rendus
    blender -b --factory-startup -P dev/blender/soucoupe.py -- rendus      rendus seuls (sources déjà écrites)
    blender -b --factory-startup -P dev/blender/soucoupe.py -- affiche     fonds de l'affiche et de l'icône du mod (dev/blender/rendus/)
    options : --ovni=0|A|B|C (0.7.0 : la version de l'ovni, défaut C « Inventoriée », choisie par le joueur le
              19/12/2026 ; 0 = celle de la 0.6.9),
              --vite (moins d'échantillons), --apercu (géométrie seule : triangles et aperçus, sans cuisson),
              --avant=<dossier> (rendus avant / après : anciennes sources et anciens FBX du convoi, hors du dépôt)

Puis, pour le jeu (Python standard) : python3 -I -B dev/soucoupe/refaire.py --camion (découpe en morceaux par case,
camion statique et sa moitié B, banc, images de contrôle) et blender ... dev/blender/convoi.py -- remorque (la
moitié B sur la remorque du convoi). Voir docs/soucoupe.md.

Trois groupes, comme avant : A (grande moitié, dôme fendu, sa bâche, ses piquets, ses câbles), B (l'autre moitié,
relevée sur sa tranche ; la même sur le camion et la remorque), D (débris au sol, de la cassure vers la glissade).
Pour chaque groupe : modèle léger (le jeu) et modèle détaillé (biseaux, bosses, tissu lissé), dépliage des uv dans sa
zone de la texture, cuisson Cycles du détaillé vers le léger (couleur, occlusion ambiante, arêtes, hauteur, normales,
distance à la cassure, bruits), peinture « esprit du jeu » (style-pz.md § 5), puis export.

Écrit :
  dev/soucoupe/sources/soucoupe_A.x, soucoupe_B.x, soucoupe_D.x : la scène (repère des sources : mètres, x est,
      y haut, z sud, origine au sol, vue du sud-ouest ; faces vers l'extérieur ; uv avec v = 0 en haut) ;
  dev/soucoupe/sources/moitie_b.x : la moitié B seule dans son repère (équateur à y = 0, cassure le long de x tournée
      vers +z, corps vers -z), pour le camion (demi_b.py) et la remorque du convoi ;
  dev/soucoupe/sources/soucoupe.png : la texture, 1 024 x 1 024 (A en bas, 1 024 x 512 ; D en haut à gauche ; B en
      haut à droite, 512 x 512 : la remorque du convoi reprend ce carré tel quel) ;
  dev/soucoupe/sources/soucoupe_2048.png (0.7.0) : la même peinture à 2 048 x 2 048, sans grain, source des textures
      par morceau (soucoupe_textures.py, lancé par refaire.py, y met le grain) ;
  dev/blender/soucoupe.blend (modèles du jeu texturés, modèles détaillés), dev/blender/soucoupe_infos.json.
"""
import json, math, os, random, sys, time
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "soucoupe"))
import soucoupe_formes as F  # noqa: E402
import convoi_commun as C  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCES = os.path.join(ROOT, "dev", "soucoupe", "sources")
INFOS = os.path.join(HERE, "soucoupe_infos.json")
TEX = 1024
BAKE = 2048
# zones de la texture (uv de Blender, v vers le haut) : (u0, v0, u1, v1). A : sa coque à gauche (512 x 1 024) ; sa
# bâche, ses piquets, ses éclats et les débris D en bas à droite ; B en haut à droite (512 x 512 : la remorque du
# convoi reprend ce carré tel quel).
REGION = {"A": (0.0, 0.0, 0.5, 1.0), "AD": (0.5, 0.0, 1.0, 0.5), "B": (0.5, 0.5, 1.0, 1.0)}
# matières vues surtout de loin ou à travers un trou : moins de pixels (îles réduites avant le rangement)
SMALL = {"interieur": 0.55, "membrure": 0.5, "verre_dedans": 0.5, "pont": 0.7, "plancher": 0.8, "cable": 0.7}
# poses de la V2 (make_saucer.build_v2, repère des sources) ; A un peu plus penchée (cassure relevée de 12°)
PLACE_A = (F.src_rot_y(195) @ F.src_rot_x(12), -0.12, (-1.9, 0.0, -0.9))
PLACE_B = (F.src_rot_y(70) @ F.src_rot_x(-20), -0.10, (2.2, 0.0, 0.9))   # relevée de 20° (24° en 0.1 : trop haute)
SEED_A, SEED_B = 3, 7
TARP_ANGLE = -50.0      # bâche sur un bout de A (repère de la moitié ; sud-ouest de la scène en rotation 0), loin de la cassure

# ------------------------------------------------------------------ catégories de matière
# id (passe « edge »), couleur de base sRVB (palette « Sous la bâche » de make_saucer.py et style-pz.md § 4)
CATS = {
    "coque": (1, (146, 144, 136)), "dessous": (2, (114, 110, 102)), "interieur": (3, (104, 98, 88)),
    "tranche": (4, (136, 130, 118)), "pont": (5, (112, 107, 97)), "plancher": (6, (104, 101, 94)),
    "cuivre": (7, (132, 100, 70)), "membrure": (8, (128, 124, 114)), "bobine": (9, (136, 98, 66)),
    "cable": (10, (62, 59, 54)), "verre": (11, (66, 75, 71)), "verre_dedans": (12, (58, 65, 62)),
    "cadre": (13, (80, 82, 83)), "socle": (14, (118, 116, 109)), "bache": (15, (92, 98, 70)),
    "corde": (16, (146, 128, 90)), "bois": (17, (108, 84, 60)), "sac": (18, (136, 122, 88)),
    "cristal": (19, (76, 100, 88)), "eclat": (20, (152, 149, 139)),
    # versions de l'ovni (--ovni=) : pochoirs et étiquettes de l'armée (C), ruban des piquets d'arpentage (C)
    "pochoir": (21, (60, 60, 58)), "etiquette": (22, (158, 140, 98)), "ruban": (23, (148, 108, 80)),
}
# couleurs propres à chaque version de l'ovni (page de choix du 19/12/2026 : C choisie) ; "0" = la 0.6.9
VERSIONS = {
    "0": {},
    "A": {"bobine": (112, 80, 56), "cuivre": (124, 88, 58)},
    "B": {"coque": (150, 150, 145), "dessous": (112, 112, 108), "eclat": (154, 153, 146), "cadre": (76, 78, 82),
          "bobine": (112, 80, 56), "cuivre": (124, 88, 58), "verre": (54, 62, 62)},
}
VERSIONS["C"] = VERSIONS["B"]
CAT_BY_ID = {v[0]: k for k, v in CATS.items()}
METAL_PEINT = {"coque", "dessous", "eclat", "membrure", "cadre", "socle", "pochoir"}


def set_version(opts):
    """Version de l'ovni (--ovni=0|A|B|C, défaut C, choisie par le joueur le 19/12/2026) : formes
    (soucoupe_formes.OVNI) et couleurs (CATS). 0 = la soucoupe de la 0.6.9 (plan B)."""
    v = str(opts.get("--ovni", "C")).upper()
    if v not in VERSIONS:
        sys.exit("soucoupe.py : --ovni=0|A|B|C")
    F.OVNI = v
    for k, col in VERSIONS[v].items():
        CATS[k] = (CATS[k][0], col)
    return v


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return [x for x in a if not x.startswith("--")], {x.split("=")[0]: (x.split("=", 1)[1] if "=" in x else True)
                                                       for x in a if x.startswith("--")}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def coll(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ------------------------------------------------------------------ construction
def ground_plane(c, size=40.0, name="sol"):
    me = bpy.data.meshes.new(name)
    s = size / 2
    me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    ob = bpy.data.objects.new(name, me)
    c.objects.link(ob)
    return ob


def hull(side, hi, c):
    """Une moitié (coque et intérieur) : objets joints, posés dans la scène. Rend (Half, objet)."""
    H = F.Half(side, hi, c, SEED_A if side < 0 else SEED_B)
    parts = H.build()
    for k in H.cutters:
        bpy.data.objects.remove(k, do_unlink=True)
    if hi:
        for o in parts:
            if o.get("kv_sans_biseau"):
                continue
            m = o.modifiers.new("biseau", "BEVEL")
            m.width = 0.008; m.segments = 2; m.limit_method = "ANGLE"; m.angle_limit = math.radians(35)
            m.harden_normals = False; m.use_clamp_overlap = True
            F.apply_modifiers(o)
            if o.name.startswith(("peau_", "verre_")):
                bosses(o, H.seed)
    ob = F.join(parts, "%s_%s" % (H.name, "detail" if hi else "jeu"))
    cut_attribute(ob, H)
    F.place_src(ob, *(PLACE_A if side < 0 else PLACE_B))
    return H, ob


def bosses(ob, seed):
    """Bosses et coups sur les peaux (modèle détaillé) : bruit lent, ±1 cm, le long des normales."""
    me = ob.data
    me.update()
    for v in me.vertices:
        v.co = v.co + v.normal * F.boss(v.co.x, v.co.y, seed)


def cut_attribute(ob, H):
    """Attribut « kv_cut » (0..1) : 1 sur la cassure, sur la bande arrachée et au bord des déchirures ; sert à peindre
    la suie et la tôle brûlée. Calculé dans le repère de la moitié (avant la pose)."""
    me = ob.data
    at = me.attributes.get("kv_cut") or me.attributes.new("kv_cut", "FLOAT", "POINT")
    tears = [(Vector((rr * math.cos(a), rr * math.sin(a))), max(w, h) / 2) for a, rr, w, h in H.tears()]
    for i, v in enumerate(me.vertices):
        x, y = v.co.x, v.co.y
        d1 = abs(y - F.line_y(H.line, x))
        d2 = abs(y - F.line_y(H.band, x))
        d = min(d1, d2)
        k = math.exp(-d / 0.26)
        for c, r in tears:
            dt = max(0.0, (Vector((x, y)) - c).length - r * 0.7)
            k = max(k, math.exp(-dt / 0.25))
        at.data[i].value = min(1.0, k)


def collision_proxy(H, posed, c):
    """Volume plein de la moitié (dessus et ventre, sans l'intérieur), posé comme elle : le tissu y glisse sans passer
    au travers des tôles fines."""
    bm = bmesh.new()
    prof = [(0.0, F.CABIN_Z + 0.02), (1.30, F.CABIN_Z + 0.02)] + F.TOP[1:] + F.BOT[1:]
    F.revolve(bm, prof, 48, out_fn=lambda q: (q.x, q.y, q.z))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)
    ob = F.new_object("volume_" + H.name, bm, c, ["coque"])
    cut = F.cutter_beyond("coupe_volume", H.line, -H.side, c)
    F.boolean(ob, cut)
    bpy.data.objects.remove(cut, do_unlink=True)
    ob.matrix_world = posed.matrix_world.copy()
    ob.hide_render = True
    return ob


def prune_hidden(ob, mats, nz_max=-0.87):
    """Enlève les faces que la caméra du jeu ne voit dans aucune des poses données : elle regarde d'en haut à 30°,
    donc une face dont la normale descend à plus de 60° sous l'horizontale (n.z < -0,866) n'est jamais vue, quelle
    que soit la rotation du site. Les faces doubles (bâche, lèvres) sont gardées."""
    if ob.get("kv_double"):
        return 0
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    bm.normal_update()
    dbl = bm.faces.layers.int.get("kv_double")
    M3 = [m.to_3x3() for m in mats]
    dead = []
    for f in bm.faces:
        if dbl is not None and f[dbl]:
            continue
        if all((m @ f.normal).normalized().z < nz_max for m in M3):
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(me); bm.free()
    return len(dead)


def trailer_matrix():
    """Pose de la moitié B sur le plateau du camion et de la remorque (demi_b.py : cassure relevée de 8°)."""
    return F.P_SRC @ F.src_rot_x(-8.0) @ F.P_SRC.transposed()


def set_cut(ob, value):
    me = ob.data
    at = me.attributes.get("kv_cut") or me.attributes.new("kv_cut", "FLOAT", "POINT")
    for i in range(len(me.vertices)):
        at.data[i].value = value


def extras_A(H, hullA, tarp_src, hi, c):
    """Ce que l'armée a posé sur la moitié A, et ce qui en pend : bâche, piquets, cordes, sacs de sable, câbles
    jusqu'au sol (repère de la scène)."""
    objs = []
    if hi:
        tarp = tarp_src.copy(); tarp.data = tarp_src.data.copy(); c.objects.link(tarp)
        m = tarp.modifiers.new("lisse", "SUBSURF"); m.levels = 1; m.render_levels = 1
        F.apply_modifiers(tarp)
    else:
        tarp = F.decimated(tarp_src, 0.09, "bache_jeu")
    tarp.name = "bache_" + ("detail" if hi else "jeu")
    tarp.hide_render = False
    tarp.data.materials.clear(); tarp.data.materials.append(F.material("bache"))
    tarp["kv_double"] = 1
    objs.append(tarp)
    res = F.hem_points(tarp_src, 7)
    anchors, centre = res if res else ([], Vector())
    bm = bmesh.new()
    mats = {"bois": 0, "corde": 1, "sac": 2, "cable": 3, "eclat": 4, "etiquette": 5, "ruban": 6}
    low = [p for p in anchors if p.z < 0.25]
    F.stakes_ropes(bm, low[:4], centre, hi, mats)
    # sacs de sable : sur le bord de la bâche posé sur la coque, et un au sol
    high = [p for p in anchors if p.z >= 0.25]
    rng = random.Random(5)
    for p in high[:2]:
        F.sandbag(bm, p + Vector((0, 0, 0.06)), rng.uniform(0, 3.1), mats["sac"], hi, tilt=rng.uniform(-0.3, 0.3))
    # un faisceau de câbles arraché, tombé devant la cassure, en boucles sur le sol
    n = 6 if hi else 4
    Mw = hullA.matrix_world
    out = (Mw.to_3x3() @ Vector((0, -H.side, 0)))
    out.z = 0; out.normalize()
    side = Vector((-out.y, out.x, 0))
    x0 = 0.35
    e = Mw @ Vector((x0, F.line_y(H.line, x0), 0))
    g0 = Vector((e.x, e.y, 0.03)) + out * 0.30
    loop = [g0 + out * (0.35 * math.sin(t * 0.9)) + side * (0.45 * math.cos(t * 0.8) - 0.2) for t in [k * 0.7 for k in range(7)]]
    for q in loop:
        q.z = 0.03
    F.tube(bm, F.smooth_path(loop, 3) if hi else loop, 0.035, n, mats["cable"])
    if F.inventoriee():
        army_survey(bm, H, hullA, low, hi, mats)
    ob = F.new_object("pose_armee_" + ("detail" if hi else "jeu"), bm, c,
                      ["bois", "corde", "sac", "cable", "eclat", "etiquette", "ruban"])
    objs.append(ob)
    # éclats de la bande arrachée, tombés devant la cassure (ils suivent la moitié A)
    rng = random.Random(61)
    spots = []
    for k, (x, d, kind, size) in enumerate(((-1.1, 0.75, "verre", 0.14), (-0.2, 0.55, "plaque", 0.36),
                                            (0.9, 0.7, "verre", 0.12), (1.8, 0.55, "plaque", 0.26), (0.4, 0.95, "verre", 0.10))):
        q = Mw @ Vector((x, F.line_y(H.line, x) - H.side * d, 0))
        spots.append((q.x, q.y, kind, size, rng.uniform(0, 6.28)))
    objs.append(F.debris(c, hi, spots, lambda x, y: False, name="eclats_A_" + ("detail" if hi else "jeu")))
    for o in objs:
        set_cut(o, 0.0)
    return objs


def army_survey(bm, H, hullA, tarp_anchors, hi, mats):
    """Version C de l'ovni : ce que l'armée a fait autour de A. Un cordon sur piquets tout autour de A (à 3,55 m de
    son axe, un piquet tous les 45°, un bout de ruban noué à chacun), interrompu du côté de B (sites S et M) et loin
    des piquets de la bâche : on le voit devant A dans les quatre rotations du site. Le panneau découpé dans la peau
    (soucoupe_formes, Half.SAMPLE) est posé au sol, avec son étiquette, du côté de la caméra en rotation 0."""
    Mw = hullA.matrix_world
    ax = Mw @ Vector((0, 0, 0)); ax.z = 0.0
    b_axis = Vector((PLACE_B[2][0], -PLACE_B[2][2], 0.0))
    taken = [Vector((p.x, p.y, 0)) for p in tarp_anchors]

    def free(q, dmin):
        return all((q - t).length >= dmin for t in taken)
    stakes = []
    for k in range(8):
        for da in (0, 10, -10, 20, -20):
            a = math.radians(22.5 + 45 * k + da)
            g = ax + Vector((math.cos(a), math.sin(a), 0)) * 3.55
            if free(g, 0.8) and (g - b_axis).length > 3.45:
                stakes.append(g)
                break
        else:
            stakes.append(None)
    n = 6 if hi else 4
    tops = []
    for k, g in enumerate(stakes):
        if g is None:
            tops.append(None)
            continue
        F.box(bm, g + Vector((0, 0, 0.26)), (0.014, 0.014, 0.29), mats["bois"])
        t = g + Vector((0, 0, 0.52))
        tops.append(t)
        # ruban d'arpentage noué en haut du piquet, qui pend de travers
        sd = Vector((math.cos(k * 1.7), math.sin(k * 1.7), 0))
        R = Matrix.Rotation(math.atan2(sd.y, sd.x), 3, "Z") @ Matrix.Rotation(math.radians(28), 3, "Y")
        F.box(bm, t + sd * 0.05 - Vector((0, 0, 0.06)), (0.013, 0.003, 0.09), mats["ruban"], R)
    for k in range(8):
        a, b = tops[k], tops[(k + 1) % 8]
        if a is None or b is None or (a - b).length > 3.4:
            continue
        mid = (a + b) / 2 - Vector((0, 0, 0.07))
        path = [a - Vector((0, 0, 0.06)), mid, b - Vector((0, 0, 0.06))]
        F.tube(bm, F.smooth_path(path, 3) if hi else path, 0.007, n, mats["ruban"], caps=False)
    taken += [g for g in stakes if g is not None]
    # le panneau découpé, au sol hors du cordon, du côté de la caméra du jeu (sud-ouest) en rotation 0
    for deg in (225, 205, 245, 185, 265):
        p = ax + Vector((math.cos(math.radians(deg)), math.sin(math.radians(deg)), 0)) * 4.0
        if free(p, 0.9):
            break
    R = Matrix.Rotation(math.radians(deg) + 0.6, 3, "Z") @ Matrix.Rotation(math.radians(5), 3, "X")
    F.box(bm, p + Vector((0, 0, 0.035)), (0.23, 0.17, 0.009), mats["eclat"], R)
    F.box(bm, p + R @ Vector((0.11, 0.06, 0.047)), (0.04, 0.055, 0.003), mats["etiquette"],
          R @ Matrix.Rotation(0.35, 3, "Z"))
    return stakes, p


DEBRIS = [
    # (x, y, sorte, taille, angle) dans la scène (Blender : x est, y nord) : de la cassure vers la glissade (nord-est),
    # hors du disque de A (3,25 m autour de son axe) et hors de la coque de B, dans les cases de l'ancien groupe D
    (1.05, 2.75, "halo", 0.4, 0.5), (2.05, 2.15, "verre", 0.15, 0.2), (2.75, 2.20, "plaque", 0.30, 0.9),
    (3.45, 2.15, "verre", 0.12, 1.3), (4.05, 2.05, "plaque", 0.26, 2.1), (4.00, 2.75, "verre", 0.12, 2.6),
    (3.95, 3.15, "plaque", 0.20, 0.6), (0.75, 3.20, "verre", 0.12, 0.4), (1.25, 3.15, "plaque", 0.24, 1.5),
    (0.05, 3.75, "verre", 0.10, 2.2), (-0.15, 4.10, "plaque", 0.22, 1.9), (0.30, 3.45, "cable", 0.22, 0.7),
    (4.30, 2.45, "verre", 0.09, 0.3), (3.30, 2.55, "bobine", 0.15, 1.1), (1.70, 2.35, "verre", 0.09, 1.9),
    (2.40, 2.60, "verre", 0.08, 2.9),
]


def avoid_fn(objs, axisA, rA=3.25):
    """Vrai si (x, y) est sous une coque, ou à moins de rA de l'axe de A (les débris restent hors du disque de A,
    dans toutes les rotations relatives)."""
    trees = []
    for o in objs:
        me = o.data
        bm = bmesh.new(); bm.from_mesh(me); bm.transform(o.matrix_world)
        trees.append(BVHTree.FromBMesh(bm)); bm.free()

    def f(x, y, r=0.25):
        for dx, dy in ((0, 0), (r, 0), (-r, 0), (0, r), (0, -r)):
            if math.hypot(x + dx - axisA.x, y + dy - axisA.y) < rA:
                return True
            for t in trees:
                hit = t.ray_cast(Vector((x + dx, y + dy, 6.0)), Vector((0, 0, -1)), 10.0)
                if hit[0] is not None:
                    return True
        return False
    return f


def build_all(opts, info):
    """Modèles léger et détaillé des trois groupes. Rend {groupe: (objet léger, [objets détaillés])}, moitié B
    (objet léger posé, pour l'export local), et le sol."""
    jeu, det = coll("jeu"), coll("detail")
    t0 = time.time()
    HA, A_lo = hull(-1, False, jeu)
    HB, B_lo = hull(+1, False, jeu)
    sol = ground_plane(coll("sol"))
    # bâche : simulée une fois sur le modèle léger posé (le détaillé et le léger en viennent tous les deux)
    zc = max((A_lo.matrix_world @ v.co).z for v in A_lo.data.vertices)
    ta = math.radians(TARP_ANGLE)
    rt = 2.35
    tc = A_lo.matrix_world @ Vector((rt * math.cos(ta), rt * math.sin(ta), F.z_top(rt) + 0.03))
    tt = A_lo.matrix_world.to_3x3() @ Vector((-math.sin(ta), math.cos(ta), 0))
    proxy = collision_proxy(HA, A_lo, det)
    ax = A_lo.matrix_world @ Vector((0, 0, 0))
    tarp_src = F.tarp_sim(det, [proxy, sol], (tc.x, tc.y, tc.z), math.atan2(tt.y, tt.x), (ax.x, ax.y), 2.25, frames=110)
    bpy.data.objects.remove(proxy, do_unlink=True)
    tarp_src.hide_render = True
    print("  bâche simulée (%.0f s)" % (time.time() - t0))
    exA_lo = extras_A(HA, A_lo, tarp_src, False, jeu)
    HA2, A_hi = hull(-1, True, det)
    HB2, B_hi = hull(+1, True, det)
    exA_hi = extras_A(HA2, A_hi, tarp_src, True, det)
    axisA = A_lo.matrix_world @ Vector((0, 0, 0))
    avoid = avoid_fn([A_lo, B_lo], axisA)
    D_lo = F.debris(jeu, False, DEBRIS, avoid)
    D_hi = F.debris(det, True, DEBRIS, avoid)
    for o in (D_lo, D_hi):
        set_cut(o, 0.35)
    # A léger : coque (transformation appliquée) + bâche et pose de l'armée, un seul objet
    B_local = B_lo.copy(); B_local.data = B_lo.data.copy(); B_local.name = "B_local"
    jeu.objects.link(B_local)
    B_local.matrix_world = Matrix.Identity(4); B_local.hide_render = True; B_local.hide_viewport = True
    # faces jamais vues par la caméra du jeu (dessous du ventre, dessous des sacs et des éclats)
    pr = {"A": prune_hidden(A_lo, [A_lo.matrix_world]) + sum(prune_hidden(o, [o.matrix_world]) for o in exA_lo),
          "B": prune_hidden(B_lo, [B_lo.matrix_world, trailer_matrix()]), "D": prune_hidden(D_lo, [D_lo.matrix_world])}
    info["faces_cachees_enlevees"] = pr
    B_local.data = B_lo.data.copy()
    if "--apercu" not in opts:
        # uv : coque de A à gauche ; bâche, pose de l'armée, éclats et débris D en bas à droite ; B en haut à droite
        unwrap([A_lo], REGION["A"])
        unwrap(exA_lo + [D_lo], REGION["AD"])
        unwrap([B_lo], REGION["B"])
    F.bake_transform(A_lo)
    A_lo = F.join([A_lo] + exA_lo, "A_jeu")
    F.clip_below(A_lo)                    # A est enfoncée de 12 cm : rien sous le sol
    F.clip_below(D_lo)
    info["triangles"] = {"A": tri_count(A_lo), "B": tri_count(B_lo), "D": tri_count(D_lo)}
    info["triangles_detail"] = {"A": tri_count(A_hi) + sum(tri_count(o) for o in exA_hi), "B": tri_count(B_hi),
                                "D": tri_count(D_hi)}
    info["axe_A"] = [round(axisA.x, 3), round(axisA.y, 3)]
    print("  modèles : triangles %s ; détaillés %s (%.0f s)" % (info["triangles"], info["triangles_detail"], time.time() - t0))
    groups = {"A": (A_lo, [A_hi] + exA_hi), "B": (B_lo, [B_hi]), "D": (D_lo, [D_hi])}
    return groups, B_local, sol


# ------------------------------------------------------------------ dépliage des uv, par zone
def unwrap(objs, region, margin=0.004):
    """Smart UV Project (densité égale), îles des matières de SMALL réduites, rangement dans la zone (u0, v0, u1, v1)
    sans déformer les pixels : les uv sont d'abord écrasés selon le rapport largeur / hauteur de la zone."""
    u0, v0, u1, v1 = region
    W, H = (u1 - u0), (v1 - v0)
    su, sv = min(1.0, H / W), min(1.0, W / H)
    C.select_only(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, area_weight=0.0, correct_aspect=True,
                             scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in objs:
        shrink_islands(ob, SMALL)
        for d in ob.data.uv_layers.active.data:
            d.uv = (d.uv[0] * su, d.uv[1] * sv)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=(su == sv == 1.0), margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in objs:
        for d in ob.data.uv_layers.active.data:
            d.uv = (u0 + W * d.uv[0], v0 + H * d.uv[1])


def shrink_islands(ob, scales):
    """Réduit les îles d'uv dont les faces ont une matière de scales (autour du centre de chaque île)."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    uvl = bm.loops.layers.uv.active
    parent = list(range(len(bm.faces)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]; i = parent[i]
        return i
    bm.faces.ensure_lookup_table()
    for e in bm.edges:
        lf = e.link_loops
        if len(lf) != 2:
            continue
        a, b = lf
        # même île si les deux faces ont les mêmes uv sur l'arête
        if (a[uvl].uv - b.link_loop_next[uvl].uv).length < 1e-6 and (a.link_loop_next[uvl].uv - b[uvl].uv).length < 1e-6:
            ra, rb = find(a.face.index), find(b.face.index)
            if ra != rb:
                parent[ra] = rb
    groups = {}
    for f in bm.faces:
        groups.setdefault(find(f.index), []).append(f)
    names = [m.name if m else "" for m in me.materials]
    for faces in groups.values():
        cats = [names[f.material_index] if f.material_index < len(names) else "" for f in faces]
        k = min(scales.get(c, 1.0) for c in cats)
        if k >= 1.0:
            continue
        loops = [l for f in faces for l in f.loops]
        c = sum((l[uvl].uv for l in loops), Vector((0, 0))) / len(loops)
        for l in loops:
            l[uvl].uv = c + (l[uvl].uv - c) * k
    bm.to_mesh(me); bm.free()


def texel_density(ob, size=TEX):
    a3 = auv = 0.0
    uv = ob.data.uv_layers.active.data
    for p in ob.data.polygons:
        a3 += p.area
        pts = [uv[i].uv for i in p.loop_indices]
        s = 0.0
        for i in range(len(pts)):
            x0, y0 = pts[i]; x1, y1 = pts[(i + 1) % len(pts)]
            s += x0 * y1 - x1 * y0
        auv += abs(s) / 2
    return math.sqrt(auv * size * size / max(a3, 1e-9))


# ------------------------------------------------------------------ passes de cuisson (nœuds)
def _albedo(m):
    nt, em = C._nodes(m)
    cat = m["cat"]
    base = C._c(CATS[cat][1])
    tc = nt.nodes.new("ShaderNodeTexCoord")
    P = tc.outputs["Object"]
    x, y, z = C._sep(nt, P)
    col = base
    if cat in ("coque", "dessous", "eclat"):
        # panneaux : joints radiaux tous les 15° et cercles (r = 1,9 ; 2,5) ; teinte par panneau ; hublots au bord
        ang = C._math(nt, "ARCTAN2", y, x)
        r = C._math(nt, "SQRT", C._math(nt, "ADD", C._math(nt, "MULTIPLY", x, x), C._math(nt, "MULTIPLY", y, y)))
        k = C._math(nt, "DIVIDE", ang, math.radians(15))
        fr = C._math(nt, "FRACT", k)
        seam_r = C._math(nt, "LESS_THAN", C._math(nt, "MULTIPLY", C._math(nt, "ABSOLUTE", C._math(nt, "SUBTRACT", fr, 0.5)), -1.0), -0.47)
        ring = C._math(nt, "MINIMUM", C._math(nt, "ABSOLUTE", C._math(nt, "SUBTRACT", r, 1.9)),
                       C._math(nt, "ABSOLUTE", C._math(nt, "SUBTRACT", r, 2.5)))
        seam_c = C._math(nt, "LESS_THAN", ring, 0.012)
        seam = C._math(nt, "MAXIMUM", seam_r, seam_c)
        # teinte par panneau (secteur x anneau)
        pid = C._math(nt, "ADD", C._math(nt, "FLOOR", k), C._math(nt, "MULTIPLY", C._math(nt, "FLOOR", C._math(nt, "DIVIDE", r, 0.6)), 31.0))
        wn = nt.nodes.new("ShaderNodeTexWhiteNoise"); wn.noise_dimensions = "1D"
        nt.links.new(pid, wn.inputs["W"])
        tint = C._math(nt, "ADD", C._math(nt, "MULTIPLY", wn.outputs["Value"], 0.16), 0.92)
        c0 = C._mix(nt, C._math(nt, "SUBTRACT", 1.0, tint), base, C._c((92, 90, 84)))
        V = F.OVNI
        if V == "0":
            col = C._mix(nt, C._math(nt, "MULTIPLY", seam, 0.38), c0, C._c((70, 68, 62)))
        else:
            # versions de l'ovni : joints plus marqués (le jeu les montre à 4 fois plus de pixels par morceau)
            if V in ("B", "C") and cat == "coque":
                # B, C : trois anneaux de tôle, plus sombres vers le bord (lecture « soucoupe » de loin)
                c0 = C._mix(nt, C._math(nt, "MULTIPLY", C._math(nt, "GREATER_THAN", r, 1.9), 0.30), c0, C._c((104, 106, 108)))
                c0 = C._mix(nt, C._math(nt, "MULTIPLY", C._math(nt, "GREATER_THAN", r, 2.5), 0.40), c0, C._c((92, 94, 98)))
            col = C._mix(nt, C._math(nt, "MULTIPLY", seam, 0.62), c0, C._c((58, 56, 52)))
        if cat != "eclat":
            # hublots : bande du bord (r > 2,93), un tous les 20° ; 0.6.9 : centrés sur l'équateur (à moitié sous la
            # soucoupe) ; versions : un peu au-dessus (z = 0,10, vus de la caméra du jeu), bande du bord plus sombre,
            # verre avec un reflet
            zc = 0.0 if V == "0" else 0.10
            kh = C._math(nt, "FRACT", C._math(nt, "DIVIDE", ang, math.radians(20)))
            du = C._math(nt, "MULTIPLY", C._math(nt, "SUBTRACT", kh, 0.5), math.radians(20) * 3.0)
            dz = C._math(nt, "SUBTRACT", z, zc)
            dd = C._math(nt, "SQRT", C._math(nt, "ADD", C._math(nt, "MULTIPLY", du, du), C._math(nt, "MULTIPLY", dz, dz)))
            inrim = C._math(nt, "GREATER_THAN", r, 2.93)
            if V != "0":
                band = C._c((84, 86, 90)) if V in ("B", "C") else C._c((110, 108, 102))
                col = C._mix(nt, C._math(nt, "MULTIPLY", inrim, 0.75 if V in ("B", "C") else 0.45), col, band)
            rg, rf = {"0": (0.085, 0.11), "A": (0.085, 0.118)}.get(V, (0.10, 0.14))
            glass = C._math(nt, "MULTIPLY", C._math(nt, "LESS_THAN", dd, rg), inrim)
            frame = C._math(nt, "MULTIPLY", C._math(nt, "LESS_THAN", dd, rf), inrim)
            fcol = {"0": (96, 92, 84), "A": (124, 122, 116)}.get(V, (70, 72, 76))
            col = C._mix(nt, frame, col, C._c(fcol))
            col = C._mix(nt, glass, col, C._c((46, 52, 50) if V == "0" else (34, 40, 42)))
            if V != "0":
                # reflet du ciel en haut du verre (croissant)
                hl = C._math(nt, "MULTIPLY", glass, C._math(nt, "GREATER_THAN", dz, 0.035))
                col = C._mix(nt, C._math(nt, "MULTIPLY", hl, 0.55), col, C._c((96, 106, 106)))
    elif cat == "interieur":
        # matelas d'isolant (carreaux), tôle sombre entre eux
        a = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", C._math(nt, "ADD", x, z), 3.2))
        b = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", C._math(nt, "SUBTRACT", y, z), 3.2))
        pad = C._math(nt, "MULTIPLY", C._math(nt, "LESS_THAN", C._math(nt, "ABSOLUTE", C._math(nt, "SUBTRACT", a, 0.5)), 0.42),
                      C._math(nt, "LESS_THAN", C._math(nt, "ABSOLUTE", C._math(nt, "SUBTRACT", b, 0.5)), 0.42))
        n = C._noise(nt, P, 3.0, 3.0, 0.6, w=4.0)
        pad = C._math(nt, "MULTIPLY", pad, C._math(nt, "GREATER_THAN", n, 0.38))
        col = C._mix(nt, C._math(nt, "MULTIPLY", pad, 0.45), base, C._c((132, 122, 96)))
    elif cat == "pont":
        a = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", C._math(nt, "ADD", x, C._math(nt, "MULTIPLY", y, 0.3)), 14.0))
        col = C._mix(nt, C._math(nt, "LESS_THAN", a, 0.35), base, C._c((54, 52, 48)))
    elif cat == "plancher":
        a = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", x, 2.2))
        b = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", y, 2.2))
        j = C._math(nt, "MAXIMUM", C._math(nt, "LESS_THAN", a, 0.04), C._math(nt, "LESS_THAN", b, 0.04))
        col = C._mix(nt, j, base, C._c((48, 46, 43)))
    elif cat in ("cuivre", "bobine"):
        n = C._noise(nt, P, 4.0, 3.0, 0.6, w=9.0)
        vg = C._smooth(nt, 0.52, 0.66, n)
        c0 = base
        if cat == "bobine":
            sp = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", z, 38.0))
            if F.OVNI == "0":
                c0 = C._mix(nt, C._math(nt, "LESS_THAN", sp, 0.45), base, C._c((88, 62, 42)))
            else:
                # versions : spires plus serrées et plus sombres, cerclages d'acier tous les 20 cm (pas des rondins)
                sp = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", z, 44.0))
                c0 = C._mix(nt, C._math(nt, "LESS_THAN", sp, 0.5), base, C._c((70, 48, 34)))
                strap = C._math(nt, "LESS_THAN", C._math(nt, "FRACT", C._math(nt, "MULTIPLY", z, 5.0)), 0.14)
                c0 = C._mix(nt, strap, c0, C._c((78, 80, 82)))
        if F.OVNI == "0":
            col = C._mix(nt, C._math(nt, "MULTIPLY", vg, 0.75), c0, C._c((96, 112, 98)))
        else:
            vg = C._smooth(nt, 0.46, 0.62, n)
            col = C._mix(nt, C._math(nt, "MULTIPLY", vg, 0.85), c0, C._c((92, 116, 100)))
    elif cat == "bache":
        # toile olive : trame, taches d'eau plus sombres, plaques délavées
        n1 = C._noise(nt, P, 1.6, 3.0, 0.6, w=12.0)
        n2 = C._noise(nt, P, 6.0, 2.0, 0.6, w=15.0)
        c0 = C._mix(nt, C._smooth(nt, 0.45, 0.70, n1), base, C._c((112, 114, 84)))
        col = C._mix(nt, C._math(nt, "MULTIPLY", C._smooth(nt, 0.6, 0.75, n2), 0.5), c0, C._c((70, 74, 54)))
    elif cat == "corde":
        k = C._math(nt, "FRACT", C._math(nt, "MULTIPLY", C._math(nt, "ADD", C._math(nt, "ADD", x, y), z), 40.0))
        col = C._mix(nt, C._math(nt, "LESS_THAN", k, 0.4), base, C._c((112, 96, 66)))
    elif cat == "bois":
        k = C._noise(nt, C._comb_vec(nt, C._math(nt, "MULTIPLY", x, 3.0), C._math(nt, "MULTIPLY", y, 3.0), C._math(nt, "MULTIPLY", z, 30.0)), 1.0, 3.0, 0.6)
        col = C._mix(nt, C._math(nt, "MULTIPLY", k, 0.6), base, C._c((70, 54, 40)))
    elif cat == "sac":
        n = C._noise(nt, P, 9.0, 2.0, 0.6, w=19.0)
        col = C._mix(nt, C._math(nt, "MULTIPLY", n, 0.4), base, C._c((104, 92, 66)))
    elif cat in ("verre", "verre_dedans"):
        n = C._noise(nt, P, 5.0, 2.0, 0.6, w=23.0)
        col = C._mix(nt, C._math(nt, "MULTIPLY", C._smooth(nt, 0.55, 0.7, n), 0.5), base, C._c((84, 90, 86)))
    elif cat == "membrure":
        # trous d'allègement peints dans les membrures (sombres)
        r = C._math(nt, "SQRT", C._math(nt, "ADD", C._math(nt, "MULTIPLY", x, x), C._math(nt, "MULTIPLY", y, y)))
        kr = C._math(nt, "FRACT", C._math(nt, "DIVIDE", r, 0.42))
        hole = C._math(nt, "LESS_THAN", C._math(nt, "ADD", C._math(nt, "MULTIPLY", C._math(nt, "SUBTRACT", kr, 0.5), C._math(nt, "SUBTRACT", kr, 0.5)),
                                                C._math(nt, "MULTIPLY", C._math(nt, "SUBTRACT", z, -0.10), C._math(nt, "SUBTRACT", z, -0.10))), 0.018)
        col = C._mix(nt, C._math(nt, "MULTIPLY", hole, 0.85), base, C._c((40, 38, 35)))
    if isinstance(col, tuple):
        em.inputs["Color"].default_value = col
    else:
        nt.links.new(col, em.inputs["Color"])


def _edge(m):
    nt, em = C._nodes(m)
    bev = nt.nodes.new("ShaderNodeBevel"); bev.samples = 8; bev.inputs["Radius"].default_value = 0.02
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    d = nt.nodes.new("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs[0], d.inputs[0]); nt.links.new(geo.outputs["Normal"], d.inputs[1])
    e = C._math(nt, "MULTIPLY", C._math(nt, "SUBTRACT", 1.0, d.outputs["Value"]), 6.0, clamp=True)
    nt.links.new(C._comb(nt, e, CATS[m["cat"]][0] / 32.0, 0.0), em.inputs["Color"])


def _geo(m):
    nt, em = C._nodes(m)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    at = nt.nodes.new("ShaderNodeAttribute"); at.attribute_type = "GEOMETRY"; at.attribute_name = "kv_cut"
    nz = C._sep(nt, geo.outputs["Normal"])[2]
    h = C._sep(nt, geo.outputs["Position"])[2]
    nt.links.new(C._comb(nt, C._math(nt, "ADD", C._math(nt, "MULTIPLY", nz, 0.5), 0.5), C._math(nt, "DIVIDE", h, 3.0),
                         at.outputs["Fac"]), em.inputs["Color"])


def _noise_pass(m):
    nt, em = C._nodes(m)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    P = tc.outputs["Geometry"] if False else tc.outputs["Object"]
    x, y, z = C._sep(nt, P)
    a = C._noise(nt, P, 3.2, 4.0, 0.6, w=33.0)
    sp = C._noise(nt, C._comb_vec(nt, C._math(nt, "MULTIPLY", x, 5.0), C._math(nt, "MULTIPLY", y, 5.0), C._math(nt, "MULTIPLY", z, 1.6)),
                  1.0, 3.0, 0.6, w=41.0)
    ch = C._noise(nt, P, 30.0, 2.0, 0.6, w=55.0)
    nt.links.new(C._comb(nt, a, sp, ch), em.inputs["Color"])


PASSES = {"albedo": _albedo, "edge": _edge, "geo": _geo, "noise": _noise_pass}


def set_pass(objs, pname):
    done = set()
    for ob in objs:
        for m in ob.data.materials:
            if m and m.name not in done and "cat" in m:
                m.use_nodes = True
                PASSES[pname](m); done.add(m.name)


# ------------------------------------------------------------------ cuisson
def bake_group(g, low, highs, occluders, opts):
    """Toutes les passes d'un groupe, dans une image BAKE x BAKE (seule sa zone compte)."""
    sc = bpy.context.scene
    keep = set(highs) | set(occluders)
    hidden = []
    for o in sc.objects:
        if o.type == "MESH" and o not in keep and o is not low and not o.hide_render:
            o.hide_render = True; hidden.append(o)
    for attr in ("visible_camera", "visible_diffuse", "visible_glossy", "visible_transmission",
                 "visible_volume_scatter", "visible_shadow"):
        setattr(low, attr, False)
    mats_low = list(low.data.materials)
    passes = {}
    S = 4 if "--vite" in opts else 16
    for pname, ptype, samples in (("albedo", "EMIT", 4), ("ao", "AO", 24 if "--vite" in opts else 96),
                                   ("edge", "EMIT", S), ("geo", "EMIT", 1), ("noise", "EMIT", 1)):
        if ptype == "EMIT":
            set_pass(highs, pname)
        img = C.new_float_image("passe_%s_%s" % (g, pname), BAKE, BAKE)
        passes[pname] = C.bake(low, highs, ptype, img, samples, extrusion=0.045, ray=0.12, margin=12)
        bpy.data.images.remove(img)
    low.data.materials.clear()
    for m in mats_low:
        low.data.materials.append(m)
    for attr in ("visible_camera", "visible_diffuse", "visible_glossy", "visible_transmission",
                 "visible_volume_scatter", "visible_shadow"):
        setattr(low, attr, True)
    for o in hidden:
        o.hide_render = False
    return passes


def composite(per_group):
    """Assemble les passes des trois groupes selon leurs zones (rectangles de la texture)."""
    out = {}
    u0, v0, u1, v1 = REGION["B"]
    y0, y1, x0, x1 = int(v0 * BAKE), int(v1 * BAKE), int(u0 * BAKE), int(u1 * BAKE)
    for pname in per_group["AD"]:
        full = per_group["AD"][pname].copy()
        full[y0:y1, x0:x1] = per_group["B"][pname][y0:y1, x0:x1]
        out[pname] = full
    return out


# ------------------------------------------------------------------ peinture « esprit du jeu »
def paint(P, seed=17):
    """Peinture depuis les passes (tableaux h x w, ligne 0 = bas) : lumière douce peinte, occlusion, taches, usure des
    arêtes, suie et tôle brûlée près de la cassure, terre en bas, poussière dessus ; couleurs 0-255."""
    S, mixc = C.smooth, C.mixc
    c = P["albedo"][..., :3] * 255.0
    ao = np.clip(P["ao"][..., 0], 0, 1)
    edge = P["edge"][..., 0]
    cid = np.round(P["edge"][..., 1] * 32).astype(int)
    nz = P["geo"][..., 0] * 2 - 1
    h = P["geo"][..., 1] * 3.0
    cut = np.clip(P["geo"][..., 2], 0, 1)
    rn, sp, chn = P["noise"][..., 0], P["noise"][..., 1], P["noise"][..., 2]

    def isin(*names):
        return np.isin(cid, [CATS[n][0] for n in names])
    metal = isin(*METAL_PEINT)
    cloth = isin("bache", "sac", "corde")
    glass = isin("verre", "verre_dedans", "cristal")
    inside = isin("interieur", "pont", "plancher", "verre_dedans")
    torn = isin("tranche")
    # lumière peinte (le jeu éclaire à plat) : dessus +10 %, côtés plus clairs en haut, dessous -18 %
    up = nz > 0.55
    down = nz < -0.45
    light = np.where(up, 1.07, np.where(down, 0.84, 0.96 + 0.08 * S(0.1, 1.6, h)))
    c = c * light[..., None]
    # occlusion ambiante cuite : creux -25 à -40 %, jamais noir
    c = c * (0.72 + 0.28 * ao ** 1.15)[..., None]
    # taches à moyenne échelle, crasse en plaques sur la coque (pluie, fumée, boue séchée)
    c = c * (0.88 + 0.22 * S(0.3, 0.7, rn))[..., None]
    grime = np.clip((S(0.45, 0.75, sp) * 0.55 + S(0.55, 0.8, rn) * 0.35), 0, 0.6) * metal
    c = mixc(c, (96, 90, 78), grime * 0.55)
    convex = edge * S(0.5, 0.9, ao)
    # usure des arêtes : métal clair sur les arêtes vives, éclats de peinture
    c = np.where(metal[..., None], mixc(c, (176, 172, 160), np.clip(convex * 1.6, 0, 1) * 0.55), c)
    chip = (chn > 0.68) & (convex > 0.10) & metal
    c = np.where(chip[..., None], mixc(c, (108, 104, 96), np.full(cid.shape, 0.55, np.float32)), c)
    # suie et tôle brûlée près de la cassure et des déchirures (traînées), bord déchiré presque noir de suie
    streak = 0.55 + 0.45 * S(0.3, 0.7, sp)
    ks = np.clip(cut ** 1.8 * streak * 0.70, 0, 0.6) * (~glass) * (~cloth)
    ks = np.where(torn, np.clip(0.35 + 0.30 * cut, 0, 0.62), ks)
    c = mixc(c, (46, 42, 38), ks)
    heat = np.clip(cut ** 2 * 0.5, 0, 0.4) * metal * (sp > 0.45)
    c = mixc(c, (104, 90, 72), heat)
    # vert-de-gris et rouille légère dans les creux du métal intérieur
    c = np.where(inside[..., None], mixc(c, (64, 58, 50), np.clip((rn - 0.55) * 2.0, 0, 0.4)), c)
    # terre du crash : sur le bas (projections), plus forte sur la toile et les sacs posés au sol
    kd = S(0.55, 0.05, h) * (0.35 + 0.8 * sp) * np.where(cloth, 1.0, 0.8)
    c = mixc(c, (98, 84, 63), np.clip(kd, 0, 0.85) * (~glass))
    # poussière sur ce qui regarde le ciel
    c = np.where((up & ~glass)[..., None], mixc(c, (128, 118, 96), 0.10 * (0.6 + 0.6 * rn)), c)
    # verre : un peu de reflet du ciel en haut, terne
    c = np.where((glass & up)[..., None], mixc(c, (92, 98, 96), np.full(cid.shape, 0.18, np.float32)), c)
    return np.clip(c, 0, 255)


def blur_soft(c):
    """Adoucit très légèrement (les arêtes cuites à 2x restent nettes après réduction)."""
    return c


# ------------------------------------------------------------------ export .x (format des sources de refaire.py)
def corner_data(ob, frame):
    """Triangles (3 sommets : position, normale, uv) dans le repère des sources ; faces doubles en plus, retournées.
    frame = "scene" (transformation de l'objet appliquée) ou "local"."""
    me = ob.data.copy()
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(me); bm.free()
    M = ob.matrix_world if frame == "scene" else Matrix.Identity(4)
    N3 = M.to_3x3().inverted().transposed()
    uv = me.uv_layers.active.data
    cn = me.corner_normals
    dbl = me.attributes.get("kv_double")
    tris = []
    for p in me.polygons:
        corners = []
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            P = M @ v
            n = (N3 @ Vector(cn[li].vector)).normalized()
            u = uv[li].uv
            corners.append(((P.x, P.z, -P.y), (n.x, n.z, -n.y), (u[0], 1.0 - u[1])))
        tris.append(tuple(corners))
        if dbl and dbl.data[p.index].value:
            tris.append(tuple((c[0], tuple(-x for x in c[1]), c[2]) for c in corners[::-1]))
    bpy.data.meshes.remove(me)
    return tris


def write_x(path, tris, name, texfile="soucoupe.png"):
    import make_saucer as MS
    index, V, N, UV, Fc = {}, [], [], [], []
    for t in tris:
        ids = []
        for p, n, u in t:
            key = (tuple(round(c, 6) for c in p), tuple(round(c, 6) for c in n), tuple(round(c, 6) for c in u))
            if key not in index:
                index[key] = len(V); V.append(key[0]); N.append(key[1]); UV.append(key[2])
            ids.append(index[key])
        if len(set(ids)) == 3:
            Fc.append(tuple(ids))
    L = ["xof 0303txt 0032"]
    L += MS.TEMPLATES.strip("\n").split("\n")
    L += ["", f"Material {name}_Material {{", " 1.000000;1.000000;1.000000;1.000000;;", " 9.999999;",
          " 0.000000;0.000000;0.000000;;", " 0.000000;0.000000;0.000000;;", "", " TextureFilename {",
          f'  "{texfile}";', " }", "}", "", f"Frame {name} {{", " ", "", " FrameTransformMatrix {",
          "  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;",
          " }", "", f" Mesh {name} {{", f"  {len(V)};"]

    def rows(items, fmt, indent):
        return [indent + fmt(it) + (";;" if i == len(items) - 1 else ";,") for i, it in enumerate(items)]
    f6 = lambda t: ";".join(f"{c:.6f}" for c in t)  # noqa: E731
    tri = lambda t: "3;" + ",".join(str(i) for i in t)  # noqa: E731
    L += rows(V, f6, "  ")
    L += [f"  {len(Fc)};"] + rows(Fc, tri, "  ")
    L += ["", "  MeshNormals {", f"   {len(N)};"] + rows(N, f6, "   ")
    L += [f"   {len(Fc)};"] + rows(Fc, tri, "   ") + ["  }"]
    L += ["", "  MeshMaterialList {", "   1;", f"   {len(Fc)};"]
    L += ["   0" + (";" if i == len(Fc) - 1 else ",") for i in range(len(Fc))]
    L += [f"   {{ {name}_Material }}", "  }"]
    L += ["", "  MeshTextureCoords c1 {", f"   {len(UV)};"] + rows(UV, f6, "   ") + ["  }", " }", "}", ""]
    data = "\n".join(L).replace("-0.000000", "0.000000")
    with open(path, "w", newline="\n") as f:
        f.write(data)
    return len(Fc), len(V)


def normals_sharp(ob, angle=40.0):
    """Normales des sommets : faces lisses, arêtes vives au-delà de angle (et sur les bords des coques)."""
    C.set_sharp(ob, angle)


def viewer_material(name, png):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(png, check_existing=True)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Color"])
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    return m


# ------------------------------------------------------------------ principal
def make(opts):
    reset()
    info = {}
    t0 = time.time()
    groups, B_local, sol = build_all(opts, info)
    for g, (lo, _) in groups.items():
        normals_sharp(lo, 40.0)
    normals_sharp(B_local, 40.0)
    if "--apercu" in opts:
        return groups, info
    info["densite_px_par_m"] = {g: round(texel_density(groups[g][0]), 1) for g in groups}
    print("  uv : densité (px/m) %s" % info["densite_px_par_m"])
    # cuisson : A et D ensemble (copie jointe : leurs îles se partagent la zone du bas à droite), puis B
    C.setup_cycles()
    tmp = []
    for g in ("A", "D"):
        o = groups[g][0].copy(); o.data = groups[g][0].data.copy()
        bpy.context.scene.collection.objects.link(o); tmp.append(o)
    AD = F.join(tmp, "cuisson_AD")
    per = {}
    for g, lo, highs, occ in (("AD", AD, groups["A"][1] + groups["D"][1], [sol]), ("B", groups["B"][0], groups["B"][1], [])):
        t1 = time.time()
        per[g] = bake_group(g, lo, highs, occ, opts)
        print("  %s : passes cuites (%.0f s)" % (g, time.time() - t1))
    bpy.data.objects.remove(AD, do_unlink=True)
    P = composite(per)
    if opts.get("--cache"):
        os.makedirs(opts["--cache"], exist_ok=True)
        np.savez_compressed(os.path.join(opts["--cache"], "passes.npz"), **P)
    c = paint(P)
    # 0.7.0 : la peinture à la taille de la cuisson (2 048), sans grain, d'où soucoupe_textures.py tire la texture de
    # chaque morceau et y met le grain à sa taille finale (le jeu réduit à 256 px les textures des objets du monde :
    # une texture par morceau garde les détails ; sans grain, le fichier pèse deux fois moins)
    C.save_png(c, os.path.join(SOURCES, "soucoupe_2048.png"))
    c = C.down2(c)
    c = C.grain(c, seed=29, amp=4.0)
    png = os.path.join(SOURCES, "soucoupe.png")
    C.save_png(c, png)
    # uv de la moitié B locale = celles de B posée (même maillage)
    B_local.data = groups["B"][0].data.copy()
    # export des sources
    exp = {}
    for g in ("A", "B", "D"):
        ob = groups[g][0]
        if g == "B":
            # la moitié B du cratère est enfoncée de 10 cm : copie coupée au sol (moitie_b.x garde le ventre entier)
            ob = ob.copy(); ob.data = ob.data.copy(); bpy.context.scene.collection.objects.link(ob)
            F.bake_transform(ob); F.clip_below(ob)
        n, nv = write_x(os.path.join(SOURCES, "soucoupe_%s.x" % g), corner_data(ob, "scene"), "soucoupe_%s" % g)
        exp["soucoupe_%s.x" % g] = n
        if g == "B":
            bpy.data.objects.remove(ob, do_unlink=True)
    exp["moitie_b.x"] = write_x(os.path.join(SOURCES, "moitie_b.x"), corner_data(B_local, "local"), "moitie_b")[0]
    info["triangles_exportes"] = exp
    print("  sources écrites : %s" % exp)
    # .blend : modèles du jeu texturés, détaillés (passe couleur)
    vm = viewer_material("soucoupe", png)
    for g, (lo, highs) in groups.items():
        lo.data.materials.clear(); lo.data.materials.append(vm)
        set_pass(highs, "albedo")
    B_local.data.materials.clear(); B_local.data.materials.append(vm)
    for img in [i for i in bpy.data.images if i.name.startswith("passe_")]:
        bpy.data.images.remove(img)
    for m in [m for m in bpy.data.materials if m.name == "cuisson"]:
        bpy.data.materials.remove(m)
    C.save_blend(os.path.join(HERE, "soucoupe.blend"))     # sans le dossier personnel (convoi_commun.save_blend)
    info["duree_s"] = round(time.time() - t0)
    print("  soucoupe : fini en %d s" % info["duree_s"])
    return groups, info


def main():
    cmds, opts = args()
    cmds = cmds or ["tout"]
    v = set_version(opts)
    print("INFO version de l'ovni :", v)
    info = json.load(open(INFOS)) if os.path.exists(INFOS) else {}
    info["ovni"] = v
    if "tout" in cmds or "modeles" in cmds:
        _, I = make(opts)
        info["modeles"] = I
    if "--apercu" not in opts:
        json.dump(info, open(INFOS, "w"), indent=1, ensure_ascii=False)
    if ("tout" in cmds or "rendus" in cmds) and "--apercu" not in opts:
        import soucoupe_rendus
        info["rendus"] = soucoupe_rendus.main(opts)
        json.dump(info, open(INFOS, "w"), indent=1, ensure_ascii=False)
    if "affiche" in cmds:
        import soucoupe_rendus
        soucoupe_rendus.poster_main(opts)


if __name__ == "__main__":
    main()
