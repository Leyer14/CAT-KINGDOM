"""Original CAT KINGDOM workshop pixel art, authored with integer pixel strokes.
Pillow is an authoring dependency only. Runtime loads committed RGBA PNGs.
"""
from pathlib import Path
import argparse, random
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[1] / 'assets'
O='#172634'; DARK='#31424b'; MID='#657b81'; LIGHT='#bbd5cf'; GOLD='#d7a754'; HI='#ffe4a0'
def icon(n):
 im=Image.new('RGBA',(24,24)); d=ImageDraw.Draw(im)
 def p(xy,fill,outline=None): d.polygon(xy,fill=fill,outline=outline)
 def r(box,c): d.rectangle(box,fill=c)
 def line(xy,c,w=1): d.line(xy,fill=c,width=w)
 if n==0:
  p([(4,10),(15,4),(20,7),(20,13),(9,20),(4,17)],'#49372c',O)
  p([(5,10),(15,5),(18,7),(8,14)],'#aa7647')
  line([(7,11),(15,7)],'#ddaa65');line([(11,13),(18,9)],'#6c4b32')
  d.ellipse((3,12,11,21),fill='#d2a16a',outline=O); d.ellipse((5,14,9,19),outline='#93603a');r((7,16,7,17),'#65422c')
 elif n in (1,2):
  p([(3,13),(6,7),(14,5),(20,10),(21,16),(16,20),(6,19)],DARK,O)
  p([(5,12),(8,8),(14,7),(18,10),(13,13)],MID);p([(6,14),(13,14),(17,11),(19,16),(15,18),(7,17)],'#4b616b');line([(8,8),(13,7)],'#9aadae')
  if n==2:
   for x,y in [(8,11),(14,15),(16,9),(7,16)]: p([(x,y),(x+2,y-2),(x+3,y+1),(x+1,y+2)],'#c39167',O);r((x+1,y-1,x+2,y),'#f1c794')
 elif n==3:
  p([(6,8),(11,2),(15,6),(17,17),(11,22),(5,18)],O)
  p([(7,9),(11,4),(13,8),(12,19),(7,17)],'#78ccdb');p([(13,8),(14,7),(16,17),(12,20)],'#397aab');line([(8,9),(10,6),(10,15)],'#d9ffec');p([(16,10),(20,7),(22,10),(19,19),(16,18)],'#4ba6c2',O);line([(19,10),(18,15)],'#b9f2df')
 elif n==4:
  line([(11,21),(13,7)],O,3);line([(11,20),(13,7)],'#9b954c')
  for xy in [[(12,15),(5,15),(2,9),(8,9)],[(13,11),(16,5),(22,5),(19,12)],[(11,20),(4,18),(3,14),(9,15)],[(13,7),(9,5),(11,1),(15,4)]]:p(xy,'#477b55',O)
  line([(5,11),(10,13)],'#98be77');line([(15,9),(20,6)],'#9acc87')
 elif n==5:
  p([(5,3),(11,5),(17,3),(20,7),(18,11),(21,18),(16,21),(11,19),(6,21),(2,17),(5,11),(3,6)],'#6e4934',O)
  p([(7,6),(12,8),(16,5),(17,9),(15,13),(18,17),(15,18),(11,16),(7,18),(6,14),(8,10)],'#b87e4a');line([(7,6),(11,8),(15,6)],'#e1ac6b')
 elif n==6:
  line([(7,10),(12,7),(18,10)],'#619255',2);p([(11,7),(8,3),(14,4),(17,6)],'#91ba69',O)
  for x,y in [(4,9),(11,10),(7,15),(14,15)]:
   d.ellipse((x,y,x+6,y+6),fill=O);d.ellipse((x+1,y+1,x+5,y+5),fill='#b74d62');r((x+2,y+1,x+3,y+2),'#f2a28d')
 elif n in (7,8):
  r((9,2,14,6),O);r((10,2,13,5),'#af8053');r((8,6,15,9),O)
  p([(8,9),(15,9),(19,13),(19,19),(16,22),(7,22),(4,19),(4,13)],O)
  p([(8,10),(15,10),(18,14),(18,18),(15,21),(8,21),(5,18),(5,14)],'#819fa5')
  p([(6,15),(17,14),(17,18),(15,20),(8,20),(6,18)],'#c25069' if n==7 else '#4aaf9b')
  line([(7,13),(7,17)],'#ebf1d9');r((9,7,14,8),'#d7d9bb');r((10,16,13,17),'#ffe0a1' if n==7 else '#b6f0bf');r((11,15,12,18),'#ffe0a1' if n==7 else '#b6f0bf')
 elif n in range(9,14):
  blade=['#a9bec1','#d6dcce','#7ec9e2','#ef9860','#f3d27d'][n-9]
  shade=['#607d8b','#819aa0','#437cab','#a84f57','#b78342'][n-9]
  p([(5,17),(16,4),(21,2),(20,8),(9,20)],O)
  p([(8,16),(17,5),(20,4),(18,8),(9,18)],blade)
  line([(9,15),(18,5)],'#eef6d8');line([(10,17),(19,6)],shade)
  p([(4,13),(11,19),(10,21),(2,15)],GOLD,O);line([(4,14),(10,19)],HI)
  line([(6,18),(3,21)],O,4);line([(6,18),(3,21)],'#a77248',2);r((1,20,3,22),GOLD)
  if n>=11:r((7,16,8,17),'#c89bec' if n==11 else '#ffe8aa')
 elif n==14:
  p([(3,9),(4,3),(9,6),(14,6),(19,3),(21,9),(20,20),(16,22),(7,22),(3,18)],O)
  p([(5,9),(6,6),(9,8),(15,8),(18,6),(19,10),(18,19),(15,20),(7,20),(5,17)],'#587d69')
  p([(8,11),(16,11),(17,19),(7,19)],'#243e42');line([(7,12),(9,9),(15,9),(17,12)],'#9cbe8e');r((10,20,14,21),GOLD)
 elif n in (15,16):
  base='#a16c45' if n==15 else '#4d7d9f'; light='#d49c62' if n==15 else '#9bced7'
  p([(7,3),(10,5),(13,5),(16,3),(21,7),(19,13),(17,12),(18,21),(5,21),(6,12),(3,13),(1,7)],O)
  p([(7,5),(10,7),(13,7),(16,5),(19,8),(18,10),(16,9),(16,19),(7,19),(7,9),(4,10),(3,8)],base)
  line([(8,8),(8,17)],light);line([(7,19),(16,19)],GOLD);r((11,8,12,18),'#493d39' if n==15 else '#294d68');r((10,12,13,14),GOLD)
  if n==16:
   for y in (8,11,14,17):
    for x in (8,14):line([(x,y),(x+1,y+1)],light)
 elif n==17:
  for x,y in [(2,3),(12,5)]:
   p([(x,y),(x+7,y),(x+7,y+10),(x+9,y+12),(x+9,y+15),(x,y+15)],O)
   p([(x+1,y+1),(x+6,y+1),(x+6,y+11),(x+8,y+13),(x+8,y+14),(x+1,y+14)],'#8d6543');r((x+1,y+2,x+6,y+4),GOLD);line([(x+2,y+6),(x+4,y+7),(x+2,y+9)],'#ceb079');r((x,y+15,x+8,y+16),'#39444a')
 elif n==18:
  d.ellipse((5,1,18,13),outline=GOLD,width=2);p([(7,11),(16,11),(20,17),(16,22),(7,22),(3,17)],GOLD,O)
  p([(8,12),(15,12),(18,17),(15,20),(8,20),(5,17)],'#b06a42');d.ellipse((9,15,14,19),fill=HI)
  for x,y in [(7,13),(11,11),(15,13)]:r((x,y,x+1,y+2),HI)
 elif n==19:
  p([(11,1),(19,6),(21,14),(16,21),(8,22),(2,15),(3,7)],O)
  p([(11,3),(18,7),(19,14),(15,19),(8,20),(4,14),(5,8)],'#3c936d');p([(11,5),(16,9),(15,15),(10,19),(7,13)],'#8de3ae');line([(11,7),(10,13),(12,15)],'#eff5b8');line([(3,6),(8,8)],GOLD,2);line([(17,16),(21,18)],GOLD,2)
 return im

def portrait():
 im=Image.new('RGBA',(72,80)); d=ImageDraw.Draw(im)
 # Original feline adventurer portrait, not a surrogate for the existing animated player.
 d.ellipse((5,62,66,77),fill='#101f2c')
 d.polygon([(19,50),(52,50),(61,75),(10,75)],fill='#53716a',outline=O)
 d.polygon([(24,48),(47,48),(50,60),(36,68),(22,59)],fill='#b17e4e',outline=O)
 d.polygon([(17,19),(15,3),(30,14),(42,14),(57,3),(55,23),(60,34),(55,49),(45,56),(26,56),(15,47),(11,34)],fill='#718a92',outline=O)
 d.polygon([(19,9),(20,20),(27,17)],fill='#d49c9b');d.polygon([(52,9),(52,20),(45,17)],fill='#d49c9b')
 d.polygon([(21,23),(28,18),(44,18),(52,25),(53,40),(44,49),(27,49),(18,39)],fill='#a2b4b2')
 d.polygon([(20,35),(30,34),(36,40),(43,34),(53,35),(48,46),(37,51),(25,46)],fill='#d7dcc6')
 d.rectangle((23,29,29,32),fill=O);d.rectangle((43,29,49,32),fill=O)
 d.rectangle((25,29,28,31),fill='#e2c36b');d.rectangle((44,29,47,31),fill='#e2c36b')
 d.rectangle((26,29,26,32),fill=O);d.rectangle((45,29,45,32),fill=O)
 d.polygon([(32,37),(40,37),(36,41)],fill='#895f62');d.line([(36,41),(36,44),(32,44)],fill=O)
 d.line([(18,40),(8,38)],fill='#d8dfc9');d.line([(53,40),(63,38)],fill='#d8dfc9')
 d.rectangle((16,63,23,72),fill='#c99c63');d.rectangle((48,63,55,72),fill='#c99c63')
 return im

def background():
 im=Image.new('RGBA',(480,270),'#172a32');d=ImageDraw.Draw(im);rng=random.Random(81)
 for y in range(0,270,16):
  for x in range(-16,480,32):
   xx=x+(16 if (y//16)%2 else 0); col=rng.choice(['#263c43','#294048','#2c444a','#273d46'])
   d.rectangle((xx,y,xx+30,y+14),fill=col);d.line([(xx+1,y+1),(xx+29,y+1)],fill='#354d53');d.line([(xx+1,y+2),(xx+1,y+12)],fill='#32494f')
   if rng.random()<.2:d.line([(xx+8,y+9),(xx+13,y+9),(xx+16,y+12)],fill='#1f353e')
 # Frame, worn brass nails, flowers and forge embers are pixel textures, no vector placeholder scene.
 for x in range(0,480,16):
  for y in (0,254):
   d.rectangle((x,y,x+15,y+15),fill='#493f39');d.line([(x+1,y+1),(x+14,y+1)],fill='#887151');d.rectangle((x+6,y+6,x+8,y+8),fill='#c39c5b')
 for y in range(16,254,16):
  for x in (0,464):
   d.rectangle((x,y,x+15,y+15),fill='#493f39');d.line([(x+1,y+1),(x+1,y+14)],fill='#887151')
 return im

def main():
 parser=argparse.ArgumentParser();parser.add_argument('--check',action='store_true');args=parser.parse_args()
 sheet=Image.new('RGBA',(24*10,24*2))
 for n in range(20):sheet.alpha_composite(icon(n),((n%10)*24,(n//10)*24))
 outputs={'items.png':sheet,'portrait.png':portrait(),'workshop_floor.png':background()}
 for name,im in outputs.items():
  path=ROOT/name
  if args.check:
   assert path.exists() and Image.open(path).convert('RGBA').tobytes()==im.tobytes(),f'Art differs: {name}'
  else: im.save(path)
 print('Original pack art: 20 icons + portrait + tiled floor verified' if args.check else 'Original pack art generated')
if __name__=='__main__':main()
