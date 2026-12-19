"""Overworld terrain: 128x32 strips of four seamless 32x32 variants.

All four variants of a terrain share the same edge statistics, and no feature crosses a tile edge,
so any variant can sit next to any other without a seam.
"""
import math

import numpy as np
from PIL import Image

import pix
from artlib import P
from pix import sprite

T = 32
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.5


def tnoise(seed: int, cells: int) -> np.ndarray:
    """Tileable value noise, 32x32, values 0..1, with `cells` lattice cells per side (wraps)."""
    g = np.random.default_rng(seed).random((cells, cells))
    s = T / cells
    out = np.zeros((T, T))
    for y in range(T):
        for x in range(T):
            fx, fy = x / s, y / s
            x0, y0 = int(fx) % cells, int(fy) % cells
            x1, y1 = (x0 + 1) % cells, (y0 + 1) % cells
            tx, ty = fx - int(fx), fy - int(fy)
            tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
            a = g[y0, x0] * (1 - tx) + g[y0, x1] * tx
            b = g[y1, x0] * (1 - tx) + g[y1, x1] * tx
            out[y, x] = a * (1 - ty) + b * ty
    return out


def ground(seed: int, ramp: str, base: int, specks: list[tuple[int, float]], clump: float = 0.55) -> Image.Image:
    """A flat base colour with sparse, clumped specks of neighbouring shades. Specks are random per
    variant and never form shapes that cross an edge, so variants tile with each other seamlessly."""
    r = pix.rng(seed)
    img = pix.canvas(T, T)
    px = img.load()
    for y in range(T):
        for x in range(T):
            px[x, y] = P(ramp, base)
    for level, density in specks:
        n = int(T * T * density)
        for _ in range(n):
            x, y = r.randrange(T), r.randrange(T)
            px[x, y] = P(ramp, level)
            if r.random() < clump:  # grow into a 2-3 px clump, staying inside the tile
                dx, dy = r.choice([(1, 0), (0, 1), (-1, 0)])
                if 0 <= x + dx < T and 0 <= y + dy < T:
                    px[x + dx, y + dy] = P(ramp, level)
    return img


def scatter(seed: int, count: int, margin: int = 2, spacing: int = 5) -> list[tuple[int, int]]:
    """Points kept away from tile edges and from each other."""
    r = pix.rng(seed)
    pts: list[tuple[int, int]] = []
    tries = 0
    while len(pts) < count and tries < 500:
        tries += 1
        p = (r.randint(margin, T - 1 - margin), r.randint(margin, T - 1 - margin))
        if all(abs(p[0] - q[0]) + abs(p[1] - q[1]) >= spacing for q in pts):
            pts.append(p)
    return pts


def stamp(img: Image.Image, x: int, y: int, art: str, legend: dict) -> None:
    pix.put(img, pix.grid(art, legend), x, y)


TUFTS = ["""
.L.L
.lDl
""", """
L..
lL.
Dl.
""", """
.L.
LlL
.D.
""", """
L.L.L
lDlDl
"""]


def grassy(key: str, seed: int, ramp_levels: list[int], tuft: tuple[int, int, int], flowers: bool, tufts: int) -> list[Image.Image]:
    frames = []
    for v in range(4):
        img = ground(seed * 10 + v, "moss", ramp_levels[0], [(ramp_levels[1], 0.035), (ramp_levels[2], 0.025)])
        lg = {"L": P("moss", tuft[0]), "l": P("moss", tuft[1]), "D": P("moss", tuft[2])}
        r = pix.rng(seed * 10 + v)
        for (x, y) in scatter(seed * 10 + v, tufts, margin=3, spacing=6):
            art = r.choice(TUFTS)
            stamp(img, min(x, T - 6), min(y, T - 4), art, lg)
        if flowers and v in (1, 3):
            for (x, y) in scatter(seed * 99 + v, 2 if v == 1 else 3, margin=4, spacing=8):
                c = r.choice([P("cream", 2), P("fire", 3), P("plum", 4), P("water", 4)])
                pix.dot(img, x, y, c)
                pix.dot(img, x, y + 1, P("moss", tuft[2]))
        frames.append(img)
    return frames


@sprite("tiles/overworld/grass")
def grass(key):
    return grassy(key, 11, [3, 2, 4], (4, 3, 2), True, 12)


@sprite("tiles/overworld/grass2")
def grass2(key):
    return grassy(key, 23, [3, 4, 2], (5, 4, 2), True, 10)


@sprite("tiles/overworld/forest")
def forest(key):
    frames = grassy(key, 37, [2, 1, 3], (3, 1, 1), False, 10)
    for v, img in enumerate(frames):  # fallen needles and leaves
        r = pix.rng(370 + v)
        for (x, y) in scatter(370 + v, 4, margin=3, spacing=6):
            pix.dot(img, x, y, P("wood", r.choice([2, 3])))
            pix.dot(img, x + 1, y, P("wood", 1))
    return frames


def earthy(seed: int, ramp: str, levels: list[int], pebble_levels: tuple[int, int], pebbles: int) -> list[Image.Image]:
    frames = []
    for v in range(4):
        img = ground(seed * 7 + v, ramp, levels[0], [(levels[1], 0.05), (levels[2], 0.03)])
        r = pix.rng(seed * 7 + v)
        for (x, y) in scatter(seed * 7 + v, pebbles, margin=2, spacing=5):
            hi, lo = pebble_levels
            if r.random() < 0.5:
                pix.dot(img, x, y, P(ramp, hi))
                pix.dot(img, x, y + 1, P(ramp, lo))
            else:
                pix.dot(img, x, y, P(ramp, hi))
                pix.dot(img, x + 1, y, P(ramp, hi))
                pix.dot(img, x, y + 1, P(ramp, lo))
                pix.dot(img, x + 1, y + 1, P(ramp, lo))
        frames.append(img)
    return frames


@sprite("tiles/overworld/dirt")
def dirt(key):
    return earthy(41, "wood", [3, 2, 4], (4, 1), 6)


@sprite("tiles/overworld/path")
def path(key):
    return earthy(53, "sand", [2, 1, 3], (3, 0), 6)


@sprite("tiles/overworld/sand")
def sand(key):
    return earthy(59, "sand", [3, 2, 4], (4, 1), 4)


def cobble_layout() -> np.ndarray:
    """Stone ids per pixel; -1 = mortar. The layout wraps around the tile edges (a stone leaving the
    right edge continues on the left), and all variants share it, so they tile with each other."""
    ids = -np.ones((T, T), dtype=int)
    rows = [(0, 11, [4, 17]), (11, 11, [10, 24]), (22, 10, [1, 15, 27])]  # (top, height, joint x positions)
    sid = 0
    for y0, hgt, joints in rows:
        for j, a in enumerate(joints):
            b = joints[(j + 1) % len(joints)] + (T if j + 1 == len(joints) else 0)
            for x in range(a, b - 1):
                for y in range(y0, y0 + hgt - 1):
                    ids[y % T, x % T] = sid
            sid += 1
    return ids


def _same(ids, y, x, s):
    return ids[y % T, x % T] == s


@sprite("tiles/overworld/cobble")
def cobble(key):
    ids = cobble_layout()
    tone_rng = pix.rng(700)
    tone = {s: tone_rng.choice([3, 3, 3, 2]) for s in range(ids.max() + 1)}
    wraps = set(ids[:, 0]) & set(ids[:, T - 1])  # stones that continue across the left/right edge
    frames = []
    for v in range(4):
        r = pix.rng(710 + v)
        tone = {s: (t if s in wraps else r.choice([3, 3, 3, 2, 4])) for s, t in tone.items()}
        img = pix.canvas(T, T)
        px = img.load()
        for y in range(T):
            for x in range(T):
                s = ids[y, x]
                if s < 0:
                    px[x, y] = P("stone", 1)
                    continue
                up, down = not _same(ids, y - 1, x, s), not _same(ids, y + 1, x, s)
                left, right = not _same(ids, y, x - 1, s), not _same(ids, y, x + 1, s)
                c = tone[s]
                if (up or left) and (down or right) or (up and right) or (down and left):
                    c = 1  # rounded corners melt into the mortar
                elif up:
                    c = min(4, tone[s] + 1)
                elif down or right:
                    c = tone[s] - 1
                px[x, y] = P("stone", c)
        for _ in range(2 + v):  # cracks and moss, kept off the edges
            x, y = r.randint(3, T - 4), r.randint(3, T - 4)
            if ids[y, x] >= 0:
                px[x, y] = P("moss", 2) if r.random() < 0.4 else P("stone", 1)
        frames.append(img)
    return frames
