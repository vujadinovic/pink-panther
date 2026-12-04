#!/usr/bin/env python3
"""Generates all the generated art: the tile atlas (floors + walls), furniture, pickup items, security
camera, exit mat (tools/jewelry_art.py) and the 64x64 inspector sprites.

Run from the project folder:   python3 tools/generate_world_art.py
Then:  godot --headless --import && godot --headless --script res://tools/build_tileset.gd
Tile atlas: see tools/jewelry_art.py and scripts/world/walls_layer.gd.
"""
import os, random
import sys
from PIL import Image

T = 32
OUT = "assets/world/world_tiles.png"


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    """f > 0 lightens toward white, f < 0 darkens toward black."""
    t = 255 if f > 0 else 0
    f = abs(f)
    return tuple(int(c[i] + (t - c[i]) * f) for i in range(3)) + (255,)


FLOOR_A = hexc("3a4060")
FLOOR_B = hexc("343a58")
WALL_TOP = hexc("2b2140")
WALL_FACE = hexc("5b4580")
MORTAR = hexc("3a2c55")
BASE = hexc("33264d")


def make_floor(img, ox, oy, base, rnd, shadow):
    px = img.load()
    for y in range(T):
        for x in range(T):
            px[ox + x, oy + y] = base
    # Bevel: light top/left, dark bottom/right (reads as a tiled stone floor).
    for i in range(T):
        px[ox + i, oy] = shade(base, 0.13)
        px[ox, oy + i] = shade(base, 0.13)
        px[ox + i, oy + T - 1] = shade(base, -0.3)
        px[ox + T - 1, oy + i] = shade(base, -0.3)
    for i in range(1, T - 1):
        px[ox + i, oy + 1] = shade(base, 0.06)
        px[ox + 1, oy + i] = shade(base, 0.06)
    # Speckles.
    for _ in range(14):
        x, y = rnd.randint(3, T - 4), rnd.randint(3, T - 4)
        px[ox + x, oy + y] = shade(base, rnd.choice([0.08, -0.1]))
    # A faint marble vein.
    x, y = rnd.randint(6, 12), rnd.randint(8, 22)
    for k in range(rnd.randint(7, 11)):
        px[ox + x + k, oy + y + (k // 3)] = shade(base, 0.1)
    if shadow:
        fade = [0.62, 0.62, 0.62, 0.62, 0.5, 0.5, 0.4, 0.4, 0.3, 0.3, 0.2, 0.2, 0.12, 0.12, 0.06, 0.06]
        for y, f in enumerate(fade):
            for x in range(T):
                c = px[ox + x, oy + y]
                px[ox + x, oy + y] = tuple(int(c[i] * (1 - f) + 12 * f) for i in range(3)) + (255,)


def make_wall_top(img, ox, oy, rnd):
    px = img.load()
    for y in range(T):
        for x in range(T):
            px[ox + x, oy + y] = WALL_TOP
    for i in range(T):  # cap rim + seams every tile
        px[ox + i, oy] = shade(WALL_TOP, 0.22)
        px[ox + i, oy + 1] = shade(WALL_TOP, 0.1)
        px[ox + i, oy + T - 1] = shade(WALL_TOP, -0.35)
        px[ox, oy + i] = shade(WALL_TOP, 0.06)
        px[ox + T - 1, oy + i] = shade(WALL_TOP, -0.25)
    for _ in range(16):
        x, y = rnd.randint(2, T - 3), rnd.randint(3, T - 3)
        px[ox + x, oy + y] = shade(WALL_TOP, rnd.choice([0.1, -0.15]))


def make_wall_face(img, rnd):
    """Brick wall face, TWO tiles tall (so a wall is taller than the panther). Draws one 32x64 face and
    pastes the upper half at atlas (2,1) and the lower half (with the baseboard) at (3,0)."""
    H = T * 2
    face = Image.new("RGBA", (T, H), WALL_FACE)
    px = face.load()
    r = 0
    y0 = 2
    while y0 + 8 <= H - 6:          # 8 px brick rows (the last line of each row is mortar)
        y1 = y0 + 7
        seam = 15 if r % 2 == 0 else 7
        for bx0, bx1 in ((0, seam), (seam + 1, seam + 16)):
            tone = rnd.choice([-0.06, 0.0, 0.05, 0.1])
            col = shade(WALL_FACE, tone)
            for y in range(y0, y1):
                for x in range(bx0, bx1 + 1):
                    px[x % T, y] = col
            for x in range(bx0, bx1 + 1):  # top highlight of each brick
                px[x % T, y0] = shade(col, 0.12)
            for _ in range(3):
                px[rnd.randint(bx0, bx1) % T, rnd.randint(y0 + 1, y1 - 2)] = shade(col, -0.1)
        for x in range(T):  # horizontal mortar
            px[x, y1] = MORTAR
        for x in (seam, seam + 16):  # vertical mortar
            for y in range(y0, y1):
                px[x % T, y] = MORTAR
        y0 += 8
        r += 1
    for x in range(T):  # bright cap on top, baseboard at the bottom
        px[x, 0] = shade(WALL_FACE, 0.38)
        px[x, 1] = shade(WALL_FACE, 0.2)
        for y in range(H - 6, H):
            px[x, y] = BASE
        px[x, H - 6] = shade(BASE, 0.3)
        px[x, H - 1] = shade(BASE, -0.4)
    img.paste(face.crop((0, 0, T, T)), (2 * T, T))   # (2,1) upper face
    img.paste(face.crop((0, T, T, H)), (3 * T, 0))   # (3,0) lower face


def epx(img):
    """Scale2x/EPX pixel-art upscale: 2x, smooth diagonals, no blur, no new colors."""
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


def make_inspector():
    """likovi/detektiv/<dir>.png (32x32, hyphen names) -> assets/inspector_64/<dir>.png (64x64)."""
    os.makedirs("assets/inspector_64", exist_ok=True)
    for d in ("east", "north-east", "north", "north-west", "south-east", "south", "south-west", "west"):
        epx(Image.open(f"likovi/detektiv/{d}.png").convert("RGBA")).save(
            f"assets/inspector_64/{d.replace('-', '_')}.png")
    print("saved assets/inspector_64/")


def make_jewelry():
    import jewelry_art as J
    os.makedirs("assets/props", exist_ok=True)
    os.makedirs("assets/items", exist_ok=True)
    J.make_tile_atlas(OUT)
    J.make_props_atlas("assets/props/props.png")
    J.make_items_atlas("assets/items/items.png")
    J.make_misc("assets/props/camera.png", "assets/props/exit_mat.png")


if __name__ == "__main__":
    make_jewelry()
    make_inspector()
