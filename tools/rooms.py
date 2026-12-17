"""Window interiors for the neighbouring flats. One small atlas, no point lights."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from random import Random

out=Path(__file__).resolve().parents[1]/'game/media/rooms.png'
r=Random(2037)
y,x=np.mgrid[:96,:96]
atlas=Image.new('RGB',(768,384))
for i in range(32):
    # A wall lit only from a desk lamp, a pendant or the next room.
    base=r.choice([(255,185,118),(219,192,136),(239,156,88),(131,193,210),(235,205,172),(127,173,213)])
    def tint(amount):
        return tuple(min(255,int(v*amount)) for v in base)
    lamp=r.randint(18,75)
    high=i%3==0
    light=np.hypot(x-lamp,(y-(21 if high else 57))*.86)
    wall=.41+.51*np.exp(-light/26)+.085*np.cos((x+y)*.034)
    wall-=.14*(x<r.randint(5,26))+.14*(y<14)
    a=np.clip(wall[...,None]*base,0,255).astype('uint8')
    pic=Image.fromarray(a)
    d=ImageDraw.Draw(pic)
    def box(left,top,width,height,shade):
        d.rectangle((left,top,left+width,top+height),fill=tint(shade))
    # An open door or a bookcase. Leave room on the other side for the light.
    j=9 if lamp>48 else 64
    if i%4==1:
        box(j,24,19,64,.21)
        box(j+2,26,15,59,.97)
        box(j+9,26,8,59,.64)
    elif i%4!=3:
        box(j,31,21,58,.17)
        for y0 in range(32,76,11):
            for x0 in range(j+2,j+19,4):
                height=r.randint(4,9)
                box(x0,y0+9-height,2,height,r.uniform(.22,.46))
    if i%2:
        box(36,28,17,12,.23)
        box(37,29,15,10,.76)
        box(39,31,11,6,.38)
    box(4,71,90,3,.19)
    box(22,75,36,14,.25)
    if high:
        box(lamp,0,1,19,.28)
        d.ellipse((lamp-8,17,lamp+8,21),fill=tint(1.7))
    else:
        box(lamp,55,2,15,.19)
        box(lamp-5,69,13,2,.15)
        d.polygon([(lamp-6,48),(lamp+6,48),(lamp+9,56),(lamp-9,56)],fill=tint(1.42))
        box(lamp-11,70,24,1,.89)
    if i%5==1:
        # A houseplant with a few leaves leaning into the light.
        x0=r.randint(25,62)
        box(x0-5,73,10,11,.10)
        for _ in range(7):
            a,b=x0+r.randint(-13,15),r.randint(49,71)
            d.line((x0,73,a,b),fill=tint(.14),width=1)
            d.ellipse((a-3,b-3,a+3,b+3),fill=tint(.19))
    if i%4==0:
        # Couch seen from behind.
        d.rounded_rectangle((29,59,72,92),6,fill=tint(.14))
        box(23,66,10,21,.12)
    box(0,83,95,12,.08)
    atlas.paste(pic.filter(ImageFilter.GaussianBlur(.91)),(96*(i%8),96*(i//8)))
atlas.save(out)
