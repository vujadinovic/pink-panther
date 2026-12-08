#!/usr/bin/env python3
"""Generate the UI theme's small textures and the UI sounds (our own work, CC0; no outside assets).

    python3 tools/generate_ui_assets.py      (then: godot --headless --import)

Textures (assets/ui/theme/): the slider grabber, the toggle switch (on / off), the check box
(on / off), a chevron for the map arrows. Drawn at 2x and scaled down for smooth edges. Colors match
scripts/ui/theme/ui_palette.gd (keep them in step).
Sounds (assets/audio/ui/): hover (a soft tick), confirm (a rising two-note pluck), back (falling),
error (a low double buzz). Plucked triangle waves with a fast decay, mono 44.1 kHz 16 bit.
"""
import math
import os
import struct
import wave

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "ui", "theme")
SFX_DIR = os.path.join(ROOT, "assets", "audio", "ui")

INK = (0x2A, 0x15, 0x30, 255)
PAPER = (0xFF, 0xFB, 0xFD, 255)
PAPER_2 = (0xFB, 0xE1, 0xEC, 255)
PINK = (0xFF, 0x3D, 0x96, 255)
LINE = (0xE7, 0xC6, 0xD5, 255)
SS = 4  # supersampling


def _canvas(w, h):
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _save(img, w, h, name):
    img.resize((w, h), Image.LANCZOS).save(os.path.join(TEX_DIR, name))


def grabber(name, fill):
    w = h = 44
    img, d = _canvas(w, h)
    s = SS
    d.ellipse((4 * s, 8 * s, 42 * s, 44 * s - 1), fill=INK)  # hard shadow
    d.ellipse((2 * s, 2 * s, 38 * s, 38 * s), fill=INK)
    d.ellipse((6 * s, 6 * s, 34 * s, 34 * s), fill=fill)
    _save(img, w, h, name)


def toggle(name, on):
    w, h = 88, 48
    img, d = _canvas(w, h)
    s = SS
    d.rounded_rectangle((0, 0, 84 * s, 44 * s), radius=22 * s, fill=INK)
    d.rounded_rectangle((4 * s, 4 * s, 80 * s, 40 * s), radius=18 * s, fill=PINK if on else PAPER_2)
    cx = 62 if on else 22
    d.ellipse(((cx - 16) * s, 6 * s, (cx + 16) * s, 38 * s), fill=INK)
    d.ellipse(((cx - 12) * s, 10 * s, (cx + 12) * s, 34 * s), fill=PAPER)
    _save(img, w, h, name)


def check(name, on):
    w = h = 44
    img, d = _canvas(w, h)
    s = SS
    d.rounded_rectangle((0, 0, 40 * s, 40 * s), radius=10 * s, fill=INK)
    d.rounded_rectangle((4 * s, 4 * s, 36 * s, 36 * s), radius=7 * s, fill=PINK if on else PAPER)
    if on:
        d.line([(11 * s, 21 * s), (18 * s, 28 * s), (30 * s, 12 * s)], fill=PAPER, width=5 * s, joint="curve")
    _save(img, w, h, name)


def chevron(name, color, flip):
    w = h = 32
    img, d = _canvas(w, h)
    s = SS
    pts = [(10 * s, 4 * s), (24 * s, 16 * s), (10 * s, 28 * s)]
    if flip:
        pts = [((32 * s) - x, y) for x, y in pts]
    d.line(pts, fill=color, width=6 * s, joint="curve")
    _save(img, w, h, name)


# --- Sounds -----------------------------------------------------------------------------------
RATE = 44100


def _tri(phase):
    p = phase % 1.0
    return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p


def pluck(notes, dur_each, decay, gain=0.5, gap=0.0):
    out = []
    for freq in notes:
        n = int(RATE * dur_each)
        for i in range(n):
            t = i / RATE
            env = math.exp(-t * decay) * min(1.0, i / (RATE * 0.002))  # 2 ms attack, no click
            out.append(gain * env * (0.75 * _tri(freq * t) + 0.25 * math.sin(2 * math.pi * freq * 2 * t)))
        out.extend([0.0] * int(RATE * gap))
    tail = int(RATE * 0.01)
    for i in range(tail):  # fade the end to silence
        if out:
            out[-tail + i] *= 1.0 - i / tail
    return out


def write_wav(name, samples):
    path = os.path.join(SFX_DIR, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, x)) * 32000)) for x in samples))


def main():
    os.makedirs(TEX_DIR, exist_ok=True)
    os.makedirs(SFX_DIR, exist_ok=True)
    grabber("grabber.png", PINK)
    grabber("grabber_hover.png", (0xFF, 0x63, 0xAD, 255))
    grabber("grabber_disabled.png", LINE)
    toggle("toggle_on.png", True)
    toggle("toggle_off.png", False)
    check("check_on.png", True)
    check("check_off.png", False)
    chevron("arrow_right.png", PAPER, False)
    chevron("arrow_left.png", PAPER, True)
    write_wav("hover.wav", pluck([1760.0], 0.035, 120.0, gain=0.25))
    write_wav("confirm.wav", pluck([784.0, 1175.0], 0.07, 38.0, gain=0.45))
    write_wav("back.wav", pluck([880.0, 587.0], 0.07, 38.0, gain=0.4))
    write_wav("error.wav", pluck([196.0, 185.0], 0.09, 18.0, gain=0.5, gap=0.02))
    print("UI assets written to", TEX_DIR, "and", SFX_DIR)


if __name__ == "__main__":
    main()
