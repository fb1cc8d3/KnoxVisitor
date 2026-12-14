"""Images des livrées du convoi 0.6.0 (M1070A0 attelé à la M1000) pour la page de choix : même caméra, même lumière,
même sol pour toutes les livrées.

  blender -b --factory-startup -P dev/blender/rendus_livrees.py -- <dossier> <sortie> <préfixe> [--rouille=0.10] [--vite]
                                                                   [--skin=vert|sable] [--vues=jeu,profil,...]

<dossier> : KV_ArmyTractor{,Wheel,Axle}.fbx, KV_ArmyLowboyTrailer{,Wheel,Axle}.fbx et leurs .png, faits par
            convoi.py -- tout --livree=X --sortie=<dossier> ; « mod » : ceux du mod.
Écrit dans <sortie> :
  <préfixe>_jeu.png        le convoi à la caméra du jeu (orthographique, 30° vers le bas, trois quarts avant gauche),
                           à l'échelle du jeu au zoom 1 (1 case = 64 px de large), sur un sol couleur d'herbe ; la
                           texture vue comme en jeu : réduite par boîtes à 512 px (option « Maximum Vehicle Texture
                           Size » par défaut), lue sans mipmap, la rouille Veh_Rust du jeu mêlée à la caisse
                           (vehicle.frag : mix(col, rouille, rouille.a x rouille du véhicule) ; pas sur les roues) ;
  <préfixe>_jeu_arriere.png  pareil, trois quarts arrière droit (la moitié B, l'arrière de la remorque) ;
  <préfixe>_jeu_proche.png   la cabine et le col de cygne, même vue, deux fois plus près (zoom du jeu le plus proche) ;
  <préfixe>_convoi34.png   trois quarts avant, perspective, texture entière (1 024 px) ;
  <préfixe>_arriere34.png  trois quarts arrière, perspective, texture entière ;
  <préfixe>_profil.png     (14/12/2026) le convoi de profil, côté gauche, orthographique à hauteur des yeux, texture
                           du jeu : la silhouette, à mettre à côté des photos (r04.jpg, r06.jpg).
--rouille : rouille du véhicule (0 à 1) pour les vues du jeu (à la pose : KV_SiteServer.lua, CONVOY.rust).
--skin (14/12/2026) : la caisse avec la texture d'une autre livrée (KV_ArmyTractor_Vert.png...), les roues et les
            essieux avec la texture 0, comme le jeu (le skin ne change que la caisse : convoi.py --livrees).
--vues : seulement ces vues (noms ci-dessus, sans le préfixe).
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
import m1000 as M  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
src, out, pre = argv[0], argv[1], argv[2]
vite = "--vite" in argv
rust = float(next((a.split("=", 1)[1] for a in argv if a.startswith("--rouille=")), "0.10"))
skin = next((a.split("=", 1)[1] for a in argv if a.startswith("--skin=")), None)
VUES = next((a.split("=", 1)[1].split(",") for a in argv if a.startswith("--vues=")), None)
if src == "mod":
    src = RD.TEXTURES.replace(os.path.join("textures", "Vehicles"), "")
    models = os.path.join(src, "models_X", "vehicles")
    textures = os.path.join(src, "textures", "Vehicles")
else:
    models = textures = src
os.makedirs(out, exist_ok=True)
DZ = T.FIFTH_Z - M.KINGPIN_Z            # origine de la remorque dans le repère du tracteur : -9,00
import convoi_mesures as CM  # noqa: E402
ANIM = {"KV_ArmyTractor": CM.ANIM["tracteur"], "KV_ArmyLowboyTrailer": CM.ANIM["remorque"]}
TMP = os.path.join(out, "_textures_" + pre)
os.makedirs(TMP, exist_ok=True)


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


def skin_png(base):
    """Texture de la caisse : celle du skin demandé (--skin), sinon la texture 0."""
    return os.path.join(textures, base + ("_" + skin.capitalize() if skin else "") + ".png")


def game_textures(base):
    """(caisse, roues) comme en jeu : réduites à 512 px, la caisse avec Veh_Rust (mêmes uv, étirée à la taille) ;
    les roues : la texture 0 (le skin ne change que la caisse)."""
    a = box_down(load_np(skin_png(base)))
    a0 = box_down(load_np(os.path.join(textures, base + ".png"))) if skin else a
    img = bpy.data.images.load(os.path.join(RD.GAME, "textures", "Vehicles", "Veh_Rust.png"))
    r = C.img_to_np(img); bpy.data.images.remove(img)
    if r.shape[:2] != a.shape[:2]:
        ky, kx = r.shape[0] // a.shape[0], r.shape[1] // a.shape[1]
        if ky < 1 or kx < 1:
            raise SystemExit("Veh_Rust %s plus petite que la texture %s" % (r.shape[:2], a.shape[:2]))
        r = r[::ky, ::kx]            # le jeu lit Veh_Rust aux mêmes uv : même échantillonnage
    k = (r[..., 3] * rust)[..., None]
    body = a * (1 - k) + r[..., :3] * 255.0 * k
    pb, pw = os.path.join(TMP, base + "_caisse.png"), os.path.join(TMP, base + "_roues.png")
    C.save_png(body, pb)
    C.save_png(a0, pw)
    return pb, pw


def material(name, png, nearest_mip=False):
    m = RD.material(name, png)
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE":
            n.interpolation = "Linear"
    return m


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

TEXSETS = {}


def build(kind):
    """Le convoi avec les textures « jeu » (réduites, rouille) ou « hd » (fichiers entiers)."""
    for o in [o for o in bpy.data.objects if o.get("kv_convoi")]:
        bpy.data.objects.remove(o)
    objs = []
    for base, phys, r, dz in (("KV_ArmyTractor", T.PHYS, T.R, 0.0), ("KV_ArmyLowboyTrailer", M.PHYS, M.R, DZ)):
        if kind == "jeu":
            if base not in TEXSETS:
                TEXSETS[base] = game_textures(base)
            tb, tw = TEXSETS[base]
        else:
            tb, tw = skin_png(base), os.path.join(textures, base + ".png")
        mb = material(base + "_" + kind + "_caisse", tb)
        mw = material(base + "_" + kind + "_roues", tw)
        body = RD.import_fbx(os.path.join(models, base + ".fbx"), mb)
        body.location = Vector(C.to_blender((0.0, 0.0, dz)))
        parts = {"wheel": RD.import_fbx(os.path.join(models, base + "Wheel.fbx"), mw),
                 "axle": RD.import_fbx(os.path.join(models, base + "Axle.fbx"), mw)}
        objs += [body] + list(parts.values())
        for wname, (x, z, model, mx) in phys.items():
            o = RD.instance(parts[model.lower()], base + "_" + wname)
            o.location = Vector(C.to_blender((x + mx, r, z + dz)))
            objs.append(o)
        # 14/12/2026 : l'essieu animé (pièce du véhicule), au repos : le maillage de l'essieu à sa place
        an = ANIM.get(base)
        if an and os.path.exists(os.path.join(models, an[0] + ".fbx")):
            o = RD.instance(parts["axle"], base + "_" + an[1])
            o.location = Vector(C.to_blender((0.0, an[3], an[4] + dz)))
            objs.append(o)
        for p in parts.values():
            p.hide_render = True
    for o in objs:
        o["kv_convoi"] = 1


cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam); sc.camera = cam
PX = 64 / (2 * math.cos(math.radians(45)))     # px par case au zoom 1 (rendus.PX_PER_CASE_1X)


def game_shot(name, target, side, w_units, h_units, zoom=1.0, elev=30.0):
    """Caméra du jeu : orthographique, 30° vers le bas, placée du côté side = (x, z) du repère du script (unitaire :
    (0,7, 0,7) = avant gauche), à l'échelle du jeu (zoom 1 : PX px par case ; 2 : deux fois plus près). elev : angle
    vers le bas (0 : le profil)."""
    if VUES and name not in VUES:
        return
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
    RD.render(os.path.join(out, "%s_%s.png" % (pre, name)), samples=16 if vite else 48)


def persp_shot(name, loc, target, lens):
    if VUES and name not in VUES:
        return
    cam.location = Vector(C.to_blender(loc))
    d = Vector(C.to_blender(target)) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "PERSP"; cam.data.lens = lens
    sc.render.resolution_x, sc.render.resolution_y = 1200, 640
    RD.render(os.path.join(out, "%s_%s.png" % (pre, name)), samples=24 if vite else 64)


build("jeu")
# le convoi entier, vu de l'avant gauche puis de l'arrière droit
R2 = math.sqrt(0.5)
game_shot("jeu", (0.0, 1.4, DZ / 2 - 0.4), (R2, R2), 19.5, 12.0)
game_shot("jeu_arriere", (0.0, 1.4, DZ / 2 - 0.4), (-R2, -R2), 19.5, 12.0)
game_shot("jeu_proche", (0.0, 1.8, -1.6), (R2, R2), 8.0, 5.6, zoom=2.0)
game_shot("profil", (0.0, 1.9, DZ / 2 - 2.0), (1.0, 0.0), 24.0, 5.2, zoom=1.5, elev=0.0)
build("hd")
persp_shot("convoi34", (13.0, 3.2, 12.0), (0, 1.6, -5.0), 32)
persp_shot("arriere34", (-9.5, 5.0, DZ - 17.0), (0, 1.6, DZ - 2.0), 36)
print("RENDUS LIVREES OK", out, pre)
