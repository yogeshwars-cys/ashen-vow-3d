"""Cuts the recorded ride dialogue into lines and writes how open the mouth is, 50 times a second.
python tools/cut_voice.py <first recording> <second recording>  ->  assets/audio/vo_ride_*.wav, assets/audio/vo_ride.json"""
import json, sys
from pathlib import Path
import numpy as np, soundfile as sf
from scipy import signal

OUT = Path(__file__).resolve().parents[1] / "assets/audio"
CUTS = [dict(sure=(.06, 3.46), none=(4.04, 8.40), piece=(8.72, 11.0), name=(11.46, 15.52), breath=(15.70, 16.42), nameless=(16.56, 17.94)),
        dict(here=(.08, 1.00), luck=(1.30, 3.62), debt=(4.02, 6.34))]
mouth = {}
for path, cuts in zip(sys.argv[1:], CUTS):
    x, sr = sf.read(path)
    x = x if x.ndim == 1 else x.mean(1)
    x = signal.sosfiltfilt(signal.butter(2, 70, "high", fs=sr, output="sos"), x)
    gain = 10 ** (-1.5 / 20) / abs(x).max()
    for k, (a, b) in cuts.items():
        y = x[int(a * sr):int(b * sr)] * gain
        if k in ("breath", "nameless"):  # the knight himself: heard from inside a helmet, close and a little boxed in
            low = signal.sosfilt(signal.butter(2, 260, "low", fs=sr, output="sos"), y)
            y = signal.sosfilt(signal.butter(2, 4200, "low", fs=sr, output="sos"), y) * .85 + low * .5
            for ms, g in ((1.9, .30), (3.1, .20), (5.3, .10)):
                d = int(ms * sr / 1000); y[d:] += g * y[:-d].copy()
            y *= .84 / max(abs(y).max(), .5)
        n = int(.02 * sr); w = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
        y[:n] *= w; y[-n:] *= w[::-1]
        sf.write(OUT / f"vo_ride_{k}.wav", y, sr, subtype="PCM_16")
        v = signal.sosfiltfilt(signal.butter(2, [250, 2800], "band", fs=sr, output="sos"), y)  # vowels open the mouth, hiss doesn't
        h = sr // 50
        e = np.array([np.sqrt((v[i:i + h] ** 2).mean()) for i in range(0, len(v), h)])
        mouth[k] = [round(float(t), 2) for t in np.clip((e / .16) ** .7, 0, 1)]
        f = [np.nan]
        for i in range(0, len(y) - 2048, 1024):  # rough pitch, to tell the speakers apart
            s = y[i:i + 2048]
            if np.sqrt((s ** 2).mean()) > .05:
                c = np.correlate(s, s, "full")[2047:]; lo = sr // 320; f.append(sr / (lo + c[lo:sr // 65].argmax()))
        print(k, f"{len(y) / sr:.2f} s, median pitch {np.nanmedian(f):.0f} Hz")
(OUT / "vo_ride.json").write_text(json.dumps(mouth))
