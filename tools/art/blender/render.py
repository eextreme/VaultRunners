"""Runs inside Blender (started by tools/art/make_blender.py):

    blender -b --factory-startup --python render.py -- KEY FW FH OX OY FRAMES SS OUTDIR

For each frame it builds the model (models.py), then renders two passes at SS x the sprite size:
  <OUTDIR>/<name>_light_<f>.png   how much light each pixel gets (all surfaces plain white)
  <OUTDIR>/<name>_id_<f>.png      which palette material covers it (red channel = material index)
and writes <name>_mats_<f>.json with the material list. make_blender.py turns these into pixel art.
"""
import json
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bl  # noqa: E402
import models  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
KEY, FW, FH, OX, OY, FRAMES, SS, OUT = argv[0], *map(int, argv[1:7]), argv[7]
NAME = KEY.replace("/", "__")


def setup_scene():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x = FW * SS
    sc.render.resolution_y = FH * SS
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "8"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = 0.0
    sc.view_settings.gamma = 1.0
    sc.display_settings.display_device = "sRGB"
    sc.cycles.max_bounces = 2
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    return sc


def add_camera(sc):
    cd = bpy.data.cameras.new("cam")
    cd.type = "ORTHO"
    M = max(FW, FH)
    cd.ortho_scale = M / 32.0
    # put the anchor (OX, OY) on the world origin
    cd.shift_x = (FW / 2 - OX) / M
    cd.shift_y = (OY - FH / 2) / M
    cam = bpy.data.objects.new("cam", cd)
    th = math.radians(bl.THETA)
    cam.location = (0.0, -60 * math.cos(th), 60 * math.sin(th))
    cam.rotation_euler = (math.radians(90 - bl.THETA), 0.0, 0.0)
    sc.collection.objects.link(cam)
    sc.camera = cam


def add_sun(sc):
    ld = bpy.data.lights.new("sun", "SUN")
    ld.energy = 3.2
    ld.angle = math.radians(3)
    sun = bpy.data.objects.new("sun", ld)
    # light comes from the top left of the screen: west, slightly towards the camera, high up
    d = (-0.62, -0.30, 1.0)
    import mathutils
    v = mathutils.Vector(d).normalized()
    sun.rotation_euler = v.to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(sun)


def stretch_scene():
    """Scale everything along Y by 1/sin(theta) so the floor projects square."""
    root = bpy.data.objects.new("stretch", None)
    bpy.context.scene.collection.objects.link(root)
    root.scale = (1.0, 1.0 / bl.SIN, 1.0)
    for o in bl.OBJECTS:
        o.parent = root  # parent inverse stays identity, so world = stretch @ object


def set_world(sc, strength):
    w = sc.world
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (1, 1, 1, 1)
    bg.inputs[1].default_value = strength


def light_materials():
    for m in bpy.data.materials:
        if "mid" not in m:
            continue
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        info = bl.MATS[m["mid"]]
        if info["emissive"]:
            sh = nt.nodes.new("ShaderNodeEmission")
            sh.inputs[0].default_value = (1, 1, 1, 1)
        else:
            sh = nt.nodes.new("ShaderNodeBsdfDiffuse")
            sh.inputs[0].default_value = (0.8, 0.8, 0.8, 1)
        nt.links.new(sh.outputs[0], out.inputs[0])


def id_materials():
    for m in bpy.data.materials:
        if "mid" not in m:
            continue
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        sh = nt.nodes.new("ShaderNodeEmission")
        k = m["mid"] + 1
        sh.inputs[0].default_value = (k / 64.0, 0.0, 0.0, 1)
        sh.inputs[1].default_value = 1.0
        nt.links.new(sh.outputs[0], out.inputs[0])


def render(sc, path, samples, filt):
    sc.cycles.samples = samples
    sc.cycles.filter_width = filt
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    build = models.REGISTRY[KEY]
    for f in range(FRAMES):
        bl.reset()
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        sc = setup_scene()
        add_camera(sc)
        add_sun(sc)
        build(KEY, f, FRAMES)
        stretch_scene()
        set_world(sc, 0.35)
        light_materials()
        render(sc, os.path.join(OUT, f"{NAME}_light_{f}.png"), 96, 1.5)
        set_world(sc, 0.0)
        id_materials()
        render(sc, os.path.join(OUT, f"{NAME}_id_{f}.png"), 1, 0.01)
        with open(os.path.join(OUT, f"{NAME}_mats_{f}.json"), "w") as fh:
            json.dump(bl.MATS, fh)
    print("[RENDER] done", KEY)


main()
