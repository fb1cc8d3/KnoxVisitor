#!/usr/bin/env python3
"""Knox Visitor 0.1 : la soucoupe V2 « La Brisée » découpée en un morceau par case du jeu (Python standard).

    python3 -I -B dev/soucoupe/refaire.py                  (tout : soucoupe, props, banc, images de contrôle)
    python3 -I -B dev/soucoupe/decoupe_soucoupe.py [--seuil=0.40] [--sources=<dossier>]   (la soucoupe seule)

Étapes :
1. Lit les sources (dev/soucoupe/sources/sources.json) : un .x par groupe, moitié A (grande moitié, dôme fendu),
   moitié B (relevée sur sa tranche), D (débris au sol : halo, cristal, éclats), et la texture. Ces fichiers sont
   écrits par sources_depuis_constructeurs.py (make_saucer.py 2 --sans-sol, séparé en groupes : build_groups) ou
   remplacés à la main par une nouvelle version (même repère, même dépliage de texture).
2. Tourne la scène de 90 degrés (sens inverse des aiguilles, vue de dessus) : les rendus choisis par le joueur sont
   vus du sud-ouest, la caméra du jeu regarde du sud-est vers le nord-ouest (IsoUtils : écran x = (x - y) * 32,
   écran y = (x + y) * 16 ; capture du site 0.3.0 : le sillon nord-ouest monte tout droit à l'écran). Après ce quart
   de tour, le jeu montre la soucoupe comme rendu_v2.png.
3. Coupe chaque groupe au bord des cases (1 case = 1 m) : un morceau par case, coordonnées relatives au centre de
   sa case. Un morceau ne dépasse jamais de sa case, donc jamais du tampon de son bloc de 8 x 8 cases.
4. Passe dans le repère des fichiers .x du jeu : +X = ouest, +Y = haut, +Z = sud (même repère que la rampe vanilla
   ramps_01 et les radios appliances_radio_01 de media/spriteModels.txt, voir docs/soucoupe.md), donc miroir en X et
   ordre des sommets inversé (volume signé positif, comme les .x vanilla).
5. Écrit dans le mod :
   - media/models_X/KnoxVisitor/Saucer/<Nom>.x (un fichier par morceau) ;
   - (0.7.0) chaque .x cite sa propre texture, <Nom>.png, et garde les uv de la grande texture des sources :
     dev/blender/soucoupe_textures.py (lancé par refaire.py) fait ensuite media/textures/KnoxVisitor/Saucer/<Nom>.png
     et récrit ces uv ; avant la 0.7.0, une seule texture media/textures/KnoxVisitor/Saucer.png pour tous les
     morceaux (le jeu la réduisait à 256 px : soucoupe floue) ;
   - media/scripts/KnoxVisitor/KV_Saucer{A,B,D}.txt : un bloc « model » et quatre blocs « spriteModel »
     (rotations 0, 90, 180, 270) par morceau ;
   - media/lua/server/KnoxVisitor/KV_SaucerData.lua : cases de chaque groupe, collision, place des groupes.

--seuil : part de la case couverte par la coque (moitiés A et B) à partir de laquelle la case bloque le passage.
--miroir : autre hypothèse sur l'importeur .x (s'il ne retournait pas le fichier) : .x écrits avec X = ouest et
  Z = nord, sans miroir. Seulement si le premier essai en jeu montre chaque morceau retourné nord-sud dans sa case.
"""
import importlib.util, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MEDIA = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media")
MODULE = "KnoxVisitor"
TEXTURE = "KnoxVisitor/Saucer"     # 0.7.0 : dossier des textures, une par morceau (TEXTURE/<morceau>)
MESH_DIR = "KnoxVisitor/Saucer"
GROUPS = ("A", "B", "D")
ROTS = (0, 90, 180, 270)
# rotation du jeu (sens des aiguilles, vue de dessus) -> valeur « rotate » Y du spriteModel. Le jeu applique
# Matrix4f.rotateXYZ(rx, -ry, rz) (IsoObjectModelDrawer.renderMain @719-761) ; rotateY(+90) envoie +Z (sud) vers
# +X (ouest) : un quart de tour dans le sens des aiguilles = ry 270.
ROTATE_Y = {0: 0.0, 90: 270.0, 180: 180.0, 270: 90.0}
EPS = 1e-9


def load_make_saucer():
    spec = importlib.util.spec_from_file_location("make_saucer", os.path.join(HERE, "make_saucer.py"))
    ms = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(ms)
    return ms


# ---------------------------------------------------------------------------------------------- 1. construction
def build_groups(MS):
    """Construit la V2 sans sol comme make_saucer.build('2', sol=False) ; renvoie le modèle entier (V, N, UV, F),
    le groupe de chaque triangle et le rectangle du sol (pour la texture)."""
    recorded = []
    orig_finish, orig_finalize = MS.finish_saucer, MS.finalize
    tri_group = []

    def finish(pieces, s=1.0, ky=1.0):
        out = orig_finish(pieces, s, ky)
        recorded.append(out)
        return out

    def finalize(pieces):
        # même résultat que finalize(pieces) : chaque morceau est traité seul puis mis bout à bout
        ida = {id(p) for p in recorded[0]}
        idb = {id(p) for p in recorded[1]}
        V, N, UV, F = [], [], [], []
        for pc in pieces:
            g = "A" if id(pc) in ida else "B" if id(pc) in idb else "D"
            v, n, uv, f = orig_finalize([pc])
            base = len(V)
            V += v; N += n; UV += uv
            F += [(a + base, b + base, c + base) for a, b, c in f]
            tri_group.extend([g] * len(f))
        return V, N, UV, F

    MS.finish_saucer, MS.finalize = finish, finalize
    try:
        title, V, N, UV, F, grect, centre = MS.build("2", sol=False)
    finally:
        MS.finish_saucer, MS.finalize = orig_finish, orig_finalize
    assert len(recorded) == 2, "make_saucer.build_v2 a changé : deux moitiés attendues"
    assert len(tri_group) == len(F)
    return V, N, UV, F, tri_group, grect


# ---------------------------------------------------------------------------------------------- 2. repère du jeu
def to_world(p):
    """Fichier du constructeur (X est, Y haut, Z sud ; vu du sud-ouest) -> monde du jeu (est, haut, sud) après le
    quart de tour : le côté tourné vers le sud-ouest regarde le sud-est (caméra du jeu)."""
    x, y, z = p
    return (z, y, -x)


# ---------------------------------------------------------------------------------------------- 3. découpe
def clip(poly, axis, c, keep_ge):
    """Coupe un polygone (sommets = (pos, nrm, uv)) par le plan pos[axis] = c ; garde pos[axis] >= c (ou <= c).
    Le point d'une arête coupée est calculé dans un ordre fixe : deux cases voisines obtiennent le même point."""
    if not poly:
        return poly
    def inside(v):
        return v[0][axis] >= c - 1e-12 if keep_ge else v[0][axis] <= c + 1e-12
    out = []
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ia, ib = inside(a), inside(b)
        if ia:
            out.append(a)
        if ia != ib:
            p, q = (a, b) if a[0] <= b[0] else (b, a)
            t = (c - p[0][axis]) / (q[0][axis] - p[0][axis])
            pos = [p[0][i] + (q[0][i] - p[0][i]) * t for i in range(3)]
            pos[axis] = c
            nrm = [p[1][i] + (q[1][i] - p[1][i]) * t for i in range(3)]
            ln = math.sqrt(sum(x * x for x in nrm)) or 1.0
            nrm = [x / ln for x in nrm]
            uv = [p[2][i] + (q[2][i] - p[2][i]) * t for i in range(2)]
            out.append((tuple(pos), tuple(nrm), tuple(uv)))
    return out


def tri_area(a, b, c):
    u = [b[i] - a[i] for i in range(3)]
    w = [c[i] - a[i] for i in range(3)]
    x = (u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0])
    return 0.5 * math.sqrt(x[0] ** 2 + x[1] ** 2 + x[2] ** 2)


def tile_of(v, ph):
    return int(math.floor(v - ph + 0.5))


def sample_points(tris):
    """Points semés sur les triangles (pas d'environ 5 cm) : sert à choisir le calage de la grille des cases."""
    pts = []
    for a, b, c in tris:
        la = max(math.dist(a, b), math.dist(b, c), math.dist(c, a))
        n = max(1, int(la / 0.05) + 1)
        for i in range(n + 1):
            for j in range(n + 1 - i):
                u, v = i / n, j / n
                pts.append((a[0] + (b[0] - a[0]) * u + (c[0] - a[0]) * v, a[2] + (b[2] - a[2]) * u + (c[2] - a[2]) * v))
    return pts


def choose_phase(groups_tris):
    """Calage (pe, ps) de la grille des cases, commun aux trois groupes (la scène entière se recolle exactement) :
    le moins de cases possible, puis le calage le plus proche de 0."""
    pts = []
    for tris in groups_tris.values():
        pts += sample_points([(t[0][0], t[1][0], t[2][0]) for t in tris])
    pts = sorted(set((round(x, 3), round(z, 3)) for x, z in pts))
    best = None
    for i in range(-5, 5):
        for j in range(-5, 5):
            pe, ps = i / 10.0, j / 10.0
            n = len({(tile_of(x, pe), tile_of(z, ps)) for x, z in pts})
            key = (n, abs(pe) + abs(ps))
            if best is None or key < best[0]:
                best = (key, pe, ps)
    return best[1], best[2]


def cut(tris, pe, ps):
    """tris : [(v0, v1, v2)] avec v = (pos monde, nrm monde, uv). Renvoie {(i, j): [triangles locaux au centre de
    la case]} et l'aire totale coupée."""
    tiles = {}
    total = 0.0
    for tri in tris:
        es = [v[0][0] for v in tri]; ss = [v[0][2] for v in tri]
        i0, i1 = tile_of(min(es), pe), tile_of(max(es), pe)
        j0, j1 = tile_of(min(ss), ps), tile_of(max(ss), ps)
        for j in range(j0, j1 + 1):
            row = clip(list(tri), 2, ps + j - 0.5, True)
            row = clip(row, 2, ps + j + 0.5, False)
            if len(row) < 3:
                continue
            for i in range(i0, i1 + 1):
                poly = clip(row, 0, pe + i - 0.5, True)
                poly = clip(poly, 0, pe + i + 0.5, False)
                if len(poly) < 3:
                    continue
                ce, cs = pe + i, ps + j
                loc = [((v[0][0] - ce, v[0][1], v[0][2] - cs), v[1], v[2]) for v in poly]
                for k in range(1, len(loc) - 1):
                    a, b, c = loc[0], loc[k], loc[k + 1]
                    ar = tri_area(a[0], b[0], c[0])
                    if ar > 1e-10:
                        tiles.setdefault((i, j), []).append((a, b, c))
                        total += ar
    return tiles, total


def coverage(tris, pe, ps, n=8):
    """Part de chaque case couverte par la projection (vue de dessus) des triangles."""
    hit = set()
    for tri in tris:
        (ax, _, az), (bx, _, bz), (cx, _, cz) = (v[0] for v in tri)
        den = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
        if abs(den) < 1e-12:
            continue
        x0, x1 = min(ax, bx, cx), max(ax, bx, cx)
        z0, z1 = min(az, bz, cz), max(az, bz, cz)
        k0 = int(math.floor((x0 - pe + 0.5) * n)); k1 = int(math.floor((x1 - pe + 0.5) * n))
        m0 = int(math.floor((z0 - ps + 0.5) * n)); m1 = int(math.floor((z1 - ps + 0.5) * n))
        for k in range(k0, k1 + 1):
            px = pe - 0.5 + (k + 0.5) / n
            for m in range(m0, m1 + 1):
                pz = ps - 0.5 + (m + 0.5) / n
                l1 = ((bz - cz) * (px - cx) + (cx - bx) * (pz - cz)) / den
                l2 = ((cz - az) * (px - cx) + (ax - cx) * (pz - cz)) / den
                if l1 >= -1e-9 and l2 >= -1e-9 and l1 + l2 <= 1 + 1e-9:
                    hit.add((k, m))
    cov = {}
    for k, m in hit:
        key = (k // n, m // n)
        cov[key] = cov.get(key, 0) + 1
    return {key: c / (n * n) for key, c in cov.items()}


# ---------------------------------------------------------------------------------------------- 4. fichiers
def to_file(v, mirror=True):
    """Monde local (est, haut, sud) -> repère .x du jeu (+X ouest, +Y haut, +Z sud) : un miroir.
    Sans miroir (--miroir) : +X ouest, +Z nord, un demi-tour."""
    (e, y, s), (ne, ny, ns), uv = v
    if mirror:
        return (-e, y, s), (-ne, ny, ns), uv
    return (-e, y, -s), (-ne, ny, -ns), uv


def piece_mesh(tris, mirror=True):
    """Sommets partagés (position, normale, uv identiques), triangles dans l'ordre inverse (miroir)."""
    index = {}
    V, N, UV, F = [], [], [], []
    for tri in tris:
        ids = []
        for v in tri:
            p, n, uv = to_file(v, mirror)
            key = (tuple(round(x, 6) for x in p), tuple(round(x, 6) for x in n), tuple(round(x, 6) for x in uv))
            if key not in index:
                index[key] = len(V)
                V.append(key[0]); N.append(key[1]); UV.append(key[2])
            ids.append(index[key])
        a, b, c = ids
        if len({a, b, c}) < 3:
            continue
        F.append((a, c, b) if mirror else (a, b, c))
    return V, N, UV, F


def write_x(MS, path, V, F, N, UV, name, texfile):
    L = ["xof 0303txt 0032"]
    L += MS.TEMPLATES.strip("\n").split("\n")
    L += ["", f"Material {name}_Material {{", " 1.000000;1.000000;1.000000;1.000000;;", " 9.999999;",
          " 0.000000;0.000000;0.000000;;", " 0.000000;0.000000;0.000000;;", "", " TextureFilename {",
          f'  "{texfile}";', " }", "}", "", f"Frame {name} {{", " ", "", " FrameTransformMatrix {",
          "  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;",
          " }", "", f" Mesh {name} {{", f"  {len(V)};"]
    def rows(items, fmt, indent):
        return [indent + fmt(it) + (";;" if i == len(items) - 1 else ";,") for i, it in enumerate(items)]
    f6 = lambda t: ";".join(f"{c:.6f}" for c in t)
    tri = lambda t: "3;" + ",".join(str(i) for i in t)
    L += rows(V, f6, "  ")
    L += [f"  {len(F)};"] + rows(F, tri, "  ")
    L += ["", "  MeshNormals {", f"   {len(N)};"] + rows(N, f6, "   ")
    L += [f"   {len(F)};"] + rows(F, tri, "   ") + ["  }"]
    L += ["", "  MeshMaterialList {", "   1;", f"   {len(F)};"]
    L += ["   0" + (";" if i == len(F) - 1 else ",") for i in range(len(F))]
    L += [f"   {{ {name}_Material }}", "  }"]
    L += ["", "  MeshTextureCoords c1 {", f"   {len(UV)};"] + rows(UV, f6, "   ") + ["  }", " }", "}", ""]
    data = "\n".join(L)
    data = data.replace("-0.000000", "0.000000")
    with open(path, "w", newline="\n") as f:
        f.write(data)


def tag(dx, dy):
    return ("E%d" % dx if dx >= 0 else "W%d" % -dx) + ("S%d" % dy if dy >= 0 else "N%d" % -dy)


def script_text(group, pieces):
    L = ["/* Knox Visitor : soucoupe V2, groupe %s (%s). Fichier généré par dev/soucoupe/decoupe_soucoupe.py."
         % (group, {"A": "grande moitié, dôme fendu", "B": "moitié relevée sur sa tranche",
                    "D": "débris au sol"}[group]),
         "   Un morceau par case : « model » = maillage du morceau (repère .x du jeu, centre de la case),",
         "   « spriteModel » <nom>_r<rotation> = ce morceau tourné de 0, 90, 180 ou 270 degrés (sens des aiguilles,",
         "   vu de dessus) autour du centre de sa case ; KV_Saucer.lua le donne à l'objet avec setSpriteModelName. */",
         "", "module %s" % MODULE, "{", "    imports", "    {", "        Base", "    }", ""]
    for pc in pieces:
        name = pc["model"]
        L += ["    model %s" % name, "    {", "        mesh = %s/%s," % (MESH_DIR, name), "        texture = %s/%s," % (TEXTURE, name),
              "        static = true,", "        undoCoreScale = true,", "    }", ""]
        for r in ROTS:
            L += ["    spriteModel %s_r%d" % (name, r), "    {", "        modelScript = %s.%s," % (MODULE, name),
                  "        translate = 0.0 0.0 0.0,", "        rotate = 0.0 %.1f 0.0," % ROTATE_Y[r], "        scale = 1.0,",
                  "    }", ""]
    L += ["}", ""]
    return "\n".join(L)


def lua_data(groups, pair, seuil, mirror):
    L = ["-- Knox Visitor : cases de la soucoupe V2, par groupe. Généré par dev/soucoupe/decoupe_soucoupe.py : ne pas",
         "-- modifier à la main (relancer l'outil). dx = vers l'est, dy = vers le sud, en cases, depuis la case qui sert",
         "-- de centre au groupe (rotation 0). model = bloc « model » de media/scripts/KnoxVisitor/KV_Saucer<groupe>.txt ;",
         "-- solid = la case bloque le passage (coque sur au moins %d %% de la case) ; h = hauteur du morceau (m)."
         % round(seuil * 100),
         "-- pair = place de chaque groupe pour recomposer la scène du rendu (centre de la scène en 0, 0).",
         "",
         "KnoxVisitor = KnoxVisitor or {}",
         "",
         "KnoxVisitor.SaucerData = {",
         "    version = 1,",
         "    mirrorX = %s," % ("true" if mirror else "false"),
         "    groups = {"]
    for g in GROUPS:
        L.append("        %s = {" % g)
        for pc in groups[g]:
            L.append("            { dx = %d, dy = %d, model = \"%s\", solid = %s, h = %.2f }," % (
                pc["dx"], pc["dy"], pc["model"], "true" if pc["solid"] else "false", pc["h"]))
        L.append("        },")
    L.append("    },")
    L.append("    pair = {")
    for g in GROUPS:
        L.append("        %s = { dx = %d, dy = %d }," % (g, pair[g][0], pair[g][1]))
    L += ["    },", "}", ""]
    return "\n".join(L)


def ascii_map(groups, pair):
    """Plan des cases de la scène (rotation 0), nord en haut : A/B = case bloquante, a/b = case libre, d = débris."""
    cells = {}
    for g in GROUPS:
        ox, oy = pair[g]
        for pc in groups[g]:
            k = (ox + pc["dx"], oy + pc["dy"])
            ch = g if pc["solid"] else g.lower()
            cells[k] = ch if k not in cells else "*"
    xs = [k[0] for k in cells]; ys = [k[1] for k in cells]
    lines = []
    for y in range(min(ys), max(ys) + 1):
        lines.append("".join(("+" if (x, y) == (0, 0) and (x, y) not in cells else cells.get((x, y), "."))
                             for x in range(min(xs), max(xs) + 1)))
    return "\n".join(lines)


# ---------------------------------------------------------------------------------------------- principal
SOURCES = os.path.join(HERE, "sources")


def read_part(path):
    """Un .x source (repère des constructeurs : mètres, +X est, +Y haut, +Z sud, vu du sud-ouest) -> triangles monde
    (pos, nrm, uv) après le quart de tour."""
    sys.path.insert(0, HERE)
    from rendu3d import parse_x
    v, faces, n, nf, uv = parse_x(path)
    tris = []
    for fi, face in enumerate(faces):
        nface = nf[fi] if nf else face
        for k in range(1, len(face) - 1):
            ids = (face[0], face[k], face[k + 1]); nids = (nface[0], nface[k], nface[k + 1])
            tris.append(tuple((to_world(v[i]), to_world(n[j]), uv[i]) for i, j in zip(ids, nids)))
    return tris


def manifest(src=SOURCES):
    import json
    with open(os.path.join(src, "sources.json"), encoding="utf-8") as f:
        return json.load(f)


def cut_saucer(src=SOURCES, seuil=0.40, mirror=True):
    """Découpe la soucoupe depuis les sources (sources.json : un .x par groupe A, B, D + la texture) et écrit le mod."""
    MS = load_make_saucer()
    spec = manifest(src)["soucoupe"]
    tris = {g: read_part(os.path.join(src, spec["groupes"][g])) for g in GROUPS}
    area0 = {g: sum(tri_area(t[0][0], t[1][0], t[2][0]) for t in tris[g]) for g in GROUPS}
    allv = [v[0] for g in GROUPS for t in tris[g] for v in t]
    cal = spec.get("calage")
    if cal:
        # calage fixé (sources.json) : celui de la soucoupe validée en jeu (0.1.x). Les cases du monde ne bougent pas
        # quand la soucoupe est refaite ; le centre de la scène reste sur la même case.
        pe, ps = cal["est"], cal["sud"]
        oc = tuple(cal["centre"])
    else:
        pe, ps = choose_phase(tris)
        oc = (tile_of((min(p[0] for p in allv) + max(p[0] for p in allv)) / 2, pe),
              tile_of((min(p[2] for p in allv) + max(p[2] for p in allv)) / 2, ps))

    groups, pair, report = {}, {}, []
    for g in GROUPS:
        tiles, area1 = cut(tris[g], pe, ps)
        assert abs(area1 - area0[g]) < 1e-6 * max(1.0, area0[g]), (g, area0[g], area1)
        cov = coverage(tris[g], pe, ps) if g != "D" else {}
        pv = [v[0] for t in tris[g] for v in t]
        # case centre : la case occupée la plus proche du milieu du groupe (rotation autour d'elle) ; 0.7.0 : fixée
        # par le calage (sources.json, « origines ») quand il la donne, pour que les morceaux gardent leur nom
        mx = ((min(p[0] for p in pv) + max(p[0] for p in pv)) / 2 - pe, (min(p[2] for p in pv) + max(p[2] for p in pv)) / 2 - ps)
        fixe = (cal or {}).get("origines", {}).get(g)
        if fixe:
            origin = (oc[0] + fixe[0], oc[1] + fixe[1])
            if origin not in tiles:
                sys.exit("decoupe_soucoupe.py : la case centre fixée du groupe %s (%s) est vide" % (g, fixe))
        else:
            origin = min(tiles, key=lambda k: ((k[0] - mx[0]) ** 2 + (k[1] - mx[1]) ** 2, k))
        pair[g] = (origin[0] - oc[0], origin[1] - oc[1])
        pieces = []
        for (i, j) in sorted(tiles, key=lambda k: (k[1], k[0])):
            dx, dy = i - origin[0], j - origin[1]
            tl = tiles[(i, j)]
            for t in tl:
                for v in t:
                    assert -0.5 - EPS <= v[0][0] <= 0.5 + EPS and -0.5 - EPS <= v[0][2] <= 0.5 + EPS
            pieces.append(dict(dx=dx, dy=dy, model="Saucer%s_%s" % (g, tag(dx, dy)), tris=tl,
                               solid=cov.get((i, j), 0.0) >= seuil, cov=cov.get((i, j), 0.0),
                               h=max(v[0][1] for t in tl for v in t)))
        groups[g] = pieces
        report.append("%s : %d morceaux (%d bloquants), %d triangles avant, %d après ; aire %.4f m2 = %.4f m2"
                      % (g, len(pieces), sum(1 for p in pieces if p["solid"]), len(tris[g]),
                         sum(len(p["tris"]) for p in pieces), area0[g], area1))

    # fichiers
    mdir = os.path.join(MEDIA, "models_X", *MESH_DIR.split("/"))
    os.makedirs(mdir, exist_ok=True)
    for fn in os.listdir(mdir):
        if fn.endswith(".x"):
            os.remove(os.path.join(mdir, fn))
    nverts = 0
    for g in GROUPS:
        for pc in groups[g]:
            Vp, Np, UVp, Fp = piece_mesh(pc["tris"], mirror)
            nverts += len(Vp)
            # 0.7.0 : le .x cite la texture du morceau ; ses uv restent ceux de la grande texture (sources) jusqu'à
            # dev/blender/soucoupe_textures.py, qui fait la texture du morceau et récrit les uv (refaire.py le lance)
            write_x(MS, os.path.join(mdir, pc["model"] + ".x"), Vp, Fp, Np, UVp, pc["model"], pc["model"] + ".png")
    old = os.path.join(MEDIA, "textures", "KnoxVisitor", "Saucer.png")
    if os.path.exists(old):
        os.remove(old)      # la grande texture d'avant la 0.7.0 : plus aucun modèle ne la cite
    sdir = os.path.join(MEDIA, "scripts", "KnoxVisitor")
    os.makedirs(sdir, exist_ok=True)
    for g in GROUPS:
        with open(os.path.join(sdir, "KV_Saucer%s.txt" % g), "w", newline="\n") as f:
            f.write(script_text(g, groups[g]))
    ldir = os.path.join(MEDIA, "lua", "server", "KnoxVisitor")
    os.makedirs(ldir, exist_ok=True)
    with open(os.path.join(ldir, "KV_SaucerData.lua"), "w", newline="\n") as f:
        f.write(lua_data(groups, pair, seuil, mirror))

    print("calage de la grille : est %+.1f, sud %+.1f ; seuil de collision %.2f ; miroir X %s" % (pe, ps, seuil, mirror))
    for r in report:
        print(r)
    print("groupes dans la scène :", ", ".join("%s (%+d, %+d)" % (g, pair[g][0], pair[g][1]) for g in GROUPS))
    print("sommets écrits : %d" % nverts)
    print("plan (nord en haut ; A/B bloquant, a/b libre, d débris, * deux groupes) :")
    print(ascii_map(groups, pair))
    for g in ("A", "B"):
        print("couverture %s :" % g, " ".join("%s=%.2f" % (p["model"][8:], p["cov"]) for p in groups[g]))


def main():
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    cut_saucer(opts.get("sources", SOURCES), float(opts.get("seuil", "0.40")), "miroir" not in opts)


if __name__ == "__main__":
    main()
