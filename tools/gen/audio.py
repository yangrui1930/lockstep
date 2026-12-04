#!/usr/bin/env python3
"""Generates every sound effect and the music loop for Lockstep.

Only the Python standard library is used (wave + math + random): square,
triangle and sine oscillators, noise, pitch sweeps, volume envelopes, a one-pole
low-pass filter and a feedback delay. Output is deterministic (fixed seeds).

  python3 tools/gen/audio.py          # writes assets/audio/sfx/*.wav and assets/audio/music/loop.wav
"""
import math
import os
import random
import struct
import wave

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "assets", "audio", "music")
SFX_RATE = 44100
MUSIC_RATE = 22050


# ---------------------------------------------------------------- building blocks

def osc(kind, phase, duty=0.5):
    """One sample of a waveform at `phase` (cycles, any real number)."""
    p = phase % 1.0
    if kind == "square":
        # Centered: a pulse with duty != 0.5 would otherwise carry a DC offset.
        return (1.0 if p < duty else -1.0) - (2.0 * duty - 1.0)
    if kind == "triangle":
        return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p
    if kind == "saw":
        return 2.0 * p - 1.0
    return math.sin(2.0 * math.pi * p)


def tone(dur, f0, f1=None, kind="square", duty=0.5, vol=1.0, attack=0.004, decay=None,
         rate=SFX_RATE, vibrato=0.0, vib_rate=6.0, curve="exp"):
    """A tone sweeping from f0 to f1 with an attack and an exponential (or linear) decay."""
    f1 = f0 if f1 is None else f1
    n = int(dur * rate)
    out = [0.0] * n
    phase = 0.0
    decay = dur if decay is None else decay
    for i in range(n):
        t = i / rate
        k = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** k if curve == "exp" else f0 + (f1 - f0) * k
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2 * math.pi * vib_rate * t)
        phase += f / rate
        env = min(1.0, t / attack) if attack > 0 else 1.0
        env *= math.exp(-4.0 * t / decay)
        out[i] = osc(kind, phase, duty) * env * vol
    return out


def noise(dur, vol=1.0, attack=0.002, decay=None, seed=1, rate=SFX_RATE):
    rng = random.Random(seed)
    n = int(dur * rate)
    decay = dur if decay is None else decay
    out = []
    for i in range(n):
        t = i / rate
        env = min(1.0, t / attack) * math.exp(-4.0 * t / decay)
        out.append(rng.uniform(-1.0, 1.0) * env * vol)
    return out


def lowpass(sig, cutoff, rate=SFX_RATE):
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff / rate)
    y = 0.0
    out = []
    for x in sig:
        y += a * (x - y)
        out.append(y)
    return out


def highpass(sig, cutoff, rate=SFX_RATE):
    low = lowpass(sig, cutoff, rate)
    return [x - l for x, l in zip(sig, low)]


def mix(*parts, offsets=None):
    """Sum signals; offsets (seconds) place each part in time."""
    offsets = offsets or [0.0] * len(parts)
    rate = SFX_RATE
    length = max(int(o * rate) + len(p) for p, o in zip(parts, offsets))
    out = [0.0] * length
    for p, o in zip(parts, offsets):
        start = int(o * rate)
        for i, x in enumerate(p):
            out[start + i] += x
    return out


def seq(notes, kind="square", duty=0.5, vol=0.5, step=0.06, length=None):
    """Plays frequencies one after another (an arpeggio)."""
    parts, offs = [], []
    for k, f in enumerate(notes):
        parts.append(tone(length or step * 1.6, f, kind=kind, duty=duty, vol=vol, decay=step * 2.2))
        offs.append(k * step)
    return mix(*parts, offsets=offs)


def normalize(sig, peak=0.85):
    m = max(1e-9, max(abs(x) for x in sig))
    return [x / m * peak for x in sig]


def loudness(sig, rms_db=-15.0, peak_limit=0.9):
    """Scales to a target RMS level, but never past the peak limit."""
    mean = sum(sig) / len(sig)
    sig = [x - mean for x in sig]
    rms = math.sqrt(sum(x * x for x in sig) / len(sig))
    gain = 10 ** (rms_db / 20) / max(rms, 1e-9)
    peak = max(abs(x) for x in sig) * gain
    if peak > peak_limit:
        gain *= peak_limit / peak
    return [x * gain for x in sig]


def fade_tail(sig, ms=8, rate=SFX_RATE):
    n = min(len(sig), int(rate * ms / 1000))
    for i in range(n):
        sig[-1 - i] *= i / n
    return sig


def write_wav(path, sig, rate):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        frames = bytearray()
        for x in sig:
            x = max(-1.0, min(1.0, x))
            frames += struct.pack("<h", int(x * 32767))
        w.writeframes(bytes(frames))


def note(name):
    """'A4' -> Hz."""
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[pitch] + (octave - 4) * 12) / 12)


# ---------------------------------------------------------------- sound effects

def sfx():
    s = {}
    s["move"] = mix(lowpass(tone(0.07, 380, 520, "square", 0.5, 0.5, decay=0.05), 3500),
                    lowpass(noise(0.02, 0.15, decay=0.015, seed=2), 6000))
    s["bump"] = mix(tone(0.10, 150, 70, "sine", vol=0.9, decay=0.07),
                    lowpass(noise(0.05, 0.4, decay=0.03, seed=3), 900))
    s["undo"] = lowpass(tone(0.08, 560, 360, "square", 0.25, 0.4, decay=0.06), 3000)
    s["restart"] = mix(lowpass(tone(0.24, 700, 140, "square", 0.5, 0.45, decay=0.2), 2500),
                       lowpass(noise(0.22, 0.25, attack=0.05, decay=0.2, seed=4), 1800))
    s["fall"] = lowpass(tone(0.38, 760, 80, "triangle", vol=0.9, decay=0.38, vibrato=0.04, vib_rate=18), 4000)
    s["respawn"] = seq([note("C5"), note("E5"), note("G5")], "square", 0.25, 0.35, step=0.045)
    s["swap"] = mix(lowpass(tone(0.16, 300, 1100, "square", 0.5, 0.35, decay=0.14), 5000),
                    lowpass(tone(0.16, 1100, 300, "square", 0.25, 0.3, decay=0.14), 5000))
    s["plate"] = mix(highpass(noise(0.02, 0.6, decay=0.012, seed=5), 2000),
                     tone(0.03, 1400, 1200, "sine", vol=0.4, decay=0.02))
    s["door_open"] = mix(lowpass(tone(0.17, 330, 520, "triangle", vol=0.7, decay=0.15), 3000),
                         lowpass(noise(0.15, 0.25, attack=0.03, decay=0.12, seed=6), 2500))
    s["door_close"] = mix(lowpass(tone(0.14, 500, 300, "triangle", vol=0.7, decay=0.1), 3000),
                          tone(0.08, 120, 70, "sine", vol=0.6, decay=0.06), offsets=[0.0, 0.05])
    buzz = mix(tone(0.28, 110, kind="square", vol=0.4, decay=0.3), tone(0.28, 116.5, kind="square", vol=0.4, decay=0.3))
    stutter = [x * (1.0 if (i // int(SFX_RATE * 0.035)) % 2 == 0 else 0.35) for i, x in enumerate(buzz)]
    s["fail"] = lowpass(stutter, 1600)
    s["win"] = mix(seq([note("C5"), note("E5"), note("G5"), note("C6")], "square", 0.25, 0.32, step=0.075, length=0.35),
                   tone(0.6, note("C3"), kind="triangle", vol=0.6, decay=0.5),
                   lowpass(seq([note("G6"), note("C7"), note("E7")], "sine", vol=0.15, step=0.05), 8000),
                   offsets=[0.0, 0.0, 0.3])
    s["ui_move"] = tone(0.035, 900, 950, "square", 0.25, 0.25, decay=0.025)
    s["ui_select"] = seq([660, 990], "square", 0.25, 0.3, step=0.06)
    s["ui_back"] = seq([660, 440], "square", 0.25, 0.3, step=0.06)
    quiet = {"ui_move": -19.0, "plate": -19.0, "move": -16.0, "undo": -17.0}
    return {k: fade_tail(loudness(v, quiet.get(k, -15.0))) for k, v in s.items()}


# ---------------------------------------------------------------- music

BPM = 84
BEAT = 60.0 / BPM
# vi - IV - I - V in C major, two bars each, then a variation.
CHORDS = [
    ("A2", ["A3", "C4", "E4", "G4"]),
    ("F2", ["F3", "A3", "C4", "E4"]),
    ("C3", ["C4", "E4", "G4", "B4"]),
    ("G2", ["G3", "B3", "D4", "E4"]),
    ("A2", ["A3", "C4", "E4", "G4"]),
    ("F2", ["F3", "A3", "C4", "E4"]),
    ("D3", ["D4", "F4", "A4", "C5"]),
    ("E2", ["E3", "G#3", "B3", "D4"]),
]
# Lead melody per two-bar chord: (beat offset within the 8 beats, note, beats).
MELODY = [
    [(0, "E5", 1.5), (1.5, "D5", 0.5), (2, "C5", 2), (4, "E5", 1), (5, "G5", 1), (6, "A5", 2)],
    [(0, "A5", 1.5), (1.5, "G5", 0.5), (2, "E5", 2), (4, "C5", 1), (5, "E5", 1), (6, "F5", 2)],
    [(0, "G5", 1.5), (1.5, "E5", 0.5), (2, "D5", 1), (3, "C5", 1), (4, "E5", 2), (6, "G5", 2)],
    [(0, "D5", 2), (2, "B4", 1), (3, "D5", 1), (4, "G5", 3), (7, "F5", 1)],
    [(0, "E5", 1.5), (1.5, "D5", 0.5), (2, "C5", 2), (4, "E5", 1), (5, "A5", 1), (6, "C6", 2)],
    [(0, "C6", 1.5), (1.5, "A5", 0.5), (2, "F5", 2), (4, "A5", 1), (5, "G5", 1), (6, "F5", 2)],
    [(0, "F5", 1.5), (1.5, "E5", 0.5), (2, "D5", 2), (4, "A4", 1), (5, "C5", 1), (6, "D5", 2)],
    [(0, "E5", 2), (2, "D5", 1), (3, "B4", 1), (4, "G#4", 3), (7, "B4", 1)],
]


def add(buf, start, sig):
    """Adds sig into the looping buffer; anything past the end wraps to the start."""
    n = len(buf)
    for i, x in enumerate(sig):
        buf[(start + i) % n] += x


def music():
    rate = MUSIC_RATE
    bars = len(CHORDS) * 2
    total = int(bars * 4 * BEAT * rate)
    bass = [0.0] * total
    arp = [0.0] * total
    pad = [0.0] * total
    lead = [0.0] * total
    hats = [0.0] * total
    for c, (root, chord) in enumerate(CHORDS):
        base = c * 8 * BEAT
        # Bass: root on every beat, octave jump on the off-beats of beats 2 and 4.
        for beat in range(8):
            f = note(root) * (2 if beat % 2 == 1 else 1)
            add(bass, int((base + beat * BEAT) * rate),
                tone(BEAT * 0.9, f, kind="triangle", vol=0.55, attack=0.005, decay=BEAT * 1.2, rate=rate))
        # Arpeggio: chord tones in 16th notes, thin pulse.
        for k in range(32):
            f = note(chord[[0, 1, 2, 3, 2, 1][k % 6]]) * 2
            add(arp, int((base + k * BEAT / 4) * rate),
                tone(BEAT / 4 * 0.9, f, kind="square", duty=0.125, vol=0.12, attack=0.002, decay=BEAT / 4, rate=rate))
        # Pad: detuned saws, slow swell over the two bars.
        dur = 8 * BEAT
        for f_name in chord[:3]:
            f = note(f_name)
            for det in (0.997, 1.003):
                sig = tone(dur, f * det, kind="saw", vol=0.05, attack=dur * 0.4, decay=dur * 3, rate=rate)
                add(pad, int(base * rate), sig)
        # Hats: off-beat eighths.
        for k in range(8):
            add(hats, int((base + (k + 0.5) * BEAT) * rate),
                highpass(noise(0.03, 0.12, decay=0.02, seed=100 + c * 8 + k, rate=rate), 5000, rate))
        for off, name, beats in MELODY[c]:
            add(lead, int((base + off * BEAT) * rate),
                tone(beats * BEAT * 0.95, note(name), kind="square", duty=0.25, vol=0.16, attack=0.01,
                     decay=beats * BEAT * 1.5, rate=rate, vibrato=0.004, vib_rate=5.5))
    pad = lowpass(pad, 1200, rate)
    arp = lowpass(arp, 3500, rate)
    lead = lowpass(lead, 3000, rate)
    # Feedback delay (dotted eighth) on arp and lead. Indexing is circular and each
    # pass adds one more echo generation, so echoes past the end land on the start.
    delay = int(BEAT * 0.75 * rate)
    wet = [a + l for a, l in zip(arp, lead)]
    echo = list(wet)
    for _ in range(4):
        echo = [wet[j] + 0.35 * echo[(j - delay) % total] for j in range(total)]
    out = [b + p + h + e * 0.9 for b, p, h, e in zip(bass, pad, hats, echo)]
    mean = sum(out) / len(out)
    return normalize([x - mean for x in out], 0.7)


def main():
    for name, sig in sfx().items():
        write_wav(os.path.join(SFX_DIR, name + ".wav"), sig, SFX_RATE)
        print(f"sfx/{name}.wav  {len(sig) / SFX_RATE:.2f}s")
    m = music()
    write_wav(os.path.join(MUSIC_DIR, "loop.wav"), m, MUSIC_RATE)
    print(f"music/loop.wav  {len(m) / MUSIC_RATE:.1f}s at {MUSIC_RATE} Hz")


if __name__ == "__main__":
    main()
