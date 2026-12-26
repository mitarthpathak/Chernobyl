#!/usr/bin/env python3
"""The sounds of the weather (game/assets/climate/): rain in the open and on a
roof, water dripping off the eaves, wind low and high, dry leaves blowing,
thunder near and far, and steps in the snow and on streaming tarmac.

    python3 projects/08-climate/make_audio.py            # all of them, about 20 seconds
    python3 projects/08-climate/make_audio.py thunder    # only names that contain this

Synthesised from fixed seeds (numpy, and ffmpeg to pack them as .ogg); nothing
is downloaded. The loops close on themselves exactly: noise is made in the
frequency domain and every drop that runs over the end carries on at the start.
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "climate"
RATE = 44100


def save(name, x, peak, quality=4):
    """x: samples, or two rows for stereo."""
    x = np.atleast_2d(x)
    x = x / np.max(np.abs(x)) * peak
    raw = OUT / f"{name}.wav"
    with wave.open(str(raw), "wb") as w:
        w.setnchannels(len(x))
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x.T * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(raw), "-map_metadata", "-1", "-fflags", "+bitexact",
                    "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(quality), str(OUT / f"{name}.ogg")], check=True)
    raw.unlink()


def noise(rng, n, shape):
    """Noise that loops: random phases, amplitude by frequency."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec = shape(np.maximum(f, 1.0)) * np.exp(2j * np.pi * rng.random(len(f)))
    spec[0] = 0
    x = np.fft.irfft(spec, n)
    return x / np.std(x)


def slow(rng, n, top, depth):
    """A loudness that wanders: `depth` in decibels, nothing faster than `top` hertz."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec = np.where((f > 0) & (f < top), 1 / np.sqrt(np.maximum(f, 1e-3)), 0) * np.exp(2j * np.pi * rng.random(len(f)))
    x = np.fft.irfft(spec, n)
    return 10 ** (depth * x / np.std(x) / 20)


def scatter(rng, n, per_second, grains, spread=1.0):
    """Grains strewn over the loop at random, a few loud and most of them faint."""
    out = np.zeros(n // 2 + 1, complex)
    for g in grains:
        hits = np.zeros(n)
        k = rng.poisson(per_second * n / RATE / len(grains))
        np.add.at(hits, rng.integers(0, n, k), rng.lognormal(0, spread, k) * rng.choice([-1, 1], k))
        out += np.fft.rfft(hits) * np.fft.rfft(g, n)
    return np.fft.irfft(out, n)


def tick(rng, low, high, ms):
    """A drop on something hard: a breath of noise round one pitch."""
    n = int(RATE * ms / 1000 * 5)
    t = np.arange(n) / RATE
    f = np.exp(rng.uniform(np.log(low), np.log(high)))
    body = np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) + 0.9 * rng.standard_normal(n)
    return body * np.exp(-t / (ms / 1000)) * np.minimum(t / 0.0004, 1)


def plip(rng, low, high, ms):
    """A drop in water: the bubble rings and rises a little."""
    n = int(RATE * ms / 1000 * 6)
    t = np.arange(n) / RATE
    f = np.exp(rng.uniform(np.log(low), np.log(high)))
    return np.sin(2 * np.pi * f * (t + rng.uniform(1, 5) * t ** 2)) * np.exp(-t / (ms / 1000)) * np.minimum(t / 0.0015, 1)


def band(low, high, steep=2):
    return lambda f: 1 / np.sqrt(1 + (low / f) ** (2 * steep)) / np.sqrt(1 + (f / high) ** (2 * steep))


def stereo(rng, n, shape, together=0.45):
    common = noise(rng, n, shape)
    return np.array([together * common + (1 - together) * noise(rng, n, shape) for _ in range(2)])


def soft(x, sigmas):
    """Round off the few loudest drops, so the rest can be heard."""
    s = np.std(x) * sigmas
    return np.tanh(x / s) * s


def rain(name, seed, hiss, drops, water, top, tilt, wander):
    rng = np.random.default_rng(seed)
    n = RATE * 12
    air = stereo(rng, n, lambda f: band(380, top, 1)(f) * f ** tilt) * hiss
    air *= slow(rng, n, 0.7, wander)
    out = []
    for side in range(2):
        ground = scatter(rng, n, drops, [tick(rng, 900, 5200, rng.uniform(1.5, 5.0)) for _ in range(40)], 0.8)
        pools = scatter(rng, n, water, [plip(rng, 700, 3800, rng.uniform(5, 18)) for _ in range(40)], 0.8)
        mud = np.fft.irfft(np.fft.rfft(ground) * band(200, top, 1)(np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)), n)
        out.append(soft(air[side] + mud / np.std(mud) * 0.75 + pools / np.std(pools) * 0.30, 3.0))
    save(name, np.array(out), 0.6)


def rain_light():
    rain("rain_light", 31, 0.6, 320, 26, 4200, -0.45, 1.2)


def rain_heavy():
    rain("rain_heavy", 32, 1.6, 1800, 120, 3300, -0.6, 0.8)


def rain_roof():
    rng = np.random.default_rng(33)
    n = RATE * 12
    out = []
    dull = stereo(rng, n, lambda f: band(90, 850)(f) * f ** -0.5) * slow(rng, n, 0.6, 1.0)
    for side in range(2):
        drum = scatter(rng, n, 230, [tick(rng, 130, 620, rng.uniform(4, 13)) for _ in range(48)], 0.9)
        drum = np.fft.irfft(np.fft.rfft(drum) * band(70, 1700)(np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)), n)
        out.append(soft(dull[side] * 0.9 + drum / np.std(drum), 3.0))
    save("rain_roof", np.array(out), 0.65)


def drips():
    rng = np.random.default_rng(34)
    n = RATE * 11
    out = []
    for side in range(2):
        wet = scatter(rng, n, 5.5, [plip(rng, 520, 1900, rng.uniform(9, 26)) for _ in range(24)], 0.6)
        wet += 0.5 * scatter(rng, n, 7.0, [tick(rng, 1400, 4200, rng.uniform(1.5, 4)) for _ in range(24)], 0.6)
        out.append(wet)
    save("drips", np.array(out), 0.7)


def wind_low():
    rng = np.random.default_rng(35)
    n = RATE * 18
    x = stereo(rng, n, lambda f: band(60, 420, 1.5)(f) * f ** -0.5, 0.6)
    save("wind_low", x * slow(rng, n, 0.35, 4.0), 0.7)


def wind_high():
    """Through bare branches, wires and round the corners of houses."""
    rng = np.random.default_rng(36)
    n = RATE * 18
    size = 4096
    hop = size // 4
    frames = n // hop
    n = frames * hop
    window = np.hanning(size)
    f = np.fft.rfftfreq(size, 1 / RATE)
    out = np.zeros((2, n))
    gust = slow(rng, n, 0.30, 5.0)[::hop]
    gust /= gust.max()
    for side in range(2):
        src = noise(rng, n, lambda q: q ** -0.2)
        wander = [slow(rng, n, 0.25, 2.2)[::hop] for _ in range(3)]
        for k in range(frames):
            idx = (np.arange(size) + k * hop) % n
            shape = 0.35 * band(220, 1000, 1.2)(np.maximum(f, 1.0))
            for (pitch, wide, loud), w in zip([(430, 0.10, 1.0), (760, 0.09, 0.55), (1240, 0.12, 0.3)], wander):
                c = pitch * w[k] * (0.75 + 0.45 * gust[k])                 # it sings higher as it blows harder
                shape = shape + loud * gust[k] * np.exp(-((np.log(np.maximum(f, 1.0) / c)) / wide) ** 2)
            out[side, idx] += np.fft.irfft(np.fft.rfft(src[idx] * window) * shape, size) * window * gust[k]
    save("wind_high", out, 0.75)


def leaves():
    """Dry leaves scraping along tarmac."""
    rng = np.random.default_rng(37)
    n = RATE * 10
    out = []
    push = slow(rng, n, 0.8, 5.0)
    for side in range(2):
        scrape = scatter(rng, n, 190, [tick(rng, 1500, 6000, rng.uniform(1.0, 7.0)) for _ in range(48)], 0.9)
        hiss = noise(rng, n, band(1300, 4800, 1)) * np.std(scrape) * 0.4
        dry = np.fft.irfft(np.fft.rfft(scrape + hiss) * band(700, 3800, 1.3)(np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)), n)
        out.append(soft(dry, 3.5) * push)
    save("leaves_blow", np.array(out), 0.7)


def swept(rng, n, top, slope):
    """Noise whose upper edge falls with time: thunder loses its crack first and its rumble last."""
    size = 8192
    hop = size // 4
    window = np.hanning(size)
    f = np.maximum(np.fft.rfftfreq(size, 1 / RATE), 1.0)
    src = rng.standard_normal(n + size)
    out = np.zeros(n + size)
    for k in range(0, n, hop):
        edge = top(k / RATE)
        shape = band(38, edge, 1.6)(f) * f ** slope
        out[k:k + size] += np.fft.irfft(np.fft.rfft(src[k:k + size] * window) * shape, size) * window
    return out[:n]


def bumps(rng, t, count, first, last, short, long):
    """Peals: the sound of one stroke reaches the ear from its near end first and its far end last."""
    env = np.zeros_like(t)
    for _ in range(count):
        at = first + (last - first) * rng.random() ** 1.6
        rise = rng.uniform(0.02, 0.18)
        fall = rng.uniform(short, long)
        s = t - at
        env += rng.uniform(0.35, 1.0) * np.where(s < 0, np.exp(s / rise), np.exp(-s / fall))
    return env


def thunder():
    for k in range(3):
        rng = np.random.default_rng(50 + k)
        n = int(RATE * (8.5 + k))
        t = np.arange(n) / RATE
        # near: the air tears, cracks, then rolls away over the hills
        crack = np.zeros(n)
        for j in range(rng.integers(9, 16)):
            at = int(RATE * (0.02 + 0.55 * rng.random() ** 1.5))
            m = min(int(RATE * 0.09), n - at)
            crack[at:at + m] += rng.standard_normal(m) * np.exp(-np.arange(m) / RATE / rng.uniform(0.006, 0.030)) * rng.uniform(0.4, 1.0)
        tear = swept(rng, n, lambda s: 7000 * np.exp(-s / 0.35) + 900, -0.15)
        roll = swept(rng, n, lambda s: 900 * np.exp(-s / 1.8) + 170, -0.55)
        env = bumps(rng, t, 10 + 2 * k, 0.1, 4.5, 0.4, 1.5) * np.minimum(t / 0.01, 1)
        x = 1.0 * crack / np.std(crack[:RATE]) * 0.35
        x += tear / np.std(tear) * np.exp(-t / 0.45) * np.minimum(t / 0.004, 1) * 0.9
        x += roll / np.std(roll) * env / env.max() * 1.6
        x *= np.minimum((t[-1] - t) / 2.5, 1)
        save(f"thunder_near_{k}", soft(x, 3.2), 0.72, 5)
        # far: only the roll is left, slow and low
        n = int(RATE * (10 + k))
        t = np.arange(n) / RATE
        roll = swept(rng, n, lambda s: 380 * np.exp(-s / 5.0) + 110, -0.55)
        env = bumps(rng, t, 12, 0.6, 7.0, 0.6, 1.9) * np.minimum(t / 0.5, 1) * np.minimum((t[-1] - t) / 3.0, 1)
        save(f"thunder_far_{k}", soft(roll / np.std(roll) * env / env.max(), 3.2), 0.72, 4)


def filtered(x, low, high, steep=1.5):
    return np.fft.irfft(np.fft.rfft(x) * band(low, high, steep)(np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 1.0)), len(x))


def humps(t, *parts):
    """A foot comes down in pieces: (when, how fast it rises, how slowly it goes, how loud)."""
    e = np.zeros_like(t)
    for at, rise, fall, loud in parts:
        s = t - at
        e += loud * np.where(s < 0, np.exp(s / rise), np.exp(-s / fall))
    return e


def steps_snow():
    """Snow packs under the heel, then under the ball of the foot: thousands of crystals
    breaking, and the creak of the packed layer as it slips and holds and slips."""
    for k in range(4):
        rng = np.random.default_rng(70 + k)
        n = int(RATE * 0.46)
        t = np.arange(n) / RATE
        toe = rng.uniform(0.15, 0.20)
        e = humps(t, (0.035, 0.012, 0.045, 1.0), (toe, 0.030, 0.050, rng.uniform(0.65, 0.95)))
        grit = np.zeros(n)
        for at in np.flatnonzero(rng.random(n) < e * 7000 / RATE):
            g = tick(rng, 800, 4600, rng.uniform(0.25, 1.1))[:n - at]
            grit[at:at + len(g)] += g * rng.lognormal(0, 0.8)
        creak = np.zeros(n)
        at = 0.02
        rate = rng.uniform(260, 330)
        while at < toe + 0.10:
            creak[int(at * RATE)] += rng.uniform(0.5, 1.0)
            at += rng.normal(1, 0.10) / (rate * (1.0 - 0.9 * at))
        ring = np.arange(int(RATE * 0.012)) / RATE
        body = sum(a * np.sin(2 * np.pi * f * ring) * np.exp(-ring / d) for a, f, d in
                   [(1.0, rng.uniform(780, 980), 0.0030), (0.6, rng.uniform(1700, 2200), 0.0016)])
        creak = np.convolve(creak, body)[:n] * e
        thud = np.sin(2 * np.pi * rng.uniform(75, 95) * t) * np.exp(-t / 0.035) * np.minimum(t / 0.003, 1)
        x = grit / np.std(grit) + 0.55 * creak / np.std(creak) + 1.1 * thud / np.std(thud) * 0.35
        x = filtered(x, 90, 5200, 1.2) * np.minimum((t[-1] - t) / 0.06, 1)
        save(f"step_snow_{k}", soft(x, 4.0), 0.46, 4)


def steps_wet():
    """A sole slaps the film of water on the road and throws a little of it out."""
    for k in range(4):
        rng = np.random.default_rng(80 + k)
        n = int(RATE * 0.42)
        t = np.arange(n) / RATE
        slap = filtered(rng.standard_normal(n), 220, 1900, 1.2) * humps(t, (0.012, 0.004, 0.016, 1.0), (rng.uniform(0.10, 0.13), 0.008, 0.018, 0.5))
        fan = filtered(rng.standard_normal(n), 1400, 6500, 1.0) * humps(t, (0.030, 0.014, 0.050, 1.0), (0.14, 0.02, 0.05, 0.45))
        drops = np.zeros(n)
        for at in np.flatnonzero(rng.random(n) < humps(t, (0.07, 0.02, 0.09, 1.0)) * 170 / RATE):
            g = plip(rng, 900, 3600, rng.uniform(3, 9))[:n - at]
            drops[at:at + len(g)] += g * rng.lognormal(0, 0.6)
        x = slap / np.std(slap) + 0.55 * fan / np.std(fan) + 0.35 * drops / max(np.std(drops), 1e-6)
        save(f"step_wet_{k}", soft(x * np.minimum((t[-1] - t) / 0.06, 1), 4.0), 0.44, 4)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for make in [rain_light, rain_heavy, rain_roof, drips, wind_low, wind_high, leaves, thunder, steps_snow, steps_wet]:
        if len(sys.argv) < 2 or any(a in make.__name__ for a in sys.argv[1:]):
            make()
            print(make.__name__)
