"""Deterministic scenery plates, cutouts and reflected light for The Living Window."""
from pathlib import Path
from random import Random
from math import sin, pi
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np

out = Path(__file__).resolve().parents[1]/'game/media'
r = Random(23756)
W = 4096
atlas = Image.new('RGBA', (W,2048))
ink = (8,17,28)
sky = (57,92,130)
lights = [(237,166,89),(171,203,210),(248,209,148),(199,133,75),(129,176,173)]
def tint(c,v):
    return tuple(min(255,int(x*v)) for x in c)
def rect(x,y,w,h,c):
    d.rectangle((x,y,x+max(0,w-1),y+max(0,h-1)),c)
def line(x,y,x2,y2,c,w=1):
    d.line((x,y,x2,y2),c,w)
def life(x,y,size):
    d.ellipse((x-size,y-size,x+size,y+size),ink)
    d.polygon([(x-size*2,y+size*4),(x-size,y+size),(x+size,y+size),(x+size*2,y+size*4)],ink)
def print_sign(x,y,s,c,pt=11):
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf',pt)
    d.text((x,y),s,c,font)
def tower(x,bottom,step,floors,cols,modern,far):
    width=step*cols
    top=bottom-floors*step
    shade=tint((16,30,48) if not far else (40,68,95),r.uniform(.74,1.22))
    rect(x,top,width,bottom-top,shade)
    side=int(width*.2)
    rect(x,top,side,bottom-top,tint(shade,.69))
    rect(x,top,width,2,sky)
    rect(x+width*.39,top-step*.53,width*.52,step*.55,tint(shade,.85))
    if modern:
        for q in range(3):
            rect(x+width*(.12+.09*q),top-5*q,width*(.76-.18*q),9,shade)
            rect(x+width*(.12+.09*q),top-5*q,width*(.76-.18*q),1,(103,168,192))
        rect(x+side,top+1,2,bottom-top,(57,100,126))
    if r.random()<.62:
        h=r.randint(12,47)
        rect(x+width*.5,top-h,2,h,shade)
        rect(x+width*.5,top-h,2,2,(250,103,62))
        for j in range(3):
            rect(x+width*.5-4,top-h+5+j*3,10,1,tint(shade,1.2))
    colour=r.choice(lights)
    for row in range(floors):
        y=top+row*step
        occupied=r.random()<.09
        if not far:
            rect(x,y+step-2,width,2,tint(shade,1.72))
            rect(x,y,width,2,tint(shade,.53))
        for j in range(cols):
            a=x+j*step+2
            w=int(step*(.78 if modern else .66))
            if r.random()<.08:continue
            lit=(occupied and modern) or r.random()<(.18 if not far else .26)
            c=colour if modern or far else r.choice(lights)
            c=tint(c,r.uniform(.49,1.11)) if lit else tint(shade,r.uniform(.45,1.55))
            if j*step<side:c=tint(c,.64)
            rect(a,y+step*.19,w,step*.57,c)
            if step>=14:
                rect(a+w*.44,y+step*.19,2,step*.60,shade)
                if lit:
                    rect(a,y+step*.19,w,r.randint(1,step//4),tint(c,.45))
                    if r.random()<.17:life(a+w*.72,y+step*.52,step*.06)
                    if r.random()<.6:rect(a,y+step*.19,w*.3,step*.6,tint(c,.55))
                if not modern:
                    rect(a-2,y+step*.66,w+4,2,ink)
                    rect(a-2,y+step*.78,w+4,3,tint(shade,.67))
                    rect(a+w+1,y+step*.66,1,step*.14,ink)
    return width
def shop(x,y):
    rect(x,y,166,48,ink)
    c=r.choice(lights)
    rect(x+3,y+1,160,3,c)
    for a in range(x+5,x+156,22):
        rect(a,y+18,19,26,tint(c,r.uniform(.4,.94)))
        for b in (31,36,41):
            rect(a,y+b,19,2,tint(c,.21))
            for i in range(4):rect(a+5*i,y+b-3,3,3,tint(c,r.random()))
        if r.random()<.34:life(a+9,y+28,3)
    print_sign(x+9,y+4,r.choice(['S U N D R I E S','OPEN    00 — 06','S T A T I O N E R Y','COFFEE   /   TEA']),c)
    rect(x+143,y+20,14,28,(58,88,94))
    rect(x+144,y+21,12,9,(221,208,156))
    rect(x+145,y+24,11,1,ink)
def finish(row):
    # Halo widths are in artwork pixels, constant even when the train is still.
    base=np.asarray(p).astype(float)
    hot=Image.fromarray(np.maximum(0,base[:,:,:3]-72).astype('uint8'))
    for radius,level in [(2,.42),(8,.59),(26,.62)]:
        blur=np.asarray(hot.filter(ImageFilter.GaussianBlur(radius)))
        base[:,:,:3]+=level*blur
    atlas.paste(Image.fromarray(base.clip(0,255).astype('uint8')),(0,row*512))

for row in [0,1,2]:
    p=Image.new('RGBA',(W,512))
    d=ImageDraw.Draw(p)
    if row==1:
        # The same mountain range viewed across the inlet. Add a nearer,
        # wooded peninsula and mist to the foothills below the snow line.
        peaks=Image.open(out/'alpine.png').convert('RGBA').resize((W,460),Image.Resampling.LANCZOS)
        p.alpha_composite(peaks,(0,18))
        angles=np.arange(W)*2*pi/W
        for j,c in enumerate([(22,39,56),(11,24,37)]):
            shape=sum(r.uniform(12,36)*np.cos(k*angles+r.random()*6.28)/k**1.07 for k in range(1,240))
            line_y=np.clip(345+28*j+shape,284,402)
            for x,y in enumerate(line_y):
                line(x,y-r.uniform(0,4),x,419,tint(c,1.+.08*sin(x*.03)))
        for i in range(42):
            x=r.randrange(W)
            for k in range(r.randint(12,86)):
                a=x+int(r.gauss(0,52))
                y=393-min(36,int(abs(r.gauss(0,8))))
                rect(a,y,r.randint(3,11),399-y,tint(ink,1.45))
                rect(a+1,y+1,r.randint(1,4),2,tint(r.choice(lights),r.uniform(.37,.97)))
        for a in [202,1260,2370,3650]:
            rect(a-9,357,18,42,ink)
            rect(a-5,341,10,32,tint(sky,.73))
            rect(a-7,334,14,9,ink)
            rect(a-4,336,8,4,(255,202,128))
            d.polygon([(a-7,334),(a,328),(a+7,334)],ink)
            rect(a-25,383,54,15,ink)
            for i in range(5):rect(a-19+8*i,387,4,7,lights[0])
        rect(0,399,W,113,ink)
    else:
        city=row==2
        for j in range(2):
            x=-25
            while x<W:
                x+=tower(x,458,r.randint(7,12),r.randint(9,34 if city else 21),r.randint(4,11),city,True)+r.randint(3,30)
        x=-55
        while x<W-95:
            x+=tower(x,450,r.randint(14,20) if city else r.randint(22,31),r.randint(7,22 if city else 12),r.randint(4,10),city,False)+r.randint(20,110)
        rect(0,443,W,69,ink)
        for x in range(18,W-168,187):
            if r.random()<.78:shop(x,406)
        for x in range(32,W,117):
            rect(x,378,3,78,ink)
            rect(x,378,19,2,(69,83,99))
            rect(x+9,380,11,3,lights[2])
            if r.random()<.5:life(x+45,435,3.5)
        for k in range(3):
            for i in range(16):
                for x in range(256):
                    y=327+7*k+int((10+k*3)*sin(pi*x/256))
                    rect(i*256+x,y,1,1,ink)
                rect(i*256,313,3,143,ink)
                rect(i*256-7,324+k*7,17,2,ink)
    finish(row)

p=Image.new('RGBA',(W,512))
d=ImageDraw.Draw(p)
# A two-car night tram. The rest of the strip holds the shelter and pedestrians.
for i in range(2):
    x=12+i*458
    d.rounded_rectangle((x,100,x+454,218),radius=21,fill=(47,87,85))
    rect(x+23,91,390,12,(33,50,60))
    rect(x+63,83,77,8,ink)
    rect(x+2,125,451,56,ink)
    rect(x+1,182,452,8,(218,156,76))
    for j in range(11):
        a=x+6+j*41
        door=j in (1,9)
        rect(a,129,35,77 if door else 43,(161,145,105) if door else (213,169,105))
        rect(a,129,35,4,(255,232,153))
        if not door and r.random()<.42:life(a+r.randint(7,25),r.randint(153,161),r.randint(4,6))
        if not door:
            rect(a,167,35,5,(95,81,62))
            rect(a,199,35,2,(37,69,67))
        else:
            rect(a,167,35,40,(37,69,67))
            rect(a+9,172,2,31,(77,105,105))
        rect(a+22,129,2,79 if door else 44,ink)
        rect(a,139,35,2,(113,89,62))
    rect(x+35,214,383,9,ink)
    rect(x+43,222,66,9,ink)
    rect(x+342,222,66,9,ink)
    rect(x+11,108,112,15,ink)
    print_sign(x+18,108,'03   NIGHT LINE',(250,188,102))
    for a in (x+7,x+439):rect(a,193,8,8,(255,195,113))
for a,b,c,e in [(290,91,239,53),(239,53,287,19),(261,19,313,19)]:
    line(a,b,c,e,ink,4)
rect(990,96,578,14,(32,61,72))
rect(1014,110,539,5,lights[2])
for a in range(1025,1560,70):
    rect(a,110,7,124,ink)
    rect(a+7,118,63,88,(52,86,99,182))
rect(1102,189,192,13,ink)
for a in [1120,1154,1405]:
    life(a,168,9)
    rect(a-5,198,13,35,ink)
rect(1320,128,138,30,ink)
print_sign(1331,133,'PLATFORM  3',lights[2],17)
d.ellipse((1480,46,1540,106),fill=lights[2],outline=ink,width=6)
line(1510,76,1524,73,ink,3)
line(1510,76,1495,90,ink,2)
for j in range(3):
    a=1690+j*160
    life(a,138,13)
    rect(a-13,169,28,28,ink)
    rect(a+16,92,3,87,ink)
    d.pieslice((a-65,85,a+66,174),180,360,[(172,83,51),(41,80,82),(187,132,67)][j])
    line(a,85,a+35,129,(215,150,90),2)
    rect(a-12,195,9,39,ink)
    rect(a+5,195,9,39,ink)
# A harbour clock tower and adjoining covered pier. The silhouette is a
# separate cutout so the mountain shoreline can slide behind the lantern.
for offset,wide,roof in [(2196,95,157),(2328,104,174),(2270,80,120),(2283,54,62)]:
    rect(offset,roof,wide,234-roof,(20,36,50))
    rect(offset+wide*.7,roof,wide*.30,234-roof,(11,22,33))
    for j in range(roof+8,224,15):
        for a in range(offset+5,offset+wide-4,10):
            rect(a,j,6,10,tint(lights[2],r.uniform(.39,.91)) if r.random()<.52 else (9,18,28))
            rect(a,j+3,6,1,(20,37,50))
        rect(offset,j+11,wide,1,(58,78,85))
    for z in range(3):rect(offset+z*2-3,roof-4*z,wide+6-4*z,3,(67,89,103))
rect(2282,114,55,9,ink)
rect(2293,26,34,32,ink)
for x in range(2297,2327,6):rect(x,30,4,14,(255,197,102))
d.polygon([(2288,26),(2310,10),(2332,26)],tint(sky,.8))
rect(2309,6,2,8,ink)
d.ellipse((2288,65,2332,109),fill=(222,172,93),outline=ink,width=4)
for i in range(12):
    a=i*pi/6
    rect(2309+16*sin(a),86+16*sin(a+pi/2),2,2,ink)
line(2310,87,2321,85,ink,2)
line(2310,87,2300,98,ink,2)
rect(2173,228,283,6,ink)
for x in range(2182,2451,18):
    rect(x,208,2,22,ink)
    rect(x-1,207,4,3,lights[2])
finish(3)
atlas.save(out/'living.png')
