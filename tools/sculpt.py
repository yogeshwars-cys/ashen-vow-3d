"""Sculpts the figures of the wagon ride out of distance fields and writes assets/models/<name>.glb.
Godot axes, metres, everyone faces -Z. Vertex colour = pigment times cavity shade, alpha = how far a point follows the jaw.
Mesh names are "<node>:<surface>"; scripts/world/figure.gd gives each surface its shader.
python tools/sculpt.py [soldier driver horse knight]"""
import json, struct, sys
from multiprocessing import Pool
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
F = np.float32


def V(*a):
    return np.array(a, F)


# ---------------------------------------------------------------- distance fields. p is a tuple of three arrays
def ln(x, y, z):
    return np.sqrt(x * x + y * y + z * z)


def ball(p, c, r):
    return ln(p[0] - c[0], p[1] - c[1], p[2] - c[2]) - r


def ell(p, c, r):
    x, y, z = p[0] - c[0], p[1] - c[1], p[2] - c[2]
    k0 = ln(x / r[0], y / r[1], z / r[2])
    k1 = ln(x / r[0] ** 2, y / r[1] ** 2, z / r[2] ** 2)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def cap(p, a, b, ra, rb=None, flat=None):
    """Limb from a to b. flat=(axis, k) squashes it along a world axis."""
    rb = ra if rb is None else rb
    a, b = V(*a), V(*b)
    d = b - a
    x, y, z = p[0] - a[0], p[1] - a[1], p[2] - a[2]
    t = np.clip((x * d[0] + y * d[1] + z * d[2]) / max(float(d @ d), 1e-9), 0, 1)
    q = [x - t * d[0], y - t * d[1], z - t * d[2]]
    if flat:
        q[flat[0]] = q[flat[0]] * flat[1]
    return ln(*q) - (ra + (rb - ra) * t)


def chain(p, pts, rs, k=.02):
    d = None
    for i in range(len(pts) - 1):
        c = cap(p, pts[i], pts[i + 1], rs[i], rs[i + 1])
        d = c if d is None else smin(d, c, k)
    return d


def box(p, c, h, r=0.0):
    x, y, z = abs(p[0] - c[0]) - h[0] + r, abs(p[1] - c[1]) - h[1] + r, abs(p[2] - c[2]) - h[2] + r
    return ln(np.maximum(x, 0), np.maximum(y, 0), np.maximum(z, 0)) + np.minimum(np.maximum(np.maximum(x, y), z), 0) - r


def smin(a, b, k):
    h = np.maximum(k - abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def smax(a, b, k):
    return -smin(-a, -b, k)


def rot(p, c, deg):
    """Coordinates of p in a frame at c turned by deg about x, then y, then z."""
    ax, ay, az = np.radians(deg)
    X = np.array([[1, 0, 0], [0, np.cos(ax), -np.sin(ax)], [0, np.sin(ax), np.cos(ax)]])
    Y = np.array([[np.cos(ay), 0, np.sin(ay)], [0, 1, 0], [-np.sin(ay), 0, np.cos(ay)]])
    Z = np.array([[np.cos(az), -np.sin(az), 0], [np.sin(az), np.cos(az), 0], [0, 0, 1]])
    M = (Z @ Y @ X).T.astype(F)
    q = (p[0] - c[0], p[1] - c[1], p[2] - c[2])
    return tuple(M[i, 0] * q[0] + M[i, 1] * q[1] + M[i, 2] * q[2] for i in range(3))


def _h(ix, iy, iz):
    n = np.sin(ix * F(127.1) + iy * F(311.7) + iz * F(74.7)) * F(43758.547)
    return n - np.floor(n)


def noise(p, f, seed=0.0):
    """Smooth value noise in -1..1."""
    x, y, z = p[0] * f + seed, p[1] * f + seed * 1.7, p[2] * f - seed
    ix, iy, iz = np.floor(x), np.floor(y), np.floor(z)
    x, y, z = x - ix, y - iy, z - iz
    x, y, z = (t * t * (3 - 2 * t) for t in (x, y, z))
    out = 0
    for i in (0, 1):
        for j in (0, 1):
            for k in (0, 1):
                out = out + _h(ix + i, iy + j, iz + k) * (x if i else 1 - x) * (y if j else 1 - y) * (z if k else 1 - z)
    return out * 2 - 1


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- surface nets
def mesh(fn, lo, hi, res):
    ax = [np.arange(l, h + res, res, dtype=F) for l, h in zip(lo, hi)]
    nx, ny, nz = map(len, ax)
    # only blocks near the surface are worth measuring finely
    B = 16
    mid = [a[0] + (np.arange(0, len(a), B, dtype=F) + B / 2) * res for a in ax]
    far = np.broadcast_to(fn((mid[0][:, None, None], mid[1][None, :, None], mid[2][None, None, :])), tuple(map(len, mid)))
    D = np.repeat(np.repeat(np.repeat(np.where(far < 0, F(-1), F(1)), B, 0), B, 1), B, 2)[:nx, :ny, :nz].copy()
    for a, b, c in np.argwhere(abs(far) < B * res * 1.25 + .012):
        q = [slice(k * B, k * B + B) for k in (a, b, c)]
        x, y, z = ax[0][q[0]], ax[1][q[1]], ax[2][q[2]]
        D[tuple(q)] = np.broadcast_to(fn((x[:, None, None], y[None, :, None], z[None, None, :])), (len(x), len(y), len(z)))
    S = D < 0
    cnt = np.zeros((nx - 1, ny - 1, nz - 1), np.int8)
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cut = lambda A, c: A[c[0]:nx - 1 + c[0], c[1]:ny - 1 + c[1], c[2]:nz - 1 + c[2]]
    for c in corners:
        cnt += cut(S, c)
    act = np.argwhere((cnt > 0) & (cnt < 8))
    idx = np.full(cnt.shape, -1, np.int32)
    idx[tuple(act.T)] = np.arange(len(act))
    acc, num = np.zeros((len(act), 3), F), np.zeros(len(act), F)
    for a in corners:
        for e in range(3):
            if a[e]:
                continue
            b = tuple(1 if q == e else a[q] for q in range(3))
            da, db = D[tuple((act + a).T)], D[tuple((act + b).T)]
            m = (da < 0) != (db < 0)
            t = np.where(m, da / np.where(m, da - db, 1), 0)
            pt = np.tile(np.array(a, F), (len(act), 1))
            pt[:, e] = t
            acc[m] += pt[m]
            num += m
    P = (act + acc / num[:, None]) * res + np.array(lo, F)
    quads = []
    for e in range(3):
        u, v = [(1, 2), (2, 0), (0, 1)][e]
        a = np.argwhere(np.take(S, range(D.shape[e] - 1), e) != np.take(S, range(1, D.shape[e]), e))
        a = a[(a[:, u] > 0) & (a[:, v] > 0) & (a[:, u] < D.shape[u] - 1) & (a[:, v] < D.shape[v] - 1)]
        flip = S[tuple(a.T)]
        q = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = a.copy(); c[:, u] -= du; c[:, v] -= dv
            q.append(idx[tuple(c.T)])
        q = np.stack(q, 1)
        q[~flip] = q[~flip][:, ::-1]
        quads.append(q)
    Q = np.concatenate(quads)
    T = np.concatenate([Q[:, [0, 2, 1]], Q[:, [0, 3, 2]]])  # glTF: counter-clockwise from outside
    P = P.astype(F)
    h = res * .7
    def at(o):
        return fn((P[:, 0] + o[0], P[:, 1] + o[1], P[:, 2] + o[2]))
    N = np.stack([at((h, 0, 0)) - at((-h, 0, 0)), at((0, h, 0)) - at((0, -h, 0)), at((0, 0, h)) - at((0, 0, -h))], 1)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    fn_ = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    if (fn_ * N[T[:, 0]]).sum() < 0:
        T = T[:, ::-1]
    # where two plates meet the field has a crease: ease those points and trust the faces there
    def around(val):
        s, c = np.zeros((len(P), 3), F), np.zeros(len(P), F)
        for k in range(3):
            np.add.at(s, T[:, k], val[k]); np.add.at(c, T[:, k], 1)
        return s, np.maximum(c, 1)[:, None]
    for _ in range(3):
        fn_ = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        G, _c = around([fn_] * 3)
        G /= np.linalg.norm(G, axis=1, keepdims=True) + 1e-12
        odd = (G * N).sum(1) < .80
        s, c = around([(P[T[:, 1]] + P[T[:, 2]]) / 2, (P[T[:, 0]] + P[T[:, 2]]) / 2, (P[T[:, 0]] + P[T[:, 1]]) / 2])
        P = np.where(odd[:, None], P * .35 + s / c * .65, P).astype(F)
    N = np.where(odd[:, None], G, N)
    return P, N.astype(F), T.astype(np.uint32)


def shade(P, N, world):
    """Cavity shade: how much of the figure crowds each point."""
    o, w = 0, 1.0
    for h in (.006, .016, .04, .09, .16):
        q = P + N * h
        o = o + np.maximum(h - world((q[:, 0], q[:, 1], q[:, 2])), 0) / h * w * .42
        w *= .85
    return np.clip(1 - o * .62, .10, 1)


# ---------------------------------------------------------------- glb
def write_glb(path, nodes):
    """nodes: {name: {"at": pivot, "surfaces": {surface: (P, N, T, C)}}}"""
    buf, views, acc, meshes, gn = b"", [], [], [], []
    def put(a, target, typ, comp, mm=False):
        nonlocal buf
        raw = a.tobytes()
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=len(raw), target=target))
        buf += raw + b"\0" * (-len(raw) % 4)
        d = dict(bufferView=len(views) - 1, componentType=comp, count=a.size if typ == "SCALAR" else len(a), type=typ)
        if mm:
            d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        acc.append(d)
        return len(acc) - 1
    kids = []
    mats = []
    for name, nd in nodes.items():
        prims = []
        for s, (P, N, T, C, *uv) in nd["surfaces"].items():
            mats.append(dict(name=s))
            more = dict(TEXCOORD_0=put(uv[0].astype(F), 34962, "VEC2", 5126)) if uv else {}
            more |= dict(TANGENT=put(uv[1].astype(F), 34962, "VEC4", 5126)) if len(uv) > 1 else {}
            prims.append(dict(attributes=dict(**more, POSITION=put(P - V(*nd["at"]), 34962, "VEC3", 5126, True), NORMAL=put(N, 34962, "VEC3", 5126),
                                              COLOR_0=put(C.astype(F), 34962, "VEC4", 5126)), indices=put(T.reshape(-1), 34963, "SCALAR", 5125), material=len(mats) - 1))
        meshes.append(dict(name=name, primitives=prims))
        gn.append(dict(name=name, mesh=len(meshes) - 1, translation=[float(v) for v in nd["at"]]))
        kids.append(len(gn) - 1)
    gn.append(dict(name=path.stem, children=kids))
    js = json.dumps(dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[len(gn) - 1])], nodes=gn, meshes=meshes, materials=mats,
                         accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))])).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(buf)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(buf), 0x004E4942) + buf)


# ================================================================ the Helnian soldier: a young knight in plate, elbows on his knees
HEAD = V(0, 1.205, -.235)  # middle of the skull
TILT = (9, 0, 0)
MIR = lambda p: (abs(p[0]), p[1], p[2])


def h_(p):
    return rot(p, HEAD, TILT)


def face(p):
    q = h_(p); m = MIR(q)
    d = ell(q, (0, .028, .012), (.072, .098, .092))
    d = smin(d, ell(q, (0, -.040, -.022), (.057, .068, .067)), .040)
    d = smin(d, ell(q, (0, -.097, -.061), (.019, .015, .018)), .024)  # chin
    d = smin(d, cap(m, (.057, -.035, .0), (.024, -.092, -.046), .012, .011), .03)  # jaw line
    d = smin(d, cap(m, (.012, .021, -.080), (.041, .023, -.068), .0095, .007), .020)  # brow
    d = smin(d, ell(m, (.036, -.026, -.064), (.016, .015, .015)), .030)  # cheek
    d = smax(d, -ell(m, (.0315, .001, -.094), (.0178, .0120, .0165)), .012)  # socket
    e = ball(m, (.0315, .001, -.0735), .0152)
    slit = ell(m, (.0315, -.0008, -.092), (.0142, .0054, .024))
    d = smin(d, smax(e, -slit, .0015), .004)
    d = smin(d, cap(q, (0, .018, -.084), (0, -.008, -.098), .0062, .0076), .012)  # nose
    d = smin(d, cap(q, (0, -.008, -.098), (0, -.028, -.1075), .0074, .0088), .008)
    d = smin(d, ball(m, (.0108, -.0315, -.0965), .0066), .007)
    d = smax(d, -ell(m, (.0054, -.0385, -.100), (.0030, .0035, .006)), .003)
    d = smax(d, -cap(q, (0, -.040, -.0985), (0, -.050, -.097), .0022, .0026), .005)  # below the nose
    d = smin(d, ell(q, (0, -.0585, -.079), (.025, .016, .0155)), .014)  # mouth
    d = smin(d, cap(m, (.004, -.0555, -.0945), (.021, -.0595, -.0835), .0046, .0018), .005)
    d = smin(d, cap(m, (0, -.0662, -.0930), (.017, -.0640, -.0845), .0058, .002), .005)
    d = smax(d, -cap(m, (0, -.0606, -.0985), (.0215, -.0612, -.0850), .0019, .0010), .0015)
    d = smin(d, cap(p, (0, 1.00, -.160), tuple(HEAD + V(0, -.045, .02)), .056, .049), .03)
    return d + noise(q, 260, 3) * .00012 + noise(q, 95, 5) * .0002


def _locks():
    rng = np.random.default_rng(12)
    out = []
    for i in range(84):
        a = -np.pi + 2 * np.pi * (i + rng.uniform(-.4, .4)) / 84
        front = max(0.0, 1 - abs(a + .12) / 1.02)
        end = 122 + rng.uniform(-9, 12) if front == 0 else 122 - 33 * min(front * 2.6, 1) + rng.uniform(-12, 4)
        lift = rng.uniform(0, .007)
        drift = (.42 if a > -.22 else -.34) * min(front * 2, 1) + rng.uniform(-.10, .10)
        pts = []
        for t in (0, .28, .52, .76, 1):
            th = np.radians(6 + (end - 6) * t)
            az = a + drift * t * t
            r = 1 + lift * 8 * np.sin(t * np.pi) + (.02 if t == 1 else 0)
            s = np.sin(min(th, np.pi / 2))
            y = np.cos(th) if th < np.pi / 2 else -(th - np.pi / 2) * 1.05
            c = 1 - .20 * max(0, th - np.pi / 2)
            pts.append((s * np.sin(az) * .083 * r * c + .010 * (1 - t), .026 + y * .106 * r, .012 - s * np.cos(az) * .099 * r * c))
        w = rng.uniform(.0085, .0125)
        out.append((pts, [w * .8, w, w, w * .78, w * .18]))
    return out


LOCKS = _locks()


def hair(p):
    """The close dark under-hair; the strands grow over it."""
    q = h_(p)
    d = ell(q, (0, .030, .016), (.0765, .1005, .0955))
    d = smax(d, ell(q, (0, .052, .030), (.082, .094, .094)), .01)
    return smax(d, -(q[2] + .046 + np.maximum(-q[1] + .05, 0) * .75), .008)


def strands(n=9500, seg=9):
    """Single hairs, combed from the crown and gathered into the locks. Returns a surface with tangents along the hair."""
    R = np.random.default_rng(21); L = len(LOCKS); K = np.array([np.array(p) for p, _ in LOCKS]); W = np.array([r for _, r in LOCKS])  # five points a lock
    own = R.integers(0, L, n); t = np.linspace(0, 1, seg); g = np.linspace(0, 1, 5); c = np.stack([np.stack([np.interp(t, g, K[k, :, a]) for a in range(3)], -1) for k in range(L)]); c = (np.roll(c, 1, 1) + 2 * c + np.roll(c, -1, 1)) / 4 * np.r_[0, np.ones(seg - 2), 0][None, :, None] + c * np.r_[1, np.zeros(seg - 2), 1][None, :, None]
    P = c[own].copy(); mid = V(0, .02, .012); out = P - mid; out /= np.linalg.norm(out, axis=-1, keepdims=True); tan = np.gradient(P, axis=1); tan /= np.linalg.norm(tan, axis=-1, keepdims=True) + 1e-9; sd = np.cross(tan, out); sd /= np.linalg.norm(sd, axis=-1, keepdims=True) + 1e-9
    wide = np.stack([np.interp(t, g, W[k]) for k in range(L)])[own]; u = R.normal(0, 1.0, n); v = R.random(n) ** 1.4; stray = R.random(n) < .045
    off = (np.clip(u, -1.9, 1.9) * np.where(stray, 1.3, 1.0))[:, None] * (wide * 1.05 + .0012) * (1 - .35 * t); rise = np.clip(t * 3.0, 0, 1) ** 1.5; up = (v * np.where(stray, 1 + .6 * rise.mean(), 1.0))[:, None] * wide * .75 * (.25 + .75 * rise) - .0035 * (1 - t) - .002
    wav = np.sin(t[None] * R.uniform(3, 9, (n, 1)) + R.uniform(0, 6.3, (n, 1))) * .0016 * t; P = P + sd * (off + wav)[..., None] + out * (up + wav * .6)[..., None]
    cut = R.uniform(.80, 1.0, n)[:, None] * t; P = np.stack([np.stack([np.interp(cut[i], t, P[i, :, a]) for a in range(3)], -1) for i in range(n)])
    tan = np.gradient(P, axis=1); tan /= np.linalg.norm(tan, axis=-1, keepdims=True) + 1e-9; nn = P - mid; nn -= (nn * tan).sum(-1, keepdims=True) * tan; nn /= np.linalg.norm(nn, axis=-1, keepdims=True); sd = np.cross(tan, nn); tw = R.normal(0, .5, (n, 1, 1)); sd = sd * np.cos(tw) + nn * np.sin(tw)
    w = R.uniform(.00045, .00085, (n, 1, 1)) * np.where(t < .7, 1, 1 - (t - .7) / .3 * .85)[None, :, None]; Q = np.stack([P - sd * w, P + sd * w], 2).reshape(-1, 3)
    dep = np.clip(.42 + .58 * (up / (wide * .75) + .35), .30, 1.0) * (.62 + .38 * t); col = np.array([.066, .041, .025]) * R.uniform(.62, 1.35, (n, 1)) * (1 + R.normal(0, .05, (n, 3))); C = np.repeat(col[:, None] * dep[..., None], 2, 1).reshape(-1, 3)
    i = (np.arange(n)[:, None] * seg + np.arange(seg - 1)).ravel() * 2; T = np.concatenate([np.stack([i, i + 1, i + 3], 1), np.stack([i, i + 3, i + 2], 1)]).astype(np.uint32); two = lambda a: np.repeat(a, 2, 1).reshape(-1, 3)
    turn = _tilt(); N_, T_ = two(nn) @ turn, two(tan) @ turn; UV = np.stack([np.tile([0, 1], n * seg), np.repeat(np.tile(t, n), 2)], 1)
    return (Q @ turn + HEAD).astype(F), N_.astype(F), T, np.c_[C, np.zeros(len(C))].astype(F), UV.astype(F), np.c_[T_, np.ones(len(T_))].astype(F)


def _tilt():
    """Row-vector turn from the head's own frame back to the figure's: the inverse of h_()."""
    e = np.eye(3); M = np.stack([np.stack(rot((np.array([e[k][0]]), np.array([e[k][1]]), np.array([e[k][2]])), (0, 0, 0), TILT), -1)[0] for k in range(3)])  # rows: where each axis goes
    return M.T


def lashes():
    """Upper lashes and brows as short hairs."""
    R = np.random.default_rng(4); a, b = [], []
    for s in (-1, 1):
        for x in np.linspace(-.0135, .0140, 46):
            y = .0050 - (x / .0142) ** 2 * .0046; o = V(s * (.0315 + x), y, -.0885 + (x / .0142) ** 2 * .0045 + max(x, 0) * .10); a.append(o); b.append(o + V(s * x * .16, .0016 + R.uniform(-.0004, .0006), -.0042))
        for k in range(210):
            x = R.uniform(0, 1); bx = .0125 + x * .035; o = V(s * bx, .0215 + .13 * min(bx - .030, 0) - .30 * max(bx - .036, 0) + R.normal(0, .0013) * (1.2 - x), 0); o[2] = -.0855 + .30 * max(o[0] * s - .022, 0) ** 1 * .75; a.append(o); b.append(o + V(s * R.uniform(.003, .0055), R.uniform(-.0002, .0026) * (1 - x), .0006))
    a, b = np.array(a), np.array(b)
    for k in range(len(a)):  # set them on the skin itself
        for q, lift in ((a, -.0004), (b, .0008)):
            if k % 256 >= 46:
                for _ in range(6):
                    p = q[k] @ _tilt() + HEAD; f = lambda o: float(face(tuple(np.array([c], F) for c in p + o))[0]); q[k] = q[k] + V(0, 0, 1) * (f(V(0, 0, 0)) - lift) * .9
    t = np.linspace(0, 1, 4)[None, :, None]; P = a[:, None] * (1 - t) + b[:, None] * t + V(0, .0009, 0) * (t * t); w = .00022 * (1 - .8 * t); sd = V(0, 1, 0) * .7 + V(1, 0, 0) * .7; Q = np.stack([P - sd * w, P + sd * w], 2).reshape(-1, 3); n = len(a); i = (np.arange(n)[:, None] * 4 + np.arange(3)).ravel() * 2; T = np.concatenate([np.stack([i, i + 1, i + 3], 1), np.stack([i, i + 3, i + 2], 1)]).astype(np.uint32); d = (b - a) / np.linalg.norm(b - a, axis=1, keepdims=True); tr = _tilt()
    return (Q @ tr + HEAD).astype(F), np.tile(V(0, .3, -.95) @ tr, (len(Q), 1)).astype(F), T, np.tile(np.array([.050, .034, .024, 0], F), (len(Q), 1)), np.zeros((len(Q), 2), F), np.c_[np.repeat(d, 8, 0) @ tr, np.ones(len(Q))].astype(F)


ELB, KNEE = (.268, .745, -.335), (.175, .545, -.455)
WRIST = (.098, .662, -.520)


def torso(p, fat=0.0):
    d = ell(p, (0, .60, .0), (.178, .13, .15))
    d = smin(d, chain(p, [(0, .62, .0), (0, .80, -.055), (0, .955, -.125)], [.146, .150, .150], .05), .06)
    m = MIR(p)
    d = smin(d, cap(m, (.06, .975, -.135), (.180, .965, -.145), .088, .076), .06)
    return d - fat


def lean(p):
    """Height along his bent back, so bands follow the body."""
    return p[1] + p[2] * .32


def cuirass(p):
    m = MIR(p)
    y = lean(p)
    front = step(-.02, -.14, p[2] + (p[1] - .6) * .33)
    d = torso(p, .024) - .014 * np.exp(-(m[0] / .030) ** 2) * front
    belly = .775 - m[0] * .55  # the lower plate laps over the upper one in a point
    d = d - .0055 * step(.004, -.001, y - belly) * front
    d = d - .0030 * np.exp(-((y - belly) / .004) ** 2) * front
    lam = np.clip((.668 - y) / .040, 0, 2.999)
    d = d - np.where(y < .668, .004 + (lam - np.floor(lam)) * .0085, 0)
    d = smax(d, .560 - y, .003)
    neck = ln(p[0], (p[1] - 1.035) * .7, p[2] + .175) - .108
    skin = torso(p, .022)
    d = smax(d, -neck, .007)
    d = smin(d, ln(neck, skin, 0 * y) - .0075, .004)  # rolled edges
    arm = ln((m[0] - .262) * .9, (p[1] - .935) * .72, p[2] + .165) - .098
    d = smax(d, -arm, .007)
    d = smin(d, ln(arm, skin, 0 * y) - .0065, .004)
    k = np.round(m[0] / .030) * .030  # rivets along the lap
    d = np.minimum(d, np.maximum(ln(m[0] - k, y - .652, 0 * y) - .0042, abs(torso(p, .031)) - .0035))
    return d


def pauldron(p):
    m = MIR(p)
    q = rot(m, (.212, .980, -.150), (0, 0, -34))
    d = np.maximum(ell(q, (-.004, .002, 0), (.120, .080, .114)), -q[1] - .006 - q[0] * .30)
    ridge = np.maximum(abs(q[2] + .004) - .0035, ell(q, (-.004, .002, 0), (.126, .086, .120)))
    d = smin(d, np.maximum(ridge, -q[1] - .006 - q[0] * .30), .006)
    rim = np.maximum(abs(q[1] + .002 + q[0] * .30) - .0045, ell(q, (-.004, .002, 0), (.1235, .0835, .1175)))
    d = smin(d, rim, .003)
    for i in range(3):
        c = (.030 + i * .021, -.022 - i * .021, 0)
        l = np.maximum(ell(q, c, (.108 - i * .009, .070 - i * .002, .102 - i * .008)), -q[1] - .036 - i * .026 - q[0] * .22)
        d = np.minimum(d, l)
    return d


def arms(p):
    m = MIR(p)
    d = cap(m, (.222, .915, -.190), (.258, .790, -.300), .064, .060)
    el = ell(m, ELB, (.070, .070, .072))
    el = smin(el, np.maximum(abs((m[1] - ELB[1]) * .8 + (m[2] - ELB[2]) * .6) - .0035, el - .006), .005)
    wing = np.maximum(ell(rot(m, (.330, .752, -.318), (0, -12, -10)), (0, 0, 0), (.016, .062, .058)), -9 + 0 * m[0])
    el = smin(el, wing, .016)
    v = chain(m, [(.240, .728, -.372), (.170, .694, -.455), (.122, .672, -.500)], [.061, .057, .045], .02)
    v = smin(v, np.maximum(abs(m[1] - .70 - (m[0] - .17) * .45) - .003, v - .0045), .005)
    cuff = cap(m, (.104, .664, -.514), (.170, .698, -.456), .050, .078)
    cut = (m[0] - .170) * .66 + (m[1] - .698) * .34 + (m[2] + .456) * -.62
    cuff = np.maximum(cuff, cut - .004)
    cuff = smin(cuff, np.maximum(abs(cut) - .005, cap(m, (.104, .664, -.514), (.170, .698, -.456), .053, .081)), .003)
    d = np.minimum(np.minimum(d, el), np.minimum(v, cuff))
    for s in (1, -1):  # plates over the backs of the hands and the knuckles
        x = (p[0] * s, p[1], p[2])
        g = ell(rot(x, (.050, .652, -.575), (0, 35, -8)), (.006, .012, 0), (.026, .040, .050))
        d = np.minimum(d, np.maximum(g, .640 - x[1]))
        for i in range(4):
            y = .669 - i * .0185 + (.004 if s > 0 else -.005); z = -.620 + i * .003
            d = np.minimum(d, ell(x, (.024, y + .001, z - .004), (.0135, .0098, .0135)))
            d = np.minimum(d, ell(x, (.002, y - .002, z - .0255), (.0140, .0090, .0098)))
    return d


def legplate(p):
    m = MIR(p)
    th = chain(m, [(.105, .570, -.10), (.165, .560, -.36)], [.112, .092], .03)
    lam = np.clip((-.10 - m[2]) / .062, 0, 3.999)
    th = th - np.where(m[2] < -.10, (1 - (lam - np.floor(lam))) * .007, 0)
    th = np.maximum(np.maximum(th, m[2] + .125), .535 - m[1] - (m[0] - .13) * .3)
    kn = ell(m, (KNEE[0], KNEE[1] + .004, KNEE[2] - .010), (.086, .084, .084))
    kn = smin(kn, np.maximum(abs(m[0] - KNEE[0]) - .0035, kn - .006), .006)
    kn = np.maximum(kn, m[2] + .395)
    kn = smin(kn, ell(m, (KNEE[0] + .078, KNEE[1], KNEE[2] + .030), (.016, .058, .060)), .012)
    lo = np.maximum(ell(m, (KNEE[0], KNEE[1] - .050, KNEE[2] - .002), (.079, .060, .078)), m[2] + .40)
    gr = chain(m, [(.178, .46, -.470), (.181, .30, -.450), (.183, .12, -.430)], [.066, .068, .050], .03)
    gr = smin(gr, np.maximum(abs(m[0] - .180) - .003, np.maximum(gr - .007, m[2] + .45)), .008)
    ft = smin(cap(m, (.186, .052, -.42), (.206, .040, -.590), .053, .036), cap(m, (.184, .10, -.43), (.186, .06, -.43), .052, .056), .02)
    ft = ft - .0035 * ((-m[2] * 34) % 1) * (m[2] < -.45)
    ft = smax(ft, .004 - p[1], .005)
    return np.minimum(np.minimum(th, kn), np.minimum(np.minimum(lo, gr), ft))


def helm(p):
    """His helmet, off, beside him on the bench."""
    q = rot(p, (.455, .560, -.040), (4, -38, 5))
    d = ell(q, (0, .010, 0), (.112, .128, .134))
    d = smin(d, cap(q, (0, -.06, .02), (0, -.105, .045), .098, .108), .05)
    d = smin(d, np.maximum(abs(q[0]) - .0035, d - .009), .006)
    d = smax(d, -.112 - q[1], .004)
    vis = smin(ell(q, (0, -.010, -.050), (.112, .080, .110)), cap(q, (0, -.02, -.10), (0, -.030, -.165), .062, .018), .05)
    vis = smin(vis, np.maximum(abs(q[0]) - .003, vis - .006), .006)
    vis = np.maximum(vis, q[2] + .012)
    d = np.minimum(d, vis)
    sl = np.maximum(abs(q[1] - .024) - .0045, np.maximum(abs(abs(q[0]) - .044) - .034, q[2] + .05))
    d = smax(d, -np.maximum(sl, -(vis + .02)), .002)
    k = np.round((q[1] + .045) / .013) * .013 - .045
    holes = np.maximum(ln(q[1] - np.clip(k, -.071, -.032), (q[2] + .135) - np.round((q[2] + .135) / .014).clip(-1, 1) * .014, 0 * k) - .0035, -vis - .02)
    d = smax(d, -holes, .001)
    return np.minimum(d, np.maximum(ln(q[1] - .008, q[2] + .010, 0 * k) - .014, abs(abs(q[0]) - .112) - .007))


def plate(p):
    return np.minimum.reduce([cuirass(p), pauldron(p), arms(p), legplate(p)]) + noise(p, 40, 8) * .0004


def mail(p):
    m = MIR(p)
    d = cap(p, (0, 1.00, -.160), (0, 1.095, -.178), .092, .070)
    d = smin(d, ell(p, (0, .995, -.150), (.150, .055, .118)), .04)
    d = smax(d, p[1] - 1.094 - p[2] * .10 - .018, .008)
    d = smin(d, chain(m, [(.190, .955, -.150), (.235, .86, -.235)], [.082, .064], .03), .03)
    sk = smin(cap(m, (.10, .580, .0), (.150, .560, -.20), .128, .112), torso(p, .016), .05)
    sk = np.maximum(sk, p[1] - .66)
    sk = np.maximum(sk, .455 - p[1] + np.sin(np.arctan2(p[0], p[2]) * 18) * .006)
    return np.minimum(d, sk) + noise(p, 16, 4) * .004


def quilt(p):
    """The blue arming coat, where the plates leave gaps."""
    m = MIR(p)
    d = chain(m, [(.195, .955, -.150), ELB, (.140, .684, -.484)], [.066, .050, .036], .03)
    d = d - abs(np.sin((m[1] * .75 - m[2]) * 92)) ** .6 * .003
    l = chain(m, [(.10, .545, -.02), KNEE, (.182, .30, -.445)], [.100, .074, .060], .03)
    return (np.minimum(d, l) + noise(p, 22, 7) * .004) * .85


def cloak(p):
    """Helnian blue, thrown back off the arms, bunched on the bench behind him."""
    m = MIR(p)
    d = torso(p, .044)
    d = smin(d, cap(m, (.18, .985, -.13), (.255, .80, -.16), .098, .088), .05)
    d = smin(d, cap(m, (.12, .75, .03), (.235, .50, .10), .15, .17), .10)
    a = np.arctan2(p[0], p[2] + .12)
    d = d + np.sin(a * 13 + noise(p, 5, 1) * 2.2) * step(1.02, .72, p[1]) * .016 + np.sin(a * 29 + p[1] * 7) * .004 + noise(p, 11, 2) * .010
    front = p[2] + .135 + (1.0 - p[1]) * -.42 + abs(p[0]) * -.10
    d = smax(d, -front, .02)
    d = smax(smax(d, .435 - p[1], .01), p[1] - 1.060, .012)
    roll_ = chain(m, [(.0, 1.035, -.055), (.085, 1.030, -.085), (.150, 1.000, -.150), (.170, .980, -.195)], [.036, .034, .027, .018], .02)
    return smin(d, roll_ + np.sin(a * 21 + p[1] * 40) * .003, .02) * .72


def leather(p):
    d = None
    for s in (1, -1):  # palms and fingers, laced
        x = (p[0] * s, p[1], p[2])
        g = chain(x, [WRIST, (.052, .648, -.560)], [.043, .035], .02)
        g = smin(g, ell(rot(x, (.030, .640, -.590), (0, 35, -8)), (0, 0, 0), (.021, .042, .046)), .022)
        for i in range(4):
            y = .669 - i * .0185 + (.004 if s > 0 else -.005); z = -.620 + i * .003
            g = smin(g, chain(x, [(.026, y, z), (.004, y - .003, z - .022), (-.027, y - .009, z - .010), (-.037, y - .012, z + .012)], [.0118, .0112, .0102, .0088], .006), .0045)
        g = smin(g, chain(x, [(.040, .672, -.570), (.018, .694, -.592), (-.004, .692 + .010 * s, -.612)], [.0145, .0125, .0105], .008), .008)
        d = g if d is None else np.minimum(d, g)
    y = lean(p)
    belt = np.maximum(abs(y - .678) - .015, torso(p, .038))
    m = MIR(p)
    straps = np.maximum(abs(m[1] - .36) - .010, chain(m, [(.180, .46, -.465), (.181, .30, -.450)], [.073, .073], .03))
    return np.minimum(np.minimum(d, belt), straps) + noise(p, 70, 4) * .0007


def soldier_world(p):
    return np.minimum.reduce([face(p), hair(p), mail(p), quilt(p), cloak(p), leather(p), plate(p), helm(p)])


def flat_col(r, g, b, spread=.10, f=30):
    def c(P):
        n = noise((P[:, 0], P[:, 1], P[:, 2]), f, 11) * .6 + noise((P[:, 0], P[:, 1], P[:, 2]), f * 4, 5) * .4
        return np.array([r, g, b], F)[None] * (1 + n[:, None] * spread)
    return c


def mud(col, top=.55, amount=.8):
    base = flat_col(*col)
    def c(P):
        k = step(top, .02, P[:, 1]) * amount * np.clip(.6 + noise((P[:, 0], P[:, 1], P[:, 2]), 22, 3) * .8, 0, 1)
        return base(P) * (1 - k[:, None]) + np.array([.085, .066, .048], F)[None] * k[:, None]
    return c


def skin_col(P):
    q = h_((P[:, 0], P[:, 1], P[:, 2])); m = MIR(q)
    c = np.tile(np.array([.445, .285, .205], F), (len(P), 1))
    red = .7 * np.exp(-((m[0] / .016) ** 2 + ((q[1] + .024) / .014) ** 2)) * (q[2] < -.09) + .7 * np.exp(-(((m[0] - .042) / .018) ** 2 + ((q[1] + .026) / .016) ** 2)) * (q[2] < -.03)
    c = c * (1 - red[:, None] * np.array([.00, .20, .22], F))
    lip = np.exp(-((q[1] + .0610) / .0082) ** 4) * step(.022, .017, m[0]) * (q[2] < -.082)
    c = c * (1 - lip[:, None] * np.array([.14, .34, .30], F))
    gap = np.exp(-((q[1] + .0608 + m[0] * .02) / .0014) ** 2) * step(.0225, .019, m[0]) * (q[2] < -.080)
    c = c * (1 - gap[:, None] * .93)
    dark = np.exp(-(((m[0] - .031) / .018) ** 2 + ((q[1] + .005) / .012) ** 2)) * (q[2] < -.05)
    c = c * (1 - dark[:, None] * np.array([.24, .33, .30], F))
    lash = np.exp(-(((q[1] - .0052 + ((m[0] - .0315) / .0142) ** 2 * .0046) / .0011) ** 2)) * step(.0170, .0140, abs(m[0] - .0315)) * (q[2] < -.07)
    c = c * (1 - lash[:, None] * .80)
    brow = np.exp(-(((q[1] - .0225 - .13 * np.minimum(m[0] - .030, 0) + .30 * np.maximum(m[0] - .036, 0)) / .0032) ** 2)) * step(.011, .016, m[0]) * step(.049, .040, m[0]) * (q[2] < -.05)
    c = c * (1 - np.clip(brow * (1 + noise((q[0], q[1] * .5, q[2]), 700, 2) * .7), 0, 1)[:, None] * .45)
    cut = np.exp(-(((q[0] * .8 + (q[1] + .030) * .6 - .030) / .0011) ** 2)) * step(.011, .007, abs((q[1] + .030) * .8 - (q[0] - .036) * .6)) * (q[2] < -.04)
    c = c * (1 - cut[:, None] * np.array([.45, .84, .84], F))  # a day-old cut on the cheek
    dirt = step(.15, .75, noise(q, 34, 12)) * step(.02, -.05, q[1] + abs(q[0]) * -.7)
    c = c * (1 - dirt[:, None] * .30)
    return c * (1 + noise(q, 120, 2)[:, None] * .05 + noise(q, 35, 7)[:, None] * .05)


def jaw(P):
    q = h_((P[:, 0], P[:, 1], P[:, 2]))
    m = abs(q[0])
    lips = step(-.0600, -.0616, q[1]) * step(.026, .018, m) + step(-.058, -.078, q[1]) * (1 - step(.026, .018, m))
    return lips * step(-.150, -.112, q[1]) * step(.002, -.045, q[2])


STEEL = flat_col(.46, .47, .49, .10, 30)
SOLDIER = [  # node, surface, field, box, resolution, colour
    ("Head", "skin", face, (-.09, 1.04, -.37), (.09, 1.33, -.10), .00115, skin_col),
    ("Head", "hair", hair, (-.13, 1.05, -.37), (.13, 1.36, -.08), .00130, flat_col(.110, .072, .046, .30, 60)),
    ("Body", "mail", mail, (-.32, .43, -.36), (.32, 1.13, .16), .0040, flat_col(.24, .24, .25)),
    ("Body", "quilt", quilt, (-.36, .22, -.56), (.36, 1.05, .10), .0042, mud((.075, .095, .140), .4, .4)),
    ("Body", "wool", cloak, (-.46, .42, -.36), (.46, 1.09, .32), .0042, mud((.045, .066, .120), .6, .4)),
    ("Body", "leather", leather, (-.28, .32, -.67), (.28, .78, .22), .0026, flat_col(.105, .068, .044)),
    ("Body", "plate", plate, (-.38, -.01, -.66), (.38, 1.10, .20), .0026, mud((.46, .47, .49), .22, .7)),
    ("Body", "plate2", helm, (.28, .43, -.26), (.62, .72, .16), .0024, STEEL),
]

# ================================================================ the driver: a hood and a back, reins in hand
def driver_core(p):
    """The man under the cloak."""
    m = MIR(p)
    d = ell(p, (0, .60, 0), (.18, .15, .15))
    d = smin(d, chain(p, [(0, .62, 0), (0, .85, -.03), (0, 1.0, -.08)], [.155, .155, .13], .06), .08)
    d = smin(d, cap(m, (.05, 1.01, -.08), (.185, .965, -.09), .080, .070), .06)
    d = smin(d, chain(m, [(.20, .95, -.10), (.255, .74, -.18), (.115, .70, -.42)], [.074, .062, .048], .05), .05)
    d = smin(d, cap(m, (.11, .55, -.05), (.16, .52, -.42), .11, .09), .07)
    return smin(d, cap(m, (.16, .52, -.42), (.17, .1, -.50), .075, .066), .05)


def driver_f(p):
    """Hood over a bowed head, its point hanging back, and the legs."""
    q = rot(p, (0, 1.17, -.135), (14, 0, 0)); m = MIR(q)
    h = ell(q, (0, .015, .0), (.108, .150, .135)); h = smin(h, ell(q, (0, .055, .085), (.060, .085, .080)), .05); h = smin(h, cap(q, (0, .04, .12), (.012, -.055, .185), .038, .012), .05)  # the point
    h = smin(h, cap(q, (0, -.10, .015), (0, -.16, .03), .098, .125), .05)
    a = np.arctan2(q[0], -q[2] + .02); drop = np.clip((.09 - q[1]) / .22, 0, 1)
    h = h + (np.sin(a * 6.0 + q[1] * 22 + noise(q, 9, 2) * 1.6) * .0075 + np.sin(a * 13.0 - q[1] * 31 + noise(q, 14, 4) * 2.0) * .0032) * (.25 + .75 * drop) + noise(q, 11, 7) * .007 + noise(q, 40, 3) * .0012
    h = smin(h, ell(m, (.020, .10, -.085), (.075, .030, .060)), .03)
    h = smax(h, -ell(q, (0, -.005, -.155), (.074, .105, .105)), .012)
    leg = driver_core(p) + noise(p, 14, 5) * .008 + np.sin(p[1] * 60 + noise(p, 8, 1) * 4) * .0025
    return np.minimum(h, np.maximum(leg, p[1] - .72)) * .8


def cloak_drape():
    """The simulated cloak from art_src/driver_cloak.npz, given thickness and shade in its folds."""
    d = np.load(ROOT / "art_src/driver_cloak.npz"); P, Q = d["P"].astype(np.float64), d["Q"]; T = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]]); n = len(P)
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P)
    for k in range(3):
        np.add.at(N, T[:, k], f)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12; s = -1 if (N * (P - V(0, .75, -.10))).sum() < 0 else 1; N *= s; T = T if s > 0 else T[:, ::-1]
    E = np.sort(np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]), 1); U, c = np.unique(E, axis=0, return_counts=True); smooth = P.copy(); deg = np.bincount(U.ravel(), minlength=n)[:, None]
    for _ in range(14):
        a = np.zeros_like(P); np.add.at(a, U[:, 0], smooth[U[:, 1]]); np.add.at(a, U[:, 1], smooth[U[:, 0]]); smooth = a / deg
    sh = np.clip(.74 + ((P - smooth) * N).sum(1) * 24, .20, 1.05); rim = U[c == 1]; m = len(rim)
    w = np.concatenate([np.stack([rim[:, 0], rim[:, 1], rim[:, 1] + n], 1), np.stack([rim[:, 0], rim[:, 1] + n, rim[:, 0] + n], 1)]); w = np.concatenate([w, w[:, ::-1]])
    c = mud((.074, .062, .051), .75, .75)(P) * sh[:, None]; C = np.concatenate([c, c * .4]); return np.concatenate([P, P - N * .006]).astype(F), np.concatenate([N, -N]).astype(F), np.concatenate([T, T[:, ::-1] + n, w]).astype(np.uint32), np.c_[C, np.zeros(len(C))].astype(F)


def driver_hands(p):
    m = MIR(p)
    return smin(cap(m, (.11, .70, -.44), (.075, .70, -.50), .036, .034), ell(m, (.066, .70, -.525), (.035, .040, .042)), .02)


DRIVER = [("Body", "wool", driver_f, (-.42, .0, -.64), (.42, 1.40, .30), .0060, mud((.070, .060, .050), .5, .6)),
          ("Body", "leather", driver_hands, (-.16, .62, -.60), (.16, .78, -.38), .0040, flat_col(.07, .045, .03))]


# ================================================================ the horse: heavy, wet, head low. Hoofs at y = 0, faces -Z
def horse_f(p):
    m = MIR(p)
    d = ell(p, (0, 1.16, .52), (.30, .30, .40))  # rump
    d = smin(d, ell(p, (0, 1.10, -.02), (.31, .31, .55)), .20)
    d = smin(d, ell(p, (0, 1.12, -.52), (.26, .33, .34)), .20)
    d = smin(d, chain(p, [(0, 1.22, -.62), (0, 1.50, -.98), (0, 1.63, -1.20)], [.215, .145, .115], .08), .12)
    hd = chain(p, [(0, 1.63, -1.22), (0, 1.50, -1.44), (0, 1.34, -1.66)], [.115, .088, .066], .05)
    hd = smin(hd, ell(p, (0, 1.32, -1.70), (.062, .062, .070)), .04)
    hd = smin(hd, cap(m, (.05, 1.56, -1.26), (.045, 1.45, -1.40), .07, .05), .04)
    d = smin(d, hd, .07)
    d = smin(d, cap(m, (.050, 1.71, -1.17), (.065, 1.84, -1.20), .032, .008), .02)
    return d


def horse_leg(p, front):
    """One leg, hip or shoulder at the origin of its own node."""
    if front:
        d = chain(p, [(0, 1.02, 0), (0, .62, .02), (0, .22, -.01), (0, .12, -.03)], [.115, .066, .042, .050], .05)
        d = smin(d, ball(p, (0, .60, .0), .064), .04)
    else:
        d = chain(p, [(0, 1.05, 0), (0, .66, .10), (0, .24, .04), (0, .12, .0)], [.165, .078, .046, .052], .06)
        d = smin(d, ball(p, (0, .62, .10), .062), .04)
    hoof = np.maximum(cap(p, (0, .10, -.03), (0, .02, -.05), .058, .074), -p[1])
    feather = cap(p, (0, .20, .02), (0, .09, .03), .050, .072) + noise((p[0] * 4, p[1], p[2] * 4), 22, 2) * .012
    return smin(smin(d, hoof, .012), feather, .02)


def horse_hair(p):
    mane = 9e9
    pts = [(0, 1.42, -.60), (0, 1.60, -.86), (0, 1.74, -1.10), (0, 1.74, -1.26)]
    for i in range(3):
        mane = np.minimum(mane, cap(p, pts[i], pts[i + 1], .050, .048))
    for i in range(9):
        t = i / 8
        y, z = 1.45 + .29 * min(t * 1.3, 1), -.62 - .56 * t
        mane = smin(mane, cap(p, (.03, y, z), (.17 + .02 * np.sin(i * 2.1), y - .30 - .05 * np.sin(i * 1.7), z + .03), .034, .012), .02)
    tail = chain(p, [(0, 1.34, .86), (0, 1.22, .99), (0, .82, 1.03), (0, .46, 1.00)], [.040, .060, .078, .020], .04)
    s = np.sin(np.arctan2(p[0], p[2] - .9) * 14 + noise(p, 8, 1) * 3) * .006 + np.sin(p[2] * 160 + noise(p, 12, 4) * 4) * .004
    return np.minimum(mane, tail) + s


def harness(p):
    m = MIR(p)
    b = horse_f(p)
    collar = np.maximum(abs(cap(p, (0, 1.24, -.58), (0, 1.34, -.74), .24, .20)) - .5, 0) * 0
    ring = lambda z, w: np.maximum(abs(p[2] - z) - w, abs(b - .008) - .010)
    q = rot(p, (0, 1.20, -.62), (-38, 0, 0))
    col = smax(abs(q[1]) - .045, abs(b - .030) - .034, .02)
    d = np.minimum(col, ring(.02, .045))
    d = np.minimum(d, np.maximum(abs(p[1] - .98) - .028, np.maximum(abs(b - .008) - .010, abs(p[2] - .12) - .72)))
    d = np.minimum(d, np.maximum(abs(p[0]) - .022, np.maximum(abs(b - .008) - .010, abs(p[2] - .30) - .60) + (p[1] < 1.2) * .1))
    d = np.minimum(d, box(p, (0, 1.44, .0), (.11, .035, .10), .02))
    return d


COAT = flat_col(.060, .046, .036, .25, 9)
HORSE = [("Body", "hide", horse_f, (-.36, .76, -1.82), (.36, 1.90, .96), .0100, COAT),
         ("Body", "hair", horse_hair, (-.10, .40, -1.34), (.26, 1.84, 1.14), .0070, flat_col(.022, .018, .015, .3, 40)),
         ("Body", "leather", harness, (-.40, .78, -.92), (.40, 1.56, .92), .0075, flat_col(.055, .034, .022)),
         ("LegF", "hide", lambda p: horse_leg(p, True), (-.15, -.01, -.16), (.15, 1.16, .16), .0075, mud((.050, .038, .030), .7, .9)),
         ("LegB", "hide", lambda p: horse_leg(p, False), (-.20, -.01, -.22), (.20, 1.24, .28), .0075, mud((.050, .038, .030), .7, .9))]


# ================================================================ the knight's own lap: plate, cloth, and hands on the sword hilt
def lap_plate(p):
    m = MIR(p)
    kn = (.155, .555, -.440)
    th = chain(m, [(.105, .560, -.02), (.150, .560, -.33)], [.098, .080], .03)
    seams = abs(np.sin(m[2] * 34)) ** 8 * .004
    d = np.maximum(th - seams, -(m[1] - .545))
    k = ell(m, (kn[0], kn[1], kn[2] + .01), (.084, .082, .088))
    k = smin(k, np.maximum(abs(m[0] - kn[0]) - .004, abs(k) - .006), .006)
    wing = np.maximum(ell(m, (kn[0] + .075, kn[1] - .01, kn[2] + .035), (.016, .060, .068)), 0 * m[0] - 9)
    k = smin(k, wing, .01)
    lame = ell(m, (kn[0], kn[1] - .004, kn[2] + .075), (.088, .080, .060))
    lame = np.maximum(lame, abs(m[2] - kn[2] - .090) - .024)
    sh = chain(m, [(.158, .50, -.485), (.165, .12, -.44)], [.072, .056], .03)
    sh = smin(sh, np.maximum(abs(m[0] - .16) - .003, abs(sh) - .006), .006)
    ft = smin(cap(m, (.168, .06, -.42), (.185, .045, -.60), .056, .040), sh, .02)
    return np.minimum(np.minimum(d, lame), np.minimum(k, ft)) + noise(p, 38, 3) * .0007


def lap_cloth(p):
    m = MIR(p)
    d = chain(m, [(.10, .545, .0), (.150, .545, -.37)], [.098, .080], .03)
    d = smin(d, ell(p, (0, .60, .04), (.18, .14, .14)), .06)
    tab = np.maximum(abs(p[0] + noise(p, 6, 2) * .02) - .085 + (p[1] - .6) * .05, abs(p[1] - (.572 - step(-.22, -.42, p[2]) * .16 - .03 * np.cos(p[0] * 30) * step(-.1, -.3, p[2]))) - .010)
    tab = np.maximum(tab, np.maximum(p[2] - .02, -p[2] - .40))
    return (np.minimum(d + .004, tab) + noise(p, 16, 4) * .004) * .8


KNIGHT = [("Lap", "steel", lap_plate, (-.27, -.0, -.66), (.27, .68, .06), .0036, flat_col(.20, .195, .19, .30, 26)),
          ("Lap", "wool", lap_cloth, (-.24, .36, -.46), (.24, .76, .20), .0045, flat_col(.075, .062, .056))]

FIGURES = dict(
    soldier=(SOLDIER, {"Head": (0, 1.06, -.170), "Body": (0, 0, 0)}, soldier_world),
    driver=(DRIVER, {"Body": (0, 0, 0)}, driver_f),
    horse=(HORSE, {"Body": (0, 0, 0), "LegF": (0, 1.0, 0), "LegB": (0, 1.0, 0)}, None),
    knight=(KNIGHT, {"Lap": (0, 0, 0)}, lambda p: np.minimum(lap_plate(p), lap_cloth(p))),
)


def part(job):
    fig, i, coarse = job
    rows, _, world = FIGURES[fig]
    node, surf, fn, lo, hi, res, col = rows[i]
    P, N, T = mesh(fn, lo, hi, res * coarse * (1.0 if node == "Head" else 1.35))
    s = shade(P, N, world or fn)
    C = np.concatenate([np.clip(col(P), 0, 1) * s[:, None], (jaw(P) if fig == "soldier" and node == "Head" and surf in ("skin", "hair") else np.zeros(len(P), F))[:, None]], 1)
    return fig, node, surf, (P, N, T, C.astype(F))


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if a in FIGURES] or list(FIGURES)
    coarse = 2.0 if "--draft" in sys.argv else 1.55
    jobs = [(f, i, coarse) for f in want for i in range(len(FIGURES[f][0]))]
    out = {f: {n: dict(at=at, surfaces={}) for n, at in FIGURES[f][1].items()} for f in want}
    with Pool(5) as pool:
        for fig, node, surf, data in pool.imap_unordered(part, jobs):
            out[fig][node]["surfaces"][surf] = data
            print(f"{fig}:{node}:{surf} {len(data[2])} tris", flush=True)
    for f in want:
        if f == "soldier":
            out[f]["Head"]["surfaces"] |= dict(strands=strands(), lashes=lashes())
        if f == "driver":
            out[f]["Body"]["surfaces"]["cloak"] = cloak_drape()
        write_glb(ROOT / "assets/models" / f"{f}.glb", out[f])
