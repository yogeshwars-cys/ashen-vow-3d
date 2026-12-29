"""Builds closed, textured meshes from the painted views in art_src.

Front and back shells are inflated from the silhouette (Poisson height, so limbs come out round), bounded per row by the
side view, pushed by the depth paintings, and stitched along the outline. Output: art_src/mesh/<name>.npz + atlas PNGs.
Usage: python tools/image_to_mesh.py [names...]
Axes are Godot's: +Y up, the front of the subject faces -Z, feet at y=0.
"""
import sys, os
import numpy as np, cv2
from scipy import ndimage, sparse
from scipy.sparse.linalg import spsolve

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, OUT = ROOT + "/art_src", ROOT + "/art_src/mesh"

# height: metres of the longest vertical extent; relief: depth detail strength; thick: extra round factor
CFG = {
    "acolyte": dict(height=1.75, relief=26), "penitent": dict(height=2.45, relief=24), "cantor": dict(height=2.1, relief=24),
    "vesna": dict(height=1.08, relief=46), "statue_saint": dict(height=2.1, relief=34, depth_mask=True, round_side=0.72),
    "choir_head": dict(height=2.2, relief=46), "choir_body": dict(height=5.0, relief=30, round_side=0.95),
    "gauntlet_arm": dict(height=0.52, relief=16),
    "sword_penitent": dict(height=1.15, blade="up"), "sword_ossuary": dict(height=1.55, blade="up"),
    "sword_thorn": dict(height=1.22, blade="up"), "hook_knife": dict(height=0.46, blade="hook"), "maul": dict(height=1.4, revolve=True),
}


def read(p):
    im = cv2.imread(p, cv2.IMREAD_COLOR)
    return None if im is None else cv2.cvtColor(im, cv2.COLOR_BGR2RGB)


def subject_mask(rgb, thr=17, black=False):
    h, w = rgb.shape[:2]
    lum = rgb.astype(np.float32).mean(2)
    if black:
        m = lum > 14
    else:
        yy, xx = np.mgrid[0:h, 0:w]
        xn, yn = xx / w, yy / h
        edge = np.zeros((h, w), bool)
        edge[2:h - 2:4, [2, w - 3]] = True
        edge[[2, h - 3], 2:w - 2:4] = True
        edge[int(h * .9):, int(w * .78):] = False
        A = lambda x, y: np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)
        coef, *_ = np.linalg.lstsq(A(xn[edge], yn[edge]), lum[edge], rcond=None)
        resid = np.abs(lum - A(xn, yn) @ coef)
        chroma = rgb.max(2).astype(np.float32) - rgb.min(2)
        m = (resid > thr) | (chroma > 16)
    m[int(h * .93):, int(w * .86):] = False
    m = ndimage.binary_closing(m, iterations=2)
    lab, n = ndimage.label(m)
    if n > 1:
        m = lab == 1 + np.argmax(ndimage.sum(m, lab, range(1, n + 1)))
    holes, k = ndimage.label(~m)
    size = ndimage.sum(~m, holes, range(1, k + 1))
    for i, s in enumerate(size):
        if s < 260:
            m[holes == i + 1] = True
    return ndimage.binary_opening(m, iterations=1)


def bbox(m):
    ys, xs = np.where(m.any(1))[0], np.where(m.any(0))[0]
    return xs[0], ys[0], xs[-1] + 1, ys[-1] + 1


def align(img, box_from, box_to, shape, interp=cv2.INTER_LINEAR):
    """Moves img so that box_from lands on box_to inside a canvas of the given shape."""
    fx0, fy0, fx1, fy1 = box_from
    tx0, ty0, tx1, ty1 = box_to
    sx, sy = (tx1 - tx0) / (fx1 - fx0), (ty1 - ty0) / (fy1 - fy0)
    M = np.float32([[sx, 0, tx0 - fx0 * sx], [0, sy, ty0 - fy0 * sy]])
    return cv2.warpAffine(img, M, (shape[1], shape[0]), flags=interp, borderMode=cv2.BORDER_REPLICATE)


def poisson_height(m):
    """sqrt of the solution of lap(u) = -2: a strip becomes a half cylinder, whatever its direction."""
    idx = -np.ones(m.shape, int)
    ys, xs = np.where(m)
    idx[ys, xs] = np.arange(len(ys))
    n = len(ys)
    rows, cols, vals = [np.arange(n)], [np.arange(n)], [np.full(n, 4.0)]
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        j = idx[ys + dy, xs + dx]
        ok = j >= 0
        rows.append(np.where(ok)[0]); cols.append(j[ok]); vals.append(np.full(ok.sum(), -1.0))
    A = sparse.csc_matrix((np.concatenate(vals), (np.concatenate(rows), np.concatenate(cols))), (n, n))
    u = np.zeros(m.shape)
    u[ys, xs] = np.maximum(spsolve(A, np.full(n, 2.0)), 0)
    return np.sqrt(u)


def band(d, m, lo, hi):
    """Masked band-pass of a depth or luminance picture."""
    mf = m.astype(np.float32)
    g = lambda s: ndimage.gaussian_filter(d * mf, s) / np.maximum(ndimage.gaussian_filter(mf, s), 1e-3)
    return (g(lo) - g(hi)) * mf


def fill_out(rgb, m, erode=3):
    core = ndimage.binary_erosion(m, iterations=erode)
    core = core if core.any() else m
    i = ndimage.distance_transform_edt(~core, return_distances=False, return_indices=True)
    return rgb[i[0], i[1]]


def polygonise(phi, step):
    """Clips a lattice against phi > 0 and returns points and triangles (indices), with exact outline points."""
    H, W = phi.shape
    gy, gx = np.arange(0, H - 1, step), np.arange(0, W - 1, step)
    P, keys, tris = [], {}, []

    def vert(key, pt, edge):
        if key not in keys:
            keys[key] = len(P)
            P.append((pt[0], pt[1], edge))
        return keys[key]
    G = phi[np.ix_(gy, gx)]
    for r in range(len(gy) - 1):
        for c in range(len(gx) - 1):
            v = (G[r, c], G[r, c + 1], G[r + 1, c + 1], G[r + 1, c])
            if max(v) <= 0:
                continue
            q = ((r, c), (r, c + 1), (r + 1, c + 1), (r + 1, c))
            poly = []
            for k in range(4):
                a, b, va, vb = q[k], q[(k + 1) % 4], v[k], v[(k + 1) % 4]
                if va > 0:
                    poly.append(vert(a, (gx[a[1]], gy[a[0]]), 0))
                if (va > 0) != (vb > 0):
                    t = np.clip(va / (va - vb), .02, .98)
                    e = (min(a, b), max(a, b))
                    poly.append(vert(e, (gx[a[1]] + (gx[b[1]] - gx[a[1]]) * t, gy[a[0]] + (gy[b[0]] - gy[a[0]]) * t), 1))
            for k in range(1, len(poly) - 1):
                tris.append((poly[0], poly[k], poly[k + 1]))
    return np.array(P, float), np.array(tris, int)


def blade_profile(m, h, kind):
    """Flattens blade rows to a diamond section; grips, guards and pommels stay round. Returns height and the hilt row."""
    dist = ndimage.distance_transform_edt(m)
    width = m.sum(1).astype(float)
    ys = np.where(width > 0)[0]
    top, bot = ys[0], ys[-1]
    if kind == "hook":
        split = int(top + (bot - top) * .57)
        hilt = int(top + (bot - top) * .8)
    else:
        med = np.median(width[top + (bot - top) // 8: top + (bot - top) // 2])
        wide = np.where(width[top + (bot - top) // 3:] > med * 1.55)[0]
        split = top + (bot - top) // 3 + wide[0]
        guard = top + int(np.argmax(width))
        after = np.where(width[guard:] < width.max() * .3)[0]
        hilt = int((guard + after[0] + bot) / 2) if len(after) else (split + bot) // 2
    edge = np.clip((np.arange(m.shape[0]) - split) / 10.0 + .5, 0, 1)[:, None]
    flat = dist * (.30 if kind == "up" else .22) + np.minimum(dist, 1.5) * .3
    round_ = np.minimum(h, np.maximum(14.0, 0)) if kind == "up" else h
    return flat * (1 - edge) + round_ * edge, hilt


def build(name):
    cfg = CFG[name]
    rgb = read(f"{SRC}/{name}.png")
    shape = rgb.shape[:2]
    m = subject_mask(rgb)
    view = lambda s: read(f"{SRC}/views/{name}_{s}.png")
    depth, back, side, bdepth = view("depth"), view("back"), view("side"), view("backdepth")
    if cfg.get("depth_mask") and depth is not None:
        dm = subject_mask(depth, black=True)
        m &= ndimage.binary_dilation(align(dm.astype(np.uint8), bbox(dm), bbox(dm), shape) > 0, iterations=4)
    box = bbox(m)
    x0, y0, x1, y1 = box
    # heights, solved at half size
    half = cv2.resize(m.astype(np.float32), (shape[1] // 2, shape[0] // 2), interpolation=cv2.INTER_AREA) > .5
    half[[0, -1]] = False; half[:, [0, -1]] = False
    h = cv2.resize(poisson_height(half).astype(np.float32), (shape[1], shape[0])) * 2.0
    hilt = None
    centre = np.zeros(shape[0])
    side_tex, side_x0, side_w, side_mid = rgb, x0, x1 - x0, (x0 + x1) / 2  # subjects without a side view reuse the front
    if cfg.get("revolve"):
        core = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (45, 45))) > 0
        for y in range(y0, y1):
            xs = np.where(core[y])[0]
            if len(xs) < 4:
                xs = np.where(m[y])[0]
            a, w = (xs[0] + xs[-1]) / 2, max((xs[-1] - xs[0]) / 2, 1)
            h[y] = np.sqrt(np.maximum(w * w - (np.arange(shape[1]) - a) ** 2, 9))
    if cfg.get("blade"):
        h, hilt = blade_profile(m, h, cfg["blade"])
    elif side is not None:
        sm = subject_mask(side)
        side_rgb = fill_out(side, sm)
        if "round_side" in cfg:
            lim = m.sum(1) * .5 * cfg["round_side"]
        else:
            sb = bbox(sm)
            to = (20, y0, 20 + int((sb[2] - sb[0]) * (y1 - y0) / (sb[3] - sb[1])), y1)
            sm = align(sm.astype(np.uint8), sb, to, shape, cv2.INTER_NEAREST) > 0
            side_tex, side_x0, side_w = align(side_rgb, sb, to, shape), to[0], to[2] - to[0]
            lim, mid = np.zeros(shape[0]), np.zeros(shape[0])
            for y in range(y0, y1):
                xs = np.where(sm[y])[0]
                if len(xs):
                    lim[y], mid[y] = (xs[-1] - xs[0] + 1) / 2, (xs[-1] + xs[0]) / 2
            mid[:y0], mid[y1:] = mid[y0], mid[y1 - 1]
            centre = -(ndimage.gaussian_filter1d(mid, 16) - np.median(mid[y0:y1]))
            side_mid = np.median(mid[y0:y1])
        lim = np.maximum(ndimage.gaussian_filter1d(np.maximum(lim, 4), 5), 4)
        peak = np.maximum(ndimage.gaussian_filter1d(h.max(1), 5), 1)
        h = h * np.clip(lim / peak, 1, 2.3)[:, None]
        L = lim[:, None]
        h = h * L / np.power(h ** 4 + L ** 4, .25) * 1.06
    soft = np.clip(ndimage.distance_transform_edt(m) / 9.0, 0, 1)
    rel_f = rel_b = np.zeros(shape)
    k = cfg.get("relief", 0)
    if depth is not None and k:
        dm = subject_mask(depth, black=True)
        d = align(depth[..., 0].astype(np.float32) / 255, bbox(dm), box, shape)
        rel_f = np.clip(band(d, m, 2.0, 34), -.45, .45) * k * soft
    back_rgb = rgb
    if back is not None:
        bm = subject_mask(back)
        if cfg.get("depth_mask"):
            bm = subject_mask(bdepth, black=True)
        flip = lambda a: a[:, ::-1]
        bb = bbox(flip(bm))
        back_rgb = align(np.ascontiguousarray(flip(fill_out(back, bm))), bb, box, shape)
        if bdepth is not None and k:
            dm = subject_mask(bdepth, black=True)
            d = align(np.ascontiguousarray(flip(bdepth[..., 0]).astype(np.float32) / 255), bbox(flip(dm)), box, shape)
            rel_b = np.clip(band(d, m, 2.0, 34), -.45, .45) * k * .8 * soft
    lum = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY).astype(np.float32) / 255
    fine = band(lum, m, 1.2, 7) * (5.0 if k else 1.2) * soft
    front_h = np.maximum(h + rel_f + fine, 0) * (soft > 0)
    back_h = np.maximum(h + rel_b, 0)

    phi = ndimage.gaussian_filter(m.astype(np.float32), 1.3) - .5
    phi[[0, 1, -2, -1]] = -.5; phi[:, [0, 1, -2, -1]] = -.5
    step = 3 if cfg.get("blade") else 4
    P, T = polygonise(phi, step)
    samp = lambda a: ndimage.map_coordinates(a, [P[:, 1], P[:, 0]], order=1, mode="nearest")
    rim = P[:, 2] > 0
    zf, zb = np.where(rim, 0, np.maximum(samp(front_h), .4)), np.where(rim, 0, np.maximum(samp(back_h), .4))
    c = np.interp(P[:, 1], np.arange(shape[0]), centre)
    px = cfg["height"] / (y1 - y0)
    cx = (x0 + x1) / 2 if hilt is None else np.where(m[hilt])[0].mean()
    base = y1 if hilt is None else hilt
    X, Y = -(P[:, 0] - cx) * px, (base - P[:, 1]) * px
    n = len(P)
    back_id = np.where(rim, np.arange(n), n + np.cumsum(~rim) - 1)
    keep = ~rim
    V = np.concatenate([np.stack([X, Y, -(zf + c) * px], 1), np.stack([X[keep], Y[keep], (zb[keep] - c[keep]) * px], 1)])
    pad = 10
    u = (P[:, 0] - x0 + pad) / (x1 - x0 + 2 * pad)
    v = (P[:, 1] - y0 + pad) / (y1 - y0 + 2 * pad)
    uv_f, uv_b = np.stack([u * .375, v], 1), np.stack([.375 + u * .375, v], 1)
    # image y runs down and x is mirrored in the world, so image-order triangles already face -Z outward
    F = np.concatenate([T, back_id[T][:, ::-1]])
    UV = np.concatenate([uv_f[T], uv_b[T][:, ::-1]])
    e1, e2 = V[F[:len(T), 1]] - V[F[:len(T), 0]], V[F[:len(T), 2]] - V[F[:len(T), 0]]
    if np.cross(e1, e2)[:, 2].sum() > 0:
        F, UV = F[:, ::-1], UV[:, ::-1]
    # atlas and normal map
    aw, ah = (384, 2048) if cfg.get("blade") or name == "maul" else (768, 2048)
    crop = lambda a, l=x0, r=x1, w=aw: cv2.resize(np.ascontiguousarray(cv2.copyMakeBorder(a, pad, pad, pad, pad, cv2.BORDER_REPLICATE)[y0:y1 + 2 * pad, l:r + 2 * pad]), (w, ah), interpolation=cv2.INTER_CUBIC)
    a_f, a_b = crop(fill_out(rgb, m)), crop(back_rgb if back is not None else fill_out(rgb, m))
    a_s = crop(side_tex if side_tex is not rgb else fill_out(rgb, m), side_x0, side_x0 + side_w, aw * 2 // 3)
    atlas = np.concatenate([a_f, a_b, a_s], 1)
    side_map = np.array([1 / px / (side_w + 2 * pad), (side_mid - side_x0 + pad) / (side_w + 2 * pad)])
    g = cv2.cvtColor(atlas, cv2.COLOR_RGB2GRAY).astype(np.float32) / 255
    hh = (ndimage.gaussian_filter(g, .8) - ndimage.gaussian_filter(g, 9)) * 3.2
    nx, ny = -cv2.Sobel(hh, cv2.CV_32F, 1, 0) * .7, cv2.Sobel(hh, cv2.CV_32F, 0, 1) * .7
    nrm = np.stack([nx, ny, np.ones_like(nx)], -1)
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    os.makedirs(OUT, exist_ok=True)
    cv2.imwrite(f"{OUT}/{name}_albedo.png", cv2.cvtColor(atlas, cv2.COLOR_RGB2BGR))
    cv2.imwrite(f"{OUT}/{name}_normal.png", cv2.cvtColor(((nrm * .5 + .5) * 255).astype(np.uint8), cv2.COLOR_RGB2BGR))
    np.savez_compressed(f"{OUT}/{name}.npz", v=V, f=F, uv=UV, px=px, cx=cx, base=base, centre=centre, side_map=side_map)
    print(f"{name}: {len(V)} verts {len(F)} tris, size {np.ptp(V, axis=0).round(2)}", flush=True)


if __name__ == "__main__":
    for nm in sys.argv[1:] or CFG:
        build(nm)
