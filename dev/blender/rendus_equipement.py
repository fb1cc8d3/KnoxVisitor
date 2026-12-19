"""Rendus des versions de l'équipement du convoi (19/12/2026, convoi_equipement.py), pour la page de choix : chaque
version rendue comme les rendus du README (rendus.py : caméra du jeu, même lumière), depuis les FBX et la texture
d'une construction, la texture réduite à 512 px comme le jeu la charge. Rien n'est écrit dans le mod ni le dépôt.

    blender -b --factory-startup -P dev/blender/rendus_equipement.py -- --sortie=<dossier> \\
        actuel=mod  A=<construction du tracteur>,<construction de la remorque>  B=...  C=...

(construction : le dossier --sortie de convoi.py tracteur|remorque --equipement=X ; « mod » : les fichiers du mod).
Écrit, pour chaque nom et chaque vue de VUES : <nom>_<vue>.png."""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import rendus as R  # noqa: E402

ZOOM1 = 128 / (2 * math.cos(math.radians(45)))       # px par mètre au zoom 1 du jeu (rendus.py, rendu_tracteur.png)
# vue : (véhicule, cap, zoom du jeu, tranche en long (m, repère du script : z vers l'avant) ou None : tout) ; le cap
# 270 est celui des rendus du README (flanc gauche et avant), 90 l'autre trois-quarts (flanc droit et arrière)
VUES = {
    "tracteur": ("tracteur", 270, 1.0, None),
    "tracteur_dos": ("tracteur", 90, 1.0, None),
    "tracteur_avant": ("tracteur", 270, 2.5, (0.3, 4.5)),
    "tracteur_cabine_dos": ("tracteur", 90, 2.5, (-1.2, 3.0)),
    "remorque": ("remorque", 270, 1.0, None),
    "remorque_dos": ("remorque", 90, 1.0, None),
    "remorque_col": ("remorque", 270, 2.5, (2.4, 7.7)),
    "remorque_arriere": ("remorque", 90, 2.5, (-8.3, -4.6)),
}


def axe_avant(root, key):
    """Repère local du véhicule : (indice de l'axe en long, signe vers l'avant), lus sur la roue avant gauche."""
    inv = root.matrix_world.inverted()
    fl = next(o for o in root.children_recursive if o.name.startswith("%s_FrontLeft" % key))
    q = inv @ fl.matrix_world.translation
    i = 1 if abs(q[1]) > abs(q[0]) else 0
    return i, (1 if q[i] > 0 else -1)


def cadre(root, key, rng, ppu, margin=24):
    """Caméra sur les sommets de la caisse et des roues dont la place en long tombe dans rng."""
    inv = root.matrix_world.inverted()
    i, sg = axe_avant(root, key)
    right, up = R.view_axes()
    xs, ys = [], []
    for o in root.children_recursive:
        if o.type != "MESH" or o.hide_render:
            continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            if rng[0] <= sg * (inv @ p)[i] <= rng[1]:
                xs.append(p.dot(right)); ys.append(p.dot(up))
    W = int((max(xs) - min(xs)) * ppu) + 2 * margin
    H = int((max(ys) - min(ys)) * ppu) + 2 * margin
    R.camera(right * ((min(xs) + max(xs)) / 2) + up * ((min(ys) + max(ys)) / 2), ppu, W, H)


def dossiers(arg):
    if arg == "mod":
        return (R.MODELS, R.TEXTURES), (R.MODELS, R.TEXTURES)
    t, r = arg.split(",")
    return (t, t), (r, r)


def un(nom, arg, out, S, vues):
    dirs = dict(zip(("tracteur", "remorque"), dossiers(arg)))
    for vue in vues:
        key, cap, zoom, rng = VUES[vue]
        R.MODELS, R.TEXTURES = dirs[key]
        R.scene(); R.ground()
        v = R.vehicle(key, (0, 0, 0), cap)
        if rng:
            R.bpy.context.view_layer.update()
            cadre(v, key, rng, ZOOM1 * zoom)
        else:
            R.frame([v], ZOOM1 * zoom, margin=24)
        R.render(os.path.join(out, "%s_%s.png" % (nom, vue)), S)


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = next((x.split("=", 1)[1] for x in a if x.startswith("--sortie=")), None)
    if not out:
        sys.exit("rendus_equipement.py : --sortie=<dossier> nom=<dossiers> ...")
    vues = next((x.split("=", 1)[1].split(",") for x in a if x.startswith("--vues=")), list(VUES))
    os.makedirs(out, exist_ok=True)
    S = 24 if "--vite" in a else 64
    R.TEX_MAX = 512
    for x in a:
        if not x.startswith("--") and "=" in x:
            nom, arg = x.split("=", 1)
            un(nom, arg, out, S, vues)
            print("INFO rendus de l'équipement :", nom)


main()
