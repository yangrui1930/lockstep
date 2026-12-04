#!/usr/bin/env python3
"""Checks the generated audio without listening to it (the agent can't hear).

For every WAV in assets/audio: duration, peak, RMS, clipping, DC offset, and for
the music loop the jump between its last and first sample (a click at the loop
seam). Also renders one spectrogram PNG per sound into tmp/audio/ so pitch
sweeps, noise bursts and envelopes can be inspected as images.

  python3 tools/gen/audio_report.py
"""
import cmath
import math
import os
import struct
import wave
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "tmp", "audio")


def read(path):
    with wave.open(path, "rb") as w:
        rate = w.getframerate()
        raw = w.readframes(w.getnframes())
    sig = [x / 32768.0 for x in struct.unpack("<%dh" % (len(raw) // 2), raw)]
    return sig, rate


def fft(x):
    n = len(x)
    if n == 1:
        return x
    even, odd = fft(x[0::2]), fft(x[1::2])
    t = [cmath.exp(-2j * math.pi * k / n) * odd[k] for k in range(n // 2)]
    return [even[k] + t[k] for k in range(n // 2)] + [even[k] - t[k] for k in range(n // 2)]


def spectrogram_png(sig, rate, path, size=512, max_hz=8000):
    hop = max(64, len(sig) // 400)
    win = [0.5 - 0.5 * math.cos(2 * math.pi * i / size) for i in range(size)]
    bins = int(max_hz / (rate / size))
    cols = []
    for start in range(0, max(1, len(sig) - size), hop):
        frame = [sig[start + i] * win[i] for i in range(size)]
        spec = fft(frame)
        cols.append([20 * math.log10(abs(spec[k]) + 1e-6) for k in range(bins)])
    if not cols:
        return
    height = bins
    width = len(cols)
    rows = []
    for y in range(height):
        k = height - 1 - y
        row = bytearray([0])
        for c in cols:
            v = max(0.0, min(1.0, (c[k] + 60) / 70))
            row += bytes([int(255 * v ** 0.8), int(255 * v), int(255 * min(1.0, v * 1.6))])
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def main():
    os.makedirs(OUT, exist_ok=True)
    problems = 0
    for sub in ("sfx", "music"):
        folder = os.path.join(ROOT, "assets", "audio", sub)
        for name in sorted(os.listdir(folder)):
            if not name.endswith(".wav"):
                continue
            sig, rate = read(os.path.join(folder, name))
            peak = max(abs(x) for x in sig)
            rms = math.sqrt(sum(x * x for x in sig) / len(sig))
            dc = sum(sig) / len(sig)
            clipped = sum(1 for x in sig if abs(x) >= 0.999)
            line = f"{sub}/{name:16} {len(sig) / rate:6.2f}s  peak {peak:.2f}  rms {20 * math.log10(rms + 1e-9):6.1f} dBFS  dc {dc:+.4f}"
            if clipped:
                line += f"  CLIPPED x{clipped}"
                problems += 1
            if abs(dc) > 0.02:
                line += "  DC OFFSET"
                problems += 1
            if sub == "music":
                seam = abs(sig[-1] - sig[0])
                line += f"  loop seam jump {seam:.4f}"
                if seam > 0.05:
                    line += "  CLICK AT SEAM"
                    problems += 1
                spectrogram_png(sig[: rate * 12], rate, os.path.join(OUT, name.replace(".wav", ".png")), size=1024, max_hz=4000)
            else:
                spectrogram_png(sig, rate, os.path.join(OUT, name.replace(".wav", ".png")))
            print(line)
    print(f"spectrograms in {OUT}")
    print(f"{problems} problems")


if __name__ == "__main__":
    main()
