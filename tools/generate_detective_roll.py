#!/usr/bin/env python3
"""Builds Clouseau's roll (SPACE) animation for all 8 directions: assets/inspector_64/roll/<dir>/0..15.png

His idle sprite of that direction is tucked (squashed, so no corner leaves the 64 px frame while it turns)
and tumbles once in the roll direction: clockwise when rolling right, counter-clockwise when rolling left,
straight up/down rolls clockwise. Rotation is RotSprite-style (no blur, no new colors) and every frame
stands on the feet row.
  16 frames, 22.5 degrees per frame (= one full turn per roll)
Run from the project folder:   python3 tools/generate_detective_roll.py
"""
import os
from PIL import Image
from convert_walk_gifs import DIRS
from generate_roll_frames import rotate

SRC = "assets/inspector_64"
OUT = "assets/inspector_64/roll"
SIZE = 64
FRAMES = 16
TUCK = (0.8, 0.68)  # width and height kept


def tuck(idle):
    """The standing figure, squashed and centered in an empty frame."""
    body = idle.crop(idle.getbbox())
    size = (round(body.width * TUCK[0]), round(body.height * TUCK[1]))
    body = body.resize(size, Image.NEAREST)
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    canvas.paste(body, ((SIZE - body.width) // 2, (SIZE - body.height) // 2), body)
    return canvas


def ground(img):
    """Center horizontally and put the lowest pixel on the feet row (the bottom one)."""
    body = img.crop(img.getbbox())
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    canvas.paste(body, ((SIZE - body.width) // 2, SIZE - body.height), body)
    return canvas


def build(d):
    name = d.replace("-", "_")
    pose = tuck(Image.open(f"{SRC}/{name}.png").convert("RGBA"))
    sign = -1 if "west" in name else 1
    frames = [ground(rotate(pose, sign * 360.0 / FRAMES * i, (SIZE // 2, SIZE // 2))) for i in range(FRAMES)]
    os.makedirs(f"{OUT}/{name}", exist_ok=True)
    for i, frame in enumerate(frames):
        frame.save(f"{OUT}/{name}/{i}.png")
    return frames


def main():
    sheet = Image.new("RGBA", (FRAMES * SIZE, len(DIRS) * SIZE), (60, 60, 60, 255))
    for row, d in enumerate(DIRS):
        for column, frame in enumerate(build(d)):
            sheet.paste(frame, (column * SIZE, row * SIZE), frame)
    if os.environ.get("SHEET"):
        sheet.save(os.environ["SHEET"])
    print("saved", OUT)


if __name__ == "__main__":
    main()
