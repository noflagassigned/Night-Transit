"""Provisional civilian print. Deliberately self-contained, no institutional facts."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'game/media'
rng=np.random.default_rng(814)
def type_(x,y,s,pt,face='Serif',color='#332b25',a='la'):
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+face+'.ttf',pt)
    d.text((x,y),s,font=font,fill=color,anchor=a)
def bar(y,w=2):
    d.line((65,y,1215,y),fill='#463526',width=w)
def finish(name):
    pix=np.asarray(p)+rng.normal(size=(p.height,p.width,1))*6
    Image.fromarray(pix.clip(0,255).astype('uint8')).save(out/(name+'.png'))
paper='#decca7';teal='#284441'
p=Image.new('RGB',(1280,820),paper);d=ImageDraw.Draw(p)
type_(640,28,'The Evening Edition',79,'Serif-Bold',teal,'ma')
bar(139,6)
type_(74,157,'C I T Y     /     A F T E R   H O U R S',24,'Sans-Bold')
type_(1205,157,'Third printing     •     Page 7',25,'Serif',teal,'ra')
bar(202)
type_(66,227,'Bakery adds a second bench',60)
lines=['On the night shift, a warm place to sit is','nearly as important as the bread. This','week the bakers brought a second bench','out under the awning. By two it was full.',
       '','One customer asked if the new seat meant','longer opening hours. “No,” said the baker.','“It means we found another bench.”']
for i,s in enumerate(lines):type_(72,332+48*i,s,32)
pic=Image.open(out/'outskirts.png').crop((940,2320,1680,2930)).resize((396,323)).convert('L')
d.rectangle((811,328,1214,658),fill=teal)
p.paste(Image.fromarray((np.array(pic)[:,:,None]*np.array([1.31,1.26,1.19])+[46,44,39]).clip(0,255).astype('uint8')),(815,332))
type_(820,678,'The view from the awning.',26,'Serif-Italic')
bar(743)
type_(73,755,'WEATHER     /     Scattered showers, easing before dawn.',25,'Sans',teal)
finish('paper')
p=Image.new('RGB',(1280,820),paper);d=ImageDraw.Draw(p)
type_(67,39,'Night Transit',73,'Serif-Bold',teal)
type_(1207,59,'N I G H T   S E R V I C E    /    0 7',26,'Sans-Bold',teal,'ra')
bar(151,4)
type_(69,169,'MINUTES FROM DEPARTURE',25,'Sans-Bold')
type_(549,169,'WINDOW GUIDE     /     APPROXIMATE',25,'Sans-Bold')
for i,(x,y) in enumerate([('00:00','Residential outskirts'),('00:50','Works & freight yards'),('01:35','Open fields'),('02:25','River crossing'),('03:30','Metropolitan approach')]):
    type_(106,233+86*i,x,42,'SansMono')
    type_(551,233+86*i,y,44)
    bar(306+86*i)
type_(69,705,'Later tonight    /    A platform, the coast and a mountain pass.',34,'Serif-Italic',teal)
finish('guide')
p=Image.new('RGB',(1280,820),paper);d=ImageDraw.Draw(p)
pic=Image.open(out/'outskirts.png').crop((1760,1730,2920,2100)).resize((1192,484))
p.paste(pic,(44,40))
type_(73,557,'I saved you the seat by the window.',51,'Serif-Italic',teal)
type_(73,647,'There’s still a little tea in the pot.',44,'Serif-Italic',teal)
type_(1205,732,'P O S T C A R D     /     0 1',23,'Sans-Bold',teal,'ra')
finish('card')
for name,label,x in [('tuner2','1 0 2 . 5',611),('tuner3','1 0 6 . 9',777),('tuner4','9 7 . 8',431),('tuner5','8 9 . 2',111)]:
    p=Image.open(out/'tuner.png').convert('RGB');d=ImageDraw.Draw(p)
    p.paste(p.crop((172,79,186,287)),(185,79))
    d.rectangle((240,8,640,81),fill='#392219')
    type_(430,48,label,44,'SansMono-Bold','#ffdb8d','mm')
    d.line((x,79,x,288),fill='#ff8043',width=10)
    finish(name)
