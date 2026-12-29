"""Models a patch of ground, wall or leaves in full detail and photographs it from straight above: colour, height, slope and shade.
Run by tools/materials.sh:  blender -b --factory-startup -P tools/bake_materials.py -- <names>  ->  logs/tmp/bake/<name>.npz"""
import sys
from pathlib import Path
import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "logs/tmp/bake"; OUT.mkdir(parents=True, exist_ok=True)
F = np.float32
R = np.random.default_rng(3)


# ---------------------------------------------------------------- patterns that repeat with the tile
def _h(i, j, s):
    n = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + s * 974711) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777215.0


def pn(u, v, nu, nv, seed, oct=1, gain=.5):
    """Smooth noise, about -1..1, with nu by nv cells to the tile. u, v run 0..1."""
    u, v = np.broadcast_arrays(np.asarray(u, F), np.asarray(v, F)); out, a, tot = np.zeros(u.shape, F), 1.0, 0.0
    for o in range(oct):
        A, B = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij"); t = (_h(A, B, seed + o) * 6.2832).ravel(); gx, gy = np.cos(t).astype(F), np.sin(t).astype(F)
        x, y = u * nu, v * nv; i, j = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32); fx, fy = x - i, y - j; i0, j0 = i % nu, j % nv; i1, j1 = i0 + 1, j0 + 1; i1[i1 == nu] = 0; j1[j1 == nv] = 0
        sx, sy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10); k = i0 * nv + j0; p = gx[k] * fx + gy[k] * fy; k = i1 * nv + j0; p += sx * (gx[k] * (fx - 1) + gy[k] * fy - p); k = i0 * nv + j1; q = gx[k] * fx + gy[k] * (fy - 1); k = i1 * nv + j1; q += sx * (gx[k] * (fx - 1) + gy[k] * (fy - 1) - q)
        out += (a * 1.5) * (p + sy * (q - p)); tot += a; a *= gain; nu *= 2; nv *= 2
    return out / tot


def cells(u, v, nu, nv, seed, jit=.85):
    """Broken faces: height of each tilted face, distance to the nearest crack, and the face's own number."""
    x, y = u * nu, v * nv; i, j = np.floor(x), np.floor(y); A = np.full(u.shape, 9.0); B = A.copy(); H = np.zeros(u.shape); I = H.copy()
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            ci, cj = (i + a) % nu, (j + b) % nv; p, q, r, s = (_h(ci, cj, seed + k) for k in range(4)); dx, dy = x - i - a - .5 - (p - .5) * jit, y - j - b - .5 - (q - .5) * jit; d = np.maximum(abs(dx + dy * (r - .5) * .7), abs(dy - dx * (s - .5) * .7)) * .75 + np.hypot(dx, dy) * .25
            n = d < A; B = np.where(n, A, np.minimum(B, d)); H = np.where(n, (r - .5) + dx * (s - .5) * 1.5 + dy * (p - .5) * 1.5, H); I = np.where(n, r, I); A = np.where(n, d, A)
    return H, B - A, I


step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
mix = lambda a, b, t: a + (b - a) * t
rgb = lambda c, t: np.asarray(c)[None, None] * np.ones(t.shape + (1,))


# ---------------------------------------------------------------- the scene
def show(P, T, C, smooth=True):
    P, T, C = np.asarray(P, F), np.asarray(T, np.int32), np.asarray(C, F); m = bpy.data.meshes.new("m"); m.vertices.add(len(P)); m.vertices.foreach_set("co", P.ravel()); k = T.shape[1]
    m.loops.add(T.size); m.loops.foreach_set("vertex_index", T.ravel()); m.polygons.add(len(T)); m.polygons.foreach_set("loop_start", np.arange(0, T.size, k, dtype=np.int32)); m.update(calc_edges=True)
    if smooth:
        m.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    a = m.color_attributes.new("C", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[C[:, :3], np.ones(len(C))].astype(F).ravel()); m.update(); ob = bpy.data.objects.new("m", m); bpy.context.collection.objects.link(ob); m.materials.append(MAT)


def sheet(fn, S, n=1100, rim=.06):
    """A dense surface: fn(u, v) gives height in metres and colour."""
    a = np.arange(int(-rim * n), int((1 + rim) * n) + 1) / n; u, v = np.meshgrid(a, a, indexing="ij"); h, c = fn(u, v); k = len(a); i = (np.arange(k - 1)[:, None] * k + np.arange(k - 1)).ravel()
    show(np.stack([u * S, v * S, h], -1).reshape(-1, 3), np.stack([i, i + k, i + k + 1, i + 1], 1), np.clip(c, 0, 1).reshape(-1, 3))


def many(P, T, C, at, S, margin):
    """Copies (count, verts, 3) set down at `at`, repeated over the tile's edges."""
    Ps, Cs = [], []
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            q = at[:, :2] + np.array([a, b]) * S; k = (q > -margin).all(1) & (q < S + margin).all(1)
            Ps.append(P[k] + np.c_[q[k], at[k, 2]][:, None]); Cs.append(C[k])
    P, C = np.concatenate(Ps), np.concatenate(Cs); n, m = P.shape[:2]; show(P.reshape(-1, 3), (T[None] + np.arange(n)[:, None, None] * m).reshape(-1, T.shape[1]), C.reshape(-1, 3))


def turn(P, yaw, tip=None, roll=None):
    for ang, (i, j) in ((roll, (0, 2)), (tip, (1, 2)), (yaw, (0, 1))):
        if ang is not None:
            c, s = np.cos(ang)[:, None], np.sin(ang)[:, None]; P = P.copy(); a, b = P[..., i].copy(), P[..., j].copy(); P[..., i], P[..., j] = a * c - b * s, a * s + b * c
    return P


def blades(n, at, long, wide, lean, cols, seg=4, S=1, stiff=1.0):
    t = np.linspace(0, 1, seg + 1); L, W, B = long[:, None], wide[:, None], lean[:, None]; out = L * np.sin(B * t ** 1.3 * stiff) * t; up = L * t * np.cos(B * t * .8)
    w = W * (1 - t ** 1.8) + .0004; P = np.stack([np.stack([-w, out, up], -1), np.stack([w, out, up + w * .5], -1)], 2).reshape(n, -1, 3); P = turn(P, R.uniform(0, 6.283, n)); i = np.arange(seg)[:, None] * 2; T = i + np.array([[0, 1, 3, 2]])
    C = np.repeat(cols[:, None] * (.45 + .65 * t[None, :, None]), 2, axis=1); many(P, T, C, at, S, long.max()); return


def pick(n, choices, w, vary=.18):
    c = np.array(choices, F)[R.choice(len(choices), n, p=np.array(w) / sum(w))]; return np.clip(c * R.uniform(1 - vary, 1 + vary, (n, 1)) * R.uniform(.94, 1.06, (n, 3)), 0, 1)


def pebbles(n, S, size, cols, ground, flat=.6):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1); ob = bpy.context.object; V = np.array([v.co for v in ob.data.vertices]); T = np.array([p.vertices for p in ob.data.polygons]); bpy.data.objects.remove(ob)
    kinds = []
    for k in range(14):
        P = V.copy()
        for _ in range(9):  # planes cut off its corners
            d = R.normal(0, 1, 3); d /= np.linalg.norm(d); h = R.uniform(.62, .95); e = np.maximum(P @ d - h, 0); P -= e[:, None] * d * .9
        kinds.append(P * (1 + .03 * R.normal(0, 1, (len(P), 1))))
    P = np.array(kinds)[R.integers(0, 14, n)] * (size[:, None, None] * R.uniform(.75, 1.25, (n, 1, 3))) * np.array([1, 1, flat]); P = turn(P, R.uniform(0, 6.283, n), R.normal(0, .3, n)); q = R.uniform(0, S, (n, 2)); at = np.c_[q, ground(q[:, 0] / S, q[:, 1] / S) + size * flat * R.uniform(-.1, .5, n)]
    C = np.repeat(cols[:, None], len(V), 1) * (1 + .10 * R.normal(0, 1, (n, len(V), 1))); many(P, T, C, at, S, size.max() * 1.5)


def leaves(n, S, size, cols, ground, lift=.012, broad=.42):
    t = np.linspace(0, 1, 8); w = broad * np.sin(np.pi * t ** .75) ** .8 * (1 + .12 * (np.arange(8) % 2)); w[0] = w[-1] = .01; V = np.concatenate([np.stack([s * w, t - .5, abs(s) * w * .35], -1) for s in (-1, 0, 1)]); T = np.array([[a * 8 + i, a * 8 + i + 1, a * 8 + i + 9, a * 8 + i + 8] for a in (0, 1) for i in range(7)])
    P = V[None] * size[:, None, None]; cu = R.uniform(-1.6, 1.6, (n, 1)); P[..., 2] += cu * (P[..., 1] ** 2) / size[:, None]; P = turn(P, R.uniform(0, 6.283, n), R.normal(0, .30, n), R.normal(0, .35, n)); q = R.uniform(0, S, (n, 2)); at = np.c_[q, ground(q[:, 0] / S, q[:, 1] / S) + R.uniform(.003, lift, n)]
    sh = np.repeat(np.array([.92, .70, 1.0]), 8)[None, :, None]; many(P, T, np.repeat(cols[:, None], 24, 1) * sh, at, S, size.max())


def twigs(n, S, ground, long=(.05, .30), col=(.10, .075, .055)):
    seg = 6; L = R.uniform(*long, n); r = L * .012 + .0012; t = np.linspace(-.5, .5, seg); a = np.arange(5) * 1.2566; bend = R.normal(0, .12, (n, 1)); P = np.zeros((n, seg, 5, 3)); P[..., 1] = (L[:, None] * t)[..., None]; P[..., 0] = (bend * L[:, None] * np.cos(t * 3 + 1))[..., None] + np.cos(a) * r[:, None, None]; P[..., 2] = np.sin(a) * r[:, None, None]
    T = np.array([[i * 5 + j, i * 5 + (j + 1) % 5, i * 5 + 5 + (j + 1) % 5, i * 5 + 5 + j] for i in range(seg - 1) for j in range(5)]); q = R.uniform(0, S, (n, 2)); P = turn(P.reshape(n, -1, 3), R.uniform(0, 6.283, n), R.normal(0, .08, n)); many(P, T, np.repeat(pick(n, [col], [1], .4)[:, None], seg * 5, 1), np.c_[q, ground(q[:, 0] / S, q[:, 1] / S) + r + .006], S, .3)


# ---------------------------------------------------------------- the materials: each returns (tile in metres, depth of the relief)
def heath():
    S = 2.4; g = lambda u, v: .050 * pn(u, v, 3, 3, 1, 3) + .012 * pn(u, v, 24, 24, 5, 2)
    sheet(lambda u, v: (g(u, v), rgb((.085, .060, .040), u) * (.75 + .5 * pn(u, v, 40, 40, 8, 2)[..., None] + .2)), S, 700)
    n = 52000; q = R.uniform(0, 1, (n * 2, 2)); k = R.random(n * 2) < .50 + .75 * pn(q[:, 0], q[:, 1], 7, 7, 4, 3); q = q[k][:n]; n = len(q); damp = pn(q[:, 0], q[:, 1], 4, 4, 9, 2); c = pick(n, [(.36, .28, .145), (.27, .215, .105), (.155, .150, .062), (.105, .115, .045), (.26, .135, .060)], [4, 4, 3, 2, 1]); c = np.where(damp[:, None] > .12, c * np.array([.55, .72, .55]), c)
    blades(n, np.c_[q * S, g(*q.T) - .004], R.uniform(.05, .20, n) * (1.1 + .7 * damp), R.uniform(.0014, .0034, n), R.uniform(.7, 2.0, n), c, S=S)
    leaves(420, S, R.uniform(.016, .040, 420), pick(420, [(.30, .15, .05), (.20, .10, .045), (.38, .24, .08)], [2, 2, 1]), lambda u, v: g(u, v) + .035, .05); twigs(70, S, lambda u, v: g(u, v) + .03)
    return S


def litter():
    S = 2.0; g = lambda u, v: .045 * pn(u, v, 3, 3, 11, 3) + .010 * pn(u, v, 30, 30, 15, 2)
    sheet(lambda u, v: (g(u, v), rgb((.060, .042, .030), u) * (.9 + .5 * pn(u, v, 50, 50, 18, 2)[..., None])), S, 600)
    for n, a, b, lift in ((9000, .020, .045, .010), (6000, .035, .080, .030)):
        leaves(n, S, R.uniform(a, b, n), pick(n, [(.165, .085, .040), (.25, .125, .045), (.105, .066, .042), (.40, .235, .070), (.31, .105, .040)], [5, 4, 5, 1.6, 1.2], .25), g, lift)
    twigs(260, S, lambda u, v: g(u, v) + .012); n = 9000; q = R.uniform(0, 1, (n * 3, 2)); q = q[pn(q[:, 0], q[:, 1], 4, 4, 16, 3) > .20][:n]; n = len(q)
    blades(n, np.c_[q * S, g(*q.T)], R.uniform(.03, .10, n), R.uniform(.0014, .003, n), R.uniform(.3, 1.4, n), pick(n, [(.12, .13, .045), (.17, .16, .06)], [2, 1]), S=S); return S


def track():
    S = 2.0; g = lambda u, v: .040 * pn(u, v, 3, 3, 21, 3) + .016 * pn(u, v, 11, 11, 24, 3) + .004 * pn(u, v, 60, 60, 26, 2)
    sheet(lambda u, v: (g(u, v), rgb((.150, .112, .080), u) * (.80 + .35 * step(-.4, .5, pn(u, v, 6, 6, 27, 4))[..., None] + .22 * pn(u, v, 80, 80, 28, 2)[..., None])), S, 1000)
    n = 7000; s = .0035 + .018 * R.random(n) ** 4.0; pebbles(n, S, s, pick(n, [(.24, .215, .19), (.17, .15, .135), (.30, .27, .235), (.20, .15, .11)], [3, 3, 1, 2], .25), g, .6)
    n = 80; pebbles(n, S, R.uniform(.022, .050, n), pick(n, [(.22, .20, .18), (.16, .145, .13)], [1, 1]), g, .55); twigs(50, S, g); leaves(120, S, R.uniform(.02, .05, 120), pick(120, [(.20, .10, .045), (.12, .075, .045)], [1, 1]), g, .006); return S


def rock():
    S = 8.0
    def ridge(u, v, a, b, seed, oct=5):  # sharp crests, smooth hollows
        out, amp, tot = 0, 1.0, 0.0
        for o in range(oct):
            out = out + amp * (1 - 2.6 * abs(pn(u, v, a << o, b << o, seed + o * 3))); tot += amp; amp *= .52
        return out / tot
    def fn(u, v):  # v runs up the cliff
        wu, wv = u + .035 * pn(u, v, 4, 5, 31, 5), v + .020 * pn(u, v, 5, 4, 35, 5); dip = wv + .05 * np.sin(6.2832 * u + .6)
        h = 0
        for n, a, s, lip in ((5, .34, 41, .13), (13, .15, 43, .16), (37, .050, 45, .2)):  # beds that stick out by different amounts, broken along their length
            b = dip * n + .55 * pn(u, v, 5, 3, s + 100, 4); k = np.floor(b); t = b - k; own = lambda q: _h(np.mod(q, n), q * 0, s); shift = _h(np.mod(k, n), k * 0, s + 9)
            lo, hi = own(k), own(k + 1); e = mix(lo, hi, step(1 - lip, 1.0, t)); br = wu * (3 + n // 3) + shift * 7; kb = np.floor(br); tb = br - kb; c0, c1 = _h(np.mod(kb, 3 + n // 3), np.mod(k, n), s + 21), _h(np.mod(kb + 1, 3 + n // 3), np.mod(k, n), s + 21)
            h = h + a * (e - .5) * 1.25 + a * .85 * (mix(c0, c1, step(.90, 1.0, tb)) - .5) - a * .16 * t
        big, r = ridge(wu, wv, 2, 3, 59), ridge(wu, wv, 7, 9, 61); fine = pn(u, v, 48, 60, 63, 5, .6)
        h = h + .30 * big + .085 * r + .020 * fine; crack = step(.035, .0, abs(pn(wu, wv, 5, 3, 66, 4))) * step(-.1, .3, pn(u, v, 3, 3, 67, 2)); h = h - .055 * crack
        t = step(-.6, .7, r * .6 + pn(u, v, 6, 9, 69, 5) + .3 * (h - .2)); c = mix(rgb((.135, .120, .108), u), rgb((.270, .242, .212), u), t[..., None]); band = pn(u * 0 + .3, dip, 2, 17, 70, 3); c = c * (1 + .45 * band[..., None])
        c = mix(c, c * np.array([.50, .48, .48]), (step(.10, .55, pn(u, v, 16, 3, 71, 4)) * .75)[..., None]); c = mix(c, rgb((.265, .175, .110), u), (step(.22, .6, pn(u, v, 4, 7, 72, 4)) * .40)[..., None])
        l = step(.30, .42, pn(u, v, 24, 24, 73, 4)) * step(0, .3, pn(u, v, 4, 4, 74, 2)); c = mix(c, rgb((.37, .36, .28), u), l[..., None] * .55); return h, c * (1 + .30 * fine)[..., None] * (1 - .5 * crack)[..., None]
    sheet(fn, S, 1500); return S


def laid(S, rows, wide, joint, round_, col, seed, moss, off=True):
    """Stones in rough courses."""
    H = R.uniform(.75, 1.3, rows); H = np.r_[0, np.cumsum(H) / H.sum()]; cut = []
    for r in range(rows):
        n = max(2, round(S / wide * R.uniform(.85, 1.15))); w = R.uniform(.55, 1.5, n); cut.append(np.mod(np.r_[0, np.cumsum(w) / w.sum()][:-1] + R.random(), 1)); cut[-1].sort()
    def fn(u, v):
        ww, wu = np.mod(v + .006 * pn(u, v, 6, 6, seed, 3), 1), np.mod(u + .006 * pn(u, v, 6, 6, seed + 4, 3), 1); r = np.clip(np.searchsorted(H, ww, side="right") - 1, 0, rows - 1); dv = np.minimum(ww - H[r], H[r + 1] - ww) * S; du = np.zeros(u.shape); ID = du.copy(); mu = du.copy(); hw = du.copy()
        for q in range(rows):
            m = r == q; c = cut[q]; i = np.searchsorted(c, wu[m], side="right") - 1; a = np.where(i < 0, c[-1] - 1, c[i]); b = np.where(i + 1 < len(c), c[np.minimum(i + 1, len(c) - 1)], c[0] + 1); du[m] = np.minimum(wu[m] - a, b - wu[m]) * S; ID[m] = np.mod(i, len(c)) + q * 40; mu[m] = (wu[m] - (a + b) / 2) * S; hw[m] = ww[m] - (H[q] + H[q + 1]) / 2
        z = lambda k: _h(ID, ID * 0 + 7, seed + k); chip = .5 + .5 * pn(u, v, 17, 17, seed + 9, 4); d = np.minimum(du, dv) - joint * (.6 + .9 * chip); k2 = (du * dv) / (du + dv + 1e-6); d = np.minimum(d, k2 * 1.6 - joint * .6); e = np.clip(d / round_, 0, 1); body = (1 - (1 - e) ** 2.4)
        h1, e1, _ = cells(u, v, 13, 13, seed + 21); face = .030 * (z(1) - .5) + mu * (z(2) - .5) * .05 + hw * S * (z(3) - .5) * .08 + .012 * pn(u, v, 9, 9, seed + 11, 5, .55) + .010 * h1 + .0028 * pn(u, v, 80, 80, seed + 15, 3) - .010 * step(.35, .7, pn(u, v, 26, 26, seed + 17, 3))
        h = mix(-.045 + .010 * pn(u, v, 60, 60, seed + 19, 3), face, body); base = rgb(col, u) * (.70 + .62 * z(4))[..., None] * mix(np.array([1, 1, 1.0]), np.array([1.10, .98, .84]), z(5)[..., None]); c = base * (1 + .22 * pn(u, v, 11, 11, seed + 23, 5)[..., None]) * (1 + .16 * pn(u, v, 100, 100, seed + 25, 2)[..., None])
        stain = step(.05, .55, pn(u, v, 10, 2, seed + 27, 4)); c = c * (1 - .42 * stain[..., None]); c = mix(rgb((.105, .092, .078), u) * (1 + .3 * pn(u, v, 90, 90, seed + 29, 2)[..., None]), c, step(.05, .5, body)[..., None]); l = step(.28, .40, pn(u, v, 30, 30, seed + 31, 4)) * step(-.05, .3, pn(u, v, 4, 4, seed + 33, 2)); c = mix(c, rgb((.40, .39, .31), u), l[..., None] * .45)
        g = step(.55, .15, body) * step(-.1, .35, pn(u, v, 5, 5, seed + 35, 3)) * moss; h = h + g * (.016 + .010 * pn(u, v, 70, 70, seed + 37, 2)); return h, mix(c, rgb((.095, .105, .040), u) * (1 + .5 * pn(u, v, 90, 90, seed + 39, 2)[..., None]), g[..., None])
    return fn


def masonry():
    S = 4.0; sheet(laid(S, 11, .58, .010, .055, (.215, .196, .172), 81, 1.0), S, 1500); return S


def flags():
    S = 4.0; sheet(laid(S, 6, .85, .008, .035, (.170, .158, .145), 131, .7), S, 1400); return S


def hewn():
    """The face of a dressed block, no joints: for walls and floors that are modelled stone by stone."""
    S = 2.4
    def fn(u, v):
        big, mid, fine = pn(u, v, 4, 4, 301, 5), pn(u, v, 14, 14, 303, 5, .6), pn(u, v, 90, 90, 305, 4, .6)
        way = pn(u, v, 5, 5, 307, 2); strokes = np.sin(6.2832 * (34 * u + 22 * v + 1.6 * way + .5 * pn(u, v, 20, 20, 308, 2))); kept = step(-.15, .35, pn(u, v, 6, 6, 309, 3)); pits = step(.30, .62, pn(u, v, 44, 44, 311, 3)); flake = step(.10, .16, pn(u, v, 7, 7, 313, 5))
        crack = step(.022, .0, abs(pn(u + .02 * mid, v + .02 * mid, 3, 3, 315, 5))) * step(.0, .3, pn(u, v, 3, 3, 317, 2))
        h = .016 * big + .010 * mid + .0030 * fine + .0022 * strokes * kept - .009 * pits - .010 * flake - .016 * crack
        c = mix(rgb((.150, .134, .114), u), rgb((.235, .214, .186), u), step(-.5, .5, big + .5 * mid)[..., None]); c = c * (1 + .28 * fine + .07 * strokes * kept - .35 * pits - .55 * crack + .12 * flake)[..., None]
        c = c * (1 - .42 * step(.08, .55, pn(u, v, 12, 3, 319, 4)))[..., None]; c = mix(c, rgb((.220, .150, .100), u), (step(.25, .6, pn(u, v, 5, 6, 321, 4)) * .30)[..., None]); l = step(.30, .42, pn(u, v, 30, 30, 323, 4)) * step(.05, .35, pn(u, v, 4, 4, 325, 2)); return h, mix(c, rgb((.36, .35, .28), u), l[..., None] * .4)
    sheet(fn, S, 1300); return S


def ash():
    """Grey ash over trodden mud, with what did not burn."""
    S = 3.0; dr = lambda u, v: step(-.25, .35, pn(u, v, 4, 5, 341, 4)); g = lambda u, v: .050 * pn(u, v, 3, 3, 343, 3) + .022 * dr(u, v) + .010 * pn(u, v, 16, 16, 345, 4) + .0025 * pn(u, v, 110, 110, 347, 2)
    sheet(lambda u, v: (g(u, v), mix(rgb((.062, .046, .038), u), rgb((.205, .192, .182), u), dr(u, v)[..., None]) * (.80 + .40 * step(-.4, .4, pn(u, v, 9, 9, 349, 4)) + .20 * pn(u, v, 90, 90, 351, 2))[..., None]), S, 1100)
    n = 5200; pebbles(n, S, .003 + .018 * R.random(n) ** 3.5, pick(n, [(.030, .026, .024), (.13, .12, .11), (.24, .23, .22), (.10, .055, .040)], [4, 3, 2, 1], .3), g, .55); twigs(190, S, g, (.05, .34), (.022, .018, .016)); n = 60; pebbles(n, S, R.uniform(.022, .055, n), pick(n, [(.12, .11, .10), (.045, .038, .034)], [1, 1]), g, .5); return S


def planks():
    S = 2.0; n = 9; w = R.uniform(.8, 1.25, n); X = np.r_[0, np.cumsum(w) / w.sum()]
    def fn(u, v):  # the grain runs along v
        q = np.mod(u, 1); i = np.clip(np.searchsorted(X, q, side="right") - 1, 0, n - 1); d = np.minimum(q - X[i], X[i + 1] - q) * S; z = lambda k: _h(i, i * 0 + 3, 200 + k); vv = v + z(1); uu = (q - X[i]) / (X[i + 1] - X[i])
        warp = .10 * pn(u, vv, 9, 3, 201, 2); knot = 0
        for k in range(3):
            ky, kx = np.mod(z(10 + k) + .33 * k, 1), .25 + .5 * z(14 + k); dy = np.mod(v - ky + .5, 1) - .5; rr = np.hypot((uu - kx) * .9, dy * S * 1.4 / .22 * .22 * 4); knot = knot + np.exp(-(rr * 3.2) ** 2) * (z(18 + k) > .45)
        ring = (uu + warp + knot * .55 + z(2)) * 9 + .5 * pn(u, vv, 40, 2, 203, 3); g = .5 + .5 * np.sin(ring * 6.2832); fib = pn(u, vv, 260, 5, 205, 3); crack = step(.34, .55, pn(u, vv, 60, 2, 207, 3)) * step(0, .3, pn(u, vv, 9, 2, 209, 2)); edge = 1 - np.clip(d / .012, 0, 1); gap = d < .0035
        h = .010 * (z(3) - .5) + .0022 * g + .0018 * fib - .009 * crack - .008 * edge ** 2 - .05 * gap + .004 * knot; c = rgb((.215, .165, .122), u) * (.62 + .62 * z(4))[..., None] * mix(np.array([1, 1, 1.0]), np.array([.84, .92, 1.02]), z(5)[..., None]); c = c * (.74 + .30 * g + .28 * fib - .48 * crack - .35 * edge - .40 * knot)[..., None]
        grey = step(-.1, .5, pn(u, vv, 7, 3, 211, 4)); c = mix(c, rgb((.225, .210, .190), u) * (.8 + .4 * fib)[..., None], grey[..., None] * .45); c = np.where(gap[..., None], .012, c)
        for y0 in (.12, .62):
            r = np.hypot((uu - .5) * w[i] / w.sum() * S, (np.mod(v - y0 + .5, 1) - .5) * S); nail = step(.0085, .0065, r); h = h + nail * .003; c = mix(c, rgb((.055, .040, .034), u), nail[..., None]); c = c * (1 - .35 * step(.05, .0, np.hypot((uu - .5) * .2, np.maximum(-(np.mod(v - y0 + .5, 1) - .5) * S, 0) * .25)) * (r > .007))[..., None]
        return h, c
    sheet(fn, S, 1600); return S


def bark():
    S = 1.2
    def fn(u, v):
        wu = u + .035 * pn(u, v, 5, 2, 221, 3); r = abs(pn(wu, v, 9, 2, 223, 3)); s = abs(pn(wu, v, 18, 5, 227, 3)); h = .030 * step(0, .34, r) + .010 * step(0, .3, s) + .006 * pn(u, v, 40, 14, 229, 4); c = mix(rgb((.050, .038, .030), u), rgb((.215, .180, .150), u), (step(.02, .4, r) * .75 + .25 * step(0, .4, s))[..., None]) * (1 + .3 * pn(u, v, 60, 30, 231, 3)[..., None]); m = step(.2, .5, pn(u, v, 4, 4, 233, 4)); return h, mix(c, rgb((.12, .13, .055), u), m[..., None] * .45)
    sheet(fn, S, 1000); return S


CARD = False


def spray(kind):
    """A hanging branch for the trees, on nothing. It grows from the middle of the lower edge."""
    global CARD
    CARD = True; S = 1.0; Ps = []
    def line(a, b, r, col):
        a, b = np.array(a, float), np.array(b, float); d = b - a; s = np.array([-d[1], d[0], 0]); s /= np.linalg.norm(s) + 1e-9; show([a - s * r, a + s * r, b + s * r * .6, b - s * r * .6], [[0, 1, 2, 3]], [col] * 4)
    def leaf(p, ang, size, col, z, broad=.40):
        t = np.linspace(0, 1, 7); w = broad * np.sin(np.pi * t ** .7) ** .9 * size; w[-1] = 0; V = np.concatenate([np.stack([s * w, t * size, z + abs(s) * w * .5 - (t - .4) ** 2 * size * .5], -1) for s in (-1, 0, 1)]); tl = R.normal(0, .45); V[:, 2] += V[:, 0] * tl; c, s = np.cos(ang), np.sin(ang); V = np.stack([V[:, 0] * c - V[:, 1] * s + p[0], V[:, 0] * s + V[:, 1] * c + p[1], V[:, 2]], -1)
        show(V, [[a * 7 + i, a * 7 + i + 1, a * 7 + i + 8, a * 7 + i + 7] for a in (0, 1) for i in range(6)], np.repeat([.95, .62, 1.05], 7)[:, None] * np.asarray(col)[None])
    if kind == "leafy":
        tips = [((.5, 0), 0.0, .80)] + [((.5 + R.normal(0, .02), y), s * R.uniform(.6, 1.0), R.uniform(.28, .46) * (1.15 - y * .6)) for y, s in zip(np.linspace(.10, .62, 8), (-1, 1) * 4)]
        for p, a, L in tips:
            d = np.array([-np.sin(a), np.cos(a)]); e = np.array(p) + d * L; line((*p, 0), (*e, .01), .005, (.10, .075, .055))
            for t in np.arange(.12, 1.05, .062 / max(L, .3) * .8):
                for s in (-1, 1):
                    q = np.array(p) + d * L * t; z = R.uniform(0, .09); leaf(q, a + s * R.uniform(.5, 1.3), R.uniform(.060, .105), pick(1, [(.62, .42, .10), (.50, .27, .07), (.70, .52, .16), (.36, .18, .07)], [4, 3, 2, 2], .2)[0] * (.65 + 4 * z), z)
    else:
        for k, y in enumerate(np.linspace(.0, .90, 26)):
            for s in (-1, 1):
                L = .46 * (1 - y) ** .75 + .03; a = s * (1.05 - .25 * y) + R.normal(0, .06); d = np.array([-np.sin(a), np.cos(a)]); p = np.array((.5, y)); z = R.uniform(0, .05); line((*p, z), (*(p + d * L), z - .02), .003, (.085, .065, .048)); m = int(L / .0052); t = (np.arange(m) + .5) / m
                for q in (-1, 1):
                    b = a + q * R.uniform(.45, .8, m); D = np.stack([-np.sin(b), np.cos(b)], -1); o = p + d * (t * L)[:, None]; ln = R.uniform(.022, .034, m)[:, None] * (1 - .4 * t[:, None]); w = np.stack([-D[:, 1], D[:, 0]], -1) * .0017; e = o + D * ln; zz = z + R.uniform(-.004, .02, m); V = np.stack([np.c_[o - w, zz], np.c_[o + w, zz], np.c_[e, zz + R.normal(0, .006, m)]], 1); c = pick(m, [(.060, .075, .040), (.085, .095, .050), (.13, .105, .055)], [4, 3, 1], .25); show(V.reshape(-1, 3), np.arange(m * 3).reshape(-1, 3), np.repeat(c, 3, 0))
        line((.5, 0, .03), (.5, .97, .03), .006, (.09, .07, .05))
    return S


leafy = lambda: spray("leafy")
fir = lambda: spray("fir")


# ---------------------------------------------------------------- the camera
def shoot(name, S, px):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "OPTIX"; p.get_devices()
    for d in p.devices:
        d.use = d.type == "OPTIX"
    sc.cycles.device = "GPU"; sc.cycles.use_denoising = False; sc.render.resolution_x = sc.render.resolution_y = px; sc.render.film_transparent = CARD; sc.render.image_settings.file_format = "OPEN_EXR"; sc.render.image_settings.color_depth = "32"; sc.render.image_settings.color_mode = "RGBA"; sc.cycles.pixel_filter_type = "BOX"; sc.cycles.filter_width = 1.0; sc.view_settings.view_transform = "Raw"
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = S; c.clip_end = 50; o = bpy.data.objects.new("c", c); o.location = (S / 2, S / 2, 20); bpy.context.collection.objects.link(o); sc.camera = o; nt = MAT.node_tree; em = nt.nodes["em"]; got = {}
    for tag, spp in (("col", 32), ("nor", 32), ("hgt", 16), ("ao", 96)):
        nt.links.new(nt.nodes[tag].outputs[0 if tag != "nor" else "Normal"], em.inputs[0]); sc.cycles.samples = spp; nt.nodes["ao"].inputs["Distance"].default_value = S * .06; sc.render.filepath = str(OUT / f"_{name}_{tag}.exr"); bpy.ops.render.render(write_still=True); im = bpy.data.images.load(sc.render.filepath); a = np.empty(px * px * 4, F); im.colorspace_settings.name = "Non-Color"; im.pixels.foreach_get(a); got[tag] = a.reshape(px, px, 4)[::-1].astype(np.float32); Path(sc.render.filepath).unlink()
    np.savez(OUT / f"{name}.npz", col=got["col"], nor=got["nor"][..., :3], hgt=got["hgt"][..., 0], ao=got["ao"][..., 0], size=S)


for name in sys.argv[sys.argv.index("--") + 1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.preferences.addon_enable(module="cycles"); MAT = bpy.data.materials.new("m"); MAT.use_nodes = True; nt = MAT.node_tree; nt.nodes.clear(); out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission"); em.name = "em"; nt.links.new(em.outputs[0], out.inputs[0])
    a = nt.nodes.new("ShaderNodeAttribute"); a.name = "col"; a.attribute_name = "C"; ge = nt.nodes.new("ShaderNodeNewGeometry"); ge.name = "nor"; sp = nt.nodes.new("ShaderNodeSeparateXYZ"); sp.name = "sep"; nt.links.new(ge.outputs["Position"], sp.inputs[0]); mt = nt.nodes.new("ShaderNodeMath"); mt.name = "hgt"; mt.inputs[1].default_value = 0; nt.links.new(sp.outputs["Z"], mt.inputs[0]); ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.name = "ao"
    CARD = False; R = np.random.default_rng(3); shoot(name, globals()[name](), 1024 if name in ("leafy", "fir", "bark") else 2048); print("BAKED", name, flush=True)
