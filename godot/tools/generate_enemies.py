"""Builds assets/enemies/*.png and *.json. Run: python3 tools/generate_enemies.py [--check]"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from enemy_art import Figure, Ramp, chain, ell, knee, seg

OUT = Path(__file__).resolve().parents[1] / "assets" / "enemies"
TAU = math.tau

FUR = Ramp("#141626", "#262b42", "#3a4460", "#566583", "#7c8fa8", "#abbfcb")
FUR_FAR = Ramp("#141626", "#1d2136", "#2a3049", "#38425c", "#465370")
PALE = Ramp("#2c3048", "#66748f", "#93a4b8", "#bccad3", "#dfe8e6", "#f6f6ea")
HIDE = Ramp("#22121a", "#40222a", "#643630", "#8c5038", "#b27247", "#d39a60")
HIDE_FAR = Ramp("#22121a", "#331b24", "#4a2829", "#64382e", "#7b4a35")
MANE = Ramp("#170e18", "#271823", "#3c2430", "#58353a", "#7b4c45")
SNOUT = Ramp("#43202a", "#8a4a4a", "#b96d62", "#dc9882", "#f0bda0")
IVORY = Ramp("#4a3440", "#a08672", "#d5c19a", "#f3e8c6", "#fffbe8")
HOOF = Ramp("#120d14", "#231a22", "#382b33", "#55454a")
MAW = Ramp("#26101c", "#4c1526", "#8c2a38", "#c9525a")
JELLY = Ramp("#0e3038", "#17544a", "#22804f", "#3cab55", "#74d162", "#b4ec7c", "#e6fbb0")
LEAF = Ramp("#12302c", "#1f5a3a", "#3c8a3e", "#7bba48", "#c0de68")
CLOAK = Ramp("#120d28", "#1f1840", "#33265e", "#4f3a85", "#7355ab", "#9f7ed0", "#cdb0ec")
CLOAK_IN = Ramp("#120d28", "#140f2a", "#1c1538", "#281e4c")
BONE_GHOST = Ramp("#241c48", "#6d74b8", "#98b4dc", "#c8e8ee", "#f2ffff")
BARK = Ramp("#1a1420", "#30232b", "#4b3634", "#6b4e3f", "#8e6d4f", "#b39468")
BARK_FAR = Ramp("#1a1420", "#271d27", "#3a2b30", "#503b37", "#664c40")
MOSS = Ramp("#13261f", "#1f4430", "#2f6638", "#4c8a3e", "#7bb04c", "#b2d468")
SKULL = Ramp("#33262e", "#77604f", "#a99171", "#d3c199", "#efe3bd", "#fffbe2")


# ---------------------------------------------------------------- four-legged beasts

def stride(phase, reach, lift):
    """Foot offset: planted while it slides back, lifted while it swings forward."""
    phase %= 1.0
    if phase < 0.5:
        return reach * (1 - 4 * phase), 0.0
    swing = (phase - 0.5) * 2
    return -reach * math.cos(swing * math.pi), -lift * math.sin(swing * math.pi)


def leg(f, hip, foot, upper, lower, bend, radii, ramp, paw, paw_ramp, bias=0.0):
    joint = knee(hip, (foot[0], foot[1] - 1.6), upper, lower, bend)
    f.mass(chain((*hip, radii[0]), (*joint, radii[1]), (foot[0], foot[1] - 1.6, radii[2])), ramp, bias)
    f.mass([ell(foot[0] + paw[2], foot[1] - paw[1], paw[0], paw[1])], paw_ramp, bias, contour=0)


def wolf(f, legs=((0, 0),) * 4, bob=0.0, pitch=0.0, dx=0.0, head=(0.0, 0.0), tilt=0.0, jaw=0.0,
         tail=0.0, ears=0.0, eye="open", roll=0.0, drop=0.0):
    """legs: near fore, far fore, near hind, far hind foot offsets."""
    f.move(dx, bob + drop, pitch + roll, (0, -10))
    feet_x = (9, 12, -8, -5)

    def foot(i):
        # Feet stay on the ground while the body pitches, unless the whole beast rolls over.
        x, y = feet_x[i] + legs[i][0], legs[i][1]
        if roll:
            return x, y
        c, s = math.cos(-f.rot), math.sin(-f.rot)
        y -= bob + drop
        return c * x - s * (y + 10), s * x + c * (y + 10) - 10

    wag = tail
    leg(f, (9, -11), foot(1), 6, 6, -1, (2.6, 1.7, 1.5), FUR_FAR, (2.3, 1.4, 0.7), FUR_FAR)
    leg(f, (-7, -11), foot(3), 6.5, 6.5, 1, (3.2, 1.8, 1.4), FUR_FAR, (2.3, 1.4, 0.7), FUR_FAR)
    f.mass(chain((-12, -15, 2.0), (-17, -16 - wag * 0.4, 3.2), (-22, -14 - wag, 2.9), (-26, -11 - wag * 1.6, 0.7)), FUR)
    f.recolor([ell(-26, -11 - wag * 1.6, 4, 3)], FUR, PALE)
    f.mass([ell(6, -14.5, 7.2, 6.4), ell(-1, -14, 8, 5.0), ell(-8, -14, 6.0, 5.4)], FUR, grain=0.06)
    f.recolor([ell(1, -8.4, 11, 2.6)], FUR, PALE, -1)
    # Hackles along the spine.
    for i, x in enumerate((-9, -5, -1, 3)):
        f.poly([(x, -18), (x - 3.4, -21.4 - (i % 2)), (x + 3.4, -18.6)], FUR, 3)
    leg(f, (-9, -12), foot(2), 6.5, 6.5, 1, (4.2, 2.0, 1.5), FUR, (2.6, 1.6, 0.8), PALE)
    leg(f, (7, -11.5), foot(0), 6, 6, -1, (3.2, 1.9, 1.6), FUR, (2.6, 1.6, 0.8), PALE)

    hx, hy = head
    x, y = 15 + hx, -21 + hy
    f.mass(chain((8, -16, 5.8), (x - 2, y + 1, 5.0)), FUR, contour=0, grain=0.06)
    f.recolor([ell(11 + hx * 0.4, -12.5, 4.2, 4.8, 30)], FUR, PALE)
    for i in range(3):  # ruff
        f.poly([(8 + i * 2.2, -14.5 + i * 0.4), (8.4 + i * 2.4, -9.3 + i * 0.3), (11.4 + i * 2, -15)], PALE, 3 - i % 2)
    c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))

    def h(px, py):
        return x + c * px - s * py, y + s * px + c * py

    back = -ears
    f.poly([h(1, -3), h(2.2 + back, -11 + ears * 0.5), h(5, -3)], FUR_FAR, 2)
    if jaw > 0.05:
        f.mass(chain((*h(2, 2.0), 2.6), (*h(8.4, 2.6 + jaw * 4.6), 1.3)), PALE, -0.12)
        f.poly([h(3, 0.5), h(9.6, 1.0), h(8.6, 2.2 + jaw * 3.8), h(3.5, 3)], MAW, 1)
        f.line([h(4.4, 2.4 + jaw * 1.6), h(7.4, 2 + jaw * 3)], "#d8636b")
    f.mass([ell(*h(0.6, 0), 5.8, 5.2), *chain((*h(3.5, 0.6), 3.5), (*h(10, 1.4), 1.9))], FUR)
    f.recolor([ell(*h(7.5, 3), 5.4, 2.2, tilt), ell(*h(-0.5, 3.8), 3.6, 2.4)], FUR, PALE)
    if jaw > 0.05:
        for tx in (5, 7.2, 9.6):
            f.dot(*h(tx, 2.4), "#fffbe8", 1, 2 if tx > 9 else 1, only_on=False)
        f.dot(*h(8, 1.2 + jaw * 4), "#fffbe8")
    else:
        f.line([h(4.6, 3.2), h(10.2, 3)], "#4c556e")
    f.dot(*h(10.4, -0.6), "#12121e", 2, 2, only_on=False)
    f.poly([h(-4.4, -2.6), h(-3.6 + back * 1.6, -12.4 + ears * 0.9), h(1.4, -4.4)], FUR, 3)
    f.poly([h(-3, -3.6), h(-3 + back * 1.5, -9.8 + ears * 0.8), h(-0.4, -4.4)], SNOUT, 0)
    if eye == "open":
        f.dot(*h(3, -1.8), "#ffd35a", 2, 2)
        f.dot(*h(4.2, -1.8), "#3a1c20", 1, 2)
        f.line([h(2, -3), h(5.4, -1.9)], "#1c2036")
    elif eye == "rage":
        f.dot(*h(3, -1.8), "#ff8a3c", 2, 2)
        f.dot(*h(4, -1.4), "#fff2a8")
        f.line([h(1.6, -3.6), h(5.6, -1.6)], "#141626")
    else:
        f.line([h(2.6, -1.8), h(3.6, -0.8), h(5.2, -1.6)], "#141626")


def boar(f, legs=((0, 0),) * 4, bob=0.0, pitch=0.0, dx=0.0, head=(0.0, 0.0), tilt=0.0, jaw=0.0,
         tail=0.0, ears=0.0, eye="open", roll=0.0, drop=0.0):
    f.move(dx, bob + drop, pitch + roll, (0, -10))
    feet_x = (8, 11, -10, -7)

    def foot(i):
        x, y = feet_x[i] + legs[i][0], legs[i][1]
        if roll:
            return x, y
        c, s = math.cos(-f.rot), math.sin(-f.rot)
        y -= bob + drop
        return c * x - s * (y + 10), s * x + c * (y + 10) - 10

    leg(f, (10, -9), foot(1), 5, 5, -1, (3.2, 2.2, 1.8), HIDE_FAR, (2.1, 1.7, 0.3), HOOF)
    leg(f, (-7, -9), foot(3), 5, 5, 1, (3.6, 2.2, 1.8), HIDE_FAR, (2.1, 1.7, 0.3), HOOF)
    f.mass(chain((-16, -16, 1.2), (-20, -17 - tail, 0.9), (-21.5, -13 - tail, 0.9)), HIDE_FAR)
    f.mass([ell(-21.5, -11.5 - tail, 1.6, 2.2)], MANE)
    f.mass([ell(5, -16.5, 10.5, 9.6), ell(-3, -14.5, 11, 8.0), ell(-9.5, -14, 8, 7.8)], HIDE, grain=0.12)
    f.recolor([ell(0, -6.8, 15, 2.6)], HIDE, HIDE_FAR)
    # Bristled mane from the brow to the rump.
    ridge = [(-13, -20.4), (-9.6, -21.4), (-6, -22), (-2, -23.4), (2, -25), (6, -25.4), (10, -24)]
    for i, (x, y) in enumerate(ridge):
        rise = 3.4 + (i % 2) * 2.4 + ears * 0.5
        f.poly([(x - 2.6, y + 4.4), (x - 3.6, y - rise), (x + 0.6, y - rise * 0.45), (x + 3, y + 3.6)], MANE, 2 + i % 2, 1)
    f.recolor([ell(0, -23, 13, 3.0, -8)], HIDE, MANE, -1)
    leg(f, (-10, -10), foot(2), 5, 5, 1, (4.8, 2.7, 2.0), HIDE, (2.4, 1.9, 0.3), HOOF)
    leg(f, (7, -10), foot(0), 5, 5, -1, (4.2, 2.6, 2.0), HIDE, (2.4, 1.9, 0.3), HOOF)

    x, y = 14 + head[0], -15 + head[1]
    c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))

    def h(px, py):
        return x + c * px - s * py, y + s * px + c * py

    f.poly([h(1, -4), h(3.5 - ears, -10.4), h(5.4, -3.6)], HIDE_FAR, 2)
    if jaw > 0.05:
        f.mass(chain((*h(2, 4), 3), (*h(9, 5 + jaw * 3.4), 1.8)), HIDE, -0.15)
        f.poly([h(4, 3), h(11, 3), h(10, 4.4 + jaw * 2.8), h(4, 6)], MAW, 1)
    f.mass([ell(*h(0, 0), 7.4, 6.6), *chain((*h(4, 1), 5.2), (*h(10.4, 1.6), 3.5))], HIDE, grain=0.08)
    f.recolor([ell(*h(-3, 4.2), 5, 3.4)], HIDE, MANE)
    f.mass([ell(*h(12, 1.4), 2.1, 3.5, tilt)], SNOUT)
    f.dot(*h(12, 0.0), "#43202a", 1, 1)
    f.dot(*h(12, 2.2), "#43202a", 1, 1)
    f.mass(chain((*h(6.2, 4.4), 1.9), (*h(8.8, 4.2), 1.7), (*h(9.8, 0.6), 1.3), (*h(8.6, -3.2), 0.6)), IVORY, 0.12)
    f.poly([h(-5, -3), h(-5.6 - ears * 1.6, -10.4 + ears), h(-0.4, -5)], HIDE, 3, 1)
    f.poly([h(-3.8, -4.4), h(-4.8 - ears * 1.4, -8.6 + ears), h(-1.8, -5)], SNOUT, 0)
    if eye == "open":
        f.dot(*h(1.4, -3.4), "#271823", 4, 3)
        f.dot(*h(2.4, -2.4), "#ffd35a", 2, 2)
        f.dot(*h(3.4, -2.4), "#22121a", 1, 1)
    elif eye == "rage":
        f.dot(*h(1.2, -3.6), "#170e18", 4, 4)
        f.dot(*h(2.4, -2.4), "#ff5a3c", 2, 2)
        f.dot(*h(3.2, -2.2), "#ffe9a0")
    else:
        f.line([h(2.8, -2.8), h(3.9, -1.8), h(5.6, -2.8)], "#170e18")


def dust(f, x, age, side=-1, tone=("#d9cfae", "#a8977c")):
    for i in range(4):
        r = max(2.6 - age * 0.6 - i * 0.35, 0)
        if r > 0.5:
            f.spark(x + side * (i * 3.0 + age * 2.6), -1.4 - r - age * 0.8 * (i % 2 + 1), tone[i % 2], r, behind=True)


def beast_clips(draw, reach, lift, tones):
    clips = {}
    clips["idle"] = [dict(bob=round(0.55 - 0.55 * math.cos(TAU * i / 6), 2), head=(0, 0.6 * math.sin(TAU * i / 6)),
                          tail=1.4 * math.sin(TAU * i / 6), ears=1.4 if i == 4 else 0.0) for i in range(6)]
    # Four-beat gallop for the wolf, heavy trot for the boar.
    phases = (0.0, 0.14, 0.52, 0.62) if draw is wolf else (0.0, 0.5, 0.5, 0.0)
    clips["move"] = []
    for i in range(8):
        t = i / 8
        clips["move"].append(dict(legs=tuple(stride(t + p, reach, lift) for p in phases),
                                  bob=-1.4 * abs(math.sin(TAU * t + 0.4)), pitch=(3.4 if draw is wolf else 2.4) * math.sin(TAU * t),
                                  head=(0.6, 1.2 * math.sin(TAU * t + 1.2)), tail=1.5 + 2 * math.sin(TAU * t + 2), ears=0.8))
    return clips


def wolf_clips():
    c = beast_clips(wolf, 7.0, 4.6, None)
    crouch = dict(legs=((3, 0), (4, 0), (-1, 0), (0, 0)), eye="rage", ears=2.6)
    air = dict(eye="rage", ears=3)
    c["attack"] = [
        dict(crouch, bob=1.8, dx=-1, head=(-1, 3), tail=-1),
        dict(crouch, bob=3.4, dx=-4, pitch=3, head=(-2, 4.4), tilt=-4, tail=-2.5, jaw=0.25),
        dict(crouch, bob=3.6, dx=-5, pitch=1, head=(-2.4, 4), tilt=-6, tail=-3, jaw=0.4),
        dict(air, legs=((7, -7), (9, -9), (-6, -1), (-4, -2)), bob=-4, dx=3, pitch=-14, head=(2, -0.5), tilt=-8, jaw=1.0, tail=2),
        dict(air, legs=((8, -4), (10, -5), (-8, -5), (-6, -6)), bob=-3.4, dx=8, pitch=-2, head=(3.4, 2), tilt=8, jaw=1.15, tail=4, fx="bite0"),
        dict(air, legs=((4, 0), (6, 0), (-3, -4), (-1, -5)), bob=0.6, dx=9, pitch=8, head=(3, 2.4), tilt=14, jaw=0.0, tail=5, fx="bite1"),
        dict(legs=((3, 0), (4, 0), (0, 0), (2, 0)), bob=1.6, dx=6, pitch=3, head=(1, 2), tilt=6, tail=2, eye="rage", ears=1.5),
        dict(bob=0.8, dx=2, head=(0, 1), tail=0.5, ears=0.6)]
    c["hurt"] = [
        dict(flash=0.75, dx=-3, bob=-1, pitch=-8, head=(-3, -2), tilt=-22, jaw=0.7, eye="shut", ears=4, tail=-2),
        dict(dx=-5, bob=1, pitch=-6, head=(-3.4, 0), tilt=-16, jaw=0.5, eye="shut", ears=4, tail=-4, legs=((3, -2), (2, 0), (1, 0), (0, 0))),
        dict(dx=-3, bob=2, pitch=2, head=(-2, 3), tilt=6, eye="shut", ears=3, tail=-3),
        dict(dx=-1, bob=1, head=(-1, 1.4), ears=1.6, tail=-1)]
    c["death"] = [
        dict(flash=0.75, dx=-3, bob=-2, pitch=-12, head=(-3, -2), tilt=-26, jaw=0.9, eye="shut", ears=4),
        dict(dx=-4, bob=2, pitch=6, head=(-1, 3), tilt=8, jaw=0.4, eye="shut", ears=4, tail=-3, legs=((5, 0), (6, 0), (-2, 0), (0, 0))),
        dict(dx=-3, bob=5, pitch=10, head=(0, 5), tilt=14, eye="shut", ears=4, tail=-4, legs=((8, 0), (9, 0), (-3, 0), (-1, 0))),
        dict(dx=-2, bob=7.4, pitch=2, head=(3, 6), tilt=16, eye="shut", ears=4.4, tail=-3, legs=((9, -1), (11, 0), (-6, 0), (-3, 0)), fx="dust0"),
        dict(dx=-2, bob=7.8, head=(4, 8.6), tilt=10, eye="shut", ears=4.6, tail=-3.6, legs=((10, -1), (12, 0), (-7, 0), (-4, 0)), fx="dust1"),
        dict(dx=-2, bob=8, head=(4, 9), tilt=9, eye="shut", ears=4.6, tail=-3.8, legs=((10, -1), (12, 0), (-7, 0), (-4, 0))),
        dict(dx=-2, bob=8, head=(4, 9), tilt=9, eye="shut", ears=4.6, tail=-3.8, legs=((10, -1), (12, 0), (-7, 0), (-4, 0)), dissolve=0.42, fx="soul0"),
        dict(dx=-2, bob=8, head=(4, 9), tilt=9, eye="shut", ears=4.6, tail=-3.8, legs=((10, -1), (12, 0), (-7, 0), (-4, 0)), dissolve=0.78, fx="soul1")]
    return c


def boar_clips():
    c = beast_clips(boar, 4.6, 3.4, None)
    low = dict(eye="rage", ears=1.6)
    c["attack"] = [
        dict(low, dx=-2, bob=1, pitch=4, head=(0, 1.4), tilt=12, legs=((-4, 0), (0, 0), (0, 0), (0, 0))),
        dict(low, dx=-4, bob=1.6, pitch=6, head=(0, 1.6), tilt=16, legs=((3, -4), (0, 0), (0, 0), (0, 0)), tail=2),
        dict(low, dx=-5, bob=1.8, pitch=6, head=(-0.5, 2), tilt=17, legs=((-5, 0), (0, 0), (0, 0), (0, 0)), tail=2, fx="paw"),
        dict(low, dx=2, bob=0, pitch=3, head=(2, 2.4), tilt=16, legs=((6, -3), (8, -2), (-5, 0), (-3, -1)), tail=3, fx="charge0"),
        dict(low, dx=8, bob=0, pitch=2, head=(2.4, 3.4), tilt=14, legs=((-3, 0), (0, 0), (4, -3), (6, -2)), tail=3, jaw=0.4, fx="charge1"),
        dict(low, dx=9, bob=-2, pitch=-12, head=(2, -3), tilt=-26, jaw=1.0, legs=((3, -6), (5, -5), (0, 0), (1, 0)), tail=4, fx="gore"),
        dict(low, dx=6, bob=0, pitch=-4, head=(1, -1), tilt=-10, jaw=0.4, legs=((1, 0), (2, 0), (0, 0), (0, 0)), tail=2),
        dict(dx=2, bob=0.6, head=(0, 0.6), ears=0.6)]
    c["hurt"] = [
        dict(flash=0.75, dx=-2, bob=-1, pitch=-6, head=(-2, -2), tilt=-20, jaw=1.0, eye="shut", ears=3, tail=3),
        dict(dx=-4, bob=0.6, pitch=-4, head=(-2.4, -0.6), tilt=-14, jaw=0.7, eye="shut", ears=3, tail=3, legs=((2, -2), (1, 0), (0, 0), (0, 0))),
        dict(dx=-3, bob=1.4, pitch=2, head=(-1.4, 2), tilt=8, eye="shut", ears=2, tail=1),
        dict(dx=-1, bob=0.7, head=(-0.6, 1), tilt=4, eye="rage", ears=1)]
    down = dict(eye="shut", ears=2.6, tail=-2, legs=((6, 0), (8, 0), (-6, 0), (-4, 0)))
    c["death"] = [
        dict(flash=0.75, dx=-2, bob=-2, pitch=-10, head=(-2, -2), tilt=-26, jaw=1.0, eye="shut", ears=3, tail=3),
        dict(dx=-3, bob=1.4, pitch=6, head=(0, 2), tilt=8, jaw=0.6, eye="shut", ears=3, legs=((3, 0), (4, 0), (0, 0), (0, 0))),
        dict(dx=-2, bob=3.6, pitch=12, head=(1, 2), tilt=6, eye="shut", ears=3, legs=((6, 0), (7, 0), (-1, 0), (0, 0))),
        dict(down, dx=-1, bob=5.8, pitch=4, head=(2, 3.6), tilt=10, fx="dust0"),
        dict(down, dx=-1, bob=6.4, head=(2.4, 4.4), tilt=8, fx="dust1"),
        dict(down, dx=-1, bob=6.6, head=(2.4, 4.6), tilt=8),
        dict(down, dx=-1, bob=6.6, head=(2.4, 4.6), tilt=8, dissolve=0.42, fx="soul0"),
        dict(down, dx=-1, bob=6.6, head=(2.4, 4.6), tilt=8, dissolve=0.78, fx="soul1")]
    return c


def souls(f, stage, colors=("#f6f6ea", "#a9dfe0", "#6fa8c8")):
    for i in range(9):
        x = -18 + i * 4.6
        y = -6 - ((i * 7) % 11) - stage * 7
        f.spark(x + math.sin(i * 2.1 + stage) * 2, y, colors[(i + stage) % 3], 1.2 if (i + stage) % 3 == 0 else 0.5)


def beast_fx(f, name):
    if name == "bite0":
        f.arc(30, -18, 9, -80, 80, 2.6, ("#ffffff", "#bfe4ea"))
    elif name == "bite1":
        for a in range(-60, 61, 30):
            r = math.radians(a)
            for d in (3, 4.4, 6):
                f.spark(28 + math.cos(r) * d * 0.7, -13 + math.sin(r) * d, "#ffffff" if d < 5 else "#ffd35a")
    elif name == "paw":
        dust(f, 1, 0.4)
    elif name == "charge0":
        dust(f, -10, 0)
    elif name == "charge1":
        dust(f, -8, 1)
        for y in (-8, -14, -20):
            f.spark(-16 + y % 3, y, "#fff3d0", 0.5, behind=True)
            f.spark(-18 + y % 3, y, "#fff3d0", 0.5, behind=True)
    elif name == "gore":
        f.arc(26, -20, 13, -85, 70, 4.0, ("#ffffff", "#ffe9a0", "#f0a24a"))
    elif name.startswith("dust"):
        dust(f, -12, int(name[-1]), -1)
        dust(f, 14, int(name[-1]), 1)
    elif name.startswith("soul"):
        souls(f, int(name[-1]))


def beast(draw):
    def render(f, pose):
        pose = dict(pose)
        flash, dissolve, fx = pose.pop("flash", 0), pose.pop("dissolve", 0), pose.pop("fx", "")
        draw(f, **pose)
        if fx:
            beast_fx(f, fx)
        return f.image(flash, dissolve)
    return render


# ---------------------------------------------------------------- slime

def slime(f, p):
    w, h, lift, dx, lean = p.get("w", 13.0), p.get("h", 17.0) * 1.28, p.get("lift", 0.0), p.get("dx", 0.0), p.get("lean", 0.0)
    face, wob = p.get("face", "calm"), p.get("wob", 0.0)
    puddle = p.get("puddle")
    f.move(dx, -lift)
    if puddle is not None:
        f.mass([ell(0, -1.8, 12 + puddle * 5, 2.4), ell(-9 - puddle * 3, -1.4, 4, 1.4), ell(9 + puddle * 3, -1.2, 5, 1.3)], JELLY, 0.05)
        f.line([(-8, -3), (-3, -3.4)], "#e6fbb0")
        f.dot(4, -2.6, "#e6fbb0", 2, 1)
        for i in range(7):
            a = math.pi * (i + 0.5) / 7
            r = 9 + puddle * 9
            f.spark(math.cos(a) * r * 1.2, -4 - math.sin(a) * r + puddle * puddle * 4, ("#74d162", "#b4ec7c", "#3cab55")[i % 3], 1.8 - puddle * 0.7)
        _leaf(f, puddle * 3, -5 - 6 * (1 - puddle), 30 + puddle * 60)
        return f.image(p.get("flash", 0), p.get("dissolve", 0))
    # A dome with a heavy, spreading skirt; lean shears the top forward.
    shapes = [ell(lean * 0.2, -h * 0.30, w, h * 0.30 + 0.4), ell(lean * 0.5, -h * 0.46, w * 0.93, h * 0.45),
              ell(lean, -h * 0.58, w * 0.78, h * 0.42)]
    for side in (-1, 1):
        shapes.append(ell(side * w * 0.72 + wob, -h * 0.13, w * 0.36, h * 0.13 + 0.5))
    if p.get("arm"):
        reach = p["arm"]
        shapes += chain((w * 0.4, -h * 0.45, 5), (w * 0.8 + reach * 0.6, -h * 0.5 - 1, 3.6), (w * 0.8 + reach, -h * 0.4, 4.2))
    mask = f.mass(shapes, JELLY, -0.03)
    # Light pools through the jelly near the ground.
    f.recolor([ell(lean * 0.3, -h * 0.17, w * 0.72, h * 0.10)], JELLY, JELLY, 1)
    f.mass([ell(lean * 0.7 + 0.5, -h * 0.40, w * 0.60, h * 0.26)], Ramp("#0e3038", "#22804f", "#2f984f", "#3cab55", "#52bb59"), 0, contour=0, keep=mask)
    t = p.get("bubble", 0.0)
    for bx, phase in ((-7, 0.0), (6.5, 0.45), (-2, 0.7)):
        up = (t + phase) % 1.0
        f.dot(bx * w / 13 + lean * up, -h * (0.14 + up * 0.55), "#b4ec7c", 2 if phase == 0 else 1, 1)
    # Wet highlight.
    sx, sy = lean * 1.0 - w * 0.36, -h * 0.80
    f.line([(sx, sy + 2), (sx + 1.4, sy + 0.4), (sx + 4, sy - 0.6)], "#f8ffe0")
    f.dot(sx - 1.4, sy + 4, "#f8ffe0", 1, 2)
    fx, fy = lean * 0.75 + 3.2, -h * 0.46
    ink = "#0c2a34"
    if face in ("calm", "blink"):
        for ex in (-6, 3):
            if face == "blink":
                f.dot(fx + ex, fy + 1, ink, 3, 1)
            else:
                f.dot(fx + ex, fy - 2, ink, 3, 5)
                f.dot(fx + ex, fy - 2, "#f8ffe0", 1, 2)
                f.dot(fx + ex + (-2 if ex < 0 else 3), fy + 3, "#f2a27c", 2, 1)
        f.line([(fx - 2, fy + 3.4), (fx - 0.6, fy + 4.2), (fx + 1, fy + 3.4)], ink)
    elif face == "angry":
        for ex, slope in ((-5.5, 1), (3, -1)):
            f.dot(fx + ex, fy - 1, ink, 3, 4)
            f.dot(fx + ex + 1, fy, "#ffe45c", 1, 2)
            f.line([(fx + ex - 0.5, fy - 2.4 - slope), (fx + ex + 3, fy - 2.4 + slope)], ink)
        f.dot(fx - 2.6, fy + 4, ink, 5, 1)
    elif face == "bite":
        for ex, slope in ((-6, 1), (3.4, -1)):
            f.dot(fx + ex, fy - 3, ink, 3, 3)
            f.dot(fx + ex + 1, fy - 2, "#ffe45c", 1, 1)
            f.line([(fx + ex - 0.5, fy - 4.4 - slope), (fx + ex + 3, fy - 4.4 + slope)], ink)
        f.mass([ell(fx - 0.2, fy + 3.2, 5.0, 3.6)], MAW, -0.25, keep=mask)
        for tx in (-3.4, 2):
            f.dot(fx + tx, fy + 0.6, "#fffbe8", 1, 2)
        f.dot(fx - 1.6, fy + 5, "#d8636b", 3, 1)
    else:
        for ex in (-6, 3):
            f.line([(fx + ex, fy - 1), (fx + ex + 2, fy + 0.6), (fx + ex, fy + 2)] if ex < 0 else
                   [(fx + ex + 2, fy - 1), (fx + ex, fy + 0.6), (fx + ex + 2, fy + 2)], ink)
        f.mass([ell(fx - 0.6, fy + 4.6, 2, 1.7)], MAW, -0.3, keep=mask)
    _leaf(f, lean * 1.15, -h + 1.0, p.get("leaf", 0.0))
    for x, y, r in p.get("drops", ()):
        f.spark(x, y, "#74d162", r)
        f.spark(x - 0.4, y - 0.6, "#e6fbb0", 0.5)
    return f.image(p.get("flash", 0), p.get("dissolve", 0))


def _leaf(f, x, y, sway):
    """The marsh sprout every slime wears."""
    a = math.radians(sway)

    def r(px, py):
        return x + px * math.cos(a) - py * math.sin(a), y + px * math.sin(a) + py * math.cos(a)

    f.mass(chain((*r(0, 1), 0.8), (*r(0.3, -3.4), 0.8)), LEAF)
    f.poly([r(0, -3), r(-3, -6.6), r(-7, -6), r(-5, -3.2)], LEAF, 2)
    f.poly([r(0, -3), r(-3.5, -4.6), r(-7, -6), r(-3, -6.6)], LEAF, 3)
    f.poly([r(0.4, -3), r(2.4, -7.6), r(6.8, -8), r(5, -4)], LEAF, 2)
    f.poly([r(0.4, -3), r(3, -5.6), r(6.8, -8), r(2.4, -7.6)], LEAF, 3)


def slime_clips():
    c = {"idle": [dict(w=13 + 0.8 * math.sin(TAU * i / 6), h=17 - 1.3 * math.sin(TAU * i / 6), bubble=i / 6,
                       leaf=6 * math.sin(TAU * i / 6 - 1), face="blink" if i == 4 else "calm") for i in range(6)]}
    hop = [(14.6, 13.4, 0, 0), (15.6, 11.6, 0, -1), (11.4, 20, 1, 2), (11, 20.6, 7, 3), (12.4, 18, 10, 1), (12, 19, 6, -1),
           (15.8, 11.4, 0, 0), (13.2, 16.6, 0, 0)]
    c["move"] = [dict(w=w, h=h, lift=l, lean=n, bubble=i / 8, leaf=(0, 8, -22, -14, 4, 22, 12, -6)[i]) for i, (w, h, l, n) in enumerate(hop)]
    c["attack"] = [
        dict(w=14.4, h=14, face="angry", leaf=8, dx=-1),
        dict(w=16.4, h=11, face="angry", leaf=16, dx=-3, lean=-3),
        dict(w=16.8, h=10.4, face="angry", leaf=20, dx=-4, lean=-3.4),
        dict(w=11.6, h=21, lift=5, dx=2, lean=6, face="bite", leaf=-34),
        dict(w=13.6, h=18, lift=6, dx=8, lean=6, face="bite", leaf=-26, arm=6, drops=((12, -2, 1.4), (4, 0, 1))),
        dict(w=17.4, h=10.6, dx=9, lean=2, face="bite", leaf=24, drops=((28, -8, 1.6), (31, -3, 1.2), (-11, -5, 1.4), (22, -14, 1), (0, -14, 1))),
        dict(w=14.6, h=14, dx=5, face="angry", leaf=-10, drops=((30, -1, 1.0), (-10, -1, 1))),
        dict(w=12.6, h=17.8, dx=2, leaf=5)]
    c["hurt"] = [
        dict(w=11, h=19, dx=-3, lean=-5, face="hurt", leaf=28, flash=0.75),
        dict(w=16, h=12, dx=-5, lean=-3, face="hurt", leaf=-24, drops=((-21, -14, 1.3), (12, -16, 1.4), (15, -8, 1))),
        dict(w=12, h=18.4, dx=-3, lean=2, face="hurt", leaf=14, drops=((-23, -5, 1), (16, -3, 1))),
        dict(w=13.8, h=15.6, dx=-1, face="angry", leaf=-5)]
    c["death"] = [
        dict(w=11, h=19, dx=-2, lean=-4, face="hurt", leaf=26, flash=0.75),
        dict(w=16.6, h=12, face="hurt", leaf=-18),
        dict(w=13.6, h=21.4, face="hurt", leaf=6, flash=0.3),
        dict(w=17.6, h=20, face="hurt", leaf=0, flash=0.6),
        dict(puddle=0.1), dict(puddle=0.55), dict(puddle=0.95, dissolve=0.3), dict(puddle=1.2, dissolve=0.66)]
    return c


# ---------------------------------------------------------------- wraith

def wraith(f, p):
    t, dx, lift, lean = p.get("t", 0.0), p.get("dx", 0.0), p.get("lift", 5.0), p.get("lean", 0.0)
    near, far = p.get("near", (9, -17)), p.get("far", (13, -19))
    eye, spread, trail = p.get("eye", "glow"), p.get("claw", 1.0), p.get("trail", 0.0)
    f.move(dx, -lift)
    hx, hy = lean, -27 + p.get("nod", 0.0)

    def hand(pos, ramp):
        x, y = pos
        f.mass([ell(x, y, 2.0, 1.8)], ramp, -0.25)
        for i, (cx, cy) in enumerate(((3.0, -4.4), (6.2, -2.4), (6.4, 1.2), (2.6, 4.4))):
            f.mass(chain((x + 0.8, y, 0.95), (x + cx * spread, y + cy * spread, 0.6)), ramp, -0.12 + 0.16 * (i % 2), contour=0)

    f.mass(chain((hx + 4, -20, 3.4), ((far[0] + 4) / 2, (far[1] - 20) / 2 + 2, 3.2), (*far, 3.6)), CLOAK_IN, 0.1)
    hand(far, BONE_GHOST)
    # Tattered robe: column by column, so each strip can flutter on its own.
    lx, ly = f.xs - f.dx, f.ys - f.dy
    v = np.clip((ly + 24) / 24, 0, 1.4)
    centre = hx * (1 - v) - trail * v * v + np.sin(v * 3 + TAU * t) * 1.3 * v
    half = 5.6 + 6.8 * v ** 0.8
    u = (lx - centre) / half
    strips = np.abs(((u * 2.6 + 0.35 * np.sin(TAU * t + u * 2)) % 1.0) - 0.5) * 2
    hem = -6.5 + strips * 8.0 + np.sin(TAU * t + u * 4) * 1.4 - np.abs(u) * 2.0
    inside = (np.abs(u) <= 1) & (ly > -25) & (ly < hem)
    fold = np.sin(u * 7.5 + v * 1.6 + np.sin(TAU * t) * 0.5)
    level = np.clip(3.0 + fold * 1.0 - np.abs(u) ** 2 * 1.4 - v * 1.4, 0, 5).astype(int)
    f._paint(inside, level, CLOAK, 1)
    fade = inside & (ly > hem - 3.2)
    f.rgb[fade] = (84, 92, 178)
    f.rgb[inside & (ly > hem - 1.4)] = (122, 176, 214)
    # Hood with two feline points.
    f.poly([(hx + 1, hy - 5), (hx + 5.4, hy - 13.5), (hx + 7.6, hy - 4)], CLOAK, 1)
    f.mass([ell(hx, hy, 8.6, 8.4), ell(hx - 2.4, hy + 5, 7.6, 5.4), ell(hx + 1.6, hy + 4, 7.4, 5.6)], CLOAK, 0.02)
    f.poly([(hx - 7.4, hy - 2.6), (hx - 7.6, hy - 14.4), (hx - 0.4, hy - 7)], CLOAK, 4, 0)
    f.poly([(hx - 5.6, hy - 4), (hx - 6.4, hy - 11), (hx - 2.6, hy - 6.6)], CLOAK, 1, 0)
    f.mass([ell(hx + 2.4, hy + 1.2, 5.8, 5.8)], CLOAK_IN, -0.3, contour=0)
    glow = "#8ff4f0"
    if eye == "glow":
        for ex in (-0.6, 4.6):
            f.dot(hx + ex, hy - 0.4, glow, 2, 3)
            f.dot(hx + ex, hy + 0.6, "#ffffff", 2, 1)
    elif eye == "rage":
        for ex, inner in ((-1.4, 1), (4.2, 0)):
            f.dot(hx + ex, hy, "#ff7ad0", 3, 2)
            f.dot(hx + ex + inner, hy + 1, "#fff0fa", 2, 1)
            f.dot(hx + ex + (0 if inner else 2), hy - 1, "#ff7ad0", 1, 1)
        f.mass([ell(hx + 2.8, hy + 5, 2.4, 1.6)], Ramp("#120d28", "#4a2a86", "#8ff4f0"), 0.1, contour=0)
        f.dot(hx + 2, hy + 4.4, "#ffffff", 2, 1)
    elif eye == "dim":
        for ex in (-0.6, 4.6):
            f.dot(hx + ex, hy + 1, "#5a78b0", 2, 1)
    else:
        for ex in (-1.2, 4.2):
            f.dot(hx + ex, hy + 1, glow, 3, 1)
        f.dot(hx + 1.6, hy + 3.8, glow, 2, 2)
    f.line([(hx - 4.6, hy + 7.4), (hx - 1, hy + 9.4), (hx + 3, hy + 9.6), (hx + 6.6, hy + 7.6)], "#cdb0ec")
    f.dot(hx + 1, hy + 9, "#8ff4f0", 2, 2)
    f.mass(chain((hx - 5, -19, 3.6), ((near[0] - 5) / 2 - 1, (near[1] - 19) / 2 + 3, 3.6), (*near, 4.4)), CLOAK, 0.03)
    f.mass([ell(near[0] + 1.2, near[1] + 0.2, 2.4, 3.0)], CLOAK_IN, -0.2, contour=0)
    hand((near[0] + 2.2, near[1] + 0.2), BONE_GHOST)
    for i in range(4):  # drifting motes
        up = (t + i * 0.27) % 1.0
        f.spark(dx - trail * 0.9 - 9 + i * 5.4 + math.sin(i + TAU * t) * 1.5, 1 - lift * 0.2 - up * 9, ("#8ff4f0", "#7355ab")[i % 2], 0.5, behind=True)
    slash = p.get("slash")
    if slash is not None:
        colors = ("#ffffff", "#8ff4f0", "#7a6fd8")
        for k in range(3):
            f.arc(dx + 13 - k * 3.0, -20 - lift * 0.5, 15 - k * 1.2, *slash, 3.0, colors, 1.0)
    return f.image(p.get("flash", 0), p.get("dissolve", 0))


def wraith_clips():
    c = {"idle": [dict(t=i / 6, lift=5 + 1.4 * math.sin(TAU * i / 6), near=(9, -16 + math.sin(TAU * i / 6 + 1)),
                       far=(13, -18 + math.sin(TAU * i / 6 + 2)), claw=0.9 + 0.12 * math.sin(TAU * i / 6)) for i in range(6)]}
    c["move"] = [dict(t=i / 8, lean=4, trail=6 + 1.6 * math.sin(TAU * i / 8), lift=5.6 + 1.6 * math.sin(TAU * i / 8), nod=1,
                      near=(13 + math.sin(TAU * i / 8), -18 + 1.4 * math.sin(TAU * i / 8 + 1)), far=(17, -20 + 1.4 * math.sin(TAU * i / 8 + 2.4)))
                 for i in range(8)]
    c["attack"] = [
        dict(t=0.0, lean=-1, dx=-2, near=(3, -21), far=(9, -22), eye="rage", claw=1.1),
        dict(t=0.1, lean=-3, dx=-5, near=(-12, -30), far=(12, -32), eye="rage", claw=1.4, lift=7),
        dict(t=0.2, lean=-3.6, dx=-6, near=(-15, -33), far=(12, -35), eye="rage", claw=1.5, lift=8),
        dict(t=0.35, lean=5, dx=3, near=(11, -31), far=(16, -28), eye="rage", claw=1.5, trail=7, lift=6, slash=(-100, -10)),
        dict(t=0.5, lean=7, dx=7, near=(17, -13), far=(19, -18), eye="rage", claw=1.4, trail=10, lift=4, nod=2, slash=(-75, 65)),
        dict(t=0.6, lean=6, dx=8, near=(12, -7), far=(17, -10), eye="rage", claw=1.2, trail=8, lift=4, nod=2.4, slash=(10, 85)),
        dict(t=0.75, lean=3, dx=5, near=(8, -10), far=(14, -14), claw=1.0, trail=3, lift=4.4, nod=1),
        dict(t=0.9, lean=1, dx=2, near=(9, -14), far=(13, -17), lift=5)]
    c["hurt"] = [
        dict(t=0.0, dx=-4, lean=-5, near=(6, -27), far=(12, -27), eye="hurt", claw=1.5, flash=0.7, lift=7, nod=-1),
        dict(t=0.3, dx=-6, lean=-6, near=(4, -24), far=(10, -25), eye="hurt", claw=1.4, trail=-5, lift=7, dissolve=0.16),
        dict(t=0.6, dx=-4, lean=-2, near=(6, -18), far=(11, -20), eye="hurt", trail=-3, lift=6),
        dict(t=0.85, dx=-1, near=(8, -16), far=(12, -18), eye="rage", lift=5)]
    c["death"] = [
        dict(t=0.0, dx=-3, lean=-5, near=(6, -29), far=(12, -29), eye="hurt", claw=1.6, flash=0.75, lift=7),
        dict(t=0.2, dx=-3, lean=-3, near=(2, -36), far=(9, -36), eye="hurt", claw=1.6, lift=8),
        dict(t=0.4, dx=-3, lean=-1, near=(1, -34), far=(8, -35), eye="hurt", claw=1.3, lift=7, dissolve=0.18),
        dict(t=0.55, dx=-3, lean=1, near=(4, -22), far=(9, -24), eye="dim", lift=5, nod=2, dissolve=0.32, souls=0),
        dict(t=0.7, dx=-3, lean=2, near=(5, -15), far=(9, -17), eye="dim", lift=3, nod=5, dissolve=0.48, souls=1),
        dict(t=0.8, dx=-3, lean=2, near=(5, -12), far=(9, -14), eye="dim", lift=2, nod=7, dissolve=0.64, souls=2),
        dict(t=0.9, dx=-3, lean=2, near=(5, -11), far=(9, -13), eye="dim", lift=1, nod=8, dissolve=0.80, souls=3),
        dict(t=1.0, dx=-3, lean=2, near=(5, -11), far=(9, -13), eye="dim", lift=1, nod=8, dissolve=0.92, souls=4)]
    return c


def wraith_render(f, p):
    if "souls" in p:
        for i in range(8):
            f.spark(-14 + i * 4, -10 - (i * 5) % 9 - p["souls"] * 5, ("#8ff4f0", "#ffffff", "#9f7ed0")[i % 3], 1.2 if i % 3 == 0 else 0.5)
    return wraith(f, p)


# ---------------------------------------------------------------- forest guardian

def guardian(f, p):
    bob, dx, lean, glow = p.get("bob", 0.0), p.get("dx", 0.0), p.get("lean", 0.0), p.get("glow", 1)
    near, far = p.get("near", (-24, -14)), p.get("far", (27, -16))
    legs = p.get("legs", ((0, 0), (0, 0)))
    nod, hx = p.get("nod", 0.0), lean * 1.3
    top = -46 + bob
    f.move(dx, 0)

    def arm(shoulder, fist, ramp, bend, bias):
        joint = knee(shoulder, fist, 17, 16, bend)
        f.mass(chain((*shoulder, 6.4), (*joint, 5.6), (*fist, 6.6)), ramp, bias, grain=0.16, streak=(0.7, 0.2))
        x, y = fist
        f.mass([ell(x, y, 8.6, 7.6)], ramp, bias + 0.02, grain=0.14)
        for i in range(3):
            f.mass(chain((x - 4 + i * 4.4, y + 2.4, 2.8), (x - 4.6 + i * 5, y + 7.4, 1.9)), ramp, bias + 0.04)
        if ramp is BARK:
            f.mass([ell(joint[0], joint[1] - 3.2, 5.6, 3.2), ell(joint[0] - 3, joint[1] - 1, 2, 3.4)], MOSS, 0.02)

    def limb(side, foot, ramp, bias):
        x = side * 11 + foot[0]
        f.mass(chain((side * 9 + lean * 0.3, -22 + bob, 8.4), (x, -7 + foot[1], 7.6)), ramp, bias, grain=0.16, streak=(0.7, 0.2))
        f.mass([ell(x, -4 + foot[1], 9, 4.2)], ramp, bias)
        for k in (-7, -1, 5):
            f.mass(chain((x + k, -4 + foot[1], 2.8), (x + k * 1.35 + 1, -1.4 + foot[1], 1.5)), ramp, bias + 0.05)

    arm((21 + lean, top - 1), far, BARK_FAR, -1, -0.02)
    limb(1, legs[1], BARK_FAR, 0.0)
    limb(-1, legs[0], BARK, -0.03)
    f.mass([ell(lean, top, 22, 15.5), ell(lean * 0.6, top + 15, 16, 12), ell(lean * 0.3, min(-21 + bob, -8), 14, 8)], BARK, grain=0.20, streak=(0.6, 0.12))
    # Grown-in ribs of root, and the green heart between them.
    cx, cy = lean * 0.8 + 3, top + 11
    f.mass([ell(cx, cy, 6.6, 7.6)], Ramp("#1a1420", "#1a1420", "#221a26", "#30232b"), -0.2)
    heart = {0: ("#27352e", "#33483a", "#3f5a44"), 1: ("#2f9a4a", "#8be04e", "#eaffa0"), 2: ("#58c848", "#d4ff6a", "#ffffff"), 3: ("#e0762a", "#ffc84a", "#fffbe0")}[glow]
    f.mass([ell(cx, cy, 4.6, 5.4)], Ramp("#1a1420", *heart), 0.12, contour=0)
    for k in (-1, 1):
        f.mass(chain((cx + k * 9, cy - 8, 1.9), (cx + k * 3.6, cy - 1.5, 1.4), (cx + k * 6, cy + 9, 1.8)), BARK, 0.1)
    for sx, sy, length in ((-12, 9, 9), (-7, 17, 8), (13, 8, 8), (15, 15, 6), (-15, 1, 6)):
        f.line([(lean + sx, top + sy), (lean * 0.8 + sx + 1, top + sy + length)], "#30232b")
    # Moss mantle.
    f.mass([ell(lean - 1, top - 10, 21, 7.6), ell(lean - 19, top - 6, 10.5, 8.8), ell(lean + 20, top - 6, 9.2, 8)], MOSS, 0.0, grain=0.22, streak=(0.9, 0.9))
    sway = p.get("sway", 0.0)
    for i, x in enumerate((-26, -21, -15, -9, 13, 19, 25)):
        drop = (6, 10, 7, 4, 4, 8, 6)[i]
        f.mass(chain((lean + x, top - 3, 2.4), (lean + x + sway, top - 1 + drop, 0.8)), MOSS, -0.06 + 0.06 * (i % 2), contour=0)
    for fx, fy, col in ((-22, -12, "#f4f0ff"), (-13, -14, "#ffd35a"), (19, -12, "#f4f0ff"), (24, -7, "#ffd35a")):
        f.dot(lean + fx, top + fy, col, 2, 2)
        f.dot(lean + fx, top + fy + 1, "#e08aa8", 1, 1)
    # Antlers behind the skull.
    x, y = hx + 5, top - 15 + nod
    for k in (-1, 1):
        ramp = BARK if k < 0 else BARK_FAR
        f.mass(chain((x + k * 4, y - 5, 2.4), (x + k * 11, y - 12, 2.1), (x + k * 15, y - 20, 1.7), (x + k * 13, y - 28, 0.8)), ramp, 0.12)
        f.mass(chain((x + k * 10, y - 11, 1.7), (x + k * 19, y - 13, 1.4), (x + k * 24, y - 19, 0.7)), ramp, 0.12, contour=0)
        f.mass(chain((x + k * 14.5, y - 19, 1.5), (x + k * 20, y - 25, 0.7)), ramp, 0.12, contour=0)
        f.mass(chain((x + k * 9, y - 10, 1.5), (x + k * 6, y - 18, 0.7)), ramp, 0.12, contour=0)
        for lx, ly in ((14, -27), (22, -17), (19, -24), (6.6, -17)):
            if p.get("leaves", True):
                f.mass([ell(x + k * lx + 1, y + ly, 2.7, 1.8, -30 * k)], MOSS, 0.12)
    # Stag skull, turned three quarters.
    f.mass([ell(x - 0.5, y, 9.4, 7.6), *chain((x + 1.6, y + 4, 6.2), (x + 3.8, y + 13, 4.4))], SKULL, 0.0)
    f.poly([(x - 1.6, y - 7), (x + 1.2, y - 2.4), (x + 3.6, y - 7)], SKULL, 2)
    f.recolor([ell(x + 4, y + 16, 5, 2.4)], SKULL, SKULL, -1)
    f.dot(x + 1.6, y + 12, "#4a3438", 2, 3)
    f.dot(x + 5, y + 12, "#4a3438", 2, 3)
    f.line([(x + 1.6, y + 3), (x + 2.6, y + 9)], "#fffbe2")
    f.line([(x - 7, y - 3), (x - 5.4, y - 5.4), (x - 5.6, y - 6.6)], "#77604f")
    socket = Ramp("#1a1420", "#1a1420", "#1a1420")
    for ex, r in ((-4.6, 3.1), (5.6, 2.7)):
        f.mass([ell(x + ex, y + 1.4, r, 3.1)], socket, contour=0)
        if glow:
            f.dot(x + ex - 1.5, y + 0.2, heart[1], 3, 3)
            f.dot(x + ex - 0.5, y + 0.8, heart[2], 1, 1)
    if glow == 3:
        f.line([(x - 8, y - 3), (x - 2, y - 0.2)], "#33262e")
        f.line([(x + 3, y - 0.4), (x + 8, y - 3)], "#33262e")
    if p.get("roar"):
        r = p["roar"]
        f.mass([ell(x + 3.6, y + 16 + r, 3.6, 2 + r * 1.6)], Ramp("#1a1420", "#1a1420", "#4c1526"), -0.1, contour=0)
        f.mass(chain((x + 1.4, y + 18.4 + r * 3, 1.7), (x + 5.6, y + 18.6 + r * 3, 1.7)), SKULL, 0.0)
    arm((-22 + lean, top), near, BARK, 1, 0.02)
    f.mass([ell(lean - 22, top - 6, 9.6, 6.6)], MOSS, 0.04, contour=1, grain=0.2, streak=(0.9, 0.9))
    f.dot(lean - 25, top - 11, "#f4f0ff", 2, 2)
    fx = p.get("fx", "")
    if fx.startswith("slam"):
        _slam(f, int(fx[-1]), dx + 24)
    if fx == "charge":
        for i in range(8):
            a = TAU * i / 8
            f.spark(dx + cx + math.cos(a) * 12, cy + math.sin(a) * 12, "#ffc84a", 0.9)
            f.spark(dx + cx + math.cos(a) * 9, cy + math.sin(a) * 9, "#fffbe0", 0.5)
    if fx.startswith("bloom"):
        n = int(fx[-1])
        for i in range(12):
            y0 = -8 - (i * 11) % 34 - n * 8
            f.spark(-30 + i * 5.4 + math.sin(i + n) * 3, y0, ("#eaffa0", "#8be04e", "#f4f0ff")[i % 3], 1.3 if i % 3 == 0 else 0.6)
    if fx.startswith("chips"):
        n = int(fx[-1])
        for i in range(7):
            a = math.pi * (1.1 + i * 0.13)
            f.spark(6 + math.cos(a) * (16 + n * 9), -44 + math.sin(a) * (14 + n * 7) + n * n * 4, ("#8e6d4f", "#7bb04c", "#4b3634")[i % 3], 1.6 - n * 0.3)
    return f.image(p.get("flash", 0), p.get("dissolve", 0))


def _slam(f, stage, x):
    """Roots burst through the ground where both fists land."""
    rise = (13, 27, 16)[stage]
    f.move(0, 0)
    for i, (rx, k, h) in enumerate(((-29, -0.35, 0.6), (-1, 0.1, 0.8), (21, 0.12, 1.0), (31, 0.3, 0.8), (39, 0.45, 0.5))):
        hgt = rise * h
        f.mass(chain((x + rx, 0, 3.4), (x + rx + k * hgt * 0.5, -hgt * 0.55, 2.2), (x + rx + k * hgt * 1.3, -hgt, 0.6)), BARK, 0.14)
        if stage:
            f.mass([ell(x + rx + k * hgt * 0.5 - 2, -hgt * 0.5, 2.2, 1.4, 20)], MOSS, 0.1)
    for i in range(10):
        side = -1 if i % 2 else 1
        d = 6 + i * 1.9 + stage * 4
        r = 3.4 - stage * 0.8 - i * 0.12
        if r > 0.5:
            f.spark(x + side * d, -r - (i % 3) * 2.2 - stage * 2, ("#d9cfae", "#b3a27f", "#8a7760")[i % 3], r)
    if stage == 0:
        for a in range(-160, -10, 25):
            r = math.radians(a)
            for d in (15, 17, 19):
                f.spark(x + math.cos(r) * d * 1.2, -3 + math.sin(r) * d, "#fffbe0" if d < 18 else "#ffc84a", 0.8)


def guardian_clips():
    s = lambda i, n, ph=0.0: math.sin(TAU * i / n + ph)
    c = {"idle": [dict(bob=0.9 + 0.9 * s(i, 6), near=(-26, -15 + s(i, 6, 0.8)), far=(29, -17 + s(i, 6, 0.8)), nod=0.7 * s(i, 6, -0.8),
                       sway=1.2 * s(i, 6), glow=2 if i in (1, 2) else 1) for i in range(6)]}
    c["move"] = []
    for i in range(8):
        a, b = stride(i / 8, 6, 6), stride(i / 8 + 0.5, 6, 6)
        c["move"].append(dict(legs=(a, b), bob=1.2 - 1.8 * abs(s(i, 8, 0.6)), lean=2 + 1.8 * s(i, 8), near=(-24 - 6 * math.cos(TAU * i / 8), -16 - 2 * abs(s(i, 8))),
                              far=(29 + 6 * math.cos(TAU * i / 8), -18), nod=s(i, 8, 1), sway=-2 * s(i, 8)))
    c["attack"] = [
        dict(bob=2, lean=-1, near=(-27, -20), far=(28, -22), nod=1, glow=2),
        dict(bob=1, lean=-3, near=(-31, -40), far=(29, -42), glow=3, roar=0.4, sway=-1),
        dict(bob=-1, lean=-5, near=(-29, -70), far=(23, -72), glow=3, roar=1.0, nod=-2, fx="charge"),
        dict(bob=-2, lean=-6, near=(-25, -76), far=(20, -77), glow=3, roar=1.2, nod=-3, sway=-2, fx="charge"),
        dict(bob=1, lean=5, dx=2, near=(6, -58), far=(33, -56), glow=3, roar=1.2, nod=1, sway=-4),
        dict(bob=8, lean=8, dx=4, near=(12, -9), far=(34, -11), glow=3, roar=0.6, nod=5, sway=3, fx="slam0"),
        dict(bob=8.6, lean=8, dx=4, near=(12, -8), far=(34, -10), glow=3, nod=6, sway=2, fx="slam1"),
        dict(bob=7, lean=7, dx=3, near=(10, -9), far=(33, -11), glow=2, nod=5, fx="slam2"),
        dict(bob=4, lean=3, dx=1, near=(-10, -14), far=(31, -15), nod=3),
        dict(bob=2, lean=1, near=(-22, -15), far=(29, -16), nod=1)]
    c["hurt"] = [
        dict(flash=0.7, dx=-2, lean=-6, near=(-32, -24), far=(22, -30), nod=-2, glow=3, roar=1, fx="chips0"),
        dict(dx=-4, lean=-7, bob=2, near=(-33, -22), far=(20, -28), nod=0, glow=3, roar=0.8, sway=3, fx="chips1"),
        dict(dx=-3, lean=-3, bob=3, near=(-29, -17), far=(25, -21), nod=3, glow=1, sway=-2, fx="chips2"),
        dict(dx=-1, lean=-1, bob=1.6, near=(-27, -15), far=(28, -18), nod=1)]
    end = dict(bob=19, lean=5, near=(-22, -8), far=(30, -8), nod=16, glow=0, legs=((-5, 0), (5, 0)))
    c["death"] = [
        dict(flash=0.75, dx=-2, lean=-7, near=(-32, -30), far=(21, -34), nod=-3, glow=3, roar=1.2, fx="chips0"),
        dict(dx=-2, lean=-5, bob=3, near=(-20, -36), far=(18, -36), nod=2, glow=3, roar=1, fx="chips1"),
        dict(dx=-1, lean=1, bob=7, near=(-26, -10), far=(30, -10), nod=5, glow=2, legs=((-2, 0), (2, 0))),
        dict(dx=-1, lean=3, bob=12, near=(-24, -8), far=(32, -8), nod=8, glow=1, legs=((-4, 0), (4, 0))),
        dict(end, bob=17, nod=13, glow=0),
        dict(end, fx="bloom0"), dict(end, fx="bloom1"),
        dict(end, dissolve=0.34, fx="bloom1"), dict(end, dissolve=0.60, fx="bloom2"), dict(end, dissolve=0.84, fx="bloom3")]
    return c


# ---------------------------------------------------------------- sheets

# hit: frame index (from 0) whose start deals damage. body and reach boxes are x, y, w, h from the feet anchor.
FPS = {"idle": 7, "move": 12, "attack": 12, "hurt": 12, "death": 10}
ENEMIES = {
    "slime": dict(title="Слизень", cell=(80, 64), anchor=(38, 54), render=slime, clips=slime_clips, hit=5,
                  body=(-13, -22, 26, 22), reach=(4, -20, 26, 20), shadow=(12, 3), fps={"move": 11}),
    "wolf": dict(title="Волк", cell=(80, 64), anchor=(38, 54), render=beast(wolf), clips=wolf_clips, hit=4,
                 body=(-14, -24, 32, 24), reach=(14, -26, 24, 22), shadow=(17, 4), fps={"move": 14, "attack": 13}),
    "boar": dict(title="Кабан", cell=(80, 64), anchor=(38, 54), render=beast(boar), clips=boar_clips, hit=5,
                 body=(-17, -25, 38, 25), reach=(14, -28, 24, 26), shadow=(18, 4), fps={"move": 12}),
    "wraith": dict(title="Призрак", cell=(80, 64), anchor=(38, 58), render=wraith_render, clips=wraith_clips, hit=4,
                   body=(-10, -40, 22, 36), reach=(6, -38, 30, 36), shadow=(10, 3), fps={"move": 10, "attack": 13}),
    "boss": dict(title="Лесной страж", cell=(144, 128), anchor=(66, 116), render=guardian, clips=guardian_clips, hit=5,
                 body=(-28, -70, 58, 70), reach=(0, -34, 60, 38), shadow=(36, 7), fps={"idle": 5, "move": 8, "attack": 10, "death": 8}),
}
ORDER = ("idle", "move", "attack", "hurt", "death")


def shadow(w, h, anchor, rx, ry):
    img = Image.new("RGBA", (w, h))
    for y in range(h):
        for x in range(w):
            d = ((x + 0.5 - anchor[0]) / rx) ** 2 + ((y + 0.5 - anchor[1]) / ry) ** 2
            if d <= 1:
                img.putpixel((x, y), (18, 20, 38, 105 if d < 0.62 else 64))
    return img


def build(kind):
    spec = ENEMIES[kind]
    w, h = spec["cell"]
    clips = spec["clips"]()
    columns = max(len(clips[name]) for name in ORDER)
    sheet = Image.new("RGBA", (w * columns, h * (len(ORDER) + 1)))
    meta = {"name": kind, "title": spec["title"], "image": f"{kind}.png", "cell": [w, h], "anchor": list(spec["anchor"]),
            "scale": 2, "faces": "right", "columns": columns, "body": list(spec["body"]), "animations": {}}
    frames = {}
    for row, name in enumerate(ORDER):
        frames[name] = [spec["render"](Figure(w, h, spec["anchor"]), pose) for pose in clips[name]]
        for i, frame in enumerate(frames[name]):
            sheet.paste(frame, (i * w, row * h))
        clip = {"row": row, "frames": len(frames[name]), "fps": spec["fps"].get(name, FPS[name]), "loop": name in ("idle", "move")}
        if name == "attack":
            clip.update(hit_frame=spec["hit"], reach=list(spec["reach"]))
        meta["animations"][name] = clip
    sheet.paste(shadow(w, h, spec["anchor"], *spec["shadow"]), (0, len(ORDER) * h))
    meta["shadow"] = {"row": len(ORDER), "column": 0}
    return sheet, meta, frames


def check(kind, sheet, meta, frames):
    w, h = meta["cell"]
    assert sheet.size == (w * meta["columns"], h * 6)
    for name, images in frames.items():
        assert len({image.tobytes() for image in images}) == len(images), f"{kind}/{name}: repeated frame"
        for i, image in enumerate(images):
            box = image.getchannel("A").getbbox()
            assert box, f"{kind}/{name}/{i}: empty"
            assert box[0] > 0 and box[1] > 0 and box[2] < w and box[3] < h, f"{kind}/{name}/{i}: touches the cell edge {box}"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for kind in ENEMIES:
        sheet, meta, frames = build(kind)
        check(kind, sheet, meta, frames)
        text = json.dumps(meta, ensure_ascii=False, indent=1) + "\n"
        png, data = OUT / f"{kind}.png", OUT / f"{kind}.json"
        if "--check" in sys.argv:
            assert list(Image.open(png).convert("RGBA").getdata()) == list(sheet.getdata()), f"{png} is stale"
            assert data.read_text(encoding="utf-8") == text, f"{data} is stale"
        else:
            sheet.save(png, optimize=True)
            data.write_text(text, encoding="utf-8")
        print(kind, sheet.size, sum(map(len, frames.values())), "frames")


if __name__ == "__main__":
    main()
