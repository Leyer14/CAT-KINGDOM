#!/usr/bin/env python3
"""Build the resident atlases, portraits and props from the original source art.

From godot/: python villagers/art/tools/villager_art.py [--check]
Requires only Pillow. Reduction takes the dominant palette entry under each
target pixel: colours are never averaged, so edges stay hard and alpha binary.
--check rebuilds in memory and compares the committed PNGs and manifest.
"""
import hashlib
import json
import math
import sys
from collections import Counter
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CELL, COLUMNS, ANCHOR = 64, 8, (32, 56)
DIRECTIONS = ["down", "left", "right", "up"]
# Standing height in pixels. Work poses keep the same scale.
RESIDENTS = {
    "borey": {"name": "Борей", "role": "blacksmith", "height": 47, "foot_rows": 5},
    "leya": {"name": "Лея", "role": "herbalist", "height": 46, "foot_rows": 4},
    "sova": {"name": "Сова", "role": "tower_keeper", "height": 50, "foot_rows": 5},
}
WORK = {
    "borey": ["raise_hammer", "strike_sparks", "recoil"],
    "leya": ["pick_herb", "lift_sprig", "stow_in_satchel"],
    "sova": ["ready_telescope", "observe", "raise_lantern"],
}
PROPS = ["hammer", "anvil", "herb_bundle", "satchel", "mortar", "lantern", "telescope", "star_chart"]
COLORS = {"sprite": 48, "portrait": 64, "props": 56}


def binary(image):
    image = image.convert("RGBA")
    image.putalpha(image.getchannel("A").point(lambda a: 255 if a >= 128 else 0))
    return image


def navy(image):
    """Shift the elder's slate coat to navy; fur, brass and leather stay put."""
    out = image.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a and b >= r + 5 and b >= g and r < 120:
                px[x, y] = (r * 58 // 100, g * 74 // 100, min(255, b * 128 // 100), a)
    return out


def amber_eyes(image):
    """Match the portrait's irises to the amber eyes of the world sprite."""
    out = image.copy()
    px = out.load()
    for box in ((390, 270, 455, 312), (525, 240, 595, 292)):
        for y in range(box[1], box[3]):
            for x in range(box[0], box[2]):
                r, g, b, a = px[x, y]
                if b > r + 25 and b > g + 10:
                    px[x, y] = (min(255, b * 105 // 100), b * 70 // 100, b * 20 // 100, a)
    return out


def indexed(image, colors):
    """One shared palette per sheet, without dithering. Transparent is index -1."""
    # Square-root weighting keeps small accents (lavender, irises, embers) in the palette.
    bins = Counter(tuple(v // 6 * 6 + 3 for v in p[:3]) for p in image.get_flattened_data() if p[3])
    opaque = [color for color, count in sorted(bins.items()) for _ in range(math.isqrt(count) + 1)]
    strip = Image.new("RGB", (len(opaque), 1))
    strip.putdata(opaque)
    palette = strip.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, kmeans=4)
    raw = palette.getpalette()
    table = [tuple(min(v, 255) for v in raw[i * 3:i * 3 + 3]) for i in range(len(raw) // 3)]
    alpha = image.getchannel("A").tobytes()
    index = image.convert("RGB").quantize(palette=palette, dither=Image.Dither.NONE).tobytes()
    return [i if a else -1 for i, a in zip(index, alpha)], table


def reduce_box(data, stride, table, box, size, outline):
    """Dominant-colour reduction. `outline` keeps thin dark contours intact."""
    left, top, right, bottom = box
    out = Image.new("RGBA", size)
    dark = {i for i, c in enumerate(table) if sum(c) < 165}
    for y in range(size[1]):
        y0 = top + (bottom - top) * y // size[1]
        y1 = max(y0 + 1, top + (bottom - top) * (y + 1) // size[1])
        for x in range(size[0]):
            x0 = left + (right - left) * x // size[0]
            x1 = max(x0 + 1, left + (right - left) * (x + 1) // size[0])
            seen = Counter()
            for sy in range(y0, y1):
                seen.update(data[sy * stride + x0:sy * stride + x1])
            total = (y1 - y0) * (x1 - x0)
            if seen.pop(-1, 0) * 2 > total:
                continue
            darkness = Counter({i: n for i, n in seen.items() if i in dark})
            pick = darkness if darkness.total() >= total * outline else seen
            out.putpixel((x, y), (*table[pick.most_common(1)[0][0]], 255))
    return out


def gap(alpha, box, target, reach):
    """Middle of the widest empty column run near an expected cell border."""
    strip = alpha.crop((target - reach, box[1], target + reach, box[3]))
    columns = [strip.crop((x, 0, x + 1, strip.height)).getbbox() is None for x in range(strip.width)]
    best, start = (0, 0), None
    for x, empty in enumerate([*columns, False]):
        if empty and start is None:
            start = x
        elif not empty and start is not None:
            best, start = max(best, (x - start, start)), None
    assert best[0] > 3, ("source sprites touch", box, target)
    return target - reach + best[1] + best[0] // 2


def despeckle(image):
    """Drop fragments under three connected pixels."""
    px, visited = image.load(), set()
    for y in range(image.height):
        for x in range(image.width):
            if (x, y) in visited or not px[x, y][3]:
                continue
            stack, group = [(x, y)], []
            visited.add((x, y))
            while stack:
                cx, cy = stack.pop()
                group.append((cx, cy))
                for nx in range(max(0, cx - 1), min(image.width, cx + 2)):
                    for ny in range(max(0, cy - 1), min(image.height, cy + 2)):
                        if (nx, ny) not in visited and px[nx, ny][3]:
                            visited.add((nx, ny))
                            stack.append((nx, ny))
            if len(group) < 3:
                for point in group:
                    px[point] = (0, 0, 0, 0)
    return image


def center(image, top, bottom):
    box = image.crop((0, top, image.width, bottom)).getbbox()
    return (box[0] + box[2]) / 2


def align(idle, idle_x, frame, walking):
    """Horizontal registration on head (walk) or legs (work), not on the bbox."""
    band = (0, 20) if walking else (13, 0)
    def pixels(image):
        # Coordinates are measured up from the feet for legs, down for heads.
        height = image.height
        result = {}
        for y in range(band[0], band[1]) if walking else range(1, band[0]):
            row = y if walking else height - y
            for x in range(image.width):
                color = image.getpixel((x, row))
                if color[3]:
                    result[x, y] = color
        return result
    a, b = pixels(idle), pixels(frame)
    def score(offset):
        return sum(1 + 2 * (a.get((x + offset, y)) == color)
                   for (x, y), color in b.items() if (x + offset, y) in a)
    offset = max(range(-32, 33), key=lambda value: (score(value), -abs(value)))
    return idle_x - offset


def step(idle, cell, column, rows):
    """Front/back walk: alternate the two planted feet from the idle pose.

    The source walk keeps its swinging body, arms, coat and tail; only the feet
    are replaced, so left and right contacts read clearly at game scale.
    """
    top = CELL - 8 - rows
    left, _, right, _ = idle.crop((0, 54, CELL, 56)).getbbox()
    middle = (left + right) // 2
    out = Image.new("RGBA", (CELL, CELL))
    for box, lifted in (((left, top, middle, 56), column == 1), ((middle, top, right, 56), column == 3)):
        out.paste(idle.crop(box), (box[0], top - 2 * lifted))
    upper = cell.copy()
    upper.paste((0, 0, 0, 0), (left - 2, top, right + 2, 56))
    out.alpha_composite(upper)
    return out


def atlas(key):
    source = binary(Image.open(ROOT / "source" / f"{key}.webp"))
    if key == "sova":
        source = navy(source)
    data, table = indexed(source, COLORS["sprite"])
    alpha = source.getchannel("A")
    sheet = Image.new("RGBA", (CELL * COLUMNS, CELL * 4))
    for row in range(4):
        band = (0, ROWS[row], source.width, ROWS[row + 1])
        cuts = [0, *(gap(alpha, band, 192 * i, 45) for i in range(1, 8)), source.width]
        idle = idle_x = scale = None
        for column in range(COLUMNS):
            box = alpha.crop((cuts[column], band[1], cuts[column + 1], band[3])).getbbox()
            box = (box[0] + cuts[column], box[1] + band[1], box[2] + cuts[column], box[3] + band[1])
            if scale is None:
                scale = RESIDENTS[key]["height"] / (box[3] - box[1])
            size = tuple(max(1, round(v * scale)) for v in (box[2] - box[0], box[3] - box[1]))
            sprite = despeckle(reduce_box(data, source.width, table, box, size, 0.45))
            if column == 0:
                idle = sprite
                # Head for front/back; boots for profiles, whose tail and tool stick out.
                span = (0, 14) if row in (0, 3) else (sprite.height - 3, sprite.height)
                idle_x = center(sprite, *span)
                x = idle_x
            else:
                x = align(idle, idle_x, sprite, column < 5)
            left, top = round(ANCHOR[0] - x), ANCHOR[1] - sprite.height
            left = max(1, min(CELL - 1 - sprite.width, left))
            assert top >= 0, (key, row, column, sprite.size)
            cell = Image.new("RGBA", (CELL, CELL))
            cell.paste(sprite, (left, top))
            if column == 0:
                standing = cell
            elif column < 5 and row in (0, 3):
                cell = step(standing, cell, column, RESIDENTS[key]["foot_rows"])
            sheet.paste(cell, (column * CELL, row * CELL))
    return sheet


ROWS = [0, 214, 428, 645, 864]


def portrait(key):
    source = binary(Image.open(ROOT / "source" / f"{key}_portrait.webp"))
    if key == "sova":
        source = amber_eyes(source)
    data, table = indexed(source, COLORS["portrait"])
    return reduce_box(data, source.width, table, (0, 0, *source.size), (128, 128), 0.5)


def props():
    source = binary(Image.open(ROOT / "source/props.webp"))
    data, table = indexed(source, COLORS["props"])
    alpha = source.getchannel("A")
    sheet = Image.new("RGBA", (256, 32))
    w, h = source.width // 4, source.height // 2
    for i in range(8):
        origin = (i % 4 * w, i // 4 * h)
        box = alpha.crop((*origin, origin[0] + w, origin[1] + h)).getbbox()
        box = (box[0] + origin[0], box[1] + origin[1], box[2] + origin[0], box[3] + origin[1])
        factor = 30 / max(box[2] - box[0], box[3] - box[1])
        size = (round((box[2] - box[0]) * factor), round((box[3] - box[1]) * factor))
        item = despeckle(reduce_box(data, source.width, table, box, size, 0.45))
        sheet.paste(item, (i * 32 + (32 - size[0]) // 2, 31 - size[1]))
    return sheet


def palette(image):
    return sorted("#%02x%02x%02x" % p[:3] for p in set(image.get_flattened_data()) if p[3])


def manifest(images):
    sources = sorted((ROOT / "source").glob("*.webp"))
    return {
        "version": 1,
        "cell": [CELL, CELL],
        "columns": COLUMNS,
        "directions": DIRECTIONS,
        "animations": {
            "idle": {"columns": [0], "loop": True},
            "walk": {"columns": [1, 2, 3, 4], "fps": 7, "loop": True},
            "work": {"columns": [5, 6, 7], "fps": 4, "loop": True},
        },
        "anchor": list(ANCHOR),
        "anchor_note": "y=56 is the ground edge; the lowest sprite pixel is on row 55.",
        "recommended_scale": 0.85,
        "sampling": "nearest, binary alpha",
        "residents": {key: {**RESIDENTS[key], "sheet": f"{key}.png", "portrait": f"{key}_portrait.png",
                            "portrait_size": [128, 128], "work_poses": WORK[key],
                            "palette": palette(images[f"{key}.png"]),
                            "portrait_palette": palette(images[f"{key}_portrait.png"])} for key in RESIDENTS},
        "props": {"sheet": "props.png", "cell": [32, 32], "order": PROPS,
                  "palette": palette(images["props.png"])},
        "provenance": {
            "origin": "Original AI-generated source art made for CAT KINGDOM with GPT Image 2.6, then "
                      "palette-reduced, registered and assembled by tools/villager_art.py. Front/back walk "
                      "feet are rigged from the idle pose; other poses come from the source sheets. The project's own "
                      "herbalist hero and Mars sprites were the style reference. No third-party asset pack used.",
            "source_sha256": {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sources},
        },
    }


def main():
    images = {"props.png": props()}
    for key in RESIDENTS:
        images[f"{key}.png"] = atlas(key)
        images[f"{key}_portrait.png"] = portrait(key)
    text = json.dumps(manifest(images), indent=2, ensure_ascii=False) + "\n"
    for name, image in images.items():
        assert set(image.getchannel("A").tobytes()) <= {0, 255}, name
    for key in RESIDENTS:
        for i in range(32):
            x, y = i % 8 * CELL, i // 8 * CELL
            box = images[f"{key}.png"].crop((x, y, x + CELL, y + CELL)).getbbox()
            assert box and box[3] == ANCHOR[1] and box[0] > 0 and box[2] < CELL, (key, i, box)
    if "--check" in sys.argv:
        for name, image in images.items():
            committed = Image.open(ROOT / name).convert("RGBA")
            assert committed.size == image.size and committed.tobytes() == image.tobytes(), name
        assert (ROOT / "manifest.json").read_text(encoding="utf-8") == text, "manifest"
        print("Resident art matches its sources")
        return
    for name, image in images.items():
        image.save(ROOT / name, optimize=True)
    (ROOT / "manifest.json").write_text(text, encoding="utf-8")
    print("Built 96 resident frames, 3 portraits and 8 props")


if __name__ == "__main__":
    main()
