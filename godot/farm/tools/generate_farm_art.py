#!/usr/bin/env python3
"""Original, deterministic CAT KINGDOM crop pixels. Pillow only; no borrowed sprites.

Five rows, four 16x16 growth stages, then one 16x16 produce icon and seed packet.
The bottom row is dry/wet tilled earth, selection, locked soil and farm sign.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import argparse
import io

BASE = Path(__file__).resolve().parents[1] / "assets"
GREEN = ("#244c35", "#397347", "#65a04b", "#9ac967", "#d2e698")
INK = "#23372f"


def leaf(draw, x, y, side=1, size=3):
    draw.line((x, y, x + side * size, y - size // 2), fill=GREEN[0])
    for i in range(1, size + 1):
        xx, yy = x + side * i, y - i // 2
        draw.line((xx, yy - (1 if i < size else 0), xx, yy), fill=GREEN[2])
        draw.point((xx, yy - 1), fill=GREEN[3])


def crop(kind, stage):
    im = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(im)
    d.line((3, 14, 12, 14), fill="#362c2680")
    if stage == 0:
        d.point((7, 13), fill="#d6b67a")
        d.line((8, 12, 8, 14), fill=GREEN[1])
        leaf(d, 8, 12, -1, 2)
        leaf(d, 8, 12, 1, 2)
        return im
    if kind == "carrot":
        for x, y in ((4, 13), (10, 13)):
            if stage == 3:
                d.line((x - 1, y - 1, x + 1, y - 1), fill="#a44e28")
                d.line((x - 1, y - 2, x + 1, y - 2), fill="#ee8e3c")
                d.point((x - 1, y - 2), fill="#ffcc72")
            for s in (-1, 0, 1):
                h = 3 + stage + (2 if s == 0 else 0)
                d.line((x, y - 3, x + s * 2, y - h), fill=GREEN[1])
                for j in range(2, h, 2):
                    leaf(d, x + s, y - j, -1 if s < 0 else 1, 2)
    elif kind == "wheat":
        for i, x in enumerate((3, 6, 9, 12)):
            top = 13 - stage * 3 + i % 2
            stem = "#ad8239" if stage == 3 else GREEN[1]
            d.line((x, 13, x, top), fill=stem)
            if stage > 1:
                for j in range(3):
                    yy = top + j * 2
                    d.point((x - 1, yy), fill="#f6d982" if stage == 3 else GREEN[3])
                    d.point((x + 1, yy + 1), fill="#caa348" if stage == 3 else GREEN[2])
                d.point((x, top - 1), fill="#fff0b0" if stage == 3 else GREEN[4])
            else:
                leaf(d, x, 11, -1, 2)
    elif kind == "cabbage":
        for x, y, r in ((4, 11, 2), (10, 11, 3), (7, 8, 3)):
            d.ellipse((x - r, y - 1, x + r, y + 2), fill=GREEN[1], outline=GREEN[0])
            d.line((x - r + 1, y, x + 1, y + 1), fill=GREEN[2])
        if stage > 1:
            d.ellipse((3, 5 if stage == 3 else 7, 12, 13), fill=GREEN[1], outline=GREEN[0])
            d.arc((4, 6, 11, 13), 115, 320, fill=GREEN[3])
            d.arc((5, 5, 12, 12), 160, 320, fill=GREEN[2])
            d.line((6, 8, 8, 6, 10, 7, 9, 10, 7, 11), fill=GREEN[4])
    elif kind == "tomato":
        d.line((8, 14, 8, 2), fill="#77553b")
        d.point((8, 2), fill="#d0a270")
        for x, y, r in ((5, 10, 3), (10, 9, 3), (7, 5, 2)):
            if stage == 1 and y < 7:
                continue
            d.ellipse((x - r, y - r + 1, x + r, y + r), fill=GREEN[0])
            leaf(d, x - 1, y, 1, r + 1)
        for x, y in ((4, 10), (10, 8), (8, 5)):
            if stage > 1:
                col = "#db5140" if stage == 3 else "#b5bd68"
                d.rectangle((x, y, x + 2, y + 2), fill="#7c342b" if stage == 3 else GREEN[1])
                d.rectangle((x, y, x + 1, y + 1), fill=col)
                d.point((x, y), fill="#ffb98b" if stage == 3 else GREEN[4])
    else:
        d.line((3, 12, 6, 10, 11, 12, 14, 10), fill=GREEN[1])
        for x, y in ((3, 10), (12, 11), (8, 7)):
            leaf(d, x, y, 1, 3)
            leaf(d, x, y, -1, 2)
        if stage > 1:
            box = (4, 8, 11, 13) if stage == 2 else (2, 5, 13, 13)
            d.ellipse(box, fill="#547b40" if stage == 2 else "#93452c")
            a, b, c, e = box
            d.ellipse((a + 1, b, c - 1, e - 1), fill="#6b994c" if stage == 2 else "#e58b39")
            d.arc((a + 2, b, c - 2, e), 110, 260, fill="#a4c26c" if stage == 2 else "#ffbd59")
            d.line((9, b + 1, 10, e - 1), fill="#476937" if stage == 2 else "#b95c2d")
            d.line((7, b, 7, b - 2, 9, b - 3), fill="#637b39")
    return im


def produce(kind):
    im = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(im)
    if kind == "carrot":
        d.polygon(((3, 13), (5, 6), (10, 8)), fill="#9d4c28")
        d.polygon(((3, 12), (5, 6), (9, 8)), fill="#e78735")
        d.line((5, 7, 4, 10), fill="#ffc36a")
        for side in (-1, 1):
            leaf(d, 8, 7, side, 4)
    elif kind == "wheat":
        for x in (5, 8, 11):
            d.line((x, 13, x - 2, 3), fill="#ac7b37")
            for y in (3, 5, 7):
                d.rectangle((x - 3, y, x - 2, y + 1), fill="#f2cd69")
                d.point((x - 1, y + 1), fill="#ffe9a0")
        d.line((5, 11, 10, 10), fill="#785c3c")
    else:
        im = crop(kind, 3)
        if kind == "tomato":
            im = Image.new("RGBA", (16, 16))
            d = ImageDraw.Draw(im)
            d.ellipse((3, 5, 13, 13), fill="#812e2c")
            d.ellipse((3, 5, 12, 12), fill="#d94d3b")
            d.arc((4, 6, 11, 11), 165, 250, fill="#ffb383")
            leaf(d, 8, 6, -1, 3)
            leaf(d, 8, 6, 1, 3)
    return im


def build():
    sheet = Image.new("RGBA", (96, 96))
    for row, name in enumerate(("carrot", "wheat", "cabbage", "tomato", "pumpkin")):
        for stage in range(4):
            sheet.alpha_composite(crop(name, stage), (stage * 16, row * 16))
        sheet.alpha_composite(produce(name), (64, row * 16))
        packet = Image.new("RGBA", (16, 16))
        d = ImageDraw.Draw(packet)
        d.rectangle((3, 2, 12, 14), fill="#74583f")
        d.rectangle((4, 2, 11, 13), fill="#d8ba7e")
        d.line((4, 3, 11, 3), fill="#f9e5ac")
        icon = produce(name).resize((8, 8), Image.Resampling.NEAREST)
        packet.alpha_composite(icon, (4, 5))
        sheet.alpha_composite(packet, (80, row * 16))
    for wet in range(2):
        tile = Image.new("RGBA", (16, 16))
        d = ImageDraw.Draw(tile)
        d.rounded_rectangle((0, 1, 15, 15), radius=2, fill="#5c4935" if wet else "#8a6042")
        for y in (3, 7, 11):
            d.line((1, y, 14, y), fill="#302f2c" if wet else "#5d4031")
            d.line((2, y + 1, 13, y + 1), fill="#71563b" if wet else "#ad7a50")
            for x in range(2 + y % 3, 14, 5):
                d.point((x, y + 2), fill="#91764b" if wet else "#c19261")
        sheet.alpha_composite(tile, (wet * 16, 80))
    d = ImageDraw.Draw(sheet)
    for x, y, dx, dy in ((32, 81, 1, 1), (47, 81, -1, 1), (32, 95, 1, -1), (47, 95, -1, -1)):
        d.line((x, y + dy * 3, x, y, x + dx * 3, y), fill="#fff0a8")
    # Woven fallow cover, rather than a floating lock or arbitrary coloured shape.
    for y in range(82, 96, 2):
        for x in range(49, 64):
            if (x + y) % 3:
                d.point((x, y), fill="#9b8456" if (x + y) % 2 else "#c4ac6f")
    d.rectangle((70, 83, 72, 95), fill="#6c4d35")
    d.rectangle((66, 80, 78, 90), fill="#463b32")
    d.rectangle((67, 81, 77, 88), fill="#ba995b")
    d.line((68, 82, 76, 82), fill="#f3d791")
    leaf(d, 72, 87, -1, 3)
    leaf(d, 72, 87, 1, 3)
    d.line((72, 87, 72, 84), fill=GREEN[0])
    # Tiny watering can for the sign / refill station.
    d.rectangle((84, 88, 92, 93), fill="#315d70")
    d.rectangle((84, 87, 91, 91), fill="#679caa")
    d.line((85, 86, 85, 84, 90, 84, 91, 86), fill="#b0d1cc")
    d.line((92, 89, 95, 86), fill="#81b3bd")
    return sheet


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    buffer = io.BytesIO()
    build().save(buffer, format="PNG")
    target = BASE / "crops.png"
    if args.check:
        assert target.read_bytes() == buffer.getvalue(), "Regenerate farm/assets/crops.png"
        print("FARM ART: deterministic atlas matches source")
    else:
        BASE.mkdir(parents=True, exist_ok=True)
        target.write_bytes(buffer.getvalue())
        print(target)


if __name__ == "__main__":
    main()
