"""The animals' voices, for game/assets/animals/audio/ (32 kHz mono Ogg).

    projects/09-nature/fetch.sh             # the recordings, into assets/cache/animals/sounds/
    python3 -I projects/09-nature/sounds.py [name...]

Most are cut out of real recordings: BigSoundBank (Joseph Sardin, CC0) and the
sound library of Yellowstone National Park (National Park Service, public
domain). Four are made here with numpy, because what the bird or the deer does
is nearly a pure tone or a puff of air: the screech owl's trill and whinny, the
horned owl far off, the deer's snort and the sparrows' chirps.
"""
import math
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, "assets/cache/animals/sounds")
OUT = os.path.join(ROOT, "game/assets/animals/audio")
R = 32000

# name: (recording, from, to, high-pass Hz, low-pass Hz, peak)
CUTS = {
    "dog_bark_0": ("bsb_2352.ogg", 0.18, 0.62, 160, 12000, 0.80),
    "dog_bark_1": ("bsb_2352.ogg", 1.44, 1.92, 160, 12000, 0.80),
    "dog_bark_2": ("bsb_2352.ogg", 2.66, 3.10, 160, 12000, 0.78),
    "dog_bark_3": ("bsb_2954.ogg", 0.00, 0.95, 140, 12000, 0.80),
    "dog_bark_4": ("bsb_2954.ogg", 2.42, 3.40, 140, 12000, 0.80),
    "dog_whine": ("bsb_0916.ogg", 0.66, 1.72, 300, 9000, 0.45),
    "cat_meow_0": ("bsb_1890.ogg", 0.78, 2.15, 250, 12000, 0.55),
    "cat_meow_1": ("bsb_1891.ogg", 0.00, 1.75, 250, 12000, 0.55),
    "cat_meow_2": ("bsb_1892.ogg", 0.60, 2.05, 250, 12000, 0.50),
    "crow_0": ("bsb_3461.ogg", 0.00, 0.60, 350, 12000, 0.75),
    "crow_1": ("bsb_3462.ogg", 0.00, 2.00, 350, 12000, 0.75),
    "crow_2": ("bsb_3463.ogg", 0.00, 2.70, 350, 12000, 0.75),
    "crow_3": ("bsb_3464.ogg", 6.10, 7.00, 350, 12000, 0.70),
    "crow_4": ("bsb_3464.ogg", 2.36, 5.80, 350, 12000, 0.70),
    "wings_0": ("bsb_0476.ogg", 0.18, 2.10, 180, 11000, 0.70),
    "wings_1": ("bsb_0476.ogg", 3.22, 4.95, 180, 11000, 0.70),
    "wings_2": ("bsb_0476.ogg", 5.88, 7.55, 180, 11000, 0.70),
    "barn_owl_0": ("bsb_1400.ogg", 0.05, 1.98, 700, 13000, 0.60),
    "barn_owl_1": ("bsb_1403.ogg", 0.20, 2.20, 700, 13000, 0.60),
    "squirrel_0": ("nps_redsquirrel.mp3", 2.28, 4.30, 700, 13000, 0.50),
    "squirrel_1": ("nps_redsquirrel.mp3", 4.30, 7.24, 700, 13000, 0.50),
    "geese": ("nps_goose.mp3", 4.0, 27.0, 420, 9000, 0.60),
    "coyotes_0": ("nps_coyote2.mp3", 2.2, 22.0, 420, 6500, 0.55),
    "coyotes_1": ("nps_coyote2.mp3", 19.0, 48.0, 420, 6500, 0.55),
    "fox": ("nps_redfox.mp3", 0.45, 5.0, 420, 6500, 0.50),
    "raven": ("nps_raven.mp3", 3.80, 7.95, 420, 9000, 0.55),
}


def read(name, start, end, low, high):
    chain = "highpass=f=%d:poles=2,highpass=f=%d:poles=1,lowpass=f=%d" % (low, low, high)
    if name.startswith("nps"):
        chain = "afftdn=nr=14:nf=-38," + chain       # field recordings: a little less wind
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(RAW, name), "-af", chain, "-ac", "1", "-ar", str(R), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    return x[int(start * R):int(end * R)].copy()


def fade(x, a=0.006, b=0.06):
    n, m = max(int(a * R), 1), max(int(b * R), 1)
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m) ** 1.5
    return x


def save(name, x, peak):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    os.makedirs(OUT, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3.5",
                    os.path.join(OUT, name + ".ogg")], input=x.astype(np.float32).tobytes(), check=True)
    print("SOUND %-14s %5.2f s  %4d KB" % (name, len(x) / R, os.path.getsize(os.path.join(OUT, name + ".ogg")) // 1024))


def tone(pitch, loud, harmonics=(1.0, 0.10, 0.03)):
    phase = 2 * np.pi * np.cumsum(pitch) / R
    return sum(h * np.sin(phase * (i + 1)) for i, h in enumerate(harmonics)) * loud


def outdoors(x, tail=0.5, wet=0.22, seed=1):
    """The same sound with a little of the street coming back from it."""
    rng = np.random.default_rng(seed)
    n = int(tail * R)
    h = rng.standard_normal(n) * np.exp(-np.arange(n) / R / tail * 6.0)
    h[: int(0.012 * R)] = 0
    k = np.fft.rfftfreq(2 * n, 1 / R)
    H = np.fft.rfft(h, 2 * n) / (1 + (k / 2600.0) ** 2)
    size = 1 << math.ceil(math.log2(len(x) + 2 * n))
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(np.fft.irfft(H)[: 2 * n], size), size)[: len(x) + n]
    y *= wet * np.abs(x).max() / max(np.abs(y).max(), 1e-9)
    y[: len(x)] += x
    return y


def screech_trill():
    """All on one note, about 35 beats in two and a half seconds."""
    t = np.arange(int(2.6 * R)) / R
    beat = 0.5 + 0.5 * np.cos(2 * np.pi * 13.6 * t + np.pi)
    loud = beat ** 1.6 * np.interp(t, [0, 0.5, 1.5, 2.4, 2.6], [0.15, 0.7, 1.0, 0.8, 0.0])
    return outdoors(tone(655 + 14 * np.sin(2 * np.pi * 0.3 * t) + 18 * beat, loud))


def screech_whinny():
    """The descending one: up a little, then down, breaking into beats."""
    t = np.arange(int(1.55 * R)) / R
    pitch = np.interp(t, [0, 0.18, 0.5, 1.0, 1.55], [820, 1010, 960, 760, 560])
    depth = np.interp(t, [0, 0.35, 0.6], [0.1, 0.5, 0.95])
    beat = 1 - depth * (0.5 + 0.5 * np.cos(2 * np.pi * 14.5 * t))
    loud = beat * np.interp(t, [0, 0.08, 0.6, 1.3, 1.55], [0, 0.7, 1.0, 0.7, 0.0])
    return outdoors(tone(pitch + 22 * beat, loud))


def horned_owl():
    """Hoo, hoo-hoo, hoo, hoo: a great horned owl, a long way off."""
    x = np.zeros(int(3.7 * R))
    for at, long, pitch, loud in ((0.0, 0.42, 318, 0.8), (0.62, 0.17, 330, 0.7), (0.84, 0.36, 322, 1.0), (1.75, 0.44, 312, 0.95), (2.62, 0.50, 306, 0.85)):
        t = np.arange(int(long * R)) / R
        e = np.sin(np.pi * np.clip(t / long, 0, 1)) ** 0.55
        rng = np.random.default_rng(int(at * 100))
        breath = np.convolve(rng.standard_normal(len(t)), np.ones(40) / 40, "same") * 0.05
        note = tone(pitch * (1 + 0.035 * np.sin(np.pi * t / long)), e * loud, (1.0, 0.16, 0.05)) + breath * e
        x[int(at * R): int(at * R) + len(t)] += note
    return outdoors(x, 0.9, 0.35, 4)


def deer_snort():
    """Air blown hard through the nose, a whistle in it, twice."""
    rng = np.random.default_rng(8)
    x = np.zeros(int(1.1 * R))
    for at, long, loud in ((0.0, 0.34, 1.0), (0.62, 0.26, 0.6)):
        n = int(long * R)
        t = np.arange(n) / R
        e = np.interp(t, [0, 0.012, 0.09, long], [0, 1, 0.55, 0]) ** 1.3
        f = np.fft.rfftfreq(n, 1 / R)
        shape = np.exp(-((f - 1500) / 750.0) ** 2) + 0.6 * np.exp(-((f - 3300) / 900.0) ** 2) + 0.18 * np.exp(-((f - 6000) / 2500.0) ** 2)
        puff = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * shape, n)
        puff /= np.abs(puff).max()
        flutter = 1 + 0.35 * np.sin(2 * np.pi * 38 * t)
        x[int(at * R): int(at * R) + n] += (puff * flutter + 0.12 * tone(np.linspace(2100, 1500, n), 1.0, (1.0,))) * e * loud
    return outdoors(x, 0.5, 0.25, 3)


def sparrows(seed, seconds, many):
    """A bush full of house sparrows: short chirps, each bird its own."""
    rng = np.random.default_rng(seed)
    x = np.zeros(int(seconds * R))
    for bird in range(many):
        base, loud = rng.uniform(2900, 4300), rng.uniform(0.25, 1.0)
        at = rng.uniform(0, 0.6)
        while at < seconds - 0.25:
            long = rng.uniform(0.055, 0.11)
            n = int(long * R)
            t = np.linspace(0, 1, n)
            up = rng.uniform(0.75, 0.95)
            pitch = base * np.interp(t, [0, 0.25, 0.55, 1.0], [up, 1.22, 1.0, up * 0.92]) * (1 + 0.02 * np.sin(t * 60))
            e = np.sin(np.pi * t) ** 0.7 * (0.75 + 0.25 * np.cos(t * 2 * np.pi * rng.integers(2, 5)))
            x[int(at * R): int(at * R) + n] += tone(pitch, e * loud * rng.uniform(0.6, 1.0), (1.0, 0.22, 0.05))
            at += rng.uniform(0.18, 0.75) if rng.random() < 0.8 else rng.uniform(0.9, 1.8)
    return outdoors(x, 0.25, 0.10, seed)


def wings_many():
    """A square full of pigeons going up at once."""
    x = np.zeros(int(3.4 * R))
    rng = np.random.default_rng(5)
    parts = [read("bsb_0476.ogg", a, b, 180, 11000) for a, b in ((0.18, 2.10), (3.22, 4.95), (5.88, 7.55))]
    for i in range(11):
        p = parts[i % 3]
        speed = rng.uniform(0.92, 1.12)
        p = np.interp(np.arange(int(len(p) / speed)) * speed, np.arange(len(p)), p)
        at = int(min(rng.exponential(0.28), 1.3) * R)
        n = min(len(p), len(x) - at)
        x[at: at + n] += p[:n] * rng.uniform(0.35, 1.0)
    return x


def shake():
    """A wet dog shaking: loose skin and ears slapping, faster, then slower."""
    rng = np.random.default_rng(12)
    n = int(1.5 * R)
    t = np.arange(n) / R
    rate = np.interp(t, [0, 0.3, 1.0, 1.5], [6, 11, 10, 5])
    slap = np.maximum(np.sin(2 * np.pi * np.cumsum(rate) / R), 0) ** 7
    f = np.fft.rfftfreq(n, 1 / R)
    skin = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) / (1 + (f / 900.0) ** 2) * (f > 90), n)
    spray = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * np.exp(-((f - 5200) / 2600.0) ** 2), n)
    x = skin / np.abs(skin).max() * slap + 0.12 * spray / np.abs(spray).max() * (0.3 + slap)
    return x * np.interp(t, [0, 0.1, 1.1, 1.5], [0, 1, 0.8, 0])


def purr():
    """Three breaths of a purring cat that join up into a loop."""
    x = read("bsb_0436.ogg", 1.0, 5.6, 25, 5000)
    n = int(0.7 * R)
    k = np.linspace(0, 1, n)
    x[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
    return x[:-n]


MADE = {
    "screech_owl_0": (screech_trill, 0.50), "screech_owl_1": (screech_whinny, 0.50), "horned_owl": (horned_owl, 0.55),
    "deer_snort": (deer_snort, 0.65), "sparrows_0": (lambda: sparrows(3, 4.5, 5), 0.42), "sparrows_1": (lambda: sparrows(9, 6.0, 7), 0.42),
    "wings_many": (wings_many, 0.80), "dog_shake": (shake, 0.55),
}


if __name__ == "__main__":
    want = sys.argv[1:]
    for name, (source, a, b, low, high, peak) in CUTS.items():
        if want and name not in want:
            continue
        x = read(source, a, b, low, high)
        far = name in ("geese", "coyotes_0", "coyotes_1")
        save(name, fade(x, 0.5 if far else 0.006, 3.0 if far else min(0.12, (b - a) * 0.3)), peak)
    for name, (make, peak) in MADE.items():
        if not want or name in want:
            x = make()
            save(name, x if name == "purr" else fade(x), peak)
    if not want or "cat_purr" in want:
        save("cat_purr", purr(), 0.5)
