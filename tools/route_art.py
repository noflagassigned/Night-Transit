"""Distant plates, train livery and printed matter for the second journey."""
from pathlib import Path
import random, math
from PIL import Image,ImageDraw,ImageFilter,ImageChops,ImageFont
import numpy as np
from scipy.ndimage import gaussian_filter
root=Path(__file__).resolve().parents[1]/'game/media'
rng=np.random.default_rng(2372)
random.seed(2372)
R=random.randint
pick=random.choice
w,h=3072,768
atlas=Image.new('RGB',(w,h*4))
def rgb(c,m):
    return tuple(min(255,int(v*m)) for v in c)
def rect(x,y,dx,dy,c):
    d.rectangle([x,y,x+dx,y+dy],fill=c)
def spot(x,y,dx,dy,c,gain=.7):
    rect(x,y,dx,dy,c)
    g.rectangle([x-3,y-3,x+dx+3,y+dy+3],fill=rgb(c,gain))
def tree(x,y,size,c):
    d.line((x,y,x+.036*size,y-size),fill=c,width=max(1,int(size/28)))
    for j in range(18):
        Y=y-size+int(size*j*.043)
        breadth=R(5,11)*j*.0014*size
        d.polygon([(x,Y),(x-breadth,Y+.09*size),(x+breadth,Y+.128*size)],fill=c)
def stack(x,y,z,c):
    rect(x,y-z,9,z,c)
    for k in range(4):
        rect(x,y-z+12*k,9,6,rgb(c,1.55))
    for k in range(0,z,20):
        rect(x-2,y-z+k,13,1,c)
    spot(x+2,y-z,2,1,(233,99,60))
def crane(x,y,size,c):
    rect(x,y-size,5,size,c)
    d.line((x-12,y,x+2,y-size,x+16,y),fill=c,width=3)
    d.line((x-26,y-size*.8,x+3,y-size,x+size*.65,y-size*.85),fill=c,width=2)
    d.line((x-28,y-size*.8,x+size*.68,y-size*.84),fill=c,width=5)
    d.line((x+size*.52,y-size*.83,x+size*.52,y-size*.52),fill=c,width=1)
    spot(x+1,y-size,2,1,(212,89,65))
def hut(x,y,s,c):
    rect(x,y-s,2*s,s,c)
    d.polygon([(x-4,y-s),(x+s//2,y-1.53*s),(x+2*s+3,y-s)],fill=c)
    for k in range(3):
        if R(0,2): spot(x+3+s*.6*k,y-.85*s,s*.31,s*.35,pick(warm),.38)
def light(x,y):
    d.line((x,y,x,y-30,x+3,y-33,x+9,y-33),fill=(17,33,47),width=2)
    spot(x+5,y-32,5,1,pick(warm))
warm=[(250,170,97),(255,216,167),(173,204,200),(213,151,86)]
for index in range(4):
    mist=np.zeros((h,w))
    for size,strength in [(190,8),(78,7),(31,4),(9,1)]:
        field=gaussian_filter(rng.normal(size=(h,w)),(size*.28,size),mode='wrap')
        mist+=field/field.std()*strength
    y=np.arange(h)[:,None]
    fog=np.exp(-((y-405)/235)**2)
    tint=[(62,78,87),(53,97,126),(61,93,119),(45,83,112)][index]
    sky=np.clip(np.array([6,12,26])+fog[:,:,None]*np.array(tint)+mist[:,:,None],3,245)
    pic=Image.fromarray(sky.astype('uint8'))
    glow=Image.new('RGB',(w,h)); d=ImageDraw.Draw(pic); g=ImageDraw.Draw(glow)
    if index in [1,2]:
        # Silvery haze around a moon behind a high cloud layer.
        x0=850 if index==1 else 2340
        yy,xx=np.ogrid[:h,:w]
        rad=np.hypot(xx-x0,yy-304)
        disk=np.exp(-rad/54)*52+np.clip(20-rad,0,1)*84
        pic=Image.fromarray(np.clip(np.asarray(pic)+disk[:,:,None],0,247).astype('uint8'))
        d=ImageDraw.Draw(pic)
    for n in range(3):
        c=[(47,79,100),(34,61,79),(21,39,56)][n]
        a=R(0,300)
        for x in range(w):
            Y=410+n*29+int(math.sin(a+x*math.tau/w*(n+4))*17+math.sin(x*math.tau/w*14)*7)
            rect(x,Y+R(0,4),1,800,c)
            if R(0,14)==0: tree(x,Y+8,R(9,33),c)
    for j in range(460):
        spot(R(0,w),R(430,470),R(1,3),1,rgb(pick(warm),random.uniform(.37,.82)),.5)
    if index==1:
        # Long stretches between farmhouses
        for i in range(13):
            x=R(15,w-48)
            hut(x,R(463,482),R(6,15),(14,26,37))
        for j in range(2):
            c=[(14,29,38),(7,18,25)][j]
            for x in range(w):
                Y=513+j*65+int(12*math.sin(x/w*math.tau*7))
                rect(x,Y,1,751,c)
                if R(0,9)==0 and math.cos(x/w*math.tau*9)>.05: tree(x,Y+10,R(33,91),c)
    if index==0:
        for x in range(24,w-82,81):
            y=R(339,449)
            c=rgb((21,34,49),random.uniform(.73,1.22))
            rect(x,y,80,221,c)
            if R(0,1):stack(x+18,y,R(68,145),c)
            elif R(0,2)==0:crane(x+36,y,R(78,131),c)
            for off in range(6,72,12):
                if R(0,2):spot(x+off,y+9,8,3,pick(warm),.35)
            for k in range(3):
                rect(x+4,y+26+k*4,68,1,rgb(c,1.41))
        for x in range(48,w-60,110):
            light(x,488)
            rect(x,491,104,121,(14,22,28))
            for k in range(7):rect(x+12*k,496,2,36,(27,41,47))
        rect(0,530,w,300,(7,15,24))
    if index>=2:
        for n in range(3):
            x=0
            while x<w-41:
                width=R(14,47)
                height=R(12,55) if index==2 else R(58,204)
                if R(0,6)==0: height*=1.54
                y=int(449-height+n*14)
                c=rgb([(45,69,85),(31,51,74),(20,35,53)][n],random.uniform(.82,1.07))
                rect(x,y,width,320,c);rect(x,y,width*.25,320,rgb(c,.77))
                if R(0,4)==1:
                    rect(x+6,y-27,1,27,c)
                    spot(x+6,y-28,1,1,(201,90,75))
                color=pick(warm+[(117,185,206),(115,161,192)])
                for b in range(y+5,454,6):
                    for z in range(x+3,x+width-3,6):
                        if R(0,4)<2: spot(z,b,2,1,rgb(color,random.uniform(.48,.95)),.25)
                if height>156 and R(0,2)==1:spot(x+width-3,y+3,1,int(height*.5),(86,168,185))
                x+=width+R(2,32)
        if index==2:
            for x in range(90,w-110,173):
                if R(0,4)==0: crane(x,462,R(70,130),(19,31,45))
        for x in range(0,w-10,19):
            spot(x,458,5,2,pick(warm))
            if x%4==0:light(x,460)
    if index==3:
        # Overlapping rooflines and platforms obscure tower foundations below the avenue.
        for x in range(0,w,43):
            y=R(475,516)
            c=rgb((13,29,44),random.uniform(.73,1.23))
            rect(x,y,46,311,c)
            rect(x,y,44,1,rgb(c,1.87))
            rect(x+7,y-7,18,7,c)
            for i in range(4):
                if R(0,2):spot(x+4+i*10,y+4,5,3,pick(warm),.34)
                if R(0,1):spot(x+4+i*10,y+17,4,5,(119,157,169),.31)
        for x in range(0,w,145):
            light(x,577)
            rect(x,584,138,2,(43,75,85))
    img=ImageChops.add(pic,ImageChops.add(glow.filter(ImageFilter.GaussianBlur(4)),glow.filter(ImageFilter.GaussianBlur(14)),1.3))
    if index==2:
        a=np.asarray(img).copy()
        x=np.arange(w)
        for i in range(300):
            s=np.roll(x,R(-5,5))+rng.integers(-1-i//46,2+i//46,w)
            refl=a[460-min(185,int(i*1.1*random.uniform(.25,1.3))),s%w].astype(float)
            a[461+i]=np.clip([5,15,23]+refl*math.exp(-i/124)*random.uniform(.34,.87),0,255)
        img=Image.fromarray(a)
    # Dissolve only the narrow skyline seam.
    a=np.asarray(img).copy()
    for x in range(32):
        a[:,x]=a[:,x].astype(float)*(x/32.)+a[:,-1]*(1-x/32.)
    atlas.paste(Image.fromarray(a),(0,h*index))
atlas.save(root/'outskirts.png')

# Opposing sleeper train, visible in short glimpses under the lines.
pic=Image.new('RGB',(2048,384),(19,34,42)); d=ImageDraw.Draw(pic)
glow=Image.new('RGB',pic.size);g=ImageDraw.Draw(glow)
for y,c in [(14,(49,65,71)),(55,(30,43,49)),(96,(12,24,33)),(241,(82,70,48)),(245,(103,87,58)),(252,(28,46,54)),(315,(9,16,20))]:
    rect(0,y,2048,390,c)
for j in range(11):
    x=173+j*156
    d.rounded_rectangle((x,113,x+130,226),radius=11,fill=(6,13,19),outline=(53,62,60),width=3)
    col=pick([(190,150,100),(214,168,111),(47,70,81),(43,54,65),(156,138,91)])
    d.rounded_rectangle((x+9,122,x+121,218),radius=6,fill=col)
    rect(x+9,124,113,6,rgb(col,1.22));rect(x+9,154,112,4,(34,44,43))
    rect(x+36,123,4,92,(48,48,42))
    for a in [14,88]:
        rect(x+a,181,23,36,rgb(col,.32))
        d.ellipse((x+a,173,x+a+23,196),rgb(col,.32))
    if R(0,1):
        d.ellipse((x+45,161,x+64,186),(22,30,35));d.ellipse((x+38,181,x+70,218),(21,30,34))
for x in [15,1912]:
    rect(x,77,104,239,(42,58,64));rect(x+17,117,69,75,(148,130,95));rect(x+13,243,78,3,(135,114,68))
pic.save(root/'passing.png')
