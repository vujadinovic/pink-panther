#!/usr/bin/env python3
"""Builds the detective's walk cycle (8 frames per direction): assets/inspector_64/walk/<dir>/0..7.png

Made from his static sprite of that direction (likovi/detektiv/<dir>.png, 32x32) with plain pixel
shifting (no blur): the feet (bottom rows) are split in a left and a right half that step in turns,
the coat hem sways with the stride, and the whole body rises 1 px on the passing frames.
Frames 0 and 4 are the contact poses (feet furthest apart), 2 and 6 the passing poses.
Then Scale2x to 64x64 like the other sprites.
Run from the project folder:   python3 tools/generate_detective_walk.py
"""
import math, os
from PIL import Image
from convert_walk_gifs import DIRS, epx

OUT = "assets/inspector_64/walk"
FRAMES = 8
FOOT_ROWS = 4   # shoes + trouser bottoms
HEM_ROWS = 4    # coat hem above them
BOB = [0, 0, -1, 0, 0, 0, -1, 0]


def pose(src, k, side):
    l, t, r, b = src.getbbox()
    cx = (l + r) // 2
    s = math.cos(2 * math.pi * k / FRAMES)  # +1 / -1 = contact poses, 0 = passing
    bob = BOB[k]
    out = Image.new("RGBA", (32, 32), (0, 0, 0, 0))

    def put(box, dx, dy):
        piece = src.crop(box)
        out.paste(piece, (box[0] + dx, box[1] + dy), piece)

    # Upper body + head: bob only.
    put((0, 0, 32, b - FOOT_ROWS - HEM_ROWS), 0, bob)
    # Coat hem sways against the stride (side views only).
    put((0, b - FOOT_ROWS - HEM_ROWS, 32, b - FOOT_ROWS), round(-s) if side else 0, bob)
    # Feet: left and right half step in turns.
    fy0, fy1 = b - FOOT_ROWS, b
    if side:
        stride = round(2 * s)
        lift_l = -1 if k in (1, 2, 3) else 0
        lift_r = -1 if k in (5, 6, 7) else 0
        put((0, fy0, cx, fy1), -stride, lift_l)
        put((cx, fy0, 32, fy1), stride, lift_r)
    else:
        lift_l = -1 if k in (1, 2, 3) else 0
        lift_r = -1 if k in (5, 6, 7) else 0
        put((0, fy0, cx, fy1), 0, lift_l)
        put((cx, fy0, 32, fy1), 0, lift_r)
    return out


def build(d):
    name = d.replace("-", "_")
    src = Image.open(f"likovi/detektiv/{d}.png").convert("RGBA")
    side = name not in ("south", "north")
    frames = [pose(src, k, side) for k in range(FRAMES)]
    os.makedirs(f"{OUT}/{name}", exist_ok=True)
    for i, f in enumerate(frames):
        epx(f).save(f"{OUT}/{name}/{i}.png")
    return frames


def main():
    sheet = Image.new("RGBA", (FRAMES * 64, 8 * 64), (60, 60, 60, 255))
    for r, d in enumerate(DIRS):
        for c, f in enumerate(build(d)):
            e = epx(f)
            sheet.paste(e, (c * 64, r * 64), e)
    if os.environ.get("SHEET"):
        sheet.save(os.environ["SHEET"])
    print("saved", OUT)


if __name__ == "__main__":
    main()
