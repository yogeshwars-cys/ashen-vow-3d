"""Dresses the land that tools/build_atarax.py raised: evening light, slopes, towns, ruins and woods. Quick to run again.
python tools/dress_atarax.py  ->  assets/map/{height,normal,ground,bounds,trees}.bin, dress.json"""
import json, sys
from pathlib import Path
import numpy as np
from numba import njit, prange
from PIL import Image
from scipy import ndimage as nd
sys.path.insert(0, str(Path(__file__).parent))
from atarax_plan import *

OUT = Path(__file__).resolve().parents[1] / "assets/map"
H = np.load(OUT.parents[1] / "art_src/atarax_height.npy"); G = np.array(Image.open(OUT / "ground.png")).astype(np.float32) / 255
R = np.random.default_rng(11)
f, r, o = ride_frame(); SUN = np.array([r[0] * .964 + f[0] * .267, .30, r[1] * .964 + f[1] * .267])  # as Atmosphere.road_light(); SUN /= np.linalg.norm(SUN)


@njit(parallel=True, fastmath=True)
def shade(H, sx, sy, sz, cell):
    """How much of the low sun reaches each place; soft, as through cloud."""
    n = H.shape[0]; out = np.ones((n, n), np.float32); L = (sx * sx + sz * sz) ** .5; dx, dz, up = sx / L, sz / L, sy / L * cell
    for i in prange(n):
        for j in range(n):
            k, t = 1.0, 2.0
            while t < 220:
                a, b = int(i + dz * t), int(j + dx * t)
                if a < 0 or b < 0 or a >= n or b >= n:
                    break
                k = min(k, .5 + (H[i, j] + up * t - H[a, b]) / (t * cell * .28))
                if k <= 0:
                    break
                t *= 1.07; t += .5
            out[i, j] = min(max(k, 0.0), 1.0)
    return out


def slopes(h, cell):
    gz, gx = np.gradient(h, cell); n = 1 / np.sqrt(1 + gx * gx + gz * gz)
    return gx, gz, np.stack([(-gx * n * .5 + .5) * 255, (-gz * n * .5 + .5) * 255], -1).round().astype(np.uint8)


gx, gz, _ = slopes(H, CELL); slope = np.hypot(gx, gz); flatter = nd.gaussian_filter(H, 1.6)


def at(x, z, a=None):
    a = H if a is None else a  # the ground as it is now: it is dug and levelled further down
    if np.ndim(x) == 0 and np.ndim(z) == 0:  # one place: by hand, many times quicker
        u, w = min(max(x / CELL + N / 2 - .5, 0), N - 1.001), min(max(z / CELL + N / 2 - .5, 0), N - 1.001); j, i = int(u), int(w); u -= j; w -= i
        return np.array([(float(a[i, j]) * (1 - u) + float(a[i, j + 1]) * u) * (1 - w) + (float(a[i + 1, j]) * (1 - u) + float(a[i + 1, j + 1]) * u) * w])
    return nd.map_coordinates(a, [np.atleast_1d(z) / CELL + N / 2 - .5, np.atleast_1d(x) / CELL + N / 2 - .5], order=1, mode="nearest")


C = {k: world(p["px"]) for k, p in PLACES.items()}; k = C["indrel"] - C["ironskeep"]  # the way to the bridge is kept free like a road
roads = np.concatenate([curve(p, 4) for q, p in ROADS.items() if q != "causeway"] + [C["ironskeep"] + k / np.linalg.norm(k) * np.arange(0, 100, 4)[:, None]])
props, taken, pads = {}, [], []
LEVEL = dict(house_a=8, house_b=8.6, house_c=7.8, house_d=5.4, house_e=7.6, house_f=10, chapel=15, windmill=8, keep=20, crypt=22)  # metres of level ground


def put(place, piece, x, z, yaw, s=1.0, sink=.2, room=0.0, y=None, m=None):
    """yaw: the piece's front (+z) turns toward (sin yaw, cos yaw)."""
    if y is None:
        a = np.linspace(0, 2 * np.pi, 9)[:-1]; y = float(at(x + np.cos(a) * room * .45, z + np.sin(a) * room * .45).min()) - sink if room else float(at(x, z)[0]) - sink
    if piece in LEVEL:
        c, n = np.cos(yaw), np.sin(yaw); ox, oz = {"chapel": (-5, 0), "crypt": (0, 6)}.get(piece, (0, 0)); px, pz = x + (c * ox + n * oz) * s, z + (-n * ox + c * oz) * s; y = float(at(px, pz, flatter)[0]) + (.16 if piece == "chapel" else .06); pads.append((px, pz, LEVEL[piece] * s, y)); y += 2.3 * s if piece == "crypt" else -.02
    c, n = np.cos(yaw), np.sin(yaw); B = np.array([[c, 0, n], [0, 1, 0], [-n, 0, c]]) * s if m is None else m
    props.setdefault(f"{place}/{piece}", []).append([round(float(q), 3) for q in np.concatenate([B[0], [x], B[1], [y], B[2], [z]])]); taken.append((x, z, room * .5 + 3))


def clear(x, z, room, road=7.0):
    return np.hypot(roads[:, 0] - x, roads[:, 1] - z).min() > road + room * .3 and all((x - a) ** 2 + (z - b) ** 2 > (room * .55 + c) ** 2 for a, b, c in taken)


def village(place, n, rad, near=17, steep=.40, tight=1.0, kinds="abcdefaeb", face=None):
    c = C[place]; got = 0
    for t in range(4000):
        a = R.uniform(0, 2 * np.pi); d = near + (rad - near) * R.random() ** .7; x, z = c[0] + np.cos(a) * d, c[1] + np.sin(a) * d
        if at(x, z, slope)[0] > steep or not clear(x, z, 13 * tight, 5.6):
            continue
        yaw = np.arctan2(c[0] - x, c[1] - z) + R.normal(0, .35) if face is None else face + R.normal(0, .25); put(place, "house_" + kinds[got % len(kinds)], x, z, yaw, R.uniform(.95, 1.1), room=13 * tight); got += 1
        if got >= n:
            break
    return got


def ring(place, rad, towers, gap=11, gone=.2, squash=1.0):
    """A wall with round towers, open where the roads pass and where it has fallen."""
    c = C[place]; a0 = R.uniform(0, 6); q = [c + rad * np.array([np.cos(a0 + 2 * np.pi * i / towers), np.sin(a0 + 2 * np.pi * i / towers) * squash]) * R.uniform(.92, 1.08) for i in range(towers)]
    for i, p in enumerate(q):
        if np.hypot(*(roads - p).T).min() > gap:
            put(place, "tower_b" if R.random() < .4 else "tower_a", *p, R.uniform(0, 6), R.uniform(.9, 1.15), room=14, sink=.5)
        e = q[(i + 1) % towers]; L = np.linalg.norm(e - p); n = max(1, round((L - 13) / 24)); d = (e - p) / L; w = (L - 11) / n
        for k in range(n):
            m = p + d * (5.5 + (k + .5) * w)
            if min(np.hypot(*(roads - (m + d * o)).T).min() for o in (-w / 2, 0, w / 2)) < 6.5 or np.hypot(*(roads - m).T).min() < gap or R.random() < gone * .5:
                continue
            put(place, "wall_b" if R.random() < gone * 1.6 else "wall_a", *m, np.arctan2(-d[1], d[0]), w / 24.5, room=8, sink=.4)


def flag(place, n, rad):
    for i in range(n):
        x, z = C[place] + R.normal(0, rad, 2)
        if clear(x, z, 1.5, 3):
            put(place, "banner", x, z, R.uniform(0, 6), R.uniform(.9, 1.3), room=.5)


toward = lambda a, b: np.arctan2(b[0] - a[0], b[1] - a[1])
ring("basetone", 84, 7, gone=.45); village("basetone", 11, 62); flag("basetone", 7, 34)
ring("norelis", 92, 6, gone=.3); village("norelis", 11, 66); flag("norelis", 5, 36)
# Fristown: windmills along its highest edge, houses on the terraces
c = C["fristown"]; q = [(float(at(c[0] + x, c[1] + z)[0]) - .10 * np.hypot(x, z), x, z) for x in range(-125, 126, 9) for z in range(-125, 126, 9) if np.hypot(x, z) < 128 and at(c[0] + x, c[1] + z, slope)[0] < .35]
for h, x, z in sorted(q, reverse=True):
    if sum(k.endswith("windmill") * len(p) for k, p in props.items()) < 5 and clear(c[0] + x, c[1] + z, 36):
        put("fristown", "windmill", c[0] + x, c[1] + z, toward((x, z), (260, 420)) + R.normal(0, .3), R.uniform(1.0, 1.35), room=12, sink=.6)
village("fristown", 26, 128, 16, .42); flag("fristown", 6, 60)
p = curve(ROADS["fristown"], 4); i = np.argmin(abs(np.hypot(*(p - c).T) - 135)); put("fristown", "gate", *p[i], toward(p[i], c), 1.1, room=0)
c = C["ironskeep"]; k = c + np.array([22, -44]); put("ironskeep", "keep", *k, .1, 1.15, room=26, sink=1); ring("ironskeep", 100, 8, gone=.12); village("ironskeep", 9, 78, 22); flag("ironskeep", 8, 45)
# the causeway, sheared so its piers stay upright as it climbs
a, b = C["ironskeep"], C["indrel"]; d = (b - a) / np.linalg.norm(b - a); s, e = a + d * 78, b - d * 246; ya, yb = float(at(*s)[0]) + .05, float(at(*e)[0]) + .6; L = np.linalg.norm(e - s); k = L / 297
put("ironskeep", "causeway", *s, 0, room=0, y=ya, m=np.array([[d[0] * k, 0, -d[1] * 1.3], [(yb - ya) / 297, 1, 0], [d[1] * k, 0, d[0] * 1.3]]))
village("port_dirac", 17, 100, 16, .42); c = C["port_dirac"]; put("port_dirac", "chapel", c[0] + 59, c[1] + 37, 1.2, 1.0, room=26, sink=.6)
for i in range(5):
    x, z = c[0] - 30 + 6 * i, c[1] - 78 + i * 32; q = np.array([(at(x - t, z)[0], x - t) for t in range(0, 130, 3)]); j = np.argmax(q[:, 0] < 1.2)
    if q[j, 0] < 1.2:
        put("port_dirac", "pier", q[j, 1] + 4, z, -np.pi / 2, 1, y=.4, room=6)
c = C["nomenia"]; put("nomenia", "chapel", c[0] + 14, c[1] - 24, .3, 1.35, room=34, sink=.8); ring("nomenia", 90, 6, gone=.6); village("nomenia", 10, 80, 26)
village("illenwood", 7, 60, 16); flag("illenwood", 3, 25)
c = C["catacombs"]; put("catacombs", "crypt", c[0] - 26, c[1] + 2, np.pi / 2, 1.5, room=22, sink=.4)
for x, z, y in ((10, -44, 0), (6, 48, np.pi)):
    put("catacombs", "arches_b", c[0] + x, c[1] + z, y, .7, room=22, sink=.5)
# the great aqueduct that once carried water to Norelis, seen from the ride
a, b = np.array(from_ride(330, 60)), np.array(from_ride(1010, 520)); d = b - a; L = np.linalg.norm(d); d /= L; n = int(L // 66)
for i in range(n):
    x, z = a + d * (i + .5) * 66
    if R.random() < .20 or np.hypot(*(roads - (x, z)).T).min() < 14:
        continue
    put("plain", "arches_b" if R.random() < .45 else "arches_a", x, z, np.arctan2(-d[1], d[0]), 1.65, room=16, y=float(at(a[0] + d[0] * (i + .5) * 66, a[1] + d[1] * (i + .5) * 66)[0]) - 1.0)
land = nd.minimum_filter(H, 25) > 3; peak = (H == nd.maximum_filter(H, 61)) & land & (nd.minimum_filter(H, 5) > H - 5); py, px = np.where(peak); m = 0
for i in R.permutation(len(py)):
    x, z = (px[i] + .5 - N / 2) * CELL, (py[i] + .5 - N / 2) * CELL; q = to_ride(x, z)
    if m < 26 and clear(x, z, 60, 20) and np.hypot(q[0], q[1] - 60) > 260 and min(np.hypot(*(p - (x, z))) for p in C.values()) > 260:
        put("plain", ("tower_a", "tower_b", "windmill", "arches_b", "tower_b")[m % 5], x, z, R.uniform(0, 6), R.uniform(1.0, 1.4), room=14, sink=1); m += 1
for i in range(0, len(roads), 26):
    d = roads[min(i + 1, len(roads) - 1)] - roads[i]; d = d / max(np.linalg.norm(d), .1); q = roads[i] + np.array([-d[1], d[0]]) * R.choice([-1, 1]) * R.uniform(14, 30); w = to_ride(*q)
    if clear(*q, 12, 6) and at(*q, slope)[0] < .4 and not (-100 < w[0] < 90 and -100 < w[1] < 260):
        put("plain", R.choice(["house_c", "wall_b", "tower_b", "banner", "arches_b", "house_f"]), *q, np.arctan2(-d[1], d[0]) + R.normal(0, .2), R.uniform(.85, 1.05), room=14, sink=.5)

# ---------------------------------------------------------------- water that stands: the swamp by Basetone, and ponds
gi, gj = np.meshgrid((np.arange(N) + .5 - N / 2) * CELL, (np.arange(N) + .5 - N / 2) * CELL, indexing="ij"); Z = np.random.default_rng(77); waters = []


def bank(h, y, s, r):
    """Raises the ground round a water, so that its own shore holds it in: s is 1 at the waterline, r metres to a unit."""
    up = np.clip((s - .97) / .13, 0, 1); up = up * up * (3 - 2 * up); top = y + .34 - np.maximum((s - 1.0) * r - np.maximum(8, r * .3), 0) * .20
    return np.where(s > .97, np.maximum(h, h + (top - h) * up), h)


SWAMP = dict(x=-212.0, z=672.0, rx=88.0, rz=54.0, y=49.6, pool=9.0, shore=27.0)
wob = nd.gaussian_filter(np.random.default_rng(5).normal(0, 1, (N // 8, N // 8)), 1.6); wob = nd.zoom(wob / wob.std(), 8, order=3)[:N, :N]; fine = np.random.default_rng(6).normal(0, 1, (N, N)); fine = nd.gaussian_filter(fine, 2.1); fine /= fine.std()
w_ = np.hypot((gj - SWAMP["x"]) / SWAMP["rx"], (gi - SWAMP["z"]) / SWAMP["rz"]) + wob * .07; mud = np.clip((1.45 - w_) / .45, 0, 1); mud = mud * mud * (3 - 2 * mud)  # 1 inside the bog
bog = SWAMP["y"] - .22 + fine * .42 + wob * .12; c = np.hypot(gj - SWAMP["x"], gi - SWAMP["z"]); a = np.clip((SWAMP["shore"] + 5 - c) / 9, 0, 1); bog = bog * (1 - a) + (SWAMP["y"] - .16 + fine * .05) * a  # round the pool one can stand
bog = np.where(c < SWAMP["pool"] - 1.7, np.minimum(bog, SWAMP["y"] - .16 - np.clip(SWAMP["pool"] - 1.7 - c, 0, 9) * .80), bog); H = np.where(mud > 0, H * (1 - mud) + bog * mud, H); H = bank(H, SWAMP["y"], np.maximum(w_, np.hypot((gj - SWAMP["x"]) / SWAMP["rx"], (gi - SWAMP["z"]) / SWAMP["rz"]) * .985), 62.0).astype(np.float32)
G[..., 0] = np.maximum(G[..., 0], mud * .33); G[..., 1] *= 1 - mud; G[..., 2] *= 1 - mud * .45
waters.append([SWAMP["x"], SWAMP["y"], SWAMP["z"], SWAMP["rx"] * 1.16, SWAMP["rz"] * 1.16, 1.0]); near_swamp = lambda x, z: np.hypot((x - SWAMP["x"]) / SWAMP["rx"], (z - SWAMP["z"]) / SWAMP["rz"])
props = {k: [m for m in p if near_swamp(m[3], m[11]) > 1.25] for k, p in props.items()}
flat = nd.maximum_filter(H, 13) - nd.minimum_filter(H, 13); taken_ = np.array(taken); cand = Z.uniform(-1500, 1500, (9000, 2)); water_at = []
for x, z in cand:
    if len(water_at) >= 34:
        break
    r = Z.uniform(9, 21); i, j = int(z / CELL + N / 2), int(x / CELL + N / 2)
    if flat[i, j] > 3.0 or H[i, j] < 8 or G[i, j, 1] > .5 or near_swamp(x, z) < 1.9 or np.hypot(roads[:, 0] - x, roads[:, 1] - z).min() < r * 1.35 + 5 or (np.hypot(taken_[:, 0] - x, taken_[:, 1] - z) < taken_[:, 2] + r * 1.4 + 3).any() or any(np.hypot(a - x, b - z) < 110 for a, b, *_ in water_at) or abs(to_ride(x, z)[0]) < 60 and to_ride(x, z)[1] < 300:
        continue
    k = int(r * 1.7 / CELL) + 2; w = np.s_[i - k:i + k + 1, j - k:j + k + 1]; d = np.hypot(gj[w] - x, gi[w] - z) / r + wob[w] * .10 + fine[w] * .04; rim = H[w][(d > .95) & (d < 1.25)]
    if not len(rim) or rim.max() - rim.min() > 2.2:
        continue
    y = float(rim.min()) - .12; H[w] = np.where(d < 1, np.minimum(H[w], y + .05 - (1 - d) * 1.9), H[w] * np.clip((d - 1) / .5, 0, 1) + np.minimum(H[w], y + .06 + (d - 1) * 2.2) * (1 - np.clip((d - 1) / .5, 0, 1))); H[w] = bank(H[w], y, np.maximum(d, np.hypot(gj[w] - x, gi[w] - z) / r * .965), r); s = np.clip((1.3 - d) / .4, 0, 1); G[w + (0,)] = np.maximum(G[w + (0,)], s * .4); G[w + (1,)] *= 1 - s
    waters.append([x, y, z, r * 1.18, r * 1.18, 0.0]); water_at.append((x, z, r, y)); taken.append((x, z, r * 1.15))
taken.append((SWAMP["x"], SWAMP["z"], 92))

# ---------------------------------------------------------------- level ground under the buildings
raw = H.copy()
for px, pz, rad, y in pads:
    k = int((rad + 40) / CELL); i, j = int(pz / CELL + N / 2), int(px / CELL + N / 2); w = np.s_[max(i - k, 0):i + k + 1, max(j - k, 0):j + k + 1]; d = np.hypot(gj[w] - px, gi[w] - pz) - rad
    H[w] = np.minimum(np.maximum(H[w], y - np.maximum(d, 0) * .62), y + np.maximum(d, 0) * .62); G[w + (0,)] = np.maximum(G[w + (0,)], np.clip((2.5 - d) / 5, 0, 1) * .42)
m = np.ones((N, N), bool); q = np.concatenate([curve(p, 1.2) for k, p in ROADS.items() if k != "causeway"]); m[np.clip((q[:, 1] / CELL + N / 2).astype(int), 0, N - 1), np.clip((q[:, 0] / CELL + N / 2).astype(int), 0, N - 1)] = False
k = np.clip((nd.distance_transform_edt(m) * CELL - 3.5) / 8, 0, 1).astype(np.float32); k = k * k * (3 - 2 * k); H = raw + (H - raw) * k  # the roads keep their own slope
for x, y, z, a, b, _ in waters:  # no water may stand higher than the land at its rim
    e = np.hypot((gj - x) / a, (gi - z) / b); over = (e > .97) & (e < 1.03) & (H < y - .02)
    if over.any():
        print("water at %d, %d runs over its bank at %d places, by %.2f m" % (x, z, over.sum(), float((y - H[over]).max())), [(int(gj[q]), int(gi[q])) for q in map(tuple, np.argwhere(over)[:3])], [tuple(round(float(v), 1) for v in q) for q in pads if np.hypot(q[0] - x, q[1] - z) < a + q[2] + 25])
H.astype("<f4").tofile(OUT / "height.bin"); gx, gz, nor = slopes(H, CELL); slope = np.hypot(gx, gz); nor.tofile(OUT / "normal.bin")
far = np.fromfile(OUT / "far.bin", "<f4").reshape(512, 512); slopes(far, 80.0)[2].tofile(OUT / "far_normal.bin")
sun = nd.gaussian_filter(shade(H, *SUN, CELL), .7); (np.concatenate([G, sun[..., None]], -1) * 255).astype(np.uint8).tofile(OUT / "ground.bin")
out = []  # lowest and highest ground of every square, from the whole land down to 160 m
for lv in range(6):
    k = N >> lv; q = H.reshape(1 << lv, k, 1 << lv, k); out.append(np.stack([q.min((1, 3)), q.max((1, 3))], -1).reshape(-1))
np.concatenate(out).astype("<f4").tofile(OUT / "bounds.bin")

# ---------------------------------------------------------------- small things, seen only from close by
small, Q = {}, np.random.default_rng(23)


def lay(piece, x, z, yaw, s=1.0, sink=.04, tilt=True, check=0.0):
    if check and (any((x - a) ** 2 + (z - b) ** 2 < (c - 3 + check) ** 2 for a, b, c in taken) or np.hypot(roads[:, 0] - x, roads[:, 1] - z).min() < 3.2):
        return False
    y = float(at(x, z)[0]) - sink; up = np.array([-float(at(x, z, gx)[0]), 1, -float(at(x, z, gz)[0])]) if tilt else np.array([0, 1.0, 0]); up /= np.linalg.norm(up); f = np.array([np.sin(yaw), 0, np.cos(yaw)]); f = f - up * (f @ up); f /= np.linalg.norm(f); r = np.cross(up, f)
    small.setdefault(piece, []).append([round(float(q), 3) for q in (np.stack([r, up, f], 1) * s).reshape(-1)] + [round(float(q), 3) for q in (x, y, z)]); return True


SIZE = dict(house_a=(6, 3.75), house_b=(6.5, 4.5), house_c=(5.5, 3.75), house_d=(2.7, 2.5), house_e=(4.5, 3.25), house_f=(8.5, 3.5)); houses = [(k.split("/")[0], k.split("/")[1], m) for k, q in props.items() if "/house_" in k for m in q]
for place, piece, m in houses:  # what stands against the walls: never in front of the door
    X, F = np.array([m[0], m[8]]), np.array([m[2], m[10]]); o = np.array([m[3], m[11]]); hx, hz = SIZE[piece]; yaw = np.arctan2(m[2], m[10])
    for side in Q.permutation(5)[:Q.integers(2, 5)]:
        u = Q.uniform(-.7, .7); p, t = [(o - F * (hz + .9) + X * hx * u, yaw + np.pi), (o + X * (hx + .9) + F * hz * u, yaw + np.pi / 2), (o - X * (hx + .9) + F * hz * u, yaw - np.pi / 2), (o + F * (hz + (3.4 if piece == "house_e" else 1.0)) + X * hx * .72, yaw), (o - F * (hz + 1.0) - X * hx * .6, yaw + np.pi)][side]
        lay(Q.choice(["barrels", "crates", "pile", "pile", "crates", "barrels"]), *p, t + Q.normal(0, .15), Q.uniform(.9, 1.08))
    if Q.random() < .55:
        a = Q.uniform(0, 6); q = o + np.array([np.cos(a), np.sin(a)]) * (hx + Q.uniform(4, 7)); lay("cart", *q, Q.uniform(0, 6), check=2.5)
    if Q.random() < .7 and place != "ironskeep":  # a garden fence, half gone
        a = Q.uniform(0, 6); d = np.array([np.cos(a), np.sin(a)]); s = np.array([-d[1], d[0]]); q = o + d * (hx + 5)
        for i in range(-2, 3):
            if Q.random() < .75:
                lay("fence", *(q + s * i * 6.1), np.arctan2(d[0], d[1]), check=.5)
grim = lambda x, z: float(np.clip(1.25 - np.hypot(x - C["indrel"][0], z - C["indrel"][1]) / 1500, 0, 1))  # how near Indrel
for i in range(0, len(roads), 5):
    d = roads[min(i + 1, len(roads) - 1)] - roads[i]; L = np.linalg.norm(d)
    if L > 8 or L < .1:
        continue
    d /= L; s = Q.choice([-1, 1]); q = roads[i] + np.array([-d[1], d[0]]) * s * Q.uniform(4.6, 7.5); face = np.arctan2(roads[i][0] - q[0], roads[i][1] - q[1]); t = Q.random(); w = to_ride(*q)
    if abs(w[0]) < 60 and w[1] < 135:
        continue
    if t < .05 + .5 * grim(*q) ** 2:
        lay("stakes", *q, face + Q.normal(0, .4), Q.uniform(.9, 1.1), .1, False, check=1)
    elif t > .95:
        lay(Q.choice(["shrine", "cart"]), *q, face, check=1.5)
    elif t > .82:
        for j in range(-1, 2):
            lay("fence", *(q + d * j * 6.1), np.arctan2(d[1], -d[0]), check=.5)
for name in ("basetone", "norelis", "fristown", "ironskeep", "port_dirac", "nomenia", "illenwood", "catacombs"):
    c = C[name]; near_ = roads[np.hypot(*(roads - c).T) < PLACES[name]["r"] * 1.15]
    for q in near_[::9]:
        if np.hypot(*(q - c)) > PLACES[name]["r"] * .8 and name != "basetone":
            a = Q.uniform(0, 6); lay("totem", *(q + np.array([np.cos(a), np.sin(a)]) * 6.5), np.arctan2(q[0] - c[0], q[1] - c[1]), 1.0, .1, False, check=1)
    if name in ("basetone", "norelis", "port_dirac", "fristown"):
        lay("well", *(c + np.array([7.5, 5.0])), .4, tilt=False)
    n = dict(basetone=9, nomenia=46, catacombs=60, illenwood=8, norelis=14, fristown=16, port_dirac=12, ironskeep=0)[name]; g = c + np.array(dict(catacombs=(8, 30), nomenia=(20, 24)).get(name, (PLACES[name]["r"] * .75, -PLACES[name]["r"] * .4)))
    for i in range(n):
        q = g + np.array([(i % 8) * 2.6 + Q.normal(0, .25), (i // 8) * 3.4 + Q.normal(0, .3)]) - [9, 8]
        lay("grave_a" if Q.random() < .5 else "grave_b", *q, Q.normal(0, .12), Q.uniform(.85, 1.15), check=.6)
for a, b in (("crossing", -1), ("fristown", -1), ("north", -1), ("catacombs", 0)):
    q = curve(ROADS[a], 4)[b]; lay("signpost", q[0] + 4.4, q[1] - 3.8, Q.uniform(0, 6), tilt=False)
n = 60000; x, z = Q.uniform(-N * CELL / 2 + 30, N * CELL / 2 - 30, (2, n)); s, h = at(x, z, slope), at(x, z); rough = at(x, z, np.clip(nd.gaussian_filter(slope, 6), 0, 1)); keep = (Q.random(n) < .012 + .19 * np.clip((rough - .16) * 2, 0, 1)) & (s < .85) & (h > .5); q0, q1 = to_ride(x, z); keep &= ~((q0 > -98) & (q0 < 40) & (q1 > -100) & (q1 < 215)); m = 0
for a, b in zip(x[keep], z[keep]):
    k = Q.random() ** 3 * 1.9 + .35; m += lay("boulder_" + Q.choice(["a", "b", "c"]), a, b, Q.uniform(0, 6), k, k * .35, check=k + 1.5)

# ---------------------------------------------------------------- the dead: along every road, over the fields, and thickest in Basetone
# dice of their own, so that nothing laid down before moves
Q = np.random.default_rng(404); fires, flies, crows = [], [], []; made = np.array([(a, b, c) for a, b, c in taken] + [(q[9], q[11], 1.5) for p in small.values() for q in p])
new = []; bs = C["basetone"]; KEEP = [(bs[0] - 7, bs[1] + 9.6, 4.2), (bs[0] - 10, bs[1] + 8, 2), (bs[0] + 9, bs[1] - 9, 2), (bs[0] + 1, bs[1] - 7, 4), (bs[0] + 12, bs[1] + 4, 2), (bs[0] - 4, bs[1] - 20, 3)]  # what tools do not know the level puts there
PILLARS = [(bs[0] - 62.0, bs[1] - 40.0), (bs[0] + 64.0, bs[1] - 60.0), (bs[0] - 68.0, bs[1] + 66.0), (SWAMP["x"] - 34.0, SWAMP["z"] - 12.0)]
KEEP += [(x, z, 8.0) for x, z in PILLARS]; KEEP += [(C[n][0] + a, C[n][1] + b, 14.0) for n in C if n not in ("basetone", "indrel") for a, b in ((0, 0),)]


from scipy.spatial import cKDTree
road_tree, made_tree, new_by = cKDTree(roads), cKDTree(made[:, :2]), {}


def crowded(x, z, room, wet):
    if any((x - a) ** 2 + (z - b) ** 2 < (c + room) ** 2 for a, b, c in KEEP):
        return True
    p, q = int(x // 12), int(z // 12)
    if any((x - a) ** 2 + (z - b) ** 2 < (c + room) ** 2 for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b, c in new_by.get((p + i, q + j), ())):
        return True
    return not wet and any((made[k, 0] - x) ** 2 + (made[k, 1] - z) ** 2 < (max(made[k, 2] - 3, .8) + room * .8) ** 2 for k in made_tree.query_ball_point((x, z), 100))


def drop(piece, x, z, yaw=None, room=1.0, s=1.0, road=3.4, tilt=True, sink=.05, wet=False):
    """Lays one of the new pieces where nothing stands. Returns its place, or None."""
    h = float(at(x, z)[0])
    if h < 2.5 or road_tree.query((x, z))[0] < road or at(x, z, slope)[0] > .55 or crowded(x, z, room, wet):
        return None
    lay(piece, x, z, Q.uniform(0, 6.3) if yaw is None else yaw, s, sink, tilt); new.append((x, z, room)); new_by.setdefault((int(x // 12), int(z // 12)), []).append(new[-1])
    if not wet and piece not in ("log", "stump", "bones") and not piece.startswith("tall_oak"):  # trampled round it, so that the grass does not hide it
        i, j = int(z / CELL + N / 2), int(x / CELL + N / 2); k = 1 if room < 2 else 2; G[i - k:i + k + 1, j - k:j + k + 1, 0] = np.maximum(G[i - k:i + k + 1, j - k:j + k + 1, 0], .30)
    return x, h, z


pick = lambda *names: str(Q.choice(names)); LYING = ("dead_a", "dead_b", "dead_c", "dead_d", "dead_a", "dead_b", "scraps"); BURNT = ("dead_e", "dead_f")


def about(x, z, r):
    a = Q.uniform(0, 6.3); d = r * Q.uniform(.5, 1.0); return x + np.cos(a) * d, z + np.sin(a) * d


def scatter(names, x, z, r, n, room=.8, **more):
    return [q for q in (drop(pick(*names), *about(x, z, r), room=room, **more) for _ in range(n)) if q]


def burn(q, size):
    if q:
        fires.append([round(q[0], 2), round(float(at(q[0], q[2])[0]), 2), round(q[2], 2), size]); i, j = int(q[2] / CELL + N / 2), int(q[0] / CELL + N / 2); G[i - 2:i + 3, j - 2:j + 3, 2] *= .45


def rot(q, k=1.0):
    if q:
        flies.append([round(q[0], 2), round(q[1], 2), round(q[2], 2), k])


def scene(kind, x, z, face, road=3.4):
    """One of the things that happened here."""
    if kind == "gallows":
        q = drop("tall_gallows", x, z, face + Q.normal(0, .3), 2.6, tilt=False, road=road); q and scatter(LYING, x, z, 4, 1)
    elif kind == "gibbet":
        q = drop("tall_gibbet", x, z, face + Q.normal(0, .4), 2.2, tilt=False, road=road); q and scatter(("skulls", "bones"), x, z, 4, 1)
    elif kind == "spikes":
        q = drop("tall_impaled_b", x, z, face, 4.0, tilt=False, road=road) or drop("tall_impaled_a", x, z, face, 1.0, tilt=False, road=road); q and rot(q, .7)
    elif kind == "spike":
        q = drop("tall_impaled_a", x, z, face, 1.2, tilt=False, road=road)
    elif kind == "pyre":
        q = drop("tall_pyre", x, z, None, 2.6, tilt=False, road=road); burn(q, 1.6); q and scatter(BURNT, x, z, 4.5, 3)
    elif kind == "heap":
        q = drop("heap", x, z, None, 2.8, Q.uniform(.9, 1.25), tilt=False, road=road); rot(q, 1.4); q and scatter(LYING, x, z, 5, 3)
    elif kind == "ash":
        q = drop("heap_black", x, z, None, 2.6, tilt=False, road=road); burn(q, 1.3); q and scatter(BURNT, x, z, 5, 2)
    elif kind == "wreck":
        q = drop("wreck", x, z, face + Q.normal(0, .5), 2.8, road=road); q and scatter(LYING, x, z, 5.5, 3); rot(q, .6)
    elif kind == "shell":
        q = drop(pick("tall_shell_a", "tall_shell_b"), x, z, face, 6.5, tilt=False, sink=.12, road=road + 5); q and (scatter(BURNT + LYING, x, z, 9, 4), Q.random() < .6 and burn((x + Q.normal(0, 2), 0, z + Q.normal(0, 1.5)), Q.uniform(1.4, 2.4)))
    elif kind == "oak":
        q = drop("tall_oak_a", x, z, None, 3.2, Q.uniform(.9, 1.2), tilt=False, road=road + 2, sink=.2); q and scatter(LYING + ("skulls",), x, z, 5, 2); q and crows.append([round(q[0], 1), round(q[1] + 15, 1), round(q[2], 1), 16])
    elif kind == "trees":
        q = drop(pick("tall_oak_b", "tall_oak_c"), x, z, None, 2.0, Q.uniform(.8, 1.3), tilt=False, road=road + 1, sink=.2); q and (scatter(("tall_oak_c", "stump", "log", "tall_oak_b"), x, z, 13, 4, 1.6), scatter(LYING, x, z, 8, 1))
    elif kind == "bones":
        q = drop("bones", x, z, None, 1.8, Q.uniform(.9, 2.6), road=road, sink=.12); q and scatter(("skulls", "scraps"), x, z, 5, 1)
    elif kind == "fallen":
        q = drop(pick(*LYING), x, z, None, .9, road=road); q and scatter(LYING, x, z, 5, Q.integers(1, 5)); Q.random() < .22 and rot(q, .5)
    elif kind == "strung":
        q = drop("strung", x, z, face, 1.3, tilt=False, road=road)
    elif kind == "ruin":
        q = drop("ruin_pile", x, z, None, 1.8, Q.uniform(.9, 1.4), road=road); q and scatter(("ruin_pile", "stump") + LYING, x, z, 7, 3)
    return q


ROADSIDE = ["fallen"] * 9 + ["spikes"] * 4 + ["spike"] * 4 + ["gibbet"] * 4 + ["gallows"] * 3 + ["wreck"] * 4 + ["pyre"] * 3 + ["heap"] * 3 + ["ash"] * 2 + ["oak"] * 3 + ["bones"] * 3 + ["strung"] * 2 + ["ruin"] * 2 + ["shell"] * 2
FIELD = ["trees"] * 12 + ["fallen"] * 6 + ["bones"] * 5 + ["shell"] * 4 + ["ruin"] * 4 + ["oak"] * 4 + ["heap"] * 2 + ["pyre"] * 2 + ["spikes"] * 2 + ["wreck"] * 2
i = 0
while i < len(roads) - 1:
    d = roads[i + 1] - roads[i]; L = np.linalg.norm(d)
    if .1 < L < 8:
        d /= L; s = Q.choice([-1, 1]); w = to_ride(*roads[i])
        if not (abs(w[0]) < 7 and w[1] < 40):  # the wagon turns there
            for t in range(4):
                q = roads[i] + np.array([-d[1], d[0]]) * s * Q.uniform(4.5, 12); face = np.arctan2(roads[i][0] - q[0], roads[i][1] - q[1])
                if scene(str(Q.choice(ROADSIDE)), *q, face):
                    break
            q = roads[i] + np.array([-d[1], d[0]]) * -s * Q.uniform(4, 16); Q.random() < .5 and scene(str(Q.choice(["fallen", "trees", "fallen", "spike"])), *q, 0.0)
    i += int(Q.integers(3, 6))
g = 34.0  # over the land, one to a square
for a in np.arange(-1560, 1560, g):
    for b in np.arange(-1560, 1560, g):
        x, z = a + Q.uniform(0, g), b + Q.uniform(0, g); w = to_ride(x, z)
        if at(x, z)[0] > 5 and at(x, z, G[..., 1])[0] < .6 and at(x, z, slope)[0] < .4 and not (abs(w[0]) < 9 and w[1] < 135) and near_swamp(x, z) > 1.2:
            scene(str(Q.choice(FIELD)), x, z, Q.uniform(0, 6.3))
for a in np.arange(-1560, 1560, 25.0):  # and between them those who only lay down
    for b in np.arange(-1560, 1560, 25.0):
        x, z = a + Q.uniform(0, 25), b + Q.uniform(0, 25); w = to_ride(x, z)
        if Q.random() < .45 and at(x, z)[0] > 5 and at(x, z, slope)[0] < .4 and not (abs(w[0]) < 9 and w[1] < 135) and near_swamp(x, z) > 1.2:
            scene(str(Q.choice(["fallen"] * 6 + ["bones", "spike", "spike", "strung"])), x, z, Q.uniform(0, 6.3))
for n in C:  # every town was sacked
    if n in ("indrel", "basetone"):
        continue
    for k in range(int(PLACES[n]["r"] / 4)):
        scene(str(Q.choice(["fallen", "fallen", "heap", "spike", "pyre", "ruin", "gibbet", "ash"])), *about(*C[n], PLACES[n]["r"] * 1.05), Q.uniform(0, 6.3))
# Basetone: burned twice over, and still burning
for a, r in ((.5, 46), (1.35, 60), (2.5, 50), (3.5, 58), (4.6, 44), (5.4, 62), (.05, 68)):
    for t in range(8):
        x, z = bs + np.array([np.cos(a + t * .09), np.sin(a + t * .09)]) * (r + t); q = drop(pick("tall_shell_a", "tall_shell_b"), x, z, np.arctan2(bs[0] - x, bs[1] - z), 6.5, tilt=False, sink=.12, road=7)
        if q:
            burn(q, 2.4); scatter(BURNT + LYING, x, z, 9, 4); break
for kind, n, r0, r1 in (("heap", 8, 11, 56), ("pyre", 6, 14, 62), ("spikes", 9, 12, 78), ("gallows", 6, 12, 62), ("gibbet", 5, 12, 70), ("ash", 6, 12, 60), ("strung", 6, 10, 60), ("fallen", 60, 6, 84), ("ruin", 14, 12, 78), ("oak", 3, 28, 80), ("wreck", 3, 14, 70)):
    got = 0
    for t in range(n * 14):
        a = Q.uniform(0, 6.3); r = Q.uniform(r0, r1); x, z = bs + np.array([np.cos(a), np.sin(a)]) * r; got += bool(scene(kind, x, z, np.arctan2(bs[0] - x, bs[1] - z), 3.0))
        if got >= n:
            break
for k, m in [(k, m) for k, p in props.items() if k.startswith("basetone/house") for m in p]:  # its houses smoulder at one corner
    o, X, F = np.array([m[3], m[11]]), np.array([m[0], m[8]]), np.array([m[2], m[10]]); hx, hz = SIZE[k.split("/")[1]]; q = o - F * (hz + .5) + X * hx * Q.uniform(-.7, .7); burn((q[0], 0, q[1]), Q.uniform(1.6, 2.6))
for kind in ("spikes", "spikes", "oak", "gallows", "heap", "spikes"):  # and the way to the swamp is marked
    for t in range(30):
        k = Q.uniform(.55, .85); x, z = bs + (np.array([SWAMP["x"], SWAMP["z"]]) - bs) * k + Q.normal(0, 9, 2)
        if scene(kind, x, z, np.arctan2(bs[0] - x, bs[1] - z)):
            break
crows += [[float(bs[0]), float(at(*bs)[0]) + 34, float(bs[1]), 60], [SWAMP["x"], SWAMP["y"] + 26, SWAMP["z"], 34]]
# the swamp: growth on its hummocks, the drowned in its shallows, nothing in the ring where the fight will be
for names, n, room in ((("tall_cypress_a", "tall_cypress_b"), 260, 2.6), (("knees",), 150, 1.4), (("reeds",), 1100, .55), (("log", "stump"), 60, 1.6), (LYING, 90, .9), (("snakepole",), 18, 1.0), (("bones",), 10, 2.0), (("tall_impaled_a",), 14, 1.0)):
    for t in range(n):
        a = Q.uniform(0, 6.3); d = Q.uniform(.40, 1.22) ** .8 if names[0] != "reeds" else Q.uniform(.35, 1.35); x, z = SWAMP["x"] + np.cos(a) * d * SWAMP["rx"], SWAMP["z"] + np.sin(a) * d * SWAMP["rz"]; h = float(at(x, z)[0]) - SWAMP["y"]; c_ = np.hypot(x - SWAMP["x"], z - SWAMP["z"])
        if c_ < SWAMP["shore"] + 3 or h > 1.6 or names[0].startswith("tall_cyp") and h > 1.2 or np.hypot(x - (SWAMP["x"] - 60), z - (SWAMP["z"] - 22)) < 13 and names[0] != "reeds":
            continue
        drop(pick(*names), x, z, room=room, s=Q.uniform(.85, 1.25), tilt=False, wet=True, sink=.05 if h > -.2 else .15)
for t in range(16):  # what floats in the ring
    a = t * .39 + Q.normal(0, .1); d = Q.uniform(13, 26); drop(pick("dead_a", "dead_b", "scraps", "dead_c", "skulls"), SWAMP["x"] + np.cos(a) * d, SWAMP["z"] + np.sin(a) * d, room=.9, tilt=False, wet=True, sink=-.03)
for x, z, r, y in water_at:  # reeds round every pond, and something in it
    for t in range(int(r * 1.6)):
        a = Q.uniform(0, 6.3); d = r * Q.uniform(.78, 1.12); drop("reeds", x + np.cos(a) * d, z + np.sin(a) * d, room=.6, s=Q.uniform(.7, 1.1), tilt=False, wet=True)
    for t in range(4):
        a = Q.uniform(0, 6.3); drop(pick("knees", "tall_cypress_b", "log", "dead_a", "dead_b"), x + np.cos(a) * r * .85, z + np.sin(a) * r * .85, room=1.4, tilt=False, wet=True)
rot((SWAMP["x"] - 40, SWAMP["y"], SWAMP["z"] - 20), 1.5); rot((SWAMP["x"] + 30, SWAMP["y"], SWAMP["z"] + 14), 1.5)
for k, q in small.items():
    q = np.array(q); up = q[:, 10] - at(q[:, 9], q[:, 11])
    if up.max() > .3:
        print(k, "hangs in the air at", int((up > .3).sum()), "places, by", round(float(up.max()), 2), "m")
print(len(new), "dead things,", len(fires), "black fires,", len(flies), "swarms,", len(waters), "waters")
taken += [(a, b, c + 1.0) for a, b, c in new]
taken += [(q[9], q[11], 1.2) for k, p in small.items() if not k.startswith("grave") for q in p]

# ---------------------------------------------------------------- woods
n = 330000; x, z = R.uniform(-N * CELL / 2 + 20, N * CELL / 2 - 20, (2, n)); w = at(x, z, G[..., 1]); h = at(x, z); s = at(x, z, slope); dirt = at(x, z, G[..., 0]); q0, q1 = to_ride(x, z)
keep = (R.random(n) < np.clip(w * .62 + .016, 0, 1)) & (s < 1.05) & (h > 5) & (dirt < .22) & (near_swamp(x, z) > 1.25) & ~((q0 > -110) & (q0 < 40) & (q1 > -110) & (q1 < 262))
busy = np.zeros((N, N), bool)
for a, b, c in taken:
    i, j, k = int(b / CELL + N / 2), int(a / CELL + N / 2), int((c + 2) / CELL) + 1; busy[max(i - k, 0):i + k + 1, max(j - k, 0):j + k + 1] = True
keep &= ~busy[np.clip((z / CELL + N / 2).astype(int), 0, N - 1), np.clip((x / CELL + N / 2).astype(int), 0, N - 1)]
c = C["indrel"]; keep &= ~((np.abs(x - c[0]) < 360) & (np.abs(z - c[1]) < 310) & (h > 60)); x, z, h, w = x[keep], z[keep], h[keep], w[keep]; n = len(x)
grove = nd.gaussian_filter(R.normal(0, 1, (128, 128)), 3); grove /= grove.std(); g = nd.map_coordinates(grove, [z / 40 + 64, x / 40 + 64], order=1, mode="nearest") + R.normal(0, .45, n)
kind = np.where(g > .1, 0, 1); dying = np.clip((900 - np.hypot(x - c[0], z - c[1])) / 900, 0, 1); kind = np.where(R.random(n) < np.where(kind == 0, .62, .30) + .75 * dying, 2, kind)  # nearer Indrel the woods are dead
a = R.uniform(0, 2 * np.pi, n); s = R.uniform(.7, 1.35, n) * np.where(w < .1, .85, 1.0); sy = s * R.uniform(.85, 1.2, n); ca, sa = np.cos(a) * s, np.sin(a) * s; O = np.zeros(n); t = R.random(n)
buf = np.stack([ca, O, sa, x, O, sy, O, h - .2, -sa, O, ca, z, t, R.random(n), O, O + 1], 1).astype("<f4")
# sorted by squares of 256 m (the far pictures), and inside them by squares of 64 m (the trees themselves)
key = (((z // 256 + 10).astype(int) * 100 + (x // 256 + 10).astype(int)) * 10 + kind) * 16 + (z // 64).astype(int) % 4 * 4 + (x // 64).astype(int) % 4; order = np.argsort(key, kind="stable"); buf = buf[order]; key = key[order]; buf.tofile(OUT / "trees.bin")
groups, close = ([[int(v // d % 10), int(a), int(b)] for v, a, b in zip(*np.unique(key // e, return_index=True, return_counts=True))] for d, e in ((1, 16), (16, 1)))
small = {k: [m[:3] + [m[9]] + m[3:6] + [m[10]] + m[6:9] + [m[11]] for m in q] for k, q in small.items()}
print("small things", {k: len(q) for k, q in small.items()})
(np.concatenate([G, sun[..., None]], -1) * 255).astype(np.uint8).tofile(OUT / "ground.bin")  # again: the fires have scorched it
json.dump(dict(fires=fires, flies=flies, crows=crows, waters=waters, swamp=SWAMP, pillars=[[float(x), float(at(x, z)[0]), float(z)] for x, z in PILLARS], props=props, small=small, trees=groups, near_trees=close, indrel=[*map(float, C["indrel"]), 270.0, 2.1]), open(OUT / "dress.json", "w"))
print(f"{n} trees in {len(groups)} groups, {sum(map(len, props.values()))} buildings: " + ", ".join(f"{k} {len(p)}" for k, p in props.items() if k.split('/')[0] in ('fristown', 'port_dirac', 'plain')))
