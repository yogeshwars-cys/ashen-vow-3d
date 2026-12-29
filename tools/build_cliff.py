"""The cliff that keeps Atarax out of sight during the wagon ride, and the valley that opens where it ends.
x = metres to the right of the road, y = up from the road, z = -(metres travelled). Vertex colour: r = moss and grass, g = wet mud, b = cavity shade.
python tools/build_cliff.py [--draft | --ground]  ->  assets/models/cliff.glb, valley.glb"""
import sys
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

sys.path.insert(0, str(Path(__file__).parent))
from sculpt import write_glb, mesh, noise, step, smin, smax, _h, ROOT, F

END = 96.0  # where the rock stops
S0 = -84.0
EDGE = 58.0  # metres to the right where the close-up ground ends


def foot(s):
    n = noise((s * 0, s * 0, s), .055, 3) * 2.0 + noise((s * 0, s * 0, s), .16, 7) * .8
    return 25 - 14.0 * step(6, 74, s) + n - 1.2 * step(77, 95, s)


def crest(s):
    n = noise((s * 0, s * 0, s), .075, 21) * 2.6 + noise((s * 0, s * 0, s), .21, 5) * 1.1
    return 6.4 + 14.6 * step(14, 78, s) + n * (.45 + .55 * step(10, 60, s)) + 9 * step(-20, -60, s)


def scree(x, s):
    f = foot(s); t = np.clip((x - 6.6) / np.maximum(f + 1.0 - 6.6, 1), 0, 1.6)
    p = (x, x * 0, s)
    return -.35 + 3.1 * t ** 1.5 * (1 + .35 * noise(p, .12, 2)) + (.42 * noise(p, .55, 4) + .24 * noise(p, 1.4, 6) + .10 * noise(p, 3.1, 8)) * step(.02, .25, t)


def facets(y, s, sy, ss, seed):
    """Broken faces: each cell is its own tilted plane. Returns how far it stands out and the distance to the next crack."""
    u, w = y / sy, s / ss; iu, iw = np.floor(u), np.floor(w); shape = np.broadcast(u, w).shape
    F1, F2, out = np.full(shape, 9, F), np.full(shape, 9, F), np.zeros(shape, F)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            cu, cw = iu + a, iw + b; h1, h2 = _h(cu, cw, cu * 0 + seed), _h(cu, cw, cu * 0 + seed + 1)
            du, dw = u - cu - .1 - .8 * h1, w - cw - .1 - .8 * h2; d = du * du + dw * dw
            v = (h1 * 7.31 % 1 - .5) + du * (h2 * 5.7 % 1 - .5) * 1.3 + dw * (h1 * 3.9 % 1 - .5) * 1.5
            near = d < F1; F2 = np.where(near, F1, np.minimum(F2, d)); out = np.where(near, v, out); F1 = np.where(near, d, F1)
    return out, np.sqrt(F2) - np.sqrt(F1)


def rock(p):
    x, y, s = p[0], p[1], -p[2]
    f, c = foot(s), crest(s)
    wy = y + noise((x * 0, y * .7, s), .22, 9) * 1.1 + s * .10; ws = s + noise((x * .3, y, s * .6), .19, 4) * 1.5
    big, e1 = facets(wy, ws, 6.4, 4.2, 3)
    mid, e2 = facets(wy + 3, ws + x * .15, 2.3, 1.9, 11)
    small, e3 = facets(wy, ws + 1, .85, .95, 23)
    bed = wy / 3.3 + noise((x * 0, y, s), .06, 5) * .6; r = bed - np.floor(bed)
    out = big * 2.6 + mid * 1.0 + small * .30 + (r - .5) * .55
    out = out - .55 * np.exp(-(e1 / .035) ** 2) - .22 * np.exp(-(e2 / .05) ** 2)
    out = out + noise((x, y, s), .11, 12) * 1.5 + noise((x, y, s), 1.6, 5) * .10 + noise((x, y, s), 4.0, 8) * .035
    k = np.floor(bed)
    gully = np.maximum(noise((x * 0, y * .12, s), .13, 31) - .25, 0) * 5.0  # where water comes down
    face = (f + y * .20 + gully) - out - x
    d = np.maximum(face, y - c - noise((x, y * 0, s), .5, 2) * .5) * .72
    d = np.maximum(d, x - (f + 17 - 7 * step(END - 24, END - 4, s)))
    stop = (s - (END - y * .22 + noise((x, y, s * 0), .35, 6) * 1.2 + (_h(k, k * 0, k * 0 + 5) - .5) * 1.6 + np.maximum(x - 14, 0) * .22)) * .8
    d = smax(d, stop, .15)
    # fallen blocks at its foot
    gx, gs = np.floor(x / 2.6), np.floor(s / 2.6); a, b, e = _h(gx, gs, gs * 0), _h(gx, gs, gs * 0 + 2), _h(gx, gs, gs * 0 + 4)
    cx, cs, rad = (gx + .35 + .3 * a) * 2.6, (gs + .35 + .3 * b) * 2.6, np.where(b < .45, .16 + .8 * e ** 3, -.5)
    u, v_, t = x - cx, y - scree(np.asarray(cx, F), np.asarray(cs, F)) - rad * .3, s - cs
    u, t = u * np.cos(a * 6) - t * np.sin(a * 6), u * np.sin(a * 6) + t * np.cos(a * 6)
    v_ = v_ + u * (b - .5) * .7
    bl = np.maximum(np.maximum(abs(u) * .8, abs(v_) * 1.15), np.maximum(abs(t), (abs(u) + abs(v_) + abs(t)) * .62)) - rad
    bl = np.where((cx > 7.4) & (cx < f + 1) & (cs < END + 5), bl * .75, 1.0)
    return np.minimum(d, bl)


def shade(P):
    o = 0
    for h, w in ((.18, .34), (.5, .34), (1.2, .34)):
        q = P[0] + P[1] * h
        o = o + np.clip(h - rock((q[:, 0], q[:, 1], q[:, 2])) / .72, 0, 2 * h) / h * w
    return np.clip(1.08 - o * .72, .14, 1)


def piece(job):
    a, b, res = job
    lo, hi = (6.4, -.9, -b), (46 if a < 20 else 34, 27.0, -a)
    P, N, T = mesh(rock, lo, hi, res)
    lab = connected_components(coo_matrix((np.ones(len(T) * 2), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (len(P),) * 2), directed=False)[1]
    size = np.bincount(lab[T[:, 0]], minlength=lab.max() + 1); low = np.full(lab.max() + 1, 99.0); np.minimum.at(low, lab, P[:, 1])
    T = T[~((size < 2500) & (low > 3.0))[lab[T[:, 0]]]]  # no stone hangs in the air
    keep = ~((P[T][:, :, 0] > foot(-P[T][:, :, 2]) + 9) & (P[T][:, :, 1] < 6) & (-P[T][:, :, 2] < END - 22)).all(1)  # its unseen back
    T = T[keep]; use = np.unique(T); m = np.full(len(P), -1); m[use] = np.arange(len(use)); P, N, T = P[use], N[use], m[T].astype(np.uint32)
    p = (P[:, 0], P[:, 1], P[:, 2])
    moss = step(.35, .85, N[:, 1] + noise(p, .5, 3) * .35) * step(-.35, .4, noise(p, .13, 6) + .25)
    seep = step(.25, .7, noise((P[:, 0] * .3, P[:, 1] * .07, P[:, 2]), .42, 14)) * step(.6, .1, N[:, 1])
    return P, N, T, np.stack([moss, seep, shade((P, N)), np.ones(len(P))], 1).astype(F)


def valley():
    """The ground beside the road, close up: the foot of the cliff, the lip and the first of the drop. Past EDGE the land of Atarax takes over."""
    from scipy.ndimage import map_coordinates
    from atarax_plan import from_ride, N as SIDE, CELL, LIP
    land = np.fromfile(ROOT / "assets/map/height.bin", "<f4").reshape(SIDE, SIDE)
    xs = np.concatenate([np.linspace(6.3, 16, 60), 16 + np.cumsum(.40 * 1.030 ** np.arange(60))]); xs = np.append(xs[xs < EDGE], EDGE)
    ss = np.concatenate([np.arange(S0 - 2, -20, 1.6), np.arange(-20, 124, .36), 124 + np.cumsum(.4 * 1.03 ** np.arange(63))]); ss = np.append(ss[ss < 200], 200)
    x, s = np.meshgrid(xs.astype(F), ss.astype(F), indexing="ij"); p = (x, x * 0, s)
    wx, wz = from_ride(np.maximum(x, 10.5), s); H = map_coordinates(land, [wz / CELL + SIDE / 2 - .5, wx / CELL + SIDE / 2 - .5], order=1) - LIP
    fade = step(EDGE, EDGE - 14, x) * step(200, 185, s) * step(S0 - 2, S0 + 10, s); lip = 8.8 + noise((x * 0, x * 0, s), .11, 3) * 1.3
    H = H + (noise(p, .16, 2) * .9 * step(11, 18, x) + noise(p, .6, 4) * .22 + noise(p, 1.9, 6) * .07) * fade
    H = np.where(True, (-.10 + .30 * step(6.4, 7.6, x) + .10 * noise(p, .5, 9)) * (1 - step(lip, lip + 6.5, x)) + H * step(lip, lip + 6.5, x), H)
    t = step(END - 9, END + 2, s + noise(p, .3, 6) * 1.5 + np.maximum(x - 10, 0) * .9)
    H = np.where(x > foot(s) + 6, H, scree(x, s) * (1 - t) + H * t)
    P = np.stack([x, H, -s], -1).reshape(-1, 3).astype(F)
    gx, gs = np.gradient(H, xs, axis=0), np.gradient(H, ss, axis=1)
    N = np.stack([-gx, np.ones_like(gx), gs], -1).reshape(-1, 3); N /= np.linalg.norm(N, axis=1, keepdims=True)
    n, m = len(xs), len(ss); i = (np.arange(n - 1)[:, None] * m + np.arange(m - 1)[None]).reshape(-1)
    T = np.concatenate([np.stack([i, i + m, i + 1], 1), np.stack([i + 1, i + m, i + m + 1], 1)])  # seen from above
    if np.cross(P[T[0, 1]] - P[T[0, 0]], P[T[0, 2]] - P[T[0, 0]])[1] < 0:
        T = T[:, ::-1]
    grass = np.clip(step(.55, .9, N[:, 1]) * .8 + noise(tuple(P.T), .2, 3) * .3, 0, 1)
    C = np.stack([grass, step(.1, .7, noise(tuple(P.T), .09, 12)) * .5, np.clip(.8 + noise(tuple(P.T), .3, 7) * .25, 0, 1), np.ones(len(P))], 1)
    return P, N.astype(F), T.astype(np.uint32), C.astype(F)


if __name__ == "__main__":
    res = .30 if "--draft" in sys.argv else .25
    edges = np.linspace(S0, END + 7, 13); edges = np.round(edges / res) * res
    if "--ground" not in sys.argv:
        with Pool(5) as pool:
            got = pool.map(piece, [(a, b + 2 * res, res) for a, b in zip(edges[:-1], edges[1:])], 1)
        write_glb(ROOT / "assets/models/cliff.glb", {f"Cliff{i}": dict(at=(0, 0, 0), surfaces={"rock": g}) for i, g in enumerate(got)}); print("cliff", sum(len(g[2]) for g in got), "tris")
    land = valley(); write_glb(ROOT / "assets/models/valley.glb", {"Valley": dict(at=(0, 0, 0), surfaces={"rock": land})})
    print("valley", len(land[2]), "tris")
