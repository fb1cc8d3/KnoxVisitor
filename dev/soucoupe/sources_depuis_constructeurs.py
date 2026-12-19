#!/usr/bin/env python3
"""Refait le camion statique du poste V1 et sa moitié B (dev/soucoupe/sources/camion_v1.x, camion_v1.png,
demi_b_v1.x) avec make_camion.py, et le manifeste sources.json :

    python3 -I -B dev/soucoupe/sources_depuis_constructeurs.py      (ou : refaire.py --camion)

0.2.0 : la soucoupe (soucoupe_A.x, soucoupe_B.x, soucoupe_D.x, moitie_b.x, soucoupe.png) vient de Blender
(blender -b --factory-startup -P dev/blender/soucoupe.py -- tout) ; ce script ne la touche plus. La moitié B posée
sur le plateau du camion (demi_b_v1.x) est relue dans moitie_b.x par demi_b.py : la même partout ; les sangles du
camion (camion_v1.x) sont recalculées par-dessus elle. La place du milieu du pare-chocs avant est notée dans
sources.json, avec le calage de la grille des cases de la soucoupe (celui de la 0.1.x, validé en jeu).
"""
import importlib.util, json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "sources")
sys.path.insert(0, HERE)

# calage de la grille des cases de la soucoupe (decoupe_soucoupe.py) : celui de la 0.1.x, pour que les cases du monde
# ne bougent pas quand la soucoupe est refaite (est, sud : décalage de la grille ; centre : case du centre de la scène)
# 0.7.0 : « origines » = case centre de chaque groupe depuis le centre de la scène, celles de la 0.2.0 à la 0.6.9. Le
# nom d'un morceau (Saucer<groupe>_<case depuis la case centre>) est sauvé avec l'objet posé dans le monde : si la
# case centre bouge (en 0.7.0, les piquets de la version C élargissaient A d'une case), les sites des parties en
# cours prendraient le morceau d'une autre case, ou la tuile 2D quand le nom n'existe plus.
CALAGE = {"est": 0.2, "sud": 0.1, "centre": [0, 0], "origines": {"A": [-2, 2], "B": [1, -3], "D": [-3, -2]}}


def load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def main():
    os.makedirs(SRC, exist_ok=True)
    groups = {g: "soucoupe_%s.x" % g for g in ("A", "B", "D")}
    for fn in list(groups.values()) + ["soucoupe.png", "moitie_b.x"]:
        if not os.path.exists(os.path.join(SRC, fn)):
            sys.exit("source absente : %s (lancer d'abord dev/blender/soucoupe.py)" % fn)
    MC = load("make_camion")
    _, _, size, (cx, cz) = MC.write_files(1, SRC)
    manifest = {
        "soucoupe": {"texture": "soucoupe.png", "groupes": groups, "moitie_b": "moitie_b.x", "calage": CALAGE},
        "props": {
            "truckV1": {
                "titre": "camion remorque du poste V1 et moitie B de la soucoupe",
                "parts": [
                    {"prefixe": "TruckV1", "x": "camion_v1.x", "texture": "camion_v1.png", "texture_mod": "TruckV1"},
                    # 0.7.0 : une texture par morceau (KnoxVisitor/Saucer/<morceau>, faite par soucoupe_textures.py)
                    {"prefixe": "TruckV1B", "x": "demi_b_v1.x", "texture": "soucoupe.png", "texture_mod": "Saucer",
                     "par_morceau": True},
                ],
                "avant": [round(-cx, 4), round(-cz, 4)],
                "calage": {"est": -0.1, "sud": -0.4},
            },
        },
    }
    with open(os.path.join(SRC, "sources.json"), "w", newline="\n") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("camion : camion_v1.x, demi_b_v1.x, camion_v1.png ; pare-chocs avant en X %.2f, Z %.2f" % (-cx, -cz))


if __name__ == "__main__":
    main()
