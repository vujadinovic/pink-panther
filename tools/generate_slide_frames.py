#!/usr/bin/env python3
"""Builds the slide animation (the other half of SPACE: 50% dodge roll, 50% slide) for all 8 directions:
assets/player_64/slide/<dir>/0..7.png

The panther lies on the floor and slides FEET FIRST in the movement direction. The poses are his own idle
sprite of that direction, tilted (RotSprite-style, no blur) until he lies along the direction of travel.
Straight up/down slides are seen from above: he is lying on his back, so the front sprite is squashed
vertically (feet toward the camera when sliding down; flipped, head toward the camera, when sliding up).
  0..1 lowering onto his back   2..5 lying flat   6..7 sitting back up
Run from the project folder:   python3 tools/generate_slide_frames.py
"""
import os
from PIL import Image
from convert_walk_gifs import DIRS, epx
from generate_roll_frames import rotate

OUT = "assets/player_64/slide"
TILT = [0.3, 0.7, 1.0, 1.0, 1.0, 1.0, 0.7, 0.3]  # fraction of the full lying angle, per frame
FULL_ANGLE = {  # clockwise degrees that turn the standing sprite so the feet point along the direction
    "east": -90, "south_east": -45, "south_west": 45, "west": 90, "north_west": 135, "north_east": -135,
}


def ground(img):
    """Center the body horizontally and put its lowest pixel on row 30 (ground)."""
    l, t, r, b = img.getbbox()
    body = img.crop((l, t, r, b))
    canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    canvas.paste(body, ((32 - body.width) // 2, 31 - body.height), body)
    return canvas


def squash_rows(img, keep):
    """Vertical squash by keeping a fraction of the rows (evenly spread)."""
    l, t, r, b = img.getbbox()
    body = img.crop((l, t, r, b))
    n = max(1, round(body.height * keep))
    rows = [min(body.height - 1, int((i + 0.5) * body.height / n)) for i in range(n)]
    out = Image.new("RGBA", (body.width, n), (0, 0, 0, 0))
    for i, y in enumerate(rows):
        out.paste(body.crop((0, y, body.width, y + 1)), (0, i))
    canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    canvas.paste(out, (l, 31 - n), out)
    return canvas


def build(d):
    name = d.replace("-", "_")
    frames = []
    for f in TILT:
        if name in ("south", "north"):
            idle = Image.open("assets/player/idle/south.png").convert("RGBA")
            pose = squash_rows(idle, 1.0 - 0.45 * f)
            if name == "north":
                pose = ground(pose.transpose(Image.FLIP_TOP_BOTTOM))
        else:
            idle = Image.open(f"assets/player/idle/{name}.png").convert("RGBA")
            pose = ground(rotate(idle, FULL_ANGLE[name] * f, (16, 22)))
        frames.append(pose)
    os.makedirs(f"{OUT}/{name}", exist_ok=True)
    for i, p in enumerate(frames):
        epx(p).save(f"{OUT}/{name}/{i}.png")
    return frames


def main():
    sheet = Image.new("RGBA", (8 * 64, 8 * 64), (60, 60, 60, 255))
    for r, d in enumerate(DIRS):
        for c, f in enumerate(build(d)):
            e = epx(f)
            sheet.paste(e, (c * 64, r * 64), e)
    if os.environ.get("SHEET"):
        sheet.save(os.environ["SHEET"])
    print("saved", OUT)


if __name__ == "__main__":
    main()
