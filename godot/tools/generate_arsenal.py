#!/usr/bin/env python3
"""Original CAT KINGDOM arsenal pixel art. Pillow, deterministic, no source assets.

Every silhouette is authored on the target pixel grid with short material ramps;
nearest-neighbour sprites are used in game, never vector stand-ins.
"""
from pathlib import Path
from math import sin, cos, pi, hypot
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets/arsenal"
INK = "#192630"
STEEL = ("#456378", "#83acb9", "#c8e1db", "#f2f2cd")
GOLD = ("#654638", "#a16d3e", "#d7aa59", "#f8da85")
WOOD = ("#49363b", "#785041", "#a97747", "#d7aa68")
GREEN = ("#274b47", "#488073", "#7eb17d", "#c4d994")
MOON = ("#3e3d6d", "#6465a6", "#aaa1db", "#ded7ef")
CYAN = ("#315d79", "#4d92a9", "#80d4d3", "#d6fff0")

def canvas(w=32, h=32):
    return Image.new("RGBA", (w, h))

def outline(im):
    alpha = im.getchannel("A")
    back = canvas(*im.size)
    px, a = back.load(), alpha.load()
    for y in range(im.height):
        for x in range(im.width):
            if a[x,y] or not any(0 <= x+dx < im.width and 0 <= y+dy < im.height and a[x+dx,y+dy] for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)]):
                continue
            px[x,y] = (25,38,48,255)
    back.alpha_composite(im)
    return back

def star(d, x, y, color, r=2):
    d.line((x-r,y,x+r,y), fill=color)
    d.line((x,y-r,x,y+r), fill=color)
    d.point((x+1,y+1),fill="#88b9c8")

def weapon(kind, frame=0):
    im = canvas()
    d = ImageDraw.Draw(im)
    pulse = frame in (2,3,4)
    if kind == 0:
        # Dawn sword: braided green leather, bronze crossguard, inlaid fuller.
        d.rectangle((3,14,12,18),fill=GOLD[0])
        d.rectangle((4,15,11,17),fill=GREEN[1])
        for x in (5,8,11):
            d.line((x,15,x+1,17),fill=GREEN[3])
        d.rectangle((2,14,4,18),fill=GOLD[2])
        d.point((2,14),fill=GOLD[3])
        d.polygon([(13,10),(15,11),(15,14),(25,14),(30,16),(25,19),(15,18),(15,22),(13,23),(12,20),(13,17)],fill=STEEL[1])
        d.polygon([(15,14),(25,14),(29,16),(15,16)],fill=STEEL[3])
        d.line((16,16,26,16),fill=STEEL[0])
        d.line((16,17,25,17),fill=STEEL[2])
        d.line((13,10,14,22),fill=GOLD[2],width=2)
        d.point((13,10),fill=GOLD[3])
        d.rectangle((13,15,15,17),fill=CYAN[1])
        d.point((14,15),fill=CYAN[3])
        if frame in (2,6):
            d.point((24,14),fill="#ffffff")
    elif kind == 1:
        # Root axe: layered crescent iron, leaf-shaped bronze inlay, knotted ash.
        d.line((3,24,24,7),fill=WOOD[0],width=5)
        d.line((3,23,24,6),fill=WOOD[2],width=3)
        d.line((3,22,23,6),fill=WOOD[3])
        for x,y in ((6,21),(9,18),(13,15)):
            d.line((x-1,y-1,x+1,y+1),fill=GREEN[0],width=2)
            d.point((x-1,y-1),fill=GREEN[2])
        d.polygon([(18,4),(23,3),(28,5),(29,9),(27,14),(22,18),(18,17),(21,13),(22,9),(18,7)],fill=STEEL[0])
        d.polygon([(23,4),(27,6),(28,9),(26,13),(22,17),(20,17),(24,11),(25,8)],fill=STEEL[2])
        d.line([(26,5),(29,8),(28,12),(24,17),(22,18)],fill=STEEL[3])
        d.polygon([(19,6),(23,7),(24,10),(21,14),(20,10)],fill=GOLD[2])
        d.line((20,8,21,12),fill=GOLD[3])
        d.rectangle((20,5,23,7),fill=GREEN[1])
        d.point((22,5),fill=GREEN[3])
    elif kind == 2:
        # Wind bow: recurved laminated limbs, leaf bindings, drawn string.
        pull = [0,2,4,6,7,3,1,0][frame]
        d.line([(25,2),(20,4),(16,9),(14,15),(15,21),(20,27),(25,29)],fill=WOOD[0],width=5)
        d.line([(25,2),(21,4),(17,9),(15,15),(16,21),(21,27),(25,29)],fill=WOOD[2],width=3)
        d.line([(24,2),(20,5),(17,11)],fill=GOLD[3])
        d.line([(17,21),(21,26),(25,28)],fill=GOLD[2])
        d.line([(25,2),(25-pull,16),(25,29)],fill=CYAN[2])
        d.rectangle((13,13,17,18),fill=GREEN[0])
        for y in (13,15,17):
            d.line((14,y,17,y+1),fill=GREEN[2])
        d.polygon([(20,5),(24,4),(21,8),(19,9)],fill=GREEN[2])
        d.line((21,5,20,8),fill=GREEN[3])
        if frame < 5:
            d.line((15-pull,16,29,16),fill=GOLD[3])
            d.polygon([(29,14),(31,16),(29,18)],fill=STEEL[2])
            d.line((14-pull,14,17-pull,17),fill=GREEN[3])
    else:
        # Moon staff: twisted walnut, three prongs, hanging charm, crystal crescent.
        d.line([(2,24),(9,19),(16,16),(23,11)],fill=WOOD[0],width=5)
        d.line([(2,23),(9,18),(16,15),(23,10)],fill=WOOD[2],width=3)
        d.line([(3,22),(10,17),(16,14)],fill=WOOD[3])
        d.line([(13,17),(13,21),(16,23)],fill=GOLD[2])
        d.rectangle((15,22,17,25),fill=MOON[2])
        d.point((16,22),fill=CYAN[3])
        d.line([(18,14),(18,8),(22,3),(27,3),(30,7),(29,12),(25,15),(21,14)],fill=GOLD[1],width=3)
        d.line([(19,8),(22,4),(26,4)],fill=GOLD[3])
        d.line([(29,7),(29,11),(25,14)],fill=GOLD[2])
        d.polygon([(24,5),(27,8),(25,12),(22,10),(22,7)],fill=MOON[1])
        d.polygon([(24,5),(25,8),(22,10),(22,7)],fill=CYAN[2] if pulse else MOON[2])
        d.line((24,6,24,8),fill=CYAN[3])
        d.point((25,11),fill=MOON[3])
        if pulse:
            star(d,27,2,CYAN[3],1)
            d.point((19,3),fill=MOON[2])
    return outline(im)

def effect(kind, frame):
    im = canvas(64,64)
    d = ImageDraw.Draw(im)
    age = frame/7
    if kind in (0,1):
        # Successive hand-pixelled ribbons; two edges and sparse tapering sparks.
        start = -1.4 + age*2.2
        length = 0.65 + sin(age*pi)*1.0
        for band, color in enumerate((GOLD[1],GOLD[2],STEEL[3]) if kind == 0 else (GREEN[0],GOLD[2],GREEN[3])):
            radius = (28 if kind == 0 else 29)-band
            points=[]
            for step in range(40):
                angle=start-length+length*step/39
                points.append((round(31+cos(angle)*radius),round(31+sin(angle)*radius*0.9)))
            d.line(points,fill=color,width=2 if band==1 else 1)
        for j in range(5):
            angle = start - j*0.32
            r = 26 + (j*7+frame*3)%6
            x,y=round(31+cos(angle)*r),round(31+sin(angle)*r*.9)
            if frame < 6 or j%2:
                if kind == 0:
                    star(d,x,y,STEEL[3],1)
                else:
                    d.line((x-1,y-1,x+1,y+2),fill=GREEN[2],width=2)
                    d.point((x,y),fill=GREEN[3])
    elif kind == 2:
        for j in range(5):
            x=22+frame*3-j*4
            y=31+(-1 if j%2 else 1)*(3+j)
            if 1<x<62:
                d.line((x-4,y,x+2,y),fill=GREEN[2])
                d.point((x+3,y-1),fill=CYAN[3])
                d.line((x-2,y+2,x,y),fill=GREEN[3])
    else:
        radius = 7+frame*3
        for j in range(64):
            angle=j*pi/32
            if (j+frame)%8 < 6:
                x,y=round(31+cos(angle)*radius),round(31+sin(angle)*radius*.68)
                d.point((x,y),fill=CYAN[2] if j%3 else MOON[2])
                if frame<5:
                    d.point((x,y-1),fill=CYAN[3])
        for j in range(6):
            angle=j*pi/3+age*.5
            x,y=round(31+cos(angle)*(radius-2)),round(31+sin(angle)*(radius-2)*.68)
            if frame<6:
                d.line((x-2,y,x+2,y),fill=MOON[2])
                d.line((x,y-2,x,y+2),fill=CYAN[3])
        if frame<4:
            star(d,31,30,CYAN[3],4-frame)
    return im

def projectile(kind, frame):
    im=canvas(32,16)
    d=ImageDraw.Draw(im)
    if kind==0:
        d.line((3,8,26,8),fill=WOOD[1],width=3)
        d.line((4,7,26,7),fill=GOLD[3])
        d.polygon([(24,4),(30,8),(24,11),(25,8)],fill=STEEL[1])
        d.line((24,4,30,8),fill=STEEL[3])
        d.polygon([(3,4),(9,7),(8,8),(2,7)],fill=GREEN[2])
        d.polygon([(2,9),(8,8),(9,10),(3,12)],fill=GREEN[1])
        d.line((4,5,8,7),fill=GREEN[3])
        if frame%2:
            d.point((18,6),fill=CYAN[3])
        return outline(im)
    for j in range(8):
        x=2+j*2
        y=8+round(sin(j*.9+frame*pi/2)*2)
        d.point((x,y),fill=MOON[1] if j<4 else CYAN[1])
        if j>3:
            d.point((x,y-1),fill=MOON[2])
    d.polygon([(17,8),(22,3),(28,8),(22,13)],fill=MOON[0])
    d.polygon([(18,8),(22,4),(27,8),(22,12)],fill=MOON[2])
    d.polygon([(20,8),(23,5),(26,8),(23,10)],fill=CYAN[2])
    d.line((22,6,24,8),fill=CYAN[3])
    star(d,22,8,CYAN[3],2)
    if frame%2:
        d.point((15,4),fill=CYAN[2])
        d.point((28,12),fill=MOON[2])
    return im

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    icons=canvas(128,32)
    frames=canvas(256,128)
    effects=canvas(512,256)
    shots=canvas(128,32)
    for kind in range(4):
        icons.alpha_composite(weapon(kind),(kind*32,0))
        for frame in range(8):
            frames.alpha_composite(weapon(kind,frame),(frame*32,kind*32))
            effects.alpha_composite(effect(kind,frame),(frame*64,kind*64))
    for kind in range(2):
        for frame in range(4):
            shots.alpha_composite(projectile(kind,frame),(frame*32,kind*16))
    for name,image in (("icons",icons),("weapon_frames",frames),("effects",effects),("projectiles",shots)):
        image.save(OUT/(name+".png"),optimize=True)
    print("Generated four original arsenal sheets at",OUT)

if __name__=="__main__":
    main()
