"""Les modèles du convoi de Knox Visitor 0.2.0, faits dans Blender (design B « Le lourd », choisi par le joueur).
0.6.0 : par défaut, le convoi refait d'après photos et choisi par le joueur le 13/12/2026 : tracteur M1070A0 version B
(--style=M1070B, m1070.py) et semi-remorque M1000 version B, moitié B en long (--m1000=B, m1000.py). L'ancien convoi
(M-994 + M-377, cage aux trois chapeaux) ne se refait plus d'ici (14/12/2026) : le reprendre au commit 28b8ea7.
14/12/2026, convoi refait d'après photos et mesures (m1070.py, m1000.py, convoi_chargement.py) :
    --chargement=A|B|C|non (défaut A) : ce que porte la semi-remorque (convoi_chargement.ARRANGEMENTS), à la place de
              la cage aux chapeaux et de la roue de secours du col ;
    --livrees=otan,vert,sable : les trois peintures du même véhicule (skins du jeu, index 0, 1, 2 de KV_Convoy.txt).
              Un seul modèle, un seul dépliage, une seule cuisson des passes (occlusion, arêtes, hauteur, bruits,
              masque, creux) ; seule la passe de couleur (albedo) est recuite pour chaque livrée en plus, puis chaque
              livrée est peinte (convoi_livrees.paint). Écrit KV_ArmyTractor.png (la 1re livrée, index 0 : son nom est
              gardé pour les sauvegardes), KV_ArmyTractor_Vert.png, KV_ArmyTractor_Sable.png, de même pour
              KV_ArmyLowboyTrailer ; masque et feux communs. Les modèles de roue et d'essieu lisent toujours la
              texture 0 : leurs îles (élargies de 3 px) sont recopiées de la livrée 0 dans les autres (wheel_islands).
              Avec --cache, les couleurs des autres livrées sont gardées dans passes_<véhicule>.npz (albedo_<livrée>) :
              --repeindre refait les trois peintures sans rien cuire.
    blender -b --factory-startup -P dev/blender/convoi.py -- tout --livrees=otan,vert,sable --chargement=A \
              --sortie=<dossier> --cache=<dossier>
    Essieux animés (14/12/2026, « La roue du milieu ne fonctionne pas ») : l'essieu du milieu du tracteur et la
              dernière ligne de la remorque sont des pièces du véhicule qui tournent en boucle (ANIMES) :
              KV_ArmyTractorMidAxle.fbx et KV_ArmyLowboyTrailerLastAxle.fbx, contrôlés à l'écriture
              (controle_essieu_anime) ; --essieux-fixes (plan B) : ils reviennent, fixes, dans la caisse.

    blender -b --factory-startup -P dev/blender/convoi.py -- tout          tout refaire (environ 1 min)
    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur      le tracteur seul (modèles, textures)
    blender -b --factory-startup -P dev/blender/convoi.py -- remorque      la remorque seule
    blender -b --factory-startup -P dev/blender/convoi.py -- rendus        rendus et planche (modèles déjà faits)
    options : --vite (moins d'échantillons), --apercu (géométrie seule : triangles, boîtes, sans cuisson),
              --cache=<dossier> (garde les passes cuites), --repeindre (repeint depuis ce cache, sans cuire),
              --planche=<fichier.png> --prototype=<dossier> (planche avant/après, hors du dépôt : rendus.py)
    0.5 (branche v0.5/esthetique), variantes d'aspect du tracteur, à faire choisir (convoi_tracteur_variantes.py) :
              --style=actuel|A|B|C (par défaut : B, choisie par le joueur le 03/12/2026 ; actuel = le tracteur de la 0.4.0), --peinture=fini|otan (la peinture
              seule), --sortie=<dossier> (FBX, PNG, .blend et infos.json écrits là, pas dans le mod ni dans le dépôt) ;
              images : rendus_variantes.py. Sans --sortie, une variante remplace les fichiers du mod (intégration).
    0.5 (branche v0.5/remorqueB), peintures de la remorque assorties au tracteur B, à faire choisir
              (convoi_remorque.configure) : -- remorque --peinture=actuel|otan|vert --sortie=<dossier>
              (avec « tout » : --peinture-remorque=...) ; par défaut « otan » (choisie par le joueur le 04/12/2026), « actuel » = la remorque de la 0.4.0 ;
              images : rendus_remorque.py.

Pour chaque véhicule : modèle léger (le jeu) et modèle détaillé (biseaux, calandre, vitres, pochoirs, sculptures),
dépliage des uv (Smart UV Project, îles rangées), cuisson Cycles du détaillé vers le léger (couleur, occlusion
ambiante, arêtes, hauteur et normales, bruits, masque des zones), peinture « esprit du jeu » (convoi_commun.paint),
export FBX (réglages du calibrage : calibrage.py, docs/convoi.md), fichier .blend dans dev/blender/.
Écrit (media = mod/Contents/mods/KnoxVisitor/42/media) :
  media/models_X/vehicles/KV_ArmyTractor.fbx, KV_ArmyTractorWheel.fbx, KV_ArmyTractorAxle.fbx,
                          KV_ArmyTractorMidAxle.fbx et KV_ArmyLowboyTrailerLastAxle.fbx (animés, 14/12/2026),
                          KV_ArmyLowboyTrailer.fbx (avec la moitié B et, 14/12/2026, le chargement :
                          convoi_chargement.py), KV_ArmyLowboyTrailerWheel.fbx, ...Axle.fbx
  media/textures/Vehicles/KV_ArmyTractor.png (512 x 512), _mask.png, _lights.png,
                          KV_ArmyLowboyTrailer.png (1 024 x 512 : la remorque à gauche, la moitié B de la soucoupe
                          à droite), _mask, _lights
  dev/blender/convoi_tracteur.blend, convoi_remorque.blend, dev/blender/infos.json ; rendus : rendus.py
  (docs/images/rendu_convoi.png, rendu_tracteur.png, dev/blender/rendus/*_rgba.png et leur note pz_style).
0.4.0 : les FBX des roues et des essieux (shader vehiclewheel) ont deux couches d'uv identiques, sinon le jeu lit les
uv du pneu dans un autre modèle (pneus camouflés en jeu, invisibles dans Blender : convoi_commun.export_fbx ;
contrôle : dev/check_vehicles.py, règle 8). Petites pièces sombres de la caisse : règle en tête de convoi_remorque.py.
"""
import json, math, os, sys, time
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import convoi_mesures as CM  # noqa: E402
import convoi_commun as C  # noqa: E402
import convoi_tracteur as TR  # noqa: E402
import convoi_remorque as RE  # noqa: E402
import convoi_moitie_b as MB  # noqa: E402
import convoi_livrees as LV  # noqa: E402

# 0.5 : matières d'origine (avant tout réglage d'une variante) ; chaque véhicule part de là et règle sa propre peinture
# (avant, le réglage du tracteur B, global, passait aussi à la remorque : son camouflage devenait celui du tracteur B)
CATS0, CAMO_FN0, CAMO_CATS0 = dict(C.CATS), C.CAMO_FN, set(C.CAMO_CATS)
PEINT = {"tracteur": None, "remorque": "actuel"}      # --peinture du tracteur (None : celle du style), de la remorque
CARC = {"tracteur": (), "remorque": ()}               # ids peints en CARC mate (convoi_commun.paint) : remorque

ROOT = os.path.dirname(os.path.dirname(HERE))
MEDIA = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media")
MODELS = os.path.join(MEDIA, "models_X", "vehicles")
TEXTURES = os.path.join(MEDIA, "textures", "Vehicles")
INFOS = os.path.join(HERE, "infos.json")
BLENDS = HERE        # dossier des .blend (--sortie : ailleurs)
TEX = 1024           # texture finale (le tracteur ; la moitié gauche de la remorque) — 12/12/2026 : « HD »,
                     # le jeu accepte 256/512/1024/2048 (option « Maximum Vehicle Texture Size »)
BAKE = 2048          # cuisson à 2x, puis réduction (bords lissés)
OFFSET = Vector((30.0, 0.0, 0.0))    # roues posées loin de la caisse pendant la cuisson
_HET = False             # 13/12/2026 : le tracteur est le M1070 (style HET), cotes de convoi_mesures.HET
# 0.6.0 (13/12/2026, « les textures ne sont pas belles ») : --livree=vert|otan|sable (convoi_livrees.py) : peinture
# refaite pour 512 px, dessous des véhicules moins dense en texels, remorque en atlas carré (CARRE). None : comme avant.
LIVREE = None
DESSOUS = 0.35           # échelle des îles d'uv tournées vers le bas (convoi_commun.unwrap, weights « _dessous »)
CARRE = (0.5, 0.5, 1.0, 1.0)   # remorque 0.6.0 : carré uv de la moitié B (haut à droite, comme dans soucoupe.png)
# 14/12/2026 : --livrees=otan,vert,sable : LIVREE est la première (texture 0), EN_PLUS les autres (textures 1, 2)
EN_PLUS = ()
# 14/12/2026 : îles d'uv du chargement (convoi_chargement.MATIERES) à 0,36 de la densité de la caisse : environ 40 %
# de celle de la moitié B (mesuré à la cuisson, infos.json : moitié B 46 px par case à 1 024 ; chargement 15,4 avec
# 0,30, d'où 0,36 pour environ 18) ; des faces unies, aux couleurs franches, n'ont pas besoin de plus
UV_CHARGEMENT = 0.36


# 14/12/2026, essieux animés (« La roue du milieu ne fonctionne pas ») : le jeu ne prend que 4 roues physiques ;
# l'essieu qui n'en a pas est une pièce du véhicule dont le modèle tourne en boucle (KV_ConvoyAxle.lua joue l'action
# plus ou moins vite selon la vitesse : rate 1 = un tour par seconde). Le modèle : celui de l'essieu (même maillage,
# mêmes uv dans la texture du véhicule : rien de plus dans l'atlas), lié à un seul os au centre de l'essieu, l'action :
# un tour en IMAGES images à IPS images par seconde, de 0 à -360° autour de l'axe x du fichier (la droite du véhicule :
# -X du script), linéaire ; le haut du pneu va vers l'avant. Noms communs avec KV_Convoy.txt et le Lua (chef de
# projet, essieu_milieu.md) : véhicule -> (fichier, os, action).
ANIMES = {"tracteur": ("KV_ArmyTractorMidAxle", "Axle", "KV_MidAxle_Roll"),
          "remorque": ("KV_ArmyLowboyTrailerLastAxle", "Axle", "KV_LastAxle_Roll")}
IMAGES, IPS = 30, 30
FBX_SECONDE = 46186158000          # unités de temps FBX par seconde (KTime)


def essieu_anime(key):
    """(z, rayon) de l'essieu animé du véhicule, ou None (plan B --essieux-fixes, ancien convoi)."""
    if key == "tracteur" and TR.STYLE.startswith("M1070"):
        import m1070
        return (m1070.Z_ANIME, m1070.R) if m1070.ANIME else None
    if key == "remorque" and RE.M1000:
        import m1000
        return (m1000.Z_ANIME, m1000.R) if m1000.ANIME else None
    return None


def nom_texture(base, livree):
    """Nom de la texture d'une livrée : la 1re garde le nom d'avant (texture 0 des skins), les autres prennent un
    suffixe (KV_ArmyTractor_Vert.png, _Sable)."""
    return base if livree == LIVREE else "%s_%s" % (base, livree.capitalize())


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return [x for x in a if not x.startswith("--")], {x for x in a if x.startswith("--")}


def opt(opts, name, default=None):
    return next((o.split("=", 1)[1] for o in opts if o.startswith(name + "=")), default)


def variante(key):
    """Le tracteur dans une variante d'aspect (0.5) ? (la remorque n'a que des peintures : convoi_remorque.configure)"""
    return key == "tracteur" and TR.STYLE != "actuel"


def peinture(key, livree=None):
    """Remet les matières d'origine, puis règle la peinture du véhicule (avant sa construction) ; livree : une autre
    que LIVREE (couleurs des livrées en plus, à la cuisson de leur albedo et à leur peinture)."""
    C.CATS.clear(); C.CATS.update(CATS0)
    C.CAMO_FN, C.CAMO_CATS = CAMO_FN0, set(CAMO_CATS0)
    if key == "tracteur":
        TR.set_style(TR.STYLE, PEINT["tracteur"])
    else:
        CARC["remorque"] = RE.configure(PEINT["remorque"])
    if livree or LIVREE:
        LV.configure(livree or LIVREE, ("camo",) if key == "tracteur" else RE.PEINTES)


def carre(key):
    """0.6.0 : la remorque en atlas carré, la moitié B dans le coin CARRE (avec une livrée et la M1000)."""
    return key == "remorque" and bool(LIVREE) and bool(RE.M1000)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)


def coll(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


VEH = {
    "tracteur": dict(mod=TR, name="KV_ArmyTractor", texw=TEX, seed=7),
    "remorque": dict(mod=RE, name="KV_ArmyLowboyTrailer", texw=2 * TEX, seed=11),
}


def build(key, hi, col, hb=None):
    """Objets d'un véhicule : caisse, roue, essieu (+ pochoirs en détaillé)."""
    V = VEH[key]; M = V["mod"]
    out = {}
    for part, fn in (("body", M.build_body), ("wheel", M.build_wheel), ("axle", M.build_axle)):
        g = C.Geo(hi)
        if part == "body" and key == "remorque":
            fn(g, hb)
        else:
            fn(g)
        if part != "body" and variante(key):
            import convoi_tracteur_variantes as VA
            VA.wheel_uvk(g)
        out[part] = C.make_object(g, "%s_%s_%s" % (key, part, "detail" if hi else "jeu"), col, hi=hi)
        out[part + "_tris"] = g.tris()
    if hi:
        g = C.Geo(True)
        M.build_decals(g)
        out["decals"] = C.make_object(g, "%s_pochoirs" % key, col, hi=True)
    return out


def halfb_object(hb, col, square=False):
    """La moitié B : un objet à part (uv de la texture de la soucoupe, moitié droite de l'atlas de la remorque).
    square (0.6.0) : atlas carré, la moitié B dans son carré du haut à droite, comme dans soucoupe.png (v vers le haut)."""
    me = bpy.data.meshes.new("moitie_B")
    verts, faces, uvs = [], [], []
    for P3, U3 in hb:
        if C.MIROIR:
            P3, U3 = P3[::-1], U3[::-1]
        b = len(verts)
        verts += [C.to_mesh(p) for p in P3]
        faces.append((b, b + 1, b + 2))
        if square:
            uvs += [(u, 1.0 - v) for u, v in U3]          # le carré de B à sa place de soucoupe.png
        else:
            uvs += [(u, 1.0 - 2.0 * v) for u, v in U3]    # carré de B (haut à droite de soucoupe.png) -> moitié droite
    me.from_pydata(verts, [], faces)
    me.update()
    uvl = me.uv_layers.new(name="UVMap")
    for i, lp in enumerate(me.loops):
        uvl.data[i].uv = uvs[i]
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("moitie_B", me)
    col.objects.link(ob)
    C.set_sharp(ob, 50.0)
    return ob


def wheel_places(key, anime=False):
    """(modèle, position Blender du centre) pour chaque roue physique : le modèle de la pièce, recentré. anime
    (14/12/2026) : plus l'essieu animé (le modèle de l'essieu à sa place), pour l'occlusion et l'aperçu."""
    r = CM.TRACTOR_R if key == "tracteur" else CM.TRAILER_R
    phys = CM.PHYS[key]
    if key == "remorque" and RE.M1000:             # la M1000 d'après les photos (m1000.py)
        import m1000
        r, phys = m1000.R, m1000.PHYS
    elif key == "remorque" and _HET:               # la M1000 sur ses 5 essieux
        r, phys = CM.HET["remorque"]["r"], CM.PHYS_HET["remorque"]
    if key == "tracteur" and _HET:                 # 13/12/2026 : cotes et roues du M1070 (docs/het.md)
        r, phys = CM.HET["tracteur"]["r"], CM.PHYS_HET["tracteur"]
    if key == "tracteur" and TR.STYLE.startswith("M1070"):     # le M1070A0 d'après les photos (m1070.py)
        import m1070
        r, phys = m1070.R, m1070.PHYS
    out = []
    for wname, (x, z, model, mx) in phys.items():
        out.append((model.lower(), Vector(C.to_blender((x + mx, r, z)))))
    ea = essieu_anime(key) if anime else None
    if ea:
        out.append(("axle", Vector(C.to_blender((0.0, ea[1], ea[0])))))
    return out


def bbox_script(objs):
    pts = []
    for ob in objs:
        for v in ob.data.vertices:
            p = ob.matrix_world @ v.co
            pts.append((-p.x, p.z, p.y))           # Blender -> script
    return [(round(min(p[i] for p in pts), 3), round(max(p[i] for p in pts), 3)) for i in range(3)]


def texel_density(objs, size):
    """Densité des texels (px par case) : racine(aire uv x size² / aire 3D), sur toutes les faces."""
    a3 = auv = 0.0
    for ob in objs:
        me = ob.data
        uv = me.uv_layers.active.data
        for p in me.polygons:
            a3 += p.area
            pts = [uv[i].uv for i in p.loop_indices]
            s = 0.0
            for i in range(len(pts)):
                x0, y0 = pts[i]; x1, y1 = pts[(i + 1) % len(pts)]
                s += x0 * y1 - x1 * y0
            auv += abs(s) / 2
    return math.sqrt(auv * size * size / a3)


# 0.4.0 : îles des béquilles de la remorque 1,8 fois plus denses que le reste (3,2 fois plus de texels), écart de
# 5 px (texture finale) entre elles et autour du bloc ; le fond du bloc est peint sombre (C.dark_block). Le bloc est
# épinglé au coin bas gauche du carré de la remorque : la rouille du jeu (Veh_Rust.png, textureRust, mêlée par
# vehicle.frag aux mêmes uv : mix(col, rouille, rouille.a x rouille du véhicule)) y a un alpha nul (u 0 à 0,375 et
# v 0 à 0,375 du carré, mesuré sur le fichier du jeu 42.22.2) ; au hasard du rangement, il tombait sur une tache.
BLOCK = {"scale": 1.8, "pad": 5.0 / TEX, "at": (0.005, 0.005)}


def support_uv(ob, value=1):
    """Triangles uv des faces dont « kv_appui » vaut value (1 : béquilles ; 0 : le reste) d'un objet."""
    me = ob.data
    att = me.attributes.get("kv_appui")
    uv = me.uv_layers.active.data
    tris = []
    for p in me.polygons:
        if (att.data[p.index].value if att else 0) != value:
            continue
        L = [tuple(uv[i].uv) for i in p.loop_indices]
        tris += [(L[0], L[k], L[k + 1]) for k in range(1, len(L) - 1)]
    return tris


def texel_density_faces(ob, size, value=1):
    """Densité des texels (px par case) des seules faces « kv_appui » = value."""
    me = ob.data
    att = me.attributes.get("kv_appui")
    uv = me.uv_layers.active.data
    a3 = auv = 0.0
    for p in me.polygons:
        if att.data[p.index].value != value:
            continue
        a3 += p.area
        pts = [uv[i].uv for i in p.loop_indices]
        auv += abs(sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
                       for i in range(len(pts)))) / 2
    return math.sqrt(auv * size * size / a3)


def texel_density_mats(objs, size, cats=None, exclure=False):
    """14/12/2026 : densité des texels (px par case) des faces de certaines matières (défaut : le chargement) ;
    exclure : de toutes les autres faces."""
    if cats is None:
        import convoi_chargement as CH
        cats = CH.MATIERES
    a3 = auv = 0.0
    for ob in (objs if isinstance(objs, (list, tuple)) else [objs]):
        me = ob.data
        uv = me.uv_layers.active.data
        for p in me.polygons:
            m = me.materials[p.material_index] if p.material_index < len(me.materials) else None
            if ((m.get("cat") if m else None) in cats) == exclure:
                continue
            a3 += p.area
            pts = [uv[i].uv for i in p.loop_indices]
            auv += abs(sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
                           for i in range(len(pts)))) / 2
    return math.sqrt(auv * size * size / a3) if a3 else 0.0


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ------------------------------------------------------------------ cuisson et peinture
def bake_vehicle(key, low, high, extra_occluders, opts, livrees=()):
    """Cuisson de toutes les passes vers un objet de cuisson (caisse + roue + essieu joints, roues au loin).
    livrees (14/12/2026) : livrées en plus ; pour chacune, la seule passe de couleur, recuite avec ses teintes
    (passes « albedo_<livrée> »)."""
    C.setup_cycles()
    # objet de cuisson : copies des légers, roues décalées
    tmp = []
    for part, shift in (("body", Vector()), ("wheel", OFFSET), ("axle", OFFSET + Vector((0, 4.0, 0)))):
        ob = low[part].copy(); ob.data = low[part].data.copy(); ob.location = shift
        bpy.context.scene.collection.objects.link(ob); tmp.append(ob)
    C.select_only(tmp)
    bpy.ops.object.join()
    target = bpy.context.view_layer.objects.active
    target.name = "cible_cuisson"
    # la cible (modèle léger) ne doit cacher ni éclairer rien : sinon elle couvre le détaillé (occlusion nulle)
    for attr in ("visible_camera", "visible_diffuse", "visible_glossy", "visible_transmission",
                 "visible_volume_scatter", "visible_shadow"):
        setattr(target, attr, False)
    # détaillés des roues décalés de même ; occluders (roues à leur place) pour l'occlusion de la caisse
    high["wheel"].location = OFFSET
    high["axle"].location = OFFSET + Vector((0, 4.0, 0))
    occ = []
    for model, pos in wheel_places(key, anime=True):
        src = high[model]
        o = src.copy(); o.location = pos
        bpy.context.scene.collection.objects.link(o); occ.append(o)
    # les modèles légers d'origine sont à la même place que les détaillés : hors des rayons pendant la cuisson
    hidden = [low[p] for p in ("body", "wheel", "axle")]
    for o in hidden:
        o.hide_render = True
    for o in extra_occluders:
        o.hide_render = False
    for ob in (high["wheel"], high["axle"]):
        ob["kv_plat"] = 1.0; ob["kv_h"] = 0.55
    srcs = [high["body"], high["wheel"], high["axle"]]
    S = 4 if "--vite" in opts else 16
    passes = {}
    t0 = time.time()
    todo = [("albedo", "EMIT", 8, True), ("ao", "AO", 32 if "--vite" in opts else 160, False),
            ("edge", "EMIT", S, False), ("geo", "EMIT", 1, False), ("noise", "EMIT", 1, False), ("mask", "EMIT", 1, False)]
    if variante(key) or LIVREE:
        # 0.5 : creux fins (occlusion à 6 cm : joints, fentes, pieds des pièces), pour la peinture des variantes
        todo.append(("cav", "AO", 24 if "--vite" in opts else 96, False))
    world = bpy.context.scene.world.light_settings
    for pname, ptype, samples, use_decals in todo:
        if ptype == "EMIT":
            C.set_pass(srcs + [high["decals"]], pname)
        world.distance = 0.06 if pname == "cav" else 0.6
        img = C.new_float_image("passe_" + pname, BAKE, BAKE)
        sel = srcs + ([high["decals"]] if use_decals else [])
        passes[pname] = C.bake(target, sel, ptype, img, samples)
        print("  %s : passe %-6s cuite (%.0f s)" % (key, pname, time.time() - t0))
    for lv in livrees:
        peinture(key, lv)                      # teintes de la livrée : les matières relisent C.CATS
        C.set_pass(srcs + [high["decals"]], "albedo")
        img = C.new_float_image("passe_albedo_" + lv, BAKE, BAKE)
        passes["albedo_" + lv] = C.bake(target, srcs + [high["decals"]], "EMIT", img, 8)
        print("  %s : couleur de la livrée %s cuite (%.0f s)" % (key, lv, time.time() - t0))
    if livrees:
        peinture(key)
    world.distance = 0.6
    for o in occ:
        bpy.data.objects.remove(o)
    for o in hidden:
        o.hide_render = False
    high["wheel"].location = Vector(); high["axle"].location = Vector()
    bpy.data.objects.remove(target)
    return passes


def finish_textures(key, passes, info=None, livree=None):
    """Peinture, masque, feux : tableaux finaux (ligne 0 = bas de l'image, comme Blender). livree : une livrée en plus
    (sa passe de couleur « albedo_<livrée> »), sinon LIVREE.
    0.4.0 : sur la remorque, la tôle larmée est un peu assombrie (convoi_moitie_b.assombrir_tole) : une fois la moitié B
    moins blanche, c'était la partie la plus claire du convoi."""
    V = VEH[key]
    if livree:
        peinture(key, livree)
        c = LV.paint(dict(passes, albedo=passes["albedo_" + livree]), livree)
        peinture(key)
    elif LIVREE:
        c = LV.paint(passes, LIVREE)
        if info is not None:
            info["livree"] = {"livree": LIVREE, "nom": LV.LIVREES[LIVREE]}
            if LIVREE == "otan":
                info["livree"]["couverture"] = LV.couverture(passes)
    elif variante(key):
        import convoi_tracteur_variantes as VA
        c = VA.paint_fini(passes, seed=V["seed"], peinture=VA.PEINT)
    else:
        c = C.paint(passes, seed=V["seed"], carc_ids=CARC[key])
    if key == "remorque" and not LIVREE:
        tole = np.round(passes["edge"][..., 1] * 32).astype(int) == C.CATS["tole"][0]
        sel = C.down2(tole[..., None].astype(np.float32))[..., 0] > 0.5
        before = MB.stats(C.down2(c), sel)
        c = MB.assombrir_tole(c, tole)
        if info is not None:
            info["tole_luminance"] = {"avant": before, "apres": MB.stats(C.down2(c), sel)}
    c = C.down2(c)
    c = C.grain(c, seed=V["seed"] * 101, amp=1.5 if LIVREE else 5.0)
    m = C.snap_mask(passes["mask"][::2, ::2])          # le masque : sans mélange (valeurs exactes)
    lights = C.lights_from_mask(m)
    return c, m, lights


def wheel_islands(low, T, pad=3):
    """14/12/2026 : masque (T x T, ligne 0 = bas) des îles d'uv de la roue et de l'essieu, élargies de pad px (la marge
    cuite autour) : les modèles de roue lisent toujours la texture 0 (le jeu ne change de skin que la caisse) ; ces
    pixels sont recopiés de la livrée 0 dans les autres."""
    tris = []
    for part in ("wheel", "axle"):
        me = low[part].data
        uv = me.uv_layers.active.data
        for p in me.polygons:
            L = [tuple(uv[i].uv) for i in p.loop_indices]
            tris += [(L[0], L[k], L[k + 1]) for k in range(1, len(L) - 1)]
    return C.dilate(C.raster_uv(tris, T, T), pad)


def export_essieu_anime(key, src, path):
    """14/12/2026 : FBX de l'essieu animé (ANIMES) : une copie du maillage de l'essieu src (déjà triangulé et exporté,
    mêmes uv), toute pondérée sur un os au centre (0, 0, 0), une action d'un tour ; puis contrôle du fichier écrit
    (controle_essieu_anime : arrête la cuisson s'il manque quelque chose).
    L'os est debout (vers +Z Blender, roulis 0). Dans le fichier, le nœud racine du squelette porte le changement
    d'axes (-90° autour de x) et l'os sa pose de repos (+90° autour de x) : au repos, l'os est dans le repère du
    fichier, sans rotation ; l'action n'a qu'une courbe qui bouge, la rotation autour de x (de 90 à -270°, un tour
    vers l'avant). Tout tourne autour de x : même un lecteur qui oublierait le nœud racine verrait l'essieu tourner
    sur son axe (au pire décalé d'un quart de tour, sans effet visible). La pile d'animation du FBX prend le
    nom de la scène (exportateur de Blender : une seule pile, globale, sans NLA) : la scène est renommée comme
    l'action le temps de l'export, sans « Armature| » devant (les FBX animés du jeu qui marchent ont des piles au
    nom nu : DoorFrontLeft_closing)."""
    name, bone, act = ANIMES[key]
    sc = bpy.context.scene
    me = src.data.copy(); me.name = name
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    ad = bpy.data.armatures.new("VehicleSkeleton")
    arm = bpy.data.objects.new("VehicleSkeleton", ad)
    sc.collection.objects.link(arm)
    C.select_only([arm])
    bpy.ops.object.mode_set(mode="EDIT")
    eb = ad.edit_bones.new(bone)
    eb.head, eb.tail, eb.roll = (0.0, 0.0, 0.0), (0.0, 0.0, 0.25), 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm
    pref = bpy.context.preferences.edit
    interp = pref.keyframe_new_interpolation_type
    pref.keyframe_new_interpolation_type = "LINEAR"
    arm.animation_data_create()
    arm.animation_data.action = bpy.data.actions.new(act)
    pb = arm.pose.bones[bone]
    pb.rotation_mode = "XYZ"
    for f in range(IMAGES + 1):
        pb.rotation_euler = (-2.0 * math.pi * f / IMAGES, 0.0, 0.0)
        pb.keyframe_insert("rotation_euler", frame=f)
    pref.keyframe_new_interpolation_type = interp
    keep = (sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base)
    sc.name, sc.frame_start, sc.frame_end = act, 0, IMAGES
    sc.render.fps, sc.render.fps_base = IPS, 1.0
    sc.frame_set(0)
    C.select_only([ob, arm], active=ob)
    bpy.ops.export_scene.fbx(filepath=path, **C.EXPORT_ANIM)
    sc.name, sc.frame_start, sc.frame_end, sc.render.fps, sc.render.fps_base = keep
    sc.frame_set(1)
    for o in (ob, arm):
        bpy.data.objects.remove(o)
    out = controle_essieu_anime(path, os.path.join(os.path.dirname(path), VEH[key]["name"] + "Axle.fbx"), bone, act)
    print("  %s : %s.fbx : os %s, action %s, %d images, %d triangles"
          % (key, name, out["os"], out["piles"], out["images"], out["triangles"]))
    if out["ecarts"]:
        sys.exit("convoi.py : %s.fbx ne va pas : %s" % (name, "; ".join(out["ecarts"])))
    return out


def _fbx_lire(path):
    """Éléments utiles d'un FBX binaire (lecteur de Blender) : réglages globaux, objets par type, géométries."""
    from io_scene_fbx import parse_fbx
    root, version = parse_fbx.parse(path)
    out = {"version": version, "glob": {}, "objets": {}, "geo": [], "courbes": [], "modeles": {}}
    for e in root.elems:
        if e.id == b"GlobalSettings":
            for p in e.elems:
                if p.id == b"Properties70":
                    for q in p.elems:
                        out["glob"][q.props[0].decode()] = q.props[4:]
        if e.id != b"Objects":
            continue
        for o in e.elems:
            nom = o.props[1].decode("utf-8", "replace").split("\x00")[0]
            sub = o.props[2].decode() if isinstance(o.props[2], bytes) else ""
            out["objets"].setdefault((o.id.decode(), sub), []).append(nom)
            sous = {x.id: x for x in o.elems}
            if o.id == b"Geometry":
                uvs = sum(1 for x in o.elems if x.id == b"LayerElementUV")
                out["geo"].append((np.array(sous[b"Vertices"].props[0]).reshape(-1, 3),
                                   len(sous[b"PolygonVertexIndex"].props[0]) // 3, uvs))
            elif o.id == b"AnimationCurve":
                out["courbes"].append((np.array(sous[b"KeyTime"].props[0], np.int64),
                                       np.array(sous[b"KeyValueFloat"].props[0], np.float64)))
            elif o.id == b"Model":
                props = {}
                for x in o.elems:
                    if x.id == b"Properties70":
                        for q in x.elems:
                            props[q.props[0].decode()] = q.props[4:]
                out["modeles"][nom] = props
    return out


def controle_essieu_anime(path, path_essieu, bone, act):
    """Contrôle du FBX animé, relu tel qu'écrit : une pile nommée act, un os bone (et rien d'autre comme os), une peau
    et une pose de liaison, IMAGES images à IPS i/s ; une seule courbe qui bouge, linéaire (pas constant), -360° en
    tout (l'angle baisse : autour de +x du fichier, le haut du pneu part vers -z du fichier, l'avant du véhicule),
    partant de la pose de repos de l'os ; racine et os sans translation et ne tournant qu'autour de x, la racine et
    l'os se compensant au repos ; le maillage aux mêmes coordonnées que celui de l'essieu statique (mêmes sommets,
    mêmes triangles, deux couches d'uv). Rend {ecarts: [...], ...}."""
    F, E = _fbx_lire(path), _fbx_lire(path_essieu)
    ob = F["objets"]
    ecarts = []
    piles = [n.split("\x00")[0] for n in ob.get(("AnimationStack", ""), [])]
    os_ = ob.get(("Model", "LimbNode"), [])
    if piles != [act]:
        ecarts.append("piles d'animation %s (attendu [%s])" % (piles, act))
    if os_ != [bone]:
        ecarts.append("os %s (attendu [%s])" % (os_, bone))
    if len(ob.get(("Deformer", "Skin"), [])) != 1 or len(ob.get(("Deformer", "Cluster"), [])) != 1:
        ecarts.append("peau : %s" % {k: v for k, v in ob.items() if k[0] == "Deformer"})
    if not ob.get(("Pose", "BindPose")):
        ecarts.append("pas de pose de liaison")
    fin = F["glob"].get("TimeSpanStop", [0])[0]
    images = round(fin / FBX_SECONDE * IPS)
    if images != IMAGES or abs(fin - IMAGES * FBX_SECONDE / IPS) > FBX_SECONDE / IPS / 100:
        ecarts.append("durée %s (attendu %d images)" % (fin, IMAGES))
    lcl = F["modeles"].get(bone, {})
    rac = F["modeles"].get(next(iter(ob.get(("Model", "Null"), [""]))), {})
    rx = 0.0
    for nom, m in (("os", lcl), ("racine", rac)):
        t_, r_ = m.get("Lcl Translation", [0, 0, 0]), m.get("Lcl Rotation", [0, 0, 0])
        if max(abs(x) for x in t_) > 1e-4 or max(abs(x) for x in r_[1:]) > 1e-4 or "PreRotation" in m:
            ecarts.append("%s au repos : translation %s, rotation %s" % (nom, t_, r_))
        rx += r_[0]
    if abs((rx + 180.0) % 360.0 - 180.0) > 1e-3:
        ecarts.append("racine et os au repos : %.3f° autour de x au lieu de 0" % rx)
    bouge = [(t, v) for t, v in F["courbes"] if np.ptp(v) > 1e-3]
    if len(bouge) != 1:
        ecarts.append("%d courbes qui bougent (attendu 1 : rotation x)" % len(bouge))
    else:
        t, v = bouge[0]
        pas = np.diff(v)
        r0 = lcl.get("Lcl Rotation", [0.0])[0]
        if len(v) != IMAGES + 1 or abs(v[0] - r0) > 1e-3 or abs(v[-1] - v[0] + 360.0) > 1e-3 or np.ptp(pas) > 1e-3:
            ecarts.append("courbe de rotation : %d clés, de %.3f à %.3f (repos %.3f)" % (len(v), v[0], v[-1], r0))
    (va, ta, ua), (vb, tb, ub) = F["geo"][0], E["geo"][0]
    if ta != tb or len(va) != len(vb) or ua != 2:
        ecarts.append("maillage : %d triangles, %d couches d'uv (essieu : %d)" % (ta, ua, tb))
    else:
        d = np.abs(np.sort(va, axis=0) - np.sort(vb, axis=0)).max()
        if d > 1e-4:
            ecarts.append("sommets décalés de %.4f par rapport à l'essieu statique" % d)
    return {"fichier": os.path.basename(path), "os": bone, "piles": piles, "images": images, "ips": IPS,
            "courbes_qui_bougent": len(bouge), "rotation": [round(float(bouge[0][1][0]), 3),
                                                            round(float(bouge[0][1][-1]), 3)] if bouge else None,
            "cles": len(bouge[0][1]) if bouge else 0, "triangles": ta, "couches_uv": ua,
            "version_fbx": F["version"], "ecarts": ecarts}


def assemble_square(c, m, lights, hbp=None, info=None):
    """Remorque 0.6.0 : atlas carré (TEX x TEX), la caisse rangée autour du coin CARRE ; dans ce coin, le carré de la
    moitié B de soucoupe.png à sa taille (512 px pour une soucoupe de 1 024 : ni agrandi ni réduit), sali comme en
    0.4.0 (convoi_moitie_b.salir_moitie_b). Avant (atlas 2 048 x 1 024 de la 0.6 en cours, TEX = 1 024), la soucoupe
    entière était collée à droite au lieu de son carré B : la moitié B prenait des morceaux de toute la soucoupe."""
    sauc = bpy.data.images.load(RE.SAUCER_PNG)
    sa = C.img_to_np(sauc)[..., :3] * 255.0
    bpy.data.images.remove(sauc)
    h, w = sa.shape[:2]
    T = c.shape[0]
    q = sa[h // 2:, w // 2:]                           # ligne 0 = bas : le carré du haut à droite
    if q.shape[:2] != (T // 2, T // 2):
        raise SystemExit("soucoupe.png %s : son carré B ne fait pas %d px" % ((h, w), T // 2))
    if hbp is not None:
        P = {k: v[T // 2:, T // 2:] for k, v in hbp.items()}
        sel = P["cov"] > 0.5
        before = MB.stats(q, sel)
        q = MB.salir_moitie_b(q, P)
        if info is not None:
            info["moitie_B_luminance"] = {"avant": before, "apres": MB.stats(q, sel)}
    full, fm, fl = c.copy(), m.copy(), lights.copy()
    full[T // 2:, T // 2:] = q
    fm[T // 2:, T // 2:] = np.asarray(C.MASK_BG, np.float32)
    fl[T // 2:, T // 2:] = 0.0
    return full, fm, fl


def assemble_trailer(c, m, lights, hbp=None, info=None):
    """Remorque : 1 024 x 512, la remorque à gauche ; à droite, le carré de la moitié B de la texture de la soucoupe
    (0.2.0 : soucoupe.png fait 1 024 x 1 024 et la moitié B y occupe le carré du haut à droite).
    0.4.0 : ce carré est sali sur la remorque seulement (convoi_moitie_b.salir_moitie_b, version A choisie par le joueur
    le 03/12/2026) à partir des passes cuites sur la moitié B (hbp) : sinon il paraissait blanc en jeu. soucoupe.png et
    Saucer.png (cratère, camion statique) ne changent pas. Masque et feux : inchangés (mêmes uv)."""
    sauc = bpy.data.images.load(RE.SAUCER_PNG)
    sa = C.img_to_np(sauc)[..., :3] * 255.0
    bpy.data.images.remove(sauc)
    h, w = sa.shape[:2]
    if (h, w) != c.shape[:2]:
        sa = sa[h // 2:, w // 2:]                      # ligne 0 = bas : le carré du haut à droite
    if hbp is not None:
        P = {k: v[:, v.shape[1] // 2:] for k, v in hbp.items()}      # moitié droite de l'atlas = le carré de B
        sel = P["cov"] > 0.5
        before = MB.stats(sa, sel)
        sa = MB.salir_moitie_b(sa, P)
        if info is not None:
            info["moitie_B_luminance"] = {"avant": before, "apres": MB.stats(sa, sel)}
    full = np.concatenate([c, sa], axis=1)
    fm = np.concatenate([m, np.zeros_like(m)], axis=1)
    fl = np.concatenate([lights, np.zeros_like(lights)], axis=1)
    return full, fm, fl


def viewer_material(name, png):
    """Matière pour voir le modèle dans Blender (et les rendus) : la texture peinte, sans reflet."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfDiffuse")
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(png, check_existing=True)
    tex.image = img; tex.interpolation = "Linear"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Color"])
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    return m


# ------------------------------------------------------------------ un véhicule
def make_vehicle(key, opts, info):
    V = VEH[key]
    reset()
    peinture(key)
    t0 = time.time()
    jeu = coll("jeu"); det = coll("detail")
    hb = RE.half_b() if key == "remorque" else None
    low = build(key, False, jeu, hb)
    high = build(key, True, det, hb)
    hbo = halfb_object(hb, jeu, carre(key)) if hb else None
    lows = [low["body"], low["wheel"], low["axle"]]
    tris = {p: tri_count(low[p]) for p in ("body", "wheel", "axle")}
    if hbo:
        tris["moitie_B"] = tri_count(hbo)
    total_wheels = sum(tris["wheel" if m == "wheel" else "axle"] for m, _ in wheel_places(key, anime=True))
    body_total = tris["body"] + tris.get("moitie_B", 0)
    I = {"triangles": dict(tris, total=body_total + total_wheels),
         "triangles_detail": {p: tri_count(high[p]) for p in ("body", "wheel", "axle")}}
    if key == "remorque" and RE.M1000:         # 14/12/2026 : la part du chargement dans la caisse
        import m1000
        import convoi_chargement as CH
        I["triangles"]["dont_chargement"] = CH.tris(m1000.CHARGEMENT, col=m1000.col_T())
        I["chargement"] = {"chargement": m1000.CHARGEMENT,
                           "nom": CH.ARRANGEMENTS.get(m1000.CHARGEMENT, "rien")}
    # boîte (caisse + moitié B) dans le repère du script, contre la fiche
    I["boite"] = bbox_script([low["body"]] + ([hbo] if hbo else []))
    if hbo and carre(key):
        I["densite_moitie_B_px_par_case"] = round(texel_density([hbo], TEX), 1)
    print("  %s : triangles %s ; boîte %s" % (key, I["triangles"], I["boite"]))
    if key == "tracteur" and TR.STYLE.startswith("M1070"):
        # 0.6.0 : le col de la M1000 en virage ne doit rien traverser du M1070 ; 14/12/2026 : balayage du mécanicien
        # (lacet -80° à +80°, tangage 0 et ±3°, chargement du col compris ; m1000.neck_clearance) : 0 point
        import m1000
        r = m1000.neck_clearance()
        I["col_de_cygne"] = dict(r, lacet_max=80, tangages=[0, 3, -3], chargement=m1000.CHARGEMENT)
        print("  %s : col de la M1000 de -80° à +80° (tangage 0, ±3°) : %d points dedans (enfoncement %.3f) ; "
              "rien sous y 1,42 à moins de %.2f m du pivot" % (key, r["points"], r["enfoncement"],
                                                               r["rayon_min_sous_1_42"]))
    elif key == "tracteur":
        # 0.5 : passage du col de cygne de la remorque en virage (lacet -90° à +90°) : rien au-dessus de y 1,00 dedans
        import convoi_tracteur_variantes as VA
        g = C.Geo(False); TR.build_body(g)
        n_in, n_all, depth, bad = VA.neck_check(g)
        I["col_de_cygne"] = {"points_dans_le_passage": n_in, "points_testes": n_all, "enfoncement_max": depth,
                             "matieres": bad}
        print("  %s : col de cygne en virage : %d points sur %d dans son passage (enfoncement %.3f) %s"
              % (key, n_in, n_all, depth, bad))
    if key == "remorque" and RE.PEINT != "actuel":
        I["peinture"] = {"peinture": RE.PEINT, "nom": RE.PEINTURES[RE.PEINT]}
    info[key] = I
    if "--apercu" in opts:
        return low, high, hbo
    # uv (0.4.0 : sur la remorque, les îles des béquilles sont agrandies et rangées dans un bloc à fond sombre)
    if variante(key):
        import convoi_tracteur_variantes as VA
        blk = C.unwrap(lows, weights=dict(VA.UV_WEIGHTS, _dessous=DESSOUS) if LIVREE else VA.UV_WEIGHTS)
        I["style"] = {"style": TR.STYLE, "peinture": VA.PEINT, "nom": VA.STYLES[TR.STYLE]["nom"]}
    elif carre(key):
        import convoi_chargement as CH
        # 14/12/2026 : pneus et jantes (jumelées : les jantes du dedans ne se voient pas) un peu moins de texels
        w = dict({m: UV_CHARGEMENT for m in CH.MATIERES}, pneu=0.9, jante=0.8, _dessous=DESSOUS)
        blk = C.unwrap(lows, weights=w, reserve=CARRE)
        I["atlas"] = {"taille": [TEX, TEX], "carre_moitie_B": list(CARRE)}
    else:
        blk = C.unwrap(lows, block=BLOCK if key == "remorque" else None)
    I["densite_px_par_case"] = round(texel_density(lows, BAKE // 2), 1)
    # 14/12/2026 : la caisse peinte seule (camouflage et tôle), ce que la caméra du jeu montre le plus
    I["densite_peinte_px_par_case"] = round(texel_density_mats(lows, BAKE // 2, cats=("camo", "tole")), 1)
    if key == "remorque" and RE.M1000:
        # le chargement à part ; « sans chargement » : la remorque elle-même (à comparer à la 0.6 d'avant, 51,3)
        I["densite_chargement_px_par_case"] = round(texel_density_mats(low["body"], BAKE // 2), 1)
        I["densite_sans_chargement_px_par_case"] = round(texel_density_mats(lows, BAKE // 2, exclure=True), 1)
    sup = support_uv(low["body"]) if blk else None
    if blk:
        b = blk[low["body"].name]
        I["bloc_bequilles"] = {"iles": b["iles"], "coins_uv": [[round(v, 4) for v in c] for c in b["coins"]],
                               "ecart_px": round(b["pad_uv"] * TEX, 1),
                               "densite_px_par_case": round(texel_density_faces(low["body"], TEX), 1)}
        # contrôle : aucune autre île dans le bloc
        q = b["coins"]
        region = C.raster_uv([(q[0], q[1], q[2]), (q[0], q[2], q[3])], TEX, TEX)
        others = C.raster_uv([t for ob in lows for t in support_uv(ob, 0)], TEX, TEX)
        I["bloc_bequilles"]["autres_iles_dans_le_bloc_px"] = int((region & others).sum())
    # cuisson (--cache=<dossier> : garde les passes ; --repeindre : les relit au lieu de cuire)
    occ = [hbo] if hbo else []
    cache = next((o.split("=", 1)[1] for o in opts if o.startswith("--cache=")), None)
    cfile = os.path.join(cache, "passes_%s.npz" % key) if cache else None
    hbp, baked = None, False
    if cfile and "--repeindre" in opts and os.path.exists(cfile):
        z = np.load(cfile)
        passes = {k: z[k] for k in z.files if not k.startswith("hb_")}
        hbp = {k[3:]: z[k] for k in z.files if k.startswith("hb_")} or None
        manque = [lv for lv in EN_PLUS if "albedo_" + lv not in passes]
        if manque:
            sys.exit("convoi.py : %s n'a pas la couleur des livrées %s : cuire sans --repeindre" % (cfile, manque))
    else:
        passes = bake_vehicle(key, low, high, occ, opts, EN_PLUS)
        baked = True
    if hbo and hbp is None:
        # 0.4.0 : passes de la moitié B (normale, hauteur, position, occlusion avec la caisse), pour la salir
        if carre(key):
            hbp = MB.bake_passes(hbo, [low["body"]], TEX, TEX, 32 if "--vite" in opts else 96)
        else:
            hbp = MB.bake_passes(hbo, [low["body"]], 2 * TEX, TEX, 32 if "--vite" in opts else 96)
        baked = True
    if cfile and baked:
        os.makedirs(cache, exist_ok=True)
        np.savez_compressed(cfile, **passes, **{"hb_" + k: v for k, v in (hbp or {}).items()})
    c, m, lights = finish_textures(key, passes, I)
    # 14/12/2026 : les livrées en plus (skins 1, 2) : peintes des mêmes passes, roues et essieux de la livrée 0
    autres = {}
    if EN_PLUS:
        roues = wheel_islands(low, c.shape[0])
        I["iles_roues_px"] = int(roues.sum())
        for lv in EN_PLUS:
            cl, _, _ = finish_textures(key, passes, None, lv)
            cl[roues] = c[roues]
            autres[lv] = cl
        I["livrees"] = {lv: {"nom": LV.LIVREES[lv], "texture": nom_texture(V["name"], lv) + ".png"}
                        for lv in (LIVREE,) + tuple(EN_PLUS)}
    if blk:
        c, nf, nr = C.dark_block(c, blk[low["body"].name]["coins"], sup)
        I["bloc_bequilles"]["fond_sombre_px"] = [nf, nr]
    if carre(key):
        for lv in autres:
            autres[lv] = assemble_square(autres[lv], m, lights, hbp)[0]
        c, m, lights = assemble_square(c, m, lights, hbp, I)
    elif key == "remorque":
        c, m, lights = assemble_trailer(c, m, lights, hbp, I)
        for ob in lows:           # uv de la remorque : moitié gauche
            for d in ob.data.uv_layers.active.data:
                d.uv = (d.uv[0] * 0.5, d.uv[1])
    os.makedirs(TEXTURES, exist_ok=True); os.makedirs(MODELS, exist_ok=True)
    base = V["name"]
    C.save_png(c, os.path.join(TEXTURES, base + ".png"))
    for lv, cl in autres.items():
        C.save_png(cl, os.path.join(TEXTURES, nom_texture(base, lv) + ".png"))
    C.save_png(m, os.path.join(TEXTURES, base + "_mask.png"))
    C.save_png(lights, os.path.join(TEXTURES, base + "_lights.png"), alpha=True)
    I["feux_px"] = int((lights[..., 3] > 0).sum())
    I["zones_px"] = {k: int(np.all(m == np.array(v, np.float32), axis=-1).sum()) for k, v in C.ZONES.items()}
    # export : la caisse (avec la moitié B pour la remorque), la roue, l'essieu
    body = low["body"]
    if hbo:
        C.select_only([body, hbo], active=body)
        bpy.ops.object.join()
        body = bpy.context.view_layer.objects.active
    exp = {}
    for ob, suffix in ((body, ""), (low["wheel"], "Wheel"), (low["axle"], "Axle")):
        path = os.path.join(MODELS, base + suffix + ".fbx")
        # roue et essieu (shader vehiclewheel) : deux couches d'uv identiques (convoi_commun.export_fbx)
        exp[base + suffix] = C.export_fbx(ob, path, base, uv_sets=2 if suffix else 1)
    name = ANIMES[key][0]
    if essieu_anime(key):
        # 14/12/2026 : l'essieu animé, depuis l'essieu qui vient d'être exporté (triangulé, ses deux couches d'uv)
        I["essieu_anime"] = export_essieu_anime(key, low["axle"], os.path.join(MODELS, name + ".fbx"))
        exp[name] = I["essieu_anime"]["triangles"]
    elif key in ANIMES and os.path.exists(os.path.join(MODELS, name + ".fbx")):
        os.remove(os.path.join(MODELS, name + ".fbx"))      # plan B : l'essieu est dans la caisse, pas de pièce
    I["triangles_exportes"] = exp
    # .blend : modèles du jeu avec leur texture, modèles détaillés
    vm = viewer_material(base, os.path.join(TEXTURES, base + ".png"))
    for ob in (body, low["wheel"], low["axle"]):
        ob.data.materials.clear(); ob.data.materials.append(vm)
    C.set_pass([high["body"], high["wheel"], high["axle"], high["decals"]], "albedo")
    # aperçu : une copie liée de la roue ou de l'essieu à chaque roue physique (le jeu fait pareil)
    ap = coll("apercu_roues")
    for i, (model, pos) in enumerate(wheel_places(key, anime=True)):
        src = low[model]
        o = bpy.data.objects.new("%s_roue_%d" % (key, i), src.data)
        o.location = pos
        ap.objects.link(o)
    bpy.context.scene.render.engine = "CYCLES"
    for img in [i for i in bpy.data.images if i.name.startswith("passe_")]:
        bpy.data.images.remove(img)                   # images de cuisson : pas dans le .blend
    for m in [m for m in bpy.data.materials if m.name == "cuisson"]:
        bpy.data.materials.remove(m)
    # chemins relatifs (par défaut à l'enregistrement) : le .blend s'ouvre depuis n'importe quelle copie du dépôt ;
    # pas de copie de sauvegarde .blend1
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLENDS, "convoi_%s.blend" % key), compress=True, relative_remap=True)
    I["duree_s"] = round(time.time() - t0)
    print("  %s : fini en %d s" % (key, I["duree_s"]))
    return low, high, hbo


def main():
    global MODELS, TEXTURES, INFOS, BLENDS
    cmds, opts = args()
    cmds = cmds or ["tout"]
    # 0.6.0 : par défaut le convoi du jeu, M1070 « En mission » et M1000 « En mission » (choix du 13/12/2026) ;
    # --style=actuel|A|B|C (M-994) et --m1000=non (M-377) refont l'ancien convoi, avec ses cotes (CM.use_m994)
    style = opt(opts, "--style", "M1070B")
    global _HET
    _HET = (style == "HET")
    import convoi_remorque as _R
    _R.HET = _HET        # la remorque suit le même style
    m10 = opt(opts, "--m1000", "B")   # 13/12/2026 : --m1000=A|B|C [--travers] : la M1000 refaite d'après photos
    if m10 == "non":
        m10 = None
    if style == "HET":
        pass                            # brouillon du 13/12/2026 (het_*.py), remplacé par m1070.py et m1000.py
    elif not (style.startswith("M1070") and m10):
        # 14/12/2026 : la cage aux chapeaux de la M-377 n'existe plus (leurs matières non plus) : l'ancien convoi
        # (M-994 + M-377) se refait depuis le commit 28b8ea7 de la branche v0.6/m1070
        sys.exit("convoi.py : le convoi est le M1070 avec la M1000 ; l'ancien convoi (M-994 + M-377) se refait "
                 "depuis le commit 28b8ea7")
    if "--essieux-fixes" in opts:
        # 14/12/2026, plan B : si le jeu ne joue pas l'animation, l'essieu du milieu du tracteur et la dernière ligne
        # de la remorque reviennent, fixes, dans la caisse (ni FBX animé ni pièce)
        import m1070
        import m1000
        m1070.ANIME = m1000.ANIME = False
    if m10:
        import m1000
        ch = opt(opts, "--chargement", "A")
        m1000.configure(m10, "--travers" in opts, None if ch == "non" else ch)
        _R.M1000 = m10   # 0.5.0 : version B « Peinture d'époque », choisie par le joueur le 03/12/2026
    seule = cmds == ["remorque"]        # --peinture : celle de la remorque quand on ne fait qu'elle
    PEINT["tracteur"] = None if seule else opt(opts, "--peinture")
    # 0.5.0 : « Tout en OTAN », choisie par le joueur le 04/12/2026 ; « actuel » refait la remorque de la 0.4.0
    PEINT["remorque"] = opt(opts, "--peinture-remorque") or (opt(opts, "--peinture") if seule else None) or "otan"
    TR.set_style(style, PEINT["tracteur"])
    RE.configure(PEINT["remorque"])     # vérifie le nom ; réglée pour de bon dans make_vehicle
    global LIVREE, EN_PLUS
    LIVREE = opt(opts, "--livree")
    if opt(opts, "--livrees"):
        if LIVREE:
            sys.exit("convoi.py : --livree ou --livrees, pas les deux")
        lvs = opt(opts, "--livrees").split(",")
        for lv in lvs:
            if lv not in LV.LIVREES:
                sys.exit("convoi.py : livrée inconnue %s (livrées : %s)" % (lv, ", ".join(LV.LIVREES)))
        if len(set(lvs)) != len(lvs):
            sys.exit("convoi.py : livrée en double dans --livrees")
        LIVREE, EN_PLUS = lvs[0], tuple(lvs[1:])
    if LIVREE and LIVREE not in LV.LIVREES:
        sys.exit("convoi.py : livrée inconnue %s (livrées : %s)" % (LIVREE, ", ".join(LV.LIVREES)))
    if LIVREE and not (style.startswith("M1070") and m10):
        sys.exit("convoi.py : --livree va avec le convoi 0.6.0 (M1070 + M1000)")
    sortie = opt(opts, "--sortie")
    if sortie:
        sortie = os.path.abspath(sortie)
        MODELS = TEXTURES = BLENDS = sortie
        INFOS = os.path.join(sortie, "infos.json")
        os.makedirs(sortie, exist_ok=True)
    elif style != "actuel" and "--apercu" not in opts:
        print("  style %s sans --sortie : les fichiers du tracteur du mod sont remplacés" % style)
    if not sortie and PEINT["remorque"] != "actuel" and "--apercu" not in opts:
        print("  peinture %s de la remorque sans --sortie : les fichiers de la remorque du mod sont remplacés"
              % PEINT["remorque"])
    info = json.load(open(INFOS)) if os.path.exists(INFOS) else {}
    todo = ["tracteur", "remorque"] if "tout" in cmds else [c for c in cmds if c in VEH]
    for key in todo:
        make_vehicle(key, opts, info)
    if "--apercu" not in opts:
        json.dump(info, open(INFOS, "w"), indent=1, ensure_ascii=False)
    if sortie:
        return
    if "tout" in cmds or "rendus" in cmds:
        import rendus
        rendus.main(opts)
    ok = CM.controle()
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
