"""Contrôle les scripts de véhicules d'un mod Project Zomboid B42 (règles du moteur vérifiées dans le jar 42.22.2).

Usage : python3 -I dev/check_vehicles.py [dossier media/scripts du mod]
        (par défaut : mod/Contents/mods/KnoxVisitor/42/media/scripts)
Sortie : une ligne par contrôle et par véhicule (OK / ATTENTION / ERREUR) ; code de sortie 1 s'il y a une erreur.

Règles (Knox Visitor 0.4.0, essais du 02/12/2026 ; recherche GitHub scratchpad R_github.md F7-F12) :
  1. Un « template = X » entier (sans « / ») recopie la physique du modèle (VehicleScript.LoadTemplate @537 ->
     copyPhysicsFrom @1-44) : il efface les « physics box » écrites avant et remet useChassisPhysicsCollision à vrai.
     Aucun ne doit venir après la première boîte ou après « useChassisPhysicsCollision = false ».
  2. Au plus 10 « physics box » (les suivantes sont ignorées sans message) et au plus 4 roues physiques (6 blocs
     « wheel » font planter updateBulletStatsWheel, mesuré par le bus Citaro B42, MIT).
  3. Une roue ne roule que s'il existe une pièce « Tire<roue> » (updateBulletStatsWheel) : par « template = Tire »,
     « template = Tire/part/Tire<roue> » ou un bloc « part Tire<roue> ».
  4. Hauteur de l'origine au repos = échelle x (rayon - (roue.y + model.y)) (toBullet @218-254 : roue attachée à
     roue.y + model.y + repos). La marche jusqu'à un siège vise l'étage plancher(origine.y / 2,449) sans marge
     (PathFindBehavior2.pathToVehicleSeat @506-526) : une origine au ras du sol passe sous le sol dès que le véhicule
     penche, et on ne peut plus monter. Véhicules du jeu : 0,21 à 0,46. Seulement pour les véhicules à places.
  5. Chaque roue porte au plus environ 6 000 N (maxSuspensionForce par défaut de Bullet, ~612 kg ; aucune clé de
     script) ; masse en jeu = masse du script + pièces (~ +280 kg pour un véhicule complet, ~ +60 pour une remorque).
     Répartition : ressorts égaux, plan d'appui (comme un banc d'essai statique). Un tracteur est aussi calculé avec la
     charge du pivot de chaque remorque du mod qui peut s'y atteler. 0.5.0 : le centre de masse du moteur physique est
     l'ORIGINE du véhicule, pas centerOfMassOffset : toBullet ne l'écrit que comme centre de la boîte du châssis
     (@349-469) ou de la boîte extents s'il n'y a aucune boîte (@472-587), Bullet.addVehicle (CarController.<init>
     @240-285) ne reçoit que position, rotation et nom, libPZBullet n'a pas calculatePrincipalAxisTransform ; et les
     journaux du convoi (03/12/2026 : pentes 0,08° seul, 0,29° attelé, remorque 0,25°, origine 0,458 / 0,449) collent
     à ce calcul à 0,01° et 1 mm près, pas à celui avec centerOfMassOffset (0,03°, 0,15°, 0,09° ; dev/convoi/virages.py).
     Pour un tracteur attelé, la ligne donne aussi le moment de roulis où la 1re roue arrive au plafond et celui où
     il n'y a plus d'équilibre (au-delà, il se couche sur ses boîtes ; ressorts plafonnés, raideur du script x masse).
  6. Attaches : chaque attache qui en cite une autre dans canAttach doit être citée en retour (canAttachTrailer).
  7. Garde au sol d'apparition : centerOfMassOffset.y - extents.y / 2 pas sous le bas des roues (règle reprise du
     moteur par le bus Citaro).
  8. Un modèle au shader « vehiclewheel » fait d'un FBX doit avoir deux couches d'uv, la 2e égale à la 1re : un FBX
     statique donne les attributs 0 position, 1 normale, 2 + k couche d'uv k (ImportedStaticMesh.processAiScene
     @35-95) et vehiclewheel_static.vert lit ses uv à l'attribut 3 (fait pour les roues vanilla en .txt : position,
     normale, tangente, uv). Avec une seule couche, le pneu lit l'attribut 3 d'un autre modèle : rayures de l'atlas en
     jeu (pneus camouflés du convoi, 03/12/2026), invisibles dans Blender.
  9. Hauteur de l'attelage d'un véhicule qui tire (attache citée par une remorque « Trailer » du mod) : le moteur pose
     l'attelage au point de l'attache + décalage du modèle (getAttachmentLocalPos @25-52 ; addPointConstraint
     @216-284 : Bullet.add6DofConstraint, point bloqué, angles ±45° / ±90° / ±3°). Toute force latérale de la remorque
     y fait rouler le tracteur avec un bras = hauteur de l'attache au-dessus de son centre de masse physique (son
     origine) + rollInfluence x hauteur de l'origine. Véhicules du jeu (26 avec une attache « trailer ») : -0,61 à
     +0,20 au-dessus de l'origine. Au-dessus de 0,25 : ATTENTION (vidéo du 03/12/2026 : convoi à +0,62, tracteur
     penché d'environ 10° en virage serré).
 10. Attelés (remorque « Trailer » du mod et son tracteur du mod), aucune boîte de collision de l'une ne doit toucher
     une boîte de l'autre : pivots confondus, lacet de -90° à +90° (pas de 2°), roulis relatif ±3° (limite de
     l'attache, autour de l'axe avant du tracteur) et tangage relatif ±5° (autour de l'axe latéral de la remorque).
     La ligne donne l'écart le plus petit (borne basse, axes séparateurs des boîtes orientées).
 11. Pièces animées (0.6.0, essieux qui tournent) : un bloc « anim » d'une pièce ne se joue que sur un modèle à
     squelette (« static = false », comme les portières du jeu : vehicle_car_modern_martin_model.txt). Chaque
     « anim = X » doit être une prise (AnimationStack) du FBX du modèle, au nom exact (le FBX du jeu
     ModernCarWithDoors_Martin nomme les siennes « DoorFrontLeft_closing », sans préfixe), et le FBX doit avoir au
     moins un os (LimbNode). FBX absent : ATTENTION. Capot à deux volets (0.6.1, 17/12/2026) : un FBX peut avoir
     plusieurs os dans la même prise ; chaque os doit avoir sa grappe de peau (Deformer Cluster), sinon ATTENTION.
     Banc du 14/12/2026 (42.23.0), essieu animé invisible jusqu'à ces trois points réunis : le modèle d'une pièce
     n'est dessiné qu'avec un objet installé sur la pièce (itemType +
     lua create = Vehicles.Create.Default ou un init qui le pose) ; un modèle à squelette au shader « vehiclewheel »
     n'est pas dessiné, même avec l'objet : « shader = vehicle », comme les portières du jeu ; « specificItem =
     false » sur la pièce, sinon le jeu ajoute le mechanicType du véhicule au nom de l'objet (« X2 », comme
     NormalBrake2) et Vehicles.Create.Default plante sur l'objet introuvable.
     Portes (P1, 14/12/2026) : l'itemType peut venir d'un gabarit du jeu (« template = Door/part/DoorFrontLeft » donne
     Base.FrontCarDoor, lu dans template_door.txt) ; sans « specificItem = false », l'objet suffixé doit exister dans
     le jeu ou le mod (Base.FrontCarDoor2 existe). Dossier des scripts du jeu : PZ_GAME_SCRIPTS ou l'emplacement de
     Steam ; jeu introuvable : ATTENTION.
 12. (P2, 16/12/2026) Un modèle au shader « vehicle_multiuv » (ou une variante : vehicle_norandom_multiuv,
     *_noreflect) fait d'un FBX doit avoir deux couches d'uv : vehicle_multiuv_static.vert lit la 1re à l'attribut 2
     (peinture, masque, feux) et la 2e à l'attribut 3, et vehicle_multiuv.frag y lit Veh_Rust, Veh_Damage1/2 et
     Veh_Blood (zones des planches : dev/blender/convoi_uv_degats.py). Une seule couche : ERREUR (attribut 3 lu d'un
     autre modèle, comme la règle 8) ; 2e couche égale à la 1re : ATTENTION (rouille et bosses posées sur l'atlas,
     comme au shader vehicle) ; 2e couche hors de [0 ; 1] : ATTENTION. Modèle à squelette (« static = false ») : le
     jeu n'a de .vert à squelette que pour les variantes *_noreflect ; ATTENTION pour les autres (non essayé).
     Le shader « vehicle » ne lit que la 1re couche (vehicle.frag) : une 2e couche y est sans effet.
Les véhicules « template! = X » (copies complètes d'un véhicule du jeu) ne sont contrôlés que s'ils ont leurs roues.
"""
import math
import os
import re
import struct
import sys
import zlib

CAP_KG = 6000 / 9.8
PARTS_KG = 280.0
TRAILER_PARTS_KG = 60.0
ORIGIN_ERR, ORIGIN_WARN = 0.15, 0.25
HITCH_WARN = 0.25
TIRE_TEMPLATE_PARTS = {"TireFrontLeft", "TireFrontRight", "TireRearLeft", "TireRearRight"}
G = 9.8


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return re.sub(r"//[^\n]*", " ", text)


def parse(text):
    """Bloc -> liste d'éléments ("kv", clé, valeur, rang) ou ("blk", en-tête, éléments, rang)."""
    pos = 0
    rank = [0]

    def block():
        nonlocal pos
        items, buf = [], []
        while pos < len(text):
            c = text[pos]
            pos += 1
            if c == "{":
                header = "".join(buf).strip()
                buf = []
                rank[0] += 1
                r = rank[0]
                items.append(("blk", header, block(), r))
            elif c == "}":
                flush(buf, items)
                return items
            elif c == "," or (c == "\n" and "=" in "".join(buf)):
                flush(buf, items)
                buf = []
            elif c == "\n":
                buf.append(" ")   # en-tête de bloc sur une ligne, « { » sur la suivante
            else:
                buf.append(c)
        flush(buf, items)
        return items

    def flush(buf, items):
        s = "".join(buf).strip()
        if "=" in s:
            k, v = s.split("=", 1)
            rank[0] += 1
            items.append(("kv", k.strip(), v.strip(), rank[0]))
        buf.clear()

    return block()


def nums(v):
    try:
        return [float(x) for x in v.split()]
    except ValueError:
        return None


def kv(items, key):
    for it in items:
        if it[0] == "kv" and it[1] == key:
            return it[2]
    return None


def blocks(items, prefix):
    return [it for it in items if it[0] == "blk" and (it[1] == prefix or it[1].startswith(prefix + " "))]


GAME_SCRIPTS = [
    os.environ.get("PZ_GAME_SCRIPTS", ""),
    os.path.expanduser("~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                       "Project Zomboid.app/Contents/Java/media/scripts"),
    os.path.expanduser("~/.steam/steam/steamapps/common/ProjectZomboid/projectzomboid/media/scripts"),
    os.path.expanduser("~/.local/share/Steam/steamapps/common/ProjectZomboid/projectzomboid/media/scripts"),
    r"C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\media\scripts",
]


def item_names(root):
    """Objets des scripts d'un dossier, avec leur module (« Base.FrontCarDoor2 »)."""
    out = set()
    for d, _, fs in os.walk(root):
        for f in fs:
            if not f.endswith(".txt"):
                continue
            module = "Base"
            for line in open(os.path.join(d, f), encoding="utf-8", errors="replace"):
                m = re.match(r"\s*(module|item)\s+([A-Za-z0-9_.]+)\s*$", line)
                if m and m.group(1) == "module":
                    module = m.group(2)
                elif m:
                    out.add(module + "." + m.group(2))
    return out


def game_index():
    """P1 (portes du M1070, 14/12/2026) : les gabarits « template vehicle X » du jeu (objet de chaque pièce) et ses
    objets, pour la règle 11 : une pièce « template = Door/part/DoorFrontLeft » reçoit son itemType du gabarit
    (Base.FrontCarDoor), et avec le mechanicType 2 le jeu prend Base.FrontCarDoor2, qui existe. None sans le jeu."""
    root = next((r for r in GAME_SCRIPTS if r and os.path.isdir(r)), None)
    if not root:
        return None
    templates = {}
    for d, _, fs in os.walk(root):
        for f in fs:
            if not f.endswith(".txt"):
                continue
            text = open(os.path.join(d, f), encoding="utf-8", errors="replace").read()
            if "template vehicle" not in text:
                continue
            for mod in parse(strip_comments(text)):
                if mod[0] != "blk" or not mod[1].startswith("module "):
                    continue
                for it in mod[2]:
                    if it[0] == "blk" and it[1].startswith("template vehicle "):
                        parts = templates.setdefault(it[1].split()[2], {})
                        for p in blocks(it[2], "part"):
                            if kv(p[2], "itemType"):
                                parts[p[1].split()[1]] = kv(p[2], "itemType")
    return {"templates": templates, "items": item_names(root)}


def template_item(body, pname, game):
    """L'itemType qu'une pièce reçoit d'un « template = X/part/<pièce> » ou « template = X » du véhicule :
    (objet, gabarit), (None, gabarit) si le jeu est introuvable, (None, None) sans gabarit qui la couvre."""
    tpls = [it[2].partition("/part/") for it in body if it[0] == "kv" and it[1] == "template"]
    exact = [t for t, _, rest in tpls if rest == pname]
    whole = [t for t, sep, _ in tpls if not sep]
    for t in exact + whole:
        found = game["templates"].get(t, {}).get(pname) if game else None
        if found:
            return found, t
    if game is None and (exact or whole):
        return None, exact[0] if exact else "entier (" + ", ".join(whole) + ")"
    return None, None


def vehicles_in(path):
    out = {}
    tree = parse(strip_comments(open(path, encoding="utf-8", errors="replace").read()))
    for mod in tree:
        if mod[0] != "blk" or not mod[1].startswith("module "):
            continue
        for it in mod[2]:
            if it[0] == "blk" and it[1].startswith("vehicle "):
                out[it[1].split()[1]] = it[2]
    return out


def models_in(path):
    """Blocs « model » des modules : nom -> éléments."""
    out = {}
    tree = parse(strip_comments(open(path, encoding="utf-8", errors="replace").read()))
    for mod in tree:
        if mod[0] == "blk" and mod[1].startswith("module "):
            for it in mod[2]:
                if it[0] == "blk" and it[1].startswith("model "):
                    out[it[1].split()[1]] = it[2]
    return out


def fbx_tree(path):
    """Nœuds d'un FBX binaire : [(nom, propriétés, enfants)] ; None si ce n'est pas un FBX binaire."""
    d = open(path, "rb").read()
    if not d.startswith(b"Kaydara FBX Binary  \x00"):
        return None
    big = struct.unpack_from("<I", d, 23)[0] >= 7500
    scal = {"Y": "<h", "C": "<?", "I": "<i", "F": "<f", "D": "<d", "L": "<q"}
    arr = {"f": "f", "d": "d", "l": "q", "i": "i", "b": "?"}

    def node(p):
        end, n, _ = struct.unpack_from("<QQQ" if big else "<III", d, p)
        p += 24 if big else 12
        nl = d[p]; p += 1
        if end == 0:
            return None, p
        name = d[p:p + nl].decode("ascii", "replace"); p += nl
        props = []
        for _ in range(n):
            t = chr(d[p]); p += 1
            if t in scal:
                props.append(struct.unpack_from(scal[t], d, p)[0]); p += struct.calcsize(scal[t])
            elif t in arr:
                ln, enc, cl = struct.unpack_from("<III", d, p); p += 12
                raw = zlib.decompress(d[p:p + cl]) if enc == 1 else d[p:p + cl]; p += cl
                props.append(struct.unpack("<%d%s" % (ln, arr[t]), raw))
            else:
                ln = struct.unpack_from("<I", d, p)[0]; p += 4
                props.append(d[p:p + ln]); p += ln
        kids = []
        while p < end:
            k, p = node(p)
            if k is None:
                break
            kids.append(k)
        return (name, props, kids), end

    out, p = [], 27
    while p < len(d):
        k, p = node(p)
        if k is None:
            break
        out.append(k)
    return out


def fbx_uv_sets(path):
    """Couches d'uv de chaque géométrie d'un FBX binaire : liste (par géométrie) de listes d'uv par coin de face."""
    tree = fbx_tree(path)
    if tree is None:
        return None
    geoms = []
    for top in tree:
        if top[0] != "Objects":
            continue
        for g in top[2]:
            if g[0] != "Geometry":
                continue
            sets = []
            for e in g[2]:
                if e[0] != "LayerElementUV":
                    continue
                f = {k[0]: k[1][0] for k in e[2] if k[1]}
                uv, idx = f.get("UV", ()), f.get("UVIndex")
                ids = idx if idx is not None else range(len(uv) // 2)
                sets.append((e[1][0], [(uv[2 * i], uv[2 * i + 1]) for i in ids]))
            geoms.append([s for _, s in sorted(sets)])
    return geoms


def fbx_anim_info(path):
    """Prises (AnimationStack), os (Model LimbNode) et grappes de peau (Deformer Cluster, nommées comme leur os par
    l'exporteur de Blender) d'un FBX binaire : (prises, os, grappes), trois ensembles de noms ; None si ce n'est pas
    un FBX binaire. Les noms FBX sont « nom\\x00\\x01Classe »."""
    tree = fbx_tree(path)
    if tree is None:
        return None
    stacks, bones, clusters = set(), set(), set()

    def name(prop):
        return prop.split(b"\x00\x01")[0].decode("utf-8", "replace") if isinstance(prop, bytes) else str(prop)

    for top in tree:
        if top[0] != "Objects":
            continue
        for o in top[2]:
            if o[0] == "AnimationStack" and len(o[1]) >= 2:
                stacks.add(name(o[1][1]))
            elif o[0] == "Model" and len(o[1]) >= 3 and o[1][2] == b"LimbNode":
                bones.add(name(o[1][1]))
            elif o[0] == "Deformer" and len(o[1]) >= 3 and o[1][2] == b"Cluster":
                clusters.add(name(o[1][1]))
    return stacks, bones, clusters


def wheel_loads(wheels, loads):
    """Ressorts égaux : enfoncement d = a + b x + c z (moindres carrés), somme des forces et moments = charges."""
    n = len(wheels)
    sx = sum(x for x, _ in wheels); sz = sum(z for _, z in wheels)
    sxx = sum(x * x for x, _ in wheels); szz = sum(z * z for _, z in wheels); sxz = sum(x * z for x, z in wheels)
    W = sum(m for m, _, _ in loads); Mx = sum(m * x for m, x, _ in loads); Mz = sum(m * z for m, _, z in loads)
    A = [[n, sx, sz, W], [sx, sxx, sxz, Mx], [sz, sxz, szz, Mz]]
    for i in range(3):
        p = max(range(i, 3), key=lambda r: abs(A[r][i]))
        A[i], A[p] = A[p], A[i]
        if abs(A[i][i]) < 1e-9:
            return None
        for r in range(3):
            if r != i:
                f = A[r][i] / A[i][i]
                A[r] = [A[r][c] - f * A[i][c] for c in range(4)]
    a, b, c = (A[i][3] / A[i][i] for i in range(3))
    return [a + b * x + c * z for x, z in wheels]


def roll_limits(wheels, loads_n, k_spring):
    """Moments de roulis (N.m) où la 1re roue arrive au plafond de 6 000 N et au-delà duquel il n'y a plus d'équilibre.

    Ressorts de raideur k_spring (N/m, raideur du script x masse : btRaycastVehicle multiplie la force par la masse),
    force bornée à 0..6000 N ; inconnues : enfoncement, pente, roulis (Newton). loads_n : [(N, x, z)].
    """
    cap = 6000.0
    W = sum(f for f, _, _ in loads_n)
    Mz = sum(f * z for f, _, z in loads_n)
    Mx0 = sum(f * x for f, x, _ in loads_n)

    def solve(m_roll):
        def forces(v):
            return [min(cap, k_spring * max(0.0, v[0] + v[1] * z + v[2] * x)) for x, z in wheels]

        def res(v):
            f = forces(v)
            return [sum(f) - W, sum(fi * z for fi, (_, z) in zip(f, wheels)) - Mz,
                    sum(fi * x for fi, (x, _) in zip(f, wheels)) - Mx0 - m_roll]
        v = [W / (k_spring * len(wheels)), 0.0, 0.0]
        for _ in range(100):
            r0 = res(v)
            if max(abs(t) for t in r0) < 1e-6:
                return forces(v)
            J = []
            for j in range(3):
                vj = list(v); vj[j] += 1e-7
                rj = res(vj)
                J.append([(rj[i] - r0[i]) / 1e-7 for i in range(3)])
            A = [[J[j][i] for j in range(3)] + [-r0[i]] for i in range(3)]
            for i in range(3):
                p = max(range(i, 3), key=lambda r: abs(A[r][i]))
                A[i], A[p] = A[p], A[i]
                if abs(A[i][i]) < 1e-12:
                    return None
                for r in range(3):
                    if r != i:
                        f = A[r][i] / A[i][i]
                        A[r] = [A[r][c] - f * A[i][c] for c in range(4)]
            dv = [A[i][3] / A[i][i] for i in range(3)]
            lam, n0 = 1.0, max(abs(t) for t in r0)
            while lam > 1e-4:
                vn = [v[i] + lam * dv[i] for i in range(3)]
                if max(abs(t) for t in res(vn)) < n0:
                    v = vn
                    break
                lam /= 2
            else:
                return None
        return None

    def bisect(bad):
        lo, hi = 0.0, 50000.0
        for _ in range(40):
            mid = (lo + hi) / 2
            if bad(mid):
                hi = mid
            else:
                lo = mid
        return lo

    def sat(m):
        a, b = solve(m), solve(-m)
        return a is None or b is None or max(a + b) >= cap - 1e-6
    return bisect(sat), bisect(lambda m: solve(m) is None or solve(-m) is None)


# ------------------------------------------------------------------ boîtes orientées (règle 10)
def _rot(axis, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    if axis == "x":
        return [[1, 0, 0], [0, c, -s], [0, s, c]]
    if axis == "y":
        return [[c, 0, s], [0, 1, 0], [-s, 0, c]]
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def _mm(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def _mv(a, v):
    return [sum(a[i][k] * v[k] for k in range(3)) for i in range(3)]


def obb_gap(c1, r1, e1, c2, r2, e2):
    """Plus grand écart sur les 15 axes séparateurs de deux boîtes orientées (> 0 : séparées d'au moins cela)."""
    axes = [[r1[i][j] for i in range(3)] for j in range(3)] + [[r2[i][j] for i in range(3)] for j in range(3)]
    a1, a2 = axes[:3], axes[3:]
    for u in a1:
        for w in a2:
            cr = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
            n = sum(t * t for t in cr) ** 0.5
            if n > 1e-6:
                axes.append([t / n for t in cr])
    d = [c2[i] - c1[i] for i in range(3)]
    best = -1e9
    for L in axes:
        dist = abs(sum(L[i] * d[i] for i in range(3)))
        ra = sum(e1[j] * abs(sum(L[i] * a1[j][i] for i in range(3))) for j in range(3))
        rb = sum(e2[j] * abs(sum(L[i] * a2[j][i] for i in range(3))) for j in range(3))
        best = max(best, dist - ra - rb)
    return best


def physics_boxes(body, scale):
    """Boîtes de collision envoyées au moteur (toBullet @307-805) : [(nom, centre, demi-tailles, rotation)]."""
    out = []
    ucc = (kv(body, "useChassisPhysicsCollision") or "true").lower() != "false"
    com = nums(kv(body, "centerOfMassOffset") or "0 0 0") or [0, 0, 0]
    chassis = nums(kv(body, "physicsChassisShape") or "")
    ext = nums(kv(body, "extents") or "")
    shapes = [it for it in body if it[0] == "blk" and it[1].startswith("physics box")]
    if chassis and ucc:
        out.append(("châssis", [scale * c for c in com], [scale * e / 2 for e in chassis], _rot("x", 0)))
    elif not shapes and ext:
        out.append(("extents", [scale * c for c in com], [scale * e / 2 for e in ext], _rot("x", 0)))
    for i, b in enumerate(shapes):
        off = nums(kv(b[2], "offset") or "0 0 0") or [0, 0, 0]
        e = nums(kv(b[2], "extents") or "0 0 0") or [0, 0, 0]
        r = nums(kv(b[2], "rotate") or "0 0 0") or [0, 0, 0]
        rm = _mm(_mm(_rot("x", r[0]), _rot("y", r[1])), _rot("z", r[2]))
        out.append(("boîte %d" % (i + 1), [scale * c for c in off], [scale * x / 2 for x in e], rm))
    return out


class Report:
    def __init__(self):
        self.errors = 0

    def line(self, level, name, msg):
        if level == "ERREUR":
            self.errors += 1
        print(f"  {level:9} {name} : {msg}")


def model_offset(body):
    model = (blocks(body, "model") or [None])[0]
    return (nums(kv(model[2], "offset") or "0 0 0") or [0, 0, 0]) if model else [0.0, 0.0, 0.0]


def pivot_local(body, scale, att_name):
    """Point d'attelage dans le repère de l'origine : (attache + décalage du modèle) x échelle (getAttachmentLocalPos)."""
    att = [a for a in blocks(body, "attachment") if a[1].split()[1] == att_name]
    off = nums(kv(att[0][2], "offset") or "") if att else None
    if not off:
        return None
    mo = model_offset(body)
    return [scale * (off[i] + mo[i]) for i in range(3)]


def geometry(body):
    model = (blocks(body, "model") or [None])[0]
    scale = float(kv(model[2], "scale") or 1.0) if model else 1.0
    my = (nums(kv(model[2], "offset") or "0 0 0") or [0, 0, 0])[1] if model else 0.0
    wheels = []
    for w in blocks(body, "wheel"):
        off = nums(kv(w[2], "offset") or "")
        r = kv(w[2], "radius")
        if off and r:
            wheels.append((w[1].split()[1], off, float(r)))
    return scale, my, wheels


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "mod/Contents/mods/KnoxVisitor/42/media/scripts"
    files = []
    for d, _, fs in os.walk(root):
        files += [os.path.join(d, f) for f in fs if f.endswith(".txt")]
    vehicles = {}
    for f in sorted(files):
        for name, body in vehicles_in(f).items():
            vehicles[name] = (body, os.path.relpath(f, root))
    rep = Report()
    attach = {}   # (véhicule, attache) -> ensemble canAttach
    for name, (body, _) in vehicles.items():
        for a in blocks(body, "attachment"):
            ca = kv(a[2], "canAttach")
            if ca:
                attach[(name, a[1].split()[1])] = set(x.strip() for x in ca.split(";") if x.strip())
    print(f"{len(vehicles)} véhicule(s) dans {root}")
    for name, (body, fname) in sorted(vehicles.items()):
        print(f"- {name} ({fname})")
        full_copy = any(it[0] == "kv" and it[1] == "template!" for it in body)
        scale, my, wheels = geometry(body)
        if full_copy and not wheels:
            rep.line("OK", name, "copie complète d'un véhicule du jeu (template!) : physique du jeu, rien à contrôler")
            continue
        # 1. ordre template / boîtes
        first = min([it[3] for it in body if it[0] == "blk" and it[1].startswith("physics ")] +
                    [it[3] for it in body if it[0] == "kv" and it[1] == "useChassisPhysicsCollision"
                     and it[2].lower() == "false"] + [10 ** 9])
        late = [it[2] for it in body if it[0] == "kv" and it[1] == "template" and "/" not in it[2] and it[3] > first]
        if late:
            rep.line("ERREUR", name, "« template = " + ", ".join(late) + " » après les boîtes ou leur drapeau : boîtes effacées")
        else:
            rep.line("OK", name, "aucun template entier après les boîtes de collision")
        nbox = len([it for it in body if it[0] == "blk" and it[1].startswith("physics ")])
        if nbox and kv(body, "useChassisPhysicsCollision") is None:
            rep.line("ATTENTION", name, f"{nbox} boîte(s) sans « useChassisPhysicsCollision = false » : le châssis compte aussi")
        # 2. nombres
        rep.line("ERREUR" if nbox > 10 else "OK", name, f"{nbox} boîte(s) de collision (au plus 10)")
        rep.line("ERREUR" if len(wheels) > 4 else "OK", name, f"{len(wheels)} roue(s) physique(s) (au plus 4)")
        # 3. pneus
        parts = set()
        for it in body:
            if it[0] == "kv" and it[1] == "template":
                if it[2] == "Tire":
                    parts |= TIRE_TEMPLATE_PARTS
                elif it[2].startswith("Tire/part/"):
                    parts.add(it[2].split("/")[-1])
            elif it[0] == "blk" and it[1].startswith("part "):
                parts.add(it[1].split()[1])
        missing = [w for w, _, _ in wheels if "Tire" + w not in parts]
        if missing:
            rep.line("ERREUR", name, "roue(s) sans pièce Tire<roue> (ne roulent pas) : " + ", ".join(missing))
        elif wheels:
            rep.line("OK", name, "chaque roue a sa pièce Tire<roue>")
        if not wheels:
            continue
        # 4. hauteur de l'origine
        h = min(scale * (r - (off[1] + my)) for _, off, r in wheels)
        seats = blocks(body, "passenger")
        if seats:
            lvl = "ERREUR" if h < ORIGIN_ERR else "ATTENTION" if h < ORIGIN_WARN else "OK"
            rep.line(lvl, name, f"origine à {h:.2f} au-dessus du sol au repos (places : au moins {ORIGIN_WARN}, jeu 0,21 à 0,46)")
        # 7. garde au sol d'apparition
        com = nums(kv(body, "centerOfMassOffset") or "0 0 0") or [0, 0, 0]
        ext = nums(kv(body, "extents") or "")
        bottom = min(scale * (off[1] + my - r) for _, off, r in wheels)
        if ext:
            low = scale * (com[1] - ext[1] / 2)
            rep.line("ATTENTION" if low < bottom - 1e-6 else "OK", name,
                     f"bas de la boîte extents {low:.2f}, bas des roues {bottom:.2f}")
        # 5. charge par roue (centre de masse du moteur physique = origine du véhicule : voir l'en-tête)
        mass = float(kv(body, "mass") or 0)
        is_trailer = "Trailer" in name
        m = mass + (TRAILER_PARTS_KG if is_trailer else PARTS_KG)
        mo = model_offset(body)
        pts = [(scale * (off[0] + mo[0]), scale * (off[2] + mo[2])) for _, off, _ in wheels]
        cases = [("seul", [(m, 0.0, 0.0)], None)]
        if is_trailer:
            # l'avant d'une remorque repose sur le pivot (attelée) ou sur ses béquilles (dételée) : ses roues ne portent
            # que le reste, appliqué au milieu de ses essieux (équilibre des moments autour du pivot)
            cases = []
            wz = sum(z for _, z in pts) / len(pts)
            for a in blocks(body, "attachment"):
                if kv(a[2], "canAttach") is None:
                    continue
                pz = pivot_local(body, scale, a[1].split()[1])[2]
                share = min(1.0, max(0.0, (0.0 - wz) / (pz - wz))) if pz != wz else 0.0
                cases.append((f"attelée par « {a[1].split()[1]} » ({share * 100:.0f} % sur le pivot)",
                              [(m * (1 - share), 0.0, wz)], None))
        if not is_trailer:
            for (va, aa), can in attach.items():
                if va != name:
                    continue
                for (vb, ab), canb in attach.items():
                    if vb == name or ab not in can or vb not in vehicles:
                        continue
                    bb = vehicles[vb][0]
                    bscale, bmy, bwheels = geometry(bb)
                    bp = pivot_local(bb, bscale, ab)
                    ap = pivot_local(body, scale, aa)
                    if not (bwheels and bp and ap):
                        continue
                    bmo = model_offset(bb)
                    wz = sum(bscale * (off[2] + bmo[2]) for _, off, _ in bwheels) / len(bwheels)
                    bm = float(kv(bb, "mass") or 0) + TRAILER_PARTS_KG
                    share = (0.0 - wz) / (bp[2] - wz) if bp[2] != wz else 0
                    piv = max(0.0, bm * share)
                    cases.append((f"attelé à {vb} (pivot {piv:.0f} kg, {share * 100:.0f} % de la remorque)",
                                  [(m, 0.0, 0.0), (piv, 0.0, ap[2])], (vb, ab, aa)))
        k_spring = float(kv(body, "suspensionStiffness") or 0) * m
        for label, loads, pair in cases:
            f = wheel_loads(pts, loads) if len(pts) >= 3 else None
            if f is None:
                continue
            mx = max(f)
            lvl = "ERREUR" if mx > CAP_KG else "ATTENTION" if mx > 0.85 * CAP_KG else "OK"
            rep.line(lvl, name, f"{label} : roue la plus chargée {mx:.0f} kg (plafond {CAP_KG:.0f} ; masse en jeu ~{m:.0f})")
            if pair and k_spring > 0 and len(pts) == 4:
                sat, tip = roll_limits(pts, [(kg * G, x, z) for kg, x, z in loads], k_spring)
                rep.line("OK", name, f"{label} : 1re roue au plafond à {sat:.0f} N.m de roulis, plus d'équilibre "
                         f"au-delà de {tip:.0f} N.m")
        # 9. hauteur de l'attelage (véhicule qui tire une remorque « Trailer » du mod)
        if not is_trailer:
            h0 = min(scale * (r - (off[1] + my)) for _, off, r in wheels)
            ri = float(kv(body, "rollInfluence") or 1.0)
            for (va, aa), can in sorted(attach.items()):
                if va != name or not any(vb != name and "Trailer" in vb and ab in can for (vb, ab) in attach):
                    continue
                ap = pivot_local(body, scale, aa)
                arm = ap[1] + ri * h0
                lvl = "ATTENTION" if ap[1] > HITCH_WARN else "OK"
                rep.line(lvl, name, f"attache « {aa} » : attelage à {ap[1]:+.2f} de l'origine (centre de masse physique), "
                         f"{h0 + ap[1]:.2f} du sol (ressorts au repos) ; bras de roulis d'une force latérale {arm:.2f} "
                         f"(jeu : -0,61 à +0,20 de l'origine ; au plus {HITCH_WARN})")
        # 10. attelés : boîtes de la remorque contre celles du tracteur, lacet -90° à +90°
        if not is_trailer:
            for (va, aa), can in sorted(attach.items()):
                if va != name:
                    continue
                for (vb, ab) in sorted(attach):
                    if vb == name or "Trailer" not in vb or ab not in can or vb not in vehicles:
                        continue
                    bb = vehicles[vb][0]
                    bscale = geometry(bb)[0]
                    pa, pb = pivot_local(body, scale, aa), pivot_local(bb, bscale, ab)
                    boxes_a, boxes_b = physics_boxes(body, scale), physics_boxes(bb, bscale)
                    if not (pa and pb and boxes_a and boxes_b):
                        continue
                    best = (1e9, None)
                    for yaw in range(-90, 91, 2):
                        for roll in (-3, 0, 3):
                            for pitch in (-5, 0, 5):
                                rb = _mm(_mm(_rot("z", roll), _rot("y", yaw)), _rot("x", pitch))
                                rpb = _mv(rb, pb)
                                t = [pa[i] - rpb[i] for i in range(3)]
                                for na, ca, ea, ra in boxes_a:
                                    for nb, cb, eb, rbox in boxes_b:
                                        c2 = [v + t[i] for i, v in enumerate(_mv(rb, cb))]
                                        gap = obb_gap(ca, ra, ea, c2, _mm(rb, rbox), eb)
                                        if gap < best[0]:
                                            best = (gap, (yaw, roll, pitch, na, nb))
                    gap, where = best
                    lvl = "ERREUR" if gap < 0 else "OK"
                    rep.line(lvl, name, f"attelé à {vb} : boîtes séparées d'au moins {gap:.2f} de -90° à +90° de lacet "
                             f"(roulis ±3°, tangage ±5°) ; au plus près : lacet {where[0]}°, {where[3]} du tracteur "
                             f"et {where[4]} de la remorque" if gap >= 0 else
                             f"attelé à {vb} : boîtes l'une dans l'autre ({gap:.2f}) à {where[0]}° de lacet, roulis "
                             f"{where[1]}°, tangage {where[2]}° : {where[3]} du tracteur et {where[4]} de la remorque")
    # 8. modèles au shader vehiclewheel faits d'un FBX : deux couches d'uv identiques
    print("- modèles au shader vehiclewheel")
    models_x = os.path.join(os.path.dirname(os.path.abspath(root)), "models_X")
    all_models = {}
    for f in sorted(files):
        all_models.update(models_in(f))
    for f in sorted(files):
        for mname, items in sorted(models_in(f).items()):
            if (kv(items, "shader") or "").lower() != "vehiclewheel":
                continue
            if (kv(items, "static") or "true").lower() == "false":
                rep.line("ERREUR", mname, "modèle à squelette au shader vehiclewheel : pas dessiné en jeu ; shader = vehicle "
                         "(règle 11)")
                continue
            mesh = kv(items, "mesh") or ""
            path = os.path.join(models_x, *mesh.split("/")) + ".fbx"
            if not os.path.exists(path):
                rep.line("ATTENTION", mname, f"maillage {mesh} : pas de .fbx dans models_X, non contrôlé")
                continue
            geoms = fbx_uv_sets(path)
            if not geoms:
                rep.line("ATTENTION", mname, f"{mesh}.fbx : pas un FBX binaire lisible, non contrôlé")
                continue
            bad = [len(g) for g in geoms if len(g) < 2]
            diff = [g for g in geoms if len(g) >= 2 and (len(g[0]) != len(g[1]) or any(
                abs(a[0] - b[0]) > 1e-6 or abs(a[1] - b[1]) > 1e-6 for a, b in zip(g[0], g[1])))]
            if bad:
                rep.line("ERREUR", mname, f"{mesh}.fbx : {min(bad)} couche d'uv ; vehiclewheel lit la 2e (attribut 3) : "
                         "pneu rayé de l'atlas en jeu")
            elif diff:
                rep.line("ATTENTION", mname, f"{mesh}.fbx : 2e couche d'uv différente de la 1re (le jeu peint la roue avec la 2e)")
            else:
                rep.line("OK", mname, f"{mesh}.fbx : {len(geoms[0])} couches d'uv, la 2e = la 1re (lue par vehiclewheel)")
    # 12. (P2) modèles au shader vehicle_multiuv faits d'un FBX : deux couches d'uv, la 2e pour les dégâts
    print("- modèles au shader vehicle_multiuv")
    shaders_dir = next((os.path.join(os.path.dirname(r), "shaders") for r in GAME_SCRIPTS if r and os.path.isdir(r)),
                       None)
    for f in sorted(files):
        for mname, items in sorted(models_in(f).items()):
            shader = (kv(items, "shader") or "").lower()
            if "multiuv" not in shader:
                continue
            if (kv(items, "static") or "true").lower() == "false":
                vert = os.path.join(shaders_dir, shader + ".vert") if shaders_dir else None
                if not (vert and os.path.exists(vert)):
                    rep.line("ATTENTION", mname, f"modèle à squelette au shader {shader} : le jeu n'a pas de {shader}.vert "
                             "(seulement *_static.vert) ; non essayé, garder « shader = vehicle » pour les pièces animées")
            mesh = kv(items, "mesh") or ""
            path = os.path.join(models_x, *mesh.split("/")) + ".fbx"
            if not os.path.exists(path):
                rep.line("ATTENTION", mname, f"maillage {mesh} : pas de .fbx dans models_X, non contrôlé")
                continue
            geoms = fbx_uv_sets(path)
            if not geoms:
                rep.line("ATTENTION", mname, f"{mesh}.fbx : pas un FBX binaire lisible, non contrôlé")
                continue
            bad = [len(g) for g in geoms if len(g) < 2]
            if bad:
                rep.line("ERREUR", mname, f"{mesh}.fbx : {min(bad)} couche d'uv ; {shader} lit la 2e (attribut 3) pour la "
                         "rouille, les bosses et le sang : lue d'un autre modèle en jeu")
                continue
            same = [g for g in geoms if len(g[0]) == len(g[1]) and all(
                abs(a[0] - b[0]) <= 1e-6 and abs(a[1] - b[1]) <= 1e-6 for a, b in zip(g[0], g[1]))]
            out01 = sum(1 for g in geoms for u, v in g[1] if not (-1e-4 <= u <= 1 + 1e-4 and -1e-4 <= v <= 1 + 1e-4))
            if same:
                rep.line("ATTENTION", mname, f"{mesh}.fbx : 2e couche d'uv égale à la 1re : rouille et bosses posées sur "
                         "l'atlas, comme au shader vehicle")
            elif out01:
                rep.line("ATTENTION", mname, f"{mesh}.fbx : {out01} coin(s) de la 2e couche d'uv hors de [0 ; 1]")
            else:
                rep.line("OK", mname, f"{mesh}.fbx : {len(geoms[0])} couches d'uv, la 2e dans [0 ; 1] (rouille, bosses, "
                         f"sang de {shader})")
    # 11. pièces animées : modèle à squelette, prises du FBX
    print("- pièces animées")
    game, mod_items = game_index(), item_names(root)
    for name, (body, _) in sorted(vehicles.items()):
        for part in blocks(body, "part"):
            anims = [a for a in blocks(part[2], "anim") if kv(a[2], "anim")]
            if not anims:
                continue
            pname = part[1].split()[1]
            files_m = [kv(m[2], "file") for m in blocks(part[2], "model") if kv(m[2], "file")]
            if not files_m:
                rep.line("ERREUR", name, f"pièce {pname} : {len(anims)} anim(s) sans modèle")
                continue
            for mf in files_m:
                items = all_models.get(mf)
                if items is None:
                    rep.line("ATTENTION", name, f"pièce {pname} : modèle {mf} absent des scripts du mod (modèle du jeu ?)")
                    continue
                if (kv(items, "static") or "true").lower() != "false":
                    rep.line("ERREUR", name, f"pièce {pname} : modèle {mf} sans « static = false » : ses anims ne se jouent pas")
                    continue
                if (kv(items, "shader") or "").lower() != "vehicle":
                    rep.line("ERREUR", name, f"pièce {pname} : modèle {mf} au shader « {kv(items, 'shader')} » : un modèle "
                             "à squelette n'est dessiné qu'avec « shader = vehicle » (portières du jeu)")
                    continue
                item, tpl = kv(part[2], "itemType"), None
                if not item:
                    item, tpl = template_item(body, pname, game)
                if not item:
                    if tpl and game is None:
                        rep.line("ATTENTION", name, f"pièce {pname} : itemType du gabarit {tpl}, jeu introuvable "
                                 "(PZ_GAME_SCRIPTS) : objet non contrôlé")
                    else:
                        rep.line("ERREUR", name, f"pièce {pname} : pas d'itemType : le modèle d'une pièce sans objet "
                                 "installé n'est pas dessiné")
                    continue
                mech = kv(body, "mechanicType")
                if mech and (kv(part[2], "specificItem") or "true").lower() != "false":
                    known = mod_items | (game["items"] if game else set())
                    if item + mech not in known:
                        rep.line("ERREUR", name, f"pièce {pname} : pas de « specificItem = false » : le jeu cherchera "
                                 f"{item}{mech} (mechanicType ajouté au nom), introuvable")
                        continue
                mesh = (kv(items, "mesh") or "").split("|")[0]
                path = os.path.join(models_x, *mesh.split("/")) + ".fbx"
                wanted = sorted(set(kv(a[2], "anim") for a in anims))
                if not os.path.exists(path):
                    rep.line("ATTENTION", name, f"pièce {pname} : {mesh}.fbx absent, prises {', '.join(wanted)} non contrôlées")
                    continue
                info = fbx_anim_info(path)
                if info is None:
                    rep.line("ATTENTION", name, f"pièce {pname} : {mesh}.fbx pas un FBX binaire lisible, non contrôlé")
                    continue
                stacks, bones, clusters = info
                missing = [w for w in wanted if w not in stacks]
                if missing or not bones:
                    rep.line("ERREUR", name, f"pièce {pname} : {mesh}.fbx : " +
                             (f"prise(s) absente(s) {', '.join(missing)} (prises : {', '.join(sorted(stacks)) or 'aucune'})"
                              if missing else "aucun os (LimbNode)"))
                elif bones - clusters:
                    rep.line("ATTENTION", name, f"pièce {pname} : {mesh}.fbx : os sans grappe de peau "
                             f"{', '.join(sorted(bones - clusters))} : il ne déplace aucun sommet")
                else:
                    rep.line("OK", name, f"pièce {pname} : {len(anims)} anim(s) sur {mesh}.fbx (prises "
                             f"{', '.join(wanted)} ; os {', '.join(sorted(bones))}, chacun avec sa grappe de peau)")
    # 6. attaches réciproques
    print("- attaches")
    for (va, aa), can in sorted(attach.items()):
        for target in sorted(can):
            partners = [(vb, ab) for (vb, ab) in attach if ab == target and vb != va]
            if not partners:
                continue   # attache d'un véhicule du jeu : pas contrôlable ici
            back = [p for p in partners if aa in attach[p]]
            if not back:
                rep.line("ATTENTION", va, f"attache « {aa} » cite « {target} », qui ne la cite pas en retour")
    print(f"{rep.errors} erreur(s)")
    return 1 if rep.errors else 0


if __name__ == "__main__":
    sys.exit(main())
