# Art tools

Three ways to make sprites for Vault Hunter. All three use the same palette and cleanup, and every
result is checked against `VaultHunter/assets/sprites/sprites.json`, so the art comes out as one
consistent set at the exact sizes and anchors the game expects. Run everything from the repo root.

| | Method | Good for | Command |
|---|---|---|---|
| 1 | **Pixel art as code** (`pixel/*.py`) | tiles, icons, small props, the player | `python tools/art/make_pixel.py` |
| 2 | **Blender models rendered to pixel art** (`blender/models.py`) | buildings, trees, stations, creatures | `python tools/art/make_blender.py` |
| 3 | **AI candidates, cleaned up** (`ai/generate.py`) | quick variety, first drafts, img2img on 1 or 2 | see below |
| 4 | **The animated sprite pack** in `assets/` (`import_units.py`) | creatures, NPCs, hit and explosion effects | `python tools/art/import_units.py` |

Generators write to `tools/art/out/<method>/<key>.png` (staging; git ignores it). Add `--install`
to copy into the game. The first time a placeholder is replaced, the original is kept in
`tools/art/out/_backup/`, and git has it as well.

## The shared pieces

- **`palette.txt`**: the master palette, one ramp per line from dark to light. Everything is snapped to it.
  Change a colour here and rerun the generators to recolour everything that uses it. `grey` is for
  tinted sprites, which the game multiplies by a colour.
- **`artlib.py`**: palette lookup (`P("wood", 3)`), perceptual colour snapping, greyscale for tinted
  sprites, outlines (`outline(img, selout=True)` uses the darkest shade of the neighbouring ramp),
  strip packing, and `save()`, which validates the frame size against the manifest.
- **`check.py`**: checks every PNG in the game against the manifest (missing, wrong size, colour in a
  tinted sprite, soft alpha). `python tools/art/check.py props/`
- **`sheet.py`**: contact sheets for review. `python tools/art/sheet.py --compare props/ buildings/`
  shows the old placeholder beside each new sprite. Writes `tools/art/out/sheet.png`.

To see the art in the game: `Godot4.7.exe --path VaultHunter -- --shots`, which writes screenshots to
`%APPDATA%\Godot\app_userdata\Vault Hunter- Ashgrove Vale\shots`.

## 1. Pixel art as code

Each module in `pixel/` registers sprites with `@sprite("key")` and returns a strip, or a list of
frames. Two drawing styles are available, both in `pix.py`:

- `grid(text, legend)`: one character per pixel. The legend maps characters to palette colours. For
  greyscale sprites, digits `1`-`9` are the grey ramp and `K` is the outline. See `pixel/player.py`.
- Lit shapes: `blob()` (a sphere-shaded ellipse, for bushes, rocks and canopies), `rect`, `line`, `dot`.

`python tools/art/make_pixel.py --list` shows what is defined.
`python tools/art/make_pixel.py items/ props/bush_0 --install` builds and installs.

Terrain (`pixel/tiles.py`) is a 128x32 strip of four 32x32 variants. Any variant must tile with any
other, so features stay off the edges and the cobble layout wraps around.

## 2. Blender models rendered to pixel art

Needs Blender 4.x, by default `C:\Program Files\Blender Foundation\Blender 4.5\blender.exe` (or set
the `BLENDER` environment variable). Models are plain Python in `blender/models.py`, built from the
helpers in `blender/bl.py`: `box`, `cbox`, `cyl`, `ball`, `gable`, `shingles`, `rotate`.

- 1 unit = 1 floor tile = 32 px. The origin is the sprite's anchor. Y is depth and Z is height.
  A height of z shows as `z * 32 * cos(50°)` px; `units_for_px(px)` converts back.
- Materials are palette references, not colours. `mat("wood", 3)` means the wood ramp, index 3 where
  lit. `emissive=True` ignores lighting (windows, fire). `flat=True` limits shading to one step.
- Animation: the builder gets `(key, frame, frames)`; move or recolour things per frame.

`render.py` renders each frame at 4x in two passes: light (all surfaces white) and material ID. Each
output pixel takes the majority material in its 4x4 block, and the block's average light picks the
shade on that material's ramp (`LEVELS` in `make_blender.py`). The result is real palette pixel art
with light from the top left, not a downscaled render.

`python tools/art/make_blender.py buildings/ --install`. Add `--no-render` to redo only the pixel
conversion, for example after editing the palette.

## 3. AI candidates (Stable Diffusion XL with a pixel-art LoRA, run locally on the GPU)

The GPU environment lives on D: because C: is nearly full: `D:\VaultHunterAI\venv` (PyTorch with
CUDA, diffusers), with models cached in `D:\VaultHunterAI\hf`. To set it up again:

```
python -m venv D:\VaultHunterAI\venv
D:\VaultHunterAI\venv\Scripts\python -m pip install torch --index-url https://download.pytorch.org/whl/cu128
D:\VaultHunterAI\venv\Scripts\python -m pip install diffusers transformers accelerate safetensors peft pillow numpy
```

The first run downloads SDXL base 1.0 (about 7 GB), the fp16-fix VAE and the `nerijs/pixel-art-xl` LoRA.

```
set PY=D:\VaultHunterAI\venv\Scripts\python
%PY% tools/art/ai/generate.py props/barrel items/potion -n 4      # 4 candidates each
%PY% tools/art/ai/generate.py props/well --init --strength 0.5    # img2img from the sprite now in the game
%PY% tools/art/ai/generate.py props/barrel --pick 2 --install     # use candidate 2
```

Prompts are the brief from `CATALOGUE.md`, or a subject from `ai/prompts.json` if one is given, plus a
fixed style suffix that follows the style guide. Each candidate is cleaned up: background removed,
cropped, area-downscaled to the frame, snapped to the palette (grey ramp if tinted), outlined and
placed on the anchor. Review `tools/art/out/ai/<key>/_sheet.png` (raw image above, sprite below).
Nothing is installed unless you `--pick` it. Animated sprites get the same image in every frame, so
use options 1 or 2 for animation.

Licences: SDXL base 1.0 is under CreativeML Open RAIL++-M, which allows commercial use with usage
restrictions. Check the LoRA's model card for its licence before shipping art made with it.
AI output also varies more in style than options 1 and 2. It works best as drafts, or as img2img
detail passes on art made with option 1 or 2.

## Adding art for a new sprite

1. Find its frame size, anchor and brief in `VaultHunter/assets/sprites/CATALOGUE.md`.
2. Write a builder (`pixel/` or `blender/models.py`), stage it, and review it with `sheet.py`.
3. Install it with `--install`, run `check.py`, and look at it in game with `--shots`.

## 4. The animated sprite pack

`assets/spriteframes/` (Godot SpriteFrames) and `assets/spritesheets/` hold about 700 animated units, 200 effects and
370 icons. `duelyst.py` reads them (`load_frames("units", "f6_spiritwolf")`) and makes review sheets
(`python tools/art/duelyst.py sheet units out.png f6_`). `import_units.py` maps creatures, NPCs and effects to them and
writes the game sprites; see `VaultHunter/assets/sprites/README.md` for what it writes and how to remap.

