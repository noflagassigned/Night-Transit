"""Four more stretches of line, art for the sleeper and baked floor occlusion."""
from pathlib import Path
import math,random
import numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont,ImageChops
from scipy.ndimage import gaussian_filter
out=Path(__file__).resolve().parents[1]/'game/media'
rng=np.random.default_rng(23003)
r=random.Random(3192)
R=r.randint
def paper(name,size,c):
    global p,d
    p=Image.new('RGB',size,c);d=ImageDraw.Draw(p)
def words(x,y,t,pt,c='#2d3b40',face='Serif',anchor='la'):
    d.text((x,y),t,fill=c,font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+face+'.ttf',pt),anchor=anchor)
def save(name):
    a=np.array(p)+rng.normal(size=(p.height,p.width,1))*3
    Image.fromarray(np.clip(a,0,255).astype('uint8')).save(out/(name+'.png'))
def pine(x,y,h,c):
    d.line((x,y,x,y-h),c,max(1,h//88))
    for j in range(1,28):
        y0=y-h+h*.027*j
        for side in [-1,1]:
            dx=h*j*.0066*r.uniform(.65,1.3)*side
            d.polygon([(x,y0-h*.023),(x+dx,y0+.09*h),(x+dx*.36,y0+.065*h),(x+dx*.66,y0+.11*h),(x,y0+.069*h)],c)
def mountain(y,h,c):
    x=np.arange(w)
    m=sum(np.sin(x*math.tau/w*i+r.uniform(0,6))*a for i,a in [(3,.35),(7,.20),(16,.09),(33,.024),(148,.019)])
    heights=y+(m*.63-.04)*h
    d.polygon([(i,round(y)) for i,y in enumerate(heights)]+[(w,767),(0,767)],c)
    if h>220 and y<400:
        for x0,top in enumerate(heights):
            ridge=int((y-12-top)*.38+3*math.sin(x0*.096)+r.uniform(-3,3))
            if ridge<1:continue
            c0=(114,144,158) if top<heights[x0-1] else (76,108,131)
            d.line((x0,top,x0-2,top+ridge),c0)
def glow(x,y,c,width=2):
    d.rectangle((x,y,x+width,y+2),fill=c)
    g.rectangle((x-4,y-4,x+width+4,y+6),fill=c)
w=3072
panel=Image.new('RGB',(w,3072))
for i in range(4):
    yy,xx=np.mgrid[:768,:w]
    mist=sum(gaussian_filter(rng.normal(size=yy.shape),sig,mode='wrap')*amount for sig,amount in [((6,24),120),((21,81),570)])
    sky=np.exp(-((yy-417)/216)**2)[:,:,None]*np.array([(40,72,87),(59,88,119),(77,91,129),(50,87,114)][i])+[7,14,28]
    if i in [1,2]:
        rad=np.hypot(xx-940-i*333,yy-278)
        sky+=(69*np.exp(-rad/69)+126*np.clip(22-rad,0,1))[:,:,None]
    p=Image.fromarray(np.clip(sky+mist[:,:,None],0,242).astype('uint8'))
    d=ImageDraw.Draw(p);a=Image.new('RGB',p.size);g=ImageDraw.Draw(a)
    for n,col in enumerate(['#3b566e','#27435a','#1b3346']):
        mountain((404 if i!=2 else 341)+n*39,141 if i!=2 else 292,col)
    if i!=1:
        for n,col in enumerate(['#1c3442','#142936','#091923']):
            for x in range(-8,w+30,19 if i==0 else 8):
                base=474+n*29+int(16*math.sin(x*4*math.tau/w))
                h=R(31,52)+int((.5+.5*math.sin(x*.011+n*.65))*R(79,156)) if i==0 else R(24,68)
                pine(x,base,h,col)
                d.rectangle((x,base-18,x+21,780),col)
        if i==0:
            for x in (126,363,553,940,1701,2258,2430,2860):
                pine(x,615,R(216,413),'#071622')
    if i==1:
        for x in range(0,w,6):
            if R(0,7)<3:glow(x,R(435,452),r.choice(['#eab774','#819ea2']))
        for x in [606,2015]:
            d.polygon([(x-15,454),(x-6,376),(x+6,376),(x+16,454)],'#b8b29b')
            for j in range(2):d.rectangle((x-10,393+j*27,x+10,404+j*27),'#7e4033')
            d.rectangle((x-13,371,x+13,377),'#0a1a22')
            d.polygon([(x-14,358),(x,348),(x+14,358)],'#26333d')
            d.rectangle((x-8,359,x+8,372),'#b39c65')
            glow(x-7,361,'#ffdf99',14)
        for x in [272,656,883,1710,2575]:
            d.polygon([(x,455),(x+78,455),(x+62,465),(x+8,465)],'#132b3b')
            d.rectangle((x+14,445,x+31,457),'#0f2636')
            d.line((x+25,423,x+25,445),'#162e40',2)
            glow(x+25,423,'#efa87a')
        d.rectangle((0,468,w,769),'#0c2133')
        for y in range(470,760):
            l=rng.integers(0,w,40)
            for x in l:
                tone=int(26*math.exp(-(y-470)/100)*r.random())
                d.line((x,y,x+R(3,46),y),(10+tone,30+tone,46+tone))
            x=1273+R(-12,12)+R(-1,1)*(y-470)//3
            d.line((x,y,x+R(1,25),y),r.choice(['#47688b','#1b344e','#223c5a']))
    elif i==3:
        for x in range(0,w,380):
            if x in [760,1900,2660]:continue
            d.rectangle((x,333,x+348,491),'#283b40')
            d.rectangle((x,331,x+353,342),'#1a2a32')
            for j in range(8):
                xx=x+14+42*j
                d.rectangle((xx,379,xx+35,468),r.choice(['#405459','#654e3d','#896446','#8f8361','#263b42']))
                d.line((xx+12,376,xx+12,469),'#19313c',3)
                d.line((xx,407,xx+35,407),'#1b3038',3)
                glow(xx+3,385,'#d2ae79',25)
            d.rectangle((x+93,344,x+234,373),'#112d38')
            words(x+164,359,r.choice(['07','OPEN  •  24 H','C A F É','←   1   2','TICKETS']),16,'#d3c4a2','Sans-Bold','mm')
        d.rectangle((0,468,w,620),'#354249')
        d.rectangle((0,511,w,524),'#b7a874')
        d.rectangle((0,532,w,768),'#0e1c26')
        for t in range(600):
            x,y=R(1,3068),R(469,510)
            d.line((x,y,x+R(1,17),y),r.choice(['#4e5a62','#455363','#213245']))
        for x in [251,818,1104,1716,2005,2607]:
            d.rectangle((x,385,x+58,481),'#77503c')
            d.rectangle((x+4,397,x+54,449),'#bc9963')
            d.rectangle((x+10,463,x+48,472),'#152429')
            glow(x+3,389,'#e1ba78',50)
            for j in range(4):
                for k in range(6):
                    xx=x+7+k*8
                    d.rectangle((xx,398+j*12,xx+4,407+j*12),r.choice(['#377172','#914635','#60484a']))
        for x in range(0,w,128):
            d.line((x,272,x,482),'#162a32',8)
            d.rectangle((x-7,468,x+7,489),'#1d343c')
            d.polygon([(x,355),(x-66,276),(x-56,276),(x,339),(x+56,276),(x+66,276)],'#162a32')
            d.rectangle((x,252,x+128,291),'#162a32')
            glow(x+32,295,'#e9ce95',61)
            if R(0,2)==0:
                d.rectangle((x+15,444,x+93,465),'#543f34')
                for t in (22,86):d.line((x+t,458,x+t,477),'#0c151a',5)
                d.line((x+15,445,x+93,445),'#b59672',2)
            elif R(0,4)==0:
                d.rectangle((x+19,419,x+87,482),'#1d3836')
                for j in range(3):
                    d.rectangle((x+23+21*j,423,x+39+21*j,477),r.choice(['#a28852','#244852','#b79b71']))
        for x in [148,526,978,1360,1420,2142,2319,2772]:
            d.ellipse((x-9,386,x+8,406),'#162532')
            d.polygon([(x-10,405),(x+9,402),(x+17,458),(x-16,456)],r.choice(['#402f2a','#31463f','#152633']))
            for a0 in [-9,3]:
                d.rectangle((x+a0,456,x+a0+6,487),'#101c23')
            d.rectangle((x+17,456,x+39,485),'#412e2a')
            d.rectangle((x+21,450,x+30,460),outline='#211a15',width=2)
        for x in (321,1089,1857,2625):
            d.line((x,287,x,327),'#24343e',5)
            d.ellipse((x-25,319,x+25,369),'#bdab80','#253740',4)
            d.line((x+12,340,x,344,x-11,356),'#132229',3)
    else:
        for x in range(0,w-20,17):
            if R(0,16 if i==0 else 4)==1:
                y=R(437,477)
                d.rectangle((x,y,x+28,y+20),'#0d1c22')
                d.polygon([(x-3,y),(x+15,y-9),(x+31,y)],'#142229')
                glow(x+4,y+6,'#eba665',5);glow(x+19,y+6,'#e5be85',5)
    temp=ImageChops.add(p,ImageChops.add(a.filter(ImageFilter.GaussianBlur(6)),a.filter(ImageFilter.GaussianBlur(22)),1.36))
    arr=np.array(temp)
    for j in range(24):arr[:,j]=arr[:,j]*(j/24)+arr[:,-1]*(1-j/24)
    panel.paste(Image.fromarray(arr),(0,768*i))
panel.save(out/'valley.png')

paper('poster',(1024,550),'#e6d5a7')
d.rectangle((19,19,1005,531),outline='#112c37',width=4)
d.rectangle((37,37,987,395),'#53827e')
d.ellipse((623,81,812,270),'#f0bd73')
for n,c in enumerate(['#749892','#326368','#1d444d','#17313d']):
    d.polygon([(37+j*50,R(144,226)+n*53) for j in range(20)]+[(987,391),(37,391)],c)
for x in range(510,958,9):pine(x,388,R(40,147),'#0d2732')
d.polygon([(83,390),(299,302),(494,284),(287,321),(203,390)],'#d09159')
words(69,407,'The night crossing',74,'#16373d','Serif-Bold')
words(944,456,'07   /   24',33,'#7a4027','SansMono','rm')
save('poster')
paper('number',(540,202),'#153335')
words(270,100,'0 7',102,'#f8d399','Serif-Bold','mm')
save('number')
paper('stamps',(770,160),'#d8cca6')
for x in range(5):
    p.paste(panel.crop((381,217+x%4*768,930,640+x%4*768)).resize((130,126)),(10+x*155,15))
save('stamps')
paper('pages',(1280,820),'#cfc1a0')
for j,lines in enumerate([
 ['At the first stop the man in the','next compartment went out to buy','an apple. He came back with two.','','“The woman in the kiosk said it','was the last train,” he explained.','“She wanted to close.”','','He folded the paper bag in half,','then in half again, and left one','of the apples on the windowsill.'],
 ['We travelled for a while in the','light of the houses. The kettle','was just beginning to sing.','','Across the water someone was','putting away a ladder. A little','further on the washing was still','out, lifting in the wind.','','When I looked again, the apple','had rolled all the way to my cup.']]):
    off=j*640
    words(75+off,76,'THE  LAST  APPLE',22,'#745638','Sans-Bold')
    for k,line in enumerate(lines):words(74+off,161+45*k,line,28)
    words(320+off,748,str(38+j),25,anchor='mm')
for i in range(38):d.line((640+i,0,640+i,820),fill=(141+i,131+i,108+i))
save('pages')
# Occlusion from the actual footprint of cabinets, bunk, seat and table foot.
z,x=np.mgrid[0:3.2:512j,-1.425:1.425:512j]
ao=np.ones_like(x)
for u,v,dx,dz in [(-1.08,.9,.34,.99),(.99,1.32,.439,1.06),(.99,2.78,.395,.29),(0,.974,.417,.22),(0,.473,.104,.104)]:
    a=np.hypot(np.maximum(0,abs(x-u)-dx),np.maximum(0,abs(z-v)-dz))
    ao*=1-.72*np.exp(-a/.103)
ao*=1-.75*np.exp(-np.minimum(1.425-abs(x),np.minimum(z,3.2-z))/.132)
Image.fromarray(np.uint8(ao*255)).save(out/'underfoot.png')

# A second depth level crosses the distant tree line with an independent period.
r.seed(9401)
p=Image.new('RGBA',(2048,512))
d=ImageDraw.Draw(p)
for x in range(0,2048,37):
    if math.cos(x*math.tau/512)<-.01 and R(0,4)>0:
        pine(x,542,R(157,368),r.choice(['#07151d','#06111b','#11202a']))
p.save(out/'pines.png')
