"""Rampes animées de la M1000 (0.6.1, P4) : pose abaissée mesurée sur le maillage et courbes des trois mouvements
soumis au choix le 16/12/2026 (critique, Q4) :
  A « ensemble »          : les deux rampes ensemble (un os), 2 s pour descendre, 2 s pour remonter, adoucies (cosinus) ;
  B « une puis l'autre »  : la manœuvre du manuel (TM 9-2330-381-14, 0103) : la gauche, puis la droite, 1,5 s chacune,
                            départ lent (le ressort retient) et arrivée amortie (smootherstep) ; relevage dans l'ordre
                            inverse (la droite, puis la gauche) ;
  C « B avec un choc »    : B, mais la rampe arrive au sol sans être freinée, puis rebondit (REBOND degrés au plus, sur
                            DUREE_REBOND s, soit 3 images à 24 i/s) ; relevage comme B.
Une boucle (BOUCLE s, la même pour les trois, pour les comparer côte à côte) : relevées 0,5 s, abaissement, tenue
abaissées, relevage, tenue relevées. A commence à descendre et à remonter en même temps que B et C (0,5 s et 4,5 s) :
ses tenues sont donc plus longues (2 s abaissées, 1,5 s relevées à la fin).

Sans bpy : sert aux rendus de choix (rendus_rampes.py, hors du dépôt), puis, le mouvement choisi, à l'action des os
des rampes à l'export (convoi.py ; une pièce d'un os par rampe pour B et C : KV_RampLeft, KV_RampRight).

Repère du script (m1000) : x vers la gauche, y vers le haut, z vers l'avant ; charnière : m1000.charniere_rampes()
(y 1,10 ; z -7,98 ; axe x). Angle des rampes : 0 = relevées (la pose du modèle, penchées de m1000.RAMP_TILT = -7°) ;
positif = le haut part vers l'arrière (abaissement). Dans Blender (convoi_commun.to_blender : x -> -X, z -> Y, y -> Z),
c'est une rotation positive autour de +X.

Choix de l'utilisateur (16/12/2026) : mouvement B, pose abaissée à ANGLE_JEU (point le plus bas 4 cm sous le sol). Dans
le jeu (0.6.1, convoi.export_rampe) : une action par rampe, IMAGES_JEU images à IPS_JEU i/s, de la rampe abaissée
(image 0) à la rampe relevée (dernière image = pose de repos), angle fermeture(image) ; la courbe de B est symétrique,
donc la même action sert dans les deux sens (anim Close à l'endroit, Open à l'envers, comme les portes du jeu).
"""
import math

BOUCLE = 8.0                    # durée d'une boucle de rendu (s), la même pour A, B et C
DEBUT = 0.5                     # rampes relevées avant l'abaissement (s)
RELEVAGE = 4.5                  # début du relevage (s) : B et C ont fini de descendre à 3,5 s, tenue d'1 s
DUREE_A = 2.0                   # A : les deux rampes ensemble
DUREE_B = 1.5                   # B et C : une rampe
ENFONCEMENT = 0.04              # pose abaissée : le point le plus bas 4 cm sous le sol (3 à 5 cm, choix du designer)
REBOND = 2.5                    # C : hauteur du rebond (degrés, au plus 2 à 3°)
DUREE_REBOND = 0.125            # C : durée du rebond (s) : 3 images à 24 i/s, 3,75 à 30 i/s
PENTE_CHOC = 0.9                # C : vitesse au contact, en fraction de la vitesse moyenne (B : 0, arrivée amortie)
# 0.6.1, dans le jeu (mouvement B) : pose abaissée mesurée sur le maillage (pose_abaissee, rendus du 16/12/2026 :
# premier contact à 124,32°, 4 cm sous le sol à 125,46°) ; contrôlée à l'export (convoi.relire_rampe : point le plus
# bas à -ENFONCEMENT)
ANGLE_JEU = 125.46
IPS_JEU = 30                    # images par seconde des actions du véhicule (convoi.IPS)
IMAGES_JEU = int(round(DUREE_B * IPS_JEU))      # 45 images : 1,5 s


# ------------------------------------------------------------------ géométrie
def tourner(p, a, h):
    """Point p (repère du script) tourné de a degrés autour de la charnière h = (y, z), axe x ; a > 0 : le haut de la
    rampe part vers l'arrière (même formule que m1000.ramp_M)."""
    t = math.radians(a)
    dy, dz = p[1] - h[0], p[2] - h[1]
    return (p[0], h[0] + dy * math.cos(t) + dz * math.sin(t), h[1] + dz * math.cos(t) - dy * math.sin(t))


def y_min(pts, a, h):
    return min(tourner(p, a, h)[1] for p in pts)


def angle_pour(pts, h, y_bas, lo=90.0, hi=170.0):
    """Angle (degrés) où le point le plus bas des points pts arrive à y_bas (bissection ; y_min décroît de 90 à 170°)."""
    for _ in range(60):
        m = (lo + hi) / 2
        if y_min(pts, m, h) > y_bas:
            lo = m
        else:
            hi = m
    return (lo + hi) / 2


def pose_abaissee(pts, h, tilt, longueur, sol=0.0, enfoncement=ENFONCEMENT):
    """Pose abaissée mesurée sur les sommets pts d'une rampe (repère du script, rampe relevée) : l'angle où son point
    le plus bas est enfoncement sous le sol, l'angle du premier contact, la pente au sol, le point le plus bas, le bout
    (point le plus en arrière) et le bout de l'axe de la plaque (longueur depuis la charnière). tilt : m1000.RAMP_TILT."""
    a = angle_pour(pts, h, sol - enfoncement)
    a0 = angle_pour(pts, h, sol)
    q = [tourner(p, a, h) for p in pts]
    bas = min(q, key=lambda p: p[1])
    bout = min(q, key=lambda p: p[2])
    t = math.radians(tilt + a)                       # direction de l'axe de la plaque, depuis la verticale
    axe = (h[0] + longueur * math.cos(t), h[1] - longueur * math.sin(t))
    return {"angle": round(a, 2), "angle_contact": round(a0, 2), "pente_sol": round(tilt + a - 90.0, 2),
            "point_bas": [round(v, 3) for v in bas], "bout": [round(v, 3) for v in bout],
            "bout_axe_yz": [round(v, 3) for v in axe], "enfoncement": enfoncement}


# ------------------------------------------------------------------ courbes (v de 0 à 1)
def cosinus(v):
    """A : adoucie aux deux bouts, comme les portes du M1070 (convoi.export_porte)."""
    return 0.5 * (1.0 - math.cos(math.pi * v))


def ressort(v):
    """B : smootherstep, départ lent (vitesse et accélération nulles) et arrivée amortie ; symétrique : le relevage est
    le même mouvement joué à l'envers (comme l'action « _closing » des portes du jeu)."""
    return v * v * v * (v * (6.0 * v - 15.0) + 10.0)


def fermeture(image, n=IMAGES_JEU, bas=ANGLE_JEU):
    """0.6.1 : angle (degrés) de la rampe à l'image image (0 à n) de l'action du jeu « KV_Ramp<côté>_closing » : bas
    à l'image 0 (abaissée), 0 à l'image n (relevée, pose de repos), courbe de B (départ lent, arrivée amortie).
    ressort(1 - v) = 1 - ressort(v) : jouée à l'envers (anim Open), c'est l'abaissement de B, au même rythme."""
    return bas * (1.0 - ressort(image / float(n)))


def choc(v, m=PENTE_CHOC):
    """C : départ lent comme B, arrivée au sol à la vitesse m (en fraction de la vitesse moyenne), sans freinage :
    mélange de smootherstep (arrivée à vitesse nulle) et de v³ (arrivée à 3)."""
    w = m / 3.0
    return (1.0 - w) * ressort(v) + w * v ** 3


def rebond(s):
    """C : rebond après le contact, s de 0 (contact) à 1 (de nouveau posée) ; 1 au sommet (s = 1/3)."""
    return 6.75 * s * (1.0 - s) ** 2


def _seg(t, t0, d, f):
    """Avancement de 0 à 1 d'un mouvement qui commence à t0 et dure d, par la courbe f."""
    return f(min(1.0, max(0.0, (t - t0) / d)))


def _baisse_c(t, t0, bas):
    """C : abaissement d'une rampe de t0 à t0 + DUREE_B, contact à t0 + DUREE_B - DUREE_REBOND, puis rebond."""
    tc = DUREE_B - DUREE_REBOND
    u = t - t0
    if u <= 0:
        return 0.0
    if u < tc:
        return bas * choc(u / tc)
    if u < DUREE_B:
        return bas - REBOND * rebond((u - tc) / DUREE_REBOND)
    return bas


def angles(mouvement, t, bas):
    """(gauche, droite) en degrés au temps t (s) de la boucle, bas : angle de la pose abaissée (pose_abaissee)."""
    t = t % BOUCLE
    if mouvement == "A":
        a = bas * (_seg(t, DEBUT, DUREE_A, cosinus) - _seg(t, RELEVAGE, DUREE_A, cosinus))
        return a, a
    d = DUREE_B
    if mouvement == "B":
        g = bas * _seg(t, DEBUT, d, ressort)
        r = bas * _seg(t, DEBUT + d, d, ressort)
    elif mouvement == "C":
        g = _baisse_c(t, DEBUT, bas)
        r = _baisse_c(t, DEBUT + d, bas)
    else:
        raise ValueError(mouvement)
    r -= bas * _seg(t, RELEVAGE, d, ressort)          # relevage : la droite d'abord, puis la gauche
    g -= bas * _seg(t, RELEVAGE + d, d, ressort)
    return g, r


def images(mouvement, bas, ips=24):
    """Liste des (gauche, droite) de chaque image de la boucle (BOUCLE x ips images ; l'image n vaut l'image 0)."""
    return [angles(mouvement, i / ips, bas) for i in range(int(round(BOUCLE * ips)))]


def moments(mouvement, ips=24):
    """Images des 4 moments de la planche : relevées, milieu de l'abaissement (B et C : gauche baissée, droite
    relevée), contact du sol (C : sommet du rebond de la droite), abaissées. Rend [(nom, image)]."""
    f = lambda t: int(round(t * ips))  # noqa: E731
    if mouvement == "A":
        mil, contact = DEBUT + DUREE_A / 2, DEBUT + DUREE_A
    else:
        mil = DEBUT + DUREE_B
        contact = DEBUT + 2 * DUREE_B
        if mouvement == "C":
            contact -= DUREE_REBOND * 2.0 / 3.0       # sommet du rebond (1 image après le contact à 24 i/s)
    return [("relevées", 0), ("milieu", f(mil)), ("contact", f(contact)), ("abaissées", f(RELEVAGE - 0.25))]
