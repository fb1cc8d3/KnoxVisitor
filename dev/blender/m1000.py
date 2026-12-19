"""Semi-remorque porte-char M1000 (1993), refaite d'après des photos de la vraie remorque (13/12/2026, refonte du
convoi : docs/het.md). Elle va avec le tracteur M1070A0 de m1070.py, version B « En mission » (choisie le 13/12/2026).

Photos regardées (Wikimedia Commons, domaine public sauf mention) : profil à vide attelée à un M1070 (« The 257th TC
conducts Heavy Equipment Transport training », 2015), trois-quarts arrière à vide (« APS-2 Convoy preparation »,
2020), col de cygne de trois-quarts arrière (« Watch out here comes a HET », 2015), profils chargés (char, véhicule
NBC). Ce qu'elles montrent :
  - un **col de cygne** posé sur la sellette : un bras étroit qui monte vers l'arrière, une épaule arrondie, puis une
    descente raide vers le tablier, avec un escalier sur sa face arrière et une arche ouverte dessous ; deux vérins
    sur les flancs de la descente ; un garde-corps en haut de l'escalier ;
  - un **tablier plat** de 3,05 m de large, dessus à 43 pouces (1,10 m), long d'environ 10,5 m ;
  - **cinq lignes d'essieux** également espacées sous le tablier, à petites roues jumelées (40 pneus en tout) ;
  - à l'arrière, **deux rampes relevées** presque debout, aux bords du tablier, et une barre de feux.
Cotes publiques : 15,8 m hors tout, tablier 3,05 m, dessus du tablier 1,10 m. Rien n'est copié d'un modèle existant :
les formes sont reconstruites ici, sans marque ni logo.

14/12/2026 (le joueur : « mieux, mais pas encore ça » ; « la cage ne sert à rien », « la roue est inutile », « on
pourrait mettre un générateur ou de vraies caisses du jeu ») :
  - col aux cotes du manuel technique (TM 9-2330-381-14, rapport du mécanicien) : bras de 1,22 de large (48 in), nez
    0,56 devant le pivot, charnière 3,28 derrière (129 in), dessus qui monte de 2,05 à 2,60, dessous de 1,55 à 1,80 ;
    avec les détails du designer : épaule arrondie, arche ouverte, escalier de 5 marches et ses rampes, vérins,
    garde-corps (hauteur hors tout 3,17, 124,8 in). Règle de virage : rien sous y 1,42 à moins de 3,15 m du pivot ;
    balayage du col en virage (neck_clearance) refait : lacet de -80 à +80°, tangage 0 et ±3° ;
  - plus de cage aux trois chapeaux, plus de roue de secours ni de portique sur le col, plus de chargement « en
    mission » : à leur place, un chargement d'objets du jeu (convoi_chargement.py, CHARGEMENT A, B ou C) ;
  - rampes en échelle (0,62 de large, deux longerons, 9 barreaux : on voit à travers), penchées de 7° ; tablier à
    flanc haut et dessous sombre en retrait ; planches rayées rouge et blanc aux coins arrière et fanions rouges en
    haut des rampes (le routier voit où finit la remorque), dans la boîte physique des rampes.

Chargement : la moitié B de la soucoupe sur ses cales, sous quatre chaînes, puis (14/12/2026) les objets du jeu de
convoi_chargement.py derrière elle. docs/het.md dit la moitié B « sanglée en travers » ; en travers, ses 6,09 m
dépassent le tablier de 1,5 m de chaque côté : les deux sens sont proposés (configure(..., travers=True)).

Trois versions à faire choisir (configure) :
  A « Fidèle »            la remorque des photos, avec son chargement ;
  B « En mission »        14/12/2026 : comme A (son chargement de mission est retiré) ; nom gardé (fichiers, atlas) ;
  C « Lisible en jeu »    mêmes proportions, traits accentués pour la vue lointaine du jeu (rampes, chaînes, feux,
                          plaque).

Repère du script : mètres, +X à gauche, +Y en haut, +Z vers l'avant, origine au sol au milieu de la remorque. Le
pivot d'attelage (dessous du col) est en z KINGPIN_Z, y KINGPIN_Y ; écart avec la sellette du M1070 : 9 cases.

    blender -b --factory-startup -P dev/blender/m1000.py      construit A, B et C, imprime triangles, boîtes et
                                                              le balayage du col en virage
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import convoi_commun as C  # noqa: E402

VARIANT = "A"
VARIANTS = {"A": "Fidèle", "B": "En mission", "C": "Lisible en jeu"}
TRAVERS = False                         # moitié B en travers (6,09 m de large) au lieu d'en long
CHARGEMENT = "A"                        # 14/12/2026 : convoi_chargement.ARRANGEMENTS (None : rien derrière la moitié B)

# ------------------------------------------------------------------ cotes
Z_FRONT, Z_REAR = 7.51, -8.10           # nez du col (0,56 devant le pivot : 151 - 129 in) ; arrière du tablier
KINGPIN_Z, KINGPIN_Y = 6.95, 1.55       # pivot : 9,00 cases devant la sellette du M1070 (z -2,05), dessus à 1,55
HALF = 1.525                            # tablier : 3,05 m
DECK_Y, DECK_B = 1.10, 0.80             # dessus et dessous du tablier
Z_DECK0 = 2.60                          # avant du tablier (pied du col)
# col de cygne (TM 9-2330-381-14 : col de 151 in, charnière 129 in derrière le pivot, 48 in de large)
NECK_XA = 0.61                          # demi-largeur du bras (1,22)
NECK_XD = 0.95                          # demi-largeur de la descente, posée sur l'avant du tablier
Z_HINGE = 3.67                          # charnière : 3,28 derrière le pivot
NECK_Y0, NECK_Y1 = 2.05, 2.60           # dessus du bras : au nez, à la charnière (il monte vers l'arrière, m14.jpg)
NECK_B0, NECK_B1 = 1.55, 1.80           # dessous du bras : plat sur la sellette (devant Z_FLAT), à la charnière
Z_FLAT = 6.35                           # le dessous du bras est plat (1,55) devant ce z, puis monte jusqu'à 1,80
SHOULDER = (3.67, 2.10, 0.50)           # épaule arrondie : centre (z, y) et rayon (le dessus du bras y arrive à 2,60)
SHOULDER_A = 153.0                      # fin de l'arrondi (°) : la face arrière part de là, penchée de 63° (m14.jpg)
DROP_T = 0.55                           # épaisseur de la descente, perpendiculaire à sa face arrière
Y_RAIL = 3.17                           # haut du garde-corps : hauteur hors tout du manuel (124,8 in)
RAIL_X = 0.55                           # garde-corps et rampes de l'escalier, sur le bras étroit
R, TW, GAP = 0.40, 0.20, 0.03           # pneus de la remorque : rayon, largeur, écart des jumelés
X_OUT = 1.385                           # milieu d'une paire jumelée : flanc extérieur à 1,60
Z_AXLES = (1.00, -0.80, -2.60, -4.40, -6.20)   # cinq lignes, 1,80 m d'écart
# Roues physiques (4 au plus). Jusqu'au 14/12/2026 : la 1re ligne (une paire jumelée par côté), la 3e et la 5e
# (lignes entières) ; les lignes 2 et 4, fixes dans la caisse, ne tournaient pas. 14/12/2026 : une roue physique
# par ligne, en alternance gauche / droite, et le modèle « Axle » de chacune dessine sa ligne entière, recentré
# par le décalage de la pièce ; LIGNES_PHYS : les lignes portées (indices de Z_AXLES ; 1 à 4 ou 2 à 5, choix du
# mécanicien : la tenue en virage). La ligne qui reste (Z_ANIME) est une pièce animée en boucle (KV_LastAxle,
# KV_ArmyLowboyTrailerLastAxle.fbx, os « Axle », action « KV_LastAxle_Roll » ; convoi.ANIMES). ANIME = False
# (convoi.py --essieux-fixes) : elle revient, fixe, dans la caisse.
LIGNES_PHYS = (0, 1, 2, 3)
PHYS = {
    "FrontLeft": (X_OUT, Z_AXLES[LIGNES_PHYS[0]], "Axle", -X_OUT),
    "FrontRight": (-X_OUT, Z_AXLES[LIGNES_PHYS[1]], "Axle", X_OUT),
    "RearLeft": (X_OUT, Z_AXLES[LIGNES_PHYS[2]], "Axle", -X_OUT),
    "RearRight": (-X_OUT, Z_AXLES[LIGNES_PHYS[3]], "Axle", X_OUT),
}
ANIME = True
Z_ANIME = Z_AXLES[4] if LIGNES_PHYS[0] == 0 else Z_AXLES[0]
STATIC_AXLES = ()                       # lignes fixes dans la caisse (deck) : aucune ; plan B : (Z_ANIME,)
HB_Y0 = DECK_Y + 0.14                   # dessus des cales
HB_Z = -0.65                            # milieu de la moitié B en long (de z 2,40 à -3,70)
HB_ZT = -1.05                           # milieu de la moitié B en travers
RAMP_Z = Z_REAR + 0.12                  # charnière des rampes
RAMP_X, RAMP_W, RAMP_H = 1.210, 0.62, 2.30  # rampes : centre en x, largeur (24 in), hauteur (dans leur boîte physique)
                                        # 16/12/2026 : x 1,22 -> 1,215, le longeron extérieur au bord du tablier
                                        # (HALF), dans la boîte physique (3,05 de large) ; 0.6.1 : 1,215 -> 1,210, sa
                                        # face extérieure 5 mm en deçà du flanc du tablier : au ras (x 1,525), le pied
                                        # du longeron passait dans le coin du tablier en pivotant, deux faces dans le
                                        # même plan (scintillement ; rendus des rampes animées, 16/12/2026)
# 0.6.1 (mouvement B choisi le 16/12/2026) : les rampes sont deux pièces animées (convoi.py, RAMPES_ANIM) : leurs
# faces (« rampe ») quittent la caisse cuite comme les portes du M1070 ; un os à la charnière (charniere_rampes), une
# action de fermeture de la rampe abaissée à la rampe relevée (rampes_anim.fermeture). False (convoi.py
# --rampes-fixes) : elles restent dans la caisse, comme en 0.6.0.
RAMPES = True
# 16/12/2026 (0.6.0, choix « V2 plaque ajourée » du designer, r01.jpg, m14.jpg) : rampes pleines, penchées vers
# l'AVANT (le haut vers la charge, comme sur la photo de profil m14.jpg ; jusque-là 7° vers l'arrière). Une rampe :
# plaque de 0,46 x 2,30 x 0,07 entre deux longerons effilés (0,08 de large, 0,20 de profondeur au pied, 0,10 en haut),
# colonne de 7 fentes de 0,11 x 0,20 au pas de 0,29 (cuites dans la texture : seule cette colonne se lit à 512 px),
# ressort d'assistance derrière le longeron extérieur. Plus de fanion (il finissait au sol, rampes baissées) ni de
# planche rayée sur la rampe : les planches rayées sont fixes, en bas du tablier, aux coins arrière (BANDES).
RAMP_TILT = -7.0                        # inclinaison (°) : positive vers l'arrière, négative vers l'avant
RAMP_D = (0.10, 0.05)                   # demi-profondeur des longerons : au pied, en haut
RAMP_T = 0.035                          # demi-épaisseur de la plaque
RAMP_SW = 0.04                          # demi-largeur d'un longeron
FENTES = (7, 0.30, 0.29, 0.055, 0.10)   # fentes : nombre, hauteur du milieu de la 1re, pas, demi-largeur, demi-hauteur
RESSORT = (0.06, 1.05, 0.072, 0.065)        # ressort : de u0 à u1 le long de la rampe, écart de son axe au dos du
                                            # longeron (il le longe à 7 mm), rayon (acier sombre)
BANDES = (1.225, 0.225, 0.95, 0.13, 0.010)  # planches rayées fixes : x du milieu, demi-largeur, y du milieu,
                                            # demi-hauteur, demi-épaisseur (sur la face arrière du tablier, Z_REAR)
# Boîte physique des rampes relevées (KV_Convoy.txt) : tout ce qui est marqué « rampe » doit y tenir (controle_rampes).
# Jusqu'au 16/12/2026 : y 1,10 à 3,40, z -8,60 à -8,00 (rampes en échelle penchées vers l'arrière, fanions) ; rampes
# penchées vers l'avant (mesuré : controle_rampes) : x ±1,525 (0.6.1 : ±1,520), y 1,088 à 3,389, z -8,198 (dos des
# ressorts ; -8,079 sans eux) à -7,650 (haut des longerons). Boîte : 1 cm autour en y et z. C'est la boîte des rampes
# RELEVÉES : abaissées (0.6.1), elles n'y sont plus, et la boîte reste debout (KV_Convoy.txt).
RAMP_BOX = ((-HALF, HALF), (1.08, 3.40), (-8.21, -7.64))
# 16/12/2026 (0.6.0, « moyeux sombres », version B du designer) : une roue physique dessine sa ligne entière (modèle
# « Axle ») ; un pneu démonté la cachait toute. La caisse garde à chaque ligne portée (LIGNES_PHYS) deux tambours
# (rayon 0,24 : la jante en fait 0,264) et le corps d'essieu, cachés dans la paire jumelée et le tube du modèle quand
# la ligne est montée (convoi.controle_moyeux). Matière « tambour » (comme m1070.MOYEU_AV). La ligne animée
# (Z_ANIME) n'en a pas : sa pièce n'a pas de table uninstall, son modèle est toujours dessiné.
MOYEU = (0.24, 1.20, 1.57)              # tambour : rayon, x intérieur, x extérieur (paire jumelée : 1,17 à 1,60)
MOYEU_HUB = 0.015                       # saillie du moyeu (détaillé seulement : cuit sur le fond du tambour)
ESSIEU_R = 0.05                         # corps d'essieu (modèle de la ligne : tube de 0,075, mêmes 6 côtés)
MOYEUX = {}                             # triangles du modèle du jeu (rempli par moyeux)
UVK_T = (45, 25)                        # poids (%) des îles d'uv : tambours ; corps d'essieu (m1070.UVK_T)
RULE_Y, RULE_R = 1.42, 3.15             # règle de virage : rien sous y 1,42 à moins de 3,15 m du pivot (en rayon)
# 0.6.1 (choix du joueur du 16/12/2026, idée 9 B1 du designer) : le générateur rouge du plateau, la seule tache rouge
# du convoi, qui dit de loin « le butin est encore là ». C'est le modèle statique de la pièce cachée KV_CargoGenerator
# (KV_ConvoyGenerator.fbx, shader vehiclewheel, texture 0 de la remorque), montré ou caché par chaque jeu selon qu'un
# générateur est dans le coffre (client/KnoxVisitor/KV_ConvoyCargoView.lua). Même recette que la cheminée du M1070
# (m1070.cheminee) : ses faces portent « piece » = 1, sont cuites avec la caisse (mêmes uv de l'atlas), écartées
# pendant l'occlusion (aucune ombre ne reste sur le plateau quand il est pris), puis séparées et exportées à part
# (convoi.py, PIECES_STAT). Groupe électrogène de chantier des années 1980-90, modélisé ici de zéro (aucun modèle ni
# texture du jeu) : cadre tubulaire noir, réservoir rouge dessus et son bouchon, moteur gris (lanceur rouge, filtre,
# pot), alternateur rouge, panneau de commande sombre tourné vers les rampes (-z), là où l'on ouvre le coffre.
GENERATEUR = True                       # False (convoi.py --sans-generateur) : la remorque d'avant, sans le générateur
# Place (controle_generateur, mesurée le 16/12/2026) : au milieu du plateau (x 0), long côté en travers, à mi-chemin
# entre le dos des caisses du chargement A (z -6,152 : poignées du rang arrière, anneau -5,69) et l'avant des rampes
# relevées (z -7,650 : haut des longerons, x 0,89 à 1,52) ; les rampes baissées partent vers l'arrière.
Z_GEN = -6.90
GEN = (0.0, DECK_Y, Z_GEN)              # offset de la pièce KV_CargoGenerator : milieu du pied, dessus du plateau
GEN_DIM = (0.72, 0.66, 0.48)            # x (en travers), hauteur, z (en long) : cadre compris
# matières (convoi.py les ajoute à convoi_commun.CATS) : teintes fixes, jamais repeintes par la livrée (le modèle lit
# la texture 0 : convoi.FIXES) ; id 29 = celui du générateur du chargement (ni rouille, ni éclats, ni boue, ni
# poussière : CARGO_IDS), 6 = caoutchouc et pièces noires, 5 = acier sombre. Les trois dernières n'existent que dans le
# modèle détaillé (cuites dans la texture).
CATS_GEN = {
    "gen_rouge":   (29, (170, 46, 36), True),    # réservoir, alternateur, lanceur : rouge vif (plus franc que gen_r)
    "gen_cadre":   (6, (34, 34, 32), False),     # cadre tubulaire, plaque de fond, bouchon, filtre : noir
    "gen_moteur":  (29, (116, 116, 110), True),  # bloc moteur et culasse : gris
    "gen_panneau": (6, (50, 50, 47), False),     # boîtier du panneau de commande : sombre
    "gen_pot":     (5, (62, 60, 56), False),     # pot d'échappement : acier sombre
    "gen_cadran":  (29, (192, 186, 164), True),  # détaillé : voltmètre, jauge, étiquette sans texte (crème)
    "gen_prise":   (29, (146, 144, 136), True),  # détaillé : prises de courant (gris clair)
}
EDGE_GEN = {"gen_rouge": 0.010, "gen_cadre": 0.004, "gen_moteur": 0.008, "gen_panneau": 0.006, "gen_pot": 0.006,
            "gen_cadran": 0.003, "gen_prise": 0.003}
MATIERES_GEN = ("gen_rouge", "gen_cadre", "gen_moteur", "gen_panneau", "gen_pot")   # celles du modèle du jeu
BILAN_GEN = {}                          # triangles du modèle du jeu, par morceau (rempli par generateur)
# 19/12/2026 : générateur refait d'après celui du jeu (convoi_generateur.py) ; le joueur a choisi A (convoi.py le pose
# par défaut ; --generateur=B|C les autres) ; None : celui de la 0.6.1 ci-dessous (convoi.py --generateur=0.6.1)
GEN_STYLE = None


def configure_generateur(style):
    """--generateur=A|B|C : le générateur d'après celui du jeu (convoi_generateur.VERSIONS) ; ses matières en plus."""
    global GEN_STYLE, GEN_DIM
    import convoi_generateur as CG
    if style not in CG.VERSIONS:
        raise SystemExit("générateur inconnu : %s (%s)" % (style, ", ".join(CG.VERSIONS)))
    GEN_STYLE = style
    GEN_DIM = CG.DIM
    CATS_GEN.update(CG.CATS)
    EDGE_GEN.update(CG.EDGE)


def configure(v, travers=False, chargement=False):
    """chargement : « A », « B », « C », None (rien) ; False : inchangé."""
    global VARIANT, TRAVERS, CHARGEMENT
    if v not in VARIANTS:
        raise SystemExit("version M1000 inconnue : %s (A, B, C)" % v)
    VARIANT, TRAVERS = v, bool(travers)
    if chargement is not False:
        import convoi_chargement as CH
        if chargement is not None and chargement not in CH.ARRANGEMENTS:
            raise SystemExit("chargement inconnu : %s (%s)" % (chargement, ", ".join(CH.ARRANGEMENTS)))
        CHARGEMENT = chargement


def E(k=1.0):
    """Facteur d'accent de la version C (k : force de l'accent pour cette pièce)."""
    return 1.0 + (0.30 * k if VARIANT == "C" else 0.0)


def mv(dx=0.0, dy=0.0, dz=0.0):
    return lambda p: (p[0] + dx, p[1] + dy, p[2] + dz)


# ------------------------------------------------------------------ roues
def dual(g, xc, M=None, n_lo=12):
    """Paire jumelée centrée en x = xc (flanc extérieur visible des deux côtés : le même modèle sert à gauche et à
    droite). Jantes à la teinte neutre des trois livrées (les modèles de roue lisent la texture 0)."""
    from convoi_tracteur import tire
    import convoi_roues as CR
    if CR.ROUES:                    # 19/12/2026 : convoi.py --roues=A|B|C, les roues refaites (convoi_roues.py)
        tire = CR.tire
    kw = {"kind": "remorque"} if CR.ROUES else {"rim_mat": "jante", "hub_mat": "jante"}
    d = (TW + GAP) / 2
    tire(g, xc + d, TW, R, outer=(1,), n_lo=n_lo, M=M, **kw)
    tire(g, xc - d, TW, R, outer=(-1,), n_lo=n_lo, M=M, **kw)


def build_wheel(g):
    dual(g, 0.0)


def axle_line(g, M=None):
    """Une ligne d'essieux : paires jumelées extérieures, deux demi-essieux oscillants, leur pivot (matière neutre,
    comme les jantes)."""
    T = M or (lambda p: p)
    for s in (1, -1):
        dual(g, s * X_OUT, M=M)
    inner = X_OUT - TW - GAP / 2 - 0.01
    g.cyl(T((-inner, 0, 0)), T((inner, 0, 0)), 0.075, "acier2", n=12 if g.hi else 6, caps=(False, False))
    g.box(T((0, 0.22, 0)), (0.30, 0.16, 0.16), "jante", skip=("-y",))                # pivot d'oscillation
    if g.hi:
        for s in (1, -1):                                                              # paires intérieures (cachées)
            dual(g, s * 0.62, M=M)


def build_axle(g):
    axle_line(g)


# ------------------------------------------------------------------ col de cygne
def arm_top(z):
    """Dessus du bras en z : NECK_Y0 au nez, NECK_Y1 à la charnière (droit entre les deux)."""
    return NECK_Y0 + (NECK_Y1 - NECK_Y0) * (Z_FRONT - z) / (Z_FRONT - Z_HINGE)


def arm_bottom(z):
    """Dessous du bras en z : NECK_B0 sur la sellette (devant Z_FLAT), puis jusqu'à NECK_B1 à la charnière."""
    if z >= Z_FLAT:
        return NECK_B0
    return NECK_B0 + (NECK_B1 - NECK_B0) * (Z_FLAT - z) / (Z_FLAT - Z_HINGE)


def drop_profile():
    """Profil (z, y) de la descente, de l'arrière de la charnière au pied sur le tablier : dessus arrondi (épaule de
    centre SHOULDER, de 90° à SHOULDER_A), face arrière penchée de 63° jusqu'à l'avant du tablier (Z_DECK0, DECK_Y),
    face intérieure parallèle à DROP_T (0,55) devant : l'arche reste ouverte sous le bras (m14.jpg, m17.jpg).
    Rend (profil, A, B, n) : A haut et B bas de la face arrière, n sa normale vers l'arrière et le haut."""
    zc, yc, r = SHOULDER
    arc = [(zc + r * math.cos(math.radians(a)), yc + r * math.sin(math.radians(a)))
           for a in (90.0, 105.0, 120.0, 135.0, SHOULDER_A)]
    A, B = arc[-1], (Z_DECK0, DECK_Y)
    L = math.hypot(A[0] - B[0], A[1] - B[1])
    d = ((A[0] - B[0]) / L, (A[1] - B[1]) / L)              # de B vers A (vers l'avant et le haut)
    inward = (d[1], -d[0])                                  # vers l'avant et le bas : dans l'épaisseur
    B2 = (B[0] + DROP_T * inward[0], B[1] + DROP_T * inward[1])

    def inner_z(y):
        return B2[0] + (y - B2[1]) * d[0] / d[1]
    prof = [(Z_DECK0, DECK_B), (inner_z(DECK_B), DECK_B), (inner_z(NECK_B1), NECK_B1), (Z_HINGE, NECK_B1)] + arc + [B]
    return prof, A, B, (-inward[0], -inward[1])


def neck(g):
    """Col de cygne : bras étroit qui monte vers l'arrière, descente à épaule arrondie (arche ouverte dessous), vérins,
    escalier de 5 marches sur la face arrière, feux de gabarit, pivot. Les prismes gardent leur profil (« prisme ») pour
    le balayage en virage (neck_clearance)."""
    arm = [(Z_FRONT, NECK_B0), (Z_FRONT, NECK_Y0), (Z_HINGE, NECK_Y1), (Z_HINGE, NECK_B1), (Z_FLAT, NECK_B0)]
    P = g.prism_x(arm, -NECK_XA, NECK_XA, "camo", skip_edges=(2,), mats={1: "tole"}, bevel=0.03)
    P["prisme"] = (-NECK_XA, NECK_XA, arm)
    prof, A, B, n = drop_profile()
    P = g.prism_x(prof, -NECK_XD, NECK_XD, "camo", skip_edges=(len(prof) - 1,), bevel=0.03)
    P["prisme"] = (-NECK_XD, NECK_XD, prof)
    # escalier : 5 marches en tôle larmée sur la face arrière (de y 1,30 à 2,18), 1,12 de large (rampes à x ±0,55)
    for y in steps_y():
        z = face_z(y)
        g.box((0, y, z - 0.10), (0.56, 0.025, 0.12), "tole", bevel=0.008)
    # vérins sur les flancs de la descente (tige brillante en haut) : plus de 3,7 m du pivot, au-dessus du tablier
    for s in (1, -1):
        x = s * (NECK_XD + 0.10)
        g.cyl((x, DECK_Y + 0.02, Z_DECK0 + 0.18), (x, 1.95, Z_DECK0 + 0.62), 0.10 * E(0.5), "od2",
              n=12 if g.hi else 6)
        g.cyl((x, 1.95, Z_DECK0 + 0.62), (x, 2.27, Z_DECK0 + 0.78), 0.05, "acier", n=10 if g.hi else 5,
              caps=(False, True))
    if g.hi:
        g.cyl((0, KINGPIN_Y - 0.05, KINGPIN_Z), (0, KINGPIN_Y, KINGPIN_Z), 0.06, "acier", n=12)      # pivot
        g.box((0, KINGPIN_Y + 0.01, KINGPIN_Z), (0.58, 0.012, 0.52), "graisse")                     # plaque
    # feux de gabarit à l'avant du bras
    e = E(1.0)
    for s in (1, -1):
        g.box((s * (NECK_XA - 0.08), NECK_Y0 - 0.08, Z_FRONT + 0.01), (0.055 * e, 0.03 * e, 0.012), "ambre",
              bevel=0.004)


def steps_y():
    return [1.30 + k * 0.22 for k in range(5)]


def face_z(y):
    """z de la face arrière de la descente à la hauteur y."""
    _, A, B, _ = drop_profile()
    return B[0] + (y - B[1]) * (A[0] - B[0]) / (A[1] - B[1])


def garde_corps(g):
    """Garde-corps en haut de l'escalier (m14.jpg, m01.jpg) : un arceau de chaque côté du bras (x ±0,55), poteaux à
    z 3,75 et 4,55, lisse haute à Y_RAIL (3,17) et lisse intermédiaire ; la rampe de l'escalier descend de là le long
    de la face arrière, 0,85 au-dessus des marches."""
    t = 0.025 * E(0.6)
    n = 8 if g.hi else 4
    _, A, B, _ = drop_profile()
    y0 = steps_y()[0]
    for s in (1, -1):
        x = s * RAIL_X
        for z in (3.75, 4.55):
            g.cyl((x, arm_top(z) - 0.02, z), (x, Y_RAIL, z), t, "od2", n=n, caps=(False, False))
        g.cyl((x, Y_RAIL, 4.55 + t), (x, Y_RAIL, 3.75 - t), t, "od2", n=n)
        g.cyl((x, Y_RAIL - 0.32, 4.55), (x, Y_RAIL - 0.32, 3.75), t, "od2", n=n, caps=(False, False))
        # rampe de l'escalier : du haut du poteau arrière, au-dessus de l'épaule, puis le long de la face arrière
        path = [(x, Y_RAIL, 3.75), (x, Y_RAIL, A[0]), (x, y0 + 0.85, face_z(y0) - 0.10), (x, y0, face_z(y0) - 0.10)]
        for a, b in zip(path, path[1:]):
            g.cyl(a, b, t, "od2", n=n, caps=(False, False))


def col_T():
    """Repère posé sur le dessus du bras, au-dessus du pivot, penché comme lui (8°) : local (x, y, z) -> remorque ;
    y = 0 sur le dessus du bras (chargement C : le générateur à la place de la roue de secours)."""
    a = math.atan2(NECK_Y1 - NECK_Y0, Z_FRONT - Z_HINGE)
    ca, sa = math.cos(a), math.sin(a)
    oy, oz = arm_top(KINGPIN_Z), KINGPIN_Z
    return lambda p: (p[0], oy + p[1] * ca - p[2] * sa, oz + p[1] * sa + p[2] * ca)


# ------------------------------------------------------------------ tablier, arrière
def deck(g):
    """Tablier (R5, m14.jpg) : flanc haut de 0,20 (0,90 à 1,10), dessus en tôle larmée ; dessous sombre en retrait
    (x ±1,33, 0,80 à 0,90) ; deux longerons ; poches de ridelles, anneaux d'arrimage, feux latéraux ; lignes d'essieux
    2 et 4 (fixes)."""
    zc, hz = (Z_DECK0 + Z_REAR) / 2, (Z_DECK0 - Z_REAR) / 2
    g.box((0, (DECK_Y + 0.90) / 2, zc), (HALF, (DECK_Y - 0.90) / 2, hz), "camo", skip=("-y",),
          mats={"+y": "tole"}, bevel=0.03)
    # sous le tablier, peu vus par la caméra du jeu : moins de texels (poids des îles d'uv en %, convoi_commun.unwrap)
    g.box((0, (0.90 + DECK_B) / 2, zc), (1.33, (0.90 - DECK_B) / 2, hz - 0.04), "od2", skip=("-y", "+y"))["uvk"] = 60
    for s in (1, -1):
        g.box((s * 0.52, 0.64, zc - 0.10), (0.12, 0.16, hz - 0.40), "od2", skip=("-y",))["uvk"] = 35
    if g.hi:
        n = 11
        for k in range(n):
            z = Z_DECK0 - 0.45 - k * (Z_DECK0 - Z_REAR - 0.9) / (n - 1)
            for s in (1, -1):
                g.box((s * (HALF + 0.015), DECK_Y - 0.10, z), (0.015, 0.07, 0.06), "od2", bevel=0.004)
                g.cyl((s * (HALF - 0.04), DECK_Y + 0.004, z - 0.12), (s * (HALF - 0.04), DECK_Y + 0.004, z + 0.12),
                      0.018, "acier2", n=6)
        for s in (1, -1):                                                 # feux de gabarit latéraux
            for z in (Z_DECK0 - 0.2, -2.7, Z_REAR + 0.4):
                g.box((s * (HALF + 0.004), DECK_Y - 0.06, z), (0.003, 0.02, 0.04), "ambre")
    for z in STATIC_AXLES + (() if ANIME else (Z_ANIME,)):              # lignes fixes (plan B seulement)
        axle_line(g, M=mv(0, R, z))


def ramp_M(p):
    """Penche une rampe construite debout (de y DECK_Y à DECK_Y + RAMP_H, son épaisseur le long de z) de RAMP_TILT
    autour de sa charnière (y DECK_Y, z RAMP_Z ; axe x) : positif, le haut vers l'arrière ; négatif, vers l'avant.
    16/12/2026 : une vraie rotation (avant, le terme en z de y avait le mauvais signe : rampes un peu cisaillées)."""
    t = math.radians(RAMP_TILT)
    dy, dz = p[1] - DECK_Y, p[2] - RAMP_Z
    return (p[0], DECK_Y + dy * math.cos(t) + dz * math.sin(t), RAMP_Z + dz * math.cos(t) - dy * math.sin(t))


def charniere_rampes():
    """Axe des charnières des rampes (repère du script) : (y, z), axe x ; RAMP_TILT est l'angle des rampes relevées.
    Leurs faces portent « rampe » (1 gauche, 2 droite ; convoi_commun.make_object : attribut de face « kv_rampe »),
    comme les portes du M1070 (« porte ») ; 0.6.1 : l'os de chaque rampe est sur cet axe, à x 0 (convoi.export_rampe :
    offset des deux pièces 0,0 1,10 -7,98, sans dépendre de RAMP_X)."""
    return DECK_Y, RAMP_Z


def _rampe(g, s):
    """Une rampe relevée (côté s : 1 gauche, -1 droite), V2 « plaque ajourée » : plaque, deux longerons effilés,
    ressort au dos du longeron extérieur ; détaillé : les fentes (cuites). Rend ses pièces."""
    n0 = len(g.parts)
    h, hw, sw = RAMP_H, RAMP_W / 2, RAMP_SW
    x = s * RAMP_X
    d0, d1 = RAMP_D
    yb, yt = DECK_Y, DECK_Y + h
    # plaque entre les longerons (ses chants de côté sont contre eux)
    g.box((x, DECK_Y + h / 2, RAMP_Z), (hw - 2 * sw, h / 2, RAMP_T), "camo", skip=("+x", "-x"), M=ramp_M,
          bevel=0.008)
    # longerons effilés : profonds de 2 d0 au pied, de 2 d1 en haut, bouts fermés
    for dx in (-(hw - sw), hw - sw):
        xa, xb = x + dx - sw, x + dx + sw
        Q = {"bas": [(xa, yb, RAMP_Z - d0), (xb, yb, RAMP_Z - d0), (xb, yb, RAMP_Z + d0), (xa, yb, RAMP_Z + d0)],
             "haut": [(xa, yt, RAMP_Z - d1), (xb, yt, RAMP_Z - d1), (xb, yt, RAMP_Z + d1), (xa, yt, RAMP_Z + d1)]}
        P = g.part(0.012)
        B, T = [ramp_M(q) for q in Q["bas"]], [ramp_M(q) for q in Q["haut"]]
        c = C.mul(C.add(C.add(B[0], B[2]), C.add(T[0], T[2])), 0.25)
        for i in range(4):
            j = (i + 1) % 4
            q = [B[i], B[j], T[j], T[i]]
            m = C.mul(C.add(C.add(q[0], q[1]), C.add(q[2], q[3])), 0.25)
            g.face(P, q, C.sub(m, c), "camo")
        g.face(P, B, C.sub(C.mul(C.add(B[0], B[2]), 0.5), c), "camo")
        g.face(P, T, C.sub(C.mul(C.add(T[0], T[2]), 0.5), c), "camo")
    # ressort d'assistance (m14.jpg) : tube d'acier sombre derrière le longeron extérieur, du pied à mi-hauteur ; son
    # côté extérieur 5 mm en deçà de celui du longeron (il ne sort pas de la boîte physique, RAMP_BOX)
    u0, u1, ec, rr = RESSORT
    xo = x + s * (hw - rr - 0.005)

    def axe(u):                                      # axe du ressort à la hauteur u, derrière le longeron
        return ramp_M((xo, yb + u, RAMP_Z - (d0 + (d1 - d0) * u / h) - ec))
    g.cyl(axe(u0), axe(u1), rr, "acier2", n=12 if g.hi else 6)
    if g.hi:
        # fentes : colonne au milieu de la plaque, des deux faces (cuites dans la texture : « trou », sombre)
        nf, uc0, pas, fx, fy = FENTES
        for k in range(nf):
            yc = yb + uc0 + k * pas
            for w, o in ((RAMP_T + 0.002, 1), (-(RAMP_T + 0.002), -1)):
                q = [ramp_M((x + a, yc + b, RAMP_Z + w)) for a, b in ((-fx, -fy), (fx, -fy), (fx, fy), (-fx, fy))]
                g.quad(q, C.sub(ramp_M((x, yc, RAMP_Z + 2 * w)), ramp_M((x, yc, RAMP_Z))), "trou")
    for P in g.parts[n0:]:
        P["rampe"] = 1 if s > 0 else 2
    return g.parts[n0:]


def rear(g):
    """Barre de feux, plaque OVERSIZE LOAD, rampes relevées V2 « plaque ajourée » (16/12/2026, voir RAMP_TILT),
    penchées de 7° vers l'avant, tubes de charnière (fixes), planches rayées rouge et blanc fixes en bas du tablier,
    aux coins arrière (r01.jpg : elles marquent la fin de la remorque, rampes relevées ou baissées)."""
    e = E(1.0)
    g.box((0, 0.70, Z_REAR + 0.05), (1.60, 0.10, 0.05), "od2", bevel=0.015)
    for s in (1, -1):
        side = "L" if s > 0 else "R"
        g.box((s * 1.36, 0.70, Z_REAR - 0.004), (0.08 * e, 0.045 * e, 0.01), "feu", zones={"-z": "tail_" + side})
        g.box((s * 1.18, 0.70, Z_REAR - 0.004), (0.06 * e, 0.045 * e, 0.01), "feu", zones={"-z": "stop_" + side})
    g.box((0, 0.96, Z_REAR - 0.02), (0.62 * e, 0.09 * e, 0.012), "jaune", bevel=0.004)
    hw = RAMP_W / 2
    bx, bw, by, bh, bt = BANDES
    for s in (1, -1):
        x = s * RAMP_X
        _rampe(g, s)
        # tube de charnière (fixe : il reste quand la rampe tourne)
        g.cyl((x - s * (hw + 0.03), DECK_Y, RAMP_Z), (x + s * (hw - 0.05), DECK_Y, RAMP_Z), 0.05, "od2",
              n=10 if g.hi else 5)
        # planche rayée fixe sur la face arrière du tablier (bandes obliques de la matière « bandes »)
        g.box((s * bx, by, Z_REAR - bt), (bw, bh, bt), "bandes", skip=("+z",),
              mats={"+x": "od2", "-x": "od2", "+y": "od2", "-y": "od2"}, bevel=0.004)


def controle_rampes():
    """Boîte (repère du script) des pièces marquées « rampe » du modèle du jeu (rampes relevées) et écart à RAMP_BOX
    (> 0 : dedans, d'au moins cela). Rend {boite, dans_RAMP_BOX, marge, triangles}."""
    g = C.Geo(False)
    rear(g)
    pts = [p for P in g.parts if P.get("rampe") for f in P["faces"] for p in f[0]]
    bb = [(min(p[i] for p in pts), max(p[i] for p in pts)) for i in range(3)]
    marge = min(min(bb[i][0] - RAMP_BOX[i][0], RAMP_BOX[i][1] - bb[i][1]) for i in range(3))
    sans_ressort = [p for P in g.parts if P.get("rampe") for f, mat, _ in P["faces"] if mat != "acier2" for p in f]
    bz = (min(p[2] for p in sans_ressort), max(p[2] for p in sans_ressort))
    return {"boite": [[round(a, 3), round(b, 3)] for a, b in bb], "z_sans_ressorts": [round(v, 3) for v in bz],
            "dans_RAMP_BOX": marge >= -1e-6, "marge": round(marge, 3),
            "triangles": sum(len(f[0]) - 2 for P in g.parts if P.get("rampe") for f in P["faces"]),
            "triangles_arriere": g.tris()}


def moyeux(g):
    """Moyeux sombres (16/12/2026, voir MOYEU) : à chaque ligne portée par une roue physique (LIGNES_PHYS), deux
    tambours (fermés côté roue ; détaillé : le moyeu en saillie, pour la cuisson) et le corps d'essieu à l'axe du tube
    du modèle (mêmes 6 côtés, même phase). Chaque pièce porte « moyeu » = la roue physique qui la cache."""
    import convoi_roues as CR
    t0 = g.tris()
    r, x0, x1 = MOYEU
    if CR.creuses():                # 19/12/2026 : jante creuse : le tambour s'arrête 1 cm derrière son fond
        x1 = min(x1, X_OUT + (TW + GAP) / 2 + CR.fond("remorque", TW) - 0.01)
    roues = {z: w for w, (_, z, _, _) in PHYS.items()}
    for i in LIGNES_PHYS:
        z = Z_AXLES[i]
        roue = roues[z]
        for s in (1, -1):
            P = g.cyl((s * x0, R, z), (s * x1, R, z), r, "tambour", n=24 if g.hi else 8, caps=(False, True))
            P["moyeu"], P["uvk"] = roue, UVK_T[0]
            if g.hi:
                P = g.cyl((s * x1, R, z), (s * (x1 + MOYEU_HUB), R, z), r * 0.5, "tambour", n=16)
                P["moyeu"], P["uvk"] = roue, UVK_T[0]
        P = g.cyl((-(x0 + 0.05), R, z), (x0 + 0.05, R, z), ESSIEU_R, "tambour", n=6, caps=(False, False))
        P["moyeu"], P["uvk"] = roue, UVK_T[1]
    if not g.hi:
        MOYEUX.clear()
        MOYEUX["remorque"] = g.tris() - t0
        MOYEUX["pieces"] = [(q["moyeu"], [v for f in q["faces"] for v in f[0]]) for q in g.parts if "moyeu" in q]
        MOYEUX["faces"] = [(q["moyeu"], [f[0] for f in q["faces"]]) for q in g.parts if "moyeu" in q]


# ------------------------------------------------------------------ chargement
def half_b():
    """Triangles de la moitié B dans le repère de la remorque : [(3 points, 3 uv du .x)] ; en long, la coupe (les
    bobines) regarde la gauche (+X) comme sur l'ancienne remorque ; en travers, elle regarde l'avant."""
    from lecture_modeles import read_x
    import convoi_remorque as RE
    v, f, n, nf, uv = read_x(RE.DEMI_B)
    xs = [p[0] for p in v]; zs = [p[2] for p in v]; ymin = min(p[1] for p in v)
    xc = (min(xs) + max(xs)) / 2; zc = (min(zs) + max(zs)) / 2
    if TRAVERS:
        def T(p):
            return (p[0] - xc, p[1] - ymin + HB_Y0, (p[2] - zc) + HB_ZT)
    else:
        def T(p):
            return (p[2] - zc, p[1] - ymin + HB_Y0, -(p[0] - xc) + HB_Z)
    V = [T(p) for p in v]
    tris = []
    for face in f:
        for k in range(1, len(face) - 1):
            ids = (face[0], face[k], face[k + 1])
            tris.append((tuple(V[i] for i in ids), tuple(uv[i] for i in ids)))
    return tris


def chains(g, hb):
    """Cales sous la moitié B, quatre chaînes par-dessus, tendeurs aux points d'arrimage."""
    import convoi_remorque as RE
    hw = 0.022 * E(1.0)
    ya = DECK_Y + 0.04
    if not TRAVERS:
        for dz in (-2.1, -0.2, 1.9):
            g.box((0, DECK_Y + 0.07, HB_Z + dz), (0.92, 0.07, 0.14), "cale", skip=("-y",))
        for dz in (-2.0, -0.7, 0.8, 2.1):
            z = HB_Z + dz
            path = RE.chain_path(hb, z, a=(HALF - 0.06, ya), b=(-HALF + 0.06, ya), maxpts=10 if not g.hi else 40)
            g.ribbon(path, hw, (0, 0, 1), "chaine", (0, 2.0, z))
            for s in (1, -1):
                g.box((s * (HALF - 0.05), ya + 0.06, z), (0.035, 0.08, 0.035), "acier2", skip=("-y",))
        return
    # en travers : cales le long du tablier, chaînes de l'avant à l'arrière (coupe par des plans x = constante)
    for dx in (-1.0, 0.0, 1.0):
        g.box((dx, DECK_Y + 0.07, HB_ZT), (0.14, 0.07, 1.30), "cale", skip=("-y",))
    sw = [(tuple((p[2], p[1], p[0]) for p in P3), U) for P3, U in hb]       # repère échangé x <-> z
    for x in (-1.10, -0.40, 0.40, 1.10):
        za, zb = HB_ZT + 2.05, HB_ZT - 2.05
        path = RE.chain_path(sw, x, a=(za, ya), b=(zb, ya), maxpts=10 if not g.hi else 40)
        path = [(q[2], q[1], q[0]) for q in path]
        g.ribbon(path, hw, (1, 0, 0), "chaine", (x, 2.0, HB_ZT))
        for z in (za, zb):
            g.box((x, ya + 0.06, z), (0.035, 0.08, 0.035), "acier2", skip=("-y",))


def cargo(g):
    """14/12/2026 : le chargement d'objets du jeu (convoi_chargement.py) à la place de la cage et de la roue du col."""
    if CHARGEMENT:
        import convoi_chargement as CH
        CH.build(g, CHARGEMENT, deck_y=DECK_Y, half=HALF, col=col_T())


# ------------------------------------------------------------------ générateur du plateau (0.6.1)
def generateur(g):
    """0.6.1 : le générateur rouge du plateau (voir GENERATEUR), dans le repère de la remorque, le milieu de son pied
    en GEN. Long côté en travers (x) ; moteur à droite (-x) avec son lanceur au bout, alternateur à gauche (+x), panneau
    de commande vers les rampes (-z), pot d'échappement vers les caisses (+z), réservoir sur le dessus.
    Modèle du jeu (environ 216 triangles) : tubes carrés de demi-côtés différents (montants 0,017, patins et longerons
    du haut 0,019, traverses 0,015) : aucune face de l'un dans le plan d'une face de l'autre (pas de scintillement aux
    coins) ; ni dessous ni faces cachées contre une autre pièce ; le pied des patins à y = DECK_Y (leur dessous n'est
    pas fait : rien dans le plan du plateau). Détaillé (pour la cuisson) : tubes ronds, bord serti du réservoir, jauge,
    étiquette sans texte, bouchon à col, ailettes de culasse et bougie, lanceur à bossage, ouïes et poignée, filtre à
    nervures, pot ajouré, ouïes et tirants de l'alternateur, prises, voltmètre, disjoncteur, interrupteur, borne de
    terre. Toutes ses pièces portent « piece » = 1 (convoi.py les sépare de la caisse après la cuisson)."""
    ox, oy, oz = GEN

    def T(p):
        return (ox + p[0], oy + p[1], oz + p[2])
    hi = g.hi
    n0, t0 = len(g.parts), g.tris()
    if GEN_STYLE:
        import convoi_generateur as CG
        bil = CG.build(g, T, GEN_STYLE)
        for P in g.parts[n0:]:
            P["piece"] = 1
        if not hi:
            BILAN_GEN.clear()
            BILAN_GEN.update(bil, total=g.tris() - t0)
        return
    SX, SZ, H = 0.342, 0.222, GEN_DIM[1]        # axes des montants ; hauteur hors tout
    TP, TR, TZ = 0.017, 0.019, 0.015            # demi-côtés : montants, patins et longerons, traverses
    bil = {}
    t = g.tris()
    # cadre tubulaire noir : deux patins, deux longerons du haut (les poignées), quatre montants, deux traverses
    if not hi:
        for s in (1, -1):
            g.box(T((0, TR, s * SZ)), (SX + TR, TR, TR), "gen_cadre", skip=("-y",))
            g.box(T((0, H - TR, s * SZ)), (SX + TR, TR, TR), "gen_cadre", skip=("-y",))
            for sx in (1, -1):
                g.box(T((sx * SX, H / 2, s * SZ)), (TP, H / 2 - 2 * TR, TP), "gen_cadre", skip=("+y", "-y"))
            g.box(T((s * SX, H - TR, 0)), (TZ, TZ, SZ - TR), "gen_cadre", skip=("-y", "+z", "-z"))
    else:
        for s in (1, -1):
            for y in (TR, H - TR):
                g.cyl(T((-(SX + TR), y, s * SZ)), T((SX + TR, y, s * SZ)), 0.0175, "gen_cadre", n=16)
            for sx in (1, -1):
                g.cyl(T((sx * SX, TR, s * SZ)), T((sx * SX, H - TR, s * SZ)), 0.0165, "gen_cadre", n=16,
                      caps=(False, False))
            g.cyl(T((s * SX, H - TR, -SZ)), T((s * SX, H - TR, SZ)), 0.0145, "gen_cadre", n=16, caps=(False, False))
    bil["cadre"] = g.tris() - t
    # plaque de fond entre les patins (le moteur et l'alternateur y sont boulonnés) : son dessus seulement
    t = g.tris()
    g.box(T((0, 0.026, 0)), (SX - TP, 0.004, SZ - TR + 0.002), "gen_cadre", skip=("-y", "+x", "-x", "+z", "-z"),
          bevel=0.0)
    bil["plaque"] = g.tris() - t
    # réservoir rouge : prisme en travers, arêtes du dessus chanfreinées
    t = g.tris()
    tk = [(-0.185, 0.455), (0.185, 0.455), (0.185, 0.565), (0.145, 0.612), (-0.145, 0.612), (-0.185, 0.565)]
    g.prism_x([(oz + z, oy + y) for z, y in tk], ox - 0.29, ox + 0.29, "gen_rouge", skip_edges=(0,), bevel=0.015)
    if hi:
        g.prism_x([(oz + z, oy + y) for z, y in ((-0.19, 0.455), (0.19, 0.455), (0.19, 0.469), (-0.19, 0.469))],
                  ox - 0.295, ox + 0.295, "gen_rouge", skip_edges=(0,), bevel=0.003)            # bord serti
        g.cyl(T((0.10, 0.606, -0.05)), T((0.10, 0.617, -0.05)), 0.034, "gen_cadre", n=24)       # jauge : bague
        g.cyl(T((0.10, 0.617, -0.05)), T((0.10, 0.619, -0.05)), 0.026, "gen_cadran", n=24)      # cadran
        g.box(T((0.10, 0.6195, -0.042)), (0.003, 0.0008, 0.014), "gen_rouge", bevel=0.0)          # aiguille
        g.box(T((0.03, 0.515, -0.1865)), (0.090, 0.030, 0.0015), "gen_cadran", bevel=0.0)          # étiquette
        g.box(T((0.03, 0.536, -0.1869)), (0.090, 0.009, 0.0019), "gen_cadre", bevel=0.0)          # son bandeau
    bil["reservoir"] = g.tris() - t
    # bouchon du réservoir (au-dessus du moteur)
    t = g.tris()
    if not hi:
        g.cyl(T((-0.14, 0.612, 0.03)), T((-0.14, 0.648, 0.03)), 0.042, "gen_cadre", n=6, caps=(False, True))
    else:
        g.cyl(T((-0.14, 0.604, 0.03)), T((-0.14, 0.618, 0.03)), 0.047, "gen_cadre", n=24)       # col
        g.cyl(T((-0.14, 0.618, 0.03)), T((-0.14, 0.646, 0.03)), 0.039, "gen_cadre", n=24, bevel=0.006)
    bil["bouchon"] = g.tris() - t
    # moteur gris : carter, culasse (à ailettes), lanceur rouge au bout, filtre à air noir (arrière), pot (avant)
    t = g.tris()
    g.box(T((-0.155, 0.150, 0.0)), (0.130, 0.120, 0.135), "gen_moteur", skip=("-y",), bevel=0.012)
    if not hi:
        g.box(T((-0.150, 0.335, -0.01)), (0.080, 0.065, 0.095), "gen_moteur", skip=("-y",))
        g.cyl(T((-0.285, 0.165, 0.0)), T((-0.312, 0.165, 0.0)), 0.105, "gen_rouge", n=8, caps=(False, True))
    else:
        g.box(T((-0.150, 0.335, -0.01)), (0.055, 0.065, 0.070), "gen_moteur", skip=("-y",), bevel=0.006)
        for k in range(6):                                                                      # ailettes
            g.box(T((-0.150, 0.282 + k * 0.022, -0.01)), (0.078, 0.004, 0.093), "gen_moteur", bevel=0.002)
        g.cyl(T((-0.150, 0.398, 0.04)), T((-0.150, 0.428, 0.065)), 0.012, "gen_cadre", n=12)    # bougie, capuchon
        g.cyl(T((-0.285, 0.165, 0.0)), T((-0.307, 0.165, 0.0)), 0.100, "gen_rouge", n=32, bevel=0.006)
        g.cyl(T((-0.307, 0.165, 0.0)), T((-0.313, 0.165, 0.0)), 0.058, "gen_rouge", n=24, bevel=0.003)
        for k in range(12):                                                                     # ouïes
            a = 2 * math.pi * (k + 0.5) / 12
            g.box(T((-0.3075, 0.165 + 0.080 * math.cos(a), 0.080 * math.sin(a))), (0.0008, 0.007, 0.007), "trou",
                  bevel=0.0)
        g.box(T((-0.318, 0.165, 0.0)), (0.005, 0.012, 0.050), "gen_cadre", bevel=0.004)          # poignée en T
    g.box(T((-0.150, 0.330, -0.140)), (0.065, 0.055, 0.035), "gen_cadre", skip=("-y", "+z"), bevel=0.008)
    g.box(T((-0.150, 0.330, 0.125)), (0.075, 0.045, 0.040), "gen_pot", skip=("-y", "-z"), bevel=0.008)
    if hi:
        for k in range(3):                                                                      # nervures du filtre
            g.box(T((-0.150, 0.305 + k * 0.025, -0.1755)), (0.060, 0.004, 0.0012), "gen_cadre", bevel=0.0)
        for i in range(4):                                                                      # pot ajouré
            for j in range(2):
                g.box(T((-0.204 + i * 0.036, 0.315 + j * 0.030, 0.1655)), (0.008, 0.006, 0.0008), "trou", bevel=0.0)
        g.cyl(T((-0.20, 0.300, 0.165)), T((-0.20, 0.300, 0.190)), 0.012, "gen_pot", n=12)      # sortie du pot
    bil["moteur"] = g.tris() - t
    # alternateur rouge (cylindre en travers, contre le carter), fermé aux deux bouts
    t = g.tris()
    if not hi:
        g.cyl(T((-0.030, 0.175, 0.0)), T((0.275, 0.175, 0.0)), 0.140, "gen_rouge", n=8)
    else:
        g.cyl(T((-0.030, 0.175, 0.0)), T((0.262, 0.175, 0.0)), 0.135, "gen_rouge", n=32, bevel=0.0)
        g.cyl(T((0.262, 0.175, 0.0)), T((0.275, 0.175, 0.0)), 0.127, "gen_rouge", n=32, bevel=0.004)  # flasque
        for k in range(10):                                                                     # ouïes du flasque
            a = 2 * math.pi * (k + 0.5) / 10
            g.box(T((0.2755, 0.175 + 0.075 * math.cos(a), 0.075 * math.sin(a))), (0.0008, 0.010, 0.010), "trou",
                  bevel=0.0)
        for k in range(4):                                                                      # tirants
            a = 2 * math.pi * (k + 0.5) / 4
            g.cyl(T((0.270, 0.175 + 0.108 * math.cos(a), 0.108 * math.sin(a))),
                  T((0.281, 0.175 + 0.108 * math.cos(a), 0.108 * math.sin(a))), 0.008, "acier", n=8)
    bil["alternateur"] = g.tris() - t
    # panneau de commande : boîtier sombre contre l'alternateur, sa face tournée vers les rampes (-z)
    t = g.tris()
    g.box(T((0.140, 0.265, -0.155)), (0.115, 0.125, 0.040), "gen_panneau", skip=("-y",), bevel=0.006)
    if hi:
        zf = -0.195
        for x in (0.075, 0.165):                                                                # deux prises
            g.cyl(T((x, 0.200, zf)), T((x, 0.200, zf - 0.006)), 0.030, "gen_prise", n=20, bevel=0.002)
            for dx in (-0.009, 0.009):
                g.box(T((x + dx, 0.204, zf - 0.0065)), (0.0018, 0.008, 0.0008), "trou", bevel=0.0)
            g.box(T((x, 0.188, zf - 0.0065)), (0.003, 0.003, 0.0008), "trou", bevel=0.0)
        g.cyl(T((0.200, 0.330, zf)), T((0.200, 0.330, zf - 0.005)), 0.031, "gen_cadre", n=20)   # voltmètre
        g.cyl(T((0.200, 0.330, zf - 0.005)), T((0.200, 0.330, zf - 0.006)), 0.024, "gen_cadran", n=20)
        g.box(T((0.205, 0.336, zf - 0.0065)), (0.010, 0.0012, 0.0005), "gen_rouge", bevel=0.0)    # aiguille
        g.box(T((0.235, 0.200, zf - 0.006)), (0.012, 0.020, 0.006), "gen_cadre", bevel=0.002)      # disjoncteur
        g.box(T((0.070, 0.330, zf - 0.006)), (0.013, 0.019, 0.006), "gen_rouge", bevel=0.002)      # interrupteur
        g.cyl(T((0.125, 0.330, zf)), T((0.125, 0.330, zf - 0.010)), 0.008, "acier", n=10)        # borne de terre
    bil["panneau"] = g.tris() - t
    for P in g.parts[n0:]:
        P["piece"] = 1
    if not hi:
        BILAN_GEN.clear()
        BILAN_GEN.update(bil, total=g.tris() - t0)


def generateur_boite(hi=False):
    """Boîte du générateur (repère de la remorque) : [(min, max)] en x, y, z ; et sa Geo."""
    g = C.Geo(hi)
    generateur(g)
    pts = [p for P in g.parts for f in P["faces"] for p in f[0]]
    return [(min(p[i] for p in pts), max(p[i] for p in pts)) for i in range(3)], g


def _points(parts, n=6):
    """Sommets des faces et points d'une grille n x n sur chaque face (quadrilatères ; centre et rayons ailleurs)."""
    import numpy as np
    out = []
    for P in parts:
        for f in P["faces"]:
            q = np.array(f[0], float)
            out.append(q)
            if len(q) == 4:
                s = np.linspace(0, 1, n)
                a, b = np.meshgrid(s, s)
                a, b = a.ravel()[:, None], b.ravel()[:, None]
                out.append((1 - a) * (1 - b) * q[0] + a * (1 - b) * q[1] + a * b * q[2] + (1 - a) * b * q[3])
            else:
                c = q.mean(0)
                out.append(c[None] + (q - c[None]) * 0.5)
                out.append(c[None])
    return np.concatenate(out) if out else np.zeros((0, 3))


def _ecart(pts, box):
    """Distance de chaque point à la boîte (0 dedans)."""
    import numpy as np
    lo = np.array([b[0] for b in box]); hi = np.array([b[1] for b in box])
    return np.linalg.norm(np.maximum(np.maximum(lo - pts, 0.0), pts - hi), axis=1)


def controle_generateur(pas=1.0, marge=0.10):
    """0.6.1 : place du générateur (GEN) contre ce qui l'entoure sur le plateau, modèle du jeu et détaillé : posé sur le
    dessus du plateau, dans ses bords ; écart au chargement (CHARGEMENT : objets, chaînes, tendeurs) ; écart aux rampes
    relevées, baissées et à chaque pose entre les deux (rampes_anim.tourner, de 0 à ANGLE_JEU par pas degrés : les
    deux rampes, longerons, plaques, ressorts) ; écart aux pièces fixes de l'arrière (tubes de charnière, barre de
    feux, plaque, planches rayées). Points pris sur les faces (grille), distance à la boîte du générateur. Rend
    {boite_jeu, boite_detail, chargement, rampes, arriere_fixe, ecarts} ; un écart sous marge est noté."""
    import numpy as np
    import rampes_anim as RA
    out, ecarts = {}, []
    boxes = {}
    for hi in (False, True):
        box, _ = generateur_boite(hi)
        boxes[hi] = box
        out["boite_detail" if hi else "boite_jeu"] = [[round(a, 4), round(b, 4)] for a, b in box]
    bj, bd = boxes[False], boxes[True]
    if abs(bj[1][0] - DECK_Y) > 1e-6:
        ecarts.append("pied du générateur à y %.4f, pas sur le plateau (%.2f)" % (bj[1][0], DECK_Y))
    if bd[1][0] < DECK_Y - 1e-6:
        ecarts.append("détaillé sous le dessus du plateau (y %.4f)" % bd[1][0])
    tout = [(min(bj[i][0], bd[i][0]), max(bj[i][1], bd[i][1])) for i in range(3)]
    if tout[0][0] < -HALF or tout[0][1] > HALF or tout[2][0] < Z_REAR or tout[2][1] > Z_DECK0:
        ecarts.append("générateur hors du plateau : %s" % tout)
    dims = [round(tout[i][1] - tout[i][0], 3) for i in range(3)]
    out["dimensions_hors_tout"] = dims
    # chargement : modèle du jeu et détaillé (poignées, coins), chaînes par-dessus
    ch = {}
    if CHARGEMENT:
        import convoi_chargement as CH
        pts = []
        for hi in (False, True):
            gc = C.Geo(hi)
            CH.build(gc, CHARGEMENT, DECK_Y, HALF, col=None)
            pts.append(_points(gc.parts))
        pts = np.concatenate(pts)
        d = _ecart(pts, tout)
        k = int(d.argmin())
        dos = float(pts[:, 2].min())
        ch = {"chargement": CHARGEMENT, "ecart_min": round(float(d.min()), 3),
              "point_le_plus_proche": [round(float(v), 3) for v in pts[k]], "dos_du_chargement_z": round(dos, 3),
              "vide_en_z": round(dos - tout[2][1], 3)}
        if d.min() < marge:
            ecarts.append("chargement à %.3f du générateur" % d.min())
    out["chargement"] = ch
    # rampes : relevées (0°), baissées (ANGLE_JEU), et chaque pose de l'animation entre les deux
    for hi in (False, True):
        gr = C.Geo(hi)
        rear(gr)
        ram = _points([P for P in gr.parts if P.get("rampe")])
        fix = _points([P for P in gr.parts if not P.get("rampe")])
        h = charniere_rampes()
        best = (9.0, 0.0, None)
        for a in list(np.arange(0.0, RA.ANGLE_JEU, pas)) + [RA.ANGLE_JEU]:
            p = np.array([RA.tourner(q, a, h) for q in ram])
            d = _ecart(p, tout)
            if d.min() < best[0]:
                best = (float(d.min()), float(a), p[int(d.argmin())])
        relev = ram
        cle = "detail" if hi else "jeu"
        out.setdefault("rampes", {})[cle] = {
            "ecart_min": round(best[0], 3), "a_l_angle": round(best[1], 2),
            "point_le_plus_proche": [round(float(v), 3) for v in best[2]],
            "relevees_z_avant": round(float(relev[:, 2].max()), 3),
            "x_interieur": round(float(np.abs(relev[:, 0]).min()), 3),
            "vide_en_z_relevees": round(tout[2][0] - float(relev[:, 2].max()), 3),
            "vide_en_x": round(float(np.abs(relev[:, 0]).min()) - max(abs(tout[0][0]), abs(tout[0][1])), 3)}
        dfix = _ecart(fix, tout)
        out.setdefault("arriere_fixe", {})[cle] = {"ecart_min": round(float(dfix.min()), 3),
                                                    "point_le_plus_proche": [round(float(v), 3)
                                                                             for v in fix[int(dfix.argmin())]]}
        if best[0] < marge:
            ecarts.append("rampe (%s) à %.3f du générateur à %.1f°" % (cle, best[0], best[1]))
        if dfix.min() < marge:
            ecarts.append("arrière fixe (%s) à %.3f du générateur" % (cle, dfix.min()))
    out["offset"] = list(GEN)
    out["ecarts"] = ecarts
    return out


def build_body(g, hb=None):
    import convoi_equipement as EQ
    EQ.vider(g, "r.")
    neck(g)
    garde_corps(g)
    deck(g)
    moyeux(g)                 # 16/12/2026 : ce qui reste quand les pneus sont démontés (0.6.0)
    rear(g)
    EQ.remorque(g)            # 19/12/2026 : l'équipement (convoi.py --equipement=A|B|C ; rien par défaut)
    if hb is None:
        hb = half_b()
    chains(g, hb)
    cargo(g)
    if GENERATEUR:
        generateur(g)         # 0.6.1 : le générateur rouge (faces « piece » : pièce KV_CargoGenerator)


def build_decals(g):
    """Pochoirs : OVERSIZE LOAD sur la plaque (lue de l'arrière), U.S. ARMY sur les flancs du bras du col, numéros
    d'unité sur la barre arrière. Ni marque ni logo."""
    e = E(1.0)
    g.text("OVERSIZE LOAD", (0.55 * e, 1.005 + 0.04 * (e - 1), Z_REAR - 0.033), (-1, 0, 0), (0, -1, 0), 0.095 * e,
           (0, 0, -1), "pochoir")
    for s in (1, -1):
        z0 = 6.05 if s > 0 else 4.60                                     # lu de gauche à droite des deux côtés
        A = (s * (NECK_XA + 0.001), arm_top(z0 if s > 0 else z0 + 0.85) - 0.06, z0)
        g.text("U.S. ARMY", A, (0, 0, -s), (0, -1, 0), 0.11, (s, 0, 0), "pochoir_clair")
    g.text("3-69", (0.95, 0.76, Z_REAR - 0.001), (-1, 0, 0), (0, -1, 0), 0.07, (0, 0, -1), "pochoir_clair")
    g.text("HQ 12", (-0.70, 0.76, Z_REAR - 0.001), (-1, 0, 0), (0, -1, 0), 0.07, (0, 0, -1), "pochoir_clair")


# ------------------------------------------------------------------ contrôle du col en virage
def _neck_solids():
    """Le col et ce qu'il porte, en solides prismatiques le long de x : [(x0, x1, profil (z, y))]. Un prisme garde son
    profil exact (« prisme », même concave : l'arche) ; une boîte ou un cylindre, l'enveloppe convexe de sa projection
    (z, y) (un cylindre penché dans un plan x = constante : un peu plus gros que lui)."""
    import convoi_remorque as RE
    gn = C.Geo(False)
    neck(gn)
    garde_corps(gn)
    if CHARGEMENT:
        import convoi_chargement as CH
        CH.sur_le_col(gn, CHARGEMENT, col_T())
    out = []
    for P in gn.parts:
        if "prisme" in P:
            out.append(P["prisme"])
            continue
        pts = [p for f in P["faces"] for p in f[0]]
        if not pts:
            continue
        hull = RE.hull([(p[2], p[1]) for p in pts])
        if len(hull) >= 3:
            out.append((min(p[0] for p in pts), max(p[0] for p in pts), hull))
    return out


def _tractor_points(spacing=0.06, y_min=0.9, reach=5.0):
    """Points du M1070 (caisse et trois essieux arrière, sans le dessus graissé de la sellette) à spacing les uns des
    autres sur chaque face, au-dessus de y_min et à moins de reach de la sellette. 14/12/2026 : l'essieu du milieu
    (pièce animée, hors de la caisse) est ajouté ici comme les deux autres ; 16/12/2026 (P3) : la roue de secours
    aussi (la cheminée est dans build_body, marquée « piece »)."""
    import numpy as np
    import m1070
    keep = m1070.VARIANT
    m1070.configure("B")
    g = C.Geo(False)
    m1070.build_body(g)
    for z in (m1070.Z_AXLES[1], m1070.Z_AXLES[3]) + ((m1070.Z_ANIME,) if m1070.ANIME else ()):
        m1070.build_axle(g, m1070.R, z)
    if m1070.P3:
        m1070.roue_secours(g)        # 16/12/2026 (P3) : la roue de secours, modèle de pièce hors de la caisse
    m1070.configure(keep)
    out = []
    for P in g.parts:
        for f, mat, _ in P["faces"]:
            if mat == "graisse":
                continue
            for k in range(1, len(f) - 1):
                a, b, c = (np.array(q, float) for q in (f[0], f[k], f[k + 1]))
                L = max(np.linalg.norm(b - a), np.linalg.norm(c - b), np.linalg.norm(a - c))
                n = max(2, int(math.ceil(L / spacing)))
                i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
                sel = (i + j) <= n
                u, v = i[sel] / n, j[sel] / n
                out.append(a[None] + (b - a)[None] * u[:, None] + (c - a)[None] * v[:, None])
    pts = np.concatenate(out)
    r = np.hypot(pts[:, 0], pts[:, 2] - m1070.FIFTH_Z)
    return pts[(pts[:, 1] > y_min) & (r < reach)]


def _inside(w, y, poly):
    """Points (w, y) dans le polygone (règle du nombre de croisements, numpy)."""
    import numpy as np
    ins = np.zeros(w.shape, bool)
    n = len(poly)
    for i in range(n):
        (z0, y0), (z1, y1) = poly[i], poly[(i + 1) % n]
        if y0 == y1:
            continue
        c = ((y0 > y) != (y1 > y)) & (w < z0 + (y - y0) * (z1 - z0) / (y1 - y0))
        ins ^= c
    return ins


def _edge_dist(w, y, poly):
    import numpy as np
    d = np.full(w.shape, np.inf)
    n = len(poly)
    for i in range(n):
        (z0, y0), (z1, y1) = poly[i], poly[(i + 1) % n]
        ez, ey = z1 - z0, y1 - y0
        L2 = ez * ez + ey * ey or 1e-12
        t = np.clip(((w - z0) * ez + (y - y0) * ey) / L2, 0, 1)
        d = np.minimum(d, np.hypot(w - z0 - t * ez, y - y0 - t * ey))
    return d


def neck_clearance(step=2.5, yaw=80.0, pitches=(0.0, 3.0, -3.0)):
    """Balayage du col en virage (14/12/2026, d'après meca/col_virage.py du mécanicien) : la remorque tourne autour du
    pivot (lacet de -yaw à +yaw) et penche autour de lui (tangage) ; on compte les points du M1070 qui tombent dans
    un solide du col (_neck_solids). Le col n'a pas de boîte physique : le contrôle est visuel, mais c'est lui qui se
    voit en virage. Rend {points, enfoncement, lacet, tangage, poses, rayon_min_sous_1_42} ; le dernier : la règle
    du mécanicien (rien du col sous y 1,42 à moins de 3,15 m du pivot)."""
    import numpy as np
    import m1070
    pts = _tractor_points()
    solids = _neck_solids()
    x, y, z = pts[:, 0], pts[:, 1], pts[:, 2] - m1070.FIFTH_Z
    n_in, worst, at, poses = 0, 0.0, (0.0, 0.0), []
    for p in pitches:
        cp, sp = math.cos(math.radians(p)), math.sin(math.radians(p))
        a = -yaw
        while a <= yaw + 1e-9:
            cs, sn = math.cos(math.radians(a)), math.sin(math.radians(a))
            u = x * cs + z * sn
            d = -x * sn + z * cs                        # le long de la remorque, depuis le pivot (vers l'avant > 0)
            yy = KINGPIN_Y + (y - KINGPIN_Y) * cp + d * sp
            w = d * cp - (y - KINGPIN_Y) * sp + KINGPIN_Z
            hit = 0
            for x0, x1, poly in solids:
                ws, ys = [q[0] for q in poly], [q[1] for q in poly]
                m = (u >= x0) & (u <= x1) & (w >= min(ws)) & (w <= max(ws)) & (yy >= min(ys)) & (yy <= max(ys))
                if not m.any():
                    continue
                idx = np.nonzero(m)[0]
                ins = _inside(w[idx], yy[idx], poly)
                if ins.any():
                    k = idx[ins]
                    dep = np.minimum(np.minimum(u[k] - x0, x1 - u[k]), _edge_dist(w[k], yy[k], poly))
                    dep = dep[dep > 1e-3]
                    hit += len(dep)
                    if len(dep) and dep.max() > worst:
                        worst, at = float(dep.max()), (a, p)
            if hit:
                n_in += hit
                poses.append((round(a, 1), p, hit))
            a += step
    # règle du mécanicien, sur les sommets et le milieu des arêtes du col (modèle léger)
    rmin = 99.0
    gn = C.Geo(False)
    neck(gn)
    for P in gn.parts:
        for f, _, _ in P["faces"]:
            for i in range(len(f)):
                for q in (f[i], tuple((f[i][t] + f[(i + 1) % len(f)][t]) / 2 for t in range(3))):
                    if q[1] < RULE_Y:
                        rmin = min(rmin, math.hypot(q[0], q[2] - KINGPIN_Z))
    return {"points": n_in, "enfoncement": round(worst, 3), "lacet": at[0], "tangage": at[1], "poses": poses[:12],
            "points_testes": int(len(pts)), "rayon_min_sous_1_42": round(rmin, 3)}


def main():
    for v in VARIANTS:
        for tr in (False, True):
            configure(v, tr)
            hb = half_b()
            out = {}
            for name, fn in (("body", lambda g: build_body(g, hb)), ("wheel", build_wheel), ("axle", build_axle)):
                g = C.Geo(False)
                fn(g)
                out[name] = g
            P = [p for P_ in out["body"].parts for f in P_["faces"] for p in f[0]] + [p for P3, _ in hb for p in P3]
            box = [(round(min(p[i] for p in P), 2), round(max(p[i] for p in P), 2)) for i in range(3)]
            print("M1000 %s %s : caisse %d (+ moitié B %d), roue %d, essieu %d ; boîte %s"
                  % (v, "en travers" if tr else "en long", out["body"].tris(), len(hb), out["wheel"].tris(),
                     out["axle"].tris(), box))
    configure("A")
    for ch in ("A", "B", "C"):
        configure("A", chargement=ch)
        print("col en virage (-80 à +80°, tangage 0 et ±3°), chargement %s :" % ch, neck_clearance())


if __name__ == "__main__":
    main()
