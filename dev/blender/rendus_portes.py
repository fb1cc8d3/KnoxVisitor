"""Images du chantier P1 (14/12/2026) : les portes avant du M1070 ouvrantes et les trois intérieurs de cabine
(A « Sobre », B « Équipé », C « En mission ») côte à côte, pour le choix.

  blender -b --factory-startup -P dev/blender/rendus_portes.py -- <sortie> A=<dossier> [B=<dossier> C=<dossier>]
                                                                   [--rouille=0.10] [--vite] [--vues=jeu,proche,...]
                                                                   [--planche-seule]

<dossier> : sortie de convoi.py -- tracteur --portes=X --sortie=<dossier> (KV_ArmyTractor{,Wheel,Axle,MidAxle}.fbx,
            KV_ArmyTractorDoorFrontLeft.fbx, KV_ArmyTractorDoorFrontRight.fbx et la texture KV_ArmyTractor.png).
Écrit dans <sortie>, pour chaque version X :
  X_jeu.png      le tracteur à la caméra du jeu (orthographique, 30° vers le bas, zoom 1 : 1 case = 64 px de large),
                 porte gauche ouverte, vu de l'arrière gauche dans le plan de la porte ouverte (la porte de chant :
                 la vue qui montre le plus de la cabine) ; texture comme en jeu (réduite par boîtes à 512 px, rouille
                 Veh_Rust du jeu) ;
  X_jeu34.png    pareil, trois quarts arrière gauche (la porte ouverte cache alors une partie du trou) ;
  X_proche.png   la cabine, vue X_jeu deux fois plus près (zoom du jeu le plus proche) ;
  X_hd.png       l'intérieur par la porte ouverte, en perspective, de près, texture entière ;
  X_coupe.png    (pas une vue du jeu) la cabine vue de dessus, coupée sous le plafond : tout ce qu'elle contient ;
  X_ferme.png    les deux portes fermées, caméra du jeu, zoom 2, trois quarts avant gauche : ni trou ni jour ;
  X_ferme_hd.png la porte gauche fermée de près, perspective, texture entière : le joint autour de la porte.
Dans toutes les vues, la caisse et les portes ne portent pas d'ombre, comme dans le jeu (le shader vehicle éclaire
chaque face par sa normale, sans ombre portée) : seule la pénombre cuite dans la texture assombrit l'intérieur.
Et planche.png : les vues jeu, proche, hd et coupe des versions côte à côte, puis les vues fermées et jeu34 de la
première version. --planche-seule : seulement la planche, des images déjà faites (une version par appel avant).
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import convoi_commun as C  # noqa: E402
import rendus as RD  # noqa: E402
import m1070 as T  # noqa: E402
import convoi_mesures as CM  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
out = argv[0]
SRC = dict(a.split("=", 1) for a in argv[1:] if "=" in a and not a.startswith("--"))
vite = "--vite" in argv
rust = float(next((a.split("=", 1)[1] for a in argv if a.startswith("--rouille=")), "0.10"))
VUES = next((a.split("=", 1)[1].split(",") for a in argv if a.startswith("--vues=")), None)
PLANCHE_SEULE = "--planche-seule" in argv          # les images sont déjà là (une version par appel) : la planche
NOMS = {"A": "A  SOBRE", "B": "B  EQUIPE", "C": "C  EN MISSION"}
BASE = "KV_ArmyTractor"
PORTES = {1: "KV_ArmyTractorDoorFrontLeft", 2: "KV_ArmyTractorDoorFrontRight"}
IMAGES = 15                                      # convoi.IMAGES_PORTE : image 0 ouverte, 15 fermée
os.makedirs(out, exist_ok=True)
R2 = math.sqrt(0.5)
DOOR_SIDE = (math.sin(math.radians(T.OUVERTURE)), -math.cos(math.radians(T.OUVERTURE)))   # le plan de la porte
PX = 64 / (2 * math.cos(math.radians(45)))       # px par case au zoom 1 (rendus.PX_PER_CASE_1X)


def load_np(path):
    img = bpy.data.images.load(path)
    a = C.img_to_np(img)[..., :3] * 255.0          # ligne 0 = bas
    bpy.data.images.remove(img)
    return a


def box_down(a, size=512):
    h, w = a.shape[:2]
    k = max(1, max(h, w) // size)
    if k == 1:
        return a
    return a[:h - h % k, :w - w % k].reshape(h // k, k, w // k, k, -1).mean(axis=(1, 3))


def game_texture(src, tmp):
    """La texture de la caisse comme en jeu : réduite à 512 px, mêlée à Veh_Rust (vehicle.frag)."""
    a = box_down(load_np(os.path.join(src, BASE + ".png")))
    img = bpy.data.images.load(os.path.join(RD.GAME, "textures", "Vehicles", "Veh_Rust.png"))
    r = C.img_to_np(img); bpy.data.images.remove(img)
    if r.shape[:2] != a.shape[:2]:
        r = r[::r.shape[0] // a.shape[0], ::r.shape[1] // a.shape[1]]
    k = (r[..., 3] * rust)[..., None]
    p = os.path.join(tmp, BASE + "_jeu.png")
    C.save_png(a * (1 - k) + r[..., :3] * 255.0 * k, p)
    return p, a


def material(name, png):
    m = RD.material(name, png)
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE":
            n.interpolation = "Linear"
    return m


def import_porte(path, mat, k):
    """La porte k (armature + maillage + action), posée à sa charnière ; rend (armature, maillage)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    neufs = [o for o in bpy.data.objects if o not in before]
    mo = next(o for o in neufs if o.type == "MESH")
    arm = next(o for o in neufs if o.type == "ARMATURE")
    mo.data.materials.clear(); mo.data.materials.append(mat)
    sg = 1.0 if k == 1 else -1.0
    # l'action lue anime aussi la place de l'armature (courbes constantes de la racine) : on ne la déplace pas, on la
    # pend à un vide posé à la charnière
    vide = bpy.data.objects.new("charniere_%d" % k, None)
    bpy.context.scene.collection.objects.link(vide)
    vide.location = Vector(C.to_blender((sg * T.CHARNIERE[0], T.CHARNIERE[1], T.CHARNIERE[2])))
    for o in neufs:
        if o.parent is None:
            o.parent = vide
    return arm, mo


def tenir_fermee(arm):
    """La porte reste fermée quelle que soit l'image : chaque courbe des os prend la valeur de sa dernière clé
    (image IMAGES, porte fermée) ; les courbes de l'objet (place de la racine) ne changent pas."""
    from bpy_extras import anim_utils
    ad = arm.animation_data
    cb = anim_utils.action_get_channelbag_for_slot(ad.action, ad.action_slot)
    n = 0
    for fc in cb.fcurves:
        if not fc.data_path.startswith("pose.bones"):
            continue
        fin = fc.keyframe_points[-1].co[1]
        for kp in fc.keyframe_points:
            kp.co[1] = kp.handle_left[1] = kp.handle_right[1] = fin
        fc.update()
        n += 1
    return n


def scene_version(v, kind):
    """La scène de la version v : sol, tracteur (caisse, roues, essieux, essieu animé au repos), deux portes ;
    kind « jeu » (texture du jeu, pas d'ombre portée par la caisse) ou « hd » (texture entière, ombres)."""
    src = SRC[v]
    sc = RD.scene(transparent=False)
    sc.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (0.74, 0.76, 0.78, 1)
    me = bpy.data.meshes.new("sol")
    me.from_pydata([(-80, -80, 0), (80, -80, 0), (80, 80, 0), (-80, 80, 0)], [], [(0, 1, 2, 3)])
    sol = bpy.data.objects.new("sol", me); sc.collection.objects.link(sol)
    gm = bpy.data.materials.new("sol"); gm.use_nodes = True
    pb = gm.node_tree.nodes["Principled BSDF"]
    pb.inputs["Base Color"].default_value = (0.090, 0.118, 0.036, 1)      # herbe du jeu (environ 86, 100, 52)
    pb.inputs["Roughness"].default_value = 0.95
    sol.data.materials.append(gm)
    tmp = os.path.join(out, "_textures_" + v)
    os.makedirs(tmp, exist_ok=True)
    if kind == "jeu":
        tb, a = game_texture(src, tmp)
        tw = os.path.join(tmp, BASE + "_roues.png")
        C.save_png(a, tw)
    else:
        tb = tw = os.path.join(src, BASE + ".png")
    mb = material("caisse_" + kind, tb)
    mw = material("roues_" + kind, tw)
    body = RD.import_fbx(os.path.join(src, BASE + ".fbx"), mb)
    parts = {"wheel": RD.import_fbx(os.path.join(src, BASE + "Wheel.fbx"), mw),
             "axle": RD.import_fbx(os.path.join(src, BASE + "Axle.fbx"), mw)}
    for wname, (x, z, model, mx) in T.PHYS.items():
        o = RD.instance(parts[model.lower()], wname)
        o.location = Vector(C.to_blender((x + mx, T.R, z)))
    an = CM.ANIM["tracteur"]
    o = RD.instance(parts["axle"], an[1])
    o.location = Vector(C.to_blender((0.0, an[3], an[4])))
    for p in parts.values():
        p.hide_render = True
    portes = {k: import_porte(os.path.join(src, n + ".fbx"), mb, k) for k, n in PORTES.items()}
    # la porte droite reste fermée ; la gauche suit l'image de la scène
    if not tenir_fermee(portes[2][0]):
        raise SystemExit("rendus_portes : pas de courbe d'os dans %s" % PORTES[2])
    sc.frame_start, sc.frame_end = 0, IMAGES
    # comme le jeu (shader vehicle : chaque face éclairée par sa normale, sans ombre portée) : ni la caisse ni les
    # portes ne portent d'ombre, seule la pénombre cuite dans la texture assombrit l'intérieur
    for o in [body] + [mo for _, mo in portes.values()]:
        o.visible_shadow = False
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
    return sc, cam, portes


def etat_portes(sc, portes, image):
    """Pose la porte gauche (image 0 : ouverte, IMAGES : fermée) ; rend le x le plus loin de chaque porte (Blender :
    x = -X du script ; fermée, |x| reste à la peau de la cabine)."""
    sc.frame_set(image)
    dg = bpy.context.evaluated_depsgraph_get()
    loin = {}
    for k, (_, mo) in portes.items():
        ev = mo.evaluated_get(dg)
        m = ev.to_mesh()
        loin[k] = max(abs((ev.matrix_world @ p.co).x) for p in m.vertices)
        ev.to_mesh_clear()
    return loin


def game_shot(sc, cam, name, target, side, w_units, h_units, zoom=1.0, elev=30.0):
    if VUES and name.split("_", 1)[1] not in VUES:
        return None
    c30, s30 = math.cos(math.radians(elev)), math.sin(math.radians(elev))
    o = Vector(C.to_blender((side[0] * c30, s30, side[1] * c30)))
    t = Vector(C.to_blender(target))
    cam.location = t + o * 60.0
    cam.rotation_euler = (-o).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"; cam.data.ortho_scale = w_units
    cam.data.clip_end = 200.0
    sc.render.resolution_x = int(w_units * PX * zoom)
    sc.render.resolution_y = int(h_units * PX * zoom)
    sc.render.resolution_percentage = 100
    return RD.render(os.path.join(out, name + ".png"), samples=16 if vite else 48)


def coupe_shot(sc, cam, name, target, w_units, h_units, y_coupe, zoom=3.0):
    """Vue de dessus, orthographique, la cabine coupée à la hauteur y_coupe (sous le toit) : le plan de l'intérieur,
    l'avant en haut, le côté conducteur (gauche) à gauche. Pas une vue du jeu : seulement pour voir le contenu."""
    if VUES and name.split("_", 1)[1] not in VUES:
        return None
    t = Vector(C.to_blender(target))
    cam.location = t + Vector((0.0, 0.0, 60.0))
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.type = "ORTHO"; cam.data.ortho_scale = w_units
    cam.data.clip_start = 60.0 - (y_coupe - target[1])
    cam.data.clip_end = 200.0
    sc.render.resolution_x = int(w_units * PX * zoom)
    sc.render.resolution_y = int(h_units * PX * zoom)
    sc.render.resolution_percentage = 100
    r = RD.render(os.path.join(out, name + ".png"), samples=16 if vite else 48)
    cam.data.clip_start = 0.05
    return r


def persp_shot(sc, cam, name, loc, target, lens):
    if VUES and name.split("_", 1)[1] not in VUES:
        return None
    cam.location = Vector(C.to_blender(loc))
    d = Vector(C.to_blender(target)) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "PERSP"; cam.data.lens = lens
    cam.data.clip_start = 0.05
    sc.render.resolution_x, sc.render.resolution_y = 1200, 760
    sc.render.resolution_percentage = 100
    return RD.render(os.path.join(out, name + ".png"), samples=24 if vite else 96)


CAB = (0.4, 2.25, 1.9)                 # le milieu de la vue de la cabine (repère du script)
Y_COUPE = T.Y_PLAFOND - 0.10           # la coupe de la vue de dessus : sous le plafond de la cavité
images = {}
for v in sorted(SRC):
    im = images.setdefault(v, {})
    if PLANCHE_SEULE:
        for key in ("jeu", "jeu34", "proche", "hd", "coupe", "ferme", "ferme_hd"):
            p = os.path.join(out, "%s_%s.png" % (v, key))
            im[key] = p if os.path.exists(p) else None
        continue
    sc, cam, portes = scene_version(v, "jeu")
    loin = etat_portes(sc, portes, 0)
    print("  %s : porte gauche ouverte jusqu'à x %.3f, porte droite à x %.3f (peau %.2f)"
          % (v, loin[1], loin[2], T.CAB_X))
    im["jeu"] = game_shot(sc, cam, v + "_jeu", (0.0, 1.6, 0.2), DOOR_SIDE, 12.0, 7.0)
    im["jeu34"] = game_shot(sc, cam, v + "_jeu34", (0.0, 1.6, 0.2), (R2, -R2), 12.0, 8.0)
    im["proche"] = game_shot(sc, cam, v + "_proche", CAB, DOOR_SIDE, 5.6, 3.6, zoom=2.0)
    loin = etat_portes(sc, portes, IMAGES)
    print("  %s : portes fermées, x %.3f et %.3f (peau %.2f)" % (v, loin[1], loin[2], T.CAB_X))
    im["ferme"] = game_shot(sc, cam, v + "_ferme", (0.0, 2.1, 2.2), (R2, R2), 5.6, 4.0, zoom=2.0)
    sc, cam, portes = scene_version(v, "hd")
    etat_portes(sc, portes, 0)
    hinge_z = T.CHARNIERE[2]
    # derrière le plan de la porte ouverte (la porte, charnière à l'avant, s'ouvre vers l'arrière) : vers l'intérieur
    im["hd"] = persp_shot(sc, cam, v + "_hd", (2.9, 2.85, 0.80), (-0.45, 2.0, 2.35), 22)
    im["coupe"] = coupe_shot(sc, cam, v + "_coupe", (0.0, 2.0, 1.75), 3.4, 3.0, Y_COUPE, zoom=4.0)
    etat_portes(sc, portes, IMAGES)
    im["ferme_hd"] = persp_shot(sc, cam, v + "_ferme_hd", (3.6, 2.75, 4.6), (T.CAB_X, 2.35, hinge_z - 0.5), 40)


def planche(path):
    vs = sorted(images)
    colw, pad, top = 520, 14, 64
    lignes = [[(NOMS.get(v, v) + "  " + lab, images[v].get(key)) for v in vs]
              for key, lab in (("jeu", "JEU ZOOM 1"), ("proche", "JEU ZOOM 2"), ("hd", "DE PRES"),
                               ("coupe", "COUPE VUE DE DESSUS"))]
    v0 = vs[0]
    lignes.append([("PORTES FERMEES  JEU ZOOM 2", images[v0].get("ferme")),
                   ("PORTE FERMEE  DE PRES", images[v0].get("ferme_hd")),
                   ("JEU ZOOM 1  3/4 ARRIERE", images[v0].get("jeu34"))])
    rows = [[(lab, RD.resize(RD.load_rgba(p), colw)) for lab, p in li if p] for li in lignes]
    rows = [r for r in rows if r]
    H = top + sum(max(i.shape[0] for _, i in r) + 30 + pad for r in rows) + 20
    W = 3 * colw + 4 * pad
    canvas = np.zeros((H, W, 4), np.float32); canvas[..., :3] = (40, 40, 38); canvas[..., 3] = 255
    RD.text_px(canvas, "KNOX VISITOR  M1070  PORTES ET INTERIEUR DE CABINE", pad, 14, (226, 196, 120), 3)
    y = top
    for r in rows:
        for k, (lab, img) in enumerate(r):
            x = pad + k * (colw + pad)
            canvas[y + 22:y + 22 + img.shape[0], x:x + colw, :3] = (58, 60, 54)
            RD.over(canvas, img, x, y + 22)
            RD.text_px(canvas, lab, x, y, (200, 200, 190), 2)
        y += max(i.shape[0] for _, i in r) + 30 + pad
    img = bpy.data.images.new("planche", W, H, alpha=True)
    img.pixels.foreach_set((canvas[::-1] / 255.0).astype(np.float32).ravel())
    img.filepath_raw = path; img.file_format = "PNG"; img.save()


planche(os.path.join(out, "planche.png"))
print("RENDUS PORTES OK", out, sorted(images))
