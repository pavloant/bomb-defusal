"""Builds every sound of Bomb Defusal except the menu music.

    python make_audio.py <folder with Kenney's "Audio" packs> [output folder]

Original parts are synthesised here with numpy; the parts marked `kenney(...)`
are CC0 samples by Kenney (see CREDITS.md). ffmpeg does decoding, encoding and
the loudness measurement (EBU R128, highest momentary value for short sounds).
"""
import os
import re
import subprocess
import sys

import numpy as np

SR = 44100
KENNEY = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
rng = np.random.default_rng(7)

NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "Bb": 10, "B": 11}


def hz(name):
    return 440.0 * 2 ** ((NOTES[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


# --- building blocks ---------------------------------------------------------

def t_axis(seconds):
    return np.arange(int(seconds * SR)) / SR


def env(n, attack=0.004, decay=0.0, sustain=1.0, release=0.03):
    """Exponential fall from 1 to `sustain` with time constant `decay`, click-free ends."""
    t = np.arange(n) / SR
    e = np.ones(n) if decay <= 0 else sustain + (1 - sustain) * np.exp(-t / decay)
    a, r = max(1, int(attack * SR)), max(1, int(release * SR))
    e[:a] *= np.linspace(0, 1, len(e[:a]))
    e[-r:] *= np.linspace(1, 0, len(e[-r:]))
    return e


def pulse(freq, seconds, duty=0.5, cutoff=3000.0, vibrato=0.0):
    """Band-limited pulse wave with a gentle low-pass, so it never gets shrill."""
    t = t_axis(seconds)
    f = freq * (1 + vibrato * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.3, 0, 1))
    phase = 2 * np.pi * np.cumsum(np.broadcast_to(f, t.shape)) / SR
    out = np.zeros_like(t)
    for n in range(1, int(min(12000, cutoff * 4) / np.max(freq)) + 1):
        gain = np.sin(n * np.pi * duty) / n / (1 + (n * np.max(freq) / cutoff) ** 2)
        out += gain * np.cos(n * phase)
    return out


def triangle(freq, seconds):
    t = t_axis(seconds)
    x = 2 * np.abs(2 * ((freq * t) % 1) - 1) - 1
    return np.round(x * 7.5) / 7.5  # 4-bit steps like on the NES


def sweep(f0, f1, seconds, tau):
    t = t_axis(seconds)
    return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / tau)) / SR)


def band(x, low, high):
    """Circular band-pass: loops stay seamless."""
    spectrum = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    spectrum *= 1 / np.sqrt((1 + (low / f) ** 4) * (1 + (f / high) ** 4))
    return np.fft.irfft(spectrum, len(x))


def noise(seconds):
    return rng.standard_normal(int(seconds * SR))


def kenney(path, pitch=1.0):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(KENNEY, path), "-f", "f32le", "-ac", "1",
                          "-ar", str(int(SR / pitch)), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def mix(*layers):
    """Each layer: (samples, start seconds, gain)."""
    out = np.zeros(max(int(s * SR) + len(x) for x, s, _ in layers))
    for x, start, gain in layers:
        i = int(start * SR)
        out[i:i + len(x)] += x * gain
    return out


def tone(name, seconds, duty=0.25, decay=0.12, cutoff=3500.0, sustain=0.0):
    x = pulse(hz(name), seconds, duty, cutoff)
    return x * env(len(x), 0.002, decay, sustain)


# --- sounds ------------------------------------------------------------------

def step():
    n = 0.32
    body = pulse(440, n, 0.25, 2600) * env(int(n * SR), 0.0015, 0.055, 0.0)
    ring = np.sin(2 * np.pi * 880 * t_axis(n)) * env(int(n * SR), 0.0015, 0.09, 0.0)
    knock = band(noise(0.02), 900, 3500) * env(int(0.02 * SR), 0.0005, 0.004, 0.0)
    return mix((body, 0, 0.7), (ring, 0, 0.25), (knock, 0, 0.12))


def tick():
    thump = lambda f: sweep(f * 2.6, f, 0.16, 0.012) * env(int(0.16 * SR), 0.002, 0.045, 0.0)
    knock = sweep(420, 260, 0.05, 0.01) * env(int(0.05 * SR), 0.001, 0.012, 0.0)
    return mix((thump(62), 0, 1.0), (knock, 0, 0.35), (thump(52), 0.17, 0.7), (knock, 0.17, 0.18))


def ignite():
    n = 0.75
    t = t_axis(n)
    strike = band(noise(n), 1800, 7500) * (np.exp(-t / 0.05) + 0.55 * np.clip(t / 0.18, 0, 1) * np.exp(-t / 0.28))
    whoof = band(noise(n), 120, 600) * np.clip((t - 0.05) / 0.08, 0, 1) * np.exp(-t / 0.16)
    x = strike + 1.5 * whoof
    return x * env(len(x), 0.002, release=0.1)


def fuse_loop():
    n = 3.0
    count = int(n * SR)
    t = t_axis(n)
    flutter = 1 + 0.22 * np.sin(2 * np.pi * 4 / n * t) + 0.16 * np.sin(2 * np.pi * 13 / n * t + 1) + 0.1 * np.sin(2 * np.pi * 31 / n * t)
    hiss = band(noise(n), 2200, 6500) * flutter
    crackle = np.zeros(count)
    for _ in range(46):
        length = int(rng.uniform(0.001, 0.005) * SR)
        burst = rng.standard_normal(length) * np.exp(-np.arange(length) / (length / 4)) * rng.uniform(1.5, 5)
        i = rng.integers(count)
        crackle[np.arange(i, i + length) % count] += burst
    return hiss + band(crackle, 1200, 7000)


def rewind():
    n = 0.42
    t = t_axis(n)
    f = 260 * 2 ** (2.3 * (t / n) ** 1.6) * (1 + 0.05 * np.sin(2 * np.pi * 26 * t))
    phase = 2 * np.pi * np.cumsum(f) / SR
    whirr = (np.sin(phase) + 0.35 * np.sin(3 * phase) + 0.15 * np.sin(5 * phase)) * (0.7 + 0.3 * np.sign(np.sin(2 * np.pi * 26 * t)))
    tape = band(noise(n), 1500, 5000) * 0.25
    x = band(whirr + tape, 150, 5000) * np.clip(t / n, 0, 1) ** 0.8
    return x * env(len(x), 0.005, release=0.02)


def portal():
    layers = []
    for i, name in enumerate(["A4", "E5", "B5", "E5", "A5", "E6"]):
        layers.append((tone(name, 0.2, 0.5, 0.05, 3000), i * 0.036, 1.0))
        layers.append((tone(name, 0.2, 0.25, 0.05, 2200), i * 0.036 + 0.11, 0.3))
    swirl = sweep(180, 900, 0.34, 0.25) * env(int(0.34 * SR), 0.05, release=0.12)
    return mix(*layers, (swirl, 0, 0.35))


def coolant():
    n = 0.8
    t = t_axis(n)
    steam = band(noise(n), 2500, 7000) * np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.2)
    layers = [(steam, 0, 0.4)]
    for i, name in enumerate(["E6", "B5", "G5", "E5"]):
        ping = np.sin(2 * np.pi * hz(name) * t_axis(0.35)) * env(int(0.35 * SR), 0.002, 0.09, 0.0)
        layers.append((ping, 0.03 + i * 0.07, 0.55))
    return mix(*layers) * env(int(n * SR), 0.002, release=0.1)


def stuck():
    layers = []
    for i, (a, b) in enumerate([("E4", "Bb3"), ("D#4", "A3"), ("D4", "G#3")]):
        length = 0.16 if i < 2 else 0.5
        for name, detune in ((a, 1.0), (b, 1.006)):
            x = pulse(hz(name) * detune, length, 0.5, 1500)
            layers.append((x * env(len(x), 0.003, 0.25, 0.25, 0.06), i * 0.17, 0.6))
    return mix(*layers)


def explosion():
    n = 2.6
    t = t_axis(n)
    sub = sweep(105, 31, n, 0.16) * np.exp(-t / 0.75)
    rumble = band(noise(n), 35, 190) * np.exp(-t / 0.65) * 1.6
    debris = np.zeros(int(n * SR))
    for _ in range(26):
        at = 0.25 + rng.exponential(0.5)
        length = int(0.03 * SR)
        i = int(at * SR)
        if i + length < len(debris):
            debris[i:i + length] += rng.standard_normal(length) * np.exp(-np.arange(length) / (0.006 * SR)) * rng.uniform(0.1, 0.5) * np.exp(-at)
    x = mix((kenney("Sci-Fi Sounds/Audio/explosionCrunch_000.ogg"), 0, 1.0),
            (kenney("Sci-Fi Sounds/Audio/explosionCrunch_003.ogg", 0.8), 0.02, 0.8),
            (kenney("Sci-Fi Sounds/Audio/lowFrequency_explosion_000.ogg"), 0, 0.6),
            (sub, 0, 0.9), (rumble, 0.04, 0.5), (band(debris, 600, 5000), 0, 0.7))
    return np.tanh(1.5 * x) * env(len(x), 0.001, release=0.4)


def defused():
    layers = [(tone(name, 0.5, 0.25, 0.16), i * 0.085, 0.7) for i, name in enumerate(["A4", "C#5", "E5", "A5", "C#6"])]
    for name, gain in (("A4", 0.45), ("E5", 0.4), ("A5", 0.4), ("C#6", 0.3)):
        layers.append((tone(name, 1.1, 0.5, 0.35, 2600), 0.45, gain))
    layers.append((triangle(110, 0.9) * env(int(0.9 * SR), 0.005, 0.4, 0.0), 0.45, 0.6))
    return mix(*layers)


def star():
    n = 0.6
    t = t_axis(n)
    bell = np.sin(2 * np.pi * 1318.5 * t + 1.4 * np.exp(-t / 0.05) * np.sin(2 * np.pi * 1318.5 * 3.5 * t)) * np.exp(-t / 0.13)
    return mix((tone("B5", 0.08, 0.25, 0.04), 0, 0.5), (bell * env(len(bell), 0.001), 0.05, 0.8))


def new_best():
    tune = [("G4", 0.0), ("C5", 0.09), ("E5", 0.18), ("G5", 0.27), ("E5", 0.40), ("G5", 0.49), ("C6", 0.58)]
    layers = [(tone(name, 0.35 if i < 6 else 0.9, 0.25, 0.1 if i < 6 else 0.35), at, 0.7) for i, (name, at) in enumerate(tune)]
    layers += [(tone(name, 0.9, 0.5, 0.3, 2400), 0.58, 0.35) for name in ("E5", "G5")]
    layers.append((triangle(hz("C3"), 0.8) * env(int(0.8 * SR), 0.005, 0.35, 0.0), 0.58, 0.6))
    return mix(*layers)


def wipe():
    n = 0.38
    t = t_axis(n)
    low, high = band(noise(n), 250, 900), band(noise(n), 1200, 3500)
    blend = t / n
    return (low * (1 - blend) + high * blend * 0.7) * np.sin(np.pi * blend) ** 1.5


def plate_break(i):
    return mix((kenney(f"Impact Sounds/Audio/impactGlass_medium_00{i}.ogg"), 0, 0.7),
               (kenney(f"Impact Sounds/Audio/impactMining_00{i}.ogg", 1.25), 0, 0.5))


SOUNDS = {  # name: (samples, loudness target in LUFS)
    "step": (step(), -21),
    "tick": (tick(), -22),
    "ignite": (ignite(), -20),
    "rewind": (rewind(), -20),
    "portal": (portal(), -19),
    "coolant": (coolant(), -19),
    "stuck": (stuck(), -18),
    "defused": (defused(), -16),
    "star": (star(), -18),
    "new_best": (new_best(), -16),
    "wipe": (wipe(), -26),
    "explosion": (explosion(), -9),
    "ui_move": (kenney("Interface Sounds/Audio/select_002.ogg"), -29),
    "ui_accept": (kenney("Interface Sounds/Audio/confirmation_001.ogg"), -22),
    "ui_back": (kenney("Interface Sounds/Audio/back_004.ogg"), -24),
    "blocked": (mix((kenney("Impact Sounds/Audio/impactGeneric_light_000.ogg", 0.8), 0, 0.7),
                    (kenney("Impact Sounds/Audio/impactSoft_medium_001.ogg"), 0, 0.5)), -23),
    **{f"plate_land_{k + 1}": (kenney(f"Impact Sounds/Audio/impactPlate_light_00{i}.ogg"), -25) for k, i in enumerate((1, 2, 4))},
    **{f"plate_break_{k + 1}": (plate_break(i), -19) for k, i in enumerate((0, 1, 3))},
}


# --- music -------------------------------------------------------------------

class Song:
    """A stereo buffer where everything wraps around, so the loop has no seam."""

    def __init__(self, beat, bars):
        self.beat = beat
        self.count = int(round(beat * SR)) * 4 * bars
        self.dry = np.zeros((self.count, 2))
        self.wet = np.zeros((self.count, 2))

    def add(self, x, bar, beat, gain, pan=0.0, echo=0.0):
        start = int(round((bar * 4 + beat) * self.beat * SR))
        where = (start + np.arange(len(x))) % self.count
        both = np.stack([x * np.sqrt((1 - pan) / 2), x * np.sqrt((1 + pan) / 2)], axis=1) * gain
        np.add.at(self.dry, where, both)
        if echo:
            np.add.at(self.wet, where, both * echo)

    def render(self):
        out = self.dry.copy()
        step_size = int(round(self.beat * 0.75 * SR))
        tap = self.wet
        for i in range(1, 6):
            tap = np.stack([band(tap[:, 1], 200, 2200), band(tap[:, 0], 200, 2200)], axis=1) * 0.55  # ping-pong
            out += np.roll(tap, step_size * i, axis=0)
        return out


CHORDS = {
    "Am": ("A2", ["A3", "C4", "E4", "A4"]), "C": ("C3", ["G3", "C4", "E4", "G4"]), "F": ("F2", ["A3", "C4", "F4", "A4"]),
    "E": ("E2", ["G#3", "B3", "E4", "G#4"]), "Dm": ("D3", ["A3", "D4", "F4", "A4"]), "Bb": ("Bb2", ["Bb3", "D4", "F4", "Bb4"]),
    "G": ("G2", ["G3", "B3", "D4", "G4"]), "Em": ("E2", ["G3", "B3", "E4", "G4"]),
}


def heart(song, bar, beat, gain):
    x = sweep(130, 48, 0.2, 0.02) * env(int(0.2 * SR), 0.003, 0.06, 0.0)
    song.add(x, bar, beat, gain)


def clock(song, bar, beat, gain, high=True):
    f = 1900 if high else 1450
    x = np.sin(2 * np.pi * f * t_axis(0.05)) * env(int(0.05 * SR), 0.001, 0.007, 0.0)
    song.add(x, bar, beat, gain, 0.35 if high else -0.35, 0.25)


def shaker(song, bar, beat, gain):
    x = band(noise(0.07), 5000, 9000) * env(int(0.07 * SR), 0.004, 0.015, 0.0)
    song.add(x, bar, beat, gain, 0.2)


def bass_note(song, name, bar, beat, beats, gain):
    seconds = beats * song.beat * 0.92
    x = pulse(hz(name), seconds, 0.5, 420) + 0.5 * triangle(hz(name), seconds)
    song.add(x * env(len(x), 0.006, 0.16, 0.25, 0.04), bar, beat, gain)


def lead_note(song, name, bar, beat, beats, gain, duty=0.25):
    seconds = beats * song.beat * 0.95
    x = pulse(hz(name), seconds, duty, 2000, 0.005)
    song.add(x * env(len(x), 0.02, 0.5, 0.45, 0.12), bar, beat, gain, -0.1, 0.5)


def game_music():
    song = Song(0.6, 32)  # 100 BPM, 76.8 s
    bars = ("Am Am F E Am Am Dm E " "Am C F E Am C Dm E " "Am C F E Am C Dm E " "Dm Am Bb E Dm Am Bb E").split()
    for bar, chord in enumerate(bars):
        root, tones = CHORDS[chord]
        part = bar // 8
        quiet = bar == 31  # breath before the loop starts again
        for eighth in range(8):
            accent = eighth in (0, 3, 6)
            if quiet and eighth > 3:
                break
            name = root
            if eighth == 6 and bar % 2 == 1:
                name = tones[0]
            bass_note(song, name, bar, eighth / 2, 0.5, 0.40 if accent else 0.17)
        if not quiet:
            heart(song, bar, 0, 0.55)
            heart(song, bar, 0.5, 0.32)
            if part > 0:
                heart(song, bar, 2, 0.4)
                heart(song, bar, 2.5, 0.24)
        for beat in range(4):
            clock(song, bar, beat, 0.075 if beat else 0.1, beat % 2 == 0)
        if part >= 1 and not quiet:
            order = [0, 2, 1, 3, 2, 1, 3, 2] if part < 3 else [3, 2, 1, 0, 2, 3, 1, 2]
            for eighth in range(8):
                x = pulse(hz(tones[order[eighth]]) * (2 if part == 3 and eighth % 4 == 0 else 1), song.beat * 0.4, 0.125, 1700)
                song.add(x * env(len(x), 0.004, 0.07, 0.0), bar, eighth / 2 + 0.25 * (part == 3), 0.13 * rng.uniform(0.7, 1.0),
                         0.4 if eighth % 2 else -0.4, 0.45)
            for eighth in range(1, 8, 2):
                shaker(song, bar, eighth / 2, 0.022)
    tune = [(3, 2, 2, "E4"), (7, 0, 1, "B4"), (7, 1, 3, "G#4"),
            (11, 2, 2, "B4"), (15, 0, 2, "G#4"), (15, 2, 2, "B4"),
            (16, 0, 3, "E5"), (16, 3, 1, "D5"), (17, 0, 2, "C5"), (17, 2, 2, "G4"), (18, 0, 3, "A4"), (18, 3, 1, "C5"), (19, 0, 4, "B4"),
            (20, 0, 2, "E5"), (20, 2, 1, "A5"), (20, 3, 1, "G5"), (21, 0, 4, "E5"), (22, 0, 2, "F5"), (22, 2, 1, "D5"), (22, 3, 1, "A4"),
            (23, 0, 2, "G#4"), (23, 2, 2, "B4"),
            (24, 0, 4, "D5"), (26, 0, 3, "F5"), (26, 3, 1, "D5"), (27, 0, 4, "E5"),
            (28, 0, 2, "D5"), (28, 2, 2, "F5"), (29, 0, 2, "E5"), (29, 2, 2, "C5"), (30, 0, 2, "D5"), (30, 2, 2, "Bb4"), (31, 0, 3, "G#4")]
    for bar, beat, beats, name in tune:
        lead_note(song, name, bar, beat, beats, 0.17)
    return song.render()


def credits_music():
    song = Song(0.7, 24)  # 86 BPM, 67.2 s
    bars = ("C G Am F C G F G " "C Em Am F Dm G C G " "Am Em F C Dm F G G").split()
    for bar, chord in enumerate(bars):
        root, tones = CHORDS[chord]
        bass_note(song, root, bar, 0, 1.5, 0.4)
        bass_note(song, root, bar, 1.5, 0.5, 0.22)
        bass_note(song, tones[0], bar, 2.5, 1, 0.24)
        order = [0, 1, 2, 3, 2, 1, 2, 1]
        for eighth in range(8):
            x = pulse(hz(tones[order[eighth]]), song.beat * 0.6, 0.25, 1500)
            swing = 0.08 if eighth % 2 else 0.0
            song.add(x * env(len(x), 0.005, 0.12, 0.0), bar, eighth / 2 + swing, 0.17 * rng.uniform(0.75, 1.0), 0.4 if eighth % 2 else -0.4, 0.4)
            if bar >= 8 and eighth % 2:
                shaker(song, bar, eighth / 2 + swing, 0.03)
        if bar >= 4:
            heart(song, bar, 0, 0.4)
            heart(song, bar, 2, 0.3)
    tune = [(4, 0, 2, "E5"), (4, 2, 1, "D5"), (4, 3, 1, "C5"), (5, 0, 3, "D5"), (6, 0, 2, "C5"), (6, 2, 2, "A4"), (7, 0, 4, "B4"),
            (8, 0, 3, "E5"), (8, 3, 1, "D5"), (9, 0, 2, "B4"), (9, 2, 2, "G4"), (10, 0, 3, "A4"), (10, 3, 1, "C5"), (11, 0, 4, "A4"),
            (12, 0, 2, "F5"), (12, 2, 1, "E5"), (12, 3, 1, "D5"), (13, 0, 2, "D5"), (13, 2, 2, "B4"), (14, 0, 4, "C5"),
            (16, 0, 2, "E5"), (16, 2, 2, "A5"), (17, 0, 4, "G5"), (18, 0, 2, "F5"), (18, 2, 2, "A5"), (19, 0, 4, "G5"),
            (20, 0, 2, "F5"), (20, 2, 2, "D5"), (21, 0, 2, "C5"), (21, 2, 2, "A4"), (22, 0, 4, "B4"), (23, 0, 2, "D5")]
    for bar, beat, beats, name in tune:
        lead_note(song, name, bar, beat, beats, 0.17, 0.5)
    return song.render()


# --- output ------------------------------------------------------------------

def ffmpeg(args, data):
    return subprocess.run(["ffmpeg", "-hide_banner", "-y", *args], input=data, capture_output=True, check=True)


def loudness(x, short):
    """Highest momentary loudness for short sounds, integrated for music. LUFS."""
    x = np.atleast_2d(x.T).T
    if short:
        x = np.concatenate([np.zeros((SR, x.shape[1])), x, np.zeros((SR, x.shape[1]))])
    log = ffmpeg(["-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-", "-af",
                  "ebur128=framelog=info", "-f", "null", "-"], x.astype(np.float32).tobytes()).stderr.decode()
    if short:
        return max(float(v) for v in re.findall(r" M:\s*(-?[\d.]+)", log))
    return float(re.findall(r"I:\s*(-?[\d.]+) LUFS", log)[-1])


def finish(x, target, short):
    ceiling = 10 ** (-1.5 / 20)
    for _ in range(4):  # the limiter lowers the loudness a little, so go round again
        x = x * 10 ** ((target - loudness(x, short)) / 20)
        over = np.abs(x) > ceiling * 0.7
        if np.abs(x).max() > ceiling:
            knee = ceiling * 0.7
            x = np.where(over, np.sign(x) * (knee + (ceiling - knee) * np.tanh((np.abs(x) - knee) / (ceiling - knee))), x)
    return x


def save(name, x, quality):
    path = os.path.join(OUT, name + ".ogg")
    ffmpeg(["-f", "f32le", "-ar", str(SR), "-ac", str(1 if x.ndim == 1 else 2), "-i", "-", "-map_metadata", "-1",
            "-c:a", "libvorbis", "-q:a", str(quality), "-fflags", "+bitexact", path], x.astype(np.float32).tobytes())
    print(f"{name:22s} {len(x) / SR:6.2f} s  {loudness(x, not name.startswith('music')):6.1f} LUFS  peak {20 * np.log10(np.abs(x).max()):5.1f} dB  {os.path.getsize(path) / 1024:6.1f} KB")


if __name__ == "__main__":
    for sound, (samples, target) in SOUNDS.items():
        samples = np.concatenate([samples, np.zeros(64)])
        save("sfx/" + sound, finish(samples, target, True), 4)
    save("sfx/fuse_loop", finish(fuse_loop(), -27, False), 4)
    save("music/game", finish(game_music(), -21, False), 3)
    save("music/credits", finish(credits_music(), -20, False), 3)
