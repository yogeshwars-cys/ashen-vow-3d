"""Turns the photographs in logs/tmp/bake into game textures: <name>_a.png (colour, height) and <name>_n.png (slope x, slope y, roughness, shade)."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "assets/textures/land"; OUT.mkdir(exist_ok=True)
ROUGH = dict(heath=(.92, .06), litter=(.80, .15), track=(.82, .16), rock=(.86, .12), masonry=(.85, .12), flags=(.70, .16), planks=(.80, .15), bark=(.92, .06), hewn=(.82, .16), ash=(.90, .08), leafy=(.62, .1), fir=(.75, .1))
srgb = lambda x: np.where(x <= .0031308, x * 12.92, 1.055 * np.clip(x, 1e-6, 1) ** (1 / 2.4) - .055)
tiles = []
for f in sorted((ROOT / "logs/tmp/bake").glob("*.npz")):
    n = f.stem
    if len(sys.argv) > 1 and n not in sys.argv[1:]:
        continue
    d = np.load(f); col, nor, h, ao = d["col"][..., :3], d["nor"].copy(), d["hgt"], d["ao"]; card = n in ("leafy", "fir"); a = d["col"][..., 3]
    nor *= np.where(nor[..., 2:3] < 0, -1, 1); nor /= np.linalg.norm(nor, axis=-1, keepdims=True) + 1e-6
    if card:
        solid = a > .5; i = nd.distance_transform_edt(~solid, return_distances=False, return_indices=True); col = np.where(solid[..., None], col / np.maximum(a, .05)[..., None], col[i[0], i[1]] / np.maximum(a[i[0], i[1]], .05)[..., None]); nor = nor[i[0], i[1]]; ao = ao[i[0], i[1]] / np.maximum(a[i[0], i[1]], .05); w = a
    else:
        lo, hi = np.percentile(h, [.5, 99.5]); w = np.clip((h - lo) / (hi - lo), 0, 1) * .97 + .03
    col = np.clip(col * (.55 + .45 * ao[..., None]), 0, 1); r = ROUGH[n]; lum = col.mean(-1); rough = np.clip(r[0] + r[1] * (.5 - nd.uniform_filter(lum, 3) / max(np.percentile(lum, 98), .01)) * 1.4, .3, 1)
    q = lambda x: (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8); A, B = q(np.dstack([srgb(col), w])), q(np.dstack([nor[..., 0] * .5 + .5, nor[..., 1] * .5 + .5, rough, ao])); Image.fromarray(A).save(OUT / f"{n}_a.png"); Image.fromarray(B).save(OUT / f"{n}_n.png")
    lit = np.clip(nor @ np.array([-.55, .45, .70]), 0, 1); p = q(srgb(col * (lit * 1.5 + .45)[..., None] * ao[..., None]) * (np.where(a > .5, 1, .25)[..., None] if card else 1)); tiles.append(np.array(Image.fromarray(p).resize((640, 640), Image.LANCZOS)))
while len(tiles) % 5:
    tiles.append(np.zeros((640, 640, 3), np.uint8))
Image.fromarray(np.concatenate([np.concatenate(tiles[i:i + 5], 1) for i in range(0, len(tiles), 5)])).save(ROOT / "logs/shots/_materials.jpg", quality=90)
