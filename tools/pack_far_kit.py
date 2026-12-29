"""logs/tmp/far_kit_*.png -> assets/textures/land/far_kit_{a,n}.png: half the size, with colour and facing carried out past the edges."""
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]; T = ROOT / "logs/tmp"
read = lambda n: np.asarray(Image.open(T / f"far_kit_{n}.png").convert("RGB"), np.float32) / 255
lin = lambda a: np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)  # a viewport hands out screen values, for the facing as well
half = lambda a: a.reshape(a.shape[0] // 2, 2, a.shape[1] // 2, 2, -1).mean((1, 3))
hard = lin(read("mask")[..., :1]); mask = half(hard)
for name, gamma, out in (("look", 2.2, "a"), ("form", 1.0, "n")):
    c = half(lin(read(name)) * hard); full, wt = c.copy(), mask.copy(); acc, aw = c.copy(), mask.copy()
    for k in (1, 2, 4, 8, 16):
        for ax in (0, 1):
            full = full + np.roll(full, k, ax) + np.roll(full, -k, ax); wt = wt + np.roll(wt, k, ax) + np.roll(wt, -k, ax)
        full /= 9; wt /= 9; need = np.clip(.02 - aw, 0, 1) * 50; acc += full * need; aw += wt * need
    c = np.clip(acc / np.maximum(aw, 1e-6), 0, 1)
    if out == "n":
        c[..., 2] *= mask[..., 0] > .5
    im = np.dstack([c ** (1 / gamma), mask]) if out == "a" else c; Image.fromarray((im * 255 + .5).astype(np.uint8)).save(ROOT / f"assets/textures/land/far_kit_{out}.png")
print("far kit", mask.shape, "covers %.2f" % mask.mean())
