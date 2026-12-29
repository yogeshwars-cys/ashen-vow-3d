"""What the cult left lying about: corpses in every state, gallows, stakes, pyres, heaps, burnt houses, dead trees, swamp growth, and the
pillars round Basetone. Used by tools/build_kit.py. Names that begin with "tall_" are seen from far off, the rest only from close by.
Bodies come from art_src/dead.npz (tools/sculpt_dead.py); vertex alpha .75 is flesh."""
import numpy as np
import build_indrel as B
from build_indrel import v, Y, block, shaft, tube, ring, quads
from sculpt import ROOT

K = None  # build_kit itself: its tones, its dice, its solid bodies
DEAD = dict(np.load(ROOT / "art_src/dead.npz"))
EXTRA = []  # meshes that are already whole
CHAR, SOOT, BONE, ROPE, BARK, MOSS, IRON, GORE = (.030, .027, .025, .2), (.050, .045, .042, 0), (.34, .30, .225, .75), (.17, .14, .09, .75), (.072, .060, .050, .75), (.034, .038, .020, .75), (.050, .042, .036, .75), (.034, .007, .006, .75)


def euler(x=0, y=0, z=0):
    x, y, z = np.radians((x, y, z)); X = np.array([[1, 0, 0], [0, np.cos(x), -np.sin(x)], [0, np.sin(x), np.cos(x)]]); Q = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]]); Z = np.array([[np.cos(z), -np.sin(z), 0], [np.sin(z), np.cos(z), 0], [0, 0, 1]]); return Q @ X @ Z


def body(name, at=(0, 0, 0), turn=(0, 0, 0), s=1.0, fine=1, shade=1.0, char=0.0):
    M = euler(*turn); P, N, T, C = (DEAD[f"{name}{fine}_{q}"] for q in "PNTC"); k = shade * K.R.uniform(.75, 1.1); C = C[:, :3] * k * 1.25
    if char:
        C = C * (1 - char) + np.array([.012, .011, .011]) * char
    EXTRA.append(((P @ M.T * s + at).astype(np.float32), (N @ M.T).astype(np.float32), T.astype(np.uint32), np.c_[C, np.full(len(C), .75)].astype(np.float32)))


def rope(pts, r, col, n=5, top=True):
    """A tube through points; r a number or one a point."""
    if col[3] == .75 and n > 4:  # bark, skin and bone are round
        return smooth(pts, r, col, n)
    P = np.asarray(pts, float); r = np.broadcast_to(r, len(P)); d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9; s = np.cross(d[0], (0, 1, 0) if abs(d[0][1]) < .9 else (1, 0, 0)); rings = []
    for p, q, t in zip(P, r, d):
        s = s - t * (s @ t); s /= np.linalg.norm(s) + 1e-9; u = np.cross(t, s); a = np.arange(n) * 2 * np.pi / n; rings.append(p + (np.cos(a)[:, None] * s + np.sin(a)[:, None] * u) * q)
    tube(rings, col, top)


def smooth(pts, r, col, n):
    """The same, bent finely and with soft normals."""
    P = np.asarray(pts, float); r = np.broadcast_to(r, len(P)).astype(float); m = max(2, 2 * (len(P) - 1) + 1) if len(P) > 2 else 2; u = np.linspace(0, len(P) - 1, m); i = np.clip(u.astype(int), 0, len(P) - 2); t = (u - i)[:, None]; at = lambda k: P[np.clip(k, 0, len(P) - 1)]
    Q = .5 * (2 * at(i) + (at(i + 1) - at(i - 1)) * t + (2 * at(i - 1) - 5 * at(i) + 4 * at(i + 1) - at(i + 2)) * t ** 2 + (3 * at(i) - at(i - 1) - 3 * at(i + 1) + at(i + 2)) * t ** 3); q = np.interp(u, np.arange(len(P)), r)
    d = np.gradient(Q, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9; s = np.cross(d[0], (0, 1, 0) if abs(d[0][1]) < .9 else (1, 0, 0)); a = np.arange(n) * 2 * np.pi / n; V, N, C = [], [], []; k0 = K.R.uniform(0, 6)
    for j, (p, w, e) in enumerate(zip(Q, q, d)):
        s = s - e * (s @ e); s /= np.linalg.norm(s) + 1e-9; o = np.cos(a)[:, None] * s + np.sin(a)[:, None] * np.cross(e, s); b = 1 + (.10 * np.sin(a * 3 + k0 + j * .7) + .06 * np.sin(a * 2 - j * 1.1)) * (w > .06); V.append(p + o * (w * b)[:, None]); N.append(o); C.append(np.tile(np.array(col[:3]) * (.9 + .2 * np.sin(j * 1.7 + k0) ** 2), (n, 1)) * (.8 + .35 * (o[:, 1:2] * .5 + .5)))
    V.append(Q[-1:] + d[-1:] * q[-1] * .6); N.append(d[-1:]); C.append(np.array([col[:3]])); L = len(Q); T = [[j * n + x, (j + 1) * n + x, (j + 1) * n + (x + 1) % n] for j in range(L - 1) for x in range(n)] + [[j * n + x, (j + 1) * n + (x + 1) % n, j * n + (x + 1) % n] for j in range(L - 1) for x in range(n)] + [[(L - 1) * n + x, L * n, (L - 1) * n + (x + 1) % n] for x in range(n)]
    V, N, C, T = np.concatenate(V), np.concatenate(N), np.concatenate(C), np.array(T); g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); T = T[:, ::-1] if (g * N[T[:, 0]]).sum() < 0 else T
    EXTRA.append((V.astype(np.float32), N.astype(np.float32), T.astype(np.uint32), np.c_[C, np.full(len(C), .75)].astype(np.float32)))


def twig(p, d, r, L, deep, col, droop=0.0, wild=.55, tips=None):
    """One crooked branch and all that grows from it."""
    R = K.R; n = 5; pts = [np.asarray(p, float)]; d = np.asarray(d, float) / np.linalg.norm(d)
    for i in range(n):
        d = d + R.normal(0, wild * .42, 3) + v(0, -droop * .2, 0); d /= np.linalg.norm(d); pts.append(pts[-1] + d * L / n)
    rope(pts, np.linspace(r, r * .45, n + 1), K.tone(col, .15), 9 if r > .15 else 6 if r > .05 else 5 if r > .02 else 4)
    if tips is not None and deep <= 1:
        tips.append(pts[-2])
    if deep:
        for i in range(R.integers(2, 4)):
            j = R.integers(2, n + 1); e = d + R.normal(0, .75, 3) + v(0, .15, 0); twig(pts[j], e, r * (1 - .55 * j / n) * .62, L * R.uniform(.55, .8), deep - 1, col, droop, wild, tips)


def moss(p, L):
    R = K.R; w = R.uniform(.012, .045); P = []
    for t in (0, .35, .7, 1):
        x = p + v(R.normal(0, .04), -L * t, R.normal(0, .04)); P += [x - v(w * (1 - t * .8), 0, .02), x + v(w * (1 - t * .8), 0, .02)]
    f = [[0, 1, 3, 2], [2, 3, 5, 4], [4, 5, 7, 6]]; c = K.tone(MOSS, .3); quads(P, f, c); quads(P, [q[::-1] for q in f], c)


def noose(top, neck):
    rope([top, (top + neck) / 2 + v(.01, 0, .01), neck], .018, ROPE); tube([ring(neck - Y * .02, .085, 8), ring(neck + Y * .03, .08, 8)], ROPE)


def beam(a, b, w, col=CHAR):
    B.bar(np.asarray(a, float), np.asarray(b, float), w, K.tone(col, .3))


def blood(x, z, r):
    n = 22; a = np.arange(n) * 2 * np.pi / n; q = r * (.85 + .16 * np.sin(a * 2 + x) + .12 * np.sin(a * 5 + z) + K.R.uniform(-.09, .09, n)); P = np.stack([x + np.cos(a) * q, np.full(n, .035), z + np.sin(a) * q * .8], 1); quads(np.concatenate([P, [[x, .05, z]]]), [[(i + 1) % n, i, n, n] for i in range(n)], GORE)


# ---------------------------------------------------------------- the dead on the ground
def lone(name, **more):
    return lambda: (blood(0, 0, .55), body(name, **more))


def scraps():
    R = K.R; blood(0, 0, .7)
    for n in ("arm", "leg", "hand", "head", "arm", "trunk"):
        body(n, (R.normal(0, .55), {"trunk": .13, "head": .10, "leg": .08}.get(n, .05), R.normal(0, .55)), (90 + R.normal(0, 8), R.uniform(0, 360), R.uniform(0, 360) if n == "head" else R.normal(0, 12)))


def heap(n=17, wide=1.55, high=1.25, char=0.0):
    """The dead thrown on top of each other."""
    R = K.R; names = ["lies_a", "lies_b", "curled", "slumped", "strung", "skewered"] if not char else ["burned", "burned_b", "curled", "lies_b"]
    for i in range(n):
        t = i / n; a = i * 2.4 + R.normal(0, .3); r = wide * (1 - t) ** .6 * R.uniform(.6, 1.0); body(names[i % len(names)], (np.cos(a) * r, high * t ** .9 * .95 - .05, np.sin(a) * r), (R.normal(0, 24) + (90 if names[i % len(names)] in ("strung", "skewered") else 0), R.uniform(0, 360), R.normal(0, 22)), fine=0 if i % 6 else 1, shade=.55 + .5 * t, char=char * R.uniform(.7, 1))
    for i in range(9):
        a = R.uniform(0, 6.3); r = wide * R.uniform(.9, 1.35); body(["arm", "leg", "hand", "head"][i % 4], (np.cos(a) * r, R.uniform(.05, .4), np.sin(a) * r), tuple(R.uniform(0, 360, 3)), fine=0, char=char)
    blood(0, 0, wide * 1.35); A = np.arange(8) * np.pi / 4; K.hull([(np.cos(a) * q, y, np.sin(a) * q) for a in A for y, q in ((-.2, wide * 1.05), (high * .55, wide * .75), (high * .95, .3))])


def bones():
    """The ribs of something larger than a horse."""
    R = K.R; rope([(-1.9 + i * .38, .16 + .10 * np.sin(i * .5), .05 * np.sin(i)) for i in range(11)], .085, BONE, 6)
    for i in range(8):
        for s in (-1, 1):
            if R.random() < .86:
                x = -1.4 + i * .36; h = 1.0 * np.sin((i + 1.3) / 9.4 * np.pi) + .25; k = R.uniform(.55, 1); rope([(x + .02 * j, .2 + h * np.sin(j / 7 * 2.5 * k), s * (.06 + h * .72 * (1 - np.cos(j / 7 * 2.4 * k)) * .62)) for j in range(8)], np.linspace(.040, .015, 8), K.tone(BONE, .15), 5)
    P = [(2.05, .22, 0), (2.4, .26, 0), (2.75, .16, 0), (3.05, .10, 0)]; rope(P, [.15, .20, .13, .07], BONE, 7)
    for s in (-1, 1):
        rope([(2.2, .36, s * .13), (2.1, .62, s * .30), (2.3, .85, s * .42)], [.05, .035, .008], BONE); rope([(R.uniform(-1.5, 1), .05, s * R.uniform(.8, 1.4)), (R.uniform(-1.5, 1), .05, s * R.uniform(.9, 1.7))], [.05, .04], BONE)


def skulls():
    R = K.R; k = 0
    for ly, n in enumerate((9, 6, 3, 1)):
        for i in range(n):
            a = i * 2 * np.pi / n + ly * .5; r = .36 * (1 - ly / 4) ** .8 if n > 1 else 0; body("head", (np.cos(a) * r, .10 + ly * .17, np.sin(a) * r), (R.normal(0, 14), np.degrees(-a) - 90 + R.normal(0, 25), R.normal(0, 14)), 1.0, 0, shade=.9); k += 1
    for i in range(3):
        a = i * 2.1; shaft((np.cos(a) * .3, np.sin(a) * .3), 0, .09 + .1 * R.random(), .07, .05, (.42, .36, .27, .75), n=6)


# ---------------------------------------------------------------- the dead put up for others to see
def gallows():
    beam((0, -.8, 0), (.05, 4.3, 0), .22, K.DWOOD); beam((-.5, 4.15, 0), (2.7, 4.2, 0), .18, K.DWOOD); beam((.1, 3.2, 0), (1.1, 4.15, 0), .13, K.DWOOD)
    for x, y, t in ((1.15, 2.95, 20), (2.35, 2.6, -70)):
        noose(v(x, 4.15, 0), v(x, y, 0)); body("hanged", (x, y, 0), (0, t, 0), 1.0)
    K.sround(0, 0, .22, -.8, 4, 6)


def gibbet():
    """An iron cage with what is left of a man."""
    R = K.R; beam((0, -.8, 0), (0, 5.0, 0), .24, K.DWOOD); beam((-.4, 4.85, 0), (1.9, 4.9, 0), .18, K.DWOOD); beam((0, 3.8, 0), (.95, 4.8, 0), .13, K.DWOOD); c = v(1.55, 0, 0); rope([c + Y * 4.85, c + Y * 4.25], .03, IRON)
    for i in range(8):
        a = i * np.pi / 4; rope([c + v(np.cos(a) * r, y, np.sin(a) * r) for y, r in ((2.05, .30), (2.4, .42), (3.4, .42), (3.9, .30), (4.25, .03))], .016, IRON, 4)
    for y, r in ((2.1, .32), (2.75, .43), (3.4, .43)):
        rope([c + v(np.cos(a) * r, y, np.sin(a) * r) for a in np.linspace(0, 2 * np.pi, 13)], .018, IRON, 4)
    body("burned_b", c + v(0, 2.12, .02), (0, R.uniform(0, 360), 0), .92, char=.5); K.sround(0, 0, .22, -.8, 4, 6)


def strung():
    for s in (-1, 1):
        beam((s * 1.3, -.8, 0), (s * .1, 4.4, 0), .15, K.DWOOD)
    beam((-1.0, 2.2, .03), (1.0, 2.25, .03), .10, K.DWOOD); noose(v(0, 4.3, 0), v(.03, 3.6, .1)); body("strung", (0, 3.65, .12), (0, 170, 0)); blood(0, .15, .5)
    for s in (-1, 1):
        K.sround(s * 1.1, 0, .2, 0, 2, 5)


def impaled(n=1):
    R = K.R
    for i in range(n):
        x = (i - (n - 1) / 2) * 2.3 + R.normal(0, .2); z = R.normal(0, .35); h = R.uniform(2.1, 3.0); lean = R.normal(0, .12, 2); k = R.choice(["impaled", "impaled", "skewered"]); q = v(x + lean[0], h, z + lean[1]); rope([(x, -.7, z), (q[0], h - .5, q[2]), (q[0] + lean[0] * .4, h + .85, q[2] + .02)], [.085, .07, .008], K.tone(K.DWOOD), 6)
        body(k, q, (R.normal(0, 8), R.uniform(-60, 60) + 180, R.normal(0, 8)), 1.0); rope([(x + .07, h - .3, z), (x + .06, h - 1.2, z), (x + .05, .2, z)], [.03, .022, .02], GORE, 5); blood(x, z, .5); K.sround(x, z, .14, -.7, h, 5)


def pyre():
    """Three burnt to a post, and the wood that did it."""
    R = K.R; beam((0, -.6, 0), (0, 3.6, 0), .26)
    for i in range(3):
        a = i * 2.09 + .4; body("impaled" if i else "hanged", (np.cos(a) * .24, 2.2 if i else 2.55, np.sin(a) * .24), (0, np.degrees(-a) - 90, 0), 1.0, char=.93)
    for y in (1.6, 2.1, 2.5):
        tube([ring((0, y, 0), .34, 9), ring((0, y + .05, 0), .34, 9)], IRON)
    for i in range(30):
        a = R.uniform(0, 6.3); r = R.uniform(.5, 1.5); q = v(np.cos(a) * r, .1 + (1.5 - r) * .45, np.sin(a) * r); d = v(-np.cos(a), .55, -np.sin(a)) * R.uniform(.5, .9) + R.normal(0, .15, 3); beam(q - d * .6, q + d * .5, R.uniform(.06, .15))
    body("burned", (1.3, .1, .9), (0, 60, 0)); body("burned_b", (-1.5, .35, .5), (70, 200, 0)); K.sround(0, 0, 1.0, -.6, .9, 8); K.sround(0, 0, .3, 0, 3.4, 6)


def snakepole():
    """The mark of the swamp: a dead man's head among nailed snakes."""
    R = K.R; beam((0, -.8, 0), (.04, 3.1, 0), .15, K.DWOOD); beam((-.7, 2.45, 0), (.7, 2.55, 0), .09, K.DWOOD); body("head", (.03, 3.2, -.02), (8, 180, 6), 1.1)
    for i in range(6):
        x = -.6 + i * .24; L = R.uniform(.7, 1.6); f = R.uniform(4, 7); rope([(x + .07 * np.sin(t * f), 2.5 - t * L, .07 + .04 * np.cos(t * f)) for t in np.linspace(0, 1, 9)], np.r_[.012, np.full(6, .034), .03, .006], K.tone((.060, .064, .034, .75), .3), 6)
    K.sround(0, 0, .15, -.8, 3, 5)


# ---------------------------------------------------------------- what is left of the living
def shell(L=10, w=7, seed=0):
    """A house after the fire: a black frame, half its walls, its roof in the room."""
    R = K.R; h = 2.9
    for x in np.linspace(-L / 2, L / 2, 5):
        for s in (-1, 1):
            t = h * R.uniform(.35, 1.0) if R.random() < .45 else h; beam((x, -.6, s * w / 2), (x + R.normal(0, .06), t, s * w / 2 + R.normal(0, .06)), .26); K.sround(x, s * w / 2, .22, -.6, t, 5)
        if R.random() < .75:
            s = R.choice([-1, 1]); beam((x, h, s * w / 2), (x + R.normal(0, .1), h + 2.9 * R.uniform(.6, 1), 0), .20)
            if R.random() < .5:
                beam((x, h, -s * w / 2), (x + R.normal(0, .1), h + 2.7, .0), .20)
    beam((-L / 2, h + 2.8, 0), (L * .12, h + 2.6, .1), .22); beam((L * .10, h + 2.4, 0), (L * .42, .4, 1.0), .22)
    for s in (-1, 1):
        beam((-L / 2, h, s * w / 2), (L / 2 * R.uniform(.1, 1), h - .1, s * w / 2), .22)
        for i in range(int(L / .42)):
            x = -L / 2 + (i + .5) * .42; t = h * np.clip(.62 + .5 * np.sin(x * 1.1 + s + seed) + R.normal(0, .14), 0, 1)
            if t > .35 and not (s > 0 and abs(x) < .75):
                K.plank(v(x, -.3, s * w / 2), v(x + R.normal(0, .03), t, s * w / 2), .39, .07, v(0, 0, s), K.tone(CHAR if R.random() < .75 else K.DWOOD, .4)); K.sbox(x - .22, -.3, s * w / 2 - .12, x + .22, t, s * w / 2 + .12)
    for e in (-1, 1):
        n = int(w / 1.0)
        for i in range(n):
            z = -w / 2 + (i + .5) * w / n; t = h * np.clip(.55 + .4 * np.cos(z * 1.3 + e + seed), .1, 1); shaft((e * L / 2, z), -.6, t, 1.0, .92, K.tone(SOOT, .3)); K.sbox(e * L / 2 - .5, -.6, z - .5, e * L / 2 + .5, t, z + .5)
    shaft((-L / 2 + 1.2, -w / 2 + 1), -.6, h + 3.2, 1.35, 1.0, K.tone(SOOT, .2)); K.sbox(-L / 2 + .5, -.6, -w / 2 + .3, -L / 2 + 1.9, h + 3, -w / 2 + 1.7)
    for i in range(34):
        q = v(R.uniform(-L * .42, L * .42), R.uniform(.05, .35), R.uniform(-w * .4, w * .4)); d = R.normal(0, 1, 3) * [1, .22, 1]; d *= R.uniform(.4, 1.5) / np.linalg.norm(d); beam(q - d, q + d, R.uniform(.07, .2))
    body("burned", (L * .18, .08, -.6), (0, 40, 0)); body("burned_b", (L * .30, .42, 1.3), (60, 130, 0)); body("slumped", (-L * .2, .0, w / 2 - .55), (0, 0, 0), char=.75)


def wreck():
    """A cart on its side, stripped, and those who pushed it."""
    R = K.R; n0 = len(B.faces); K.cart(); M = euler(74, 0, 4)
    for i in range(n0, len(B.faces)):
        B.faces[i] = B.faces[i] @ M.T + v(0, 1.02, 0)
    K.SOLIDS.clear(); K.sbox(-1.6, 0, -.7, 1.8, 1.7, .7); body("lies_a", (1.0, 0, 1.7), (0, 30, 0)); body("curled", (-1.5, 0, 1.4), (0, 200, 0)); blood(1.0, 1.7, .6)
    for i in range(5):
        beam((R.uniform(-2.5, 2.5), .08, R.uniform(.9, 2.6)), (R.uniform(-2.5, 2.5), .10, R.uniform(.9, 2.6)), .10, K.WOOD)


def rubble_dead():
    R = K.R; K.rubble(24, (1.5, 1.2), 0, .75, SOOT)
    for i in range(6):
        a = R.uniform(0, 6.3); beam((np.cos(a) * 1.2, .05, np.sin(a) * 1.0), (-np.cos(a) * .5, R.uniform(.5, 1.6), -np.sin(a) * .5), .15)
    body("arm", (.8, .42, .6), (150, 40, 20)); body("slumped", (-.9, .1, 1.1), (0, 20, 0), char=.4); K.sround(0, 0, 1.2, -.3, .5, 7)


# ---------------------------------------------------------------- what grows here
def tree(h=8.0, r=.42, deep=3, hang=0, seed=0, mossy=False, roots=7):
    """Dead, twisted, bare. Some of them bear fruit."""
    R = K.R; tips = []; lean = R.normal(0, .10, 2); pts = [v(0, -.8, 0)]
    for i in range(1, 7):
        t = i / 6; pts.append(v(lean[0] * h * t + R.normal(0, .12), h * .62 * t, lean[1] * h * t + R.normal(0, .12)))
    rope(pts, r * np.array([1.5, 1.12, .95, .85, .78, .70, .55]), K.tone(BARK, .12), 10)
    for i in range(roots):
        a = i * 2 * np.pi / roots + R.normal(0, .2); q = v(np.cos(a), 0, np.sin(a)); L = r * R.uniform(3, 6); rope([q * r * .6 + Y * r * 1.7, q * L * .4 + Y * r * .8, q * L * .75 + Y * r * .15 + v(-q[2], 0, q[0]) * .2, q * L - Y * .3], r * np.array([.5, .36, .25, .1]), K.tone(BARK, .15), 6)
    for i in range(6):
        a = i * 1.05 + R.normal(0, .25); j = R.integers(3, 7); d = v(np.cos(a), R.uniform(.15, .9), np.sin(a)); twig(pts[j], d, r * (.62 - .05 * (j - 3)), h * R.uniform(.38, .55), deep - 1, BARK, .3 if not mossy else .7, .62, tips)
    K.sround(0, 0, r * 1.15, -.8, h * .55, 7)
    if hang:
        low = sorted((t for t in tips if t[1] > 3.5 and np.hypot(t[0], t[2]) > 1.2), key=lambda t: t[1])[:hang * 2:2]
        for t in low:
            y = max(t[1] - R.uniform(.7, 1.6), 2.0); noose(t, v(t[0], y, t[2])); body("hanged", (t[0], y, t[2]), (0, R.uniform(0, 360), 0))
    if mossy:
        for t in tips:
            for _ in range(9):
                moss(t + R.normal(0, .30, 3) * [1, .3, 1], R.uniform(.3, 1.7))


def stump():
    R = K.R; n = 11; a = np.arange(n) * 2 * np.pi / n; rope([(0, -.5, 0), (0, .15, 0), (0, .5, 0)], [.62, .44, .36], K.tone(BARK), 9)
    for q in a:
        x = v(np.cos(q), 0, np.sin(q)); B.bar(x * .30 + Y * .3, x * .30 + Y * R.uniform(.35, .8), .16, K.tone(BARK, .3)); rope([x * .36 + Y * .3, x * .8 + Y * .08, x * 1.3 - Y * .2], [.15, .09, .03], K.tone(BARK), 5)
    K.sround(0, 0, .45, -.5, .7, 6)


def log():
    R = K.R; pts = [v(-2.6 + i * .87, .28 + .05 * np.sin(i * 1.7), .12 * np.sin(i * 1.1)) for i in range(7)]; rope(pts, [.34, .33, .31, .30, .27, .25, .20], K.tone(BARK), 9)
    for i in range(5):
        a = R.uniform(-.4, 3.5); twig(pts[R.integers(1, 6)], v(R.normal(0, .4), np.sin(a), np.cos(a)), .07, R.uniform(.6, 1.5), 1, BARK)
    K.sbox(-2.6, 0, -.3, 2.6, .55, .3)


def reeds():
    R = K.R
    for i in range(46):
        a, r = R.uniform(0, 6.3), R.uniform(0, 1.0) ** .7 * 1.1; p = v(np.cos(a) * r, -.6, np.sin(a) * r); h = R.uniform(1.0, 2.3); d = R.normal(0, .16, 2); w = .018; c = K.tone((.125, .105, .055, .75) if R.random() < .6 else (.075, .078, .036, .75), .3); s = R.uniform(0, 3.1); s = v(np.cos(s), 0, np.sin(s)) * w
        q = [p, p + v(d[0] * .3, h * .55, d[1] * .3), p + v(d[0], h, d[1]) + (v(d[0] * 2.5, -.25, d[1] * 2.5) if R.random() < .3 else 0)]; P = [q[0] - s, q[0] + s, q[1] - s, q[1] + s, q[2] - s * .2, q[2] + s * .2]; quads(P, [[0, 1, 3, 2], [2, 3, 5, 4]], c); quads(P, [[2, 3, 1, 0], [4, 5, 3, 2]], c)
        if R.random() < .22:
            shaft((q[2][0], q[2][2]), q[2][1] - .1, q[2][1] + .12, .05, .045, K.tone((.055, .036, .022, .75)), n=5)


def knees():
    """Roots that stand out of the water, with things caught in them."""
    R = K.R
    for i in range(9):
        a = i * .7 + R.normal(0, .2); r = R.uniform(.3, 1.2); p = v(np.cos(a) * r, 0, np.sin(a) * r); h = R.uniform(.5, 1.5); q = p + v(R.normal(0, .5), 0, R.normal(0, .5)); rope([p - Y * .8, p + Y * h * .7, (p + q) / 2 + Y * h, q + Y * h * .6, q - Y * .8], [.13, .10, .085, .09, .12], K.tone(BARK), 6)
    body("arm", (.3, .45, .2), (30, 60, 80)); body("slumped", (-.7, -.35, .5), (0, 40, 10), shade=.6); K.sround(0, 0, .9, -.5, .7, 6)


def pillar():
    """What feeds the swamp: a black stone older than the town, with a serpent cut into it, stuck full of the drained."""
    from sculpt import noise
    R = K.R; n = 7; hs = [-1.5, .0, .5, .55, 2.2, 4.0, 5.4, 6.2, 6.9]; ws = [1.55, 1.5, 1.35, 1.02, .95, .84, .74, .60, .05]; tube([ring((.10 * np.sin(y * .8), y, .06 * np.cos(y)), w, n, y * .09) for y, w in zip(hs, ws)], (.060, .052, .058, 0))
    for y in (1.3, 2.9, 4.6):
        tube([ring((.10 * np.sin(y * .8), y + d, .06 * np.cos(y)), w, n, y * .09) for d, w in ((0, .97), (.08, 1.06), (.2, 1.06), (.28, .92))], K.tone((.075, .065, .070, 0)), False)
    t = np.linspace(0, 1, 60); r = 1.12 - .30 * t; a = t * 2 * np.pi * 3.3; rope(np.stack([np.cos(a) * r + .1 * np.sin(t * 5), .35 + t * 5.6, np.sin(a) * r], 1), np.r_[np.linspace(.04, .20, 12), np.full(38, .20), np.linspace(.20, .26, 6), .24, .20, .12, .04], (.105, .090, .092, 0), 8)
    for i in range(5):
        q = i * 1.26 + .5; y = R.uniform(1.4, 3.2); d = v(np.cos(q), 0, np.sin(q)); rope([d * .5 + Y * (y + .25), d * 1.5 + Y * (y - .1)], [.05, .006], IRON); body("impaled" if i % 2 else "hanged", d * 1.12 + Y * (y - .35 if i % 2 else y + .15), (0, np.degrees(-q) + 90 + 180, 0), .96, shade=.8)
    heap(7, 1.9, .5); K.SOLIDS.clear(); K.sround(0, 0, 1.55, -1.5, 5.0, 8)


def lamp_post():
    pass


ALL = dict(
    part_arm=lambda: body("arm"), part_leg=lambda: body("leg"), part_head=lambda: body("head"), part_hand=lambda: body("hand"), part_trunk=lambda: body("trunk"),  # loose, for the serpent
    dead_a=lone("lies_a"), dead_b=lone("lies_b"), dead_c=lone("curled"), dead_d=lone("slumped"), dead_e=lone("burned"), dead_f=lone("burned_b", turn=(12, 0, 0), at=(0, -.06, 0)), scraps=scraps, bones=bones, skulls=skulls, wreck=wreck, ruin_pile=rubble_dead,
    stump=stump, log=log, reeds=reeds, knees=knees, strung=strung, snakepole=snakepole,
    heap=heap, heap_black=lambda: heap(14, 1.5, 1.0, .9), tall_gallows=gallows, tall_gibbet=gibbet, tall_impaled_a=lambda: impaled(1), tall_impaled_b=lambda: impaled(4), tall_pyre=pyre,
    tall_shell_a=lambda: shell(10, 7), tall_shell_b=lambda: shell(8, 6.2, 2), tall_oak_a=lambda: tree(9, .5, 3, 3), tall_oak_b=lambda: tree(7, .36, 3), tall_oak_c=lambda: tree(5.4, .27, 3), tall_cypress_a=lambda: tree(10, .62, 3, 1, mossy=True, roots=11), tall_cypress_b=lambda: tree(7.5, .42, 3, 0, mossy=True, roots=9), tall_pillar=pillar,
)
