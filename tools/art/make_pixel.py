"""Build option-1 sprites (pixel art written as code, in tools/art/pixel/*.py).

    python tools/art/make_pixel.py --list
    python tools/art/make_pixel.py items/ props/flower_0          # stage into tools/art/out/pixel/
    python tools/art/make_pixel.py items/ --install               # also copy into the game
"""
import argparse
import importlib
import sys

from PIL import Image

import artlib as A
import pix

sys.path.insert(0, str(A.ART))
for mod in sorted((A.ART / "pixel").glob("*.py")):
    importlib.import_module(f"pixel.{mod.stem}")


def build(key: str, install: bool) -> None:
    out = pix.REGISTRY[key](key)
    if isinstance(out, list):
        out = A.strip(out)
    sp = A.spec(key)
    if sp["tint"]:
        out = A.to_grey(out)
    A.save(key, out, "pixel", install)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("patterns", nargs="*", help="keys or prefixes; none = everything")
    ap.add_argument("--install", action="store_true")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    keys = sorted(pix.REGISTRY)
    if a.patterns:
        keys = [k for k in keys if any(k == p or k.startswith(p) for p in a.patterns)]
    if a.list:
        print("\n".join(keys))
        return
    if not keys:
        raise SystemExit("no registered sprites match")
    for k in keys:
        build(k, a.install)


if __name__ == "__main__":
    main()
