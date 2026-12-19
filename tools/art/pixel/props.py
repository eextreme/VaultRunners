"""Small scenery drawn as code: lit blobs for organic shapes, grids and lines for built things."""
import math

import artlib as A
import pix
from artlib import P
from pix import sprite


def finish(img, selout=True):
    """Clean stray pixels and add the 1 px outline the style guide asks for."""
    return A.outline(pix.clean_orphans(img), selout=selout)


# ------------------------------------------------------------------ bushes (32x24, anchor 16,18)
@sprite("props/bush_0", "props/bush_1", "props/bush_2")
def bush(key):
    v = int(key[-1])
    r = pix.rng(100 + v)
    img = pix.canvas(32, 24)
    lobes = [(16, 12, 9, 7)] + [(r.uniform(8, 24), r.uniform(9, 14), r.uniform(5, 7), r.uniform(4, 6)) for _ in range(4)]
    for cx, cy, rx, ry in sorted(lobes, key=lambda l: l[1]):
        pix.blob(img, cx, cy, rx, ry, "moss", 1, 5, bias=-0.05)
    if v == 1:  # berries
        for _ in range(5):
            x, y = r.randint(8, 23), r.randint(7, 15)
            if img.getpixel((x, y))[3]:
                pix.dot(img, x, y, P("brick", 3))
                pix.dot(img, x, y - 1, P("brick", 4))
    if v == 2:  # blossoms
        for _ in range(6):
            x, y = r.randint(7, 24), r.randint(6, 15)
            if img.getpixel((x, y))[3]:
                pix.dot(img, x, y, P("cream", 2))
    return finish(img)


# ------------------------------------------------------------------ rocks (36x28, anchor 18,19)
@sprite("props/rock_0", "props/rock_1", "props/rock_2")
def rock(key):
    v = int(key[-1])
    r = pix.rng(200 + v)
    img = pix.canvas(36, 28)
    shapes = {0: [(18, 13, 11, 7)], 1: [(15, 13, 9, 7), (24, 15, 6, 4)], 2: [(18, 14, 8, 5), (11, 16, 4, 3), (26, 16, 4, 3)]}[v]
    for cx, cy, rx, ry in shapes:
        pix.blob(img, cx, cy, rx, ry, "stone", 0, 4, squash=1.4, dither=0.2, bias=-0.08)
    px = img.load()
    for y in range(28):  # flatten the base: the lowest rows of each rock sit in shadow
        for x in range(36):
            if px[x, y][3] and (y + 1 >= 28 or not px[x, y + 1][3] or (y + 2 < 28 and not px[x, y + 2][3])):
                px[x, y] = P("stone", 1)
    # flat facets: a couple of light chips and a crack
    for _ in range(3):
        x, y = r.randint(10, 24), r.randint(9, 14)
        if img.getpixel((x, y))[3]:
            pix.dot(img, x, y, P("stone", 4))
    if v == 0:
        pix.line(img, 15, 11, 18, 16, P("stone", 1))
        pix.dot(img, 13, 18, P("moss", 2)); pix.dot(img, 14, 18, P("moss", 3)); pix.dot(img, 22, 19, P("moss", 2))
    return finish(img)


# ------------------------------------------------------------------ flowers (24x20, anchor 12,12)
FLOWER_COLOURS = [("brick", 3, 4), ("fire", 3, 4), ("plum", 4, 5)]


@sprite("props/flower_0", "props/flower_1", "props/flower_2")
def flower(key):
    v = int(key[-1])
    r = pix.rng(300 + v)
    img = pix.canvas(24, 20)
    ramp, lo, hi = FLOWER_COLOURS[v]
    heads = [(12, 6), (7, 9), (17, 8), (10, 11), (15, 11)][: 3 + v]
    for (x, y) in heads:  # stems first
        pix.line(img, x, y + 1, 12 + (x - 12) // 3, 13, P("moss", 2))
    for (x, y) in [(9, 13), (14, 13), (12, 12)]:
        pix.dot(img, x, y, P("moss", 3)); pix.dot(img, x + 1, y, P("moss", 4))
    for (x, y) in heads:
        for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
            pix.dot(img, x + dx, y + dy, P(ramp, lo))
        pix.dot(img, x - 1, y - 1, P(ramp, hi)) if r.random() < 0.5 else None
        pix.dot(img, x, y, P("fire", 4) if ramp != "fire" else P("cream", 2))
    return finish(img)


# ------------------------------------------------------------------ barrel (20x32, anchor 10,28)
@sprite("props/barrel")
def barrel(key):
    img = pix.canvas(20, 32)
    x0, x1, y0, y1 = 4, 15, 11, 27
    for y in range(y0, y1 + 1):
        bulge = 1 if y0 + 4 <= y <= y1 - 4 else 0
        for x in range(x0 - bulge, x1 + bulge + 1):
            t = (x - (x0 - bulge)) / max(1, (x1 - x0 + 2 * bulge))
            light = 1.0 - abs(t - 0.32) * 1.9
            i = 1 + int(max(0, min(1, light)) * 3.99)
            if x in (x0 + 3, x0 + 7) and i > 1:
                i -= 1  # stave joints
            pix.dot(img, x, y, P("wood", i))
    for hy in (y0 + 2, y1 - 2):  # iron hoops
        for x in range(x0 - 1, x1 + 2):
            if img.getpixel((x, hy))[3]:
                pix.dot(img, x, hy, P("stone", 2 if x > x0 + 5 else 3))
    for x in range(x0, x1 + 1):  # top lid
        pix.dot(img, x, y0 - 1, P("wood", 4))
        pix.dot(img, x, y0 - 2, P("wood", 3) if x in (x0, x1) else P("wood", 5))
    for x in range(x0 + 1, x1):
        pix.dot(img, x, y0 - 3, P("wood", 4))
    pix.line(img, x0 + 3, y0 - 2, x1 - 3, y0 - 2, P("wood", 3))
    return finish(img, selout=False)


# ------------------------------------------------------------------ street lamp (16x52, 2 frames, anchor 8,48)
LAMP = """
.....KKKKK.....
....KssssK.....
...KsfffsK.....
...KfFFFfK.....
...KfFWFfK.....
...KfFFFfK.....
...KsfffsK.....
....KssssK.....
.....KssK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
.....KsiK......
....KssiiK.....
...KsssiiiK....
...KKKKKKKK....
"""


@sprite("props/lamp")
def lamp(key):
    frames = []
    for f in range(2):
        lg = {"s": P("stone", 1), "i": P("stone", 2), "W": P("fire", 4),
              "F": P("fire", 3 if f == 0 else 4), "f": P("fire", 2 if f == 0 else 3)}
        img = pix.canvas(16, 52)
        pix.put(img, pix.grid(LAMP, lg), 0, 52 - 4 - 34 + 1)
        frames.append(img)
    return frames


# ------------------------------------------------------------------ signpost (32x36, anchor 16,32)
SIGN = """
...KKKKKKKKKKKKKKKKKKKK...
..KeeeeeeeeeeeeeeeeeeeeK..
..KedddddddddddddddddddK..
..KedKKKdKKdKKKKddKKdddK..
..KeddddddddddddddddddcK..
..KedKKdKKKKdKKKdKKddddK..
..KeddddddddddddddddddcK..
..KcccccccccccccccccccbK..
...KKKKKKKKKKKKKKKKKKKK...
...........KdcK...........
...........KdcK...........
...........KdcK...........
...........KdcK...........
...........KdcK...........
...........KdcK...........
...........KdcK...........
...........KdbK...........
..........KdcbbK..........
..........KKKKKK..........
"""


@sprite("props/sign")
def sign(key):
    img = pix.canvas(32, 36)
    lg = {"e": P("wood", 5), "d": P("wood", 4), "c": P("wood", 3), "b": P("wood", 2)}
    pix.put(img, pix.grid(SIGN, lg), 3, 33 - 19 + 1)
    return img


# ------------------------------------------------------------------ fence (36x20, anchor 18,16)
FENCE = """
.KK.........KK.........KK..
KeeK.......KeeK.......KeeK.
KedKKKKKKKKKedKKKKKKKKKedK.
KedeeeeeeeeeedeeeeeeeeedcK.
KedccccccccccdcccccccccdcK.
KedKKKKKKKKKedKKKKKKKKKedK.
KedKKKKKKKKKedKKKKKKKKKedK.
KedeeeeeeeeeedeeeeeeeeedcK.
KedccccccccccdcccccccccdcK.
KedKKKKKKKKKedKKKKKKKKKedK.
KdcK.......KdcK.......KdcK.
KKKK.......KKKK.......KKKK.
"""


@sprite("props/fence")
def fence(key):
    img = pix.canvas(36, 20)
    lg = {"e": P("wood", 4), "d": P("wood", 3), "c": P("wood", 2)}
    pix.put(img, pix.grid(FENCE, lg), 5, 17 - 12 + 1)
    return img
