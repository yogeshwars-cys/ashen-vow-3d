"""Builds Castle Indrel: a black Gothic cathedral with a curtain wall and a town at its foot, and writes assets/models/indrel.glb.
Metres. The long side faces +Z, the two great spires stand at -X. Vertex alpha marks what glows (1 = glass, 0.6 = a lit house).
python tools/build_indrel.py"""
import sys
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

sys.path.insert(0, str(Path(__file__).parent))
from sculpt import write_glb, noise, step, ROOT, F

STONE, DARK, PALE, SLATE, GLASS, ROCK = (.112, .096, .082, 0), (.060, .052, .047, 0), (.160, .138, .116, 0), (.078, .088, .094, 0), (.050, .022, .016, 1), (.082, .075, .070, 0)
Y = np.array([0, 1.0, 0])
rng = np.random.default_rng(41)
faces, cols = [], []


def v(*a):
    return np.array(a, float)


def quads(P, Q, c):
    P = np.asarray(P, float)[np.asarray(Q)]
    faces.append(P); cols.append(np.tile(np.array(c, float), (len(P), 1)))


def ring(c, r, n, turn=0.0):
    a = turn + np.arange(n) * 2 * np.pi / n
    return np.stack([c[0] + np.cos(a) * r, np.full(n, c[1]), c[2] + np.sin(a) * r], 1)


def tube(rings, c, top=True):
    """Skin over a list of rings with equal counts."""
    n = len(rings[0]); P = np.concatenate(rings); Q = []
    for k in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            Q.append([k * n + i, (k + 1) * n + i, (k + 1) * n + j, k * n + j])
    quads(P, Q, c)
    if top:
        m = rings[-1].mean(0)
        quads(np.concatenate([rings[-1], [m]]), [[i, n, n, (i + 1) % n] for i in range(n)], c)


def shaft(c, y0, y1, w0, w1=None, col=STONE, n=4, turn=None, top=True):
    """Square (or n-sided) post; w is the width across flats."""
    w1 = w0 if w1 is None else w1
    k = .5 / np.cos(np.pi / n); turn = np.pi / n if turn is None else turn
    tube([ring((c[0], y0, c[1]), w0 * k, n, turn), ring((c[0], y1, c[1]), w1 * k, n, turn)], col, top)


def block(lo, hi, col=STONE):
    x0, y0, z0 = lo; x1, y1, z1 = hi
    P = [[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1], [x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1]]
    quads(P, [[4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], col)


def bar(a, b, w, col=STONE, deep=None, side=None):
    """Beam from a to b; `side` is the direction its width is measured in."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; L = np.linalg.norm(d)
    if L < 1e-6:
        return
    d /= L; s = np.cross(d, Y if abs(d[1]) < .95 else v(1, 0, 0)) if side is None else np.asarray(side, float)
    s = s - d * (s @ d); s /= np.linalg.norm(s); t = np.cross(d, s); s = s * w / 2; t = t * (deep or w) / 2
    P = [a - s - t, a + s - t, a + s + t, a - s + t, b - s - t, b + s - t, b + s + t, b - s + t]
    quads(P, [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0], [4, 7, 6, 5]], col)


def leaf(p, out, s, col=STONE):
    """A crocket: one curled stone leaf, seen from afar as a spike."""
    out = np.asarray(out, float); side = np.cross(out, Y); side /= np.linalg.norm(side) + 1e-9
    P = [p + Y * s * .35, p - Y * s * .45 + side * s * .35, p - Y * s * .45 - side * s * .35, p + out * s + Y * s * .55]
    quads(P, [[0, 1, 3, 3], [1, 2, 3, 3], [2, 0, 3, 3]], col)


def crockets(a, b, out, gap, s, col=STONE):
    a, b = np.asarray(a, float), np.asarray(b, float); n = max(1, int(np.linalg.norm(b - a) / gap))
    for i in range(n):
        leaf(a + (b - a) * (i + .5) / n, out, s * (1 - .35 * i / n), col)


def finial(p, h, col=STONE):
    """The cross-shaped stone flower on every point."""
    p = np.asarray(p, float); w = h * .16
    shaft((p[0], p[2]), p[1] - h * .15, p[1] + h, w, w * .4, col)
    for y, r in ((.32, .36), (.64, .26)):
        for k in range(4):
            a = k * np.pi / 2 + np.pi / 4; o = v(np.cos(a), 0, np.sin(a)); q = p + Y * h * y
            bar(q, q + o * h * r + Y * h * .08, w * 1.2, col); leaf(q + o * h * r, o, h * .16, col)


def pinnacle(x, z, y, w, h, col=STONE, fine=True):
    body = h * .42
    shaft((x, z), y, y + body, w, w, col)
    if fine:
        for k in range(4):  # gablets
            a = k * np.pi / 2; o = v(np.cos(a), 0, np.sin(a)); s = v(-o[2], 0, o[0]); c = v(x, y + body, z) + o * w * .54
            quads([c - s * w * .56 - Y * w * .3, c + s * w * .56 - Y * w * .3, c + Y * w * 1.25, c - o * w * .5 + Y * w * 1.25], [[0, 1, 2, 2], [0, 2, 3, 3], [1, 3, 2, 2]], PALE if w > 1.5 else col)
            bar(v(x, y, z) + o * w * .5, v(x, y + body * .9, z) + o * w * .5, w * .16, col)
    r = w * .60
    tip = y + h
    tube([ring((x, y + body, z), r, 4, np.pi / 4), ring((x, tip, z), r * .10, 4, np.pi / 4)], col)
    n = 4 if fine else 2
    for k in range(4):
        a = k * np.pi / 2 + np.pi / 4; o = v(np.cos(a), 0, np.sin(a))
        crockets(v(x, y + body, z) + o * r, v(x, tip, z), o, max(.9, h * .58 / 9), w * (.30 if fine else .24), col)
    finial((x, tip, z), max(w * .9, 1.0), col)


def arch(w, h, o=0.0, n=9):
    """Outline of a pointed opening w wide and h high, pushed out by o: points (u, y)."""
    hs = h - w * .866; R = w + o; a1 = np.arccos(np.clip(-(w / 2) / R, -1, 1)); t = np.linspace(np.pi, a1, n)
    L = np.stack([w / 2 + np.cos(t) * R, hs + np.sin(t) * R], 1); L[-1, 0] = 0
    return np.concatenate([[[-w / 2 - o, 0]], L, L[-2::-1] * [-1, 1], [[w / 2 + o, 0]]])


class Wall:
    """A place on a wall: O on the ground line, U to the right, N outward."""
    def __init__(s, O, N):
        s.O, s.N = np.asarray(O, float), np.asarray(N, float); s.U = np.cross(Y, s.N)

    def __call__(s, u, y, n=0.0):
        return s.O + s.U * u + Y * y + s.N * n


def window(W, u, y, w, h, lights=2, orders=2, order=.55, gable=0.0, deep=.55, glass=GLASS, col=STONE, door=False):
    base = arch(w, h); n = len(base)
    P = [W(u + a, y + b, .05) for a, b in base] + [W(u, y + h * .4, .05)]
    quads(P, [[i, i + 1, n, n] for i in range(n - 1)] + [[n - 1, 0, n, n]], DARK if door else glass)
    o = 0.0
    for k in range(orders):  # nested mouldings, each one further out and prouder
        A, B = arch(w, h, o), arch(w, h, o + order); d0, d1 = .1 + k * deep, .1 + (k + 1) * deep
        P = [W(u + a, y + b, d0) for a, b in A] + [W(u + a, y + b, d1) for a, b in A] + [W(u + a, y + b, d1) for a, b in B] + [W(u + a, y + b, 0) for a, b in B]
        c = PALE if k == orders - 1 else col
        quads(P, [[i, i + 1, n + i + 1, n + i] for i in range(n - 1)] + [[n + i, n + i + 1, 2 * n + i + 1, 2 * n + i] for i in range(n - 1)] + [[2 * n + i, 2 * n + i + 1, 3 * n + i + 1, 3 * n + i] for i in range(n - 1)], c)
        o += order
    hs = h - w * .866; t = max(.16, w * .034)
    if door:
        bar(W(u, y, .3), W(u, y + hs, .3), t * 2.5, col)
        bar(W(u - w / 2, y + hs, .3), W(u + w / 2, y + hs, .3), t * 3, PALE)
        for k in range(1, 4):
            z = w / 2 * (1 - k / 4) * 1.6; bar(W(u - z / 2, y + hs + w * .2 * k, .3), W(u + z / 2, y + hs + w * .2 * k, .3), t * 1.6, col)
    elif lights > 1:
        lw = w / lights; top = hs - lw * .1
        for i in range(1, lights):
            bar(W(u - w / 2 + i * lw, y, .25), W(u - w / 2 + i * lw, y + top, .25), t * 1.2, col)
        for i in range(lights):
            q = arch(lw, lw * .95, 0, 4)[1:-1]; c = u - w / 2 + (i + .5) * lw
            for a, b in zip(q[:-1], q[1:]):
                bar(W(c + a[0], y + top - lw * .1 + a[1], .25), W(c + b[0], y + top - lw * .1 + b[1], .25), t, col)
        rose(W, u, y + hs + w * .30, w * .24, 6 if w > 6 else 4, t, col)
        if w > 6:
            for s in (-1, 1):
                rose(W, u + s * w * .25, y + hs + w * .02, w * .13, 4, t * .8, col)
        for k in range(1, int(hs / 4)):
            bar(W(u - w / 2, y + k * 4, .15), W(u + w / 2, y + k * 4, .15), t * .5, col)
    if gable:
        wimperg(W, u, y + hs + w * .25, w + 2 * o, y + h + gable, .25 + orders * deep, col)


def rose(W, u, y, r, foils, t, col):
    a = np.linspace(0, 2 * np.pi, 13)
    for p, q in zip(a[:-1], a[1:]):
        bar(W(u + np.cos(p) * r, y + np.sin(p) * r, .25), W(u + np.cos(q) * r, y + np.sin(q) * r, .25), t, col)
    for k in range(foils):
        p = 2 * np.pi * k / foils + np.pi / 2; bar(W(u, y, .25), W(u + np.cos(p) * r, y + np.sin(p) * r, .25), t * .8, col)


def wimperg(W, u, y0, w, y1, n, col, solid=False):
    """The steep open gable over a window or a door."""
    A, B, C = W(u - w / 2, y0, n), W(u + w / 2, y0, n), W(u, y1, n); t = max(.28, w * .055)
    bar(A, C, t, PALE, t, W.N); bar(B, C, t, PALE, t, W.N)
    s = max(.5, w * .085)
    crockets(A, C, -W.U, s * 2.1, s, col); crockets(B, C, W.U, s * 2.1, s, col)
    H = y1 - y0; rose(W, u, y0 + H * .40, w * .125, 3, t * .55, col)
    bar(W(u, y0 + H * .55, n), W(u, y1 - H * .06, n), t * .6, col)
    for q in (-1, 1):
        bar(W(u + q * w * .20, y0 + H * .10, n), W(u + q * w * .07, y0 + H * .62, n), t * .45, col)
    finial(C, max(1.2, w * .24), col)


def parapet(a, b, h=1.5, col=STONE, gap=1.3):
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); n = max(1, int(L / gap))
    bar(a + Y * h, b + Y * h, .35, PALE); bar(a, b, .7, PALE)
    for i in range(n + 1):
        p = a + (b - a) * i / n; bar(p, p + Y * h, .22, col)
        if i % 2 == 0:
            leaf(p + Y * h, Y * .9 + v(.01, 0, 0), .55, col)


def ribs(W, u, y0, y1, w, n, col=STONE, t=.24):
    """Blind tracery: thin uprights joined by pointed heads."""
    g = w / n
    for i in range(n + 1):
        bar(W(u - w / 2 + i * g, y0, .08), W(u - w / 2 + i * g, y1, .08), t, col)
    for i in range(n):
        c = u - w / 2 + (i + .5) * g
        bar(W(c - g / 2, y1 - g * .9, .08), W(c, y1, .08), t, PALE); bar(W(c + g / 2, y1 - g * .9, .08), W(c, y1, .08), t, PALE)


# ================================================================ a great west tower
def tower(cx, cz):
    dirs = [v(0, 0, 1), v(0, 0, -1), v(1, 0, 0), v(-1, 0, 0)]
    c = v(cx, 0, cz)
    for y0, y1, half in ((0, 21, 13), (21, 45, 12.6), (45, 71, 11.2)):
        shaft((cx, cz), y0, y1, half * 2, half * 2)
        for N in dirs:
            W = Wall(c + N * half, N)
            if y0 < 45:
                for s in (-1, 1):
                    window(W, s * 5.4, y0 + 3.0, 5.0, y1 - y0 - 7.0, 2, 2, .5, 4.2)
                for k, (d, w) in enumerate(((3.4, 2.6), (2.4, 2.1), (1.5, 1.5))):  # middle buttress
                    a, b = y0 + (y1 - y0) * k / 3, y0 + (y1 - y0) * (k + 1) / 3
                    p = c + N * (half + d / 2); hx = abs(W.U) * w / 2 + abs(N) * d / 2
                    block((p - hx) + Y * a, (p + hx) + Y * b); ribs(Wall(c + N * (half + d), N), 0, a + .5, b - .6, w * .8, 2)
                p = c + N * (half + 2.7); pinnacle(p[0], p[2], y0 + (y1 - y0) * .62, 1.3, 13)
            else:
                window(W, 0, y0 + 3.0, 7.6, 21.5, 3, 3, .55, 7.0)
                for s in (-1, 1):
                    ribs(W, s * 8.2, y0 + 1, y1 - 2, 3.0, 2)
            a, b = W(-half, y1, .6), W(half, y1, .6); parapet(a, b)
        for sx in (-1, 1):  # corner buttresses, each a bundle of shafts that ends in pinnacles
            for sz in (-1, 1):
                k = [0, 21, 45].index(y0); out = (3.6, 3.0, 2.2)[k]
                x, z = cx + sx * half, cz + sz * half
                shaft((x, z), y0, y1 + 1.5, 4.6 - k * .5)
                for ox, oz in ((sx * out, 0), (0, sz * out)):
                    q = (x + ox * .8, z + oz * .8); w = 3.0 - k * .3; mid = y0 + (y1 - y0) * .55
                    shaft(q, y0, mid, w); shaft((x + ox * .55, z + oz * .55), mid, y1, w * .85)
                    N = v(np.sign(ox), 0, np.sign(oz)); ribs(Wall(v(q[0], 0, q[1]) + N * w / 2, N), 0, y0 + 1, mid - 1, w * .8, 2)
                    pinnacle(q[0], q[1], mid, w * .55, 11 - k); 
                    for e in (-1, 1):
                        t = v(-N[2], 0, N[0]) * e * w * .42; pinnacle(q[0] + t[0], q[1] + t[2], mid - 3, w * .30, 8, fine=False)
                    pinnacle(x + ox * .75, z + oz * .75, y1 - 2, w * .6, 14 - k)
                pinnacle(x + sx * out * .6, z + sz * out * .6, y1 - 6, 1.7, 17 - k)
    # the octagon, with a tall turret on each corner
    shaft((cx, cz), 71, 101, 19.5, 18.0, n=8)
    for k in range(8):
        a = k * np.pi / 4; N = v(np.cos(a), 0, np.sin(a)); W = Wall(c + N * 9.7, N)
        window(W, 0, 74, 4.9, 21, 2, 2, .42, 7.5)
        b = a + np.pi / 8; pinnacle(cx + np.cos(b) * 10.6, cz + np.sin(b) * 10.6, 84, 1.7, 25)
        q0 = c + v(np.cos(b), 0, np.sin(b)) * 10.4 + Y * 101; q1 = c + v(np.cos(b + np.pi / 4), 0, np.sin(b + np.pi / 4)) * 10.4 + Y * 101
        parapet(q0, q1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = cx + sx * 9.8, cz + sz * 9.8
            shaft((x, z), 71, 88, 4.0, 3.6, n=8); pinnacle(x, z, 86, 2.7, 25)
            for k in range(4):
                a = k * np.pi / 2 + np.pi / 4; pinnacle(x + np.cos(a) * 2.3, z + np.sin(a) * 2.3, 72, 1.0, 20, fine=False)
    spire(cx, cz, 101, 150, 8.6, 11)


def spire(cx, cz, y0, y1, r, rows, w=.95):
    """Open stonework: eight ribs, rings, and a web between them that the sky shows through."""
    at = lambda a, t: v(cx + np.cos(a) * r * (1 - t * .955), y0 + (y1 - y0) * t, cz + np.sin(a) * r * (1 - t * .955))
    for k in range(8):
        a = (k + .5) * np.pi / 4; o = v(np.cos(a), 0, np.sin(a)); b = a + np.pi / 4; m = (a + b) / 2
        bar(at(a, 0), at(a, 1), w, STONE, w * 1.2)
        crockets(at(a, 0) + o * w * .5, at(a, 1), o, (y1 - y0) / (rows * 2.3), w * 1.75)
        mid = lambda t: (at(a, t) + at(b, t)) / 2
        bar(mid(0), mid(.93), w * .40)
        for i in range(rows):
            t0 = 1 - (1 - i / rows) ** 1.0; t1 = (i + 1) / rows
            bar(at(a, t0), at(b, t0), w * .62)
            if i < rows - 2:
                h = (t0 + t1) / 2
                for p, q in ((at(a, t0), mid(h)), (at(b, t0), mid(h)), (mid(h), at(a, t1)), (mid(h), at(b, t1))):
                    bar(p, q, w * .36)
    tube([ring((cx, y0, cz), r * .62, 8), ring((cx, y0 + (y1 - y0) * .55, cz), r * .26, 8)], DARK)
    finial((cx, y1, cz), (y1 - y0) * .15)


# ================================================================ the long body
VAULT, RIDGE, AISLE = 43.0, 61.0, 20.0


def flyer(p, q, sag, w=1.0):
    """Flying buttress from the pier p up to the wall q."""
    p, q = np.asarray(p, float), np.asarray(q, float); last = None
    for t in np.linspace(0, 1, 9):
        a = p + (q - p) * t; a[1] = p[1] - sag + (q[1] - p[1] + sag * .4) * np.sin(t * np.pi / 2)
        if last is not None:
            bar(last, a, w, STONE, .9)
        last = a
    bar(p + Y * .6, q + Y * 1.4, w * .9, PALE, .8); crockets(p + Y, q + Y * 1.8, Y, 1.7, .6)
    for t in (.25, .45, .65):
        a = p + (q - p) * t; b = a.copy(); b[1] = p[1] - sag + (q[1] - p[1] + sag * .4) * np.sin(t * np.pi / 2); bar(b, a + Y * (.6 + t * .8), .3)


def pier(x, z, o, w, reach):
    """Buttress pier: x, z at the aisle wall, o outward."""
    s = v(-o[2], 0, o[0]); c = v(x, 0, z)
    for y0, y1, d in ((0, 9, reach), (9, 21, reach * .82), (21, 31, reach * .62)):
        m = c + o * (d / 2 - .8); h = abs(s) * w / 2 + abs(o) * (d / 2 + .8)
        if abs(o[0]) > .01 and abs(o[2]) > .01:
            shaft((m[0], m[2]), y0, y1, d * .9, n=4, turn=np.arctan2(o[2], o[0]) + np.pi / 4)
        else:
            block(m - h + Y * y0, m + h + Y * y1)
    e = c + o * reach * .5; W = Wall(c + o * (reach * .82), o); ribs(W, 0, 10, 20, w * .8, 2)
    pinnacle(e[0], e[2], 29, w * .85, 18)
    for k in (-1, 1):
        a = c + o * reach * .72 + s * k * w * .35; pinnacle(a[0], a[2], 18, w * .36, 11, fine=False)
    a = c + o * reach * .2; pinnacle(a[0], a[2], 30, w * .42, 11, fine=False)


def body(x0, x1, bays, s):
    N = v(0, 0, s); g = (x1 - x0) / bays
    block((x0, 0, min(0, s * 22)), (x1, AISLE, max(0, s * 22))); block((x0, AISLE, min(0, s * 7.8)), (x1, VAULT, max(0, s * 7.8)))
    quads([[x0, AISLE, s * 22], [x1, AISLE, s * 22], [x1, AISLE + 4, s * 7.8], [x0, AISLE + 4, s * 7.8]], [[0, 1, 2, 3]], SLATE)
    parapet((x0, AISLE, s * 22.4), (x1, AISLE, s * 22.4)); parapet((x0, VAULT, s * 8.4), (x1, VAULT, s * 8.4))
    quads([[x0, VAULT, s * 8.2], [x1, VAULT, s * 8.2], [x1, RIDGE, 0], [x0, RIDGE, 0]], [[0, 1, 2, 3]], SLATE)
    for i in range(int((x1 - x0) / 2.2)):  # seams of the lead roof
        x = x0 + i * 2.2; bar((x, VAULT, s * 8.25), (x, RIDGE, .05 * s), .18, SLATE)
    A, B = Wall((0, 0, s * 22), N), Wall((0, 0, s * 7.8), N)
    for i in range(bays):
        x = x0 + (i + .5) * g; u = x * s
        window(A, u, 4, g * .56, 13.5, 3, 2, .42)
        window(B, u, 25, g * .62, 16.5, 3, 2, .42, 5.0)
        tube([ring((x, AISLE, s * 17.5), 3.6, 4, np.pi / 4), ring((x, AISLE + 6.5, s * 17.5), .05, 4, np.pi / 4)], SLATE)
    for i in range(bays + 1):
        x = x0 + i * g
        pier(x, s * 22, N, 2.3, 5.2)
        shaft((x, s * 14.6), AISLE, 35, 1.8); pinnacle(x, s * 14.6, 33, 1.6, 14)
        for y in (26.5, 34):
            flyer((x, y - 4, s * 24), (x, y, s * 14.6), 4.5); flyer((x, y + .5, s * 14.6), (x, y + 5, s * 8), 3.5)
        pinnacle(x, s * 8.8, VAULT - 3, 1.1, 11)


def front(cx, s):
    """The arm of the cross that faces the traveller: three doors, one great window, one great gable."""
    N = v(0, 0, s); z = s * 40.0; W = Wall((0, 0, z), N); u = cx * s; lo, hi = min(0, z), max(0, z)
    block((cx - 8, 0, lo), (cx + 8, VAULT, hi)); block((cx - 22, 0, lo), (cx + 22, AISLE + 1, hi))
    for k in (-1, 1):
        quads([[cx + k * 8.2, VAULT, 0], [cx + k * 8.2, VAULT, z - s], [cx, RIDGE, z - s], [cx, RIDGE, 0]], [[0, 1, 2, 3]], SLATE)
        quads([[cx + k * 22, AISLE + 1, 0], [cx + k * 22, AISLE + 1, z], [cx + k * 8, AISLE + 5, z], [cx + k * 8, AISLE + 5, 0]], [[0, 1, 2, 3]], SLATE)
    # great window and gable
    window(W, u, 22.5, 10.4, 24.5, 4, 3, .6, 14.0)
    G = Wall((0, 0, z), N); g0, g1 = VAULT, 70.0
    quads([G(u - 8.4, g0, -.6), G(u + 8.4, g0, -.6), G(u, g1, -.6)], [[0, 1, 2, 2]], STONE)
    wimperg(G, u, g0, 17.4, g1, .3, STONE)
    for k in range(-5, 6):
        h = (1 - abs(k) * 1.45 / 8.6) * (g1 - g0) - 1.5
        if h > 1.5:
            bar(G(u + k * 1.45, g0, -.2), G(u + k * 1.45, g0 + h, -.2), .3)
    parapet(G(u - 8, g0, .9), G(u + 8, g0, .9)); parapet(G(u - 22, AISLE + 1, .7), G(u + 22, AISLE + 1, .7))
    for k in (-1, 1):
        x = cx + k * 9.6
        for y0, y1, w in ((0, 21, 4.4), (21, 36, 3.8), (36, 48, 3.3)):  # turrets beside the gable
            shaft((x, z + s * .6), y0, y1, w); ribs(Wall((x, 0, z + s * (.6 + w / 2)), N), 0, y0 + 1, y1 - .8, w * .8, 3)
            for e in (-1, 1):
                pinnacle(x + e * w * .45, z + s * (.6 + w * .5), y1 - 7, .75, 10, fine=False)
        pinnacle(x, z + s * .6, 46, 2.9, 24)
        x = cx + k * 22.3
        for y0, y1, w in ((0, 13, 4.6), (13, 25, 3.8), (25, 33, 3.0)):
            shaft((x, z + s * .4), y0, y1, w); ribs(Wall((x, 0, z + s * (.4 + w / 2)), N), 0, y0 + 1, y1 - .8, w * .8, 3)
            pinnacle(x + k * w * .4, z + s * (.4 + w * .5), y1 - 6, .8, 10, fine=False)
        pinnacle(x, z + s * .4, 32, 2.5, 20)
        for y in (28, 35):
            flyer((x, y - 3, z - s * 1), (cx + k * 8.5, y + 6.5, z - s * 1), 5.0, 1.2)
        block((min(cx + k * 8, cx + k * 21), AISLE, min(z - s * 4, z - s * 1)), (max(cx + k * 8, cx + k * 21), 29.5, max(z - s * 4, z - s * 1)))
        window(Wall((0, 0, z - s * 1), N), (cx + k * 15.2) * s, 22.5, 4.6, 6.2, 3, 1, .4); parapet((cx + k * 9, 29.5, z - s), (cx + k * 21, 29.5, z - s))
        window(W, (cx + k * 15.6) * s, 0, 5.0, 10.2, 1, 4, .45, 6.8, .6, door=True)
        for e in (-1, 1):
            pinnacle(cx + k * 15.6 + e * 4.9, z + s * 2.0, 0, 1.2, 17)
        for i in range(3):  # piers and flyers down the side of the arm
            zz = s * (27 + i * 5.5); pinnacle(cx + k * 22, zz, 19, 1.8, 20); flyer((cx + k * 22, 26, zz), (cx + k * 8.4, 36, zz), 4.5)
    window(W, u, 0, 7.8, 14.8, 1, 5, .5, 10.5, .62, door=True)
    for e in (-1, 1):
        pinnacle(cx + e * 6.4, z + s * 3.2, 0, 1.3, 21)


def choir(cx, s=1):
    """The far end: a half round of chapels under a thicket of pinnacles."""
    n = 7; a = np.linspace(-np.pi / 2, np.pi / 2, n + 1)
    for r, y0, y1 in ((22, 0, AISLE), (8, AISLE, VAULT)):
        P = [v(cx + np.cos(t) * r, y, np.sin(t) * r) for y in (y0, y1) for t in a]
        quads(P, [[i, i + n + 1, i + n + 2, i + 1] for i in range(n)], STONE)
    top = v(cx, RIDGE, 0)
    for i in range(n):
        t = (a[i] + a[i + 1]) / 2; N = v(np.cos(t), 0, np.sin(t)); p, q = (v(cx + np.cos(k) * 8.2, VAULT, np.sin(k) * 8.2) for k in (a[i], a[i + 1]))
        quads([p, q, top], [[0, 2, 1, 1]], SLATE)
        k = np.cos((a[1] - a[0]) / 2)
        window(Wall(v(cx, 0, 0) + N * 22 * k, N), 0, 4, 5.2, 13.5, 2, 2, .42, 5); window(Wall(v(cx, 0, 0) + N * 8 * k, N), 0, 25, 2.3, 16, 2, 1, .3, 3.5)
        e0, e1 = (v(cx + np.cos(k) * 22.3, AISLE, np.sin(k) * 22.3) for k in (a[i], a[i + 1])); parapet(e0, e1); parapet(p, q)
        tube([ring((cx + N[0] * 16, AISLE, N[2] * 16), 5, 8), ring((cx + N[0] * 16, AISLE + 8, N[2] * 16), .1, 8)], SLATE)
    for t in np.linspace(-np.pi / 2, np.pi / 2, 2 * n + 1):
        o = v(np.cos(t), 0, np.sin(t)); p = v(cx, 0, 0) + o * 22
        pier(p[0], p[2], o, 1.7, 5.0)
        m = v(cx, 0, 0) + o * 14.5; shaft((m[0], m[2]), AISLE, 35, 1.4); pinnacle(m[0], m[2], 33, 1.4, 14)
        for y in (26.5, 34):
            flyer(v(cx, y - 4, 0) + o * 24, v(cx, y, 0) + o * 14.5, 4.5, .8); flyer(v(cx, y + .5, 0) + o * 14.5, v(cx, y + 5, 0) + o * 8, 3.5, .8)
        m = v(cx, 0, 0) + o * 8.8; pinnacle(m[0], m[2], VAULT - 3, .8, 9, fine=False)


# ================================================================ the rock, the wall and the town
def ground(x, z):
    r = np.sqrt((x / 128) ** 2 + (z / 84) ** 2)
    p = (x, 0 * x, z)
    rough = noise(p, .045, 3) * .5 + noise(p, .10, 5) * .3 + noise(p, .23, 9) * .16
    fall = np.clip(r - .92, 0, None)
    return -1.0 - 62 * (1 - np.exp(-(fall * 1.9) ** 1.25)) + rough * 13 * step(.9, 1.25, r) + .5 * rough


def hill():
    n, m = 190, 150
    x, z = np.meshgrid(np.linspace(-330, 330, n), np.linspace(-190, 270, m), indexing="ij"); y = ground(x, z)
    P = np.stack([x, y, z], -1).reshape(-1, 3); i = (np.arange(n - 1)[:, None] * m + np.arange(m - 1)[None]).reshape(-1)
    quads(P, np.stack([i, i + 1, i + m + 1, i + m], 1), ROCK)


def curtain():
    """The outer wall, low on the slope and long past its best."""
    k = 34; a = np.linspace(0, 2 * np.pi, k + 1)
    P = [v(np.cos(t) * 146, 0, 4 + np.sin(t) * 100) for t in a]
    for i in range(k):
        p, q = P[i], P[i + 1]; y = min(ground(p[0], p[2]), ground(q[0], q[2])) - 6; d = q - p; L = np.linalg.norm(d); d /= L
        for j in range(int(L / 2.3)):  # each merlon its own height, some gone
            h = 15 - (6 * rng.random() if rng.random() < .22 else rng.random() * .5) - (3 if noise((p[0] + j, 0 * L, p[2]), .11, 2) > .35 else 0)
            c = p + d * (j + .5) * 2.3; bar(c + Y * y, c + Y * (y + h), 2.4, STONE, 2.6, d)
            if j % 2 == 0:
                bar(c + Y * (y + h), c + Y * (y + h + 1.7), 1.3, STONE, 1.0, d)
        if i % 2 == 0:
            y0 = ground(p[0], p[2]) - 8; h = rng.uniform(22, 30); w = rng.uniform(7, 9.5); t = np.arctan2(d[2], d[0]) + np.pi / 4
            shaft((p[0], p[2]), y0, y0 + h, w * 1.06, w, turn=t); shaft((p[0], p[2]), y0 + h, y0 + h + 1.2, w * 1.14, w * 1.14, turn=t)
            for m in range(4):
                b = t + m * np.pi / 2; e0, e1 = (v(p[0] + np.cos(b + n) * w * .76, y0 + h + 1.2, p[2] + np.sin(b + n) * w * .76) for n in (0, np.pi / 2))
                for n in range(4):
                    if rng.random() > .18:
                        c = e0 + (e1 - e0) * (n + .5) / 4; shaft((c[0], c[2]), c[1], c[1] + rng.uniform(1.2, 2.0), 1.3, turn=t)


def town():
    n = 0
    while n < 210:
        t = rng.uniform(.10, .92) * np.pi; k = rng.uniform(1.12, 1.6)
        x, z = np.cos(t) * 142 * k, 4 + np.sin(t) * 96 * k; y = ground(x, z)
        w, L, h = rng.uniform(5, 8), rng.uniform(8, 14), rng.uniform(5, 10); a = t + np.pi / 2 + rng.normal(0, .35)
        U, S = v(np.cos(a), 0, np.sin(a)), v(-np.sin(a), 0, np.cos(a)); c = v(x, y - 4, z); top = c + Y * (4 + h); r = w * rng.uniform(.9, 1.3)
        P = [top + U * i * L / 2 + S * j * w / 2 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; B = [p - Y * (4 + h) for p in P]; R = [top - U * L / 2 + Y * r, top + U * L / 2 + Y * r]
        quads(B + P + R, [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 7, 8, 8], [6, 5, 9, 9]], DARK); quads(P + R, [[0, 1, 5, 4], [2, 3, 4, 5]], SLATE)
        if rng.random() < .16:
            e = top - Y * h * .5 + S * (w / 2 + .1); quads([e - U * .5, e + U * .5, e + U * .5 + Y * 1.3, e - U * .5 + Y * 1.3], [[0, 1, 2, 3]], (.9, .42, .14, .6))
        n += 1


def finish(cell=1.25, soot_k=1.0):
    """Everything built so far as one mesh, darkened where stone crowds stone. Clears the bench."""
    A = np.concatenate(faces); C = np.concatenate(cols)
    n0 = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]) + np.cross(A[:, 2] - A[:, 0], A[:, 3] - A[:, 0])
    keep = np.linalg.norm(n0, axis=1) > 1e-7; A, C, n0 = A[keep], C[keep], n0[keep]
    N = n0 / np.linalg.norm(n0, axis=1, keepdims=True)
    # crowding: how much stone stands around each point, from a blurred count of the surface
    lo = A.reshape(-1, 3).min(0) - 6; dim = np.ceil((A.reshape(-1, 3).max(0) + 6 - lo) / cell).astype(int)
    occ = np.zeros(dim, F); area = np.linalg.norm(n0, axis=1) * .5
    for a in (.17, .5, .83):
        for b in (.17, .5, .83):
            p = (A[:, 0] * (1 - a) + A[:, 1] * a) * (1 - b) + (A[:, 3] * (1 - a) + A[:, 2] * a) * b
            np.add.at(occ, tuple(((p - lo) / cell).astype(int).T), (area / 9).astype(F))
    occ = np.minimum(occ, cell ** 2 * 1.6)
    P = A.reshape(-1, 3); Nv = np.repeat(N, 4, 0); shade = np.zeros(len(P))
    for sig, off, w in ((1.1, 1.28 * cell, .55), (3.2, 3.6 * cell, .85)):
        shade += w * map_coordinates(gaussian_filter(occ, sig), ((P + Nv * off - lo) / cell - .5).T, order=1)
    shade = np.clip(1.12 - shade * .95, .16, 1)
    Cv = np.repeat(C, 4, 0); soot = 1 + noise((P[:, 0], P[:, 1] * .25, P[:, 2]), .35, 4) * .22 + noise((P[:, 0], P[:, 1], P[:, 2]), .09, 8) * .18
    Cv[:, :3] *= (shade * np.where(Cv[:, 3] > .3, 1, soot))[:, None]
    i = np.arange(len(A)) * 4
    T = np.concatenate([np.stack([i, i + 1, i + 2], 1), np.stack([i, i + 2, i + 3], 1)[np.linalg.norm(A[:, 2] - A[:, 3], axis=1) > 1e-6]]).astype(np.uint32)
    faces.clear(); cols.clear()
    return P.astype(F), Nv.astype(F), T, np.clip(Cv, 0, 1).astype(F)


if __name__ == "__main__":
    for z in (15.8, -15.8):
        tower(-59, z)
    block((-72, 0, -5), (-46, 48, 5)); window(Wall((-72, 0, 0), v(-1, 0, 0)), 0, 24, 8.5, 20, 4, 3, .5, 10)
    for s in (1, -1):
        body(-45, -12, 4, s); body(32, 54, 3, s); front(10, s)
    block((-12, 0, -22), (32, AISLE, 22)); choir(54)
    spire(10, 0, 66, 104, 3.4, 9, .55); shaft((10, 0), 54, 67, 7.4, 6.6, n=8)
    for k in range(8):
        pinnacle(10 + np.cos(k * np.pi / 4) * 3.7, np.sin(k * np.pi / 4) * 3.7, 60, .7, 12, fine=False)
    curtain(); town()  # the rock itself belongs to the land (tools/build_atarax.py)
    M = finish()
    write_glb(ROOT / "assets/models/indrel.glb", {"Indrel": dict(at=(0, 0, 0), surfaces={"castle": M})})
    print(f"indrel: {len(M[2])} tris, {len(M[0])} points")
