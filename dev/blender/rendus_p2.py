"""Images du chantier P2 (16/12/2026) : le convoi « comme le jeu », la rouille, les bosses et le sang lus comme le
shader du jeu les lit (même caméra, même lumière, même sol que rendus_livrees.py).

  blender -b --factory-startup -P dev/blender/rendus_p2.py -- <dossier> <sortie> <préfixe> [--rouille=0.10]
          [--abime] [--sang=0.8] [--shader=auto|vehicle|multiuv|norandom] [--skin=vert|sable] [--vues=jeu,...] [--vite]

<dossier> : sortie de convoi.py (KV_ArmyTractor{,Wheel,Axle,MidAxle,DoorFrontLeft,DoorFrontRight}.fbx,
            KV_ArmyLowboyTrailer{,Wheel,Axle,LastAxle}.fbx, leurs textures et masques) ; « mod » : ceux du mod.
Écrit dans <sortie> : <préfixe>_jeu.png (trois quarts avant gauche), <préfixe>_jeu_arriere.png (trois quarts arrière
droit), <préfixe>_jeu_proche.png (cabine et col, zoom 2), <préfixe>_jeu_proche_remorque.png (avant de la remorque,
zoom 2), comme rendus_livrees.py (caméra orthographique à 30°, échelle du jeu, texture de la caisse réduite à 512 px ;
cadre des deux premières un peu plus large : tout le convoi y tient). Portes posées fermées à leur charnière.
Caisses (shader du jeu imité dans les nœuds de Blender, d'après media/shaders/vehicle_multiuv.frag et vehicle.frag) :
  --shader=multiuv  (défaut si le FBX a deux couches d'uv) : peinture, masque sur la couche 0 ; Veh_Rust,
                    Veh_Damage1/2 (bosses), Veh_Blood_Mask/Hvy (sang) sur la couche 1 ; rouille :
                    mix(couleur, rouille, rouille.a x --rouille) ; bosses : teinte de forcedColor (0,17 0,5 0,45 de
                    KV_Convoy.txt), saturation et valeur décalées, mêlées à 0,75 x alpha (vitres et feux : la couleur de
                    la planche) ; sang : addBlood (vehicle_common.frag : alpha^3, intensité), sous les bosses sur les
                    vitres, dessus ailleurs ;
  --shader=norandom (vehicle_norandom_multiuv) : pareil, la teinte des bosses prise à la peinture du véhicule ;
  --shader=vehicle  (défaut avec une seule couche : le convoi d'avant) : tout sur la couche 0, comme vehicle.frag.
--abime : bosses et sang visibles partout (toutes les zones du masque « endommagées », intensité du sang --sang) ; la
          rouille vient de --rouille (0,6 pour une vue abîmée). Les portes (pièces à squelette, shader vehicle) lisent
          tout sur leur couche 0, comme dans le jeu.
Roues et essieux (shader vehiclewheel) : la texture 0, sans rouille.
0.6.0 (16/12/2026, moyeux sombres et rampes V2) :
  --sans=tracteur:FrontLeft,tracteur:RearLeft,remorque:RearLeft : roues physiques ôtées (pneu démonté : le jeu cache
          le modèle de la roue, l'essieu entier pour un modèle d'essieu) ;
  --braquage=<rad> : roues avant du tracteur braquées (autour de la verticale par leur centre ; > 0 : à gauche) ;
  vues en plus (--vues) : cap_N, cap_E, cap_S, cap_O (le convoi dans les quatre directions, caméra du jeu fixe :
          cap_S = « jeu », cap_N = « jeu_arriere ») ; rampes_N, rampes_O, rampes_profil (rampes relevées, zoom 2,
          profil de côté à hauteur d'œil) ; moyeux_avant, moyeux_arriere, moyeux_remorque (zoom 2, côté gauche :
          l'avant gauche du tracteur, ses essieux arrière, la ligne 3 de la remorque) ; braque_g, braque_d, braque_face
          (roues avant du tracteur, zoom 2,5).
0.6.1 (16/12/2026, rampes qui s'abaissent) : si le dossier a KV_ArmyLowboyTrailerRampLeft.fbx et ...RampRight.fbx,
  les rampes sont ces pièces à squelette (shader vehicle, comme les portes), posées à leur charnière ;
  --rampes=G,D : pose de chacune, « haut » (relevée, dernière image de l'action), « bas » (abaissée, image 0) ou un
          numéro d'image (défaut : haut,haut) ;
  vues en plus : arriere_N, arriere_O (l'arrière de la remorque, zoom 1), arriere2_N, arriere2_O (zoom 2),
          charniere_O, charniere_N (charnière de la rampe du côté vu, zoom 4), rampes_bas_profil (profil à hauteur
          d'œil, côté gauche, zoom 2).
P3 (16/12/2026, pièces qui se démontent) : si le dossier du tracteur a KV_ArmyTractorMuffler.fbx, le tracteur est celui
  du chantier P3 : la cheminée est ce modèle statique (texture 0, comme les roues) posé à l'offset de la pièce Muffler
  (m1070.CHEMINEE), et la roue de secours le modèle de roue posé à celui de KV_SpareTire (m1070.SECOURS, rotate 0) ;
  --sans=tracteur:KV_SpareTire,tracteur:Muffler : pièce démontée (le jeu ne dessine pas le modèle d'une pièce sans
          objet) ;
  --remorque=<dossier>|mod : fichiers de la remorque pris ailleurs que dans <dossier> (le tracteur seul refait) ;
  vues en plus (trois quarts arrière droit : de l'avant, la cabine cache la roue de secours) : secours (la roue de
          secours, zoom 2), secours_z1 (le flanc droit au zoom 1), secours_profil (la roue de secours de profil, à
          hauteur d'œil, zoom 2), cheminee (le dos de la cabine et la cheminée, zoom 2).
0.6.1 (16/12/2026, le générateur du plateau) : si le dossier de la remorque a KV_ConvoyGenerator.fbx, le générateur
  est ce modèle statique (texture 0 de la remorque, comme les roues) posé à l'offset de la pièce KV_CargoGenerator
  (m1000.GEN, rotate 0) ;
  --sans=remorque:KV_CargoGenerator : générateur pris (le jeu cache le modèle : KV_ConvoyCargoView.lua) ;
  vues en plus : plateau_O, plateau_N (l'arrière du plateau, trois quarts arrière gauche et droit, zoom 1),
          plateau2_O (zoom 2), generateur_O, generateur_N (le générateur seul, zoom 5), generateur_profil (de
          l'arrière, à hauteur d'œil, zoom 4 : le panneau de commande) ;
  --pleine : textures entières (pas réduites à 512 comme dans le jeu), pour les vues rapprochées.
0.6.1 (relecture du 17/12/2026, le capot) : si le dossier du tracteur a KV_ArmyTractorHood.fbx, le capot (pièce
  EngineDoor, deux volets à squelette, shader vehicle) est posé à m1070.CAPOT_OFFSET, fermé ; --capot-ouvert : volets
  levés (image 0 de KV_Hood_closing) ; --sans=tracteur:EngineDoor : capot déposé. Avant, ces rendus montraient la baie
  moteur à nu.
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import convoi_commun as C  # noqa: E402
import rendus as RD  # noqa: E402
import m1070 as T  # noqa: E402
import m1000 as M  # noqa: E402
import convoi_mesures as CM  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
src, out, pre = argv[0], argv[1], argv[2]


def opt(name, default=None):
    return next((a.split("=", 1)[1] for a in argv if a.startswith(name + "=")), default)


vite = "--vite" in argv
ABIME = "--abime" in argv
RUST = float(opt("--rouille", "0.10"))
SANG = float(opt("--sang", "0.8"))
SHADER = opt("--shader", "auto")
skin = opt("--skin")
VUES = opt("--vues").split(",") if opt("--vues") else None
SANS = set(opt("--sans").split(",")) if opt("--sans") else set()
BRAQ = float(opt("--braquage", "0"))
# 0.6.1 : --pleine : textures entières (1 024 px), pour voir le modèle de près ; sans : réduites à 512 comme le jeu
# (maxVehicleTextureSize)
TAILLE = 4096 if "--pleine" in argv else 512
FORCED = (0.17, 0.5, 0.45)                      # forcedColor des deux véhicules (KV_Convoy.txt)
def dossiers(s):
    """(modèles, textures) d'une source : « mod » (les fichiers du mod) ou un dossier de sortie de convoi.py."""
    if s == "mod":
        s = RD.TEXTURES.replace(os.path.join("textures", "Vehicles"), "")
        return os.path.join(s, "models_X", "vehicles"), os.path.join(s, "textures", "Vehicles")
    return s, s


models, textures = dossiers(src)
# P3 : la remorque peut venir d'ailleurs (--remorque) ; base -> (modèles, textures)
DOSSIERS = {"KV_ArmyTractor": (models, textures),
            "KV_ArmyLowboyTrailer": dossiers(opt("--remorque")) if opt("--remorque") else (models, textures)}
VEH = os.path.join(RD.GAME, "textures", "Vehicles")
os.makedirs(out, exist_ok=True)
TMP = os.path.join(out, "_textures_" + pre)
os.makedirs(TMP, exist_ok=True)
DZ = T.FIFTH_Z - M.KINGPIN_Z
ANIM = {"KV_ArmyTractor": CM.ANIM["tracteur"], "KV_ArmyLowboyTrailer": CM.ANIM["remorque"]}
PORTES = {1: "KV_ArmyTractorDoorFrontLeft", 2: "KV_ArmyTractorDoorFrontRight"}
RAMPES = {1: "KV_ArmyLowboyTrailerRampLeft", 2: "KV_ArmyLowboyTrailerRampRight"}     # 0.6.1
POSE_RAMPES = (opt("--rampes") or "haut,haut").split(",")
# zones du masque (couleurs de convoi_commun.ZONES) : vitres, et vitres + feux (« noTintAlpha » du shader)
VITRES = ("windshield", "win_L", "win_R")
FEUX = ("head_L", "head_R", "tail_L", "tail_R", "stop_L", "stop_R")


def load_np(path):
    img = bpy.data.images.load(path)
    a = C.img_to_np(img)[..., :3] * 255.0
    bpy.data.images.remove(img)
    return a


def box_down(a, size=None):
    size = size or TAILLE
    h, w = a.shape[:2]
    k = max(1, max(h, w) // size)
    if k == 1:
        return a
    return a[:h - h % k, :w - w % k].reshape(h // k, k, w // k, k, -1).mean(axis=(1, 3))


def textures_jeu(base):
    """(caisse réduite à 512, roues : texture 0 réduite, masque des vitres, masque vitres + feux) : chemins PNG."""
    textures = DOSSIERS[base][1]
    a = box_down(load_np(os.path.join(textures, base + ("_" + skin.capitalize() if skin else "") + ".png")))
    a0 = box_down(load_np(os.path.join(textures, base + ".png"))) if skin else a
    m = load_np(os.path.join(textures, base + "_mask.png"))
    vit = np.zeros(m.shape[:2], np.float32)
    feu = np.zeros(m.shape[:2], np.float32)
    for k, col in C.ZONES.items():
        sel = np.all(np.abs(m - np.array(col, np.float32)) < 3, axis=-1)
        if k in VITRES:
            vit[sel] = 1.0
        if k in FEUX:
            feu[sel] = 1.0
    P = {}
    for nom, arr in (("caisse", a), ("roues", a0), ("vitres", np.repeat(vit[..., None] * 255, 3, 2)),
                     ("sansteinte", np.repeat(np.maximum(vit, feu)[..., None] * 255, 3, 2))):
        P[nom] = os.path.join(TMP, "%s_%s.png" % (base, nom))
        C.save_png(arr, P[nom])
    return P


def _img(nt, path, uvname):
    """Image lue comme le jeu : valeurs brutes (le shader du jeu calcule sur les valeurs sRGB), alpha à part."""
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(path, check_existing=True)
    n.image.colorspace_settings.name = "Non-Color"
    n.image.alpha_mode = "CHANNEL_PACKED"
    n.interpolation = "Linear"
    n.extension = "REPEAT"
    uv = nt.nodes.new("ShaderNodeUVMap"); uv.uv_map = uvname
    nt.links.new(uv.outputs[0], n.inputs["Vector"])
    return n


def _math(nt, op, a, b=None, clamp=False):
    return C._math(nt, op, a, b, clamp)


def _mix(nt, fac, c1, c2):
    return C._mix(nt, fac, c1, c2)


def _sep(nt, col, mode="RGB"):
    n = nt.nodes.new("ShaderNodeSeparateColor"); n.mode = mode
    nt.links.new(col, n.inputs[0])
    return n.outputs


def _comb_hsv(nt, h, s, v):
    n = nt.nodes.new("ShaderNodeCombineColor"); n.mode = "HSV"
    for i, x in enumerate((h, s, v)):
        if isinstance(x, (int, float)):
            n.inputs[i].default_value = x
        else:
            nt.links.new(x, n.inputs[i])
    return n.outputs[0]


def _teinte(nt, shell, paint):
    """addDamage du jeu : la teinte de la peinture, la saturation et la valeur de la planche décalées de celles de la
    peinture (- 0,5), bornées à [0 ; 0,9999]. paint : (h, s, v) en nombres ou en sorties de nœuds."""
    h, s, v = _sep(nt, shell.outputs["Color"], "HSV")[:3]
    s2 = _math(nt, "MAXIMUM", _math(nt, "MINIMUM", _math(nt, "ADD", s, _math(nt, "SUBTRACT", paint[1], 0.5)), 0.9999), 0.0)
    v2 = _math(nt, "MAXIMUM", _math(nt, "MINIMUM", _math(nt, "ADD", v, _math(nt, "SUBTRACT", paint[2], 0.5)), 0.9999), 0.0)
    return _comb_hsv(nt, paint[0], s2, v2)


def _sang(nt, col, b2, bm, alpha2):
    """addBlood (vehicle_common.frag.glsl) : b2 = Veh_Blood_Hvy (TextureDamage2Overlay), bm = Veh_Blood_Mask
    (TextureDamage1Overlay) ; a = 1 - (1 - alpha)^3 pour chacune, fa = a x a', ramené à l'intensité, couleur x fa."""
    if SANG < 1e-4:
        return col
    it = min(SANG, 1.0)
    cube = lambda a: _math(nt, "SUBTRACT", 1.0, _math(nt, "POWER", _math(nt, "SUBTRACT", 1.0, a), 3.0))  # noqa: E731
    fa = _math(nt, "MULTIPLY", cube(b2.outputs["Alpha"]), cube(bm.outputs["Alpha"]))
    fa = _math(nt, "DIVIDE", _math(nt, "SUBTRACT", fa, 1.0 - it), it, clamp=True)
    cb = nt.nodes.new("ShaderNodeVectorMath"); cb.operation = "SCALE"
    nt.links.new(b2.outputs["Color"], cb.inputs[0]); nt.links.new(fa, cb.inputs["Scale"])
    k = _math(nt, "MULTIPLY", _math(nt, "MULTIPLY", fa, b2.outputs["Alpha"]), alpha2)
    return _mix(nt, k, col, cb.outputs[0])


def matiere(name, P, ob, mode):
    """Matière d'une caisse ou d'une porte : le shader du jeu imité (voir l'en-tête). P : textures_jeu ; ob : l'objet
    (noms de ses couches d'uv) ; mode : multiuv, norandom ou vehicle."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    outn = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    nt.links.new(bsdf.outputs[0], outn.inputs["Surface"])
    uv0 = ob.data.uv_layers[0].name
    uv1 = ob.data.uv_layers[1].name if (mode != "vehicle" and len(ob.data.uv_layers) > 1) else uv0
    tex = _img(nt, P["caisse"], uv0)
    col = tex.outputs["Color"]
    rust = _img(nt, os.path.join(VEH, "Veh_Rust.png"), uv1)
    col = _mix(nt, _math(nt, "MULTIPLY", rust.outputs["Alpha"], RUST), col, rust.outputs["Color"])
    if ABIME:
        b2 = _img(nt, os.path.join(VEH, "Veh_Blood_Hvy.png"), uv1)
        bm = _img(nt, os.path.join(VEH, "Veh_Blood_Mask.png"), uv1)
        d1 = _img(nt, os.path.join(VEH, "Veh_Damage1.png"), uv1)
        d2 = _img(nt, os.path.join(VEH, "Veh_Damage2.png"), uv1)
        if mode == "vehicle":
            # vehicle.frag : chaque bosse teinte (alpha entier), puis sa planche « Overlay » par-dessus (alpha entier)
            for sh, ov in ((d1, bm), (d2, b2)):
                col = _mix(nt, sh.outputs["Alpha"], col, _teinte(nt, sh, FORCED))
                col = _mix(nt, ov.outputs["Alpha"], col, ov.outputs["Color"])
        else:
            vit = _sep(nt, _img(nt, P["vitres"], uv0).outputs["Color"])[0]           # windowAlpha
            nti = _sep(nt, _img(nt, P["sansteinte"], uv0).outputs["Color"])[0]       # noTintAlpha
            paint = FORCED if mode == "multiuv" else _sep(nt, tex.outputs["Color"], "HSV")[:3]
            col = _sang(nt, col, b2, bm, vit)
            for sh in (d1, d2):
                a = sh.outputs["Alpha"]
                col = _mix(nt, _math(nt, "MULTIPLY", _math(nt, "MULTIPLY", a, 0.75), _math(nt, "SUBTRACT", 1.0, nti)),
                           col, _teinte(nt, sh, paint))
                col = _mix(nt, _math(nt, "MULTIPLY", a, nti), col, sh.outputs["Color"])
            col = _sang(nt, col, b2, bm, _math(nt, "SUBTRACT", 1.0, vit))
    # valeurs sRGB du jeu -> linéaire pour le rendu
    g = nt.nodes.new("ShaderNodeGamma"); g.inputs["Gamma"].default_value = 2.2
    nt.links.new(col, g.inputs["Color"])
    nt.links.new(g.outputs[0], bsdf.inputs["Color"])
    return m


def matiere_roues(name, png):
    m = RD.material(name, png)
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE":
            n.interpolation = "Linear"
    return m


def import_fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    neufs = [o for o in bpy.data.objects if o not in before]
    return neufs


def tenir_fermee(arm, cle=-1):
    """Porte fermée à toutes les images : chaque courbe d'os prend la valeur de sa dernière clé (rendus_portes.py).
    cle (0.6.1, rampes) : la valeur d'une autre clé (0 : la première image de l'action, rampe abaissée)."""
    from bpy_extras import anim_utils
    ad = arm.animation_data
    if not ad or not ad.action:
        return
    cb = anim_utils.action_get_channelbag_for_slot(ad.action, ad.action_slot)
    for fc in cb.fcurves:
        if fc.data_path.startswith("pose.bones"):
            fin = fc.keyframe_points[cle].co[1]
            for kp in fc.keyframe_points:
                kp.co[1] = kp.handle_left[1] = kp.handle_right[1] = fin
            fc.update()


sc = RD.scene(transparent=False)
sc.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (0.74, 0.76, 0.78, 1)
me = bpy.data.meshes.new("sol")
me.from_pydata([(-80, -80, 0), (80, -80, 0), (80, 80, 0), (-80, 80, 0)], [], [(0, 1, 2, 3)])
sol = bpy.data.objects.new("sol", me); sc.collection.objects.link(sol)
gm = bpy.data.materials.new("sol"); gm.use_nodes = True
pbsdf = gm.node_tree.nodes["Principled BSDF"]
pbsdf.inputs["Base Color"].default_value = (0.090, 0.118, 0.036, 1)
pbsdf.inputs["Roughness"].default_value = 0.95
sol.data.materials.append(gm)

BILAN = {}
for base, phys, r, dz in (("KV_ArmyTractor", T.PHYS, T.R, 0.0), ("KV_ArmyLowboyTrailer", M.PHYS, M.R, DZ)):
    models = DOSSIERS[base][0]
    P = textures_jeu(base)
    neufs = import_fbx(os.path.join(models, base + ".fbx"))
    body = next(o for o in neufs if o.type == "MESH")
    mode = SHADER if SHADER != "auto" else ("multiuv" if len(body.data.uv_layers) > 1 else "vehicle")
    BILAN[base] = {"couches_uv": len(body.data.uv_layers), "shader": mode}
    body.data.materials.clear(); body.data.materials.append(matiere(base + "_caisse", P, body, mode))
    body.location = Vector(C.to_blender((0.0, 0.0, dz)))
    mw = matiere_roues(base + "_roues", P["roues"])
    parts = {}
    for k, suf in (("wheel", "Wheel"), ("axle", "Axle")):
        o = next(x for x in import_fbx(os.path.join(models, base + suf + ".fbx")) if x.type == "MESH")
        o.data.materials.clear(); o.data.materials.append(mw)
        o.hide_render = True
        parts[k] = o
    veh = "tracteur" if base == "KV_ArmyTractor" else "remorque"
    for wname, (x, z, model, mx) in phys.items():
        if "%s:%s" % (veh, wname) in SANS:
            BILAN[base].setdefault("roues_otees", []).append(wname)
            continue
        o = RD.instance(parts[model.lower()], base + "_" + wname)
        o.hide_render = False             # 16/12/2026 : la copie gardait le hide_render de la source (roues absentes)
        o.location = Vector(C.to_blender((x + mx, r, z + dz)))
        if BRAQ and veh == "tracteur" and wname.startswith("Front"):
            c = o.location.copy()
            rot = Matrix.Translation(c) @ Matrix.Rotation(BRAQ, 4, "Z") @ Matrix.Translation(-c)
            o.matrix_basis = rot @ o.matrix_basis
    an = ANIM.get(base)
    if an and os.path.exists(os.path.join(models, an[0] + ".fbx")):
        o = RD.instance(parts["axle"], base + "_" + an[1])
        o.hide_render = False
        o.location = Vector(C.to_blender((0.0, an[3], an[4] + dz)))
    if base == "KV_ArmyTractor":
        for k, nom in PORTES.items():
            path = os.path.join(models, nom + ".fbx")
            if not os.path.exists(path):
                continue
            neufs = import_fbx(path)
            mo = next(o for o in neufs if o.type == "MESH")
            arm = next((o for o in neufs if o.type == "ARMATURE"), None)
            mo.data.materials.clear(); mo.data.materials.append(matiere(nom, P, mo, "vehicle"))
            sg = 1.0 if k == 1 else -1.0
            vide = bpy.data.objects.new("charniere_%d" % k, None)
            sc.collection.objects.link(vide)
            vide.location = Vector(C.to_blender((sg * T.CHARNIERE[0], T.CHARNIERE[1], T.CHARNIERE[2])))
            for o in neufs:
                if o.parent is None:
                    o.parent = vide
            if arm:
                tenir_fermee(arm)
            BILAN[base]["portes"] = BILAN[base].get("portes", 0) + 1
        # 0.6.1 (relecture du 17/12/2026) : le capot (pièce EngineDoor, modèle à squelette, shader vehicle comme les
        # portes), posé à m1070.CAPOT_OFFSET, fermé (--capot-ouvert : volets levés, image 0 de KV_Hood_closing) ;
        # absent avec --sans=tracteur:EngineDoor (capot déposé : le jeu ne dessine pas une pièce sans objet)
        cap = os.path.join(models, "KV_ArmyTractorHood.fbx")
        if os.path.exists(cap):
            if "tracteur:EngineDoor" in SANS:
                BILAN[base]["capot"] = "déposé"
            else:
                neufs = import_fbx(cap)
                mo = next(o for o in neufs if o.type == "MESH")
                arm = next((o for o in neufs if o.type == "ARMATURE"), None)
                mo.data.materials.clear(); mo.data.materials.append(matiere("KV_ArmyTractorHood", P, mo, "vehicle"))
                vide = bpy.data.objects.new("charniere_capot", None)
                sc.collection.objects.link(vide)
                vide.location = Vector(C.to_blender(T.CAPOT_OFFSET))
                for o in neufs:
                    if o.parent is None:
                        o.parent = vide
                ouvert = "--capot-ouvert" in argv
                if arm:
                    tenir_fermee(arm, 0 if ouvert else -1)
                BILAN[base]["capot"] = "ouvert" if ouvert else "fermé"
        # P3 : roue de secours (modèle de roue, pièce KV_SpareTire) et cheminée (pièce Muffler), modèles statiques
        # au shader vehiclewheel (texture 0), posés à l'offset de leur pièce, rotate 0 ; absents si démontés (--sans)
        chem = os.path.join(models, "KV_ArmyTractorMuffler.fbx")
        if os.path.exists(chem):
            BILAN[base]["p3"] = {}
            if "tracteur:KV_SpareTire" in SANS:
                BILAN[base]["p3"]["KV_SpareTire"] = "démontée"
            else:
                o = RD.instance(parts["wheel"], base + "_KV_SpareTire")
                o.hide_render = False
                o.location = Vector(C.to_blender(T.SECOURS))
                BILAN[base]["p3"]["KV_SpareTire"] = [round(v, 3) for v in o.location]
            if "tracteur:Muffler" in SANS:
                BILAN[base]["p3"]["Muffler"] = "démontée"
            else:
                mo = next(x for x in import_fbx(chem) if x.type == "MESH")
                mo.data.materials.clear(); mo.data.materials.append(mw)
                mo.location = Vector(C.to_blender(T.CHEMINEE))
                bpy.context.view_layer.update()
                bb = [mo.matrix_world @ v.co for v in mo.data.vertices]
                BILAN[base]["p3"]["Muffler"] = {"rotation": [round(v, 4) for v in mo.rotation_euler],
                                                "z_blender": [round(min(p.z for p in bb), 3), round(max(p.z for p in bb), 3)]}
    if base == "KV_ArmyLowboyTrailer":
        # 0.6.1 : le générateur du plateau (pièce KV_CargoGenerator), modèle statique au shader vehiclewheel
        # (texture 0), posé à l'offset de sa pièce, rotate 0 ; absent si un joueur l'a pris (--sans)
        gen = os.path.join(models, "KV_ConvoyGenerator.fbx")
        if os.path.exists(gen):
            if "remorque:KV_CargoGenerator" in SANS:
                BILAN[base]["generateur"] = "pris"
            else:
                mo = next(x for x in import_fbx(gen) if x.type == "MESH")
                mo.data.materials.clear(); mo.data.materials.append(mw)
                mo.location = Vector(C.to_blender((M.GEN[0], M.GEN[1], M.GEN[2] + dz)))
                bpy.context.view_layer.update()
                bb = [mo.matrix_world @ v.co for v in mo.data.vertices]
                BILAN[base]["generateur"] = {
                    "triangles": len(mo.data.polygons), "couches_uv": len(mo.data.uv_layers),
                    "boite_script": [[round(min(-p.x for p in bb), 3), round(max(-p.x for p in bb), 3)],
                                     [round(min(p.z for p in bb), 3), round(max(p.z for p in bb), 3)],
                                     [round(min(p.y for p in bb) - dz, 3), round(max(p.y for p in bb) - dz, 3)]]}
        # 0.6.1 : rampes à part (pièces à squelette, shader vehicle), l'os sur l'axe des charnières à x 0
        for k, nom in RAMPES.items():
            path = os.path.join(models, nom + ".fbx")
            if not os.path.exists(path):
                continue
            neufs = import_fbx(path)
            mo = next(o for o in neufs if o.type == "MESH")
            arm = next((o for o in neufs if o.type == "ARMATURE"), None)
            mo.data.materials.clear(); mo.data.materials.append(matiere(nom, P, mo, "vehicle"))
            vide = bpy.data.objects.new("charniere_rampe_%d" % k, None)
            sc.collection.objects.link(vide)
            yh, zh = M.charniere_rampes()
            vide.location = Vector(C.to_blender((0.0, yh, zh + dz)))
            for o in neufs:
                if o.parent is None:
                    o.parent = vide
            pose = POSE_RAMPES[k - 1]
            if arm:
                tenir_fermee(arm, {"haut": -1, "bas": 0}[pose] if pose in ("haut", "bas") else int(pose))
            BILAN[base].setdefault("rampes", {})[nom] = pose
sc.frame_set(1)

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam); sc.camera = cam
PX = 64 / (2 * math.cos(math.radians(45)))


def game_shot(name, target, side, w_units, h_units, zoom=1.0, elev=30.0):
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


R2 = math.sqrt(0.5)
game_shot("jeu", (0.0, 1.4, DZ / 2 - 2.2), (R2, R2), 21.5, 13.0)
game_shot("jeu_arriere", (0.0, 1.4, DZ / 2 - 2.2), (-R2, -R2), 21.5, 13.0)
game_shot("jeu_proche", (0.0, 1.8, -1.6), (R2, R2), 8.0, 5.6, zoom=2.0)
game_shot("jeu_proche_remorque", (0.0, 1.6, DZ + 1.5), (R2, R2), 9.0, 6.0, zoom=2.0)
# 0.6.0 : quatre directions, rampes relevées, moyeux, roues braquées (voir l'en-tête)
for k, sd in {"N": (-R2, -R2), "E": (-R2, R2), "S": (R2, R2), "O": (R2, -R2)}.items():
    game_shot("cap_" + k, (0.0, 1.4, DZ / 2 - 2.2), sd, 21.5, 13.0)
zr = DZ + M.RAMP_Z
game_shot("rampes_N", (0.0, 1.9, zr), (-R2, -R2), 6.0, 4.6, zoom=2.0)
game_shot("rampes_O", (0.0, 1.9, zr), (R2, -R2), 6.0, 4.6, zoom=2.0)
game_shot("rampes_profil", (0.0, 1.9, zr + 0.3), (1.0, 0.0), 4.0, 3.4, zoom=2.0, elev=0.0)
game_shot("moyeux_avant", (T.TRACK, 0.8, T.Z_AXLES[0]), (R2, R2), 5.0, 3.6, zoom=2.0)
game_shot("moyeux_arriere", (T.TRACK, 0.8, (T.Z_AXLES[1] + T.Z_AXLES[3]) / 2), (R2, R2), 7.0, 4.4, zoom=2.0)
game_shot("moyeux_remorque", (M.X_OUT, 0.7, DZ + M.Z_AXLES[2]), (R2, R2), 6.0, 4.0, zoom=2.0)
game_shot("braque_g", (T.TRACK, 0.8, T.Z_AXLES[0]), (R2, R2), 4.0, 3.0, zoom=2.5)
game_shot("braque_d", (-T.TRACK, 0.8, T.Z_AXLES[0]), (-R2, R2), 4.0, 3.0, zoom=2.5)
game_shot("braque_face", (0.0, 0.9, T.Z_AXLES[0]), (0.0, 1.0), 4.4, 2.8, zoom=2.5)
# 0.6.1 : l'arrière de la remorque, rampes relevées ou abaissées (--rampes)
za = zr - 0.85
game_shot("arriere_N", (0.0, 1.25, za), (-R2, -R2), 7.4, 5.6)
game_shot("arriere_O", (0.0, 1.25, za), (R2, -R2), 7.4, 5.6)
game_shot("arriere2_N", (0.0, 1.25, za), (-R2, -R2), 6.2, 5.2, zoom=2.0)
game_shot("arriere2_O", (0.0, 1.25, za), (R2, -R2), 6.2, 5.2, zoom=2.0)
game_shot("charniere_O", (M.RAMP_X, 1.0, zr - 0.15), (R2, -R2), 2.2, 1.7, zoom=4.0)
game_shot("charniere_N", (-M.RAMP_X, 1.0, zr - 0.15), (-R2, -R2), 2.2, 1.7, zoom=4.0)
game_shot("rampes_bas_profil", (0.0, 1.2, zr - 0.9), (1.0, 0.0), 4.6, 3.2, zoom=2.0, elev=0.0)
# P3 : le flanc droit du tracteur derrière la cabine, trois quarts arrière droit (de l'avant, la cabine et son
# marchepied cachent la roue de secours) : la roue de secours, puis le dos de la cabine et la cheminée
game_shot("secours", (-1.0, 1.0, 0.5), (-R2, -R2), 3.6, 3.0, zoom=2.0)
game_shot("secours_z1", (-0.8, 1.5, 0.0), (-R2, -R2), 8.0, 5.6)
game_shot("secours_profil", (-1.0, 0.95, 0.55), (-1.0, 0.0), 2.6, 1.9, zoom=2.0, elev=0.0)
game_shot("cheminee", (-0.95, 2.45, 0.3), (-R2, -R2), 3.6, 3.4, zoom=2.0)
# 0.6.1 : l'arrière du plateau et le générateur (trois quarts arrière : de l'avant, les caisses le cachent)
zg = DZ + M.Z_GEN
game_shot("plateau_O", (0.0, 1.5, zg - 0.9), (R2, -R2), 7.6, 5.4)
game_shot("plateau_N", (0.0, 1.5, zg - 0.9), (-R2, -R2), 7.6, 5.4)
game_shot("plateau2_O", (0.0, 1.45, zg - 0.4), (R2, -R2), 5.0, 3.6, zoom=2.0)
game_shot("generateur_O", (0.0, 1.43, zg), (R2, -R2), 1.45, 1.20, zoom=5.0)
game_shot("generateur_N", (0.0, 1.43, zg), (-R2, -R2), 1.45, 1.20, zoom=5.0)
game_shot("generateur_profil", (0.0, 1.43, zg), (0.0, -1.0), 1.30, 1.00, zoom=4.0, elev=8.0)
print("RENDUS P2 OK", out, pre, BILAN)
