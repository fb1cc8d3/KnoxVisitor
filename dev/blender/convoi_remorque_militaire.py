"""Remorque M-377 plus militaire (Knox Visitor, 12/12/2026) : le kit qu'un convoi de l'armée porte vraiment — caisse à
outils et roue de secours sur le plateau du col, deux bidons de 20 L, rouleau de filet de camouflage sur le bord du
plateau bas, sacs de sable aux coins, feux de convoi noirs à l'avant et à l'arrière.

Appelé par convoi_remorque.build_body (après la caisse et la moitié B) : pièces du modèle **léger**, donc visibles en
jeu (~150 triangles).

    blender -b --factory-startup -P dev/blender/convoi.py -- remorque --vite --sortie=<dossier>
    blender -b --factory-startup -P dev/blender/rendus_remorque.py -- --remorque=<dossier> --sortie=<dossier>/images

Rien n'est posé dans le passage du col de cygne (il est sous le plateau haut, aucun point du tracteur ne monte
au-dessus de y 1,26 à cet endroit) ni sur la moitié B : la cage et les chaînes restent libres.
"""
import convoi_remorque as VR

NECK_TOP = 1.26          # dessus du plateau du col (VR.build_body : boîte centrée en y 1,14, demi-hauteur 0,12)
NECK_Z = (1.75, 3.85)    # plateau haut du col, en z
DECK_TOP = 0.64          # dessus du plancher en bois du plateau bas
REAR_TOP = 0.97          # dessus du plateau arrière


def grand(g):
    """Le kit militaire de la remorque."""
    col(g)
    filet(g)
    sacs(g)
    feux(g)


def col(g):
    """Sur le plateau du col : caisse à outils, roue de secours couchée, deux bidons debout contre la roue."""
    # caisse à outils, son couvercle et ses deux fermoirs
    g.box((0.0, NECK_TOP + 0.10, 2.24), (0.52, 0.10, 0.22), "od", skip=("-y",), bevel=0.010)
    g.box((0.0, NECK_TOP + 0.205, 2.24), (0.53, 0.008, 0.23), "od2", bevel=0.006)
    for sx in (-0.28, 0.28):
        g.box((sx, NECK_TOP + 0.16, 2.03), (0.020, 0.035, 0.012), "acier2", bevel=0.003)
    # roue de secours couchée sur le plateau (axe vertical), jante vers le haut
    g.cyl((0.52, NECK_TOP + 0.02, 3.20), (0.52, NECK_TOP + 0.14, 3.20), 0.34, "pneu",
          n=24 if g.hi else 12, caps=(False, True), cap_mat="graisse")
    g.cyl((0.52, NECK_TOP + 0.14, 3.20), (0.52, NECK_TOP + 0.15, 3.20), 0.20, "graisse", n=16 if g.hi else 8)
    # deux bidons de 20 L debout, contre la roue
    for k, dz in enumerate((-0.30, 0.0)):
        g.box((-0.78, NECK_TOP + 0.16, 3.20 + dz), (0.085, 0.16, 0.13), "od", skip=("-y",), bevel=0.008)
        g.box((-0.78, NECK_TOP + 0.32, 3.20 + dz), (0.030, 0.010, 0.030), "od2", bevel=0.003)


def filet(g):
    """Rouleau de filet de camouflage sur le bord gauche du plateau bas, avec ses deux attaches."""
    z0 = VR.HB_Z - 2.35
    g.cyl((-0.92, DECK_TOP + 0.09, z0), (-0.92, DECK_TOP + 0.09, z0 + 4.70), 0.085, "cale",
          n=12 if g.hi else 8, caps=(True, True))
    for dz in (0.30, 4.40):
        g.box((-0.92, DECK_TOP + 0.09, z0 + dz), (0.10, 0.010, 0.012), "noir", bevel=0.003)


def sacs(g):
    """Quatre sacs de sable aux coins du plateau arrière, deux par côté, légèrement écrasés."""
    for sx in (1, -1):
        for dz in (-0.60, -0.20):
            g.box((sx * 0.82, REAR_TOP + 0.09, -5.90 + dz), (0.15, 0.09, 0.20), "cale",
                  skip=("-y", "+z", "-z"), bevel=0.030)


def feux(g):
    """Feux de convoi noirs : deux à l'avant du plateau du col, deux à l'arrière, plus leurs réflecteurs."""
    for sx in (1, -1):
        g.box((sx * 0.94, NECK_TOP + 0.06, NECK_Z[1] - 0.06), (0.045, 0.030, 0.022), "noir", bevel=0.004)
        g.box((sx * 0.85, REAR_TOP + 0.06, -6.49), (0.040, 0.028, 0.018), "noir", bevel=0.004)
        g.box((sx * 0.85, REAR_TOP + 0.02, -6.50), (0.036, 0.010, 0.010), "ambre", bevel=0.002)
