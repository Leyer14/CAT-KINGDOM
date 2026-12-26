#!/usr/bin/env python3
"""Build pixel-perfect runtime atlases from the original generated cat artwork.

No runtime illustration or substitute geometry: cutout rig transforms retain the
original painted pixels. Run from godot/: python hero/tools/hero_art.py.
Requires Pillow. Every output has binary alpha and nearest-neighbour sampling.
"""
import hashlib
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageOps

ROOT = Path(__file__).resolve().parents[1]
CELL = 64
FRAMES = 8
IDS = ["traveller", "ranger", "herbalist", "explorer", "royal"]
DIRECTIONS = ["down", "left", "right", "up", "down_left", "down_right", "up_left", "up_right"]
STATES = {
    "idle": {"fps": 5, "loop": True},
    "walk": {"fps": 12, "loop": True},
    "dodge": {"fps": 40, "loop": False},
    "interact": {"fps": 12, "loop": False},
    "harvest": {"fps": 14, "loop": False},
    "chop": {"fps": 14, "loop": False},
    "mine": {"fps": 14, "loop": False},
    "hurt": {"fps": 32, "loop": False},
    "death": {"fps": 10, "loop": False},
    "sword": {"fps": 28, "loop": False},
    "axe": {"fps": 16, "loop": False},
    "bow": {"fps": 24, "loop": False},
    "staff": {"fps": 16, "loop": False},
    "run": {"fps": 16, "loop": True},
}
N = Image.Resampling.NEAREST


def binary(image):
    image = image.convert("RGBA")
    image.putalpha(image.getchannel("A").point(lambda x: 255 if x >= 128 else 0))
    return image


def source_sprites(source):
    width, height = source.size
    result = {}
    for c, key in enumerate(IDS):
        result[key] = []
        for r in range(4):
            tile = binary(source.crop((
                round(c * width / 5), round(r * height / 4),
                round((c + 1) * width / 5), round((r + 1) * height / 4),
            )))
            tile = tile.crop(tile.getbbox())
            target_h = 48 if key == "royal" else 46
            target_w = round(tile.width * target_h / tile.height)
            tile = tile.resize((target_w, target_h), N)
            # A restrained palette removes generative sub-pixel colour noise.
            alpha = tile.getchannel("A")
            tile = tile.convert("RGB").quantize(colors=28).convert("RGBA")
            tile.putalpha(alpha)
            normalized = Image.new("RGBA", (CELL, CELL))
            normalized.alpha_composite(tile, ((CELL - target_w) // 2, 52 - target_h))
            result[key].append(normalized)
    # Preserve the four original paintings exactly. The four new views have
    # their own three-quarter head, shoulder, pack and foot pixel positions.
    for key in IDS:
        cardinal = result[key]
        cardinal.extend([
            three_quarter(cardinal[0], cardinal[1], False, -1),
            three_quarter(cardinal[0], cardinal[2], False, 1),
            three_quarter(cardinal[3], cardinal[1], True, -1),
            three_quarter(cardinal[3], cardinal[2], True, 1),
        ])
    return result


def three_quarter(front_or_back, profile, back, side):
    """Pixel-cluster projection of the existing character, not a rotated view.

    Compress the far cheek/ear and shoulder independently; shift the muzzle
    toward the near cheek and lower the near boot. The source's asymmetrical
    coat markings, backpack and costume remain specific to each appearance.
    Back views retain the back painting (no pasted-on face). Every output pixel
    comes from the character's own palette, on the native 64px grid.
    """
    out = Image.new("RGBA", (CELL, CELL))
    # Cylindrical head projection: the muzzle sits in front of the head, ears
    # and outer cheeks recede. Per-row spans avoid scaling empty margins.
    for y in range(0, 30):
        row = front_or_back.crop((0, y, CELL, y + 1))
        bbox = row.getbbox()
        if not bbox:
            continue
        left, _, right, _ = bbox
        center = (left + right - 1) / 2
        radius = max(1, (right - left) / 2)
        for x in range(left, right):
            color = front_or_back.getpixel((x, y))
            if not color[3]:
                continue
            u = (x - center) / radius
            # Facial centre projects farther than the outline. A rear skull
            # turns the other way, exposing the near side of its head.
            depth = (1 - u * u) ** 0.5
            shift = (2.8 if not back else -1.6) * depth
            near = (x - center) * side > 0
            dx = round(32 + (x - 32) * (0.88 if near else 0.73) + side * shift)
            dy = y + (1 if near and y < 16 else 0)
            out.putpixel((dx, dy), color)
    # The three-quarter torso exposes a near-side profile strip (satchel,
    # cloak hem or bag) while retaining the correct front/back chest panel.
    body = front_or_back.crop((0, 30, CELL, 47))
    body = body.resize((56, 17), N)
    out.alpha_composite(body, (4 - side, 30))
    strip = profile.crop((0 if side > 0 else 40, 33,
                          24 if side > 0 else CELL, 46))
    strip = strip.resize((12, 13), N)
    out.alpha_composite(strip, (17 if side > 0 else 35, 33))
    # Separate far and near legs: diagonal idle already has depth, not two
    # identical straight-on feet under an otherwise changed head.
    for left, right, near in [(0, 32, side < 0), (32, CELL, side > 0)]:
        foot = front_or_back.crop((left, 47, right, CELL))
        out.alpha_composite(foot, (left - side, 48 if near else 46))
    return binary(out)


def cutout(image, box):
    """Crop to a full-cell layer so all rig coordinates share the same origin."""
    layer = Image.new("RGBA", (CELL, CELL))
    layer.paste(image.crop(box), box)
    return layer


def place(canvas, layer, dx=0, dy=0, angle=0, sx=1.0, sy=1.0, pivot=(32, 39)):
    # Pivoted nearest-neighbour affine transform, always snapped to pixel grid.
    a = math.radians(angle)
    cosine, sine = math.cos(a), math.sin(a)
    px, py = pivot
    matrix = (
        cosine / sx, -sine / sx,
        px - cosine / sx * (px + dx) + sine / sx * (py + dy),
        sine / sy, cosine / sy,
        py - sine / sy * (px + dx) - cosine / sy * (py + dy),
    )
    transformed = layer.transform((CELL, CELL), Image.Transform.AFFINE, matrix, N)
    canvas.alpha_composite(transformed)


def pose(base, state, direction, frame):
    """Eight authored key poses per action, with independently moving cutouts."""
    out = Image.new("RGBA", (CELL, CELL))
    t = frame / 7
    beat = math.sin(frame * math.pi / 4)
    side = -1 if "left" in direction else 1
    horizontal = direction in ("left", "right")
    if state == "run":
        return running_pose(base, direction, frame)
    body = cutout(base, (0, 28, 64, 47))
    left_arm = cutout(base, (0, 32, 26, 47))
    right_arm = cutout(base, (38, 32, 64, 47))
    body.paste((0, 0, 0, 0), (0, 32, 26, 47))
    body.paste((0, 0, 0, 0), (38, 32, 64, 47))
    head = cutout(base, (0, 0, 64, 30))
    left_foot = cutout(base, (0, 47, 32, 64))
    right_foot = cutout(base, (32, 47, 64, 64))
    head_dx = head_dy = body_dx = body_dy = lean = 0
    left_dx = left_dy = right_dx = right_dy = 0
    left_arm_angle = right_arm_angle = arm_lift = 0
    sy = 1.0
    if state == "idle":
        head_dy = -1 if frame in (2, 3, 4) else 0
        body_dy = -1 if frame in (3, 4) else 0
        head_dx = side if frame in (5, 6) else 0
    elif state == "walk":
        head_dy = -1 if frame % 4 in (1, 2) else 0
        body_dy = head_dy
        left_dy = round(beat * 2)
        right_dy = -left_dy
        left_dx = round(beat * 2) if horizontal else 0
        right_dx = -left_dx
        head_dx = round(beat) if not horizontal else 0
        left_arm_angle = round(beat * 12)
        right_arm_angle = -left_arm_angle
    elif state == "dodge":
        # Tuck, roll, uncurl: rotation does not change any source pixel colours.
        angles = [0, 25, 80, 150, 225, 300, 345, 360]
        place(out, base, 0, 4 if frame in (2, 3, 4, 5) else 0,
              side * angles[frame], sy=0.82 if frame in (0, 7) else 1,
              pivot=(32, 30))
        return out
    elif state in ("interact", "harvest"):
        reach = [0, 1, 3, 4, 4, 2, 1, 0][frame]
        body_dy = reach // 2
        head_dy = reach
        head_dx = side * reach // 2 if horizontal else 0
        lean = side * reach if horizontal else 0
        body_dx = head_dx // 2
        left_arm_angle = -reach * (9 if state == "harvest" else 6)
        right_arm_angle = reach * (4 if state == "harvest" else 6)
        arm_lift = -reach // 2
    elif state in ("chop", "mine", "sword", "axe"):
        windup = [0, -2, -4, -3, 4, 5, 2, 0][frame]
        lean = side * windup * (2 if horizontal else 1)
        body_dx = side * (max(0, windup) // 2) if horizontal else 0
        head_dx = body_dx
        head_dy = abs(windup) // 3 if windup > 0 else -1
        body_dy = head_dy
        left_dx = -1 if frame in (2, 3, 4, 5) else 0
        right_dx = 2 if frame in (3, 4, 5) else 0
        left_arm_angle = [0, -18, -44, -50, 28, 36, 14, 0][frame]
        right_arm_angle = -left_arm_angle // 2
        arm_lift = -2 if frame in (2, 3) else 0
    elif state == "bow":
        draw = [0, 1, 2, 3, 3, 1, -2, 0][frame]
        head_dx = -side * draw if horizontal else 0
        body_dx = head_dx // 2
        lean = -side * draw
        left_dx, right_dx = -1, 1
        head_dy = -1 if frame in (2, 3, 4) else 0
        left_arm_angle = -30 - draw * 5
        right_arm_angle = 15 + draw * 9
        arm_lift = -2
    elif state == "staff":
        cast = [0, 1, 3, 4, 4, 3, 1, 0][frame]
        head_dy = -min(cast, 3)
        body_dy = -cast // 2
        lean = side * (cast - 2)
        left_dx, right_dx = -1, 1
        left_arm_angle, right_arm_angle = -cast * 12, cast * 12
        arm_lift = -cast // 2
    elif state == "hurt":
        recoil = [0, 3, 4, 2, -1, 0, 0, 0][frame]
        head_dx = -side * recoil if horizontal else 0
        head_dy = -recoil // 2
        lean = -side * recoil * 2
        body_dx = head_dx // 2
        left_arm_angle, right_arm_angle = -recoil * 4, recoil * 4
    elif state == "death":
        # A real non-looping collapse with a held final silhouette, not a fade.
        angles = [0, -8, 8, 25, 55, 80, 90, 90]
        shifts = [0, 0, 1, 3, 5, 7, 9, 9]
        place(out, base, 0, shifts[frame], side * angles[frame],
              sy=1 - min(frame, 6) * 0.045, pivot=(32, 30))
        return out
    place(out, left_foot, left_dx, left_dy)
    place(out, right_foot, right_dx, right_dy)
    place(out, body, body_dx, body_dy, lean, sy=sy)
    place(out, left_arm, body_dx, body_dy + arm_lift, lean + left_arm_angle, pivot=(26, 33))
    place(out, right_arm, body_dx, body_dy + arm_lift, lean + right_arm_angle, pivot=(38, 33))
    place(out, head, head_dx, head_dy, lean * 0.4, pivot=(32, 28))
    return binary(out)


def running_pose(base, direction, frame):
    """Contact, compression, push-off and flight, twice per complete stride.

    Not a faster walk: boots extend behind the hips, knees tuck in flight,
    the torso leans, arms counter-swing and head/pack lag the push-off.
    No interpolation or subpixels enter the runtime atlas.
    """
    out = Image.new("RGBA", (CELL, CELL))
    side = -1 if "left" in direction else 1
    lateral = 1.0 if direction in ("left", "right") else (0.65 if "_" in direction else 0.0)
    bob = [0, 1, -1, -3, 0, 1, -1, -3][frame]
    stride = [-4, -2, 2, 4, 4, 2, -2, -4][frame]
    lift_left = [0, 0, -2, -4, -3, -1, 0, 0][frame]
    lift_right = [-3, -1, 0, 0, 0, 0, -2, -4][frame]
    lean = side * (8 if lateral else 2)
    head = cutout(base, (0, 0, CELL, 30))
    torso = cutout(base, (0, 30, CELL, 44))
    left_leg = cutout(base, (0, 44, 32, CELL))
    right_leg = cutout(base, (32, 44, CELL, CELL))
    left_arm = cutout(base, (0, 32, 26, 44))
    right_arm = cutout(base, (38, 32, CELL, 44))
    torso.paste((0, 0, 0, 0), (0, 32, 26, 44))
    torso.paste((0, 0, 0, 0), (38, 32, CELL, 44))
    # Arms and boots are on opposite beats. Far leg is occluded by near leg
    # during crossover; on upward views the shoulders occlude the hands.
    place(out, left_leg, round(stride * lateral), lift_left + bob,
          -stride * 2 if lateral else 0, pivot=(28, 44))
    place(out, right_leg, -round(stride * lateral), lift_right + bob,
          stride * 2 if lateral else 0, pivot=(36, 44))
    place(out, torso, side if lateral else 0, bob, lean)
    place(out, left_arm, side if lateral else 0, bob - 1,
          lean + stride * 7, pivot=(26, 33))
    place(out, right_arm, side if lateral else 0, bob - 1,
          lean - stride * 7, pivot=(38, 33))
    place(out, head, side * (2 if lateral else 0), min(bob, 0),
          lean * 0.3, pivot=(32, 28))
    return binary(out)


def make_props(source):
    result = []
    for index in range(4):
        crop = binary(source.crop((
            round(source.width * index / 4), 0,
            round(source.width * (index + 1) / 4), source.height,
        )))
        crop = crop.crop(crop.getbbox())
        factor = 27 / max(crop.size)
        crop = crop.resize((round(crop.width * factor), round(crop.height * factor)), N)
        normalized = Image.new("RGBA", (32, 32))
        normalized.alpha_composite(crop, ((32 - crop.width) // 2, (32 - crop.height) // 2))
        result.append(normalized)
    sheet = Image.new("RGBA", (128, 32))
    for i, image in enumerate(result):
        sheet.alpha_composite(image, (i * 32, 0))
    sheet.save(ROOT / "props.png")


def main():
    source_path = ROOT / "source/cats.webp"
    cats = source_sprites(Image.open(source_path))
    contact = Image.new("RGBA", (5 * 80, len(DIRECTIONS) * 72))
    for column, key in enumerate(IDS):
        atlas = Image.new("RGBA", (FRAMES * CELL, len(STATES) * len(DIRECTIONS) * CELL))
        for row, state in enumerate(STATES):
            for d, direction in enumerate(DIRECTIONS):
                for frame in range(FRAMES):
                    image = pose(cats[key][d], state, direction, frame)
                    atlas.alpha_composite(image, (frame * CELL, (row * len(DIRECTIONS) + d) * CELL))
                if state == "idle":
                    contact.alpha_composite(cats[key][d], (column * 80 + 8, d * 72 + 4))
        atlas.save(ROOT / (key + ".png"), optimize=True)
    contact.resize((1200, len(DIRECTIONS) * 216), N).save(ROOT / "appearances.png")
    make_props(Image.open(ROOT / "source/props.webp"))
    manifest = {
        "version": 2, "cell": [CELL, CELL], "frames": FRAMES,
        "directions": DIRECTIONS, "appearances": IDS, "states": STATES,
        "source_sha256": hashlib.sha256(source_path.read_bytes()).hexdigest(),
        "anchor": [32, 52], "runtime_sampling": "nearest, binary alpha",
    }
    (ROOT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"Built {len(IDS)} original hero atlases; {len(STATES)*len(DIRECTIONS)*FRAMES*len(IDS)} authored frames.")


if __name__ == "__main__":
    main()
