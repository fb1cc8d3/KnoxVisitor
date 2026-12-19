#!/usr/bin/env python3
"""Knox Visitor 0.1 : objets 3D statiques (« props ») découpés en un morceau par case, avec la chaîne de la soucoupe
(decoupe_soucoupe.py, validée en jeu le 30/11 : même repère, même quart de tour, mêmes tuiles de collision).

    python3 -I -B dev/soucoupe/refaire.py                  (tout : soucoupe, props, banc, images de contrôle)
    python3 -I -B dev/soucoupe/decoupe_props.py [--seuil=0.40] [--sources=<dossier>]   (les props seuls)

Sources : dev/soucoupe/sources/sources.json, rubrique « props » (écrite par sources_depuis_constructeurs.py).

Prop « truckV1 » : le camion remorque du poste V1 « Le poste d'écoute » (make_camion.py 1) et la moitié B de la
soucoupe sanglée sur son plateau (demi_b_v1.x, même repère que le camion). Deux maillages, deux textures :
  - TruckV1_<case>  : le camion, texture KnoxVisitor/TruckV1 (camion_v1.png) ;
  - TruckV1B_<case> : la moitié B, texture KnoxVisitor/Saucer/TruckV1B_<case> (0.7.0 : une par morceau, tirée de la
    même peinture que la moitié A du cratère par dev/blender/soucoupe_textures.py ; « par_morceau » dans sources.json).
Une case peut donc porter deux objets (camion + moitié B) ; une seule de ses deux tuiles bloque.
Sans rotation dans le jeu (rot 0), l'avant du camion regarde le sud et le côté conducteur l'est : c'est l'image du
rendu choisi (rendu_camion_v1.png, vu du sud-ouest) vue par la caméra du jeu (au sud-est).

Écrit dans le mod :
  - media/models_X/KnoxVisitor/Props/TruckV1/<Nom>.x ;
  - media/textures/KnoxVisitor/TruckV1.png ;
  - media/scripts/KnoxVisitor/KV_PropTruckV1.txt (un « model » et quatre « spriteModel » par morceau) ;
  - media/lua/server/KnoxVisitor/KV_PropsData.lua (cases, collision, case du pare-chocs avant, sens de marche).
"""
import importlib.util, math, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MEDIA = os.path.join(ROOT, "mod", "Contents", "mods", "KnoxVisitor", "42", "media")

def load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


DS = load("decoupe_soucoupe")


def heading_of(front_world):
    """Sens de marche (rotation 0) : direction du pare-chocs avant depuis le centre, dans le monde du jeu."""
    e, s = front_world[0], front_world[2]
    if abs(s) >= abs(e):
        return "S" if s > 0 else "N"
    return "E" if e > 0 else "W"


def script_text(name, spec, pieces):
    L = ["/* Knox Visitor : prop « %s » (%s). Fichier généré par dev/soucoupe/decoupe_props.py." % (name, spec["title"]),
         "   Un morceau par case : « model » = maillage du morceau (repère .x du jeu, centre de la case),",
         "   « spriteModel » <nom>_r<rotation> = ce morceau tourné de 0, 90, 180 ou 270 degrés (sens des aiguilles,",
         "   vu de dessus) autour du centre de sa case ; KV_Props.lua le donne à l'objet avec setSpriteModelName. */",
         "", "module %s" % DS.MODULE, "{", "    imports", "    {", "        Base", "    }", ""]
    for pc in pieces:
        m = pc["model"]
        L += ["    model %s" % m, "    {", "        mesh = %s/%s," % (spec["mesh_dir"], m), "        texture = %s," % pc["tex"],
              "        static = true,", "        undoCoreScale = true,", "    }", ""]
        for r in DS.ROTS:
            L += ["    spriteModel %s_r%d" % (m, r), "    {", "        modelScript = %s.%s," % (DS.MODULE, m),
                  "        translate = 0.0 0.0 0.0,", "        rotate = 0.0 %.1f 0.0," % DS.ROTATE_Y[r], "        scale = 1.0,",
                  "    }", ""]
    L += ["}", ""]
    return "\n".join(L)


def lua_data(results, seuil):
    L = ["-- Knox Visitor : objets 3D statiques (« props ») découpés en un morceau par case. Généré par",
         "-- dev/soucoupe/decoupe_props.py : ne pas modifier à la main (relancer l'outil).",
         "-- pieces : dx vers l'est, dy vers le sud, en cases, depuis la case centre (rotation 0) ; model = bloc « model »",
         "-- de media/scripts/KnoxVisitor/KV_Prop*.txt ; solid = la case bloque le passage (objet sur au moins %d %% de la"
         % round(seuil * 100),
         "-- case ; une seule tuile bloquante par case) ; h = hauteur du morceau (m).",
         "-- front = case du milieu du pare-chocs avant (rotation 0) ; heading = sens de marche (rotation 0).",
         "",
         "KnoxVisitor = KnoxVisitor or {}",
         "KnoxVisitor.PropsData = KnoxVisitor.PropsData or {}",
         ""]
    for name in sorted(results):
        res = results[name]
        L.append("KnoxVisitor.PropsData.%s = {" % name)
        L.append("    heading = \"%s\"," % res["heading"])
        L.append("    front = { dx = %d, dy = %d }," % res["front"])
        L.append("    pieces = {")
        for pc in res["pieces"]:
            L.append("        { dx = %d, dy = %d, model = \"%s\", solid = %s, h = %.2f }," % (
                pc["dx"], pc["dy"], pc["model"], "true" if pc["solid"] else "false", pc["h"]))
        L += ["    },", "}", ""]
    return "\n".join(L)


def cut_prop(name, spec, seuil, src):
    """spec (sources.json) : parts = [{prefixe, x, texture, texture_mod}], avant = [X, Z] du milieu du pare-chocs
    avant dans le repère des sources."""
    spec = dict(spec, mesh_dir="KnoxVisitor/Props/%s" % (name[0].upper() + name[1:]),
                script="KV_Prop%s.txt" % (name[0].upper() + name[1:]))
    spec["title"] = spec.get("titre", name)
    parts = {}
    tdir = os.path.join(MEDIA, "textures", "KnoxVisitor")
    os.makedirs(tdir, exist_ok=True)
    spec["parts_full"] = []
    for part in spec["parts"]:
        parts[part["prefixe"]] = DS.read_part(os.path.join(src, part["x"]))
        if part.get("par_morceau"):
            # 0.7.0 : une texture par morceau, KnoxVisitor/<texture_mod>/<morceau> (dev/blender/soucoupe_textures.py la
            # fait ensuite depuis la grande texture, dont le .x garde les uv jusque-là)
            spec["parts_full"].append((part["prefixe"], part["x"], "KnoxVisitor/%s/{m}" % part["texture_mod"], "{m}.png"))
            continue
        shutil.copyfile(os.path.join(src, part["texture"]), os.path.join(tdir, part["texture_mod"] + ".png"))
        spec["parts_full"].append((part["prefixe"], part["x"], "KnoxVisitor/" + part["texture_mod"], part["texture_mod"] + ".png"))
    fx, fz = spec["avant"]
    # 5 cm vers le centre : la case du pare-chocs est celle du camion, pas celle d'à côté
    ln = math.hypot(fx, fz) or 1.0
    fw = DS.to_world((fx - 0.05 * fx / ln, 0.0, fz - 0.05 * fz / ln))
    spec["heading"] = heading_of(fw)
    size = None

    cal = spec.get("calage")
    pe, ps = (cal["est"], cal["sud"]) if cal else DS.choose_phase(parts)   # calage fixé : celui de la 0.1.x
    alltris = [t for tl in parts.values() for t in tl]
    pv = [v[0] for t in alltris for v in t]
    cov = DS.coverage(alltris, pe, ps)
    cuts, area = {}, {}
    for prefix, tl in parts.items():
        tiles, a1 = DS.cut(tl, pe, ps)
        a0 = sum(DS.tri_area(t[0][0], t[1][0], t[2][0]) for t in tl)
        assert abs(a1 - a0) < 1e-6 * max(1.0, a0), (prefix, a0, a1)
        cuts[prefix] = tiles
        area[prefix] = (a0, a1, len(tl), sum(len(x) for x in tiles.values()))
    occupied = set(k for tiles in cuts.values() for k in tiles)
    mx = ((min(p[0] for p in pv) + max(p[0] for p in pv)) / 2 - pe, (min(p[2] for p in pv) + max(p[2] for p in pv)) / 2 - ps)
    origin = min(occupied, key=lambda k: ((k[0] - mx[0]) ** 2 + (k[1] - mx[1]) ** 2, k))
    front = (DS.tile_of(fw[0], pe) - origin[0], DS.tile_of(fw[2], ps) - origin[1])
    assert (front[0] + origin[0], front[1] + origin[1]) in occupied
    pieces = []
    solid_done = set()
    for k in sorted(occupied, key=lambda k: (k[1], k[0])):
        for prefix, _, tex, texfile in spec["parts_full"]:
            tl = cuts[prefix].get(k)
            if not tl:
                continue
            dx, dy = k[0] - origin[0], k[1] - origin[1]
            solid = cov.get(k, 0.0) >= seuil and k not in solid_done
            if solid:
                solid_done.add(k)
            for t in tl:
                for v in t:
                    assert -0.5 - DS.EPS <= v[0][0] <= 0.5 + DS.EPS and -0.5 - DS.EPS <= v[0][2] <= 0.5 + DS.EPS
            m = "%s_%s" % (prefix, DS.tag(dx, dy))
            pieces.append(dict(dx=dx, dy=dy, model=m, tris=tl, solid=solid, tex=tex.format(m=m),
                               texfile=texfile.format(m=m), h=max(v[0][1] for t in tl for v in t)))

    mdir = os.path.join(MEDIA, "models_X", *spec["mesh_dir"].split("/"))
    os.makedirs(mdir, exist_ok=True)
    for fn in os.listdir(mdir):
        if fn.endswith(".x"):
            os.remove(os.path.join(mdir, fn))
    MS = load("make_saucer")
    for pc in pieces:
        Vp, Np, UVp, Fp = DS.piece_mesh(pc["tris"], True)
        DS.write_x(MS, os.path.join(mdir, pc["model"] + ".x"), Vp, Fp, Np, UVp, pc["model"], pc["texfile"])
    sdir = os.path.join(MEDIA, "scripts", "KnoxVisitor")
    os.makedirs(sdir, exist_ok=True)
    with open(os.path.join(sdir, spec["script"]), "w", newline="\n") as f:
        f.write(script_text(name, spec, pieces))

    ex = [p[0] for p in pv]; ez = [p[2] for p in pv]; ey = [p[1] for p in pv]
    print("%s : grille calée est %+.1f, sud %+.1f ; emprise %.2f x %.2f m (est x sud, rotation 0), haut %.2f m" % (
        name, pe, ps, max(ex) - min(ex), max(ez) - min(ez), max(ey)))
    for prefix, (a0, a1, n0, n1) in area.items():
        print("  %s : %d morceaux, %d triangles avant, %d après ; aire %.4f m2 = %.4f m2" % (
            prefix, sum(1 for p in pieces if p["model"].startswith(prefix + "_")), n0, n1, a0, a1))
    print("  %d objets, %d cases, %d bloquantes ; pare-chocs avant en case (%+d, %+d), marche vers le %s" % (
        len(pieces), len(occupied), len(solid_done), front[0], front[1], spec["heading"]))
    rows = []
    ks = list(occupied)
    for y in range(min(k[1] for k in ks), max(k[1] for k in ks) + 1):
        row = ""
        for x in range(min(k[0] for k in ks), max(k[0] for k in ks) + 1):
            k = (x, y)
            if k not in occupied:
                row += "."
            elif (x - origin[0], y - origin[1]) == front:
                row += "F"
            elif k == origin:
                row += "+" if k in solid_done else "o"
            else:
                row += "#" if k in solid_done else "-"
        rows.append(row)
    print("  plan (nord en haut ; # bloquant, - libre, + centre, F pare-chocs avant) :")
    for r in rows:
        print("   ", r)
    return dict(pieces=pieces, front=front, heading=spec["heading"])


def cut_props(src=DS.SOURCES, seuil=0.40):
    results = {}
    for name, spec in sorted(DS.manifest(src).get("props", {}).items()):
        results[name] = cut_prop(name, spec, seuil, src)
    ldir = os.path.join(MEDIA, "lua", "server", "KnoxVisitor")
    os.makedirs(ldir, exist_ok=True)
    with open(os.path.join(ldir, "KV_PropsData.lua"), "w", newline="\n") as f:
        f.write(lua_data(results, seuil))
    return results


def main():
    opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    cut_props(opts.get("sources", DS.SOURCES), float(opts.get("seuil", "0.40")))


if __name__ == "__main__":
    main()
