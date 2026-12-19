"""Roues du convoi refaites (19/12/2026, demande du joueur : « J'aimerais vraiment que les roues du convoi paraissent
plus réalistes »).

Avant : dans le modèle du jeu, une roue est un cylindre de 22 côtés (tracteur) ou une paire de cylindres de 12 côtés
(remorque) aux faces plates ; tout le détail est peint par la cuisson, et la jante de la remorque est un grand disque
clair (66 % du rayon). En jeu, à la caméra lointaine, les pneus ont un contour lisse et les jantes sont plates.

Les vraies roues (photos de référence du convoi, docs/convoi.md) :
  - tracteur M1070 : pneus 16.00 R20 de tout-terrain, plus de 1,30 m de diamètre, gros pavés de sculpture qui
    descendent sur l'épaule et dentellent le contour ; petite jante (environ 46 % du rayon), creuse, moyeu en relief ;
  - remorque M1000 : petits pneus de remorque routière (17,5 pouces de jante), jumelés, à sillons longitudinaux ;
    jante d'environ 56 % du rayon, creusée, moyeu sombre.

Versions (convoi.py --roues=A|B|C ; ROUES ; le joueur a choisi A le 19/12/2026 : version par défaut, --roues=0.6.7
pour les roues d'avant) :
  A « Crantées »  modèle du jeu : épaule arrondie, flanc, jante creuse et moyeu en relief ; pneus du tracteur à pavés
                  en vrai relief (le contour est dentelé) ;
  B « Creuses »   la même forme, pavés seulement peints ;
  C « Peintes »   le cylindre d'avant ; seule la texture change (cuite sur le modèle détaillé ci-dessous).
Le modèle détaillé (cuisson) est le même pour les trois : profil arrondi, pavés ou sillons, flanc à bourrelet, jante
creuse à lèvre, trous de main (remorque), moyeu, écrous, valve de gonflage.

Repère : celui de convoi_tracteur.tire (axe de la roue = x, y vers le haut, z vers l'avant), pneu centré en x = xc ;
outer : flancs visibles (+1 = côté +x). Les rayons extérieurs restent ceux du script (radius de KV_Convoy.txt).
Lissage : les modèles de roue et d'essieu sont faits avec un angle de lissage de 50° (convoi.build) : épaule en deux
pans de 45° ombrée comme une courbe ; arêtes de jante et de moyeu (90°) vives.
"""
import math

VERSIONS = {"A": "Crantées", "B": "Creuses", "C": "Peintes"}
ROUES = None                    # None : les roues d'avant (convoi_tracteur.tire)
LISSAGE = 50.0                  # angle de lissage des modèles de roue et d'essieu (make_object)

# cotes par sorte de roue : rim (jante / rayon), creux (profondeur de la jante sous le flanc), ep (largeur de
# l'épaule), pans (pans de l'épaule du modèle du jeu), haut (hauteur des pavés), paves (par rangée ; deux rangées en
# quinconce), n (côtés du pneu du modèle du jeu), nj (côtés de la jante ; le moyeu en a nj - 2 ou 6), moyeu (rayon du
# moyeu / rayon), sillons (remorque : sillons longitudinaux du détaillé). La remorque porte 20 pneus : son modèle du
# jeu est le plus simple (un pan d'épaule, 12 côtés comme avant).
COTES = {
    "tracteur": dict(rim=0.46, creux=0.075, ep=0.075, pans=2, haut=0.032, paves=12, n=18, nj=10, moyeu=0.24, sillons=0),
    "remorque": dict(rim=0.56, creux=0.040, ep=0.040, pans=1, haut=0.0, paves=0, n=12, nj=8, moyeu=0.26, sillons=4),
}
BILAN = {}                      # triangles du modèle du jeu, par sorte de roue (rempli par tire)


def configure(v):
    global ROUES
    if v not in VERSIONS:
        raise SystemExit("roues inconnues : %s (%s)" % (v, ", ".join(VERSIONS)))
    ROUES = v


def creuses():
    """Versions à jante creuse (A, B) : la jante et le moyeu sont en retrait du flanc."""
    return ROUES in ("A", "B")


def fond(kind, w):
    """x du fond de la jante (pied du moyeu), depuis le milieu du pneu, côté extérieur (versions A et B ; sinon
    None). Les tambours de la caisse (m1070.moyeux, m1000.moyeux) s'arrêtent 1 cm derrière : aussi profonds qu'avant,
    ils sortaient par le cône de la jante creuse (rendus du 19/12/2026 : un anneau vert sombre autour du moyeu des
    essieux)."""
    return w / 2 - COTES[kind]["creux"] if creuses() else None


def profil(kind, w, r, rr):
    """x de la surface extérieure du modèle du jeu à la distance rr de l'axe, depuis le milieu du pneu (versions A et
    B) : face du moyeu, cône de la jante, puis flanc (pris au talon : le plus en retrait). Pour convoi.controle_moyeux."""
    c = _cotes(kind, w, r)
    w2, rj, rm, xf = c["w2"], c["rj"], r * c["moyeu"], c["w2"] - c["creux"]
    if rr <= rm:
        return xf + c["creux"] * 0.55
    if rr <= rj * 1.02:
        return xf + (w2 - 0.010 - xf) * (rr - rm) / (rj * 1.02 - rm)
    return w2 - 0.012


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _revolve(g, T, P, prof, n, mat, s, phase=0.5, x0=0.0, nrm=None):
    """Surface de révolution d'axe x : prof = [(x, rayon), ...] parcouru du côté +x (normale à gauche du sens de
    parcours, dans le plan (x, rayon)), recopié en miroir si s = -1 ; x0 : centre de la roue en x. nrm : normales
    imposées par segment (sinon celles du profil)."""
    for k in range(len(prof) - 1):
        (xa, ra), (xb, rb) = prof[k], prof[k + 1]
        nx, nr = nrm[k] if nrm else (-(rb - ra), (xb - xa))
        for i in range(n):
            a0 = 2 * math.pi * (i + phase) / n
            a1 = 2 * math.pi * (i + 1 + phase) / n
            am = (a0 + a1) / 2
            pa = [(x0 + s * xa, ra * math.sin(a0), ra * math.cos(a0)), (x0 + s * xb, rb * math.sin(a0), rb * math.cos(a0)),
                  (x0 + s * xb, rb * math.sin(a1), rb * math.cos(a1)), (x0 + s * xa, ra * math.sin(a1), ra * math.cos(a1))]
            if rb < 1e-9:
                pa = pa[:2] + pa[3:]
            elif ra < 1e-9:
                pa = pa[1:]
            pts = [T(p) for p in pa]
            out = _sub(T((x0 + s * nx, nr * math.sin(am), nr * math.cos(am))), T((x0, 0.0, 0.0)))
            g.face(P, pts, out, mat)


def _cotes(kind, w, r):
    c = dict(COTES[kind])
    c["w2"] = w / 2
    c["rj"] = r * c["rim"]
    return c


def _jeu(g, T, xc, w, r, outer, kind):
    """Modèle du jeu, versions A et B : bande de roulement, épaules, flancs, jante creuse et moyeu (morceau à part)."""
    c = _cotes(kind, w, r)
    w2, ep, n, nj, rj = c["w2"], c["ep"], c["n"], c["nj"], c["rj"]
    lug = ROUES == "A" and c["paves"] > 0
    rt = r - c["haut"] if lug else r                  # rayon de la bande sous les pavés
    P = g.part(0.0)
    # bande de roulement (d'un flanc à l'autre) puis, de chaque côté, épaule (deux pans de 45°) et flanc
    _revolve(g, T, P, [(-(w2 - ep), rt), (w2 - ep, rt)], n, "pneu", 1, x0=xc)
    for s in (1, -1):
        if s not in outer:
            # flanc caché (jumelés : côté de l'autre pneu) : un pan, du bord de la bande au talon, jusqu'à x = w/2
            # comme l'ancien cylindre (la roue de secours d'avant n'avait qu'un flanc visible : controle_secours
            # compare les boîtes)
            _revolve(g, T, P, [(w2 - ep, rt), (w2, rj)], n, "pneu", s, x0=xc)
            continue
        if c["pans"] == 2:                                     # épaule en deux pans (23° puis 67°)
            prof = [(w2 - ep, rt), (w2 - ep * 0.30, rt - ep * 0.30), (w2, rt - ep)]
        else:                                                  # un pan de 45°
            prof = [(w2 - ep, rt), (w2, rt - ep)]
        prof += [(w2 - 0.012, rj)]                             # flanc jusqu'au talon
        _revolve(g, T, P, prof, n, "pneu", s, x0=xc)
    # jante creuse : un cône de la lèvre au pied du moyeu, puis le moyeu en relief (morceau à part : ses côtés ne sont
    # pas ceux du pneu ; la lèvre déborde un peu sur le talon, aucun jour entre les deux)
    for s in outer:
        J = g.part(0.0)
        xf = w2 - c["creux"]
        rm = r * c["moyeu"]
        _revolve(g, T, J, [(w2 - 0.010, rj * 1.02), (xf, rm)], nj, "jante", s, x0=xc)
        _revolve(g, T, J, [(xf, rm), (xf + c["creux"] * 0.55, rm), (xf + c["creux"] * 0.55, 0.0)], max(6, nj - 2),
                 "jante", s, x0=xc)
    if lug:
        _paves(g, T, xc, w, r, c)
    return P


def _paves(g, T, xc, w, r, c, hi=False):
    """Pavés du tracteur : deux rangées en quinconce, de l'axe de la bande jusque sur l'épaule ; chacun une boîte
    courbée (dessus, deux faces d'attaque, bout extérieur, bout intérieur)."""
    w2, ep, h, nl = c["w2"], c["ep"], c["haut"], c["paves"]
    aw = 2 * math.pi / nl * (0.46 if not hi else 0.42)         # largeur angulaire d'un pavé
    for s in (1, -1):
        for i in range(nl):
            a = 2 * math.pi * (i + (0.25 if s > 0 else 0.75)) / nl
            xa, xb = s * 0.015, s * (w2 - ep * 0.35)          # de près de l'axe jusque sur l'épaule
            r0, r1 = r - h - (0.006 if not hi else 0.003), r    # pied (un peu sous la bande) et dessus
            r0b = r - h - ep * 0.45                            # bout extérieur : descend dans l'épaule
            P = g.part(0.004 if hi else 0.0)
            def pt(x, rr, aa):
                return T((xc + x, rr * math.sin(aa), rr * math.cos(aa)))
            a0, a1 = a - aw / 2, a + aw / 2
            # dessus (vers l'extérieur)
            g.face(P, [pt(xa, r1, a0), pt(xb, r1, a0), pt(xb, r1, a1), pt(xa, r1, a1)],
                   _sub(pt(0, r1 + 1, a), pt(0, 0, a)), "pneu")
            # faces d'attaque
            for aa, sg in ((a0, -1), (a1, 1)):
                tng = (0.0, math.cos(aa) * sg, -math.sin(aa) * sg)
                g.face(P, [pt(xa, r0, aa), pt(xb, r0b, aa), pt(xb, r1, aa), pt(xa, r1, aa)],
                       _sub(T((xc + tng[0], tng[1], tng[2])), T((xc, 0, 0))), "pneu")
            # bouts
            g.face(P, [pt(xb, r0b, a0), pt(xb, r0b, a1), pt(xb, r1, a1), pt(xb, r1, a0)],
                   _sub(T((xc + s, 0, 0)), T((xc, 0, 0))), "pneu")
            g.face(P, [pt(xa, r0, a0), pt(xa, r0, a1), pt(xa, r1, a1), pt(xa, r1, a0)],
                   _sub(T((xc - s, 0, 0)), T((xc, 0, 0))), "pneu")


def _detail(g, T, xc, w, r, outer, kind):
    """Modèle détaillé (cuisson, les trois versions) : profil arrondi, pavés ou sillons, flanc à bourrelet, jante
    creuse à lèvre, trous de main, moyeu, écrous, valve."""
    c = _cotes(kind, w, r)
    w2, ep, rj = c["w2"], c["ep"], c["rj"]
    n = 64
    paves = c["paves"] > 0
    rt = r - c["haut"] if paves else r
    P = g.part(0.0)
    if c["sillons"]:
        # remorque : bande à nervures (sillons de 1 cm, 6 mm de creux)
        k = c["sillons"]
        xs = [-(w2 - ep) + (2 * (w2 - ep)) * j / (k + 1) for j in range(1, k + 1)]
        bords = [-(w2 - ep)] + [x for xm in xs for x in (xm - 0.005, xm + 0.005)] + [w2 - ep]
        for j in range(len(bords) - 1):
            creux = j % 2 == 1
            rr = rt - 0.006 if creux else rt
            _revolve(g, T, P, [(bords[j], rr), (bords[j + 1], rr)], n, "pneu", 1, x0=xc)
            if j < len(bords) - 2:                       # parois des sillons
                ra, rb = (rt, rt - 0.006) if not creux else (rt - 0.006, rt)
                _revolve(g, T, P, [(bords[j + 1], ra), (bords[j + 1], rb)], n, "pneu", 1, x0=xc,
                         nrm=[(1 if not creux else -1, 0)])
    else:
        _revolve(g, T, P, [(-(w2 - ep), rt), (w2 - ep, rt)], n, "pneu", 1, x0=xc)
    for s in (1, -1):
        # épaule en quart de cercle (6 pas), flanc bombé (bourrelet), talon
        prof = [(w2 - ep + ep * math.sin(math.radians(t)), rt - ep + ep * math.cos(math.radians(t)))
                for t in range(0, 91, 15)]
        if s in outer:
            rb = rt - ep
            prof += [(w2 + 0.006, rb - 0.35 * (rb - rj)), (w2 + 0.004, rb - 0.65 * (rb - rj)), (w2, rj * 1.10),
                     (w2 - 0.012, rj)]
        else:
            prof += [(w2 - 0.02, rj)]
        _revolve(g, T, P, prof, n, "pneu", s, x0=xc)
    if paves:
        _paves(g, T, xc, w, r, c, hi=True)
    for s in outer:
        xf = w2 - c["creux"]
        rm = r * c["moyeu"]
        J = g.part(0.0)
        # lèvre de jante (anneau en relief), cône, fond
        _revolve(g, T, J, [(w2 - 0.010, rj * 1.03), (w2 - 0.004, rj * 1.01), (w2 - 0.008, rj * 0.97),
                           (xf + 0.01, rj * 0.89), (xf, rj * 0.86), (xf, rm)], 48, "jante", s, x0=xc)
        # moyeu : fût, plateau, chapeau
        _revolve(g, T, J, [(xf, rm), (xf + c["creux"] * 0.40, rm), (xf + c["creux"] * 0.40, rm * 0.62),
                           (xf + c["creux"] * 0.62, rm * 0.55), (xf + c["creux"] * 0.62, 0.0)], 32, "jante", s, x0=xc)
        # écrous (10 au tracteur, 8 à la remorque) sur le plateau du moyeu
        ne = 10 if kind == "tracteur" else 8
        for k in range(ne):
            a = 2 * math.pi * (k + 0.5) / ne
            y, z = rm * 0.80 * math.sin(a), rm * 0.80 * math.cos(a)
            x1 = xf + c["creux"] * 0.40
            g.cyl(T((xc + s * (x1 - 0.004), y, z)), T((xc + s * (x1 + 0.014), y, z)), rm * 0.085, "acier2", n=6,
                  caps=(False, True) if s > 0 else (True, False), bevel=0.0)
        # trous de main (remorque : 6 ovales sombres dans le cône) ; valve de gonflage (tracteur : tuyau du gonflage
        # central, du moyeu vers la lèvre)
        if kind == "remorque":
            for k in range(6):
                a = 2 * math.pi * (k + 0.5) / 6
                rr = (rj * 0.86 + rm) / 2
                y, z = rr * math.sin(a), rr * math.cos(a)
                g.cyl(T((xc + s * (xf - 0.002), y, z)), T((xc + s * (xf + 0.0015), y, z)), (rj * 0.86 - rm) * 0.22,
                      "trou", n=10, caps=(False, True) if s > 0 else (True, False), bevel=0.0)
        else:
            a = math.radians(35.0)
            p0 = (xf + c["creux"] * 0.45, rm * 0.9 * math.sin(a), rm * 0.9 * math.cos(a))
            p1 = (w2 - 0.03, rj * 0.80 * math.sin(a), rj * 0.80 * math.cos(a))
            g.cyl(T((xc + s * p0[0], p0[1], p0[2])), T((xc + s * p1[0], p1[1], p1[2])), 0.008, "noir", n=6,
                  caps=(False, False), bevel=0.0)
    return P


def tire(g, xc, w, r, outer=(1, -1), n_lo=16, M=None, rim_k=None, rim_mat="jante", hub_mat="jante", kind="tracteur"):
    """Un pneu refait (ROUES) : même signature que convoi_tracteur.tire, plus kind (« tracteur » ou « remorque »).
    rim_k, rim_mat, hub_mat sont ceux des cotes (COTES) ; n_lo n'est gardé que pour la version C."""
    T = M or (lambda p: p)
    if g.hi:
        return _detail(g, T, xc, w, r, outer, kind)
    if ROUES == "C":
        from convoi_tracteur import tire as ancien
        P = ancien(g, xc, w, r, outer=outer, n_lo=n_lo, M=M, rim_k=COTES[kind]["rim"], rim_mat="jante", hub_mat="jante")
        return P
    t0 = g.tris()
    P = _jeu(g, T, xc, w, r, outer, kind)
    BILAN.setdefault(kind, g.tris() - t0)
    return P
