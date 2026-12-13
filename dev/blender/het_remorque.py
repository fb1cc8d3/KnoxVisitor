"""M1000, la semi-remorque porte-char du M1070 (refonte du convoi, 13/12/2026, étape 3 de docs/het.md).

Prototype de **géométrie** : tablier de 3,05 m de large dont le dessus est à 0,78 m, col de cygne hydraulique qui monte
à 1,55 m (dessus de la sellette du M1070), cinq essieux en 2 + 3 sur roues de 0,50 m, rampes relevées à l'arrière et
pieds d'appui à l'avant.

Pas encore branché dans convoi.py (ni dans la remorque du jeu) : rien ne casse. Contrôle :

    blender -b --factory-startup -P dev/blender/het_remorque.py

Repère du script : mètres, +X à gauche, +Y en haut, +Z vers l'avant, origine au sol au milieu du tracteur ; le col de
cygne est donc en +z, l'arrière du tablier en -z. Cotes : docs/het.md et convoi_mesures.HET.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import convoi_commun as C
import convoi_mesures as CM
from convoi_tracteur import tire

M = CM.HET["remorque"]
R = M["r"]                    # 0,50 m
HALF = M["largeur"] / 2       # 1,525 m
DECK = M["tablier_y"][1]      # 0,78 m : dessus du tablier
NECK = CM.HET["sellette_y"]   # 1,55 m : dessus du col, posé sur la sellette
Z_NECK0, Z_NECK1 = M["col_z"]  # +1,60 à +4,20
Z_TAIL = -10.43                # 14,63 m depuis l'avant du col (+4,20) : cotes de docs/het.md


def build_wheel(g):
    """Roue de la M1000 : plus petite que celles du tracteur (0,50 m)."""
    tire(g, 0.0, 0.34, R, outer=(1, -1), n_lo=20)


def build_axle(g):
    """Bogie de cinq essieux sur une roue physique par côté : jumelés, tube, boîtiers."""
    for s in (1, -1):
        tire(g, s * 0.95, 0.34, R, outer=(s,), n_lo=20)
    g.cyl((-0.95, 0, 0), (0.95, 0, 0), 0.08, "acier2", n=6, caps=(False, False))
    for sx in (0.95, -0.95):
        g.cyl((sx, 0, 0), (sx, 0.0, 0), 0.02, "od2", n=4, caps=(False, False))


def build_body(g):
    hi = g.hi
    n8, n12 = (24 if hi else 8), (32 if hi else 12)
    # ---- longerons du tablier, de l'arrière au col
    for sx in (1, -1):
        g.box((sx * 1.05, DECK - 0.18, (Z_NECK0 + Z_TAIL) / 2), (0.09, 0.18, (Z_NECK0 - Z_TAIL) / 2), "od2",
              skip=("-y", "+z", "-z", "-x" if sx > 0 else "+x"))
    # ---- tablier : plancher bois bordé d'acier
    g.box((0, DECK - 0.06, (Z_NECK0 + Z_TAIL) / 2), (HALF, 0.06, (Z_NECK0 - Z_TAIL) / 2), "od2",
          skip=("-y",), mats={"+y": "bois"})
    for sx in (1, -1):
        g.box((sx * HALF, DECK + 0.02, (Z_NECK0 + Z_TAIL) / 2), (0.03, 0.05, (Z_NECK0 - Z_TAIL) / 2), "tole",
              skip=("-y",))
    # ---- col de cygne hydraulique : deux bras de 1,18 m de haut environ, en pente, et leur vérin
    for sx in (1, -1):
        g.prism_x([(Z_NECK0, DECK), (Z_NECK1, NECK - 0.10), (Z_NECK1, NECK), (Z_NECK0 + 0.55, NECK),
                   (Z_NECK0, DECK + 0.60)], (sx * 0.62) - 0.11, (sx * 0.62) + 0.11, "camo", skip_edges=(4,))
        g.cyl((sx * 0.62, DECK + 0.10, Z_NECK0 + 0.30), (sx * 0.62, NECK - 0.25, Z_NECK1 - 0.25), 0.09,
              "acier2", n=n12, caps=(True, True))
    # plancher du col (la moitié B en travers viendra dessus)
    g.box((0, NECK - 0.04, (Z_NECK0 + Z_NECK1) / 2 + 0.20), (HALF, 0.04, 0.95), "od2", skip=("-y",),
          mats={"+y": "tole"})
    # ---- pieds d'appui à l'avant du col
    for sx in (1, -1):
        g.cyl((sx * 1.15, NECK - 0.12, Z_NECK1 - 0.10), (sx * 1.15, 0.10, Z_NECK1 - 0.10), 0.07, "acier2",
              n=n8, caps=(True, True))
        g.box((sx * 1.15, 0.06, Z_NECK1 - 0.10), (0.14, 0.06, 0.16), "od2", bevel=0.02)
    # ---- essieux et leurs passages de roue
    for i, z in enumerate(M["z_essieux"]):
        g.cyl((-0.95, R, z), (0.95, R, z), 0.07, "acier2", n=n8, caps=(False, False))
        for sx in (1, -1):
            g.box((sx * 1.24, R + 0.62, z), (0.16, 0.03, (0.20 if i % 2 else 0.55)), "od2", skip=("-y",))
    # ---- rampes relevées à l'arrière
    for sx in (1, -1):
        g.box((sx * 0.95, DECK + 0.62, Z_TAIL - 0.30), (0.42, 0.62, 0.03), "tole", skip=("-y",),
              M=lambda p, sx=sx: (p[0], p[1], p[2] - 0.20 * (p[1] - DECK)))
    # ---- fanions de gabarit aux quatre coins du tablier arrière
    for sx in (1, -1):
        g.cyl((sx * (HALF - 0.10), DECK, Z_TAIL + 0.20), (sx * (HALF - 0.10), DECK + 1.90, Z_TAIL + 0.20), 0.012,
              "acier2", n=4, caps=(False, False))
        g.quad([(sx * (HALF - 0.10), DECK + 1.90, Z_TAIL + 0.20), (sx * (HALF - 0.10), DECK + 1.62, Z_TAIL + 0.20),
                (sx * (HALF - 0.10), DECK + 1.62, Z_TAIL + 0.62), (sx * (HALF - 0.10), DECK + 1.90, Z_TAIL + 0.62)],
               (sx, 0, 0), "rouge")


def main():
    for name, fn in (("body", build_body), ("wheel", build_wheel), ("axle", build_axle)):
        g = C.Geo(False)
        fn(g)
        xs = [p[0] for P in g.parts for f in P["faces"] for p in f[0]]
        ys = [p[1] for P in g.parts for f in P["faces"] for p in f[0]]
        zs = [p[2] for P in g.parts for f in P["faces"] for p in f[0]]
        print("M1000 %-6s triangles %5d  partie x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f"
              % (name, g.tris(), min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))


if __name__ == "__main__":
    main()
