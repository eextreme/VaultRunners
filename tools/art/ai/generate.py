"""Option 3: AI-generated candidates, cleaned up into palette pixel art.

Runs in the separate GPU environment (see tools/art/README.md, "Option 3"):

    D:\\VaultHunterAI\\venv\\Scripts\\python tools/art/ai/generate.py props/barrel items/potion -n 4
    ...  tools/art/ai/generate.py stations/well --init          # img2img from the current sprite
    ...  tools/art/ai/generate.py --post-only props/barrel        # redo the cleanup only
    ...  tools/art/ai/generate.py props/barrel --pick 2 --install # put candidate 2 in the game

Prompts are built from the art briefs in CATALOGUE.md plus the style guide, with subject overrides in
prompts.json. Raw images go to tools/art/out/ai_raw/<key>/, cleaned candidates to
tools/art/out/ai/<key>/cand_<n>.png, and a review sheet to tools/art/out/ai/<key>/_sheet.png.
Candidates are never installed unless you pick one.

Cleanup: remove the plain background, crop, scale down to the sprite's frame with area averaging,
snap to the master palette (greyscale for tinted sprites), harden alpha, add the 1 px outline and
place the result on the sprite's anchor.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import artlib as A  # noqa: E402

RAW = A.OUT / "ai_raw"
CAND = A.OUT / "ai"
os.environ.setdefault("HF_HOME", r"D:\VaultHunterAI\hf")

BASE_MODEL = os.environ.get("VH_SDXL", "stabilityai/stable-diffusion-xl-base-1.0")
VAE = "madebyollin/sdxl-vae-fp16-fix"
LORA = os.environ.get("VH_LORA", "nerijs/pixel-art-xl")

STYLE = ("pixel art, game sprite, cozy storybook low fantasy, top-down three-quarter view, "
         "clean dark outline, flat cel shading, light from the top left, single object, centered, "
         "plain white background")
NEGATIVE = ("photo, realistic, 3d render, blurry, noisy, jpeg artifacts, text, watermark, signature, frame, border, "
            "multiple objects, cropped, cut off, cast shadow on the ground, gradient background, scenery, isometric")


# ------------------------------------------------------------------ prompts
def catalogue_briefs() -> dict[str, str]:
    text = (A.SPRITES / "CATALOGUE.md").read_text(encoding="utf-8")
    briefs = {}
    for block in re.split(r"\n### ", text)[1:]:
        head, _, body = block.partition("\n")
        keys = re.findall(r"`([a-z_/0-9<>]+)\.png`", head)
        paras = [p.strip() for p in body.split("\n\n") if p.strip() and not p.strip().startswith("**Frame")]
        if not keys or not paras:
            continue
        brief = paras[0]
        first = keys[0]
        if "_0" in first and len(keys) > 1:  # "props/tree_0.png - tree_2.png (3 variants)"
            stem = first.rsplit("_", 1)[0]
            for i in range(10):
                briefs[f"{stem}_{i}"] = brief
        for k in keys:
            if "/" in k:
                briefs[k] = brief
    return briefs


def prompt_for(key: str) -> str:
    overrides = json.loads((HERE / "prompts.json").read_text(encoding="utf-8"))
    sp = A.spec(key)
    subject = overrides.get(key)
    if subject is None:
        brief = catalogue_briefs().get(key, key.split("/")[-1].replace("_", " "))
        subject = re.split(r"(?<=\.)\s", brief)[0]
        if subject.startswith("Icon for"):
            subject = key.split("/")[-1].replace("_", " ") + " item icon"
    extra = ", greyscale, monochrome light grey" if sp["tint"] else ""
    return f"{subject}{extra}, {STYLE}"


def gen_size(sp: dict) -> tuple[int, int]:
    """An SDXL-friendly resolution with roughly the sprite's aspect ratio."""
    ar = sp["fw"] / sp["fh"]
    buckets = [(1024, 1024), (1152, 896), (896, 1152), (1216, 832), (832, 1216), (1344, 768), (768, 1344)]
    return min(buckets, key=lambda b: abs(b[0] / b[1] - ar))


# ------------------------------------------------------------------ generation
_PIPES = {}


def pipe(img2img: bool):
    if img2img in _PIPES:
        return _PIPES[img2img]
    import torch
    from diffusers import AutoencoderKL, StableDiffusionXLImg2ImgPipeline, StableDiffusionXLPipeline
    if _PIPES:
        base = next(iter(_PIPES.values()))
        p = (StableDiffusionXLImg2ImgPipeline if img2img else StableDiffusionXLPipeline)(**base.components)
    else:
        vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=torch.float16)
        cls = StableDiffusionXLImg2ImgPipeline if img2img else StableDiffusionXLPipeline
        p = cls.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
        if LORA:
            p.load_lora_weights(LORA)
            p.fuse_lora(lora_scale=0.9)
        p.enable_model_cpu_offload()  # fits a 12 GB card comfortably
    _PIPES[img2img] = p
    return p


def init_image(key: str, size: tuple[int, int]) -> Image.Image:
    """The current sprite's first frame, upscaled with hard pixels onto white, as an img2img start."""
    sp = A.spec(key)
    src = Image.open(A.SPRITES / f"{key}.png").convert("RGBA").crop((0, 0, sp["fw"], sp["fh"]))
    bbox = src.getbbox() or (0, 0, sp["fw"], sp["fh"])
    src = src.crop(bbox)
    k = max(1, int(min(size[0] * 0.8 / src.width, size[1] * 0.8 / src.height)))
    big = src.resize((src.width * k, src.height * k), Image.NEAREST)
    bg = Image.new("RGBA", size, (255, 255, 255, 255))
    bg.alpha_composite(big, ((size[0] - big.width) // 2, (size[1] - big.height) // 2))
    return bg.convert("RGB")


def generate(key: str, n: int, seed: int, steps: int, init: bool, strength: float) -> list[Path]:
    import torch
    sp = A.spec(key)
    size = gen_size(sp)
    prompt = prompt_for(key)
    print(f"[AI] {key}: {prompt}")
    out = RAW / key
    out.mkdir(parents=True, exist_ok=True)
    paths = []
    for i in range(n):
        g = torch.Generator("cuda").manual_seed(seed + i)
        if init:
            img = pipe(True)(prompt=prompt, negative_prompt=NEGATIVE, image=init_image(key, size), strength=strength,
                             num_inference_steps=steps, guidance_scale=7.0, generator=g).images[0]
        else:
            img = pipe(False)(prompt=prompt, negative_prompt=NEGATIVE, width=size[0], height=size[1],
                              num_inference_steps=steps, guidance_scale=7.0, generator=g).images[0]
        p = out / f"raw_{i}.png"
        img.save(p)
        paths.append(p)
    (out / "prompt.txt").write_text(f"{prompt}\n\nnegative: {NEGATIVE}\nseed: {seed}\n", encoding="utf-8")
    return paths


# ------------------------------------------------------------------ cleanup
def remove_background(img: Image.Image, tol: int = 40) -> Image.Image:
    """Flood-fill from the borders through near-background pixels and make them transparent."""
    a = np.asarray(img.convert("RGBA")).copy()
    h, w = a.shape[:2]
    border = np.concatenate([a[0, :, :3], a[-1, :, :3], a[:, 0, :3], a[:, -1, :3]]).astype(int)
    bg = np.median(border, axis=0)
    close = (np.abs(a[..., :3].astype(int) - bg).sum(-1) < tol)
    seen = np.zeros((h, w), dtype=bool)
    stack = [(y, x) for x in range(w) for y in (0, h - 1)] + [(y, x) for y in range(h) for x in (0, w - 1)]
    while stack:
        y, x = stack.pop()
        if 0 <= y < h and 0 <= x < w and not seen[y, x] and close[y, x]:
            seen[y, x] = True
            stack.extend(((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)))
    a[seen, 3] = 0
    return Image.fromarray(a, "RGBA")


def keep_largest(img: Image.Image) -> Image.Image:
    """Drop small disconnected specks (stray marks the background fill left behind)."""
    from collections import deque
    a = np.asarray(img).copy()
    vis = a[..., 3] > 0
    h, w = vis.shape
    lab = np.zeros((h, w), dtype=int)
    sizes = {}
    cur = 0
    for y in range(h):
        for x in range(w):
            if vis[y, x] and not lab[y, x]:
                cur += 1
                q = deque([(y, x)])
                lab[y, x] = cur
                n = 0
                while q:
                    cy, cx = q.popleft()
                    n += 1
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < h and 0 <= nx < w and vis[ny, nx] and not lab[ny, nx]:
                            lab[ny, nx] = cur
                            q.append((ny, nx))
                sizes[cur] = n
    if not sizes:
        return img
    big = max(sizes.values())
    keep = {k for k, v in sizes.items() if v >= big * 0.08}
    a[~np.isin(lab, list(keep))] = 0
    return Image.fromarray(a, "RGBA")


def target_box(key: str, sp: dict) -> tuple[int, int, bool]:
    """Max content size and whether the content stands on the ground (bottom on the anchor)."""
    fw, fh, oy = sp["fw"], sp["fh"], sp["oy"]
    if key.startswith("enemies/"):
        return 44, 40, True
    if key.startswith(("items/", "vfx/")) or oy <= fh * 0.6:
        return fw - 2, fh - 2, False
    return fw - 2, min(fh - 2, oy + 2), True


def cleanup(key: str, raw: Path) -> Image.Image:
    sp = A.spec(key)
    img = remove_background(Image.open(raw))
    small = img.resize((img.width // 4, img.height // 4), Image.BOX)  # speeds up the speck pass
    small = keep_largest(A.snap(small) if not sp["tint"] else A.to_grey(small))
    mask = small.resize(img.size, Image.NEAREST).split()[3]
    img.putalpha(Image.fromarray(np.minimum(np.asarray(img.split()[3]), np.asarray(mask)), "L"))
    bbox = img.getbbox()
    if not bbox:
        raise ValueError("nothing left after background removal")
    img = img.crop(bbox)
    mw, mh, grounded = target_box(key, sp)
    k = min((mw - 2) / img.width, (mh - 2) / img.height)
    tw, th = max(1, round(img.width * k)), max(1, round(img.height * k))
    # premultiply before averaging so transparent pixels don't bleed white into the edges
    a = np.asarray(img).astype(np.float64)
    a[..., :3] *= a[..., 3:4] / 255.0
    pm = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA").resize((tw, th), Image.BOX)
    b = np.asarray(pm).astype(np.float64)
    al = np.maximum(b[..., 3:4], 1) / 255.0
    b[..., :3] = (b[..., :3] / al).clip(0, 255)
    small = Image.fromarray(b.astype(np.uint8), "RGBA")
    small = A.to_grey(small) if sp["tint"] else A.snap(small)
    small = A.outline(small, selout=True)
    frame = Image.new("RGBA", (sp["fw"], sp["fh"]), (0, 0, 0, 0))
    x = sp["ox"] - small.width // 2
    y = (sp["oy"] + 1 - small.height) if grounded else (sp["oy"] - small.height // 2)
    if key.startswith("enemies/"):
        y = sp["oy"] + 6 - small.height
    frame.alpha_composite(small, (max(0, min(sp["fw"] - small.width, x)), max(0, min(sp["fh"] - small.height, y))))
    return frame


def post(key: str) -> list[Path]:
    out = CAND / key
    out.mkdir(parents=True, exist_ok=True)
    sp = A.spec(key)
    paths = []
    for raw in sorted((RAW / key).glob("raw_*.png")):
        i = raw.stem.split("_")[1]
        try:
            fr = cleanup(key, raw)
        except ValueError as e:
            print(f"  ! {raw.name}: {e}")
            continue
        p = out / f"cand_{i}.png"
        A.strip([fr] * sp["frames"]).save(p)
        paths.append(p)
    sheet(key, paths)
    return paths


def sheet(key: str, cands: list[Path]) -> None:
    from PIL import ImageDraw
    sp = A.spec(key)
    s = max(2, min(6, 256 // max(sp["fw"], sp["fh"])))
    raws = sorted((RAW / key).glob("raw_*.png"))
    cw = max(sp["fw"] * s, 192)
    W, H = cw * max(1, len(cands)) + 10, 192 + sp["fh"] * s + 40
    im = Image.new("RGBA", (W, H), (58, 70, 62, 255))
    d = ImageDraw.Draw(im)
    for j, (raw, c) in enumerate(zip(raws, cands)):
        r = Image.open(raw).convert("RGBA")
        r.thumbnail((184, 184))
        im.alpha_composite(r, (j * cw + 4, 4))
        f = Image.open(c).crop((0, 0, sp["fw"], sp["fh"])).resize((sp["fw"] * s, sp["fh"] * s), Image.NEAREST)
        im.alpha_composite(f, (j * cw + 4, 196))
        d.text((j * cw + 6, H - 18), c.stem, fill=(235, 235, 220, 255))
    im.save(CAND / key / "_sheet.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("keys", nargs="+")
    ap.add_argument("-n", type=int, default=4, help="candidates per sprite")
    ap.add_argument("--seed", type=int, default=1000)
    ap.add_argument("--steps", type=int, default=30)
    ap.add_argument("--init", action="store_true", help="img2img from the sprite currently in the game")
    ap.add_argument("--strength", type=float, default=0.6, help="img2img: how far to move from the current sprite")
    ap.add_argument("--post-only", action="store_true")
    ap.add_argument("--pick", type=int, help="install candidate N (with --install)")
    ap.add_argument("--install", action="store_true")
    a = ap.parse_args()
    for key in a.keys:
        if a.pick is not None:
            img = Image.open(CAND / key / f"cand_{a.pick}.png")
            A.save(key, img, "ai", a.install)
            continue
        if not a.post_only:
            generate(key, a.n, a.seed, a.steps, a.init, a.strength)
        for p in post(key):
            print(f"  candidate {p}")
        print(f"  review sheet {CAND / key / '_sheet.png'}")


if __name__ == "__main__":
    main()
