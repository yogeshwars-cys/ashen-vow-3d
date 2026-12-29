"""Which sky stands over which land, read off the owner's drawing (docs/map/sky_drawing.png).
Red channel: grey rain. Green: orange, dry. Blue: blood red. One picture for the whole map, 20 m a pixel, soft at the borders."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
sys.path.insert(0, str(Path(__file__).parent))
from atarax_plan import PLACES, SCALE, MID, N, CELL
ROOT = Path(__file__).resolve().parents[1]; OUT = 256
im = np.asarray(Image.open(ROOT / "docs/map/sky_drawing.png").convert("RGB")).astype(int); r, g, b = im[..., 0], im[..., 1], im[..., 2]
seen = dict(basetone=(302, 377), catacombs=(225, 368), indrel=(416, 217), fristown=(270, 279), ironskeep=(336, 205), norelis=(383, 284), port_dirac=(192, 152), nomenia=(430, 79), illenwood=(532, 141))  # the dots on this drawing
A = np.array([PLACES[k]["px"] + (1,) for k in seen], float); B = np.array(list(seen.values()), float); M = np.linalg.lstsq(A, B, rcond=None)[0]
print("the two drawings agree to %.1f pixels" % np.abs(A @ M - B).max())
kind = np.full(r.shape, -1); kind[(abs(r - 127) < 14) & (abs(g - 127) < 14) & (abs(b - 127) < 14)] = 0; kind[(r > 215) & (abs(g - 127) < 28) & (b < 95)] = 1; kind[(r > 200) & (g < 75) & (b < 85)] = 2
kind[:, 642:] = -1  # the legend
kind[nd.binary_opening(kind >= 0, np.ones((9, 9))) == 0] = -1  # edges of the lettering
at = nd.distance_transform_edt(kind < 0, return_distances=False, return_indices=True); kind = kind[tuple(at)]
c = (np.arange(OUT) + .5) / OUT * N * CELL - N * CELL / 2; X, Z = np.meshgrid(c, c); P = np.stack([X / SCALE + MID[0], Z / SCALE + MID[1], np.ones_like(X)], -1) @ M
soft = np.stack([nd.map_coordinates(nd.gaussian_filter((kind == k).astype(float), 8.0, mode="nearest"), [P[..., 1], P[..., 0]], order=1, mode="nearest") for k in range(3)], -1); soft /= soft.sum(-1, keepdims=True)
Image.fromarray((soft * 255 + .5).astype(np.uint8)).save(ROOT / "assets/textures/sky_zones.png")
for k, p in PLACES.items():
    i, j = [int((v - m) * SCALE / CELL / N * OUT + OUT / 2) for v, m in zip(p["px"][::-1], MID[::-1])]; print("%-10s grey %.2f orange %.2f red %.2f" % (k, *soft[i, j]))
