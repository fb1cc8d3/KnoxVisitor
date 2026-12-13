"""M1070 HET, variante V1 « fidèle » (refonte du convoi, 13/12/2026, étape 2/3 de docs/het.md).

Prototype de **géométrie** du tracteur : cabine avancée de 3,00 m, bandeau de toit de 0,16 m avec galerie, treuil et
sa bobine sur le plateau arrière, deux cheminées derrière la cabine, marchepieds à trois marches, quatre essieux
(2 directeurs + 2 arrière) sur pneus de 0,62 m.

Pas encore branché dans convoi.py : ce fichier ne casse rien. Le contrôle se fait par :

    blender -b --factory-startup -P dev/blender/het_tracteur.py

qui construit la caisse, la roue et l'essieu et imprime les triangles et la boîte englobante, sans cuisson ni export.

Repère du script : mètres, +X à gauche, +Y en haut, +Z vers l'avant, origine au sol au milieu du tracteur.
Cotes : docs/het.md et convoi_mesures.HET.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import convoi_commun as C
import convoi_mesures as CM
from convoi_tracteur import tire

R = CM.HET["tracteur"]["r"]                 # 0,62 m : pneus 16.00 R20
W = 0.40                                    # largeur d'un pneu (plus large qu'avant)
TRACK = 1.00                                # écart entre les jumeaux
Z_FRONT, Z_REAR = 4.55, -4.55
CAB_Z = (2.60, 4.55)                        # cabine avancée : la face avant EST le pare-brise
CAB_TOP = 3.00
ROOF = 0.16
HALF = 1.295                                # demi-largeur hors tout (2,59 m)


def build_wheel(g):
    """Roue avant du HET : pneu large de 0,62 m de rayon, jante des deux côtés."""
    tire(g, 0.0, W, R, outer=(1, -1), n_lo=22)


def build_axle(g):
    """Essieu arrière : une paire jumelée de chaque côté, tube et nez de pont."""
    for s in (1, -1):
        tire(g, s * (TRACK + (W + 0.10) / 2), W, R, outer=(s,), n_lo=22)
        tire(g, s * (TRACK - (W + 0.10) / 2), W, R, outer=(), rim=False, n_lo=22)
    inner = TRACK - W - 0.06
    g.cyl((-inner, 0, 0), (inner, 0, 0), 0.10, "acier2", n=16 if g.hi else 6, caps=(False, False))
    g.cyl((-0.20, 0, 0), (0.20, 0, 0), 0.22, "od2", n=24 if g.hi else 8)


def build_body(g):
    hi = g.hi
    n8, n12 = (24 if hi else 8), (32 if hi else 12)
    # ---- châssis : deux longerons, traverse avant et arrière
    for sx in (1, -1):
        g.box((sx * 0.50, 0.72, 0.0), (0.10, 0.14, 4.40), "od2",
              skip=("-y", "+z", "-z", "-x" if sx > 0 else "+x"))
    g.box((0, 0.72, Z_REAR), (0.56, 0.08, 0.07), "od2", skip=("-y",))
    # ---- pare-chocs bas, calandre fendue, phares ronds, marchepied d'accès
    g.box((0, 0.58, Z_FRONT - 0.02), (HALF, 0.22, 0.10), "od2", skip=("-y",), bevel=0.03)
    g.box((0, 0.95, Z_FRONT - 0.03), (0.86, 0.16, 0.05), "noir", skip=("-z", "+z"), bevel=0.01)
    for k in range(7):
        g.box((-0.72 + k * 0.24, 0.95, Z_FRONT - 0.01), (0.020, 0.15, 0.012), "od2", bevel=0.003)
    for sx in (-1.00, 1.00):
        g.cyl((sx, 0.74, Z_FRONT + 0.01), (sx, 0.74, Z_FRONT + 0.05), 0.13, "od2", n=n12, caps=(False, True))
        g.cyl((sx, 0.74, Z_FRONT + 0.05), (sx, 0.74, Z_FRONT + 0.07), 0.10, "phare", n=n12, caps=(False, True),
              zone="head_L" if sx > 0 else "head_R")
    # ---- cabine avancée : face avant en pare-brise, flancs légèrement rentrés vers le haut
    cab = [(-HALF, 0.95), (HALF, 0.95), (HALF, CAB_TOP - 0.10), (HALF - 0.06, CAB_TOP),
           (-HALF + 0.06, CAB_TOP), (-HALF, CAB_TOP - 0.10)]
    g.prism_z(cab, CAB_Z[0], CAB_Z[1], "camo", skip_edges=(0,))
    # pare-brise en deux parties, incliné de 8°, et son bandeau
    for sg in (1, -1):
        x0, x1 = (0.05, 1.10) if sg > 0 else (-1.10, -0.05)
        g.quad([(x0, 1.55, CAB_Z[1] + 0.012), (x1, 1.55, CAB_Z[1] + 0.012),
                (x1, 2.86, CAB_Z[1] - 0.13), (x0, 2.86, CAB_Z[1] - 0.13)], (0, 0.12, 1), "vitre", zone="windshield")
    g.box((0, CAB_TOP + 0.06, CAB_Z[1] - 0.04), (HALF + 0.02, ROOF / 2, 0.06), "od2", bevel=0.012)
    # ---- toit : bandeau et galerie
    g.box((0, CAB_TOP + ROOF / 2, (CAB_Z[0] + CAB_Z[1]) / 2), (HALF, ROOF / 2, (CAB_Z[1] - CAB_Z[0]) / 2),
          "camo", skip=("-y",), bevel=0.02)
    for sx in (-1.05, 1.05):
        g.cyl((sx, CAB_TOP + ROOF + 0.02, CAB_Z[1] - 0.20), (sx, CAB_TOP + ROOF + 0.02, CAB_Z[0] + 0.30),
              0.025, "acier2", n=n8, caps=(True, True))
    for k in range(5):
        z = CAB_Z[1] - 0.45 - k * 0.42
        g.cyl((-1.05, CAB_TOP + ROOF + 0.02, z), (1.05, CAB_TOP + ROOF + 0.02, z), 0.018, "acier2", n=6,
              caps=(False, False))
    # ---- portes : montant, poignée, marchepieds à trois marches
    for sg in (1, -1):
        x = sg * (HALF + 0.004)
        g.box((x, 2.20, 3.30), (0.006, 0.55, 0.40), "camo", skip=("-x" if sg > 0 else "+x"), bevel=0.01)
        for yy in (1.10, 0.86, 0.62):
            g.box((sg * (HALF - 0.10), yy, CAB_Z[0] + 0.25), (0.12, 0.012, 0.14), "tole", skip=("-y",))
    # ---- deux cheminées verticales derrière la cabine, avec leur pare-chaleur
    for sx in (-0.95, 0.95):
        g.cyl((sx, 1.05, CAB_Z[0] - 0.18), (sx, 2.95, CAB_Z[0] - 0.18), 0.075, "acier2", n=n12, caps=(False, True))
        g.box((sx, 2.10, CAB_Z[0] - 0.18), (0.11, 0.55, 0.11), "od2", skip=("-y",))
    # ---- plateau arrière : treuil et sa bobine, coffre latéral
    g.box((0, 1.02, -2.10), (0.86, 0.10, 1.05), "od2", skip=("-y",), mats={"+y": "tole"})
    g.box((0, 1.30, -1.55), (0.55, 0.22, 0.35), "od", skip=("-y",), bevel=0.02)
    g.cyl((-0.44, 1.30, -1.55), (0.44, 1.30, -1.55), 0.21, "acier2", n=n12, caps=(True, True))
    g.box((0.95, 1.20, -0.60), (0.18, 0.18, 0.55), "od", skip=("-y",), bevel=0.02)
    # ---- sellette (dessus à 1,55 m), plus haute que l'ancienne
    g.cyl((0, 1.32, -2.80), (0, CM.HET["sellette_y"], -2.80), 0.52, "graisse", n=n12, caps=(False, True))
    # ---- ailes au-dessus des roues arrière, bavettes
    for sg in (1, -1):
        g.box((sg * 1.10, 1.42, -1.66), (0.24, 0.03, 1.60), "od2", skip=("-y",))
        g.box((sg * 1.10, 0.40, -3.30), (0.22, 0.30, 0.01), "noir", skip=("-y",))


def main():
    for name, fn in (("body", build_body), ("wheel", build_wheel), ("axle", build_axle)):
        g = C.Geo(False)
        fn(g)
        xs = [p[0] for P in g.parts for f in P["faces"] for p in f[0]]
        ys = [p[1] for P in g.parts for f in P["faces"] for p in f[0]]
        zs = [p[2] for P in g.parts for f in P["faces"] for p in f[0]]
        print("HET %-6s triangles %5d  partie x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f"
              % (name, g.tris(), min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))


if __name__ == "__main__":
    main()
