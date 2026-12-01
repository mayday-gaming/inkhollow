#!/usr/bin/env python3
"""Sintetizza la colonna sonora segnaposto, gli ambienti e gli effetti del gioco.

Musica: tema di Primalba in fa maggiore, 84 bpm, 16 battute, diviso in strati
("stem") della stessa durata che il gioco miscela in tempo reale.
Ambienti: loop senza cuciture (filtri circolari in frequenza, eventi avvolti).
Effetti: WAV brevi.

Ogni file è sostituibile con una registrazione vera dello stesso nome.
Uso: python3 tools/gen_audio.py [--out assets/audio]
"""
import argparse
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import fftconvolve

SR = 44100
BPM = 84
BEAT = 60.0 / BPM
BARS = 16
LOOP = BARS * 4 * BEAT
rng = np.random.default_rng(11)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def t_axis(d):
    return np.arange(int(d * SR)) / SR


def env(d, a=0.01, r=0.1, curve=1.0):
    t = t_axis(d)
    e = np.minimum(1.0, t / max(a, 1e-4)) ** curve
    rel = np.clip((d - t) / max(r, 1e-4), 0, 1)
    return e * rel


def place(buf, sig, start):
    i = int(start * SR)
    n = len(sig)
    idx = (np.arange(n) + i) % len(buf)  # avvolge: i loop restano senza cuciture
    np.add.at(buf, idx, sig)


def lowpass_circ(x, cutoff, slope=2.0):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1.0 / (1.0 + (f / cutoff) ** (2 * slope)) ** 0.5
    return np.fft.irfft(X, len(x))


def band_circ(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= ((f > lo) & (f < hi)).astype(float)
    return np.fft.irfft(X, len(x))


def reverb_wrap(x, seconds=2.4, wet=0.28, damp=3000):
    n = int(seconds * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR / (seconds / 3.2))
    ir = lowpass_circ(np.concatenate([ir, np.zeros(SR)]), damp)[:n]
    ir /= np.sqrt(np.sum(ir ** 2))
    y = fftconvolve(x, ir)
    out = np.copy(y[:len(x)])
    tail = y[len(x):]
    out[:len(tail)] += tail  # la coda del riverbero rientra all'inizio del loop
    return x * (1 - wet) + out * wet


def norm(x, peak=0.7):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


# ------------------------------------------------------------- strumenti ---

def saw_additive(f, d, harmonics=14, detune=0.0):
    t = t_axis(d)
    s = np.zeros_like(t)
    for k in range(1, harmonics + 1):
        if f * k > 9000:
            break
        s += np.sin(2 * np.pi * f * k * t * (1 + detune)) / k ** 1.25
    return s


def strings(f, d, dark=False):
    s = sum(saw_additive(f, d, 10 if dark else 14, det) for det in (-0.004, 0.0, 0.0045))
    s *= env(d, a=0.7, r=0.9)
    s *= 1 + 0.05 * np.sin(2 * np.pi * 0.25 * t_axis(d))
    return s * (0.5 if dark else 0.33)


def flute(f, d):
    t = t_axis(d)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.3, 0, 1)
    ph = 2 * np.pi * f * np.cumsum(vib) / SR
    s = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)
    breath = rng.standard_normal(len(t)) * 0.05
    s = s + breath * np.sin(ph) ** 2
    return s * env(d, a=0.06, r=0.18)


def music_box(f, d=1.8):
    t = t_axis(d)
    idx = 2.2 * np.exp(-t * 6)
    s = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * 3.5 * t))
    s += 0.25 * np.sin(2 * np.pi * f * 4.02 * t) * np.exp(-t * 7)
    return s * np.exp(-t * 2.4) * np.minimum(1, t / 0.003)


def pluck(f, d=0.9):
    t = t_axis(d)
    s = np.zeros_like(t)
    for k in range(1, 10):
        s += np.sin(2 * np.pi * f * k * t) * np.exp(-t * (4 + 2.2 * k)) / k ** 1.1
    return s * np.minimum(1, t / 0.002)


def piano(f, d=2.4):
    t = t_axis(d)
    s = np.zeros_like(t)
    for k in range(1, 9):
        fk = f * k * (1 + 0.0004 * k * k)
        s += np.sin(2 * np.pi * fk * t) * np.exp(-t * (1.2 + 0.7 * k)) / k ** 1.4
    hammer = rng.standard_normal(len(t)) * np.exp(-t * 90) * 0.05
    return (s + hammer) * np.minimum(1, t / 0.004)


def choir(f, d):
    t = t_axis(d)
    vib = 1 + 0.005 * np.sin(2 * np.pi * 4.6 * t + rng.random() * 6)
    ph = 2 * np.pi * f * np.cumsum(vib) / SR
    s = np.zeros_like(t)
    for k in range(1, 30):
        fk = f * k
        if fk > 6000:
            break
        a = np.exp(-((fk - 800) / 180) ** 2) + 0.7 * np.exp(-((fk - 1150) / 200) ** 2) + 0.25 * np.exp(-((fk - 2900) / 300) ** 2) + 0.15 / k
        s += a * np.sin(k * ph)
    return s * env(d, a=1.0, r=1.2)


# ------------------------------------------------------------- partitura ---

CHORDS = ["F", "Dm", "Bb", "C", "F", "Am", "Bb", "C", "Dm", "Bb", "F", "C", "Bb", "C", "Dm", "C"]
TONES = {"F": [53, 57, 60], "Dm": [50, 53, 57], "Bb": [46, 50, 53], "C": [48, 52, 55], "Am": [45, 48, 52],
         "G": [43, 47, 50], "Em": [52, 55, 59], "D": [50, 54, 57], "Bm": [47, 50, 54], "A": [45, 49, 52], "F#m": [42, 45, 49]}
# (nota MIDI o None, durata in battiti) per battuta
MELODY = [
    [(69, 1.5), (72, .5), (77, 1), (76, 1)],
    [(74, 1.5), (72, .5), (69, 2)],
    [(70, 1), (74, 1), (77, 1), (74, 1)],
    [(72, 2), (70, 1), (67, 1)],
    [(69, 1.5), (72, .5), (77, 1), (79, 1)],
    [(76, 1.5), (74, .5), (72, 2)],
    [(74, 1), (72, 1), (70, 1), (69, 1)],
    [(67, 3), (None, 1)],
    [(77, 1), (76, .5), (74, .5), (69, 2)],
    [(74, 1), (72, .5), (70, .5), (65, 2)],
    [(69, 1), (72, 1), (77, 1.5), (76, .5)],
    [(76, 2), (74, 1), (72, 1)],
    [(74, 1.5), (77, .5), (74, 1), (70, 1)],
    [(72, 1.5), (76, .5), (79, 2)],
    [(77, 1), (76, 1), (74, 1), (69, 1)],
    [(72, 2), (70, 1), (67, 1)],
]


THEMES = {
    "primalba": {"bpm": 84, "chords": list(CHORDS), "melody": list(MELODY)},
    "fungaia": {"bpm": 96, "chords": ["G", "C", "D", "G", "Em", "C", "D", "G", "C", "G", "Am", "D", "G", "Em", "C", "G"],
                "melody": [
                    [(67, .5), (71, .5), (74, 1), (71, .5), (74, .5), (76, 1)], [(76, 1), (74, .5), (72, .5), (71, 2)],
                    [(69, .5), (71, .5), (72, 1), (74, 1), (72, 1)], [(71, 2), (None, 1), (67, 1)],
                    [(71, .5), (74, .5), (79, 1), (78, .5), (76, .5), (74, 1)], [(71, 1.5), (72, .5), (74, 2)],
                    [(72, 1), (71, .5), (69, .5), (66, 1), (69, 1)], [(67, 3), (None, 1)],
                    [(72, 1), (76, 1), (79, 1.5), (76, .5)], [(74, 1), (71, 1), (67, 2)],
                    [(69, 1), (72, 1), (76, 1), (74, 1)], [(74, 2), (78, 1), (74, 1)],
                    [(76, 1), (72, .5), (76, .5), (79, 2)], [(76, 1), (74, 1), (71, 1), (67, 1)],
                    [(72, 1), (71, 1), (69, 1), (72, 1)], [(71, 1), (69, 1), (67, 2)]]},
    "lago": {"bpm": 72, "chords": ["D", "Bm", "G", "A", "D", "F#m", "G", "A", "Bm", "G", "D", "A", "G", "A", "Bm", "A"],
             "melody": [
                 [(78, 2), (76, 1), (74, 1)], [(71, 3), (74, 1)], [(74, 1.5), (76, .5), (78, 1), (81, 1)], [(76, 4)],
                 [(78, 2), (81, 1), (83, 1)], [(81, 2), (78, 2)], [(79, 1), (78, 1), (76, 1), (74, 1)], [(76, 3), (None, 1)],
                 [(83, 2), (81, 1), (78, 1)], [(79, 2), (74, 2)], [(78, 1.5), (76, .5), (74, 1), (78, 1)], [(76, 4)],
                 [(74, 1), (76, 1), (79, 1), (83, 1)], [(81, 2), (85, 2)], [(86, 2), (83, 1), (78, 1)], [(76, 3), (None, 1)]]},
}


def use_theme(name):
    global BPM, BEAT, LOOP, CHORDS, MELODY
    t = THEMES[name]
    BPM = t["bpm"]
    BEAT = 60.0 / BPM
    LOOP = BARS * 4 * BEAT
    CHORDS = t["chords"]
    MELODY = t["melody"]


def bar_time(b, beat=0.0):
    return (b * 4 + beat) * BEAT


def render(fn):
    buf = np.zeros(int(LOOP * SR))
    fn(buf)
    return buf


def stem_day_pad(buf):
    for b, ch in enumerate(CHORDS):
        tones = TONES[ch]
        for n in [tones[0] - 12, tones[0], tones[1] + 12, tones[2] + 12]:
            place(buf, strings(midi(n), 4 * BEAT + 0.9), bar_time(b) - 0.2)


def stem_night_pad(buf):
    for b, ch in enumerate(CHORDS):
        tones = TONES[ch]
        for n in [tones[0] - 12, tones[2] - 12, tones[1]]:
            place(buf, strings(midi(n), 4 * BEAT + 1.2, dark=True), bar_time(b) - 0.3)
    buf[:] = lowpass_circ(buf, 900)


def stem_day_melody(buf):
    for b, bar in enumerate(MELODY):
        beat = 0.0
        for n, d in bar:
            if n is not None:
                place(buf, flute(midi(n), d * BEAT * 0.95 + 0.1) * 0.8, bar_time(b, beat))
                if beat in (0.0, 2.0):
                    place(buf, music_box(midi(n + 12)) * 0.22, bar_time(b, beat))
            beat += d


def stem_night_melody(buf):
    for b, bar in enumerate(MELODY):
        beat = 0.0
        for n, d in bar:
            if n is not None and beat in (0.0, 2.0):
                place(buf, music_box(midi(n + 12), 2.6) * 0.6, bar_time(b, beat))
            beat += d


def stem_pizz(buf):
    for b, ch in enumerate(CHORDS):
        t = TONES[ch]
        pattern = [t[0] + 12, t[2] + 12, t[1] + 24, t[2] + 12] * 2
        for i, n in enumerate(pattern):
            place(buf, pluck(midi(n)) * (0.55 if i % 2 else 0.75), bar_time(b, i * 0.5))
        for beat in (0, 2):
            place(buf, pluck(midi(t[0] - 12), 1.2) * 0.9, bar_time(b, beat))


def stem_rain_piano(buf):
    for b, ch in enumerate(CHORDS):
        t = TONES[ch]
        seq = [t[0], t[1], t[2], t[0] + 12, t[2] + 12, t[1] + 12, t[2], t[1]]
        for i, n in enumerate(seq):
            place(buf, piano(midi(n + 12)) * (0.7 if i == 0 else 0.45), bar_time(b, i * 0.5))


def stem_choir(buf):
    for b, ch in enumerate(CHORDS):
        t = TONES[ch]
        for n in [t[0] + 12, t[1] + 12, t[2] + 12]:
            place(buf, choir(midi(n), 4 * BEAT + 1.0) * 0.5, bar_time(b) - 0.4)


STEMS = {
    "day_pad": (stem_day_pad, 0.22, 2600),
    "day_melody": (stem_day_melody, 0.3, 4000),
    "night_pad": (stem_night_pad, 0.3, 2000),
    "night_melody": (stem_night_melody, 0.35, 3500),
    "pizz": (stem_pizz, 0.18, 4000),
    "rain_piano": (stem_rain_piano, 0.3, 3200),
    "choir": (stem_choir, 0.3, 2400),
}


# --------------------------------------------------------------- ambienti --

def amb_wind(n):
    x = lowpass_circ(rng.standard_normal(n), 500, 1.0)
    mod = lowpass_circ(rng.standard_normal(n), 0.25, 2.0)
    mod = (mod - mod.min()) / (np.ptp(mod) + 1e-9)
    whistle = band_circ(rng.standard_normal(n), 700, 1100) * 0.25
    return x * (0.4 + 0.8 * mod) + whistle * mod


def amb_rain(n):
    hiss = band_circ(rng.standard_normal(n), 900, 9000) * 0.5
    drops = np.zeros(n)
    for _ in range(int(n / SR * 40)):
        place(drops, music_box(rng.uniform(1800, 4200), 0.05) * rng.uniform(0.05, 0.25), rng.uniform(0, n / SR))
    return hiss + drops + lowpass_circ(rng.standard_normal(n), 250) * 0.6


def amb_birds(n):
    out = np.zeros(n)
    for _ in range(int(n / SR * 0.5)):
        start = rng.uniform(0, n / SR)
        base = rng.uniform(2200, 3800)
        for k in range(rng.integers(2, 6)):
            d = rng.uniform(0.06, 0.14)
            t = t_axis(d)
            f = base * (1 + 0.35 * np.sin(np.pi * t / d)) * rng.uniform(0.9, 1.15)
            chirp = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / d) ** 2
            place(out, chirp * 0.35, start + k * rng.uniform(0.1, 0.2))
    return out


def amb_crickets(n):
    out = np.zeros(n)
    for f0, period in ((4600, 0.9), (4900, 1.3)):
        t = 0.0
        while t < n / SR:
            for k in range(3):
                d = 0.035
                place(out, np.sin(2 * np.pi * f0 * t_axis(d)) * np.sin(np.pi * t_axis(d) / d) * 0.2, t + k * 0.05)
            t += period * rng.uniform(0.85, 1.15)
    return out + lowpass_circ(rng.standard_normal(n), 300) * 0.05


def amb_stream(n):
    out = lowpass_circ(rng.standard_normal(n), 700) * 0.5
    for _ in range(int(n / SR * 30)):
        d = rng.uniform(0.02, 0.08)
        f = rng.uniform(350, 1400)
        t = t_axis(d)
        bub = np.sin(2 * np.pi * f * (1 + 2 * t / d) * t) * np.sin(np.pi * t / d)
        place(out, bub * rng.uniform(0.05, 0.2), rng.uniform(0, n / SR))
    return out


# ---------------------------------------------------------------- effetti --

def noise_burst(d, lo, hi, attack=0.002, decay=20.0):
    n = int(d * SR)
    x = band_circ(rng.standard_normal(n + 2048), lo, hi)[:n]
    t = t_axis(d)
    return x * np.minimum(1, t / attack) * np.exp(-t * decay)


def sfx_set():
    s = {}
    for i in range(3):
        s[f"step_grass_{i}"] = noise_burst(0.12, 300, 3500, 0.004, 35) * 0.8
        s[f"step_dirt_{i}"] = noise_burst(0.1, 80, 900, 0.002, 40) + np.sin(2 * np.pi * rng.uniform(90, 120) * t_axis(0.1)) * np.exp(-t_axis(0.1) * 45) * 0.5
        s[f"step_wood_{i}"] = np.sin(2 * np.pi * rng.uniform(280, 340) * t_axis(0.14)) * np.exp(-t_axis(0.14) * 30) * 0.7 + noise_burst(0.14, 400, 2500, 0.001, 60) * 0.4
        s[f"step_water_{i}"] = noise_burst(0.22, 500, 4000, 0.01, 14) * 0.8
        s[f"step_snow_{i}"] = noise_burst(0.16, 1500, 7000, 0.01, 22) * 0.7 + noise_burst(0.16, 100, 600, 0.01, 25) * 0.4
        s[f"step_ice_{i}"] = noise_burst(0.25, 2500, 9000, 0.001, 70) * 0.5 + music_box(rng.uniform(2400, 3200), 0.25) * 0.12
        s[f"step_mushroom_{i}"] = np.sin(2 * np.pi * 180 * (1 + 0.5 * t_axis(0.12)) * t_axis(0.12)) * np.exp(-t_axis(0.12) * 25) * 0.6
    t = t_axis(0.25)
    s["jump"] = noise_burst(0.25, 600, 3000, 0.03, 10) * np.linspace(0.4, 1, len(t)) * 0.5
    s["land"] = noise_burst(0.18, 60, 700, 0.002, 22) + np.sin(2 * np.pi * 70 * t_axis(0.18)) * np.exp(-t_axis(0.18) * 25) * 0.6
    t = t_axis(0.45)
    s["bounce"] = np.sin(2 * np.pi * np.cumsum(180 + 520 * t / 0.45) / SR) * np.exp(-t * 6) * 0.7
    s["skid"] = noise_burst(0.35, 200, 2500, 0.01, 6) * 0.6
    s["slide"] = noise_burst(0.6, 150, 1800, 0.03, 3) * 0.5
    s["splash"] = noise_burst(0.5, 300, 6000, 0.005, 7) * 0.8
    s["climb"] = noise_burst(0.2, 1500, 6000, 0.01, 18) * 0.4
    s["pop"] = np.sin(2 * np.pi * np.cumsum(300 + 900 * t_axis(0.12) / 0.12) / SR) * np.exp(-t_axis(0.12) * 18) * 0.6
    chime = np.zeros(int(1.6 * SR))
    for i, n in enumerate([72, 76, 79, 84]):
        place(chime, music_box(midi(n), 1.2) * 0.5, i * 0.09)
    s["checkpoint"] = chime
    sparkle = np.zeros(int(2.0 * SR))
    for i, n in enumerate([84, 88, 91, 96, 91, 96]):
        place(sparkle, music_box(midi(n), 1.2) * 0.4, i * 0.07)
    s["note_pickup"] = sparkle
    t = t_axis(1.4)
    s["shooting_star"] = sum(np.sin(2 * np.pi * (2400 - 900 * t / 1.4) * k * t) / k for k in (1, 2, 3)) * np.exp(-t * 2.5) * np.minimum(1, t / 0.2) * 0.25
    s["musicbox"] = music_box(midi(72), 2.2) * 0.8  # do5: le altre note si ottengono col pitch
    fan = np.zeros(int(3.0 * SR))
    for i, n in enumerate([72, 76, 79, 84, 79, 84, 88]):
        place(fan, music_box(midi(n), 1.6) * 0.45, i * 0.13)
    s["fanfare"] = fan
    # Voci "bla-bla": sillabe brevi con formanti, intonate per personaggio (il gioco varia il pitch).
    voices = {"tilde": (520, (800, 1250)), "lumo": (780, (900, 1800)), "nonna": (300, (650, 1000)),
              "bruno": (380, (500, 1500)), "gufo": (190, (420, 800))}
    for name, (f0, (f1, f2)) in voices.items():
        d = 0.075
        t = t_axis(d)
        x = np.zeros_like(t)
        for k in range(1, 24):
            fk = f0 * k
            if fk > 5000:
                break
            a = np.exp(-((fk - f1) / 160) ** 2) + 0.6 * np.exp(-((fk - f2) / 220) ** 2) + 0.12 / k
            x += a * np.sin(2 * np.pi * fk * t * (1 - 0.15 * t / d))
        s["voice_" + name] = x * np.sin(np.pi * t / d) ** 0.7
    t = t_axis(0.5)
    s["page_turn"] = noise_burst(0.5, 800, 7000, 0.08, 6) * (0.4 + 0.6 * np.sin(np.pi * t / 0.5))
    t = t_axis(0.9)
    s["hoot"] = (np.sin(2 * np.pi * 330 * t) + 0.3 * np.sin(2 * np.pi * 660 * t)) * np.sin(np.pi * np.clip(t / 0.35, 0, 1)) ** 2 * (t < 0.35) \
        + (np.sin(2 * np.pi * 300 * t)) * np.sin(np.pi * np.clip((t - 0.45) / 0.45, 0, 1)) ** 2 * (t > 0.45)
    t = t_axis(0.25)
    s["yip"] = np.sin(2 * np.pi * np.cumsum(900 + 700 * np.sin(np.pi * t / 0.25)) / SR) * np.sin(np.pi * t / 0.25) ** 2
    swell = np.zeros(int(4.0 * SR))
    for i, n in enumerate([65, 69, 72, 77, 81, 84, 89]):
        place(swell, music_box(midi(n), 2.5) * 0.35, i * 0.22)
    place(swell, noise_burst(3.5, 2000, 9000, 1.2, 0.8) * 0.15, 0.0)
    s["wave"] = swell
    q = np.zeros(int(1.4 * SR))
    for i, n in enumerate([77, 81, 84]):
        place(q, music_box(midi(n), 1.0) * 0.45, i * 0.1)
    s["quest"] = q
    s["ocarina"] = flute(midi(72), 0.75) * 0.9  # do5: le altre note col pitch
    t = t_axis(3.0)
    s["bell"] = sum(np.sin(2 * np.pi * 880 * r * t) * np.exp(-t * (1.2 + k)) / (k + 1) for k, r in enumerate([1, 2.76, 5.4, 8.93])) * 0.5
    t = t_axis(2.5)
    s["carp"] = (np.sin(2 * np.pi * np.cumsum(90 + 30 * np.sin(np.pi * t / 2.5)) / SR) * np.sin(np.pi * t / 2.5) ** 2) * 0.8 \
        + noise_burst(2.5, 80, 600, 0.8, 1.5) * 0.3
    s["light"] = noise_burst(0.8, 300, 3000, 0.15, 4) * 0.5 + music_box(midi(88), 0.8) * 0.2
    return s


def write_ogg(path, x, quality=3):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        wavfile.write(tmp.name, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp.name, "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)
        os.remove(tmp.name)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "assets", "audio"))
    ap.add_argument("--sfx-only", action="store_true")
    ap.add_argument("--themes", default="primalba,fungaia,lago")
    ap.add_argument("--no-ambience", action="store_true")
    out = os.path.abspath(ap.parse_args().out)
    adir = os.path.join(out, "ambience")
    sdir = os.path.join(out, "sfx")
    for d in (adir, sdir):
        os.makedirs(d, exist_ok=True)
    for theme in ([] if ap.parse_args().sfx_only else ap.parse_args().themes.split(",")):
        use_theme(theme)
        mdir = os.path.join(out, "music", theme)
        os.makedirs(mdir, exist_ok=True)
        print(f"Tema {theme}: {BPM} bpm, {BARS} battute, loop di {LOOP:.2f} s")
        for name, (fn, wet, damp) in STEMS.items():
            x = render(fn)
            x = reverb_wrap(x, wet=wet * (1.3 if theme == "lago" else 1.0), damp=damp)
            write_ogg(os.path.join(mdir, name + ".ogg"), norm(x, 0.8))
    n = int(24.0 * SR)
    for name, fn in ({} if ap.parse_args().sfx_only or ap.parse_args().no_ambience else {"wind": amb_wind, "rain": amb_rain, "birds": amb_birds, "crickets": amb_crickets, "stream": amb_stream}).items():
        write_ogg(os.path.join(adir, name + ".ogg"), norm(fn(n), 0.7), 2)
        print("  ambiente", name)
    effects = sfx_set()
    for name, x in effects.items():
        wavfile.write(os.path.join(sdir, name + ".wav"), 22050, (np.clip(norm(x, 0.8)[::2], -1, 1) * 32767).astype(np.int16))
    print("  effetti:", len(effects))


if __name__ == "__main__":
    main()
