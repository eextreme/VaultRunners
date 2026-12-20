"""Reads the animated-sprite pack in assets/ (Godot SpriteFrames .tres + spritesheet PNGs).

    from duelyst import load_frames
    anims = load_frames("units", "f6_spiritwolf")   # {"idle": {"speed": 9, "frames": [Image, ...]}, ...}

Also: python tools/art/duelyst.py sheet units out.png [filter]  (labelled contact sheets for review)
"""
import os
import re
import sys

from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..", "assets"))
_sheet_cache = {}


def names(kind):
    d = os.path.join(ROOT, "spriteframes", kind)
    return sorted(f[:-5] for f in os.listdir(d) if f.endswith(".tres"))


def _parse(kind, name):
    txt = open(os.path.join(ROOT, "spriteframes", kind, name + ".tres"), encoding="utf-8").read()
    ext = {}
    for m in re.finditer(r'\[ext_resource type="Texture2D"[^\]]*path="([^"]+)" id="([^"]+)"\]', txt):
        ext[m.group(2)] = m.group(1)
    subs = {}
    for m in re.finditer(r'\[sub_resource type="AtlasTexture" id="([^"]+)"\]\s*atlas = ExtResource\("([^"]+)"\)\s*region = Rect2\(([^)]*)\)', txt):
        x, y, w, h = (int(float(v)) for v in m.group(3).split(","))
        subs[m.group(1)] = (ext[m.group(2)], (x, y, w, h))
    res = txt[txt.index("[resource]"):]
    anims = {}
    for block in re.finditer(r'\{\s*"frames": \[(.*?)\],\s*"loop": (\w+),\s*"name": &"([^"]+)",\s*"speed": ([\d.]+)\s*\}', res, re.S):
        ids = re.findall(r'SubResource\("([^"]+)"\)', block.group(1))
        anims[block.group(3)] = {"speed": float(block.group(4)), "loop": block.group(2) == "true", "regions": [subs[i] for i in ids]}
    return anims


def _sheet(res_path):
    rel = res_path.split("/assets/", 1)[1]
    p = os.path.join(ROOT, rel)
    if p not in _sheet_cache:
        _sheet_cache[p] = Image.open(p).convert("RGBA")
    return _sheet_cache[p]


def load_frames(kind, name):
    out = {}
    for an, a in _parse(kind, name).items():
        frames = [_sheet(path).crop((x, y, x + w, y + h)) for path, (x, y, w, h) in a["regions"]]
        out[an] = {"speed": a["speed"], "loop": a["loop"], "frames": frames}
    return out


def bbox_union(frames):
    box = None
    for f in frames:
        b = f.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    return box


def contact_sheet(kind, out, flt="", cell=110, cols=12, anim="idle"):
    ns = [n for n in names(kind) if flt in n]
    rows = (len(ns) + cols - 1) // cols
    img = Image.new("RGBA", (cols * cell, rows * (cell + 12)), (40, 44, 52, 255))
    d = ImageDraw.Draw(img)
    for i, n in enumerate(ns):
        try:
            a = load_frames(kind, n)
            fr = (a.get(anim) or a.get("idle") or next(iter(a.values())))["frames"][0]
        except Exception as e:  # noqa
            print("skip", n, e)
            continue
        b = fr.getchannel("A").getbbox() or (0, 0, fr.width, fr.height)
        fr = fr.crop(b)
        s = min(1.0, (cell - 4) / max(fr.width, fr.height))
        if s < 1:
            fr = fr.resize((max(1, int(fr.width * s)), max(1, int(fr.height * s))), Image.NEAREST)
        cx, cy = (i % cols) * cell, (i // cols) * (cell + 12)
        img.alpha_composite(fr, (cx + (cell - fr.width) // 2, cy + cell - fr.height))
        d.text((cx + 2, cy + cell), n.replace("neutral_", "n_")[:18], fill=(255, 255, 160, 255))
    img.save(out)
    print(out, len(ns))



def pick_sheet(ns, out, kind="units", cell=150, cols=8, zoom=2, anim="idle"):
    rows = (len(ns) + cols - 1) // cols
    img = Image.new("RGBA", (cols * cell, rows * (cell + 12)), (40, 44, 52, 255))
    d = ImageDraw.Draw(img)
    for i, n in enumerate(ns):
        a = load_frames(kind, n)
        fr = (a.get(anim) or a.get("idle") or next(iter(a.values())))["frames"][0]
        b = fr.getchannel("A").getbbox() or (0, 0, fr.width, fr.height)
        fr = fr.crop(b)
        z = min(zoom, (cell - 4) / max(fr.width, fr.height))
        fr = fr.resize((max(1, int(fr.width * z)), max(1, int(fr.height * z))), Image.NEAREST)
        cx, cy = (i % cols) * cell, (i // cols) * (cell + 12)
        img.alpha_composite(fr, (cx + (cell - fr.width) // 2, cy + cell - fr.height))
        d.text((cx + 2, cy + cell), n.replace("neutral_", "n_")[:24], fill=(255, 255, 160, 255))
    img.save(out)


if __name__ == "__main__":
    if sys.argv[1] == "sheet":
        contact_sheet(sys.argv[2], sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else "", anim=sys.argv[5] if len(sys.argv) > 5 else "idle")
