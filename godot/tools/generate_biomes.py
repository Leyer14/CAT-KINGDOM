#!/usr/bin/env python3
"""Bake the Frost Grove and Ember Marsh tilesets and hand-laid maps.

Output (deterministic): assets/biomes/<biome>.png, <biome>.json, resources.png.
Run from anywhere: python3 godot/tools/generate_biomes.py [--check]
`--check` fails when the committed files differ from what this script bakes.
"""
from __future__ import annotations

import argparse
import json
import math
import random
import sys
import tempfile
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

import biome_art as art
from biome_art import T, noise, rgb

OUT = Path(__file__).resolve().parent.parent / "assets" / "biomes"
COLUMNS = 16
FRAMES = 4
GROUND_MASKS, PATH_MASKS, MACRO, LIQUID_MASKS, LIQUID_FULL, PROPS = 0, 1, 2, 6, 10, 14
# Corner bits of a terrain mask: top-left, top-right, bottom-right, bottom-left.
CORNERS = ((1, 0, 0), (2, 1, 0), (4, 1, 1), (8, 0, 1))
# Marching-squares outline of the filled corners, in tile pixels.
CORNER_POLYGONS = {
    1: [[0, 0, 8, 0, 0, 8]], 2: [[8, 0, 16, 0, 16, 8]], 4: [[16, 8, 16, 16, 8, 16]], 8: [[0, 8, 8, 16, 0, 16]],
    3: [[0, 0, 16, 0, 16, 8, 0, 8]], 6: [[8, 0, 16, 0, 16, 16, 8, 16]], 12: [[0, 8, 16, 8, 16, 16, 0, 16]], 9: [[0, 0, 8, 0, 8, 16, 0, 16]],
    5: [[0, 0, 8, 0, 0, 8], [16, 8, 16, 16, 8, 16]], 10: [[8, 0, 16, 0, 16, 8], [0, 8, 8, 16, 0, 16]],
    7: [[0, 0, 16, 0, 16, 16, 8, 16, 0, 8]], 14: [[8, 0, 16, 0, 16, 16, 0, 16, 0, 8]],
    13: [[0, 0, 8, 0, 16, 8, 16, 16, 0, 16]], 11: [[0, 0, 16, 0, 16, 8, 8, 16, 0, 16]], 15: [[0, 0, 16, 0, 16, 16, 0, 16]],
}

FROST_STONE = ["#4d5d7c", "#7488a8", "#9db2cb", "#c9d9e8"]
MARSH_STONE = ["#3c3034", "#5d4a4a", "#806a60", "#a68f79"]
BIOMES = {
    "frost_grove": {
        "ground": ["#bcd0e6", "#cfdff0", "#e0ebf6", "#eff6fc"], "ground_rim": "#ffffff", "ground_edge": "#7fa0bd",
        "path": ["#8d94a8", "#a0a7b9", "#b3bac9", "#c5cbd7"], "path_rim": "#7c8499", "path_edge": "#e9f1f9",
        "liquid": ["#2f719c", "#3f88b3", "#57a3c9", "#8accdf"], "bank": "#f4faff", "bank_shade": "#24587f", "spark": "#dcf6fb",
    },
    "ember_marsh": {
        "ground": ["#57433f", "#664f47", "#745a4d", "#846854"], "ground_rim": "#9b7a5c", "ground_edge": "#4a4a2c",
        "path": ["#8a6a4b", "#9d7a55", "#af8b61", "#c09c70"], "path_rim": "#694f3b", "path_edge": "#4b3935",
        "liquid": ["#1d2a2c", "#26373a", "#314744", "#46604f"], "bank": "#8d7049", "bank_shade": "#141c1f", "spark": "#f08a35",
    },
}


def bilinear(mask: int, x: float, y: float) -> float:
    tl, tr, br, bl = (float(bool(mask & bit)) for bit in (1, 2, 4, 8))
    u, v = (x + 0.5) / T, (y + 0.5) / T
    return (tl * (1 - u) + tr * u) * (1 - v) + (bl * (1 - u) + br * u) * v


class Baker:
    def __init__(self, name: str, seed: int) -> None:
        self.name, self.seed, self.pal = name, seed, BIOMES[name]
        self.edge = noise(T, T, 4, seed + 7) - 0.5
        self.props: dict[str, dict] = {}
        self.images: list[tuple[int, int, Image.Image]] = []
        self.collision: dict[str, list[list[int]]] = {}
        self.cursor = [0, PROPS, 0]

    def field(self, mask: int, x: int, y: int) -> float:
        return bilinear(mask, x, y) + self.edge[y % T, x % T] * 0.34 - 0.5

    def macro(self, ramp: list[str], seed: int, scale: tuple[int, int] = (16, 4)) -> np.ndarray:
        size = T * 4
        field = noise(size, size, scale[0], seed) * 0.68 + noise(size, size, scale[1], seed + 1) * 0.32
        order = np.argsort(np.argsort(field, axis=None)).reshape(field.shape) / field.size
        out = np.zeros((size, size, 4), np.uint8)
        for y in range(size):
            for x in range(size):
                v = order[y, x]
                out[y, x] = rgb(ramp[0 if v < 0.10 else 1 if v < 0.42 else 2 if v < 0.90 else 3])
        return out

    def terrain(self, row: int, ramp: list[str], rim: str, edge: str, seed: int, soft: bool) -> None:
        texture = self.macro(ramp, seed)
        for mask in range(1, 16):
            tile = Image.new("RGBA", (T, T))
            for y in range(T):
                for x in range(T):
                    f = self.field(mask, x, y)
                    if f <= 0:
                        if f > -0.075:
                            tile.putpixel((x, y), rgb(edge)[:3] + (150 if soft else 210,))
                        continue
                    tile.putpixel((x, y), rgb(rim) if f < 0.09 else tuple(int(v) for v in texture[y + 16, x + 16]))
            self.images.append((mask * T, row * T, tile))

    def liquid_pixel(self, waves: np.ndarray, sparks: np.ndarray, x: int, y: int, frame: int) -> tuple[int, int, int, int]:
        ramp = self.pal["liquid"]
        v = waves[(y + (frame if self.name == "ember_marsh" else 0)) % 64, (x + frame * 4) % 64]
        color = ramp[0 if v < 0.36 else 1 if v < 0.60 else 2 if v < 0.76 else 1]
        if 0.665 < v < 0.695:
            color = ramp[3]
        if sparks[y, x] > 0.9965 and (int(sparks[y, x] * 1e6) + frame) % FRAMES != 0:
            color = self.pal["spark"]
        return rgb(color)

    def liquid(self) -> None:
        waves = noise(64, 64, 8, self.seed + 21) * 0.65 + noise(64, 64, 16, self.seed + 22) * 0.35
        waves = (waves - waves.min()) / (waves.max() - waves.min())
        sparks = np.random.default_rng(self.seed + 23).random((64, 64))
        for frame in range(FRAMES):
            for mask in range(1, 16):
                tile = Image.new("RGBA", (T, T))
                for y in range(T):
                    for x in range(T):
                        f = self.field(mask, x, y)
                        if f <= -0.16:
                            continue
                        if f <= 0:
                            tile.putpixel((x, y), rgb(self.pal["bank"]))
                            continue
                        north = self.field(mask, x, y - 4) if y >= 0 else f
                        color = self.liquid_pixel(waves, sparks, x + 16, y + 16, frame)
                        if north <= 0:
                            color = rgb(self.pal["bank_shade"])
                        elif f < 0.07 + 0.02 * (frame % 2):
                            color = rgb(self.pal["liquid"][3])
                        tile.putpixel((x, y), color)
                self.images.append((mask * T, (LIQUID_MASKS + frame) * T, tile))
            for index in range(16):
                tile = Image.new("RGBA", (T, T))
                for y in range(T):
                    for x in range(T):
                        tile.putpixel((x, y), self.liquid_pixel(waves, sparks, index % 4 * T + x, index // 4 * T + y, frame))
                self.images.append((index * T, (LIQUID_FULL + frame) * T, tile))
        for mask, polygons in CORNER_POLYGONS.items():
            self.collision["%d,%d" % (mask, LIQUID_MASKS)] = polygons
        for index in range(16):
            self.collision["%d,%d" % (index, LIQUID_FULL)] = CORNER_POLYGONS[15]

    def prop(self, name: str, canvas: art.Canvas, solid: tuple[int, int, int, int] | None = None, overhead: int | None = None) -> None:
        """Register a prop. `solid` is its footprint in prop pixels; `overhead` rows draw above the hero."""
        w, h = canvas.w // T, canvas.h // T
        if self.cursor[0] + w > COLUMNS:
            self.cursor = [0, self.cursor[1] + self.cursor[2], 0]
        ax, ay = self.cursor[0], self.cursor[1]
        self.cursor[0] += w
        self.cursor[2] = max(self.cursor[2], h)
        self.images.append((ax * T, ay * T, canvas.image()))
        self.props[name] = {"at": [ax, ay], "size": [w, h], "overhead": h - 1 if overhead is None else overhead, "solid": solid}
        if solid is None:
            return
        for ty in range(h):
            for tx in range(w):
                x0, y0 = max(solid[0], tx * T) - tx * T, max(solid[1], ty * T) - ty * T
                x1, y1 = min(solid[2], tx * T + T) - tx * T, min(solid[3], ty * T + T) - ty * T
                if x1 > x0 and y1 > y0:
                    self.collision["%d,%d" % (ax + tx, ay + ty)] = [[x0, y0, x1, y0, x1, y1, x0, y1]]

    def sheet(self) -> Image.Image:
        rows = self.cursor[1] + self.cursor[2]
        out = Image.new("RGBA", (COLUMNS * T, rows * T))
        for x, y, image in self.images:
            out.paste(image, (x, y))
        return out

    def bake_terrain(self) -> None:
        p = self.pal
        self.terrain(GROUND_MASKS, p["ground"], p["ground_rim"], p["ground_edge"], self.seed + 1, True)
        self.terrain(PATH_MASKS, p["path"], p["path_rim"], p["path_edge"], self.seed + 3, False)
        self.images.append((4 * T, MACRO * T, Image.fromarray(self.macro(p["path"], self.seed + 3))))
        self.images.append((0, MACRO * T, Image.fromarray(self.macro(p["ground"], self.seed + 1))))
        self.liquid()


def scatter_pixels(seed: int, colors: list[str], count: int, size: tuple[int, int] = (2, 1)) -> art.Canvas:
    c, rng = art.Canvas(1, 1), random.Random(seed)
    for _ in range(count):
        x, y, color = rng.randint(2, 12), rng.randint(2, 12), rng.choice(colors)
        c.rect(x, y, x + rng.randint(1, size[0]), y + rng.randint(1, size[1]), color)
    return c


def pebbles(seed: int, ramp: list[str], rim: str) -> art.Canvas:
    c, rng = art.Canvas(1, 1), random.Random(seed)
    for _ in range(3):
        x, y = rng.randint(1, 10), rng.randint(3, 11)
        c.rect(x, y, x + 4, y + 3, rim)
        c.rect(x, y, x + 3, y + 2, ramp[2])
        c.rect(x, y, x + 2, y + 1, ramp[3])
    return c


def flowers(seed: int, stem: str, petals: str, heart: str) -> art.Canvas:
    c, rng = art.Canvas(1, 1), random.Random(seed)
    for x, y in ((3, 5), (10, 4), (6, 10), (12, 11)):
        y += rng.randint(-1, 1)
        c.set(x, y + 2, stem)
        c.set(x, y + 3, stem)
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            c.set(x + ox, y + oy, petals)
        c.set(x, y, heart)
    return c


def crack(seed: int, color: str, glow: str | None) -> art.Canvas:
    c, rng = art.Canvas(1, 1), random.Random(seed)
    x, y = 2.0, float(rng.randint(5, 10))
    while x < 14:
        c.set(x, y, glow if glow and rng.random() < 0.55 else color)
        c.set(x, y + 1, color)
        x += 1
        y = min(12, max(3, y + rng.choice((-1, 0, 0, 1))))
    return c


def bridge() -> art.Canvas:
    """One horizontally repeating 1x2 slice of a plank bridge."""
    c = art.Canvas(1, 2)
    for x in range(T):
        plank = x // 4
        for y in range(3, 29):
            c.set(x, y, "#5d3f2c" if x % 4 == 3 else ("#a5774c", "#96693f", "#b08357", "#9c7046")[plank])
    for x, y in ((1, 9), (6, 20), (9, 13), (13, 23), (2, 24), (10, 6)):
        c.set(x, y, "#7a5535")
    for y in (2, 26):
        c.rect(0, y, 16, y + 3, "#7b5434")
        c.rect(0, y, 16, y + 1, "#c79a66")
        c.rect(0, y + 3, 16, y + 4, "#4a3123")
        c.rect(6, y - 2, 10, y + 4, "#5d3f2c")
        c.rect(6, y - 2, 9, y + 2, "#b5895a")
    return c


def frost_props(b: Baker) -> None:
    needles = ["#1d4357", "#28596b", "#35707d", "#4a8b91"]
    ice = ["#6ea3cc", "#8fc1e0", "#b4dcee", "#dcf3fa"]
    bark, rim = ("#7c6a70", "#56495a"), "#1b3047"
    for i in range(2):
        b.prop("pine_%d" % i, art.pine(2, 3, 11 + i, True, needles, bark, rim), (10, 36, 22, 47))
    b.prop("pine_tall", art.pine(3, 4, 17, True, needles, bark, rim), (17, 50, 31, 63))
    b.prop("ice_tree", art.broadleaf(3, 3, 23, ice, ("#a2adc4", "#6f7b9b"), "#48739f", 0.0, True), (17, 34, 31, 47))
    b.prop("bare_tree", art.bare_tree(2, 3, 31, ("#93a0b8", "#5d6a88"), "#36435f", None, True), (10, 36, 22, 47))
    b.prop("boulder", art.boulder(2, 2, 41, FROST_STONE, "#33415e", True), (2, 14, 30, 31))
    b.prop("rock", art.boulder(1, 1, 43, FROST_STONE, "#33415e", True), (2, 5, 14, 15))
    blue = ("#3f7fc0", "#6fc0e8", "#b6ecf8", "#ffffff")
    violet = ("#6258b8", "#9a92e6", "#cfcaf8", "#ffffff")
    b.prop("crystal_tall", art.crystals(2, 3, 51, blue, "#235082"), (5, 34, 27, 47))
    b.prop("crystal_blue", art.crystals(2, 2, 53, blue, "#235082"), (4, 17, 28, 31))
    b.prop("crystal_violet", art.crystals(2, 2, 57, violet, "#3b3480"), (4, 17, 28, 31))
    b.prop("crystal_small", art.crystals(1, 1, 59, blue, "#235082"), (2, 6, 14, 15))
    b.prop("column", art.column(False, FROST_STONE, "#33415e", "#8fe9ff", True), (1, 18, 15, 31))
    b.prop("column_broken", art.column(True, FROST_STONE, "#33415e", "#8fe9ff", True), (1, 5, 15, 15))
    b.prop("arch", art.arch(FROST_STONE, "#33415e", "#8fe9ff", True, 61), (2, 34, 14, 47))
    b.collision["%d,%d" % (b.props["arch"]["at"][0] + 3, b.props["arch"]["at"][1] + 2)] = [[2, 2, 14, 2, 14, 15, 2, 15]]
    b.prop("cat_idol", art.cat_idol(FROST_STONE, "#33415e", "#8fe9ff", True), (4, 34, 28, 47))
    b.prop("lantern", art.lantern(("#8c6a4f", "#5e4638"), "#33283a", True), (5, 20, 12, 31))
    b.prop("log", art.log(("#8c6f60", "#62494a"), "#38293a", "#ffffff", True), (2, 5, 30, 15))
    b.prop("bridge", bridge(), None, 0)
    details = {
        "tuft_a": art.tuft(1, ["#7fb0b5", "#5f97a3", "#a3cbd0"], "#f8fcff"), "tuft_b": art.tuft(2, ["#6fa5ad", "#8fbec4"], "#f8fcff", 5, 5),
        "drift_a": scatter_pixels(3, ["#ffffff", "#c2d6ea"], 7, (5, 2)), "drift_b": scatter_pixels(4, ["#ffffff", "#b4cae2"], 6, (4, 2)),
        "sparkle": scatter_pixels(5, ["#ffffff", "#9fdcf0"], 6, (1, 1)), "pebbles": pebbles(6, FROST_STONE, "#5f7090"),
        "bloom_blue": flowers(7, "#5f97a3", "#6f9be8", "#fff3b0"), "bloom_white": flowers(8, "#5f97a3", "#b39df0", "#ffffff"),
    }
    for name, canvas in details.items():
        b.prop(name, canvas, None, 0)
    b.prop("floe", art.boulder(1, 1, 71, ["#a9d4e8", "#c5e5f2", "#e0f3fa", "#ffffff"], "#7fb8d6"), None, 0)


def marsh_props(b: Baker) -> None:
    ember = ["#6e2a2b", "#963b2c", "#c45a30", "#e88a3f"]
    olive = ["#3a3c26", "#50522d", "#6d6d37", "#8f8a45"]
    bark, rim = ("#6f4f45", "#46322f"), "#261a1e"
    b.prop("ember_willow", art.broadleaf(3, 4, 13, ember, bark, "#40191f", 0.75), (17, 50, 31, 63))
    b.prop("ember_tree", art.broadleaf(3, 3, 19, ember, bark, "#40191f", 0.3), (17, 34, 31, 47))
    b.prop("bog_tree", art.broadleaf(3, 4, 29, olive, bark, "#232417", 0.85), (17, 50, 31, 63))
    b.prop("dead_tree", art.bare_tree(2, 3, 37, ("#6a5450", "#3f3032"), rim, "#f08a35"), (10, 36, 22, 47))
    b.prop("dead_tree_b", art.bare_tree(3, 3, 44, ("#6a5450", "#3f3032"), rim), (18, 36, 30, 47))
    b.prop("boulder", art.boulder(2, 2, 46, MARSH_STONE, rim), (2, 14, 30, 31))
    b.prop("ember_rock", art.boulder(2, 2, 49, ["#2b2226", "#403236", "#564344", "#6f5852"], "#1c1418", False, "#f58a34"), (2, 14, 30, 31))
    b.prop("rock", art.boulder(1, 1, 47, MARSH_STONE, rim), (2, 5, 14, 15))
    glow = ("#a8433a", "#dd6b42", "#f6a35a")
    b.prop("mushroom_big", art.mushroom(True, glow, ("#e6cfa4", "#ab8d6d"), "#3f2024", "#ffe2a0"), (9, 18, 23, 31))
    b.prop("column", art.column(False, MARSH_STONE, rim, "#ffa548", False), (1, 18, 15, 31))
    b.prop("column_broken", art.column(True, MARSH_STONE, rim, "#ffa548", False), (1, 5, 15, 15))
    b.prop("arch", art.arch(MARSH_STONE, rim, "#ffa548", False, 63), (2, 34, 14, 47))
    b.collision["%d,%d" % (b.props["arch"]["at"][0] + 3, b.props["arch"]["at"][1] + 2)] = [[2, 2, 14, 2, 14, 15, 2, 15]]
    b.prop("cat_idol", art.cat_idol(MARSH_STONE, rim, "#ffa548", False), (4, 34, 28, 47))
    b.prop("lantern", art.lantern(("#7d5a42", "#523a30"), rim, False), (5, 20, 12, 31))
    b.prop("log", art.log(("#7a5a49", "#523b35"), rim, "#8f9a45", False), (2, 5, 30, 15))
    b.prop("bridge", bridge(), None, 0)
    b.prop("cattails", art.cattails(3), None, 1)
    details = {
        "mushrooms": art.mushroom(False, glow, ("#e6cfa4", "#ab8d6d"), "#3f2024", "#ffe2a0"),
        "tuft_a": art.tuft(1, ["#8a8a45", "#6b6d38", "#a39a52"], None, 8), "tuft_b": art.tuft(2, ["#a9683a", "#8a4f30"], "#e8a04b", 6, 6),
        "moss_a": scatter_pixels(3, ["#6d6f37", "#7f8040", "#565a30"], 9, (4, 2)), "moss_b": scatter_pixels(4, ["#6d6f37", "#565a30"], 7, (5, 2)),
        "embers": scatter_pixels(5, ["#f08a35", "#ffc25e", "#b84a2c"], 5, (1, 1)), "ash": scatter_pixels(6, ["#8d7a70", "#4a3835"], 7, (3, 1)),
        "pebbles": pebbles(7, MARSH_STONE, "#3a2c2c"), "crack": crack(8, "#38282a", "#f08a35"), "crack_b": crack(12, "#3f2f2f", None),
        "bloom": flowers(9, "#6b6d38", "#d9486a", "#ffd37a"), "lily": flowers(10, "#4d6440", "#5f7f45", "#8fae58"),
    }
    for name, canvas in details.items():
        b.prop(name, canvas, None, 0)


class Layout:
    """Hand-laid map: terrain lives on tile corners, props on tiles, walkability on half tiles."""

    def __init__(self, baker: Baker, origin: tuple[int, int], size: tuple[int, int], title: str) -> None:
        self.b, self.origin, self.size, self.title = baker, origin, size, title
        w, h = size
        self.land = np.zeros((h + 1, w + 1), bool)
        self.water = np.zeros((h + 1, w + 1), bool)
        self.road = np.zeros((h + 1, w + 1), bool)
        self.bridges: set[tuple[int, int]] = set()
        self.reserved: set[tuple[int, int]] = set()
        self.layers: dict[str, list[int]] = {k: [] for k in ("Ground", "Path", "Liquid", "BridgeLiquid", "Bridge", "Details", "Props", "Overhead", "OverheadTop")}
        self.solid = np.zeros((h * 2, w * 2), bool)
        self.rng = random.Random(baker.seed)
        self.points: dict[str, list[int]] = {}

    def corners(self):
        for y in range(self.size[1] + 1):
            for x in range(self.size[0] + 1):
                yield x, y, x + self.origin[0], y + self.origin[1]

    def polygon(self, points: list[tuple[float, float]]) -> None:
        wobble = noise(128, 128, 4, self.b.seed + 40)
        for x, y, gx, gy in self.corners():
            if gx >= 100:
                inside_x = 99.5
            else:
                inside_x = gx
            px, py, inside = inside_x + (wobble[gy, gx] - 0.5) * 2.6, gy + (wobble[gx, gy] - 0.5) * 2.6, False
            for i, (x1, y1) in enumerate(points):
                x2, y2 = points[i - 1]
                if (y1 > py) != (y2 > py) and px < (x2 - x1) * (py - y1) / (y2 - y1) + x1:
                    inside = not inside
            self.land[y, x] = inside

    def pool(self, cx: float, cy: float, rx: float, ry: float) -> None:
        wobble = noise(128, 128, 4, self.b.seed + 41)
        for x, y, gx, gy in self.corners():
            if math.hypot((gx - cx) / rx, (gy - cy) / ry) + (wobble[gy, gx] - 0.5) * 0.4 < 1:
                self.water[y, x] = True

    def stroke(self, grid: np.ndarray, points: list[tuple[float, float]], radius: float) -> None:
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            for x, y, gx, gy in self.corners():
                length = (x2 - x1) ** 2 + (y2 - y1) ** 2
                t = min(1, max(0, ((gx - x1) * (x2 - x1) + (gy - y1) * (y2 - y1)) / length))
                if math.hypot(gx - x1 - t * (x2 - x1), gy - y1 - t * (y2 - y1)) <= radius:
                    grid[y, x] = True

    def bridge(self, x0: int, x1: int, y: int) -> None:
        """Two-tile-high bridge covering global cells x0..x1 on rows y and y+1."""
        for gx in range(x0, x1 + 1):
            for gy in (y, y + 1):
                self.bridges.add((gx - self.origin[0], gy - self.origin[1]))

    def mask(self, grid: np.ndarray, x: int, y: int) -> int:
        return sum(bit for bit, ox, oy in CORNERS if grid[y + oy, x + ox])

    def finish_terrain(self) -> None:
        w, h = self.size
        # Terrain never touches the biome rim, so shores and roads always end on biome ground.
        inner = self.land.copy()
        inner[1:, :] &= self.land[:-1, :]
        inner[:-1, :] &= self.land[1:, :]
        inner[:, 1:] &= self.land[:, :-1]
        inner[:, :-1] &= self.land[:, 1:]
        self.water &= inner
        self.road &= self.land
        # Roads end under the first plank; elsewhere shores keep one tile clear of them.
        for x, y in self.bridges:
            if (x - 1, y) in self.bridges:
                self.road[max(0, y - 2):y + 4, x] = False
        for y, x in np.argwhere(self.road):
            if not any((x + ox, y + oy) in self.bridges for ox in range(-2, 2) for oy in range(-3, 3)):
                self.water[max(0, y - 1):y + 2, max(0, x - 1):x + 2] = False
        for y in range(h):
            for x in range(w):
                land, water, road = (self.mask(g, x, y) for g in (self.land, self.water, self.road))
                gx, gy = x + self.origin[0], y + self.origin[1]
                if gx >= 100:
                    continue
                if land == 15:
                    self.put("Ground", x, y, gx % 4, MACRO + gy % 4)
                elif land:
                    self.put("Ground", x, y, land, GROUND_MASKS)
                if water:
                    row = (gx % 4 + gy % 4 * 4, LIQUID_FULL) if water == 15 else (water, LIQUID_MASKS)
                    over = (x, y) in self.bridges
                    self.put("BridgeLiquid" if over else "Liquid", x, y, *row)
                    if not over:
                        for bit, ox, oy in CORNERS:
                            if water & bit:
                                self.solid[y * 2 + oy, x * 2 + ox] = True
                if road and not water and (x, y) not in self.bridges:
                    self.put("Path", x, y, *((4 + gx % 4, MACRO + gy % 4) if road == 15 else (road, PATH_MASKS)))
        for x, y in sorted(self.bridges):
            top = (x, y - 1) not in self.bridges
            ax, ay = self.b.props["bridge"]["at"]
            self.put("Bridge", x, y, ax, ay + (0 if top else 1))

    def put(self, layer: str, x: int, y: int, ax: int, ay: int) -> None:
        self.layers[layer] += [x + self.origin[0], y + self.origin[1], ax, ay]

    def reserve(self, gx: float, gy: float, rx: float, ry: float) -> None:
        for y in range(self.size[1]):
            for x in range(self.size[0]):
                if math.hypot((x + self.origin[0] + 0.5 - gx) / rx, (y + self.origin[1] + 0.5 - gy) / ry) < 1:
                    self.reserved.add((x, y))

    def free(self, x: int, y: int) -> bool:
        w, h = self.size
        if not (0 <= x < w and 0 <= y < h) or x + self.origin[0] >= 100:
            return False
        return self.mask(self.land, x, y) == 15 and not self.mask(self.water, x, y) and not self.mask(self.road, x, y) and (x, y) not in self.bridges and (x, y) not in self.used

    used: set[tuple[int, int]]

    def landmark(self, name: str, gx: int, gy: int) -> None:
        """Place a prop that must exist, nudging it up to two tiles off roads and shores."""
        for ox, oy in sorted(((x, y) for x in range(-2, 3) for y in range(-2, 3)), key=lambda o: (abs(o[0]) + abs(o[1]), o)):
            if self.place(name, gx + ox, gy + oy):
                self.protect(name, gx + ox, gy + oy)
                return
        raise ValueError(f"{self.b.name}: {name} does not fit near {(gx, gy)}")

    def protect(self, name: str, gx: int, gy: int) -> None:
        w, h = self.b.props[name]["size"]
        self.protected |= {(gx - self.origin[0] + i, gy - self.origin[1] - j) for i in range(w) for j in range(h)}

    def place(self, name: str, gx: int, gy: int, over_road: bool = False) -> bool:
        """Place a prop whose bottom-left tile is global cell (gx, gy); False when it does not fit."""
        prop = self.b.props[name]
        (w, h), (ax, ay) = prop["size"], prop["at"]
        left, top = gx - self.origin[0], gy - self.origin[1] - h + 1
        foot = [(left + i, top + h - 1) for i in range(w)]
        cells = [(left + i, top + j) for j in range(h) for i in range(w)]
        if any(not (0 <= x < self.size[0] and 0 <= y < self.size[1]) or x + self.origin[0] >= 100 for x, y in cells) or any(not self.free(*c) for c in foot if not (over_road and self.mask(self.road, *c))) or any(c in self.solid_art for c in foot) or any(self.canopy.get(c, 0) >= 2 for c in cells) or any(c in self.protected for c in cells):
            return False
        for index, (x, y) in enumerate(cells):
            row = index // w
            if row < prop["overhead"]:
                self.canopy[(x, y)] = self.canopy.get((x, y), 0) + 1
                self.crowns.append((gy, x, y, ax + index % w, ay + row))
            else:
                self.put("Props" if prop["solid"] else "Details", x, y, ax + index % w, ay + row)
                self.solid_art.add((x, y))
            for bx1 in self.b.collision.get("%d,%d" % (ax + index % w, ay + row), []):
                for oy in (0, 1):
                    for ox in (0, 1):
                        if min(bx1[0::2]) < ox * 8 + 7 and max(bx1[0::2]) > ox * 8 + 1 and min(bx1[1::2]) < oy * 8 + 7 and max(bx1[1::2]) > oy * 8 + 1:
                            self.solid[y * 2 + oy, x * 2 + ox] = True
        self.used.update(foot)
        return True

    def begin_props(self) -> None:
        self.used, self.solid_art, self.protected = set(), set(), set()
        self.canopy: dict[tuple[int, int], int] = {}
        self.crowns: list[tuple[int, int, int, int, int]] = []

    def finish_props(self) -> None:
        """Split overlapping crowns into two layers, southern trees in front."""
        taken = set()
        for _, x, y, ax, ay in sorted(self.crowns):
            self.put("OverheadTop" if (x, y) in taken else "Overhead", x, y, ax, ay)
            taken.add((x, y))

    def grove(self, cx: float, cy: float, rx: float, ry: float, kinds: list[str], tries: int) -> None:
        for _ in range(tries):
            a, r = self.rng.uniform(0, math.tau), math.sqrt(self.rng.random())
            gx, gy = int(cx + math.cos(a) * rx * r), int(cy + math.sin(a) * ry * r)
            name = self.rng.choice(kinds)
            w = self.b.props[name]["size"][0]
            foot = [(gx + i - self.origin[0], gy - self.origin[1]) for i in range(w)]
            if any(c in self.reserved for c in foot) or any((x, y + o) in self.used for x, y in foot for o in (-1, 0, 1)):
                continue
            self.place(name, gx, gy)

    def details(self, table: list[tuple[str, int]], chance: float) -> None:
        names, weights = zip(*table)
        patch = noise(128, 128, 8, self.b.seed + 60)
        for y in range(self.size[1]):
            for x in range(self.size[0]):
                gx, gy = x + self.origin[0], y + self.origin[1]
                if self.free(x, y) and (x, y) not in self.canopy and self.rng.random() < chance * (0.35 + 1.3 * patch[gy, gx]):
                    self.place(self.rng.choices(names, weights)[0], gx, gy)

    def afloat(self, name: str, spots: list[tuple[int, int]]) -> None:
        for gx, gy in spots:
            x, y = gx - self.origin[0], gy - self.origin[1]
            if self.mask(self.water, x, y) != 15 or (x, y) in self.bridges:
                raise ValueError(f"{self.b.name}: {name} at {(gx, gy)} is not on open water")
            self.put("Details", x, y, *self.b.props[name]["at"])

    def point(self, name: str, gx: float, gy: float) -> None:
        self.points[name] = [round(gx * 32), round(gy * 32)]

    def check(self) -> None:
        """Every open lattice point of the biome must be reachable from its landmarks."""
        h, w = self.solid.shape
        open_at = lambda i, j: 0 < i < w and 0 < j < h and not self.solid[j - 1:j + 1, i - 1:i + 1].any()
        start = next(iter(self.points.values()))
        node = (round(start[0] / 16) - self.origin[0] * 2, round(start[1] / 16) - self.origin[1] * 2)
        seen, queue = {node}, deque([node])
        while queue:
            i, j = queue.popleft()
            for n in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if n not in seen and open_at(*n):
                    seen.add(n)
                    queue.append(n)
        for name, (px, py) in self.points.items():
            n = (round(px / 16) - self.origin[0] * 2, round(py / 16) - self.origin[1] * 2)
            if n not in seen:
                raise ValueError(f"{self.b.name}: landmark {name} is unreachable")

    def export(self) -> dict:
        rows = lambda grid: ["".join("#" if v else "." for v in row) for row in grid]
        road = np.zeros_like(self.solid)
        for y in range(self.size[1]):
            for x in range(self.size[0]):
                road[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = bool(self.mask(self.road, x, y)) or (x, y) in self.bridges
        land = np.zeros_like(self.solid)
        for y in range(self.size[1]):
            for x in range(self.size[0]):
                land[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = self.mask(self.land, x, y) == 15
        return {
            "name": self.b.name, "title": self.title, "origin": list(self.origin), "size": list(self.size), "points": self.points,
            "animated_rows": [LIQUID_MASKS, LIQUID_FULL], "frames": FRAMES,
            "collision": self.b.collision, "layers": self.layers, "solid": rows(self.solid), "road": rows(road), "land": rows(land),
        }


def frost_grove() -> tuple[Baker, Layout]:
    b = Baker("frost_grove", 1207)
    b.bake_terrain()
    frost_props(b)
    m = Layout(b, (60, 4), (40, 40), "МОРОЗНАЯ РОЩА")
    m.polygon([(64, 9), (73, 6), (84, 7.5), (92, 5.5), (104, 6), (104, 40), (90, 42), (80, 40.5), (69, 41), (64.5, 34), (61.5, 26), (63, 18)])
    m.pool(83, 17, 6.2, 4.2)
    m.pool(78.5, 36, 3.4, 2.2)
    m.stroke(m.water, [(82, 20), (81.5, 25), (80.5, 30), (79, 35)], 1.45)
    m.stroke(m.road, [(61, 23), (67, 22.5), (72, 25), (76, 28), (87, 28), (92, 25), (95, 20), (97, 16)], 1.25)
    m.stroke(m.road, [(71, 25), (70, 20), (71, 14.5)], 1.05)
    m.stroke(m.road, [(90, 27), (92, 32), (92.5, 35)], 1.05)
    m.bridge(78, 83, 27)
    m.finish_terrain()
    m.begin_props()
    m.point("west_gate", 65, 22.5)
    m.point("crystal_circle", 71, 14)
    m.point("east_bank", 88, 28)
    m.point("ruined_arch", 92.5, 36)
    m.point("portal_glade", 95, 17)
    m.point("frozen_hollow", 94, 10)
    # Crystal circle around the cat idol.
    m.landmark("cat_idol", 70, 11)
    for name, x, y in (("crystal_blue", 66, 12), ("crystal_violet", 74, 12), ("crystal_violet", 67, 16), ("crystal_blue", 74, 16), ("crystal_tall", 67, 9), ("crystal_tall", 73, 9)):
        m.landmark(name, x, y)
    m.reserve(71, 13.5, 5.5, 5)
    # Ruined gate at the end of the southern path.
    if not m.place("arch", 91, 34, True):
        raise ValueError("arch does not fit")
    m.protect("arch", 91, 34)
    for name, x, y in (("column", 88, 34), ("column_broken", 87, 37), ("column", 97, 34), ("column_broken", 97, 37), ("crystal_small", 90, 38), ("crystal_small", 95, 38)):
        m.landmark(name, x, y)
    m.reserve(92.5, 35.5, 6, 4)
    for x, y in ((74, 24), (77, 26), (85, 26), (90, 24), (68, 20), (90, 30), (94, 24)):
        m.landmark("lantern", x, y)
    m.reserve(96.5, 16, 3.4, 3.4)
    m.reserve(94, 10.5, 2.4, 2)
    for name, x, y in (("crystal_tall", 96, 9), ("crystal_violet", 91, 9), ("boulder", 75, 21), ("boulder", 85, 32), ("log", 73, 31), ("log", 87, 23), ("boulder", 89, 14)):
        m.landmark(name, x, y)
    evergreen = ["pine_0", "pine_1", "pine_tall", "pine_tall", "pine_0"]
    mixed = ["ice_tree", "pine_0", "bare_tree", "ice_tree", "pine_tall"]
    for cx, cy, rx, ry, kinds, tries in (
        (69, 34, 5, 6, evergreen, 110), (65, 15, 3, 4, evergreen, 40), (78, 11, 4, 3, evergreen, 40), (87, 10, 5, 3, mixed, 60),
        (75, 19, 3, 4, mixed, 36), (86, 36, 4, 5, evergreen, 60), (97, 28, 3, 5, evergreen, 50), (92, 21, 3, 3, mixed, 24),
        (65, 27, 4, 4, mixed, 40), (75, 38, 5, 3, mixed, 40), (85, 24, 3, 2, mixed, 14), (98, 11, 2, 3, evergreen, 20),
    ):
        m.grove(cx, cy, rx, ry, kinds, tries)
    m.grove(81, 23, 19, 18, ["rock", "crystal_small", "rock", "pine_1", "bare_tree"], 70)
    m.afloat("floe", [(82, 15), (85, 18), (80, 17), (84, 14), (79, 36)])
    m.details([("tuft_a", 5), ("tuft_b", 4), ("drift_a", 6), ("drift_b", 6), ("sparkle", 4), ("pebbles", 2), ("bloom_blue", 2), ("bloom_white", 2)], 0.34)
    m.finish_props()
    m.check()
    return b, m


def ember_marsh() -> tuple[Baker, Layout]:
    b = Baker("ember_marsh", 3319)
    b.bake_terrain()
    marsh_props(b)
    m = Layout(b, (60, 55), (40, 41), "ПЕПЕЛЬНОЕ БОЛОТО")
    m.polygon([(64, 59), (74, 57), (85, 58.5), (94, 56.5), (104, 57), (104, 93), (92, 94), (82, 92.5), (70, 93.5), (65, 87), (61.5, 78), (62.5, 68)])
    for pool in ((71, 66, 4.6, 3), (88, 65, 5.4, 3.4), (84.5, 82, 6, 4.2), (69.5, 83, 3.8, 3), (95.5, 78, 2.6, 2.2)):
        m.pool(*pool)
    m.stroke(m.water, [(88, 67), (87, 73), (85, 80)], 1.45)
    m.stroke(m.road, [(61, 75), (68, 74.5), (76, 75), (92, 75), (95, 71), (96, 66)], 1.25)
    m.stroke(m.road, [(77, 75), (78, 68), (78.5, 62)], 1.05)
    m.stroke(m.road, [(76, 75), (76, 83), (77, 89)], 1.05)
    m.stroke(m.road, [(77, 88.5), (86, 89), (93, 88)], 1.05)
    m.bridge(84, 89, 74)
    m.finish_terrain()
    m.begin_props()
    m.point("west_gate", 65, 75)
    m.point("cat_shrine", 78.5, 62)
    m.point("east_bank", 91, 75)
    m.point("sunken_gate", 93.5, 89)
    m.point("hidden_glade", 95, 62)
    m.point("south_camp", 77, 89)
    m.landmark("cat_idol", 78, 60)
    for name, x, y in (("column", 75, 61), ("column", 82, 61), ("column_broken", 75, 64), ("column_broken", 82, 64), ("ember_rock", 73, 61)):
        m.landmark(name, x, y)
    m.reserve(78.5, 62, 4.5, 3.5)
    if not m.place("arch", 92, 86, True):
        raise ValueError("arch does not fit")
    m.protect("arch", 92, 86)
    for name, x, y in (("column", 90, 86), ("column_broken", 98, 86), ("ember_rock", 97, 90), ("ember_rock", 89, 91)):
        m.landmark(name, x, y)
    m.reserve(94, 88, 5, 3.4)
    for x, y in ((72, 72), (80, 73), (83, 73), (90, 73), (74, 78), (79, 87), (66, 72), (94, 75)):
        m.landmark("lantern", x, y)
    m.reserve(95, 62, 3, 2.4)
    for name, x, y in (("mushroom_big", 93, 60), ("mushroom_big", 97, 61), ("mushroom_big", 98, 64), ("log", 71, 88), ("log", 80, 78), ("boulder", 80, 70), ("ember_rock", 91, 80), ("boulder", 66, 79), ("mushroom_big", 73, 79)):
        m.landmark(name, x, y)
    glow = ["ember_willow", "ember_tree", "ember_tree", "dead_tree"]
    bog = ["bog_tree", "dead_tree", "dead_tree_b", "ember_willow"]
    for cx, cy, rx, ry, kinds, tries in (
        (66, 62, 4, 4, bog, 46), (84, 61, 4, 3, glow, 30), (91, 60, 4, 3, glow, 30), (82, 69, 4, 4, glow, 34), (66, 70, 3, 3, glow, 20),
        (97, 71, 3, 5, bog, 40), (72, 78, 4, 4, bog, 26), (69, 90, 5, 3, glow, 44), (79, 80, 3, 5, bog, 30), (84, 91, 5, 2, bog, 24),
        (92, 82, 4, 4, glow, 34), (65, 84, 3, 5, glow, 30), (98, 83, 2, 5, bog, 20),
    ):
        m.grove(cx, cy, rx, ry, kinds, tries)
    m.grove(80, 75, 19, 18, ["rock", "dead_tree", "ember_rock", "rock", "log", "boulder"], 70)
    m.afloat("lily", [(70, 66), (73, 66), (87, 64), (90, 66), (83, 82), (86, 83), (69, 83), (84, 80)])
    # Reeds hug the shoreline.
    for y in range(m.size[1]):
        for x in range(m.size[0]):
            near = any(0 <= x + o < m.size[0] and m.mask(m.water, x + o, min(m.size[1] - 1, max(0, y + p))) for o, p in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if near and m.free(x, y) and m.rng.random() < 0.38:
                m.place("cattails", x + m.origin[0], y + m.origin[1])
    m.details([("tuft_a", 6), ("tuft_b", 5), ("moss_a", 6), ("moss_b", 6), ("embers", 3), ("ash", 4), ("pebbles", 2), ("crack", 2), ("crack_b", 2), ("bloom", 2), ("mushrooms", 2)], 0.42)
    m.finish_props()
    m.check()
    return b, m


def resource_sheet() -> Image.Image:
    """32x48 sprites. Rows: forest, frost_grove, ember_marsh. Columns: tree, rock, berry, herb, crystal."""
    blue = ("#3f7fc0", "#6fc0e8", "#b6ecf8", "#ffffff")
    amber = ("#b5482c", "#ee8638", "#ffc766", "#fff4cf")
    grass = ["#2f6a34", "#478a34", "#66a838", "#8cc447"]
    rows = [
        [art.broadleaf(2, 3, 5, grass, ("#a06c48", "#744a35"), "#23492b"), art.padded(art.boulder(2, 2, 41, ["#5f6a6c", "#868f8f", "#aab3b0", "#d0d6cf"], "#3c4648"), 2, 3),
         art.berry_bush(grass, "#23492b", ("#d63d55", "#ffb0b4"), 9, False), art.herb(("#7fbf4d", "#4a8a3a"), ("#f3e58a", "#ffffff"), "#23492b"), art.padded(art.crystals(2, 2, 53, blue, "#235082"), 2, 3)],
        [art.pine(2, 3, 12, True, ["#1d4357", "#28596b", "#35707d", "#4a8b91"], ("#7c6a70", "#56495a"), "#1b3047"), art.padded(art.boulder(2, 2, 42, FROST_STONE, "#33415e", True), 2, 3),
         art.berry_bush(["#25566a", "#347383", "#4d9399", "#7bb8b6"], "#1b3047", ("#5a6fe0", "#c9d4ff"), 9, True), art.herb(("#7fb9bd", "#4f8b9b"), ("#a7e6f7", "#ffffff"), "#1b3047"), art.padded(art.crystals(2, 2, 54, blue, "#235082"), 2, 3)],
        [art.bare_tree(2, 3, 38, ("#6a5450", "#3f3032"), "#261a1e", "#f08a35"), art.padded(art.boulder(2, 2, 46, MARSH_STONE, "#261a1e"), 2, 3),
         art.berry_bush(["#4b4a2a", "#646233", "#83803f", "#a59f52"], "#262516", ("#f0702f", "#ffd27a"), 9, False), art.herb(("#a3a04e", "#6b6d38"), ("#e85a4a", "#ffd37a"), "#262516"), art.padded(art.crystals(2, 2, 55, amber, "#6b2620"), 2, 3)],
    ]
    out = Image.new("RGBA", (5 * 32, 3 * 48))
    for y, row in enumerate(rows):
        for x, canvas in enumerate(row):
            out.paste(canvas.image(), (x * 32, y * 48))
    return out


def bake(target: Path) -> None:
    target.mkdir(parents=True, exist_ok=True)
    for baker, layout in (frost_grove(), ember_marsh()):
        baker.sheet().save(target / f"{baker.name}.png")
        text = json.dumps(layout.export(), ensure_ascii=False, separators=(",", ":"))
        (target / f"{baker.name}.json").write_text(text + "\n", encoding="utf-8")
    resource_sheet().save(target / "resources.png")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    if not parser.parse_args().check:
        bake(OUT)
        return 0
    with tempfile.TemporaryDirectory() as folder:
        bake(Path(folder))
        for fresh in sorted(Path(folder).iterdir()):
            old = OUT / fresh.name
            same = old.exists() and (np.array_equal(np.asarray(Image.open(old)), np.asarray(Image.open(fresh))) if fresh.suffix == ".png" else old.read_text(encoding="utf-8") == fresh.read_text(encoding="utf-8"))
            if not same:
                print(f"{old} is stale: run generate_biomes.py", file=sys.stderr)
                return 1
    print("biome assets are up to date")
    return 0


if __name__ == "__main__":
    sys.exit(main())
