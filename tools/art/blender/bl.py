"""Helpers for building low-poly scenes inside Blender (imported by render.py and models.py).

Units: 1 Blender unit = 1 floor tile = 32 px. The world origin is the sprite's anchor (for buildings
and props: the middle of the front edge, on the ground). +X is right (east), +Y is away from the
camera (north), +Z is up. The camera is orthographic and pitched THETA degrees below horizontal, and
the scene is stretched along Y by 1/sin(THETA) so floor tiles come out square, as the game expects.
A height of z units therefore appears z * 32 * cos(THETA) pixels tall.

Materials are palette references, not colours: mat("wood", 3) means "the wood ramp, index 3 where
fully lit". The renderer records which material covers each pixel and how much light it gets,
and the post-process picks the ramp shade from that. emissive=True ignores lighting (windows, fire).
"""
import math

import bpy

THETA = 50.0
COS = math.cos(math.radians(THETA))
SIN = math.sin(math.radians(THETA))

MATS: list[dict] = []          # index -> {"ramp", "idx", "emissive", "flat"}
_MAT_CACHE: dict = {}
OBJECTS: list = []


def screen_h(z: float) -> float:
    """Pixels on screen for a height of z units."""
    return z * 32 * COS


def units_for_px(px: float) -> float:
    """Height in units that shows as px pixels on screen."""
    return px / (32 * COS)


def reset():
    MATS.clear()
    _MAT_CACHE.clear()
    OBJECTS.clear()
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)


def mat(ramp: str, idx: int, emissive: bool = False, flat: bool = False):
    """A palette material. flat=True: shading moves at most one step (good for small details)."""
    key = (ramp, idx, emissive, flat)
    if key in _MAT_CACHE:
        return _MAT_CACHE[key]
    m = bpy.data.materials.new(f"M{len(MATS)}_{ramp}{idx}{'_e' if emissive else ''}")
    m.use_nodes = True
    m["mid"] = len(MATS)
    MATS.append({"ramp": ramp, "idx": idx, "emissive": emissive, "flat": flat})
    _MAT_CACHE[key] = m
    return m


def _obj(name, verts, faces, m, smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    o.data.materials.append(m)
    bpy.context.scene.collection.objects.link(o)
    OBJECTS.append(o)
    return o


def box(x0, y0, z0, x1, y1, z1, m, name="box"):
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return _obj(name, v, f, m)


def cbox(cx, cy, z0, w, d, h, m, name="box"):
    """Box by centre (x, y), size and base height."""
    return box(cx - w / 2, cy - d / 2, z0, cx + w / 2, cy + d / 2, z0 + h, m, name)


def gable(x0, x1, y0, y1, z_eave, z_ridge, m, overhang=0.15, thickness=0.08, name="roof"):
    """A gable roof whose ridge runs along X (east-west), with overhang at front, back and sides."""
    ym = (y0 + y1) / 2
    xa, xb = x0 - overhang, x1 + overhang
    ya, yb = y0 - overhang, y1 + overhang
    slope = (z_ridge - z_eave) / (ym - y0)
    za, zb = z_eave - overhang * slope, z_eave - overhang * slope
    t = thickness
    v = [(xa, ya, za), (xb, ya, za), (xb, ym, z_ridge), (xa, ym, z_ridge), (xa, yb, zb), (xb, yb, zb),
         (xa, ya, za - t), (xb, ya, za - t), (xb, ym, z_ridge - t), (xa, ym, z_ridge - t), (xa, yb, zb - t), (xb, yb, zb - t)]
    f = [(0, 1, 2, 3), (3, 2, 5, 4), (6, 9, 8, 7), (9, 10, 11, 8), (0, 6, 7, 1), (4, 5, 11, 10), (0, 3, 9, 6), (3, 4, 10, 9),
         (1, 7, 8, 2), (2, 8, 11, 5)]
    return _obj(name, v, f, m)


def gable_end(x, y0, y1, z_eave, z_ridge, m, name="gable_end"):
    """The triangular wall under a gable roof's end."""
    ym = (y0 + y1) / 2
    return _obj(name, [(x, y0, z_eave), (x, y1, z_eave), (x, ym, z_ridge)], [(0, 1, 2)], m)


def shingles(x0, x1, y0, y1, z_eave, z_ridge, m, m_lip, rows=4, overhang=0.15, lip=0.1, name="shingles", seams=0.42, seed=0):
    """Gable roof (ridge along X) built from overlapping courses. Each course ends in a lip of m_lip,
    which draws the tile lines; the two slopes catch the light differently."""
    ym = (y0 + y1) / 2
    run = ym - y0
    slope = (z_ridge - z_eave) / run
    for side in (0, 1):
        edge = y0 - overhang if side == 0 else y1 + overhang
        span = abs(ym - edge)
        sgn = 1 if side == 0 else -1
        for i in range(rows):
            t0, t1 = i / rows, min(1.0, (i + 1) / rows + 0.03)
            ya, yb = edge + sgn * span * t0, edge + sgn * span * t1
            za = z_ridge - slope * abs(ym - ya)
            zb = z_ridge - slope * abs(ym - yb)
            xa, xb = x0 - overhang, x1 + overhang
            # sawtooth: each course starts `lip` above the roof line and ends on it, so the riser at its
            # lower edge is exposed and draws a clean tile line
            v = [(xa, ya, za + lip), (xb, ya, za + lip), (xb, yb, zb), (xa, yb, zb)]
            _obj(f"{name}{side}{i}", v, [(0, 1, 2, 3) if side == 0 else (3, 2, 1, 0)], m)
            lv = [(xa, ya, za - 0.02), (xb, ya, za - 0.02), (xb, ya, za + lip), (xa, ya, za + lip)]
            _obj(f"{name}{side}{i}lip", lv, [(0, 1, 2, 3) if side == 0 else (3, 2, 1, 0)], m_lip)
            if seams and side == 0:  # staggered joints between tiles, on the visible front slope
                import random
                rnd = random.Random(seed * 100 + i)
                x = xa + (seams / 2 if i % 2 else 0) + rnd.uniform(0.05, 0.15)
                while x < xb - 0.1:
                    w2, k = 0.025, 0.006
                    sv = [(x - w2, ya, za + lip + k), (x + w2, ya, za + lip + k), (x + w2, yb, zb + k), (x - w2, yb, zb + k)]
                    _obj(f"{name}seam", sv, [(0, 1, 2, 3)], m_lip)
                    x += seams + rnd.uniform(-0.08, 0.08)


def cyl(cx, cy, z0, z1, r, m, verts=12, name="cyl", smooth=True, r_top=None):
    """Upright cylinder (or cone with r_top), round in the world: its Y radius is pre-shrunk by SIN."""
    r_top = r if r_top is None else r_top
    v, f = [], []
    for i in range(verts):
        a = 2 * math.pi * i / verts
        v.append((cx + r * math.cos(a), cy + r * SIN * math.sin(a), z0))
        v.append((cx + r_top * math.cos(a), cy + r_top * SIN * math.sin(a), z1))
    for i in range(verts):
        j = (i + 1) % verts
        f.append((2 * i, 2 * j, 2 * j + 1, 2 * i + 1))
    f.append(tuple(2 * i + 1 for i in range(verts)))
    f.append(tuple(2 * i for i in reversed(range(verts))))
    o = _obj(name, v, f, m, smooth=False)
    if smooth:
        for p in o.data.polygons[:verts]:
            p.use_smooth = True
    return o


def ball(cx, cy, cz, r, m, rz=None, subdiv=2, name="ball", seed=0, jitter=0.0, ry=None):
    """Icosphere, round in the world (ellipsoid if rz/ry given). jitter roughens it: good for foliage."""
    ry = (r if ry is None else ry) * SIN
    import bmesh
    import random
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    rnd = random.Random(seed)
    for vtx in bm.verts:
        k = 1.0 + (rnd.uniform(-jitter, jitter) if jitter else 0.0)
        vtx.co.x = cx + vtx.co.x * r * k
        vtx.co.y = cy + vtx.co.y * ry * k
        vtx.co.z = cz + vtx.co.z * (rz or r) * k
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    o.data.materials.append(m)
    bpy.context.scene.collection.objects.link(o)
    OBJECTS.append(o)
    return o


def rotate(o, rx=0.0, ry=0.0, rz=0.0, pivot=None):
    """Rotate an object (degrees) about a pivot point (default: its origin)."""
    import mathutils
    rot = mathutils.Euler((math.radians(rx), math.radians(ry), math.radians(rz))).to_matrix().to_4x4()
    p = mathutils.Vector(pivot or (0, 0, 0))
    o.matrix_world = mathutils.Matrix.Translation(p) @ rot @ mathutils.Matrix.Translation(-p) @ o.matrix_world
    return o
