"""Original CAT KINGDOM Ember Marsh shrine raster art, reproducible with Pillow.

No external image input. Tile grid 16px, prop cells 32x48, guardian 96px.
"""
from pathlib import Path
import random
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / "assets"
OUT.mkdir(parents=True, exist_ok=True)
P = {
    "ink": "#142c30", "dark": "#203c3c", "slate": "#34524b",
    "stone": "#527065", "edge": "#7e8b70", "lime": "#b5b86d",
    "moss": "#66723e", "leaf": "#87924b", "gold": "#dc9c55",
    "light": "#ffe09a", "ember": "#ed7849", "coal": "#8c4e41",
    "water": "#234849", "ripple": "#3a6761", "bone": "#c3bb8b",
}
random.seed(708)


def save(im, name):
    im.save(OUT / name, optimize=True)


tiles = Image.new("RGBA", (256, 16))
for x in range(16):
    im = Image.new("RGBA", (16, 16), P["slate"])
    d = ImageDraw.Draw(im)
    if x < 4:
        # Uneven fitted marsh stone, not flat coloured cells.
        d.rectangle((1, 1, 14, 14), fill=P["stone"])
        d.line((1, 14, 14, 14, 14, 3), fill=P["dark"])
        d.line((2, 1, 12, 1), fill=P["edge"])
        for _ in range(9):
            xx, yy = random.randrange(2,14), random.randrange(2,14)
            d.point((xx,yy), fill=random.choice([P["moss"],P["edge"],P["slate"]]))
        if x % 2:
            d.line((5, 3, 7, 6, 6, 8), fill=P["slate"])
            d.line((11, 11, 10, 13), fill=P["dark"])
    elif x in (4,5):
        im.paste(P["dark"],(0,0,16,16))
        d.rectangle((0,2,15,13),fill=P["stone"])
        d.line((0,2,15,2),fill=P["edge"])
        d.line((0,13,15,13),fill=P["ink"])
        for xx in (3,11):
            d.line((xx,3,xx+1,12),fill=P["slate"])
        d.rectangle((6,6,8,8),fill=P["gold"] if x==4 else P["moss"])
    elif x in (6,7):
        im.paste(P["moss"],(0,0,16,16))
    elif x in (8,9):
        im.paste(P["water"],(0,0,16,16))
        for yy in (2,7,13):
            xx=random.randrange(2,7)
            d.line((xx,yy,xx+random.randrange(4,8),yy),fill=P["ripple"])
            d.point((xx-1,yy+1),fill=P["slate"])
        if x==9:
            d.rectangle((6,2,8,3),fill=P["ember"])
            d.point((7,4),fill=P["gold"])
    elif x in (10,11):
        im.paste(P["ink"],(0,0,16,16))
        d.rectangle((0,2,15,13),fill=P["slate"])
        d.rectangle((1,3,14,5),fill=P["stone"])
        d.line((0,2,15,2),fill=P["edge"])
        d.line((0,14,15,14),fill=P["dark"])
        d.line((7,3,7,12),fill=P["dark"])
        for yy in (0,8):
            d.rectangle((2,yy,4,yy+2),fill=P["moss"])
            d.point((5,yy+2),fill=P["leaf"])
    else:
        im.paste(P["dark"],(0,0,16,16))
        d.rectangle((1,1,14,14),fill=P["slate"])
        d.line((1,1,14,1,14,14),fill=P["stone"])
        # Ancient ember mosaic across battle dais.
        xx=4 if x%2 else 9
        d.line((xx,4,xx+2,7,xx,10,xx+2,12),fill=P["coal"],width=2)
        d.point((xx+1,6),fill=P["gold"])
    tiles.alpha_composite(im,(x*16,0))
save(tiles,"shrine_tiles.png")

props=Image.new("RGBA",(32*12,48))
for i in range(12):
    im=Image.new("RGBA",(32,48))
    d=ImageDraw.Draw(im)
    d.ellipse((3,37,29,44),fill="#122d2b99")
    if i==0: # Cat-shaped basalt gate, hanging ember.
        d.rectangle((4,9,10,39),fill=P["ink"])
        d.rectangle((22,9,28,39),fill=P["ink"])
        d.polygon([(4,13),(3,2),(11,8),(21,8),(29,2),(28,14)],fill=P["stone"])
        d.rectangle((5,12,9,36),fill=P["stone"])
        d.rectangle((23,12,27,36),fill=P["stone"])
        d.line((6,13,6,35),fill=P["edge"])
        d.rectangle((9,8,23,15),fill=P["slate"])
        d.point((12,11),fill=P["light"])
        d.point((20,11),fill=P["light"])
        d.line((16,14,16,24),fill=P["gold"])
        d.polygon([(16,22),(12,28),(16,33),(20,28)],fill=P["ember"])
        for yy in (21,30):
            d.rectangle((7,yy,9,yy+2),fill=P["moss"])
            d.rectangle((23,yy,25,yy+2),fill=P["moss"])
    elif i==1:
        for xx in (6,11,19):
            d.rectangle((xx,34,xx+8,38),fill=P["coal"])
            d.line((xx,34,xx+6,34),fill=P["gold"])
        d.polygon([(8,32),(10,24),(14,28),(15,16),(21,25),(23,32),(18,36),(12,35)],fill=P["ember"])
        d.polygon([(13,32),(17,25),(20,33),(16,35)],fill=P["light"])
        d.point((12,18),fill=P["gold"])
    elif i in (2,8):
        d.rectangle((4,25,28,39),fill=P["ink"])
        d.rectangle((5,26,27,37),fill=P["coal"])
        d.line((6,30,26,30),fill=P["gold"])
        d.rectangle((7,23 if i==2 else 18,25,29 if i==2 else 23),fill=P["moss"])
        for xx in (8,22):
            d.line((xx,25,xx,37),fill=P["gold"])
        d.rectangle((14,29,17,34),fill=P["light"])
        if i==8:
            d.rectangle((7,25,25,28),fill=P["ink"])
    elif i==3:
        d.polygon([(6,37),(6,14),(10,9),(23,10),(27,16),(26,38)],fill=P["ink"])
        d.polygon([(8,35),(8,15),(11,11),(22,12),(25,17),(24,35)],fill=P["stone"])
        for yy,width in ((17,11),(22,9),(27,12)):
            d.line((12,yy,12+width,yy),fill=P["gold"])
            d.point((11,yy+1),fill=P["coal"])
        d.line((8,35,23,35),fill=P["moss"],width=3)
    elif i==4:
        d.line((5,40,9,28,7,18,13,11),fill=P["coal"],width=4)
        d.line((27,41,24,25,27,14,23,5),fill=P["moss"],width=4)
        d.line((9,31,20,20,23,10),fill=P["stone"],width=3)
        d.polygon([(17,21),(13,30),(17,35),(21,30)],fill=P["ember"])
        d.rectangle((17,27,18,31),fill=P["light"])
        for xx,yy in ((6,18),(23,9),(25,22),(9,31)):
            d.ellipse((xx-3,yy-2,xx+2,yy+1),fill=P["leaf"])
    elif i in (5,7):
        d.rectangle((8,29,24,40),fill=P["ink"])
        d.rectangle((10,30,22,38),fill=P["stone"])
        d.line((16,18,16,33),fill=P["gold"],width=3)
        d.ellipse((6,9,26,29),fill=P["ink"])
        d.ellipse((8,11,24,27),outline=P["ember"] if i==5 else P["lime"],width=3)
        d.line((10,15,22,23),fill=P["gold"],width=2)
        d.line((11,23,21,15),fill=P["gold"],width=2)
        d.rectangle((14,17,18,21),fill=P["light"])
    elif i in (6,9):
        d.rectangle((4,34,28,40),fill=P["ink"])
        d.rectangle((7,30,25,35),fill=P["stone"])
        d.rectangle((10,25,22,31),fill=P["edge"])
        if i==6:
            d.line((11,13,16,21,22,13),fill=P["gold"],width=2)
            d.polygon([(16,9),(11,15),(16,24),(21,15)],fill=P["ember"])
            d.rectangle((15,13,17,18),fill=P["light"])
    elif i==10:
        d.rectangle((9,22,22,39),fill=P["ink"])
        d.rectangle((11,20,20,37),fill=P["stone"])
        d.line((12,22,12,34),fill=P["edge"])
        d.rectangle((7,18,24,22),fill=P["gold"])
        d.rectangle((9,12,22,18),fill=P["slate"])
        d.polygon([(11,12),(12,6),(16,10),(19,3),(22,13)],fill=P["ember"])
        d.rectangle((16,10,18,15),fill=P["light"])
    else:
        for xx,yy in ((5,33),(14,28),(22,35)):
            d.line((xx,yy+7,xx,yy-2),fill=P["moss"])
            d.rectangle((xx-3,yy-5,xx+3,yy-1),fill=P["coal"])
            d.rectangle((xx-2,yy-6,xx+2,yy-4),fill=P["ember"])
            d.point((xx-1,yy-5),fill=P["gold"])
    props.alpha_composite(im,(i*32,0))
save(props,"shrine_props.png")

boss=Image.new("RGBA",(96*4,96*4))
for row in range(4):
    for frame in range(4):
        im=Image.new("RGBA",(96,96))
        d=ImageDraw.Draw(im)
        bob=frame%2 if row!=3 else 14
        def poly(points,fill):
            d.polygon([(x,y+bob) for x,y in points],fill=fill)
        def rect(box,fill):
            x1,y1,x2,y2=box
            d.rectangle((x1,y1+bob,x2,y2+bob),fill=fill)
        d.ellipse((9,71,88,88),fill="#102c2b99")
        # Roots are articulated asymmetrically; a hunched, lantern-hearted marsh beast.
        poly([(24,51),(14,55),(6,68),(5,80),(14,84),(27,79),(33,66)],P["ink"])
        poly([(18,57),(12,64),(9,77),(16,78),(24,71),(28,59)],P["coal"])
        poly([(65,51),(79,55),(91,70),(90,81),(80,85),(67,76),(61,65)],P["ink"])
        poly([(73,57),(81,64),(87,77),(79,79),(70,68)],P["moss"])
        for xx,yy in ((10,78),(16,79),(81,78),(86,78)):
            rect((xx,yy,xx+3,yy+5),P["bone"])
        poly([(21,66),(18,43),(24,27),(38,19),(59,17),(73,29),(79,53),(71,72),(57,82),(36,80)],P["ink"])
        poly([(25,62),(23,43),(28,30),(39,24),(57,21),(69,31),(74,51),(66,68),(55,76),(38,74)],P["slate"])
        # Faceted basalt shell with moss, orange fissures and individual mineral pixels.
        poly([(25,43),(32,27),(47,22),(48,40),(39,52)],P["stone"])
        poly([(49,23),(62,25),(71,38),(57,49),(48,40)],P["moss"])
        poly([(25,46),(38,54),(37,69),(28,63)],P["moss"])
        poly([(59,50),(73,43),(70,62),(59,72)],P["stone"])
        for xx,yy in ((27,36),(34,29),(40,24),(61,30),(67,35),(28,55),(65,61)):
            rect((xx,yy,xx+4,yy+1),P["edge"])
            rect((xx+1,yy+2,xx+2,yy+3),P["leaf"])
        # Twisted antler roots, not a generic humanoid boss.
        for root in (
            [(31,32),(23,24),(18,10),(22,7),(25,19),(34,22)],
            [(28,23),(13,22),(8,15),(12,13),(17,18),(27,18)],
            [(60,28),(67,13),(68,4),(73,7),(72,20),(66,34)],
            [(66,23),(80,18),(86,8),(89,12),(84,23),(72,29)],
        ):
            poly(root,P["ink"])
        poly([(30,29),(25,21),(21,10),(23,19),(34,25)],P["coal"])
        poly([(63,28),(70,12),(71,8),(70,20),(66,31)],P["moss"])
        for xx,yy in ((19,12),(12,17),(72,11),(83,16)):
            rect((xx-2,yy-1,xx+3,yy+1),P["leaf"])
        # Crocodilian cat-mask face, inset black mouth and tusks.
        poly([(32,41),(34,34),(44,38),(53,36),(63,31),(63,44),(68,50),(62,61),(38,64),(29,56)],P["ink"])
        poly([(34,42),(37,38),(44,42),(53,41),(60,36),(59,47),(64,51),(59,57),(39,59),(33,54)],P["bone"])
        rect((37,45,44,48),P["ink"])
        rect((53,44,59,47),P["ink"])
        eye=P["light"] if row!=3 else P["coal"]
        rect((39,45,43,46),eye)
        rect((54,44,57,45),eye)
        poly([(46,48),(52,48),(50,52),(47,52)],P["coal"])
        rect((39,55,59,57),P["ink"])
        for xx in (40,46,55):
            rect((xx,54,xx+2,58),P["edge"])
        # The exposed coal-heart changes colour during recovery.
        poly([(40,65),(48,60),(58,64),(59,72),(49,81),(39,74)],P["ink"])
        heart=P["light"] if row==2 else P["ember"]
        poly([(43,66),(49,63),(55,66),(54,73),(49,77),(43,72)],heart)
        rect((47,66,50,72),P["light"])
        if row==1:
            for xx,yy in ((28,35),(68,40),(34,68),(61,67)):
                rect((xx,yy,xx+3,yy+2),P["ember"])
                rect((xx+1,yy-3,xx+2,yy-2),P["gold"])
        # Tiny moss fringe and reeds break up the outline.
        for xx,yy in ((26,31),(29,26),(57,23),(61,24),(72,47),(24,53)):
            rect((xx,yy,xx+3,yy+2),P["leaf"])
        if row==3:
            collapsed=im.resize((96,48),Image.Resampling.NEAREST)
            im=Image.new("RGBA",(96,96))
            im.alpha_composite(collapsed,(0,40))
        boss.alpha_composite(im,(frame*96,row*96))
save(boss,"bog_guardian.png")

# Telegraphs are authored pixel textures; transparent inner ring explicitly shows safety.
ring=Image.new("RGBA",(180,180))
d=ImageDraw.Draw(ring)
for r,col,w in ((88,"#ffce78",2),(84,"#d98d47aa",1),(36,"#ffce78",2),(40,"#d98d4777",1)):
    d.ellipse((90-r,90-r,90+r,90+r),outline=col,width=w)
for x,y in ((90,14),(90,160),(14,90),(160,90),(37,37),(143,37),(37,143),(143,143)):
    d.polygon([(x,y-5),(x+4,y),(x,y+5),(x-4,y)],fill="#ffe3a2")
save(ring,"warning_ring.png")
mark=Image.new("RGBA",(52,52))
d=ImageDraw.Draw(mark)
d.ellipse((3,3,49,49),outline="#ffd58a",width=2)
for xx in (18,26,34):
    d.line((xx,34,xx-4,26,xx+2,15),fill="#e7ae5c",width=2)
for x,y in ((6,26),(46,26),(26,6),(26,46)):
    d.rectangle((x-2,y-2,x+2,y+2),fill="#ffdf94")
save(mark,"root_mark.png")
root=Image.new("RGBA",(32,32))
d=ImageDraw.Draw(root)
for x in (2,29):
    for y in range(0,32,6):
        d.line((x,y,x,y+3),fill="#ffdf94")
for x in (10,16,22):
    d.line((x,0,x+3,8,x-2,17,x+2,24,x,31),fill="#b9784599",width=4)
    d.line((x,0,x+3,8,x-2,17,x+2,24,x,31),fill="#f1b05bcc",width=1)
    d.line((x+1,8,x-4,11),fill="#ffdc8c",width=1)
    d.line((x-1,21,x+5,18),fill="#ffdc8c",width=1)
save(root,"root_lane.png")
print("BOG ART: six original pixel sheets generated")
