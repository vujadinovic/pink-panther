#!/usr/bin/env python3
"""Converts the walking GIFs (art_source/walkinganimacije/*.gif, 9 frames each, 8 directions)
into 64x64 frames: assets/player_64/walk/<dir>/<n>.png  (n = 0..8).

Each frame is cropped with ONE fixed window per GIF (the union of all its frames, so the walk
bob is kept), placed in a 32x32 canvas with the feet on row 30 (like the static sprites), and
upscaled 2x with Scale2x/EPX (smooth diagonals, no blur, no new colors).
Run from the project folder:   python3 tools/convert_walk_gifs.py
"""
import glob, os
from PIL import Image, ImageSequence

SRC = "art_source/walkinganimacije"
OUT = "assets/player_64/walk"
DIRS = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]


def epx(img):
    w, h = img.size
    src = img.load()
    out = Image.new("RGBA", (w * 2, h * 2))
    dst = out.load()
    g = lambda x, y: src[min(max(x, 0), w - 1), min(max(y, 0), h - 1)]
    for y in range(h):
        for x in range(w):
            p = g(x, y); a = g(x, y - 1); b = g(x + 1, y); c = g(x - 1, y); d = g(x, y + 1)
            e0 = e1 = e2 = e3 = p
            if c == a and c != d and a != b: e0 = a
            if a == b and a != c and b != d: e1 = b
            if d == c and d != b and c != a: e2 = c
            if b == d and b != a and d != c: e3 = d
            dst[2*x, 2*y] = e0; dst[2*x+1, 2*y] = e1; dst[2*x, 2*y+1] = e2; dst[2*x+1, 2*y+1] = e3
    return out


def load_walk32(d):
    """The 9 walk frames of direction d ('south-east' style name) as 32x32 RGBA canvases (before upscaling)."""
    files = glob.glob(f"{SRC}/*_{d}.gif")
    assert len(files) == 1, (d, files)
    frames = [f.convert("RGBA") for f in ImageSequence.Iterator(Image.open(files[0]))]
    boxes = [f.getbbox() for f in frames]
    l = min(b[0] for b in boxes); t = min(b[1] for b in boxes)
    r = max(b[2] for b in boxes); b_ = max(b[3] for b in boxes)
    w, h = r - l, b_ - t
    assert w <= 32 and h <= 32, (d, w, h)
    ox = (32 - w) // 2          # centered horizontally
    oy = max(0, 31 - h)         # feet on row 30 (row 31 if the bob makes it 32 tall)
    out = []
    for f in frames:
        canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        canvas.paste(f.crop((l, t, r, b_)), (ox, oy))
        out.append(canvas)
    return out


def main():
    for d in DIRS:
        frames = load_walk32(d)
        os.makedirs(f"{OUT}/{d.replace('-', '_')}", exist_ok=True)
        for i, canvas in enumerate(frames):
            epx(canvas).save(f"{OUT}/{d.replace('-', '_')}/{i}.png")
        print(d, len(frames), "frames")


if __name__ == "__main__":
    main()
