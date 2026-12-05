#!/usr/bin/env python3
"""Pixel-art icons for the abilities, the roll and the boost (HUD).

Run from the project root:  python3 tools/generate_ability_icons.py [contact_sheet.png]

The look follows the sprites of the Panther and Clouseau: a thick dark outline (1b1020) that is a little wobbly,
chunky shapes with a lit top-left and a shaded bottom-right edge, speckled dither instead of clean gradients, and
cartoon faces on things that should not have one (a puddle with googly eyes, a sleepy light bulb). The cards are
"stickers": a speckled color field with a rough, hand-inked border. Everything is drawn in code at 32x32 with
a fixed random seed, so a run always gives the same pictures. The HUD shows them at 4x with nearest filtering.

Output (the ability scenes point at these through their `icon` export):
    assets/abilities/panther/{scissors,paint_spill,painted_door}.png
    assets/abilities/clouseau/{speed_up,lasso,blackout,net}.png
    assets/ui/roll_icon.png, assets/ui/boost_icon.png
"""
from __future__ import annotations

import math
import os
import random
import sys

from PIL import Image, ImageDraw

SIZE = 32
OUT = (27, 16, 32, 255)  # the game's outline color 1b1020
CLEAR = (0, 0, 0, 0)
WHITE = (255, 250, 240, 255)


def rgb(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3)) + (255,)


def lighter(c, t=0.28):
    return mix(c, (255, 244, 230, 255), t)


def darker(c, t=0.32):
    return mix(c, (20, 8, 30, 255), t)


def rot(pts, deg, origin=(0.0, 0.0), move=(0.0, 0.0)):
    """Rotate points around `origin` by `deg` (clockwise on screen), then move them."""
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    out = []
    for x, y in pts:
        dx, dy = x - origin[0], y - origin[1]
        out.append((origin[0] + dx * ca - dy * sa + move[0], origin[1] + dx * sa + dy * ca + move[1]))
    return out


class Layer:
    """A transparent 32x32 layer with pixel drawing helpers (no anti-aliasing)."""

    def __init__(self) -> None:
        self.img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
        self.d = ImageDraw.Draw(self.img)

    def px(self, x, y, c) -> None:
        x, y = int(round(x)), int(round(y))
        if 0 <= x < SIZE and 0 <= y < SIZE:
            self.img.putpixel((x, y), c)

    def get(self, x, y):
        if 0 <= x < SIZE and 0 <= y < SIZE:
            return self.img.getpixel((x, y))
        return CLEAR

    def rect(self, x0, y0, x1, y1, c) -> None:
        self.d.rectangle([x0, y0, x1, y1], fill=c)

    def poly(self, pts, c) -> None:
        self.d.polygon([(round(x), round(y)) for x, y in pts], fill=c)

    def circle(self, cx, cy, r, c) -> None:
        self.d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)

    def ellipse(self, cx, cy, rx, ry, c) -> None:
        self.d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=c)

    def erase_circle(self, cx, cy, r) -> None:
        self.d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=CLEAR)

    def line(self, p0, p1, c, w=1.0) -> None:
        self.taper(p0, p1, w, w, c)

    def stroke(self, pts, c, w=1.0) -> None:
        for i in range(len(pts) - 1):
            self.taper(pts[i], pts[i + 1], w, w, c)

    def taper(self, p0, p1, w0, w1, c) -> None:
        n = max(int(math.hypot(p1[0] - p0[0], p1[1] - p0[1]) * 2), 1)
        for k in range(n + 1):
            t = k / n
            x = p0[0] + (p1[0] - p0[0]) * t
            y = p0[1] + (p1[1] - p0[1]) * t
            r = (w0 + (w1 - w0) * t) / 2.0
            if r <= 0.5:
                self.px(x, y, c)  # a 1 px line: PIL draws nothing for an empty ellipse
            else:
                self.d.ellipse([x - r + 0.5, y - r + 0.5, x + r - 0.5, y + r - 0.5], fill=c)

    def mask(self):
        return {(x, y) for y in range(SIZE) for x in range(SIZE) if self.img.getpixel((x, y))[3] > 0}


def ink(layer: Layer, rng: random.Random, bevel: bool = True, speckle: float = 0.07, wobble: float = 0.14) -> Layer:
    """Give flat shapes the sprites' look: a lit top-left edge, a shaded bottom-right edge, a little speckle and a
    thick, slightly uneven dark outline around the whole thing (below the art)."""
    src = layer.img.copy()
    out = Layer()
    filled = layer.mask()
    if bevel:
        for (x, y) in sorted(filled):
            c = src.getpixel((x, y))
            nw = src.getpixel((x - 1, y - 1)) if x > 0 and y > 0 else CLEAR
            se = src.getpixel((x + 1, y + 1)) if x < SIZE - 1 and y < SIZE - 1 else CLEAR
            n = src.getpixel((x, y - 1)) if y > 0 else CLEAR
            w = src.getpixel((x - 1, y)) if x > 0 else CLEAR
            if (nw != c and n != c) or (n != c and w != c) and nw[3] == 0:
                c = lighter(c, 0.30)
            elif se != c and se[3] > 0 or (x < SIZE - 1 and y < SIZE - 1 and se[3] == 0 and src.getpixel((x, y + 1))[3] == 0):
                c = darker(c, 0.28)
            out.px(x, y, c)
    else:
        out.img.alpha_composite(src)
    for (x, y) in sorted(filled):
        if rng.random() < speckle:
            c = out.get(x, y)
            out.px(x, y, darker(c, 0.18) if rng.random() < 0.5 else lighter(c, 0.14))
    # the outline: the 4-neighborhood of the silhouette, plus some extra bumps (hand-inked thick spots)
    ring = set()
    for (x, y) in filled:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            p = (x + dx, y + dy)
            if p not in filled:
                ring.add(p)
    bumps = set()
    for (x, y) in sorted(ring):
        if rng.random() < wobble:
            dx, dy = rng.choice(((1, 0), (-1, 0), (0, 1), (0, -1)))
            p = (x + dx, y + dy)
            if p not in filled:
                bumps.add(p)
    res = Layer()
    for (x, y) in ring | bumps:
        res.px(x, y, OUT)
    res.img.alpha_composite(out.img)
    return res


def card(base, rim, rng: random.Random, speckle=0.10, hatch=None, dots=None) -> Layer:
    """The sticker the icon sits on: a speckled field, a rough dark border and a broken lighter rim."""
    p = Layer()
    top = lighter(base, 0.10)
    bottom = darker(base, 0.30)
    for y in range(SIZE):
        for x in range(SIZE):
            t = y / (SIZE - 1)
            if t < 0.42:
                c = top
            elif t < 0.58:
                c = top if (x + y) % 2 == 0 else bottom
            else:
                c = bottom
            if rng.random() < speckle:
                c = darker(c, 0.16) if rng.random() < 0.55 else lighter(c, 0.14)
            p.px(x, y, c)
    if hatch is not None:
        # a few sketchy diagonal strokes in one corner
        for k in range(3):
            p.line((20 + k * 3, 31), (31, 20 + k * 3), hatch, 1)
    if dots is not None:
        # halftone dots
        for (x, y) in dots:
            p.px(x, y, lighter(base, 0.22))
    # rough rounded corners: the first pixels of every corner go, at random
    for (cx, cy) in ((0, 0), (31, 0), (0, 31), (31, 31)):
        sx = 1 if cx == 0 else -1
        sy = 1 if cy == 0 else -1
        for (ox, oy) in ((0, 0), (1, 0), (0, 1)):
            p.px(cx + sx * ox, cy + sy * oy, CLEAR)
        if rng.random() < 0.5:
            p.px(cx + sx * 2, cy, CLEAR)
        if rng.random() < 0.5:
            p.px(cx, cy + sy * 2, CLEAR)
    img = p.img
    mset = p.mask()
    edge = [(x, y) for (x, y) in mset if any((x + dx, y + dy) not in mset for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    for (x, y) in edge:
        img.putpixel((x, y), OUT)
    inner = mset - set(edge)
    rim_px = [(x, y) for (x, y) in inner if any((x + dx, y + dy) not in inner for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    for (x, y) in rim_px:
        # a hand-painted rim: it breaks off here and there, and is darker on the bottom right
        if rng.random() < 0.12:
            continue
        img.putpixel((x, y), rim if (x + y) < 34 else darker(rim, 0.35))
    return p


def compose(*layers: Layer) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), CLEAR)
    for layer in layers:
        img.alpha_composite(layer.img)
    return img


def px_glyph(layer: Layer, x, y, rows, c) -> None:
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == "#":
                layer.px(x + i, y + j, c)


def eye(layer: Layer, x, y, look=(0, 0), r=2) -> None:
    """A googly eye: white ball, dark outline, a pupil that looks somewhere."""
    layer.circle(x, y, r + 1, OUT)
    layer.circle(x, y, r, WHITE)
    layer.px(x + look[0], y + look[1], OUT)
    if r >= 2:
        layer.px(x + look[0] + (1 if look[0] >= 0 else -1) * 0, y + look[1] + 1, OUT)


# -- the Panther's abilities --------------------------------------------------------------------------------

PINK = rgb("ff5fae")
PINK_D = rgb("c0306f")
STEEL = rgb("c9d3e3")
GOLD = rgb("ffd23f")
WOOD = rgb("b8793c")
CREAM = rgb("f2e4c4")


def brush(base, tip, bristle=PINK, handle_w=3.2):
    """A paint brush as ONE object along the line base -> tip: wooden handle, steel ferrule, bristles with a
    pointed wet tip. Inked as a whole so it reads as a single thing."""
    layer = Layer()
    bx, by = base
    tx, ty = tip
    length = math.hypot(tx - bx, ty - by)
    ux, uy = (tx - bx) / length, (ty - by) / length

    def at(t):
        return (bx + ux * length * t, by + uy * length * t)

    layer.taper(at(0.0), at(0.58), handle_w, handle_w * 0.9, WOOD)
    layer.taper(at(0.56), at(0.74), handle_w + 1.6, handle_w + 1.6, rgb("aebbd3"))
    layer.taper(at(0.72), at(1.0), handle_w + 2.2, 1.4, bristle)
    return layer


def scissors() -> Image.Image:
    rng = random.Random(11)
    bg = card(rgb("3c4f72"), rgb("8aa4d6"), rng, hatch=darker(rgb("3c4f72"), 0.25), dots=[(3, 4), (6, 3), (4, 7), (27, 5), (25, 8)])
    art = Layer()
    tilt, c0 = 22, (15.5, 15.0)

    def t(pts):
        return rot(pts, tilt, (0, 0), c0)

    # blades (open V): the left blade glints
    for sign, w in ((-1, 4.2), (1, 3.4)):
        pts = t([(sign * 0.5, -1.0), (sign * 6.0, -12.0)])
        art.taper(pts[0], pts[1], w, 1.2, STEEL)
    # handles: two pink rings crossed under the pivot
    for sign in (-1, 1):
        stem = t([(-sign * 0.5, 1.0), (-sign * 3.5, 6.5)])
        art.taper(stem[0], stem[1], 3.0, 3.0, PINK)
        ring = t([(-sign * 5.0, 10.0)])[0]
        art.circle(ring[0], ring[1], 4.4, PINK)
        art.erase_circle(ring[0], ring[1], 2.0)
    inked = ink(art, rng)
    det = Layer()
    pv = t([(0, 0)])[0]
    det.circle(pv[0], pv[1], 1.5, GOLD)
    det.px(pv[0] - 1, pv[1] - 1, WHITE)
    g0 = t([(-4.2, -8.0)])[0]
    det.px(g0[0], g0[1], WHITE)
    det.px(g0[0], g0[1] + 1, WHITE)
    # "snip" ticks
    for (x0, y0, x1, y1) in ((25, 4, 28, 2), (27, 8, 30, 7), (26, 12, 29, 13)):
        det.line((x0, y0), (x1, y1), WHITE, 1)
    return compose(bg, inked, det)


def paint_spill() -> Image.Image:
    rng = random.Random(23)
    bg = card(rgb("7a2a62"), rgb("ff7ac0"), rng, hatch=darker(rgb("7a2a62"), 0.25), dots=[(26, 5), (28, 8), (24, 7), (5, 20), (4, 23)])
    art = Layer()
    # the puddle: a lumpy splat with drips
    art.ellipse(17, 25, 11, 4.5, PINK)
    art.circle(10, 23.5, 3.2, PINK)
    art.circle(24, 23.5, 3.6, PINK)
    art.circle(19, 22, 3.5, PINK)
    art.circle(27, 27, 1.8, PINK)
    art.circle(6, 27, 1.5, PINK)
    art.rect(12, 27, 13, 29, PINK)
    art.rect(21, 27, 22, 30, PINK)
    # the brush hangs over the puddle, one object, bristles down; a drip falls from its tip
    brush_layer = brush((3.0, 3.0), (14.0, 15.0))
    art.stroke([(15, 17), (15.5, 20), (16, 22.5)], PINK, 2.0)  # the drip
    inked = ink(art, rng)
    brush_ink = ink(brush_layer, rng)
    det = Layer()
    det.px(6, 6, rgb("e0a060"))
    # googly eyes on the puddle
    eye(det, 14, 25, (1, 0))
    eye(det, 20, 24, (1, 1))
    det.line((15, 28), (18, 28), PINK_D, 1)  # a tiny crooked mouth
    # splashes in the air
    det.circle(26, 15, 1.4, PINK)
    det.circle(23, 11, 1.0, PINK)
    det.circle(6, 18, 1.1, PINK)
    return compose(bg, inked, brush_ink, det)


def painted_door() -> Image.Image:
    rng = random.Random(37)
    wall = rgb("a99d8b")
    bg = card(wall, rgb("e7d9bd"), rng, speckle=0.12)
    # brick lines of the wall
    bricks = Layer()
    for row in range(5):
        y = 3 + row * 6
        for x in range(2, 30):
            bricks.px(x, y, darker(wall, 0.35))
        off = 5 if row % 2 else 0
        for x in range(2 + off, 30, 10):
            for k in range(1, 6):
                bricks.px(x, y + k, darker(wall, 0.35))
    # the doorway: a dark arch, drawn a little crooked, with a thick pink painted line round it
    arch = [(6, 29), (6, 14), (8, 10), (11, 8), (14, 8), (17, 10), (19, 14), (19, 29)]
    frame = [(5, 29), (5, 14), (7.5, 9), (11, 6.5), (14.5, 6.5), (18, 9), (20.5, 14), (20.5, 29)]
    dark = Layer()
    dark.poly(arch, rgb("2a1830"))
    framed = Layer()
    framed.stroke(frame, PINK, 3)
    ImageDraw.Draw(framed.img).polygon([(round(x), round(y)) for x, y in arch], fill=CLEAR)
    inked = ink(framed, rng)
    det = Layer()
    # two yellow cat eyes peeking out of the dark
    for ex in (9, 14):
        det.rect(ex, 18, ex + 1, 20, GOLD)
        det.px(ex, 17, rgb("e0a020"))
    # a star doorknob
    for (x, y) in ((17, 24), (17, 23), (16, 24), (18, 24), (17, 25)):
        det.px(x, y, GOLD)
    # drips under the paint line
    for (dx, l) in ((5, 3), (20, 4)):
        det.rect(dx, 26, dx, 26 + l - 1, PINK)
        det.px(dx, 26 + l, PINK)
    # the brush paints the frame from the right: one object, tip on the paint line
    brush_layer = brush((30.0, 4.0), (21.0, 15.0))
    return compose(bg, bricks, ink(dark, rng, bevel=False, speckle=0.0), inked, det, ink(brush_layer, rng))


# -- Clouseau's abilities ---------------------------------------------------------------------------------

BOOT = [
    "...cccccc........",
    "...bbbbbb........",
    "...bbbbbbb.......",
    "...bbbbbbbbb.....",
    "..bbbbbbbbbbbb...",
    "..bbbbbbbbbbbbbb.",
    "..bbbbbbbbbbbbbbb",
    "..bbbbbbbbbbbbbbb",
    "..wwwwwwwwwwwwwww",
    "..wwwwwwwwwwwwwww",
]


def speed_up() -> Image.Image:
    rng = random.Random(51)
    bg = card(rgb("8a5a1c"), rgb("ffd23f"), rng, hatch=darker(rgb("8a5a1c"), 0.25))
    art = Layer()
    colors = {"b": rgb("b0703a"), "c": rgb("6e4220"), "w": WHITE}
    for j, row in enumerate(BOOT):
        for i, ch in enumerate(row):
            if ch in colors:
                art.px(13 + i, 12 + j, colors[ch])
    inked = ink(art, rng)
    det = Layer()
    for i in range(3):
        det.line((17 + i * 2, 14 + i), (19 + i * 2, 14 + i), CREAM, 1)  # laces, down the slope
    det.line((24, 17), (28, 18), rgb("d69a56"), 1)  # a toe cap
    det.line((15, 21), (30, 21), rgb("c9bda4"), 1)  # sole line (above the white)
    for (x, y) in ((16, 6), (18, 5), (20, 7)):
        det.px(x, y, WHITE)  # sparkles
    # speed lines and a flame trail behind the heel
    lines = Layer()
    for (y, x0, x1) in ((9, 2, 10), (13, 1, 8), (28, 3, 11)):
        lines.line((x0, y), (x1, y), WHITE, 1)
    flame = Layer()
    flame.poly([(12, 22), (3, 20), (6, 23), (1, 25), (7, 26), (4, 29), (12, 27)], rgb("ff8a2a"))
    flame_ink = ink(flame, rng, speckle=0.0)
    core = Layer()
    core.poly([(11, 23), (6, 22), (8, 24), (5, 25), (9, 26), (11, 26)], GOLD)
    for (x, y) in ((27, 7), (29, 10), (25, 5)):
        det.px(x, y, WHITE)
    return compose(bg, lines, flame_ink, core, inked, det)


def lasso() -> Image.Image:
    rng = random.Random(67)
    rope = rgb("e2b96a")
    bg = card(rgb("5a3f1c"), rgb("f0c878"), rng, hatch=darker(rgb("5a3f1c"), 0.2), dots=[(4, 4), (6, 6), (27, 26), (25, 28)])
    art = Layer()
    cx, cy = 18.0, 12.5
    pts = [(cx + 10.5 * math.cos(math.radians(a)), cy + 8.0 * math.sin(math.radians(a))) for a in range(0, 361, 10)]
    art.stroke(pts, rope, 3.4)
    # the honda knot where the loop closes, and the rope running off in a wavy coil
    art.circle(9, 17.5, 3.6, darker(rope, 0.12))
    art.stroke([(8, 21), (6, 25), (9, 28), (14, 27), (17, 24), (21, 26), (25, 29), (29, 27)], rope, 3)
    inked = ink(art, rng)
    det = Layer()
    for a in range(10, 360, 28):
        x = cx + 10.5 * math.cos(math.radians(a))
        y = cy + 8.0 * math.sin(math.radians(a))
        det.px(x, y, darker(rope, 0.45))
        det.px(x + 1, y - 1, lighter(rope, 0.45))
    det.px(8, 17, darker(rope, 0.5))
    det.px(10, 18, darker(rope, 0.5))
    for (x, y) in ((8, 26), (13, 27), (20, 26), (26, 28)):
        det.px(x, y, darker(rope, 0.45))
    # swish lines: it is spinning
    det.line((2, 6), (6, 4), WHITE, 1)
    det.line((27, 21), (30, 19), WHITE, 1)
    return compose(bg, inked, det)


def blackout() -> Image.Image:
    rng = random.Random(79)
    bg = card(rgb("1c2347"), rgb("6e7fe0"), rng, speckle=0.06)
    stars = Layer()
    for (x, y) in ((5, 5), (9, 3), (4, 11), (27, 12), (25, 24), (6, 26), (28, 19)):
        stars.px(x, y, WHITE)
    for (x, y) in ((5, 5), (27, 12)):
        stars.px(x + 1, y, rgb("9aa6ff"))
        stars.px(x - 1, y, rgb("9aa6ff"))
        stars.px(x, y + 1, rgb("9aa6ff"))
        stars.px(x, y - 1, rgb("9aa6ff"))
    moon = Layer()
    moon.circle(25, 7, 4.5, rgb("f6e7a8"))
    moon.erase_circle(27.5, 5.5, 3.6)
    art = Layer()
    # the bulb: dark glass, sleeping
    art.circle(15, 14, 9.5, rgb("3a4a8a"))
    art.poly([(10, 21), (20, 21), (19, 26), (11, 26)], rgb("3a4a8a"))
    # the screw base
    base = Layer()
    base.rect(11, 26, 19, 28, rgb("8a93a8"))
    base.rect(12, 29, 18, 30, rgb("626a80"))
    ink_art = ink(art, rng)
    ink_base = ink(base, rng)
    det = Layer()
    # glass shine
    det.line((9, 9), (11, 7), rgb("8fa0f0"), 1)
    det.px(8, 11, rgb("8fa0f0"))
    # sleepy face: two closed eyes (smiles upside down), a little "o" mouth
    for ex in (11, 17):
        det.px(ex, 14, OUT)
        det.px(ex + 1, 15, OUT)
        det.px(ex + 2, 15, OUT)
        det.px(ex + 3, 14, OUT)
    det.px(14, 19, OUT)
    det.px(15, 19, OUT)
    det.px(14, 18, OUT)
    # a dead filament
    det.px(14, 22, rgb("6a76c0"))
    det.px(15, 23, rgb("6a76c0"))
    det.px(16, 22, rgb("6a76c0"))
    # thread lines
    det.line((11, 27), (19, 27), rgb("5a6178"), 1)
    # Zzz
    px_glyph(det, 21, 14, ["###", "..#", ".#.", "#..", "###"][:5], WHITE)
    px_glyph(det, 26, 10, ["##", ".#", "#.", "##"], rgb("c9d0ff"))
    return compose(bg, stars, moon, ink_art, ink_base, det)


def net() -> Image.Image:
    rng = random.Random(83)
    bg = card(rgb("4e5d46"), rgb("e2dcc0"), rng, hatch=darker(rgb("4e5d46"), 0.25))
    bag_pts = [(6, 9), (24, 9), (23, 18), (20, 25), (15, 29), (10, 25), (7, 18)]
    bag = Layer()
    bag.poly(bag_pts, rgb("34402f"))
    mesh = Layer()
    for k in range(-30, 30, 4):
        mesh.line((6 + k, 9), (24 + k, 29), rgb("efe8cf"), 1)
        mesh.line((24 - k, 9), (6 - k, 29), rgb("efe8cf"), 1)
    for y in range(SIZE):
        for x in range(SIZE):
            if bag.get(x, y)[3] == 0 or y < 10:
                mesh.px(x, y, CLEAR)
    art = Layer()
    art.taper((23, 9), (31, 2), 3.2, 3.2, WOOD)
    art.ellipse(15, 9, 10, 3.0, rgb("efe8cf"))  # the hoop
    art.poly(bag_pts, rgb("34402f"))
    inked = ink(art, rng)
    det = Layer()
    det.ellipse(15, 9, 7.5, 1.4, rgb("34402f"))
    # a pink paw is caught in the mesh
    for (x, y) in ((10, 17), (13, 15), (16, 15), (19, 17)):
        det.px(x, y, PINK)
        det.px(x + 1, y, PINK)
        det.px(x, y + 1, PINK)
        det.px(x + 1, y + 1, PINK)
    det.rect(12, 20, 17, 22, PINK)
    det.rect(13, 19, 16, 19, PINK)
    det.rect(13, 23, 16, 23, PINK)
    return compose(bg, inked, mesh, det)


# -- the base actions: roll and boost ---------------------------------------------------------------------

def roll() -> Image.Image:
    rng = random.Random(97)
    bg = card(rgb("4b2a5e"), rgb("ff7ac0"), rng, hatch=darker(rgb("4b2a5e"), 0.25), dots=[(4, 5), (6, 4), (26, 27)])
    art = Layer()
    # the Panther rolled into a ball
    art.circle(17, 16, 9.5, PINK)
    # the tail sticks out, tip dark
    art.stroke([(25, 21), (28, 24), (27, 28)], PINK, 3)
    inked = ink(art, rng)
    det = Layer()
    # a belly swirl, so it looks like it spins
    sw = [(17 + (1.5 + 0.9 * a) * math.cos(a * 1.4), 16 + (1.5 + 0.9 * a) * math.sin(a * 1.4)) for a in [0.1 * i for i in range(1, 34)]]
    for (x, y) in sw:
        det.px(x, y, PINK_D)
    # one yellow eye slit peeking out
    det.rect(20, 11, 23, 12, GOLD)
    det.px(21, 11, OUT)
    det.px(22, 12, OUT)
    # two curved motion arrows around it
    arrows = Layer()
    for (a0, a1) in ((205, 280), (25, 100)):
        pts = [(17 + 13 * math.cos(math.radians(a)), 16 + 13 * math.sin(math.radians(a))) for a in range(a0, a1, 6)]
        arrows.stroke(pts, WHITE, 1.6)
        ex, ey = pts[-1]
        ax = math.radians(a1)
        arrows.poly([(ex + 3.0 * math.cos(ax), ey + 3.0 * math.sin(ax)), (ex - 3.0 * math.cos(ax), ey - 3.0 * math.sin(ax)),
                     (ex + 4.5 * math.cos(ax + math.pi / 2), ey + 4.5 * math.sin(ax + math.pi / 2))], WHITE)
    return compose(bg, inked, ink(arrows, rng, bevel=False, speckle=0.0), det)


def boost() -> Image.Image:
    rng = random.Random(101)
    bg = card(rgb("6a3418"), rgb("ff9a3c"), rng, hatch=darker(rgb("6a3418"), 0.25), dots=[(4, 4), (27, 26), (5, 27)])
    art = Layer()
    # a tiny espresso cup, shaking: Clouseau's boost is coffee
    art.poly([(8, 15), (24, 15), (22, 27), (10, 27)], WHITE)
    art.stroke([(23, 17), (28, 17), (28, 21), (23, 23)], WHITE, 2.4)
    art.rect(6, 27, 26, 29, rgb("cfc2a8"))  # saucer
    inked = ink(art, rng)
    det = Layer()
    # coffee in the cup
    det.rect(9, 16, 23, 17, rgb("4a2a14"))
    # a lightning bolt on the cup
    bolt = [(17, 18), (12, 23), (15.5, 23), (14, 26.5), (20, 21), (16.5, 21), (18, 18)]
    det.poly(bolt, GOLD)
    for (a, b) in zip(bolt, bolt[1:] + bolt[:1]):
        pass
    # steam that is zig-zag lightning
    steam = Layer()
    steam.stroke([(13, 12), (15, 9), (12, 6), (15, 3)], rgb("ffe9b0"), 2)
    steam.stroke([(20, 12), (22, 9), (19, 6), (22, 3)], rgb("ffe9b0"), 2)
    # shake lines on both sides
    shake = Layer()
    for (y, l) in ((19, 3), (24, 3)):
        shake.line((2, y), (2 + l, y), WHITE, 1)
    return compose(bg, shake, ink(steam, rng, speckle=0.0), inked, det)


ICONS = {
    "assets/abilities/panther/scissors.png": scissors,
    "assets/abilities/panther/paint_spill.png": paint_spill,
    "assets/abilities/panther/painted_door.png": painted_door,
    "assets/abilities/clouseau/speed_up.png": speed_up,
    "assets/abilities/clouseau/lasso.png": lasso,
    "assets/abilities/clouseau/blackout.png": blackout,
    "assets/abilities/clouseau/net.png": net,
    "assets/ui/roll_icon.png": roll,
    "assets/ui/boost_icon.png": boost,
}


def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    images = []
    for path, fn in ICONS.items():
        img = fn()
        full = os.path.join(root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        img.save(full)
        images.append(img)
        print("wrote", path)
    if len(sys.argv) > 1:
        scale = 8
        sheet = Image.new("RGBA", (len(images) * (SIZE * scale + 8) + 8, SIZE * scale + 16), (70, 62, 80, 255))
        for i, im in enumerate(images):
            sheet.alpha_composite(im.resize((SIZE * scale, SIZE * scale), Image.NEAREST), (8 + i * (SIZE * scale + 8), 8))
        sheet.save(sys.argv[1])
        print("contact sheet", sys.argv[1])


if __name__ == "__main__":
    main()
