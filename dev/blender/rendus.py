"""Rendus Blender du convoi à la caméra du jeu (style-pz.md § 7) : orthographique, 30° vers le bas, regard vers le
nord-ouest ; lumière douce ; fond transparent (ombre au sol gardée par un « shadow catcher »).

Appelé par convoi.py (tout, rendus) ; relit les FBX exportés (le rendu montre ce que le jeu chargera) et leurs
textures. Le pick-up vanilla (Vehicles_PickUpVan.fbx, texture vehicle_pickupshell_camo) n'est posé que pour
l'échelle, dans les rendus : il n'est jamais copié dans le mod.

  docs/images/rendu_convoi.png          le convoi et le pick-up, même cadrage et même échelle que l'ancien rendu
  docs/images/rendu_tracteur.png        gros plan du tracteur (128 px par case, zoom 1 du jeu)
  dev/blender/rendus/convoi_rgba.png     le convoi seul, sans ombre ni sol (mesure pz_style) ; tracteur_rgba.png
  --planche=<fichier.png> --prototype=<dossier des .x et .png du prototype> : planche avant / après (prototype rendu
  de la même façon à gauche, Blender à droite), écrite hors du dépôt avec ses rendus du prototype.
"""
import json, math, os, re, subprocess, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import convoi_mesures as CM  # noqa: E402
import convoi_commun as C  # noqa: E402
from lecture_modeles import read_fbx, read_pzmesh, read_x  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
MEDIA = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media")
MODELS = os.path.join(MEDIA, "models_X", "vehicles")
TEXTURES = os.path.join(MEDIA, "textures", "Vehicles")
SCRIPT = os.path.join(MEDIA, "scripts", "KnoxVisitor", "KV_Convoy.txt")
TEX_MAX = None      # 19/12/2026 : côté maximal des textures dans les rendus (le jeu les réduit à 512 px), None = telles quelles
OUT = os.path.join(HERE, "rendus")
GAME = os.path.expanduser("~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                          "Project Zomboid.app/Contents/Java/media")
STYLE = os.path.expanduser("~/.claude/skills/pz-mod-docs/scripts/pz_style.py")
PX_PER_CASE_1X = 64 / (2 * math.cos(math.radians(45)))     # 1 case = 64 px de large à l'écran (vue de loin)
VIEW = Vector((-math.cos(math.radians(30)) / math.sqrt(2), math.cos(math.radians(30)) / math.sqrt(2),
               -math.sin(math.radians(30))))               # regard vers le nord-ouest, 30° vers le bas
NAMES = {"tracteur": "KV_ArmyTractor", "remorque": "KV_ArmyLowboyTrailer"}


# ------------------------------------------------------------------ scène
def scene(transparent=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    C.setup_cycles(64)
    sc.cycles.use_denoising = True
    sc.render.film_transparent = transparent
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = sc.world
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.80, 0.80, 0.78, 1)
    bg.inputs["Strength"].default_value = 0.78
    sun = bpy.data.lights.new("soleil", "SUN")
    sun.energy = 1.25; sun.angle = math.radians(35); sun.color = (1.0, 0.97, 0.92)
    so = bpy.data.objects.new("soleil", sun)
    so.rotation_euler = (Vector((0.30, -0.55, 0.78))).to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(so)
    return sc


def ground(size=60.0):
    me = bpy.data.meshes.new("sol")
    s = size / 2
    me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    ob = bpy.data.objects.new("sol", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.is_shadow_catcher = True
    return ob


def material(name, png, flip_v=False):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(png, check_existing=True)
    tex.image.colorspace_settings.name = "sRGB"
    if TEX_MAX and max(tex.image.size) > TEX_MAX:
        tex.image.scale(TEX_MAX, TEX_MAX)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Color"])
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    return m


def import_fbx(path, mat):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    obs = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    ob = obs[0]
    ob.data.materials.clear(); ob.data.materials.append(mat)
    bpy.context.view_layer.update()
    return ob


def mesh_from_tris(name, tris, mat, flip=False):
    """tris : [(3 points Blender, 3 uv Blender)]."""
    me = bpy.data.meshes.new(name)
    V, F, U = [], [], []
    for P3, U3 in tris:
        b = len(V)
        if flip:
            P3, U3 = P3[::-1], U3[::-1]
        V += list(P3); U += list(U3)
        F.append((b, b + 1, b + 2))
    me.from_pydata(V, [], F)
    uvl = me.uv_layers.new(name="UVMap")
    for i in range(len(me.loops)):
        uvl.data[i].uv = U[i]
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = False
    return ob


def place(ob, pos, heading_deg):
    """Le véhicule (avant vers +Y dans Blender) tourné vers heading (0 = est, 90 = nord, 270 = sud)."""
    ob.location = Vector(pos)
    ob.rotation_euler = (0, 0, math.radians(heading_deg - 90))


def instance(src, name):
    o = src.copy(); o.name = name
    bpy.context.scene.collection.objects.link(o)
    return o


# ------------------------------------------------------------------ véhicules
def vehicle(key, origin, heading, files=None):
    """Caisse + un modèle de roue par roue physique, comme le jeu (modèle posé au centre de la roue, recentré par le
    décalage du modèle de la pièce). files : (caisse, roue, essieu, texture) pour le prototype."""
    name = NAMES[key]
    r = CM.TRACTOR_R if key == "tracteur" else CM.TRAILER_R
    root = bpy.data.objects.new(key, None)
    bpy.context.scene.collection.objects.link(root)
    if files is None:
        mat = material(name, os.path.join(TEXTURES, name + ".png"))
        body = import_fbx(os.path.join(MODELS, name + ".fbx"), mat)
        models = {"Wheel": import_fbx(os.path.join(MODELS, name + "Wheel.fbx"), mat),
                  "Axle": import_fbx(os.path.join(MODELS, name + "Axle.fbx"), mat)}
    else:
        mat = material(name + "_proto", files[3])
        body = proto_x(files[0], mat)
        models = {"Wheel": proto_x(files[1], mat), "Axle": proto_x(files[2], mat)}
    body.parent = root
    for wname, (x, z, model, mx) in CM.PHYS[key].items():
        o = instance(models[model], "%s_%s" % (key, wname))
        o.location = Vector(C.to_blender((x + mx, r, z)))
        o.parent = root
    # 14/12/2026 : l'essieu animé (pièce du véhicule) : son FBX a le maillage de l'essieu, au repos
    an = CM.ANIM[key]
    if files is None and os.path.exists(os.path.join(MODELS, an[0] + ".fbx")):
        o = instance(models["Axle"], "%s_%s" % (key, an[1]))
        o.location = Vector(C.to_blender((0.0, an[3], an[4])))
        o.parent = root
    if files is None:
        pieces(key, root, mat, models)
    for m in models.values():
        m.hide_render = True
    place(root, origin, heading)
    return root


def script_pieces(key):
    """Les pièces à modèle du véhicule dans KV_Convoy.txt : [(pièce, fichier, offset)] (rotate est 0 partout)."""
    s = re.sub(r"/\*.*?\*/", "", open(SCRIPT, encoding="utf-8").read(), flags=re.S)
    out, veh, part = [], None, None
    for m in re.finditer(r"vehicle\s+(\w+)|part\s+(\w+)\s*\{|model\s+\w+\s*\{\s*file\s*=\s*(\w+),\s*offset\s*=\s*([-\d. ]+),",
                         s):
        if m.group(1):
            veh = m.group(1)
        elif m.group(2):
            part = m.group(2)
        elif veh == NAMES[key]:
            out.append((part, m.group(3), tuple(float(v) for v in m.group(4).split())))
    return out


def model_texture(f):
    """0.7.0 : la texture du bloc « model <f> » de KV_Convoy.txt (Vehicles/<nom>), ou None."""
    s = re.sub(r"/\*.*?\*/", "", open(SCRIPT, encoding="utf-8").read(), flags=re.S)
    m = re.search(r"model\s+%s\s*\{([^}]*)\}" % re.escape(f), s)
    t = re.search(r"texture\s*=\s*Vehicles/(\w+)", m.group(1)) if m else None
    return t.group(1) if t else None


def pieces(key, root, mat, models):
    """19/12/2026 : les pièces à modèle du script (tracteur : portes, capot, cheminée, roue de secours ; remorque :
    rampes, générateur), à leur place et fermées. Avant, les rendus n'avaient que la caisse, les roues et les essieux :
    les trous des portes et du capot avaient l'air ouverts. Un modèle animé est figé à la dernière image de son action
    (« _closing » : portes et capot fermés, rampes relevées) ; les essieux animés (CM.ANIM) restent posés par vehicle()."""
    sc = bpy.context.scene
    for part, f, off in script_pieces(key):
        if part == CM.ANIM[key][1] or part.startswith("Tire"):     # roues (Tire*, offset relatif) : posées par vehicle()
            continue
        T = Matrix.Translation(Vector(C.to_blender(off)))
        if f in (NAMES[key] + "Wheel", NAMES[key] + "Axle"):
            o = instance(models[f[len(NAMES[key]):]], "%s_%s" % (key, part))
            o.location = T.to_translation()
            o.parent = root
            continue
        path = os.path.join(MODELS, f + ".fbx")
        if not os.path.exists(path):
            print("  rendus : %s absent" % path)
            continue
        # 0.7.0 : un modèle à texture à lui (la moitié B de la soucoupe, KV_ConvoySaucer) la garde
        tx = model_texture(f)
        pmat = mat
        if tx and not tx.startswith(NAMES[key]) and os.path.exists(os.path.join(TEXTURES, tx + ".png")):
            pmat = material(tx, os.path.join(TEXTURES, tx + ".png"))
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        arm = next((o for o in new if o.type == "ARMATURE"), None)
        act = arm.animation_data.action if arm and arm.animation_data else None
        sc.frame_set(int(act.frame_range[1]) if act else 0)
        dg = bpy.context.evaluated_depsgraph_get()
        for o in new:
            if o.type != "MESH":
                continue
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
            me.materials.clear(); me.materials.append(pmat)
            ob = bpy.data.objects.new("%s_%s" % (key, part), me)
            sc.collection.objects.link(ob)
            ob.matrix_world = T @ o.matrix_world
            ob.parent = root                  # root encore à l'origine, sans rotation : la place ne bouge pas
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)
    sc.frame_set(0)


def proto_x(path, mat):
    """Ancien modèle .x du prototype Python (repère du jeu : gauche à -X, avant +Z, haut +Y ; v vers le bas)."""
    v, f, n, nf, uv = read_x(path)
    tris = []
    for face in f:
        for k in range(1, len(face) - 1):
            ids = (face[0], face[k], face[k + 1])
            tris.append((tuple((v[i][0], v[i][2], v[i][1]) for i in ids), tuple((uv[i][0], 1.0 - uv[i][1]) for i in ids)))
    return mesh_from_tris(os.path.basename(path), tris, mat, flip=True)


def pickup(pos, heading):
    """Pick-up militaire vanilla (étude d'échelle seulement) : Vehicles_PickUpVan.fbx x 0,008 x 1,82 (scripts
    vehicle_pickupvan_model.txt et vehicle_pickupvan_camo.txt), roues Vehicle_Wheel.txt aux places du script."""
    R = read_fbx(os.path.join(GAME, "models_X/vehicles/Vehicles_PickUpVan.fbx"))
    g = list(R["geoms"].values())[0]
    s = 0.008 * 1.82
    zmin = min(p[2] for p in g["P"])
    lift = 0.30
    tris = [(tuple((p[0] * s, p[1] * s, (p[2] - zmin) * s + lift) for p in P3), U3) for P3, U3 in g["tris"]]
    mat = material("pickup_vanilla", os.path.join(GAME, "textures/Vehicles/vehicle_pickupshell_camo.png"))
    root = bpy.data.objects.new("pickup", None)
    bpy.context.scene.collection.objects.link(root)
    mesh_from_tris("pickup_caisse", tris, mat).parent = root
    P, UV, T = read_pzmesh(os.path.join(GAME, "models/Vehicle_Wheel.txt"))
    wmat = material("roue_vanilla", os.path.join(GAME, "textures/Vehicles/vehicle_wheel.png"))
    for wx, wz in ((0.3462, 0.7637), (-0.3462, 0.7637), (0.3462, -0.5879), (-0.3462, -0.5879)):
        sg = 1 if wx > 0 else -1
        wt = []
        for a, b, c in T:
            pts = []
            for i in (a, b, c):
                x, y, z = P[i]
                X = wx * 1.82 + sg * x * 1.82          # repère du script : +X gauche
                pts.append(C.to_blender((X, 0.15 * 1.82 + y * 1.82, wz * 1.82 + z * 1.82)))
            uvs = tuple((UV[i][0], 1.0 - UV[i][1]) for i in (a, b, c))
            wt.append((tuple(pts), uvs))
        mesh_from_tris("pickup_roue", wt, wmat, flip=(sg > 0)).parent = root
    place(root, pos, heading)
    return root, len(T) * 4 + len(g["tris"])


# ------------------------------------------------------------------ caméra et rendu
def camera(center, px_per_unit, W, H):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("camera_jeu")
    cam.type = "ORTHO"
    cam.ortho_scale = max(W, H) / px_per_unit
    cam.clip_start = 0.1; cam.clip_end = 200
    co = bpy.data.objects.new("camera_jeu", cam)
    sc.collection.objects.link(co)
    co.location = center - VIEW * 60
    co.rotation_euler = VIEW.to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.resolution_x = W; sc.render.resolution_y = H; sc.render.resolution_percentage = 100
    return co


def view_axes():
    right = VIEW.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(VIEW).normalized()
    return right, up


def bounds(objs):
    right, up = view_axes()
    xs, ys = [], []
    bpy.context.view_layer.update()
    for root in objs:
        for o in [root] + list(root.children_recursive):
            if o.type != "MESH" or o.hide_render:
                continue
            for v in o.data.vertices:
                p = o.matrix_world @ v.co
                xs.append(p.dot(right)); ys.append(p.dot(up))
    return min(xs), max(xs), min(ys), max(ys)


def frame(objs, px_per_unit, W=None, H=None, margin=12):
    x0, x1, y0, y1 = bounds(objs)
    right, up = view_axes()
    if W is None:
        W = int((x1 - x0) * px_per_unit) + 2 * margin
    if H is None:
        H = int((y1 - y0) * px_per_unit) + 2 * margin
    center = right * ((x0 + x1) / 2) + up * ((y0 + y1) / 2)
    camera(center, px_per_unit, W, H)
    return W, H


def render(path, samples=64):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    return path


# ------------------------------------------------------------------ planche avant / après
def load_rgba(path):
    img = bpy.data.images.load(path)
    a = C.img_to_np(img)[::-1] * 255.0          # ligne 0 = haut
    bpy.data.images.remove(img)
    return a


def over(bg, img, x, y):
    h, w = img.shape[:2]
    a = img[..., 3:4] / 255.0
    bg[y:y + h, x:x + w, :3] = bg[y:y + h, x:x + w, :3] * (1 - a) + img[..., :3] * a


def resize(a, W):
    """Réduction simple (moyenne par blocs, puis plus proche voisin)."""
    h, w = a.shape[:2]
    H = int(round(h * W / w))
    ys = (np.arange(H) * h / H).astype(int); xs = (np.arange(W) * w / W).astype(int)
    return a[ys][:, xs]


def text_px(canvas, s, x, y, col, scale=2):
    rows_of = C.font5x7_rows
    cx = x
    for ch in s:
        for r, row in enumerate(rows_of(ch)):
            for c, v in enumerate(row):
                if v == "#":
                    canvas[y + r * scale:y + (r + 1) * scale, cx + c * scale:cx + (c + 1) * scale, :3] = col
        cx += 6 * scale


def board(cells, path, title, notes):
    """cells : [[(titre, png), (titre, png)], ...] (gauche : prototype, droite : Blender). Largeur 1600 px au plus."""
    colw, pad, top = 776, 14, 70
    rows = []
    for row in cells:
        imgs = [resize(load_rgba(p), colw) for _, p in row]
        rows.append(imgs)
    H = top + sum(max(i.shape[0] for i in r) + 36 + pad for r in rows) + 40
    W = 2 * colw + 3 * pad
    canvas = np.zeros((H, W, 4), np.float32); canvas[..., :3] = (40, 40, 38); canvas[..., 3] = 255
    text_px(canvas, title, pad, 14, (226, 196, 120), 3)
    y = top
    for row, imgs in zip(cells, rows):
        for k, ((label, _), img) in enumerate(zip(row, imgs)):
            x = pad + k * (colw + pad)
            canvas[y:y + img.shape[0], x:x + colw, :3] = (58, 60, 54)
            over(canvas, img, x, y + 24)
            text_px(canvas, label, x, y, (200, 200, 190), 2)
        y += max(i.shape[0] for i in imgs) + 36 + pad
    for i, line in enumerate(notes):
        text_px(canvas, line, pad, H - 34 + i * 16, (150, 150, 140), 2)
    out = canvas[::-1] / 255.0
    img = bpy.data.images.new("planche", W, H, alpha=True)
    img.pixels.foreach_set(out.astype(np.float32).ravel())
    img.filepath_raw = path; img.file_format = "PNG"; img.save()
    return W, H


# ------------------------------------------------------------------ principal
def convoy(proto=None):
    t = vehicle("tracteur", (0, 0, 0), 270, files=proto and proto["tracteur"])
    back = CM.KINGPIN_Z - CM.FIFTH_Z
    r = vehicle("remorque", (0, back, 0), 270, files=proto and proto["remorque"])
    return [t, r]


def style_note(png):
    r = subprocess.run(["python3", "-I", "-B", STYLE, "mesure", png, "--type=rendu", "--json"],
                       capture_output=True, text=True)
    try:
        return json.loads(r.stdout)[0]["note"]
    except Exception:
        return None


def main(opts=()):
    os.makedirs(OUT, exist_ok=True)
    plan = next((o.split("=", 1)[1] for o in opts if o.startswith("--planche=")), None)
    proto_dir = next((o.split("=", 1)[1] for o in opts if o.startswith("--prototype=")), None)
    S = 24 if "--vite" in opts else 96
    res = {}
    # 1. le convoi et le pick-up, 900 x 560. Jusqu'à la 0.6.8, l'échelle de l'ancien rendu (1,6 x 1 case = 64 px)
    # coupait l'avant du tracteur et l'arrière de la remorque du convoi M1070 + M1000 (la calandre ne se voyait pas) :
    # depuis la 0.6.9 (19/12/2026) l'échelle est celle où le convoi entier et le pick-up tiennent dans l'image
    scene(); ground()
    objs = convoy()
    pk, npk = pickup((3.3, 1.2, 0), 270)
    W, H = 900, 560
    x0, x1, y0, y1 = bounds(objs + [pk])
    right, up = view_axes()
    px = min((W - 2 * 16) / (x1 - x0), (H - 2 * 16) / (y1 - y0))
    camera(right * ((x0 + x1) / 2) + up * ((y0 + y1) / 2), px, W, H)
    res["convoi_px_par_metre"] = round(px, 2)
    render(os.path.join(ROOT, "docs", "images", "rendu_convoi.png"), S)
    res["pickup_vanilla_triangles"] = npk
    # 2. gros plan du tracteur (128 px par case : zoom 1 du jeu)
    scene(); ground()
    t = vehicle("tracteur", (0, 0, 0), 270)
    frame([t], 128 / (2 * math.cos(math.radians(45))), margin=24)
    render(os.path.join(ROOT, "docs", "images", "rendu_tracteur.png"), S)
    # 3. le convoi seul, sans ombre ni sol (mesure du style)
    scene()
    objs = convoy()
    frame(objs, PX_PER_CASE_1X * 1.5, margin=8)
    render(os.path.join(OUT, "convoi_rgba.png"), S)
    res["pz_style_rendu"] = style_note(os.path.join(OUT, "convoi_rgba.png"))
    scene()
    t = vehicle("tracteur", (0, 0, 0), 270)
    frame([t], 128 / (2 * math.cos(math.radians(45))), margin=8)
    render(os.path.join(OUT, "tracteur_rgba.png"), S)
    res["pz_style_tracteur"] = style_note(os.path.join(OUT, "tracteur_rgba.png"))
    print("  rendus : note pz_style convoi %s, tracteur %s" % (res["pz_style_rendu"], res["pz_style_tracteur"]))
    # 4. planche avant / après (le prototype rendu de la même façon)
    if plan and proto_dir:
        pdir = os.path.dirname(os.path.abspath(plan))
        proto = {k: [os.path.join(proto_dir, NAMES[k] + s) for s in (".x", "Wheel.x", "Axle.x", ".png")] for k in NAMES}
        scene(); ground()
        objs = convoy(proto)
        pickup((3.3, 1.2, 0), 270)
        x0, x1, y0, y1 = bounds(objs)
        camera(right * ((x0 + x1) / 2) + up * ((y0 + y1) / 2), PX_PER_CASE_1X * 1.6, W, H)
        render(os.path.join(pdir, "prototype_convoi.png"), S)
        scene(); ground()
        t = vehicle("tracteur", (0, 0, 0), 270, files=proto["tracteur"])
        frame([t], 128 / (2 * math.cos(math.radians(45))), margin=24)
        render(os.path.join(pdir, "prototype_tracteur.png"), S)
        res["planche"] = board([[("PROTOTYPE PYTHON (.X)", os.path.join(pdir, "prototype_convoi.png")),
                                 ("BLENDER 5.3 (.FBX)", os.path.join(ROOT, "docs", "images", "rendu_convoi.png"))],
                                [("PROTOTYPE : TRACTEUR M-994", os.path.join(pdir, "prototype_tracteur.png")),
                                 ("BLENDER : TRACTEUR M-994", os.path.join(ROOT, "docs", "images", "rendu_tracteur.png"))]],
                               plan, "KNOX VISITOR 0.2.0 - CONVOI B : AVANT / APRES",
                               ["MEME CAMERA (CELLE DU JEU), MEME LUMIERE, PICK-UP VANILLA POUR L'ECHELLE (RENDU SEULEMENT)."])
    info = os.path.join(HERE, "infos.json")
    d = json.load(open(info)) if os.path.exists(info) else {}
    d["rendus"] = res
    json.dump(d, open(info, "w"), indent=1, ensure_ascii=False)
    return res


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(a)
