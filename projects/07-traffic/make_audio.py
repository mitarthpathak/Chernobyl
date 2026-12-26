#!/usr/bin/env python3
"""The tyres of the cars in the street, on worn tarmac (game/assets/cars/tyres.wav).
All their other sounds are recordings: sounds.py.

    python3 projects/07-traffic/make_audio.py

Synthesised from fixed seeds (numpy only); nothing is downloaded.
Mono, 16-bit, 22,050 Hz. The loop closes on itself exactly: the noise is made in
the frequency domain.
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


def tyres():
    rng = np.random.default_rng(8)
    n = RATE * 3
    hiss = noise(rng, n, lambda f: (f / 700) ** 0.6 / (1 + (f / 1100) ** 2.6))
    rumble = noise(rng, n, lambda f: np.exp(-((f - 95) / 45) ** 2))
    slow = 1 + 0.12 * noise(rng, n, lambda f: (f < 3) * 1.0)
    write("tyres", (hiss + 0.7 * rumble) * slow, 0.6)


if __name__ == "__main__":
    tyres()
    print("wrote tyres.wav")
