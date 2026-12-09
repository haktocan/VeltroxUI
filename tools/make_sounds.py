"""Generate VeltroxUI's built-in UI sounds (original, synthesized - no samples).

    python tools/make_sounds.py          # writes assets/sounds/*.ogg (needs numpy + ffmpeg with libvorbis)

Each sound is a few sine partials with short envelopes, normalized to -3 dBFS.
"""

import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")


def t_axis(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def env(t, attack=0.004, decay=0.2):
    a = np.clip(t / attack, 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay)


def tone(freq, seconds, decay, partials=((1, 1.0),), attack=0.004, glide_to=None):
    t = t_axis(seconds)
    if glide_to:
        f = freq * (glide_to / freq) ** (t / seconds)
        phase = 2 * np.pi * np.cumsum(f) / RATE
    else:
        phase = 2 * np.pi * freq * t
    sig = sum(amp * np.sin(phase * mult) for mult, amp in partials)
    return sig * env(t, attack, decay)


def place(total, parts):
    out = np.zeros(int(RATE * total))
    for start, sig in parts:
        i = int(RATE * start)
        n = min(len(sig), len(out) - i)
        out[i:i + n] += sig[:n]
    return out


BELL = ((1, 1.0), (2.0, 0.28), (3.01, 0.1), (4.2, 0.04))
WARM = ((1, 1.0), (2, 0.18), (3, 0.06))


def sounds():
    return {
        # soft single blip with a falling pitch
        "pop": tone(900, 0.12, 0.035, WARM, attack=0.002, glide_to=520),
        # two-note bell, rising
        "chime": place(0.75, [(0, tone(1318.5, 0.6, 0.2, BELL)), (0.09, tone(1975.5, 0.65, 0.24, BELL))]),
        # single bright bell
        "ding": tone(1568, 0.8, 0.3, BELL),
        # quick upward sweep
        "bubble": tone(420, 0.14, 0.05, WARM, attack=0.003, glide_to=1250),
        # gentle two-partial note
        "soft": tone(660, 0.4, 0.14, ((1, 1.0), (1.5, 0.35)), attack=0.012),
        # three-note major arpeggio
        "success": place(0.6, [
            (0.0, tone(1046.5, 0.3, 0.12, BELL)),
            (0.07, tone(1318.5, 0.3, 0.12, BELL)),
            (0.14, tone(1568.0, 0.45, 0.18, BELL)),
        ]),
        # double beep
        "warning": place(0.32, [(0, tone(880, 0.1, 0.05, WARM)), (0.13, tone(880, 0.16, 0.06, WARM))]),
        # two descending notes
        "error": place(0.42, [
            (0, tone(523.25, 0.16, 0.08, ((1, 1.0), (3, 0.22), (5, 0.08)))),
            (0.12, tone(392.0, 0.3, 0.11, ((1, 1.0), (3, 0.22), (5, 0.08)))),
        ]),
        # UI click and toggle ticks
        "click": tone(1500, 0.045, 0.012, ((1, 1.0), (2.3, 0.2)), attack=0.001),
        "toggle": place(0.09, [(0, tone(1100, 0.04, 0.01)), (0.035, tone(1650, 0.05, 0.012))]),
    }


def write_wav(path, sig):
    sig = sig / max(np.max(np.abs(sig)), 1e-9) * 0.707  # -3 dBFS
    fade = min(len(sig), int(RATE * 0.005))
    sig[-fade:] *= np.linspace(1, 0, fade)
    data = (sig * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


def main():
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for name, sig in sounds().items():
            wav = os.path.join(tmp, name + ".wav")
            write_wav(wav, sig)
            ogg = os.path.join(OUT, name + ".ogg")
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", ogg],
                check=True,
            )
            print(f"{name:8s} {os.path.getsize(ogg):6d} bytes")


if __name__ == "__main__":
    sys.exit(main())
