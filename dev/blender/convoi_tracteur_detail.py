"""Style D « Silhouette détaillée » du tracteur M-994 (Knox Visitor, 12/12/2026) : la silhouette C (capot en pente,
cabine haute, deux cheminées) **plus** ce que le modèle du jeu n'a pas — barreaux de calandre, ouïes de capot, portes
(joint, charnières, poignée), antenne, projecteurs de toit, feux de gabarit, bavettes.

Appelé par convoi_tracteur_variantes.build_body quand --style=D, après body_silhouette : tout est du modèle **léger**,
donc visible en jeu et payé en triangles (environ +250).

    blender -b --factory-startup -P dev/blender/convoi.py -- tracteur --style=D --sortie=<dossier>
    blender -b --factory-startup -P dev/blender/rendus_variantes.py -- --modeles=<dossier> --sortie=<dossier>

Rien n'est posé dans le passage du col de cygne (plâteau du col : x ±1,00, y 1,02 à 1,26, z de −3,25 à −1,15) : les
pièces ajoutées tiennent dans la cabine, le capot ou au-dessus du toit.

Repère : mètres, +X à gauche, +Y en haut, +Z vers l'avant. Cabine z −0,45 à 1,00, y 1,00 à 2,36, x ±0,97 ; capot z
1,00 à 3,04, dessus de y 1,80 (pare-brise) à 1,70 (calandre).
"""
import math

import convoi_commun as C
import convoi_mesures as CM
from convoi_tracteur_variantes import CAB_C_X, HOOD_C_Z

R = CM.TRACTOR_R
HOOD_TOP0, HOOD_TOP1 = 1.80, 1.70       # y du dessus de capot au pare-brise, à la calandre


def _hood_top(z):
    """y du dessus de capot à la position z (le capot descend de 0,10 m de la cabine à la calandre)."""
    z0, z1 = HOOD_C_Z
    return HOOD_TOP0 + (HOOD_TOP1 - HOOD_TOP0) * (z - z0) / (z1 - z0)


def grand(g):
    """Tout ce que le style D ajoute au modèle léger (visible en jeu)."""
    grille(g)
    louvers(g)
    portes(g)
    antenne(g)
    projecteurs(g)
    bavettes(g)


def grille(g):
    """Sept barreaux verticaux dans le creux de la calandre, et son encadrement en acier."""
    for k in range(7):
        x = -0.36 + k * 0.12
        g.box((x, 1.24, 3.033), (0.020, 0.26, 0.010), "od2", skip=("-z", "+z"), bevel=0.003)
    g.box((0, 1.51, 3.036), (0.43, 0.016, 0.010), "acier", bevel=0.003)
    g.box((0, 0.97, 3.036), (0.43, 0.016, 0.010), "acier", bevel=0.003)


def louvers(g):
    """Ouïes de capot : quatre lamelles de chaque côté, posées sur le dessus, près de la cabine."""
    for side in (1, -1):
        for k in range(4):
            z = 2.52 - k * 0.10
            y = _hood_top(z) + 0.004
            g.box((side * 0.34, y, z), (0.17, 0.006, 0.026), "noir", skip=("+y",), bevel=0.002)
            g.box((side * 0.34, y + 0.008, z - 0.028), (0.17, 0.010, 0.004), "camo", bevel=0.002)


def portes(g):
    """Porte de chaque côté : joint arrière peint, deux charnières et une poignée."""
    for side in (1, -1):
        x = side * (CAB_C_X + 0.004)
        g.quad([(x, 1.02, 0.22), (x, 2.26, 0.22), (x, 2.26, 0.228), (x, 1.02, 0.228)], (side, 0, 0), "noir")
        for y in (1.60, 2.14):
            g.box((side * (CAB_C_X + 0.014), y, 0.86), (0.012, 0.070, 0.032), "acier2", bevel=0.004)
        g.box((side * (CAB_C_X + 0.024), 1.56, 0.36), (0.012, 0.028, 0.100), "acier2", bevel=0.005)


def antenne(g):
    """Antenne fouet sur l'arrière du toit, à droite, avec sa base en ressort."""
    x, z = -0.74, -0.28
    g.cyl((x, 2.36, z), (x, 3.02, z - 0.04), 0.007, "acier2", n=6, caps=(True, True))
    g.cyl((x, 2.36, z), (x, 2.44, z), 0.015, "noir", n=8 if g.hi else 6)


def projecteurs(g):
    """Deux projecteurs de travail sur le toit, sur leur support, et le feu de gabarit du milieu."""
    for sx in (-0.34, 0.34):
        g.box((sx, 2.39, 0.66), (0.050, 0.014, 0.040), "od2", bevel=0.004)
        g.cyl((sx, 2.41, 0.66), (sx, 2.46, 0.66), 0.040, "acier", n=10 if g.hi else 6, caps=(False, True))
    g.box((0.0, 2.37, 0.44), (0.032, 0.010, 0.032), "ambre", bevel=0.004)


def bavettes(g):
    """Bavettes derrière les roues arrière : un panneau souple sous le châssis, avec ses deux pattes."""
    for side in (1, -1):
        g.box((side * 0.80, 0.32, -2.92), (0.16, 0.20, 0.008), "noir", skip=("-z", "+z"), bevel=0.003)
        g.box((side * 0.80, 0.52, -2.93), (0.16, 0.010, 0.012), "acier2", bevel=0.003)
