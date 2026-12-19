"""Build option-2 sprites: low-poly Blender models (tools/art/blender/models.py) rendered and turned
into palette pixel art.

    python tools/art/make_blender.py --list
    python tools/art/make_blender.py buildings/smithy props/well        # stage into tools/art/out/blender/
    python tools/art/make_blender.py buildings/ --install               # also copy into the game

How it works: Blender renders each frame at SS x size twice, once for light and once for material
ids (see blender/render.py). Each output pixel takes the majority material in its SS x SS block,
and the block's average light picks a shade on that material's palette ramp. So every sprite uses
only palette colours, shades along proper ramps, and is lit from the top left.
"""
import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import artlib as A

BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe")
RAW = A.OUT / "blender_raw"
SS = 4

# light value (0..1) -> shade offset from the material's base index
LEVELS = [(0.80, 1), (0.52, 0), (0.30, -1), (0.0, -2)]


def registered() -> list[str]:
    src = (A.ART / "blender" / "models.py").read_text(encoding="utf-8")
    keys = set()
    for m in re.finditer(r"@model\((.*?)\)\n", src, re.S):
        arg = m.group(1)
        keys |= set(re.findall(r'"([a-z_]+/[a-z0-9_]+)"', arg))
        if "BUILDINGS" in arg:
            keys |= {f"buildings/{k}" for k in re.findall(r'^    "([a-z_]+)": dict', src, re.M)}
    return sorted(keys)


def render(key: str, sp: dict) -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    cmd = [BLENDER, "-b", "--factory-startup", "--python", str(A.ART / "blender" / "render.py"), "--",
           key, str(sp["fw"]), str(sp["fh"]), str(sp["ox"]), str(sp["oy"]), str(sp["frames"]), str(SS), str(RAW)]
    p = subprocess.run(cmd, capture_output=True, text=True)
    if "[RENDER] done" not in p.stdout:
        print(p.stdout[-3000:], p.stderr[-3000:])
        raise SystemExit(f"Blender failed on {key}")


def decode_ids(idimg: np.ndarray) -> np.ndarray:
    r = idimg[..., 0].astype(np.float64) / 255.0
    lin = np.where(r <= 0.04045, r / 12.92, ((r + 0.055) / 1.055) ** 2.4)
    ids = np.rint(lin * 64.0).astype(int) - 1
    ids[idimg[..., 3] < 128] = -1
    return ids


def compose(key: str, sp: dict, f: int) -> Image.Image:
    name = key.replace("/", "__")
    light = np.asarray(Image.open(RAW / f"{name}_light_{f}.png").convert("RGBA")).astype(np.float64) / 255.0
    ids = decode_ids(np.asarray(Image.open(RAW / f"{name}_id_{f}.png").convert("RGBA")))
    mats = json.loads((RAW / f"{name}_mats_{f}.json").read_text())
    lum = light[..., 0] * 0.299 + light[..., 1] * 0.587 + light[..., 2] * 0.114
    fw, fh = sp["fw"], sp["fh"]
    out = np.zeros((fh, fw, 4), dtype=np.uint8)
    for y in range(fh):
        for x in range(fw):
            blk = ids[y * SS:(y + 1) * SS, x * SS:(x + 1) * SS].ravel()
            vis = blk[blk >= 0]
            if len(vis) * 2 < len(blk):
                continue
            vals, counts = np.unique(vis, return_counts=True)
            mid = int(vals[np.argmax(counts)])
            if mid >= len(mats):
                continue
            mt = mats[mid]
            if mt["emissive"]:
                out[y, x] = A.P(mt["ramp"], mt["idx"])
                continue
            lb = lum[y * SS:(y + 1) * SS, x * SS:(x + 1) * SS].ravel()
            l = float(lb[ids[y * SS:(y + 1) * SS, x * SS:(x + 1) * SS].ravel() == mid].mean())
            off = next(o for t, o in LEVELS if l >= t)
            if mt.get("flat"):
                off = max(-1, min(0, off))
            out[y, x] = A.P(mt["ramp"], mt["idx"] + off)
    return Image.fromarray(out, "RGBA")


def build(key: str, install: bool, rerender: bool = True) -> None:
    sp = A.spec(key)
    if rerender:
        render(key, sp)
    frames = []
    for f in range(sp["frames"]):
        img = compose(key, sp, f)
        img = A.outline(img, selout=True)
        frames.append(img)
    out = A.strip(frames)
    if sp["tint"]:
        out = A.to_grey(out)
    A.save(key, out, "blender", install)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("patterns", nargs="*")
    ap.add_argument("--install", action="store_true")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--no-render", action="store_true", help="re-run only the pixel conversion on the last renders")
    a = ap.parse_args()
    keys = registered()
    if a.patterns:
        keys = [k for k in keys if any(k == p or k.startswith(p) for p in a.patterns)]
    if a.list:
        print("\n".join(keys))
        return
    if not Path(BLENDER).exists():
        raise SystemExit(f"Blender not found at {BLENDER}; set the BLENDER environment variable")
    for k in keys:
        build(k, a.install, not a.no_render)


if __name__ == "__main__":
    main()
