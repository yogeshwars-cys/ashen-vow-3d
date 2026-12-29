"""Turns the owner's drawing of Atarax into land: heights, roads, rock, woods and the places on it.
python tools/build_atarax.py  ->  assets/map/{ground.png, far.bin, places.json}, art_src/atarax_height.npy, docs/map/atarax_relief.jpg"""
import json, sys
from pathlib import Path
import numpy as np
from numba import njit, prange
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

sys.path.insert(0, str(Path(__file__).parent))
from atarax_plan import *

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/map"; OUT.mkdir(exist_ok=True)


@njit(fastmath=True)
def _hash(i, j, s):
    n = (i * 374761393 + j * 668265263 + s * 974711) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777215.0


@njit(parallel=True, fastmath=True)
def fbm(X, Z, size, octaves, seed, ridged=False, damp=0.0):
    """Rolling noise, about -1..1. `damp` keeps steep places smooth, so ridges stay sharp and slopes run clean."""
    out = np.empty(X.shape, np.float32)
    for a in prange(X.shape[0]):
        for b in range(X.shape[1]):
            x, z = X[a, b] / size, Z[a, b] / size; amp, tot, v, dx, dz = 1.0, 0.0, 0.0, 0.0, 0.0
            for o in range(octaves):
                i, j = int(np.floor(x)), int(np.floor(z)); u, w = x - i, z - j
                su, sw = u * u * u * (u * (u * 6 - 15) + 10), w * w * w * (w * (w * 6 - 15) + 10); du, dw = 30 * u * u * (u * (u - 2) + 1), 30 * w * w * (w * (w - 2) + 1)
                p, q, r, t = _hash(i, j, seed + o), _hash(i + 1, j, seed + o), _hash(i, j + 1, seed + o), _hash(i + 1, j + 1, seed + o)
                n = p + (q - p) * su + (r - p) * sw + (p - q - r + t) * su * sw
                gx, gz = du * ((q - p) + (p - q - r + t) * sw), dw * ((r - p) + (p - q - r + t) * su)
                n = n * 2 - 1
                if ridged:
                    n = 1 - 2 * abs(n)
                dx += gx * 2; dz += gz * 2
                v += amp * n / (1 + damp * (dx * dx + dz * dz)); tot += amp; amp *= .5
                x, z = (x * .8 - z * .6) * 2.03 + 17.3, (x * .6 + z * .8) * 2.03 - 9.1
            out[a, b] = v / tot * 1.6
    return out


@njit(fastmath=True)
def rain(H, soft, drops, seed):
    """Water running downhill: carves gullies, leaves silt below."""
    np.random.seed(seed); n = H.shape[0]
    for k in range(drops):
        x, z = np.random.random() * (n - 4) + 1, np.random.random() * (n - 4) + 1; dx = dz = 0.0; v, w, silt = 1.0, 1.0, 0.0
        for step_ in range(46):
            i, j = int(z), int(x); u, t = x - j, z - i
            a, b, c, d = H[i, j], H[i, j + 1], H[i + 1, j], H[i + 1, j + 1]; h = a * (1 - u) * (1 - t) + b * u * (1 - t) + c * (1 - u) * t + d * u * t
            gx, gz = (b - a) * (1 - t) + (d - c) * t, (c - a) * (1 - u) + (d - b) * u
            dx, dz = dx * .12 - gx * .88, dz * .12 - gz * .88; L = (dx * dx + dz * dz) ** .5
            if L < 1e-5 or h < 1:
                break
            dx /= L; dz /= L; nx, nz = x + dx, z + dz
            if nx < 1 or nz < 1 or nx > n - 3 or nz > n - 3:
                break
            i2, j2 = int(nz), int(nx); u2, t2 = nx - j2, nz - i2
            h2 = H[i2, j2] * (1 - u2) * (1 - t2) + H[i2, j2 + 1] * u2 * (1 - t2) + H[i2 + 1, j2] * (1 - u2) * t2 + H[i2 + 1, j2 + 1] * u2 * t2
            dh = h2 - h; room = max(-dh, .02) * v * w * 5.0
            if silt > room or dh > 0:
                put = min(dh, silt) if dh > 0 else (silt - room) * .25; silt -= put
                H[i, j] += put * (1 - u) * (1 - t); H[i, j + 1] += put * u * (1 - t); H[i + 1, j] += put * (1 - u) * t; H[i + 1, j + 1] += put * u * t
            else:
                cut = min((room - silt) * .28, -dh) * soft[i, j]; silt += cut
                for p in range(-1, 2):
                    for q in range(-1, 2):
                        if 0 <= i + p < n and 0 <= j + q < n:
                            H[i + p, j + q] -= cut * (.28 if p == 0 and q == 0 else (.11 if p == 0 or q == 0 else .07))
            v = min(max(v * v - dh * 3.5, .01) ** .5, 6.0); w *= .965; x, z = nx, nz


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


g = (np.arange(N) + .5 - N / 2) * CELL
Z, X = np.meshgrid(g.astype(np.float32), g.astype(np.float32), indexing="ij")
PX, PZ = X / SCALE + MID[0], Z / SCALE + MID[1]


def field(mask, warp=0.0, seed=0, size=70.0):
    """Signed distance in metres to a shape on the drawing (positive inside), with a natural edge."""
    d = (nd.distance_transform_edt(mask) - nd.distance_transform_edt(~mask)) * SCALE
    d = nd.gaussian_filter(d, .8); qx, qz = PX, PZ
    if warp:
        qx, qz = PX + fbm(X, Z, size, 4, seed) * warp / SCALE, PZ + fbm(X, Z, size, 4, seed + 50) * warp / SCALE
    return nd.map_coordinates(d, [qz + 60, qx + 60], order=1, mode="nearest").astype(np.float32)


def near(path):
    """Distance to a line of world points, and how far along it (0..1) the nearest one is."""
    m = np.ones((N, N), bool); at = np.zeros((N, N), np.float32); P = curve(path, 1.2)
    i, j = np.clip(((P[:, 1] / CELL) + N / 2).astype(int), 0, N - 1), np.clip(((P[:, 0] / CELL) + N / 2).astype(int), 0, N - 1)
    m[i, j] = False; at[i, j] = np.linspace(0, 1, len(P)); d, (a, b) = nd.distance_transform_edt(m, return_indices=True)
    return (d * CELL).astype(np.float32), at[a, b]


def climb(prof, C, ends, most=.38):
    """The same road with no part steeper than `most`, its ends where they were."""
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]); most = max(most, abs(ends[1] - ends[0]) / s[-1] * 1.04); gap = most * np.abs(s[:, None] - s[None])
    prof = np.clip(prof, np.maximum(ends[0] - gap[:, 0], ends[1] - gap[:, -1]), np.minimum(ends[0] + gap[:, 0], ends[1] + gap[:, -1]))
    return nd.gaussian_filter1d(((prof[None] - gap).max(1) + (prof[None] + gap).min(1)) / 2, 5, mode="nearest")


def castle_ground(x, z):
    from sculpt import noise
    r = np.sqrt((x / 128) ** 2 + (z / 84) ** 2); p = (x, 0 * x, z)
    rough = noise(p, .045, 3) * .5 + noise(p, .10, 5) * .3 + noise(p, .23, 9) * .16
    return -1.0 - 62 * (1 - np.exp(-(np.clip(r - .92, 0, None) * 1.9) ** 1.25)) + rough * 13 * step(.9, 1.25, r) + .5 * rough


if __name__ == "__main__":
    # ---------------------------------------------------------------- the drawing
    im = np.pad(np.array(Image.open(ROOT / "docs/map/atarax_drawing.png").convert("RGB")).astype(int), ((60, 60), (60, 60), (0, 0)), constant_values=255)
    solid = nd.binary_opening(nd.binary_fill_holes(im.min(2) < 200), iterations=4); lab, n = nd.label(solid); land = lab == np.argmax(np.bincount(lab.ravel())[1:]) + 1
    grey, n = nd.label(abs(im - 128).max(2) < 14); size = np.bincount(grey.ravel()); mesas = np.zeros_like(land)
    for i in range(1, n + 1):
        yy = np.where(grey == i)[0] - 60
        if 400 < size[i] < 9000 and yy.min() > 340:
            mesas |= nd.binary_dilation(nd.binary_closing(np.pad(grey == i, 0), iterations=5), iterations=2)
    yy, xx = np.mgrid[:im.shape[0], :im.shape[1]] - 60
    port = np.zeros_like(land)
    for t in np.linspace(0, 1, 40):  # Port Dirac needs water: a narrow bay from the coast to its doors
        port |= (xx - mix(112, 189, t)) ** 2 + (yy - mix(160, 178, t)) ** 2 < mix(17, 6.5, t) ** 2
    land &= ~port
    # a spur ties the great mesa to the rock beside the road
    f, r, o = ride_frame()
    for t in np.linspace(0, 1, 50):
        a = np.array(from_ride(75, 10)) / SCALE + MID; b = np.array((372, 452)); c = mix(a, b, t); mesas |= (xx - c[0]) ** 2 + (yy - c[1]) ** 2 < mix(7, 18, t) ** 2
    D = field(land, 22, 5); M = field(mesas, 26, 11, 60)
    side = (510 * (PZ - 700) + 640 * (PX - 130)) / 818.0  # which neighbour: sea to the north-west, other lands to the south-east
    side = side + 34 * fbm(X, Z, 900, 5, 13)
    sea = step(8, -30, side)

    # ---------------------------------------------------------------- the lie of the land
    rx, rs = to_ride(X, Z)
    roll, fine = fbm(X, Z, 520, 7, 1, damp=.25), fbm(X, Z, 90, 5, 2)
    H = 44 + 17 * roll + 3.0 * fine + 26 * step(330, 110, PZ) + 16 * step(430, 620, PX)
    # broken steps of rock across the plains
    q = H / 13.0 + fbm(X, Z, 240, 4, 21) * 1.1; k = np.floor(q); t = q - k
    stepped = (k + step(.32, .52, t) * .82 + t * .18 - fbm(X, Z, 240, 4, 21) * 1.1) * 13.0
    H = mix(H, stepped, step(-.10, .28, fbm(X, Z, 700, 3, 33) + .12))
    # the high ground in the south, which ends at a long lip
    edge = np.interp(PX[0], [0, 150, 205, 262, 288, 301, 314, 331, 352, 420, 520, 660, 900], [470, 452, 444, 428, 414, 415, 428, 445, 449, 462, 478, 470, 470]).astype(np.float32)[None]
    U = (PZ - edge) * SCALE * .82 + fbm(X, Z, 130, 5, 41) * 24 * step(60, 220, np.hypot(rx, rs - 111)) - 4
    upland = LIP + 3 + 15 * roll + 2.4 * fine
    fall = np.where(U > 0, 1, np.exp(-(np.abs(U) / 46) ** 1.15)) * .55 + step(-26, 2, U) * .45
    H = mix(H, upland, fall)
    # table mountains
    tall = 84 + 34 * fbm(X, Z, 480, 3, 51) + 5 * fbm(X, Z, 60, 4, 52)
    ledge = step(-6, 9, M) * .50 + step(20, 34, M + 8 * fbm(X, Z, 50, 3, 53)) * .30 + step(48, 66, M) * .20
    H = H + tall * ledge + 17 * step(-60, 0, M) * (1 - ledge)
    # borders: cliffs over the sea in the west and north, mountains towards Sulden, Quelesia and Helnia
    ridge = fbm(X, Z, 640, 8, 61, True, .35)
    H = H + (1 - sea) * step(170, -260, D) * (175 + 150 * ridge)
    shore = step(-8, 10, D) * .72 + step(10, 60, D) * .28
    H = mix(H, mix(-30, H, shore), sea)

    # Fristown climbs its rock in terraces; Ironskeep and Indrel stand on their own
    def crown(name, rad, wob, seed):
        c = world(PLACES[name]["px"]); return rad - np.hypot(X - c[0], Z - c[1]) + fbm(X, Z, 90, 5, seed) * wob
    c = crown("fristown", 150, 46, 71); w = world(PLACES["fristown"]["px"]); up = (X - w[0]) * .45 - (Z - w[1]) * .9
    ter = 62 + np.clip(up + 70, 0, 170) * .42; k = np.floor(ter / 11); ter = (k + step(.42, .62, ter / 11 - k) * .85 + (ter / 11 - k) * .15) * 11
    H = mix(H, np.maximum(ter + 1.2 * fine, H), step(-8, 14, c))
    c = crown("ironskeep", 138, 34, 72); H = mix(H, 190 + 2 * fine, step(-34, -8, c) * .45 + step(2, 16, c) * .55); H += 26 * step(-150, -30, c) * (c < -20) * step(-30, -60, c)
    w = world(PLACES["indrel"]["px"]); S = 2.1; cx, cz = X - w[0], Z - w[1]
    box = 1 - (np.abs(cx / 335) ** 3.2 + np.abs(cz / 285) ** 3.2) ** (1 / 3.2) + fbm(X, Z, 120, 5, 73) * .10 + fbm(X, Z, 34, 4, 74, True) * .035
    moat = step(-.62, -.16, box); H = mix(H, 14 + 7 * roll + 4 * fine, moat * .92)
    crag = 270 + S * castle_ground(cx / S, cz / S)
    H = mix(H, np.maximum(crag, 60), step(-.10, .015, box) * .42 + step(.0, .06, box) * .58)

    keep = H.copy(); soft = (.55 + .45 * step(.2, -.3, fbm(X, Z, 160, 3, 81))).astype(np.float32); soft *= (1 - .85 * step(.0, .1, box)) * step(4, 40, H)
    H = H.astype(np.float32); rain(H, soft, 900000, 3); H = nd.gaussian_filter(H, .55) * .6 + H * .4
    H = np.clip(H, keep - 16, keep + 7)
    H += 1.5 * fbm(X, Z, 17, 4, 91) * step(.5, 1.4, np.hypot(*np.gradient(H, CELL)))  # crumble on the steep parts

    # ---------------------------------------------------------------- built ground and roads
    dirt = np.zeros_like(H)
    for name, p in PLACES.items():
        if p["y"] is None or name == "indrel":
            continue
        c = world(p["px"]); d = np.hypot(X - c[0], Z - c[1]) + fbm(X, Z, 60, 3, 95) * 9
        H = mix(H, p["y"] + 1.1 * fine, step(p["r"] * (1.45 if name == "ironskeep" else 2.6), p["r"] * .8, d + 26 * fbm(X, Z, 110, 4, 96))); dirt = np.maximum(dirt, step(p["r"], p["r"] * .35, d) * .55)
    c = world(PLACES["port_dirac"]["px"]); H = np.where((sea > .5) & (D < 6), np.minimum(H, mix(-9, 1.5, step(-10, 6, D))), H)
    lengths = {}
    smooth = nd.gaussian_filter(H, 6)
    for name, path in ROADS.items():
        P = curve(path); lengths[name] = float(np.linalg.norm(np.diff(P, axis=0), axis=1).sum())
        d, at = near(path); s = np.linspace(0, 1, 160); C = curve(path, 1.2)
        prof = nd.map_coordinates(smooth, [(C[:, 1] / CELL) + N / 2 - .5, (C[:, 0] / CELL) + N / 2 - .5], order=1); ends = prof[[0, -1]]; prof = climb(nd.gaussian_filter1d(prof, 28, mode="nearest"), C, ends)
        if name == "causeway":
            H = np.where(False, H, H); continue
        bed = np.interp(at, np.linspace(0, 1, len(prof)), prof)
        side_ = np.maximum(d - 5, 0) + 3.2 * fbm(X, Z, 46, 4, 98) * step(5, 26, d)  # where the road climbs, a spur carries it; where it cuts in, a bank stands beside it
        H = np.minimum(np.maximum(H, bed - side_ * .85), bed + side_ * 1.15 + 1.5) if name != "way_in" else H
        H = mix(H, bed, step(13, 3.5, d)); dirt = np.maximum(dirt, step(4.6, 2.2, d + fbm(X, Z, 12, 3, 97) * 1.1))
    # the shelf the wagon rides on; the ride lays its own finer ground over it
    along = step(-190, -120, rs) * step(262, 205, rs)
    H = mix(H, LIP + np.clip(-rx - 40, 0, 200) * .05, step(-190, -100, rx) * step(30, 9, rx + 9 * fbm(X, Z, 23, 4, 99) * step(12, 20, rx) * step(200, 160, rs)) * along)

    H = H.astype(np.float32); gz, gx = np.gradient(H, CELL); slope = np.hypot(gx, gz)
    ao = 1.0
    for sig, k in ((2, .045), (6, .020), (18, .0085), (50, .0036)):
        ao = ao * np.clip(1 - k * np.maximum(nd.gaussian_filter(H, sig) - H, 0), .35, 1)
    woods = step(.02, .42, fbm(X, Z, 330, 5, 101) + .05) * step(1.0, .55, slope) * step(6, 16, H) * step(-20, 60, D)
    c = world(PLACES["illenwood"]["px"]); woods = np.maximum(woods, step(520, 210, np.hypot(X - c[0], Z - c[1]) + 90 * fbm(X, Z, 150, 3, 102)) * step(1.1, .6, slope))
    woods *= (1 - dirt) * (1 - step(-.35, -.1, box) * .8)
    np.save(ROOT / "art_src/atarax_height.npy", H)  # tools/dress_atarax.py levels the ground under the buildings and writes height.bin
    Image.fromarray(np.stack([np.clip(dirt, 0, 1), woods, np.clip(ao, 0, 1)], -1).__mul__(255).astype(np.uint8)).save(OUT / "ground.png")

    # ---------------------------------------------------------------- what lies beyond: 40 km of coarse sea and mountains
    n2, c2 = 512, 80.0; g2 = ((np.arange(n2) + .5 - n2 / 2) * c2).astype(np.float32); Z2, X2 = np.meshgrid(g2, g2, indexing="ij")
    s2 = (510 * (Z2 / SCALE + MID[1] - 700) + 640 * (X2 / SCALE + MID[0] - 130)) / 818.0 * SCALE + 900 * fbm(X2, Z2, 5200, 4, 111)
    R = np.hypot(X2, Z2); far = mix(-40, 120 + (420 + 420 * step(4000, 13000, R)) * np.clip(fbm(X2, Z2, 4200, 7, 112, True, .3) * .5 + .5, 0, 1.4), step(-300, 900, s2))
    inner = np.maximum(np.abs(X2), np.abs(Z2)); far = np.where(inner < 2560 + 40, -120, far)
    (OUT / "far.bin").write_bytes(far.astype("<f4").tobytes())

    places = {}
    for name, p in PLACES.items():
        c = world(p["px"]); i, j = int(c[1] / CELL + N / 2), int(c[0] / CELL + N / 2)
        places[name] = dict(name=p["name"], kind=p["kind"], at=[float(c[0]), float(H[i, j]), float(c[1])], radius=p["r"])
    f, r, o = ride_frame()
    json.dump(dict(cell=CELL, samples=N, far_cell=c2, far_samples=n2, places=places, roads={k: dict(metres=round(v), line=curve(ROADS[k], 12.0).round(1).tolist()) for k, v in lengths.items()},
                   ride=dict(origin=o.tolist(), heading=HEADING, stop=STOP_AT, lip=LIP)), open(OUT / "places.json", "w"), indent=0)

    # ---------------------------------------------------------------- a picture of it, to hold against the drawing
    lx, ly, lz = -.55, .62, -.56; nl = 1 / np.sqrt(1 + slope ** 2); light = np.clip((-gx * lx + ly - gz * lz) * nl, 0, 1) * .9 + .22
    col = np.stack([mix(np.array([.44, .40, .28])[k], np.array([.62, .57, .52])[k], step(40, 260, H)) for k in range(3)], -1)
    col = mix(col, np.array([.36, .33, .31]), step(.7, 1.3, slope)[..., None]); col = mix(col, np.array([.50, .30, .12]), (woods * .8)[..., None]); col = mix(col, np.array([.80, .70, .52]), step(.3, .8, dirt)[..., None])
    col = np.where((H < 0)[..., None], np.array([.16, .20, .23]) * (1 + np.clip(H, -30, 0)[..., None] * .012), col * (light * ao)[..., None])
    pic = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)); d = ImageDraw.Draw(pic); F1 = ImageFont.truetype("C:/Windows/Fonts/georgiai.ttf", 34)
    for p in places.values():
        x, y = p["at"][0] / CELL + N / 2, p["at"][2] / CELL + N / 2; c = (255, 176, 40) if p["kind"] == STORY else (170, 235, 60)
        d.ellipse([x - 9, y - 9, x + 9, y + 9], outline=c, width=4); d.text((x + 14, y - 42), p["name"], fill=c, font=F1, stroke_width=3, stroke_fill=(20, 16, 14))
    s = world(STOP) / CELL + N / 2; d.polygon([(s[0], s[1] - 10), (s[0] + 9, s[1] + 8), (s[0] - 9, s[1] + 8)], fill=(255, 255, 255))
    pic.save(ROOT / "docs/map/atarax_relief.jpg", quality=88)
    print("height", H.min(), H.max(), {k: round(v) for k, v in lengths.items()}); print({k: round(p["at"][1]) for k, p in places.items()})
