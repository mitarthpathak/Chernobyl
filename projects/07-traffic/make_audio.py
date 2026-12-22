#!/usr/bin/env python3
"""Sounds for the cars in the street (game/assets/cars/): an engine that loops
at its idle, the tyres on worn tarmac, a horn.

    python3 projects/07-traffic/make_audio.py

Synthesised from fixed seeds (numpy only); nothing is downloaded.
Mono, 16-bit, 22,050 Hz. The loops close on themselves exactly: every partial
fits a whole number of times and the noise is made in the frequency domain.
"""
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "cars"
RATE = 22050


def write(name, x, peak):
    x = x / np.max(np.abs(x)) * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def noise(rng, n, shape):
    """Noise that loops: random phases, amplitude by frequency."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec = shape(np.maximum(f, 1.0)) * np.exp(2j * np.pi * rng.random(len(f)))
    spec[0] = 0
    x = np.fft.irfft(spec, n)
    return x / np.std(x)


def engine():
    # a four cylinder at 900 rpm: 30 explosions a second, no two alike
    rng = np.random.default_rng(7)
    seconds, fires = 4, 30
    n = RATE * seconds
    x = np.zeros(n)
    length = int(RATE * 0.12)
    t = np.arange(length) / RATE
    cylinder = [(1.0, 0.0), (0.86, 0.0011), (0.95, -0.0007), (0.80, 0.0016)]
    for k in range(seconds * fires):
        loud, late = cylinder[k % 4]
        loud *= 1 + 0.10 * rng.standard_normal()
        at = int(RATE * (k / fires + late + 0.0005 * rng.standard_normal()))
        thump = np.exp(-t / 0.013) * np.sin(2 * np.pi * 74 * t) + 0.55 * np.exp(-t / 0.008) * np.sin(2 * np.pi * 163 * t + 0.6)
        thump += 0.18 * np.exp(-t / 0.004) * np.sin(2 * np.pi * 420 * t)
        np.add.at(x, (at + np.arange(length)) % n, loud * thump)
    x /= np.std(x)
    breath = noise(rng, n, lambda f: 1 / (1 + (f / 260) ** 2) * (f > 60))
    whirr = noise(rng, n, lambda f: np.exp(-((f - 1900) / 700) ** 2))
    beat = 0.75 + 0.25 * np.cos(2 * np.pi * fires * np.arange(n) / RATE)
    write("engine", x + 0.22 * breath * beat + 0.045 * whirr, 0.7)


def tyres():
    rng = np.random.default_rng(8)
    n = RATE * 3
    hiss = noise(rng, n, lambda f: (f / 700) ** 0.6 / (1 + (f / 1100) ** 2.6))
    rumble = noise(rng, n, lambda f: np.exp(-((f - 95) / 45) ** 2))
    slow = 1 + 0.12 * noise(rng, n, lambda f: (f < 3) * 1.0)
    write("tyres", (hiss + 0.7 * rumble) * slow, 0.6)


def horn():
    # two discs a third apart, brassy, with the click of the relay
    n = int(RATE * 0.75)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    for f, a in ((415, 1.0), (503, 0.9)):
        for h in range(1, 16):
            if f * h < RATE / 2:
                x += a * np.sin(2 * np.pi * f * h * t + h * 0.7) / h ** 0.75 * np.exp(-((h - 5) / 6) ** 2)
    x *= np.minimum(1, t / 0.012) * np.minimum(1, (t[-1] - t) / 0.05)
    write("horn", np.tanh(x / np.std(x) * 0.8), 0.7)


if __name__ == "__main__":
    engine()
    tyres()
    horn()
    print("wrote engine.wav, tyres.wav, horn.wav")
