"""Pixel art for the jewelry store: floor + wall tile atlas, furniture (props) atlas, pickup item atlas,
security camera and exit mat. Everything is drawn in code with a fixed seed (no external art), at 2 px per
world unit (see CLAUDE.md "Art scale"). Called by tools/generate_world_art.py.
"""
import math, random
from PIL import Image, ImageDraw

T = 32


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    """f > 0 lightens toward white, f < 0 darkens toward black."""
    t = 255 if f > 0 else 0
    f = abs(f)
    return tuple(int(c[i] + (t - c[i]) * f) for i in range(3)) + (255,)


OUTLINE = hexc("1a1020")

# ---------------------------------------------------------------------------------------------
# FLOORS: atlas rows 0..10, columns 0..3 = [A, B, A with shadow, B with shadow]
# ---------------------------------------------------------------------------------------------
FLOORS = [
    # name,         style,      color A,    color B
    ("corridor",   "stone",    "3a4060",   "343a58"),
    ("lobby",      "marble",   "d8d4cc",   "c4c0ba"),
    ("parquet",    "parquet",  "8a5a32",   "7a4e2a"),
    ("checker",    "checker",  "e8e2d0",   "2a2530"),
    ("vault",      "plates",   "6d7686",   "646d7c"),
    ("carpet",     "carpet",   "6b1e3a",   "5e1832"),
    ("ruby",       "lattice",  "b02030",   "a01c2c"),
    ("teal",       "tile",     "2f7f86",   "2a7279"),
    ("pink",       "marble",   "e6b8c4",   "d8a8b6"),
    ("hall",       "mosaic",   "1f2a5c",   "d9b44a"),
    ("gold",       "gold",     "d9b44a",   "c9a23c"),
]
FLOOR_INDEX = {f[0]: i for i, f in enumerate(FLOORS)}


def _grid(c):
    return [[c] * T for _ in range(T)]


def floor_tile(style, ca, cb, variant, shadow, seed):
    rnd = random.Random(seed)
    base = hexc(ca if variant == 0 else cb)
    img = Image.new("RGBA", (T, T), base)
    px = img.load()
    P = lambda x, y, c: px.__setitem__((x % T, y % T), c)

    def bevel(c, light=0.13, dark=-0.3):
        for i in range(T):
            P(i, 0, shade(c, light)); P(0, i, shade(c, light))
            P(i, T - 1, shade(c, dark)); P(T - 1, i, shade(c, dark))

    def speckle(c, n, amt=0.08):
        for _ in range(n):
            P(rnd.randint(2, T - 3), rnd.randint(2, T - 3), shade(c, rnd.choice([amt, -amt * 1.2])))

    if style == "stone":
        bevel(base)
        for i in range(1, T - 1):
            P(i, 1, shade(base, 0.06)); P(1, i, shade(base, 0.06))
        speckle(base, 14)
        x, y = rnd.randint(6, 12), rnd.randint(8, 22)
        for k in range(rnd.randint(7, 11)):
            P(x + k, y + k // 3, shade(base, 0.1))
    elif style == "marble":
        bevel(base, 0.1, -0.18)
        speckle(base, 10, 0.05)
        for _ in range(2):  # long soft veins
            x, y = rnd.randint(2, 28), rnd.randint(4, 28)
            dx, dy = rnd.choice([(1, 1), (1, -1)])
            for k in range(rnd.randint(10, 18)):
                P(x + k * dx, y + k * dy // 2 + (k // 5), shade(base, -0.13 if variant else 0.1))
    elif style == "parquet":
        # A: horizontal planks, B: vertical planks (classic parquet checker)
        for p in range(4):
            tone = rnd.choice([-0.08, 0.0, 0.07, 0.12])
            col = shade(base, tone)
            for a in range(8):
                for b in range(T):
                    x, y = (b, p * 8 + a) if variant == 0 else (p * 8 + a, b)
                    P(x, y, col)
            for b in range(T):  # plank seam
                x, y = (b, p * 8 + 7) if variant == 0 else (p * 8 + 7, b)
                P(x, y, shade(base, -0.35))
            j = rnd.randint(6, 24)  # plank joint
            for a in range(7):
                x, y = (j, p * 8 + a) if variant == 0 else (p * 8 + a, j)
                P(x, y, shade(base, -0.3))
            for _ in range(5):  # grain
                a, b = rnd.randint(0, 6), rnd.randint(0, T - 1)
                x, y = (b, p * 8 + a) if variant == 0 else (p * 8 + a, b)
                P(x, y, shade(col, -0.12))
    elif style == "checker":
        bevel(base, 0.08, -0.25)
        gold = hexc("c9a23c")
        for i in range(4, T - 4):  # inner diamond line
            d = abs(i - 16)
        for k in range(12):
            P(16 + k, 4 + k, gold if variant == 1 else shade(base, -0.25))
            P(16 - k, 4 + k, gold if variant == 1 else shade(base, -0.25))
            P(16 + k, 27 - k, gold if variant == 1 else shade(base, -0.25))
            P(16 - k, 27 - k, gold if variant == 1 else shade(base, -0.25))
        speckle(base, 6, 0.05)
    elif style == "plates":
        bevel(base, 0.2, -0.35)
        for i in range(2, T - 2):
            P(i, 2, shade(base, -0.12)); P(2, i, shade(base, -0.12))
        for (x, y) in ((4, 4), (27, 4), (4, 27), (27, 27)):  # rivets
            P(x, y, shade(base, 0.35)); P(x + 1, y + 1, shade(base, -0.4))
        for y in range(8, 25, 2):  # brushed lines
            for x in range(6, 26):
                if rnd.random() < 0.5:
                    P(x, y, shade(base, rnd.choice([0.06, -0.06])))
    elif style == "carpet":
        for y in range(T):
            for x in range(T):
                if (x + y) % 2 == 0:
                    P(x, y, shade(base, -0.06))
        gold = hexc("c9a23c")
        for k in range(6):  # small diamond motif in the middle
            P(16 + k, 10 + k, gold); P(16 - k, 10 + k, gold)
            P(16 + k, 22 - k, gold); P(16 - k, 22 - k, gold)
        P(16, 16, gold)
        speckle(base, 8, 0.07)
    elif style == "lattice":
        for y in range(T):
            for x in range(T):
                if (x + y) % 2 == 0:
                    P(x, y, shade(base, -0.05))
        gold = hexc("e0b84a")
        for i in range(T):  # gold diamond lattice, seamless (period 32)
            P(i, i, gold); P(i, T - 1 - i, gold)
            P(i, (i + 16) % T, shade(gold, -0.2)); P(i, (T - 1 - i + 16) % T, shade(gold, -0.2))
        P(16, 16, shade(gold, 0.4)); P(0, 0, shade(gold, 0.4))
    elif style == "tile":
        bevel(base, 0.18, -0.35)
        for i in range(2, 12):  # glossy highlight
            P(i + 2, 3, shade(base, 0.4)); P(3, i + 2, shade(base, 0.3))
        speckle(base, 8, 0.06)
    elif style == "mosaic":
        navy, gold = hexc(ca), hexc(cb)
        for y in range(T):
            for x in range(T):
                d = abs(x - 15.5) + abs(y - 15.5)
                band = int(d) % 16
                c = gold if band in (0, 1) else (shade(navy, 0.12) if band in (7, 8, 9) else navy)
                if d < 5:
                    c = gold if int(d) % 2 == 0 else shade(gold, -0.25)
                P(x, y, c)
        for i in range(T):  # grout
            P(i, 0, shade(navy, -0.4)); P(0, i, shade(navy, -0.4))
    elif style == "gold":
        bevel(base, 0.25, -0.35)
        for k in range(8):
            P(16 + k, 8 + k, shade(base, -0.18)); P(16 - k, 8 + k, shade(base, -0.18))
            P(16 + k, 24 - k, shade(base, 0.18)); P(16 - k, 24 - k, shade(base, 0.18))
        speckle(base, 8, 0.12)
    if shadow:
        fade = [0.62, 0.62, 0.62, 0.62, 0.5, 0.5, 0.4, 0.4, 0.3, 0.3, 0.2, 0.2, 0.12, 0.12, 0.06, 0.06]
        for y, f in enumerate(fade):
            for x in range(T):
                c = px[x, y]
                px[x, y] = tuple(int(c[i] * (1 - f) + 12 * f) for i in range(3)) + (255,)
    return img


# ---------------------------------------------------------------------------------------------
# WALLS: atlas row s (0..3), columns 4 = top, 5 = upper face, 6 = lower face
# ---------------------------------------------------------------------------------------------
WALLS = [
    # name,    pattern,  top color, face color, mortar/seam,   base/board
    ("brick",  "brick",  "2b2140",  "5b4580",   "3a2c55",       "33264d"),
    ("wood",   "wood",   "2a1a14",  "7a4a2c",   "4a2c1a",       "3a2216"),
    ("steel",  "steel",  "1f2630",  "5d6878",   "39424f",       "2a313b"),
    ("cream",  "stone",  "3a3430",  "cbb88e",   "9a8760",       "6e5f40"),
]


def wall_top(style_idx, seed):
    name, pat, top, face, seam, base = WALLS[style_idx]
    rnd = random.Random(seed)
    c = hexc(top)
    img = Image.new("RGBA", (T, T), c)
    px = img.load()
    for i in range(T):
        px[i, 0] = shade(c, 0.22); px[i, 1] = shade(c, 0.1)
        px[i, T - 1] = shade(c, -0.35)
        px[0, i] = shade(c, 0.06); px[T - 1, i] = shade(c, -0.25)
    for _ in range(16):
        px[rnd.randint(2, T - 3), rnd.randint(3, T - 3)] = shade(c, rnd.choice([0.1, -0.15]))
    if pat == "steel":
        for (x, y) in ((4, 5), (27, 5), (4, 26), (27, 26)):
            px[x, y] = shade(c, 0.4)
    if pat == "stone":  # gold trim line on the cap
        for i in range(2, T - 2):
            px[i, 3] = hexc("c9a23c")
    return img


def wall_face(style_idx, seed):
    """Two tiles tall (32x64): returns (upper, lower)."""
    name, pat, top, face, seam, base = WALLS[style_idx]
    rnd = random.Random(seed)
    F, M, B = hexc(face), hexc(seam), hexc(base)
    H = T * 2
    img = Image.new("RGBA", (T, H), F)
    px = img.load()
    P = lambda x, y, c: px.__setitem__((x % T, y), c)
    if pat in ("brick", "stone"):
        bw = 16 if pat == "brick" else 32
        r, y0 = 0, 2
        while y0 + 8 <= H - 6:
            y1 = y0 + 7
            sm = 15 if r % 2 == 0 else 7
            bricks = ((0, sm), (sm + 1, sm + 16)) if pat == "brick" else ((0, 31),)
            for bx0, bx1 in bricks:
                col = shade(F, rnd.choice([-0.06, 0.0, 0.05, 0.1]))
                for y in range(y0, y1):
                    for x in range(bx0, bx1 + 1):
                        P(x, y, col)
                for x in range(bx0, bx1 + 1):
                    P(x, y0, shade(col, 0.12))
                for _ in range(3):
                    P(rnd.randint(bx0, bx1), rnd.randint(y0 + 1, y1 - 2), shade(col, -0.1))
            for x in range(T):
                P(x, y1, M)
            if pat == "brick":
                for x in (sm, sm + 16):
                    for y in range(y0, y1):
                        P(x, y, M)
            y0 += 8
            r += 1
    elif pat == "wood":
        for p in range(8):  # vertical planks 4 px wide
            col = shade(F, rnd.choice([-0.08, 0.0, 0.06]))
            for y in range(2, H - 6):
                for x in range(p * 4, p * 4 + 3):
                    P(x, y, col)
                P(p * 4 + 3, y, M)
        for (y0, y1) in ((6, 28), (34, 56)):  # raised panels
            for x in range(3, 29):
                P(x, y0, shade(F, 0.25)); P(x, y1, shade(F, -0.35))
            for y in range(y0, y1 + 1):
                P(3, y, shade(F, 0.2)); P(28, y, shade(F, -0.3))
        for _ in range(30):
            P(rnd.randint(0, 31), rnd.randint(2, H - 7), shade(F, -0.15))
    elif pat == "steel":
        for y in range(2, H - 6):
            for x in range(T):
                P(x, y, shade(F, 0.04 if (y // 3) % 2 else -0.02))
        for y in (22, 40):  # plate seams
            for x in range(T):
                P(x, y, M); P(x, y + 1, shade(F, 0.2))
        for y in (8, 28, 46):  # rivets
            for x in (4, 12, 20, 28):
                P(x, y, shade(F, 0.45)); P(x + 1, y + 1, shade(F, -0.4))
        for y in range(H - 12, H - 6):  # hazard stripe
            for x in range(T):
                P(x, y, hexc("d9b030") if ((x + y) // 4) % 2 else hexc("1a1a1a"))
    for x in range(T):  # bright cap on top, baseboard at the bottom
        P(x, 0, shade(F, 0.38)); P(x, 1, shade(F, 0.2))
        for y in range(H - 6, H):
            P(x, y, B)
        P(x, H - 6, shade(B, 0.3)); P(x, H - 1, shade(B, -0.4))
    return img.crop((0, 0, T, T)), img.crop((0, T, T, H))


def make_tile_atlas(path):
    """8 columns x 16 rows of 32 px tiles."""
    img = Image.new("RGBA", (T * 8, T * 16), (0, 0, 0, 0))
    for r, (name, style, ca, cb) in enumerate(FLOORS):
        for col in range(4):
            variant, shadow = col % 2, col >= 2
            img.paste(floor_tile(style, ca, cb, variant, shadow, seed=r * 10 + variant), (col * T, r * T))
    for s in range(len(WALLS)):
        upper, lower = wall_face(s, seed=100 + s)
        img.paste(wall_top(s, seed=200 + s), (4 * T, s * T))
        img.paste(upper, (5 * T, s * T))
        img.paste(lower, (6 * T, s * T))
    img.save(path)
    print("saved", path)


# ---------------------------------------------------------------------------------------------
# PROPS (furniture) and ITEMS: drawn with ImageDraw, no antialiasing
# ---------------------------------------------------------------------------------------------
def _canvas(w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _box(d, x0, y0, x1, y1, fill, outline=OUTLINE):
    d.rectangle([x0, y0, x1, y1], fill=fill, outline=outline)


def _shadow(img, w, h, pad=1):
    """Soft floor shadow ellipse under the object (drawn first)."""
    d = ImageDraw.Draw(img)
    d.ellipse([pad, h - 7, w - 1 - pad, h - 1], fill=(0, 0, 0, 70))


def prop_display_case():
    w, h = 32, 40
    img, d = _canvas(w, h)
    _shadow(img, w, h)
    wood, gold = hexc("2a1c26"), hexc("d9b44a")
    _box(d, 3, 22, 28, 36, wood)                       # cabinet
    d.rectangle([4, 23, 27, 24], fill=shade(wood, 0.25))
    d.rectangle([5, 30, 26, 31], fill=gold)            # gold trim
    d.rectangle([3, 35, 28, 36], fill=shade(wood, -0.3))
    glass = (190, 226, 240, 120)
    d.rectangle([3, 8, 28, 22], fill=glass, outline=(235, 250, 255, 255))   # glass top
    d.line([5, 10, 5, 20], fill=(255, 255, 255, 220))
    d.line([8, 9, 12, 9], fill=(255, 255, 255, 200))
    d.rectangle([4, 19, 27, 21], fill=hexc("6b1e3a"))  # velvet pad
    d.line([3, 8, 28, 8], fill=gold)
    return img


def prop_counter():
    w, h = 64, 40
    img, d = _canvas(w, h)
    _shadow(img, w, h)
    wood, gold = hexc("5a3422"), hexc("d9b44a")
    _box(d, 2, 22, 61, 36, wood)
    d.rectangle([3, 23, 60, 25], fill=shade(wood, 0.3))
    for x in (4, 22, 40):                              # panels
        d.rectangle([x + 2, 28, x + 14, 34], fill=shade(wood, -0.15), outline=shade(wood, -0.4))
    _box(d, 1, 17, 62, 22, hexc("2a2530"))             # black top
    d.line([2, 18, 61, 18], fill=shade(hexc("2a2530"), 0.3))
    d.rectangle([2, 35, 61, 37], fill=gold)
    return img


def prop_safe():
    w, h = 32, 40
    img, d = _canvas(w, h)
    _shadow(img, w, h)
    steel = hexc("6d7686")
    _box(d, 3, 6, 28, 36, steel)
    d.rectangle([4, 7, 27, 9], fill=shade(steel, 0.3))
    d.rectangle([7, 12, 24, 32], fill=shade(steel, -0.12), outline=shade(steel, -0.45))
    d.ellipse([12, 16, 19, 23], fill=hexc("2a313b"), outline=OUTLINE)       # dial
    d.rectangle([15, 17, 16, 19], fill=hexc("e8e2d0"))
    d.rectangle([21, 26, 23, 28], fill=hexc("d9b44a"))                         # handle
    d.rectangle([5, 36, 8, 38], fill=hexc("2a313b")); d.rectangle([23, 36, 26, 38], fill=hexc("2a313b"))
    return img


def prop_pedestal():
    w, h = 40, 56
    img, d = _canvas(w, h)
    _shadow(img, w, h)
    stone = hexc("e6e0d4")
    _box(d, 8, 44, 31, 52, shade(stone, -0.1))        # base
    _box(d, 11, 20, 28, 44, stone)                    # column
    d.line([14, 22, 14, 43], fill=(255, 255, 255, 255))
    d.line([25, 22, 25, 43], fill=shade(stone, -0.25))
    _box(d, 8, 14, 31, 20, shade(stone, 0.05))        # top slab
    d.rectangle([9, 15, 30, 16], fill=hexc("d9b44a"))
    d.rectangle([8, 51, 31, 52], fill=hexc("d9b44a"))
    return img


def prop_table():
    w, h = 40, 36
    img, d = _canvas(w, h)
    _shadow(img, w, h)
    d.rectangle([17, 20, 22, 30], fill=hexc("3a2216"), outline=OUTLINE)       # leg
    d.rectangle([11, 29, 28, 32], fill=hexc("3a2216"), outline=OUTLINE)
    d.ellipse([2, 12, 37, 26], fill=hexc("7a1e3a"), outline=OUTLINE)           # cloth top
    d.ellipse([5, 13, 34, 22], fill=hexc("9a2a4a"))
    d.arc([2, 12, 37, 26], 20, 160, fill=hexc("d9b44a"))
    return img


def prop_plant():
    w, h = 32, 48
    img, d = _canvas(w, h)
    _shadow(img, w, h)
    _box(d, 9, 34, 22, 44, hexc("8a4a2c"))
    d.rectangle([10, 35, 21, 36], fill=hexc("b46a40"))
    green, dk = hexc("2f8a4a"), hexc("1f5f34")
    for (x0, y0, x1, y1) in ((3, 14, 14, 36), (17, 14, 28, 36), (10, 4, 21, 34), (1, 24, 12, 36), (19, 24, 30, 36)):
        d.polygon([(x0, y1), ((x0 + x1) // 2, y0), (x1, y1)], fill=green, outline=OUTLINE)
        d.line([(x0 + x1) // 2, y0 + 3, (x0 + x1) // 2, y1 - 2], fill=dk)
    return img


def prop_sofa():
    w, h = 48, 36
    img, d = _canvas(w, h)
    _shadow(img, w, h)
    red = hexc("8a1e30")
    _box(d, 2, 10, 45, 22, shade(red, -0.15))                     # back
    d.rectangle([3, 11, 44, 13], fill=shade(red, 0.15))
    _box(d, 1, 16, 8, 30, red); _box(d, 39, 16, 46, 30, red)     # arms
    _box(d, 8, 20, 39, 30, shade(red, 0.1))                       # seat
    d.line([23, 21, 23, 29], fill=shade(red, -0.3))
    d.rectangle([3, 30, 6, 33], fill=hexc("3a2216")); d.rectangle([41, 30, 44, 33], fill=hexc("3a2216"))
    return img


PROPS = [  # name, drawer
    ("display_case", prop_display_case), ("counter", prop_counter), ("safe", prop_safe),
    ("pedestal", prop_pedestal), ("table", prop_table), ("plant", prop_plant), ("sofa", prop_sofa),
]


def make_props_atlas(path):
    """Props side by side on one row; each cell is (frame width, 56 px). Returns the layout for the docs."""
    widths = {"display_case": 32, "counter": 64, "safe": 32, "pedestal": 40, "table": 40, "plant": 32, "sofa": 48}
    total = sum(widths.values())
    img = Image.new("RGBA", (total, 56), (0, 0, 0, 0))
    x = 0
    for name, fn in PROPS:
        spr = fn()
        img.paste(spr, (x, 56 - spr.height), spr)   # bottom aligned
        x += widths[name]
    img.save(path)
    print("saved", path)


def item_gold_bar():
    img, d = _canvas(32, 32)
    gold = hexc("e8b830")
    for (x, y) in ((4, 20), (16, 20), (10, 11)):
        d.polygon([(x, y + 7), (x + 3, y), (x + 11, y), (x + 14, y + 7)], fill=gold, outline=OUTLINE)
        d.line([x + 4, y + 1, x + 10, y + 1], fill=hexc("fff0a0"))
        d.line([x + 2, y + 6, x + 12, y + 6], fill=shade(gold, -0.3))
    return img


def _gem(color, shape="round"):
    img, d = _canvas(32, 32)
    hi, lo = shade(color, 0.5), shade(color, -0.4)
    pts = [(16, 4), (26, 11), (22, 26), (10, 26), (6, 11)] if shape == "round" else \
          [(9, 5), (23, 5), (28, 14), (16, 28), (4, 14)]
    d.polygon(pts, fill=color, outline=OUTLINE)
    if shape == "round":
        d.polygon([(16, 4), (26, 11), (16, 13), (6, 11)], fill=hi)
        d.polygon([(16, 13), (26, 11), (22, 26)], fill=lo)
        d.polygon([(16, 13), (6, 11), (10, 26)], fill=shade(color, 0.1))
    else:
        d.polygon([(9, 5), (23, 5), (21, 10), (11, 10)], fill=hi)
        d.polygon([(4, 14), (28, 14), (16, 28)], fill=color, outline=OUTLINE)
        d.polygon([(16, 14), (28, 14), (16, 28)], fill=lo)
        d.line([16, 10, 16, 28], fill=shade(color, 0.25))
    d.point([12, 8], fill=(255, 255, 255, 255)); d.point([13, 8], fill=(255, 255, 255, 255))
    return img


def item_pearls():
    img, d = _canvas(32, 32)
    d.arc([4, 3, 27, 27], 10, 170, fill=hexc("c9a23c"))
    for k in range(9):
        a = math.radians(15 + k * 18)
        x, y = 15.5 + 11.5 * math.cos(a), 14 + 11.5 * math.sin(a)
        d.ellipse([x - 2.5, y - 2.5, x + 2.5, y + 2.5], fill=hexc("f4f0ea"), outline=hexc("9a948a"))
        d.point([round(x - 1), round(y - 1)], fill=(255, 255, 255, 255))
    d.ellipse([13, 22, 19, 29], fill=hexc("2f6fd0"), outline=OUTLINE)   # pendant
    return img


def item_coins():
    img, d = _canvas(32, 32)
    gold = hexc("e8b830")
    for (x, y) in ((5, 21), (15, 22), (10, 16), (20, 15), (13, 9)):
        d.ellipse([x, y, x + 9, y + 5], fill=gold, outline=OUTLINE)
        d.line([x + 2, y + 2, x + 6, y + 2], fill=hexc("fff0a0"))
    return img


def item_watch():
    img, d = _canvas(32, 32)
    d.rectangle([13, 3, 18, 9], fill=hexc("5a3422"), outline=OUTLINE)
    d.rectangle([13, 23, 18, 29], fill=hexc("5a3422"), outline=OUTLINE)
    d.ellipse([7, 8, 24, 25], fill=hexc("e8b830"), outline=OUTLINE)
    d.ellipse([10, 11, 21, 22], fill=hexc("f4f0ea"), outline=hexc("9a7a20"))
    d.line([15, 16, 15, 12], fill=OUTLINE); d.line([15, 16, 19, 16], fill=OUTLINE)
    return img


def item_ring():
    img, d = _canvas(32, 32)
    d.ellipse([7, 10, 24, 28], outline=hexc("e8b830"), width=3)
    d.ellipse([6, 9, 25, 29], outline=OUTLINE)
    d.polygon([(16, 2), (21, 7), (16, 12), (11, 7)], fill=hexc("9fe4ff"), outline=OUTLINE)
    d.line([16, 3, 16, 10], fill=(255, 255, 255, 255))
    return img


def item_key():
    img, d = _canvas(32, 32)
    red = hexc("d83040")
    d.ellipse([3, 4, 13, 14], fill=red, outline=OUTLINE); d.ellipse([6, 7, 10, 11], fill=(0, 0, 0, 0), outline=OUTLINE)
    d.rectangle([12, 8, 27, 10], fill=red, outline=OUTLINE)
    d.rectangle([22, 10, 24, 15], fill=red, outline=OUTLINE); d.rectangle([26, 10, 28, 14], fill=red, outline=OUTLINE)
    d.line([13, 8, 26, 8], fill=shade(red, 0.5))
    return img


def item_diamond():
    img, d = _canvas(32, 32)
    c = hexc("bfe9ff")
    d.polygon([(8, 4), (24, 4), (30, 12), (16, 29), (2, 12)], fill=c, outline=OUTLINE)
    d.polygon([(8, 4), (24, 4), (21, 12), (11, 12)], fill=hexc("f4fcff"))
    d.polygon([(2, 12), (11, 12), (16, 29)], fill=hexc("8fd0f0"))
    d.polygon([(21, 12), (30, 12), (16, 29)], fill=hexc("6fb0e0"))
    d.polygon([(11, 12), (21, 12), (16, 29)], fill=hexc("a8dcfa"))
    d.line([8, 4, 11, 12], fill=(255, 255, 255, 255)); d.line([24, 4, 21, 12], fill=(255, 255, 255, 255))
    d.point([10, 7], fill=(255, 255, 255, 255)); d.point([11, 7], fill=(255, 255, 255, 255))
    return img


ITEMS = ["gold_bar", "ruby", "emerald", "sapphire", "pearls", "coins", "watch", "ring", "key_red", "diamond"]


def make_items_atlas(path):
    makers = [item_gold_bar, lambda: _gem(hexc("e0204a")), lambda: _gem(hexc("20b060"), "emerald"),
              lambda: _gem(hexc("2f6fe0")), item_pearls, item_coins, item_watch, item_ring, item_key, item_diamond]
    img = Image.new("RGBA", (32 * len(makers), 32), (0, 0, 0, 0))
    for i, m in enumerate(makers):
        img.paste(m(), (i * 32, 0))
    img.save(path)
    print("saved", path)


def make_misc(path_cam, path_mat):
    # Security camera head, pointing RIGHT (rotated in code). 24x16.
    img, d = _canvas(24, 16)
    steel = hexc("8a92a0")
    d.polygon([(2, 3), (17, 3), (22, 6), (22, 10), (17, 13), (2, 13)], fill=steel, outline=OUTLINE)
    d.rectangle([3, 4, 16, 5], fill=shade(steel, 0.35))
    d.rectangle([17, 5, 21, 10], fill=hexc("1a2230"), outline=OUTLINE)
    d.point([19, 7], fill=hexc("ff3040")); d.point([20, 7], fill=hexc("ff8090"))
    d.rectangle([0, 6, 2, 10], fill=hexc("4a5260"), outline=OUTLINE)
    img.save(path_cam)
    # Exit mat: green floor mat with an arrow, 64x32.
    img, d = _canvas(64, 32)
    d.rectangle([1, 1, 62, 30], fill=hexc("1f7a46"), outline=hexc("0f3f24"))
    d.rectangle([3, 3, 60, 28], outline=hexc("5fd08a"))
    d.polygon([(32, 24), (22, 13), (28, 13), (28, 7), (36, 7), (36, 13), (42, 13)], fill=hexc("e8f8ee"), outline=hexc("0f3f24"))
    img.save(path_mat)
    print("saved", path_cam, path_mat)
