"""Knox Visitor 0.7.0 : une texture par morceau de la soucoupe (cratère et moitié B du camion statique).

    blender -b --factory-startup -P dev/blender/soucoupe_textures.py        (lancé par dev/soucoupe/refaire.py)

Pourquoi (essai en jeu du 19/12/2026, page de choix de l'ovni) : avec ses réglages par défaut, le jeu réduit toutes les
textures des objets du monde à 256 px (option maxTextureSize=1 ; 2 = 512, 3 = 1 024, 4 = 2 048). La soucoupe avait une
seule texture de 1 024 px pour ses 70 morceaux : en jeu, la moitié A n'avait plus que 17 pixels par mètre, et la
moitié B 12. Une petite texture par morceau (au plus 256 px, donc jamais réduite) garde les détails.

Ce que fait ce script, juste après la découpe (decoupe_soucoupe.py, decoupe_props.py), qui écrit chaque morceau avec
les uv de la grande texture et le nom de sa propre texture (scripts : texture = KnoxVisitor/Saucer/<morceau> ; .x :
"<morceau>.png") :
  1. lit chaque morceau (media/models_X/KnoxVisitor/Saucer/*.x et Props/TruckV1/TruckV1B_*.x) ;
  2. trouve ses îles d'uv (sommets aux mêmes uv reliés) et leur rectangle dans la peinture à 2 048 px
     (dev/soucoupe/sources/soucoupe_2048.png, écrite par soucoupe.py : la peinture avant sa réduction à 1 024) ;
  3. choisit la taille de sa texture (64, 128 ou 256 px) d'après la surface de ses îles, range les rectangles en
     rangées (marge de 3 px autour de chaque île) et réduit l'échelle si elles n'y tiennent pas ;
  4. recopie les pixels de chaque île (interpolation bilinéaire ; depuis la peinture à 1 024 quand l'échelle est
     sous 1/2) dans media/textures/KnoxVisitor/Saucer/<morceau>.png, le fond à la couleur moyenne du morceau, puis le
     grain de la soucoupe (± 4 sur 255, comme soucoupe.png, graine tirée du nom du morceau : deux passages donnent les
     mêmes octets) ;
  5. récrit les uv du .x (v = 0 en haut, comme les sources) ; rien d'autre ne change dans le fichier.
Écrit dev/soucoupe/textures_morceaux.json : taille, échelle et pixels par mètre de chaque morceau.
"""
import json
import math
import os
import re
import sys
import zlib

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MEDIA = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media")
SOURCES = os.path.join(ROOT, "dev", "soucoupe", "sources")
MASTER = os.path.join(SOURCES, "soucoupe_2048.png")
OUT_DIR = os.path.join(MEDIA, "textures", "KnoxVisitor", "Saucer")
REPORT = os.path.join(ROOT, "dev", "soucoupe", "textures_morceaux.json")
SIZES = (64, 128, 256)
PAD = 3            # pixels de marge autour de chaque île, dans la texture du morceau
FILL = 0.62        # part de la texture que les rectangles des îles peuvent remplir (rangées)


# ------------------------------------------------------------------ images
def load(path):
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(h, w, 4)[::-1, :, :3].copy()          # ligne 0 = haut (comme les uv des .x)


def save(arr, path):
    h, w = arr.shape[:2]
    a = np.concatenate([arr[::-1], np.ones((h, w, 1), np.float32)], axis=2)
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.clip(a, 0, 1).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def bilinear(src, xs, ys):
    """src (h, w, 3) ; xs, ys : coordonnées continues (centre du pixel i = i + 0,5)."""
    h, w = src.shape[:2]
    x = np.clip(xs - 0.5, 0, w - 1)
    y = np.clip(ys - 0.5, 0, h - 1)
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    x1 = np.minimum(x0 + 1, w - 1); y1 = np.minimum(y0 + 1, h - 1)
    fx = (x - x0)[..., None]; fy = (y - y0)[..., None]
    top = src[y0, x0] * (1 - fx) + src[y0, x1] * fx
    bot = src[y1, x0] * (1 - fx) + src[y1, x1] * fx
    return top * (1 - fy) + bot * fy


# ------------------------------------------------------------------ fichiers .x
UV_RE = re.compile(r"(MeshTextureCoords \w* ?\{\s*)(\d+);\n(.*?);;", re.S)


def read_x(path):
    t = open(path, encoding="utf-8").read()
    m = re.search(r"Mesh \w+ \{\s*(\d+);(.*?);;\s*(\d+);(.*?);;", t, re.S)
    V = [tuple(map(float, r.strip().rstrip(";,").split(";")[:3])) for r in m.group(2).split(";,")]
    F = [tuple(map(int, r.strip().split(";")[1].split(","))) for r in m.group(4).split(";,")]
    u = UV_RE.search(t)
    UV = [tuple(map(float, r.strip().rstrip(";,").split(";")[:2])) for r in u.group(3).split(";,")]
    assert len(UV) == len(V), path
    return t, V, F, UV


def write_uv(path, t, UV):
    rows = ["   %.6f;%.6f" % (u, v) for u, v in UV]
    body = ";,\n".join(rows)
    new = UV_RE.sub(lambda m: m.group(1) + "%d;\n" % len(UV) + body + ";;", t, count=1)
    new = new.replace("-0.000000", "0.000000")
    with open(path, "w", newline="\n") as f:
        f.write(new)


# ------------------------------------------------------------------ îles et rangement
def islands(F, UV):
    parent = list(range(len(UV)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    key = {}
    for i, (u, v) in enumerate(UV):
        k = (round(u, 5), round(v, 5))
        if k in key:
            parent[find(i)] = find(key[k])
        else:
            key[k] = i
    for a, b, c in F:
        ra = find(a)
        parent[find(b)] = ra
        parent[find(c)] = ra
    groups = {}
    for i in range(len(UV)):
        groups.setdefault(find(i), set()).add(i)
    used = set(i for f in F for i in f)
    return [sorted(g & used) for g in groups.values() if g & used]


def pack(rects, T):
    """Rangées : rects = [(w, h)] en pixels entiers ; rend [(x, y)] ou None si ça ne tient pas dans T x T."""
    order = sorted(range(len(rects)), key=lambda i: -rects[i][1])
    pos = [None] * len(rects)
    x = y = row_h = 0
    for i in order:
        w, h = rects[i]
        if w > T or h > T:
            return None
        if x + w > T:
            x, y, row_h = 0, y + row_h, 0
        if y + h > T:
            return None
        pos[i] = (x, y)
        x += w
        row_h = max(row_h, h)
    return pos


def area3(V, F):
    s = 0.0
    for a, b, c in F:
        p, q, r = np.array(V[a]), np.array(V[b]), np.array(V[c])
        s += 0.5 * np.linalg.norm(np.cross(q - p, r - p))
    return s


def piece(path, name, M, M1):
    t, V, F, UV = read_x(path)
    MS = M.shape[0]
    isl = islands(F, UV)
    boxes = []
    for g in isl:
        us = [UV[i][0] * MS for i in g]; vs = [UV[i][1] * MS for i in g]
        boxes.append((min(us), min(vs), max(us), max(vs)))
    area_m = sum((b[2] - b[0] + 1) * (b[3] - b[1] + 1) for b in boxes)
    T = next((S for S in SIZES if area_m <= FILL * S * S), SIZES[-1])
    s = min(1.0, math.sqrt(FILL * T * T / max(area_m, 1.0)))
    while True:
        rects = [(int(math.ceil((b[2] - b[0]) * s)) + 2 * PAD, int(math.ceil((b[3] - b[1]) * s)) + 2 * PAD) for b in boxes]
        pos = pack(rects, T)
        if pos is not None:
            break
        s *= 0.93
    # source : la peinture à 2 048, ou à 1 024 si l'échelle est sous 1/2 (moins de crénelage)
    src, k = (M, 1.0) if s >= 0.5 else (M1, 0.5)
    out = np.zeros((T, T, 3), np.float32)
    newuv = list(UV)
    cols = []
    for g, b, (w, h), (ox, oy) in zip(isl, boxes, rects, pos):
        X = ox + np.arange(w) + 0.5
        Y = oy + np.arange(h) + 0.5
        xm = (X - ox - PAD) / s + b[0]
        ym = (Y - oy - PAD) / s + b[1]
        gx, gy = np.meshgrid(xm * k, ym * k)
        out[oy:oy + h, ox:ox + w] = bilinear(src, gx, gy)
        cols.append(out[oy + PAD:oy + h - PAD, ox + PAD:ox + w - PAD].reshape(-1, 3))
        for i in g:
            u, v = UV[i][0] * MS, UV[i][1] * MS
            newuv[i] = (((u - b[0]) * s + PAD + ox) / T, ((v - b[1]) * s + PAD + oy) / T)
    # fond : la couleur moyenne du morceau (ce qui n'est pas une île ne se voit qu'au loin, par les mipmaps)
    mean = np.concatenate([c for c in cols if c.size] or [np.zeros((1, 3), np.float32)]).mean(axis=0)
    mask = np.zeros((T, T), bool)
    for (w, h), (ox, oy) in zip(rects, pos):
        mask[oy:oy + h, ox:ox + w] = True
    out[~mask] = mean
    # grain de la soucoupe (soucoupe.py : convoi_commun.grain, amp 4 sur 255), à la taille de la texture du morceau
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    g = (rng.random((T, T), dtype=np.float32) - 0.5) * 2 * 4.0 / 255.0
    out = np.clip(out + g[..., None] * np.array([1.0, 1.0, 0.9], np.float32), 0.0, 1.0)
    save(out, os.path.join(OUT_DIR, name + ".png"))
    write_uv(path, t, newuv)
    a3 = area3(V, F)
    used = sum((r[0] - 2 * PAD) * (r[1] - 2 * PAD) for r in rects)
    return {"taille": T, "echelle": round(s, 3), "iles": len(isl), "surface_m2": round(a3, 3),
            "px_par_m": round(math.sqrt(used / a3), 1) if a3 > 1e-6 else None}


def main():
    M = load(MASTER)
    M1 = M.reshape(M.shape[0] // 2, 2, M.shape[1] // 2, 2, 3).mean(axis=(1, 3))
    os.makedirs(OUT_DIR, exist_ok=True)
    for fn in os.listdir(OUT_DIR):
        if fn.endswith(".png"):
            os.remove(os.path.join(OUT_DIR, fn))
    jobs = []
    d = os.path.join(MEDIA, "models_X", "KnoxVisitor", "Saucer")
    jobs += [(os.path.join(d, f), f[:-2]) for f in sorted(os.listdir(d)) if f.endswith(".x")]
    d = os.path.join(MEDIA, "models_X", "KnoxVisitor", "Props", "TruckV1")
    jobs += [(os.path.join(d, f), f[:-2]) for f in sorted(os.listdir(d)) if f.startswith("TruckV1B_") and f.endswith(".x")]
    rep = {}
    for path, name in jobs:
        t = open(path, encoding="utf-8").read()
        if '"%s.png";' % name not in t:
            sys.exit("soucoupe_textures.py : %s ne cite pas %s.png (relancer refaire.py : la découpe d'abord)" % (path, name))
        rep[name] = piece(path, name, M, M1)
    sizes = {}
    for r in rep.values():
        sizes[r["taille"]] = sizes.get(r["taille"], 0) + 1
    dens = sorted(r["px_par_m"] for r in rep.values() if r["px_par_m"] and r["surface_m2"] > 0.5)
    octets = sum(os.path.getsize(os.path.join(OUT_DIR, n + ".png")) for n in rep)
    resume = {"morceaux": len(rep), "tailles": {str(k): v for k, v in sorted(sizes.items())},
              "px_par_m_min_morceaux_de_plus_de_0_5_m2": dens[0] if dens else None,
              "px_par_m_median": dens[len(dens) // 2] if dens else None, "octets": octets}
    json.dump({"resume": resume, "morceaux": rep}, open(REPORT, "w"), indent=1, ensure_ascii=False)
    print("textures par morceau :", json.dumps(resume, ensure_ascii=False))


main()
