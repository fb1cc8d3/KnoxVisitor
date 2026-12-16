"""Livrées du convoi 0.6.0 (M1070A0 + M1000) : la peinture refaite pour être lisible en jeu.

    blender -b --factory-startup -P dev/blender/convoi.py -- tout --livree=vert|otan|sable [--sortie=<dossier>]

Pourquoi (13/12/2026, « les textures du camion et de la remorque ne sont pas belles ») :
  - en jeu, une texture de véhicule est réduite à 512 px (option « Maximum Vehicle Texture Size », 512 par défaut,
    celle du joueur et du banc) : le tracteur a environ 26 px par case, et un détail de moins de 2 ou 3 px de la
    texture finale (grain, éclats, bandes fines) devient une bouillie ou des points ;
  - le motif OTAN de la 0.5 (convoi_tracteur_variantes.otan_nodes) traçait du noir en bandes de 1 à 3 cm le long
    des limites vert-brun : en jeu, des contours noirs en pointillés autour de chaque tache ;
  - la rouille du jeu (Veh_Rust, setRust 20 à 40 % à la pose) ajoute ses propres taches par-dessus.
D'où : de grandes taches à bord net (pas de bandes), des salissures en grandes plages (boue en bas, poussière dessus,
film mat de la peinture CARC), des arêtes juste un peu éclaircies (elles dessinent les formes à 512 px), presque pas
de grain ni d'éclats, et une rouille cuite faible.

Les trois livrées (peinture CARC mate de l'armée américaine, 1985-1995 ; teintes éclaircies pour la lumière du jeu,
style-pz.md : luminance de la couleur de base de 60 à 150) :
  vert   vert 383 uni (FS 34094), passé par grandes plages ;
  otan   camouflage trois tons, vert 383, brun 383, noir : grandes taches à bord net, le noir en taches qui chevauchent
         une partie des limites vert-brun ; même motif continu sur le tracteur et la remorque (coordonnées d'objet) ;
  sable  sable 686 (FS 33446) uni, comme les véhicules envoyés au désert.
Châssis, pare-chocs : la teinte de la livrée (le châssis plus sombre). Pochoirs, verre, acier, caoutchouc, bois,
chaînes, moitié B : inchangés.
14/12/2026 : les trois livrées deviennent trois skins du même véhicule (un maillage, un dépliage ; convoi.py
--livrees=otan,vert,sable). Les roues et les essieux lisent toujours la texture 0 : leurs jantes ont une teinte neutre
(« jante », convoi_commun.CATS), jamais recolorée ici, et convoi.py recopie leurs îles de la livrée 0 dans les autres.
Le chargement de la remorque (convoi_chargement.py) garde ses couleurs, celles des objets du jeu.
"""
import numpy as np
import convoi_commun as C

LIVREES = {
    "vert": "Vert armée 383",
    "otan": "Camouflage OTAN",
    "sable": "Sable CARC 686",
}

# teintes de base (0-255, avant lumière peinte et occlusion)
VERT = (82, 92, 66)
BRUN = (94, 76, 57)
NOIR = (46, 46, 43)
SABLE = (168, 147, 110)
TEINTES = {
    #          caisse  jantes, coffres (od)   châssis, pare-chocs (od2)   tôle larmée
    "vert":  (VERT, (78, 88, 63), (60, 67, 50), (76, 82, 64)),
    "otan":  (VERT, (78, 88, 63), (60, 67, 50), (76, 82, 64)),
    "sable": (SABLE, (160, 140, 105), (124, 108, 82), (150, 134, 104)),
}
SEED = 23.0
# limites du motif OTAN (valeurs du bruit de Blender, réglées sur la couverture mesurée : environ 50 / 35 / 15 %)
OTAN_BRUN = 0.525
OTAN_NOIR = 0.615
OTAN_PRES = 0.035          # le noir qui chevauche les limites vert-brun : à moins de ça de la limite...
OTAN_PRES_N2 = 0.54        # ... là où le 2e bruit dépasse ça


def _uni_nodes(base):
    """Peinture unie : la teinte passée par grandes plages (soleil), à peine (± 4 %)."""
    def fn(nt, P):
        n = C._noise(nt, P, 0.45, 1.5, 0.5, w=SEED + 3.0, distortion=0.2)
        lo = C._c(tuple(v * 0.96 for v in base))
        hi = C._c(tuple(min(255, v * 1.04) for v in base))
        return C._mix(nt, C._smooth(nt, 0.35, 0.65, n), lo, hi)
    return fn


def otan_nodes(nt, P):
    """Camouflage OTAN trois tons : grandes taches vert et brun à bord net (bruit peu détaillé : bords réguliers),
    le noir en taches à part et en taches qui chevauchent une partie des limites vert-brun (larges de 20 à 40 cm,
    jamais un trait fin)."""
    n1 = C._noise(nt, P, 0.62, 1.2, 0.5, w=SEED, distortion=0.25)
    brown = C._smooth(nt, OTAN_BRUN - 0.004, OTAN_BRUN + 0.004, n1)
    n2 = C._noise(nt, P, 1.05, 1.2, 0.5, w=SEED + 9.0, distortion=0.25)
    blk = C._smooth(nt, OTAN_NOIR - 0.004, OTAN_NOIR + 0.004, n2)
    d = C._math(nt, "ABSOLUTE", C._math(nt, "SUBTRACT", n1, OTAN_BRUN))
    near = C._math(nt, "SUBTRACT", 1.0, C._smooth(nt, OTAN_PRES - 0.004, OTAN_PRES + 0.004, d))
    gate = C._smooth(nt, OTAN_PRES_N2 - 0.004, OTAN_PRES_N2 + 0.004, n2)
    k = C._math(nt, "MAXIMUM", blk, C._math(nt, "MULTIPLY", near, gate))
    col = C._mix(nt, brown, C._c(VERT), C._c(BRUN))
    return C._mix(nt, k, col, C._c(NOIR))


def configure(livree, peintes=("camo",)):
    """Règle les matières pour une livrée (après la configuration du véhicule, avant sa construction).
    peintes : matières peintes au motif de la livrée (le tracteur : la caisse ; la remorque : aussi le col, les bords,
    les rampes, la cage)."""
    if livree not in LIVREES:
        raise SystemExit("livrée inconnue : %s (livrées : %s)" % (livree, ", ".join(LIVREES)))
    caisse, od, od2, tole = TEINTES[livree]
    # 16/12/2026 : « tambour » (moyeux sombres de la 0.6.0) prend la teinte du châssis (od2)
    for k, col in (("camo", caisse), ("od", od), ("od2", od2), ("tole", tole), ("jambe", od), ("od_peint", caisse),
                   ("tambour", od2)):
        C.CATS[k] = (C.CATS[k][0], col, C.CATS[k][2])
    C.CAMO_FN = otan_nodes if livree == "otan" else _uni_nodes(caisse)
    C.CAMO_CATS = set(peintes)


def paint(P, livree, dirt=0.55, rust=0.12):
    """Compose la peinture à partir des passes cuites (tableaux h x w ; ligne 0 = bas) ; rend 0-255.
    Comme convoi_tracteur_variantes.paint_fini (même ordre), en plus calme : occlusion moins noire, taches moyennes à
    peine, arêtes éclaircies sans usure grise, éclats rares et sombres (apprêt), rouille faible en bas seulement,
    boue en bas et poussière dessus en grandes plages, film mat de la peinture CARC sur tout le métal peint."""
    sm = C.smooth
    c = P["albedo"][..., :3] * 255.0
    ao = np.clip(P["ao"][..., 0], 0, 1)
    cav = np.clip(P["cav"][..., 0], 0, 1) if "cav" in P else np.ones_like(ao)
    edge = P["edge"][..., 0]
    cid = np.round(P["edge"][..., 1] * 32).astype(int)
    nz = P["geo"][..., 0] * 2 - 1
    h = P["geo"][..., 1] * 3.0
    blot = P["geo"][..., 2]
    rn, sp, chn = P["noise"][..., 0], P["noise"][..., 1], P["noise"][..., 2]
    CA = C.CATS
    painted = np.isin(cid, list(C.PAINTED_IDS))
    glass = np.isin(cid, [CA["vitre"][0], CA["phare"][0], CA["ambre"][0], CA["feu"][0]])
    metal = np.isin(cid, [CA["acier"][0], CA["acier2"][0], CA["chaine"][0], C.HUB_ID])
    rubber = np.isin(cid, [CA["pneu"][0], CA["noir"][0], C.SOLID_ID])
    soft = np.isin(cid, C.CARGO_IDS)              # 14/12/2026 : le chargement (objets du jeu, récents) : ni rouille ni éclats
    hole = cid == C.HOLE_ID
    vertical = np.abs(nz) < 0.6
    up = nz >= 0.6
    sable = livree == "sable"
    # lumière peinte : dessous 0,84, côtés 0,95 (+5 % en haut), dessus 1,06
    light = 0.84 + 0.22 * sm(-0.8, 0.9, nz) + np.where(vertical, 0.05 * sm(0.2, 2.3, h), 0.0)
    c = c * light[..., None]
    c = c * (0.70 + 0.30 * ao ** 1.1)[..., None]
    c = c * (0.62 + 0.38 * sm(0.30, 0.92, cav))[..., None]          # joints et fentes : lisibles à 512 px
    sb = sm(0.3, 0.7, blot)
    c = c * (0.96 + 0.07 * sb)[..., None]
    # arêtes vives (hors des creux) : un peu plus claires, sans gris d'usure
    convex = edge * sm(0.55, 0.9, ao) * sm(0.55, 0.92, cav)
    k = np.clip(convex * 1.6, 0, 1) * 0.32
    lit = np.clip(c * 1.20 + 8.0, 0, 255)
    c = np.where(painted[..., None], C.mixc(c, lit, k), c)
    c = np.where((metal | rubber)[..., None], C.mixc(c, (124, 120, 112), np.clip(convex, 0, 1) * 0.22), c)
    # éclats rares (apprêt sombre), seulement sur les arêtes marquées
    chip = (chn > 0.80) & (convex > 0.25) & painted & ~soft
    c = np.where(chip[..., None], C.mixc(c, (70, 68, 60), np.full(cid.shape, 0.5, np.float32)), c)
    # rouille : faible, en bas et sur l'acier nu (le jeu ajoute la sienne, Veh_Rust)
    lowk = 1.0 - sm(0.3, 1.4, h)
    thr = 0.70 - np.where(metal, 0.06, 0.0)
    rk = np.clip((rn - thr) * 2.5, 0, 0.5) * rust * (0.3 + lowk) * (~glass) * (~rubber) * (~hole) * (~soft)
    c = C.mixc(c, (106, 72, 50), np.clip(rk, 0, 0.4))
    # boue : le bas des côtés, en grandes plages (taches moyennes, pas de grain)
    mud = (98, 86, 66) if not sable else (112, 94, 70)
    kd = sm(0.95, 0.15, h) * dirt * (0.55 + 0.45 * sm(0.35, 0.65, blot)) * (~up) * (~soft)
    kd = kd * np.where(rubber, 0.30, 1.0)          # pneus : sombres (lisibles), un voile de boue seulement
    c = C.mixc(c, mud, np.clip(kd, 0, 1) * 0.70 * np.where(glass, 0.5, 1.0))
    # film mat de la peinture CARC et poussière sur le dessus
    dust = (140, 128, 104) if not sable else (176, 160, 126)
    film = (0.07 + 0.06 * sm(1.3, 0.2, h)) * painted
    c = C.mixc(c, dust, film)
    dk = np.where(glass, 0.5, 1.0) * np.where(hole, 0.0, 1.0) * np.where(soft, 0.6, 1.0) * np.where(rubber, 0.4, 1.0)
    c = np.where(up[..., None], C.mixc(c, dust, (0.16 + 0.10 * sb) * dk), c)
    return c


def couverture(P):
    """Part du vert, du brun et du noir sur la caisse peinte (contrôle du motif OTAN, mesuré sur la passe albedo)."""
    cid = np.round(P["edge"][..., 1] * 32).astype(int)
    sel = cid == C.CATS["camo"][0]
    a = P["albedo"][..., :3][sel] * 255.0
    if not len(a):
        return {}
    cols = np.array([VERT, BRUN, NOIR], np.float32)
    d = ((a[:, None, :] - cols[None]) ** 2).sum(-1).argmin(-1)
    return {n: round(float((d == i).mean()), 3) for i, n in enumerate(("vert", "brun", "noir"))}
