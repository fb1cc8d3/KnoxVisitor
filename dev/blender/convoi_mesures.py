"""Mesures du convoi qui comptent pour le jeu (marquées ★ dans docs/convoi.md) et contrôle de KV_Convoy.txt.

    python3 -I -B dev/blender/convoi_mesures.py            contrôle : KV_Convoy.txt dit-il la même chose ?

Python standard (pas de Blender). C'est la seule source de ces nombres : les modèles Blender (convoi.py) et le
prototype Python (dev/convoi/convoi_b.py) les lisent ici. Si on change une mesure, changer aussi KV_Convoy.txt, puis
relancer ce contrôle.

Repère du script du jeu (KV_Convoy.txt, scale = 1.0) : 1 unité = 1 case ; +X gauche (côté conducteur), +Y haut,
+Z avant ; sol à y = 0 au repos. Dans Blender, le même véhicule est tenu comme les véhicules vanilla importés
(calibrage.py) : avant vers +Y, haut vers +Z, gauche vers -X ; donc Blender (x, y, z) = (-X, Z, Y) du script.
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SCRIPT = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media", "scripts", "KnoxVisitor",
                      "KV_Convoy.txt")

# ------------------------------------------------------------------ M1070 HET + M1000 (refonte, 13/12/2026)
# Étape 2 de docs/het.md : les cotes du nouveau convoi, à côté des anciennes qui restent en service tant que les
# constructeurs ne sont pas refaits. Rien ici ne remplace FIFTH_Z / PHYS : le convoi M-994 continue de se construire.
# Cotes réelles (1 case = 1 m) ; les positions en z sont dans le repère du script, +z vers l'avant, origine au milieu
# du tracteur, et seront à ajuster quand les modèles existeront.
HET = {
    "tracteur": {
        "longueur": 9.10, "largeur": 2.59, "hauteur": 3.00,
        "r": 0.62,                          # pneus 16.00 R20 (49 pouces), rayon
        "z_essieux": (3.60, 2.18, -0.95, -2.37),   # 2 avant directeurs, 2 arrière
    },
    "remorque": {
        "longueur": 14.63, "largeur": 3.05,
        "r": 0.50,
        "z_essieux": (-5.60, -6.80, -8.00, -9.20, -10.40),   # 5 essieux, espacés de 1,20 m, sous le tablier
        "col_z": (1.60, 4.20),              # col de cygne hydraulique
        "tablier_y": (0.62, 0.78),          # dessus du tablier : plus haut que l'ancien (0,50)
    },
    "sellette_y": 1.55,                     # dessus de la sellette du M1070 (contre 1,02 aujourd'hui)
    "attelage_longueur": 23.73,
}

# Roues physiques du nouveau convoi : le script du jeu n'en accepte que QUATRE par véhicule (KV_Convoy.txt,
# BaseVehicle : quatre roues). Huit positions de roues tiennent donc sur quatre roues physiques, comme aujourd'hui un
# essieu entier tient sur une roue décalée en x.
#   tracteur : avant gauche/droit = le premier essieu directeur, arrière gauche/droit = un bogie des deux essieux ;
#   remorque : gauche/droite = un bogie de cinq essieux (le modèle d'essieu porte les cinq).
PHYS_HET = {
    "tracteur": {
        "FrontLeft": (1.295, 3.60, "Wheel", 0.0),
        "FrontRight": (-1.295, 3.60, "Wheel", 0.0),
        "RearLeft": (1.10, -0.95, "Axle", -1.10),
        "RearRight": (-1.10, -2.37, "Axle", 1.10),
    },
    "remorque": {
        "FrontLeft": (1.20, -5.60, "Wheel", 0.0),
        "FrontRight": (-1.20, -5.60, "Wheel", 0.0),
        "RearLeft": (1.20, -8.00, "Axle", -1.20),
        "RearRight": (-1.20, -10.40, "Axle", 1.20),
    },
}

# ------------------------------------------------------------------ ★ attaches et roues
FIFTH_Z, FIFTH_Y = -1.70, 1.02          # sellette du tracteur : dessus de la sellette dessinée
KINGPIN_Z, KINGPIN_Y = 3.30, 1.02       # pivot de la remorque : dessous du col de cygne dessiné
# 0.5.0 : hauteur (repère du modèle) des attaches « trailer » du script, c.-à-d. du point où le moteur bloque
# l'attelage (BaseVehicle.addPointConstraint -> Bullet.add6DofConstraint). Même hauteur des deux côtés, donc attelés,
# le col reste posé sur la sellette (FIFTH_Y = KINGPIN_Y) ; 0,62 plus bas que le contact dessiné pour mettre
# l'attelage à la hauteur de l'origine du tracteur, son centre de masse physique (virages serrés, docs : CHANGELOG
# 0.5.0 « Les virages du convoi »).
PIVOT_Y = 0.40
TRACTOR_R, TRAILER_R = 0.46, 0.27       # rayons des roues
# Roues physiques (4 au plus par véhicule) : nom -> (x, z, modèle, décalage x du modèle de la pièce). Le modèle est
# posé au centre de la roue physique ; un essieu entier posé sur une roue décalée en x se recentre par ce décalage.
PHYS = {
    "tracteur": {
        "FrontLeft": (0.80, 2.15, "Wheel", 0.0),
        "FrontRight": (-0.80, 2.15, "Wheel", 0.0),
        "RearLeft": (0.70, -1.35, "Axle", -0.70),       # 1er essieu arrière, roue physique à gauche
        "RearRight": (-0.70, -2.42, "Axle", 0.70),      # 2e essieu arrière, roue physique à droite
    },
    "remorque": {
        "FrontLeft": (0.72, -5.10, "Wheel", 0.0),       # 1er essieu : une paire jumelée de chaque côté
        "FrontRight": (-0.72, -5.10, "Wheel", 0.0),
        "RearLeft": (0.72, -5.68, "Axle", -0.72),       # 2e essieu entier
        "RearRight": (-0.72, -6.26, "Axle", 0.72),      # 3e essieu entier
    },
}
# Roues dessinées (centre en x de chaque roue ou paire, largeurs)
TRACTOR_FRONT_W = 0.36                  # roue avant simple
TRACTOR_DUAL_W, DUAL_GAP = 0.26, 0.025  # pneus jumelés arrière (2 x 0,26, écart 0,025), paire centrée à x +-0,80
TRACTOR_TRACK = 0.80
TRAILER_DUAL_W, TRAILER_TRACK = 0.22, 0.72
TRACTOR_AXLES_Z = (-1.35, -2.42)
TRAILER_AXLES_Z = (-5.10, -5.68, -6.26)

# ------------------------------------------------------------------ boîtes attendues (fiche, docs/convoi.md)
BOX = {
    # x : rétroviseurs ; y : haut de l'échappement ; z : feux arrière -> treuil
    "tracteur": ((-1.08, 1.08), (0.0, 2.55), (-3.19, 3.34)),
    # x : moitié B ; y : roues des béquilles (0.4.0) -> haut de la moitié B ; z : rampes -> avant du col
    "remorque": ((-1.655, 1.655), (-0.03, 2.64), (-6.535, 3.85)),       # 0.2.0 : moitié B refaite dans Blender
}
BOX_TOL = 0.03
# budgets de triangles (fiche) : caisse, total avec un modèle de roue par roue physique
# 0.2.1 : la cage aux trois chapeaux (430 triangles) entre dans la caisse de la remorque ; décor ≤ 3 000 (style du jeu)
BUDGET = {"tracteur": {"caisse": 800, "total": (1100, 1200)},
          "remorque": {"caisse_sans_moitie_B": 800, "cage_et_chapeaux": 450, "total": (0, 3000)}}

# Noms des modèles (KV_Convoy.txt) -> fichiers media/models_X/vehicles/<nom>.fbx
MODELES = ("KV_ArmyTractor", "KV_ArmyTractorWheel", "KV_ArmyTractorAxle",
           "KV_ArmyLowboyTrailer", "KV_ArmyLowboyTrailerWheel", "KV_ArmyLowboyTrailerAxle")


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


def controle(script=SCRIPT, quiet=False):
    """KV_Convoy.txt dit-il la même chose que ces mesures (roues, attaches, décalages des essieux, noms) ?"""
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
    # les 6 modèles : mesh = vehicles/<nom> (le jeu cherche le fichier par son nom, sans extension)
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
    sys.exit(0 if controle() else 1)
