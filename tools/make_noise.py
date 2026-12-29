"""A tiling cloud of noise that uses its whole range: patches, wisps, scum, smoke.  python tools/make_noise.py -> assets/textures/noise_rot.png"""
from pathlib import Path
import numpy as np
from PIL import Image
N = 512; R = np.random.default_rng(12); f = np.fft.fftfreq(N) * N; r = np.hypot(*np.meshgrid(f, f))


def band(slope, lo):
    a = np.fft.ifft2(np.fft.fft2(R.standard_normal((N, N))) * np.where(r >= lo, 1 / np.maximum(r, 1) ** slope, 0)).real; return a / a.std()


n = band(1.75, 3) + .45 * np.abs(band(1.6, 4)); n = n.argsort(axis=None).argsort().reshape(N, N) / N ** 2  # every value as often as every other
n = .5 + np.arcsin(2 * n - 1) / np.pi * .92 * .5 + (n - .5) * .46
Image.fromarray((np.clip(n, 0, 1) * 255).astype(np.uint8)).save(Path(__file__).parent.parent / "assets/textures/noise_rot.png"); print(n.mean().round(2), np.percentile(n, [5, 25, 50, 75, 95]).round(2))
