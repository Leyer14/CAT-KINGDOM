#!/usr/bin/env python3
"""Bake the starting village and the Wildwood forest: tileset, hand-laid map, collision, walkability.

Output (deterministic): assets/biomes/wildwood.png and wildwood.json, read by scripts/wildwood.gd.
Run from anywhere: python3 godot/tools/generate_wildwood.py [--check] [--preview map.png]
Coordinates below are world cells (32 world px, 16 art px); a prop is anchored by its bottom-left cell.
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

import wildwood_art as art
from biome_art import T, Canvas, noise, rgb

OUT = Path(__file__).resolve().parent.parent / "assets" / "biomes"
SIDE = 100
COLUMNS = 64
CORNERS = ((1, 0, 0), (2, 1, 0), (4, 1, 1), (8, 0, 1))
LAYERS = ("Ground", "Meadow", "Floor", "Soil", "Path", "Plaza", "Liquid", "BridgeLiquid", "Cliff", "Bridge", "Details", "Props", "Overhead", "OverheadTop", "OverheadPeak")
SPRUCE = ["#1d4038", "#28584a", "#377358", "#549067", "#7fb07d"]
GRASS = ["#4f9142", "#5a9d47", "#66a94c", "#77b755"]
FLOOR = ["#33633a", "#3d7240", "#488046", "#58904c"]
DIRT = ["#b4875a", "#bd9162", "#c79b69", "#d2a975"]
SOIL = ["#54362e", "#6b4638", "#7f5643", "#966a50"]
WATER = ["#2b7390", "#3588a2", "#48a0b2", "#8fd6d6"]
SPAWN, TRADER = (760, 850), (920, 900)


def ranked(field: np.ndarray) -> np.ndarray:
    return np.argsort(np.argsort(field, axis=None)).reshape(field.shape) / field.size


class Tileset:
    """Packs art into a 16 px atlas. Terrain textures repeat; edges come from corner masks."""

    def __init__(self) -> None:
        self.images: list[tuple[int, int, Image.Image]] = []
        self.free: dict[int, list[list[int]]] = {}
        self.rows = 0
        self.props: dict[str, dict] = {}
        self.collision: dict[str, list[list[int]]] = {}
        self.animated: dict[str, list[int]] = {}
        self.terrain: dict[str, dict] = {}
        self.edge = noise(32, 32, 4, 77) - 0.5

    def alloc(self, w: int, h: int) -> tuple[int, int]:
        for shelf in self.free.setdefault(h, []):
            if shelf[0] + w <= COLUMNS:
                shelf[0] += w
                return shelf[0] - w, shelf[1]
        self.free[h].append([w, self.rows])
        self.rows += h
        return 0, self.rows - h

    def add(self, image: Image.Image) -> tuple[int, int]:
        ax, ay = self.alloc(image.width // T, image.height // T)
        self.images.append((ax * T, ay * T, image))
        return ax, ay

    def field(self, mask: int, x: int, y: int, vx: int = 0, vy: int = 0) -> float:
        tl, tr, br, bl = (float(bool(mask & b)) for b in (1, 2, 4, 8))
        u, v = (x + 0.5) / T, (y + 0.5) / T
        value = (tl * (1 - u) + tr * u) * (1 - v) + (bl * (1 - u) + br * u) * v
        return value + self.edge[(vy * T + y) % 32, (vx * T + x) % 32] * 0.40 - 0.5

    def ground(self, name: str, texture: np.ndarray, rim: str | None = None, edge: str | None = None, soft: bool = False) -> None:
        """Full tiles repeat with the texture; mask tiles come in a 2x2 set so edges do not repeat."""
        period = texture.shape[0] // T
        full = self.add(Image.fromarray(texture))
        masks = {}
        if rim:
            for vy in range(2):
                for vx in range(2):
                    for mask in range(1, 15):
                        tile = Image.new("RGBA", (T, T))
                        for y in range(T):
                            for x in range(T):
                                f = self.field(mask, x, y, vx, vy)
                                if soft and f < 0.12 and art.chance(vx * T + x, vy * T + y, 3) > (f + 0.14) * 3.9:
                                    continue
                                if f <= -0.10 or (f <= 0 and (edge is None or soft)):
                                    continue
                                color = rgb(edge) if f <= 0 else tuple(int(v) for v in texture[vy * T + y, vx * T + x])
                                if 0 < f < 0.09 and not soft:
                                    color = rgb(rim)
                                tile.putpixel((x, y), color)
                        masks[(mask, vx, vy)] = self.add(tile)
        self.terrain[name] = {"full": full, "period": period, "masks": masks}

    def liquid(self) -> None:
        # Stretched sideways: calm horizontal ripples instead of round caustics.
        stretched = np.repeat(noise(16, 64, 4, 21), 4, axis=1)
        stretched = sum(np.roll(stretched, k, axis=1) for k in range(4)) / 4
        waves = stretched * 0.66 + noise(64, 64, 16, 22) * 0.34
        waves = (waves - waves.min()) / (waves.max() - waves.min())
        glints = np.random.default_rng(23).random((64, 64))

        def pixel(x: int, y: int, frame: int, depth: float) -> str:
            v = waves[(y + frame) % 64, (x + frame * 2) % 64]
            if 0.62 < v < 0.655:
                return WATER[3] if depth < 0.4 or glints[y % 64, x % 64] > 0.5 else WATER[2]
            if glints[y % 64, x % 64] > 0.997 and (x + frame) % 4:
                return "#e9fff6"
            return WATER[0 if v < 0.40 else 1 if v < 0.74 else 2]

        def tile(frame: int, mask: int, vx: int, vy: int) -> Image.Image:
            out = Image.new("RGBA", (T, T))
            for y in range(T):
                for x in range(T):
                    f = self.field(mask, x, y, vx % 2, vy % 2)
                    if f <= -0.20:
                        continue
                    if f <= -0.06:
                        color = "#84a552" if f <= -0.14 else "#cdb27c"
                    elif f <= 0:
                        color = "#8b7350"
                    elif self.field(mask, x, y - 4, vx % 2, vy % 2) <= 0:
                        color = "#225a70"
                    elif f < 0.06 + 0.02 * (frame % 2):
                        color = "#d4f3e4"
                    elif f < 0.20:
                        color = WATER[2]
                    else:
                        color = pixel(vx * T + x, vy * T + y, frame, f)
                    out.putpixel((x, y), rgb(color))
            return out

        self.water = {}
        for mask in range(1, 16):
            span = 4 if mask == 15 else 2
            for vy in range(span):
                for vx in range(span):
                    strip = Image.new("RGBA", (T, T * 4))
                    for frame in range(4):
                        strip.paste(tile(frame, mask, vx, vy), (0, frame * T))
                    at = self.add(strip)
                    self.water[(mask, vx, vy)] = at
                    self.animated["%d,%d" % at] = [4, 0, 4]
                    boxes = [[ox * 8, oy * 8, ox * 8 + 8, oy * 8, ox * 8 + 8, oy * 8 + 8, ox * 8, oy * 8 + 8] for bit, ox, oy in CORNERS if mask & bit]
                    self.collision["%d,%d" % at] = [[0, 0, 16, 0, 16, 16, 0, 16]] if mask == 15 else boxes

    def prop(self, name: str, art_frames, solid: tuple[int, int, int, int] | list | None = None, overhead: int | None = None, fps: int = 5) -> None:
        """`solid`: footprint box(es) in prop pixels. `overhead`: how many top rows draw above the hero."""
        frames = art_frames if isinstance(art_frames, list) else [art_frames]
        w, h = frames[0].w // T, frames[0].h // T
        strip = Image.new("RGBA", (w * T, h * T * len(frames)))
        for i, canvas in enumerate(frames):
            strip.paste(canvas.image(), (0, i * h * T))
        ax, ay = self.add(strip)
        boxes = [] if solid is None else [solid] if isinstance(solid, tuple) else solid
        empty = set()
        for ty in range(h):
            for tx in range(w):
                if not any(strip.crop((tx * T, (ty + i * h) * T, tx * T + T, (ty + i * h) * T + T)).getbbox() for i in range(len(frames))):
                    empty.add((tx, ty))
                    continue
                key = "%d,%d" % (ax + tx, ay + ty)
                if len(frames) > 1:
                    self.animated[key] = [len(frames), h - 1, fps]
                for box in boxes:
                    x0, y0 = max(box[0], tx * T) - tx * T, max(box[1], ty * T) - ty * T
                    x1, y1 = min(box[2], tx * T + T) - tx * T, min(box[3], ty * T + T) - ty * T
                    if x1 > x0 and y1 > y0:
                        self.collision.setdefault(key, []).append([x0, y0, x1, y0, x1, y1, x0, y1])
        self.props[name] = {"at": (ax, ay), "size": (w, h), "overhead": (h - 1 if boxes else 0) if overhead is None else overhead, "solid": bool(boxes), "empty": empty}

    def sheet(self) -> Image.Image:
        out = Image.new("RGBA", (COLUMNS * T, self.rows * T))
        for x, y, image in self.images:
            out.paste(image, (x, y))
        return out


# --- terrain textures -----------------------------------------------------------

def tone(ramp: list[str], size: int, seed: int, cuts: tuple[float, float, float]) -> np.ndarray:
    order = ranked(noise(size, size, 16, seed) * 0.52 + noise(size, size, 4, seed + 1) * 0.48)
    out = np.zeros((size, size, 4), np.uint8)
    for y in range(size):
        for x in range(size):
            out[y, x] = rgb(ramp[sum(order[y, x] > c for c in cuts)])
    return out


def stamp(tex: np.ndarray, x: int, y: int, color: str) -> None:
    tex[y % tex.shape[0], x % tex.shape[1]] = rgb(color)


def grass_texture(ramp: list[str], seed: int, dark: str, light: str, count: int) -> np.ndarray:
    tex, rng = tone(ramp, 128, seed, (0.10, 0.42, 0.90)), random.Random(seed)
    for _ in range(count):
        x, y, color = rng.randrange(128), rng.randrange(128), rng.choice((dark, dark, light))
        for ox, oy in ((0, 0), (0, -1), (2, 0), (2, -1), (1, 1)):
            stamp(tex, x + ox, y + oy, color)
    return tex


def dirt_texture() -> np.ndarray:
    tex, rng = tone(DIRT, 128, 31, (0.06, 0.36, 0.86)), random.Random(4)
    for _ in range(90):
        x, y = rng.randrange(128), rng.randrange(128)
        for ox, oy, color in ((0, 0, "#e5c795"), (1, 0, "#d6ae7b"), (0, 1, "#a0774c"), (1, 1, "#a0774c"), (2, 1, "#a0774c")):
            stamp(tex, x + ox, y + oy, color)
    return tex


def soil_texture() -> np.ndarray:
    tex = tone(SOIL, 64, 51, (0.15, 0.55, 0.92))
    for y in range(64):
        for x in range(64):
            if y % 8 in (0, 1):
                stamp(tex, x, y, SOIL[0] if (x // 3 + y) % 4 else SOIL[1])
            elif y % 8 == 3 and art.chance(x // 2, y, 1) > 0.25:
                stamp(tex, x, y, SOIL[3])
    return tex


def cobble_texture() -> np.ndarray:
    """Irregular rounded paving: nearest-seed cells on a wrapped, staggered lattice."""
    size, rng = 128, random.Random(12)
    ramp = ["#6d6a66", "#8d877c", "#a69e8f", "#bcb29f", "#d3c8b2"]
    seeds = []
    for j in range(16):
        for i in range(13):
            seeds.append(((i + (j % 2) * 0.5) * size / 13 + rng.uniform(-1.2, 1.2), (j + 0.5) * 8 + rng.uniform(-0.9, 0.9), rng.uniform(-0.12, 0.12)))
    out = np.zeros((size, size, 4), np.uint8)
    pts = np.array(seeds)
    for y in range(size):
        for x in range(size):
            dx = np.abs(pts[:, 0] % size - x)
            dy = np.abs(pts[:, 1] % size - y)
            d = np.hypot(np.minimum(dx, size - dx) * 0.9, np.minimum(dy, size - dy) * 1.1)
            a, b = np.argsort(d)[:2]
            gap = d[b] - d[a]
            ox = (x - pts[a, 0] + size / 2) % size - size / 2
            oy = (y - pts[a, 1] + size / 2) % size - size / 2
            v = 0.62 + pts[a, 2] - ox * 0.030 - oy * 0.045
            out[y, x] = rgb("#5f6a50" if gap < 0.9 and art.chance(x // 3, y // 3, 7) > 0.72 else ramp[0] if gap < 1.0 else art.pick(ramp, v))
    return out


def cliff_tiles(ts: Tileset) -> None:
    ts.face, ts.rim = {}, {}
    ramp = ["#4d4547", "#75695e", "#98896f", "#b8a781", "#d6c698"]
    for vx in range(4):
        for side in range(4):  # bit 1: open west end, bit 2: open east end
            c = Canvas(1, 2)
            for y in range(32):
                for x in range(16):
                    gx = vx * 16 + x
                    block = (gx + (y // 11) * 5) // 9
                    inside = (gx + (y // 11) * 5) % 9
                    top = y % 11 + int(art.chance(block, y // 11, 5) * 3) - 1
                    v = 0.74 - inside / 9 * 0.30 - top / 11 * 0.24 - y / 32 * 0.16 + (art.chance(gx // 2, y // 2, 6) - 0.5) * 0.18
                    if inside == 0 or top == 10:
                        v = 0.05
                    elif top <= 0:
                        v += 0.12
                    c.set(x, y, art.pick(ramp, v))
            for x in range(16):
                drop = 3 + int(art.chance((vx * 16 + x) // 2, 0, 9) * 5)
                for y in range(drop):
                    c.set(x, y, GRASS[3] if y == 0 else GRASS[1] if y < drop - 1 else "#2f5a35")
                for y in range(29, 32):
                    if art.chance(vx * 16 + x, y, 2) > 0.45 - (y - 29) * 0.2:
                        c.set(x, y, "#3c7440" if y < 31 else "#2f5a35")
            for bit, xs in ((1, (0, 1)), (2, (15, 14))):
                if side & bit:
                    for y in range(3, 32):
                        c.set(xs[0], y, ramp[0])
                        c.set(xs[1], y, ramp[1])
            ax, ay = ts.add(c.image())
            ts.face[(vx, side)] = (ax, ay)
            for oy in (0, 1):
                ts.collision["%d,%d" % (ax, ay + oy)] = [[0, 0, 16, 0, 16, 16, 0, 16]]
    for sides in range(1, 16):  # N1 E2 S4 W8
        c = Canvas(1, 1)
        for i in range(16):
            wob = int(art.chance(i // 2, sides, 4) * 2)
            if sides & 8:
                for k, color in enumerate((ramp[0], ramp[2], ramp[4], GRASS[3])):
                    c.set(k + (wob if k == 3 else 0), i, color)
            if sides & 2:
                for k, color in enumerate((ramp[0], ramp[1], ramp[2], "#3f7a3c")):
                    c.set(15 - k - (wob if k == 3 else 0), i, color)
            if sides & 1:
                for k, color in enumerate((ramp[1], ramp[3], GRASS[3])):
                    c.set(i, k + (wob if k == 2 else 0), color)
            if sides & 4:
                c.set(i, 15, GRASS[3])
                c.set(i, 14 - wob, GRASS[3])
        at = ts.add(c.image())
        ts.rim[sides] = at
        boxes = [box for bit, box in ((8, [0, 0, 8, 0, 8, 16, 0, 16]), (2, [8, 0, 16, 0, 16, 16, 8, 16]), (1, [0, 0, 16, 0, 16, 8, 0, 8])) if sides & bit]
        if boxes:
            ts.collision["%d,%d" % at] = boxes


def waterfall(frame: int) -> Canvas:
    """4x4: lip, two rows of falling water between rocks, and a churned pool."""
    c = Canvas(4, 4)
    rock = ["#4d4547", "#75695e", "#98896f", "#b8a781"]
    for y in range(12, 50):
        for x in range(4, 60):
            if x < 9 or x >= 55:
                c.set(x, y, art.pick(rock, 0.8 - (x % 5) / 7 - (0.3 if y % 9 == 0 else 0) + art.chance(x, y // 3, 2) * 0.2))
                continue
            strand = art.chance(x // 2, 0, 3)
            phase = (y - frame * 4 + int(strand * 16)) % 16
            color = "#e9fff6" if phase < 3 and strand > 0.35 else "#a5e0de" if phase < 7 else "#5fb4c2" if strand > 0.4 else "#3f96ab"
            if y < 17:
                color = "#d4f3e4" if (x + frame) % 4 else "#8fd6d6"
            c.set(x, y, color)
    rng = random.Random(30)
    for i in range(46):
        x, y = rng.randint(5, 58), rng.randint(45, 60)
        r = rng.uniform(1.2, 3.4) * (1 - (y - 45) / 26) + 0.6 * ((i + frame) % 2)
        art.ellipse(c, x + (frame + i) % 3 - 1, y, r * 1.4, r, "#ffffff" if i % 3 else "#c3ece7")
    return c


def build_tileset() -> Tileset:
    ts = Tileset()
    ts.ground("Ground", grass_texture(GRASS, 11, "#488a3e", "#8cc663", 150))
    ts.ground("Meadow", grass_texture(["#66a94c", "#74b552", "#83c05a", "#96cc66"], 15, "#5a9d47", "#b4dc7a", 120), "#74b552", None, True)
    ts.ground("Floor", grass_texture(FLOOR, 17, "#2a5534", "#6fa257", 150), "#3d7240", None, True)
    ts.ground("Soil", soil_texture(), "#8d6248", "#3f5f35")
    ts.ground("Path", dirt_texture(), "#dcb886", "#77693f")
    ts.ground("Plaza", cobble_texture(), "#7b776c", "#5d6847")
    ts.liquid()
    cliff_tiles(ts)
    p = ts.prop
    house = art.house

    def dwelling(name: str, canvas: Canvas, rows: int = 3, side: int = 6) -> None:
        h = canvas.h // T
        p(name, canvas, (side, (h - rows) * T, canvas.w - side, canvas.h - 3), h - rows)

    dwelling("town_hall", art.town_hall(), 4)
    dwelling("inn", art.inn(), 4)
    dwelling("smithy", art.smithy(), 3)
    dwelling("alchemist", art.alchemist(), 4)
    dwelling("barn", art.barn(), 4)
    dwelling("home", house(6, 6, 5, "terracotta", door_x=66, windows=(17,), gable_x=None, chimney_x=70, box=["pink", "white"], vines=(8, 14)))
    moss = house(6, 7, 6, "moss", door_x=72, gable_x=34, gable_half=26, chimney_x=74)
    art.window(moss, 28, moss.h - 33, 13, 11, ("#8f3f3c", "#c0604d"), ["yellow", "red"])
    dwelling("cottage_moss", moss)
    dwelling("cottage_honey", house(5, 6, 7, "honey", wall="stone", door_x=40, windows=(13, 57), chimney_x=54, box=["blue", "white"]))
    plum = house(6, 7, 8, "blue", door_x=24, gable_x=62, gable_half=26, chimney_x=14)
    art.window(plum, 55, plum.h - 33, 13, 11, ("#6b5187", "#9477ad"), ["violet", "pink"])
    dwelling("cottage_blue", plum)
    dwelling("fisher_hut", house(5, 6, 9, "slate", wall="planks", door_x=26, windows=(50,), chimney_x=54, shutters=("#33527a", "#6795b4")))
    dwelling("cabin", house(5, 6, 10, "moss", wall="planks", door_x=54, windows=(18,), chimney_x=14, shutters=None))
    p("windmill", [art.windmill(i) for i in range(4)], (27, 96, 86, 141), 6, 6)
    p("fountain", [art.fountain(i) for i in range(4)], (2, 34, 62, 62), 2, 6)
    p("stall_fruit", art.stall(("#d9583f", "#a53737", "#fff1d0", "#d9bf94"), "fruit"), (2, 25, 46, 46), 1)
    p("stall_fish", art.stall(("#477199", "#33527a", "#fff1d0", "#d9bf94"), "fish"), (2, 25, 46, 46), 1)
    p("stall_cloth", art.stall(("#7f5a90", "#5f4173", "#fff1d0", "#d9bf94"), "cloth"), (2, 25, 46, 46), 1)
    p("planter_0", art.planter(["red", "yellow", "white"]), (2, 21, 14, 31), 1)
    p("planter_1", art.planter(["pink", "violet", "white"]), (2, 21, 14, 31), 1)
    p("bunting", art.bunting(), None, 2)
    p("well", art.well(), (3, 32, 29, 46), 2)
    p("lamp", art.lamppost(), (5, 41, 11, 47), 2)
    p("smoke", [art.smoke(i) for i in range(4)], None, 3, 4)
    for kind in "hvlr":
        p("fence_" + kind, art.fence(kind), (0, 4, 16, 15) if kind != "v" else (5, 0, 11, 16), 0)
    p("barrel", art.barrel(), (2, 4, 14, 15), 0)
    p("rain_barrel", art.barrel(water=True), (2, 4, 14, 15), 0)
    for name, fill in (("crate", None), ("crate_red", "red"), ("crate_gold", "yellow"), ("crate_orange", "orange")):
        p(name, art.crate(fill), (2, 5, 14, 15), 0)
    p("bench", art.bench(), (1, 5, 31, 15), 0)
    p("sign", art.signpost(), (5, 24, 11, 31), 1)
    p("hay", art.hay(), (2, 14, 30, 30), 1)
    p("cart", art.cart(), (5, 14, 42, 30), 1)
    p("beehive", art.beehive(), (1, 19, 15, 30), 1)
    p("laundry", art.laundry(), [(1, 24, 7, 31), (58, 24, 63, 31)], 1)
    p("anvil", art.anvil(), (1, 5, 13, 15), 0)
    p("firewood", art.firewood(), (1, 4, 31, 15), 0)
    p("log", art.art.log(("#80583f", "#5c4035"), art.INK, "#7fae4e", False), (2, 5, 30, 15), 0)
    p("pier", art.pier(), None, 0)
    p("boat", art.boat(), None, 0)
    p("stairs", art.stairs(), None, 0)
    p("waterfall", [waterfall(i) for i in range(4)], None, 0, 9)
    ax, ay = ts.props["waterfall"]["at"]
    for x in range(4):
        for y in (1, 2):  # the two rows that replace rock faces
            ts.collision["%d,%d" % (ax + x, ay + y)] = [[0, 0, 16, 0, 16, 16, 0, 16]]
    p("campfire", [art.campfire(i) for i in range(4)], (4, 17, 28, 30), 1, 8)
    p("tent", art.tent(), (6, 22, 58, 46), 1)
    p("gate", art.village_gate(), [(3, 66, 15, 78), (65, 66, 77, 78)], 4)
    p("ancient_tree", art.ancient_tree(), [(34, 134, 112, 154), (50, 112, 94, 154)], 7)
    p("cat_stone", art.cat_stone(), (4, 34, 28, 47), 2)
    for i in range(3):
        p("stone_%d" % i, art.standing_stone(i + 1), (4, 33, 28, 46), 2)
        p("stonelet_%d" % i, art.standing_stone(i + 7, False), (2, 18, 14, 30), 1)
        p("boulder_%d" % i, art.art.boulder(2, 2, 141 + i, art.STONE[:4], art.INK), (2, 14, 30, 31), 1)
        p("rock_%d" % i, art.art.boulder(1, 1, 151 + i, art.STONE[:4], art.INK), (2, 5, 14, 15), 0)
    big, mid, slim = (25, 69, 39, 79), (17, 52, 31, 63), (17, 52, 31, 63)
    for i in range(3):
        p("oak_%d" % i, art.tree(4, 5, 21 + i, (art.OAK, art.MOSS_OAK, art.OAK)[i]), big)
        p("oaklet_%d" % i, art.tree(3, 4, 31 + i, (art.OAK, art.MOSS_OAK, art.OAK)[i]), mid)
        p("spruce_%d" % i, art.spruce(3, 5, 41 + i, SPRUCE), (17, 68, 31, 79))
        p("pine_%d" % i, art.spruce(2, 4, 51 + i, SPRUCE), (10, 52, 22, 63))
        p("birch_%d" % i, art.tree(3, 4, 61 + i, art.LIME, art.BIRCH, None, True), slim)
    for i in range(2):
        p("blossom_%d" % i, art.tree(3, 4, 71 + i, art.BLOSSOM), mid)
        p("apple_%d" % i, art.tree(3, 4, 81 + i, art.OAK, art.BARK, ("#c33b3e", "#ef7163")), mid)
        p("willow_%d" % i, art.tree(4, 5, 85 + i, art.WILLOW, art.BARK, None, False, True), big)
        p("bush_%d" % i, art.shrub(2, 91 + i, (art.OAK, art.MOSS_OAK)[i]), (4, 18, 28, 30), 1)
        p("berry_bush_%d" % i, art.shrub(2, 95 + i, art.OAK, ("#c33b3e", "#ff9b88") if i else ("#4a4f9e", "#9ca8ee")), (4, 18, 28, 30), 1)
        p("hedge_%d" % i, art.hedge(3 + i, "pink" if i else None), (0, 3, 16, 15), 0)
    p("blossom_big", art.tree(4, 5, 75, art.BLOSSOM), big)
    p("golden", art.tree(3, 4, 77, art.GOLD), mid)
    p("stump", art.stump(3), (2, 5, 14, 15), 0)
    p("mushroom_big", art.mushrooms(1, True), (10, 19, 22, 31), 1)
    # Flat dressing: never blocks and always lies under the hero.
    for i, colors in enumerate((["red", "yellow"], ["white", "blue"], ["pink", "violet", "white"], ["orange", "yellow", "red"], ["blue", "violet"], ["white", "yellow"])):
        p("flowers_%d" % i, art.meadow_flowers(100 + i, colors, 3 + i % 3))
        p("bed_%d" % i, art.flower_bed(110 + i, colors))
    for i in range(3):
        p("fern_%d" % i, art.fern(120 + i, (art.OAK, art.MOSS_OAK, SPRUCE)[i]))
        p("blades_%d" % i, art.grass_blades(125 + i, ["#3f7f3a", "#4f9142", "#66a94c", "#8cc663"]))
        p("floor_blades_%d" % i, art.grass_blades(128 + i, ["#2a5534", "#3d7240", "#58904c"]))
        p("litter_%d" % i, art.leaf_litter(131 + i, ["#a37529", "#8d5a33", "#6fa257"], 6))
        p("mushrooms_%d" % i, art.mushrooms(i))
    p("petals", art.leaf_litter(137, ["#f1b3bf", "#fddcdb", "#dc8aa2"], 9))
    p("pebbles", art.leaf_litter(139, ["#8f9396", "#b5b7b0", "#6b6f79"], 6))
    p("sprout", art.shrub(1, 138, art.OAK))
    for kind in ("cabbage", "carrot", "wheat", "pumpkin", "tomato"):
        p(kind, art.crop(kind, 5))
    p("sunflower", art.sunflower(1), None, 1)
    p("reeds", art.reeds(4), None, 1)
    p("lily_0", art.lily(1, False))
    p("lily_1", art.lily(2, True))
    return ts


class Map:
    """The authored world. Terrain lives on tile corners, props on tiles, walkability on half tiles."""

    def __init__(self, ts: Tileset) -> None:
        self.ts, self.rng = ts, random.Random(1912)
        self.grid = {k: np.zeros((SIDE + 1, SIDE + 1), bool) for k in ("Meadow", "Floor", "Soil", "Path", "Plaza", "Liquid")}
        self.high = np.zeros((SIDE, SIDE), bool)
        self.bridges: set[tuple[int, int]] = set()
        self.stairs: set[tuple[int, int]] = set()
        self.falls: set[tuple[int, int]] = set()
        self.layers: dict[str, list[int]] = {k: [] for k in LAYERS}
        self.solid = np.zeros((SIDE * 2, SIDE * 2), bool)
        self.points: dict[str, list[int]] = {}
        self.lights: list[list[int]] = []
        self.used: dict[tuple[int, int], str] = {}
        self.keep: set[tuple[int, int]] = set()
        self.canopy: dict[tuple[int, int], int] = {}
        self.shield: set[tuple[int, int]] = set()
        self.crowns: list[tuple] = []
        self.wobble = noise(128, 128, 4, 41)
        self.foreign = np.zeros((SIDE, SIDE), bool)
        for name in ("frost_grove", "ember_marsh"):
            cells = json.loads((OUT / (name + ".json")).read_text())["layers"]["Ground"]
            for i in range(0, len(cells), 4):
                self.foreign[cells[i + 1], cells[i]] = True

    # Terrain strokes.
    def blob(self, layer: str, cx: float, cy: float, rx: float, ry: float, rough: float = 0.4) -> None:
        for y in range(SIDE + 1):
            for x in range(SIDE + 1):
                if math.hypot((x - cx) / rx, (y - cy) / ry) + (self.wobble[y, x] - 0.5) * rough < 1:
                    self.grid[layer][y, x] = True

    def box(self, layer: str, x0: int, y0: int, x1: int, y1: int) -> None:
        self.grid[layer][y0:y1 + 1, x0:x1 + 1] = True

    def stroke(self, layer: str, points: list[tuple[float, float]], radius: float) -> None:
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            length = max(1e-6, (x2 - x1) ** 2 + (y2 - y1) ** 2)
            for y in range(SIDE + 1):
                for x in range(SIDE + 1):
                    t = min(1, max(0, ((x - x1) * (x2 - x1) + (y - y1) * (y2 - y1)) / length))
                    if math.hypot(x - x1 - t * (x2 - x1), y - y1 - t * (y2 - y1)) <= radius:
                        self.grid[layer][y, x] = True

    def bridge(self, x0: int, x1: int, y: int) -> None:
        self.bridges |= {(x, y + o) for x in range(x0, x1 + 1) for o in (0, 1)}

    def stair(self, x: int, last_high: int) -> None:
        self.stairs |= {(x + i, last_high + j) for i in range(3) for j in range(3)}
        self.put_prop("Bridge", "stairs", x, last_high + 2)

    def mask(self, layer: str, x: int, y: int) -> int:
        g = self.grid[layer]
        return sum(bit for bit, ox, oy in CORNERS if g[y + oy, x + ox])

    def put(self, layer: str, x: int, y: int, at: tuple[int, int]) -> None:
        self.layers[layer] += [x, y, *at]

    def put_prop(self, layer: str, name: str, gx: int, gy: int) -> None:
        prop = self.ts.props[name]
        (w, h), (ax, ay) = prop["size"], prop["at"]
        for j in range(h):
            for i in range(w):
                if (i, j) not in prop["empty"]:
                    self.put(layer, gx + i, gy - h + 1 + j, (ax + i, ay + j))

    def is_face(self, x: int, y: int) -> int:
        """1 or 2 when the cell is the first or second row of rock under a ledge."""
        if self.high[y, x]:
            return 0
        if y > 0 and self.high[y - 1, x]:
            return 1
        return 2 if y > 1 and self.high[y - 2, x] else 0

    def finish_terrain(self) -> None:
        ts, g = self.ts, self.grid
        for x, y in self.bridges:
            if (x - 1, y) in self.bridges:
                for name in ("Path", "Plaza"):
                    g[name][max(0, y):y + 2, x] = False
        dry = g["Path"] | g["Plaza"] | g["Soil"]
        for y, x in np.argwhere(dry):
            if not any((x + ox, y + oy) in self.bridges for ox in range(-2, 2) for oy in range(-3, 3)):
                g["Liquid"][max(0, y - 1):y + 2, max(0, x - 1):x + 2] = False
        for y in range(SIDE):
            for x in range(SIDE):
                for name in ("Ground", "Meadow", "Floor", "Soil", "Path", "Plaza"):
                    m = 15 if name == "Ground" else self.mask(name, x, y)
                    # Fully covered ground is not drawn twice.
                    if not m or name == "Ground" and any(self.mask(o, x, y) == 15 for o in ("Floor", "Path", "Plaza", "Soil", "Meadow")):
                        continue
                    t = ts.terrain[name]
                    if m == 15:
                        ax, ay = t["full"]
                        self.put(name, x, y, (ax + x % t["period"], ay + y % t["period"]))
                    else:
                        self.put(name, x, y, t["masks"][(m, x % 2, y % 2)])
                m = self.mask("Liquid", x, y)
                if m:
                    span = 4 if m == 15 else 2
                    over = (x, y) in self.bridges
                    self.put("BridgeLiquid" if over else "Liquid", x, y, ts.water[(m, x % span, y % span)])
                    if not over:
                        for bit, ox, oy in CORNERS:
                            if m & bit:
                                self.solid[y * 2 + oy, x * 2 + ox] = True
                self.finish_cliff(x, y)
        for x, y in sorted(self.bridges):
            ax, ay = ts.props["pier"]["at"]
            self.put("Bridge", x, y, (ax, ay + (0 if (x, y - 1) not in self.bridges else 1)))

    def finish_cliff(self, x: int, y: int) -> None:
        ts, high = self.ts, self.high
        if (x, y) in self.stairs or (x, y) in self.falls:
            if (x, y) in self.falls and self.is_face(x, y):
                self.solid[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = True
            return
        if high[y, x]:
            at = lambda cx, cy: not (0 <= cx < SIDE and 0 <= cy < SIDE) or high[cy, cx]
            sides = (0 if at(x, y - 1) else 1) | (0 if at(x + 1, y) else 2) | (0 if at(x, y + 1) else 4) | (0 if at(x - 1, y) else 8)
            if self.mask("Liquid", x, y):
                sides &= ~4
            if sides:
                self.put("Cliff", x, y, ts.rim[sides])
                if sides & 8:
                    self.solid[y * 2:y * 2 + 2, x * 2] = True
                if sides & 2:
                    self.solid[y * 2:y * 2 + 2, x * 2 + 1] = True
                if sides & 1:
                    self.solid[y * 2, x * 2:x * 2 + 2] = True
            return
        row = self.is_face(x, y)
        if row:
            open_at = lambda cx: 0 <= cx < SIDE and not self.is_face(cx, y) and not high[y, cx]
            ax, ay = ts.face[(x % 4, (1 if open_at(x - 1) else 0) | (2 if open_at(x + 1) else 0))]
            self.put("Cliff", x, y, (ax, ay + row - 1))
            self.solid[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = True

    # Props.
    def reserve(self, cx: float, cy: float, rx: float, ry: float) -> None:
        self.keep |= {(x, y) for y in range(SIDE) for x in range(SIDE) if math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry) < 1}

    def blocked(self, x: int, y: int, paved: bool = False) -> str:
        if not (0 <= x < SIDE and 0 <= y < SIDE):
            return "edge"
        if self.foreign[y, x]:
            return "another biome"
        if (x, y) in self.used:
            return self.used[(x, y)]
        if self.mask("Liquid", x, y) or (x, y) in self.bridges:
            return "water"
        if self.is_face(x, y) or (x, y) in self.stairs:
            return "cliff"
        if not paved and (self.mask("Path", x, y) or self.mask("Plaza", x, y) or self.mask("Soil", x, y)):
            return "paving"
        return ""

    def why_not(self, name: str, gx: int, gy: int, paved: bool = False, limit: int = 3) -> str:
        prop = self.ts.props[name]
        (w, h), over = prop["size"], prop["overhead"]
        for j in range(h):
            for i in range(w):
                x, y = gx + i, gy - h + 1 + j
                if (i, j) in prop["empty"]:
                    continue
                if j < over:
                    if not (0 <= x < SIDE and 0 <= y < SIDE):
                        if y < 0:
                            continue
                        return "edge"
                    if (x, y) in self.shield or self.canopy.get((x, y), 0) >= limit or self.foreign[y, x]:
                        return "canopy"
                else:
                    reason = self.blocked(x, y, paved)
                    if reason:
                        return reason
        return ""

    def place(self, name: str, gx: int, gy: int, paved: bool = False, limit: int = 3, shield: bool = False) -> bool:
        if self.why_not(name, gx, gy, paved, limit):
            return False
        prop = self.ts.props[name]
        (w, h), (ax, ay), over = prop["size"], prop["at"], prop["overhead"]
        for j in range(h):
            for i in range(w):
                x, y, at = gx + i, gy - h + 1 + j, (ax + i, ay + j)
                if (i, j) in prop["empty"] or y < 0:
                    continue
                if j < over:
                    self.canopy[(x, y)] = self.canopy.get((x, y), 0) + 1
                    self.crowns.append((gy, gx, x, y, at))
                else:
                    self.put("Props" if prop["solid"] else "Details", x, y, at)
                    self.used[(x, y)] = name
                if shield:
                    self.shield.add((x, y))
                for poly in self.ts.collision.get("%d,%d" % at, []) if j >= over else []:
                    for oy in (0, 1):
                        for ox in (0, 1):
                            if min(poly[0::2]) < ox * 8 + 7 and max(poly[0::2]) > ox * 8 + 1 and min(poly[1::2]) < oy * 8 + 7 and max(poly[1::2]) > oy * 8 + 1:
                                self.solid[y * 2 + oy, x * 2 + ox] = True
        if name == "lamp":
            self.lights.append([gx * 32 + 16, (gy - 2) * 32 + 16, 64])
        return True

    def must(self, name: str, gx: int, gy: int, paved: bool = False, shield: bool = False) -> None:
        reason = self.why_not(name, gx, gy, paved)
        if reason:
            raise ValueError(f"{name} does not fit at {(gx, gy)}: {reason}")
        self.place(name, gx, gy, paved, 3, shield)

    def near(self, name: str, gx: int, gy: int, paved: bool = False, reach: int = 2) -> None:
        for ox, oy in sorted(((x, y) for x in range(-reach, reach + 1) for y in range(-reach, reach + 1)), key=lambda o: (abs(o[0]) + abs(o[1]), o)):
            if self.place(name, gx + ox, gy + oy, paved):
                return
        raise ValueError(f"{name} does not fit near {(gx, gy)}")

    def building(self, name: str, gx: int, gy: int, windows: tuple[tuple[int, int], ...] = (), smoke: int | None = None) -> None:
        self.must(name, gx, gy, True, True)
        w, h = self.ts.props[name]["size"]
        self.keep |= {(x, y) for x in range(gx - 1, gx + w + 1) for y in range(gy - 2, gy + 3)}
        for px, py in windows:
            self.lights.append([gx * 32 + px * 2, (gy + 1) * 32 - py * 2, 52])
        if smoke is not None:
            self.shield -= {(gx + smoke, gy - h - j) for j in range(-1, 3)}
            for j in range(3):
                x, y = gx + smoke, gy - h - 1 + j
                ax, ay = self.ts.props["smoke"]["at"]
                if y >= 0:
                    self.crowns.append((gy + 50, gx, x, y, (ax, ay + j)))

    def fence(self, x0: int, x1: int, y: int, gaps: tuple[int, ...] = ()) -> None:
        for x in range(x0, x1 + 1):
            if x not in gaps:
                self.place("fence_" + ("l" if x == x0 or x - 1 in gaps else "r" if x == x1 or x + 1 in gaps else "h"), x, y)

    def fence_v(self, x: int, y0: int, y1: int, gaps: tuple[int, ...] = ()) -> None:
        for y in range(y0, y1 + 1):
            if y not in gaps:
                self.place("fence_v", x, y)

    def beds(self, x0: int, x1: int, y: int, kind: int) -> None:
        for x in range(x0, x1 + 1):
            self.place("bed_%d" % kind, x, y)

    def forest(self, weight, kinds, spacing: int = 2) -> None:
        """Walk the map in a jittered lattice and plant what `weight` allows, thinning near paths."""
        for y in range(1, SIDE):
            for x in range(-1, SIDE):
                density = weight(x, y)
                if density <= 0 or self.rng.random() > density:
                    continue
                name = kinds(x, y)
                w = self.ts.props[name]["size"][0]
                foot = x + w // 2
                if any((foot + ox, y + oy) in self.keep for ox in (-1, 0) for oy in (0,)):
                    continue
                if any((foot + ox, y + oy) in self.trunks for ox in range(-spacing, spacing + 1) for oy in range(-1, 2)):
                    continue
                if self.why_not(name, x, y):
                    continue
                self.place(name, x, y)
                self.trunks.add((foot, y))

    trunks: set[tuple[int, int]]

    def finish_props(self) -> None:
        taken: dict[tuple[int, int], int] = {}
        for _, _, x, y, at in sorted(self.crowns):
            level = min(2, taken.get((x, y), 0))
            self.put(("Overhead", "OverheadTop", "OverheadPeak")[level], x, y, at)
            taken[(x, y)] = level + 1

    def point(self, name: str, gx: float, gy: float) -> None:
        self.points[name] = [round(gx * 32), round(gy * 32)]

    def reached(self) -> set[tuple[int, int]]:
        walk = self.solid.copy()
        for name in ("frost_grove", "ember_marsh"):
            data = json.loads((OUT / (name + ".json")).read_text())
            for j, row in enumerate(data["solid"]):
                for i, cell in enumerate(row):
                    if cell == "#" and j + data["origin"][1] * 2 < 200 and i + data["origin"][0] * 2 < 200:
                        walk[j + data["origin"][1] * 2, i + data["origin"][0] * 2] = True
        self.combined = walk
        ok = lambda i, j: 0 < i < 200 and 0 < j < 200 and not walk[j - 1:j + 1, i - 1:i + 1].any()
        start = (round(SPAWN[0] / 16), round(SPAWN[1] / 16))
        if not ok(*start):
            raise ValueError("spawn is blocked")
        seen, queue = {start}, deque([start])
        while queue:
            i, j = queue.popleft()
            for n in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if n not in seen and ok(*n):
                    seen.add(n)
                    queue.append(n)
        return seen

    def check(self) -> None:
        seen = self.reached()
        for name, (px, py) in self.points.items():
            if (round(px / 16), round(py / 16)) not in seen:
                raise ValueError(f"landmark {name} is unreachable")

    def export(self) -> dict:
        rows = lambda grid: ["".join("#" if v else "." for v in row) for row in grid]
        road = np.zeros_like(self.solid)
        for y in range(SIDE):
            for x in range(SIDE):
                road[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = bool(self.mask("Path", x, y) or self.mask("Plaza", x, y) or self.mask("Soil", x, y)) or (x, y) in self.bridges or (x, y) in self.stairs
        kinds = np.full((SIDE, SIDE), "g")
        for y in range(SIDE):
            for x in range(SIDE):
                for name, code in (("Floor", "f"), ("Soil", "s"), ("Path", "r"), ("Plaza", "p"), ("Liquid", "w")):
                    if self.mask(name, x, y):
                        kinds[y, x] = code
                if self.is_face(x, y):
                    kinds[y, x] = "c"
                if self.used.get((x, y)) in BUILDINGS:
                    kinds[y, x] = "b"
                if (x, y) in self.bridges or (x, y) in self.stairs:
                    kinds[y, x] = "r"
        return {
            "name": "wildwood", "title": "ДЕРЕВНЯ И ДИКИЙ ЛЕС", "size": [SIDE, SIDE], "points": self.points, "lights": self.lights,
            "animated": self.ts.animated, "collision": self.ts.collision, "layers": self.layers,
            "solid": rows(self.solid), "road": rows(road), "map": ["".join(r) for r in kinds],
        }


BUILDINGS = ("town_hall", "inn", "smithy", "alchemist", "barn", "home", "cottage_moss", "cottage_honey", "cottage_blue", "fisher_hut", "cabin", "windmill")


def lay_terrain(m: Map) -> None:
    # Northern ledge with a waterfall, and the stone-circle hill in the south-west.
    for x in range(0, 59):
        last = 6 if x < 13 else 7 if x < 35 else 6 if x < 50 else 5
        m.high[0:last + 1, x] = True
    for x in range(8, 22):
        top, last = (66 if x in (8, 21) else 65 if x in (9, 20) else 64), (70 if x in (8, 21) else 71)
        m.high[top:last + 1, x] = True
    m.stair(23, 7)
    m.stair(14, 71)
    m.falls = {(x, y) for x in range(40, 44) for y in range(6, 10)}
    # Water: the river falls from the ledge, fills the lake and leaves through the southern woods.
    m.stroke("Liquid", [(42, -1), (42, 11), (41, 16), (40.5, 22)], 1.45)
    m.blob("Liquid", 40, 25, 6.7, 5.4, 0.35)
    m.blob("Liquid", 42, 11, 3.2, 1.9, 0.2)
    m.stroke("Liquid", [(43, 28), (46, 32), (46.5, 36), (48.5, 40), (48, 45), (46, 49), (45.5, 54), (47, 60), (45, 65), (43, 69), (43.5, 73), (45, 77), (44.5, 82), (42, 86), (41.5, 91), (43.5, 96), (43, 101)], 1.45)
    m.blob("Liquid", 47, 61, 3.4, 2.6)
    m.blob("Liquid", 11, 87, 5.4, 3.6)
    m.blob("Liquid", 54, 94, 3.4, 2.2)
    # Paving.
    m.blob("Plaza", 26.5, 30, 8.4, 5.2, 0.16)
    m.stroke("Plaza", [(24.5, 24), (24.5, 27)], 1.6)
    m.stroke("Plaza", [(23.5, 34), (23.5, 43)], 1.05)
    path = lambda points, r=1.05: m.stroke("Path", points, r)
    path([(-1, 34), (6, 33), (12, 31.5), (20, 31)], 1.3)
    path([(-1, 46), (6, 45), (14, 43), (45, 43)], 1.3)
    path([(51, 43), (56, 45), (64, 48), (74, 47), (86, 49), (95, 48.5)], 1.3)
    path([(55, 44), (55.5, 36), (57, 28), (61, 23)], 1.3)
    path([(56.5, 46), (57.5, 56), (56, 66), (58, 73), (62, 75)], 1.3)
    path([(20, 27), (17.5, 23), (18, 15), (22, 12), (24.5, 10)])
    path([(24.5, 7), (24.5, 4), (32, 3.5), (38, 4)])
    path([(45, 4), (51, 3)])
    path([(30.5, 43), (30.5, 56), (28.5, 63), (31, 72), (31, 79)], 1.2)
    path([(30.5, 71), (24, 75.5), (15.5, 76.5), (15.5, 74)])
    path([(31, 76), (37, 77), (41, 77)])
    path([(48, 77), (52, 78), (55.5, 82)])
    path([(15.5, 76.5), (13, 82)])
    path([(51, 28), (55, 30), (57, 29)])
    path([(52, 16), (55, 20), (57.5, 27)])
    path([(14, 44), (13.5, 55)])
    path([(9, 55), (19.5, 55)])
    path([(38, 51), (35, 52), (31, 51)])
    path([(33, 22.8), (29, 23.5), (25, 24)])
    m.box("Soil", 6, 57, 11, 61)
    m.box("Soil", 15, 57, 21, 61)
    m.bridge(38, 45, 3)
    m.bridge(33, 37, 22)
    m.bridge(45, 51, 42)
    m.bridge(41, 48, 76)
    # Meadows open around the village; the forest closes over everything else.
    for cx, cy, rx, ry in ((27, 31, 15, 11), (30, 48, 9, 4), (10, 50, 7, 4), (52, 33, 4, 7), (30, 85, 9, 6), (15, 68, 5, 3), (80, 48, 12, 3), (53, 84, 5, 4)):
        m.blob("Meadow", cx, cy, rx, ry, 1.1)
    shade = noise(128, 128, 16, 61) * 0.6 + noise(128, 128, 8, 62) * 0.4
    for y in range(SIDE + 1):
        for x in range(SIDE + 1):
            village = math.hypot((x - 27) / 27, (y - 38) / 25)
            glade = min(math.hypot((x - cx) / rx, (y - cy) / ry) for cx, cy, rx, ry in ((30.5, 85, 9, 6), (53, 83, 6, 5), (15, 68, 7, 4), (80, 48, 14, 4), (56, 34, 6, 12), (52, 16, 5, 4), (24, 4, 5, 3), (11, 87, 8, 6)))
            m.grid["Floor"][y, x] = village > 1 + (shade[y, x] - 0.5) * 0.8 and glade > 1 + (shade[x, y] - 0.5) * 0.7


def furnish_village(m: Map) -> None:
    m.building("town_hall", 20, 22, ((20, 29), (124, 29), (72, 80)), 7)
    m.building("inn", 10, 29, ((38, 32), (110, 31), (38, 92)), 6)
    m.building("alchemist", 9, 40, ((32, 26), (32, 84)), 4)
    m.building("cottage_moss", 16, 40, ((35, 27), (34, 60)), 5)
    m.building("home", 25, 39, ((22, 24),), 4)
    m.building("smithy", 33, 40, ((76, 12), (76, 12)), 5)
    m.building("cottage_blue", 35, 50, ((62, 27), (62, 60)), 1)
    m.building("cottage_honey", 57, 40, ((18, 24), (62, 24)), 3)
    m.building("fisher_hut", 48, 27, ((55, 24),), 3)
    m.building("cabin", 50, 15, ((23, 24),), 1)
    m.building("barn", 5, 54, ((21, 26), (90, 26)))
    m.building("windmill", 16, 54, ((56, 72),))
    must = lambda name, x, y: m.must(name, x, y, True, True)
    must("fountain", 25, 33)
    must("stall_fruit", 28, 26)
    must("stall_fish", 31, 32)
    must("stall_cloth", 19, 34)
    must("well", 18, 27)
    must("gate", 28, 55)
    for name, x, y in (("crate_red", 31, 26), ("crate_gold", 31, 25), ("barrel", 30, 32), ("crate_orange", 34, 33), ("crate", 34, 32), ("barrel", 22, 34), ("crate_gold", 18, 34),
                       ("bench", 29, 34), ("bench", 21, 29), ("lamp", 21, 26), ("lamp", 27, 25), ("lamp", 21, 32), ("lamp", 32, 29), ("lamp", 29, 36), ("sign", 19, 30), ("sign", 32, 42),
                       ("lamp", 15, 42), ("lamp", 25, 42), ("lamp", 40, 42), ("lamp", 52, 42), ("lamp", 54, 41), ("sign", 58, 44), ("lamp", 32, 48), ("lamp", 28, 48), ("lamp", 58, 33), ("lamp", 12, 30), ("lamp", 6, 31)):
        m.near(name, x, y, True)
    # Dooryards: beds, hedges and working clutter for each household.
    m.beds(20, 22, 23, 0)
    m.beds(26, 28, 23, 0)
    m.beds(10, 14, 30, 3)
    m.beds(25, 27, 40, 2)
    m.beds(30, 30, 40, 2)
    m.beds(16, 19, 41, 5)
    m.beds(9, 12, 41, 4)
    m.beds(37, 40, 51, 2)
    m.beds(57, 58, 41, 1)
    m.beds(60, 61, 41, 1)
    for name, x, y in (("rain_barrel", 24, 39), ("firewood", 31, 39), ("anvil", 40, 41), ("firewood", 40, 39), ("barrel", 32, 40), ("rain_barrel", 41, 41), ("barrel", 18, 29), ("crate_orange", 9, 29),
                       ("firewood", 7, 28), ("cart", 6, 30), ("laundry", 40, 47), ("beehive", 22, 47), ("beehive", 24, 47), ("beehive", 23, 49), ("hay", 13, 53), ("hay", 3, 55), ("hay", 13, 51), ("cart", 1, 51),
                       ("crate", 47, 28), ("barrel", 53, 27), ("crate_red", 54, 26), ("stump", 48, 17), ("firewood", 46, 15), ("firewood", 46, 17), ("stump", 49, 19), ("log", 45, 19), ("stump", 56, 15), ("rain_barrel", 55, 15), ("sign", 17, 43)  ):
        m.near(name, x, y, True, 3)
    for name, x, y in (("planter_0", 22, 25), ("planter_1", 27, 24), ("planter_0", 24, 34), ("planter_0", 20, 28), ("planter_1", 25, 28), ("planter_0", 14, 30), ("planter_0", 29, 40), ("planter_1", 14, 41)):
        m.near(name, x, y, True, 1)
    m.place("bunting", 21, 24, True)
    # Fields: fenced plots, one crop per ridge.
    crops = ("cabbage", "carrot", "wheat", "pumpkin", "tomato")
    for x0, x1, order in ((6, 10, (2, 2, 0, 4)), (15, 20, (3, 1, 4, 0))):
        for row, kind in enumerate(order):
            for x in range(x0, x1 + 1):
                if m.rng.random() < 0.93:
                    m.place(crops[kind], x, 57 + row, True)
        m.fence(x0 - 1, x1 + 1, 62)
        m.fence_v(x0 - 1, 57, 61)
        m.fence_v(x1 + 1, 57, 61)
    for x in range(12, 14):
        for y in (58, 60, 62):
            m.place("sunflower", x, y)
    m.fence(1, 8, 47, (4, 5))
    m.fence(17, 27, 45, (21, 22))
    m.fence(33, 43, 53, (34, 35))
    m.fence(33, 41, 45, (38, 39))
    for x in range(1, 7):
        m.place("hedge_%d" % (x % 2), x, 42)
    for x in range(42, 46):
        m.place("hedge_%d" % (x % 2), x, 45)
    # Village trees: blossoms on the square, an orchard by the mill, willows on the shore.
    for name, x, y in (("blossom_big", 30, 22), ("blossom_0", 16, 25), ("blossom_1", 15, 34), ("blossom_0", 30, 47), ("blossom_big", 40, 36), ("blossom_1", 6, 41), ("blossom_0", 42, 41),
                       ("apple_0", 18, 49), ("apple_1", 21, 51), ("apple_0", 25, 50), ("apple_1", 25, 53), ("apple_0", 21, 47),
                       ("willow_0", 33, 19), ("willow_1", 42, 33), ("willow_0", 46, 21), ("willow_1", 50, 37), ("willow_0", 42, 57), ("willow_1", 13, 93), ("willow_0", 4, 84),
                       ("birch_0", 3, 38), ("birch_1", 6, 36), ("oaklet_0", 1, 41), ("golden", 27, 47), ("golden", 57, 32), ("oak_0", 12, 20), ("oak_1", 7, 21), ("birch_2", 29, 14), ("oaklet_0", 13, 13), ("golden", 42, 51)):
        m.near(name, x, y, False, 3)
        m.trunks.add((x + m.ts.props[name]["size"][0] // 2, y))


def furnish_forest(m: Map) -> None:
    # Moon-lit guardian tree: the forest's heart.
    m.must("ancient_tree", 26, 86, False, True)
    for i, (x, y) in enumerate(((22, 82), (37, 82), (21, 87), (38, 87), (25, 90), (35, 90))):
        m.near("stonelet_%d" % (i % 3), x, y)
    for i in range(16):
        a = math.tau * i / 16
        m.place("mushrooms_%d" % (i % 3), int(30.5 + math.cos(a) * 6.5), int(87 + math.sin(a) * 3.6))
    for x, y in ((23, 80), (38, 84), (24, 89), (36, 89)):
        m.near("mushroom_big", x, y)
    # Stone circle on the hill.
    m.must("cat_stone", 14, 67, False, True)
    for i, (x, y) in enumerate(((10, 68), (18, 68), (11, 71), (18, 71))):
        m.near("stone_%d" % (i % 3), x, y, False, 1)
    # Lookout shrine above the village.
    m.near("cat_stone", 21, 4)
    m.beds(20, 23, 5, 4)
    for x, y in ((26, 5), (22, 6)):
        m.near("lamp", x, y)
    m.near("bench", 51, 4)
    # Hunters' camp across the river.
    m.near("tent", 50, 81)
    m.must("campfire", 52, 85, True, True)
    for name, x, y in (("log", 49, 86), ("log", 55, 87), ("firewood", 55, 80), ("crate", 49, 82), ("barrel", 57, 82), ("stump", 57, 84)):
        m.near(name, x, y)
    # Old road between the two wild lands.
    for name, x, y in (("sign", 63, 46), ("lamp", 70, 46), ("lamp", 82, 46), ("cat_stone", 96, 47), ("stone_0", 92, 46), ("stone_1", 92, 51), ("stonelet_0", 96, 51), ("lamp", 90, 47), ("stonelet_1", 77, 50), ("log", 74, 50), ("sign", 58, 72), ("lamp", 54, 60), ("lamp", 59, 54), ("sign", 33, 74), ("lamp", 27, 62), ("lamp", 32, 68)):
        m.near(name, x, y, False, 3)
    # Warm light from the tree's hanging lanterns and the camp fire.
    for x, y in ((38, 78), (106, 82), (28, 66), (116, 68)):
        m.lights.append([26 * 32 + x * 2 + 5, 77 * 32 + y * 2 + 8, 60])
    m.lights.append([53 * 32, 85 * 32, 120])
    m.point("guardian_tree", 30.5, 88)
    m.point("stone_circle", 15, 69)
    m.point("lookout", 24.5, 5)
    m.point("hunters_camp", 55, 84.5)
    m.point("mill_pond", 12, 82)
    m.point("old_road_shrine", 95, 48.5)
    for cx, cy, rx, ry in ((30.5, 87, 6.5, 4.5), (15, 69, 5, 2.5), (24.5, 5, 3.5, 2), (53.5, 85, 5, 4.4), (13.5, 64, 9, 1.6), (54, 95, 4, 3), (94, 49, 4, 2.6), (12, 82.5, 3, 1.5), (52, 17.5, 4, 2), (15.5, 76, 3, 1.5)):
        m.reserve(cx, cy, rx, ry)
    for x in range(SIDE):
        for y in range(SIDE):
            if m.mask("Path", x, y) or m.mask("Plaza", x, y):
                m.keep |= {(x + ox, y + oy) for ox in (-1, 0, 1) for oy in (0, 1)}

    stands = noise(128, 128, 16, 91)

    def weight(x: int, y: int) -> float:
        edge = min(x, SIDE - 1 - x, SIDE - 1 - y)
        if edge < 3 and not (m.mask("Path", min(SIDE - 1, max(0, x)), y)):
            return 0.9
        cx = min(SIDE - 1, max(0, x + 1))
        if m.mask("Floor", cx, y) == 15:
            return 0.16 + 0.55 * max(0, stands[y, cx] - 0.30)
        return 0.018

    def kinds(x: int, y: int) -> str:
        s, i = stands[min(127, y + 20), max(0, x)], m.rng.randrange(3)
        if y < 9 or x > 58 and y < 44 or s > 0.66:
            return m.rng.choice(("spruce_%d", "spruce_%d", "pine_%d", "oaklet_%d")) % i
        if s < 0.34:
            return m.rng.choice(("birch_%d", "birch_%d", "oaklet_%d", "golden")).replace("%d", str(i))
        if y > 60 and x < 45 and m.rng.random() < 0.10:
            return "golden"
        return m.rng.choice(("oak_%d", "oak_%d", "oaklet_%d", "oaklet_%d", "spruce_%d", "birch_%d")) % i

    m.forest(weight, kinds)
    # Undergrowth, rocks and fallen wood between the trunks.
    under = ["bush_0", "bush_1", "berry_bush_0", "berry_bush_1", "boulder_0", "boulder_1", "rock_0", "rock_1", "stump", "log", "boulder_2", "rock_2"]
    for _ in range(1500):
        x, y = m.rng.randrange(SIDE), m.rng.randrange(2, SIDE)
        if (x, y) in m.keep or (x + 1, y) in m.keep or not (m.mask("Floor", x, y) or m.rng.random() < 0.10):
            continue
        # Keep a lane on every side so nothing seals a passage.
        if any(m.used.get((x + ox, y + oy)) for ox in range(-1, 3) for oy in (-1, 0, 1)) or any((x + ox, y + oy) in m.trunks for ox in (-1, 0, 1, 2) for oy in (-1, 0, 1)):
            continue
        m.place(m.rng.choice(under), x, y)


def dress(m: Map) -> None:
    """Flat details last: they fill what stayed open and never change collision."""
    rng, patch, bloom = m.rng, noise(128, 128, 8, 95), noise(128, 128, 16, 96)
    for x, y in ((37, 27), (42, 22), (44, 27), (38, 20), (42, 29), (9, 86), (13, 88), (10, 89), (48, 61), (54, 93), (46, 62)):
        if m.mask("Liquid", x, y) == 15 and (x, y) not in m.bridges:
            m.put("Details", x, y, m.ts.props["lily_%d" % rng.randrange(2)]["at"])
            m.used[(x, y)] = "lily"
    if all(m.mask("Liquid", 38 + i, 23 + j) == 15 for i in range(3) for j in range(2)):
        m.put_prop("Details", "boat", 38, 24)
        m.used.update({(38 + i, 23 + j): "boat" for i in range(3) for j in range(2)})
    near_water = lambda x, y: any(0 <= x + ox < SIDE and 0 <= y + oy < SIDE and m.mask("Liquid", x + ox, y + oy) for ox in (-1, 0, 1) for oy in (-1, 0, 1))
    pink = {(x, y) for (x, y), name in m.used.items() if name.startswith("blossom")}
    for y in range(SIDE):
        for x in range(SIDE):
            if m.blocked(x, y):
                continue
            wild, r = m.mask("Floor", x, y) == 15, rng.random()
            if near_water(x, y) and r < 0.30:
                m.place("reeds", x, y)
                continue
            if any(abs(x - bx) <= 2 and -1 <= y - by <= 2 for bx, by in pink) and r < 0.75:
                m.place("petals", x, y)
                continue
            level = (0.80 if wild else 0.66) * (0.45 + 1.1 * patch[y, x])
            if r > level:
                continue
            if wild:
                name = rng.choices(("fern_0", "fern_1", "fern_2", "floor_blades_0", "floor_blades_1", "litter_0", "litter_1", "litter_2", "mushrooms_0", "mushrooms_1", "sprout", "flowers_1", "pebbles"), (7, 7, 5, 9, 9, 5, 5, 5, 2, 2, 3, 2, 2))[0]
            else:
                kind = int(bloom[y, x] * 7.9) % 6
                name = rng.choices(("flowers_%d" % kind, "blades_0", "blades_1", "blades_2", "sprout", "pebbles"), (8 if bloom[y, x] > 0.45 else 3, 6, 6, 6, 1, 1))[0]
            m.place(name, x, y)


def bake() -> tuple[Tileset, Map]:
    ts = build_tileset()
    m = Map(ts)
    m.trunks = set()
    lay_terrain(m)
    m.finish_terrain()
    m.put_prop("Cliff", "waterfall", 40, 9)
    for name, x, y in (("hero_spawn", SPAWN[0] / 32, SPAWN[1] / 32), ("trader", TRADER[0] / 32, TRADER[1] / 32)):
        m.point(name, x, y)
        m.reserve(x, y, 1.6, 1.4)
        m.used[(int(x), int(y))] = "actor"
    furnish_village(m)
    m.point("village_square", 26.5, 35)
    m.point("smithy_door", 35, 42)
    m.point("inn_door", 15.5, 31)
    m.point("frost_road", 60, 23)
    m.point("marsh_road", 60, 75)
    m.point("south_gate", 30.5, 56.5)
    furnish_forest(m)
    dress(m)
    m.finish_props()
    m.check()
    return ts, m


def preview(ts: Tileset, m: Map, path: str, walk: bool) -> None:
    sheet, out = ts.sheet(), Image.new("RGBA", (SIDE * T, SIDE * T))
    for name in LAYERS:
        if name == "Details":
            for biome in ("frost_grove", "ember_marsh"):
                data, art_sheet = json.loads((OUT / (biome + ".json")).read_text()), Image.open(OUT / (biome + ".png")).convert("RGBA")
                for cells in data["layers"].values():
                    for i in range(0, len(cells), 4):
                        x, y, ax, ay = cells[i:i + 4]
                        if x < SIDE and y < SIDE:
                            out.alpha_composite(art_sheet.crop((ax * T, ay * T, ax * T + T, ay * T + T)), (x * T, y * T))
        cells = m.layers[name]
        for i in range(0, len(cells), 4):
            x, y, ax, ay = cells[i:i + 4]
            out.alpha_composite(sheet.crop((ax * T, ay * T, ax * T + T, ay * T + T)), (x * T, y * T))
    if walk:
        veil = Image.new("RGBA", out.size)
        for j, i in np.argwhere(m.combined):
            veil.paste((220, 30, 40, 120), (i * 8, j * 8, i * 8 + 8, j * 8 + 8))
        out.alpha_composite(veil)
    out.save(path)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail when committed files differ from this script")
    parser.add_argument("--preview", help="also write a flat picture of the whole map here")
    parser.add_argument("--walk", action="store_true", help="tint blocked half tiles in the preview")
    args = parser.parse_args()
    ts, m = bake()
    text = json.dumps(m.export(), ensure_ascii=False, separators=(",", ":")) + "\n"
    if args.preview:
        preview(ts, m, args.preview, args.walk)
    if args.check:
        png = OUT / "wildwood.png"
        same = png.exists() and np.array_equal(np.asarray(Image.open(png).convert("RGBA")), np.asarray(ts.sheet())) and (OUT / "wildwood.json").read_text() == text
        print("wildwood: up to date" if same else "wildwood: committed files differ")
        return 0 if same else 1
    ts.sheet().save(OUT / "wildwood.png", optimize=True)
    (OUT / "wildwood.json").write_text(text)
    trees = len(m.trunks)
    print(f"wildwood: atlas {COLUMNS}x{ts.rows}, {trees} trees, {len(m.reached())} reachable points, {len(text) // 1024} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
