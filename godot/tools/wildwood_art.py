"""Original pixel-art painters for the starting village and Wildwood forest (16 px grid).

Everything is drawn pixel by pixel from code: no third-party sheets are read here.
Light always falls from the upper left. Ramps run dark to light.
"""
from __future__ import annotations

import math
import random

import biome_art as art
from biome_art import T, Canvas, noise, rgb

INK = "#2b2330"
OAK = ["#24492f", "#2f6236", "#44803c", "#66a045", "#93c257"]
MOSS_OAK = ["#1f4034", "#28563c", "#377245", "#52904b", "#7db25a"]
LIME = ["#3c5f2c", "#55803a", "#76a143", "#9dc053", "#c9dc74"]
WILLOW = ["#335b3c", "#437547", "#5f9250", "#86ae5d", "#b3cc76"]
BLOSSOM = ["#8b4767", "#b76182", "#dc8aa2", "#f1b3bf", "#fddcdb"]
GOLD = ["#8a5426", "#b57a2c", "#d9a23a", "#f0c558", "#fbe48d"]
BARK = ["#3b2a2b", "#5c4035", "#7f5a42", "#a37a55"]
BIRCH = ["#6d6a70", "#a9a7a3", "#d6d3c8", "#f2efe2"]
STONE = ["#4c4f5c", "#6b6f79", "#8f9396", "#b5b7b0", "#d8d6c8"]
WARM_STONE = ["#5b5052", "#7d6f69", "#a09183", "#c2b39d", "#ddd0b6"]
TIMBER = ["#3d2a2a", "#5e4034", "#80583f", "#a5774f"]
PLASTER = ["#b99a74", "#d9bf94", "#eddbb4", "#f8edcf"]
ROOFS = {
    "terracotta": ["#6d2f2c", "#933f31", "#b85a3b", "#d67c4b", "#eba566"],
    "blue": ["#263a5c", "#33527a", "#477199", "#6795b4", "#94bccd"],
    "moss": ["#2f4a35", "#416541", "#5a824d", "#7ba05c", "#a5bd74"],
    "plum": ["#432e55", "#5f4173", "#7f5a90", "#a47da9", "#c8a6c3"],
    "slate": ["#30333f", "#454955", "#5f646d", "#7e8486", "#a4a8a1"],
    "honey": ["#74451f", "#9c6428", "#c18636", "#dda850", "#f1cb7c"],
}
PETALS = {
    "red": ("#c33b3e", "#ef7163"), "yellow": ("#dc9c2e", "#fbd960"), "white": ("#cfd5da", "#ffffff"),
    "blue": ("#4a6cc0", "#8bb1ef"), "pink": ("#cf5b8b", "#f6a3bb"), "violet": ("#7b4fae", "#b48be0"), "orange": ("#cc6128", "#f79a47"),
}


def pick(ramp: list[str], light: float) -> str:
    return ramp[min(len(ramp) - 1, max(0, int(light * len(ramp))))]


def chance(x: int, y: int, seed: int = 0) -> float:
    """Stable per-pixel hash in 0..1."""
    n = (x * 374761393 + y * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def paste(c: Canvas, part: Canvas, ox: int = 0, oy: int = 0) -> None:
    for (x, y), color in part.px.items():
        if 0 <= x + ox < c.w and 0 <= y + oy < c.h:
            c.px[(x + ox, y + oy)] = color


def ellipse(c: Canvas, cx: float, cy: float, rx: float, ry: float, color: str) -> None:
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1:
                c.set(x, y, color)


# --- plants -----------------------------------------------------------------

def crown(c: Canvas, cx: float, cy: float, rx: float, ry: float, ramp: list[str], seed: int, clump: float = 6.0, rim: str | None = None) -> None:
    """A leaf mass built from separately lit clumps, so the tree reads as foliage and not as a ball."""
    rng = random.Random(seed)
    part = Canvas(1, 1)
    part.w, part.h = c.w, c.h
    clumps = []
    for ring, count in ((0.0, 1), (0.42, 6), (0.80, 12)):
        for i in range(count):
            a = math.tau * (i + rng.uniform(-0.25, 0.25)) / count + ring * 3
            clumps.append((cx + math.cos(a) * rx * ring, cy + math.sin(a) * ry * ring, clump * rng.uniform(0.82, 1.2)))
    clumps.sort(key=lambda k: k[1])
    for bx, by, r in clumps:
        glow = 0.50 - (bx - cx) / rx * 0.17 - (by - cy) / ry * 0.27
        for y in range(int(by - r) - 1, int(by + r) + 2):
            for x in range(int(bx - r) - 1, int(bx + r) + 2):
                nx, ny = (x + 0.5 - bx) / r, (y + 0.5 - by) / (r * 0.86)
                d = math.hypot(nx, ny) + (chance(x // 2, y // 2, seed) - 0.5) * 0.34
                if d > 1:
                    continue
                light = glow - nx * 0.20 - ny * 0.34 + (chance(x // 2, y, seed + 5) - 0.5) * 0.20
                if d > 0.80 and ny > 0.1:
                    light -= 0.24
                part.set(x, y, pick(ramp, light))
    part.outline(rim or ramp[0])
    paste(c, part)


def trunk(c: Canvas, cx: float, base: int, top: float, width: int, ramp: list[str], lean: float = 0.0, seed: int = 1) -> None:
    for y in range(int(top), base + 1):
        t = (base - y) / max(1, base - top)
        half = width / 2 * (1 - 0.32 * t) + (1.8 if y > base - 2 else 0.9 if y > base - 4 else 0)
        mid = cx + lean * t
        for x in range(math.floor(mid - half), math.ceil(mid + half)):
            u = (x + 0.5 - mid + half) / (2 * half)
            light = 0.88 - u * 0.75 + (chance(x, y // 4, seed) - 0.5) * 0.30
            c.set(x, y, pick(ramp, light))
        c.set(math.floor(mid - half) - 1, y, ramp[0])
        c.set(math.ceil(mid + half), y, ramp[0])


def tree(w: int, h: int, seed: int, ramp: list[str], bark: list[str] = BARK, fruit: tuple[str, str] | None = None, slim: bool = False, droop: bool = False) -> Canvas:
    c = Canvas(w, h)
    rng = random.Random(seed)
    cx, base = c.w / 2, c.h - 4
    c.shadow(cx + 1, base, c.w * 0.37, 4, "#14261f", 90)
    lean = rng.uniform(-1.5, 1.5)
    trunk(c, cx, base, c.h * 0.45, 4 if slim else 6 if w < 4 else 8, bark, lean, seed)
    if bark is BIRCH:
        for y in range(int(c.h * 0.5), base, 4):
            c.rect(int(cx) - 1 + (y // 4) % 2, y, int(cx) + 1 + (y // 4) % 2, y + 1, "#4b4650")
    rx, ry = c.w * (0.30 if slim else 0.36), c.h * (0.33 if slim else 0.29)
    cy = c.h * 0.36
    crown(c, cx + lean * 0.5, cy, rx, ry, ramp, seed, c.w * (0.15 if w > 2 else 0.18))
    if droop:
        bottom: dict[int, int] = {}
        for x, y in c.px:
            if y < cy + ry * 1.25:
                bottom[x] = max(bottom.get(x, 0), y)
        for x, y in bottom.items():
            if x % 3 == 0 and abs(x - cx) > 5:
                for i in range(rng.randint(7, 15)):
                    c.set(x + (1 if i % 6 > 3 else 0), y + i - 2, ramp[3 if i % 4 == 0 else 2])
                    c.set(x + 1 + (1 if i % 6 > 3 else 0), y + i - 2, ramp[1])
    if fruit:
        spots = [p for p in c.px if p[1] < cy + ry and math.hypot((p[0] - cx) / rx, (p[1] - cy) / ry) < 0.95]
        spots.sort()
        for x, y in rng.sample(spots, 8 if w < 4 else 14):
            c.rect(x, y, x + 2, y + 2, fruit[0])
            c.set(x, y, fruit[1])
    return c


def spruce(w: int, h: int, seed: int, ramp: list[str]) -> Canvas:
    c = Canvas(w, h)
    cx, base = c.w / 2, c.h - 4
    c.shadow(cx + 1, base, c.w * 0.36, 3.5, "#14261f", 90)
    trunk(c, cx, base, base - 9, 4, BARK)
    tiers = 5 if h > 3 else 4
    top, bottom = 2, base - 4
    part = Canvas(w, h)
    step = (bottom - top) / (tiers + 0.6)
    for tier in reversed(range(tiers)):
        y0, tall = top + tier * step, step * 1.65
        half_max = c.w * 0.47 * (0.34 + 0.66 * (tier + 1) / tiers)
        for y in range(int(y0), int(y0 + tall) + 3):
            t = max(0, (y - y0) / tall)
            for x in range(c.w):
                dx = x + 0.5 - cx
                half = 0.7 + half_max * t ** 0.9
                fringe = 1.8 * (chance(x // 2, tier, seed) - 0.35) + (1 - abs(dx) / half_max) * 2
                if abs(dx) > half or y > y0 + tall + fringe - 1.5:
                    continue
                light = 0.70 - dx / half_max * 0.30 - t * 0.38 + (chance(x // 2, y // 2, seed) - 0.5) * 0.28
                if y > y0 + tall + fringe - 3:
                    light -= 0.18
                part.set(x, y, pick(ramp, light))
    part.outline("#17352f")
    paste(c, part)
    return c


def shrub(w: int, seed: int, ramp: list[str], berries: tuple[str, str] | None = None) -> Canvas:
    c = Canvas(w, 2 if w > 1 else 1)
    cx, base = c.w / 2, c.h - 3
    c.shadow(cx, base, c.w * 0.44, 2.6, "#14261f", 80)
    if w > 1:
        crown(c, cx, base - 7, c.w * 0.33, 6, ramp, seed, 5.0)
    else:
        crown(c, cx, base - 4, 4.6, 3.4, ramp, seed, 3.2)
    if berries:
        rng = random.Random(seed)
        spots = sorted(p for p in c.px if 3 < p[0] < c.w - 4 and p[1] < base - 3)
        for x, y in rng.sample(spots, 5 * w):
            c.set(x, y, berries[0])
            c.set(x, y - 1, berries[1])
    return c


def fern(seed: int, ramp: list[str]) -> Canvas:
    c = Canvas(1, 1)
    c.shadow(8, 13, 6, 2, "#14261f", 60)
    for i, a in enumerate((-2.75, -2.2, -1.57, -0.95, -0.4)):
        for s in range(8):
            x, y = 8 + math.cos(a) * s * 0.95, 13 + math.sin(a) * s + (s * s) * 0.045
            c.set(x, y, ramp[2])
            if s > 1:
                c.set(x, y - 1, ramp[3 if i < 3 else 2])
                c.set(x, y + 1, ramp[1])
    return c


def bloom(c: Canvas, x: int, y: int, petals: tuple[str, str], heart: str = "#ffe07a") -> None:
    """Four-petal flower, lit from the upper left."""
    for ox, oy in ((1, 0), (0, 1), (1, 1)):
        c.set(x + ox, y + oy, petals[0])
    for ox, oy in ((0, -1), (-1, 0), (-1, -1), (1, -1), (-1, 1)):
        c.set(x + ox, y + oy, petals[1])
    c.set(x, y, heart)


def meadow_flowers(seed: int, colors: list[str], count: int = 4) -> Canvas:
    c, rng = Canvas(1, 1), random.Random(seed)
    spots = [(3, 4), (10, 3), (6, 8), (13, 8), (3, 12), (10, 12)]
    rng.shuffle(spots)
    for x, y in sorted(spots[:count], key=lambda p: p[1]):
        c.set(x, y + 2, "#3f7436")
        c.set(x + 1, y + 2, "#5d9643")
        bloom(c, x, y, PETALS[rng.choice(colors)])
    return c


def flower_bed(seed: int, colors: list[str], w: int = 1) -> Canvas:
    """Dense planted bed edged with low timber; neighbouring tiles join into one border."""
    c = Canvas(w, 1)
    for x in range(c.w):
        c.set(x, 1, OAK[1 if x % 3 else 2])
        for y in range(2, 13):
            c.set(x, y, pick(OAK, 0.10 + chance(x // 2, y // 2, seed) * 0.55 + (0.12 if y < 5 else 0)))
        c.set(x, 13, TIMBER[3 if x % 8 else 0])
        c.set(x, 14, TIMBER[2 if x % 8 else 0])
        c.set(x, 15, TIMBER[0])
    for row, y in enumerate((3, 7, 11)):
        for i, x in enumerate(range(2 + row % 2 * 2, c.w, 4)):
            bloom(c, x, y, PETALS[colors[(i + row) % len(colors)]])
    return c


def planter(colors: list[str]) -> Canvas:
    """Half barrel overflowing with flowers."""
    c = Canvas(1, 2)
    c.shadow(8, 30, 7, 2, "#14261f", 90)
    for y in range(22, 31):
        half = 6 - (y > 28)
        for x in range(8 - half, 8 + half):
            c.set(x, y, STONE[2] if y == 25 else pick(TIMBER, 0.95 - (x - 2) / 13 - (0.2 if x % 3 == 0 else 0)))
    crown(c, 8, 17, 5.2, 4.2, OAK, 7, 3.4)
    c.outline(INK)
    for i, (x, y) in enumerate(((5, 14), (10, 13), (4, 19), (8, 17), (12, 18), (8, 21))):
        bloom(c, x, y, PETALS[colors[i % len(colors)]])
    return c


def bunting() -> Canvas:
    """Festive flags on a sagging line, strung between two poles across the square."""
    c = Canvas(6, 2)
    flags = (("#c9483d", "#ea7a5a"), ("#dc9c2e", "#fbd960"), ("#477199", "#94bccd"), ("#cfd5da", "#ffffff"), ("#5a824d", "#a5bd74"))
    for x in range(c.w):
        t = x / (c.w - 1)
        y = 3 + int(9 * 4 * t * (1 - t))
        c.set(x, y, "#efe3c6")
        k = x % 10
        if k < 8:
            for d in range(1, 10 - abs(k * 2 - 7)):
                c.set(x, y + d, flags[(x // 10) % 5][1 if k < 4 else 0])
    return c


def hedge(seed: int, blossoms: str | None = None) -> Canvas:
    c = Canvas(1, 1)
    for x in range(16):
        top = 2 + int(chance(x // 3, 0, seed) * 2)
        for y in range(top, 15):
            light = 0.85 - (y - top) / 13 + (chance(x // 2, y // 2, seed) - 0.5) * 0.45
            c.set(x, y, pick(OAK, light))
        c.set(x, 14, OAK[0])
        c.set(x, top - 1, OAK[0])
    if blossoms:
        for x, y in ((3, 6), (9, 4), (13, 8), (6, 10)):
            bloom(c, x, y, PETALS[blossoms])
    return c


def reeds(seed: int) -> Canvas:
    c, rng = Canvas(1, 2), random.Random(seed)
    for i in range(7):
        x = 2 + i * 2
        tall = rng.randint(13, 24)
        for s in range(tall):
            c.set(x + (x - 8) * 0.12 * s / 10, 30 - s, ["#4d7a3a", "#6d9945", "#8fb556"][(i + s // 7) % 3])
        if i % 2:
            c.rect(x + int((x - 8) * 0.12 * tall / 10), 30 - tall - 4, x + 2 + int((x - 8) * 0.12 * tall / 10), 31 - tall, "#7a4a2e")
    return c


def lily(seed: int, flower: bool) -> Canvas:
    c = Canvas(1, 1)
    for cx, cy, r in ((5, 6, 4.2), (11, 11, 3.6)) if seed % 2 else ((8, 8, 5),):
        ellipse(c, cx, cy + 1, r, r * 0.7, "#2b6b52")
        ellipse(c, cx, cy, r, r * 0.7, "#5a9b4b")
        ellipse(c, cx - 1, cy - 0.8, r * 0.55, r * 0.35, "#83bb5a")
        c.set(cx + 2, cy, "#3a8a83")
        c.set(cx + 3, cy, "#3a8a83")
    if flower:
        for ox, oy in ((-2, 0), (2, 0), (0, -2), (-1, -1), (1, -1), (0, 1)):
            c.set(8 + ox, 6 + oy, "#f7c6d8")
        c.rect(7, 5, 9, 7, "#fff1f4")
        c.set(8, 6, "#ffd45e")
    return c


def crop(kind: str, seed: int) -> Canvas:
    c, rng = Canvas(1, 1), random.Random(seed)
    c.shadow(8, 13, 6, 2, "#2b1c1c", 80)
    if kind == "cabbage":
        for r, col in ((6, "#3d7440"), (5, "#5c9a4c"), (3.6, "#83bb5c"), (2, "#b5d982")):
            ellipse(c, 8, 9, r, r * 0.82, col)
        for i in range(5):
            c.set(8 - i, 9 - i // 2, "#cfe6a0")
    elif kind == "carrot":
        for x in (4, 11):
            c.rect(x - 1, 11, x + 2, 14, "#df7a30")
            c.set(x - 1, 11, "#f6a251")
            for ox, s in ((-2, 5), (0, 7), (2, 5)):
                for i in range(s):
                    c.set(x + ox * i / 5, 11 - i, "#5f9f49" if i % 2 else "#83bd5a")
    elif kind == "wheat":
        for i in range(8):
            x = 1 + i * 2
            tall = rng.randint(9, 13)
            for s in range(tall):
                c.set(x + (1 if s > 8 else 0), 14 - s, "#b98a35" if s < 6 else "#e3bb53")
            c.set(x, 14 - tall, "#f8df8a")
            c.set(x + 1, 13 - tall + 3, "#f8df8a")
    elif kind == "pumpkin":
        for x, y in ((3, 12), (13, 6), (12, 13)):
            ellipse(c, x, y, 3, 2, "#4c8443")
        ellipse(c, 8, 9, 6, 5, "#a34d23")
        ellipse(c, 7.6, 8.6, 5.2, 4.3, "#db7a2f")
        ellipse(c, 6, 7.4, 2, 3, "#f3a34a")
        c.rect(10, 5, 11, 13, "#b95d27")
        c.rect(7, 2, 9, 5, "#5d7a3a")
    elif kind == "tomato":
        c.rect(7, 1, 8, 14, "#8d6844")
        ellipse(c, 8, 8, 5.5, 5, "#3a7340")
        ellipse(c, 7, 6.5, 4, 3.4, "#5b9a4a")
        for x, y in ((4, 8), (9, 5), (11, 10), (7, 11)):
            c.rect(x, y, x + 2, y + 2, "#d2413b")
            c.set(x, y, "#f98d70")
    return c


def sunflower(seed: int) -> Canvas:
    c = Canvas(1, 2)
    c.shadow(8, 30, 5, 2, "#14261f", 70)
    c.rect(7, 13, 9, 30, "#4b843c")
    c.rect(7, 13, 8, 30, "#74a94b")
    ellipse(c, 4, 22, 3, 2, "#5d9643")
    ellipse(c, 12, 18, 3, 2, "#4b843c")
    for i in range(12):
        a = math.tau * i / 12
        ellipse(c, 8 + math.cos(a) * 5, 8 + math.sin(a) * 5, 1.6, 1.6, "#f3bd3c" if i % 2 else "#ffdc62")
    ellipse(c, 8, 8, 3.6, 3.6, "#6d3f26")
    ellipse(c, 7.4, 7.4, 2, 2, "#8d5a33")
    return c


def stump(seed: int) -> Canvas:
    c = Canvas(1, 1)
    c.shadow(8, 13, 7.5, 2.5, "#14261f", 80)
    trunk(c, 8, 13, 6, 10, BARK, 0, seed)
    ellipse(c, 8, 6, 6, 3, BARK[0])
    ellipse(c, 8, 5.6, 5.2, 2.4, "#d1a26f")
    ellipse(c, 8, 5.6, 3.2, 1.4, "#ab7c50")
    ellipse(c, 8, 5.6, 1.6, 0.8, "#d1a26f")
    c.set(3, 11, "#7fae4e")
    c.set(4, 12, "#5d9643")
    return c


def leaf_litter(seed: int, colors: list[str], count: int = 7) -> Canvas:
    c, rng = Canvas(1, 1), random.Random(seed)
    for _ in range(count):
        x, y = rng.randint(1, 13), rng.randint(1, 13)
        color = rng.choice(colors)
        c.set(x, y, color)
        c.set(x + 1, y + rng.randint(-1, 1), color)
    return c


def grass_blades(seed: int, ramp: list[str], count: int = 3) -> Canvas:
    c, rng = Canvas(1, 1), random.Random(seed)
    for _ in range(count):
        x, y = rng.randint(2, 12), rng.randint(6, 13)
        for ox, tall in ((-1, 3), (0, 5), (1, 4), (2, 2)):
            for s in range(tall):
                c.set(x + ox + (1 if ox > 0 and s > 2 else -1 if ox < 0 and s > 1 else 0), y - s, ramp[min(len(ramp) - 1, s // 2 + 1)])
    return c


# --- architecture -------------------------------------------------------------

def shingle(ramp: list[str], x: int, y: int, light: float, seed: int, pitch: int = 5) -> str:
    row = y // pitch
    col = (x + (row % 2) * 4) // 7
    v = light + (chance(col, row, seed) - 0.5) * 0.24
    if y % pitch == pitch - 1:
        v -= 0.30
    elif y % pitch == 0:
        v += 0.13
    if (x + (row % 2) * 4) % 7 == 0 and y % pitch > 0:
        v -= 0.20
    return pick(ramp, v)


def masonry(c: Canvas, x0: int, y0: int, x1: int, y1: int, ramp: list[str], seed: int = 1, brick: int = 8, course: int = 5) -> None:
    for y in range(y0, y1):
        for x in range(x0, x1):
            row = (y - y0) // course
            shift = x - x0 + (row % 2) * (brick // 2)
            v = 0.62 + (chance(shift // brick, row, seed) - 0.5) * 0.34 - (x - x0) / max(1, x1 - x0) * 0.16
            if (y - y0) % course == course - 1 or shift % brick == 0:
                v -= 0.36
            elif (y - y0) % course == 0:
                v += 0.17
            c.set(x, y, pick(ramp, v))


def plaster(c: Canvas, x0: int, y0: int, x1: int, y1: int, ramp: list[str], seed: int = 1) -> None:
    for y in range(y0, y1):
        for x in range(x0, x1):
            v = 0.74 - (x - x0) / max(1, x1 - x0) * 0.20 + (chance(x // 3, y // 2, seed) - 0.5) * 0.16
            c.set(x, y, pick(ramp, v))


def planks(c: Canvas, x0: int, y0: int, x1: int, y1: int, ramp: list[str], seed: int = 1, vertical: bool = True, wide: int = 5) -> None:
    for y in range(y0, y1):
        for x in range(x0, x1):
            u, v = (x - x0, y) if vertical else (y - y0, x)
            light = 0.62 + (chance(u // wide, 0, seed) - 0.5) * 0.3 + (chance(u, v // 5, seed) - 0.5) * 0.14
            if u % wide == wide - 1:
                light -= 0.42
            elif u % wide == 0:
                light += 0.12
            c.set(x, y, pick(ramp, light))


def beam(c: Canvas, x0: int, y0: int, x1: int, y1: int) -> None:
    c.rect(x0, y0, x1, y1, TIMBER[1])
    if x1 - x0 >= y1 - y0:
        c.rect(x0, y0, x1, y0 + 1, TIMBER[3])
        c.rect(x0, y1 - 1, x1, y1, TIMBER[0])
    else:
        c.rect(x0, y0, x0 + 1, y1, TIMBER[3])
        c.rect(x1 - 1, y0, x1, y1, TIMBER[0])


def brace(c: Canvas, x0: int, y0: int, x1: int, y1: int) -> None:
    steps = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(steps + 1):
        x, y = round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps)
        c.rect(x, y, x + 2, y + 1, TIMBER[2])
        c.set(x + 2, y, TIMBER[0])


def window(c: Canvas, x: int, y: int, w: int = 11, h: int = 11, shutters: tuple[str, str] | None = None, box: list[str] | None = None, lit: bool = True) -> None:
    """Glowing mullioned window; optional shutters and a flower box."""
    c.rect(x - 1, y - 1, x + w + 1, y + h + 1, TIMBER[0])
    c.rect(x, y, x + w, y + h, TIMBER[2])
    for py in range(y + 1, y + h - 1):
        for px in range(x + 1, x + w - 1):
            t = (py - y) / h
            if lit:
                color = "#fff0a8" if t < 0.35 else "#ffd36a" if t < 0.7 else "#ec9d48"
            else:
                color = "#a9dbe0" if t < 0.35 else "#6cabc0" if t < 0.7 else "#4a819f"
            c.set(px, py, color)
    c.rect(x + w // 2, y + 1, x + w // 2 + 1, y + h - 1, TIMBER[1])
    c.rect(x + 1, y + h // 2, x + w - 1, y + h // 2 + 1, TIMBER[1])
    c.set(x + 2, y + 2, "#ffffff")
    c.set(x + 3, y + 1, "#ffffff")
    c.rect(x - 2, y + h, x + w + 2, y + h + 1, TIMBER[3])
    c.rect(x - 2, y + h + 1, x + w + 2, y + h + 2, TIMBER[0])
    if shutters:
        for sx in (x - 6, x + w + 1):
            c.rect(sx, y - 1, sx + 5, y + h + 1, shutters[0])
            c.rect(sx, y - 1, sx + 1, y + h + 1, shutters[1])
            for sy in range(y + 1, y + h, 3):
                c.rect(sx + 1, sy, sx + 4, sy + 1, shutters[1])
    if box:
        c.rect(x - 2, y + h + 1, x + w + 2, y + h + 5, TIMBER[2])
        c.rect(x - 2, y + h + 4, x + w + 2, y + h + 5, TIMBER[0])
        for px in range(x - 2, x + w + 2):
            c.set(px, y + h, OAK[1 + px % 3])
            if px % 3 == 0:
                bloom(c, px, y + h - 1, PETALS[box[(px // 3) % len(box)]])


def round_window(c: Canvas, cx: int, cy: int, r: int, ears: bool = True) -> None:
    """Cat-face window: two ears on a round frame, the village's own motif."""
    if ears:
        for side in (-1, 1):
            c.poly([(cx + side * r * 1.05, cy - r * 0.3), (cx + side * r * 0.95, cy - r - 4), (cx + side * r * 0.1, cy - r)], TIMBER[1])
    ellipse(c, cx, cy, r + 1.5, r + 1.5, TIMBER[0])
    ellipse(c, cx, cy, r + 0.6, r + 0.6, TIMBER[3])
    ellipse(c, cx, cy, r - 0.6, r - 0.6, "#f0a850")
    ellipse(c, cx - 0.6, cy - 0.8, r - 1.8, r - 1.8, "#ffe38a")
    c.rect(cx - 1, cy - r + 1, cx, cy + r, TIMBER[1])
    c.rect(cx - r + 1, cy, cx + r - 1, cy + 1, TIMBER[1])


def door(c: Canvas, cx: int, base: int, w: int = 13, h: int = 21, color: tuple[str, str, str] = ("#5c3527", "#87502f", "#b27742")) -> None:
    x0, y0 = cx - w // 2, base - h
    c.rect(x0 - 3, base - 1, x0 + w + 3, base + 2, STONE[3])
    c.rect(x0 - 3, base + 1, x0 + w + 3, base + 2, STONE[1])
    for y in range(y0 - 2, base):
        for x in range(x0 - 2, x0 + w + 2):
            dx = abs(x + 0.5 - cx - 0.0) / (w / 2 + 2)
            if y < y0 + 4 and dx > math.sqrt(max(0, 1 - ((y0 + 4 - y) / 7) ** 2)):
                continue
            inner = x0 <= x < x0 + w and y >= y0 and not (y < y0 + 3 and dx > 0.62)
            if inner:
                shade = color[0] if (x - x0) % 4 == 3 else color[2] if (x - x0) % 4 == 0 else color[1]
                c.set(x, y, shade)
            else:
                c.set(x, y, STONE[3] if (x + y) % 5 else STONE[1])
    c.rect(x0, y0 + 7, x0 + w, y0 + 8, "#33262c")
    c.rect(x0, base - 6, x0 + w, base - 5, "#33262c")
    c.rect(x0 + w - 4, base - 11, x0 + w - 2, base - 9, "#ffd36a")
    c.rect(cx - 2, y0 + 2, cx + 2, y0 + 5, "#ffd36a")
    c.set(cx - 2, y0 + 1, "#33262c")
    c.set(cx + 1, y0 + 1, "#33262c")


def lamp(c: Canvas, x: int, y: int) -> None:
    c.rect(x, y, x + 5, y + 1, INK)
    c.rect(x + 1, y + 1, x + 5, y + 7, INK)
    c.rect(x + 2, y + 2, x + 4, y + 6, "#ffd36a")
    c.set(x + 2, y + 3, "#fff6c9")


def ivy(c: Canvas, x0: int, y0: int, x1: int, y1: int, seed: int) -> None:
    for x in range(x0, x1):
        reach = y0 + (y1 - y0) * (0.35 + 0.65 * chance(x // 3, 1, seed))
        for y in range(y0, int(reach)):
            if chance(x // 2, y // 2, seed) > 0.24 and (x, y) in c.px:
                c.set(x, y, pick(OAK, 0.30 + chance(x, y, seed) * 0.55))


def gable(c: Canvas, cx: int, apex: int, half: int, eave: int, base: int, roof: list[str], wall: str, seed: int, window_kind: str = "cat") -> None:
    """Front-facing gable: wall under two heavy roof slopes."""
    slope = (eave - apex) / half
    for y in range(apex, base):
        for x in range(cx - half + 3, cx + half - 3):
            if y > apex + abs(x + 0.5 - cx) * slope + 2:
                light = 0.76 - (x - cx + half) / (2 * half) * 0.2 + (chance(x // 3, y // 2, seed) - 0.5) * 0.14
                if wall == "stone":
                    row = y // 5
                    joint = y % 5 == 4 or (x + row % 2 * 4) % 8 == 0
                    c.set(x, y, pick(WARM_STONE, light - (0.34 if joint else 0) + (chance((x + row % 2 * 4) // 8, row, seed) - 0.5) * 0.2))
                else:
                    c.set(x, y, pick(PLASTER, light))
    if wall != "stone":
        beam(c, cx - half + 4, eave - 1, cx + half - 4, eave + 2)
        for side in (-1, 1):
            brace(c, cx + side * int(half * 0.62), eave - 2, cx + side * 3, int(eave - (eave - apex) * 0.52))
    # Slopes, painted last so they overhang the wall.
    for x in range(cx - half - 1, cx + half + 1):
        d = abs(x + 0.5 - cx)
        top = apex + d * slope
        for i in range(8):
            y = int(top) - 2 + i
            v = (0.80 if x < cx else 0.50) - i * 0.055
            if (int(d * 1.2)) % 6 == 0:
                v -= 0.22
            c.set(x, y, pick(roof, v))
        c.set(x, int(top) - 3, INK)
        c.set(x, int(top) + 6, INK)
        c.set(x, int(top) + 7, PLASTER[0] if wall != "stone" else WARM_STONE[0])
    c.rect(cx - 2, apex - 6, cx + 2, apex + 3, roof[3])
    c.rect(cx + 1, apex - 6, cx + 2, apex + 3, roof[0])
    if window_kind == "cat":
        round_window(c, cx, int(apex + (eave - apex) * 0.62) + 2, 5)
    elif window_kind == "small":
        window(c, cx - 4, int(apex + (eave - apex) * 0.52), 9, 9)


def chimney(c: Canvas, x: int, y: int, h: int, ramp: list[str] = WARM_STONE) -> None:
    masonry(c, x, y, x + 10, y + h, ramp, x, 5, 4)
    c.rect(x - 1, y, x + 11, y + 3, ramp[3])
    c.rect(x - 1, y + 2, x + 11, y + 3, ramp[0])
    c.rect(x + 2, y - 2, x + 8, y, INK)
    for i in range(h):
        c.set(x - 1, y + 3 + i, INK)
        c.set(x + 10, y + 3 + i, INK)


def ears(c: Canvas, x: int, y: int, roof: list[str], size: int = 9) -> None:
    """Ridge ornament shaped like a cat's ear."""
    c.poly([(x - size * 0.6, y + 3), (x, y - size), (x + size * 0.6, y + 3)], INK)
    c.poly([(x - size * 0.42, y + 3), (x, y - size + 3), (x + size * 0.42, y + 3)], roof[3])
    c.poly([(x, y + 3), (x, y - size + 3), (x + size * 0.42, y + 3)], roof[1])


def house(w: int, h: int, seed: int, roof_name: str, *, wall: str = "plaster", wall_h: int = 32, door_x: int | None = None, windows: tuple[int, ...] = (), gable_x: int | None = None,
          gable_half: int = 24, chimney_x: int | None = None, shutters: tuple[str, str] | None = ("#3f6f78", "#5f97a0"), box: list[str] | None = None, vines: tuple[int, int] | None = None,
          has_ears: bool = True, door_color: tuple[str, str, str] = ("#5c3527", "#87502f", "#b27742"), side: int = 5) -> Canvas:
    """Cottage in three-quarter view. The bottom three pixels are ground shadow."""
    c = Canvas(w, h)
    roof = ROOFS[roof_name]
    base, left, right = c.h - 5, side + 3, c.w - side - 3
    eave = base - wall_h
    top = 14
    c.shadow(c.w / 2 + 2, base, c.w * 0.49, 5, "#14261f", 105)
    if wall == "stone":
        masonry(c, left, eave - 2, right, base, WARM_STONE, seed)
    elif wall == "planks":
        planks(c, left, eave - 2, right, base, TIMBER, seed)
    else:
        plaster(c, left, eave - 2, right, base, PLASTER, seed)
        for x in (left, right - 3):
            beam(c, x, eave, x + 3, base)
        beam(c, left, eave + 2, right, eave + 5)
    masonry(c, left - 1, base - 6, right + 1, base + 1, STONE, seed + 3, 9, 7)
    c.rect(left - 1, base - 7, right + 1, base - 6, INK)
    c.rect(left - 2, eave, left - 1, base + 1, INK)
    c.rect(right + 1, eave, right + 2, base + 1, INK)
    # Main roof: a hipped slope with a lit ridge.
    if chimney_x is not None:
        chimney(c, chimney_x, 3, 22)
    ridge_in = 7
    for y in range(top, eave + 4):
        t = (y - top) / (eave + 3 - top)
        inset = side - 3 + ridge_in * (1 - t) ** 1.4
        for x in range(int(inset), c.w - int(inset)):
            light = 0.70 - (x / c.w) * 0.24 - t * 0.10
            c.set(x, y, shingle(roof, x, y - top, light, seed))
        c.set(int(inset) - 1, y, INK)
        c.set(c.w - int(inset), y, INK)
        c.set(int(inset), y, roof[4])
        c.set(c.w - int(inset) - 1, y, roof[0])
    ri = side - 3 + ridge_in
    c.rect(ri - 1, top - 3, c.w - ri + 1, top + 2, roof[3])
    c.rect(ri - 1, top - 3, c.w - ri + 1, top - 2, roof[4])
    c.rect(ri - 1, top + 1, c.w - ri + 1, top + 2, roof[0])
    for x in range(ri + 5, c.w - ri, 8):
        c.rect(x, top - 2, x + 1, top + 1, roof[1])
    c.rect(ri - 1, top - 4, c.w - ri + 1, top - 3, INK)
    c.rect(side - 3, eave + 4, c.w - side + 3, eave + 5, INK)
    for x in range(left, right):
        for y in range(eave + 5, eave + 8):
            if (x, y) in c.px:
                r, g, b, a = c.px[(x, y)]
                c.px[(x, y)] = (r * 6 // 10, g * 55 // 100, b * 6 // 10, a)
    for x in windows:
        window(c, x, eave + 11, 11, 10, shutters, box)
    if gable_x is not None:
        gable(c, gable_x, top + 5, gable_half, eave + 1, base - 7, roof, "stone" if wall == "stone" else "plaster", seed)
    if door_x is not None:
        door(c, door_x, base, color=door_color)
        lamp(c, door_x + 11, base - 19)
    if vines:
        ivy(c, vines[0], eave - 16, vines[1], base - 5, seed)
    if has_ears:
        ears(c, ri + 5, top - 3, roof)
        ears(c, c.w - ri - 5, top - 3, roof)
    return c


def town_hall() -> Canvas:
    """The council house: two wings and a clock tower with cat ears."""
    c = house(9, 9, 71, "blue", wall="stone", wall_h=38, windows=(14, 119), chimney_x=112, shutters=("#8f3f3c", "#c0604d"), box=["red", "white"], side=4, has_ears=True)
    roof, base = ROOFS["blue"], c.h - 5
    x0, x1 = 50, 94
    masonry(c, x0, 44, x1, base, WARM_STONE, 9)
    for x in (x0 - 1, x1):
        c.rect(x, 40, x + 1, base, INK)
    for y in range(8, 45):
        t = (y - 8) / 36
        half = 3 + 23 * t ** 0.85
        for x in range(int(72 - half), int(72 + half)):
            c.set(x, y, shingle(roof, x, y, 0.72 - (x - 46) / 52 * 0.3, 5))
        c.set(int(72 - half) - 1, y, INK)
        c.set(int(72 + half), y, INK)
    c.rect(45, 45, 99, 47, INK)
    c.rect(46, 43, 98, 45, roof[1])
    for x in (56, 88):
        ears(c, x, 24, roof, 14)
        c.poly([(x - 3, 25), (x, 15), (x + 3, 25)], "#e3a08f")
    c.rect(71, 0, 73, 9, TIMBER[0])
    c.poly([(73, 0), (83, 2), (73, 6)], "#d9583f")
    beam(c, x0, 47, x1, 51)
    ellipse(c, 72, 64, 12.5, 12.5, INK)
    ellipse(c, 72, 64, 11.4, 11.4, "#c9973f")
    ellipse(c, 72, 64, 9.6, 9.6, "#fff3cf")
    for i in range(12):
        a = math.tau * i / 12
        c.set(72 + math.cos(a) * 8, 64 + math.sin(a) * 8, TIMBER[0])
    c.line(72, 64, 72, 57, 1, INK, INK)
    c.line(72, 64, 77, 66, 1, INK, INK)
    c.rect(71, 63, 73, 65, "#c33b3e")
    beam(c, x0, 80, x1, 84)
    door(c, 66, base, 12, 27, ("#2c4558", "#3f6780", "#5f8fa3"))
    door(c, 79, base, 12, 27, ("#2c4558", "#3f6780", "#5f8fa3"))
    for x in (42, 97):
        c.rect(x, 92, x + 8, 93, TIMBER[0])
        c.rect(x, 93, x + 8, 112, "#c9483d")
        c.rect(x, 93, x + 2, 112, "#ea7a5a")
        c.poly([(x, 112), (x + 8, 112), (x + 4, 117)], "#a53737")
        c.rect(x + 2, 99, x + 6, 103, "#ffe08a")
        c.set(x + 2, 98, "#ffe08a")
        c.set(x + 5, 98, "#ffe08a")
    lamp(c, 52, base - 24)
    lamp(c, 89, base - 24)
    return c


def inn() -> Canvas:
    c = house(8, 8, 83, "terracotta", wall_h=42, door_x=88, windows=(14, 104), gable_x=38, gable_half=30, chimney_x=98, shutters=("#3e6b4c", "#5d9360"), box=["red", "yellow"], vines=(116, 124))
    base = c.h - 5
    window(c, 32, base - 32, 13, 12, ("#3e6b4c", "#5d9360"), ["pink", "white"])
    # Hanging sign with a fish on it.
    c.rect(66, base - 38, 80, base - 36, TIMBER[0])
    c.rect(66, base - 34, 79, base - 24, TIMBER[0])
    c.rect(67, base - 33, 78, base - 25, "#e9c988")
    ellipse(c, 72, base - 29, 3.6, 2.2, "#477199")
    c.poly([(75, base - 29), (78, base - 32), (78, base - 26)], "#477199")
    return c


def smithy() -> Canvas:
    """Stone forge with an open, glowing hearth on the right."""
    c = house(7, 7, 91, "slate", wall="stone", wall_h=36, door_x=27, windows=(), chimney_x=76, shutters=None, has_ears=True)
    base = c.h - 5
    c.rect(48, base - 29, 100, base - 1, "#241d27")
    beam(c, 46, base - 31, 102, base - 27)
    beam(c, 46, base - 30, 50, base)
    beam(c, 98, base - 30, 102, base)
    masonry(c, 62, base - 20, 90, base - 1, STONE, 5, 7, 5)
    ellipse(c, 76, base - 8, 8, 8, "#30202a")
    ellipse(c, 76, base - 6, 6.5, 6, "#b13a25")
    ellipse(c, 76, base - 5, 5, 4.5, "#f07b2c")
    ellipse(c, 76, base - 4, 3, 3, "#ffd45e")
    c.rect(68, base - 1, 84, base, STONE[1])
    for i, x in enumerate((53, 57, 93)):
        c.rect(x, base - 25, x + 1, base - 16 + i, STONE[3])
        c.rect(x - 1, base - 17 + i, x + 2, base - 14 + i, STONE[1])
    # Hammer sign.
    c.rect(9, base - 25, 17, base - 15, TIMBER[0])
    c.rect(10, base - 24, 16, base - 16, "#e9c988")
    c.rect(11, base - 23, 15, base - 20, STONE[0])
    c.rect(13, base - 20, 14, base - 16, TIMBER[1])
    return c


def alchemist() -> Canvas:
    c = house(6, 8, 97, "plum", wall_h=34, door_x=68, windows=(), gable_x=32, gable_half=27, chimney_x=72, vines=(8, 24), box=None, door_color=("#4a3560", "#6b5187", "#9477ad"))
    base = c.h - 5
    window(c, 26, base - 28, 13, 12, None, ["violet", "white"])
    c.rect(80, base - 30, 88, base - 28, TIMBER[0])
    c.rect(82, base - 27, 87, base - 19, "#78d0a8")
    c.rect(83, base - 29, 86, base - 26, "#e6f5e4")
    c.set(83, base - 25, "#ffffff")
    return c


def barn() -> Canvas:
    c = house(7, 8, 101, "honey", wall="planks", wall_h=44, shutters=None, chimney_x=None, has_ears=True)
    base = c.h - 5
    reds = ["#5d2527", "#86332f", "#ab483a", "#c9664b"]
    planks(c, 8, base - 39, 104, base - 6, reds, 3, True, 6)
    beam(c, 8, base - 39, 104, base - 35)
    planks(c, 38, base - 31, 74, base, TIMBER, 7, True, 5)
    for x in (36, 74):
        beam(c, x, base - 33, x + 3, base)
    beam(c, 36, base - 33, 77, base - 30)
    beam(c, 55, base - 30, 58, base)
    for x0, x1 in ((39, 53), (59, 72)):
        brace(c, x0, base - 28, x1, base - 3)
        brace(c, x1, base - 28, x0, base - 3)
    for x in (16, 85):
        window(c, x, base - 28, 11, 10, None, None)
    c.poly([(40, 34), (57, 14), (74, 34)], INK)
    c.poly([(43, 35), (57, 18), (71, 35), (71, 56), (43, 56)], reds[2])
    for y in range(20, 56):
        if y % 6 == 0:
            for x in range(43, 71):
                if (x, y) in c.px and y > 18 + abs(x - 57) * 1.25:
                    c.set(x, y, reds[1])
    for x in range(39, 76):
        y = int(14 + abs(x + 0.5 - 57) * 1.2)
        for i in range(6):
            c.set(x, y + i, pick(ROOFS["honey"], 0.9 - i * 0.12 - (0.2 if x > 57 else 0)))
        c.set(x, y - 1, INK)
        c.set(x, y + 6, INK)
    ellipse(c, 57, 43, 7, 7, TIMBER[0])
    ellipse(c, 57, 43, 5.6, 5.6, "#3b2730")
    for x in range(52, 63):
        for y in range(43, 48):
            if chance(x, y, 3) > 0.25:
                c.set(x, y, "#e3bb53" if chance(x, y, 4) > 0.4 else "#b98a35")
    return c


def windmill(frame: int) -> Canvas:
    """Four frames of a quarter turn of the sails."""
    c = Canvas(7, 9)
    cx, base = 56, c.h - 6
    c.shadow(cx + 2, base, 36, 6, "#14261f", 105)
    for y in range(52, base + 1):
        t = (y - 52) / (base - 52)
        half = 17 + 12 * t
        for x in range(int(cx - half), int(cx + half)):
            u = (x - cx + half) / (2 * half)
            row = y // 6
            shift = x + row % 2 * 5
            v = 0.86 - abs(u - 0.32) * 0.72 + (chance(shift // 10, row, 3) - 0.5) * 0.2
            if y < 90:
                color = pick(PLASTER, v + (0.1 if chance(x // 3, y // 2, 2) > 0.4 else 0))
            else:
                color = pick(WARM_STONE, v - (0.28 if y % 6 == 5 or shift % 10 == 0 else 0))
            c.set(x, y, color)
        c.set(int(cx - half) - 1, y, INK)
        c.set(int(cx + half), y, INK)
    beam(c, 37, 88, 76, 92)
    window(c, 51, 70, 11, 11, None, ["blue", "white"])
    door(c, cx, base, 13, 23)
    roof = ROOFS["terracotta"]
    for y in range(26, 54):
        t = (y - 26) / 27
        half = 2 + 20 * t ** 0.7
        for x in range(int(cx - half), int(cx + half)):
            c.set(x, y, shingle(roof, x, y, 0.76 - (x - 34) / 44 * 0.32, 5))
        c.set(int(cx - half) - 1, y, INK)
        c.set(int(cx + half), y, INK)
    c.rect(34, 54, 78, 55, INK)
    ears(c, 44, 37, roof, 11)
    ears(c, 68, 37, roof, 11)
    hub = (56, 46)
    part = Canvas(7, 9)
    for blade in range(4):
        a = math.tau * (blade / 4 + frame / 16) + 0.2
        dx, dy = math.cos(a), math.sin(a)
        for s in range(5, 88):
            r = s / 2
            for q in range(0, 19):
                off = q / 2
                x, y = hub[0] + dx * r - dy * off, hub[1] + dy * r + dx * off
                if q <= 3:
                    part.set(x, y, TIMBER[1] if q > 1 else TIMBER[3])
                elif s > 18:
                    grid = s % 14 < 2 or q >= 17
                    part.set(x, y, TIMBER[2] if grid else "#f6e8c6" if q < 11 else "#dcc59b")
    part.outline(TIMBER[0])
    paste(c, part)
    ellipse(c, *hub, 4.5, 4.5, INK)
    ellipse(c, *hub, 3.3, 3.3, "#c9973f")
    c.rect(54, 44, 56, 46, "#ffe08a")
    return c


def fountain(frame: int) -> Canvas:
    c = Canvas(4, 4)
    c.shadow(33, 52, 31, 10, "#22262d", 95)
    ellipse(c, 32, 48, 31, 13.5, INK)
    for y in range(34, 62):
        for x in range(2, 62):
            d = math.hypot((x + 0.5 - 32) / 30, (y + 0.5 - 48) / 12.6)
            if d <= 1:
                a = int((math.atan2(y - 48, x - 32) + math.pi) * 5)
                c.set(x, y, pick(STONE, 0.84 - x / 64 * 0.32 - (0.25 if (a % 3 == 0 and d > 0.9) else 0) - (0.26 if y > 54 and d > 0.88 else 0)))
    for y in range(34, 60):
        for x in range(4, 60):
            d = math.hypot((x + 0.5 - 32) / 26, (y + 0.5 - 46) / 9.8)
            if d <= 1:
                wave = math.sin(d * 13 - frame * math.tau / 4)
                c.set(x, y, "#245e78" if d > 0.93 or y < 39 else "#b9eae4" if wave > 0.93 else "#59b2bf" if wave > 0.35 else "#3b8ea6")
    c.rect(25, 35, 40, 47, STONE[1])
    c.rect(25, 35, 30, 47, STONE[3])
    c.rect(38, 35, 40, 47, STONE[0])
    ellipse(c, 32.5, 34, 13, 5, INK)
    ellipse(c, 32.5, 33, 12, 4.2, STONE[3])
    ellipse(c, 32.5, 33, 10, 3, "#59b2bf")
    # Sitting stone cat.
    cat = Canvas(4, 4)
    cat.poly([(25, 33), (26, 22), (29, 17), (36, 17), (39, 22), (40, 33)], STONE[2])
    cat.poly([(34, 33), (35, 18), (39, 22), (40, 33)], STONE[1])
    cat.poly([(25, 18), (24, 10), (28, 7), (37, 7), (41, 10), (40, 18), (36, 20), (29, 20)], STONE[3])
    cat.poly([(35, 20), (37, 7), (41, 10), (40, 18), (36, 20)], STONE[1])
    cat.poly([(24, 11), (24, 1), (31, 8)], STONE[3])
    cat.poly([(41, 11), (41, 1), (34, 8)], STONE[1])
    cat.rect(40, 24, 43, 33, STONE[1])
    cat.outline(INK)
    for x in (28, 29, 36, 37):
        cat.set(x, 13, "#6fe0d0")
    cat.set(32, 15, "#b86a6a")
    cat.rect(32, 24, 33, 33, STONE[0])
    paste(c, cat)
    for side in (-1, 1):
        for i in range(14):
            t = i / 13
            x, y = 32.5 + side * (10 + 11 * t), 32 - 5 * math.sin(t * math.pi) + 13 * t * t
            c.set(x, y, "#ffffff" if (i + frame * 2) % 4 == 0 else "#a7e2e2")
            c.set(x, y + 1, "#7fcbd3")
        c.set(32 + side * 22 + frame % 2, 46, "#ffffff")
        c.set(32 + side * 20, 47 + frame % 2, "#d8f6f0")
    return c


def stall(colors: tuple[str, str, str, str], goods: str) -> Canvas:
    """Market stall, 3x3 tiles: striped awning over a laden counter."""
    c = Canvas(3, 3)
    c.shadow(24, 44, 23, 4, "#14261f", 95)
    planks(c, 4, 31, 44, 44, TIMBER, 4, True, 6)
    c.rect(3, 29, 45, 32, TIMBER[3])
    c.rect(3, 32, 45, 33, TIMBER[0])
    c.rect(4, 17, 44, 29, "#3a2830")
    for x in (3, 42):
        beam(c, x, 14, x + 3, 45)
    tones = {"fruit": (("#c33b3e", "#ef7163"), ("#dc9c2e", "#fbd960"), ("#5d9643", "#9dc053")), "fish": (("#477199", "#94bccd"), ("#7e8486", "#d8d6c8"), ("#c9765a", "#f3b28d")),
             "cloth": (("#7f5a90", "#c8a6c3"), ("#3f6f78", "#7fb4b4"), ("#b85a3b", "#eba566"))}[goods]
    for i in range(3):
        x0 = 7 + i * 12
        c.rect(x0, 25, x0 + 11, 30, TIMBER[2])
        for k in range(8):
            gx, gy = x0 + 1 + (k % 4) * 2 + k // 4, 25 - (k // 4) * 2
            c.rect(gx, gy, gx + 2, gy + 2, tones[i][0])
            c.set(gx, gy, tones[i][1])
    for x in range(1, 47):
        stripe = (x // 6) % 2
        for y in range(3, 18):
            sag = 2 if x % 6 in (0, 5) else 0
            if y > 17 - sag:
                continue
            light, dark = (colors[0], colors[1]) if stripe else (colors[2], colors[3])
            c.set(x, y, dark if y > 13 or y == 3 else light)
        c.set(x, 13, colors[1])
        c.set(x, 2, INK)
        c.set(x, 18 - (2 if x % 6 in (0, 5) else 0), INK)
    c.rect(0, 3, 1, 17, INK)
    c.rect(47, 3, 48, 17, INK)
    return c


def well() -> Canvas:
    c = Canvas(2, 3)
    c.shadow(16, 43, 15, 4, "#14261f", 95)
    ellipse(c, 16, 38, 13, 6, INK)
    masonry(c, 4, 34, 28, 43, STONE, 2, 6, 5)
    ellipse(c, 16, 34, 12.5, 4.6, STONE[4])
    ellipse(c, 16, 34, 9.5, 3, "#234b60")
    c.rect(10, 35, 18, 36, "#59b2bf")
    beam(c, 5, 14, 8, 35)
    beam(c, 24, 14, 27, 35)
    beam(c, 5, 21, 27, 24)
    c.rect(15, 24, 16, 31, "#c9a978")
    c.rect(13, 28, 19, 33, TIMBER[2])
    c.rect(13, 30, 19, 31, STONE[3])
    roof = ROOFS["terracotta"]
    for y in range(4, 17):
        half = 4 + (y - 4) * 0.9
        for x in range(int(16 - half), int(16 + half)):
            c.set(x, y, shingle(roof, x, y, 0.8 - x / 32 * 0.35, 3, 4))
        c.set(int(16 - half) - 1, y, INK)
        c.set(int(16 + half), y, INK)
    c.rect(11, 3, 21, 4, INK)
    c.rect(1, 17, 31, 18, INK)
    return c


def lamppost(frame: int = 0) -> Canvas:
    c = Canvas(1, 3)
    c.shadow(8, 46, 5, 2, "#14261f", 90)
    c.rect(7, 14, 9, 46, TIMBER[1])
    c.rect(7, 14, 8, 46, TIMBER[3])
    c.rect(5, 43, 11, 46, STONE[2])
    c.rect(5, 45, 11, 46, STONE[0])
    c.rect(4, 3, 12, 14, INK)
    c.poly([(3, 4), (4, 0), (7, 3)], INK)
    c.poly([(13, 4), (12, 0), (9, 3)], INK)
    c.rect(5, 5, 11, 13, "#f0a040")
    c.rect(6, 5, 10, 12, "#ffd86e")
    c.rect(7, 6, 9, 10 + frame % 2, "#fff8d0")
    c.rect(4, 14, 12, 15, INK)
    return c


def campfire(frame: int) -> Canvas:
    c = Canvas(2, 2)
    c.shadow(16, 25, 14, 5, "#1c1518", 110)
    for i in range(11):
        a = math.tau * i / 11
        ellipse(c, 16 + math.cos(a) * 11, 24 + math.sin(a) * 4.6, 2.8, 2.2, STONE[0])
        ellipse(c, 15.6 + math.cos(a) * 11, 23.4 + math.sin(a) * 4.6, 1.9, 1.4, STONE[3])
    ellipse(c, 16, 24, 8, 3, "#33262c")
    c.line(9, 26, 22, 21, 3, TIMBER[3], TIMBER[1])
    c.line(23, 26, 10, 21, 3, TIMBER[3], TIMBER[1])
    sway = (0, 1, 0, -1)[frame]
    for color, half, tall in (("#d6452c", 7, 18 + frame % 2 * 2), ("#f58b2d", 5, 13 + (frame + 1) % 2 * 2), ("#ffd45e", 3, 8), ("#fff6c9", 1.5, 4)):
        c.poly([(16 - half, 22), (16 - half * 0.7, 22 - tall * 0.5), (16 + sway, 22 - tall), (16 + half * 0.8, 22 - tall * 0.45), (16 + half, 22), (16, 25)], color)
    c.set(11 + frame * 3, 4 + frame, "#ffb14a")
    return c


def smoke(frame: int) -> Canvas:
    c = Canvas(1, 3)
    for i in range(4):
        rise = (i * 12 + frame * 3) % 48
        y = 46 - rise
        r = 1.6 + rise / 48 * 4.2
        alpha = int(205 * (1 - rise / 48))
        for py in range(c.h):
            for px in range(c.w):
                if (px + 0.5 - 8 - math.sin(rise / 9) * 2) ** 2 + (py + 0.5 - y) ** 2 <= r * r:
                    c.px[(px, py)] = (236, 232, 222, alpha)
    return c


# --- street furniture ---------------------------------------------------------

def fence(kind: str) -> Canvas:
    c = Canvas(1, 1)
    c.shadow(8, 14, 8, 1.5, "#14261f", 70)
    if kind in ("h", "l", "r"):
        x0, x1 = (0 if kind != "l" else 6), (16 if kind != "r" else 10)
        for y in (5, 10):
            c.rect(x0, y, x1, y + 2, TIMBER[3])
            c.rect(x0, y + 2, x1, y + 3, TIMBER[0])
    else:
        c.rect(7, 0, 8, 16, TIMBER[3])
        c.rect(8, 0, 9, 16, TIMBER[1])
    c.rect(6, 2, 10, 15, TIMBER[1])
    c.rect(6, 2, 8, 15, TIMBER[3])
    c.rect(6, 1, 10, 2, PLASTER[0])
    c.rect(5, 2, 6, 15, TIMBER[0])
    c.rect(10, 2, 11, 15, TIMBER[0])
    return c


def barrel(top: str = "#a5774f", water: bool = False) -> Canvas:
    c = Canvas(1, 1)
    c.shadow(8, 14, 7, 2, "#14261f", 90)
    for y in range(3, 15):
        half = 5 + (1 if 5 < y < 12 else 0)
        for x in range(8 - half, 8 + half):
            c.set(x, y, STONE[2] if y in (5, 11) else pick(TIMBER, 0.95 - (x - 2) / 13 - (0.2 if x % 3 == 0 else 0)))
    c.outline(INK)
    ellipse(c, 8, 3.6, 4.6, 1.9, "#3b8ea6" if water else top)
    return c


def crate(fill: str | None = None) -> Canvas:
    c = Canvas(1, 1)
    c.shadow(8, 14, 7.5, 2, "#14261f", 90)
    planks(c, 2, 5, 14, 15, TIMBER, 2, False, 4)
    beam(c, 2, 5, 4, 15)
    beam(c, 12, 5, 14, 15)
    c.rect(2, 3, 14, 6, TIMBER[3])
    c.outline(INK)
    if fill:
        for i in range(8):
            x, y = 3 + (i % 5) * 2, 3 - (i // 5) + (i % 2)
            c.rect(x, y, x + 2, y + 2, PETALS[fill][0])
            c.set(x, y, PETALS[fill][1])
    return c


def bench() -> Canvas:
    c = Canvas(2, 1)
    c.shadow(16, 14, 15, 2, "#14261f", 90)
    for y in (3, 6):
        c.rect(2, y, 30, y + 2, TIMBER[3])
        c.rect(2, y + 2, 30, y + 3, TIMBER[0])
    c.rect(1, 9, 31, 12, TIMBER[3])
    c.rect(1, 11, 31, 12, TIMBER[0])
    for x in (4, 26):
        c.rect(x, 2, x + 2, 15, TIMBER[1])
    return c


def signpost() -> Canvas:
    c = Canvas(1, 2)
    c.shadow(8, 30, 5, 2, "#14261f", 90)
    c.rect(7, 4, 9, 30, TIMBER[1])
    c.rect(7, 4, 8, 30, TIMBER[3])
    c.poly([(1, 7), (12, 7), (15, 10), (12, 13), (1, 13)], TIMBER[3])
    c.poly([(15, 16), (4, 16), (1, 19), (4, 22), (15, 22)], TIMBER[2])
    c.outline(INK)
    for x in (4, 6, 9):
        c.rect(x, 9, x + 1, 11, TIMBER[0])
        c.rect(x + 1, 18, x + 2, 20, TIMBER[0])
    return c


def hay() -> Canvas:
    c = Canvas(2, 2)
    c.shadow(16, 28, 15, 3, "#14261f", 90)
    for y in range(8, 29):
        for x in range(2, 30):
            if ((x - 16) / 14.5) ** 2 + ((y - 18) / 10.5) ** 2 <= 1:
                v = 0.85 - x / 32 * 0.45 - (y - 8) / 60 + (chance(x, y // 3, 4) - 0.5) * 0.35
                c.set(x, y, pick(["#8a5f28", "#b98a35", "#dcb14c", "#f5d87e"], v))
    c.outline("#6a4524")
    for r in (6.5, 3.5):
        for i in range(24):
            a = math.tau * i / 24
            c.set(18 + math.cos(a) * r, 18 + math.sin(a) * r, "#a37529")
    c.rect(8, 9, 10, 28, "#8a5f28")
    return c


def cart() -> Canvas:
    c = Canvas(3, 2)
    c.shadow(24, 28, 22, 3, "#14261f", 90)
    planks(c, 7, 12, 40, 22, TIMBER, 5, False, 5)
    c.rect(5, 10, 42, 13, TIMBER[3])
    c.rect(38, 17, 47, 19, TIMBER[2])
    for i in range(15):
        x, y = 8 + (i * 2) % 30, 8 - (i % 3) * 2
        ellipse(c, x + 1, y + 2, 2.6, 2.2, "#b85a3b" if i % 2 else "#dc9c2e")
        c.set(x, y + 1, "#fbd960")
    c.outline(INK)
    ellipse(c, 17, 22, 7, 7, INK)
    ellipse(c, 17, 22, 5.6, 5.6, TIMBER[3])
    ellipse(c, 17, 22, 4, 4, TIMBER[0])
    c.rect(12, 21, 22, 23, TIMBER[3])
    c.rect(16, 17, 18, 27, TIMBER[3])
    ellipse(c, 17, 22, 1.6, 1.6, STONE[3])
    return c


def beehive() -> Canvas:
    c = Canvas(1, 2)
    c.shadow(8, 29, 7, 2, "#14261f", 90)
    c.rect(3, 26, 5, 30, TIMBER[1])
    c.rect(11, 26, 13, 30, TIMBER[1])
    c.rect(1, 24, 15, 27, TIMBER[2])
    for y in range(9, 25):
        half = 3 + 4 * math.sin(min(1, (y - 7) / 10) * math.pi / 2)
        for x in range(int(8 - half), int(8 + half) + 1):
            c.set(x, y, pick(GOLD, 0.86 - x / 16 * 0.45 - (0.28 if y % 4 == 0 else 0)))
    c.outline(INK)
    c.rect(7, 20, 10, 23, INK)
    for x, y in ((3, 7), (13, 11), (12, 4)):
        c.set(x, y, "#ffd45e")
        c.set(x + 1, y, INK)
    return c


def laundry() -> Canvas:
    c = Canvas(4, 2)
    for x in (2, 59):
        c.shadow(x + 1, 30, 4, 1.5, "#14261f", 80)
        beam(c, x, 5, x + 3, 30)
    for x in range(4, 60):
        c.set(x, 7 + int(2.5 * math.sin((x - 4) / 56 * math.pi)), "#efe3c6")
    for x, w, h, a, b in ((9, 9, 11, "#c9765a", "#efa57c"), (21, 11, 13, "#e8e3d3", "#ffffff"), (35, 8, 9, "#477199", "#7facc4"), (46, 10, 12, "#dcb14c", "#f7dc85")):
        y = 8 + int(2.5 * math.sin((x - 4) / 56 * math.pi))
        c.rect(x, y, x + w, y + h, a)
        c.rect(x, y, x + 3, y + h - 1, b)
        c.rect(x, y + h - 1, x + w, y + h, TIMBER[2])
        c.set(x + 1, y - 1, TIMBER[3])
        c.set(x + w - 2, y - 1, TIMBER[3])
    return c


def anvil() -> Canvas:
    c = Canvas(1, 1)
    c.shadow(8, 14, 6, 2, "#14261f", 90)
    c.rect(4, 9, 12, 15, TIMBER[2])
    c.rect(2, 4, 13, 7, STONE[1])
    c.rect(1, 4, 13, 5, STONE[3])
    c.rect(5, 7, 10, 9, STONE[0])
    c.outline(INK)
    return c


def firewood() -> Canvas:
    c = Canvas(2, 1)
    c.shadow(16, 14, 15, 2, "#14261f", 90)
    for row, (y, count) in enumerate(((11.5, 6), (7.5, 5), (3.8, 4))):
        for i in range(count):
            x = 4.5 + row * 2.2 + i * 4.7
            ellipse(c, x, y, 2.7, 2.5, TIMBER[0])
            ellipse(c, x, y, 1.8, 1.6, "#d1a26f")
            c.set(x, y, TIMBER[2])
    return c


def pier() -> Canvas:
    """Repeating 1x2 slice of a plank deck (runs west to east)."""
    c = Canvas(1, 2)
    for x in range(16):
        for y in range(2, 30):
            shade = ("#b28758", "#a0754a", "#bb9161", "#a87d50")[x // 4]
            c.set(x, y, "#604331" if x % 4 == 3 else shade if chance(x // 4, y // 6, 4) > 0.2 else "#8e6642")
    for y in (1, 27):
        c.rect(0, y, 16, y + 1, "#d5ad79")
        c.rect(0, y + 1, 16, y + 3, "#80583f")
        c.rect(0, y + 3, 16, y + 4, INK)
        c.rect(6, y - 1, 10, y + 4, "#5e4034")
        c.rect(6, y - 1, 9, y + 2, "#c79a66")
    return c


def boat() -> Canvas:
    c = Canvas(3, 2)
    for y in range(8, 26):
        t = (y - 8) / 17
        half = 21 * math.sqrt(max(0, 1 - (t - 0.25) ** 2 / 0.75))
        for x in range(int(24 - half), int(24 + half)):
            c.set(x, y, TIMBER[3] if y < 11 else TIMBER[2] if y < 17 else TIMBER[1])
    c.outline(INK)
    ellipse(c, 24, 13, 16, 4, TIMBER[0])
    c.rect(18, 10, 21, 17, TIMBER[3])
    c.rect(29, 10, 32, 17, TIMBER[3])
    c.line(10, 20, 40, 6, 2, "#d5ad79", TIMBER[1])
    for x in range(5, 43, 5):
        c.set(x, 26, "#b9eae4")
        c.set(x + 1, 26, "#b9eae4")
    return c


# --- forest landmarks -----------------------------------------------------------

def ancient_tree() -> Canvas:
    """Great guardian tree with a glowing cat face in the bark."""
    c = Canvas(9, 10)
    cx, base = 72, c.h - 8
    c.shadow(cx, base, 62, 9, "#0f211c", 115)
    for side, reach in ((-1, 46), (1, 48), (-1, 26), (1, 28)):
        for i in range(60):
            t = i / 59
            x = cx + side * (12 + (reach - 12) * t)
            y = base - 20 * (1 - t) ** 2 + 2 * math.sin(t * 5)
            for k in range(int(9 * (1 - t)) + 3):
                c.set(x, y + k, pick(BARK, 0.95 - k / 9))
    trunk(c, cx, base, 50, 40, BARK, 0, 5)
    for x in range(54, 92, 5):
        for y in range(70, base - 2):
            if chance(x, y // 9, 8) > 0.32:
                c.set(x + int(1.6 * math.sin(y / 9 + x)), y, BARK[0])
    crown(c, cx, 46, 57, 36, MOSS_OAK, 7, 15)
    crown(c, cx - 24, 42, 30, 23, OAK, 8, 9)
    crown(c, cx + 25, 52, 29, 21, MOSS_OAK, 9, 9)
    face = 110
    for side in (-1, 1):
        c.poly([(cx + side * 15, face + 3), (cx + side * 14, face - 14), (cx + side * 3, face - 5)], BARK[0])
        c.poly([(cx + side * 13, face), (cx + side * 12.5, face - 9), (cx + side * 6, face - 4)], "#58d7b6")
    ellipse(c, cx, face + 5, 15, 12, BARK[0])
    ellipse(c, cx, face + 4.5, 13, 10, BARK[1])
    for side in (-1, 1):
        ellipse(c, cx + side * 6, face + 3, 3.2, 3.6, "#2ba48e")
        ellipse(c, cx + side * 6, face + 3, 2.2, 2.8, "#9df5d8")
        c.rect(cx + side * 6 - 1, face + 1, cx + side * 6, face + 6, BARK[0])
    c.poly([(cx - 2, face + 7), (cx + 2, face + 7), (cx, face + 10)], "#58d7b6")
    for x, y in ((38, 78), (106, 82), (28, 66), (116, 68)):
        c.rect(x + 2, y - 10, x + 3, y, "#c9a978")
        lamp(c, x, y)
    for i in range(18):
        x, y = 40 + int(chance(i, 1, 6) * 66), base - 3 - int(chance(i, 2, 6) * 15)
        if (x, y) in c.px:
            c.rect(x, y, x + 3, y + 2, "#66a045")
    return c


def standing_stone(seed: int, tall: bool = True) -> Canvas:
    c = Canvas(2, 3) if tall else Canvas(1, 2)
    base = c.h - 4
    cx = c.w / 2
    c.shadow(cx, base, c.w * 0.44, 3, "#14261f", 100)
    lean = random.Random(seed).uniform(-2, 2)
    half = c.w * 0.32
    c.poly([(cx - half, base), (cx - half * 0.9 + lean, 7), (cx - half * 0.2 + lean, 2), (cx + half * 0.7 + lean, 5), (cx + half, base)], STONE[2])
    for x, y in list(c.px):
        v = 0.86 - (x - cx + half) / (2 * half) * 0.55 + (chance(x // 3, y // 3, seed) - 0.5) * 0.24
        if chance(x // 2, y // 5, seed + 2) > 0.92:
            v -= 0.3
        c.set(x, y, pick(STONE, v))
    c.outline(INK)
    if tall:
        for dx, dy in ((-3, 0), (3, 0), (-4, -2), (4, -2), (-2, 2), (2, 2), (0, 3), (-3, -3), (3, -3)):
            c.set(cx + dx, 20 + dy, "#7fe8d2")
    for x, y in list(c.px):
        if y > base - 7 and chance(x // 2, y // 2, seed + 9) > 0.55 or y < 9 and chance(x // 2, y // 2, seed + 4) > 0.6:
            c.set(x, y, pick(OAK, 0.4 + chance(x, y, 3) * 0.4))
    return c


def tent() -> Canvas:
    c = Canvas(4, 3)
    c.shadow(32, 43, 30, 4, "#14261f", 100)
    c.poly([(3, 44), (24, 6), (40, 6), (61, 44)], "#a87a49")
    c.poly([(3, 44), (24, 6), (32, 6), (20, 44)], "#d8ae72")
    c.poly([(40, 6), (61, 44), (50, 44), (36, 8)], "#7f5939")
    c.poly([(20, 44), (32, 9), (44, 44)], "#33262c")
    c.poly([(20, 44), (32, 9), (26, 44)], "#e9c58d")
    c.outline(INK)
    for x, y in ((12, 32), (15, 27), (54, 36)):
        c.rect(x, y, x + 5, y + 4, "#c9765a")
    c.rect(31, 1, 33, 8, TIMBER[1])
    c.poly([(33, 1), (41, 3), (33, 6)], "#c33b3e")
    return c


def village_gate() -> Canvas:
    """Timber gate with a cat-eared sign; the middle three tiles stay open."""
    c = Canvas(5, 5)
    for x in (4, 66):
        c.shadow(x + 5, 76, 9, 3, "#14261f", 100)
        masonry(c, x - 1, 62, x + 11, 76, STONE, 4, 6, 5)
        beam(c, x + 1, 18, x + 9, 62)
        c.rect(x + 3, 20, x + 7, 62, TIMBER[2])
        lamp(c, x + 3, 40)
    roof = ROOFS["moss"]
    for y in range(8, 21):
        inset = (20 - y) * 0.45
        for x in range(int(inset), int(80 - inset)):
            c.set(x, y, shingle(roof, x, y, 0.76 - x / 80 * 0.25, 6, 4))
        c.set(int(inset), y, INK)
        c.set(int(80 - inset) - 1, y, INK)
    c.rect(5, 7, 75, 8, INK)
    c.rect(0, 21, 80, 22, INK)
    ears(c, 30, 9, roof, 9)
    ears(c, 50, 9, roof, 9)
    c.rect(24, 23, 56, 36, INK)
    planks(c, 25, 24, 55, 35, TIMBER, 5, False, 6)
    paw = "#ffe08a"
    ellipse(c, 40, 31.5, 3.2, 2.5, paw)
    for x, y in ((35, 28), (38, 26), (41, 26), (44, 28)):
        c.rect(x, y, x + 2, y + 2, paw)
    for x in (27, 51):
        c.rect(x, 22, x + 1, 25, "#c9a978")
    return c


def cat_stone() -> Canvas:
    return art.cat_idol(["#4c4f5c", "#7b8079", "#a5a894", "#cfcfae"], INK, "#7fe8d2", False)


def stairs() -> Canvas:
    """3x3: a flight cut into the ledge (top row sits on the upper ground)."""
    c = Canvas(3, 3)
    for y in range(6, 48):
        step = (y - 6) % 7
        for x in range(4, 44):
            v = 0.80 - x / 48 * 0.18 + (chance(x // 9, (y - 6) // 7, 3) - 0.5) * 0.2
            if step == 0:
                v = 0.98
            elif step >= 5:
                v -= 0.5
            elif step >= 3:
                v -= 0.24
            c.set(x, y, pick(WARM_STONE, v))
    for x in (0, 43):
        masonry(c, x, 2, x + 5, 48, STONE, 3, 5, 6)
        c.rect(x, 2, x + 5, 4, STONE[4])
        c.rect(x if x else 5, 4, (x if x else 5) + 1, 48, INK)
    return c


def mushrooms(seed: int, big: bool = False) -> Canvas:
    cap = ("#a8322f", "#d34e3c", "#f08a62") if seed % 2 else ("#8a5a34", "#b98048", "#dcae72")
    return art.mushroom(big, cap, ("#f0dfba", "#b99a74"), "#3b2329", "#fff1cd")
