"""Contact sheet: every frame of the chosen sprites, enlarged, labelled, on a mid-tone background.

    python tools/art/sheet.py props/ buildings/smithy           # from the game's sprites
    python tools/art/sheet.py --from out/pixel items/           # from a staging folder
    python tools/art/sheet.py --compare props/tree_0            # placeholder (backup) next to current
Writes tools/art/out/sheet.png unless --out is given. Tinted sprites are shown with a sample tint.
"""
import argparse

from PIL import Image, ImageDraw

import artlib as A

SAMPLE_TINT = (196, 150, 110)
BG = (58, 70, 62)


def tint(img, c):
    r, g, b, a = img.split()
    return Image.merge("RGBA", [ch.point(lambda v, m=m: v * m // 255) for ch, m in zip((r, g, b), c)] + [a])


def find_keys(root, patterns):
    keys = []
    for pat in patterns:
        if (root / f"{pat}.png").exists():
            keys.append(pat)
        else:
            found = set(root.glob(f"{pat}*.png")) | set(root.glob(f"{pat}**/*.png"))
            keys += sorted(str(p.relative_to(root).with_suffix("")).replace("\\", "/") for p in found
                           if not p.name.startswith("_"))
    return keys


def cell(root, key, scale):
    img = Image.open(root / f"{key}.png").convert("RGBA")
    try:
        sp = A.spec(key)
        fw, tinted = sp["fw"], sp["tint"]
    except KeyError:
        fw, tinted = img.height, False
    frames = A.frames_of(img, fw) if img.width % fw == 0 else [img]
    if key.startswith(A.TILE_GROUPS):
        frames = [img]
    if tinted and not key.startswith("tiles/overworld"):
        frames += [tint(f, SAMPLE_TINT) for f in frames[:1]]
    w = sum(f.width for f in frames) * scale + 6 * len(frames)
    h = max(f.height for f in frames) * scale
    out = Image.new("RGBA", (max(w, 120), h + 16), (*BG, 255))
    x = 0
    for f in frames:
        out.alpha_composite(f.resize((f.width * scale, f.height * scale), Image.NEAREST), (x, 16))
        x += f.width * scale + 6
    ImageDraw.Draw(out).text((2, 2), key, fill=(235, 235, 220, 255))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("patterns", nargs="+")
    ap.add_argument("--from", dest="src", default=None, help="folder under tools/art (e.g. out/pixel); default = game sprites")
    ap.add_argument("--compare", action="store_true", help="show the original placeholder beside each sprite")
    ap.add_argument("--scale", type=int, default=3)
    ap.add_argument("--width", type=int, default=1800)
    ap.add_argument("--out", default=str(A.OUT / "sheet.png"))
    a = ap.parse_args()
    root = (A.ART / a.src) if a.src else A.SPRITES
    cells = []
    for k in find_keys(root, a.patterns):
        c = cell(root, k, a.scale)
        if a.compare and (A.BACKUP / f"{k}.png").exists():
            b = cell(A.BACKUP, k, a.scale)
            pair = Image.new("RGBA", (b.width + c.width + 10, max(b.height, c.height)), (*BG, 255))
            pair.paste(b, (0, 0))
            pair.paste(c, (b.width + 10, 0))
            c = pair
        cells.append(c)
    if not cells:
        raise SystemExit("no sprites matched")
    rows, row, x = [], [], 0
    for c in cells:
        if row and x + c.width > a.width:
            rows.append(row)
            row, x = [], 0
        row.append(c)
        x += c.width + 12
    rows.append(row)
    W = max(sum(c.width + 12 for c in r) for r in rows)
    H = sum(max(c.height for c in r) + 12 for r in rows)
    sheet = Image.new("RGBA", (W, H), (*BG, 255))
    y = 0
    for r in rows:
        x = 0
        for c in r:
            sheet.paste(c, (x, y))
            x += c.width + 12
        y += max(c.height for c in r) + 12
    sheet.save(a.out)
    print(a.out)


if __name__ == "__main__":
    main()
