"""Shared helpers for every art generator in tools/art.

Paths, the master palette (palette.txt), the sprite manifest (sprites.json), colour snapping,
outlines, strip packing and saving. Generators write to tools/art/out/<method>/<key>.png and, with
install=True, also copy into VaultHunter/assets/sprites/<key>.png. The first time a placeholder is
replaced, the original is kept in tools/art/out/_backup/ (git history also has it).
"""
from __future__ import annotations

import json
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent
REPO = ART.parent.parent
GAME = REPO / "VaultHunter"
SPRITES = GAME / "assets" / "sprites"
OUT = ART / "out"
BACKUP = OUT / "_backup"

TILE_GROUPS = ("tiles/overworld/", "tiles/mine/", "tiles/vault/")


# ------------------------------------------------------------------ palette
def _hex(h: str) -> tuple[int, int, int]:
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def load_palette(path: Path = ART / "palette.txt") -> dict[str, list[tuple[int, int, int]]]:
    ramps: dict[str, list[tuple[int, int, int]]] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            name, *cols = line.split()
            ramps[name] = [_hex(c) for c in cols]
    return ramps


RAMPS = load_palette()
COLOUR_RAMPS = [n for n in RAMPS if n != "grey"]
INK = RAMPS["ink"][0]


def P(ramp: str, i: int, a: int = 255) -> tuple[int, int, int, int]:
    """Palette colour: ramp name and index (negative counts from the light end); clamps."""
    r = RAMPS[ramp]
    if i < 0:
        i += len(r)
    return (*r[max(0, min(len(r) - 1, i))], a)


def ramp_of(rgb) -> tuple[str, int] | None:
    rgb = tuple(rgb[:3])
    for n, cols in RAMPS.items():
        if rgb in cols:
            return n, cols.index(rgb)
    return None


def shade(rgb, steps: int) -> tuple[int, int, int, int]:
    """Move a palette colour along its own ramp (negative = darker)."""
    found = ramp_of(rgb)
    if not found:
        return (*rgb[:3], 255)
    n, i = found
    return P(n, i + steps)


# ------------------------------------------------------------------ colour maths
def _lin(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def oklab(rgb: np.ndarray) -> np.ndarray:
    """(..., 3) sRGB 0-255 -> OKLab, for perceptual nearest-colour matching."""
    r, g, b = (_lin(rgb[..., i].astype(np.float64)) for i in range(3))
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = np.cbrt(l), np.cbrt(m), np.cbrt(s)
    return np.stack([
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s], axis=-1)


def snap(img: Image.Image, ramps: list[str] | None = None, alpha_cut: int = 128) -> Image.Image:
    """Snap every visible pixel to the nearest palette colour (from the given ramps) and make alpha binary."""
    ramps = ramps or COLOUR_RAMPS
    pal = np.array([c for n in ramps for c in RAMPS[n]], dtype=np.uint8)
    a = np.asarray(img.convert("RGBA")).copy()
    vis = a[..., 3] >= alpha_cut
    if vis.any():
        lab = oklab(a[vis][:, :3])
        plab = oklab(pal)
        idx = np.argmin(((lab[:, None, :] - plab[None, :, :]) ** 2).sum(-1), axis=1)
        a[vis, :3] = pal[idx]
    a[..., 3] = np.where(vis, 255, 0)
    a[~vis, :3] = 0
    return Image.fromarray(a, "RGBA")


def to_grey(img: Image.Image) -> Image.Image:
    """Greyscale version for tinted sprites, snapped to the grey ramp."""
    a = np.asarray(img.convert("RGBA")).astype(np.float64)
    lum = a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114
    a[..., 0] = a[..., 1] = a[..., 2] = lum
    return snap(Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA"), ["grey"])


def outline(img: Image.Image, colour=None, diagonal: bool = False, selout: bool = False) -> Image.Image:
    """Add a 1 px outline around the silhouette (outside it).
    selout: use the darkest shade of the neighbouring pixel's ramp instead of one ink colour."""
    a = np.asarray(img.convert("RGBA")).copy()
    vis = a[..., 3] > 0
    h, w = vis.shape
    edge = np.zeros_like(vis)
    src = np.zeros((h, w, 3), dtype=np.uint8)
    offs = [(0, 1), (0, -1), (1, 0), (-1, 0)] + ([(1, 1), (1, -1), (-1, 1), (-1, -1)] if diagonal else [])
    for dy, dx in offs:
        sh = np.zeros_like(vis)
        ys, yd = (slice(0, h - dy), slice(dy, h)) if dy >= 0 else (slice(-dy, h), slice(0, h + dy))
        xs, xd = (slice(0, w - dx), slice(dx, w)) if dx >= 0 else (slice(-dx, w), slice(0, w + dx))
        sh[yd, xd] = vis[ys, xs]
        new = sh & ~vis & ~edge
        if selout:
            tmp = np.zeros_like(src)
            tmp[yd, xd] = a[ys, xs, :3]
            src[new] = tmp[new]
        edge |= sh & ~vis
    if selout:
        for y, x in zip(*np.nonzero(edge)):
            found = ramp_of(src[y, x])
            a[y, x] = P(found[0], 0) if found else (*INK, 255)
            if found and found[0] == "grey":
                a[y, x] = P("grey", 1)
    else:
        c = colour or (*INK, 255)
        a[edge] = c
    return Image.fromarray(a, "RGBA")


def inner_outline(img: Image.Image, colour=None) -> Image.Image:
    """Darken the silhouette's own edge pixels (keeps the sprite's size exactly)."""
    a = np.asarray(img.convert("RGBA")).copy()
    vis = a[..., 3] > 0
    pad = np.pad(vis, 1)
    inner = vis & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    a[inner] = colour or (*INK, 255)
    return Image.fromarray(a, "RGBA")


# ------------------------------------------------------------------ manifest
def manifest() -> dict:
    """sprites.json plus the generated unit manifest, merged the same way sprites.gd does it (read-only)."""
    m = json.loads((SPRITES / "sprites.json").read_text(encoding="utf-8"))
    units = SPRITES / "enemies" / "units" / "units.json"
    if units.exists():
        m.update(json.loads(units.read_text(encoding="utf-8")))
    return m


def spec(key: str) -> dict:
    """fw, fh, frames, ox, oy, fps, tint for a sprite key. Tiles and item icons have fixed layouts."""
    if key.startswith(TILE_GROUPS):
        return {"fw": 32, "fh": 32, "frames": 4, "ox": 16, "oy": 16, "fps": 8, "tint": not key.startswith("tiles/overworld/")}
    m = manifest().get(key)
    if m is None:
        if key.startswith("items/id/"):
            return {"fw": 32, "fh": 32, "frames": 1, "ox": 16, "oy": 16, "fps": 8, "tint": False}
        if key.startswith("enemies/creatures/"):
            return {"fw": 96, "fh": 96, "frames": 4, "ox": 48, "oy": 60, "fps": 6, "tint": False}
        raise KeyError(f"{key} is not in sprites.json")
    return {k: (int(v) if isinstance(v, float) else v) for k, v in m.items()}


def strip(frames: list[Image.Image]) -> Image.Image:
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def frames_of(img: Image.Image, fw: int) -> list[Image.Image]:
    return [img.crop((i * fw, 0, (i + 1) * fw, img.height)) for i in range(img.width // fw)]


def save(key: str, img: Image.Image, method: str, install: bool = False) -> Path:
    """Validate against the manifest and write to out/<method>/<key>.png (and into the game if install)."""
    sp = spec(key)
    want = (sp["fw"] * sp["frames"], sp["fh"])
    if img.size != want:
        raise ValueError(f"{key}: image is {img.size}, manifest wants {want}")
    if sp["tint"]:
        a = np.asarray(img.convert("RGBA"))
        vis = a[..., 3] > 0
        if vis.any() and (np.abs(a[vis, 0].astype(int) - a[vis, 1]) > 2).any():
            print(f"  ! {key} is tinted in game but has colour; it will be multiplied by the tint")
    out = OUT / method / f"{key}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    if install:
        dst = SPRITES / f"{key}.png"
        bak = BACKUP / f"{key}.png"
        if dst.exists() and not bak.exists():
            bak.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(dst, bak)
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(out, dst)
    print(f"  {'installed' if install else 'staged   '} {key}  ({method})")
    return out
