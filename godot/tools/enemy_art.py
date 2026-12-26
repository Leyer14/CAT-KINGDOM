"""Pixel-art figure renderer for CAT KINGDOM enemies.

Creatures are posed rigs of rounded masses, limbs and hand-placed pixels. Each form is lit
from above, snapped to a short hue-shifted ramp and given a coloured one-pixel outline.
Coordinates: origin at the feet anchor, x to the right, y negative upwards, facing right.
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image

LIGHT = np.array([-0.16, -0.80, 0.58])  # near vertical, so a flipped sprite stays lit correctly


def rgb(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16)


class Ramp:
    """Dark-to-light colours; the outline is darker than the first shade."""

    def __init__(self, outline: str, *shades: str) -> None:
        self.outline = rgb(outline)
        self.shades = [rgb(shade) for shade in shades]


def ell(cx, cy, rx, ry, rot=0.0):
    return ("e", cx, cy, rx, ry, rot)


def seg(x0, y0, r0, x1, y1, r1):
    return ("s", x0, y0, r0, x1, y1, r1)


def chain(*points):
    return [seg(*a, *b) for a, b in zip(points, points[1:])]


def knee(hip, foot, upper, lower, bend):
    """Two-bone IK joint; bend is +1 or -1."""
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = min(max(math.hypot(dx, dy), 0.01), (upper + lower) * 0.999)
    a = (upper * upper - lower * lower + d * d) / (2 * d)
    h = math.sqrt(max(upper * upper - a * a, 0.0)) * bend
    ux, uy = dx / math.hypot(dx, dy or 1e-6), dy / math.hypot(dx, dy or 1e-6)
    return hip[0] + ux * a - uy * h, hip[1] + uy * a + ux * h


class Figure:
    def __init__(self, w: int, h: int, anchor: tuple[int, int]) -> None:
        self.w, self.h, self.anchor = w, h, anchor
        self.rgb = np.zeros((h, w, 3), np.uint8)
        self.on = np.zeros((h, w), bool)
        self.level = np.zeros((h, w), int)
        self.ramp = np.full((h, w), None, object)
        self.fx = np.zeros((h, w, 4), np.uint8)
        self.back = np.zeros((h, w, 4), np.uint8)
        ys, xs = np.mgrid[0:h, 0:w]
        self.xs, self.ys = xs + 0.5 - anchor[0], ys + 0.5 - anchor[1]
        self.move(0, 0, 0)

    def move(self, dx, dy, degrees=0.0, pivot=(0.0, 0.0)) -> None:
        """Rigid pose for everything drawn next: rotate round pivot, then shift."""
        self.dx, self.dy, self.rot, self.pivot = dx, dy, math.radians(degrees), pivot

    def at(self, x, y):
        c, s = math.cos(self.rot), math.sin(self.rot)
        x, y = x - self.pivot[0], y - self.pivot[1]
        return c * x - s * y + self.pivot[0] + self.dx, s * x + c * y + self.pivot[1] + self.dy

    def _field(self, shapes):
        """Union mask and smoothly blended surface normal of rounded shapes."""
        total = np.zeros(self.xs.shape)
        normal = np.zeros(self.xs.shape + (3,))
        mask = np.zeros(self.xs.shape, bool)
        for shape in shapes:
            if shape[0] == "e":
                _, cx, cy, rx, ry, rot = shape
                cx, cy = self.at(cx, cy)
                rot = math.radians(rot) + self.rot
                c, s = math.cos(rot), math.sin(rot)
                ox, oy = self.xs - cx, self.ys - cy
                u, v = (c * ox + s * oy) / rx, (-s * ox + c * oy) / ry
                nx, ny, size = c * u - s * v, s * u + c * v, min(rx, ry)
            else:
                _, x0, y0, r0, x1, y1, r1 = shape
                x0, y0 = self.at(x0, y0)
                x1, y1 = self.at(x1, y1)
                ax, ay = x1 - x0, y1 - y0
                t = np.clip(((self.xs - x0) * ax + (self.ys - y0) * ay) / max(ax * ax + ay * ay, 1e-6), 0, 1)
                radius = r0 + (r1 - r0) * t
                nx, ny = (self.xs - x0 - ax * t) / radius, (self.ys - y0 - ay * t) / radius
                size = max(r0, r1)
            d2 = nx * nx + ny * ny if shape[0] == "s" else u * u + v * v
            inside = d2 <= 1
            nz = np.sqrt(np.clip(1 - d2, 0, 1))
            weight = np.where(inside, np.exp(np.clip(nz * size * 0.8, 0, 30)), 0)
            normal += weight[..., None] * np.stack([nx, ny, nz], -1)
            total += weight
            mask |= inside
        normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 1e-6)
        return mask, normal

    def _paint(self, mask, level, ramp, contour):
        edge = mask & ~(self._shift(mask, 0, 1) & self._shift(mask, 0, -1) & self._shift(mask, 1, 0) & self._shift(mask, -1, 0))
        if contour:
            level = np.where(edge & self.on, np.minimum(level, contour - 1), level)
        level = np.clip(level, 0, len(ramp.shades) - 1)
        self.rgb[mask] = np.array(ramp.shades, np.uint8)[level[mask]]
        self.level[mask], self.ramp[mask] = level[mask], ramp
        self.on |= mask

    @staticmethod
    def _shift(a, dx, dy):
        out = np.zeros_like(a)
        h, w = a.shape
        out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
        return out

    def mass(self, shapes, ramp, bias=0.0, contour=1, grain=0.0, streak=(0.5, 0.5), keep=None):
        """Lit form. contour=1 separates it from what lies behind; 0 fuses it."""
        mask, n = self._field(shapes)
        if keep is not None:
            mask &= keep
        light = np.clip(n @ LIGHT * 0.62 + 0.40 + bias, 0, 0.999)
        if grain:
            # Texture sticks to the body, not the screen, so it does not swim.
            ox, oy = self.at(0, 0)
            c, s = math.cos(-self.rot), math.sin(-self.rot)
            lx, ly = self.xs - ox, self.ys - oy
            lx, ly = c * lx - s * ly, s * lx + c * ly
            wave = np.sin(lx * streak[0] * 3.1 + np.sin(ly * 0.7) * 1.3) + np.sin(ly * streak[1] * 3.7 + lx * 0.8)
            light = np.clip(light + wave * grain * 0.5, 0, 0.999)
        self._paint(mask, (light * len(ramp.shades)).astype(int), ramp, contour)
        return mask

    def inside(self, points):
        pts = [self.at(*p) for p in points]
        mask = np.zeros(self.xs.shape, bool)
        for i, (x1, y1) in enumerate(pts):
            x2, y2 = pts[i - 1]
            if y1 != y2:
                cross = (y1 > self.ys) != (y2 > self.ys)
                mask ^= cross & (self.xs < (x2 - x1) * (self.ys - y1) / (y2 - y1) + x1)
        return mask

    def poly(self, points, ramp, level, contour=0):
        mask = self.inside(points)
        self._paint(mask, np.full(mask.shape, level), ramp, contour)

    def recolor(self, shapes, source, target, shift=0):
        """Markings: swap ramp inside shapes while keeping the light."""
        mask, _ = self._field(shapes)
        mask &= self.ramp == source
        level = np.clip(self.level + shift, 0, len(target.shades) - 1)
        self.rgb[mask] = np.array(target.shades, np.uint8)[level[mask]]
        self.level[mask], self.ramp[mask] = level[mask], target

    def dot(self, x, y, color, w=1, h=1, only_on=True):
        x, y = self.at(x, y)
        x, y = math.floor(x + self.anchor[0]), math.floor(y + self.anchor[1])
        for py in range(max(y, 0), min(y + h, self.h)):
            for px in range(max(x, 0), min(x + w, self.w)):
                if self.on[py, px] or not only_on:
                    self.rgb[py, px] = rgb(color)
                    if not self.on[py, px]:
                        self.on[py, px], self.ramp[py, px] = True, None

    def line(self, points, color, only_on=True):
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            steps = max(int(max(abs(x1 - x0), abs(y1 - y0)) * 1.2), 1)
            for i in range(steps + 1):
                self.dot(x0 + (x1 - x0) * i / steps, y0 + (y1 - y0) * i / steps, color, only_on=only_on)

    def spark(self, x, y, color, r=0.5, behind=False, alpha=255):
        """Effect pixels: never outlined."""
        layer = self.back if behind else self.fx
        mask = (self.xs - x) ** 2 + (self.ys - y) ** 2 <= max(r, 0.71) ** 2
        layer[mask] = rgb(color) + (alpha,)

    def arc(self, cx, cy, r, start, end, width, colors, squash=1.0):
        """Tapered crescent, brightest on its outer edge."""
        dx, dy = self.xs - cx, (self.ys - cy) / squash
        d, a = np.hypot(dx, dy), np.degrees(np.arctan2(dy, dx))
        t = ((a - start) % 360) / (end - start)
        thick = width * np.sin(np.clip(t, 0, 1) * math.pi) ** 0.7
        depth = (r - d) / np.maximum(thick, 0.01)
        mask = (t <= 1) & (depth >= 0) & (depth <= 1) & (thick > 0.5)
        idx = np.minimum((depth * len(colors)).astype(int), len(colors) - 1)
        for i, color in enumerate(colors):
            self.fx[mask & (idx == i)] = rgb(color) + (255,)

    def image(self, flash=0.0, dissolve=0.0) -> Image.Image:
        self._despeckle()
        on, color = self.on, self.rgb.copy()
        if flash:
            color = (color + (np.array([255, 250, 236]) - color.astype(float)) * flash).astype(np.uint8)
        out = self.back.copy()
        ring = np.zeros_like(on)
        for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            near = self._shift(on, dx, dy) & ~on & ~ring
            ramps = self._shift(self.ramp, dx, dy)
            for y, x in zip(*np.nonzero(near)):
                ramp = ramps[y, x]
                out[y, x] = (ramp.outline if ramp else (24, 20, 32)) + (255,)
            ring |= near
        out[on] = np.dstack([color, np.full(on.shape, 255, np.uint8)])[on]
        if dissolve:
            # The finished figure crumbles, outline included, so no new blobs appear.
            hashed = np.modf(np.abs(np.sin((self.xs // 2) * 12.9898 + (self.ys // 2) * 78.233)) * 43758.5453)[0]
            gone = hashed * 0.75 + 0.25 * (self.ys + self.anchor[1]) / self.h <= dissolve
            out[gone & (on | ring)] = 0
        fx = self.fx[..., 3] > 0
        out[fx] = self.fx[fx]
        return Image.fromarray(out, "RGBA")

    def _despeckle(self) -> None:
        """Drop single stray shade pixels: pixel art reads in clusters."""
        for y in range(1, self.h - 1):
            for x in range(1, self.w - 1):
                ramp = self.ramp[y, x]
                if not ramp or tuple(self.rgb[y, x]) != ramp.shades[self.level[y, x]]:
                    continue
                around = [(y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)]
                same = [self.level[p] for p in around if self.ramp[p] is ramp]
                if len(same) == 4 and self.level[y, x] not in same and len(set(same)) <= 2:
                    self.level[y, x] = max(set(same), key=same.count)
                    self.rgb[y, x] = ramp.shades[self.level[y, x]]
