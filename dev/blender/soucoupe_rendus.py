"""Rendus Blender de la soucoupe (Knox Visitor 0.2.0) à la caméra du jeu : orthographique, 30° vers le bas, regard
vers le nord-est du repère des sources (c'est la vue du jeu en rotation 0 : la découpe tourne la scène d'un quart de
tour), lumière douce, un personnage du jeu pour l'échelle.

Appelé par soucoupe.py (tout, rendus). Relit les sources écrites (dev/soucoupe/sources/*.x et soucoupe.png) : le
rendu montre ce que la découpe mettra dans le jeu. Le personnage (media/models_X/Skinned/MaleBody.x et
textures/Body/MaleBody01.png du jeu) n'est posé que dans les rendus, pour l'échelle ; il n'est jamais copié dans le
mod. Le sol est peint par des nœuds (herbe, terre retournée, brûlé), sans texture du jeu.

  docs/images/rendu_cratere.png      la moitié A, sa bâche et les débris (cratère du site L : la moitié B est sur la
                                     remorque du convoi)
  docs/images/rendu_soucoupe.png     les deux moitiés et les débris (sites S et M)
  dev/blender/rendus/soucoupe_*_rgba.png : sans sol (mesure pz_style)
  dev/blender/rendus/affiche_fond.png, icone_fond.png : fonds de l'affiche et de l'icône du mod, 512 x 512
    (soucoupe.py -- affiche ; titre, réduction et contour par docs/outils/readme/images_readme.py)
  --avant=<dossier> : avant / après dans ce dossier (hors du dépôt) : avant_*.png (anciennes sources, anciens FBX du
    convoi dans <dossier>/avant/), apres_*.png, apres_rotations.png (la moitié A dans les quatre rotations du site)
"""
import json, math, os, subprocess, sys
import bpy
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import convoi_commun as C  # noqa: E402
from lecture_modeles import read_x  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
SOURCES = os.path.join(ROOT, "dev", "soucoupe", "sources")
MEDIA = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media")
OUT = os.path.join(HERE, "rendus")
GAME = os.path.expanduser("~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                          "Project Zomboid.app/Contents/Java/media")
STYLE = os.path.expanduser("~/.claude/skills/pz-mod-docs/scripts/pz_style.py")
# regard du jeu (rotation 0) dans le repère des sources : depuis le sud-ouest, 30° vers le bas
VIEW = Vector((math.cos(math.radians(30)) / math.sqrt(2), math.cos(math.radians(30)) / math.sqrt(2),
               -math.sin(math.radians(30))))
PX_CASE = 64 / (2 * math.cos(math.radians(45)))       # 1 case = 64 px de large à l'écran (vue de loin)
W, H = 900, 560


# ------------------------------------------------------------------ scène
def scene(transparent=False, samples=64):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    C.setup_cycles(samples)
    sc.cycles.use_denoising = True
    sc.render.film_transparent = transparent
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = sc.world or bpy.data.worlds.new("monde")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.80, 0.80, 0.78, 1)
    bg.inputs["Strength"].default_value = 0.70
    sun = bpy.data.lights.new("soleil", "SUN")
    sun.energy = 0.55; sun.angle = math.radians(40); sun.color = (1.0, 0.97, 0.92)
    so = bpy.data.objects.new("soleil", sun)
    so.rotation_euler = (Vector((-0.30, -0.55, 0.78))).to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(so)
    # lumière d'appoint venue de la caméra, sans ombre : le jeu éclaire les modèles par leurs normales, sans ombre
    # portée sur eux-mêmes (un creux n'y devient jamais noir) ; même réglage pour les rendus avant et après
    fill = bpy.data.lights.new("appoint", "SUN")
    fill.energy = 0.45; fill.angle = math.radians(60); fill.use_shadow = False
    fo = bpy.data.objects.new("appoint", fill)
    fo.rotation_euler = (-VIEW).to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(fo)
    return sc


def ground(painted=True, size=60.0):
    """Sol : herbe, terre retournée et brûlé du cratère (nœuds), ou attrape-ombre (rendus sans sol)."""
    me = bpy.data.meshes.new("sol")
    s = size / 2
    me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    ob = bpy.data.objects.new("sol", me)
    bpy.context.scene.collection.objects.link(ob)
    if not painted:
        ob.is_shadow_catcher = True
        return ob
    m = bpy.data.materials.new("sol")
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    tc = nt.nodes.new("ShaderNodeTexCoord")
    P = tc.outputs["Object"]
    x, y, z = C._sep(nt, P)
    # distance au centre du cratère (ovale étiré vers la glissade, au nord-est), bord bruité
    u = C._math(nt, "MULTIPLY", C._math(nt, "ADD", x, y), 0.7071)
    v = C._math(nt, "MULTIPLY", C._math(nt, "SUBTRACT", y, x), 0.7071)
    uu = C._math(nt, "DIVIDE", C._math(nt, "SUBTRACT", u, 0.6), 1.35)
    d = C._math(nt, "SQRT", C._math(nt, "ADD", C._math(nt, "MULTIPLY", uu, uu), C._math(nt, "MULTIPLY", v, v)))
    n1 = C._noise(nt, P, 0.35, 3.0, 0.6, w=3.0)
    d = C._math(nt, "ADD", d, C._math(nt, "MULTIPLY", C._math(nt, "SUBTRACT", n1, 0.5), 2.2))
    grass = C._mix(nt, C._noise(nt, P, 2.5, 3.0, 0.6, w=5.0), C._c((92, 104, 58)), C._c((120, 124, 70)))
    dirt = C._mix(nt, C._noise(nt, P, 1.8, 3.0, 0.6, w=7.0), C._c((96, 78, 56)), C._c((120, 98, 70)))
    burnt = C._mix(nt, C._noise(nt, P, 1.2, 3.0, 0.6, w=9.0), C._c((48, 42, 36)), C._c((70, 60, 50)))
    col = C._mix(nt, C._smooth(nt, 5.2, 6.0, d), dirt, grass)
    col = C._mix(nt, C._math(nt, "MULTIPLY", C._smooth(nt, 3.6, 2.6, d), 0.85), col, burnt)
    nt.links.new(col, bsdf.inputs["Color"])
    me.materials.append(m)
    return ob


def material(name, png):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(png, check_existing=False)
    tex.image.colorspace_settings.name = "sRGB"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Color"])
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    return m


def mesh_from_x(path, mat, name=None, frame="sources"):
    """Un .x des sources (x est, y haut, z sud ; v = 0 en haut) -> objet Blender (x est, y nord, z haut), normales
    du fichier."""
    v, f, n, nf, uv = read_x(path)
    V = [(p[0], -p[2], p[1]) for p in v]
    me = bpy.data.meshes.new(name or os.path.basename(path))
    me.from_pydata(V, [], [tuple(fc) for fc in f])
    uvl = me.uv_layers.new(name="UVMap")
    for li, lp in enumerate(me.loops):
        u = uv[lp.vertex_index]
        uvl.data[li].uv = (u[0], 1.0 - u[1])
    if n and nf:
        cn = []
        for fi, fc in enumerate(f):
            for k in range(len(fc)):
                q = n[nf[fi][k]]
                cn.append((q[0], -q[2], q[1]))
        me.normals_split_custom_set(cn)
    ob = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(mat)
    return ob


def figure(pos, yaw_deg=200.0, height=1.78):
    """Personnage du jeu (corps d'homme MaleBody.x, peau MaleBody01.png), pour l'échelle seulement."""
    path = os.path.join(GAME, "models_X/Skinned/MaleBody.x")
    png = os.path.join(GAME, "textures/Body/MaleBody01.png")
    if not os.path.exists(path):
        return None
    v, f, n, nf, uv = read_x(path)
    ys = [p[1] for p in v]
    s = height / (max(ys) - min(ys))
    y0 = min(ys)
    V = [(p[0] * s, -p[2] * s, (p[1] - y0) * s) for p in v]
    me = bpy.data.meshes.new("personnage")
    me.from_pydata(V, [], [tuple(fc) for fc in f])
    uvl = me.uv_layers.new(name="UVMap")
    for li, lp in enumerate(me.loops):
        u = uv[lp.vertex_index]
        uvl.data[li].uv = (u[0], 1.0 - u[1])
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new("personnage", me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(material("personnage", png))
    ob.location = Vector(pos)
    ob.rotation_euler = (0, 0, math.radians(yaw_deg))
    return ob


# ------------------------------------------------------------------ caméra
def view_axes():
    right = VIEW.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(VIEW).normalized()
    return right, up


def camera(center, px_per_unit, w=W, h=H):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("camera_jeu")
    cam.type = "ORTHO"
    cam.ortho_scale = max(w, h) / px_per_unit
    cam.clip_start = 0.1; cam.clip_end = 200
    co = bpy.data.objects.new("camera_jeu", cam)
    sc.collection.objects.link(co)
    co.location = Vector(center) - VIEW * 60
    co.rotation_euler = VIEW.to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.resolution_x = w; sc.render.resolution_y = h; sc.render.resolution_percentage = 100
    return co


def bounds(objs):
    right, up = view_axes()
    xs, ys = [], []
    bpy.context.view_layer.update()
    for o in objs:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            xs.append(p.dot(right)); ys.append(p.dot(up))
    return min(xs), max(xs), min(ys), max(ys)


def frame(objs, px, margin=10):
    x0, x1, y0, y1 = bounds(objs)
    right, up = view_axes()
    w = int((x1 - x0) * px) + 2 * margin
    h = int((y1 - y0) * px) + 2 * margin
    camera(right * ((x0 + x1) / 2) + up * ((y0 + y1) / 2), px, w, h)


def render(path, samples):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    return path


def style_note(png):
    r = subprocess.run(["python3", "-I", "-B", STYLE, "mesure", png, "--type=rendu", "--json"], capture_output=True, text=True)
    try:
        return json.loads(r.stdout)[0]["note"]
    except Exception:
        return None


# ------------------------------------------------------------------ la soucoupe
def saucer(src, groups, png=None):
    mat = material("soucoupe_" + os.path.basename(src), png or os.path.join(src, "soucoupe.png"))
    return [mesh_from_x(os.path.join(src, "soucoupe_%s.x" % g), mat) for g in groups]


def crater_shot(src, groups, path, samples, png=None, transparent=False, fig=True):
    """Même cadrage et même échelle que les anciens rendus (900 x 560, centre de la scène, 1,6 x 1 case = 64 px)."""
    scene(transparent, samples)
    ground(painted=not transparent)
    objs = saucer(src, groups, png)
    if fig:
        figure((4.0, -4.4, 0.0), 215.0)
    right, up = view_axes()
    camera(right * 0.0 + up * 0.0 + Vector((0.25, 0.25, 0.0)) + up * 0.95, PX_CASE * 1.55)
    render(path, samples)
    return objs


def poster_shot(path, samples, size=512, groups=("A", "D")):
    """Fond de l'affiche du mod (0.2.0) : le cratère du site L (moitié A sous sa bâche, débris) sur le sol peint, sans
    personnage, à la caméra du jeu, en carré. L'épave remplit le bas ; le haut reste libre pour le titre, posé ensuite
    par docs/outils/readme/images_readme.py (cible affiche)."""
    scene(False, samples)
    ground(painted=True)
    objs = saucer(SOURCES, groups)
    x0, x1, y0, y1 = bounds(objs)
    right, up = view_axes()
    # cadrer aussi le brûlé du cratère : l'ovale de ground() à d = 3 (le brûlé finit entre 2,6 et 3,6)
    ring = []
    for k in range(72):
        a = 2 * math.pi * k / 72
        u, v = 0.6 + 1.35 * 3.0 * math.cos(a), 3.0 * math.sin(a)
        ring.append(Vector(((u - v) / math.sqrt(2), (u + v) / math.sqrt(2), 0.0)))
    x0 = min([x0] + [p.dot(right) for p in ring]); x1 = max([x1] + [p.dot(right) for p in ring])
    y0 = min([y0] + [p.dot(up) for p in ring])
    px = size * 0.90 / (x1 - x0)
    cx = (x0 + x1) / 2
    cy = y0 + size / (2 * px) - size * 0.08 / px          # bas du brûlé à 8 % du bas : le titre a le haut
    camera(right * cx + up * cy, px, size, size)
    render(path, samples)
    return path


def icon_shot(path, samples, size=512, elev=45.0):
    """Fond de l'icône du mod : la moitié A seule (groupe A : coque, bâche et éclats qui la suivent), fond transparent,
    vue d'un peu plus haut (45°) pour que la cassure se lise en 64 x 64. images_readme.py la réduit (8 x 8 -> 1 px),
    enlève les éclats isolés et pose le contour sombre des icônes du jeu."""
    global VIEW
    keep = VIEW
    VIEW = Vector((math.cos(math.radians(elev)) / math.sqrt(2), math.cos(math.radians(elev)) / math.sqrt(2),
                   -math.sin(math.radians(elev))))
    try:
        scene(True, samples)
        objs = saucer(SOURCES, ("A",))
        x0, x1, y0, y1 = bounds(objs)
        right, up = view_axes()
        px = (size - 24) / max(x1 - x0, y1 - y0)
        camera(right * ((x0 + x1) / 2) + up * ((y0 + y1) / 2), px, size, size)
        render(path, samples)
    finally:
        VIEW = keep
    return path


def poster_main(opts=None):
    opts = opts or {}
    S = 24 if "--vite" in opts else 128
    path = poster_shot(os.path.join(OUT, "affiche_fond.png"), S)
    ico = icon_shot(os.path.join(OUT, "icone_fond.png"), S)
    print("  affiche : %s ; icône : %s" % (path, ico))
    return path


def rgba_shot(src, groups, path, samples, png=None):
    scene(True, samples)
    objs = saucer(src, groups, png)
    frame(objs, PX_CASE * 1.5, margin=8)
    render(path, samples)
    return style_note(path)


def rotations_shot(src, path, samples, groups=("A", "D")):
    """Le cratère du site L (moitié A et débris) dans les quatre rotations du site, à la caméra du jeu : la scène
    tourne d'un bloc autour de son centre, comme le jeu tourne chaque groupe autour de sa case avec sa place dans la
    scène (KnoxVisitor.Saucer.pairOffset). Le personnage reste au même endroit de l'image."""
    files = []
    c0 = Vector((0.2, 0.4, 0.0))
    for r in (0, 90, 180, 270):
        scene(False, samples)
        ground(painted=True)
        objs = saucer(src, groups)
        for o in objs:
            o.matrix_world = Matrix.Translation(c0) @ Matrix.Rotation(math.radians(-r), 4, "Z") @ Matrix.Translation(-c0)
        figure(c0 + Vector((2.9, -3.7, 0.0)), 215.0)
        camera(c0 + Vector((0, 0, 0.9)), PX_CASE * 1.25, 640, 440)
        files.append(render(os.path.join(os.path.dirname(path), "_rot_%d.png" % r), samples))
    montage(files, path, ["ROTATION 0", "ROTATION 90", "ROTATION 180", "ROTATION 270"])
    for f in files:
        os.remove(f)
    return path


def load_rgba(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(h, w, 4)[::-1] * 255.0          # ligne 0 = haut


def montage(files, path, labels, cols=2):
    imgs = [load_rgba(f) for f in files]
    h, w = imgs[0].shape[:2]
    rows = (len(imgs) + cols - 1) // cols
    pad = 6
    canvas = np.zeros((rows * (h + pad) + pad, cols * (w + pad) + pad, 4), np.float32)
    canvas[..., :3] = (40, 40, 38); canvas[..., 3] = 255
    for k, im in enumerate(imgs):
        r, c = divmod(k, cols)
        y, x = pad + r * (h + pad), pad + c * (w + pad)
        canvas[y:y + h, x:x + w, :3] = im[..., :3]
        text_px(canvas, labels[k], x + 8, y + 8, (232, 226, 200), 2)
    save_canvas(canvas, path)


def text_px(canvas, s, x, y, col, scale=2):
    cx = x
    for ch in s:
        for r, row in enumerate(C.font5x7_rows(ch)):
            for c, v in enumerate(row):
                if v == "#":
                    canvas[y + r * scale:y + (r + 1) * scale, cx + c * scale:cx + (c + 1) * scale, :3] = col
        cx += 6 * scale


def save_canvas(canvas, path):
    h, w = canvas.shape[:2]
    img = bpy.data.images.new("planche", w, h, alpha=True)
    img.pixels.foreach_set((canvas[::-1] / 255.0).astype(np.float32).ravel())
    img.filepath_raw = path; img.file_format = "PNG"; img.save()
    bpy.data.images.remove(img)


# ------------------------------------------------------------------ la remorque du convoi
def convoy_shot(models_dir, tex_dir, path, samples, transparent=False):
    """Le tracteur et la remorque (avec la moitié B) comme rendus.py, depuis les FBX donnés."""
    import convoi_mesures as CM
    scene(transparent, samples)
    if not transparent:
        ground(painted=False)
    objs = []
    for key, name, origin in (("tracteur", "KV_ArmyTractor", (0, 0, 0)),
                              ("remorque", "KV_ArmyLowboyTrailer", (0, CM.KINGPIN_Z - CM.FIFTH_Z, 0))):
        mat = material(name, os.path.join(tex_dir, name + ".png"))
        root = bpy.data.objects.new(key, None)
        bpy.context.scene.collection.objects.link(root)
        body = import_fbx(os.path.join(models_dir, name + ".fbx"), mat)
        body.parent = root
        objs.append(body)
        sb = os.path.join(models_dir, "KV_ConvoySaucer.fbx")
        if key == "remorque" and os.path.exists(sb):
            # 0.7.0 : la moitié B, modèle et texture à part (pièce KV_CargoSaucer, offset 0)
            o = import_fbx(sb, material("KV_ConvoySaucer", os.path.join(tex_dir, "KV_ConvoySaucer.png")))
            o.parent = root
            objs.append(o)
        models = {"Wheel": import_fbx(os.path.join(models_dir, name + "Wheel.fbx"), mat),
                  "Axle": import_fbx(os.path.join(models_dir, name + "Axle.fbx"), mat)}
        r = CM.TRACTOR_R if key == "tracteur" else CM.TRAILER_R
        for wname, (x, z, model, mx) in CM.PHYS[key].items():
            o = models[model].copy(); bpy.context.scene.collection.objects.link(o)
            o.location = Vector(C.to_blender((x + mx, r, z)))
            o.parent = root
        for m in models.values():
            m.hide_render = True
        root.location = Vector(origin)
        root.rotation_euler = (0, 0, math.radians(270 - 90))
    # même caméra que rendus.py (regard vers le nord-ouest du monde du jeu)
    v = Vector((-math.cos(math.radians(30)) / math.sqrt(2), math.cos(math.radians(30)) / math.sqrt(2), -math.sin(math.radians(30))))
    right = v.cross(Vector((0, 0, 1))).normalized(); up = right.cross(v).normalized()
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ q.co for o in objs for q in o.data.vertices]
    xs = [p.dot(right) for p in pts]; ys = [p.dot(up) for p in pts]
    cen = right * ((min(xs) + max(xs)) / 2) + up * ((min(ys) + max(ys)) / 2)
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("camera_jeu"); cam.type = "ORTHO"
    px = PX_CASE * 1.6
    cam.ortho_scale = W / px
    co = bpy.data.objects.new("camera_jeu", cam); sc.collection.objects.link(co)
    co.location = cen - v * 60; co.rotation_euler = v.to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.resolution_x = W; sc.render.resolution_y = H
    render(path, samples)
    return style_note(path) if transparent else None


def import_fbx(path, mat):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    ob = [o for o in bpy.data.objects if o not in before and o.type == "MESH"][0]
    ob.data.materials.clear(); ob.data.materials.append(mat)
    return ob


# ------------------------------------------------------------------ principal
def main(opts=None):
    opts = opts or {}
    os.makedirs(OUT, exist_ok=True)
    S = 24 if "--vite" in opts else 96
    infos = json.load(open(os.path.join(HERE, "soucoupe_infos.json"))) if os.path.exists(os.path.join(HERE, "soucoupe_infos.json")) else {}
    axis = (infos.get("modeles") or {}).get("axe_A", [-1.9, 0.9])
    res = {}
    crater_shot(SOURCES, ("A", "D"), os.path.join(ROOT, "docs", "images", "rendu_cratere.png"), S)
    crater_shot(SOURCES, ("A", "B", "D"), os.path.join(ROOT, "docs", "images", "rendu_soucoupe.png"), S)
    res["pz_style_cratere"] = rgba_shot(SOURCES, ("A", "D"), os.path.join(OUT, "soucoupe_cratere_rgba.png"), S)
    res["pz_style_soucoupe"] = rgba_shot(SOURCES, ("A", "B", "D"), os.path.join(OUT, "soucoupe_entiere_rgba.png"), S)
    dest = opts.get("--avant")
    if dest:
        old = os.path.join(dest, "avant", "sources")
        crater_shot(old, ("A", "D"), os.path.join(dest, "avant_cratere.png"), S)
        crater_shot(SOURCES, ("A", "D"), os.path.join(dest, "apres_cratere.png"), S)
        crater_shot(old, ("A", "B", "D"), os.path.join(dest, "avant_soucoupe.png"), S)
        crater_shot(SOURCES, ("A", "B", "D"), os.path.join(dest, "apres_soucoupe.png"), S)
        rotations_shot(SOURCES, os.path.join(dest, "apres_rotations.png"), S)
        rotations_shot(old, os.path.join(dest, "avant_rotations.png"), S)
        res["avant_pz_style_cratere"] = rgba_shot(old, ("A", "D"), os.path.join(dest, "avant_cratere_rgba.png"), S)
        res["avant_pz_style_soucoupe"] = rgba_shot(old, ("A", "B", "D"), os.path.join(dest, "avant_soucoupe_rgba.png"), S)
        res["apres_pz_style_cratere"] = res["pz_style_cratere"]
        res["apres_pz_style_soucoupe"] = res["pz_style_soucoupe"]
        oldv = os.path.join(dest, "avant", "remorque")
        newm = os.path.join(MEDIA, "models_X", "vehicles"); newt = os.path.join(MEDIA, "textures", "Vehicles")
        convoy_shot(oldv, oldv, os.path.join(dest, "avant_remorque.png"), S)
        convoy_shot(newm, newt, os.path.join(dest, "apres_remorque.png"), S)
        res["avant_pz_style_remorque"] = convoy_shot(oldv, oldv, os.path.join(dest, "avant_remorque_rgba.png"), S, True)
        res["apres_pz_style_remorque"] = convoy_shot(newm, newt, os.path.join(dest, "apres_remorque_rgba.png"), S, True)
    print("  rendus : %s" % res)
    return res
