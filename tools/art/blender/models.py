"""Low-poly models for option 2. Each builder makes one frame of one sprite: build(key, frame, frames).
Coordinates follow bl.py: origin = the sprite's anchor, 1 unit = 32 px, Y = depth (pre-stretch, so
y units equal screen tiles), Z = height (shown at cos(THETA) scale)."""
import math

import bl
from bl import box, cbox, cyl, ball, gable_end, mat, shingles, rotate, units_for_px

REGISTRY = {}


def model(*keys):
    def deco(fn):
        for k in keys:
            REGISTRY[k] = fn
        return fn
    return deco


# ------------------------------------------------------------------ buildings
# Footprints match scripts/gfx/painters.gd BUILDINGS: the building fills its w x h tile rectangle on
# screen, the front wall's base sits on the anchor, and up to ~30 px above may hold a chimney.
BUILDINGS = {
    "house": dict(w=5, h=3, wall=("cream", 0), roof=("wood", 2), timber=True, chimney=False, windows=2),
    "smithy": dict(w=6, h=4, wall=("stone", 3), roof=("brick", 1), timber=False, chimney=True, windows=1, forge=True),
    "inn": dict(w=7, h=4, wall=("sand", 3), roof=("brick", 2), timber=True, chimney=True, windows=4, sign=True),
    "lodge": dict(w=9, h=5, wall=("sand", 2), roof=("moss", 1), timber=True, chimney=True, windows=4),
    "tempering_hall": dict(w=7, h=4, wall=("stone", 4), roof=("water", 1), timber=False, chimney=False, windows=3),
    "lapidary": dict(w=4, h=3, wall=("cream", 0), roof=("plum", 2), timber=True, chimney=False, windows=1, crystal=True),
}


def building(w, h, wall, roof, timber, chimney, windows, forge=False, sign=False, crystal=False, wall_px=34):
    half = w / 2 - 0.25
    hw = units_for_px(wall_px)                     # front wall height on screen
    depth = (h * 32 - 4 - wall_px) / 32            # the back eave lands on the top of the footprint
    rise_px = depth / 2 * 32 * 0.62                # < half the depth, so the back slope shows too
    ridge = hw + units_for_px(rise_px)
    m_wall = mat(*wall)
    m_beam = mat("wood", 1)
    m_found = mat("stone", 2)
    box(-half, 0, 0, half, depth, hw, m_wall, "walls")
    if wall[0] == "stone":  # masonry: a scatter of slightly proud blocks in two shades
        import random
        rnd = random.Random(w * 31 + h)
        bh = units_for_px(6)
        for row in range(int(hw / bh)):
            x = -half + rnd.uniform(0, 0.3)
            while x < half - 0.2:
                bw = rnd.uniform(0.28, 0.5)
                if rnd.random() < 0.55:
                    box(x, -0.02, row * bh + 0.01, min(half, x + bw - 0.04), 0.0, (row + 1) * bh - 0.02,
                        mat(wall[0], wall[1] + rnd.choice([-1, 0, 1]), flat=True), "block")
                x += bw
    box(-half - 0.04, -0.04, 0, half + 0.04, depth + 0.04, units_for_px(5), m_found, "foundation")
    for x in (-half, half):
        gable_end(x, 0, depth, hw, ridge, m_wall)
    shingles(-half, half, 0, depth, hw, ridge, mat(roof[0], roof[1] + 1), mat(roof[0], roof[1] - 1, flat=True),
             rows=max(3, round(depth * 2.5)), overhang=0.16, seed=w * 7 + h)
    cbox(0, depth / 2, ridge - 0.04, 2 * half + 0.34, 0.12, 0.1, mat(roof[0], roof[1]), "ridge")
    if timber:
        for x in [-half + 0.06] + [(-half + i * (2 * half) / max(2, round(w / 1.6))) for i in range(1, max(2, round(w / 1.6)))] + [half - 0.06]:
            box(x - 0.06, -0.03, 0, x + 0.06, 0.0, hw, m_beam, "post")
        box(-half, -0.035, hw - 0.1, half, 0.0, hw, m_beam, "lintel")
        box(-half, -0.035, units_for_px(6), half, 0.0, units_for_px(9), m_beam, "sill")
    # door
    dh = units_for_px(26)
    box(-0.32, -0.05, 0, 0.32, 0.0, dh + 0.08, m_beam, "doorframe")
    box(-0.25, -0.07, 0, 0.25, -0.02, dh, mat("wood", 2), "door")
    cbox(0.15, -0.08, dh * 0.45, 0.06, 0.02, 0.07, mat("fire", 3, emissive=True), "knob")
    # windows, evenly spaced, skipping the door
    if windows:
        slots = [x for x in [(-half + (i + 0.5) * (2 * half) / (windows + 1)) for i in range(windows + 1)] if abs(x) > 0.6][:windows]
        for x in slots:
            wy = units_for_px(14)
            box(x - 0.27, -0.05, wy - 0.06, x + 0.27, 0.0, wy + units_for_px(14) + 0.06, m_beam, "winframe")
            box(x - 0.2, -0.07, wy, x + 0.2, -0.02, wy + units_for_px(14), mat("fire", 3, emissive=True), "window")
            box(x - 0.015, -0.08, wy, x + 0.015, -0.03, wy + units_for_px(14), m_beam, "mullion")
    if chimney:
        cx = half - 0.7
        top = ridge + units_for_px(14)
        cbox(cx, depth * 0.62, hw, 0.42, 0.34, top - hw, mat("stone", 2), "chimney")
        cbox(cx, depth * 0.62, top, 0.5, 0.42, 0.08, mat("stone", 3), "chimney_cap")
    if forge:  # open forge mouth glowing at the left of the front
        fx = -half + 0.75
        box(fx - 0.45, -0.06, 0, fx + 0.45, 0.0, units_for_px(22), mat("stone", 1), "forge_arch")
        box(fx - 0.33, -0.08, 0.02, fx + 0.33, -0.02, units_for_px(17), mat("fire", 2, emissive=True), "forge_glow")
        box(fx - 0.2, -0.09, 0.02, fx + 0.2, -0.03, units_for_px(9), mat("fire", 4, emissive=True), "forge_core")
        # anvil out front
        ax = half - 0.9
        cbox(ax, -0.35, 0, 0.18, 0.14, 0.25, mat("stone", 1), "anvil_foot")
        cbox(ax, -0.35, 0.25, 0.5, 0.18, 0.12, mat("stone", 2), "anvil_top")
    if sign:
        cbox(half - 0.55, -0.25, hw * 0.75, 0.05, 0.05, 0.4, m_beam, "signarm")
        cbox(half - 0.55, -0.27, hw * 0.35, 0.5, 0.04, 0.32, mat("wood", 4), "signboard")
    if crystal:  # a cluster of display crystals by the door
        for dx, hgt, r in ((-0.1, 20, 0.1), (0.06, 14, 0.08), (-0.22, 11, 0.07)):
            cyl(-half + 0.6 + dx, -0.25, 0, units_for_px(hgt), r, mat("teal", 3), verts=6, r_top=0.0, smooth=False, name="crystal")


@model(*[f"buildings/{k}" for k in BUILDINGS])
def build_building(key, f, nf):
    building(**BUILDINGS[key.split("/")[1]])


# ------------------------------------------------------------------ trees (64x80, anchor 32,70)
TREES = [dict(seed=1, lobes=6, r=0.62), dict(seed=2, lobes=5, r=0.68), dict(seed=3, lobes=7, r=0.55)]


@model("props/tree_0", "props/tree_1", "props/tree_2", "gather/tree")
def tree(key, f, nf):
    import random
    t = TREES[int(key[-1])] if key[-1].isdigit() else TREES[0]
    rnd = random.Random(t["seed"])
    bark, leaf = mat("wood", 2), [mat("moss", 2), mat("moss", 3)]
    cyl(0, 0, 0, units_for_px(28), 0.13, bark, verts=8, r_top=0.10, name="trunk")
    cyl(0.1, 0, units_for_px(14), units_for_px(30), 0.05, bark, verts=6, name="branch")
    cz = units_for_px(46)
    ball(0, 0, cz, 0.62, leaf[0], subdiv=2, seed=t["seed"], jitter=0.08, name="core")
    for i in range(t["lobes"]):
        a = 2 * math.pi * i / t["lobes"] + rnd.uniform(-0.3, 0.3)
        r = t["r"] * rnd.uniform(0.75, 1.0) * 0.6
        ball(math.cos(a) * 0.45, math.sin(a) * 0.25, cz + math.sin(a) * 0.25 + rnd.uniform(-0.1, 0.25), r,
             leaf[i % 2], subdiv=2, seed=t["seed"] * 10 + i, jitter=0.1, name=f"lobe{i}")
    ball(-0.12, -0.05, cz + 0.45, 0.42, leaf[1], subdiv=2, seed=t["seed"] + 99, jitter=0.08, name="crown")


# ------------------------------------------------------------------ well (44x62, anchor 22,44 = centre of the base)
@model("props/well")
def well(key, f, nf):
    stone, wood = mat("stone", 3), mat("wood", 3)
    rim = units_for_px(12)
    cyl(0, 0, 0, rim, 0.55, stone, verts=16, name="ring")
    cyl(0, 0, rim, rim + 0.05, 0.6, mat("stone", 4), verts=16, name="lip")
    cyl(0, 0, rim * 0.6, rim + 0.06, 0.43, mat("water", 1), verts=16, name="water")
    top = units_for_px(28)
    for x in (-0.5, 0.5):
        cbox(x, 0, rim, 0.09, 0.09, top - rim, wood, "post")
    cbox(0, 0, top - 0.22, 1.05, 0.05, 0.05, mat("wood", 2), "axle")
    from bl import gable
    gable(-0.62, 0.62, -0.18, 0.18, top, top + units_for_px(6), mat("brick", 2), overhang=0.05, name="roof")
    cbox(0.05, 0, top - 0.55, 0.16, 0.12, 0.16, mat("wood", 2), "bucket")
    cbox(0.05, 0, top - 0.4, 0.012, 0.012, 0.18, mat("stone", 1, flat=True), "rope")


# ------------------------------------------------------------------ furnace (48x68, 4 frames, anchor 24,62)
@model("stations/furnace")
def furnace(key, f, nf):
    body, dark = mat("stone", 3), mat("stone", 1)
    h = units_for_px(34)
    cbox(0, 0.22, 0, 1.2, 0.44, h, body, "body")
    cbox(0, 0.22, h, 0.9, 0.34, units_for_px(5), mat("stone", 2), "shoulder")
    cyl(0, 0.2, h, units_for_px(46), 0.2, mat("stone", 2), verts=10, r_top=0.16, name="flue")
    cbox(0, -0.01, 0, 0.62, 0.04, units_for_px(22), dark, "mouth_arch")
    glow = [3, 4, 3, 2][f]
    cbox(0, -0.03, 0.02, 0.48, 0.04, units_for_px(16), mat("fire", glow - 1, emissive=True), "fire")
    cbox(0, -0.05, 0.02, 0.3, 0.04, units_for_px(7 + (f % 2) * 2), mat("fire", glow + 1, emissive=True), "core")
    for x in (-0.45, 0.45):
        cbox(x, -0.02, h * 0.55, 0.12, 0.05, 0.12, mat("brick", 2), "brick")


# ------------------------------------------------------------------ anvil (32x20, anchor 16,12)
@model("stations/anvil")
def anvil(key, f, nf):
    iron, iron_l = mat("stone", 1), mat("stone", 3)
    cbox(0, 0, 0, 0.36, 0.16, 0.12, mat("wood", 2), "stump")
    cbox(0, 0, 0.12, 0.16, 0.1, 0.12, iron, "waist")
    cbox(-0.03, 0, 0.24, 0.46, 0.14, 0.1, iron_l, "face")
    horn = cyl(0.2, 0, 0, 0.16, 0.05, iron_l, verts=8, r_top=0.0, name="horn")
    rotate(horn, ry=90, pivot=(0.2, 0, 0))
    horn.location = (0.0, 0.0, 0.29)


# ------------------------------------------------------------------ wolf (96x96, 4 frames, tinted grey, anchor 48,60)
@model("enemies/wolf")
def wolf(key, f, nf):
    fur, fur_d, fur_l = mat("grey", 6), mat("grey", 4), mat("grey", 7)
    k = 0.5  # radius-16 creature: about a tile long
    stride = math.sin(f / nf * 2 * math.pi) * 22
    lift = abs(math.sin(f / nf * 2 * math.pi)) * 0.02
    bz = 0.34 + lift
    ball(0, 0, bz, 0.38, fur, rz=0.19, ry=0.17, subdiv=2, name="body")
    ball(0.12, 0, bz + 0.04, 0.2, fur_l, rz=0.15, ry=0.16, subdiv=2, name="chest")
    hx, hz = 0.38, bz + 0.13
    ball(hx, 0, hz, 0.14, fur, rz=0.12, subdiv=2, name="head")
    ball(hx + 0.15, 0, hz - 0.04, 0.09, fur_l, rz=0.05, ry=0.05, subdiv=1, name="snout")
    ball(hx + 0.23, 0, hz - 0.03, 0.025, mat("grey", 0), subdiv=1, name="nose")
    for dy in (-0.05, 0.05):
        cyl(hx - 0.03, dy, hz + 0.08, hz + 0.2, 0.05, fur_d, verts=6, r_top=0.0, name="ear")
    ball(hx + 0.07, -0.08, hz + 0.03, 0.02, mat("grey", 0), subdiv=1, name="eye")
    for i, (lx, dy, ph) in enumerate([(0.2, -0.08, 0), (0.2, 0.08, 1), (-0.2, -0.08, 1), (-0.2, 0.08, 0)]):
        a = stride if ph == 0 else -stride
        leg = cyl(lx, dy, 0, bz - 0.05, 0.065, fur_d if dy > 0 else fur, verts=6, name=f"leg{i}", r_top=0.08)
        rotate(leg, ry=a, pivot=(lx, dy, bz - 0.05))
    tail = ball(-0.42, 0, bz + 0.08, 0.17, fur_l, rz=0.06, ry=0.06, subdiv=1, name="tail")
    rotate(tail, ry=-25 + stride * 0.3, pivot=(-0.3, 0, bz + 0.05))


# ------------------------------------------------------------------ pines (56x88, anchor 28,80)
def star_cone(z0, z1, r, m, points=9, inner=0.72, seed=0, name="star"):
    """A cone with a spiky star-shaped base: a stylised conifer tier."""
    import random
    rnd = random.Random(seed)
    v, f = [], []
    n = points * 2
    for i in range(n):
        a = 2 * math.pi * i / n + seed
        rr = r * (1.0 if i % 2 == 0 else inner) * rnd.uniform(0.92, 1.05)
        v.append((rr * math.cos(a), rr * bl.SIN * math.sin(a), z0 - (0.06 if i % 2 == 0 else 0.0)))
    v.append((0, 0, z1))
    for i in range(n):
        f.append((i, (i + 1) % n, n))
    f.append(tuple(reversed(range(n))))
    return bl._obj(name, v, f, m)


@model("props/pine_0", "props/pine_1", "props/pine_2", "gather/pine")
def pine(key, f, nf):
    v = int(key[-1]) if key[-1].isdigit() else 0
    bark = mat("wood", 1)
    needles = [mat("moss", 1), mat("moss", 2)]
    cyl(0, 0, 0, units_for_px(26), 0.09, bark, verts=8, r_top=0.07, name="trunk")
    tiers = [(20, 0.82, 24), (34, 0.64, 22), (47, 0.47, 19), (58, 0.3, 18)]
    scale = [1.0, 0.92, 1.06][v]
    for i, (z_px, r, h_px) in enumerate(tiers):
        z = units_for_px(z_px * scale)
        star_cone(z, z + units_for_px(h_px * scale), r * scale, needles[i % 2], seed=v * 10 + i, name=f"tier{i}")


# ------------------------------------------------------------------ stumps (gather/*_depleted)
@model("gather/tree_depleted", "gather/pine_depleted")
def stump(key, f, nf):
    cyl(0, 0, 0, units_for_px(9), 0.17, mat("wood", 2), verts=10, name="stump")
    cyl(0, 0, units_for_px(9), units_for_px(9) + 0.01, 0.15, mat("wood", 4), verts=10, name="cut")
    cyl(0, 0, units_for_px(9) + 0.005, units_for_px(9) + 0.02, 0.06, mat("wood", 3, flat=True), verts=8, name="rings")
    for a in (200, 330):
        root = cbox(0.16, 0, 0, 0.14, 0.06, 0.05, mat("wood", 2), "root")
        rotate(root, rz=a, pivot=(0, 0, 0))
