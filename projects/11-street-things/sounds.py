"""What one hears of the people, for game/assets/life/audio/ (32 kHz mono Ogg): coughs,
a yawn, a broom, a rake in the leaves, a newspaper, the fire in the drum.

    projects/11-street-things/fetch.sh             # the recordings, into assets/cache/people/
    python3 -I projects/11-street-things/sounds.py

All recordings are by Joseph Sardin (BigSoundBank, CC0). A stroke of the rake is
three steps through dry leaves drawn together; the fire has a low breath
under the crackling that is made here.
"""
import os
import subprocess

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, "assets/cache/people")
OUT = os.path.join(ROOT, "game/assets/life/audio")
R = 32000
rng = np.random.default_rng(11)


def read(name, start=0.0, end=None):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(RAW, name + ".ogg"), "-f", "f32le", "-ac", "1", "-ar", str(R), "-"], capture_output=True, check=True)
    x = np.frombuffer(p.stdout, np.float32).astype(float)
    return x[int(start * R):None if end is None else int(end * R)].copy()


def band(x, low, high):
    f = np.fft.rfft(x, len(x) * 2)
    q = np.fft.rfftfreq(len(x) * 2, 1 / R)
    f *= 1 / (1 + (low / np.maximum(q, 1)) ** 6) / (1 + (q / high) ** 6)
    return np.fft.irfft(f)[:len(x)]


def edges(x, a=0.01, b=0.06):
    n, m = int(a * R), int(b * R)
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m)
    return x


def rake(k):
    """The tines catch, drag what they have caught, and let go."""
    n = int(1.35 * R)
    y = np.zeros(n)
    for i, at in enumerate((3.1 + 9.7 * k, 21.3 + 7.1 * k, 41.9 + 5.3 * k)):
        c = read("2889", at, at + 1.35)[:n]
        y += np.roll(c, int(0.13 * i * R)) * (1.0 - 0.2 * i)
    u = np.arange(n) / n
    y *= np.clip(u / 0.10, 0, 1) * (0.35 + 0.65 * np.sin(np.clip(u * 1.08, 0, 1) * np.pi) ** 0.7)
    y = band(y, 420, 9000)
    ticks = np.zeros(n)                                              # wire on earth
    for _ in range(26):
        i = int(rng.uniform(0.05, 0.85) * n)
        d = 90
        ticks[i:i + d] += rng.standard_normal(d) * np.exp(-np.arange(d) / 18) * rng.uniform(0.2, 1.0)
    return y / np.abs(y).max() + 0.22 * band(ticks, 1800, 8000)


def fire():
    """Twelve seconds whose end runs into their beginning."""
    long, over = 12.0, 1.5
    x = read("0031", 2.0, 2.0 + long + over)
    x = band(x, 90, 11000)
    n, m = int(long * R), int(over * R)
    y = x[:n].copy()
    w = np.linspace(0, 1, m)
    y[:m] = y[:m] * np.sqrt(w) + x[n:n + m] * np.sqrt(1 - w)
    y /= np.abs(y).max()
    f = np.fft.rfftfreq(n, 1 / R)                                      # its breath: noise that repeats after n samples
    low = np.fft.irfft(np.exp(1j * rng.uniform(0, 2 * np.pi, len(f))) / (1 + (f / 170) ** 2.4) * (f > 35), n)
    t = np.arange(n) / R
    low *= 1 + 0.35 * np.sin(2 * np.pi * t * 5 / long) + 0.2 * np.sin(2 * np.pi * t * 13 / long + 1)
    return y * 0.9 + low / np.abs(low).max() * 0.30


MAKE = {
    "cough_m_0": lambda: read("2181"), "cough_m_1": lambda: read("2183"), "cough_m_2": lambda: read("2185"), "cough_m_3": lambda: read("2189"),
    "cough_f_0": lambda: read("0654", 0.52, 1.75), "cough_f_1": lambda: read("0654", 2.40, 3.25), "cough_f_2": lambda: read("0654", 3.75, 5.65),
    "yawn_m_0": lambda: read("1407", 0.3, 4.75),
    "broom_0": lambda: band(read("0024", 0.22, 1.02), 200, 12000), "broom_1": lambda: band(read("0024", 1.58, 2.45), 200, 12000),
    "broom_2": lambda: band(read("0024", 2.82, 3.62), 200, 12000), "broom_3": lambda: band(read("0024", 5.02, 5.85), 200, 12000),
    "rake_0": lambda: rake(0), "rake_1": lambda: rake(1), "rake_2": lambda: rake(2),
    "page_0": lambda: read("1250", 1.75, 3.05), "page_1": lambda: read("1250", 5.7, 7.2), "page_2": lambda: read("1250", 11.4, 13.0),
    "fire_loop": fire,
}
PEAK = {"cough": 0.75, "yawn": 0.55, "broom": 0.6, "rake": 0.6, "page": 0.5, "fire": 0.7}

os.makedirs(OUT, exist_ok=True)
for name, make in MAKE.items():
    y = make()
    if name != "fire_loop":
        y = edges(y)
    y = y * PEAK[name.split("_")[0]] / np.abs(y).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "1", "-ar", str(R), "-i", "-", "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")],
                   input=y.astype(np.float32).tobytes(), check=True)
    print(name, round(len(y) / R, 2), "s, rms %.0f dB" % (20 * np.log10(np.sqrt((y ** 2).mean()) + 1e-9)))
