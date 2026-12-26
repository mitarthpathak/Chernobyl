"""A pumpkin that bursts and one that is kicked, for game/assets/autumn/audio/ (32 kHz mono Ogg).

    projects/10-autumn/fetch.sh             # the recordings, into assets/cache/autumn/
    python3 -I projects/10-autumn/sounds.py

The crunch is raw carrots and a knuckle (BigSoundBank, Joseph Sardin, CC0),
slowed to the size of a pumpkin; the thump and the wet part are made here.
"""
import os
import subprocess

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, "assets/cache/autumn")
OUT = os.path.join(ROOT, "game/assets/autumn/audio")
R = 32000
rng = np.random.default_rng(8)


def read(name):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(RAW, name), "-f", "f32le", "-ac", "1", "-ar", str(R), "-"], capture_output=True, check=True)
    return np.frombuffer(p.stdout, np.float32).astype(float)


def band(x, low, high):
    f = np.fft.rfft(x, len(x) * 2)
    q = np.fft.rfftfreq(len(x) * 2, 1 / R)
    f *= 1 / (1 + (low / np.maximum(q, 1)) ** 6) / (1 + (q / high) ** 6)
    return np.fft.irfft(f)[:len(x)]


def slower(x, k):
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def loud(x, n):
    """Where the n loudest moments of a recording start."""
    e = np.convolve(np.abs(x), np.ones(800) / 800, "same")
    out = []
    for _ in range(n):
        i = int(e.argmax())
        out.append(max(i - 1400, 0))
        e[max(i - 9000, 0):i + 9000] = 0
    return out


def put(y, x, at, gain):
    i = int(at * R)
    n = min(len(x), len(y) - i)
    y[i:i + n] += x[:n] * gain


def burst(k):
    y = np.zeros(int(1.5 * R))
    t = np.arange(len(y)) / R
    y += np.sin(TAU * (62 * t + 10 * (1 - np.exp(-t * 22)))) * np.exp(-t * 17) * 0.9                       # the thump
    crunch = read(["1594.ogg", "1595.ogg", "1596.ogg"][k])
    crunch /= np.abs(crunch).max()
    for n, i in enumerate(loud(crunch, 5)):
        c = slower(crunch[i:i + 12000], 0.62 + 0.05 * n)
        c *= np.exp(-np.arange(len(c)) / R * 6)
        put(y, c / (np.abs(c).max() + 1e-9), 0.004 + 0.035 * n * rng.uniform(0.6, 1.2), 0.75 - 0.10 * n)
    knuckle = slower(read("1408.ogg"), 0.8)
    put(y, knuckle / np.abs(knuckle).max(), 0.0, 0.35)
    wet = np.zeros(len(y))                                                                                   # bits landing
    for _ in range(46):
        at = 0.05 + rng.exponential(0.22)
        d = int(rng.uniform(0.008, 0.035) * R)
        if at < 1.3:
            put(wet, rng.standard_normal(d) * np.hanning(d) * np.exp(-np.arange(d) / d * 3), at, rng.uniform(0.1, 0.5) * np.exp(-at * 1.8))
    y += band(wet, 260, 2600) * 1.6
    return band(y, 45, 11000)


def knock(k):
    y = np.zeros(int(0.35 * R))
    t = np.arange(len(y)) / R
    f = 118 + 14 * k
    y += np.sin(TAU * f * t) * np.exp(-t * 38) + 0.45 * np.sin(TAU * f * 2.4 * t + 1) * np.exp(-t * 60)
    y += band(rng.standard_normal(len(y)), 300, 1800) * np.exp(-t * 90) * 0.7
    return y


TAU = 2 * np.pi
os.makedirs(OUT, exist_ok=True)
for name, make, peak in [(f"pumpkin_burst_{k}", lambda k=k: burst(k), 0.85) for k in range(3)] + [(f"pumpkin_knock_{k}", lambda k=k: knock(k), 0.6) for k in range(2)]:
    y = make()
    y *= peak / np.abs(y).max()
    y[-600:] *= np.linspace(1, 0, 600)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "1", "-ar", str(R), "-i", "-", "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")],
                   input=y.astype(np.float32).tobytes(), check=True)
    print(name, round(len(y) / R, 2), "s")
