"""assets/map -> assets/textures/map_sheet.png: the terrain drawn as an old map, for the player to open."""
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = Path(__file__).resolve().parents[1]; N = 2048; M = 1536; SIDE = 5120
h = np.fromfile(ROOT / "assets/map/height.bin", "<f4").reshape(N, N); g = np.fromfile(ROOT / "assets/map/ground.bin", np.uint8).reshape(N, N, 4) / 255.0
sz = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((M, M), Image.LANCZOS)); H = sz(h); W = sz(g[..., 1]); d = SIDE / M
gy, gx = np.gradient(H, d); light = np.clip(.5 - (gx * .7 + gy * .7) * .55, 0, 1); steep = np.clip(np.hypot(gx, gy) - .55, 0, 1.2) / 1.2
rng = np.random.default_rng(4); blot = sum(np.asarray(Image.fromarray(rng.random((s, s)).astype(np.float32)).resize((M, M), Image.BICUBIC)) * w for s, w in ((6, .5), (24, .3), (120, .2))) - .5
paper = np.array([.80, .71, .55]); sea = H < 0; tone = .72 + .42 * light - .30 * steep - .13 * W + .22 * blot
c = paper * tone[..., None]; deep = np.clip(-H / 26, 0, 1)[..., None]; c = np.where(sea[..., None], np.array([.62, .59, .49]) * (1 - .28 * deep) + blot[..., None] * .10, c)
line = np.abs(((H / 40) % 1) - .5) > .5 - np.clip(np.hypot(gx, gy) * d / 40 * .55, .004, .3); c = np.where((line & ~sea)[..., None], c * .86, c)
sm = np.asarray(Image.fromarray((sea * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))) / 255.0; c = c * (1 - .75 * np.clip(1 - np.abs(sm - .5) * 3, 0, 1))[..., None]
e = np.minimum.reduce(np.meshgrid(*[np.minimum(np.arange(M), np.arange(M)[::-1])] * 2)) + blot * 60; c *= (.45 + .55 * np.clip(e / 90, 0, 1))[..., None]
im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)); dr = ImageDraw.Draw(im, "RGBA")
for name, r in json.loads((ROOT / "assets/map/places.json").read_text("utf8"))["roads"].items():
    p = [((x / SIDE + .5) * M, (z / SIDE + .5) * M) for x, z in r["line"]]
    for i in range(0, len(p) - 1):
        dr.line([p[i], p[i + 1]], fill=(70, 38, 22, 210 if i % 3 or name == "causeway" else 60), width=5 if name == "causeway" else 4)
im.filter(ImageFilter.GaussianBlur(.6)).save(ROOT / "assets/textures/map_sheet.png"); print("map sheet", im.size)
