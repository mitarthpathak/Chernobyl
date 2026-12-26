"""What one hears of the cars, for game/assets/cars/audio/ (32 kHz mono Ogg): engines,
starters, doors, wipers, turn signals, horns, tyres that let go, rain on the roof.

    projects/07-traffic/fetch.sh             # the recordings, into assets/cache/cars/
    python3 -I projects/07-traffic/sounds.py

All recordings are by Joseph Sardin (BigSoundBank, CC0): among them a car that
does not want to start in the cold (0872) and two nursery classes on a bus
(1700), which here come from very far away.
"""
import os
import subprocess

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, "assets/cache/cars")
OUT = os.path.join(ROOT, "game/assets/cars/audio")
R = 32000
rng = np.random.default_rng(7)


def read(name, start=0.0, end=None, slower=1.0):
    """A piece of a recording; `slower` 1.5 plays it a fifth deeper and longer."""
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(RAW, name + ".ogg"), "-f", "f32le", "-ac", "1", "-ar", str(R), "-"], capture_output=True, check=True)
    x = np.frombuffer(p.stdout, np.float32).astype(float)
    x = x[int(start * R):None if end is None else int(end * R)].copy()
    if slower != 1.0:
        x = np.interp(np.arange(int(len(x) * slower)) / slower, np.arange(len(x)), x)
    return x


def band(x, low, high):
    f = np.fft.rfft(x, len(x) * 2)
    q = np.fft.rfftfreq(len(x) * 2, 1 / R)
    f *= 1 / (1 + (low / np.maximum(q, 1)) ** 6) / (1 + (q / high) ** 6)
    return np.fft.irfft(f)[:len(x)]


def edges(x, a=0.006, b=0.04):
    n, m = int(a * R), int(b * R)
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m)
    return x


def loop(x, long, over):
    """`long` seconds whose end runs into their beginning. The seam is laid where the two sides swing together."""
    n, m = int(long * R), int(over * R)
    head = x[:m]
    best, shift = -1.0, 0
    for s in range(0, min(R // 12, len(x) - n - m), 4):              # within one turn of a slow engine
        tail = x[n + s:n + s + m]
        c = float((head * tail).sum() / np.sqrt((head ** 2).sum() * (tail ** 2).sum() + 1e-9))
        if c > best:
            best, shift = c, s
    n += shift
    y = x[:n].copy()
    w = np.linspace(0, 1, m)
    k = np.sqrt(w ** 2 + (1 - w) ** 2 + 2 * w * (1 - w) * max(best, 0))        # keep the level through the seam
    y[:m] = (y[:m] * w + x[n:n + m] * (1 - w)) / k
    return y


def even(x, seconds=0.5):
    """Take the slow ups and downs out of a loop."""
    n = int(seconds * R)
    e = np.sqrt(np.convolve(np.pad(x ** 2, n, mode="wrap"), np.ones(n) / n, "same")[n:-n] + 1e-9)
    return x / e * e.mean()


def echo(x, tail, tone):
    """An empty hall behind it."""
    n = int(tail * R)
    h = rng.standard_normal(n) * np.exp(-np.arange(n) / n * 6.0)
    y = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(h, len(x) + n))
    return band(y / np.abs(y).max(), 160, tone)


def bump():
    """A bumper that finds something: the thud of a door, slowed, and tin after it."""
    y = read("1524", 2.36, 2.85, 1.7)
    y = np.pad(band(y, 30, 2400), (0, R // 3))
    tin = read("1771", 0.0, 0.7)
    y[900:900 + len(tin)] += 0.22 * band(tin, 500, 6000)[:len(y) - 900]
    return y


def children():
    y = band(read("1700", 1.0, 25.0), 220, 1500)
    y = echo(y, 2.4, 1100)[:int(24 * R)]
    t = np.arange(len(y)) / R
    return y * np.clip(t / 5.0, 0, 1) * np.clip((24.0 - t) / 0.02, 0, 1)      # they come slowly and stop at once


MAKE = {
    "start_fail": lambda: edges(read("0872", 0.02, 1.85), 0.004, 0.10),
    "start": lambda: edges(read("0872", 7.90, 13.2), 0.004, 2.8),
    "stop": lambda: edges(read("0966", 47.6, 49.4), 0.05, 0.4),
    "idle": lambda: even(loop(read("0872", 31.0, 43.6), 11.0, 0.8)),
    "diesel": lambda: even(loop(read("1145", 6.0, 16.6), 9.0, 0.8)),
    "inside": lambda: even(loop(read("3099", 56.0, 72.5), 13.0, 2.5), 2.0),
    "door_open": lambda: edges(read("1524", 0.0, 1.05)),
    "door_shut": lambda: edges(read("1524", 2.30, 2.88), 0.02, 0.08),
    "locked": lambda: np.concatenate([edges(read("1524", 0.0, 0.30)), np.zeros(1500), edges(read("1524", 0.03, 0.32))]),
    "handbrake_on": lambda: edges(read("3100", 0.30, 1.10)), "handbrake_off": lambda: edges(read("3104", 0.22, 1.20)),
    "wiper_0": lambda: edges(read("3111", 0.42, 1.02), 0.05, 0.12), "wiper_1": lambda: edges(read("3111", 1.36, 1.96), 0.05, 0.12),
    "tick": lambda: edges(read("3108", 1.43, 1.56), 0.002, 0.04), "tock": lambda: edges(read("3108", 1.83, 1.96), 0.002, 0.04),
    "horn_0": lambda: edges(read("3506", 0.02, 0.86)), "horn_1": lambda: edges(read("0255", 0.05, 0.62)), "horn_2": lambda: edges(read("0850", 0.12, 0.62)),
    "horn_truck": lambda: edges(read("2721", 0.0, 1.9)), "horn_bus": lambda: edges(read("3594", 0.0, 1.35)),
    "horn_held": lambda: even(loop(read("0850", 4.5, 6.9), 1.6, 0.25), 0.2),
    "skid": lambda: even(loop(read("2369", 0.18, 1.95), 1.2, 0.3), 0.3),
    "knock": lambda: edges(np.concatenate([read("0618", 3.98, 4.34), read("0618", 8.00, 8.62)])),
    "radio": lambda: loop(read("0313", 0.2, 3.8), 2.8, 0.5),
    "roof_rain": lambda: even(loop(read("1293", 20.0, 35.0), 12.0, 2.0), 2.0),
    "hiss": lambda: edges(read("1490", 0.10, 0.88), 0.01, 0.1),
    "bump": lambda: edges(bump()),
    "children": children,
}
PEAK = {"tock": 0.25, "locked": 0.4, "wiper_0": 0.5, "wiper_1": 0.5, "children": 0.5, "stop": 0.5, "handbrake_off": 0.4, "radio": 0.5}

os.makedirs(OUT, exist_ok=True)
for name, make in MAKE.items():
    y = make()
    y = y * PEAK.get(name, 0.75) / np.abs(y).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "1", "-ar", str(R), "-i", "-", "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, name + ".ogg")],
                   input=y.astype(np.float32).tobytes(), check=True)
    print(f"{name:14s} {len(y) / R:5.2f} s, rms {20 * np.log10(np.sqrt((y ** 2).mean()) + 1e-9):4.0f} dB")
