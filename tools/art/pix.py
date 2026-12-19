"""Option 1: pixel art written as code.

Two ways to draw, both snapped to palette.txt:
  * grid(text, legend): a character grid, one character per pixel. Best for small hand-placed sprites.
  * shapes lit from the top left (blob, box, line...): best for organic things (bushes, rocks, canopies).

Sprites are registered with @sprite("key") in modules under tools/art/pixel/ and built by make_pixel.py.
"""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image

import artlib as A
from artlib import P

REGISTRY: dict[str, callable] = {}


def sprite(*keys):
    """Register a builder. It receives the key and returns the full strip (or a list of frames)."""
    def deco(fn):
        for k in keys:
            REGISTRY[k] = fn
        return fn
    return deco


# ------------------------------------------------------------------ grids
def ramp_legend(ramp: str, chars: str) -> dict:
    return {ch: P(ramp, i) for i, ch in enumerate(chars)}


BASE_LEGEND = {".": None, " ": None, "K": P("ink", 0), "k": P("ink", 1)}
GREY_LEGEND = {".": None, " ": None, "K": P("grey", 0), **{str(i + 1): P("grey", i) for i in range(9)}}


def grid(text: str, legend: dict | None = None, base: dict = BASE_LEGEND) -> Image.Image:
    """Character grid -> RGBA image. Leading/trailing blank lines are dropped; rows are padded right."""
    lg = {**base, **(legend or {})}
    rows = [r for r in text.strip("\n").split("\n")]
    rows = [r.split("|")[0].rstrip() if "|" in r else r.rstrip() for r in rows]  # allow "row | comment"
    w = max(len(r) for r in rows)
    img = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
    px = img.load()
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch not in lg:
                raise KeyError(f"grid character {ch!r} has no legend entry")
            if lg[ch] is not None:
                px[x, y] = lg[ch]
    return img


def canvas(w: int, h: int) -> Image.Image:
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def put(dst: Image.Image, src: Image.Image, x: int, y: int) -> Image.Image:
    dst.alpha_composite(src, (x, y))
    return dst


def at_anchor(dst: Image.Image, src: Image.Image, ox: int, oy: int, ax: int, ay: int) -> Image.Image:
    """Place src so that its pixel (ax, ay) lands on dst's (ox, oy)."""
    return put(dst, src, ox - ax, oy - ay)


def flip(img: Image.Image) -> Image.Image:
    return img.transpose(Image.FLIP_LEFT_RIGHT)


def recolour(img: Image.Image, mapping: dict) -> Image.Image:
    """Swap exact colours: {(r,g,b,a): (r,g,b,a)}."""
    a = np.asarray(img).copy()
    out = a.copy()
    for s, d in mapping.items():
        m = np.all(a == np.array(s, dtype=np.uint8), axis=-1)
        out[m] = d
    return Image.fromarray(out, "RGBA")


# ------------------------------------------------------------------ lit shapes
LIGHT = np.array([-0.55, -0.65, 0.52])  # from the top left, towards the viewer
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def ramp_pick(ramp: str, light: float, lo: int = 0, hi: int | None = None, dither: float = 0.0, x: int = 0, y: int = 0):
    """Map a 0..1 light value onto a ramp index range, with optional ordered dithering."""
    n = len(A.RAMPS[ramp])
    hi = n - 1 if hi is None else hi
    v = lo + light * (hi - lo + 0.999)
    if dither:
        bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
        v += (bayer[y % 4][x % 4] / 16.0 - 0.5) * dither
    return P(ramp, int(max(lo, min(hi, math.floor(v)))))


def blob(img: Image.Image, cx: float, cy: float, rx: float, ry: float, ramp: str, lo: int = 0, hi: int | None = None,
         bias: float = 0.0, dither: float = 0.6, rim: bool = True, squash: float = 1.0) -> None:
    """A lit ellipsoid (sphere-shaded), e.g. a bush clump, a rock, a canopy lobe."""
    px = img.load()
    W, H = img.size
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if not (0 <= x < W and 0 <= y < H):
                continue
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d2 = dx * dx + dy * dy
            if d2 > 1.0:
                continue
            nz = math.sqrt(max(0.0, 1.0 - d2)) * squash
            n = np.array([dx, dy, nz])
            n /= np.linalg.norm(n)
            l = max(0.0, float(n @ LIGHT)) * 0.85 + 0.15 + bias
            if rim and d2 > 0.82 and dy > 0.2:
                l -= 0.25
            px[x, y] = ramp_pick(ramp, max(0.0, min(1.0, l)), lo, hi, dither, x, y)


def rect(img: Image.Image, x0: int, y0: int, x1: int, y1: int, colour) -> None:
    """Filled rectangle, inclusive coordinates."""
    px = img.load()
    for y in range(max(0, y0), min(img.height, y1 + 1)):
        for x in range(max(0, x0), min(img.width, x1 + 1)):
            px[x, y] = colour


def line(img: Image.Image, x0: int, y0: int, x1: int, y1: int, colour, width: int = 1) -> None:
    """Pixel-perfect Bresenham line."""
    px = img.load()
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        for wy in range(width):
            for wx in range(width):
                if 0 <= x0 + wx < img.width and 0 <= y0 + wy < img.height:
                    px[x0 + wx, y0 + wy] = colour
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def dot(img: Image.Image, x: int, y: int, colour) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), colour)


def clean_orphans(img: Image.Image, min_neighbours: int = 1) -> Image.Image:
    """Remove lone pixels hanging off a silhouette (pixel-art 'jaggies' cleanup)."""
    a = np.asarray(img).copy()
    vis = a[..., 3] > 0
    pad = np.pad(vis, 1)
    n = pad[:-2, 1:-1].astype(int) + pad[2:, 1:-1] + pad[1:-1, :-2] + pad[1:-1, 2:]
    a[vis & (n < min_neighbours)] = 0
    return Image.fromarray(a, "RGBA")


def rng(seed) -> random.Random:
    return random.Random(seed)
