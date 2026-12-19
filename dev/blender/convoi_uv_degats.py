"""Deuxième couche d'uv des caisses du convoi (chantier P2, 16/12/2026) : où le jeu lit la rouille, les bosses et le
sang.

Au shader vehicle_multiuv, le jeu lit la peinture, le masque et les feux sur la couche d'uv 0 (l'atlas cuit) et
Veh_Rust, Veh_Damage1/2 (bosses : « Shell ») et Veh_Blood_Mask/Hvy (sang : « Overlay ») sur la couche d'uv 1
(media/shaders/vehicle_multiuv.frag : texCoords1 ; vehicle_multiuv_static.vert : location 3 = uv2 ; l'importeur FBX
du jeu met la couche k à l'attribut 2 + k, voir convoi_commun.export_fbx). Au shader vehicle (une seule couche), ces
planches tombent sur l'atlas, n'importe où. Les planches Veh_* (512 px) ne sont pas du bruit : chaque zone y sert à
une partie des voitures du jeu. Cette couche envoie donc chaque panneau de la caisse vers la zone qui lui va.

Zones (u0, v0, u1, v1), v vers le haut comme dans Blender, mesurées le 16/12/2026 sur la couche d'uv 1 de quatre
véhicules du jeu 42.23.0 (pick-up, berline, fourgon, camion de livraison : leurs îles tombent aux mêmes places ;
outils et carte complète dans le rapport du chantier). Contenu moyen (alpha) de chaque zone entre parenthèses :
  flanc       0,030-0,760 x 0,855-0,985  côtés d'une voiture, de l'avant à l'arrière, passages de roues ; rouille forte
              en bas (0,855-0,895 : rouille 0,51), rayures au-dessus (rouille 0,09, bosses 0,09)
  capot       0,310-0,460 x 0,420-0,680  capot vu de dessus, l'avant en bas (bosses 0,52)
  toit        0,585-0,770 x 0,520-0,680  toit d'une voiture (ni rouille, bosses 0,04)
  toit_cab    0,095-0,335 x 0,470-0,650  toit d'un fourgon (ni rouille, une grosse bosse : 0,34)
  calandre    0,880-0,995 x 0,230-0,670  face avant, calandre (bosses 0,42, sang 0,31)
  arriere     0,010-0,123 x 0,450-0,630  hayon, coffre (bosses 0,43)
  pare_chocs  0,620-0,860 x 0,000-0,050  pare-chocs (rouille 0,07, bosses 0,20)
  pare_brise  0,575-0,855 x 0,440-0,535  pare-brise : fissures en étoile
  vitre       0,570-0,840 x 0,345-0,440  vitres de côté
  lunette     0,260-0,565 x 0,260-0,415  lunette arrière
  calme       0,328-0,438 x 0,047-0,281  rien sur aucune planche (alpha < 0,03) ; les véhicules du jeu y rangent le
              dessous et l'intérieur, à densité presque nulle
Les zones sont prises 2 px à l'intérieur (MARGE) : le filtrage du jeu ne va pas chercher la zone voisine.

Règles (une île = des faces voisines de même classe et d'orientation proche) :
  - densité DENSITE (uv par case) partout, sauf les vitres (agrandies pour remplir leur zone : les fissures se lisent)
    et le calme (réduit à sa zone) ; une île trop grande pour sa zone est coupée en faces, puis une face trop grande
    est écrasée (dans sa longueur, puis sa largeur) : comptées dans le bilan (« ecrasees ») ;
  - flancs : la hauteur fixe v (le bas de caisse, de Z_ANCRE à Z_ANCRE + 0,5, dans la bande rouillée ; un panneau qui
    commence au-dessus de Z_HAUT, dans la bande des rayures) ; la longueur, une place au hasard (graine : le centre de
    l'île), les deux côtés dans la même bande, comme les voitures du jeu ;
  - dessus : capot et ailes avant du tracteur (devant le bas du pare-brise) → capot ; toit de la cabine → toit_cab ;
    le reste (tablier, col, réservoirs, ailes arrière) → toit ;
  - face avant : au-dessus de 1,0 → calandre, plus bas → pare_chocs ; face arrière : au-dessus de 1,0 → arriere ;
  - vitres selon leur face (pare-brise, lunette, côtés) ;
  - calme : dessous, moitié B de la soucoupe (« kv_moitie_b »), chargement, intérieur de la cabine, caoutchouc, bois.
Le nombre de triangles ne change pas : seules les uv de la couche 1 sont écrites (une île par panneau).
"""
import math
import numpy as np

NOM = "UV_degats"            # nom de la couche dans Blender (la 2e du FBX)
DENSITE = 0.17               # uv par case (voitures du jeu : 0,18 à 0,20 ; le tracteur fait 9 cases de long)
MARGE = 2.0 / 512.0
Z_ANCRE = 0.55               # hauteur (case) qui tombe au bas de la bande des flancs (v 0,855)
Z_HAUT = 1.30                # un panneau de flanc qui commence plus haut va dans la bande des rayures
V_RAYURES = 0.900            # bas de la bande des rayures du flanc
Z_COWL_BLENDER = 2.78        # tracteur : devant ce y (Blender), un dessus est le capot (m1070.Z_COWL - 0,1)
Z_TOIT_CAB = 3.0             # tracteur : un dessus plus haut est le toit de la cabine
Z_BAS = 1.0                  # faces avant et arrière : plus bas, pare-chocs

ZONES = {
    "flanc": (0.030, 0.855, 0.760, 0.985),
    "capot": (0.310, 0.420, 0.460, 0.680),
    "toit": (0.585, 0.520, 0.770, 0.680),
    "toit_cab": (0.095, 0.470, 0.335, 0.650),
    "calandre": (0.880, 0.230, 0.995, 0.670),
    "arriere": (0.010, 0.450, 0.123, 0.630),
    "pare_chocs": (0.620, 0.000, 0.860, 0.050),
    "pare_brise": (0.575, 0.440, 0.855, 0.535),
    "vitre": (0.570, 0.345, 0.840, 0.440),
    "lunette": (0.260, 0.260, 0.565, 0.415),
    "calme": (0.328, 0.047, 0.438, 0.281),
}
VITRES = ("pare_brise", "vitre", "lunette")
# matières sans rouille ni bosse (caoutchouc, bois, graisse, trous, chargement, intérieur de la cabine) ; 16/12/2026 :
# « tambour », les moyeux sombres de la 0.6.0 (tambours, essieux : vus seulement pneu démonté, ce n'est pas de la
# tôle ; zone calme ici et noir du masque : ni sang, ni bosses, ni rouille du jeu)
CATS_CALMES = {"pneu", "noir", "caoutchouc", "moyeu", "bois", "cale", "bois_c", "graisse", "trou", "caisse_v",
               "caisse_g", "gen_r", "fut", "int_cab", "int_sol", "planche", "siege", "volant", "tapis", "radio",
               "casque", "carte", "carte_v", "gourde", "sac", "tambour", "acier_nu", "rouille",
               "capot_dessous", "capot_tranche", "baie", "radiateur", "moteur", "culasse", "capot_noir", "capot_acier",
               "capot_blanc", "charniere"}
# 16/12/2026 (P3) : « acier_nu » et « rouille », le plateau de moyeu et sa tête au support de la roue de secours
# (m1070.support_secours) : le point clair de la version C ne prend ni la rouille ni les bosses du jeu
# 17/12/2026 (0.6.1, m1070.CATS_CAPOT) : doublure et tranches des volets du capot, baie, moteur (vus capot ouvert) et
# tiges des charnières : ni sang ni bosses
ZONES_VITRE = {"windshield": "pare_brise", "win_L": "vitre", "win_R": "vitre"}


def zone(nom):
    u0, v0, u1, v1 = ZONES[nom]
    return u0 + MARGE, v0 + MARGE, u1 - MARGE, v1 - MARGE


def _hasard(c, k=0.0):
    """Nombre de 0 à 1 tiré du centre c d'une île (toujours le même pour la même île)."""
    s = math.sin(c[0] * 12.9898 + c[1] * 78.233 + c[2] * 37.719 + k * 11.13) * 43758.5453
    return s - math.floor(s)


def classe(n, c, cat, mzone, moitie_b, key):
    """Zone de la planche pour une face : normale n et centre c (repère de Blender : x droite, y avant, z haut)."""
    if moitie_b or cat in CATS_CALMES:
        return "calme"
    if cat == "vitre" or mzone in ZONES_VITRE:
        if mzone in ZONES_VITRE:
            return ZONES_VITRE[mzone]
        return "pare_brise" if n[1] > 0.5 else "lunette" if n[1] < -0.5 else "vitre"
    if n[2] < -0.6:
        return "calme"
    if n[2] > 0.6:
        if key == "tracteur" and c[1] > Z_COWL_BLENDER:
            return "capot"
        if key == "tracteur" and c[2] > Z_TOIT_CAB:
            return "toit_cab"
        return "toit"
    if abs(n[0]) >= abs(n[1]):
        return "flanc"
    if n[1] > 0:
        return "calandre" if c[2] >= Z_BAS else "pare_chocs"
    return "arriere" if c[2] >= Z_BAS else "pare_chocs"


def _axes(nom, n):
    """Axes (a, b) de projection d'une île : a donne u, b donne v (indices du repère de Blender)."""
    if nom == "flanc":
        return 1, 2                         # longueur (y) -> u, hauteur (z) -> v
    ax = int(np.argmax(np.abs(n)))
    if ax == 2:
        return 1, 0                         # dessus : longueur -> u, largeur -> v
    if ax == 1:
        return 0, 2                         # face avant ou arrière : largeur -> u, hauteur -> v
    return 1, 2


def _iles(faces, info):
    """Îles : faces voisines (arête commune) de même zone, normales à moins de 30° de la première."""
    vue, out = set(), []
    for f in faces:
        if f.index in vue:
            continue
        nom = info[f.index][0]
        n0 = f.normal
        pile, ile = [f], []
        vue.add(f.index)
        while pile:
            g = pile.pop()
            ile.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in vue and info[h.index][0] == nom and h.normal.dot(n0) > 0.86:
                        vue.add(h.index)
                        pile.append(h)
        out.append((nom, ile))
    return out


def _placer(nom, ile, uvl, bilan, seul=False):
    """Écrit les uv d'une île dans sa zone ; rend False si l'île est trop grande et doit être coupée en faces."""
    u0, v0, u1, v1 = zone(nom)
    zw, zh = u1 - u0, v1 - v0
    n = sum((f.normal * f.calc_area() for f in ile), ile[0].normal * 0.0)
    n = np.array(n.normalized() if n.length > 1e-9 else ile[0].normal)
    a, b = _axes(nom, n)
    pts = [(lp, lp.vert.co) for f in ile for lp in f.loops]
    A = np.array([co[a] for _, co in pts]); B = np.array([co[b] for _, co in pts])
    amin, bmin = A.min(), B.min()
    w, h = (A.max() - amin) * DENSITE, (B.max() - bmin) * DENSITE
    c = tuple(np.mean([np.array(co) for _, co in pts], axis=0))
    tourne = False
    if nom in VITRES or nom == "calme":
        # vitres : agrandies jusqu'à remplir leur zone (fissures lisibles) ; calme : réduit à sa zone
        if (w > h) != (zw > zh) and nom != "calme":
            tourne, w, h = True, h, w
        k = min(zw / max(w, 1e-6), zh / max(h, 1e-6))
        if nom == "calme":
            k = min(k, 1.0)
        ku = kv = k
    else:
        if nom != "flanc" and (w > zw or h > zh) and h <= zw and w <= zh:
            tourne, w, h = True, h, w                  # tourner d'un quart de tour la fait tenir
        ku, kv = min(1.0, zw / max(w, 1e-6)), min(1.0, zh / max(h, 1e-6))
        if (ku < 0.75 or kv < 0.75) and not seul and len(ile) > 1:
            return False
        if ku < 1.0 or kv < 1.0:
            bilan["ecrasees"] = bilan.get("ecrasees", 0) + len(ile)
            bilan["ecrasement_min"] = round(min(bilan.get("ecrasement_min", 1.0), ku, kv), 3)
    W, H = w * ku, h * kv
    du = u0 + _hasard(c) * max(0.0, zw - W)
    if nom == "flanc":
        zmin = bmin
        if zmin >= Z_HAUT:
            lo = max(V_RAYURES + MARGE, v0)
            kv = min(kv, (v1 - lo) / max(h, 1e-6))
            H = h * kv
            dv = lo + _hasard(c, 1.0) * max(0.0, v1 - lo - H)
        else:
            dv = min(max(v0 + (zmin - Z_ANCRE) * DENSITE, v0), v1 - H)
    else:
        dv = v0 + _hasard(c, 1.0) * max(0.0, zh - H)
    for lp, co in pts:
        x, y = (co[a] - amin) * DENSITE, (co[b] - bmin) * DENSITE
        if tourne:
            x, y = y, x
        lp[uvl].uv = (du + x * ku, dv + y * kv)
    return True


def construire(ob, key, mats_cat=None):
    """Ajoute à l'objet (caisse cuite, au repère de Blender, sans transformation) la couche NOM ; rend le bilan par
    zone (faces, aires, densité moyenne, faces écrasées). La couche active (rendu, export) reste la 0."""
    import bmesh
    me = ob.data
    if NOM in me.uv_layers:
        me.uv_layers.remove(me.uv_layers[NOM])
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    uvl = bm.loops.layers.uv.new(NOM)
    lay_b = bm.faces.layers.int.get("kv_moitie_b")
    mats = me.materials
    info = {}
    for f in bm.faces:
        m = mats[f.material_index] if f.material_index < len(mats) else None
        cat = m.get("cat") if m else None
        mz = m.get("zone") if m else None
        mb = bool(lay_b is not None and f[lay_b])
        info[f.index] = (classe(tuple(f.normal), tuple(f.calc_center_median()), cat, mz, mb, key),)
    bilan = {}
    for nom, ile in _iles(list(bm.faces), info):
        if not _placer(nom, ile, uvl, bilan):
            for f in ile:
                _placer(nom, [f], uvl, bilan, seul=True)
    # bilan par zone : aire 3D, aire uv, densité moyenne (uv par case)
    par = {}
    for f in bm.faces:
        nom = info[f.index][0]
        p = par.setdefault(nom, [0, 0.0, 0.0])
        U = [lp[uvl].uv for lp in f.loops]
        au = abs(sum(U[i].x * U[(i + 1) % len(U)].y - U[(i + 1) % len(U)].x * U[i].y for i in range(len(U)))) / 2
        p[0] += 1; p[1] += f.calc_area(); p[2] += au
    hors = sum(1 for f in bm.faces for lp in f.loops
               if not (0.0 <= lp[uvl].uv.x <= 1.0 and 0.0 <= lp[uvl].uv.y <= 1.0))
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.active_index = 0
    me.uv_layers[0].active_render = True
    out = {"couche": NOM, "densite_uv_par_case": DENSITE, "coins_hors_0_1": hors,
           "ecrasees": bilan.get("ecrasees", 0), "ecrasement_min": bilan.get("ecrasement_min", 1.0), "zones": {}}
    for nom, (nf, a3, au) in sorted(par.items()):
        out["zones"][nom] = {"faces": nf, "aire_cases2": round(a3, 2),
                             "uv_par_case": round(math.sqrt(au / a3), 3) if a3 > 0 else 0.0}
    return out


# Zones du masque (couche 0) des panneaux peints (16/12/2026, banc dédié, jeu 42.23.0). Le shader ne met le sang et les
# bosses que sur les zones colorées du masque (vehicle_multiuv.frag : texen1/texen2 multipliés par les « enables » que
# le moteur envoie) ; le noir (« Roof ») n'en reçoit jamais : en jeu, avec le seul capot coloré, le convoi n'avait du
# sang et des bosses que sur le capot. Mesuré sur deux pick-ups du jeu (sang d'un seul côté, une seule pièce abîmée) :
#   sang « Left » / « Right » -> portes et ailes (Guard) de ce côté ; « Front » -> capot et calandre ; « Rear » ->
#   arrière et lunette ; bosses : EngineDoor abîmé -> capot et ailes avant (Guard ?H) ; une porte -> cette porte ;
#   ailes arrière (Guard ?T), benne, coffre : jamais de bosses.
# Une pièce démontée grise toute sa zone (TextureUninstall : 0,2) : sans le capot (EngineDoor), tout ce qui est en zone
# « Hood » devient gris foncé. Le pick-up du jeu met sa calandre dans la zone du capot (elle grise avec lui), son
# pare-chocs avant en « Head » (1, 0, 0), sa benne et son pare-chocs arrière en « Tail » ; les ailes ne grisent pas.
# Règles : flanc devant COUPE_Y -> aile avant du côté de la face (gauche : x < 0 dans Blender, comme door_L), derrière ->
# aile arrière ; dessus du capot et calandre du nez -> capot (sur le vrai M1070, nez et ailes basculent ensemble) ;
# faces avant derrière le nez (bas de la cabine, réservoirs) -> aile arrière de leur côté ; pare-chocs avant -> « Head » ;
# arrière et pare-chocs arrière -> coffre (« Boot », sans pièce TrunkDoor : jamais gris) ; dessus, dessous, vitres,
# calme : rien (noir). Une face qui a déjà sa zone (feux, vitres, portes, capot) la garde.
COUPE_Y = {"tracteur": 2.88,     # m1070.Z_COWL (bas du pare-brise) : le nez devant, la cabine et le reste derrière
           "remorque": 3.67}     # m1000.Z_HINGE (charnière du col) : le col devant, le tablier derrière
NEZ = 0.15                       # tracteur : une face avant est dans le nez si elle est à plus de NEZ devant COUPE_Y


def zone_masque(nom, n, c, key):
    """Zone du masque (clé de convoi_commun.ZONES) d'une face peinte sans zone, d'après sa zone de planche nom."""
    cote = "L" if c[0] < 0 else "R"
    if nom == "flanc":
        return "guard_%s%s" % (cote, "H" if c[1] > COUPE_Y[key] else "T")
    if nom == "capot":
        return "hood"
    if nom == "calandre":
        nez = key == "remorque" or c[1] > COUPE_Y[key] + NEZ
        return "hood" if nez else "guard_%sT" % cote
    if nom == "pare_chocs" and n[1] > 0:
        return "front"
    if nom == "arriere" or (nom == "pare_chocs" and n[1] < 0):
        return "boot"
    return None


def _remplir(m, tri, col, fond, marge=1.0):
    """Pose col sur les pixels du triangle tri (pixels, x vers la droite, y vers le haut ; ligne 0 = bas) élargi de
    marge px, là où le masque est encore au fond ; rend le nombre de pixels posés."""
    h, w = m.shape[:2]
    P = np.array(tri, np.float64)
    x0, y0 = np.floor(P.min(0) - marge - 0.5).astype(int)
    x1, y1 = np.ceil(P.max(0) + marge + 0.5).astype(int)
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, w - 1), min(y1, h - 1)
    if x1 < x0 or y1 < y0:
        return 0
    X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    aire = (P[1, 0] - P[0, 0]) * (P[2, 1] - P[0, 1]) - (P[2, 0] - P[0, 0]) * (P[1, 1] - P[0, 1])
    if abs(aire) < 1e-9:
        return 0
    s = 1.0 if aire > 0 else -1.0
    dedans = np.ones(X.shape, bool)
    for i in range(3):
        a, b = P[i], P[(i + 1) % 3]
        e = b - a
        L = math.hypot(e[0], e[1])
        if L < 1e-9:
            continue
        d = s * (e[0] * (Y - a[1]) - e[1] * (X - a[0])) / L   # distance signée au bord, positive dedans
        dedans &= d >= -marge
    bloc = m[y0:y1 + 1, x0:x1 + 1]
    libre = dedans if fond is None else np.all(bloc[..., :3] == np.array(fond, np.float32), axis=-1) & dedans
    bloc[libre, :3] = col
    return int(libre.sum())


def masque(ob, key, m, zones, fond):
    """Colore dans le masque m (tableau h x w x 3, 0-255, ligne 0 = bas) la zone de chaque face peinte de ob (caisse
    cuite, couche d'uv 0 = l'atlas) qui n'en a pas : zones = convoi_commun.ZONES, fond = MASK_BG. Rend le nombre de
    faces et de pixels par zone. Vérifie le côté gauche sur les portes (door_L) quand il y en a."""
    me = ob.data
    uv = me.uv_layers[0].data
    mats = me.materials
    att = me.attributes.get("kv_moitie_b")
    h, w = m.shape[:2]
    xs = {"L": [], "R": []}
    bilan = {}
    for p in me.polygons:
        mat = mats[p.material_index] if p.material_index < len(mats) else None
        cat = mat.get("cat") if mat else None
        mz = mat.get("zone") if mat else None
        if mz in ("door_L", "door_R"):
            xs[mz[-1]].append(p.center[0])
        if mz:
            continue
        mb = bool(att is not None and att.data[p.index].value)
        nom = classe(tuple(p.normal), tuple(p.center), cat, mz, mb, key)
        z = zone_masque(nom, tuple(p.normal), tuple(p.center), key)
        if z is None:
            continue
        pts = [(uv[i].uv[0] * w, uv[i].uv[1] * h) for i in p.loop_indices]
        n = 0
        for k in range(1, len(pts) - 1):
            n += _remplir(m, (pts[0], pts[k], pts[k + 1]), zones[z], fond)
        b = bilan.setdefault(z, [0, 0])
        b[0] += 1
        b[1] += n
    if xs["L"] and xs["R"] and not (np.mean(xs["L"]) < 0 < np.mean(xs["R"])):
        raise SystemExit("convoi_uv_degats.masque : door_L n'est pas à x < 0 (%.2f, %.2f) : côté des ailes à revoir"
                         % (np.mean(xs["L"]), np.mean(xs["R"])))
    return {z: {"faces": f, "px": px} for z, (f, px) in sorted(bilan.items())}


def peindre_exactes(ob, m, zones, cles):
    """0.6.1 : pose dans le masque m la zone des faces dont la matière porte une zone de cles (le gyrophare : bar_L,
    bar_R), par-dessus ce qui y est (la cuisson les laisse au fond : convoi_commun.mask_nodes), sans élargir les
    triangles (les îles voisines restent intactes). Rend le nombre de pixels posés par zone."""
    me = ob.data
    uv = me.uv_layers[0].data
    mats = me.materials
    h, w = m.shape[:2]
    bilan = {}
    for p in me.polygons:
        mat = mats[p.material_index] if p.material_index < len(mats) else None
        mz = mat.get("zone") if mat else None
        if mz not in cles:
            continue
        pts = [(uv[i].uv[0] * w, uv[i].uv[1] * h) for i in p.loop_indices]
        for k in range(1, len(pts) - 1):
            bilan[mz] = bilan.get(mz, 0) + _remplir(m, (pts[0], pts[k], pts[k + 1]), zones[mz], None, marge=0.0)
    return bilan


def _dedans(tri, w, h, marge):
    """Pixels d'une image w x h (ligne 0 = bas) dont le centre est dans le triangle tri (pixels) élargi de marge px :
    (x0, y0, tableau booléen) ou None (comme _remplir)."""
    P = np.array(tri, np.float64)
    x0, y0 = np.floor(P.min(0) - marge - 0.5).astype(int)
    x1, y1 = np.ceil(P.max(0) + marge + 0.5).astype(int)
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, w - 1), min(y1, h - 1)
    if x1 < x0 or y1 < y0:
        return None
    X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    aire = (P[1, 0] - P[0, 0]) * (P[2, 1] - P[0, 1]) - (P[2, 0] - P[0, 0]) * (P[1, 1] - P[0, 1])
    if abs(aire) < 1e-9:
        return None
    s = 1.0 if aire > 0 else -1.0
    dedans = np.ones(X.shape, bool)
    for i in range(3):
        a, b = P[i], P[(i + 1) % 3]
        e = b - a
        L = math.hypot(e[0], e[1])
        if L < 1e-9:
            continue
        dedans &= s * (e[0] * (Y - a[1]) - e[1] * (X - a[0])) / L >= -marge
    return x0, y0, dedans


def feux_des_faces(ob, lights, kinds, marge=1.0):
    """0.6.9 (19/12/2026) : la texture des feux venait du seul masque (convoi_commun.lights_from_mask). Le masque
    cuit mêle le bord d'une île au fond noir, et snap_mask range ce mélange dans la zone la plus proche, parfois une
    zone de feu : le pare-chocs (255, 0, 0) au quart donne exactement head_R (64, 0, 0), le pare-brise (0, 127, 0) à
    moitié exactement tail_L (0, 64, 0), une porte (255, 0, 255) au quart (64, 0, 64), à égale distance de head_R. La
    nuit, ces pixels s'allumaient au bord des portes (sur le tracteur de la 0.6.9 : 9 faces de la porte droite en
    rouge, 12 de la gauche en blanc, 3 du capot ; 4 et 4 en 0.6.8) et de la cabine. Garde allumés, face par face (couche d'uv 0,
    l'atlas ; marge px autour) :
    - les pixels des faces dont la matière porte une zone de feu (kinds : head, tail, stop, bar) ;
    - ceux des faces sans zone dont la moitié au moins des pixels est allumée (les lentilles des phares du modèle du
      jeu n'ont pas de zone : la cuisson la leur donne) ;
    jamais ceux d'une face d'une autre zone (porte, vitre, capot, aile, pare-chocs), ni d'une pièce qui sera séparée
    (attributs kv_porte, kv_capot, kv_rampe, kv_piece : aucune ne porte de feu ; une petite face de bord de la porte
    gauche, sans zone, était toute dans un mélange de bord). Modifie lights en place ; rend (pixels éteints, faces
    gardées)."""
    me = ob.data
    uv = me.uv_layers[0].data
    mats = me.materials
    pieces = [me.attributes[n].data for n in ("kv_porte", "kv_capot", "kv_rampe", "kv_piece") if n in me.attributes]
    h, w = lights.shape[:2]
    allume = lights[..., 3] > 0
    garde = np.zeros((h, w), bool)
    gardees = 0
    for p in me.polygons:
        if any(a[p.index].value for a in pieces):
            continue
        mat = mats[p.material_index] if p.material_index < len(mats) else None
        mz = mat.get("zone") if mat else None
        feu = bool(mz) and mz.split("_")[0] in kinds
        if mz and not feu:
            continue
        pts = [(uv[i].uv[0] * w, uv[i].uv[1] * h) for i in p.loop_indices]
        tris = [(pts[0], pts[k], pts[k + 1]) for k in range(1, len(pts) - 1)]
        if not feu:
            n = n_on = 0
            for t in tris:
                r = _dedans(t, w, h, 0.0)
                if r is None:
                    continue
                x0, y0, d = r
                n += int(d.sum())
                n_on += int((allume[y0:y0 + d.shape[0], x0:x0 + d.shape[1]] & d).sum())
            if n == 0:          # face plus petite qu'un pixel : le pixel de son centre
                cx = min(w - 1, max(0, int(sum(q[0] for q in pts) / len(pts))))
                cy = min(h - 1, max(0, int(sum(q[1] for q in pts) / len(pts))))
                n, n_on = 1, int(allume[cy, cx])
            if 2 * n_on < n:
                continue
        gardees += 1
        for t in tris:
            r = _dedans(t, w, h, marge)
            if r is not None:
                x0, y0, d = r
                garde[y0:y0 + d.shape[0], x0:x0 + d.shape[1]] |= d
    hors = allume & ~garde
    lights[hors] = 0
    return int(hors.sum()), gardees


def controle_fbx(geom_uv):
    """Contrôle d'une couche d'uv 1 lue dans un FBX (liste d'uv par coin) : tout dans [0, 1] et dans une zone."""
    ecarts = []
    hors = [p for p in geom_uv if not (0.0 <= p[0] <= 1.0 and 0.0 <= p[1] <= 1.0)]
    if hors:
        ecarts.append("%d coins hors de [0, 1]" % len(hors))
    dedans = 0
    for u, v in geom_uv:
        if any(z[0] - 1e-4 <= u <= z[2] + 1e-4 and z[1] - 1e-4 <= v <= z[3] + 1e-4 for z in ZONES.values()):
            dedans += 1
    if dedans != len(geom_uv):
        ecarts.append("%d coins hors des zones" % (len(geom_uv) - dedans))
    return ecarts
