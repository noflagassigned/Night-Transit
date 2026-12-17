"""Draw twelve tiled, unbranded storefronts and upstairs rooms for the line."""
from random import Random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

rng=Random(195207)
root=Path(__file__).resolve().parents[1]/'game/media'
pick=rng.choice
ink=(12,20,29)
shadow=(26,22,27)
lamps=[(255,175,83),(151,217,207),(195,206,238),(245,133,69)]
facades=[(74,51,46),(32,54,64),(57,74,78),(65,63,54)]
w,h=320,288


def person(d,x,y,seated=False):
    dark=pick([ink,(49,41,40),(39,37,40)])
    d.ellipse((x-6,y-51,x+5,y-39),dark)
    d.polygon([(x-3,y-42),(x+3,y-42),(x+10,y-32),(x+13,y-17),(x-9,y-17),(x-8,y-33)],dark)
    for side in [-1,1]:
        u=x+side*6
        d.line((u,y-33,u+side*6,y-21,u+side*11,y-27),dark,4)
        if not seated:d.line((u,y-19,u+side*2,y),dark,5)
        else:d.line((u,y-19,u+15,y-18,u+16,y),dark,5)


def loaf(d,x,y):
    d.rounded_rectangle((x,y,x+25,y+10),5,(220,137,51))
    for u in (5,11,17):d.line((x+u,y+1,x+u+3,y+6),(255,211,145),2)


def make(which):
    col=facades[which%4]
    gold=lamps[(which*7)%4]
    if not which:gold=(255,201,109)
    image=Image.new("RGB",(w,h),col)
    d=ImageDraw.Draw(image)
    for y in range(0,h,9):
        d.line((0,y,w,y),tuple(int(a*.79) for a in col))
        for x in range((y%2)*13,w,26):d.line((x,y,x,y+8),tuple(int(a*.82) for a in col))
    # Warm falloff from individual tables and the bread counter.
    y,x=np.mgrid[:104,:288]
    pane=.28+.33*np.exp(-((x-155)/117)**2)+.45*np.exp(-((y-33)/35)**2)*np.cos(.037*x)**2
    image.paste(Image.fromarray(np.clip(pane[:,:,None]*gold,0,255).astype('uint8')),(16,165))
    d.rectangle((0,106,319,114),ink)
    for x in range(17,316,101):
        d.rectangle((x,12,x+78,92),ink)
        lit=(rng.random()<.47 if which else x==118)
        if lit:
            lamp=pick(lamps) if which else gold
            d.rectangle((x+5,17,x+73,87),tuple(int(a*.68) for a in lamp))
            d.rectangle((x+9,27,x+27,43),col)
            d.rectangle((x+12,30,x+24,39),shadow)
            d.line((x+48,39,x+48,85),shadow,2)
            d.polygon([(x+40,40),(x+55,40),(x+61,54),(x+35,54)],lamp)
            d.line((x+36,54,x+61,54),(255,235,191),2)
            if x==118:person(d,x+28,92,True)
            d.rectangle((x+3,73,x+75,87),shadow)
        else:d.rectangle((x+5,17,x+72,87),(23,40,58))
        d.line((x+39,13,x+39,93),ink,3)
        d.line((x,30,x+78,30),ink,3)
        d.rectangle((x-6,92,x+83,96),col)
    d.rectangle((6,117,313,158),ink)
    d.rectangle((9,120,309,151),tuple(int(a*.49) for a in col))
    d.line((14,150,306,150),gold,2)
    if which==0:
        # A sheaf and three loaves above the awning, no institutional seal.
        for x in (117,148,179):loaf(d,x,130)
        for y in (201,222,243):
            d.rectangle((22,y,201,y+3),shadow)
            for x in range(24,192,31):loaf(d,x,y-11)
        person(d,240,253)
        d.rectangle((211,223,298,263),(120,61,31))
        loaf(d,242,213)
    elif which%4==1:
        for y in range(188,252,17):
            d.line((24,y,283,y),shadow,2)
            for u in range(29,281,6):
                shade=pick([col,(140,106,86),(76,87,99),(87,60,51)])
                d.rectangle((u,y-rng.randint(6,14),u+4,y-2),shade)
        if which==5:person(d,149,265)
    elif which%4==2:
        for x in range(38,283,63):
            d.line((x,175,x,201),ink,2)
            d.ellipse((x-8,195,x+8,211),(255,223,169))
            d.rectangle((x-8,233,x+16,261),col)
            d.rectangle((x-17,232,x+25,235),ink)
            if x%2 and which!=6:person(d,x-12,257,True)
    elif which in (3,8):
        d.rectangle((14,165,300,277),(33,48,61))
        for y in range(169,262,6):d.line((15,y,299,y),(49,62,73),2)
        d.rectangle((210,181,265,265),(120,48,37))
        for y in range(187,222,10):
            for u in range(215,260,10):d.rectangle((u,y,u+7,y+8),(165,208,218))
    else:
        for u in [32,106,180,254]:
            d.ellipse((u-12,180,u+33,229),col)
            d.ellipse((u-6,186,u+27,219),ink)
            d.ellipse((u,190,u+21,211),(68,96,117))
        person(d,164,259)
    for x in [0,12,79,201,270,301,314]:
        d.rectangle((x,156,x+5,274),ink)
        d.line((x+6,163,x+6,262),col)
    if which:
        for x in range(82,221,19):
            d.rectangle((x,128,x+rng.randint(5,14),140),gold)
            d.line((x,134,x+6,134),ink,2)
    cloth=pick([(113,49,38),(36,68,72),(34,49,66)])
    for x in range(4,307,20):
        d.rectangle((x,153,x+19,174),cloth)
        d.rectangle((x,153,x+6,174),tuple(int(a*1.57) for a in cloth))
        d.ellipse((x,166,x+19,179),cloth)
    d.rectangle((0,269,319,288),(26,31,39))
    d.line((0,272,319,272),col,3)
    return image


if __name__=='__main__':
    sheet=Image.new('RGB',(w*4,h*3))
    for i in range(12):sheet.paste(make(i),(w*(i%4),h*(i//4)))
    sheet.save(root/'arcades.png')
