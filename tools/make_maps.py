"""Build Ashen Vow texture maps from art_src/tex.

Run with no arguments from anywhere. Reads art_src/tex/*.png and writes
assets/textures/* plus seam and normal previews in logs/shots/maps_*.jpg.
"""
from __future__ import annotations

from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.signal import find_peaks

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "art_src" / "tex"
OUT = ROOT / "assets" / "textures"
SHOTS = ROOT / "logs" / "shots"

MATERIALS = (
    "stone_wall",
    "stone_floor",
    "bone_wall",
    "wood_old",
    "iron_rust",
    "cloth_red",
    "flesh",
    "ash_ground",
    "gold_leaf",
    "wax",
)
JOINTED = ("stone_wall", "stone_floor", "wood_old")

# Period search windows (pixels) on the 900 crop. None skips that axis.
PERIOD_RANGE = {
    "stone_wall": ((100, 460), (55, 280)),
    "stone_floor": ((90, 480), (90, 480)),
    "wood_old": ((40, 240), None),
}

NORMAL_GAIN = {
    "stone_wall": 1.20,
    "stone_floor": 1.15,
    "bone_wall": 1.25,
    "wood_old": 1.05,
    "iron_rust": 0.80,
    "cloth_red": 0.62,
    "flesh": 1.15,
    "ash_ground": 0.58,
    "gold_leaf": 0.95,
    "wax": 0.78,
}

HEIGHT_BANDS = {
    # fine, mid, form, broad — dark luminance becomes low height
    "stone_wall": (0.07, 0.28, 0.80, 0.40),
    "stone_floor": (0.09, 0.32, 0.72, 0.32),
    "bone_wall": (0.08, 0.34, 0.78, 0.42),
    "wood_old": (0.10, 0.38, 0.70, 0.18),
    "iron_rust": (0.08, 0.36, 0.50, 0.22),
    "cloth_red": (0.20, 0.32, 0.12, 0.04),
    "flesh": (0.10, 0.40, 0.82, 0.30),
    "ash_ground": (0.06, 0.26, 0.48, 0.28),
    "gold_leaf": (0.12, 0.42, 0.30, 0.08),
    "wax": (0.04, 0.22, 0.72, 0.48),
}

CARVE = {
    # black-hat kernel and depth for crisp recessed joints / cracks
    "stone_wall": (13, 0.62),
    "stone_floor": (11, 0.55),
    "wood_old": (9, 0.48),
    "bone_wall": (17, 0.38),
    "gold_leaf": (7, 0.58),
}


def luminance(img: np.ndarray) -> np.ndarray:
    return (
        0.2126 * img[:, :, 0] + 0.7152 * img[:, :, 1] + 0.0722 * img[:, :, 2]
    ).astype(np.float32)


def load_rgb(name: str) -> np.ndarray:
    path = SRC / f"{name}.png"
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255.0


def save_rgb(path: Path, img: np.ndarray) -> None:
    u8 = np.clip(np.round(img * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(u8, "RGB").save(path)


def save_l(path: Path, img: np.ndarray) -> None:
    u8 = np.clip(np.round(img * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(u8, "L").save(path)


def save_rgba(path: Path, img: np.ndarray) -> None:
    u8 = np.clip(np.round(img * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(u8, "RGBA").save(path)


def save_jpg(path: Path, img: np.ndarray) -> None:
    u8 = np.clip(np.round(img * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(u8, "RGB").save(path, quality=88, subsampling=0)


def flatten_drift(img: np.ndarray, sigma: float, mode: str) -> np.ndarray:
    """Divide out a broad luminance field so a tile has no lighting gradient."""
    lum = luminance(img)
    low = ndimage.gaussian_filter(lum, sigma=sigma, mode=mode)
    scale = np.clip(low / (float(low.mean()) + 1e-6), 0.50, 1.85)
    return np.clip(img / scale[:, :, None], 0.0, 1.0).astype(np.float32)


def resize_wrap(img: np.ndarray, new_h: int, new_w: int) -> np.ndarray:
    """Lanczos resize that filters across the tile border (wrap)."""
    h, w = img.shape[:2]
    if h == new_h and w == new_w:
        return img
    if img.ndim == 2:
        tiled = np.tile(img, (3, 3))
    else:
        tiled = np.tile(img, (3, 3, 1))
    big = cv2.resize(tiled, (new_w * 3, new_h * 3), interpolation=cv2.INTER_LANCZOS4)
    return big[new_h : new_h * 2, new_w : new_w * 2].astype(np.float32)


def vertical_seam(cost: np.ndarray) -> np.ndarray:
    """Minimum-cost top-to-bottom path. cost is HxW, lower is better."""
    h, w = cost.shape
    dp = cost.astype(np.float64).copy()
    parent = np.zeros((h, w), np.int32)
    idx = np.arange(w)
    for y in range(1, h):
        prev = dp[y - 1]
        left = np.empty(w, np.float64)
        right = np.empty(w, np.float64)
        left[0] = 1e18
        left[1:] = prev[:-1]
        right[-1] = 1e18
        right[:-1] = prev[1:]
        choices = np.stack([left, prev, right], axis=0)
        which = np.argmin(choices, axis=0)
        parent[y] = np.clip(idx + (which - 1), 0, w - 1)
        dp[y] = cost[y] + choices[which, idx]
    seam = np.empty(h, np.int32)
    x = int(np.argmin(dp[-1]))
    for y in range(h - 1, -1, -1):
        seam[y] = x
        if y:
            x = int(parent[y, x])
    seam = ndimage.gaussian_filter1d(seam.astype(np.float32), 1.15)
    return np.clip(np.rint(seam), 0, w - 1).astype(np.int32)


def _blend_weight(seam: np.ndarray, width: int, blur: float) -> np.ndarray:
    xs = np.arange(width, dtype=np.float32)[None, :]
    t = np.clip((xs - seam[:, None].astype(np.float32)) / blur + 0.5, 0.0, 1.0)
    return (t * t * (3.0 - 2.0 * t)).astype(np.float32)


def stitch_horizontal(img: np.ndarray, overlap: int, joint: np.ndarray | None = None) -> np.ndarray:
    """Tile horizontally. Overlap the right edge onto the left and blend on a min-error cut.

    Output width is w - overlap. The wrap from the new right edge back to the left
    is an original adjacency, so the tile border itself is continuous; the cut only
    hides the join inside the overlap.
    """
    h, w, _ = img.shape
    ov = int(overlap)
    if ov < 16 or ov >= w // 2:
        return img
    right = img[:, w - ov :]
    left = img[:, :ov]
    cost = np.mean((right - left) ** 2, axis=2)
    if joint is not None:
        bonus = 0.40 * (joint[:, w - ov :] + joint[:, :ov]) * (float(cost.mean()) + 1e-8)
        cost = cost - bonus
    cost = np.ascontiguousarray(cost, dtype=np.float64)
    cost[:, :5] += 1e3
    cost[:, -5:] += 1e3
    weight_left = _blend_weight(vertical_seam(cost), ov, blur=9.0)
    stitch = right * (1.0 - weight_left[:, :, None]) + left * weight_left[:, :, None]
    middle = img[:, ov : w - ov]
    return np.concatenate([middle, stitch], axis=1).astype(np.float32)


def stitch_vertical(img: np.ndarray, overlap: int, joint: np.ndarray | None = None) -> np.ndarray:
    swapped = np.transpose(img, (1, 0, 2))
    joint_t = None if joint is None else joint.T
    out = stitch_horizontal(swapped, overlap, joint_t)
    return np.transpose(out, (1, 0, 2)).astype(np.float32)


def _ratio_axis(img: np.ndarray, axis: int) -> float:
    seam_h, neigh_cols, seam_v, neigh_rows = seam_pair(img)
    if axis == 1:
        return seam_h / (neigh_cols + 1e-8)
    return seam_v / (neigh_rows + 1e-8)


def _best_overlap(img: np.ndarray, axis: int, joint: np.ndarray | None, fracs: tuple[float, ...]) -> np.ndarray:
    """Try a few overlap widths and keep the quietest cut on this axis."""
    length = img.shape[1] if axis == 1 else img.shape[0]
    scored: list[tuple[float, np.ndarray]] = []
    for frac in fracs:
        ov = int(length * frac)
        ov = max(24, min(ov, length // 3))
        if axis == 1:
            trial = stitch_horizontal(img, ov, joint)
        else:
            trial = stitch_vertical(img, ov, joint)
        scored.append((_ratio_axis(trial, axis), trial))
    scored.sort(key=lambda pair: pair[0])
    return scored[0][1]


def seam_pair(img: np.ndarray) -> tuple[float, float, float, float]:
    """Edge jump across the tile seam, and the mean jump between neighbouring pixels."""
    a = img.astype(np.float32)
    if a.ndim == 2:
        a = a[:, :, None]
    seam_h = float(np.mean(np.abs(a[:, 0, :] - a[:, -1, :])))
    neigh_cols = float(np.mean(np.abs(a[:, 1:, :] - a[:, :-1, :])))
    seam_v = float(np.mean(np.abs(a[0, :, :] - a[-1, :, :])))
    neigh_rows = float(np.mean(np.abs(a[1:, :, :] - a[:-1, :, :])))
    return seam_h, neigh_cols, seam_v, neigh_rows


def seam_ratio_max(img: np.ndarray) -> float:
    seam_h, neigh_cols, seam_v, neigh_rows = seam_pair(img)
    rh = seam_h / (neigh_cols + 1e-8)
    rv = seam_v / (neigh_rows + 1e-8)
    return max(rh, rv)


def quilt_band(dst: np.ndarray, src: np.ndarray, margin: int) -> tuple[np.ndarray, float]:
    """Paste src over dst. Outer margin edges stay dst; interior becomes src.

    Minimum-error cuts run inside the left and right overlap. Returns the
    blended strip and the mean squared error along both cuts.
    """
    h, w, _ = dst.shape
    margin = int(max(8, min(margin, w // 3)))
    out = src.copy()
    costs = []

    def cut_cost(diff: np.ndarray, seam: np.ndarray) -> float:
        rows = np.arange(diff.shape[0])
        return float(diff[rows, seam].mean())

    # Left overlap: left of the cut stays dst, right becomes src.
    diff_l = np.mean((dst[:, :margin] - src[:, :margin]) ** 2, axis=2)
    cost_l = diff_l.copy()
    cost_l[:, :4] += 1e3
    cost_l[:, -4:] += 1e3
    seam_l = vertical_seam(cost_l)
    costs.append(cut_cost(diff_l, np.clip(seam_l, 0, margin - 1)))
    take_src = _blend_weight(seam_l, margin, blur=8.0)
    out[:, :margin] = dst[:, :margin] * (1.0 - take_src[:, :, None]) + src[:, :margin] * take_src[:, :, None]

    # Right overlap: right of the cut stays dst, left is src.
    diff_r = np.mean((dst[:, -margin:] - src[:, -margin:]) ** 2, axis=2)
    cost_r = diff_r.copy()
    cost_r[:, :4] += 1e3
    cost_r[:, -4:] += 1e3
    seam_r = vertical_seam(cost_r)
    costs.append(cut_cost(diff_r, np.clip(seam_r, 0, margin - 1)))
    take_dst = _blend_weight(seam_r, margin, blur=8.0)
    out[:, -margin:] = src[:, -margin:] * (1.0 - take_dst[:, :, None]) + dst[:, -margin:] * take_dst[:, :, None]
    return out.astype(np.float32), float(np.mean(costs))


def _search_strip(image: np.ndarray, dst: np.ndarray, margin: int, avoid: tuple[int, int] | None) -> np.ndarray:
    """Full-height strip of dst's width whose side margins best match dst."""
    h, w, _ = image.shape
    band = dst.shape[1]
    margin = min(margin, band // 3)
    best = image[:, :band]
    best_err = 1e18
    step = 6
    for x in range(0, w - band + 1, step):
        if avoid is not None and not (x + band <= avoid[0] or x >= avoid[1]):
            continue
        cand = image[:, x : x + band]
        err = float(
            np.mean((cand[:, :margin] - dst[:, :margin]) ** 2)
            + np.mean((cand[:, -margin:] - dst[:, -margin:]) ** 2)
        )
        if err < best_err:
            best_err = err
            best = cand
    return best


def seamless_offset_quilt(img: np.ndarray) -> tuple[np.ndarray, float]:
    """Offset by half so the border is already continuous, then cover the centre
    seam cross by quilting a matching strip along two minimum-error cuts.
    """
    h, w, _ = img.shape
    rolled = np.roll(np.roll(img, h // 2, axis=0), w // 2, axis=1)
    out = rolled.copy()
    costs = []

    band = max(48, int(round(w * 0.28)))
    if band % 2:
        band += 1
    band = min(band, w // 3)
    x0 = w // 2 - band // 2
    dst = out[:, x0 : x0 + band]
    margin = max(16, band // 5)
    # Source must not contain the vertical seam at w//2.
    src = _search_strip(rolled, dst, margin, avoid=(w // 2 - 2, w // 2 + 2))
    patched, cost = quilt_band(dst, src, margin)
    out[:, x0 : x0 + band] = patched
    costs.append(cost)

    band_y = max(48, int(round(h * 0.28)))
    if band_y % 2:
        band_y += 1
    band_y = min(band_y, h // 3)
    y0 = h // 2 - band_y // 2
    dst_y = np.transpose(out[y0 : y0 + band_y], (1, 0, 2))
    # Search horizontal strips in the repaired image, clear of the horizontal seam.
    top = out[:y0]
    if top.shape[0] >= band_y:
        src_img = np.transpose(top, (1, 0, 2))
        src_y = _search_strip(src_img, dst_y, max(16, band_y // 5), avoid=None)
    else:
        src_y = np.transpose(rolled[:band_y], (1, 0, 2))
    patched_y, cost_y = quilt_band(dst_y, src_y, max(16, band_y // 5))
    out[y0 : y0 + band_y] = np.transpose(patched_y, (1, 0, 2))
    costs.append(cost_y)
    return out.astype(np.float32), float(np.mean(costs))


def seamless_overlap(img: np.ndarray, joint: np.ndarray | None = None) -> np.ndarray:
    """Blend both tile borders along a minimum-error cut.

    The right strip is overlapped onto the left (and the bottom onto the top).
    A dynamic-programming cut picks where the two copies already agree, then a
    short smoothstep blends across that cut. Trying several overlap widths
    keeps the quietest join.
    """
    out = _best_overlap(img, axis=1, joint=joint, fracs=(0.16, 0.24, 0.32))
    joint_v = _jointness(luminance(out)) if joint is not None else None
    return _best_overlap(out, axis=0, joint=joint_v, fracs=(0.16, 0.24, 0.32))


def _jointness(lum: np.ndarray) -> np.ndarray:
    """0..1 mask of thin dark joints, wrap-padded so the border is valid."""
    pad = 12
    padded = np.pad(lum, pad, mode="wrap")
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))
    blackhat = cv2.morphologyEx(padded, cv2.MORPH_BLACKHAT, kernel)[pad:-pad, pad:-pad]
    return np.clip((blackhat - 0.012) / 0.05, 0.0, 1.0).astype(np.float32)


def _smooth_profile(lum: np.ndarray, axis: int) -> np.ndarray:
    """High values are joints. axis 0 = horizontal joints (one value per row)."""
    if axis == 0:
        blurred = cv2.GaussianBlur(lum, (61, 1), 0)
        profile = 1.0 - blurred.mean(axis=1)
    else:
        blurred = cv2.GaussianBlur(lum, (1, 61), 0)
        profile = 1.0 - blurred.mean(axis=0)
    return ndimage.gaussian_filter1d(profile.astype(np.float64), 2.0)


def _edge_profile(lum: np.ndarray, axis: int) -> np.ndarray:
    if axis == 1:
        grad = np.abs(np.roll(lum, -1, axis=1) - lum).mean(axis=0)
    else:
        grad = np.abs(np.roll(lum, -1, axis=0) - lum).mean(axis=1)
    return ndimage.gaussian_filter1d(grad.astype(np.float64), 2.0)


def _row_period(lum: np.ndarray, lo: int, hi: int) -> tuple[int, float]:
    """Dominant horizontal repeat from the mean per-row autocorrelation."""
    x = lum - lum.mean(axis=1, keepdims=True)
    n = x.shape[1]
    spec = np.fft.rfft(x, n=2 * n, axis=1)
    ac = np.fft.irfft(spec * np.conj(spec), n=2 * n, axis=1)[:, :n].mean(axis=0)
    ac = ac / (ac[0] + 1e-8)
    hi = min(hi, n - 2)
    seg = ac[lo : hi + 1]
    peaks = []
    for i in range(1, len(seg) - 1):
        if seg[i] >= seg[i - 1] and seg[i] >= seg[i + 1]:
            peaks.append((float(seg[i]), lo + i))
    if not peaks:
        lag = lo + int(np.argmax(seg))
        return lag, float(seg.max())
    peaks.sort(reverse=True)
    score, lag = peaks[0]
    # Prefer the full block over a half-period echo when the double lag is real.
    for s2, lag2 in peaks:
        if abs(lag2 - 2 * lag) <= max(4, int(0.08 * lag)) and s2 > score * 0.72:
            return lag2, s2
    return lag, score


def _peak_period(profile: np.ndarray, lo: int, hi: int) -> tuple[float | None, float, np.ndarray]:
    distance = max(8, lo)
    prom = float(np.std(profile)) * 0.45
    peaks, _ = find_peaks(profile, distance=distance, prominence=max(prom, 1e-5))
    if len(peaks) < 3:
        return None, 0.0, peaks
    spacing = np.diff(peaks.astype(np.float64))
    med = float(np.median(spacing))
    if not (lo <= med <= hi):
        return None, 0.0, peaks
    cv = float(np.std(spacing) / (med + 1e-8))
    conf = float(np.clip(1.0 - cv / 0.28, 0.0, 1.0))
    return med, conf, peaks


def _crop_phase(img: np.ndarray, period: int, profile: np.ndarray, axis: int) -> np.ndarray:
    """Crop so both edges fall on the same joint phase (the joint centre)."""
    n = img.shape[axis]
    period = int(max(8, min(int(round(period)), n // 2)))
    folded = np.zeros(period, np.float64)
    counts = np.zeros(period, np.float64)
    for i, value in enumerate(profile):
        folded[i % period] += value
        counts[i % period] += 1.0
    phase = int(np.argmax(folded / np.maximum(counts, 1.0)))
    centers = [c for c in range(phase, n, period) if 0 <= c < n]
    if len(centers) < 2 and phase + period < n:
        centers = list(range(phase, n, period))
    if len(centers) < 2:
        return img
    c0, c1 = centers[0], centers[-1]
    if c1 - c0 < period:
        return img
    if axis == 1:
        return img[:, c0:c1]
    return img[c0:c1]


def seamless_jointed(img: np.ndarray, name: str) -> np.ndarray:
    """Keep mortar and plank gaps continuous by cropping on the joint period,
    then hide the residual join with a one-period minimum-error cut.
    """
    x_range, y_range = PERIOD_RANGE[name]
    lum = luminance(img)
    print(f"  {name} period search")

    if x_range is not None:
        if name == "stone_wall":
            period, score = _row_period(lum, x_range[0], x_range[1])
            conf = float(np.clip(score / 0.35, 0.0, 1.0))
            print(f"    x autocorr period {period} score {score:.3f}")
        else:
            profile = _smooth_profile(lum, axis=1)
            med, conf, peaks = _peak_period(profile, x_range[0], x_range[1])
            period = 0 if med is None else int(round(med))
            print(f"    x peak period {period} conf {conf:.2f} peaks {len(peaks)}")
        if period and conf >= 0.42:
            profile = _edge_profile(lum, axis=1) if name == "stone_wall" else _smooth_profile(lum, axis=1)
            img = _crop_phase(img, period, profile, axis=1)
            lum = luminance(img)
            if img.shape[1] > period * 2 + 8:
                joint = _jointness(lum)
                img = stitch_horizontal(img, int(period), joint)
                lum = luminance(img)
            print(f"    x cropped+stitched -> {img.shape[1]}x{img.shape[0]}")
        else:
            img = _best_overlap(img, axis=1, joint=_jointness(lum), fracs=(0.18, 0.26, 0.34))
            lum = luminance(img)
            print(f"    x fallback overlap -> {img.shape[1]}x{img.shape[0]}")

    if y_range is not None:
        profile = _smooth_profile(lum, axis=0)
        med, conf, peaks = _peak_period(profile, y_range[0], y_range[1])
        period = 0 if med is None else int(round(med))
        print(f"    y peak period {period} conf {conf:.2f} peaks {len(peaks)}")
        if period and conf >= 0.42:
            img = _crop_phase(img, period, profile, axis=0)
            lum = luminance(img)
            if img.shape[0] > period * 2 + 8:
                img = stitch_vertical(img, int(period), _jointness(lum))
            print(f"    y cropped+stitched -> {img.shape[1]}x{img.shape[0]}")
        else:
            img = _best_overlap(img, axis=0, joint=_jointness(lum), fracs=(0.18, 0.26, 0.34))
            print(f"    y fallback overlap -> {img.shape[1]}x{img.shape[0]}")
    else:
        # Planks run the full height: cut across the grain with a min-error overlap.
        img = _best_overlap(img, axis=0, joint=None, fracs=(0.18, 0.28, 0.36))
        print(f"    y grain overlap -> {img.shape[1]}x{img.shape[0]}")
    return img


def seamless_material(img: np.ndarray, name: str) -> np.ndarray:
    if name in JOINTED:
        jointed = seamless_jointed(img, name)
        # If the joint crop left a loud seam, the overlap-of-half path is safer.
        if seam_ratio_max(jointed) > 2.4:
            print(f"  {name} jointed ratio {seam_ratio_max(jointed):.2f}, also trying offset overlap")
            other = seamless_overlap(img, joint=_jointness(luminance(img)))
            if seam_ratio_max(other) + 0.15 < seam_ratio_max(jointed):
                print("  chose offset overlap")
                return other
        return jointed
    # Offset-by-half puts the original edges in the middle; quilting covers that
    # cross. The overlap cut instead joins the real borders directly. Keep the
    # overlap when its border is already as quiet as neighbouring pixels.
    quilted, qcost = seamless_offset_quilt(img)
    overlapped = seamless_overlap(img)
    ro = seam_ratio_max(overlapped)
    print(f"  organic quilt cost {qcost:.4f} | overlap border x{ro:.2f}")
    if ro <= 1.55:
        print("  chose min-error overlap")
        return overlapped
    if qcost < 0.0065:
        print("  chose offset quilt")
        return quilted
    print("  chose min-error overlap")
    return overlapped


def wrap_blur(src: np.ndarray, sigma: float) -> np.ndarray:
    pad = int(sigma * 3) + 2
    padded = np.pad(src, pad, mode="wrap")
    blurred = cv2.GaussianBlur(padded, (0, 0), sigma)
    return blurred[pad:-pad, pad:-pad]


def bilateral_wrap(src: np.ndarray, diameter: int, sigma_color: float, sigma_space: float) -> np.ndarray:
    pad = max(4, diameter)
    padded = np.pad(src, pad, mode="wrap")
    blurred = cv2.bilateralFilter(padded, diameter, sigma_color, sigma_space)
    return blurred[pad:-pad, pad:-pad]


def build_height(img: np.ndarray, name: str) -> tuple[np.ndarray, np.ndarray]:
    lum = luminance(img)
    if name == "cloth_red":
        base = bilateral_wrap(lum, 5, 0.028, 2.0)
    elif name in ("ash_ground", "iron_rust"):
        base = bilateral_wrap(lum, 7, 0.055, 3.0)
    elif name == "wax":
        base = bilateral_wrap(lum, 9, 0.05, 4.0)
    else:
        base = bilateral_wrap(lum, 5, 0.04, 3.0)
    g1 = wrap_blur(base, 1.15)
    g4 = wrap_blur(base, 3.8)
    g12 = wrap_blur(base, 12.0)
    g36 = wrap_blur(base, 36.0)
    fine_w, mid_w, form_w, broad_w = HEIGHT_BANDS[name]
    height = -(
        fine_w * (base - g1)
        + mid_w * (g1 - g4)
        + form_w * (g4 - g12)
        + broad_w * (g12 - g36)
    )
    joint = np.zeros_like(height)
    if name in CARVE:
        ksize, depth = CARVE[name]
        pad = ksize
        padded = np.pad(base, pad, mode="wrap")
        kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (ksize, ksize))
        blackhat = cv2.morphologyEx(padded, cv2.MORPH_BLACKHAT, kernel)[pad:-pad, pad:-pad]
        joint = np.clip((blackhat - 0.012) / 0.055, 0.0, 1.0)
        tight = wrap_blur(joint, 0.9)
        joint = np.clip(joint + 1.35 * (joint - tight), 0.0, 1.0)
        height = height - depth * joint
    if name == "gold_leaf":
        sat = img.max(axis=2) - img.min(axis=2)
        height = height + 0.22 * (sat - float(sat.mean()))
    height = height - float(height.mean())
    scale = float(np.percentile(np.abs(height), 99.2)) + 1e-6
    height = (height / scale).astype(np.float32)
    return height, joint.astype(np.float32)


def height_to_normal(height: np.ndarray, strength: float) -> np.ndarray:
    """OpenGL tangent space: +X right, +Y up, +Z out of the surface."""
    # gx > 0 where the surface rises to the right, so the normal tilts left.
    # gy_down > 0 where the surface rises toward the bottom of the image.
    # On the upper slope of a bump that rise points downhill, and the
    # OpenGL +Y normal points back up the slope.
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5
    gy_down = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5
    normal = np.stack(
        [-gx * strength, gy_down * strength, np.ones_like(height)],
        axis=-1,
    ).astype(np.float32)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True) + 1e-8
    return normal


def multi_scale_normal(height: np.ndarray, gain: float) -> np.ndarray:
    # Fine grain is gentle so pores do not become normal noise. Broader octaves
    # carry joints and plank roundness.
    levels = ((0.0, 1.1), (1.6, 2.0), (4.5, 2.6), (13.0, 1.8))
    acc = None
    for sigma, strength in levels:
        level = height if sigma == 0.0 else wrap_blur(height, sigma)
        normal = height_to_normal(level, strength * gain)
        acc = normal if acc is None else acc + normal
    acc /= np.linalg.norm(acc, axis=-1, keepdims=True) + 1e-8
    return acc.astype(np.float32)


def self_test_normal() -> None:
    y, x = np.mgrid[0:64, 0:64]
    radius2 = (x - 31.5) ** 2 + (y - 31.5) ** 2
    bump = np.exp(-radius2 / (2 * 8.0 ** 2)).astype(np.float32)
    normal = height_to_normal(bump, 4.0)
    # High centre: left side faces left (nx < 0), top side faces up (ny > 0).
    assert normal[32, 22, 0] < -0.05, normal[32, 22, 0]
    assert normal[32, 42, 0] > 0.05, normal[32, 42, 0]
    assert normal[22, 32, 1] > 0.05, normal[22, 32, 1]
    assert normal[42, 32, 1] < -0.05, normal[42, 32, 1]
    print(
        "normal orientation ok",
        f"nx {normal[32, 22, 0]:+.3f}",
        f"ny {normal[22, 32, 1]:+.3f}",
    )


def build_orm(img: np.ndarray, height: np.ndarray, joint: np.ndarray, name: str) -> np.ndarray:
    ao = np.ones_like(height, dtype=np.float32)
    for sigma, weight, gain in ((2.2, 0.34, 1.8), (6.5, 0.42, 1.35), (16.0, 0.36, 1.05)):
        local = wrap_blur(height, sigma)
        cavity = np.clip((local - height) * gain, 0.0, 1.0)
        ao *= 1.0 - weight * cavity
    ao = np.clip(ao, 0.38, 1.0)

    r, g, b = img[:, :, 0], img[:, :, 1], img[:, :, 2]
    lum = luminance(img)
    sat = img.max(axis=2) - img.min(axis=2)
    metallic = np.zeros_like(height, dtype=np.float32)

    if name in ("stone_wall", "stone_floor"):
        wet = np.clip(joint * 1.35, 0.0, 1.0)
        rough = 0.86 * (1.0 - wet) + 0.24 * wet
    elif name == "wood_old":
        groove = np.clip(joint * 1.2, 0.0, 1.0)
        rough = 0.74 * (1.0 - groove) + 0.90 * groove
    elif name == "bone_wall":
        rough = np.clip(0.58 + 0.22 * np.clip(-height, 0, 1) + 0.10 * joint, 0.4, 0.92)
    elif name == "iron_rust":
        orange = np.clip((r - b - 0.015) / 0.20, 0.0, 1.0)
        metal = np.clip((0.42 - lum) / 0.32, 0.0, 1.0) * np.clip(1.0 - orange * 0.85, 0.0, 1.0)
        metallic = np.clip(metal * 0.72, 0.0, 0.72)
        rough = orange * 0.90 + metal * 0.38 + (1.0 - np.clip(orange + metal, 0.0, 1.0)) * 0.74
    elif name == "gold_leaf":
        gold = np.clip((np.minimum(r, g) - b - 0.015) / 0.16, 0.0, 1.0)
        gold *= np.clip(sat / 0.10, 0.0, 1.0)
        metallic = gold * 0.86
        rough = 0.40 * gold + 0.90 * (1.0 - gold)
    elif name == "cloth_red":
        rough = np.full_like(height, 0.93)
    elif name == "flesh":
        rough = np.clip(0.50 + 0.16 * np.clip(-height, 0, 1), 0.34, 0.78)
    elif name == "ash_ground":
        rough = np.full_like(height, 0.96)
    elif name == "wax":
        rough = np.clip(0.36 + 0.28 * np.clip(-height, 0, 1) + 0.12 * joint, 0.28, 0.75)
    else:
        rough = np.full_like(height, 0.8)
    rough = np.clip(rough, 0.18, 1.0).astype(np.float32)
    return np.stack([ao, rough, metallic], axis=-1)


def erase_corner_mark(img: np.ndarray) -> np.ndarray:
    """Generated sources carry a small grey mark in the bottom-right corner."""
    out = img.copy()
    h, w, _ = out.shape
    y0, x0 = h - 120, w - 140
    region = out[y0:, x0:]
    red = region[:, :, 0] - np.maximum(region[:, :, 1], region[:, :, 2])
    # Leave the corner alone when the decal itself runs into it.
    if float(np.mean(red > 0.06)) > 0.08:
        return out
    fill = np.median(out[:48, :48], axis=(0, 1))
    out[y0:, x0:] = fill
    return out


def _background_distance(img: np.ndarray) -> np.ndarray:
    """Distance from a white field or a two-tone neutral checker."""
    lum = luminance(img)
    sat = img.max(axis=2) - img.min(axis=2)
    neutral = sat < 0.045
    if int(neutral.sum()) > 500:
        values = lum[neutral]
        med = float(np.median(values))
        dark = neutral & (lum <= med)
        light = neutral & (lum > med)
        c1 = img[dark].mean(axis=0) if int(dark.sum()) > 50 else np.array([1.0, 1.0, 1.0])
        c2 = img[light].mean(axis=0) if int(light.sum()) > 50 else c1
    else:
        c1 = c2 = np.array([1.0, 1.0, 1.0], np.float32)
    d1 = np.linalg.norm(img - c1, axis=2)
    d2 = np.linalg.norm(img - c2, axis=2)
    return np.minimum(d1, d2).astype(np.float32)


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / (edge1 - edge0 + 1e-8), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _bleed_color(color: np.ndarray, alpha: np.ndarray, passes: int = 10) -> np.ndarray:
    """Replace fringe RGB with the nearest opaque pigment so white does not halo."""
    col = color.copy()
    weight = alpha.copy()
    for _ in range(passes):
        padded_w = np.pad(weight, 1, mode="edge")
        padded_c = np.pad(col, ((1, 1), (1, 1), (0, 0)), mode="edge")
        best_w = np.zeros_like(weight)
        best_c = np.zeros_like(col)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                ww = padded_w[1 + dy : 1 + dy + weight.shape[0], 1 + dx : 1 + dx + weight.shape[1]]
                cc = padded_c[1 + dy : 1 + dy + weight.shape[0], 1 + dx : 1 + dx + weight.shape[1]]
                better = ww > best_w
                best_w = np.where(better, ww, best_w)
                best_c = np.where(better[:, :, None], cc, best_c)
        weak = weight < 0.82
        col = np.where(weak[:, :, None], best_c, col)
        weight = np.maximum(weight, best_w * 0.98)
    return col


def build_decal(name: str) -> np.ndarray:
    img = erase_corner_mark(load_rgb(name))
    r, g, b = img[:, :, 0], img[:, :, 1], img[:, :, 2]
    lum = luminance(img)
    sat = img.max(axis=2) - img.min(axis=2)
    dist = _background_distance(img)
    alpha = _smoothstep(0.055, 0.16, dist)
    if "blood" in name:
        red = r - np.maximum(g, b)
        redish = (r > g + 0.012) & (r > b + 0.012) & (r > 0.025)
        dark_red = (lum < 0.38) & (r + 0.01 > g) & (r > b + 0.008)
        alpha = np.where(redish | dark_red, alpha, 0.0)
        # Pink fringe against white is still close to the background; drop it.
        pale = (lum > 0.78) & (red < 0.055)
        alpha = np.where(pale, 0.0, alpha)
    else:
        warm = (r > b + 0.045) & (g > b + 0.02) & (sat > 0.055) & (lum < 0.93) & (lum > 0.25)
        alpha = np.where(warm, alpha, 0.0)
    alpha = alpha.astype(np.float32)
    # Kill a leftover grey mark if it survived as its own blob.
    labeled, count = ndimage.label(alpha > 0.25)
    h, w = alpha.shape
    corner = np.zeros((h, w), bool)
    corner[h - 130 :, w - 150 :] = True
    for label in range(1, count + 1):
        comp = labeled == label
        if int(comp.sum()) < 6000 and int((comp & corner).sum()) > 0.6 * int(comp.sum()):
            alpha = np.where(comp, 0.0, alpha)
    color = _bleed_color(img, alpha, passes=12)
    # Unmix any remaining white contamination on semi-opaque pixels.
    bg = np.median(img[:40, :40], axis=(0, 1)).astype(np.float32)
    a = np.clip(alpha, 0.0, 1.0)[:, :, None]
    unmixed = (img - (1.0 - a) * bg) / np.maximum(a, 1e-3)
    unmixed = np.clip(unmixed, 0.0, 1.0)
    # Prefer bled pigment, which is the opaque neighbour, over the unmixed fringe.
    color = np.where(a > 0.75, img, color)
    color = np.where((a > 0.05) & (a <= 0.75), 0.35 * np.clip(unmixed, 0, 1) + 0.65 * color, color)
    alpha = ndimage.gaussian_filter(alpha, 0.55)
    alpha[alpha < 0.045] = 0.0
    alpha[alpha > 0.97] = 1.0
    alpha = np.clip(alpha, 0.0, 1.0).astype(np.float32)
    ys, xs = np.where(alpha > 0.05)
    if len(xs) == 0:
        canvas = np.zeros((512, 512, 4), np.float32)
        return canvas
    pad = 10
    y0 = max(0, int(ys.min()) - pad)
    y1 = min(h, int(ys.max()) + 1 + pad)
    x0 = max(0, int(xs.min()) - pad)
    x1 = min(w, int(xs.max()) + 1 + pad)
    crop_c = color[y0:y1, x0:x1]
    crop_a = alpha[y0:y1, x0:x1]
    ch, cw = crop_a.shape
    scale = 512.0 / max(ch, cw)
    nh = max(1, int(round(ch * scale)))
    nw = max(1, int(round(cw * scale)))
    rgb_r = cv2.resize(crop_c, (nw, nh), interpolation=cv2.INTER_AREA if scale < 1 else cv2.INTER_LANCZOS4)
    a_r = cv2.resize(crop_a, (nw, nh), interpolation=cv2.INTER_AREA if scale < 1 else cv2.INTER_LINEAR)
    canvas = np.zeros((512, 512, 4), np.float32)
    y = (512 - nh) // 2
    x = (512 - nw) // 2
    canvas[y : y + nh, x : x + nw, :3] = np.clip(rgb_r, 0, 1)
    canvas[y : y + nh, x : x + nw, 3] = np.clip(a_r, 0, 1)
    return canvas


def crop_window(img: np.ndarray) -> np.ndarray:
    lum = luminance(img)
    ink = (lum > 0.045).astype(np.uint8)
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (21, 21))
    dilated = cv2.dilate(ink, kernel)
    ys, xs = np.where(dilated > 0)
    if len(xs) == 0:
        return img
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    # Keep a couple of pixels of the dark frame without the outer empty margin.
    return img[y0:y1, x0:x1]


def build_emit(img: np.ndarray) -> np.ndarray:
    """Light that passes the glass: bright panes keep their colour, leading is black."""
    lum = luminance(img)
    pad = 8
    padded = np.pad(lum, pad, mode="edge")
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))
    blackhat = cv2.morphologyEx(padded, cv2.MORPH_BLACKHAT, kernel)[pad:-pad, pad:-pad]
    lead = np.clip((blackhat - 0.015) / 0.05, 0.0, 1.0)
    lead = np.maximum(lead, np.clip((0.09 - lum) / 0.09, 0.0, 1.0))
    # Thicken the cames slightly so pinholes in the leading do not glow.
    lead_u8 = (np.clip(lead, 0, 1) * 255).astype(np.uint8)
    lead_u8 = cv2.dilate(lead_u8, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3)))
    lead = lead_u8.astype(np.float32) / 255.0
    transmit = 1.0 - lead
    gain = np.clip((lum - 0.04) / 0.42, 0.0, 1.0)
    emit = img * (transmit * np.maximum(gain, 0.15 * transmit))[:, :, None]
    peak = float(np.percentile(emit, 99.4))
    if peak > 1e-4:
        emit = emit / peak
    emit *= transmit[:, :, None]
    return np.clip(emit, 0.0, 1.0).astype(np.float32)


def shade(albedo: np.ndarray, normal: np.ndarray) -> np.ndarray:
    key = np.array([-0.40, 0.58, 0.71], np.float32)
    key /= np.linalg.norm(key)
    fill = np.array([0.50, -0.18, 0.48], np.float32)
    fill /= np.linalg.norm(fill)
    ndl = np.clip((normal * key).sum(axis=-1), 0.0, 1.0)
    ndf = np.clip((normal * fill).sum(axis=-1), 0.0, 1.0)
    half = key + np.array([0.0, 0.0, 1.0], np.float32)
    half /= np.linalg.norm(half)
    spec = np.clip((normal * half).sum(axis=-1), 0.0, 1.0) ** 36
    light = 0.20 + 0.95 * ndl + 0.22 * ndf
    return np.clip(albedo * light[:, :, None] + 0.10 * spec[:, :, None], 0.0, 1.0)


def repeat2(img: np.ndarray) -> np.ndarray:
    row = np.concatenate([img, img], axis=1)
    return np.concatenate([row, row], axis=0)


def process_material(name: str) -> dict[str, float]:
    src = load_rgb(name)[:900, :900]
    img = flatten_drift(src, sigma=155.0, mode="reflect")
    img = seamless_material(img, name)
    img = flatten_drift(img, sigma=90.0, mode="wrap")
    albedo = np.clip(resize_wrap(img, 1024, 1024), 0.0, 1.0)
    height, joint = build_height(albedo, name)
    normal = multi_scale_normal(height, NORMAL_GAIN[name])
    orm = build_orm(albedo, height, joint, name)
    save_rgb(OUT / f"{name}_albedo.png", albedo)
    save_rgb(OUT / f"{name}_normal.png", np.clip(normal * 0.5 + 0.5, 0.0, 1.0))
    save_rgb(OUT / f"{name}_orm.png", np.clip(orm, 0.0, 1.0))

    save_jpg(SHOTS / f"maps_{name}_repeat.jpg", repeat2(albedo))
    gray = np.full_like(albedo, 0.52)
    lit = shade(gray, normal)
    # Albedo lighting on the left, grey relief on the right, both as 2x2 tiles.
    pair = np.concatenate([repeat2(shade(albedo, normal)), repeat2(lit)], axis=1)
    save_jpg(SHOTS / f"maps_{name}_lit.jpg", pair)

    seam_h, neigh_cols, seam_v, neigh_rows = seam_pair(albedo)
    nstd = float(normal[:, :, 0].std() + normal[:, :, 1].std()) * 0.5
    metal = float(orm[:, :, 2].mean())
    rough = float(orm[:, :, 1].mean())
    rough_joint = float(orm[:, :, 1][joint > 0.45].mean()) if np.any(joint > 0.45) else rough
    print(
        f"{name}: horiz seam {seam_h:.5f} vs neigh cols {neigh_cols:.5f} "
        f"(x{seam_h / (neigh_cols + 1e-8):.2f}); "
        f"vert seam {seam_v:.5f} vs neigh rows {neigh_rows:.5f} "
        f"(x{seam_v / (neigh_rows + 1e-8):.2f}); "
        f"normal std {nstd:.3f} rough {rough:.2f} joint-rough {rough_joint:.2f} metal {metal:.2f}"
    )
    return {
        "seam_h": seam_h,
        "neigh_cols": neigh_cols,
        "seam_v": seam_v,
        "neigh_rows": neigh_rows,
        "nstd": nstd,
    }


def process_decals() -> None:
    panels = []
    for name in ("decal_blood_1", "decal_blood_2", "decal_blood_3", "decal_tally"):
        rgba = build_decal(name)
        save_rgba(OUT / f"{name}.png", rgba)
        dark = np.zeros((512, 512, 3), np.float32)
        dark[:] = (0.12, 0.08, 0.07)
        a = rgba[:, :, 3:4]
        over = rgba[:, :, :3] * a + dark * (1.0 - a)
        panels.append(over)
        print(
            f"{name}: alpha mean {rgba[:, :, 3].mean():.3f} "
            f"coverage {(rgba[:, :, 3] > 0.1).mean():.3f} "
            f"rgb {tuple(round(float(v), 3) for v in rgba[:, :, :3][rgba[:, :, 3] > 0.5].mean(axis=0))}"
        )
    sheet = np.concatenate(panels, axis=1)
    save_jpg(SHOTS / "maps_decals.jpg", sheet)


def process_glass() -> None:
    panels = []
    for name in ("glass_1", "glass_2"):
        cropped = crop_window(load_rgb(name))
        print(f"{name}: crop {cropped.shape[1]}x{cropped.shape[0]}")
        color = cv2.resize(cropped, (512, 1024), interpolation=cv2.INTER_LANCZOS4)
        color = np.clip(color, 0.0, 1.0)
        emit = build_emit(color)
        save_rgb(OUT / f"{name}.png", color)
        save_rgb(OUT / f"{name}_emit.png", emit)
        thumb_c = cv2.resize(color, (180, 360), interpolation=cv2.INTER_AREA)
        thumb_e = cv2.resize(emit, (180, 360), interpolation=cv2.INTER_AREA)
        panels.append(np.concatenate([thumb_c, thumb_e], axis=1))
    save_jpg(SHOTS / "maps_glass.jpg", np.concatenate(panels, axis=0))


def process_posters() -> None:
    for name in ("title_art", "ending_vow", "ending_ashen"):
        image = Image.open(SRC / f"{name}.png").convert("RGB")
        image = image.resize((1920, 1080), Image.Resampling.LANCZOS)
        image.save(OUT / f"{name}.png")
        print(f"{name}: {image.size}")


def process_noise() -> None:
    src = luminance(load_rgb("noise_smoke")[:900, :900])
    img = src[:, :, None]
    img = flatten_drift(np.repeat(img, 3, axis=2), sigma=80.0, mode="reflect")[:, :, :1]
    gray3 = np.repeat(img, 3, axis=2)
    gray3, _ = seamless_offset_quilt(gray3)
    overlapped = seamless_overlap(gray3)
    if seam_ratio_max(overlapped) < seam_ratio_max(gray3):
        gray3 = overlapped
    gray3 = flatten_drift(gray3, sigma=40.0, mode="wrap")
    gray = resize_wrap(gray3[:, :, 0], 512, 512)
    gray = np.clip(gray, 0.0, 1.0)
    save_l(OUT / "noise_smoke.png", gray)
    seam_h, neigh_cols, seam_v, neigh_rows = seam_pair(gray)
    print(
        f"noise_smoke: horiz seam {seam_h:.5f} vs neigh cols {neigh_cols:.5f}; "
        f"vert seam {seam_v:.5f} vs neigh rows {neigh_rows:.5f}"
    )
    save_jpg(SHOTS / "maps_noise_smoke.jpg", repeat2(np.repeat(gray[:, :, None], 3, axis=2)))


def contact_sheet() -> None:
    thumbs = []
    for name in MATERIALS:
        image = Image.open(SHOTS / f"maps_{name}_repeat.jpg")
        image.thumbnail((480, 480), Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", (480, 480), (0, 0, 0))
        canvas.paste(image, (0, 0))
        thumbs.append(np.asarray(canvas))
    rows = [np.concatenate(thumbs[i : i + 5], axis=1) for i in range(0, 10, 5)]
    save_jpg(SHOTS / "maps_contact_repeat.jpg", np.concatenate(rows, axis=0).astype(np.float32) / 255.0)
    thumbs = []
    for name in MATERIALS:
        image = Image.open(SHOTS / f"maps_{name}_lit.jpg")
        image.thumbnail((640, 320), Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", (640, 320), (0, 0, 0))
        canvas.paste(image, (0, 0))
        thumbs.append(np.asarray(canvas))
    rows = [np.concatenate(thumbs[i : i + 5], axis=1) for i in range(0, 10, 5)]
    save_jpg(SHOTS / "maps_contact_lit.jpg", np.concatenate(rows, axis=0).astype(np.float32) / 255.0)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    self_test_normal()
    reports = []
    for name in MATERIALS:
        print(f"--- {name}")
        reports.append((name, process_material(name)))
    process_decals()
    process_glass()
    process_posters()
    process_noise()
    contact_sheet()
    print("--- seam report (final 1024 albedo) ---")
    for name, stats in reports:
        rh = stats["seam_h"] / (stats["neigh_cols"] + 1e-8)
        rv = stats["seam_v"] / (stats["neigh_rows"] + 1e-8)
        print(
            f"{name:12}  seam|cols {stats['seam_h']:.5f}/{stats['neigh_cols']:.5f} x{rh:.2f}   "
            f"seam|rows {stats['seam_v']:.5f}/{stats['neigh_rows']:.5f} x{rv:.2f}   "
            f"nstd {stats['nstd']:.3f}"
        )


if __name__ == "__main__":
    main()
