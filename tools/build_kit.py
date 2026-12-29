"""The buildings of Atarax, after the owner's reference pictures: stone and timber houses under split-plank roofs, broken round
towers, walls, windmills, ruined arches, and the causeway to Indrel. Vertex alpha says what a face is made of:
0 stone, .2 timber, .4 roof planks, .6 cloth, .8 dark opening, 1 lit window.
`<piece>_in` is the same building opened up: real doors and windows, a floor, furniture. It is shown only from close by.
python tools/build_kit.py  ->  assets/models/kit.glb (one node a piece), assets/map/solids.json (convex bodies to walk into)"""
import json, sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import build_indrel as B
from build_indrel import v, Y, Wall, bar, block, shaft, tube, ring, quads, window, wimperg, pinnacle, arch, finish, finial, ribs
from sculpt import write_glb, ROOT
import kit_dead as D

STONE, DSTONE, WOOD, DWOOD, PLANK, CLOTH, HOLE, LIT = (.30, .275, .245, 0), (.20, .185, .17, 0), (.165, .125, .092, .2), (.095, .073, .056, .2), (.195, .158, .125, .4), (.30, .045, .035, .6), (.012, .010, .009, .8), (.95, .42, .13, 1)
DARK, IWOOD, IPLANK, STRAW = (.115, .102, .09, 0), (.085, .064, .047, .2), (.105, .084, .064, .4), (.20, .165, .095, .4)
R = np.random.default_rng(7); Q2 = np.random.default_rng(8)  # the second is for what only the opened building has, so both keep the same outside
INSIDE, SOLIDS = False, []


def hull(P):
    SOLIDS.append([[round(float(q), 3) for q in p] for p in P])


def sbox(x0, y0, z0, x1, y1, z1):
    hull([(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)])


def sround(x, z, r, y0, y1, n=10, r1=None):
    hull([(x + np.cos(a) * q, y, z + np.sin(a) * q) for a in np.arange(n) * 2 * np.pi / n for y, q in ((y0, r), (y1, r1 or r))])


def tone2(c, a=.2):
    k = 1 + Q2.uniform(-a, a); return (c[0] * k, c[1] * k, c[2] * k, c[3])


def slab(x0, y0, z0, x1, y1, z1, col, solid=False):
    block((x0, y0, z0), (x1, y1, z1), tone2(col))
    if solid:
        sbox(x0, y0, z0, x1, y1, z1)


def cut_out(first, W, holes):
    """Opens holes (u, y, w, h) in every face made since `first` on wall W, by drawing what stands in them to the nearest edge."""
    U, O = np.asarray(W.U, float), np.asarray(W(0, 0), float)
    for i in range(first, len(B.faces)):
        P = B.faces[i]; u = (P - O) @ U; y = P[..., 1].copy(); near = abs((P - O) @ np.asarray(W.N, float)) < .75
        for c, y0, w, h in holes:
            a, b, lo, hi = c - w / 2, c + w / 2, y0, y0 + h; ins = near & (u > a) & (u < b) & (y > lo) & (y < hi)
            if ins.any():
                d = np.stack([u - a, b - u, y - lo if y0 > .05 else np.where(y < .16, y, 9.0), hi - y], -1); k = d.argmin(-1); nu = np.where(ins & (k == 0), a, np.where(ins & (k == 1), b, u)); P = P + (nu - u)[..., None] * U; u = nu
                y = np.where(ins & (k == 2), lo, np.where(ins & (k == 3), hi, y)); P[..., 1] = y
        B.faces[i] = P


def inner(W, a, b, y0, y1, holes, t=.34, out=.10, col=DARK):
    """The inside of a wall, with its openings and their reveals, and the bodies that stop a man."""
    us = sorted({a, b, *[np.clip(q, a, b) for c, _, w, _ in holes for q in (c - w / 2, c + w / 2)]}); ys = sorted({y0, y1, *[np.clip(q, y0, y1) for _, y, _, h in holes for q in (y, y + h)]}); c = tone2(col, .1)
    free = lambda u, y: not any(abs(u - q[0]) < q[2] / 2 and q[1] < y < q[1] + q[3] for q in holes)
    for p, q in zip(us[:-1], us[1:]):
        run = None
        for lo, hi in zip(ys[:-1], ys[1:]):
            if q - p < .01 or hi - lo < .01:
                continue
            if free((p + q) / 2, (lo + hi) / 2):
                quads([W(p, lo, -t), W(q, lo, -t), W(q, hi, -t), W(p, hi, -t)], [[3, 2, 1, 0]], c); run = (run[0] if run else lo, hi)
            elif run:
                body(W, p, q, *run, t); run = None
        if run:
            body(W, p, q, *run, t)
    for u, y, w, h in holes:
        P = [W(u + sx * w / 2, y + sy * h, z) for z in (out, -t) for sx, sy in ((-1, 0), (1, 0), (1, 1), (-1, 1))]; quads(P, [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], tone2(col))


def body(W, p, q, lo, hi, t):
    hull([W(u, -2.5 if lo < .05 else y, z) if y == lo else W(u, y, z) for u in (p, q) for y in (lo, hi) for z in (.12, -t)])


def tone(c, a=.22):
    k = 1 + R.uniform(-a, a); return (c[0] * k, c[1] * k * R.uniform(.96, 1.03), c[2] * k * R.uniform(.93, 1.04), c[3])


def plank(a, b, w, t, up, col):
    """A flat board from a to b, `up` its face."""
    bar(a, b, w, col, t, np.cross(np.asarray(b) - a, up))


def roof(L, half, eave, top, over=.7, tiers=3, gone=.06, sag=.35, hole=None, col=PLANK):
    """Two slopes of overlapping split planks. The ridge runs along x."""
    for s in (-1, 1):
        n = int((L + over * 1.2) / .40)
        for k in range(tiers):
            for i in range(n):
                x = -(L + over * 1.2) / 2 + (i + .5) * (L + over * 1.2) / n; dip = sag * np.sin(np.pi * np.clip(x / L + .5, 0, 1))
                if R.random() < gone or (hole and hole[0] < x < hole[1] and hole[2] == s and k / tiers < hole[3]):
                    continue
                t0, t1 = k / tiers, (k + 1.28) / tiers  # from the ridge down
                at = lambda t: v(x, top - (top - eave) * t - dip * (1 - .5 * t), s * (half + over * .8) * t * (1 if k < tiers - 1 or t < 1 else 1))
                a, b = at(max(t0 - .03, 0)), at(min(t1, 1.10) + R.uniform(-.05, .05)); out = v(0, half + over, s * (top - eave)); out /= np.linalg.norm(out)
                lift = out * (.05 + (tiers - k) * .055 + R.uniform(0, .05)); j = v(R.normal(0, .035), 0, 0)
                plank(a + lift, b + lift + out * R.uniform(0, .07) + j, .40 * R.uniform(.86, 1.06), .05, out, tone(col, .30))
    for i in range(int(L / 1.6) + 1):  # ridge boards
        x = -L / 2 + i * 1.6; d = lambda q: sag * np.sin(np.pi * np.clip(q / L + .5, 0, 1))
        if R.random() > .2:
            bar(v(x, top + .22 - d(x), 0), v(x + 1.7, top + .22 - d(x + 1.7) + R.uniform(-.06, .06), 0), .34, tone(WOOD), .10)


def rafters(L, half, eave, top, x0, x1):
    for x in np.arange(x0, x1, 1.1):
        for s in (-1, 1):
            bar(v(x, top - .2, 0), v(x + R.normal(0, .08), eave - .1, s * half), .16, tone(DWOOD))
        bar(v(x, (top + eave) / 2, -half * .5), v(x, (top + eave) / 2, half * .5), .13, tone(DWOOD))


def masonry(a, b, y0, y1, N, bw=.95, bh=.48, col=STONE, cut=None, bulge=.10):
    """A face of rough blocks from a to b."""
    a, b = np.asarray(a, float), np.asarray(b, float); L = np.linalg.norm(b - a); U = (b - a) / L; rows = max(1, int((y1 - y0) / bh))
    for r in range(rows):
        h = (y1 - y0) / rows; y = y0 + r * h; u = -R.uniform(0, bw)
        while u < L:
            w = bw * R.uniform(.6, 1.35); p, q = max(u, 0), min(u + w, L); u += w
            if q - p < .12 or (cut and y + h * .5 > cut((p + q) / 2)):
                continue
            d = R.uniform(0, bulge); e = .035; c = tone(col, .24)
            P = [a + U * p + Y * y, a + U * q + Y * y, a + U * q + Y * (y + h), a + U * p + Y * (y + h)]
            Q = [a + U * (p + e) + Y * (y + e) + N * d, a + U * (q - e) + Y * (y + e) + N * d, a + U * (q - e) + Y * (y + h - e) + N * d, a + U * (p + e) + Y * (y + h - e) + N * d]
            quads(P + Q, [[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], c)


def opening(W, u, y, w, h, lit=False, door=False):
    if INSIDE and not lit:
        HOLES.append((u, y, w, h))
    P = [W(u - w / 2, y, .12), W(u + w / 2, y, .12), W(u + w / 2, y + h, .12), W(u - w / 2, y + h, .12)]
    if not INSIDE or lit:
        quads(P, [[0, 1, 2, 3]], LIT if lit else HOLE)
    for a, b in ((0, 3), (1, 2)):
        bar(P[a], P[b], .16, tone(DWOOD), .22, W.U)
    bar(W(u - w / 2 - .2, y + h, .14), W(u + w / 2 + .2, y + h, .14), .20, tone(DWOOD))
    if not door:
        bar(W(u, y, .16), W(u, y + h, .16), .06, DWOOD); bar(W(u - w / 2, y + h / 2, .16), W(u + w / 2, y + h / 2, .16), .06, DWOOD)
    elif INSIDE:  # the leaf stands open, inside
        for k in range(4):
            plank(W(u - w / 2 + .03, y + .06, -.42 - k * .28), W(u - w / 2 + .03, y + h * .97, -.42 - k * .28), .27, .05, W.U, tone2(WOOD))


def framed(W, a, b, y0, y1, gable=None):
    """Timber frame with boards between; `gable` is the height of its point."""
    n = max(2, int((b - a) / .32))
    for i in range(n):
        u = a + (i + .5) * (b - a) / n; h = y1 if gable is None else y0 + (gable - y0) * (1 - abs(2 * (u - a) / (b - a) - 1))
        if h - y0 > .2 and R.random() > .05:
            plank(W(u, y0, .04), W(u + R.normal(0, .02), h - R.uniform(0, .10), .04), (b - a) / n * .97, .06, W.N, tone(WOOD, .28))
    m = max(2, int((b - a) / 2.1))
    for i in range(m + 1):
        u = a + i * (b - a) / m; h = y1 if gable is None else y0 + (gable - y0) * (1 - abs(2 * (u - a) / (b - a) - 1))
        bar(W(u, y0, .12), W(u, h, .12), .22, tone(DWOOD))
        if i < m and R.random() < .8:
            h2 = y1 if gable is None else y0 + (gable - y0) * (1 - abs(2 * (u + (b - a) / m - a) / (b - a) - 1)); f = R.random() < .5
            bar(W(u if f else u + (b - a) / m, y0, .11), W(u + (b - a) / m if f else u, max(min(h, h2), y0 + .3), .11), .17, tone(DWOOD))
    bar(W(a, y0, .16), W(b, y0, .16), .26, tone(DWOOD))
    if gable is None:
        bar(W(a, y1, .16), W(b, y1, .16), .24, tone(DWOOD))


def house(L, D, stone, wall, rise, *, frame=True, chimney=None, porch=False, hole=None, lit=0, tiers=3, deep=2.5):
    """Ridge along x. `stone` metres of masonry, then timber up to `wall`."""
    hx, hz = L / 2, D / 2; found = []
    if not INSIDE:
        block((-hx + .1, -deep, -hz + .1), (hx - .1, wall, hz - .1), HOLE if hole else DSTONE)
    sides = [(Wall((0, 0, hz), v(0, 0, 1)), hx), (Wall((0, 0, -hz), v(0, 0, -1)), hx), (Wall((hx, 0, 0), v(1, 0, 0)), hz), (Wall((-hx, 0, 0), v(-1, 0, 0)), hz)]
    for k, (W, h) in enumerate(sides):
        HOLES.clear(); first = len(B.faces)
        masonry(W(-h, 0), W(h, 0), -deep, stone, W.N)
        if wall > stone + .3:
            framed(W, -h, h, stone, wall)
        if k > 1:
            framed(W, -h, h, wall, wall + rise, gable=wall + rise - .15)
        last = len(B.faces); n = max(1, int(h * 2 / 3.6))
        for i in range(n):
            u = -h + (i + .5) * 2 * h / n + R.uniform(-.4, .4); y = 1.1 if wall < 3.6 else (1.1 if R.random() < .5 else wall - 1.7)
            if k == 0 and i == n // 2:
                opening(W, u, 0, 1.3, 2.2, door=True)
            elif R.random() < .75:
                opening(W, u, y, .85, 1.05, lit=lit > 0 and R.random() < lit)
        if INSIDE:
            keep, B.faces[last:] = B.faces[last:], []; cut_out(first, W, HOLES); B.faces.extend(keep); inner(W, -h, h, 0, wall, list(HOLES)); found.append(list(HOLES))
            if k > 1:
                quads([W(-h, wall, -.2), W(h, wall, -.2), W(0, wall + rise - .2, -.2)], [[2, 1, 0, 0]], tone2(IWOOD))
    if INSIDE:
        rooms(L, D, wall, rise, chimney, found[0])
    for sx in (-1, 1):
        for sz in (-1, 1):
            shaft((sx * hx, sz * hz), -deep, stone + .1, .62, .55, tone(STONE))
    roof(L, hz, wall - .15, wall + rise, hole=hole, tiers=tiers)
    if hole:
        rafters(L, hz, wall, wall + rise, hole[0], hole[1])
    if chimney is not None:
        x, z = chimney
        for i in range(int((wall + rise + 1.3) / .5)):
            shaft((x + R.normal(0, .02), z + R.normal(0, .02)), i * .5, i * .5 + .5, R.uniform(.95, 1.1), col=tone(STONE), turn=np.pi / 4 + R.normal(0, .04))
    if porch:
        for x in (-hx * .7, 0, hx * .7):
            bar(v(x, -1, hz + 2.3), v(x + R.normal(0, .06), 2.3, hz + 2.3), .18, tone(DWOOD)); bar(v(x, 2.3, hz + 2.3), v(x, 2.9, hz), .14, tone(DWOOD))
        for i in range(int(L * .8 / .38)):
            if R.random() > .18:
                x = -L * .4 + i * .38; plank(v(x, 2.95, hz + .05), v(x + R.normal(0, .05), 2.25, hz + 2.7 + R.uniform(-.2, .2)), .36, .05, Y, tone(PLANK, .3))


def rooms(L, D, wall, rise, chimney, front):
    """Floor, beams and what people left behind."""
    hx, hz = L / 2 - .34, D / 2 - .34; n = int(D / .42)
    for i in range(n):
        z = -hz + (i + .5) * 2 * hz / n; plank(v(-hx, .03, z), v(hx, .03, z), 2 * hz / n * .97, .05, Y, tone2(IPLANK, .3))
    sbox(-hx - .3, -2.5, -hz - .3, hx + .3, .05, hz + .3)
    for s in (-1, 1):  # the roof, so that nothing falls through it
        hull([(x, y + q, z) for x in (-hx - .9, hx + .9) for y, z in ((wall - .3, s * (hz + .9)), (wall + rise - .1, 0)) for q in (0, .25)])
    for x in np.arange(-hx + 1, hx, 2.3):
        bar(v(x, wall + .05, -hz), v(x, wall + .05, hz), .2, tone2(IWOOD))
    door = front[len(front) // 2][0] if front else 0
    for u, y, w, h in front:
        if w > 1.2:
            door = u
    s = -1 if door > 0 else 1  # the free side of the room
    if chimney:
        x, z = chimney; slab(x - .9, 0, z - .8, x + .9, .32, z + .8, STONE, True)
        for q in (-.75, .75):
            slab(x + q - .15, .32, z - .7, x + q + .15, 1.5, z + .7, STONE)
        slab(x - .95, 1.5, z - .8, x + .95, 1.85, z + .8, STONE); slab(x - .6, 1.85, z - .55, x + .6, wall + .4, z + .55, STONE); sbox(x - .9, .3, z - .8, x + .9, 3, z + .8)
        for i in range(5):
            bar(v(x + Q2.normal(0, .2), .36, z - .4), v(x + Q2.normal(0, .2), .5, z + .4), .11, tone2((.02, .018, .016, .2)))
    if L > 7:
        x, z = s * hx * .30, -hz * .35
        for i in range(4):
            plank(v(x - .95, .82, z - .36 + i * .24), v(x + .95, .82, z - .36 + i * .24), .23, .05, Y, tone2(WOOD))
        for a in (-.8, .8):
            for b in (-.32, .32):
                bar(v(x + a, 0, z + b), v(x + a, .8, z + b), .09, tone2(DWOOD))
        sbox(x - .95, 0, z - .45, x + .95, .85, z + .45)
        for b in (-.85, .85):
            if Q2.random() < .8:
                q = Q2.uniform(-.2, .2); slab(x - .7 + q, .4, z + b - .14, x + .7 + q, .46, z + b + .14, WOOD); slab(x - .6 + q, 0, z + b - .1, x - .5 + q, .4, z + b + .1, DWOOD); slab(x + .5 + q, 0, z + b - .1, x + .6 + q, .4, z + b + .1, DWOOD)
        for i in range(4):  # bowls
            q = (x + Q2.uniform(-.7, .7), z + Q2.uniform(-.25, .25)); tube([ring((q[0], .85, q[1]), .06, 8), ring((q[0], .92, q[1]), .11, 8)], tone2(WOOD))
    x, z = s * (hx - .6), -hz + 1.15; slab(x - .5, 0, z - 1.05, x + .5, .38, z + 1.05, WOOD, True); slab(x - .44, .38, z - 1.0, x + .44, .5, z + 1.0, STRAW)  # bed
    for i in range(26):
        a = Q2.uniform(0, 6); p = v(x + Q2.uniform(-.42, .42), .52, z + Q2.uniform(-.95, .95)); bar(p, p + v(np.cos(a) * .3, Q2.uniform(-.02, .08), np.sin(a) * .3), .035, tone2(STRAW, .3))
    for k, y in enumerate((1.25, 1.75)):  # shelf and jars
        slab(-s * hx * .1 - .8, y, -hz + .02, -s * hx * .1 + .8, y + .04, -hz + .3, WOOD)
        for i in range(4):
            q = -s * hx * .1 - .6 + i * .4 + Q2.uniform(-.1, .1)
            if Q2.random() < .7:
                tube([ring((q, y + .04, -hz + .16), .06, 8), ring((q, y + .14, -hz + .16), .085, 8), ring((q, y + .22, -hz + .16), .05, 8)], tone2((.16, .09, .06, 0)))


HOLES = []


def round_tower(r, h, broken, deep=9, windows=3, taper=.94):
    n = int(2 * np.pi * r / 1.25); rows = int((h + deep) / .85); a0 = R.uniform(0, 6)
    top = lambda a: h - broken * h * (.5 + .5 * np.sin(a - a0)) ** 1.6 - (1.2 if int((a * r) / 1.7) % 2 else 0)
    for k in range(rows):
        y = -deep + k * .85; q = 1 - (1 - taper) * max(y, 0) / h; rr = r * q * (1.0 + (.03 if y < 1 else 0) + (.035 if abs(y - h * .52) < .5 else 0)); o = (k % 2) * .5
        for i in range(n):
            a, b = (i + o) * 2 * np.pi / n, (i + 1 + o) * 2 * np.pi / n; m = (a + b) / 2 % (2 * np.pi)
            if y + .4 > top(m):
                continue
            d = R.uniform(0, .13); e = .02; c = tone(STONE if R.random() > .12 else (.20, .21, .13, 0), .26); N = v(np.cos(m), 0, np.sin(m))
            P = [v(np.cos(t) * rr, yy, np.sin(t) * rr) for t, yy in ((b, y), (a, y), (a, y + .85), (b, y + .85))]
            Q = [v(np.cos(t) * (rr + d), yy, np.sin(t) * (rr + d)) for t, yy in ((b - e, y + .05), (a + e, y + .05), (a + e, y + .80), (b - e, y + .80))]
            up = y + 1.25 > top(m); I = [v(np.cos(t) * (rr - 1.5), yy, np.sin(t) * (rr - 1.5)) for t, yy in ((b, y), (a, y), (a, y + .85), (b, y + .85))]
            quads(P + Q, [[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], c); quads(I, [[1, 0, 3, 2]], DSTONE)
            if up or broken > .3:
                quads([P[3], P[2], I[2], I[3]], [[0, 1, 2, 3]], c); quads([P[0], P[3], I[3], I[0]], [[0, 1, 2, 3]], c); quads([P[1], P[2], I[2], I[1]], [[3, 2, 1, 0]], c)
    tube([ring((0, -deep, 0), r - 1.6, 16), ring((0, h * .30, 0), r - 1.6, 16)], HOLE)
    for i in range(windows):
        a = a0 + np.pi + i * 1.9; y = h * (.28 + .2 * i)
        if y + 3 < top(a % (2 * np.pi)):
            N = v(np.cos(a), 0, np.sin(a)); opening(Wall(N * (r * .985 + .05), N), 0, y, .9, 2.3)


def barrel(x, z, h=1.0, r=.36, lie=False):
    A = [ring((0, q * h, 0), r * k, 12) for q, k in ((0, .82), (.3, 1.0), (.7, 1.0), (1, .82))]; c = tone(WOOD); f = len(B.faces); tube(A, c)
    for q in (.16, .84):
        tube([ring((0, (q - .03) * h, 0), r * .93, 12), ring((0, (q + .03) * h, 0), r * .95, 12)], (.05, .045, .042, .2), False)
    for i in range(f, len(B.faces)):
        P = B.faces[i]; P = P[..., [1, 0, 2]] * [1, 1, -1] + [-h / 2, r * .98, 0] if lie else P; B.faces[i] = P + [x, 0, z]


def crate(x, y, z, s, turn=0):
    f = len(B.faces); block((-s / 2, 0, -s / 2), (s / 2, s, s / 2), tone(DWOOD))
    for a in (0, s):
        for k in (-1, 1):
            bar(v(-s / 2, a + (.05 if a == 0 else -.05), k * s / 2), v(s / 2, a + (.05 if a == 0 else -.05), k * s / 2), .1, tone(WOOD)); bar(v(k * s / 2, a + (.05 if a == 0 else -.05), -s / 2), v(k * s / 2, a + (.05 if a == 0 else -.05), s / 2), .1, tone(WOOD)); bar(v(k * s / 2, 0, (1 if a else -1) * s / 2), v(k * s / 2, s, (1 if a else -1) * s / 2), .1, tone(WOOD))
    for i in range(4):
        for k in (-1, 1):
            plank(v(-s / 2 + (i + .5) * s / 4, .06, k * (s / 2 + .01)), v(-s / 2 + (i + .5) * s / 4, s - .06, k * (s / 2 + .01)), s / 4 * .92, .03, v(0, 0, k), tone(PLANK)); plank(v(-s / 2 + (i + .5) * s / 4, s + .01, -s / 2), v(-s / 2 + (i + .5) * s / 4, s + .01, s / 2), s / 4 * .92, .03, Y, tone(PLANK))
    c, n = np.cos(turn), np.sin(turn)
    for i in range(f, len(B.faces)):
        P = B.faces[i]; B.faces[i] = np.stack([P[..., 0] * c + P[..., 2] * n + x, P[..., 1] + y, -P[..., 0] * n + P[..., 2] * c + z], -1)


def wheel(c, r, axis, lean=0.0):
    A = v(1, 0, 0) if axis == "x" else v(0, 0, 1); S = v(0, 0, 1) if axis == "x" else v(1, 0, 0); c = np.asarray(c, float); up = Y + S * 0 + A * lean; up /= np.linalg.norm(up); n = 14
    for i in range(n):
        a, b = i * 2 * np.pi / n, (i + 1) * 2 * np.pi / n; p = lambda t: c + (S * np.cos(t) + up * np.sin(t)) * r; bar(p(a), p(b), .09, tone(WOOD), .09)
        if i % 2 == 0:
            bar(c, p(a), .055, tone(WOOD))
    bar(c - A * .13, c + A * .13, .17, tone(DWOOD))


def cart():
    for i in range(6):
        plank(v(-1.4, .92, -.62 + i * .25), v(1.4, .92 + R.normal(0, .01), -.62 + i * .25), .235, .05, Y, tone(PLANK))
    for s in (-1, 1):
        for k in range(2):
            if R.random() < .85:
                plank(v(-1.4, 1.1 + k * .24, s * .78), v(1.4, 1.1 + k * .24, s * .78), .21, .05, v(0, 0, 1), tone(WOOD))
        for x in (-1.3, 0, 1.3):
            bar(v(x, .85, s * .82), v(x, 1.5, s * .82), .09, tone(DWOOD))
        wheel((.1, .62, s * 1.0), .62, "z"); bar(v(1.3, .9, s * .5), v(3.4, .30, s * .42), .1, tone(DWOOD))
    bar(v(.1, .62, -1), v(.1, .62, 1), .1, DWOOD); sbox(-1.45, 0, -1.05, 1.45, 1.5, 1.05)
    for i in range(9):
        a = R.uniform(-1.1, 1.1); shaft((a, R.uniform(-.4, .4)), .93, .93 + R.uniform(.15, .4), .5, .3, tone(STRAW), turn=R.uniform(0, 3))


def fence():
    for i in range(4):
        x = -3 + i * 2; bar(v(x, -.6, 0), v(x + R.normal(0, .08), R.uniform(1.0, 1.3), R.normal(0, .08)), .13, tone(DWOOD))
        for k in range(2):
            if i < 3 and R.random() < .8:
                y = .45 + k * .42; bar(v(x, y, .05), v(x + 2.05, y + R.normal(0, .09), .05), .10, tone(WOOD), .05)
    sbox(-3.1, -.6, -.12, 3.1, 1.15, .12)


def grave(kind):
    if kind == 0:
        c = tone(STONE); tube([np.array([[-.36, -.3, z], [-.36, .75, z], [-.2, .98, z], [.2, .98, z], [.36, .75, z], [.36, -.3, z]]) for z in (.09, -.09)], c)
        quads([[-.36, -.3, .09], [-.36, .75, .09], [-.2, .98, .09], [.2, .98, .09], [.36, .75, .09], [.36, -.3, .09]], [[0, 5, 4, 1], [1, 4, 3, 2]], c)
    else:
        bar(v(0, -.4, 0), v(.05, 1.35, 0), .13, tone(DWOOD)); bar(v(-.36, .95, .04), v(.42, 1.0, .04), .11, tone(DWOOD))
    for i in range(7):
        x = R.normal(0, .25); z = .3 + i * .27; shaft((x, z), -.3, .10 + .08 * np.sin(i / 6 * np.pi), .7, .4, tone((.09, .075, .06, 0)), turn=R.uniform(0, 3))


def well():
    n = 14
    for k in range(3):
        for i in range(n):
            a = (i + k % 2 * .5) * 2 * np.pi / n; shaft((np.cos(a) * 1.0, np.sin(a) * 1.0), -.4 + k * .42, .02 + k * .42, .48, col=tone(STONE), turn=-a)
    tube([ring((0, .3, 0), .82, 14), ring((0, .31, 0), .02, 14)], HOLE)
    for s in (-1, 1):
        bar(v(s * 1.1, 0, 0), v(s * 1.05, 2.4, 0), .16, tone(DWOOD))
    bar(v(-1.3, 2.35, 0), v(1.3, 2.3, 0), .16, tone(DWOOD)); bar(v(0, 2.3, 0), v(0, 1.3, 0), .03, tone(STRAW)); barrel(.55, 1.5, .5, .22); sround(0, 0, 1.25, -.4, .95)


def stakes(body_=True):
    """A post with someone on it, wrapped and faceless."""
    bar(v(0, -.8, 0), v(.06, 3.4, 0), .17, tone(DWOOD)); bar(v(-.85, 2.75, .02), v(.85, 2.7, .02), .11, tone(DWOOD)); c = tone((.17, .145, .115, 0)); n = 10
    rs = [(1.05, .05), (1.15, .13), (1.6, .17), (2.05, .20), (2.45, .25), (2.68, .20), (2.76, .08), (2.84, .09), (2.98, .125), (3.12, .10), (3.18, .02)]; tube([np.stack([np.cos(a := np.arange(n) * 2 * np.pi / n) * r * 1.15 + .02, np.full(n, y - .06 * (y > 2.7)), np.sin(a) * r * .8 + .17 + (.10 if y > 2.7 else 0)], 1) for y, r in rs], c)
    for s in (-1, 1):
        bar(v(s * .2, 2.58, .15), v(s * .82, 2.74, .08), .10, c)
    for y in (1.3, 1.9, 2.3):
        tube([ring((.02, y, .17), .235, 8), ring((.02, y + .05, .17), .235, 8)], tone(STRAW))
    for i in range(3):
        x = -.12 + i * .14; quads([[x, 1.3, .36], [x + .14, 1.3, .36], [x + .13, .55 + R.random() * .4, .32], [x + .02, .5 + R.random() * .4, .32]], [[3, 2, 1, 0]], tone((.12, .02, .018, 0)))
    sround(0, .05, .28, -.8, 3.2, 8)


def totem():
    """The Nadis sign: a ring of thorn wood with one slit, on a pole hung with bones."""
    bar(v(0, -.8, 0), v(0, 3.3, 0), .2, tone(DWOOD)); n = 18
    for j in range(3):
        for i in range(n):
            a, b = i * 2 * np.pi / n, (i + 1) * 2 * np.pi / n; q = lambda t, k: v(np.cos(t) * (1.0 + .07 * np.sin(t * 5 + j * 2)), 4.2 + np.sin(t) * (1.0 + .07 * np.cos(t * 4 + j)), .06 * np.sin(t * 3 + j * 2)); bar(q(a, j), q(b, j), .075, tone(DWOOD))
            if (i + j) % 3 == 0:
                d = v(np.cos(a), np.sin(a), R.normal(0, .3)); bar(q(a, j), q(a, j) + d * R.uniform(.2, .42), .035, tone(DWOOD))
    bar(v(-.75, 4.24, 0), v(.75, 4.24, 0), .06, tone((.45, .40, .32, 0))); bar(v(-.75, 4.10, 0), v(.75, 4.10, 0), .06, tone((.45, .40, .32, 0)))
    for i in range(7):
        x = -.6 + i * .2; y = 4.2 - np.sqrt(max(1 - x * x, 0)); L = R.uniform(.3, .9); bar(v(x, y, 0), v(x, y - L, .03), .015, tone(STRAW)); bar(v(x, y - L, .03), v(x + .03, y - L - .26, .03), .05, tone((.42, .37, .30, 0)))
    sround(0, 0, .2, -.8, 4, 6)


def boulder(s, flat, n=3):
    from sculpt import noise
    k = 7; g = np.linspace(-1, 1, k)
    for ax in range(3):
        for sg in (-1, 1):
            a, b = np.meshgrid(g, g, indexing="ij"); P = np.zeros((k, k, 3)); P[..., ax] = sg; P[..., (ax + 1) % 3] = a * sg; P[..., (ax + 2) % 3] = b; P /= np.linalg.norm(P, axis=-1, keepdims=True) ** .8
            q = P.reshape(-1, 3); r = 1 + noise((q[:, 0], q[:, 1], q[:, 2]), 1.1, s) * .34 + noise((q[:, 0], q[:, 1], q[:, 2]), 2.9, s + 5) * .12; q = q * r[:, None] * [1, flat, .82]
            quads(q, [[i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1, i * k + j + 1] for i in range(k - 1) for j in range(k - 1)], tone((.27, .255, .235, 0), .05))
    A = np.concatenate([f.reshape(-1, 3) for f in B.faces]); hull(A[R.permutation(len(A))[:40]] * .97)


def pile():
    for r in range(4):
        for i in range(6 - r):
            z = (i - (5 - r) / 2) * .3; bar(v(-.7 + R.normal(0, .06), .13 + r * .25, z), v(.7 + R.normal(0, .06), .13 + r * .25, z), .25, tone(DWOOD, .3))
    sbox(-.7, 0, -.9, .7, .95, .9)


def brazier():
    for i in range(3):
        a = i * 2.094; bar(v(np.cos(a) * .42, 0, np.sin(a) * .42), v(np.cos(a) * .2, .95, np.sin(a) * .2), .05, (.045, .04, .038, .2))
    tube([ring((0, .72, 0), .16, 12), ring((0, .85, 0), .34, 12), ring((0, 1.02, 0), .40, 12), ring((0, 1.02, 0), .36, 12), ring((0, .9, 0), .28, 12)], (.05, .044, .04, .2))
    for i in range(9):
        shaft((R.normal(0, .12), R.normal(0, .12)), .88, 1.02, .14, .08, (.9, .30, .08, 1), turn=R.uniform(0, 3))
    sround(0, 0, .42, 0, 1.0, 8)


def altar():
    slab(-1.5, -.6, -.75, 1.5, .16, .95, STONE); slab(-1.15, .16, -.5, 1.15, .95, .5, STONE); slab(-1.35, .95, -.62, 1.35, 1.12, .62, DSTONE); sbox(-1.35, -.6, -.62, 1.35, 1.12, .62)
    quads([[-1.0, 1.125, .60], [1.0, 1.125, .60], [1.0, 1.125, -.55], [-1.0, 1.125, -.55]], [[0, 1, 2, 3]], (.13, .02, .018, 0)); quads([[-1.0, 1.125, .63], [1.0, 1.125, .63], [.9, .45, .64], [-.95, .3, .64]], [[3, 2, 1, 0]], (.13, .02, .018, 0))


def shrine():
    slab(-.5, -.5, -.4, .5, .5, .4, STONE); slab(-.38, .5, -.3, .38, 1.5, -.2, STONE)
    for s in (-1, 1):
        slab(s * .38 - .06, .5, -.3, s * .38 + .06, 1.5, .25, STONE)
    for s in (-1, 1):
        plank(v(0, 1.95, -.02), v(s * .62, 1.45, -.02), .85, .07, v(s * .5, .62, 0), tone(PLANK))
    sbox(-.5, -.5, -.4, .5, 1.8, .4)


def signpost():
    bar(v(0, -.6, 0), v(.04, 2.5, 0), .15, tone(DWOOD))
    for i, (d, y) in enumerate(((1, 2.15), (-1, 1.8))):
        plank(v(d * -.15, y, .1), v(d * 1.15, y + R.normal(0, .05), .1), .26, .05, v(0, 0, 1), tone(PLANK)); plank(v(d * 1.12, y, .1), v(d * 1.32, y, .1), .14, .05, v(0, 0, 1), tone(PLANK))
    sround(0, 0, .12, -.6, 2.4, 6)


def rubble(n, wide, y=0, size=.8, col=STONE):
    for i in range(n):
        x, z = R.normal(0, wide[0]), R.normal(0, wide[1]); s = size * R.uniform(.4, 1.2); shaft((x, z), y - .6, y + s * R.uniform(.2, .9) * np.exp(-(x / wide[0]) ** 2 * .3), s, s * .85, tone(col), turn=R.uniform(0, 3))


def wall(L, h, t, broken=0.0, deep=6, crenel=True):
    a0 = R.uniform(0, 6); k = 1 if not broken else 10
    for i in range(k):
        a, b = i * L / k, (i + 1) * L / k; sbox(a - L / 2, -deep, -t / 2 - .08, b - L / 2, h - 1.1 - broken * h * (.5 + .5 * np.sin((a + b) / 2 / L * 5 + a0)) ** 1.3, t / 2 + .08)
    cut = lambda u: h - broken * h * (.5 + .5 * np.sin(u / L * 5 + a0)) ** 1.3 - (1.1 if crenel and int(u / 1.5) % 2 else 0) - (R.random() * .3)
    masonry((-L / 2, 0, t / 2), (L / 2, 0, t / 2), -deep, h, v(0, 0, 1), 1.25, .70, cut=cut, bulge=.13); masonry((L / 2, 0, -t / 2), (-L / 2, 0, -t / 2), -deep, h, v(0, 0, -1), 1.25, .70, cut=lambda u: cut(L - u), bulge=.13)
    for i in range(int(L / .9)):
        u = (i + .5) * .9; y = max(cut(u) - .5, -deep + 1); block((-L / 2 + u - .47, -deep, -t / 2 + .05), (-L / 2 + u + .47, y, t / 2 - .05), tone(DSTONE))
        if R.random() < .7:
            shaft((-L / 2 + u, R.uniform(-t * .25, t * .25)), y - .1, y + R.uniform(.2, .7), R.uniform(.6, 1.1), col=tone(STONE), turn=R.uniform(0, 1))


def windmill():
    round_tower(4.6, 21, .0, windows=4, taper=.74)
    shaft((0, 0), 11.2, 12.0, 11.2, 11.6, tone(DSTONE), n=12); tube([ring((0, 21, 0), 3.7, 12), ring((0, 22.6, 0), 3.4, 12), ring((0, 26, 0), .3, 12)], PLANK)
    hub = v(0, 21.2, 4.6); bar(v(0, 21.2, 0), hub + v(0, 0, .6), .7, DWOOD)
    for k, (ln, ok) in enumerate(((13, .9), (12, .6), (13.5, .8), (5, .3))):
        a = .5 + k * np.pi / 2; d = v(np.cos(a), np.sin(a), 0); s = v(-d[1], d[0], 0); bar(hub, hub + d * ln, .34, DWOOD)
        for i in range(2, int(ln / .8)):
            if R.random() < ok:
                bar(hub + d * i * .8 - s * .2, hub + d * i * .8 + s * R.uniform(1.2, 2.2), .12, tone(WOOD))
        for q in (1.0, 2.0):
            bar(hub + d * 1.6 + s * q, hub + d * ln * R.uniform(.75, .98) + s * q, .12, tone(WOOD))


def arches(n, w, h, t, broken=0.0, col=STONE, deep=8.0, gable=False):
    """A row of tall pointed openings, all that is left of something great."""
    pw = w * .30; W = Wall((0, 0, t / 2), v(0, 0, 1))
    for i in range(n + 1):
        x = (i - n / 2) * w; full = h * (1 - (broken * R.random() if broken else 0)); sbox(x - pw * .67, -deep, -t * .67, x + pw * .67, full, t * .67)
        for y0, y1, k in ((-deep, h * .25, 1.35), (h * .25, h * .62, 1.12), (h * .62, full, 1.0)):
            if y1 > y0:
                block((x - pw * k / 2, y0, -t * k / 2), (x + pw * k / 2, y1, t * k / 2), tone(col, .1))
                for s in (-1, 1):
                    bar(v(x + s * pw * k * .3, y0, t * k / 2), v(x + s * pw * k * .3, y1 - .3, t * k / 2), .25, col)
        if full > h * .93:
            pinnacle(x, 0, full - .5, pw * .55, h * .28, B.STONE[:3] + (0,))
        if i < n and R.random() > broken * .8:
            u = x + w / 2; q = arch(w - pw, h * .80); hs = h * .80 - (w - pw) * .866
            for a, b in zip(q[1:-2], q[2:-1]):
                A, C = v(u + a[0], a[1], 0), v(u + b[0], b[1], 0); bar(A, C, t * .8, tone(col, .1), .9)
                quads([A + v(0, 0, t * .32), C + v(0, 0, t * .32), v(C[0], h * .93, t * .32), v(A[0], h * .93, t * .32)], [[0, 1, 2, 3]], tone(col, .08)); quads([A - v(0, 0, t * .32), C - v(0, 0, t * .32), v(C[0], h * .93, -t * .32), v(A[0], h * .93, -t * .32)], [[3, 2, 1, 0]], tone(col, .08))
            bar(v(u - w / 2, h * .95, 0), v(u + w / 2, h * .95, 0), t * .95, tone(col, .1), .8)


def hall(x0, z0, x1, z1, top, sides, col=DARK, t=.8):
    """A stone building with one great room; `sides` gives the openings of the +z, -z, +x and -x walls, measured along each."""
    cx, cz, hx, hz = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
    for (W, h), holes in zip([(Wall((cx, 0, z1), v(0, 0, 1)), hx), (Wall((cx, 0, z0), v(0, 0, -1)), hx), (Wall((x1, 0, cz), v(1, 0, 0)), hz), (Wall((x0, 0, cz), v(-1, 0, 0)), hz)], sides):
        us = sorted({-h, h, *[q for c, _, w, _ in holes for q in (c - w / 2, c + w / 2)]}); ys = sorted({-5, top, *[q for _, y, _, g in holes for q in (y, y + g)]})
        for p, q in zip(us[:-1], us[1:]):
            for lo, hi in zip(ys[:-1], ys[1:]):
                if not any(abs((p + q) / 2 - c) < w / 2 and y < (lo + hi) / 2 < y + g for c, y, w, g in holes):
                    quads([W(p, lo), W(q, lo), W(q, hi), W(p, hi)], [[0, 1, 2, 3]], STONE)
        inner(W, -h + t, h - t, 0, top, holes, t, .02, col)
    nx, nz = int((x1 - x0) / 1.5), int((z1 - z0) / 1.5)
    for i in range(nx):
        for j in range(nz):
            a, b = x0 + (i + .5) * (x1 - x0) / nx, z0 + (j + .5) * (z1 - z0) / nz; y = Q2.uniform(0, .03); quads([[a - .73, y, b - .73], [a - .73, y, b + .73], [a + .73, y, b + .73], [a + .73, y, b - .73]], [[0, 1, 2, 3]], tone2(col, .3))
    sbox(x0, -5, z0, x1, .02, z1)


def drop_panes(first, box):
    """Takes the dark panes out of the openings that now lead somewhere."""
    lo, hi = np.array(box, float)
    for i in range(first, len(B.faces)):
        m = B.faces[i].mean(1); gone = (B.cols[i][:, 3] == .8) & (m > lo).all(1) & (m < hi).all(1); B.faces[i], B.cols[i] = B.faces[i][~gone], B.cols[i][~gone]


def chapel():
    door = [(0, 0, 2.6, 4.2)]; first = len(B.faces)
    if INSIDE:
        hall(-13, -5, 11, 5, 11, [[(-9 + 1 + i * 5.6, 2, 1.7, 5.6) for i in range(4)], [], door, []])
        for i in range(5):
            for s in (-1, 1):
                if Q2.random() < .8:
                    x = -8.5 + i * 3.1 + Q2.normal(0, .15); slab(x - .2, 0, s * 2.4 - 1.5, x + .2, .46, s * 2.4 + 1.5, WOOD, True); slab(x - .27, .46, s * 2.4 - 1.5, x - .19, 1.0, s * 2.4 + 1.5, WOOD)
    else:
        block((-13, -5, -5), (11, 11, 5), STONE)
        quads([[11.05, 0, 1.3], [11.05, 0, -1.3], [11.05, 4.2, -1.3], [11.05, 4.2, 1.3]], [[0, 1, 2, 3]], HOLE)
    for s in (-1, 1):
        shaft((11.2, s * 1.65), -2, 4.4, .7, .6, STONE)
    bar(v(11.2, 4.5, -2.1), v(11.2, 4.5, 2.1), .7, STONE); sbox(-21.4, -5, -4.3, -12.9, 30, 4.3); W = Wall((0, 0, 5), v(0, 0, 1))
    for i in range(4):
        window(W, -9 + i * 5.6, 2, 2.3, 7, 2, 2, .3, col=STONE, glass=HOLE); pinnacle(-11.8 + i * 5.6, 5.8, -4, 1.3, 20, STONE)
    pinnacle(10.6, 5.8, -4, 1.3, 20, STONE); roof(24, 5, 11, 18.5, hole=(-3, 6, 1, .7), tiers=5)
    for x in (-13, 11):
        quads([v(x, 11, -5), v(x, 11, 5), v(x, 18.3, 0)], [[0, 1, 2, 2], [2, 1, 0, 0]], STONE)
    shaft((-17, 0), -5, 25, 8.4, 7.8, STONE)
    for k in range(4):
        a = k * np.pi / 2; N = v(np.cos(a), 0, np.sin(a)); window(Wall(v(-17, 0, 0) + N * 3.95, N), 0, 14, 2.6, 8.5, 2, 2, .35, 3, col=STONE, glass=HOLE); b = a + np.pi / 4; pinnacle(-17 + np.cos(b) * 5.5, np.sin(b) * 5.5, 18, 1.2, 16, STONE)
    B.spire(-17, 0, 25, 47, 4.2, 7, .5)
    if INSIDE:
        drop_panes(first, ((-12, 1, 4.2), (10.5, 8, 5.6)))


def crypt():
    """The mouth of the Altar Catacombs: a gable, a stair and a black door."""
    W = Wall((0, 0, 6), v(0, 0, 1)); first = len(B.faces)
    if INSIDE:
        hall(-9, -8, 9, 6, 9, [[(0, 0, 3.4, 5.2)], [], [], []]); quads([[-9, 8.98, -8], [9, 8.98, -8], [9, 8.98, 6], [-9, 8.98, 6]], [[0, 1, 2, 3]], DARK); block((-9, 9, -8), (9, 9.3, 6), STONE)
        for x in (-4.6, 4.6):
            for z in (-4.4, 0.6):
                shaft((x, z), 0, .5, 1.5, 1.4, tone2(STONE), n=8); shaft((x, z), .5, 7.2, .95, .9, tone2(DSTONE), n=8); shaft((x, z), 7.2, 9, 1.0, 2.6, tone2(DSTONE), n=8); sround(x, z, .7, 0, 8)
        for z in (-4.4, .6):
            bar(v(-9, 8.7, z), v(9, 8.7, z), .7, DSTONE)
    else:
        block((-9, -5, -8), (9, 9, 6), STONE); sbox(-9, -5, -8, 9, 9, 6)
    sbox(-5, -5, 5.9, 5, -.08, 6.9); hull([(sx * (5 if z < 8 else 8.2), y, z) for sx in (-1, 1) for z, y in ((6.8, -.08), (14.3, -2.3), (6.8, -5), (14.3, -5))])
    window(W, 0, 0, 5.0, 9.5, 1, 5, .5, 8, .6, glass=HOLE, col=STONE)
    for x in (-9, -5.4, 5.4, 9):
        pinnacle(x, 7.2, -4, 1.7, 21 if abs(x) > 6 else 26, STONE)
    for i in range(7):
        block((-5 - i * .5, -5, 6 + i * 1.1), (5 + i * .5, -.1 - i * .38, 8 + i * 1.1), tone(STONE, .08))
    for i in range(13):
        a = np.pi * (i / 12); x, z = np.cos(a) * 26, 14 + np.sin(a) * 22; h = R.uniform(4, 8.5)
        if i == 6:  # the road comes in here
            continue
        sround(x, z, .85, -3, h, 6); shaft((x, z), -3, h, R.uniform(1.6, 2.4), R.uniform(.9, 1.5), tone(DSTONE), turn=R.uniform(0, 3))
    if INSIDE:
        cut_out(first, W, []); drop_panes(first, ((-1.75, 0, 5.2), (1.75, 5.3, 7.4)))


def banner():
    bar(v(0, -1, 0), v(.15, 7.5, 0), .13, DWOOD); bar(v(-.2, 7.0, 0), v(2.3, 6.8, 0), .09, DWOOD)
    for i in range(9):
        x = .2 + i * .23; q = R.uniform(2.0, 4.6)
        P = [v(x + k * .23, 6.9 - q * t * (1 if k == 0 else R.uniform(.8, 1.1)), .16 * np.sin(x * 4 + t * 3)) for t in (0, .35, .7, 1) for k in (0, 1)]
        quads(P, [[0, 1, 3, 2], [2, 3, 5, 4], [4, 5, 7, 6], [2, 3, 1, 0], [4, 5, 3, 2], [6, 7, 5, 4]], tone(CLOTH, .3))


def gate():
    for x in (-2.6, 2.6):
        sbox(x - .5, -1, -.35, x + .5, 4, .35)
        for i in range(4):
            bar(v(x + R.normal(0, .5), -1, R.normal(0, .25)), v(x + R.normal(0, .3), R.uniform(2, 4.6), R.normal(0, .2)), .26, tone(WOOD))
    bar(v(-3.1, 4.3, 0), v(3.0, 4.5, 0), .24, WOOD)


def pier():
    sbox(-2.15, 1.4, -.5, 2.15, 1.72, 25)
    for i in range(46):
        if R.random() > .08:
            plank(v(-2.1, 1.7, i * .55), v(2.1 + R.normal(0, .1), 1.7, i * .55), .5, .09, Y, tone(PLANK))
    for i in range(9):
        for x in (-2.1, 2.1):
            bar(v(x, -8, i * 3.1), v(x, R.uniform(2, 3.3), i * 3.1), .32, DWOOD)


def causeway(near=False):
    """From Ironskeep (x = 0) to the rock of Indrel: 13 bays over the chasm, one parapet half gone."""
    n, w = 11, 27.0
    for i in range(n + 1):
        x = i * w; d = 150 if 0 < i < n else 60
        for y0, y1, k in ((-d - 60, -d * .55, 1.7), (-d * .55, -22, 1.3), (-22, 0, 1.0)):
            block((x - 3.2 * k, y0, -6.2 * k), (x + 3.2 * k, y1, 6.2 * k), tone(STONE, .06))
            for s in (-1, 1):
                for q in (-1.6, 0, 1.6):
                    bar(v(x + q * k, y0, s * 6.2 * k), v(x + q * k, y1 - 1, s * 6.2 * k), .5, STONE)
        for s in (-1, 1):
            pinnacle(x, s * 7.2, -9, 2.0, 24, STONE)
        if i < n:
            q = arch(w - 6.4, 44); o = -48.0
            for a, b in zip(q[1:-2], q[2:-1]):
                A, C = v(x + w / 2 + a[0], o + a[1], 0), v(x + w / 2 + b[0], o + b[1], 0); bar(A, C, 11.4, tone(STONE, .05), 1.8, v(0, 0, 1))
                for s in (-1, 1):
                    P = [A + v(0, 0, s * 5.3), C + v(0, 0, s * 5.3), v(C[0], -.5, s * 5.3), v(A[0], -.5, s * 5.3)]; quads(P if s > 0 else P[::-1], [[0, 1, 2, 3]], tone(STONE, .06))
            for s in (-1, 1):
                for j in range(9):
                    if R.random() > .15:
                        y = R.uniform(1.6, 3.0); block((x + 3 + j * 2.4, 0, s * 5.9 - .4), (x + 4.7 + j * 2.4, y, s * 5.9 + .4), tone(STONE)); sbox(x + 2.7 + j * 2.4, 0, s * 5.9 - .4, x + 5.1 + j * 2.4, y, s * 5.9 + .4)
        for s in (-1, 1):
            sbox(x - 3, 0, s * 5.9 - .4, x + 3, 2.4, s * 5.9 + .4)
    block((-6, -3, -6.3), (n * w + 6, 0, 6.3), DSTONE); sbox(-6, -3, -6.3, n * w + 6, 0, 6.3)


PIECES = dict(
    house_a=lambda: house(12, 7.5, 2.6, 2.9, 4.0, chimney=(3.6, -1.2), lit=.10),
    house_b=lambda: house(13, 9, 3.0, 5.8, 4.4, lit=.12),
    house_c=lambda: house(11, 7.5, 2.8, 3.2, 4.0, hole=(-3.5, 6.5, 1, 1.1)),
    house_d=lambda: house(5.4, 5, 2.2, 5.6, 2.6, tiers=2),
    house_e=lambda: house(9, 6.5, 2.4, 2.7, 3.7, chimney=(-3.2, 1.0), porch=True, lit=.16),
    house_f=lambda: house(17, 7, 2.4, 2.6, 4.2, hole=(3, 6, -1, .5), tiers=4),
    tower_a=lambda: (round_tower(7.4, 27, .22), sround(0, 0, 7.5, -9, 21, 14)),
    tower_b=lambda: (round_tower(6.4, 21, .62), rubble(26, (7, 7), 0, 1.3), sround(0, 0, 6.5, -9, 9, 14)),
    wall_a=lambda: wall(26, 10, 2.6),
    wall_b=lambda: (wall(24, 9, 2.6, .85), rubble(34, (9, 3), 0, 1.0)),
    windmill=lambda: (windmill(), sround(0, 0, 4.7, -9, 21, 12, 3.6)), chapel=chapel, crypt=crypt, banner=banner, gate=gate, pier=pier, causeway=causeway,
    arches_a=lambda: arches(4, 10, 22, 3.0), arches_b=lambda: arches(3, 11, 25, 3.2, .55),
    keep=lambda: (shaft((0, 0), -14, 52, 25, 23, STONE), [window(Wall(v(np.cos(a), 0, np.sin(a)) * 12.0, v(np.cos(a), 0, np.sin(a))), u, y, 1.8, 6, 1, 1, .35, col=STONE, glass=LIT if (y > 30 and u > 0) else HOLE) for a in (0, np.pi / 2, np.pi, -np.pi / 2) for u in (-5.5, 0, 5.5) for y in (8, 22, 37)],
                  [pinnacle(sx * 12.6, sz * 12.6, 30, 3.4, 40, STONE) for sx in (-1, 1) for sz in (-1, 1)], [shaft((-12 + i * 2.4, s * 11.4), 52, 54.4, 1.5, col=STONE) for i in range(11) for s in (-1, 1)], [shaft((s * 11.4, -12 + i * 2.4), 52, 54.4, 1.5, col=STONE) for i in range(11) for s in (-1, 1)], sbox(-13, -14, -13, 13, 52, 13), [sround(a * 12.6, b * 12.6, 2.0, -14, 30, 6) for a in (-1, 1) for b in (-1, 1)]),
    # small things, seen only from close by
    barrels=lambda: (barrel(0, 0), barrel(.8, .15, 1.05, .38), barrel(.35, .95, 1.0, .34, True), sround(.4, .1, .75, 0, 1.0, 8)),
    crates=lambda: (crate(0, 0, 0, .9, .1), crate(1.0, 0, .25, .75, -.3), crate(.35, .9, .1, .62, .5), sbox(-.5, 0, -.5, 1.4, .9, .65)),
    cart=cart, fence=fence, grave_a=lambda: grave(0), grave_b=lambda: grave(1), well=well, stakes=stakes, totem=totem, pile=pile, brazier=brazier, altar=altar, shrine=shrine, signpost=signpost,
    boulder_a=lambda: boulder(3, .75), boulder_b=lambda: boulder(17, .55), boulder_c=lambda: boulder(29, 1.05),
)
OPEN = ("house_a", "house_b", "house_c", "house_d", "house_e", "house_f", "chapel", "crypt")
SMALL = ("barrels", "crates", "cart", "fence", "grave_a", "grave_b", "well", "stakes", "totem", "pile", "brazier", "altar", "shrine", "signpost", "banner", "gate")

D.K = sys.modules[__name__]; PIECES |= D.ALL  # new pieces go last: every piece rolls dice of its own, by its place in the list


def make(job):
    """One piece, on a clean bench: (name, mesh, solid bodies)."""
    global INSIDE, R, Q2
    i, name, inside = job; INSIDE = inside; B.faces.clear(); B.cols.clear(); SOLIDS.clear(); D.EXTRA.clear(); R = np.random.default_rng(100 + i); B.rng = R; Q2 = np.random.default_rng(900 + i); PIECES[name]()
    if not B.faces:  # nothing but round things
        quads(np.array([[0, -.1, 0], [.01, -.1, 0], [0, -.1, .01]]), [[0, 1, 2, 2]], (0, 0, 0, .75))
    m = finish(2.2 if name == "causeway" else .12 if name in SMALL or name in D.ALL or name.startswith("boulder") else .55 if name in ("keep", "chapel", "crypt", "arches_a", "arches_b", "windmill", "tower_a", "tower_b", "wall_a", "wall_b") else .32); n = len(m[0])
    for e in D.EXTRA:
        m = tuple(np.concatenate([a, b + n if k == 2 else b]) for k, (a, b) in enumerate(zip(m, e))); n = len(m[0])
    return name + "_in" * inside, m, list(SOLIDS)


LOW = ("log", "knees", "ruin_pile")  # one steps over these instead of being held up by them

if __name__ == "__main__":
    from multiprocessing import Pool
    nodes, bodies = {}, {}; jobs = [(i, p, False) for i, p in enumerate(PIECES)] + [(i, p, True) for i, p in enumerate(PIECES) if p in OPEN]
    with Pool(6) as pool:
        for name, m, solid in pool.imap(make, jobs):
            nodes[name] = dict(at=(0, 0, 0), surfaces={"kit": m}); bodies[name] = solid; print(name, len(m[2]), end="  ", flush=True)
    for name in OPEN:
        bodies[name] = bodies.pop(name + "_in")
    for name in LOW:
        bodies[name] = [[[p[0], min(p[1], .26), p[2]] for p in q] for q in bodies[name]]
    json.dump(bodies, open(ROOT / "assets/map/solids.json", "w")); print({k: len(q) for k, q in bodies.items()})
    write_glb(ROOT / "assets/models/kit.glb", nodes)
    print(f"\nkit: {(ROOT / 'assets/models/kit.glb').stat().st_size / 1e6:.0f} MB")
