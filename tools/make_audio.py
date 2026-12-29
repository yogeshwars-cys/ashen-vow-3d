"""Synthesise every Ashen Vow sound.

Modal resonators for steel, bells, chains and bone. Filtered noise with moving
formants for whooshes, breath and choir vowels. Granular clouds for ash, paper,
drips and whispered choir. A generated cathedral impulse response (image-source
early reflections plus a multiband decaying tail) is applied by convolution.

Effects: 44.1 kHz mono 16-bit WAV, peak -3 dBFS.
Music: 44.1 kHz stereo OGG, 60-90 s, seamless loops, about -20 LUFS.

Run from anywhere: python tools/make_audio.py
"""

from __future__ import annotations

import sys
import time
import zlib
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
ROOT = Path(__file__).resolve().parents[1]
AUDIO = ROOT / "assets" / "audio"
REPORT = ROOT / "logs" / "audio_report.txt"
PROBE = ROOT / "logs" / "tmp"

PEAK_DB = -3.0
PEAK_LIN = 10 ** (PEAK_DB / 20.0)
MUSIC_LUFS = -20.0

# Vowel formants: (centre Hz, bandwidth Hz, gain).
VOWELS = {
    "a": ((730, 100, 1.0), (1090, 120, 0.62), (2440, 170, 0.32)),
    "e": ((530, 80, 1.0), (1840, 110, 0.58), (2480, 160, 0.26)),
    "i": ((270, 60, 1.0), (2290, 130, 0.48), (3010, 180, 0.22)),
    "o": ((570, 80, 1.0), (840, 90, 0.62), (2410, 150, 0.22)),
    "u": ((300, 70, 1.0), (870, 100, 0.40), (2240, 140, 0.16)),
    "ah": ((650, 100, 1.0), (1200, 130, 0.50), (2550, 180, 0.26)),
    "uh": ((500, 90, 1.0), (1450, 140, 0.36), (2500, 180, 0.16)),
}

BELL = (
    (0.50, 0.42, 1.00),
    (1.00, 0.58, 0.92),
    (1.183, 0.52, 0.64),
    (1.506, 0.30, 0.50),
    (2.00, 1.00, 0.78),
    (2.52, 0.64, 0.42),
    (2.66, 0.50, 0.34),
    (2.98, 0.38, 0.28),
    (3.34, 0.26, 0.22),
    (3.90, 0.16, 0.16),
    (4.28, 0.10, 0.12),
)

# Filled by build_cathedral().
IR = {}
LUFS_BIAS = 0.0


def log(msg: str) -> None:
    print(msg, flush=True)


def rng_for(name: str, variant: int) -> np.random.Generator:
    seed = zlib.adler32(f"{name}:{variant}".encode("utf-8")) & 0xFFFFFFFF
    return np.random.default_rng(seed)


def nsec(seconds: float) -> int:
    return max(2, int(round(seconds * SR)))


def fit_len(x: np.ndarray, n: int) -> np.ndarray:
    x = np.asarray(x, dtype=np.float64).reshape(-1)
    if len(x) == n:
        return x
    out = np.zeros(n, dtype=np.float64)
    m = min(n, len(x))
    out[:m] = x[:m]
    return out


def lowpass(x: np.ndarray, hz: float, order: int = 4) -> np.ndarray:
    hz = float(np.clip(hz, 25.0, SR * 0.45))
    sos = signal.butter(order, hz, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, np.asarray(x, dtype=np.float64))


def highpass(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    hz = float(np.clip(hz, 15.0, SR * 0.45))
    sos = signal.butter(order, hz, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, np.asarray(x, dtype=np.float64))


def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 3) -> np.ndarray:
    lo = float(np.clip(lo, 20.0, SR * 0.44))
    hi = float(np.clip(hi, lo + 20.0, SR * 0.47))
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, np.asarray(x, dtype=np.float64))


def pink(n: int, rng: np.random.Generator) -> np.ndarray:
    n2 = 1 << int(np.ceil(np.log2(max(16, n))))
    white = rng.standard_normal(n2)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n2)
    freqs[0] = 1.0
    spec /= np.sqrt(freqs)
    spec[0] = 0.0
    y = np.fft.irfft(spec, n2)[:n]
    rms = np.sqrt(np.mean(y * y) + 1e-18)
    return y / rms


def fade_ends(x: np.ndarray, fin_s: float, fout_s: float) -> np.ndarray:
    y = np.asarray(x, dtype=np.float64).copy()
    n = len(y)
    fi = min(n // 3, max(2, int(fin_s * SR)))
    fo = min(n // 3, max(2, int(fout_s * SR)))
    y[:fi] *= np.sin(np.linspace(0.0, np.pi / 2.0, fi)) ** 2
    y[-fo:] *= np.cos(np.linspace(0.0, np.pi / 2.0, fo)) ** 2
    y[0] = 0.0
    y[-1] = 0.0
    return y


def polish(x: np.ndarray) -> np.ndarray:
    """Short edge fades so a one-shot can be dropped into a loop without a click."""
    return fade_ends(x, 0.0025, 0.01)


def mix_at(dst: np.ndarray, src: np.ndarray, at_s: float, gain: float) -> np.ndarray:
    src = np.asarray(src, dtype=np.float64).reshape(-1) * gain
    if len(src) == 0 or gain == 0.0:
        return dst
    i = max(0, int(round(at_s * SR)))
    n = max(len(dst), i + len(src))
    if n != len(dst):
        out = np.zeros(n, dtype=np.float64)
        out[: len(dst)] = dst
        dst = out
    m = min(len(src), len(dst) - i)
    dst[i : i + m] += src[:m]
    return dst


def mix_circular(dst: np.ndarray, src: np.ndarray, at_sample: int, gain: float) -> None:
    src = np.asarray(src, dtype=np.float64).reshape(-1) * float(gain)
    n = int(dst.shape[0])
    if n == 0 or len(src) == 0:
        return
    i0 = int(at_sample) % n
    idx = (i0 + np.arange(len(src))) % n
    np.add.at(dst, idx, src)


def mix_stereo(dst: np.ndarray, src: np.ndarray, at_s: float, gain: float, pan: float) -> None:
    ang = (float(np.clip(pan, -1.0, 1.0)) + 1.0) * 0.25 * np.pi
    i = int(round(at_s * SR))
    mix_circular(dst[:, 0], src, i, gain * np.cos(ang))
    mix_circular(dst[:, 1], src, i, gain * np.sin(ang))


def seamless(x: np.ndarray, fade: int) -> np.ndarray:
    """Fold the tail into the head. The join is two adjacent source samples."""
    mono = x.ndim == 1
    work = x[:, None] if mono else np.asarray(x, dtype=np.float64)
    n, ch = work.shape
    fade = int(fade)
    if fade < 8 or fade >= n // 3:
        raise ValueError(f"bad seamless fade {fade} for length {n}")
    out = np.empty((n - fade, ch), dtype=np.float64)
    out[fade:] = work[fade:-fade]
    ramp = np.linspace(0.0, np.pi / 2.0, fade)[:, None]
    out[:fade] = work[:fade] * np.sin(ramp) + work[-fade:] * np.cos(ramp)
    return out[:, 0] if mono else out


def steel_partials(f0: float, n_modes: int, bend: float, tau: float, rolloff: float):
    out = []
    for k in range(1, n_modes + 1):
        freq = f0 * k * np.sqrt(1.0 + bend * k * k)
        if freq >= 16000:
            break
        amp = k ** (-rolloff)
        decay = tau / (1.0 + 0.20 * (k - 1))
        out.append((freq, amp, decay))
    return out


def bell_partials(nominal: float, tau: float, gain: float = 1.0):
    return [(nominal * r, a * gain, tau * ts) for r, a, ts in BELL]


def bone_partials(f0: float, tau: float):
    out = []
    for ratio, amp in ((1.0, 1.0), (2.756, 0.58), (5.404, 0.30), (8.933, 0.14)):
        freq = f0 * ratio
        if freq < 15000:
            out.append((freq, amp, tau / (0.55 + 0.12 * ratio)))
    return out


def flesh_partials(f0: float):
    return (
        (f0, 1.0, 0.055),
        (f0 * 1.47, 0.55, 0.038),
        (f0 * 2.18, 0.26, 0.026),
        (f0 * 2.95, 0.10, 0.016),
    )


def modal(n: int, partials) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    for freq, amp, tau in partials:
        if freq < 18.0 or freq > SR * 0.46 or abs(amp) < 1e-8:
            continue
        y += amp * np.exp(-t / max(float(tau), 1e-4)) * np.sin(2.0 * np.pi * freq * t)
    return y


def modal_glide(n: int, f_start: float, f_end: float, ratios, tau: float, curve: float = 1.0) -> np.ndarray:
    t_norm = np.linspace(0.0, 1.0, n)
    f0 = f_start * (f_end / max(f_start, 1.0)) ** (t_norm ** curve)
    tt = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    decay = np.exp(-tt / max(tau, 1e-4))
    for ratio, amp in ratios:
        phase = 2.0 * np.pi * np.cumsum(f0 * ratio) / SR
        y += amp * decay * np.sin(phase)
    return y


def moving_noise(n: int, rng: np.random.Generator, f0: float, f1: float, bw: float, curve: float = 1.0) -> np.ndarray:
    """Band-limited noise shifted along a frequency trajectory. One moving formant."""
    white = rng.standard_normal(n)
    half = float(np.clip(bw * 0.5, 30.0, 6000.0))
    base = lowpass(white, half, order=4)
    t_norm = np.linspace(0.0, 1.0, n)
    fc = f0 * (max(f1, 30.0) / max(f0, 30.0)) ** (t_norm ** curve)
    fc = np.clip(fc, 30.0, SR * 0.45)
    phase = 2.0 * np.pi * np.cumsum(fc) / SR
    return base * np.sin(phase)


def formant_bank(exc: np.ndarray, formants) -> np.ndarray:
    y = np.zeros(len(exc), dtype=np.float64)
    for centre, bw, gain in formants:
        y += gain * moving_noise_from(exc, np.full(len(exc), centre), bw)
    return y


def moving_noise_from(exc: np.ndarray, fc: np.ndarray, bw: float) -> np.ndarray:
    half = float(np.clip(bw * 0.5, 30.0, 4000.0))
    base = lowpass(exc, half, order=3)
    fc = np.clip(np.asarray(fc, dtype=np.float64), 40.0, SR * 0.45)
    phase = 2.0 * np.pi * np.cumsum(fc) / SR
    return base * np.sin(phase)


def glottal(f_inst: np.ndarray) -> np.ndarray:
    n = len(f_inst)
    phase = np.cumsum(np.clip(f_inst, 40.0, 1500.0)) / SR
    crosses = np.flatnonzero(np.diff(np.floor(phase)) >= 1.0) + 1
    exc = np.zeros(n, dtype=np.float64)
    plen = 56
    pulse = np.sin(np.linspace(0.0, np.pi, plen)) ** 2
    for i in crosses:
        j = min(n, int(i) + plen)
        if j > i:
            exc[i:j] += pulse[: j - i]
    return exc


def voice(n: int, rng: np.random.Generator, f0: float, vowel: str, breath: float,
          vibrato: float = 5.0, cents: float = 12.0, glide: float = 0.0) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    fall = np.exp2(glide * t / max(t[-1], 1e-6))
    vib = np.sin(2.0 * np.pi * vibrato * t + float(rng.uniform(0.0, 6.0)))
    f_inst = f0 * fall * np.exp2((cents / 1200.0) * vib)
    exc = glottal(f_inst)
    air = lowpass(rng.standard_normal(n), 2400.0, order=2)
    exc = exc + breath * air
    y = formant_bank(exc, VOWELS[vowel])
    return y


def morph_voice(n: int, rng: np.random.Generator, f0: float, v1: str, v2: str,
                breath: float, glide: float = 0.0) -> np.ndarray:
    a = voice(n, rng, f0, v1, breath, glide=glide)
    b = voice(n, rng, f0 * 1.01, v2, breath, glide=glide)
    w = np.linspace(0.0, np.pi / 2.0, n)
    return a * np.cos(w) + b * np.sin(w)


def vowel_cycle(f0: float, vowel: str, n_table: int = 4096) -> np.ndarray:
    phase = np.arange(n_table, dtype=np.float64) / n_table
    y = np.zeros(n_table, dtype=np.float64)
    h = 1
    while h * f0 < 8600.0 and h <= 48:
        freq = h * f0
        amp = 0.0
        for centre, bw, gain in VOWELS[vowel]:
            amp += gain * np.exp(-0.5 * ((freq - centre) / (bw * 0.55)) ** 2)
        amp *= h ** -0.18
        amp /= 1.0 + (freq / 5200.0) ** 2
        if amp > 1e-5:
            y += amp * np.sin(2.0 * np.pi * h * phase)
        h += 1
    peak = np.max(np.abs(y)) + 1e-9
    return (y / peak).astype(np.float32)


def osc(cycle: np.ndarray, f_inst: np.ndarray) -> np.ndarray:
    phase = np.cumsum(np.asarray(f_inst, dtype=np.float64)) / SR
    phase -= np.floor(phase)
    pos = phase * len(cycle)
    i0 = pos.astype(np.int32) % len(cycle)
    frac = (pos - np.floor(pos)).astype(np.float32)
    i1 = (i0 + 1) % len(cycle)
    return (cycle[i0] * (1.0 - frac) + cycle[i1] * frac).astype(np.float64)


def resample(grain: np.ndarray, step: float) -> np.ndarray:
    step = float(np.clip(step, 0.5, 2.0))
    m = max(8, int(len(grain) / step))
    src = np.arange(len(grain))
    return np.interp(np.linspace(0, len(grain) - 1, m), src, grain)


def cloud(grain: np.ndarray, n: int, rng: np.random.Generator, rate: float,
          jitter: float = 0.35, gain: float = 1.0) -> np.ndarray:
    out = np.zeros(n, dtype=np.float64)
    grain = np.asarray(grain, dtype=np.float64).reshape(-1)
    if len(grain) < 8 or rate <= 0:
        return out
    period = SR / rate
    pos = int(rng.uniform(0, period))
    guard = 0
    while pos < n - 4 and guard < n:
        guard += 1
        g = resample(grain, float(rng.uniform(0.9, 1.12)))
        g = g * np.hanning(len(g)) * float(rng.uniform(0.45, 1.0)) * gain
        end = min(n, pos + len(g))
        out[pos:end] += g[: end - pos]
        pos += int(period * float(rng.uniform(1.0 - jitter, 1.0 + jitter)))
    return out


def periodic(n: int, partials) -> np.ndarray:
    """Partials forced onto the 1/T grid so the buffer loops sample-accurately."""
    t = np.arange(n, dtype=np.float64) / SR
    duration = n / SR
    y = np.zeros(n, dtype=np.float64)
    for freq, amp in partials:
        if abs(amp) < 1e-8 or freq < 15.0 or freq > SR * 0.45:
            continue
        cycles = max(1, int(round(freq * duration)))
        y += amp * np.sin(2.0 * np.pi * (cycles / duration) * t)
    return y


def trem(n: int, hz: float, depth: float) -> np.ndarray:
    cycles = max(1, int(round(hz * n / SR)))
    t = np.arange(n, dtype=np.float64) / n
    return (1.0 - depth) + depth * (0.5 + 0.5 * np.sin(2.0 * np.pi * cycles * t))


def drum(rng: np.random.Generator, f0: float, dur: float, drop: float = 1.0, decay: float = 0.30) -> np.ndarray:
    n = nsec(dur)
    t = np.arange(n, dtype=np.float64) / SR
    f = f0 * (1.0 + drop * np.exp(-t * 32.0))
    y = np.sin(2.0 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay)
    f2 = f0 * 1.59 * (1.0 + 0.45 * np.exp(-t * 40.0))
    y += 0.42 * np.sin(2.0 * np.pi * np.cumsum(f2) / SR) * np.exp(-t / (decay * 0.48))
    click = lowpass(rng.standard_normal(n), 850.0)
    y += 0.28 * click * np.exp(-t * 150.0)
    return y


def gust(n: int, rng: np.random.Generator, rate: float = 0.18) -> np.ndarray:
    step = max(1, int(SR / 6))
    knots = rng.random(n // step + 3) ** 1.4
    env = np.interp(np.arange(n), np.arange(len(knots)) * step, knots)
    slow = 0.55 + 0.45 * np.sin(2.0 * np.pi * rate * np.arange(n) / SR + float(rng.uniform(0, 4)))
    return 0.25 + 0.75 * env * np.clip(slow, 0.2, 1.4)


# --- cathedral -----------------------------------------------------------------

def _image_coord(src: float, length: float, index: int) -> float:
    if index % 2 == 0:
        return index * length + src
    return index * length + (length - src)


def _deposit(ir: np.ndarray, pos: float, amp: float) -> None:
    i = int(np.floor(pos))
    frac = pos - i
    if 0 <= i < len(ir):
        ir[i] += amp * (1.0 - frac)
    if 0 <= i + 1 < len(ir):
        ir[i + 1] += amp * frac


def make_ir(seconds: float, listener_x: float, seed: int) -> np.ndarray:
    """Rectangular stone nave: image sources to order 4, then a long coloured tail."""
    rng = np.random.default_rng(seed)
    n = nsec(seconds)
    ir = np.zeros(n, dtype=np.float64)
    c = 343.0
    room = np.array([54.0, 17.5, 23.0])  # length, width, height, metres
    src = np.array([22.0, 1.55, 7.5])
    lis = np.array([listener_x, 1.7, 13.0])
    order = 4
    reflection = 0.90
    for ix in range(-order, order + 1):
        for iy in range(-order, order + 1):
            for iz in range(-order, order + 1):
                bounces = abs(ix) + abs(iy) + abs(iz)
                if bounces > order:
                    continue
                image = np.array([
                    _image_coord(src[0], room[0], ix),
                    _image_coord(src[1], room[1], iy),
                    _image_coord(src[2], room[2], iz),
                ])
                dist = float(np.linalg.norm(image - lis))
                dist = max(dist, 0.4)
                delay = dist / c
                if delay >= seconds - 0.02:
                    continue
                amp = (1.0 / dist) * (reflection ** bounces) * np.exp(-0.0018 * dist)
                _deposit(ir, delay * SR, amp)

    mix = nsec(0.09)
    tail_n = n - mix
    bands = (
        (32, 90, 7.4),
        (90, 220, 6.6),
        (220, 600, 5.6),
        (600, 1600, 4.5),
        (1600, 4000, 3.3),
        (4000, 11000, 2.1),
    )
    noise = rng.standard_normal(tail_n)
    tail = np.zeros(tail_n, dtype=np.float64)
    tt = np.arange(tail_n, dtype=np.float64) / SR
    for lo, hi, rt60 in bands:
        band = bandpass(noise, lo, hi, order=3)
        tau = rt60 / 6.907
        tail += band * np.exp(-tt / tau)
    rise = nsec(0.04)
    tail[:rise] *= np.linspace(0.0, 1.0, rise)
    early = ir[nsec(0.02) : mix]
    early_rms = np.sqrt(np.mean(early * early) + 1e-18)
    head_rms = np.sqrt(np.mean(tail[: nsec(0.05)] ** 2) + 1e-18)
    ir[mix:] += tail * (early_rms * 0.85 / head_rms)

    ir = highpass(ir, 28.0, order=2)
    window = ir[: nsec(0.08)]
    peak_at = int(np.argmax(np.abs(window)))
    half = nsec(0.0015)
    ir[max(0, peak_at - half) : peak_at + half] = 0.0
    end = nsec(0.05)
    ir[-end:] *= np.linspace(1.0, 0.0, end)
    early_peak = np.max(np.abs(ir[: nsec(0.12)])) + 1e-12
    ir *= 0.45 / early_peak
    return ir


def rt60(ir: np.ndarray) -> float:
    energy = np.cumsum((ir ** 2)[::-1])[::-1]
    db = 10.0 * np.log10(energy / (energy[0] + 1e-20) + 1e-20)

    def at(level: float) -> float:
        idx = int(np.argmax(db <= level))
        return idx / SR

    t5, t35 = at(-5.0), at(-35.0)
    if t35 <= t5 + 0.05:
        return 0.0
    return (t35 - t5) * 2.0


def build_cathedral() -> None:
    log("building cathedral impulse response")
    mono = make_ir(7.2, 9.0, 11)
    left = make_ir(7.2, 8.82, 21)
    right = make_ir(7.2, 9.18, 22)
    IR["mono"] = mono
    IR["stereo"] = np.column_stack([left, right])
    IR["early"] = mono[: nsec(0.14)].copy()
    log(f"cathedral RT60 {rt60(mono):.2f}s  early {len(IR['early'])} samples")


def wet_tail(x: np.ndarray, amount: float, tail_s: float) -> np.ndarray:
    if amount <= 0.0 or tail_s <= 0.0:
        return np.asarray(x, dtype=np.float64)
    dry = np.asarray(x, dtype=np.float64).reshape(-1)
    rev = signal.oaconvolve(dry, IR["mono"], mode="full")
    rms_d = np.sqrt(np.mean(dry * dry) + 1e-18)
    rms_r = np.sqrt(np.mean(rev[: len(dry)] ** 2) + 1e-18)
    extra = nsec(tail_s)
    y = np.zeros(len(dry) + extra, dtype=np.float64)
    y[: len(dry)] = dry
    m = min(len(y), len(rev))
    y[:m] += amount * (rms_d / rms_r) * rev[:m]
    return y


def wet_loop(x: np.ndarray, amount: float, early: bool = False) -> np.ndarray:
    if amount <= 0.0:
        return x
    stereo = x.ndim == 2
    work = x[:, None] if not stereo else x
    ir = IR["early"] if early else IR["stereo"]
    out = np.empty_like(work)
    for ch in range(work.shape[1]):
        kernel = ir if ir.ndim == 1 else ir[:, min(ch, ir.shape[1] - 1)]
        rev = _circular_conv(work[:, ch], kernel)
        rms_d = np.sqrt(np.mean(work[:, ch] ** 2) + 1e-18)
        rms_r = np.sqrt(np.mean(rev ** 2) + 1e-18)
        out[:, ch] = work[:, ch] + amount * (rms_d / rms_r) * rev
    return out[:, 0] if not stereo else out


def _circular_conv(x: np.ndarray, kernel: np.ndarray) -> np.ndarray:
    full = signal.oaconvolve(x, kernel, mode="full")
    n = len(x)
    out = np.zeros(n, dtype=np.float64)
    for i in range(0, len(full), n):
        chunk = full[i : i + n]
        out[: len(chunk)] += chunk
    return out


# --- loudness ------------------------------------------------------------------

def _k_filters():
    # High shelf (BS.1770 pre-filter) plus the RLB highpass, bilinear at this rate.
    def shelf():
        db = 3.999843853973347
        f0 = 1681.974450955533
        q = 0.7071752369554196
        k = np.tan(np.pi * f0 / SR)
        vh = 10 ** (db / 20.0)
        vb = vh ** 0.4996667741545416
        a0 = 1.0 + k / q + k * k
        b = np.array([vh + vb * k / q + k * k, 2.0 * (k * k - vh), vh - vb * k / q + k * k]) / a0
        a = np.array([1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0])
        return b, a

    def hipass():
        f0 = 38.13547087602444
        q = 0.5003270373238773
        k = np.tan(np.pi * f0 / SR)
        a0 = 1.0 + k / q + k * k
        b = np.array([1.0, -2.0, 1.0]) / a0
        a = np.array([1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0])
        return b, a

    return shelf(), hipass()


_KB = None


def k_weight(x: np.ndarray) -> np.ndarray:
    global _KB
    if _KB is None:
        _KB = _k_filters()
    (b1, a1), (b2, a2) = _KB
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x))


def integrated_lufs(x: np.ndarray) -> float:
    audio = np.asarray(x, dtype=np.float64)
    if audio.ndim == 1:
        audio = np.column_stack([audio, audio])
    weighted = np.column_stack([k_weight(audio[:, 0]), k_weight(audio[:, 1])])
    win = nsec(0.4)
    hop = nsec(0.1)
    if len(weighted) < win:
        ms = np.mean(weighted * weighted, axis=0)
        z = float(ms[0] + ms[1])
        return -0.691 + 10.0 * np.log10(max(z, 1e-20)) - LUFS_BIAS
    zs = []
    for i in range(0, len(weighted) - win + 1, hop):
        block = weighted[i : i + win]
        ms = np.mean(block * block, axis=0)
        zs.append(ms[0] + ms[1])
    z = np.asarray(zs, dtype=np.float64)
    loud = -0.691 + 10.0 * np.log10(np.maximum(z, 1e-20))
    absolute = loud > -70.0
    if not np.any(absolute):
        return -70.0
    ungated = -0.691 + 10.0 * np.log10(np.mean(z[absolute]) + 1e-20)
    keep = loud > (ungated - 10.0)
    if not np.any(keep):
        keep = absolute
    raw = -0.691 + 10.0 * np.log10(np.mean(z[keep]) + 1e-20)
    return float(raw - LUFS_BIAS)


def calibrate_lufs() -> float:
    global LUFS_BIAS
    LUFS_BIAS = 0.0
    t = np.arange(SR * 2) / SR
    amp = 10 ** (-20.0 / 20.0)
    tone = amp * np.sin(2.0 * np.pi * 1000.0 * t)
    raw = integrated_lufs(np.column_stack([tone, tone]))
    LUFS_BIAS = raw - (-20.0)
    check = integrated_lufs(np.column_stack([tone, tone]))
    log(f"LUFS calibration bias {LUFS_BIAS:+.3f} dB, 1 kHz stereo -20 dBFS reads {check:.2f} LUFS")
    return check


def master_music(x: np.ndarray) -> np.ndarray:
    """Hit about -20 LUFS without breaking a sample-accurate loop join."""
    y = np.asarray(x, dtype=np.float64)
    if y.ndim == 1:
        y = np.column_stack([y, y])
    y = y - np.mean(y, axis=0, keepdims=True)
    ceiling = 10 ** (-1.0 / 20.0)
    for _ in range(6):
        measured = integrated_lufs(y)
        peak = float(np.max(np.abs(y)))
        if abs(measured - MUSIC_LUFS) < 0.3 and peak <= ceiling:
            break
        gain = float(np.clip(10 ** ((MUSIC_LUFS - measured) / 20.0), 0.2, 8.0))
        y *= gain
        if float(np.max(np.abs(y))) > ceiling:
            # Memoryless, so a continuous join stays continuous.
            y = np.tanh(y / ceiling) * ceiling
    y -= np.mean(y, axis=0, keepdims=True)
    peak = float(np.max(np.abs(y)))
    if peak > ceiling:
        y *= ceiling / peak
    return y


# --- effects -------------------------------------------------------------------

def swing(rng, f0, f1, bw, dur, metal, metal_gain, curve=1.0, power=1.25):
    n = nsec(dur)
    y = moving_noise(n, rng, f0, f1, bw, curve) * (np.sin(np.linspace(0, np.pi, n)) ** power)
    if metal > 0:
        tick = modal(nsec(0.14), steel_partials(metal, 8, 0.02, 0.08, 0.45))
        y = mix_at(y, tick, dur * float(rng.uniform(0.45, 0.75)), metal_gain)
    return y


def fx_swing_light(rng):
    return swing(rng, rng.uniform(1500, 2100), rng.uniform(2800, 4200), rng.uniform(550, 900),
                 rng.uniform(0.20, 0.34), rng.uniform(1600, 2400), 0.28, power=1.15)


def fx_swing_heavy(rng):
    y = swing(rng, rng.uniform(180, 320), rng.uniform(700, 1200), rng.uniform(280, 480),
              rng.uniform(0.42, 0.62), rng.uniform(90, 160), 0.45, curve=1.3, power=1.5)
    thump = drum(rng, rng.uniform(48, 70), 0.18, drop=0.6, decay=0.08)
    return mix_at(y, thump, 0.0, 0.55)


def fx_swing_thrust(rng):
    return swing(rng, rng.uniform(500, 800), rng.uniform(1600, 2400), rng.uniform(140, 260),
                 rng.uniform(0.16, 0.26), rng.uniform(900, 1400), 0.22, curve=0.7, power=0.9)


def fx_blade_enter(rng):
    dur = float(rng.uniform(0.55, 0.85))
    n = nsec(dur)
    t = np.linspace(0, 1, n)
    y = moving_noise(n, rng, 280, 2000, 520) * (t ** 1.3)
    for k in range(6):
        freq = float(rng.uniform(380, 620)) * (1.38 ** k)
        seg = modal(nsec(0.36), steel_partials(freq, 7, 0.028, 0.22, 0.42))
        y = mix_at(y, seg, dur * k / 9.0, 0.28)
    y *= np.sin(np.linspace(0, np.pi, len(y))) ** 0.55
    return y


def fx_blade_exit(rng):
    dur = float(rng.uniform(0.45, 0.70))
    n = nsec(dur)
    t = np.linspace(0, 1, n)
    y = moving_noise(n, rng, 1800, 240, 480, curve=1.2) * ((1.0 - t) ** 0.6)
    y += modal_glide(n, rng.uniform(900, 1400), rng.uniform(180, 320),
                     ((1.0, 0.7), (2.4, 0.35), (3.8, 0.18)), 0.35)
    return y * np.sin(np.linspace(0, np.pi, len(y))) ** 0.5


def fx_blade_loop(rng):
    n = nsec(5.0)
    partials = []
    f0 = 740.0
    for k in range(1, 12):
        freq = f0 * k * np.sqrt(1.0 + 0.018 * k * k)
        partials.append((freq, 0.55 / (k ** 0.45)))
    y = periodic(n, partials) * trem(n, 3.0, 0.10)
    grit_src = bandpass(rng.standard_normal(n + nsec(0.3)), 2000, 7000)
    grit = seamless(grit_src, nsec(0.3))
    y = y + 0.035 * fit_len(grit, n)
    return y


def fx_blade_cut(rng):
    n = nsec(rng.uniform(0.28, 0.42))
    crack = bandpass(rng.standard_normal(n), 2200, 7800)
    crack *= np.exp(-np.arange(n) / SR * rng.uniform(28, 45))
    ring = modal(nsec(0.34), steel_partials(rng.uniform(1100, 1800), 12, 0.03, 0.16, 0.32))
    y = mix_at(crack, ring, 0.0, 0.85)
    air = moving_noise(nsec(0.16), rng, 3000, 900, 700)
    return mix_at(y, air, 0.0, 0.35)


def fx_hit_flesh(rng):
    f0 = float(rng.uniform(70, 110))
    body = modal(nsec(0.26), flesh_partials(f0))
    n = len(body)
    wet = lowpass(rng.standard_normal(n), 480.0)
    wet *= np.exp(-np.arange(n) / SR * 35.0)
    return body * 0.9 + wet * 0.55


def fx_hit_armor(rng):
    f0 = float(rng.uniform(280, 460))
    ring = modal(nsec(0.62), steel_partials(f0, 16, 0.02, 0.42, 0.28))
    n = nsec(0.045)
    click = bandpass(rng.standard_normal(n), 2800, 9000)
    click *= np.linspace(1.0, 0.0, n)
    y = mix_at(ring, click, 0.0, 0.85)
    spark = modal(nsec(0.2), steel_partials(rng.uniform(1800, 2600), 8, 0.04, 0.08, 0.25))
    return mix_at(y, spark, 0.0, 0.55)


def fx_hit_stone(rng):
    f0 = float(rng.uniform(160, 280))
    body = modal(nsec(0.34), (
        (f0, 1.0, 0.07),
        (f0 * 1.73, 0.6, 0.045),
        (f0 * 2.41, 0.35, 0.03),
        (f0 * 3.3, 0.18, 0.02),
    ))
    grit = bandpass(rng.standard_normal(len(body)), 400, 2800)
    grit *= np.exp(-np.arange(len(body)) / SR * 22.0)
    return body + 0.55 * grit


def fx_parry(rng):
    a = modal(nsec(0.48), steel_partials(rng.uniform(520, 780), 14, 0.025, 0.28, 0.30))
    b = modal(nsec(0.40), steel_partials(rng.uniform(900, 1400), 12, 0.03, 0.18, 0.28))
    y = mix_at(a, b, 0.008, 0.85)
    spark = bandpass(rng.standard_normal(nsec(0.03)), 4000, 10000)
    spark *= np.linspace(1, 0, len(spark))
    return mix_at(y, spark, 0.0, 0.7)


def fx_absolution(rng):
    n = nsec(3.3)
    y = np.zeros(n)
    for freq, amp in ((392.00, 0.72), (493.88, 0.55), (587.33, 0.46), (784.00, 0.16)):
        y += modal(n, bell_partials(freq, 2.1, amp))
    attack = np.clip(np.arange(n) / SR / 0.40, 0.0, 1.0)
    y *= attack * attack * (3.0 - 2.0 * attack)
    sung = voice(nsec(2.2), rng, 196.0, "ah", 0.15, vibrato=4.2, cents=6.0)
    sung *= np.linspace(0.0, 1.0, len(sung))
    return mix_at(y, sung, 0.2, 0.32)


def fx_step_stone(rng):
    f0 = float(rng.uniform(180, 340))
    tap = modal(nsec(0.12), bone_partials(f0, 0.03) + [(f0 * 0.45, 0.4, 0.04)])
    grit = bandpass(rng.standard_normal(nsec(0.08)), 500, 3000)
    grit *= np.exp(-np.linspace(0, 6, len(grit)))
    return mix_at(tap, grit, 0.0, 0.4)


def fx_step_ash(rng):
    n = nsec(rng.uniform(0.16, 0.26))
    bed = lowpass(rng.standard_normal(n), 900.0)
    grain = lowpass(rng.standard_normal(nsec(0.03)), 1200.0)
    y = bed * np.exp(-np.linspace(0, 5, n)) * 0.35
    y += cloud(grain, n, rng, rate=70, jitter=0.55, gain=0.5)
    return y


def fx_step_grass(rng):
    n = nsec(rng.uniform(0.20, 0.30))
    blades = bandpass(rng.standard_normal(n), 1800, 7500) * np.sin(np.linspace(0, np.pi, n)) ** 1.5 * 0.35
    stalk = highpass(rng.standard_normal(nsec(0.012)), 1500.0) * np.exp(-np.linspace(0, 6, nsec(0.012)))
    y = blades + cloud(stalk, n, rng, rate=90, jitter=0.7, gain=0.35)
    earth = lowpass(rng.standard_normal(nsec(0.10)), 260.0) * np.exp(-np.linspace(0, 6, nsec(0.10)))
    return mix_at(y, earth, 0.02, 1.6)


def fx_step_wood(rng):
    f0 = float(rng.uniform(85, 130))
    board = modal(nsec(0.22), ((f0, 1.0, 0.07), (f0 * 2.3, 0.5, 0.04), (f0 * 4.1, 0.25, 0.02)))
    heel = bandpass(rng.standard_normal(nsec(0.03)), 400, 2600) * np.exp(-np.linspace(0, 7, nsec(0.03)))
    return mix_at(board, heel, 0.0, 0.45)


def fx_step_water(rng):
    splash = lowpass(rng.standard_normal(nsec(0.22)), 1600.0)
    splash *= np.exp(-np.linspace(0, 7, len(splash)))
    drop = modal(nsec(0.16), (
        (rng.uniform(900, 1800), 0.7, 0.03),
        (rng.uniform(350, 600), 0.8, 0.06),
    ))
    return mix_at(splash, drop, 0.01, 0.7)


def fx_jump(rng):
    n = nsec(rng.uniform(0.24, 0.34))
    air = moving_noise(n, rng, 350, 1100, 400) * np.linspace(0.2, 1.0, n)
    cloth = bandpass(rng.standard_normal(n), 700, 2500) * np.sin(np.linspace(0, np.pi, n))
    return air * 0.7 + cloth * 0.35


def fx_land(rng):
    body = drum(rng, rng.uniform(55, 80), 0.28, drop=1.2, decay=0.12)
    stone = fx_step_stone(rng)
    breath = moving_noise(nsec(0.2), rng, 500, 200, 300) * np.linspace(1, 0, nsec(0.2))
    y = mix_at(body, stone, 0.0, 0.55)
    return mix_at(y, breath, 0.05, 0.25)


def fx_dodge(rng):
    n = nsec(rng.uniform(0.22, 0.32))
    y = moving_noise(n, rng, 400, 1800, 500, curve=0.6)
    y *= np.sin(np.linspace(0, np.pi, n)) ** 0.8
    cloth = bandpass(rng.standard_normal(n), 900, 3000) * np.sin(np.linspace(0, np.pi, n))
    return y + 0.3 * cloth


def fx_flask(rng):
    y = np.zeros(nsec(0.95))
    pop_n = nsec(0.035)
    pop = highpass(rng.standard_normal(pop_n), 1400.0) * np.linspace(1, 0, pop_n)
    glass = modal(nsec(0.45), (
        (rng.uniform(220, 340), 0.9, 0.16),
        (rng.uniform(780, 1100), 0.45, 0.10),
        (rng.uniform(1500, 1900), 0.28, 0.07),
    ))
    slosh_n = nsec(0.38)
    slosh = lowpass(rng.standard_normal(slosh_n), 550.0)
    slosh *= 0.45 + 0.55 * np.sin(np.linspace(0, rng.uniform(10, 16), slosh_n))
    gulp = voice(nsec(0.32), rng, rng.uniform(95, 140), "uh", 0.5, vibrato=3.0, cents=4.0)
    y = mix_at(y, pop, 0.0, 0.9)
    y = mix_at(y, glass, 0.02, 0.55)
    y = mix_at(y, slosh, 0.06, 0.4)
    return mix_at(y, gulp, 0.48, 0.65)


def fx_hurt(rng):
    n = nsec(rng.uniform(0.30, 0.55))
    vowel = ("uh", "ah", "o", "e")[int(rng.integers(0, 4))]
    y = voice(n, rng, float(rng.uniform(105, 180)), vowel, 0.38, vibrato=6.0,
              cents=20.0, glide=float(rng.uniform(-0.5, -0.15)))
    y *= np.linspace(1.0, 0.25, len(y))
    return y


def fx_death(rng):
    n = nsec(1.5)
    y = voice(n, rng, 150.0, "uh", 0.55, vibrato=5.0, cents=18.0, glide=-1.1)
    y *= np.linspace(1.0, 0.05, len(y))
    body = drum(rng, 48.0, 0.45, drop=1.3, decay=0.18)
    cloth = lowpass(rng.standard_normal(nsec(0.3)), 700.0) * np.exp(-np.linspace(0, 5, nsec(0.3)))
    armor = modal(nsec(0.4), steel_partials(420, 8, 0.03, 0.12, 0.5))
    y = mix_at(y, body, 0.95, 0.9)
    y = mix_at(y, cloth, 1.0, 0.35)
    return mix_at(y, armor, 1.05, 0.25)


def fx_heartbeat(rng):
    n = nsec(0.84)
    y = np.zeros(n)
    lub = drum(rng, 46.0, 0.16, drop=0.7, decay=0.07)
    dub = drum(rng, 58.0, 0.12, drop=0.4, decay=0.055) * 0.62
    y = mix_at(y, lub, 0.05, 1.0)
    y = mix_at(y, dub, 0.20, 0.75)
    y = fit_len(y, n)
    edge = nsec(0.025)
    y[:edge] *= np.linspace(0, 1, edge)
    y[-edge:] *= np.linspace(1, 0, edge)
    y[0] = 0.0
    y[-1] = 0.0
    return y


def fx_enemy_windup(rng):
    n = nsec(rng.uniform(0.55, 0.8))
    inhale = moving_noise(n, rng, 280, 1400, 360, curve=0.8)
    inhale *= np.linspace(0.15, 1.0, n) ** 1.2
    metal = modal_glide(nsec(0.5), rng.uniform(140, 220), rng.uniform(300, 480),
                        ((1.0, 0.6), (2.7, 0.3), (4.2, 0.15)), 0.4)
    return mix_at(inhale, metal, 0.1, 0.35)


def fx_enemy_hurt(rng):
    n = nsec(rng.uniform(0.28, 0.5))
    vowel = ("ah", "uh", "o", "e")[int(rng.integers(0, 4))]
    y = voice(n, rng, float(rng.uniform(140, 260)), vowel, 0.3, vibrato=7.0, cents=25.0, glide=-0.35)
    y *= np.linspace(1.0, 0.2, len(y))
    return y


def fx_enemy_death(rng):
    grunt = voice(nsec(0.45), rng, float(rng.uniform(120, 200)), "ah", 0.4, glide=-0.8)
    grunt *= np.linspace(1, 0, len(grunt))
    fall = drum(rng, 60, 0.35, drop=1.0, decay=0.14)
    clatter = modal(nsec(0.45), steel_partials(rng.uniform(300, 600), 8, 0.04, 0.14, 0.45))
    y = mix_at(grunt, fall, 0.32, 0.8)
    return mix_at(y, clatter, 0.40, 0.4)


def fx_acolyte_voice(rng):
    n = nsec(rng.uniform(0.55, 1.05))
    y = morph_voice(n, rng, float(rng.uniform(190, 260)), "e", "uh", breath=0.72, glide=-0.25)
    rasp = 0.65 + 0.35 * np.sign(np.sin(2 * np.pi * float(rng.uniform(28, 40)) * np.arange(len(y)) / SR))
    rasp = lowpass(rasp, 500)
    return y * rasp


def fx_penitent_voice(rng):
    n = nsec(rng.uniform(0.7, 1.25))
    y = voice(n, rng, float(rng.uniform(82, 110)), "o", 0.22, vibrato=4.2, cents=8.0, glide=-0.15)
    d = max(1, int(0.0028 * SR))
    helm = np.zeros(len(y))
    helm += y
    helm[d:] += 0.6 * y[:-d]
    helm[2 * d :] += 0.28 * y[:-2 * d]
    return bandpass(helm, 80, 2200)


def fx_penitent_slam(rng):
    n = nsec(0.55)
    whoosh = moving_noise(n, rng, 500, 120, 280, curve=1.4)
    whoosh *= np.sin(np.linspace(0, np.pi, n)) ** 1.2
    rattle = cloud(modal(nsec(0.04), steel_partials(rng.uniform(600, 1100), 6, 0.05, 0.04, 0.4)),
                   nsec(0.4), rng, rate=22, jitter=0.45, gain=0.6)
    impact = drum(rng, 42, 0.4, drop=1.5, decay=0.2)
    impact = mix_at(impact, fx_hit_stone(rng), 0.0, 0.45)
    y = mix_at(whoosh, rattle, 0.05, 0.5)
    return mix_at(y, impact, 0.42, 1.1)


def fx_cantor_song(rng):
    n = nsec(rng.uniform(3.6, 4.6))
    t = np.linspace(0, 1, n)
    base = float(rng.uniform(270, 340))
    interval = float(rng.uniform(2.5, 4.0)) / 12.0
    contour = base * np.exp2(interval * np.sin(np.pi * t * float(rng.uniform(0.8, 1.3))))
    vib = np.sin(2 * np.pi * float(rng.uniform(5.2, 6.8)) * np.arange(n) / SR)
    f_inst = contour * np.exp2((float(rng.uniform(12, 22)) / 1200.0) * vib)
    cycle_a = vowel_cycle(base, "ah")
    cycle_b = vowel_cycle(base, "i")
    w = 0.5 + 0.5 * np.sin(np.pi * t * 2.0)
    y = osc(cycle_a, f_inst) * (1.0 - w) + osc(cycle_b, f_inst) * w
    # Throat of pipes: a second, hollower harmonic stack.
    pipe = osc(vowel_cycle(base * 0.5, "u"), f_inst * 0.5) * 0.35
    air = moving_noise(n, rng, 1400, 2200, 500) * (0.15 + 0.1 * np.sin(np.pi * t))
    env = np.sin(np.linspace(0, np.pi, n)) ** 0.45
    return (y + pipe + air) * env


def fx_cantor_scream(rng):
    n = nsec(rng.uniform(0.9, 1.35))
    t = np.arange(n) / SR
    f = np.linspace(float(rng.uniform(320, 420)), float(rng.uniform(700, 980)), n)
    f = f * (1.0 + 0.015 * np.sin(2 * np.pi * 18 * t))
    y = osc(vowel_cycle(360, "a"), f)
    y += 0.45 * moving_noise(n, rng, 1800, 4200, 900)
    y = np.tanh(y * 2.4)
    return y * np.sin(np.linspace(0, np.pi, n)) ** 0.35


def fx_bolt_fire(rng):
    n = nsec(rng.uniform(0.28, 0.42))
    y = moving_noise(n, rng, 220, 1100, 280, curve=0.7)
    tone = modal_glide(n, rng.uniform(180, 260), rng.uniform(500, 800),
                       ((1, 0.8), (2.1, 0.3)), 0.2)
    return (y + 0.5 * tone) * np.sin(np.linspace(0, np.pi, len(y))) ** 0.7


def fx_bolt_hit(rng):
    splat = lowpass(rng.standard_normal(nsec(0.2)), 900) * np.exp(-np.linspace(0, 8, nsec(0.2)))
    tone = modal(nsec(0.3), (
        (rng.uniform(300, 420), 0.7, 0.08),
        (rng.uniform(450, 620), 0.5, 0.06),
    ))
    return mix_at(splat, tone, 0.0, 0.6)


def fx_slice_wet(rng):
    n = nsec(rng.uniform(0.36, 0.55))
    tear = moving_noise(n, rng, 1600, 350, 420, curve=1.1)
    am = 0.55 + 0.45 * np.sin(2 * np.pi * float(rng.uniform(45, 70)) * np.arange(n) / SR)
    flesh = modal(nsec(0.3), flesh_partials(rng.uniform(80, 120)))
    y = tear * am
    return mix_at(y, flesh, 0.04, 0.7)


def fx_debris_stone(rng):
    y = np.zeros(nsec(0.15))
    for _ in range(int(rng.integers(5, 9))):
        f = float(rng.uniform(160, 740))
        hit = modal(nsec(rng.uniform(0.05, 0.12)), (
            (f, 1.0, 0.028),
            (f * float(rng.uniform(1.7, 2.5)), 0.5, 0.018),
        ))
        grit = bandpass(rng.standard_normal(len(hit)), 300, 2500) * np.exp(-np.linspace(0, 5, len(hit)))
        y = mix_at(y, hit + 0.4 * grit, float(rng.uniform(0.0, 0.48)), float(rng.uniform(0.35, 1.0)))
    return y


def fx_chain_snap(rng):
    creak = modal_glide(nsec(0.42), rng.uniform(160, 260), rng.uniform(480, 860),
                        ((1.0, 1.0), (2.3, 0.45), (4.1, 0.22)), 0.35, curve=0.7)
    snap = modal(nsec(0.55), steel_partials(rng.uniform(800, 1500), 12, 0.09, 0.16, 0.32))
    burst_n = nsec(0.04)
    burst = highpass(rng.standard_normal(burst_n), 2500) * np.linspace(1, 0, burst_n)
    snap = mix_at(snap, burst, 0.0, 0.6)
    grain = modal(nsec(0.045), steel_partials(rng.uniform(1100, 2000), 5, 0.1, 0.035, 0.4))
    rattle = cloud(grain, nsec(0.5), rng, rate=16, jitter=0.5, gain=0.7)
    y = mix_at(creak, snap, 0.38, 1.0)
    return mix_at(y, rattle, 0.46, 0.5)


def fx_bell_toll(rng):
    nominal = float(rng.uniform(78, 92))
    return modal(nsec(6.2), bell_partials(nominal, 4.2, 1.0))


def fx_bell_fall(rng):
    n = nsec(2.5)
    nominal = 108.0 * (1.0 - 0.46 * np.linspace(0, 1, n) ** 1.35)
    tt = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, amp, tau_s in BELL:
        phase = 2 * np.pi * np.cumsum(nominal * ratio) / SR
        y += amp * np.exp(-tt / (1.5 * tau_s)) * np.sin(phase)
    impact = drum(rng, 38, 0.7, drop=1.6, decay=0.35)
    impact = mix_at(impact, fx_debris_stone(rng), 0.0, 0.7)
    chains = cloud(modal(nsec(0.05), steel_partials(700, 6, 0.08, 0.04, 0.4)),
                   nsec(0.6), rng, rate=14, jitter=0.4, gain=0.5)
    y = mix_at(y, impact, 2.05, 1.25)
    return mix_at(y, chains, 2.1, 0.4)


def fx_gate_open(rng):
    n = nsec(3.8)
    t = np.arange(n) / SR
    f0 = 78.0 * np.exp(-t * 0.12)
    scrape = bandpass(rng.standard_normal(n), 70, 900)
    scrape *= 0.35 + 0.65 * np.abs(np.sin(2 * np.pi * 0.55 * t))
    y = scrape * 0.55
    for ratio, amp in ((1.0, 0.8), (2.4, 0.35), (3.9, 0.18)):
        y += amp * np.sin(2 * np.pi * np.cumsum(f0 * ratio) / SR) * np.exp(-t * 0.22) * 0.35
    clank = modal(nsec(1.3), steel_partials(88, 10, 0.035, 0.9, 0.6))
    return mix_at(y, clank, 3.15, 0.85)


def fx_candle_out(rng):
    n = nsec(rng.uniform(0.20, 0.38))
    puff = moving_noise(n, rng, rng.uniform(500, 800), rng.uniform(160, 320), 420)
    y = puff * np.exp(-np.linspace(0, 4.5, n))
    if rng.random() < 0.75:
        tick = modal(nsec(0.03), bone_partials(rng.uniform(800, 1500), 0.008))
        y = mix_at(y, tick, 0.015, 0.28)
    return y


def fx_note_open(rng):
    n = nsec(rng.uniform(0.42, 0.68))
    paper = bandpass(rng.standard_normal(n), 700, 4200)
    env = np.abs(lowpass(rng.standard_normal(n), 18))
    env = env / (np.max(env) + 1e-9)
    grain = bandpass(rng.standard_normal(nsec(0.018)), 1400, 6000)
    return paper * env * 0.45 + cloud(grain, n, rng, rate=36, jitter=0.6, gain=0.35)


def fx_ui_move(rng):
    return modal(nsec(0.045), bone_partials(float(rng.uniform(1700, 2800)), 0.010))


def fx_ui_accept(rng):
    f = float(rng.uniform(720, 880))
    y = modal(nsec(0.16), ((f, 0.8, 0.07), (f * 1.498, 0.45, 0.09), (f * 2.0, 0.18, 0.05)))
    return y


def fx_checkpoint(rng):
    y = np.zeros(nsec(2.6))
    hymn = (293.66, 349.23, 329.63)
    for i, freq in enumerate(hymn):
        note = modal(nsec(1.4), bell_partials(freq, 1.3, 0.7))
        attack = nsec(0.04)
        note[:attack] *= np.linspace(0, 1, attack)
        y = mix_at(y, note, 0.15 + i * 0.55, 0.8)
    sung = voice(nsec(1.8), rng, 146.83, "ah", 0.12, vibrato=4.0, cents=5.0)
    return mix_at(y, sung, 0.3, 0.22)


def fx_boss_roar(rng):
    n = nsec(3.0)
    y = np.zeros(n)
    pitches = (82, 92, 110, 123, 138, 155, 185, 207, 233, 277)
    for i in range(40):
        f0 = float(pitches[i % len(pitches)]) * float(rng.uniform(0.97, 1.03))
        vowel = ("ah", "uh", "o", "a")[i % 4]
        f_inst = np.full(n, f0) * np.exp2((8.0 / 1200.0) * np.sin(2 * np.pi * (4.5 + (i % 5) * 0.2) * np.arange(n) / SR + i))
        v = osc(vowel_cycle(f0, vowel), f_inst)
        pan_delay = (i * 17) % 200
        v = np.roll(v, pan_delay)
        y += v * (0.55 / np.sqrt(40))
    sub = modal(n, ((42.0, 1.0, 0.8), (67.0, 0.4, 0.4)))
    env = np.sin(np.linspace(0, np.pi, n)) ** 0.6
    return (y + 0.35 * sub) * env


def fx_boss_tendril(rng):
    n = nsec(rng.uniform(0.8, 1.2))
    whip = modal_glide(n, rng.uniform(140, 200), rng.uniform(50, 80), ((1, 1), (1.7, 0.4)), 0.5, curve=1.3)
    grain = lowpass(rng.standard_normal(nsec(0.05)), 600)
    wet = cloud(grain, n, rng, rate=12, jitter=0.5, gain=0.8)
    sq = 0.5 + 0.5 * np.sin(2 * np.pi * float(rng.uniform(8, 14)) * np.arange(len(wet)) / SR)
    return whip * 0.7 + wet * sq


def fx_boss_head_die(rng):
    n = nsec(1.1)
    y = voice(n, rng, float(rng.uniform(180, 240)), "ah", 0.35, glide=-0.9)
    y *= np.linspace(1, 0, len(y))
    wet = fx_slice_wet(rng) * 0.5
    tone = modal(nsec(0.8), bell_partials(rng.uniform(400, 520), 0.6, 0.4))
    y = mix_at(y, wet, 0.15, 0.6)
    return mix_at(y, tone, 0.25, 0.35)


def fx_crow(rng):
    n = nsec(rng.uniform(0.36, 0.72))
    t = np.arange(n) / SR
    f = float(rng.uniform(640, 920)) * np.exp(-t * float(rng.uniform(0.7, 1.7)))
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR)
    rasp = 0.55 + 0.45 * np.sin(2 * np.pi * float(rng.uniform(34, 60)) * t)
    noise = moving_noise(n, rng, 1600, 900, 650)
    y = (0.7 * tone + 0.5 * noise) * rasp
    y *= np.sin(np.linspace(0, np.pi, n)) ** 0.65
    if rng.random() < 0.45:
        y = mix_at(y, y[: int(len(y) * 0.7)] * 0.75, float(rng.uniform(0.16, 0.28)), 0.85)
    return y


def fx_light_hum(rng):
    n = nsec(8.0)
    # Warm, and a little wrong: the fifth is flat.
    y = periodic(n, (
        (196.00, 0.75),
        (198.00, 0.50),
        (291.50, 0.22),
        (392.00, 0.08),
        (784.00, 0.025),
    ))
    y *= trem(n, 0.25, 0.14)
    air = seamless(lowpass(rng.standard_normal(n + nsec(0.5)), 900), nsec(0.5))
    return y + 0.03 * fit_len(air, n)


# --- the wagon -----------------------------------------------------------------
def wood_partials(rng, f0):
    return [(f0 * r * float(rng.uniform(.97, 1.03)), g, t) for r, g, t in
            ((1, 1.0, .050), (1.62, .7, .036), (2.41, .5, .026), (3.3, .32, .018), (4.6, .2, .012), (6.2, .12, .008))]


def knock(rng, f0, soft=2600):
    y = modal(nsec(.22), wood_partials(rng, f0))
    y[: nsec(.004)] += rng.standard_normal(nsec(.004)) * .5
    return polish(lowpass(y, soft))


def squelch(rng, dur, lo=250, hi=2600):
    """Mud giving way: small bubbles and grit rather than a splash."""
    n = nsec(dur)
    y = bandpass(rng.standard_normal(n), lo, hi) * np.sin(np.linspace(0, np.pi, n)) ** 1.6 * .35
    for _ in range(int(14 * dur / .2)):
        f = float(rng.uniform(320, 1500))
        m = nsec(float(rng.uniform(.008, .03)))
        b = np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.7, m)) / SR) * np.hanning(m)
        y = mix_at(y, b, float(rng.uniform(0, dur * .85)), float(rng.uniform(.05, .3)))
    return y[:n]


def fx_wagon_creak(rng):
    """Stick and slip: a joint grabs and lets go faster and slower, heard through the timber."""
    dur = float(rng.uniform(.5, 1.3))
    n = nsec(dur)
    t = np.linspace(0, 1, n)
    rate = float(rng.uniform(38, 80)) * (1 + float(rng.uniform(.3, 1.1)) * np.sin(np.pi * t ** float(rng.uniform(.7, 1.5))))
    rate *= 1 + .10 * lowpass(rng.standard_normal(n), 30) / .03 * .05
    ph = np.cumsum(rate) / SR
    hits = np.diff(np.floor(ph), prepend=0) > 0
    exc = np.zeros(n)
    exc[hits] = rng.uniform(.5, 1, int(hits.sum()))
    y = np.zeros(n)
    for f, g, bw in ((310, 1, 60), (690, .9, 90), (1130, .7, 130), (1900, .4, 220), (2900, .18, 380)):
        f *= float(rng.uniform(.88, 1.12))
        y += g * bandpass(exc, f - bw, f + bw, 1)
    y += .08 * bandpass(rng.standard_normal(n), 500, 2200) * np.abs(y) / (np.max(np.abs(y)) + 1e-9)
    return lowpass(y, 3600) * np.sin(np.pi * t) ** .7


def fx_wagon_jolt(rng):
    y = drum(rng, float(rng.uniform(44, 60)), .5, drop=.8, decay=.10) * .8
    for i in range(int(rng.integers(4, 8))):
        y = mix_at(y, knock(rng, float(rng.uniform(150, 420))), .012 + i * float(rng.uniform(.018, .055)), float(rng.uniform(.2, .7)) / (1 + i * .3))
    for i in range(5):
        y = mix_at(y, polish(modal(nsec(.12), [(float(rng.uniform(1800, 4200)), .5, .02), (float(rng.uniform(4000, 6500)), .3, .012)])), float(rng.uniform(.02, .3)), .10)
    return mix_at(y, squelch(rng, .25), .02, .5)


def fx_armour_shift(rng):
    y = np.zeros(nsec(.7))
    for i in range(9):
        at = float(rng.beta(2, 3)) * .55
        f = float(rng.uniform(900, 2600))
        y = mix_at(y, polish(modal(nsec(.09), [(f, .6, .012), (f * 1.58, .5, .010), (f * 2.7, .3, .007)])), at, float(rng.uniform(.1, .5)))
    cloth = bandpass(rng.standard_normal(nsec(.6)), 300, 2400) * np.sin(np.linspace(0, np.pi, nsec(.6))) ** 2
    return mix_at(y, cloth, .02, .30)


def fx_horse_snort(rng):
    n = nsec(float(rng.uniform(.7, 1.0)))
    t = np.linspace(0, 1, n)
    flutter = .5 + .5 * np.sin(2 * np.pi * np.cumsum(np.linspace(26, 15, n)) / SR)
    y = bandpass(rng.standard_normal(n), 180, 1700) + .4 * bandpass(rng.standard_normal(n), 1700, 4200)
    return y * flutter ** 1.5 * np.minimum(t * 9, 1) * (1 - t) ** 1.3


def amb_wagon() -> np.ndarray:
    """An axle's turn, a horse's walk, wet ground, loose boards and wind over open land."""
    dur, fade = 63.44, nsec(3.0)  # 52 strides
    n = nsec(dur)
    rng = rng_for("amb_wagon", 1)
    m = n + fade
    tt = np.arange(m) / SR
    wind = np.column_stack([bandpass(pink(m, rng), 140, 620), bandpass(pink(m, rng), 150, 700)]) * gust(m, rng, .05)[:, None] * .50
    whistle = bandpass(pink(m, rng), 620, 980, 2) * gust(m, rng, .09) ** 3 * .5
    wind += np.column_stack([whistle, np.roll(whistle, 900)]) * .4
    turn = .7 + .3 * np.sin(2 * np.pi * tt / 2.93) + .15 * np.sin(2 * np.pi * tt / 2.51 + 1)
    rough = np.clip(.5 + lowpass(rng.standard_normal(m), 3.0, 2) * 60, .15, 1.4)
    roll = lowpass(pink(m, rng), 150) * 1.15 + bandpass(pink(m, rng), 150, 420) * .42
    roll = roll * turn * rough
    grit = bandpass(rng.standard_normal(m), 900, 3800) * np.clip(lowpass(np.abs(rng.standard_normal(m)) ** 6, 260) * .09, 0, 1) * turn * .8
    bed = seamless(wind + np.column_stack([roll + grit, np.roll(roll, 260) * .94 + np.roll(grit, 3100)]) * .55, fade)
    stride = 1.22
    for k in range(52):
        for leg, off in enumerate((0, .25, .5, .75)):
            at = k * stride + (off + float(rng.normal(0, .012))) * stride
            g = float(rng.uniform(.75, 1.05))
            hoof = drum(rng, float(rng.uniform(58, 82)), .22, drop=.9, decay=.055)
            hoof = mix_at(hoof, polish(squelch(rng, float(rng.uniform(.10, .17)), 300, 2000)), .008, .55)
            mix_stereo(bed, polish(lowpass(hoof, 2400)), at % dur, .50 * g, -.34 + (.14 if leg % 2 else -.06))
        for j in range(3):  # harness
            f = float(rng.uniform(2900, 5200))
            ring = polish(modal(nsec(.16), [(f, .5, .028), (f * 1.51, .35, .020), (f * 2.13, .2, .012)]))
            mix_stereo(bed, ring, (k * stride + float(rng.uniform(0, stride))) % dur, float(rng.uniform(.010, .045)), -.4)
        if rng.random() < .85:  # boards talking
            t0 = k * stride + float(rng.uniform(0, 1))
            for j in range(int(rng.integers(1, 5))):
                mix_stereo(bed, knock(rng, float(rng.uniform(170, 520)), 1900), (t0 + j * float(rng.uniform(.05, .16))) % dur, float(rng.uniform(.03, .14)), float(rng.uniform(-.7, .7)))
    for k in range(9):  # canvas
        c = lowpass(rng.standard_normal(nsec(.32)), 700) * np.exp(-np.linspace(0, 7, nsec(.32)))
        mix_stereo(bed, polish(c), float(rng.uniform(0, dur)), .30, float(rng.uniform(-.6, .6)))
    return bed


def fx_thunder(rng):
    """Far off, behind hills: no crack, only the long roll."""
    n = nsec(float(rng.uniform(6.0, 7.5)))
    t = np.linspace(0, 1, n)
    swell = np.zeros(n)
    for k in range(9):
        c = float(rng.uniform(.03, .62)); w = float(rng.uniform(.025, .10))
        swell += float(rng.uniform(.35, 1)) * np.exp(-((t - c) / w) ** 2) * (1 - c * .8)
    low = lowpass(pink(n, rng), 95) * 1.5 + bandpass(pink(n, rng), 90, 260) * .5
    return low * swell * np.minimum(t * 14, 1) * (1 - t) ** 1.2


def amb_rain() -> np.ndarray:
    """Steady rain heard from under waxed canvas: the drumming close overhead, the hiss of the moor beyond."""
    dur, fade = 26.0, nsec(2.0)
    n = nsec(dur)
    rng = rng_for("amb_rain", 1)
    m = n + fade
    hiss = np.column_stack([bandpass(pink(m, rng), 900, 7200), bandpass(pink(m, rng), 900, 7200)]) * (.75 + .25 * gust(m, rng, .12))[:, None] * .85
    body = np.column_stack([bandpass(pink(m, rng), 220, 900), bandpass(pink(m, rng), 220, 900)]) * .5
    bed = seamless(hiss + body, fade)
    grains = []
    for k in range(28):  # single drops on tight cloth
        g = nsec(float(rng.uniform(.016, .045)))
        f = float(rng.uniform(260, 1150))
        e = np.exp(-np.linspace(0, float(rng.uniform(5, 9)), g))
        x = np.sin(2 * np.pi * f * (1 + .25 * e) * np.arange(g) / SR) * e * .6 + lowpass(rng.standard_normal(g), 3600) * e ** 2 * .7
        grains.append(polish(x))
    for k in range(int(dur * 95)):
        mix_stereo(bed, grains[int(rng.integers(28))], float(rng.uniform(0, dur)), .05 + .42 * float(rng.random()) ** 3.5, float(rng.uniform(-.85, .85)))
    return bed


# name, variants, function, wet amount, tail seconds, loop
def amb_heath() -> np.ndarray:
    """Wind over open heath: slow gusts, and dry grass answering each a moment later."""
    dur, fade = 34.0, nsec(3.0)
    n = nsec(dur); rng = rng_for("amb_heath", 1); m = n + fade
    g = gust(m, rng, .10); late = np.roll(g, nsec(.35))
    low = np.column_stack([bandpass(pink(m, rng), 90, 420) for _ in range(2)]) * (.35 + .65 * g)[:, None]
    howl = np.column_stack([moving_noise_from(pink(m, rng), 430 + 330 * g, 150) for _ in range(2)]) * (g ** 2)[:, None] * .55
    grass = np.column_stack([bandpass(pink(m, rng), 2600, 9000) for _ in range(2)]) * (.15 + .85 * late ** 2)[:, None] * .7
    return seamless(low + howl + grass, fade)


def amb_sea() -> np.ndarray:
    """Waves against rock, far below and close by."""
    dur, fade = 36.0, nsec(3.0)
    n = nsec(dur); rng = rng_for("amb_sea", 1)
    bed = seamless(np.column_stack([bandpass(pink(n + fade, rng), 60, 500) for _ in range(2)]) * .45, fade)
    t = 0.0
    while t < dur - 1:
        L = float(rng.uniform(4.5, 7.5)); k = nsec(L); x = np.linspace(0, 1, k)
        env = np.where(x < .32, (x / .32) ** 2.2, np.exp(-(x - .32) * 5.0)) * np.clip((1 - x) * 8, 0, 1)
        w = bandpass(pink(k, rng), 130, 1500) * env + bandpass(pink(k, rng), 1500, 7000) * env ** 2 * .7
        i = nsec(t); a, pan = float(rng.uniform(.5, 1.0)), float(rng.uniform(-.6, .6))
        idx = (np.arange(k) + i) % len(bed); bed[idx, 0] += w * a * (1 - .5 * pan); bed[idx, 1] += w * a * (1 + .5 * pan)
        t += L * float(rng.uniform(.55, .8))
    return bed


def amb_woods() -> np.ndarray:
    """Air in firs and dead branches, with a creak now and then."""
    dur, fade = 32.0, nsec(3.0)
    n = nsec(dur); rng = rng_for("amb_woods", 1); m = n + fade; g = gust(m, rng, .14)
    bed = seamless(np.column_stack([bandpass(pink(m, rng), 500, 4200) for _ in range(2)]) * (.25 + .75 * g)[:, None], fade)
    for _ in range(9):
        f = float(rng.uniform(140, 330)); k = nsec(float(rng.uniform(.5, 1.3))); x = np.linspace(0, 1, k)
        saw = np.sign(np.sin(2 * np.pi * np.cumsum(f * .12 * (1 + .5 * np.sin(x * 5))) / SR)); y = bandpass(saw, f, f * 5) * np.sin(np.pi * x) ** 2
        mix_stereo(bed, y, float(rng.uniform(1, dur - 3)), .16, float(rng.uniform(-.8, .8)))
    return bed


# ---------------------------------------------------------------- the dead, the swamp and the serpent
def hiss(rng, dur, lo=2400, hi=9000, rate=0.0, rise=.12):
    """Breath forced through a narrow place, with a rattle in it if `rate` is set."""
    n = nsec(dur); t = np.linspace(0, 1, n); y = bandpass(rng.standard_normal(n), lo, hi) * np.clip(t / rise, 0, 1) * (1 - t) ** .8
    y += .35 * moving_noise(n, rng, 1500, 700, 500) * np.sin(np.pi * t)
    return y * (.45 + .55 * (np.sin(2 * np.pi * rate * np.arange(n) / SR + rng.uniform(0, 6)) > 0)) if rate else y


def growl(rng, dur, f0, f1, rough=31.0, vowel="uh"):
    """A throat far too big, tearing as it goes."""
    n = nsec(dur); t = np.arange(n) / SR; f = np.linspace(f0, f1, n) * (1 + .05 * lowpass(rng.standard_normal(n), 9) * 6)
    y = sum(formant_bank(glottal(f * k) + .4 * lowpass(rng.standard_normal(n), 1800), VOWELS[v]) * g for k, v, g in ((1, vowel, 1.0), (1.51, "ah", .5), (.5, "o", .8)))
    return y * (.55 + .45 * lowpass(np.sign(np.sin(2 * np.pi * rough * t + 3 * np.sin(2 * np.pi * 2.3 * t))), 260)) * np.sin(np.pi * np.linspace(0, 1, n) ** .6) ** .7


def norm(y):
    return y / (np.max(np.abs(y)) + 1e-9)


def fx_dead_moan(rng):
    y = morph_voice(nsec(rng.uniform(1.1, 2.1)), rng, float(rng.uniform(70, 118)), str(rng.choice(["uh", "o"])), str(rng.choice(["ah", "uh"])), breath=1.15, glide=-.35)
    n = len(y); y = norm(y) * (.6 + .4 * lowpass(np.sign(np.sin(2 * np.pi * float(rng.uniform(17, 26)) * np.arange(n) / SR)), 240)) * np.sin(np.linspace(0, np.pi, n)) ** .6
    return mix_at(y, norm(squelch(rng, .3)), float(rng.uniform(.1, .6)), .16)


def fx_snake_hiss(rng):
    return hiss(rng, rng.uniform(.6, 1.1), 3200, 11000, 0 if rng.random() < .5 else 34)


def fx_snake_strike(rng):
    y = norm(hiss(rng, .34, 2200, 9500, 0, .03)); return mix_at(y, norm(squelch(rng, .12, 400, 3400)), .14, .8)


def fx_naga_voice(rng):
    d = rng.uniform(.8, 1.3); y = norm(growl(rng, d, 150, 96, 27)); return y + .7 * norm(hiss(rng, d, 2600, 9000, 22))[:len(y)]


def fx_serpent_hiss(rng):
    d = rng.uniform(1.2, 1.6); y = norm(hiss(rng, d, 900, 6500, 17, .3)); return y + .8 * norm(growl(rng, d, 58, 44, 13, "o"))[:len(y)]


def fx_serpent_roar(rng):
    d = 3.6; y = norm(growl(rng, d, 96, 41, 21, "ah")) + .8 * norm(growl(rng, d, 47, 30, 11, "o")) + .5 * norm(hiss(rng, d, 1200, 7000, 0, .1))
    for i in range(9):  # those inside it, screaming along
        v = morph_voice(nsec(rng.uniform(1.2, 2.4)), rng, float(rng.uniform(180, 420)), "ah", "e", breath=.8, glide=-.4); y = mix_at(y, norm(v) * np.sin(np.linspace(0, np.pi, len(v))), float(rng.uniform(.2, 1.1)), .13)
    return y


def fx_serpent_hurt(rng):
    d = 1.5; return norm(growl(rng, d, 190, 60, 33, "e")) + .6 * norm(hiss(rng, d, 1500, 8000, 0, .05))


def fx_serpent_choke(rng):
    y = np.zeros(nsec(2.8))
    for i in range(6):
        y = mix_at(y, norm(growl(rng, .5, 92 - i * 5, 60, 19, "o")), i * .38, .9); y = mix_at(y, norm(squelch(rng, .4, 120, 1500)), i * .38 + .12, .8)
    return y


def fx_serpent_tail(rng):
    n = nsec(.75); y = moving_noise(n, rng, 90, 700, 260, .8) * np.sin(np.linspace(0, np.pi, n)) ** 1.5; return norm(y) + .3 * norm(hiss(rng, .75, 700, 3000, 0, .4))[:n]


def fx_serpent_slam(rng):
    n = nsec(1.5); t = np.arange(n) / SR; y = np.sin(2 * np.pi * np.cumsum(38 + 70 * np.exp(-t * 16)) / SR) * np.exp(-t * 5) + .5 * lowpass(rng.standard_normal(n), 700) * np.exp(-t * 9)
    for i in range(9):
        y = mix_at(y, norm(squelch(rng, .25, 200, 3400)), float(rng.uniform(.02, .7)), float(rng.uniform(.1, .3)))
    return y + .35 * bandpass(rng.standard_normal(n), 900, 6000) * np.exp(-((t - .12) * 5) ** 2)


def fx_water_crash(rng):
    """Something of many tons slaps the water flat; it goes up, and comes down again in drops."""
    n = nsec(2.1); t = np.arange(n) / SR; slap = bandpass(rng.standard_normal(n), 180, 2600) * np.exp(-t * 13) + .8 * lowpass(rng.standard_normal(n), 260) * np.exp(-t * 7)
    up = bandpass(rng.standard_normal(n), 700, 7500) * np.exp(-((t - .20) * 5.2) ** 2) * .75; fall = bandpass(rng.standard_normal(n), 1400, 9000) * np.exp(-((t - .85) * 2.6) ** 2) * .30
    y = norm(slap) + up + fall * (.6 + .4 * np.sin(2 * np.pi * 7 * t + rng.uniform(0, 6)))
    for i in range(46):  # single drops, each with its small hollow note
        f = float(rng.uniform(420, 1900)); m = nsec(float(rng.uniform(.018, .05))); y = mix_at(y, np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * rng.uniform(1.2, 1.9), m)) / SR) * np.hanning(m), float(rng.uniform(.35, 1.9)), float(rng.uniform(.04, .16)))
    return y


def fx_squelch_big(rng):
    y = norm(squelch(rng, .5, 90, 1300)); return mix_at(y, norm(squelch(rng, .3, 300, 2600)), .1, .7)


def fx_venom_spit(rng):
    y = norm(hiss(rng, .5, 700, 5000, 0, .05)); return mix_at(y, norm(squelch(rng, .3, 300, 3000)), .02, .9)


def fx_venom_split(rng):
    n = nsec(.7); t = np.arange(n) / SR; y = modal(n, ((1900, .5, .15), (2860, .4, .12), (4120, .3, .09))); return mix_at(norm(y) * .6 + .5 * bandpass(rng.standard_normal(n), 1500, 8000) * np.exp(-t * 14), norm(squelch(rng, .4, 400, 4000)), .03, .8)


def fx_venom_hit(rng):
    n = nsec(1.0); t = np.arange(n) / SR; y = highpass(rng.standard_normal(n), 3500) * np.exp(-t * 3) * .4; return mix_at(y, norm(squelch(rng, .3, 200, 2600)), 0, .9)  # it goes on eating the ground


def fx_gut_open(rng):
    n = nsec(1.3); t = np.linspace(0, 1, n); y = np.zeros(n)
    for i in range(46):  # it tears a fibre at a time
        y = mix_at(y, bandpass(rng.standard_normal(nsec(.02)), 500, 5000) * np.hanning(nsec(.02)), float(rng.uniform(0, .8)), float(rng.uniform(.2, .8)))
    return mix_at(norm(y), norm(squelch(rng, .9, 90, 1500)), .15, 1.0)


def fx_gut_pour(rng):
    y = np.zeros(nsec(4.2))
    for i in range(34):
        y = mix_at(y, norm(squelch(rng, float(rng.uniform(.2, .5)), 80, 1900)), float(rng.uniform(0, 3.5) ** 1.0), float(rng.uniform(.2, .6)))
    for i in range(16):
        n = nsec(.2); t = np.arange(n) / SR; y = mix_at(y, np.sin(2 * np.pi * float(rng.uniform(60, 110)) * t) * np.exp(-t * 24), float(rng.uniform(.2, 3.7)), .5)
    return y


def fx_swamp_boil(rng):
    d = 7.0; n = nsec(d); t = np.linspace(0, 1, n); y = lowpass(rng.standard_normal(n), 90) * 5 * t
    for i in range(150):
        f = float(rng.uniform(55, 330)); m = nsec(float(rng.uniform(.04, .14))); y = mix_at(y, np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.8, m)) / SR) * np.hanning(m), float(d * rng.uniform(0, .95) ** .7), float(rng.uniform(.2, .8)))
    return y * np.clip((1 - t) * 6, 0, 1)


def fx_purify(rng):
    n = nsec(3.6); t = np.arange(n) / SR; k = np.linspace(0, 1, n); y = np.zeros(n)
    for f, g in ((220, .5), (277.2, .4), (329.6, .4), (440, .3), (659.3, .2)):
        y += g * np.sin(2 * np.pi * f * t * (1 + .0006 * np.sin(2 * np.pi * 5 * t))) * np.clip(k * 1.6 - (f / 1500), 0, 1) * np.clip((1 - k) * 5, 0, 1)
    dying = norm(growl(rng, 2.6, 120, 210, 29, "e")); return mix_at(y, dying * np.linspace(1, 0, len(dying)), 0, .5)


def fx_taint_flare(rng):
    y = norm(growl(rng, 1.1, 210, 70, 37, "a")); return mix_at(y, norm(moving_noise(nsec(.7), rng, 200, 1900, 700)), 0, .8)


def fx_black_fire(rng):
    """Fire played the wrong way round: it draws breath instead of giving it."""
    fade = nsec(1.0); n = nsec(7.0); m = n + fade; y = lowpass(pink(m, rng), 260) * .8 + .22 * moving_noise(m, rng, 420, 300, 200)
    for i in range(46):
        c = bandpass(rng.standard_normal(nsec(.09)), 500, 4200) * np.linspace(0, 1, nsec(.09)) ** 3; y = mix_at(y, c, float(rng.uniform(0, 7.7)), float(rng.uniform(.1, .5)))
    return seamless((y * (.7 + .3 * gust(m, rng, .5)))[:, None], fade)[:, 0]


def fx_flies(rng):
    fade = nsec(1.0); n = nsec(8.0); m = n + fade; t = np.arange(m) / SR; y = np.zeros(m)
    for i in range(11):
        w = lowpass(rng.standard_normal(m), 1.6) * 40; f = float(rng.uniform(165, 290)) * (1 + .10 * np.tanh(w)); y += signal.sawtooth(2 * np.pi * np.cumsum(f) / SR + i) * np.clip(.35 + np.tanh(lowpass(rng.standard_normal(m), 1.2) * 60), .02, 1.4) / 11
    return seamless(bandpass(y, 180, 4200)[:, None], fade)[:, 0]


def amb_rot() -> np.ndarray:
    """A land full of the dead: a low sick breath, far moans, now and then something dragged."""
    dur, fade = 46.0, nsec(3.0); n = nsec(dur); rng = rng_for("amb_rot", 1); m = n + fade; g = gust(m, rng, .08); t = np.arange(m) / SR
    low = np.column_stack([lowpass(pink(m, rng), 130) * (.5 + .5 * g) + .10 * np.sin(2 * np.pi * (46.2 + .4 * s) * t) + .07 * np.sin(2 * np.pi * (48.9 - .3 * s) * t) for s in (-1, 1)])
    for i in range(13):
        v = norm(fx_dead_moan(rng)); v = lowpass(v, float(rng.uniform(420, 1100))); mix_stereo(low, v, float(rng.uniform(0, dur - 3)), float(rng.uniform(.10, .30)), float(rng.uniform(-1, 1)))
    for i in range(6):
        k = nsec(rng.uniform(.8, 1.8)); mix_stereo(low, bandpass(rng.standard_normal(k), 150, 900) * np.sin(np.linspace(0, np.pi, k)) ** 2 * (.5 + .5 * np.sin(np.arange(k) / SR * 11)), float(rng.uniform(0, dur - 3)), .16, float(rng.uniform(-1, 1)))
    return seamless(low, fade)


def amb_red() -> np.ndarray:
    """Under the red sky: a note too low to be wind, voices that never take a breath, and one slow heart."""
    dur, fade = 48.0, nsec(4.0); n = nsec(dur); rng = rng_for("amb_red", 1); m = n + fade; t = np.arange(m) / SR; g = gust(m, rng, .06)
    low = np.column_stack([lowpass(pink(m, rng), 90) * (.35 + .45 * g) + .16 * np.sin(2 * np.pi * (36.7 + .25 * s) * t) + .10 * np.sin(2 * np.pi * (38.9 - .2 * s) * t) for s in (-1, 1)])
    for f, a in ((110.0, .030), (116.5, .026), (164.8, .016), (174.6, .014), (233.1, .008)):  # a chord that never settles
        for s in (0, 1):
            v = signal.sawtooth(2 * np.pi * f * t + 2.2 * np.sin(2 * np.pi * rng.uniform(.07, .19) * t + rng.uniform(0, 6)) + s); low[:, s] += bandpass(v, 300, 900) * a * (.4 + .6 * np.sin(2 * np.pi * rng.uniform(.03, .07) * t + rng.uniform(0, 6)) ** 2) * 2.2
    k = nsec(.34); q = np.arange(k) / SR; beat = np.sin(2 * np.pi * (52 * q - 34 * q ** 2)) * np.exp(-q * 13)
    for x in np.arange(1.0, dur - 1.0, 3.0):
        mix_stereo(low, beat, float(x), .30, 0.0); mix_stereo(low, beat, float(x) + .36, .19, 0.0)
    return seamless(low, fade)


def amb_swamp() -> np.ndarray:
    dur, fade = 32.0, nsec(3.0); n = nsec(dur); rng = rng_for("amb_swamp", 1); m = n + fade; bed = np.column_stack([bandpass(pink(m, rng), 60, 300) * .5 for _ in range(2)])
    for i in range(230):
        f = float(rng.uniform(90, 620)); k = nsec(float(rng.uniform(.03, .12))); mix_stereo(bed, np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.8, k)) / SR) * np.hanning(k), float(rng.uniform(0, dur)), float(rng.uniform(.05, .4)), float(rng.uniform(-1, 1)))
    for i in range(16):
        mix_stereo(bed, norm(hiss(rng, rng.uniform(.7, 1.6), 3000, 8000, float(rng.choice([0, 26])))), float(rng.uniform(0, dur - 2)), float(rng.uniform(.03, .10)), float(rng.uniform(-1, 1)))
    for i in range(26):  # something croaks that should not
        f = float(rng.uniform(70, 120)); k = nsec(.35); c = signal.sawtooth(2 * np.pi * f * np.arange(k) / SR) * (np.sin(2 * np.pi * 23 * np.arange(k) / SR) > 0); mix_stereo(bed, lowpass(c, 900) * np.hanning(k), float(rng.uniform(0, dur - 1)), .08, float(rng.uniform(-1, 1)))
    return seamless(bed, fade)


def mus_serpent() -> np.ndarray:
    """Seven beats that never sit still, drums under water, a hiss that keeps the time."""
    beat = 60 / 132; bars = 24; dur = bars * 7 * beat; fade = nsec(1.5); n = nsec(dur); m = n + fade; rng = rng_for("mus_serpent", 1); t = np.arange(m) / SR; mix = np.zeros((m, 2))
    swell = .55 + .45 * np.sin(np.pi * ((t / dur) % 1)) ** .8
    for f, g in ((36.7, .5), (38.9, .35), (55.0, .22), (73.4, .16), (77.8, .15), (116.5, .07)):
        for c, d in ((0, .9985), (1, 1.0015)):
            mix[:, c] += g * signal.sawtooth(2 * np.pi * f * d * t) * .22 * (.7 + .3 * np.sin(2 * np.pi * (.11 + f * .001) * t))
    mix[:, 0] = lowpass(mix[:, 0], 420); mix[:, 1] = lowpass(mix[:, 1], 420); mix *= swell[:, None]
    def drum(f, long, grit):
        k = nsec(long); q = np.arange(k) / SR; return np.sin(2 * np.pi * np.cumsum(f + f * 1.6 * np.exp(-q * 38)) / SR) * np.exp(-q * 7) + grit * lowpass(rng.standard_normal(k), 900) * np.exp(-q * 26)
    for b in range(bars + 1):
        full = b % 8 >= 2
        for s, g, f in ((0, 1.0, 46), (1.5, .5, 62), (3, .8, 46), (4, .55, 70), (5, .75, 52), (6, .6, 62), (6.5, .5, 70)):
            at = (b * 7 + s) * beat
            if at < m / SR - .8 and (full or s in (0, 3, 5)):
                mix_stereo(mix, norm(drum(f, .7, .5)), at, g * .52, float(rng.uniform(-.3, .3)))
        for s in np.arange(0, 7, .5):
            at = (b * 7 + s) * beat
            if at < m / SR - .3 and b % 8 >= 4:
                mix_stereo(mix, norm(hiss(rng, .14, 3800, 10000, 0, .02)), at, .10 if s % 1 else .17, .5 if s % 1 else -.5)
        if b % 4 == 3 and (b * 7) * beat < m / SR - 3:
            mix_stereo(mix, norm(growl(rng, 2.4, 62, 40, 15, "o")), (b * 7 + 2) * beat, .30, 0.0)
    for i in range(18):  # the town, inside
        f = float(rng.choice([146.8, 155.6, 220.0, 233.1])); v = morph_voice(nsec(5.5), rng, f, "ah", "o", breath=.5, glide=-.08); at = float(rng.uniform(0, dur - 6)); mix_stereo(mix, norm(v) * np.sin(np.linspace(0, np.pi, len(v))) ** 1.3, at, .11, float(rng.uniform(-1, 1)))
    return seamless(mix, fade)


EFFECTS = (
    ("dead_moan", 5, fx_dead_moan, 0.12, 0.3, False),
    ("snake_hiss", 4, fx_snake_hiss, 0.05, 0.1, False),
    ("snake_strike", 3, fx_snake_strike, 0.05, 0.1, False),
    ("naga_voice", 3, fx_naga_voice, 0.12, 0.3, False),
    ("serpent_hiss", 3, fx_serpent_hiss, 0.2, 0.6, False),
    ("serpent_roar", 1, fx_serpent_roar, 0.3, 1.4, False),
    ("serpent_hurt", 2, fx_serpent_hurt, 0.25, 1.0, False),
    ("serpent_choke", 1, fx_serpent_choke, 0.2, 0.8, False),
    ("serpent_tail", 2, fx_serpent_tail, 0.1, 0.2, False),
    ("serpent_slam", 2, fx_serpent_slam, 0.2, 0.8, False),
    ("water_crash", 4, fx_water_crash, 0.14, 0.5, False),
    ("squelch_big", 4, fx_squelch_big, 0.06, 0.15, False),
    ("venom_spit", 2, fx_venom_spit, 0.12, 0.4, False),
    ("venom_split", 2, fx_venom_split, 0.2, 0.5, False),
    ("venom_hit", 2, fx_venom_hit, 0.08, 0.2, False),
    ("gut_open", 1, fx_gut_open, 0.12, 0.4, False),
    ("gut_pour", 1, fx_gut_pour, 0.12, 0.6, False),
    ("swamp_boil", 1, fx_swamp_boil, 0.12, 0.8, False),
    ("purify", 1, fx_purify, 0.45, 1.4, False),
    ("taint_flare", 1, fx_taint_flare, 0.25, 0.8, False),
    ("black_fire", 1, fx_black_fire, 0.0, 0.0, True),
    ("flies", 1, fx_flies, 0.0, 0.0, True),
    ("swing_light", 4, fx_swing_light, 0.06, 0.08, False),
    ("swing_heavy", 4, fx_swing_heavy, 0.08, 0.12, False),
    ("swing_thrust", 4, fx_swing_thrust, 0.05, 0.06, False),
    ("blade_enter", 3, fx_blade_enter, 0.18, 0.35, False),
    ("blade_exit", 3, fx_blade_exit, 0.14, 0.28, False),
    ("blade_loop", 1, fx_blade_loop, 0.0, 0.0, True),
    ("blade_cut", 4, fx_blade_cut, 0.10, 0.16, False),
    ("hit_flesh", 4, fx_hit_flesh, 0.04, 0.06, False),
    ("hit_armor", 4, fx_hit_armor, 0.10, 0.22, False),
    ("hit_stone", 4, fx_hit_stone, 0.10, 0.16, False),
    ("parry", 3, fx_parry, 0.16, 0.28, False),
    ("absolution", 1, fx_absolution, 0.55, 1.6, False),
    ("step_stone", 4, fx_step_stone, 0.08, 0.08, False),
    ("step_ash", 4, fx_step_ash, 0.03, 0.04, False),
    ("step_grass", 4, fx_step_grass, 0.0, 0.0, False),
    ("step_wood", 4, fx_step_wood, 0.04, 0.05, False),
    ("step_water", 4, fx_step_water, 0.06, 0.10, False),
    ("jump", 3, fx_jump, 0.04, 0.05, False),
    ("land", 3, fx_land, 0.10, 0.12, False),
    ("dodge", 3, fx_dodge, 0.05, 0.06, False),
    ("flask", 3, fx_flask, 0.08, 0.12, False),
    ("hurt", 4, fx_hurt, 0.10, 0.12, False),
    ("death", 1, fx_death, 0.16, 0.35, False),
    ("heartbeat", 1, fx_heartbeat, 0.0, 0.0, True),
    ("enemy_windup", 3, fx_enemy_windup, 0.12, 0.16, False),
    ("enemy_hurt", 4, fx_enemy_hurt, 0.12, 0.14, False),
    ("enemy_death", 3, fx_enemy_death, 0.16, 0.30, False),
    ("acolyte_voice", 3, fx_acolyte_voice, 0.22, 0.40, False),
    ("penitent_voice", 3, fx_penitent_voice, 0.35, 0.70, False),
    ("penitent_slam", 3, fx_penitent_slam, 0.20, 0.40, False),
    ("cantor_song", 3, fx_cantor_song, 0.45, 1.1, False),
    ("cantor_scream", 3, fx_cantor_scream, 0.40, 0.8, False),
    ("bolt_fire", 3, fx_bolt_fire, 0.12, 0.16, False),
    ("bolt_hit", 4, fx_bolt_hit, 0.14, 0.20, False),
    ("slice_wet", 4, fx_slice_wet, 0.08, 0.10, False),
    ("debris_stone", 4, fx_debris_stone, 0.18, 0.28, False),
    ("chain_snap", 3, fx_chain_snap, 0.28, 0.55, False),
    ("bell_toll", 1, fx_bell_toll, 0.62, 2.2, False),
    ("bell_fall", 1, fx_bell_fall, 0.50, 1.6, False),
    ("gate_open", 1, fx_gate_open, 0.48, 1.4, False),
    ("candle_out", 4, fx_candle_out, 0.05, 0.06, False),
    ("note_open", 3, fx_note_open, 0.04, 0.05, False),
    ("ui_move", 4, fx_ui_move, 0.0, 0.0, False),
    ("ui_accept", 3, fx_ui_accept, 0.08, 0.10, False),
    ("checkpoint", 1, fx_checkpoint, 0.50, 1.3, False),
    ("boss_roar", 1, fx_boss_roar, 0.55, 1.5, False),
    ("boss_tendril", 3, fx_boss_tendril, 0.20, 0.30, False),
    ("boss_head_die", 3, fx_boss_head_die, 0.35, 0.7, False),
    ("crow", 4, fx_crow, 0.10, 0.18, False),
    ("light_hum", 1, fx_light_hum, 0.0, 0.0, True),
    ("wagon_creak", 4, fx_wagon_creak, 0.0, 0.0, False),
    ("wagon_jolt", 4, fx_wagon_jolt, 0.0, 0.0, False),
    ("armour_shift", 3, fx_armour_shift, 0.0, 0.0, False),
    ("horse_snort", 2, fx_horse_snort, 0.0, 0.0, False),
    ("thunder", 2, fx_thunder, 0.0, 0.0, False),
)


def settle(y: np.ndarray, loop: bool) -> np.ndarray:
    """Remove DC without putting a step on the join. One-shots also end on exact zeros."""
    y = np.nan_to_num(np.asarray(y, dtype=np.float64).reshape(-1))
    y = y - np.mean(y)
    if loop:
        return y
    y = fade_ends(y, 0.004, 0.016)
    bump = np.sin(np.linspace(0.0, np.pi, len(y)))
    y -= bump * (float(np.mean(y)) / (float(np.mean(bump)) + 1e-18))
    y[0] = 0.0
    y[-1] = 0.0
    return y


def render_effect(name, variant, fn, amount, tail, loop) -> np.ndarray:
    dry = fn(rng_for(name, variant))
    dry = np.asarray(dry, dtype=np.float64).reshape(-1)
    if loop and name == "light_hum":
        y = wet_loop(dry, 0.28, early=True)
    elif amount > 0 and not loop:
        y = wet_tail(dry, amount, tail)
    else:
        y = dry
    y = settle(y, loop)
    peak = float(np.max(np.abs(y)))
    if peak < 1e-8:
        raise RuntimeError(f"silent effect {name}")
    y *= PEAK_LIN / peak
    return y


def write_wav(path: Path, y: np.ndarray) -> None:
    sf.write(path, np.asarray(y, dtype=np.float64), SR, subtype="PCM_16", format="WAV")


# --- music ---------------------------------------------------------------------

def bowed_metal(n: int, f0: float, bend: float, modes: int, amp: float) -> np.ndarray:
    partials = []
    for k in range(1, modes + 1):
        freq = f0 * k * np.sqrt(1.0 + bend * k * k)
        partials.append((freq, amp / (k ** 0.75)))
    return periodic(n, partials)


def mus_field() -> np.ndarray:
    dur = 72.0
    fade = nsec(3.0)
    n = nsec(dur)
    rng = rng_for("amb_field", 1)
    wind_n = n + fade
    left = lowpass(pink(wind_n, rng), 460)
    right = lowpass(pink(wind_n, rng), 510)
    env = gust(wind_n, rng, 0.07)
    wind = np.column_stack([left, right]) * env[:, None] * 0.55
    bed = seamless(wind, fade)
    for i, tm in enumerate((5.0, 13.4, 22.0, 31.5, 40.2, 49.6, 58.4, 66.8)):
        crow = lowpass(polish(fx_crow(rng_for("field_crow", i))), 2200) * 0.55
        mix_stereo(bed, crow, tm, 0.42, float(rng.uniform(-0.85, 0.85)))
    for k in range(12):
        hit = lowpass(polish(drum(rng, 40.0 + (k % 3), 1.6, drop=0.4, decay=0.55)), 170)
        mix_stereo(bed, hit, 3.0 + 6.0 * k, 0.34, 0.0)
    return bed


def mus_nave() -> np.ndarray:
    dur = 78.0
    fade = nsec(3.5)
    n = nsec(dur)
    rng = rng_for("amb_nave", 1)
    air_n = n + fade
    left = bandpass(pink(air_n, rng), 80, 700)
    right = bandpass(pink(air_n, rng), 90, 760)
    env = gust(air_n, rng, 0.05) * 0.35
    air = seamless(np.column_stack([left, right]) * env[:, None], fade)
    for i in range(80):
        d = drip_sound(rng_for("drip", i))
        mix_stereo(air, polish(d), float(rng.uniform(0.4, dur - 0.4)), float(rng.uniform(0.15, 0.45)),
                   float(rng.uniform(-0.7, 0.7)))
    for i in range(18):
        grain = vowel_grain(rng_for("nave_choir", i), float(rng.choice(np.array([146.8, 174.6, 220.0, 261.6]))))
        mix_stereo(air, polish(grain), float(rng.uniform(1.0, dur - 2.0)), 0.18,
                   float(rng.uniform(-0.9, 0.9)))
    return wet_loop(air, 0.85, early=False)


def drip_sound(rng) -> np.ndarray:
    ping = modal(nsec(0.14), (
        (float(rng.uniform(1600, 3800)), 1.0, 0.035),
        (float(rng.uniform(320, 620)), 0.7, 0.06),
    ))
    return ping


def vowel_grain(rng, f0: float) -> np.ndarray:
    n = nsec(float(rng.uniform(0.7, 1.4)))
    f_inst = np.full(n, f0) * np.exp2((6.0 / 1200.0) * np.sin(2 * np.pi * 4.8 * np.arange(n) / SR))
    y = osc(vowel_cycle(f0, "ah"), f_inst)
    y *= np.hanning(n)
    return y


def mus_combat() -> np.ndarray:
    n = nsec(80.0)
    drone = bowed_metal(n, 73.42, 0.015, 14, 0.55)
    fifth = bowed_metal(n, 110.0, 0.02, 10, 0.28)
    swell = 0.35 + 0.65 * np.sin(np.pi * np.arange(n) / n) ** 2
    # swell is ~0 at both ends; quantize it onto a periodic shape so the join matches.
    swell = 0.45 + 0.55 * np.sin(2.0 * np.pi * np.arange(n) / n * 2.0) ** 2
    metal = drone * trem(n, 0.15, 0.08) + fifth * swell * trem(n, 0.1, 0.06)
    hair = seamless(highpass(rng_for("bow", 1).standard_normal(n + nsec(0.4)), 800), nsec(0.4))
    metal = metal + 0.04 * fit_len(hair, n)
    stereo = np.column_stack([metal, np.roll(metal, 280) * 0.72])
    long_b, short_b = 27563, 27562
    rng = rng_for("combat_drums", 1)
    for i in range(128):
        at = ((i + 1) // 2) * long_b + (i // 2) * short_b
        at += int(rng.integers(-80, 81))
        if i % 4 == 0:
            hit = drum(rng, 50.0, 0.34, drop=1.15, decay=0.26)
            gain = 1.15
        elif i % 4 == 2:
            hit = drum(rng, 46.0, 0.28, drop=0.9, decay=0.20)
            gain = 0.78
        elif i % 2 == 1 and i % 8 == 7:
            hit = modal(nsec(0.07), steel_partials(rng.uniform(600, 1100), 6, 0.04, 0.05, 0.4))
            gain = 0.28
        else:
            hit = modal(nsec(0.05), bone_partials(rng.uniform(280, 480), 0.02))
            gain = 0.22
        hit = polish(hit)
        mix_circular(stereo[:, 0], hit, at, gain * 0.92)
        mix_circular(stereo[:, 1], hit, at, gain * 0.78)
    return stereo


def mus_choir() -> np.ndarray:
    loop_n = nsec(75.0)
    fade = nsec(2.5)
    total = loop_n + fade
    t = np.arange(total, dtype=np.float64) / SR
    phase = (np.arange(total) % loop_n) / loop_n
    env = 0.26 + 0.74 * np.sin(np.pi * phase) ** 1.2
    mix = np.zeros((total, 2), dtype=np.float64)
    organ_notes = (73.42, 87.31, 103.83, 130.81, 155.56, 196.00, 233.08)
    for note in organ_notes:
        for harm, amp in ((1, 1.0), (2, 0.55), (3, 0.32), (4, 0.18), (6, 0.10), (8, 0.06)):
            det = 1.0 + ((harm * 3) % 7 - 3) * 0.0008
            mix[:, 0] += amp * 0.03 * np.sin(2 * np.pi * note * harm * det * t)
            mix[:, 1] += amp * 0.03 * np.sin(2 * np.pi * note * harm * det * t + 0.4)
    mix *= (0.92 + 0.08 * np.sin(2 * np.pi * 5.0 * t))[:, None]
    centers = (73.42, 77.78, 110.0, 116.54, 174.61, 185.0, 233.08, 246.94)
    vowels = ("ah", "uh", "o", "a", "e")
    t0 = time.time()
    for i in range(40):
        rng = rng_for("choir_voice", i)
        f0 = centers[i % 8] * float(np.exp2(rng.uniform(-12, 12) / 1200.0))
        vib_hz = float(rng.uniform(4.6, 6.3))
        cents = float(rng.uniform(7, 16))
        vib = np.sin(2 * np.pi * vib_hz * t + float(rng.uniform(0, 6)))
        f_inst = f0 * np.exp2((cents / 1200.0) * vib)
        v1 = vowels[i % 5]
        v2 = vowels[(i + 2) % 5]
        w = 0.5 + 0.5 * np.sin(2 * np.pi * float(rng.uniform(0.05, 0.12)) * t + i)
        voice_s = osc(vowel_cycle(f0, v1), f_inst) * (1.0 - w)
        voice_s += osc(vowel_cycle(f0, v2), f_inst) * w
        pan = (i / 39.0) * 2.0 - 1.0
        ang = (pan + 1.0) * 0.25 * np.pi
        level = 0.22 / np.sqrt(40.0)
        delayed = np.zeros(total, dtype=np.float64)
        delay = int(rng.integers(0, 500))
        delayed[delay:] = voice_s[:-delay] if delay else voice_s
        mix[:, 0] += voice_s * np.cos(ang) * level
        mix[:, 1] += delayed * np.sin(ang) * level
        if i % 10 == 9:
            log(f"  choir voices {i + 1}/40  {time.time() - t0:.1f}s")
    # Granular whisper cloud under the forty voices.
    for i in range(24):
        rng = rng_for("choir_grain", i)
        grain = vowel_grain(rng, float(rng.choice(np.asarray(centers, dtype=np.float64))) * float(rng.uniform(0.5, 1.0)))
        at = float(rng.uniform(0.5, 74.0))
        mix_stereo(mix, grain * env[min(len(env) - 1, int(at * SR))] * 0.15, at, 0.25,
                   float(rng.uniform(-1, 1)))
    breath = np.column_stack([
        moving_noise(total, rng_for("choir_air", 1), 500, 1400, 450),
        moving_noise(total, rng_for("choir_air", 2), 600, 1600, 480),
    ]) * 0.04
    mix = (mix + breath) * env[:, None]
    looped = seamless(mix, fade)
    return wet_loop(looped, 0.75, early=False)


def mus_altar() -> np.ndarray:
    n = nsec(66.0)
    # Warm C major with the major seventh about 40 cents sharp.
    wrong_b = 246.94 * 2 ** (40.0 / 1200.0)
    notes = ((130.81, 0.55), (164.81, 0.42), (196.00, 0.40), (wrong_b, 0.28), (293.66, 0.12))
    partials = []
    for freq, amp in notes:
        for harm, hamp in ((1, 1.0), (2, 0.35), (3, 0.16), (4, 0.08)):
            partials.append((freq * harm, amp * hamp))
    chord = periodic(n, partials) * trem(n, 0.08, 0.05)
    sung = periodic(n, [(130.81 * h, vowel_amp(130.81 * h, "ah")) for h in range(1, 28)])
    sung *= trem(n, 0.12, 0.04) * 0.18
    air = seamless(lowpass(rng_for("altar_air", 1).standard_normal(n + nsec(1.0)), 500), nsec(1.0))
    mono = chord + sung + 0.015 * fit_len(air, n)
    stereo = np.column_stack([mono, np.roll(mono, 360) * 0.86 + chord * 0.14])
    return wet_loop(stereo, 1.05, early=False)


def vowel_amp(freq: float, vowel: str) -> float:
    amp = 0.0
    for centre, bw, gain in VOWELS[vowel]:
        amp += gain * np.exp(-0.5 * ((freq - centre) / (bw * 0.55)) ** 2)
    return amp / (1.0 + (freq / 5000.0) ** 2)


def mus_morning() -> np.ndarray:
    """Dry, plain, one voice. No cathedral."""
    n = nsec(64.0)
    rng = rng_for("morning", 1)
    air = seamless(lowpass(pink(n + nsec(1.2), rng), 400) * 0.08, nsec(1.2))
    bed = np.column_stack([fit_len(air, n), fit_len(np.roll(air, 200), n)]) * 0.35
    # D minor pentatonic, slow, with rests. Nothing crosses the join.
    tune = (
        (2.0, 293.66, 2.2),
        (6.5, 261.63, 2.0),
        (11.0, 220.00, 2.6),
        (16.5, 196.00, 2.2),
        (21.5, 220.00, 1.8),
        (26.0, 293.66, 3.0),
        (32.0, 349.23, 1.6),
        (35.5, 329.63, 2.4),
        (40.5, 293.66, 2.8),
        (46.0, 220.00, 3.2),
        (52.5, 261.63, 2.2),
        (57.5, 293.66, 3.0),
    )
    for tm, freq, dur in tune:
        note = flute(rng, freq, dur)
        mix_stereo(bed, polish(note), tm, 0.9, float(rng.uniform(-0.15, 0.15)))
    return bed


def flute(rng, freq: float, dur: float) -> np.ndarray:
    n = nsec(dur)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for harm, amp in ((1, 1.0), (2, 0.07), (3, 0.32), (4, 0.04), (5, 0.12)):
        y += amp * np.sin(2 * np.pi * freq * harm * t)
    y += 0.07 * bandpass(rng.standard_normal(n), 1400, 3800)
    y *= 0.94 + 0.06 * np.sin(2 * np.pi * 4.4 * t)
    return y


def mus_title() -> np.ndarray:
    n = nsec(70.0)
    drone = periodic(n, (
        (73.42, 0.45), (73.42 * 2, 0.22), (73.42 * 3, 0.08),
        (146.83, 0.28), (220.0 * 2 ** (-15 / 1200), 0.10),
    ))
    drone *= trem(n, 0.1, 0.06)
    pad = np.zeros(n)
    for f0, amp in ((146.83, 0.5), (174.61, 0.32), (220.0, 0.22)):
        pad += amp * periodic(n, [(f0 * h, vowel_amp(f0 * h, "ah") * 0.2) for h in range(1, 20)])
    pad *= trem(n, 0.15, 0.05)
    mono = drone + pad * 0.35
    stereo = np.column_stack([mono, np.roll(mono, 420) * 0.8 + drone * 0.15])
    hymn = (293.66, 349.23, 329.63, 293.66, 261.63, 293.66)
    gaps = (0.0, 2.6, 5.2, 7.8, 11.0, 13.6)
    for phrase in (2.0, 26.0, 50.0):
        for dt, freq in zip(gaps, hymn):
            note = modal(nsec(2.4), bell_partials(freq, 1.6, 0.55))
            note = fade_ends(note, 0.03, 0.4)
            mix_stereo(stereo, note, phrase + dt, 0.55, 0.0)
    return wet_loop(stereo, 0.8, early=False)


MUSIC = (
    ("amb_rot", amb_rot),
    ("amb_red", amb_red),
    ("amb_swamp", amb_swamp),
    ("mus_serpent", mus_serpent),
    ("amb_field", mus_field),
    ("amb_wagon", amb_wagon),
    ("amb_rain", amb_rain),
    ("amb_heath", amb_heath),
    ("amb_sea", amb_sea),
    ("amb_woods", amb_woods),
    ("amb_nave", mus_nave),
    ("mus_combat", mus_combat),
    ("mus_choir", mus_choir),
    ("mus_altar", mus_altar),
    ("mus_morning", mus_morning),
    ("mus_title", mus_title),
)


def write_ogg(path: Path, audio: np.ndarray) -> np.ndarray:
    pcm = master_music(audio)
    _encode(path, pcm)
    decoded, sr = sf.read(path, always_2d=True)
    if sr != SR:
        raise RuntimeError(f"{path.name} sample rate {sr}")
    measured = integrated_lufs(decoded)
    if measured < -21.4 or measured > -18.6:
        pcm = pcm * 10 ** ((MUSIC_LUFS - measured) / 20.0)
        ceiling = 10 ** (-1.6 / 20.0)
        peak = float(np.max(np.abs(pcm)))
        if peak > ceiling:
            pcm *= ceiling / peak
        pcm -= np.mean(pcm, axis=0, keepdims=True)
        _encode(path, pcm)
        decoded, _ = sf.read(path, always_2d=True)
    return decoded


def _encode(path: Path, pcm: np.ndarray) -> None:
    # One-shot sf.write of a multi-minute buffer crashes this libsndfile build.
    pcm = np.ascontiguousarray(pcm, dtype=np.float32)
    if path.exists():
        path.unlink()
    with sf.SoundFile(path, "w", SR, int(pcm.shape[1]), subtype="VORBIS", format="OGG") as handle:
        step = SR * 8
        for i in range(0, len(pcm), step):
            handle.write(pcm[i : i + step])


# --- measure -------------------------------------------------------------------

def centroid(x: np.ndarray) -> float:
    mono = x[:, 0] if x.ndim == 2 else x
    if len(mono) < 16:
        return 0.0
    window = mono * np.hanning(len(mono))
    spec = np.abs(np.fft.rfft(window))
    freqs = np.fft.rfftfreq(len(mono), 1.0 / SR)
    total = float(np.sum(spec)) + 1e-18
    return float(np.sum(freqs * spec) / total)


def continuity(x: np.ndarray) -> tuple[float, float]:
    mono = x[:, 0] if x.ndim == 2 else np.asarray(x)
    boundary = float(abs(mono[0] - mono[-1]))
    steps = np.abs(np.diff(mono))
    med = float(np.median(steps))
    p95 = float(np.percentile(steps, 95))
    if boundary < 1e-4 and med < 1e-4:
        return 0.0, boundary
    return boundary / (p95 + 1e-12), boundary


def measure_file(path: Path) -> dict:
    audio, sr = sf.read(path, always_2d=True)
    if sr != SR:
        raise RuntimeError(f"{path.name} sr {sr}")
    peak = float(np.max(np.abs(audio)))
    rms = float(np.sqrt(np.mean(audio ** 2)))
    dc = float(np.max(np.abs(np.mean(audio, axis=0))))
    ratio, jump = continuity(audio)
    return {
        "name": path.name,
        "sr": sr,
        "ch": int(audio.shape[1]),
        "dur": audio.shape[0] / sr,
        "peak_db": 20.0 * np.log10(max(peak, 1e-12)),
        "rms_db": 20.0 * np.log10(max(rms, 1e-12)),
        "dc": dc,
        "jump": jump,
        "jump_db": 20.0 * np.log10(jump + 1e-12),
        "centroid": centroid(audio),
        "ratio": ratio,
        "edge": max(abs(float(audio[0, 0])), abs(float(audio[-1, 0]))),
    }


def tempo_score(path: Path) -> float:
    audio, sr = sf.read(path, always_2d=True)
    mono = audio.mean(axis=1)
    hop = 256
    frames = mono[: len(mono) // hop * hop].reshape(-1, hop)
    energy = np.sqrt(np.mean(frames ** 2, axis=1))
    onset = np.maximum(0.0, np.diff(energy, prepend=energy[0]))
    onset -= onset.mean()
    corr = np.correlate(onset, onset, mode="full")
    corr = corr[len(corr) // 2 :]
    lag = int(round(0.625 * sr / hop))
    if lag + 8 >= len(corr):
        return 0.0
    local = corr[lag - 4 : lag + 5]
    nearby = np.concatenate([corr[lag - 20 : lag - 8], corr[lag + 8 : lag + 20]])
    return float(local.max() / (np.max(nearby) + 1e-12))


def self_test() -> None:
    PROBE.mkdir(parents=True, exist_ok=True)
    check = calibrate_lufs()
    if abs(check + 20.0) > 0.15:
        raise RuntimeError(f"LUFS calibration failed: {check}")
    decay = rt60(IR["mono"])
    if decay < 3.2:
        raise RuntimeError(f"cathedral too short: RT60 {decay:.2f}s")
    armor = render_effect("hit_armor", 1, fx_hit_armor, 0.10, 0.22, False)
    flesh = render_effect("hit_flesh", 1, fx_hit_flesh, 0.04, 0.06, False)
    ca, cf = centroid(armor), centroid(flesh)
    log(f"self-test centroid armor {ca:.0f} Hz  flesh {cf:.0f} Hz  delta {ca - cf:.0f}")
    if ca < cf + 1500:
        raise RuntimeError("steel does not differ clearly from flesh")
    n = nsec(2.0)
    tone = periodic(n, ((220.0, 0.4), (330.0, 0.2)))
    stereo = np.column_stack([tone, np.roll(tone, 20) * 0.8])
    ratio, _ = continuity(stereo)
    if ratio > 1.5:
        raise RuntimeError(f"periodic loop continuity {ratio}")
    probe = PROBE / "_loop_probe.ogg"
    write_ogg(probe, stereo)
    decoded, _ = sf.read(probe, always_2d=True)
    ratio, jump = continuity(decoded)
    log(f"ogg probe continuity ratio {ratio:.2f} jump {jump:.6f}")
    if ratio > 8.0 and jump > 0.02:
        raise RuntimeError("ogg loop join is a click")
    probe.unlink(missing_ok=True)


def render_all() -> list[dict]:
    AUDIO.mkdir(parents=True, exist_ok=True)
    for old in list(AUDIO.glob("*.wav")) + list(AUDIO.glob("*.ogg")):
        old.unlink()
    rows = []
    t0 = time.time()
    for name, count, fn, amount, tail, loop in EFFECTS:
        for variant in range(1, count + 1):
            y = render_effect(name, variant, fn, amount, tail, loop)
            filename = f"{name}.wav" if count == 1 else f"{name}_{variant}.wav"
            path = AUDIO / filename
            write_wav(path, y)
            rows.append(measure_file(path))
        log(f"effects {name} x{count}  {time.time() - t0:.0f}s")
    for name, fn in MUSIC:
        t1 = time.time()
        log(f"music {name}")
        audio = fn()
        path = AUDIO / f"{name}.ogg"
        write_ogg(path, audio)
        row = measure_file(path)
        rows.append(row)
        log(f"  {name} {row['dur']:.1f}s  {row['peak_db']:.1f} dBFS  {integrated_lufs(sf.read(path, always_2d=True)[0]):.1f} LUFS  {time.time() - t1:.0f}s")
    return rows


def evaluate(rows: list[dict]) -> tuple[list[str], str]:
    problems = []
    expected = []
    for name, count, *_ in EFFECTS:
        if count == 1:
            expected.append(f"{name}.wav")
        else:
            expected.extend(f"{name}_{i}.wav" for i in range(1, count + 1))
    expected.extend(f"{name}.ogg" for name, _ in MUSIC)
    have = {row["name"] for row in rows}
    missing = [name for name in expected if name not in have]
    if missing:
        problems.append("missing " + ", ".join(missing[:8]))
    flesh = [r["centroid"] for r in rows if r["name"].startswith("hit_flesh")]
    armor = [r["centroid"] for r in rows if r["name"].startswith("hit_armor")]
    flesh_c = float(np.mean(flesh))
    armor_c = float(np.mean(armor))
    if armor_c < flesh_c + 1200:
        problems.append(f"steel/flesh centroid {armor_c:.0f} vs {flesh_c:.0f}")
    music_lufs = []
    for row in rows:
        path = AUDIO / row["name"]
        loopish = row["name"].endswith(".ogg") or row["name"] in {"blade_loop.wav", "heartbeat.wav", "light_hum.wav"}
        if row["name"].endswith(".wav"):
            if row["ch"] != 1:
                problems.append(f"{row['name']} not mono")
            if not (-3.15 <= row["peak_db"] <= -2.85):
                problems.append(f"{row['name']} peak {row['peak_db']:.2f}")
            if row["dc"] > 5e-4:
                problems.append(f"{row['name']} dc {row['dc']:.2e}")
            if not loopish and row["edge"] > 2e-4:
                problems.append(f"{row['name']} edge {row['edge']:.2e}")
            if loopish and row["ratio"] > 3.0 and row["jump"] > 1e-3:
                problems.append(f"{row['name']} loop ratio {row['ratio']:.2f}")
        else:
            if row["ch"] != 2:
                problems.append(f"{row['name']} not stereo")
            if not (60.0 <= row["dur"] <= 90.0):
                problems.append(f"{row['name']} duration {row['dur']:.2f}")
            if row["peak_db"] >= -0.05:
                problems.append(f"{row['name']} clips {row['peak_db']:.2f}")
            measured = integrated_lufs(sf.read(path, always_2d=True)[0])
            music_lufs.append(measured)
            row["lufs"] = measured
            if not (-22.0 <= measured <= -18.0):
                problems.append(f"{row['name']} {measured:.2f} LUFS")
            if row["ratio"] > 8.0 and row["jump"] > 0.01:
                problems.append(f"{row['name']} loop ratio {row['ratio']:.2f}")
            if row["dc"] > 2e-3:
                problems.append(f"{row['name']} dc {row['dc']:.2e}")
    combat = tempo_score(AUDIO / "mus_combat.ogg")
    if combat < 1.15:
        problems.append(f"combat 96 bpm autocorrelation weak ({combat:.2f})")
    summary = (
        f"armor centroid {armor_c:.0f} Hz, flesh {flesh_c:.0f} Hz, "
        f"difference {armor_c - flesh_c:.0f} Hz. "
        f"Music LUFS {min(music_lufs):.1f} to {max(music_lufs):.1f}. "
        f"Combat tempo ratio {combat:.2f}."
    )
    return problems, summary


def write_report(rows: list[dict], problems: list[str], summary: str, elapsed: float) -> None:
    wavs = [r for r in rows if r["name"].endswith(".wav")]
    oggs = [r for r in rows if r["name"].endswith(".ogg")]
    loop_rows = [r for r in rows if r["name"].endswith(".ogg") or r["name"] in
                 {"blade_loop.wav", "heartbeat.wav", "light_hum.wav"}]
    worst_loop = max(loop_rows, key=lambda r: r["ratio"])
    lines = [
        "Ashen Vow audio",
        f"Files: tools/make_audio.py, {len(wavs)} wav + {len(oggs)} ogg in assets/audio/, this report.",
        "Effects are 44.1 kHz mono PCM16, peak -3 dBFS. Repeating cues are name_1..name_n so Sfx._resolve can pick one. Singular cues use the bare name. blade_loop, heartbeat and light_hum are seamless effect loops.",
        "Music is 44.1 kHz stereo Vorbis, 60-90 s. Joins are seamless in the PCM (integer-cycle partials, circular one-shots, or an equal-power fold) before encode.",
        "Synthesis: modal steel, bell, chain and bone; moving-formant noise for swings, breath and vowels; granular clouds for ash, paper, chain rattle, nave drips and the choir whisper.",
        f"Cathedral IR: image-source nave (54 x 17.5 x 23 m, order 4) plus a multiband tail. Schroeder RT60 {rt60(IR['mono']):.2f} s. Music and the large stone events are convolved with it. mus_morning is dry.",
        f"Loudness: gated K-weighted integrated LUFS, bias {LUFS_BIAS:+.3f} dB so a stereo 1 kHz sine at -20 dBFS reads -20. {summary}",
        f"Worst loop continuity ratio {worst_loop['ratio']:.2f} on {worst_loop['name']} (boundary step {worst_loop['jump']:.3e}).",
        f"Generated in {elapsed:.0f} s. Result: {'FAIL' if problems else 'PASS'}.",
        "Weak: no speaker or Godot playback. Vorbis moves the music join by a few LSBs. Sfx.music does not set stream.loop (Sfx.loop does) and the ogg importer defaults loop off, so the tracks repeat only after that flag is on.",
        "",
        "name                              dur_s   peak_db   rms_db         dc    jump_db   cent_hz   cont",
    ]
    if problems:
        lines.insert(9, "Problems: " + "; ".join(problems[:12]))
    for row in rows:
        lines.append(
            f"{row['name']:<32} {row['dur']:7.2f} {row['peak_db']:8.2f} {row['rms_db']:8.2f} "
            f"{row['dc']:10.2e} {row['jump_db']:8.1f} {row['centroid']:8.0f} {row['ratio']:6.2f}"
        )
    text = "\n".join(lines) + "\n"
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(text, encoding="utf-8")
    log(text)


def render_some(names) -> int:
    """python tools/make_audio.py wagon_creak amb_wagon: renders only these and leaves the rest alone."""
    for name, count, fn, amount, tail, loop in EFFECTS:
        for v in range(1, count + 1) if name in names else ():
            write_wav(AUDIO / (f"{name}.wav" if count == 1 else f"{name}_{v}.wav"), render_effect(name, v, fn, amount, tail, loop))
    for name, fn in MUSIC:
        if name in names:
            write_ogg(AUDIO / f"{name}.ogg", fn())
    return 0


def main() -> int:
    t0 = time.time()
    build_cathedral()
    if len(sys.argv) > 1:
        return render_some(sys.argv[1:])
    self_test()
    rows = render_all()
    problems, summary = evaluate(rows)
    write_report(rows, problems, summary, time.time() - t0)
    if problems:
        log("FAIL")
        return 1
    log("PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
