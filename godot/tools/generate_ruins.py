#!/usr/bin/env python3
"""Original, deterministic pixel tiles and props for CAT KINGDOM Ancient Ruins.

No downloads, resampling, vector graphics or runtime Python. --check compares
decoded RGBA pixels to the committed sheets.
"""
from __future__ import annotations
import argparse
import random
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets" / "ruins"
PALETTES = [
    ("#121f28", "#293e41", "#3c5351", "#526962", "#78877a", "#a7ad89", "#749568"),
    ("#221c25", "#42373d", "#5c4a48", "#7a6053", "#a3866d", "#d0b58a", "#b36f48"),
    ("#151d31", "#2c3750", "#414f68", "#5b6980", "#8293a4", "#b2c7c4", "#6b93a4"),
    ("#122631", "#26414a", "#365b61", "#4d7374", "#7e9c91", "#a6beb0", "#61b5a2"),
    ("#211c32", "#3b344c", "#554966", "#71607b", "#998796", "#ceb9ac", "#a98ad0"),
    ("#1b2527", "#34493f", "#4a6551", "#6c8263", "#92a07a", "#c1c29a", "#6caa70"),
]

def tiles() -> Image.Image:
    sheet = Image.new("RGBA", (256, 96))
    for theme, pal in enumerate(PALETTES):
        ink, dark, base, mid, light, glint, accent = pal
        for kind in range(16):
            rng = random.Random(1701 + theme * 137 + kind * 41)
            im = Image.new("RGBA", (16, 16), dark)
            d = ImageDraw.Draw(im)
            if kind <= 5 or kind == 15:
                d.rectangle((1, 1, 15, 15), fill=base)
                # Uneven worn limestone joints, two slabs rather than checkerboard.
                d.line((0, 0, 15, 0), fill=ink)
                d.line((0, 1, 15, 1), fill=mid)
                split = 7 if kind % 2 else 10
                d.line((split, 0, split, 15), fill=dark)
                d.line((split+1, 2, split+1, 13), fill=mid)
                for _ in range(13):
                    x, y = rng.randrange(1, 16), rng.randrange(2, 16)
                    d.point((x, y), fill=rng.choice([mid, dark, base]))
                if kind in (2, 3, 5):
                    d.line([(2, 7), (5, 8), (6, 11), (9, 13)], fill=dark)
                    d.point((5, 7), fill=light)
                if kind == 4:
                    d.rectangle((0, 4, 15, 11), fill=dark)
                    d.line((0, 4, 15, 4), fill=light)
                    d.line((0, 11, 15, 11), fill=mid)
                    d.line([(4, 8), (7, 5), (10, 8), (7, 11), (4, 8)], fill=accent)
                    d.point((7, 8), fill=glint)
                if kind == 15:
                    for _ in range(15):
                        x, y = rng.randrange(16), rng.randrange(16)
                        d.line((x, y, x+1, y), fill=rng.choice([accent, "#46664e", "#688253"]))
            elif 6 <= kind <= 9:
                d.rectangle((0, 0, 15, 15), fill="#18323e")
                for y in (2, 7, 12):
                    shift = ((kind-6)*2+y) % 8
                    d.line((shift-7, y, shift-2, y), fill="#2b5361")
                    d.line((shift+2, y+1, shift+7, y+1), fill="#39767c")
                    d.point((shift+3, y), fill="#589b9a")
                d.point(((kind*3) % 16, 5), fill="#84b7aa")
            elif kind == 10:
                d.rectangle((0, 0, 15, 15), fill=base)
                for y in (0, 8):
                    d.line((0, y, 15, y), fill=ink)
                    d.line((0, y+1, 15, y+1), fill=light if y == 0 else mid)
                    x = 5 if y else 12
                    d.line((x, y+1, x, y+7), fill=dark)
                d.line((0, 14, 15, 14), fill=dark)
                d.line((0, 15, 15, 15), fill=ink)
                for _ in range(12):
                    d.point((rng.randrange(16), rng.randrange(2, 14)), fill=rng.choice([mid, dark]))
                if theme in (0, 5):
                    d.line([(2, 0), (3, 3), (2, 5), (4, 8)], fill=accent)
                    d.point((1, 3), fill="#a0ad72")
            elif kind == 11:
                d.rectangle((0, 0, 15, 15), fill=ink)
                d.rectangle((0, 3, 15, 12), fill=mid)
                d.line((0, 3, 15, 3), fill=glint)
                d.line((0, 5, 15, 5), fill=light)
                d.line((0, 13, 15, 13), fill=dark)
                d.line((7, 5, 7, 12), fill=dark)
                d.point((1, 9), fill=base)
            elif kind in (12, 13):
                d.rectangle((0, 0, 15, 15), fill=ink)
                for _ in range(8):
                    d.point((rng.randrange(16), rng.randrange(16)), fill=dark if kind == 13 else ink)
                if kind == 13:
                    d.line((0, 0, 15, 0), fill=light)
                    d.line((0, 1, 15, 1), fill=mid)
                    d.line((0, 2, 0, 15), fill=base)
            elif kind == 14:
                d.rectangle((1, 1, 14, 14), fill=ink)
                d.rectangle((0, 0, 15, 15), outline=mid)
                for x in (3, 7, 11):
                    d.line((x, 2, x, 14), fill=light)
                    d.line((x+1, 2, x+1, 14), fill=dark)
                d.line((1, 8, 14, 8), fill=mid)
            sheet.paste(im, (kind*16, theme*16))
    return sheet

def props() -> Image.Image:
    sheet = Image.new("RGBA", (48*8, 64*3))
    ink, dark, stone, light, ivory = "#15212c", "#34434e", "#63737b", "#a4b4ae", "#e4d7ad"
    gold, gold_dark, gold_light = "#bd914f", "#765537", "#f5d389"
    teal = "#7ed9ca"
    for i in range(24):
        im = Image.new("RGBA", (48, 64))
        d = ImageDraw.Draw(im)
        rng = random.Random(i*187+171)
        # Every prop has a restrained pixel shadow at the same floor anchor.
        d.ellipse((7, 53, 41, 60), fill="#10202b80")
        if i in (0, 1, 2):  # closed, open, key coffer
            d.rectangle((10, 39, 38, 54), fill=ink)
            d.rectangle((11, 40, 37, 52), fill="#654c40")
            for x in (12, 21, 30):
                d.line((x, 42, x, 51), fill="#926b4b")
            d.rectangle((10, 34 if i != 1 else 24, 38, 43 if i != 1 else 36), fill=gold_dark)
            d.rectangle((11, 33 if i != 1 else 23, 37, 40 if i != 1 else 32), fill=gold)
            for x in (14, 31):
                d.rectangle((x, 34 if i != 1 else 24, x+2, 51), fill=gold_light)
                d.point((x+1, 49), fill=gold_dark)
            d.line((11, 33 if i != 1 else 23, 36, 33 if i != 1 else 23), fill=gold_light)
            d.rectangle((22, 40, 26, 46), fill=ink)
            d.rectangle((23, 40, 25, 43), fill=gold_light)
            if i == 1:
                d.rectangle((14, 36, 34, 40), fill=ink)
                d.line((15, 38, 31, 38), fill=gold)
            if i == 2:
                d.line((19, 27, 29, 27), fill=teal, width=2)
                d.rectangle((17, 25, 20, 29), outline=ivory)
                d.line((27, 27, 27, 30), fill=ivory)
        elif i in (3, 4, 5):  # bronze, open, sealed door
            d.rectangle((7, 8, 41, 56), fill=ink)
            d.rectangle((9, 8, 39, 54), fill=stone)
            d.rectangle((13, 10, 35, 54), fill=dark)
            for y in range(11, 55, 9):
                d.line((8, y, 12, y), fill=light)
                d.line((36, y, 40, y), fill=light)
            d.rectangle((14, 14, 34, 53), fill="#1a2731" if i == 4 else "#594334")
            if i != 4:
                for x in range(16, 35, 5):
                    d.line((x, 15, x, 52), fill=gold_dark if i == 3 else "#87749a", width=2)
                for y in (23, 43):
                    d.rectangle((14, y, 34, y+2), fill=gold)
                d.rectangle((22, 31, 27, 38), fill=ink)
                d.rectangle((23, 32, 26, 36), fill=gold_light if i == 3 else teal)
            d.rectangle((6, 53, 42, 57), fill=stone)
            d.line((7, 53, 41, 53), fill=light)
            d.line((12, 8, 36, 8), fill=gold_light)
            d.polygon([(20, 8), (24, 3), (28, 8)], fill=gold)
        elif i in (6, 7):  # animated brazier
            d.rectangle((18, 43, 30, 53), fill=dark)
            d.rectangle((14, 53, 34, 56), fill=stone)
            d.line((14, 53, 33, 53), fill=light)
            d.polygon([(14, 36), (34, 36), (30, 45), (18, 45)], fill=gold_dark)
            d.line((14, 36, 34, 36), fill=gold_light, width=2)
            dx = i-6
            d.polygon([(16, 34), (17, 26), (21, 29), (24+dx, 16), (27, 27), (31, 22+dx*3), (32, 34)], fill="#d96a47")
            d.polygon([(20, 34), (21, 27), (24, 29), (26, 23), (29, 34)], fill="#f4b965")
            d.polygon([(23, 35), (24, 29), (27, 35)], fill="#fff0b3")
            d.point((18+dx*8, 21-dx*3), fill="#f9cf78")
        elif i in (8, 9):  # carved cat guardian / moss idol
            d.rectangle((10, 53, 38, 59), fill=dark)
            d.rectangle((12, 48, 36, 55), fill=stone)
            d.line((12, 48, 35, 48), fill=light)
            d.polygon([(14, 47), (16, 31), (12, 17), (15, 7), (23, 13), (27, 13), (34, 7), (37, 19), (33, 31), (35, 47)], fill=dark)
            d.polygon([(16, 46), (18, 30), (14, 18), (16, 10), (22, 16), (29, 15), (33, 10), (34, 22), (30, 30), (32, 46)], fill=stone)
            d.line([(17, 13), (17, 23), (22, 28), (20, 43)], fill=light)
            d.rectangle((17, 21, 21, 23), fill=teal if i == 8 else gold_light)
            d.rectangle((28, 21, 31, 23), fill=teal if i == 8 else gold_light)
            d.polygon([(22, 27), (26, 27), (24, 30)], fill=ink)
            d.line((20, 33, 29, 33), fill=dark)
            d.rectangle((22, 37, 27, 42), fill=gold)
            d.point((24, 38), fill=gold_light)
            d.line((15, 46, 33, 46), fill=light)
            if i == 9:
                for _ in range(29):
                    x, y = rng.randrange(12, 25), rng.randrange(15, 54)
                    d.line((x, y, x+2, y), fill=rng.choice(["#4b735a", "#82a46d", "#acb77a"]))
        elif i in (10, 11, 12, 13):  # moon, leaf, sun, lit rune plinth
            d.rectangle((11, 47, 37, 55), fill=dark)
            d.rectangle((14, 31, 34, 49), fill=stone)
            d.rectangle((13, 29, 35, 35), fill=light)
            d.line((16, 36, 16, 47), fill=light)
            d.line((31, 36, 31, 47), fill=dark)
            d.rectangle((17, 11, 31, 28), fill=ink)
            d.rectangle((18, 10, 30, 26), fill="#456375" if i != 13 else "#4a928e")
            color = teal if i == 13 else ivory
            if i == 10 or i == 13:
                d.ellipse((20, 13, 28, 23), fill=color)
                d.ellipse((23, 11, 30, 20), fill="#456375" if i != 13 else "#4a928e")
            elif i == 11:
                d.polygon([(20, 22), (21, 16), (28, 13), (28, 19), (24, 23)], fill=color)
                d.line((21, 23, 27, 15), fill=gold_dark)
            else:
                d.rectangle((22, 16, 26, 20), fill=color)
                for a, b in [((24, 12), (24, 14)), ((24, 22), (24, 24)), ((18, 18), (20, 18)), ((28, 18), (30, 18))]:
                    d.line([a, b], fill=color)
            d.rectangle((20, 40, 28, 43), fill=gold_dark)
            d.point((24, 41), fill=color)
        elif i == 14:  # bookcase
            d.rectangle((6, 7, 42, 55), fill=ink)
            d.rectangle((8, 8, 40, 54), fill="#694d41")
            for shelf in range(3):
                y = 11+shelf*13
                d.rectangle((10, y, 38, y+10), fill="#302e36")
                for x in range(11, 38, 4):
                    h = rng.randint(6, 9)
                    c = rng.choice(["#799999", "#a17f67", "#6f775e", "#8c7896", "#bdab81"])
                    d.rectangle((x, y+10-h, x+2, y+9), fill=c)
                    d.point((x+1, y+9-h), fill=ivory)
                d.line((9, y+11, 39, y+11), fill=gold)
            d.line((8, 8, 39, 8), fill="#c19a6a")
        elif i == 15:  # shattered carved masonry / secret
            for x,y,w,h in [(8,45,13,10), (18,34,14,17), (28,46,13,8), (11,28,12,13)]:
                d.rectangle((x,y,x+w,y+h), fill=dark)
                d.rectangle((x+1,y,x+w-1,y+h-2), fill=stone)
                d.line((x+1,y,x+w-1,y), fill=light)
                d.line((x+3,y+2,x+5,y+h-4), fill=dark)
            d.line([(19, 33), (22, 37), (20, 42), (24, 49)], fill=gold_light)
            d.point((25, 40), fill=gold_light)
        elif i == 16:  # rare ore
            d.polygon([(8,54), (14,43), (28,39), (39,49), (36,56)], fill=stone)
            for x,y,h in [(15,36,18), (23,24,29), (30,32,21)]:
                d.polygon([(x,y), (x+4,y-5), (x+7,y+1), (x+5,y+h), (x,y+h)], fill="#397b88")
                d.polygon([(x+1,y), (x+4,y-4), (x+4,y+h-2), (x+1,y+h)], fill="#8ed9d0")
                d.line((x+3,y,x+3,y+8), fill="#daf1dc")
        elif i in (17, 18, 19):  # trap retracted, warning, spikes
            d.polygon([(8,43), (36,43), (42,55), (12,57)], fill=dark)
            d.line((9,43,36,43), fill=light)
            for x in (15,23,31):
                d.ellipse((x-2,46,x+3,50), fill=ink)
                if i == 18:
                    d.line((x,47,x+1,47), fill="#f1ba65", width=2)
                if i == 19:
                    d.polygon([(x-2,49), (x+1,34), (x+4,49)], fill=light)
                    d.line((x+1,37,x+1,47), fill=ivory)
        elif i == 20:  # forge lever
            d.rectangle((11,48,37,56), fill=dark)
            d.rectangle((15,40,33,50), fill=stone)
            d.ellipse((19,35,29,45), fill=gold_dark)
            d.line((24,40,32,23), fill=light, width=3)
            d.rectangle((28,20,36,25), fill="#b9694f")
            d.line((16,41,31,41), fill=light)
        elif i == 21:  # victory reliquary
            d.rectangle((9,49,39,57), fill=dark)
            d.rectangle((12,46,36,51), fill=gold)
            d.rectangle((16,33,32,46), fill=stone)
            d.rectangle((13,30,35,34), fill=gold_light)
            d.polygon([(24,10), (33,20), (24,30), (15,20)], fill="#6ca69c")
            d.polygon([(24,12), (24,27), (17,20)], fill="#c6e9c5")
            d.line((24,6,24,3), fill=ivory)
            d.point((13,14), fill=gold_light)
            d.point((36,25), fill=gold_light)
        elif i == 22:  # hanging tapestry
            d.rectangle((8,6,40,9), fill=gold)
            d.rectangle((11,10,37,45), fill="#4d3c60")
            d.polygon([(11,42), (24,54), (37,42)], fill="#4d3c60")
            d.line((13,11,13,43), fill=gold_dark)
            d.line((35,11,35,43), fill=gold_dark)
            d.polygon([(17,30), (16,19), (23,23), (31,19), (30,31), (24,37)], fill=gold)
            d.point((20,28), fill=ivory)
            d.point((27,28), fill=ivory)
            d.line((21,32,26,32), fill=dark)
        elif i == 23:  # carved column
            d.rectangle((13,15,35,20), fill=ink)
            d.rectangle((15,19,33,52), fill=stone)
            for x in (17,23,29):
                d.line((x,21,x,50), fill=light if x != 29 else dark)
            d.rectangle((11,10,37,17), fill=stone)
            d.line((11,10,36,10), fill=ivory)
            d.line((12,15,36,15), fill=light)
            d.rectangle((10,52,38,57), fill=dark)
            d.line((11,52,37,52), fill=light)
        sheet.paste(im, ((i % 8)*48, (i//8)*64))
    return sheet

def mosaics() -> Image.Image:
    """Six 96px stone inlays. Tesserae and chips are painted on a pixel grid."""
    sheet = Image.new("RGBA", (96*6, 96))
    for theme, pal in enumerate(PALETTES):
        ink, dark, base, mid, light, glint, accent = pal
        im = Image.new("RGBA", (96, 96))
        d = ImageDraw.Draw(im)
        d.ellipse((2, 2, 93, 93), fill=dark, outline=light, width=2)
        d.ellipse((7, 7, 88, 88), outline=mid, width=3)
        d.ellipse((12, 12, 83, 83), fill=base, outline=accent, width=1)
        if theme == 2:
            d.ellipse((26, 22, 68, 70), fill=light)
            d.ellipse((40, 15, 75, 56), fill=base)
            for x,y in [(25,25), (65,63), (70,37), (38,74)]:
                d.line((x-2,y,x+2,y), fill=glint)
                d.line((x,y-2,x,y+2), fill=glint)
        elif theme == 4:
            d.polygon([(26, 35), (25, 21), (41, 31), (55, 31), (70, 21),
                       (69, 39), (67, 61), (48, 76), (29, 61)], fill=mid)
            d.line([(28,25), (31,57), (48,70), (64,57)], fill=light, width=2)
            d.rectangle((33,43,41,46), fill=accent)
            d.rectangle((55,43,63,46), fill=accent)
            d.polygon([(45,54), (51,54), (48,59)], fill=glint)
            d.line((41,63,55,63), fill=dark, width=2)
        elif theme == 0:
            d.polygon([(48,17), (55,36), (77,39), (61,54), (65,77),
                       (48,67), (29,78), (33,56), (18,40), (41,36)], fill=mid)
            d.line([(48,22), (48,63), (34,72)], fill=light, width=2)
            d.ellipse((41,40,55,54), fill=accent, outline=glint)
        else:
            d.polygon([(48,19), (76,48), (48,77), (20,48)], fill=mid, outline=light)
            d.polygon([(48,28), (66,48), (48,68), (30,48)], fill=base, outline=accent)
            d.rectangle((44,41,52,55), fill=accent)
        # Fine tessera joints interrupt the design and make it carved masonry.
        for y in range(0, 96, 8):
            d.line((0,y,95,y), fill=dark, width=1)
            for x in range((y//8 % 2)*4, 96, 8):
                d.line((x,y,x,y+7), fill=dark, width=1)
        rng = random.Random(741+theme)
        for _ in range(130):
            x,y=rng.randrange(96),rng.randrange(96)
            if im.getpixel((x,y))[3]:
                d.point((x,y), fill=rng.choice([mid, dark, light]))
        d.line([(70,8), (65,24), (69,32), (63,45)], fill=ink)
        d.line([(16,65), (27,62), (34,66), (41,64)], fill=dark)
        sheet.paste(im, (theme*96,0))
    return sheet

def glow() -> Image.Image:
    im = Image.new("RGBA", (64, 64))
    for y in range(64):
        for x in range(64):
            radius = ((x-31.5)**2+(y-31.5)**2)**0.5/32
            alpha = int(max(0, 1-radius)**2*53)
            im.putpixel((x,y), (255,192,105,alpha))
    return im

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    for name, image in [("ancient_tiles.png", tiles()), ("ancient_props.png", props()),
                        ("ancient_mosaics.png", mosaics()), ("torch_glow.png", glow())]:
        path = OUT / name
        if args.check:
            assert path.exists() and Image.open(path).convert("RGBA").tobytes() == image.tobytes(), f"Stale {path}"
        else:
            OUT.mkdir(parents=True, exist_ok=True)
            image.save(path)
        print(f"{name}: {image.width}x{image.height}, {'verified' if args.check else 'baked'}")

if __name__ == "__main__":
    main()
