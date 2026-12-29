"""The trees of Atarax: gold broadleaves, black firs and dead ones, each near and far, hung with the sprays baked by tools/bake_materials.py.
Vertex alpha 0 = wood, 1 = leaf; rgb = shade.   python tools/build_trees.py  ->  assets/models/trees.glb"""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
from sculpt import write_glb, ROOT

R = np.random.default_rng(5); F = np.float32
v = lambda *a: np.array(a, float)
P, N, C, U = [], [], [], []


def face(ps, ns, shade, leaf, uv):
    for i, j, k in ((0, 1, 2), (0, 2, 3)):
        for q in (i, j, k):
            P.append(ps[q]); N.append(ns[q]); C.append((shade[q],) * 3 + (leaf,)); U.append(uv[q])


def limb(pts, radii, sides=7):
    """A round branch through the points."""
    rings = []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d = d / np.linalg.norm(d); u = np.cross(d, v(.3, .2, 1)); u /= np.linalg.norm(u); w = np.cross(d, u); rings.append([(np.cos(a) * u + np.sin(a) * w) for a in np.linspace(0, 2 * np.pi, sides + 1)])
    y = 0
    for i in range(len(pts) - 1):
        y2 = y + np.linalg.norm(pts[i + 1] - pts[i]) / 1.2
        for s in range(sides):
            a, b, c, d = rings[i][s], rings[i + 1][s], rings[i + 1][s + 1], rings[i][s + 1]; k = lambda s: s / sides * max(1, round(radii[0] * 5))
            face([pts[i] + a * radii[i], pts[i + 1] + b * radii[i + 1], pts[i + 1] + c * radii[i + 1], pts[i] + d * radii[i]], [a, b, c, d], [.75] * 4, 0, [(k(s), -y), (k(s), -y2), (k(s + 1), -y2), (k(s + 1), -y)])
        y = y2


def spray(root, d, size, mid, shade=1.0, roll=None, droop=0.0, bulge=.75):
    """One card growing from `root` along d; its light comes as if from a round crown about `mid`."""
    d = d / np.linalg.norm(d); s = np.cross(d, v(0, 1, 0) + R.normal(0, .15, 3)); s /= np.linalg.norm(s)
    if roll is not None:
        n = np.cross(s, d); s = s * np.cos(roll) + n * np.sin(roll)
    a, e = root - d * size * .03, root + d * size + v(0, -droop * size, 0); m = (a + e) / 2 + v(0, droop * size * .22, 0); W = s * size * .5; q = [a - W, m - W, m + W, a + W, e - W, e + W]; nn = []
    for p in q:
        o = p - mid; o = o / (np.linalg.norm(o) + 1e-6) * bulge + v(0, .45, 0); nn.append(o / np.linalg.norm(o))
    k = lambda p: shade * np.clip(.42 + .62 * np.linalg.norm((p - mid)) / 3.4, .35, 1.1); face([q[0], q[1], q[2], q[3]], [nn[0], nn[1], nn[2], nn[3]], [k(q[i]) for i in (0, 1, 2, 3)], 1, [(0, 1), (0, .5), (1, .5), (1, 1)]); face([q[1], q[4], q[5], q[2]], [nn[1], nn[4], nn[5], nn[2]], [k(q[i]) for i in (1, 4, 5, 2)], 1, [(0, .5), (0, 0), (1, 0), (1, .5)])


def bent(a, d, L, n, wob, up=0.0):
    pts = [a]; d = d / np.linalg.norm(d)
    for i in range(n):
        d = d + R.normal(0, wob, 3) + v(0, up, 0); d /= np.linalg.norm(d); pts.append(pts[-1] + d * L / n)
    return pts


def leafy(near):
    """An old broadleaf: short leaning trunk, wide crown in a few heaped clouds of leaves."""
    trunk = bent(v(0, -1, 0), v(.06, 1, .03), 4.2, 4, .07); limb(trunk, np.linspace(.36, .24, 5), 8); fork = trunk[-1]
    clouds = [(v(0, 7.3, 0), 2.2)] + [(v(np.cos(a) * r, y, np.sin(a) * r), q) for a, r, y, q in ((.2, 2.5, 5.7, 1.9), (1.5, 2.2, 6.2, 1.8), (2.6, 2.7, 5.5, 1.9), (3.9, 2.4, 6.0, 1.9), (5.2, 2.6, 5.6, 1.8))]; mid = v(0, 5.6, 0)
    for c, r in clouds:
        d = c - fork; pts = bent(fork, d + v(0, .5, 0), np.linalg.norm(d) * .95, 4, .07); limb(pts, np.linspace(.17, .035, 5), 6)
        for k in range(3):
            limb(bent(pts[2 + k % 2], R.normal(0, 1, 3) + d / np.linalg.norm(d) + v(0, .3, 0), r * .9, 3, .15), [.05, .035, .02, .008], 4)
        n = 30
        for k in range(n):
            y = 1 - 1.62 * (k + .5) / n; a = k * 2.39996; h = np.sqrt(max(1 - y * y, 0)); o = v(np.cos(a) * h, y * .72, np.sin(a) * h); p = c + o * r * R.uniform(.45, .80); t = np.cross(o, R.normal(0, 1, 3)); spray(p - t * .35, o * .45 + t / np.linalg.norm(t) * .8 + v(0, -.12, 0), R.uniform(1.5, 2.1), mid + (c - mid) * .5, R.uniform(.80, 1.12), R.uniform(-.5, .5), R.uniform(.05, .30), 1.0)


def fir(near):
    h = R.uniform(15, 16); limb([v(0, -1, 0), v(.05, h * .5, 0), v(0, h * .97, 0)], [.30, .17, .02], 7 if near else 3); n = 21 if near else 9
    for k in range(n):
        t = (k + .3) / n; y = 1.9 + t ** .92 * (h - 2.6); L = (3.5 * (1 - t) ** .85 + .45) * (1 if near else 1.12); m = (8 if t < .6 else 6) if near else 4
        for i in range(m):
            if R.random() < .12 and near:
                continue
            a = i * 2 * np.pi / m + k * 1.1 + R.normal(0, .16); l = L * R.uniform(.75, 1.12); d = v(np.cos(a), .16 - .30 * (1 - t), np.sin(a)); spray(v(0, y, 0), d, l, v(0, y - 1.2, 0), R.uniform(.8, 1.1), R.normal(0, .25), .20 * (1 - t) + .05)
    spray(v(0, h - 1.5, 0), v(.02, 1, 0), 1.6, v(0, h - 3, 0)); spray(v(0, h - 1.5, 0), v(0, 1, .02), 1.6, v(0, h - 3, 0), 1, 1.57)


def dead(near):
    trunk = bent(v(0, -1, 0), v(.05, 1, .02), 9.5, 8, .07); limb(trunk, np.linspace(.27, .03, 9), 7 if near else 3)
    for i in range(20 if near else 8):
        p = trunk[2 + i % 6]; a = i * 2.4; L = R.uniform(1.2, 3.4) * (1.15 - (i % 6) * .12); pts = bent(p, v(np.cos(a), R.uniform(-.1, .8), np.sin(a)), L, 4, .22); limb(pts, np.linspace(.075, .012, 5) * L / 2.6, 5 if near else 3)
        for q in pts[1:4] if near else []:
            limb(bent(q, R.normal(0, 1, 3) + v(0, .4, 0), L * .4, 3, .3), [.022, .015, .010, .004], 3)


def stand_in(near):
    """Two crossed cards for a picture of the tree from the front and from the side."""
    half = max(-near[:, 0].min(), near[:, 0].max(), -near[:, 2].min(), near[:, 2].max()); top = near[:, 1].max()
    for k, (s, o) in enumerate(((v(1, 0, 0), v(0, 0, 1)), (v(0, 0, -1), v(1, 0, 0)))):
        for a, b in ((-1, 0), (0, 1)):
            for lo, hi in ((0, .5), (.5, 1)):
                ps = [s * half * x + v(0, top * y, 0) for x, y in ((a, lo), (a, hi), (b, hi), (b, lo))]; ns = [s * x * .9 + o * .35 + v(0, .25 + .9 * y, 0) for x, y in ((a, lo), (a, hi), (b, hi), (b, lo))]
                face(ps, [n / np.linalg.norm(n) for n in ns], [.55 + .45 * y for y in (lo, hi, hi, lo)], 1, [((x + 1) / 4 + k / 2, 1 - y) for x, y in ((a, lo), (a, hi), (b, hi), (b, lo))])


nodes = {}
for name, make in (("fir", fir), ("leafy", leafy), ("dead", dead)):
    for near in (True, False):
        for a in (P, N, C, U):
            a.clear()
        if near:
            make(True)
        else:
            stand_in(p)
        p = np.array(P, F); nodes[name + ("" if near else "_far")] = dict(at=(0, 0, 0), surfaces={"tree": (p, np.array(N, F), np.arange(len(p), dtype=np.uint32).reshape(-1, 3), np.clip(np.array(C, F) / np.array([1.2, 1.2, 1.2, 1], F), 0, 1), np.array(U, F))}); print(name, near, len(p) // 3, end="  ")
write_glb(ROOT / "assets/models/trees.glb", nodes)
