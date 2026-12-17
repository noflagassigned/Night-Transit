"""Original building, bridge, riverboat and neighbourhood atlases for 5.2.
Run from any directory with Python, Pillow and NumPy. All positions in texels.
"""
from pathlib import Path
from random import Random
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT=Path(__file__).resolve().parents[1]/'game/media'
rng=Random(23752)
ri=rng.randint
pick=rng.choice
AMBER=(255,188,102)
CREAM=(255,227,177)
JADE=(122,210,196)
ICE=(156,217,255)
LIT=[AMBER,CREAM,ICE,(226,141,67),(246,177,104),JADE,(137,174,246)]


def pigment(c,f):
    return tuple(min(255,int(v*f)) for v in c)


def glow(field,lights,blur=5):
    # Add a soft scattering lobe to the emissive pass, retaining pin lights.
    mist=lights.filter(ImageFilter.GaussianBlur(blur))
    light=np.asarray(lights,dtype=np.uint16)
    soft=np.asarray(mist,dtype=np.uint16)
    base=np.asarray(field,dtype=np.uint16)
    base[:,:,:3]+=light+soft
    base[:,:,3]=np.maximum(base[:,:,3],(light.max(2)+soft.max(2))*3)
    return Image.fromarray(np.minimum(base,255).astype('uint8'))


def bank():
    w,h=4096,576
    image=Image.new("RGBA",(w,h))
    lamps=Image.new("RGB",(w,h))
    d=ImageDraw.Draw(image)
    l=ImageDraw.Draw(lamps)
    for row in range(4):
        x=0
        while x<w:
            width=ri(22,48)+7*row
            group=.55+.35*math.cos(.0052*x-.35)+.18*math.sin(.013*x)
            height=int((ri(57,158)+group*ri(51,234))*(1.-row*.235))
            if row==1 and 1110<x<2080:height=int(height*.63)
            y=526-height
            base=pick([(31,56,82),(39,71,98),(28,55,78),(33,63,91)])
            col=pigment(base,1.28-row*.27)
            d.rectangle((x,y,x+width,538),col)
            d.rectangle((x,y,x+width//4,535),pigment(col,.69))
            d.line((x,y,x+width,y),pigment(col,1.44),2)
            style=ri(0,5)
            if style==1 or height>220:
                for z in range(3):
                    d.rectangle((x+4+z*3,y-7-z*7,x+width-4-z*3,y-z*7),pigment(col,.86))
                a=x+width//2
                d.line((a,y-27,a,y-ri(36,57)),col,2)
                l.line((x+6,y-8,x+width-5,y-8),pigment(pick(LIT),.81),2)
                l.ellipse((a-1,y-36,a+1,y-34),(206,84,56))
            elif style in (0,2):
                d.rectangle((x+4,y-6,x+width//2,y),col)
                for q in range(x+width//2,x+width-2,5):
                    d.line((q,y-10,q,y),col,1)
            step=ri(5,10)+row
            for a in range(x+3,x+width-3,step):
                if style in (2,5):d.line((a-1,y,a-1,526),pigment(col,1.22),1)
                for b in range(y+5,525,step+1):
                    if rng.random()<(.55 if style==4 else .25):
                        light=pick(LIT) if style!=2 else ICE
                        l.rectangle((a,b,a+step-4,b+ri(1,3)),pigment(light,rng.uniform(.13,.86)))
            if style==3:
                for b in range(y+6,525,3*step):
                    l.line((x+3,b,x+width-4,b),pigment(ICE,.28),1)
            if style==5 and row==1:
                l.line((x+2,y+2,x+2,507),pigment(JADE,.39),1)
            x+=width+ri(1,19)
    # Container cranes, sheds, passenger landing, bollards and lamps.
    for x in [438,526,642,1003,2764,2952,3110,3582]:
        r=ri(43,93)
        steel=(17,31,43)
        for side in (-1,1):
            d.line((x+side*17,538,x+side*7,520-r,x+side*4,506-r),steel,5)
            d.line((x,501-r,x+side*64,529-r),steel,2)
        d.line((x-66,529-r,x+74,529-r),steel,6)
        d.line((x+54,529-r,x+54,515),steel,1)
        l.rectangle((x-6,529-r,x+6,532-r),AMBER)
    d.rectangle((0,529,w,h),(12,23,37))
    for x in range(0,w,22):
        y=ri(495,519)
        c=pick([(15,27,38),(21,29,36),(24,37,48)])
        d.rectangle((x,y,x+21,536),c)
        d.polygon([(x,y),(x+5,y-4),(x+19,y-4),(x+22,y)],pigment(c,1.36))
        for a in range(x+3,x+21,4):
            if ri(0,3):l.rectangle((a,y+4,a+1,y+6),pick(LIT))
        l.line((x+1,533,x+20,533),pigment(pick(LIT),rng.uniform(.26,.77)),2)
        if ri(0,2)==0:
            d.line((x,535,x,513),c,2)
            l.ellipse((x-2,511,x+2,514),CREAM)
    glow(image,lamps,4).save(ROOT/'far_bank.png')


def span():
    # Keep a transparent gutter between the 384 px bridge and the boat.
    image=Image.new("RGBA",(2048,512))
    lamps=Image.new("RGB",image.size)
    d=ImageDraw.Draw(image)
    l=ImageDraw.Draw(lamps)
    steel=(17,32,47)
    edge=(56,88,111)
    for x in range(0,2048,142):
        if 605<x<1440:continue
        d.rectangle((x-6,271,x+6,380),steel)
        d.polygon([(x-25,274),(x+25,274),(x+5,298),(x-5,298)],steel)
    for x in (690,1358):
        d.rectangle((x-33,349,x+33,383),steel)
        for sign in (-1,1):
            a=x+sign*11
            d.polygon([(a-5,63),(a+6,63),(a+11,360),(a-11,360)],steel)
            d.line((a-5,66,a-8,340),edge,3)
            l.line((a+4,73,a+4,248),(103,173,189),2)
            l.line((a-5,304,a-6,358),(167,108,69),2)
            l.ellipse((a-2,57,a+2,61),(230,96,60))
        for y in (78,158,248,281):
            d.rectangle((x-26,y,x+26,y+8),steel)
            l.line((x-21,y,x+21,y),pigment(ICE,.68),2)
        for y in range(83,245,37):
            d.line((x-8,y,x+8,y+31),steel,3)
            d.line((x+8,y,x-8,y+31),steel,3)
        l.rectangle((x-32,353,x+31,355),AMBER)
    def sag(x):
        a=min(abs(x-690),abs(x-1358))
        return 72+161*(1.-(1.-min(a/334.,1.))**2)
    for x in range(2048):
        y=sag(x)
        d.line((x,y-1,x,y+3),edge,1)
        if x%12==0:
            d.line((x,y+3,x,264),steel,1)
            l.ellipse((x-1,y-1,x+1,y+1),CREAM)
    d.rectangle((0,263,2048,279),steel)
    for x in range(0,2048,16):
        d.line((x,265,x+8,276,x+16,265),edge,2)
        if x%48==0:
            d.line((x,263,x,246,x+5,246),steel,2)
            l.ellipse((x+3,245,x+6,248),CREAM)
        l.line((x,260,x+12,260),pick([AMBER,CREAM,AMBER,(255,109,61)]),2)
    l.line((0,277,2048,277),(53,93,120),2)
    # River ferry runs right to left relative to the observer.
    d.polygon([(15,468),(492,468),(454,501),(62,501)],(8,16,28))
    d.polygon([(53,472),(110,428),(411,426),(469,470)],(38,56,71))
    for y,lo,hi in [(435,106,422),(455,85,449)]:
        d.rectangle((lo-7,y-7,hi+3,y+11),steel)
        for x in range(lo,hi,14):
            l.rectangle((x,y,x+9,y+7),pigment(pick([CREAM,AMBER,ICE]),rng.uniform(.59,1.)))
        l.line((lo-5,y-5,hi,y-5),pigment(ICE,.76),2)
    d.rectangle((138,411,214,431),edge)
    l.rectangle((145,415,189,421),ICE)
    d.rectangle((295,400,331,430),steel)
    d.line((162,417,162,393),steel,3)
    l.ellipse((160,391,164,395),CREAM)
    l.line((32,476,481,476),AMBER,3)
    l.rectangle((54,464,61,469),JADE)
    glow(image,lamps,3).save(ROOT/'span.png')


if __name__=='__main__':
    bank()
    span()
