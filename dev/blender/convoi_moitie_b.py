"""0.4.0 : la moitié B moins blanche sur la remorque du convoi, et la tôle larmée de la remorque un peu assombrie.

Version A « métal terni, crasse de route », choisie par le joueur le 03/12/2026 (planche de 4 versions : A métal terni,
B brûlée, C sous une bâche, D ton seul).

Pourquoi elle paraissait blanche (essai du 02/12/2026) : la moitié droite de KV_ArmyLowboyTrailer.png est la copie
exacte du carré de la moitié B de soucoupe.png. Ce carré est un gris neutre clair (coque 145 à 155 de luminance, médiane
88, p95 147). Le shader des véhicules (media/shaders/vehicle.frag) borne la lumière à 1 (clamp) puis fait
col *= lumière : un véhicule n'est jamais plus clair que sa texture et, de jour, il est éclairé presque à plat. Ce gris
s'affichait donc tel quel, à côté de l'herbe jaune (tuile blends_natural_01_48 : luminance 98) et du tracteur olive
(médiane 69) : il paraissait blanc. Ni le masque (noir = zone « Roof »), ni les feux (alpha 0), ni forcedColor
(texture opaque) n'y sont pour quelque chose : seule la valeur de la texture compte.

Ce que fait ce fichier (appelé par convoi.py, remorque) :
  - bake_passes() : cuit sur la moitié B légère (objet hbo de convoi.halfb_object, uv déjà dans la moitié droite de
    l'atlas) la normale, la hauteur, la position et l'occlusion ambiante (caisse et chaînes comprises) ;
  - salir_moitie_b() : sur la copie du carré seulement, hautes lumières comprimées, gris froid réchauffé, occlusion de
    la remorque, coulures sur les côtés, traînées sur le dessus, film de crasse, poussière de route en bas, voile de
    poussière dessus, grain. soucoupe.png et Saucer.png (cratère, camion statique) ne changent pas ;
  - assombrir_tole() : la tôle larmée de la remorque (col de cygne, plateau arrière, rampes, pente), sinon la partie la
    plus claire du convoi une fois la moitié B assombrie.
Tout est en numpy avec des graines fixes : deux constructions donnent la même texture.
"""
import bpy
import numpy as np
import convoi_commun as C

SEED = 5


# ------------------------------------------------------------------ cuisson des passes de la moitié B
def bake_passes(hbo, keep, w, h, samples_ao=96):
    """Passes de la moitié B, en w x h (l'atlas entier de la remorque ; seule la moitié droite est remplie) :
    nz (normale vers le haut), hz (hauteur Blender), px, py (position Blender), ao, cov (texel cuit).
    Tableaux h x w, ligne 0 = bas de l'image (comme Blender et convoi.py). keep : objets qui restent visibles pour
    l'occlusion (la caisse légère) ; tout le reste est caché pendant la cuisson."""
    C.setup_cycles()
    sc = bpy.context.scene
    hidden = []
    for o in sc.objects:
        if o is not hbo and o not in keep and not o.hide_render:
            o.hide_render = True
            hidden.append(o)
    img = C.new_float_image("passe_moitie_B", w, h)
    m = bpy.data.materials.new("cuisson_moitie_B")
    m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    tnode = nt.nodes.new("ShaderNodeTexImage"); tnode.image = img
    nt.nodes.active = tnode
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    N = C._sep(nt, geo.outputs["Normal"]); P = C._sep(nt, geo.outputs["Position"])
    hbo.data.materials.clear(); hbo.data.materials.append(m)

    def bake(kind, col=None, samples=1):
        if col is not None:
            nt.links.new(col, em.inputs["Color"])
        sc.cycles.samples = samples
        C.select_only([hbo])
        bpy.ops.object.bake(type=kind, use_selected_to_active=False, margin=6, margin_type="EXTEND", use_clear=True,
                            target="IMAGE_TEXTURES")
        return C.img_to_np(img).copy()

    # R = nz (0..1), G = hauteur / 3, B = x ; puis R = y, G = alpha (texel cuit)
    g1 = bake("EMIT", C._comb(nt, C._math(nt, "ADD", C._math(nt, "MULTIPLY", N[2], 0.5), 0.5),
                              C._math(nt, "DIVIDE", P[2], 3.0), C._math(nt, "DIVIDE", C._math(nt, "ADD", P[0], 2.0), 4.0)))
    g2 = bake("EMIT", C._comb(nt, C._math(nt, "DIVIDE", C._math(nt, "ADD", P[1], 8.0), 12.0), 0.0, 0.0))
    ao = bake("AO", samples=samples_ao)
    for o in hidden:
        o.hide_render = False
    hbo.data.materials.clear()
    bpy.data.materials.remove(m)
    bpy.data.images.remove(img)
    return {"nz": g1[..., 0] * 2 - 1, "hz": g1[..., 1] * 3.0, "px": g1[..., 2] * 4 - 2, "py": g2[..., 0] * 12 - 8,
            "ao": ao[..., 0], "cov": g1[..., 3]}


# ------------------------------------------------------------------ bruits (numpy, graines fixes)
def _hash(ix, iy, iz, seed):
    n = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return (n & 0xFFFF).astype(np.float32) / 65535.0


def vnoise(x, y, z, seed=1):
    with np.errstate(over="ignore"):
        ix, iy, iz = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64), np.floor(z).astype(np.int64)
        fx, fy, fz = x - ix, y - iy, z - iz
        ux, uy, uz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
        out = 0.0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    wgt = (ux if dx else 1 - ux) * (uy if dy else 1 - uy) * (uz if dz else 1 - uz)
                    out = out + wgt * _hash(ix + dx, iy + dy, iz + dz, seed)
    return out


def fbm(x, y, z, seed=1, octaves=4):
    s, a, tot, v = 1.0, 1.0, 0.0, 0.0
    for o in range(octaves):
        v = v + a * vnoise(x * s, y * s, z * s, seed + o * 17)
        tot += a; s *= 2.03; a *= 0.5
    return v / tot


# ------------------------------------------------------------------ peinture
def lum(c):
    return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


def tone(c, k_lo, k_hi, e0=65.0, e1=160.0):
    """Comprime les clairs : x k_lo dans les sombres, x k_hi dans les clairs (luminance e0 -> e1)."""
    k = k_lo - (k_lo - k_hi) * C.smooth(e0, e1, lum(c))
    return c * k[..., None]


def warm(c, amt, tint=(1.04, 1.0, 0.86)):
    """Vers un gris chaud de même luminance (le gris froid paraissait lavande à l'écran)."""
    w = lum(c)[..., None] * np.asarray(tint, np.float32)
    return c + (w - c) * amt


def copper_mask(c):
    mx = c.max(-1); mn = c.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0.0)
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    return (s > 0.22) & (hue > 8) & (hue < 48)


def coque_mask(sa, zone, seuil=105.0, k=4):
    """14/12/2026 : la coque de la soucoupe dans le carré B (le grand croissant clair et lisse, la tôle du disque),
    à part de la mécanique qu'on voit par la déchirure (bobines, cuivre, panneaux sombres) : gris clair peu saturé de
    soucoupe.png, joints des panneaux bouchés (moyenne sur (2k+1)² px, puis seuil)."""
    L = lum(sa)
    mx, mn = sa.max(-1), sa.min(-1)
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    m = ((L > seuil) & (sat < 0.20) & zone).astype(np.float32)
    # moyenne glissante par sommes cumulées (numpy seul)
    pad = np.pad(m, k + 1, mode="edge")
    S = pad.cumsum(0).cumsum(1)
    n = 2 * k + 1
    a = (S[n:, n:] - S[:-n, n:] - S[n:, :-n] + S[:-n, :-n]) / (n * n)
    a = a[:m.shape[0], :m.shape[1]]
    return (a > 0.5) & zone


def salir_moitie_b(sa, P, lisible=True):
    """Version A sur le carré de la moitié B (sa : h x w x 3 en 0-255, ligne 0 = bas ; P : passes du même carré).
    Ne change que les texels cuits (cov) : le fond de l'atlas reste tel quel.
    lisible (14/12/2026, D2) : en jeu, la moitié B se lisait comme « un tas de tôle grise froissée hérissée de
    pointes » (capture du banc) : la coque, assombrie comme la mécanique, se confondait avec elle. La coque
    (coque_mask) garde donc un métal clair et lisse (moins de crasse, occlusion plus douce) et son bord arrondi (côtés
    de la coque) s'éclaircit en un liseré net ; la mécanique et la déchirure restent sombres : on lit un morceau de
    disque qui montre ses entrailles. La forme (moitié B du cratère) ne change pas. lisible=False : la version A."""
    c = sa.astype(np.float32).copy()
    zone = P["cov"] > 0.5
    nz, hz, px, py = P["nz"], P["hz"], P["px"], P["py"]
    ao = np.clip(P["ao"], 0, 1)
    up = nz > 0.55
    side = np.abs(nz) <= 0.55
    hull = coque_mask(sa, zone) if lisible else np.zeros(zone.shape, bool)
    kh = np.where(hull, 0.40, 1.0)               # force de la crasse : 40 % sur la coque
    cu = copper_mask(c)
    c = np.where(hull[..., None], tone(c, 0.96, 0.86), tone(c, 0.88, 0.68))
    c = np.where(cu[..., None], c * np.array([0.92, 0.94, 0.94], np.float32),
                 warm(c, np.where(hull, 0.35, 0.6)[..., None]))
    c = c * np.where(hull, 0.80 + 0.20 * ao, 0.60 + 0.40 * ao ** 1.3)[..., None]
    # coulures verticales sur les côtés (pluie et crasse) : bruit étiré en hauteur
    ns = fbm(px * 9.0, py * 9.0, hz * 0.8, seed=3)
    c = C.mixc(c, (62, 56, 46), np.clip(C.smooth(0.48, 0.74, ns) * 0.55 * side * kh, 0, 0.55))
    # sur le dessus : crasse qui coule vers le bord rond, en traînées
    nt_ = fbm(px * 1.1, py * 8.0, hz * 1.0, seed=5)
    c = C.mixc(c, (74, 68, 56), np.clip(C.smooth(0.55, 0.78, nt_) * 0.40 * up * kh, 0, 0.40))
    # film de crasse en plaques
    nb = fbm(px * 1.4, py * 1.4, hz * 1.4, seed=11)
    c = C.mixc(c, (88, 80, 64), C.smooth(0.42, 0.72, nb) * 0.30 * kh)
    # poussière de la route sur le bas, projetée
    nd = fbm(px * 5.0, py * 5.0, hz * 5.0, seed=21)
    kd = C.smooth(1.55, 0.85, hz) * (0.45 + 0.7 * nd) * (~up) * kh
    c = C.mixc(c, (104, 90, 68), np.clip(kd, 0, 0.6))
    # voile de poussière sur ce qui regarde le ciel (plus chaud et plus sombre que le métal clair)
    c = np.where(up[..., None], C.mixc(c, (110, 100, 80), 0.16 * (0.6 + 0.7 * nb) * kh), c)
    if lisible:
        # le bord arrondi du disque (côtés de la coque) : liseré clair et lisse, métal un peu chaud
        rim = hull & side
        c = np.where(rim[..., None], C.mixc(c, (172, 168, 156), 0.45), c)
    rng = np.random.default_rng(SEED)
    c = c + ((rng.random(c.shape[:2], dtype=np.float32) - 0.5) * 2 * 4.0)[..., None]
    out = sa.astype(np.float32).copy()
    out[zone] = np.clip(c, 0, 255)[zone]
    return out


def assombrir_tole(c, tole):
    """Tôle larmée de la remorque (tole : masque de la catégorie « tole », même taille que c) : -16 % et un gris un peu
    plus chaud. Discret : le motif, l'usure et la poussière restent."""
    k = np.asarray(tole, np.float32)[..., None]
    d = warm(c * 0.84, 0.35)
    return c + (d - c) * k


def stats(c, sel):
    """Luminance p5 / p50 / p95 / p99 des texels choisis (0-255)."""
    L = lum(c[sel])
    return {"p5": round(float(np.percentile(L, 5)), 1), "p50": round(float(np.percentile(L, 50)), 1),
            "p95": round(float(np.percentile(L, 95)), 1), "p99": round(float(np.percentile(L, 99)), 1),
            "texels": int(sel.sum())}
