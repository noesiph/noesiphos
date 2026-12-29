#!/usr/bin/env python3
"""Generates the UI sound set (ef_*.wav) for Quickshell. Original sounds, made from code:
industrial sci-fi UI feel - crisp digital ticks, metallic "tsk" transients, glassy blips,
a soft low thud under heavier actions.

Run:   python3 ~/.config/quickshell/sfx/gen_sfx.py
Format: 44.1 kHz, 16-bit, mono WAV (the whole set is ~150 KB).
To retune: change the numbers in the SOUNDS section and run again.
"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent
rng = np.random.default_rng(7)


# Building blocks
def silence(dur):
    return np.zeros(int(SR * dur))


def t_axis(dur):
    return np.arange(int(SR * dur)) / SR


def env(dur, attack=0.001, decay=0.02):
    t = t_axis(dur)
    a = np.clip(t / max(attack, 1e-5), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay)


def sine(freq, dur, phase=0.0):
    return np.sin(2 * np.pi * freq * t_axis(dur) + phase)


def chirp(f0, f1, dur):
    t = t_axis(dur)
    f = f0 * (f1 / f0) ** (t / dur)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def bandnoise(lo, hi, dur):
    n = rng.standard_normal(int(SR * dur))
    spec = np.fft.rfft(n)
    f = np.fft.rfftfreq(len(n), 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    out = np.fft.irfft(spec, len(n))
    return out / (np.abs(out).max() + 1e-9)


def at(sig, offset, total):
    buf = silence(total)
    i = int(SR * offset)
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[: j - i]
    return buf


def tsk(dur=0.03, lo=3500, hi=10000, decay=0.004):
    return bandnoise(lo, hi, dur) * env(dur, 0.0003, decay)


def metal(freq, dur, decay):
    parts = [(1.0, 1.0), (2.76, 0.45), (5.40, 0.2)]
    return sum(a * sine(freq * r, dur) * env(dur, 0.0005, decay / (1 + r * 0.6)) for r, a in parts)


def thud(dur=0.06, freq=140, decay=0.022):
    return sine(freq, dur) * env(dur, 0.001, decay)


def glass(freq, dur, decay):
    return (sine(freq, dur) + 0.25 * sine(freq * 2.01, dur) + 0.08 * sine(freq * 3.97, dur)) * env(dur, 0.002, decay)


TICK_DEPTH = 0.62
TICK_BODY = (90, 0.25)


def pitch(sig, factor):
    if factor == 1.0:
        return sig
    n = int(len(sig) / factor)
    return np.interp(np.arange(n) * factor, np.arange(len(sig)), sig)


def finish(sig, level, depth=1.0, body=(0, 0)):
    sig = pitch(sig, depth)
    if body[1] > 0:
        d = len(sig) / SR
        sig = sig / (np.abs(sig).max() + 1e-9) + body[1] * sine(body[0], d) * env(d, 0.002, min(0.02, d / 3))
    sig = sig - np.mean(sig)
    fade = min(len(sig), int(SR * 0.004))
    sig[-fade:] *= np.linspace(1, 0, fade)
    return sig / (np.abs(sig).max() + 1e-9) * level


def write(name, sig, level, depth=1.0, body=(0, 0)):
    sig = finish(sig, level, depth, body)
    with wave.open(str(OUT / f"ef_{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((sig * 32767).astype("<i2").tobytes())


# Sounds
VARIANTS = [1.0, 1.045, 0.96]

for i, v in enumerate(VARIANTS):
    d = 0.035
    write(f"tick{i}", tsk(d, 4000 * v, 9500, 0.003) * 0.6 + sine(3600 * v, d) * env(d, 0.0004, 0.007) * 0.35, 0.40,
          TICK_DEPTH, TICK_BODY)

    d = 0.10
    write(f"click{i}", tsk(d, 2500 * v, 9000, 0.003) * 0.7 + metal(2150 * v, d, 0.028) * 0.45 + thud(d, 150 * v) * 0.55, 0.62)

    d = 0.022
    write(f"detent{i}", tsk(d, 5000 * v, 11000, 0.002) * 0.6 + sine(2800 * v, d) * env(d, 0.0003, 0.004) * 0.4, 0.28)


def blip(freq, dur=0.045):
    return glass(freq, dur, 0.018) * 0.8 + tsk(dur, 4000, 10000, 0.0025) * 0.35


d = 0.11
write("toggle_on", at(blip(1500), 0, d) + at(blip(2250), 0.045, d), 0.55)
write("toggle_off", at(blip(2250), 0, d) + at(blip(1500), 0.045, d), 0.50)

def felt(freq, dur, decay):
    return (sine(freq, dur) + 0.12 * sine(freq * 2, dur)) * env(dur, 0.004, decay)


for _dur in (0.16, 0.04, 0.04):
    bandnoise(1, 2, _dur)

d = 0.12
write("open", at(felt(330, 0.08, 0.022), 0, d) + at(felt(440, 0.09, 0.028) * 0.8, 0.032, d), 0.42)
write("close", at(felt(440, 0.08, 0.020) * 0.8, 0, d) + at(felt(330, 0.09, 0.026), 0.032, d), 0.38)

d = 0.34
write("confirm", at(glass(1320, 0.2, 0.08), 0, d) + at(glass(1980, 0.26, 0.11), 0.07, d) + at(tsk(0.03), 0, d) * 0.4, 0.50)

d = 0.20


def knock(f):
    s = sine(f, 0.08)
    s = np.sign(s) * np.abs(s) ** 0.6
    return s * env(0.08, 0.001, 0.025) * 0.7 + tsk(0.08, 1500, 5000, 0.003) * 0.4


write("error", at(knock(210), 0, d) + at(knock(190), 0.09, d), 0.62)

d = 0.13
zip_ = chirp(700, 3000, 0.05) * env(0.05, 0.002, 0.06)
bleep = (sine(2640, 0.075) + 0.25 * sine(5280, 0.075)) * env(0.075, 0.002, 0.018)
write("shutter", at(zip_ * 0.7, 0, d) + at(bleep, 0.046, d), 0.45)

d = 0.16
write("rec_start", at(chirp(900, 1800, 0.07) * env(0.07, 0.003, 0.05) * 0.6, 0, d) + at(blip(1800, 0.07), 0.075, d), 0.52)
write("rec_stop", at(blip(1800, 0.06), 0, d) + at(blip(900, 0.08), 0.07, d), 0.52)

d = 0.45
write("notif", at(glass(1760, 0.2, 0.07), 0, d) + at(glass(2349, 0.2, 0.07), 0.07, d) + at(glass(2637, 0.3, 0.12), 0.14, d), 0.45)

print("written:", ", ".join(sorted(p.name for p in OUT.glob("ef_*.wav"))))
