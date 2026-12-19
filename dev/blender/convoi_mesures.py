"""Mesures du convoi qui comptent pour le jeu (marquées ★ dans docs/convoi.md) et contrôle de KV_Convoy.txt.

    python3 -I -B dev/blender/convoi_mesures.py            contrôle : KV_Convoy.txt dit-il la même chose ?

Python standard (pas de Blender). C'est la seule source de ces nombres : les modèles Blender (convoi.py) et le
prototype Python (dev/convoi/convoi_b.py) les lisent ici. Si on change une mesure, changer aussi KV_Convoy.txt, puis
relancer ce contrôle.

Repère du script du jeu (KV_Convoy.txt, scale = 1.0) : 1 unité = 1 case ; +X gauche (côté conducteur), +Y haut,
+Z avant ; sol à y = 0 au repos. Dans Blender, le même véhicule est tenu comme les véhicules vanilla importés
(calibrage.py) : avant vers +Y, haut vers +Z, gauche vers -X ; donc Blender (x, y, z) = (-X, Z, Y) du script.
"""
import ast, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SCRIPT = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media", "scripts", "KnoxVisitor",
                      "KV_Convoy.txt")

# ------------------------------------------------------------------ ★ attaches et roues (0.6.0)
# Le convoi de la 0.6.0 : le tracteur M1070A0 (m1070.py, version B « En mission ») et la semi-remorque M1000
# (m1000.py, version B « En mission », moitié B en long), refaits d'après des photos et choisis par le joueur le
# 13/12/2026. Les cotes viennent de ces deux fichiers ; controle() vérifie qu'ils disent toujours la même chose.
FIFTH_Z, FIFTH_Y = -2.05, 1.55          # sellette du M1070 : dessus à 1,55 m (m1070.FIFTH_Z, FIFTH_Y)
KINGPIN_Z, KINGPIN_Y = 6.95, 1.55       # pivot de la M1000 : dessous du col (m1000.KINGPIN_Z, KINGPIN_Y) ; 9 cases
# 0.5.0 : hauteur (repère du modèle) des attaches « trailer » du script, c.-à-d. du point où le moteur bloque
# l'attelage (BaseVehicle.addPointConstraint -> Bullet.add6DofConstraint). Même hauteur des deux côtés, donc attelés,
# le col reste posé sur la sellette (FIFTH_Y = KINGPIN_Y) ; plus bas que le contact dessiné pour mettre l'attelage à
# la hauteur de l'origine du tracteur, son centre de masse physique (virages serrés, docs : CHANGELOG 0.5.0 « Les
# virages du convoi »). 0.6.0 : inchangée (le tracteur garde son décalage de modèle de -0,40).
PIVOT_Y = 0.40
TRACTOR_R, TRAILER_R = 0.62, 0.40       # pneus 16.00 R20 du M1070 ; petites roues jumelées de la M1000
# Roues physiques (4 au plus par véhicule) : nom -> (x, z, modèle, décalage x du modèle de la pièce). Le modèle est
# posé au centre de la roue physique ; un essieu entier posé sur une roue décalée en x se recentre par ce décalage.
# 14/12/2026 : l'essieu sans roue physique de chaque véhicule (l'essieu du milieu du groupe arrière du tracteur, la
# dernière ligne de la remorque) n'est plus fixe dans la caisse : c'est une pièce animée (ANIM). La remorque a une
# roue physique par ligne, en alternance gauche / droite ; chaque modèle « Axle » dessine sa ligne entière.
PHYS = {
    # 14/12/2026 : cotes du mécanicien (empattements 3,94 / 1,525 / 1,525 du M1070A0, voie de 2,08) :
    "tracteur": {                                       # m1070.PHYS (TRACK 1,04 ; essieux z 3,11 / -0,83 / -2,355 / -3,88)
        "FrontLeft": (1.04, 3.11, "Wheel", 0.0),
        "FrontRight": (-1.04, 3.11, "Wheel", 0.0),
        "RearLeft": (1.04, -0.83, "Axle", -1.04),       # 1er essieu du groupe arrière, roue physique à gauche
        "RearRight": (-1.04, -3.88, "Axle", 1.04),      # 3e essieu du groupe arrière, roue physique à droite
    },
    "remorque": {                                       # m1000.PHYS (X_OUT 1,385 ; lignes z 1,00 / -0,80 / -2,60 / -4,40 / -6,20)
        "FrontLeft": (1.385, 1.00, "Axle", -1.385),     # 1re ligne entière, roue physique à gauche
        "FrontRight": (-1.385, -0.80, "Axle", 1.385),   # 2e ligne, à droite
        "RearLeft": (1.385, -2.60, "Axle", -1.385),     # 3e ligne, à gauche
        "RearRight": (-1.385, -4.40, "Axle", 1.385),    # 4e ligne, à droite
    },
}
# Essieux animés (pièces du véhicule) : véhicule -> (modèle et fichier FBX, pièce, action, rayon, z) ; le modèle
# est posé par la pièce au centre de l'essieu, x 0, y = rayon (convoi.ANIMES, m1070.Z_ANIME, m1000.Z_ANIME)
ANIM = {"tracteur": ("KV_ArmyTractorMidAxle", "KV_MidAxle", "KV_MidAxle_Roll", 0.62, -2.355),
        "remorque": ("KV_ArmyLowboyTrailerLastAxle", "KV_LastAxle", "KV_LastAxle_Roll", 0.40, -6.20)}
TRACTOR_AXLES_Z = (3.11, -0.83, -2.355, -3.88)
TRAILER_AXLES_Z = (1.00, -0.80, -2.60, -4.40, -6.20)

# ------------------------------------------------------------------ l'ancien convoi (M-994 + M-377, 0.2.0 à 0.5.x)
# Gardé pour reconstruire les anciens modèles (convoi.py --style=actuel|A|B|C, --m1000=non) : use_m994() remet ces
# cotes avant la construction. Le jeu ne s'en sert plus.
M994 = {
    "FIFTH_Z": -1.70, "FIFTH_Y": 1.02, "KINGPIN_Z": 3.30, "KINGPIN_Y": 1.02,
    "TRACTOR_R": 0.46, "TRAILER_R": 0.27,
    "PHYS": {
        "tracteur": {
            "FrontLeft": (0.80, 2.15, "Wheel", 0.0),
            "FrontRight": (-0.80, 2.15, "Wheel", 0.0),
            "RearLeft": (0.70, -1.35, "Axle", -0.70),
            "RearRight": (-0.70, -2.42, "Axle", 0.70),
        },
        "remorque": {
            "FrontLeft": (0.72, -5.10, "Wheel", 0.0),
            "FrontRight": (-0.72, -5.10, "Wheel", 0.0),
            "RearLeft": (0.72, -5.68, "Axle", -0.72),
            "RearRight": (-0.72, -6.26, "Axle", 0.72),
        },
    },
    "TRACTOR_AXLES_Z": (-1.35, -2.42), "TRAILER_AXLES_Z": (-5.10, -5.68, -6.26),
    "BOX": {"tracteur": ((-1.08, 1.08), (0.0, 2.55), (-3.19, 3.34)),
            "remorque": ((-1.655, 1.655), (-0.03, 2.64), (-6.535, 3.85))},
}
# Roues dessinées de l'ancien convoi (seulement lues par ses constructeurs)
TRACTOR_FRONT_W = 0.36                  # roue avant simple
TRACTOR_DUAL_W, DUAL_GAP = 0.26, 0.025  # pneus jumelés arrière (2 x 0,26, écart 0,025), paire centrée à x +-0,80
TRACTOR_TRACK = 0.80
TRAILER_DUAL_W, TRAILER_TRACK = 0.22, 0.72


def use_m994():
    """Remet les cotes de l'ancien convoi (constructeurs de la 0.5) ; le contrôle du script ne s'en sert pas."""
    g = globals()
    for k, v in M994.items():
        g[k] = v


# Brouillon de DeepSeek (13/12/2026, convoi.py --style=HET, het_tracteur.py, het_remorque.py), remplacé le même jour
# par m1070.py et m1000.py : ses cotes ne sont pas celles du jeu. Gardé tant que le style HET existe.
HET = {
    "tracteur": {"longueur": 9.10, "largeur": 2.59, "hauteur": 3.00, "r": 0.62,
                 "z_essieux": (3.60, 2.18, -0.95, -2.37)},
    "remorque": {"longueur": 14.63, "largeur": 3.05, "r": 0.50,
                 "z_essieux": (-5.60, -6.80, -8.00, -9.20, -10.40), "col_z": (1.60, 4.20), "tablier_y": (0.62, 0.78)},
    "sellette_y": 1.55,
    "attelage_longueur": 23.73,
}
PHYS_HET = {
    "tracteur": {"FrontLeft": (1.295, 3.60, "Wheel", 0.0), "FrontRight": (-1.295, 3.60, "Wheel", 0.0),
                 "RearLeft": (1.10, -0.95, "Axle", -1.10), "RearRight": (-1.10, -2.37, "Axle", 1.10)},
    "remorque": {"FrontLeft": (1.20, -5.60, "Wheel", 0.0), "FrontRight": (-1.20, -5.60, "Wheel", 0.0),
                 "RearLeft": (1.20, -8.00, "Axle", -1.20), "RearRight": (-1.20, -10.40, "Axle", 1.20)},
}

# ------------------------------------------------------------------ boîtes attendues (fiche, docs/convoi.md)
BOX = {
    # x : rétroviseurs ; y : sol -> haut de l'échappement ; z : arrière du plancher -> pare-chocs avant (14/12/2026 :
    # longueur 9,185 du mécanicien, échappement à 3,58)
    "tracteur": ((-1.59, 1.59), (0.0, 3.58), (-4.844, 4.341)),
    # x : moitié B en long ; y : sol -> haut des rampes relevées ; z : rampes -> avant du col (14/12/2026 : col
    # du mécanicien, avant à 7,51 ; rampes en échelle penchées de 7°) ; 16/12/2026 (0.6.0) : rampes V2 penchées de 7°
    # vers l'avant, l'arrière (dos des ressorts) à z -8,20 au lieu de -8,32
    "remorque": ((-1.655, 1.655), (0.0, 3.39), (-8.20, 7.53)),
}
BOX_TOL = 0.03
# budgets de triangles du modèle du jeu (style du jeu : quelques milliers au plus pour un gros véhicule)
# 14/12/2026 : le chargement (convoi_chargement.py) remplace la cage et les chapeaux
BUDGET = {"tracteur": {"caisse": 2400, "total": (0, 3000)},
          "remorque": {"caisse_sans_moitie_B": 1500, "chargement": 300, "total": (0, 3800)}}

# Noms des modèles (KV_Convoy.txt) -> fichiers media/models_X/vehicles/<nom>.fbx : les caisses, les modèles de roue
# que PHYS emploie (14/12/2026 : la remorque n'emploie plus « Wheel »), les essieux animés
MODELES = ("KV_ArmyTractor", "KV_ArmyLowboyTrailer") + tuple(sorted(
    {("KV_ArmyTractor" if k == "tracteur" else "KV_ArmyLowboyTrailer") + w[2] for k in PHYS for w in PHYS[k].values()}
)) + tuple(a[0] for a in ANIM.values())


def to_blender(p):
    """Point du repère du script (+X gauche, +Y haut, +Z avant) -> Blender (avant +Y, haut +Z, gauche -X)."""
    return (-p[0], p[2], p[1])


# Décalage du modèle dans le script (0.4.0) : le tracteur a son origine remontée de 0,40 sans que rien ne bouge dans le
# monde (le jeu ajoute ce décalage aux roues, aux attaches et aux places ; son centre de masse et ses boîtes sont
# abaissés d'autant dans KV_Convoy.txt) ; les modèles FBX eux-mêmes ne changent pas.
MODEL_OFFSET = {"KV_ArmyTractor": (0.0, -0.40, 0.0), "KV_ArmyLowboyTrailer": (0.0, 0.0, 0.0)}


# ------------------------------------------------------------------ contrôle du script contre ces mesures
def _block(text, kind, name):
    m = re.search(r"\b%s\s+%s\s*\{" % (kind, re.escape(name)), text)
    if not m:
        return None
    i = m.end(); depth = 1
    while depth:
        depth += {"{": 1, "}": -1}.get(text[i], 0); i += 1
    return text[m.end():i - 1]


def _nums(s):
    return [float(v) for v in s.replace(",", " ").split()]


def _consts(name):
    """Constantes du haut d'un constructeur (m1070.py, m1000.py) sans Blender : affectations simples, évaluées dans
    l'ordre avec les noms déjà lus (les autres lignes sont sautées)."""
    tree = ast.parse(open(os.path.join(HERE, name), encoding="utf-8").read())
    ns = {}
    for node in tree.body:
        if isinstance(node, ast.Assign):
            try:
                val = eval(compile(ast.Expression(node.value), name, "eval"), {"__builtins__": {}}, dict(ns))
            except Exception:
                continue
            for t in node.targets:
                if isinstance(t, ast.Name):
                    ns[t.id] = val
                elif isinstance(t, ast.Tuple) and isinstance(val, tuple) and len(t.elts) == len(val):
                    for e, v in zip(t.elts, val):
                        if isinstance(e, ast.Name):
                            ns[e.id] = v
    return ns


def controle_sources(quiet=False):
    """Ces mesures disent-elles la même chose que les constructeurs du M1070 et de la M1000 ?"""
    say = (lambda *a: None) if quiet else print
    ok = True
    t, r = _consts("m1070.py"), _consts("m1000.py")
    pairs = (("m1070.FIFTH_Z", t.get("FIFTH_Z"), FIFTH_Z), ("m1070.FIFTH_Y", t.get("FIFTH_Y"), FIFTH_Y),
             ("m1070.R", t.get("R"), TRACTOR_R), ("m1070.Z_AXLES", t.get("Z_AXLES"), TRACTOR_AXLES_Z),
             ("m1070.PHYS", t.get("PHYS"), PHYS["tracteur"]),
             ("m1000.KINGPIN_Z", r.get("KINGPIN_Z"), KINGPIN_Z), ("m1000.KINGPIN_Y", r.get("KINGPIN_Y"), KINGPIN_Y),
             ("m1000.R", r.get("R"), TRAILER_R), ("m1000.Z_AXLES", r.get("Z_AXLES"), TRAILER_AXLES_Z),
             ("m1000.PHYS", r.get("PHYS"), PHYS["remorque"]),
             ("m1070.Z_ANIME", t.get("Z_ANIME"), ANIM["tracteur"][4]),
             ("m1000.Z_ANIME", r.get("Z_ANIME"), ANIM["remorque"][4]))
    for what, got, want in pairs:
        if got != want:
            say("  ❌ %s = %r, convoi_mesures dit %r" % (what, got, want)); ok = False
    say("  contrôle des constructeurs (m1070.py, m1000.py) :", "OK" if ok else "ÉCARTS")
    return ok


def controle(script=SCRIPT, quiet=False, p3=None, gen=None, capot=None, soucoupe=None):
    """KV_Convoy.txt dit-il la même chose que ces mesures (roues, attaches, décalages des essieux, noms) ?
    p3 : le tracteur a-t-il sa roue de secours et sa cheminée en pièces (None : m1070.P3 lu dans m1070.py) ?
    gen (0.6.1) : la remorque a-t-elle le générateur du plateau (None : m1000.GENERATEUR lu dans m1000.py) ?
    capot (0.6.1) : le tracteur a-t-il son capot en deux volets (None : m1070.CAPOT lu dans m1070.py) ?
    soucoupe (0.7.0) : la moitié B de la soucoupe est-elle une pièce à part (None : oui si son FBX est dans le mod) ?"""
    say = (lambda *a: None) if quiet else print
    if not os.path.exists(script):
        say("  contrôle : KV_Convoy.txt absent")
        return False
    src = re.sub(r"/\*.*?\*/", "", open(script, encoding="utf-8").read(), flags=re.S)
    ok = True
    if abs(FIFTH_Y - KINGPIN_Y) > 1e-9:
        say("  ❌ sellette (y %.2f) et dessous du col (y %.2f) dessinés à des hauteurs différentes" % (FIFTH_Y, KINGPIN_Y)); ok = False
    for vname, key, att_z, att_y, r in (("KV_ArmyTractor", "tracteur", FIFTH_Z, PIVOT_Y, TRACTOR_R),
                                        ("KV_ArmyLowboyTrailer", "remorque", KINGPIN_Z, PIVOT_Y, TRAILER_R)):
        vb = _block(src, "vehicle", vname)
        if vb is None:
            say("  ❌ véhicule absent du script :", vname); ok = False; continue
        att = _block(vb, "attachment", "trailer")
        off = _nums(re.search(r"offset\s*=\s*([-\d. ]+),", att).group(1))
        if abs(off[0]) > 1e-6 or abs(off[1] - att_y) > 1e-6 or abs(off[2] - att_z) > 1e-6:
            say("  ❌ %s : attache trailer %s, modèle (0, %.2f, %.2f)" % (vname, off, att_y, att_z)); ok = False
        mod = re.search(r"\bmodel\s*\{([^}]*)\}", vb)
        if mod:
            sc = re.search(r"scale\s*=\s*([-\d.]+)", mod.group(1))
            of = re.search(r"offset\s*=\s*([-\d. ]+),", mod.group(1))
            want_off = MODEL_OFFSET.get(vname, (0.0, 0.0, 0.0))
            got_off = _nums(of.group(1)) if of else [0.0, 0.0, 0.0]
            if not sc or abs(float(sc.group(1)) - 1.0) > 1e-9 or any(abs(a - b) > 1e-9 for a, b in zip(got_off, want_off)):
                say("  ❌ %s : model { scale = 1.0, offset = %s } attendu (les modèles sont en cases)" % (vname, " ".join("%g" % v for v in want_off))); ok = False
        for wname, (x, z, model, mx) in PHYS[key].items():
            wb = _block(vb, "wheel", wname)
            if wb is None:
                say("  ❌ %s : roue %s absente" % (vname, wname)); ok = False; continue
            o = _nums(re.search(r"offset\s*=\s*([-\d. ]+),", wb).group(1))
            rad = float(re.search(r"radius\s*=\s*([-\d.]+)", wb).group(1))
            if abs(o[0] - x) > 1e-6 or abs(o[2] - z) > 1e-6 or abs(rad - r) > 1e-6:
                say("  ❌ %s roue %s : script %s r %.2f, modèle (%.2f, %.2f) r %.2f" % (vname, wname, o, rad, x, z, r)); ok = False
            pb = _block(vb, "part", "Tire" + wname)
            mb = _block(pb or "", "model", "InflatedTirePlusWheel") or ""
            fm = re.search(r"file\s*=\s*(\w+)", mb)
            om = re.search(r"offset\s*=\s*([-\d. ]+),", mb)
            want = vname + model
            mo = _nums(om.group(1))[0] if om else 0.0
            if not fm or fm.group(1) != want or abs(mo - mx) > 1e-6:
                say("  ❌ %s pneu %s : modèle %s décalage %s, attendu %s %.2f" % (vname, wname, fm and fm.group(1), mo, want, mx)); ok = False
    # 14/12/2026 : essieux animés : le modèle animé (static = false), la pièce qui le pose au centre de l'essieu
    # (x 0, y = rayon, z de l'essieu), ses animations sur l'action du FBX
    for vname, key in (("KV_ArmyTractor", "tracteur"), ("KV_ArmyLowboyTrailer", "remorque")):
        mname, part, act, r, z = ANIM[key]
        mb = _block(src, "model", mname)
        if mb is None or not re.search(r"static\s*=\s*false", mb, re.I):
            say("  ❌ modèle %s absent ou pas « static = false »" % mname); ok = False
        pb = _block(_block(src, "vehicle", vname) or "", "part", part)
        if pb is None:
            say("  ❌ %s : pièce %s absente" % (vname, part)); ok = False; continue
        fm = re.search(r"file\s*=\s*(\w+)", pb)
        om = re.search(r"offset\s*=\s*([-\d. ]+),", pb)
        o = _nums(om.group(1)) if om else [0.0, 0.0, 0.0]
        if not fm or fm.group(1) != mname or any(abs(a - b) > 1e-6 for a, b in zip(o, (0.0, r, z))):
            say("  ❌ %s pièce %s : modèle %s en %s, attendu %s en (0, %.2f, %.3f)"
                % (vname, part, fm and fm.group(1), o, mname, r, z)); ok = False
        if not re.search(r"anim\s*=\s*%s\s*," % act, pb):
            say("  ❌ %s pièce %s : aucune animation ne joue %s" % (vname, part, act)); ok = False
    # P3 (16/12/2026) : la caisse du M1070 n'a plus ni la roue de secours ni la cheminée (m1070.P3) ; elles sont les
    # modèles statiques des pièces KV_SpareTire (le modèle de roue) et Muffler (KV_ArmyTractorMuffler), posés aux
    # offsets m1070.SECOURS et m1070.CHEMINEE (repère du modèle du véhicule, banc du 16/12/2026), rotate 0 : la roue
    # est symétrique, et une rotation tournerait aussi l'offset si le jeu la posait avant lui (non mesuré). Sans ces
    # blocs, la roue et la cheminée disparaîtraient du jeu.
    if p3 is None:
        p3 = bool(_consts("m1070.py").get("P3", False))
    if p3:
        t = _consts("m1070.py")
        mm = _block(src, "model", "KV_ArmyTractorMuffler") or ""
        if not (re.search(r"mesh\s*=\s*vehicles/KV_ArmyTractorMuffler\s*,", mm) and re.search(r"shader\s*=\s*vehiclewheel\s*,", mm)
                and re.search(r"texture\s*=\s*Vehicles/KV_ArmyTractor\s*,", mm)):
            say("  ❌ P3 : modèle KV_ArmyTractorMuffler absent ou incomplet (mesh, texture Vehicles/KV_ArmyTractor, "
                "shader vehiclewheel)"); ok = False
        vb = _block(src, "vehicle", "KV_ArmyTractor") or ""
        for part, fichier, want in (("KV_SpareTire", "KV_ArmyTractorWheel", t.get("SECOURS")),
                                    ("Muffler", "KV_ArmyTractorMuffler", t.get("CHEMINEE"))):
            mb = _block(_block(vb, "part", part) or "", "model", "Default") or ""
            fm = re.search(r"file\s*=\s*(\w+)", mb)
            om = re.search(r"offset\s*=\s*([-\d. ]+),", mb)
            rm = re.search(r"rotate\s*=\s*([-\d. ]+),", mb)
            o = _nums(om.group(1)) if om else None
            r = _nums(rm.group(1)) if rm else [0.0, 0.0, 0.0]
            if (not fm or fm.group(1) != fichier or o is None or want is None
                    or any(abs(a - b) > 1e-6 for a, b in zip(o, want)) or any(abs(a) > 1e-6 for a in r)):
                say("  ❌ P3 : %s, model Default : %s en %s rotate %s, attendu %s en %s rotate 0 0 0"
                    % (part, fm and fm.group(1), o, r, fichier, want)); ok = False
    # 0.6.1 (16/12/2026) : le générateur rouge du plateau de la M1000 (m1000.generateur) est le modèle statique
    # KV_ConvoyGenerator (texture de la remorque : ses îles sont dans son atlas ; shader vehiclewheel, comme la
    # cheminée), posé par la pièce cachée KV_CargoGenerator à m1000.GEN (milieu du pied, sur le plateau), rotate 0.
    # Sans ces blocs, la pièce dessinerait encore le modèle provisoire (la roue de la remorque).
    if gen is None:
        gen = bool(_consts("m1000.py").get("GENERATEUR", False))
    if gen:
        want = _consts("m1000.py").get("GEN")
        mm = _block(src, "model", "KV_ConvoyGenerator") or ""
        if not (re.search(r"mesh\s*=\s*vehicles/KV_ConvoyGenerator\s*,", mm)
                and re.search(r"shader\s*=\s*vehiclewheel\s*,", mm)
                and re.search(r"texture\s*=\s*Vehicles/KV_ArmyLowboyTrailer\s*,", mm)):
            say("  ❌ 0.6.1 : modèle KV_ConvoyGenerator absent ou incomplet (mesh vehicles/KV_ConvoyGenerator, texture "
                "Vehicles/KV_ArmyLowboyTrailer, shader vehiclewheel)"); ok = False
        vb = _block(src, "vehicle", "KV_ArmyLowboyTrailer") or ""
        mb = _block(_block(vb, "part", "KV_CargoGenerator") or "", "model", "Default") or ""
        fm = re.search(r"file\s*=\s*(\w+)", mb)
        om = re.search(r"offset\s*=\s*([-\d. ]+),", mb)
        rm = re.search(r"rotate\s*=\s*([-\d. ]+),", mb)
        o = _nums(om.group(1)) if om else None
        r = _nums(rm.group(1)) if rm else [0.0, 0.0, 0.0]
        if (not fm or fm.group(1) != "KV_ConvoyGenerator" or o is None or want is None
                or any(abs(a - b) > 1e-6 for a, b in zip(o, want)) or any(abs(a) > 1e-6 for a in r)):
            say("  ❌ 0.6.1 : KV_CargoGenerator, model Default : %s en %s rotate %s, attendu KV_ConvoyGenerator en %s "
                "rotate 0 0 0" % (fm and fm.group(1), o, r, want)); ok = False
    # 0.7.0 (19/12/2026) : la moitié B de la soucoupe est le modèle statique KV_ConvoySaucer (texture à elle, 512 px :
    # le jeu réduit à 512 px les textures des véhicules ; shader vehiclewheel, le seul qui lit la texture du modèle),
    # posé par la pièce cachée KV_CargoSaucer (objet KnoxVisitor.ConvoySaucerView) à l'offset 0, rotate 0 : le FBX a
    # l'origine de la caisse. Sans ces blocs, la remorque roulerait sans la soucoupe.
    if soucoupe is None:
        soucoupe = os.path.exists(os.path.join(os.path.dirname(script), "..", "..", "models_X", "vehicles",
                                               "KV_ConvoySaucer.fbx"))
    if soucoupe:
        mm = _block(src, "model", "KV_ConvoySaucer") or ""
        if not (re.search(r"mesh\s*=\s*vehicles/KV_ConvoySaucer\s*,", mm)
                and re.search(r"shader\s*=\s*vehiclewheel\s*,", mm)
                and re.search(r"texture\s*=\s*Vehicles/KV_ConvoySaucer\s*,", mm)):
            say("  ❌ 0.7.0 : modèle KV_ConvoySaucer absent ou incomplet (mesh vehicles/KV_ConvoySaucer, texture "
                "Vehicles/KV_ConvoySaucer, shader vehiclewheel)"); ok = False
        vb = _block(src, "vehicle", "KV_ArmyLowboyTrailer") or ""
        pb = _block(vb, "part", "KV_CargoSaucer") or ""
        mb = _block(pb, "model", "Default") or ""
        fm = re.search(r"file\s*=\s*(\w+)", mb)
        om = re.search(r"offset\s*=\s*([-\d. ]+),", mb)
        rm = re.search(r"rotate\s*=\s*([-\d. ]+),", mb)
        o = _nums(om.group(1)) if om else None
        r = _nums(rm.group(1)) if rm else [0.0, 0.0, 0.0]
        if (not fm or fm.group(1) != "KV_ConvoySaucer" or o is None or any(abs(a) > 1e-6 for a in o)
                or any(abs(a) > 1e-6 for a in r)):
            say("  ❌ 0.7.0 : KV_CargoSaucer, model Default : %s en %s rotate %s, attendu KV_ConvoySaucer en 0 0 0 "
                "rotate 0 0 0" % (fm and fm.group(1), o, r)); ok = False
        if not (re.search(r"category\s*=\s*nodisplay\s*,", pb)
                and re.search(r"itemType\s*=\s*KnoxVisitor\.ConvoySaucerView\s*,", pb)
                and re.search(r"init\s*=\s*KnoxVisitor\.ConvoyAxlePart\.init\s*,", pb)):
            say("  ❌ 0.7.0 : KV_CargoSaucer doit être cachée (category = nodisplay), porter KnoxVisitor.ConvoySaucerView "
                "et l'init KnoxVisitor.ConvoyAxlePart.init (sinon le jeu ne dessine pas son modèle)"); ok = False
    # 0.6.1 (17/12/2026) : le capot en deux volets (m1070.CAPOT) est le modèle à squelette KV_ArmyTractorHood (shader
    # vehicle, static = false, sans texture : il prend la peinture du véhicule, comme les portes), posé par la pièce
    # EngineDoor (gabarit du jeu) à m1070.CAPOT_OFFSET, rotate 0 ; ses quatre anims jouent KV_Hood_closing comme le
    # capot de la voiture moderne du jeu (Close rate 2,5 ; Open à l'envers, rate 2,0 ; Closed à l'envers et Opened sans
    # animation). Sans ces blocs, la pièce n'a pas de modèle : le capot disparaîtrait du tracteur.
    if capot is None:
        capot = bool(_consts("m1070.py").get("CAPOT", False))
    if capot:
        want = _consts("m1070.py").get("CAPOT_OFFSET")
        mm = _block(src, "model", "KV_ArmyTractorHood") or ""
        if not (re.search(r"mesh\s*=\s*vehicles/KV_ArmyTractorHood\s*,", mm) and re.search(r"shader\s*=\s*vehicle\s*,", mm)
                and re.search(r"static\s*=\s*false\s*,", mm, re.I) and not re.search(r"\btexture\s*=", mm)):
            say("  ❌ 0.6.1 : modèle KV_ArmyTractorHood absent ou incomplet (mesh vehicles/KV_ArmyTractorHood, shader "
                "vehicle, static = false, sans texture)"); ok = False
        vb = _block(src, "vehicle", "KV_ArmyTractor") or ""
        if not re.search(r"\btemplate\s*=\s*EngineDoor\s*,", vb):
            say("  ❌ 0.6.1 : le tracteur n'a plus « template = EngineDoor » (la pièce du capot)"); ok = False
        pb = _block(vb, "part", "EngineDoor") or ""
        mb = _block(pb, "model", "Default") or ""
        fm = re.search(r"file\s*=\s*(\w+)", mb)
        om = re.search(r"offset\s*=\s*([-\d. ]+),", mb)
        rm = re.search(r"rotate\s*=\s*([-\d. ]+),", mb)
        o = _nums(om.group(1)) if om else None
        r = _nums(rm.group(1)) if rm else [0.0, 0.0, 0.0]
        if (not fm or fm.group(1) != "KV_ArmyTractorHood" or o is None or want is None
                or any(abs(a - b) > 1e-6 for a, b in zip(o, want)) or any(abs(a) > 1e-6 for a in r)):
            say("  ❌ 0.6.1 : EngineDoor, model Default : %s en %s rotate %s, attendu KV_ArmyTractorHood en %s rotate 0 0 0"
                % (fm and fm.group(1), o, r, want)); ok = False
        for nom, rate, rev, anime in (("Close", 2.5, False, True), ("Open", 2.0, True, True),
                                      ("Closed", None, True, False), ("Opened", None, False, False)):
            ab = _block(pb, "anim", nom)
            if ab is None or not re.search(r"anim\s*=\s*KV_Hood_closing\s*,", ab):
                say("  ❌ 0.6.1 : EngineDoor, anim %s absente ou ne joue pas KV_Hood_closing" % nom); ok = False
                continue
            rr = re.search(r"rate\s*=\s*([\d.]+)", ab)
            if (rate is not None and (not rr or abs(float(rr.group(1)) - rate) > 1e-9)) or \
                    bool(re.search(r"reverse\s*=\s*true", ab)) != rev or \
                    bool(re.search(r"animate\s*=\s*false", ab)) == anime:
                say("  ❌ 0.6.1 : EngineDoor, anim %s : rate %s, reverse %s, animate %s attendus" % (
                    nom, rate, rev, anime)); ok = False
    # les modèles : mesh = vehicles/<nom> (le jeu cherche le fichier par son nom, sans extension)
    for m in MODELES:
        found = re.search(r"mesh\s*=\s*vehicles/%s\s*," % re.escape(m), src)
        if not found:
            say("  ❌ modèle absent du script : mesh = vehicles/%s" % m); ok = False
    a = KINGPIN_Z - FIFTH_Z
    if abs(a - round(a)) > 1e-9:
        say("  ❌ écart des origines %.2f : pas un nombre entier de cases" % a); ok = False
    say("  contrôle de KV_Convoy.txt :", "OK" if ok else "ÉCARTS")
    return ok


if __name__ == "__main__":
    a, b = controle_sources(), controle()
    sys.exit(0 if a and b else 1)
