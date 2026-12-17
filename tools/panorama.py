"""Paint scrolling masks for separate city depth planes, in sRGB."""
import random as r
from pathlib import Path
from PIL import Image,ImageDraw,ImageChops,ImageFilter
import numpy as np
from scipy.ndimage import gaussian_filter

r.seed(237)
R=r.randint
pick=r.choice
rng=np.random.default_rng(91)
out=Path(__file__).resolve().parents[1]/'game/media'
w,h=4096,1024
def rgb(c,m=1):
    return tuple(min(255,max(0,int(x*m))) for x in c[:3])
def gradient(start,end,y):
    return tuple(int(a+(b-a)*y) for a,b in zip(start,end))
def reset(bg=None):
    global im,d,glow,g
    im=Image.new('RGBA',(w,h),bg or (0,0,0,0))
    d=ImageDraw.Draw(im)
    glow=Image.new('RGB',(w,h))
    g=ImageDraw.Draw(glow)
def line(x,y,X,Y,c,b=1):
    d.line((x,y,X,Y),c,b)
def box(x,y,a,b,c):
    d.rectangle((x,y,x+a,y+b),c)
def light(x,y,a,b,c,strength=.6):
    box(x,y,a,b,c)
    g.rectangle((x-2,y-2,x+a+2,y+b+2),rgb(c,strength))
def save(name,soften):
    # bloom masked by coverage on separate depth planes
    layers=ImageChops.add(glow.filter(ImageFilter.GaussianBlur(4)),glow.filter(ImageFilter.GaussianBlur(19)),1.4)
    result=ImageChops.add(im.convert('RGB'),layers)
    result.putalpha(im.getchannel('A'))
    result.filter(ImageFilter.GaussianBlur(soften)).save(out/(name+'.png'))

reset()
sky=np.zeros((h,w,3),np.float32)
for i,col in enumerate([(10,21,37),(24,52,77),(65,111,137),(81,126,139),(38,70,92)]):
    if i:
        sky[(i-1)*256:i*256]=np.linspace(prev,col,256)[:,None,:]
    prev=col
for size,intensity in [(135,6),(55,4),(18,2),(5,.6)]:
    field=rng.standard_normal((h//size+2,w//size+2))
    field[:,-1]=field[:,0]
    sky+=np.array(Image.fromarray(field.astype('f')).resize((w,h),Image.Resampling.BICUBIC))[:,:,None]*intensity
im=Image.fromarray(sky.clip(0,255).astype('uint8')).convert('RGBA')
d=ImageDraw.Draw(im)
for layer in range(4):
    x=0
    while x<w:
        bw=R(14,64)+layer*6
        y=R(410,615)+layer*36
        if R(0,6)==1: y-=R(70,212)
        tint=rgb([(57,97,119),(44,80,105),(34,67,94),(24,51,75)][layer],r.uniform(.9,1.05))
        box(x,y,bw,1024,tint)
        box(x+2,y-6,bw*.47,9,tint)
        box(x,y,bw*.13,1024,rgb(tint,.9))
        if R(0,2)==0:
            line(x+6,y,x+6,y-30,tint,2)
            light(x+6,y-31,1,2,(208,82,67))
        step=R(5,9)
        for Y in range(y+6,765,step):
            if R(0,9)==1: continue
            for X in range(x+4,x+bw-3,6):
                if R(0,6)>1: continue
                color=rgb(pick([(126,181,196),(241,185,127),(97,158,181),(255,221,174)]),r.uniform(.46,.97))
                light(X,Y,R(1,4),1,color,.2)
        x+=bw+R(-5,14)
for i in range(1500):
    x=R(0,w)
    y=R(588,723)
    light(x,y,2,1,pick([(252,135,61),(93,166,178),(249,203,132)]),.6)
save('horizon',.75)

dark=(11,26,42)
def roof(x,y,width,base,s):
    for _ in range(R(2,6)):
        a,b=R(9,34)*s,R(4,23)*s
        X=R(x,x+width-int(a))
        box(X,y-b,a,b,base)
        box(X,y-b,a,1,rgb(base,1.6))
        for i in range(int(b)//4):
            line(X+2,y-3-i*4,X+a*.5,y-3-i*4,rgb(base,.75))
    for i in range(R(1,5)):
        X=R(x+5,x+width-8)
        top=y-R(15,50)*s
        line(X,y,X,top,base,2)
        line(X-8,top+4,X+6,top+4,base)
        line(X,top+8,X+8,y-2,base)
        if R(1,5)==1: light(X-1,top,2,2,(213,85,66))
def tower(x,y,width,step,base,side):
    fac=rgb(base,1.32)
    rim=rgb(base,1.67)
    shadow=rgb(base,.62)
    box(x,y,width,1000,base)
    box(x-side,y+.5,side,1024,rgb(base,.77))
    roof(x,y,width,shadow,step/40)
    box(x-side,y,width+side,2,rim)
    for k in range(3):
        X=x+R(2,width)
        line(X,y+5,X,900,rgb(base,.86),R(2,6))
    spacing=R(step,int(step*1.58))
    has_rails=R(0,3)>0
    for Y in range(y+6,880,step):
        a=R(4,8)
        box(x-side,Y,side,1,rgb(base,1.1))
        box(x,Y,width,step*.1,fac)
        box(x,Y+step-4,width,2,shadow)
        for X in range(x+6,x+width-spacing+1,spacing):
            b=int(spacing*.77)
            height=step*.63
            v=Y+step*.19
            color=rgb(shadow,r.uniform(.8,1.35))
            lit=R(0,10)<4
            if lit:
                color=rgb(pick([(244,165,90),(248,208,152),(127,194,211),(147,202,201),(193,140,100),(240,183,117)]),r.uniform(.47,1.04))
                light(X,v,b,height,color,.32)
                box(X,v,b,2,rgb(color,1.45))
                if R(0,1):
                    box(X+1,v+1,b*.35,height-1,rgb(color,.7))
                if R(0,5)==2:
                    box(X+b*.41,v+height*.5,3,height*.5,shadow)
                    d.ellipse((X+b*.4,v+height*.29,X+b*.4+3,v+height*.29+4),shadow)
            else:
                box(X,v,b,height,color)
            for i in (.48,.72):
                box(X+b*i,v,1,height,base)
            if has_rails:
                box(X,v+height*.77,b+3,height*.29,rgb(color,.41))
                line(X-1,v+height*.67,X+b+2,v+height*.67,shadow,2)
                for i in range(0,b,6): line(X+i,v+height*.7,X+i,v+height,shadow)
            if X+spacing<x+width:
                box(X+b+2,Y+step*.54,spacing-b-5,step*.27,fac)
        if R(0,3)==1:
            light(x-side*.7,Y+6,side*.34,4,(221,155,83),.5)
        if has_rails:
            box(x-3,Y+step*.9,width+6,step*.13,fac)
            line(x-3,Y+step*.91,x+width+3,Y+step*.91,rim)
    # service riser
    for X in (x-4,x+width-6):
        box(X,y+1,2,960,shadow)
        box(X+2,y+1,1,960,fac)
reset()
x=44
while x<w-210:
    width=R(98,201)
    tower(x,R(338,596),width,R(18,28),rgb((24,49,69),r.uniform(.88,1.18)),R(14,34))
    x+=width+R(12,140)
for i in range(85):
    x=R(0,w)
    y=R(640,740)
    box(x,y,R(45,155),500,(21,40,60))
    light(x+2,y+4,R(15,44),3,(213,132,82))
save('district',.7)
reset()
for x,y,width,step in [(50,491,320,48),(445,365,260,46),(872,600,204,39),(1490,322,354,44),(1890,439,253,48),(2460,548,421,42),(3100,492,295,43),(3420,280,284,42),(3760,495,254,46)]:
    tower(x,y,width,step,rgb((15,31,47),r.uniform(.98,1.36)),R(27,49))
for i in range(23):
    x=R(0,w)
    y=R(678,836)
    width=R(106,336)
    color=rgb((13,27,40),r.uniform(.8,1.34))
    roof(x,y,width,color,1)
    box(x,y,width,431,color)
    box(x,y+3,width,3,rgb(color,1.64))
    if R(0,1):
        light(x+9,y+15,82,5,(238,160,93))
        for X in range(x+8,x+width-27,32):
            light(X,y+26,27,31,rgb((169,198,185),r.uniform(.2,.87)),.37)
for i in range(9):
    x=R(50,w-60)
    y=R(550,675)
    line(x,y,x,922,dark,6)
    line(x,y,x+43,y-19,dark,4)
    box(x+35,y-21,23,5,dark)
    light(x+36,y-16,22,4,(255,195,82),1)
    g.ellipse((x+22,y-28,x+72,y-1),(125,66,28))
save('apartments',.8)
