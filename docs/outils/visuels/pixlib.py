"""Petite bibliotheque de pixel art (bibliotheque standard seulement) pour les icones de mes mods.

Img : image RVBA ou chaque pixel vaut None (transparent) ou un tuple (r, g, b).
Les formes sont remplies par echantillonnage au centre des pixels (pas de flou, alpha 0 ou 255 comme le jeu).
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from png_rw import write as png_write, read as png_read


def C(h):
    """'#rrggbb' -> (r, g, b)"""
    h = h.lstrip('#'); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def hsh(*v):
    """bruit deterministe 0..1"""
    x = 0
    for k in v:
        x = (x * 1000003) ^ (int(k * 977) & 0xffffffff)
        x = (x ^ (x >> 13)) * 0x5bd1e995 & 0xffffffff
    x ^= x >> 15
    return (x & 0xffff) / 65535.0


N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
N8 = N4 + ((1, 1), (1, -1), (-1, 1), (-1, -1))


class Frame:
    """Repere affine : point local (u, v) -> pixel O + u*eu + v*ev."""
    def __init__(self, O, eu, ev):
        self.O, self.eu, self.ev = O, eu, ev
        self.det = eu[0] * ev[1] - eu[1] * ev[0]

    def to_px(self, u, v):
        return (self.O[0] + u * self.eu[0] + v * self.ev[0], self.O[1] + u * self.eu[1] + v * self.ev[1])

    def to_uv(self, x, y):
        dx, dy = x - self.O[0], y - self.O[1]
        u = (dx * self.ev[1] - dy * self.ev[0]) / self.det
        v = (self.eu[0] * dy - self.eu[1] * dx) / self.det
        return u, v


class Img:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = [None] * (w * h)

    def copy(self):
        o = Img(self.w, self.h); o.p = list(self.p); return o

    def inb(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def get(self, x, y):
        return self.p[y * self.w + x] if self.inb(x, y) else None

    def set(self, x, y, c):
        if self.inb(x, y):
            self.p[y * self.w + x] = c

    def pixels(self):
        for y in range(self.h):
            for x in range(self.w):
                yield x, y, self.p[y * self.w + x]

    # --- formes
    def poly(self, pts, c, where=None):
        """remplit un polygone (centre des pixels, regle pair-impair). where(x, y, ancien) -> bool limite."""
        ys = [p[1] for p in pts]
        for y in range(max(0, int(math.floor(min(ys)))), min(self.h, int(math.ceil(max(ys))) + 1)):
            cy = y + 0.5; xs = []
            for i in range(len(pts)):
                (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
                if (y0 <= cy < y1) or (y1 <= cy < y0):
                    xs.append(x0 + (cy - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for a, b in zip(xs[0::2], xs[1::2]):
                for x in range(max(0, int(math.ceil(a - 0.5))), min(self.w, int(math.ceil(b - 0.5)))):
                    if where is None or where(x, y, self.get(x, y)):
                        self.set(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c, where=None):
        for y in range(self.h):
            for x in range(self.w):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                    if where is None or where(x, y, self.get(x, y)):
                        self.set(x, y, c)

    def shader(self, fn):
        """fn(x, y, ancien) -> couleur, None (transparent) ou ... (Ellipsis = garder)"""
        for y in range(self.h):
            for x in range(self.w):
                r = fn(x, y, self.p[y * self.w + x])
                if r is not Ellipsis:
                    self.p[y * self.w + x] = r

    def line(self, x0, y0, x1, y1, c, where=None):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0); sx = 1 if x0 < x1 else -1; sy = 1 if y0 < y1 else -1; err = dx + dy
        while True:
            if where is None or where(x0, y0, self.get(x0, y0)):
                self.set(x0, y0, c)
            if x0 == x1 and y0 == y1: break
            e2 = 2 * err
            if e2 >= dy: err += dy; x0 += sx
            if e2 <= dx: err += dx; y0 += sy

    def run21(self, x, y, n, c, dx=1, where=None):
        """trait en escalier 2:1 (deux pixels par rangee), n marches, vers la droite (dx=1) ou la gauche."""
        for i in range(n):
            for k in (0, 1):
                xx, yy = x + dx * (2 * i + k), y + i
                if where is None or where(xx, yy, self.get(xx, yy)):
                    self.set(xx, yy, c)

    def stamp(self, rows, x, y, pal, where=None):
        """rows : liste de chaines ; pal : {car: couleur ou None pour effacer} ; '.' = rien"""
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch in pal:
                    if where is None or where(x + i, y + j, self.get(x + i, y + j)):
                        self.set(x + i, y + j, pal[ch])

    # --- contours et ombrage
    def outline(self, c, diag=False, only_if=None):
        """anneau exterieur d'un pixel autour des pixels opaques"""
        nb = N8 if diag else N4
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if self.p[y * self.w + x] is None:
                    for dx, dy in nb:
                        q = self.get(x + dx, y + dy)
                        if q is not None and (only_if is None or only_if(q)):
                            add.append((x, y)); break
        for x, y in add:
            self.set(x, y, c)

    def rim(self, c, dirs, region, outside=None):
        """recolore les pixels de region (fonction couleur->bool) dont le voisin dans une des directions dirs n'est pas
        dans region (ou est transparent)."""
        ch = []
        for y in range(self.h):
            for x in range(self.w):
                q = self.p[y * self.w + x]
                if q is not None and region(x, y, q):
                    for dx, dy in dirs:
                        n = self.get(x + dx, y + dy)
                        if outside is not None:
                            hit = outside(x + dx, y + dy, n)
                        else:
                            hit = n is None or not region(x + dx, y + dy, n)
                        if hit:
                            ch.append((x, y)); break
        for x, y in ch:
            self.set(x, y, c)

    def replace(self, a, b):
        self.p = [b if q == a else q for q in self.p]

    def blit(self, o, x0, y0, keep_transparent=True):
        for y in range(o.h):
            for x in range(o.w):
                q = o.p[y * o.w + x]
                if q is not None or not keep_transparent:
                    self.set(x0 + x, y0 + y, q)

    def colors(self):
        return sorted(set(q for q in self.p if q is not None))

    # --- sortie
    def rgba(self, bg=None):
        b = bytearray(self.w * self.h * 4)
        for i, q in enumerate(self.p):
            if q is None:
                if bg is not None: b[i*4:i*4+4] = bytes(bg) + b'\xff'
            else:
                b[i*4:i*4+4] = bytes(q) + b'\xff'
        return b

    def save(self, path):
        png_write(path, self.w, self.h, self.rgba())

    @staticmethod
    def load(path):
        w, h, px = png_read(path)
        o = Img(w, h)
        for i in range(w * h):
            if px[i*4+3] > 127:
                o.p[i] = tuple(px[i*4:i*4+3])
        return o


# ------------------------------------------------------------------ toile RVB pour les apercus (avec alpha simple)
class Canvas:
    def __init__(self, w, h, bg):
        self.w, self.h = w, h
        self.b = bytearray(bytes(bg) * (w * h))

    def rect(self, x, y, w, h, c, a=1.0):
        for yy in range(max(0, y), min(self.h, y + h)):
            for xx in range(max(0, x), min(self.w, x + w)):
                o = (yy * self.w + xx) * 3
                if a >= 1: self.b[o:o+3] = bytes(c)
                else:
                    for k in range(3): self.b[o+k] = round(self.b[o+k] * (1 - a) + c[k] * a)

    def border(self, x, y, w, h, c, a=1.0):
        self.rect(x, y, w, 1, c, a); self.rect(x, y + h - 1, w, 1, c, a)
        self.rect(x, y, 1, h, c, a); self.rect(x + w - 1, y, 1, h, c, a)

    def img(self, im, x0, y0, k=1):
        """colle une Img a l'echelle entiere k (plus proche voisin)"""
        for y in range(im.h):
            for x in range(im.w):
                q = im.p[y * im.w + x]
                if q is not None:
                    self.rect(x0 + x * k, y0 + y * k, k, k, q)

    def img_scaled(self, im, x0, y0, size):
        """colle une Img 32 px reduite a size px par moyenne de surface (comme un filtre lineaire de carte graphique)"""
        s = im.w / size
        for y in range(size):
            for x in range(size):
                acc = [0, 0, 0]; aw = 0; tot = 0
                fy0, fy1, fx0, fx1 = y * s, (y + 1) * s, x * s, (x + 1) * s
                for sy in range(int(fy0), min(im.h, int(math.ceil(fy1)))):
                    wy = min(fy1, sy + 1) - max(fy0, sy)
                    for sx in range(int(fx0), min(im.w, int(math.ceil(fx1)))):
                        wx = min(fx1, sx + 1) - max(fx0, sx); wgt = wx * wy; tot += wgt
                        q = im.p[sy * im.w + sx]
                        if q is not None:
                            aw += wgt
                            for k in range(3): acc[k] += q[k] * wgt
                if aw > 0:
                    a = aw / tot
                    c = tuple(acc[k] / aw for k in range(3))
                    self.rect(x0 + x, y0 + y, 1, 1, c and tuple(round(v) for v in c), a)

    def text(self, s, x, y, c, k=1):
        from font5x7 import text_pixels
        px, w, h = text_pixels(s, k)
        for dx, dy in px:
            if 0 <= x + dx < self.w and 0 <= y + dy < self.h:
                o = ((y + dy) * self.w + x + dx) * 3; self.b[o:o+3] = bytes(c)
        return w

    def save(self, path):
        rgba = bytearray()
        for i in range(self.w * self.h):
            rgba += self.b[i*3:i*3+3] + b'\xff'
        png_write(path, self.w, self.h, rgba)
