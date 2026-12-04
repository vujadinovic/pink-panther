#!/usr/bin/env python3
"""Builds the roll (SPACE / dodge) animation for all 8 directions: assets/player_64/roll/<dir>/0..15.png

The panther curls up into a hand-drawn (code-drawn, clean pixel art) ball with his head, ears, paws and tail,
seen from the roll direction (face visible rolling right/down, back of the head rolling up), and the ball spins
in the roll direction (clockwise when rolling right, counter-clockwise when rolling left; straight
up/down rolls spin clockwise). Rotation is done RotSprite-style (rotate a 4x nearest-neighbor
upscale, sample back down), so there is no blur and no new colors; then Scale2x to 64x64.
  16 frames of a spinning ball, 22.5 degrees per frame (= one full turn per roll, smooth spin)
Run from the project folder:   python3 tools/generate_roll_frames.py
"""
import math, os
from PIL import Image
from convert_walk_gifs import DIRS, epx

OUT = "assets/player_64/roll"
CENTER = (16, 21)  # center of the ball: it sits on the ground (feet row 30)

# Palette sampled from the idle sprites.
OUTLINE = (3, 3, 4, 255)
BASE = (239, 110, 122, 255)
SHADE = (221, 69, 104, 255)
DARK = (165, 24, 65, 255)
LIGHT = (250, 206, 211, 255)
HILITE = (243, 123, 131, 255)
YELLOW = (238, 224, 44, 255)


def _ellipse(cx, cy, rx, ry):
    return {(x, y) for y in range(32) for x in range(32)
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0}


def _outline(mask):
    out = set()
    for (x, y) in mask:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in mask:
                out.add((x + dx, y + dy))
    return out


def draw_ball(view):
    """A hand-built, clean pixel-art curled-up panther, 32x32. view: 'side', 'side_back', 'front', 'back'.
    'side' faces right (mirror it for left)."""
    px = {}

    def fill(mask, color):
        for p in mask:
            px[p] = color

    def shaded_body(mask, cx, cy, r):
        for (x, y) in mask:
            d = ((x - cx) * 0.7 + (y - cy) * 0.7) / r
            px[(x, y)] = DARK if d > 0.85 else SHADE if d > 0.35 else HILITE if d < -0.7 else BASE

    body = _ellipse(16, 21, 9.5, 9)
    # Tail wraps around the back of the ball (left side for a right-facing ball).
    tail = {(6, 25), (5, 24), (4, 23), (4, 22), (4, 21), (4, 20), (5, 19), (6, 18), (7, 18)}
    fill(_outline(tail | body), OUTLINE)
    shaded_body(body, 16, 21, 9.5)
    fill(tail, DARK)
    # Paws peeking out at the bottom.
    for cx in (12, 19):
        paw = _ellipse(cx, 28.5, 2.5, 1.6)
        fill(_outline(paw), OUTLINE)
        fill(paw, BASE)
        px[(cx, 29)] = SHADE
    # Head.
    if view in ("side", "side_back"):
        hx, hy = 21, 14
    else:
        hx, hy = 16, 14
    head = _ellipse(hx, hy, 5.5, 5.0)
    ears = _ellipse(hx - 4, hy - 5, 1.8, 2.2) | _ellipse(hx + 4, hy - 5, 1.8, 2.2)
    fill(_outline(head | ears), OUTLINE)
    fill(ears, BASE)
    for e in (-4, 4):
        px[(hx + e, hy - 5)] = DARK
    fill(head, BASE)
    for (x, y) in head:
        if y >= hy + 2:
            px[(x, y)] = SHADE
    if view == "side":
        muzzle = _ellipse(hx + 3.5, hy + 1.5, 3.0, 2.2)
        fill(muzzle, LIGHT)
        px[(hx + 6, hy)] = OUTLINE; px[(hx + 5, hy)] = OUTLINE  # nose
        px[(hx + 1, hy - 2)] = YELLOW; px[(hx + 2, hy - 2)] = YELLOW
        px[(hx + 2, hy - 1)] = OUTLINE
        px[(hx, hy - 2)] = DARK  # brow
        px[(hx + 3, hy + 3)] = OUTLINE  # mouth line
        px[(hx + 4, hy + 3)] = OUTLINE
    elif view == "front":
        fill(_ellipse(hx, hy + 2.5, 3.2, 2.2), LIGHT)
        for ex in (hx - 3, hx + 2):
            px[(ex, hy - 1)] = YELLOW; px[(ex + 1, hy - 1)] = YELLOW
            px[(ex + (1 if ex < hx else 0), hy)] = OUTLINE
        px[(hx, hy + 1)] = OUTLINE; px[(hx - 1, hy + 1)] = OUTLINE  # nose
    # 'side_back' / 'back': back of the head, nothing else.
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for (x, y), c in px.items():
        if 0 <= x < 32 and 0 <= y < 32:
            img.putpixel((x, y), c)
    return img


def rotate(img, degrees, center):
    """RotSprite-lite. degrees > 0 = clockwise on screen."""
    k = 4
    big = img.resize((img.width * k, img.height * k), Image.NEAREST)
    # PIL rotates counter-clockwise for positive angles, so negate.
    big = big.rotate(-degrees, resample=Image.NEAREST, center=(center[0] * k, center[1] * k))
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    po, pb = out.load(), big.load()
    for y in range(img.height):
        for x in range(img.width):
            po[x, y] = pb[x * k + k // 2, y * k + k // 2]
    return out


VIEWS = {  # direction -> (view, mirrored?)
    "east": ("side", False), "south_east": ("side", False), "north_east": ("side_back", False),
    "west": ("side", True), "south_west": ("side", True), "north_west": ("side_back", True),
    "south": ("front", False), "north": ("back", False),
}


def build(d):
    name = d.replace("-", "_")
    view, mirrored = VIEWS[name]
    ball = draw_ball(view)
    if mirrored:
        ball = ball.transpose(Image.FLIP_LEFT_RIGHT)
    sign = -1 if "west" in name else 1  # rolling left spins counter-clockwise
    frames = [rotate(ball, sign * 22.5 * i, CENTER) for i in range(16)]
    os.makedirs(f"{OUT}/{name}", exist_ok=True)
    for i, f in enumerate(frames):
        epx(f).save(f"{OUT}/{name}/{i}.png")
    return frames


def main():
    sheet = Image.new("RGBA", (16 * 64, 8 * 64), (60, 60, 60, 255))
    for r, d in enumerate(DIRS):
        for c, f in enumerate(build(d)):
            e = epx(f)
            sheet.paste(e, (c * 64, r * 64), e)
    if os.environ.get("SHEET"):
        sheet.save(os.environ["SHEET"])
    print("saved", OUT)


if __name__ == "__main__":
    main()
