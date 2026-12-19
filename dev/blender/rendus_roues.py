"""Rendus des versions des roues (19/12/2026, convoi_roues.py), pour la page de choix : chaque version rendue de la
même façon que les rendus du README (rendus.py : caméra du jeu, même lumière), depuis les FBX et la texture d'une
construction, la texture réduite à 512 px comme le jeu la charge. Rien n'est écrit dans le mod ni dans le dépôt.

    blender -b --factory-startup -P dev/blender/rendus_roues.py -- --sortie=<dossier> \\
        actuel=mod  A=<construction du tracteur>,<construction de la remorque>  B=...  C=...

(construction : le dossier --sortie de convoi.py tracteur|remorque --roues=X ; « mod » : les fichiers du mod). Écrit,
pour chaque nom : <nom>_tracteur.png (le tracteur entier au zoom 1 du jeu), <nom>_roues_tracteur.png (les roues du
flanc gauche, zoom 2), <nom>_roue_avant.png (la roue avant gauche, zoom 4), <nom>_roues_remorque.png (zoom 2).
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import rendus as R  # noqa: E402

ZOOM1 = 128 / (2 * math.cos(math.radians(45)))       # px par mètre au zoom 1 du jeu (rendus.py, rendu_tracteur.png)


def dossiers(arg):
    if arg == "mod":
        return (R.MODELS, R.TEXTURES), (R.MODELS, R.TEXTURES)
    t, r = arg.split(",")
    return (t, t), (r, r)


def roues(root, key):
    """Les roues et essieux d'un véhicule vus du côté de la caméra (flanc gauche) : ceux de la table des roues
    (convoi_mesures.PHYS, essieu animé de ANIM), sans les roues simples du flanc droit."""
    noms = ["%s_%s" % (key, w) for w, v in R.CM.PHYS[key].items() if "Left" in w or v[2] == "Axle"]
    noms.append("%s_%s" % (key, R.CM.ANIM[key][1]))
    return [o for o in root.children_recursive if o.name.split(".")[0] in noms]


def cadre_flanc(root, objs, ppu, W, H):
    """Caméra centrée sur les points du flanc gauche (vers la caméra) des objets : x < -0,3 dans le repère du véhicule
    (gauche du script = -x de Blender) ; les essieux entiers et la caisse au-dessus ne décentrent plus le cadre."""
    inv = root.matrix_world.inverted()
    right, up = R.view_axes()
    xs, ys = [], []
    for o in objs:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            if (inv @ p).x < -0.3:
                xs.append(p.dot(right)); ys.append(p.dot(up))
    R.camera(right * ((min(xs) + max(xs)) / 2) + up * ((min(ys) + max(ys)) / 2), ppu, W, H)


def un(nom, arg, out, S):
    (tm, tt), (rm, rt) = dossiers(arg)
    # 1. le tracteur entier, zoom 1 du jeu (cadrage de rendu_tracteur.png)
    R.MODELS, R.TEXTURES = tm, tt
    R.scene(); R.ground()
    t = R.vehicle("tracteur", (0, 0, 0), 270)
    R.frame([t], ZOOM1, margin=24)
    R.render(os.path.join(out, "%s_tracteur.png" % nom), S)
    # 2. les roues du flanc gauche (vers la caméra), zoom 2 ; 3. la roue avant gauche, zoom 4
    R.bpy.context.view_layer.update()
    cadre_flanc(t, roues(t, "tracteur"), ZOOM1 * 2, 1200, 560)
    R.render(os.path.join(out, "%s_roues_tracteur.png" % nom), S)
    av = [o for o in t.children_recursive if o.name.startswith("tracteur_FrontLeft")]
    cadre_flanc(t, av, ZOOM1 * 4, 560, 560)
    R.render(os.path.join(out, "%s_roue_avant.png" % nom), S)
    # 4. les roues de la remorque, flanc gauche, zoom 2
    R.MODELS, R.TEXTURES = rm, rt
    R.scene(); R.ground()
    r = R.vehicle("remorque", (0, 0, 0), 270)
    R.bpy.context.view_layer.update()
    cadre_flanc(r, roues(r, "remorque"), ZOOM1 * 2, 1200, 560)
    R.render(os.path.join(out, "%s_roues_remorque.png" % nom), S)


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = next((x.split("=", 1)[1] for x in a if x.startswith("--sortie=")), None)
    if not out:
        sys.exit("rendus_roues.py : --sortie=<dossier> nom=<dossiers> ...")
    os.makedirs(out, exist_ok=True)
    S = 24 if "--vite" in a else 64
    R.TEX_MAX = 512
    for x in a:
        if not x.startswith("--") and "=" in x:
            nom, arg = x.split("=", 1)
            un(nom, arg, out, S)
            print("INFO rendus des roues :", nom)


main()
