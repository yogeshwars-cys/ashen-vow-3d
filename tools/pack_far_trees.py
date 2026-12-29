"""logs/tmp/tree_*.png -> assets/textures/land/far_*_a.png: smaller, with the colour carried out past the edges."""
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]
for n in ("fir", "leafy", "dead"):
    a = np.dstack([np.asarray(Image.open(ROOT / f"logs/tmp/tree_{n}.png"), np.float32), np.asarray(Image.open(ROOT / f"logs/tmp/tree_{n}_mask.png"), np.float32)[..., 0]]) / 255; h, w = a.shape[:2]; a = np.dstack([a[..., :3] ** 2.2 * a[..., 3:], a[..., 3]]).reshape(h // 4, 4, w // 4, 4, 4).mean((1, 3)); al = a[..., 3]; full = a[..., :3].copy(); wt = al.copy(); acc, aw = full.copy(), wt.copy()
    for k in (1, 2, 4, 8, 16, 32, 64):  # fill the empty parts from ever wider neighbourhoods
        for ax in (0, 1):
            full = full + np.roll(full, k, ax) + np.roll(full, -k, ax); wt = wt + np.roll(wt, k, ax) + np.roll(wt, -k, ax)
        s = 9.0; full /= s; wt /= s; need = np.clip(.02 - aw, 0, 1)[..., None] * 50; acc += full * need; aw += wt * need[..., 0]
    col = acc / np.maximum(aw, 1e-6)[..., None]; Image.fromarray((np.dstack([np.clip(col, 0, 1) ** (1 / 2.2), np.clip(al, 0, 1)]) * 255 + .5).astype(np.uint8)).save(ROOT / f"assets/textures/land/far_{n}_a.png"); print("far", n, "covers %.2f" % al.mean())
