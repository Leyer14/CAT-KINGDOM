"""Original pixel-art painters for the CAT KINGDOM biome tilesets (16 px grid)."""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image

T = 16


def rgb(value: str) -> tuple[int, int, int, int]:
    value = value.lstrip("#")
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), 255)


def noise(width: int, height: int, cell: int, seed: int) -> np.ndarray:
    """Smooth value noise in 0..1 that wraps on both axes."""
    gw, gh = width // cell, height // cell
    grid = np.random.default_rng(seed).random((gh, gw))
    ys, xs = np.mgrid[0:height, 0:width]
    fx, fy = xs / cell, ys / cell
    x0, y0 = fx.astype(int), fy.astype(int)
    tx, ty = fx - x0, fy - y0
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a, b = grid[y0 % gh, x0 % gw], grid[y0 % gh, (x0 + 1) % gw]
    c, d = grid[(y0 + 1) % gh, x0 % gw], grid[(y0 + 1) % gh, (x0 + 1) % gw]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


class Canvas:
    def __init__(self, tiles_w: int, tiles_h: int) -> None:
        self.w, self.h = tiles_w * T, tiles_h * T
        self.px: dict[tuple[int, int], tuple[int, int, int, int]] = {}
        self.under: dict[tuple[int, int], tuple[int, int, int, int]] = {}

    def set(self, x: float, y: float, color: str) -> None:
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[(x, y)] = rgb(color)

    def rect(self, x0: int, y0: int, x1: int, y1: int, color: str) -> None:
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.set(x, y, color)

    def shadow(self, cx: float, cy: float, rx: float, ry: float, color: str, alpha: int = 80) -> None:
        for y in range(self.h):
            for x in range(self.w):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1:
                    self.under[(x, y)] = rgb(color)[:3] + (alpha,)

    def poly(self, points: list[tuple[float, float]], color: str) -> None:
        for y in range(self.h):
            for x in range(self.w):
                px, py, inside = x + 0.5, y + 0.5, False
                for i, (x1, y1) in enumerate(points):
                    x2, y2 = points[i - 1]
                    if (y1 > py) != (y2 > py) and px < (x2 - x1) * (py - y1) / (y2 - y1) + x1:
                        inside = not inside
                if inside:
                    self.set(x, y, color)

    def line(self, x0: float, y0: float, x1: float, y1: float, width: float, light: str, dark: str) -> None:
        steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for i in range(steps + 1):
            t = i / steps
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            half = width / 2
            for ox in range(math.floor(-half + 0.5), max(1, math.ceil(half))):
                self.set(x + ox, y, light if ox < half * 0.3 else dark)

    def outline(self, color: str) -> None:
        """Darken the rim pixels so the silhouette reads on any ground."""
        edge = [p for p in self.px if any((p[0] + dx, p[1] + dy) not in self.px for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
        for p in edge:
            self.px[p] = rgb(color)

    def snow_cap(self, light: str, shade: str, depth: int, seed: int, chance: float = 1.0) -> None:
        rng = random.Random(seed)
        tops = [p for p in self.px if (p[0], p[1] - 1) not in self.px]
        for x, y in tops:
            if rng.random() > chance:
                continue
            thick = depth + rng.randint(-1, 1)
            for i in range(max(1, thick)):
                if (x, y + i) in self.px:
                    self.px[(x, y + i)] = rgb(shade if i == thick - 1 and thick > 1 else light)

    def image(self) -> Image.Image:
        out = Image.new("RGBA", (self.w, self.h))
        for layer in (self.under, self.px):
            for p, color in layer.items():
                out.putpixel(p, color)
        return out


def foliage(c: Canvas, blobs: list[tuple[float, float, float, float]], ramp: list[str], seed: int, droop: float = 0.0) -> None:
    """Leaf mass lit from the upper left. `ramp` runs dark to light."""
    leaf = noise(96, 96, 3, seed)
    rough = noise(96, 96, 4, seed + 1)
    for bx, by, rx, ry in blobs:
        for y in range(c.h):
            for x in range(c.w):
                nx, ny = (x + 0.5 - bx) / rx, (y + 0.5 - by) / ry
                dist = math.hypot(nx, ny) + (rough[y, x] - 0.5) * 0.35
                if dist > 1:
                    continue
                light = 0.52 - nx * 0.28 - ny * 0.42 + (leaf[y, x] - 0.5) * 0.75
                level = min(len(ramp) - 1, max(0, int(light * len(ramp))))
                c.set(x, y, ramp[level])
    if droop:
        rng = random.Random(seed)
        columns = {}
        for x, y in c.px:
            columns[x] = max(columns.get(x, 0), y)
        for x, y in columns.items():
            if rng.random() < droop:
                for i in range(1, rng.randint(2, 7)):
                    c.set(x, y + i, ramp[1 if i % 3 else 2])


def pine(w: int, h: int, seed: int, snow: bool, ramp: list[str], trunk: tuple[str, str], rim: str) -> Canvas:
    c = Canvas(w, h)
    cx, base = c.w / 2, c.h - 3
    c.shadow(cx, base, c.w * 0.36, 3, "#1c2f4d")
    c.rect(int(cx) - 2, base - 9, int(cx) + 2, base + 1, trunk[1])
    c.rect(int(cx) - 2, base - 9, int(cx), base + 1, trunk[0])
    rng = random.Random(seed)
    tiers = 4 if h >= 4 else 3
    top, bottom = 2, base - 6
    body = Canvas(w, h)
    white: set[tuple[int, int]] = set()
    span = (bottom - top) / (tiers - 0.35 * (tiers - 1))
    for tier in reversed(range(tiers)):
        y0 = top + tier * span * 0.65
        half_max = c.w * 0.5 * (0.48 + 0.48 * tier / (tiers - 1)) - 1
        teeth = [rng.uniform(-1.6, 1.6) for _ in range(c.w)]
        for y in range(int(y0), int(y0 + span) + 3):
            t = max(0.0, (y - y0) / span)
            half = 0.8 + half_max * min(1, t) ** 0.85
            for x in range(c.w):
                dx = x + 0.5 - cx
                sag = 2.2 * (1 - abs(dx) / (half_max + 0.1)) + teeth[x // 2]
                if abs(dx) > half or y > y0 + span + sag - 1.5:
                    continue
                shade = 0.62 - dx / half_max * 0.35 - t * 0.35 + (0.12 if (x + y * 2) % 5 == 0 else 0)
                body.set(x, y, ramp[min(len(ramp) - 1, max(0, int(shade * len(ramp))))])
                white.discard((x, y))
                edge = half - abs(dx)
                if snow and (edge < 3.2 - t * 1.2 + teeth[(x * 3) % c.w] * 0.6 and t < 0.86 and dx < half_max * 0.55 or t < 0.2):
                    white.add((x, y))
    body.outline(rim)
    for x, y in white:
        if (x, y) in body.px:
            body.set(x, y, "#f6fbff" if x < cx + 1 else "#bcd6ec")
    c.px.update(body.px)
    return c


def broadleaf(w: int, h: int, seed: int, ramp: list[str], trunk: tuple[str, str], rim: str, droop: float = 0.0, snow: bool = False) -> Canvas:
    c = Canvas(w, h)
    cx, base = c.w / 2, c.h - 3
    c.shadow(cx, base, c.w * 0.34, 3.4, "#1a1620")
    rng = random.Random(seed)
    lean = rng.uniform(-2, 2)
    c.line(cx, base, cx + lean, c.h * 0.42, 5, trunk[0], trunk[1])
    for side in (-1, 1):
        c.line(cx, base - 1, cx + side * 5, base + 1, 2, trunk[0], trunk[1])
        c.line(cx + lean, c.h * 0.6, cx + side * c.w * 0.25, c.h * 0.4, 2, trunk[0], trunk[1])
    crown = Canvas(w, h)
    r = c.w * 0.27
    crown_y = c.h * 0.36
    blobs = [(cx - r * 0.78, crown_y + 2, r, r * 0.85), (cx + r * 0.78, crown_y + 3, r, r * 0.85), (cx + lean, crown_y - r * 0.45, r * 1.05, r * 0.95), (cx, crown_y + r * 0.35, r * 1.05, r * 0.8)]
    foliage(crown, blobs, ramp, seed, droop)
    crown.outline(rim)
    if snow:
        crown.snow_cap("#f8fcff", "#c4dcf0", 3, seed)
    c.px.update(crown.px)
    return c


def bare_tree(w: int, h: int, seed: int, wood: tuple[str, str], rim: str, tips: str | None = None, snow: bool = False) -> Canvas:
    c = Canvas(w, h)
    rng = random.Random(seed)
    cx, base = c.w / 2, c.h - 3
    c.shadow(cx, base, c.w * 0.3, 3, "#181a28")
    ends: list[tuple[float, float]] = []

    def grow(x: float, y: float, angle: float, length: float, width: float) -> None:
        nx, ny = x + math.cos(angle) * length, y + math.sin(angle) * length
        nx, ny = min(c.w - 3, max(2, nx)), max(3, ny)
        c.line(x, y, nx, ny, width, wood[0], wood[1])
        if width <= 1.2:
            ends.append((nx, ny))
            return
        for side in (-1, 1):
            grow(nx, ny, angle + side * rng.uniform(0.35, 0.75), length * rng.uniform(0.62, 0.82), width * 0.62)

    grow(cx, base, -math.pi / 2 + rng.uniform(-0.12, 0.12), c.h * 0.36, 5)
    for side in (-1, 1):
        c.line(cx, base - 1, cx + side * 4, base + 1, 2, wood[0], wood[1])
    c.outline(rim)
    for x, y in list(c.px):
        if (x + 1, y) in c.px and (x - 1, y) in c.px:
            c.set(x, y, wood[0] if (x + 2, y) in c.px else wood[1])
    if snow:
        c.snow_cap("#f4faff", "#c0d8ec", 1, seed, 0.6)
    if tips:
        for x, y in ends:
            for ox, oy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
                if rng.random() < 0.8:
                    c.set(x + ox, y + oy, tips)
    return c


def boulder(w: int, h: int, seed: int, ramp: list[str], rim: str, snow: bool = False, glow: str | None = None) -> Canvas:
    c = Canvas(w, h)
    cx, base = c.w / 2, c.h - 2
    c.shadow(cx, base - 1, c.w * 0.47, max(2.5, c.h * 0.12), "#1a1b2c")
    rng = random.Random(seed)
    points = []
    count = 9
    for i in range(count):
        a = -math.pi + 2 * math.pi * i / count
        radius = rng.uniform(0.86, 1.0)
        points.append((cx + math.cos(a) * c.w * 0.45 * radius, base - c.h * 0.40 + math.sin(a) * c.h * 0.40 * radius))
    c.poly(points, ramp[1])
    seams = [(rng.uniform(0.25, 0.75) * c.w, rng.uniform(0.2, 0.7) * c.h) for _ in range(5 if w > 1 else 3)]
    grain = noise(48, 48, 4, seed)
    for x, y in list(c.px):
        order = sorted((math.hypot(x - sx, (y - sy) * 1.2), i) for i, (sx, sy) in enumerate(seams))
        facet = order[0][1]
        light = 0.78 - (x / c.w) * 0.35 - (y / c.h) * 0.5 + (facet % 3) * 0.12 + (grain[y, x] - 0.5) * 0.25
        color = ramp[min(len(ramp) - 1, max(0, int(light * len(ramp))))]
        if order[1][0] - order[0][0] < 0.8:
            color = glow or ramp[0]
        c.set(x, y, color)
    c.outline(rim)
    if snow:
        c.snow_cap("#f8fcff", "#c9dff1", 4 if h > 1 else 2, seed)
    return c


def crystals(w: int, h: int, seed: int, colors: tuple[str, str, str, str], rim: str) -> Canvas:
    """Cluster of faceted shards; colors: dark, mid, light, glint."""
    c = Canvas(w, h)
    rng = random.Random(seed)
    cx, base = c.w / 2, c.h - 3
    c.shadow(cx, base, c.w * 0.44, 3, "#1c2f4d")
    count = 3 if w == 1 else 5
    shards = []
    for i in range(count):
        offset = (i - (count - 1) / 2) / count
        tall = (1 - abs(offset) * 1.35) * c.h * 0.86 * rng.uniform(0.85, 1)
        shards.append((abs(offset), cx + offset * c.w * 0.85, tall, offset * c.w * 0.55, max(2.4, c.w * 0.12)))
    for _, x, tall, lean, half in sorted(shards, reverse=True):
        part = Canvas(w, h)
        tip = (x + lean, base - tall)
        shoulder = base - tall * 0.72
        sx = x + lean * 0.72
        part.poly([(x - half * 0.7, base), (sx - half, shoulder), tip, (sx + half, shoulder), (x + half * 0.7, base)], colors[1])
        part.poly([(x + half * 0.15, base), (sx + half * 0.2, shoulder), tip, (sx + half, shoulder), (x + half * 0.7, base)], colors[0])
        part.outline(rim)
        part.line(sx - half * 0.35, shoulder + 1, x - half * 0.25, base - 2, 1, colors[2], colors[2])
        part.set(sx - half * 0.35, shoulder, colors[3])
        part.set(sx - half * 0.35, shoulder + 1, colors[3])
        c.px.update(part.px)
    return c


def column(broken: bool, ramp: list[str], rim: str, accent: str, snow: bool) -> Canvas:
    h = 1 if broken else 2
    c = Canvas(1, h)
    base = c.h - 2
    c.shadow(8, base, 7.5, 2.5, "#16182a")
    top = 5 if broken else 4
    c.rect(1, base - 4, 15, base + 1, ramp[1])
    c.rect(1, base - 4, 15, base - 3, ramp[3])
    c.rect(3, top, 13, base - 4, ramp[2])
    for x in (5, 8, 11):
        c.rect(x, top + 1, x + 1, base - 4, ramp[1])
    c.rect(11, top, 13, base - 4, ramp[0])
    if broken:
        for x, cut in ((3, 0), (4, 1), (7, 2), (8, 3), (9, 2), (12, 4)):
            for y in range(top, top + cut):
                c.px.pop((x, y), None)
    else:
        c.rect(1, 2, 15, 6, ramp[2])
        c.rect(1, 2, 15, 3, ramp[3])
        for x, y in ((7, 12), (8, 12), (6, 13), (9, 13), (7, 14), (8, 14), (6, 11), (9, 11)):
            c.set(x, y, accent)
    c.outline(rim)
    if snow:
        c.snow_cap("#f8fcff", "#c9dff1", 2, 5)
    return c


def arch(ramp: list[str], rim: str, accent: str, snow: bool, seed: int) -> Canvas:
    c = Canvas(4, 3)
    c.shadow(8, 45, 8, 3, "#16182a")
    c.shadow(56, 45, 8, 3, "#16182a")
    grain = noise(64, 48, 4, seed)
    for y in range(3, 46):
        for x in range(64):
            leg = (2 <= x < 14 or 50 <= x < 62) and y >= 14
            ring = math.hypot((x - 31.5) / 30, (y - 24) / 21)
            span = y < 24 and 0.62 < ring < 1.0
            if not (leg or span):
                continue
            brick = (y % 6 == 0) or ((x + (y // 6) * 5) % 10 == 0)
            light = 2.6 - x / 64 - y / 60 + (grain[y, x] - 0.5) * 1.6
            c.set(x, y, ramp[0] if brick else ramp[min(3, max(0, int(light)))])
    c.outline(rim)
    for x, y in ((30, 7), (33, 7), (29, 8), (34, 8), (30, 9), (31, 10), (32, 10), (33, 9), (31, 8), (32, 8)):
        c.set(x, y, accent)
    if snow:
        c.snow_cap("#f8fcff", "#c9dff1", 3, seed)
    return c


def cat_idol(ramp: list[str], rim: str, accent: str, snow: bool) -> Canvas:
    c = Canvas(2, 3)
    c.shadow(16, 45, 14, 3, "#16182a")
    c.rect(4, 37, 28, 46, ramp[1])
    c.rect(4, 37, 28, 39, ramp[3])
    c.rect(20, 39, 28, 46, ramp[0])
    c.poly([(8, 38), (9, 27), (12, 21), (20, 21), (23, 27), (24, 38)], ramp[2])
    c.poly([(18, 38), (19, 21), (23, 27), (24, 38)], ramp[1])
    c.poly([(7, 21), (7, 11), (25, 11), (25, 21), (21, 25), (11, 25)], ramp[2])
    c.poly([(19, 25), (20, 11), (25, 11), (25, 21), (21, 25)], ramp[1])
    c.poly([(7, 12), (7, 3), (14, 11)], ramp[2])
    c.poly([(25, 12), (25, 3), (18, 11)], ramp[1])
    c.poly([(24, 38), (28, 34), (28, 27), (26, 27), (26, 32), (23, 35)], ramp[1])
    c.outline(rim)
    for x in (10, 11, 12, 20, 21, 22):
        c.set(x, 16, accent)
        c.set(x, 17, accent)
    c.rect(15, 20, 17, 21, rim)
    for x in (12, 15, 16, 19):
        c.set(x, 42, accent)
    c.rect(15, 29, 17, 38, ramp[0])
    if snow:
        c.snow_cap("#f8fcff", "#c9dff1", 2, 3)
    return c


def lantern(wood: tuple[str, str], rim: str, snow: bool) -> Canvas:
    c = Canvas(1, 2)
    c.shadow(8, 30, 5, 2, "#16182a")
    c.rect(7, 9, 10, 30, wood[1])
    c.rect(7, 9, 9, 30, wood[0])
    c.rect(3, 4, 14, 6, wood[1])
    c.rect(4, 6, 13, 16, wood[1])
    c.outline(rim)
    c.rect(5, 7, 12, 15, "#e88c37")
    c.rect(6, 8, 11, 14, "#ffcf63")
    c.rect(7, 9, 10, 12, "#fff6c9")
    c.rect(8, 7, 9, 15, wood[1])
    if snow:
        c.snow_cap("#f8fcff", "#c9dff1", 1, 2)
    return c


def log(wood: tuple[str, str], rim: str, moss: str, snow: bool) -> Canvas:
    c = Canvas(2, 1)
    c.shadow(16, 13, 15, 3, "#16182a")
    c.rect(2, 5, 29, 14, wood[1])
    c.rect(2, 5, 27, 9, wood[0])
    for x in range(5, 25, 6):
        c.rect(x, 10, x + 3, 11, rim)
    c.poly([(25, 5), (30, 5), (31, 9), (30, 14), (25, 14), (24, 9)], "#c69a6c")
    c.outline(rim)
    c.rect(27, 8, 29, 11, wood[1])
    if snow:
        c.snow_cap("#f8fcff", "#c9dff1", 2, 9)
    else:
        for x, y in ((6, 5), (7, 5), (8, 6), (9, 5), (14, 5), (15, 6), (16, 5), (7, 6), (15, 5)):
            c.set(x, y, moss)
    return c


def mushroom(big: bool, cap: tuple[str, str, str], stem: tuple[str, str], rim: str, spots: str) -> Canvas:
    c = Canvas(2, 2) if big else Canvas(1, 1)
    groups = [(16, 29, 12, 9, 17)] if big else [(5, 14, 4, 3, 6), (11, 14, 3, 3, 9)]
    for cx, base, rx, ry, tall in groups:
        c.shadow(cx, base, rx * 0.8, 2, "#16182a")
        half = max(1, rx // 4)
        c.rect(cx - half, base - tall + 3, cx + half + (0 if big else 1), base, stem[1])
        c.rect(cx - half, base - tall + 3, cx + half - (1 if big else 0), base, stem[0])
        for y in range(c.h):
            for x in range(c.w):
                nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - (base - tall + ry * 0.6)) / ry
                if nx * nx + ny * ny <= 1 and ny < 0.35:
                    light = -nx * 0.5 - ny * 0.7
                    c.set(x, y, cap[2] if light > 0.5 else (cap[1] if light > -0.1 else cap[0]))
        if big:
            for x, y in ((10, 11), (11, 11), (10, 12), (16, 9), (17, 9), (21, 13), (22, 13), (22, 14), (15, 14)):
                c.set(x, y, spots)
        else:
            c.set(cx - 1, base - tall + 1, spots)
    c.outline(rim)
    return c


def tuft(seed: int, colors: list[str], tips: str | None = None, tall: int = 7, blades: int = 7) -> Canvas:
    c = Canvas(1, 1)
    rng = random.Random(seed)
    for i in range(blades):
        x = 3 + i * 10 / max(1, blades - 1)
        height = rng.randint(max(2, tall - 3), tall)
        bend = (x - 8) * 0.25
        color = colors[rng.randrange(len(colors))]
        for step in range(height):
            c.set(x + bend * step / height, 13 - step, color)
        if tips:
            c.set(x + bend, 13 - height, tips)
    return c


def cattails(seed: int) -> Canvas:
    c = Canvas(1, 2)
    rng = random.Random(seed)
    for x in (3, 6, 9, 12):
        top = rng.randint(5, 13)
        for y in range(top, 30):
            c.set(x + (1 if y < top + 6 and x > 8 else 0), y, "#8a8a45" if x % 2 else "#6b6d38")
        for y in range(top + 1, top + 6):
            c.set(x + (1 if x > 8 else 0), y, "#5b2f24")
            c.set(x + (2 if x > 8 else 1), y, "#8a4a2f")
    for x in (2, 5, 8, 11, 13):
        for step in range(rng.randint(5, 10)):
            c.set(x + step * (0.3 if x > 7 else -0.2), 30 - step, "#a39a52")
    return c


def berry_bush(ramp: list[str], rim: str, berry: tuple[str, str], seed: int, snow: bool, w: int = 2, h: int = 3) -> Canvas:
    c = Canvas(w, h)
    cx, base = c.w / 2, c.h - 3
    c.shadow(cx, base, 12, 3, "#16182a")
    foliage(c, [(cx - 5, base - 8, 8, 7), (cx + 5, base - 7, 8, 7), (cx, base - 12, 9, 7)], ramp, seed)
    c.outline(rim)
    if snow:
        c.snow_cap("#f8fcff", "#c9dff1", 2, seed)
    for ox, oy in ((-8, -7), (-3, -11), (3, -6), (7, -10), (1, -15), (-5, -3), (8, -4)):
        c.set(cx + ox, base + oy, berry[0])
        c.set(cx + ox + 1, base + oy, berry[0])
        c.set(cx + ox, base + oy + 1, berry[0])
        c.set(cx + ox + 1, base + oy + 1, rim)
        c.set(cx + ox, base + oy, berry[1])
    return c


def herb(leaf: tuple[str, str], bloom: tuple[str, str], rim: str) -> Canvas:
    c = Canvas(2, 3)
    base = 45
    c.shadow(16, base, 9, 2.5, "#16182a")
    for bend, height in ((-8, 13), (-4, 18), (1, 21), (6, 17), (9, 11)):
        for step in range(height):
            t = step / height
            c.set(16 + bend * t * t, base - step, leaf[0])
            c.set(17 + bend * t * t, base - step, leaf[1])
            if step % 5 == 3:
                c.set(15 + bend * t * t, base - step - 1, leaf[0])
                c.set(18 + bend * t * t, base - step - 1, leaf[0])
        x, y = int(16 + bend), base - height
        for ox, oy in ((-1, 0), (0, -1), (1, 0), (0, 1), (2, 0), (1, -1), (1, 1)):
            c.set(x + ox, y + oy, bloom[0])
        c.set(x, y, bloom[1])
        c.set(x + 1, y, bloom[1])
    return c


def padded(source: Canvas, w: int, h: int) -> Canvas:
    """Seat a small prop at the bottom centre of a larger canvas."""
    c = Canvas(w, h)
    dx, dy = (c.w - source.w) // 2, c.h - source.h
    c.px = {(x + dx, y + dy): v for (x, y), v in source.px.items()}
    c.under = {(x + dx, y + dy): v for (x, y), v in source.under.items()}
    return c
