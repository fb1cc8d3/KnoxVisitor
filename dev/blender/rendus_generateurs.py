"""Maquette de la version C du générateur du plateau (19/12/2026, convoi_generateur.LOOKS) : les quatre générateurs
du jeu refaits (rouge, jaune, bleu, ancien), modèles détaillés aux teintes unies, même caméra et même lumière, pour la
page de choix. Rien n'est écrit dans le mod ni dans le dépôt.

    blender -b --factory-startup -P dev/blender/rendus_generateurs.py -- --sortie=<dossier>
écrit <dossier>/gen_C_<nom>.png pour chaque nom de LOOKS.
"""
import math
import os
import sys

import bpy
import mathutils

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import convoi_commun as C
import convoi_generateur as CG
import m1000


def couleurs():
    cats = dict(C.CATS)
    cats.update(m1000.CATS_GEN)
    cats.update(CG.CATS)
    cats.update(CG.CATS_C)
    return {k: v[1] for k, v in cats.items()}


def scene(out):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.cycles.device = "CPU"
    sc.render.resolution_x = sc.render.resolution_y = 520
    sc.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.15
    c = mathutils.Vector((0.0, 0.0, 0.30))
    d = mathutils.Vector((1.0, -1.0, 0.82)).normalized()
    cam.location = c + d * 20
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sc.collection.objects.link(sun)
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(35), math.radians(10), math.radians(140))
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.62, 0.60, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    bpy.ops.mesh.primitive_plane_add(size=4.0, location=(0, 0, 0))
    pl = bpy.context.active_object
    m = bpy.data.materials.new("plateau")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.12, 0.125, 0.11, 1)
    pl.data.materials.append(m)
    sc.render.filepath = out


def peindre(ob, cols, teinte):
    for i, m in enumerate(ob.data.materials):
        cat = m["cat"]
        if teinte and cat == "gen_rouge":
            cat = teinte
        rgb = cols.get(cat, (128, 128, 128))
        nm = bpy.data.materials.new("%s_%d" % (cat, i))
        nm.use_nodes = True
        b = nm.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*[(v / 255.0) ** 2.2 for v in rgb], 1)
        b.inputs["Roughness"].default_value = 0.55 if cat.startswith("gen_") else 0.7
        ob.data.materials[i] = nm


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = next((x.split("=", 1)[1] for x in a if x.startswith("--sortie=")), None)
    if not out:
        sys.exit("rendus_generateurs.py : --sortie=<dossier>")
    os.makedirs(out, exist_ok=True)
    cols = couleurs()
    for nom in CG.LOOKS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene(os.path.join(out, "gen_C_%s.png" % nom))
        g = C.Geo(True)
        teinte = CG.build_look(g, lambda p: p, nom)
        ob = C.make_object(g, "gen_" + nom, bpy.context.scene.collection, hi=True)
        peindre(ob, cols, teinte)
        bpy.ops.render.render(write_still=True)
        print("INFO", nom, "triangles (détaillé)", g.tris())


main()
