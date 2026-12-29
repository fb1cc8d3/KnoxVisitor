"""Éléments communs aux icônes des papiers de l'histoire (repris d'un autre mod du même auteur) : repère 2:1 des feuilles posées en biais, écriture simulée, livre vu de 3/4, liste des objets."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixlib import Img, Frame, C, mix, hsh

R21_U = (2, 1)
R21_V = (-1, 2)

# fichier (le jeu ajoute « Item_ » : Icon = KV_TVListing1954), nom FR affiché, nom court des planches
OBJETS = [
    ("Item_KV_TVListing1954", "Programme tele, 14 mars 1954", "PROGRAMME TELE 1954"),
    ("Item_KV_NameBadge", "Badge Bonjour, je m'appelle", "BADGE BONJOUR"),
    ("Item_KV_VisitorJournal", "Journal d'un visiteur", "JOURNAL VISITEUR"),
    ("Item_KV_JulietReport", "Rapport - Zone Juliette", "RAPPORT ZONE JULIETTE"),
    ("Item_KV_ArmyMemo", "Note de service, 6 juillet 1993", "NOTE DE L'ARMEE"),
    ("Item_KV_PawnTicket", "Recu de preteur sur gages", "RECU PRETEUR"),
    ("Item_KV_RadioLog", "Cahier de l'operateur radio", "CAHIER RADIO"),     # 0.5.0
]


def paper_frame(m, n, ox=None, oy=1, W=32):
    """repère d'une feuille m x n (unités = racine de 5 pixels), coin (0,0) en haut ; bords en escalier 2:1."""
    w = 2 * m + n
    if ox is None:
        ox = (W - w) / 2 + n
    return Frame((ox, oy), R21_U, R21_V)


def words(u, row, umin, umax, seed, wmin=1.0, wmax=2.6, gap=0.55, last_frac=1.0):
    """vrai si u tombe dans un « mot » de la ligne row (écriture simulée)."""
    if u < umin or u > umax: return False
    x = umin + hsh(seed, row, 99) * 0.4
    k = 0
    end = umin + (umax - umin) * last_frac
    while x < end:
        L = wmin + (wmax - wmin) * hsh(seed, row, k)
        if x <= u < min(x + L, end):
            return True
        x += L + gap; k += 1
    return False


def book_shape(im, T, a, b, t, cols, page_lines=True):
    """Livre vu de 3/4 comme ceux du jeu. T sommet du plat ; a vecteur du bord haut-gauche, b du bord haut-droit ;
    t épaisseur (vers le bas). cols : cover, spine, pages, pages_d."""
    L = (T[0] + a[0], T[1] + a[1]); R = (T[0] + b[0], T[1] + b[1]); B = (L[0] + b[0], L[1] + b[1])
    Lb, Bb, Rb = (L[0], L[1] + t), (B[0], B[1] + t), (R[0], R[1] + t)
    im.poly([L, B, Bb, Lb], cols['spine'])
    im.poly([B, R, Rb, Bb], cols['pages'])
    if page_lines:
        def pl(x, y, old):
            if old != cols['pages']: return ...
            return cols['pages_d'] if ((x + 2 * y) // 2) % 3 == 1 else ...
        im.shader(pl)
    im.poly([T, R, B, L], cols['cover'])
    return L, R, B


# petits chiffres 3 x 5 (pour le reçu et le tampon « 7 »)
DIGITS = {
    "0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"], "3": ["111", "001", "011", "001", "111"],
    "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"], "7": ["111", "001", "010", "010", "010"],
    "9": ["111", "101", "111", "001", "011"], "8": ["111", "101", "111", "101", "111"], "2": ["111", "001", "111", "100", "111"],
    "H": ["101", "101", "111", "101", "101"], "E": ["111", "100", "110", "100", "111"], "L": ["100", "100", "100", "100", "111"],
    "O": ["111", "101", "101", "101", "111"], "K": ["101", "101", "110", "101", "101"], "X": ["101", "101", "010", "101", "101"],
    "M": ["101", "111", "111", "101", "101"], "-": ["000", "000", "111", "000", "000"], "$": ["011", "110", "010", "011", "110"],
    "T": ["111", "010", "010", "010", "010"], "V": ["101", "101", "101", "101", "010"],
}


def draw_small(im, s, x, y, c, gap=1, where=None):
    for ch in s:
        if ch == " ":
            x += 2; continue
        for j, row in enumerate(DIGITS[ch]):
            for i, b in enumerate(row):
                if b == "1" and (where is None or where(x + i, y + j)):
                    im.set(x + i, y + j, c)
        x += 3 + gap
    return x
