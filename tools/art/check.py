"""Check every sprite PNG against sprites.json: present, right size, greyscale where the game tints it.

    python tools/art/check.py            # whole game
    python tools/art/check.py props/     # only keys starting with props/
"""
import sys

import numpy as np
from PIL import Image

import artlib as A


def main(prefix: str = "") -> int:
    keys = sorted(A.manifest())
    for g in A.TILE_GROUPS:
        keys += sorted(g + p.stem for p in (A.SPRITES / g).glob("*.png"))
    keys = [k for k in keys if k.startswith(prefix)]
    bad = warn = 0
    for k in keys:
        sp = A.spec(k)
        path = A.SPRITES / f"{k}.png"
        if not path.exists():
            print(f"MISSING  {k}")
            bad += 1
            continue
        img = Image.open(path)
        want = (sp["fw"] * sp["frames"], sp["fh"])
        if img.size != want:
            print(f"SIZE     {k}: {img.size}, manifest wants {want} ({sp['frames']} x {sp['fw']}x{sp['fh']})")
            bad += 1
            continue
        a = np.asarray(img.convert("RGBA")).astype(int)
        vis = a[..., 3] > 0
        if not vis.any():
            print(f"EMPTY    {k}")
            warn += 1
        elif sp["tint"] and (np.abs(a[vis, 0] - a[vis, 1]) > 6).mean() > 0.02:
            print(f"COLOUR   {k}: tinted in game, but not greyscale")
            warn += 1
        partial = ((a[..., 3] > 0) & (a[..., 3] < 255)).mean()
        if partial > 0.02 and not k.startswith("vfx/"):
            print(f"ALPHA    {k}: {partial:.0%} semi-transparent pixels (pixel art usually wants hard edges)")
            warn += 1
    print(f"checked {len(keys)} sprites: {bad} errors, {warn} warnings")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else ""))
