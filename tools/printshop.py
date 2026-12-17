"""Original receiver face, railway stationery, woven grille and seamless material maps."""
from pathlib import Path
from PIL import Image,ImageFont,ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates
import numpy as np
dest=Path(__file__).resolve().parents[1]/'game/media'
np.random.seed(237)
def noise(sx,sy,shape):
    a=gaussian_filter(np.random.randn(*shape),(sy,sx),mode='wrap')
    return a/a.std()
def start(w,h,c):
    global im,d
    im=Image.new('RGB',(w,h),c)
    d=ImageDraw.Draw(im)
def save(name,strength=3):
    w,h=im.size
    pixels=np.asarray(im)+np.random.randn(h,w,1)*strength
    Image.fromarray(pixels.clip(0,255).astype('uint8')).save(dest/(name+'.png'))
def label(x,y,t,size,c,face='Sans',anchor='mm'):
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+face+'.ttf',size)
    d.text((x,y),t,font=font,fill=c,anchor=anchor)
def bar(x,y,X,Y,c,b=2):
    d.line((x,y,X,Y),c,b)
def logo(x,y,c,u):
    for i in range(3):
        d.polygon([(x+u*v,y+u*(j+i*.35)) for v,j in [(-1,.23),(0,-.25),(1,.23),(1,.48),(0,0),(-1,.48)]],c)
gold='#d8af71';ink='#342620'
start(930,162,'#20302c')
label(460,86,'S L E E P E R     /     0 7',70,gold,'Sans-Bold')
save('plate')
start(512,112,'#242926')
label(256,56,'N O C T U R N E',48,'#f2cd8d','Serif')
save('brand')
start(600,568,'#bb965f')
for y in range(6,568,12):
    for x in range(y%24//2,600,12):
        d.ellipse((x-4,y-4,x+4,y+5),'#ffe1a3')
        d.ellipse((x-4,y-5,x+4,y+3),'#221b16')
save('grille',10)
start(880,355,'#392219')
c='#ffdb8d'
label(110,53,'F M',42,c,'Sans-Bold')
label(759,53,'MHz',34,c,'SansMono')
for y in [96,209,278]:
    bar(56,y,826,y,c)
for i in range(101):
    x=61+i*7.58
    bar(x,209,x,209-(48 if i%5==0 else 23),c,3)
    if i%10==0:label(x,131,str(88+i//5),26,c,'SansMono')
    if i%2==0:bar(x,278,x,278-(40 if i%10==0 else 15),gold)
label(430,48,'9 1 . 4',44,c,'SansMono-Bold')
label(440,316,'A M      •      S T E R E O      •      F M',23,c)
bar(192,79,192,288,'#ff7040',10)
save('tuner')
start(1024,448,'#ead8b5')
d.rectangle((7,9,1015,439),outline=ink,width=3)
d.rectangle((12,12,803,113),fill='#30534c')
logo(73,50,'#e8d8ac',39)
label(440,68,'N I G H T   T R A N S I T',50,'#f8e4b5','Sans-Bold')
label(192,165,'C A R R I A G E',26,ink)
label(192,243,'07',92,ink,'Serif')
label(554,165,'D E P A R T U R E',26,ink)
label(554,243,'02:37',92,ink,'Serif')
bar(35,310,775,310,ink)
label(404,364,'Your ticket has already been paid for.',33,ink,'Serif')
for y in range(10,433,16):bar(815,y,815,y+9,ink,3)
for x in range(844,990,7):bar(x,233,x,364,ink,np.random.randint(1,7))
label(917,390,'0 3 9 1 4',21,ink)
d.ellipse((842,49,992,199),outline='#a64f32',width=5)
label(917,128,'PAID',36,'#a64f32','Sans-Bold')
save('ticket',9)
start(1024,668,'#24403c')
for t in [30,39]:
    d.rectangle((t,t,1024-t,668-t),outline=gold,width=2)
logo(512,152,gold,48)
label(512,321,'Night Transit',93,gold,'Serif')
label(512,428,'T I M E T A B L E    /    V O L .   I',28,gold)
save('cover',12)
shape=(1024,1024)
y,x=np.indices(shape)
warp=noise(110,35,shape)*9+noise(48,9,shape)*1.3
p=(y+warp)
a=noise(58,2,shape)*14+noise(150,10,shape)*8+np.sin(p*.39)*9+noise(16,.7,shape)*10+noise(2,.3,shape)*6
a=map_coordinates(a,[p,x],order=1,mode='grid-wrap')
grain=np.random.randn(*shape)
b=128+noise(1.2,1.2,shape)*15+grain*12+noise(22,22,shape)*12
c=126+np.sin(x*np.pi/2)*19+np.sin(y*np.pi/2)*18+grain*13+np.cos((x+y)*np.pi/4)*12
Image.fromarray(np.stack([136+a+grain*5,b,c],axis=2).clip(0,255).astype('uint8')).save(dest/'surface.png')
