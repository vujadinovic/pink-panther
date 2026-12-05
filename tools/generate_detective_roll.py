#!/usr/bin/env python3
"""Builds Clouseau's roll (SPACE) animation for all 8 directions: assets/inspector_64/roll/<dir>/0..15.png

His idle sprite of that direction is split into the hat and the body. The body is tucked (squashed into a
ball, so no corner leaves the 64 px frame while it turns) and tumbles once in the roll direction: clockwise
when rolling right, counter-clockwise when rolling left, straight up/down rolls clockwise. The hat does not
tumble: it pops off his head, floats up with a little wobble, trails behind him and lands back on his head
in the last frame (a Pink Panther style gag). Rotation is RotSprite-style (no blur, no new colors) and every
frame stands on the feet row.
  16 frames, 22.5 degrees per frame (= one full turn per roll)
Run from the project folder:   python3 tools/generate_detective_roll.py
(SHEET=/some/path.png also saves a contact sheet of all frames.)
"""
import math
import os
from PIL import Image
from convert_walk_gifs import DIRS
from generate_roll_frames import rotate

SRC = "assets/inspector_64"
OUT = "assets/inspector_64/roll"
SIZE = 64
FRAMES = 16
TUCK = (0.86, 0.7)  # width and height of the body kept
HAT_LIFT = 13  # px the hat floats up at the middle of the roll
HAT_LAG = 5  # px the hat trails behind at the middle of the roll (side rolls)
HAT_WOBBLE = 14.0  # degrees the hat tilts back and forth


def split_hat(idle):
    """(hat, body): the rows down to the hat brim (its widest row near the top), and the rest."""
    left, top, right, bottom = idle.getbbox()
    px = idle.load()
    best_row, best_width = top, 0
    for y in range(top, top + (bottom - top) * 2 // 5):
        xs = [x for x in range(left, right) if px[x, y][3] > 0]
        width = (xs[-1] - xs[0]) if xs else 0
        if width >= best_width:
            best_row, best_width = y, width
    cut = best_row + 2  # keep the brim's dark outline row with the hat
    hat = idle.crop((left, top, right, cut))
    hat = hat.crop(hat.getbbox())
    body = idle.crop((left, cut, right, bottom))
    body = body.crop(body.getbbox())
    return hat, body


def tuck(body):
    """The hatless body, squashed and centered in an empty frame."""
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


def tilted(hat, degrees):
    """The hat turned a little around its center, on a padded canvas."""
    pad = 6
    canvas = Image.new("RGBA", (hat.width + pad * 2, hat.height + pad * 2), (0, 0, 0, 0))
    canvas.paste(hat, (pad, pad), hat)
    turned = rotate(canvas, degrees, (canvas.width // 2, canvas.height // 2))
    return turned, pad


def build(d):
    name = d.replace("-", "_")
    hat, body = split_hat(Image.open(f"{SRC}/{name}.png").convert("RGBA"))
    pose = tuck(body)
    sign = -1 if "west" in name else 1
    side = 0 if name in ("north", "south") else sign
    # Where the hat sits on his head: on top of the upright tucked body.
    rest = ground(pose)
    rest_top = rest.getbbox()[1]
    head_x = (SIZE - hat.width) // 2
    frames = []
    for i in range(FRAMES):
        t = i / (FRAMES - 1)
        frame = ground(rotate(pose, sign * 360.0 / FRAMES * i, (SIZE // 2, SIZE // 2)))
        arc = math.sin(math.pi * t)
        turned, pad = tilted(hat, sign * HAT_WOBBLE * math.sin(2.0 * math.pi * t))
        x = head_x - round(side * HAT_LAG * arc) - pad
        y = rest_top - hat.height + 1 - round(HAT_LIFT * arc) - pad
        out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        out.alpha_composite(frame)
        layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        layer.paste(turned, (x, y), turned)
        out.alpha_composite(layer)
        frames.append(out)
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
