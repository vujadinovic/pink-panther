#!/usr/bin/env python3
"""Builds a subtle breathing frame for standing still (so he never freezes like a statue):
assets/player_64/idle_b/<dir>.png   (panther)   and   assets/inspector_64/idle_b/<dir>.png   (detective)

The breath frame is the idle sprite with everything above the hips moved 1 px down (32 px art, so 2 px
in the 64x64 frame): the chest and head dip a little while the feet stay put. The game alternates the
idle frame and this one slowly (see `idle_pattern` / `idle_fps` in the visual scripts).
Run from the project folder:   python3 tools/generate_idle_breath.py
"""
import os
from PIL import Image
from convert_walk_gifs import DIRS, epx


def breathe(src):
    l, t, r, b = src.getbbox()
    hip = t + int((b - t) * 0.58)
    out = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    out.paste(src.crop((0, hip, 32, 32)), (0, hip))             # hips and legs stay
    upper = src.crop((0, t, 32, hip))
    out.paste(upper, (0, t + 1), upper)                         # chest and head 1 px lower
    return out


def main():
    for d in DIRS:
        name = d.replace("-", "_")
        player = Image.open(f"assets/player/idle/{name}.png").convert("RGBA")
        det = Image.open(f"likovi/detektiv/{d}.png").convert("RGBA")
        for folder, src in (("assets/player_64/idle_b", player), ("assets/inspector_64/idle_b", det)):
            os.makedirs(folder, exist_ok=True)
            epx(breathe(src)).save(f"{folder}/{name}.png")
    print("saved idle_b frames")


if __name__ == "__main__":
    main()
