"""Baked depth, glowing windows and suspension cables for the river skyline.
All geometry is drawn in a periodic strip, including the edges of the city.
"""
import numpy as np
from scipy import ndimage as nd
from PIL import Image, ImageDraw
from moonrise import W, X, col, field, smooth, save, bloom, ridge

H=768
rng=np.random.default_rng(4179237)
rnd=rng.random
def pick(lo,hi):return int(rng.integers(lo,hi+1))

def skyline():
    img=Image.new('RGBA',(W,H))
    d=ImageDraw.Draw(img)
    y=np.arange(H,dtype='f')[:,None]
    palette=[(246,171,98),(186,205,209),(255,220,159),(115,182,209),
             (147,193,205),(255,184,103),(236,207,164)]
    def building(x,base,w,h,layer,crown=False):
        # Narrow shadowed side, mechanical floors, random sets of occupied
        # rooms, floor bands and subdued lighting on the lift core.
        top=base-h
        side=max(2,int(w*rng.uniform(.12,.36)))
        hue=pick(0,6)
        shade=pick(6,22)+int(27*(2-layer))
        tint=(shade,shade+12,shade+24)
        dark=(shade//2,shade//2+10,shade//2+22)
        d.rectangle((x,top,x+w,base),tint)
        d.rectangle((x+w-side,top,x+w,base),dark)
        d.line((x,top,x+w-1,top),(shade+18,shade+38,shade+57))
        d.rectangle((x+w//4,top-pick(2,9),x+w//2,top),dark)
        pitch=pick(3,5)+layer
        sy=pitch+pick(-1,2)
        density=rng.uniform(.12,.49)
        steel=rnd()<.43
        if steel:
            for k in range(x+1,x+w-side,pitch):
                d.line((k,top,k,base),tuple(int(c*.72) for c in tint))
        for yy in range(top+4,base-3,sy):
            exposure=rng.uniform(.32,.91)
            if rnd()<.046:
                d.line((x,yy,x+w,yy),dark,width=2)
                continue
            if rnd()<.23:continue
            wide=rnd()<.12
            if wide:exposure*=.87
            for xx in range(x+1,x+w-pitch,pitch):
                if not wide and rnd()>density:continue
                selected=palette[hue if rnd()<.87 else pick(0,6)]
                level=exposure*rng.uniform(.6,1.55)*(.68 if xx>x+w-side else 1.)
                if layer==0:level*=.71
                c=tuple(min(255,int(t*level)) for t in selected)
                d.rectangle((xx,yy,xx+pitch-2,yy+max(0,sy//2-1)),c)
        if rnd()<.30 or crown:
            lit=(91,166,193) if rnd()<.68 else (248,159,84)
            d.line((x,top+1,x,top+int(h*rng.uniform(.13,.75))),lit,width=2)
            d.line((x,top+1,x+w-side,top+1),lit,width=2)
            if crown:
                for k in range(4):
                    a=x+4+k*5
                    b=x+w-5-k*5
                    yy=top-k*12
                    d.rectangle((a,yy-12,b,yy),dark)
                    for u in range(a+1,b,6):
                        d.line((u,yy-10,u,yy-3),lit,width=2)
                    d.line((a,yy-12,b,yy-12),lit)
                t=x+w//2
                d.rectangle((t-6,top-71,t+6,top-46),dark)
                d.line((t,top-96,t,top-48),lit,width=2)
                d.rectangle((t-1,top-98,t+2,top-96),(251,85,58))
        elif rnd()<.44:
            t=x+w//3
            length=pick(4,31)
            d.line((t,top-length,t,top),dark)
            d.rectangle((t-1,top-length-2,t+1,top-length),(255,76,53))

    # Leave negative space over the river and form distinct clusters.
    rise=ridge(rng,0.,.48,12)
    for layer in range(3):
        x=-24
        while x<W:
            w=pick(15,47)+layer*8
            cluster=np.exp(-((x-1820.)/231.)**2)+np.exp(-((x-2765.)/187.)**2)
            h=int((rng.uniform(72,197)+85*cluster+rise[x%W]*78)*[.73,1.,.47][layer])
            building(x,513+layer*4,w,max(h,28),layer)
            x+=int(w*rng.uniform(.64,1.24))
        if layer==1:
            for x,h,w in [(258,315,68),(939,225,79),(1029,332,70),(1666,296,71),
                          (1794,369,82),(1991,231,60),(2551,275,78),(2834,303,67),
                          (3410,211,52),(3656,304,55)]:
                building(x,516,w,h,1,True)
    # A slender observation tower with concentric bands of light.
    for cx,top in [(669,161),(2304,128),(3260,215)]:
        d.polygon([(cx-19,503),(cx-4,top+67),(cx+4,top+67),(cx+20,503)],(27,52,66))
        for dx in (-9,0,9):d.line((cx+dx,490,cx+dx//3,top+86),(119,177,176),width=2)
        d.rectangle((cx-3,top,cx+3,top+69),(36,52,61))
        d.line((cx,top-22,cx,top+42),(162,186,187))
        for at in (-22,6,30):d.ellipse((cx-2,top+at-2,cx+2,top+at+2),(255,67,41))
        for at,span in [(42,10),(64,28),(76,25),(90,15)]:
            d.rectangle((cx-span,top+at,cx+span,top+at+9),(11,20,33))
            d.line((cx-span,top+at,cx+span,top+at),(250,144,63),width=3)
            for dx in range(-span+1,span-1,4):
                d.line((cx+dx,top+at+4,cx+dx,top+at+7),(215,163,107),width=2)
    # Low quays, terraces and a continuous sweep of sodium lamps.
    for x in range(0,W,47):building(x,547,51,pick(11,66),2)
    d.rectangle((0,541,W,574),(17,26,40))
    for x in range(0,W,11):
        for _ in range(pick(0,3)):
            y0=pick(532,559)
            d.rectangle((x,y0,x+pick(2,7),y0+2),palette[pick(0,6)])
    # One uninterrupted double-span suspension bridge, seen over the water.
    for cx,span in [(546,285),(2070,390),(3370,313)]:
        a,b=cx-span,cx+span
        deck=588
        low=deck-17
        for t in (a,b):
            for xx in (t-12,t+6):
                d.polygon([(xx-3,650),(xx,385),(xx+9,385),(xx+13,650)],(17,28,43))
                d.line((xx,388,xx-2,deck),(224,149,76),width=2)
                d.ellipse((xx,380,xx+5,386),(255,98,54))
            for yy in (411,475,551):d.rectangle((t-9,yy,t+10,yy+6),(24,37,51))
        for x in range(a-span,b+span):
            u=(x-cx)/span
            line=int(low-180*(u*u if abs(u)<1 else (abs(u)-2)**2))
            if x%13==0:d.line((x,line,x,deck),(57,71,85))
            d.rectangle((x,line,x+1,line+2),(122,117,95))
            if x%13==0:d.rectangle((x-1,line-1,x+2,line+1),(255,197,124))
        d.rectangle((a-span,deck-5,b+span,deck+8),(15,24,34))
        d.line((a-span,deck-5,b+span,deck-5),(195,144,87),width=2)
        for x in range(a-span,b+span,22):
            d.line((x,deck-15,x,deck),(20,28,42))
            d.rectangle((x-1,deck-15,x+3,deck-13),(255,182,89))
    rgba=np.asarray(img,dtype='f')
    rgb=rgba[:,:,:3].copy()
    alpha=rgba[:,:,3]/255.
    light=np.maximum(rgb-77,0.)
    smog=field(rng,H,14,17,5)
    drift=np.exp(-((y+smog*27.-420.)/107.)**2)
    haze=.13*smog+.78
    rgb+=drift[:,:,None]*haze[:,:,None]*col(40,35,24)
    rgb+=smooth(205,460,y)[:,:,None]*col(0,5,11)
    air=np.exp(-((y-423.)/191.)**2)
    rgb+=air[:,:,None]*nd.gaussian_filter(light,(30,25,0),mode=('nearest','wrap','nearest'))*2.
    # Soft broken colour on the water below the quay. Preserve the piers.
    strip=nd.gaussian_filter1d(light[471:553].mean(axis=0),4.,axis=0,mode='wrap')
    ripples=field(rng,H,54,206,4,.43)
    u=((X+ripples*8).astype('i')%W)
    wet=col(15,28,43)+strip[u]*np.exp(-np.maximum(0.,y-558.)[:,:,None]/93.)*(1.8+.72*ripples[:,:,None])
    rgb+=((1.-alpha)*smooth(545,568,y))[:,:,None]*(wet-rgb)
    alpha=np.maximum(alpha,smooth(553,570,y))
    rgb=bloom(rgb,2.05)
    alpha=np.maximum(alpha,smooth(12,109,rgb[:,:,0]))
    save('waterfront',rgb,alpha)

if __name__=='__main__':skyline()
