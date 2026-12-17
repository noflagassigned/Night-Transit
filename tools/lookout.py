"""Observation lounge. One repeating window assembly with three dressed tables.
Metres, Y up, Z toward the aisle. Models and print design are original.
"""
from pathlib import Path
from random import Random
from mesh import frame, plane, slab, save, ring, rod, turn, chain, X, Y, Z, TAU, sin, cos, pi
from PIL import Image, ImageDraw, ImageFont

game=Path(__file__).resolve().parents[1]/'game'
rng=Random(23704)
walnut='Timber_88482c'
cherry='Timber_582c21'
dark='Paint_131a1a'
trim='Brass_b9864d'
brass='Brass_ddae64'
rail='Brass_967453'
seat='Hide_26605b'
edge='Hide_91664a'
pale='China_e8d1ae'
sage='Paint_567366'
gold='Glow_ffc474'
teal='Paint_213d39'
mat='Cloth_683929'
book='Songbook_ffffff'
def panel(m,x,y,z,w,h,d,r=0):
    slab(m,(x,y,z),w,h,d,r,steps=3)
def flat(m,x,y,z,w,d,h,r=0):
    slab(m,(x,y,z),w,d,h,r,U=X,V=-Z,steps=4)
def stud(m,x,y,z,r=.005):
    rod(m,(x,y,z),(x,y,z+.005),r,8)
def lines(m,x0,x1,y,z,r):
    rod(m,(x0,y,z),(x1,y,z),r,10)

# A single carved surround repeated at runtime. The window rebate has a
# rounded head, an oxidised bronze strip and two concentric rubber seals.
frame('Bay')
p=(0,1.342,0)
ring(walnut,p,3.66,2.83,.753,[(.49,0,90),(.63,0,90)],steps=12)
for m,profile in [
 (cherry,[(0,0,0),(.009,.021,43),(.02,.025,90),(.041,.021,121),(.047,.004,164)]),
 (brass,[(.024,.025,55),(.026,.026,90),(.030,.025,128)]),
 (rail,[(.042,.011,60),(.062,.012,100),(.075,0,135)]),
 (dark,[(.071,.003,90),(.082,.002,123),(.094,-.012,143),(.098,-.035,174)])]:
    ring(m,p,2.49,1.66,.162,profile,steps=11)
plane('Glass_ffffff',(0,1.342,-.036),2.34,1.512)
for side in [-1,1]:
    for i in range(9):stud(rail,side*1.191,.674+i*.166,.013)
    for i in range(12):stud(rail,(i-5.5)*.181,1.342+side*.774,.013)
    panel(cherry,side*1.307,1.25,.026,.066,2.48,.075,.012)
    panel(trim,side*1.308,1.26,.066,.01,2.33,.005)
panel(walnut,0,.279,.012,2.68,.576,.072)
flat(cherry,0,.602,.074,2.68,.211,.062,.018)
panel(trim,0,.6,.182,2.68,.009,.005)
panel(dark,0,.304,.055,1.96,.337,.035,.025)
for j in range(10):panel(rail,0,.171+.029*j,.079,1.91,.009,.016)
lines(brass,-1.21,1.21,.708,.116,.014)
for x in [-1.175,1.175]:
    rod(trim,(x,.625,.116),(x,.708,.116),.019)
    rod(brass,(x,.634,.116),(x,.641,.116),.029)
# Mahogany cornice, air return perforations and concealed light slot
panel(walnut,0,2.31,.019,2.68,.314,.082)
for y in (2.21,2.351):panel(cherry,0,y,.06,2.68,.027,.065)
panel(trim,0,2.212,.095,2.68,.006,.005)
panel('Cove_ffbc71',0,2.338,.07,2.61,.013,.012)
for i in range(29):panel(dark,(i-14)*.047,2.276,.061,.022,.057,.008)
panel('Paint_987855',0,2.428,1.581,2.68,.105,3.28)
for z in (.247,1.92,3.021):
    panel(cherry,0,2.354,z,2.68,.066,.083)
    panel(trim,0,2.321,z,2.68,.008,.048)
for x in (-1.292,1.292):
    panel(walnut,x,2.344,1.57,.077,.076,3.17)
    panel(trim,x,2.304,1.57,.016,.006,3.14)

# Back of the car. Sliding return door between two bookcases, handrail and
# shallow opal shades.
frame('Shell')
flat('Cloth_804538',0,-.031,1.565,8.11,3.36,.062)
for z in (1.928,2.033,2.916,3.02):
    flat('Cloth_cc9651',0,.001,z,8.04,.021,.002)
panel(walnut,0,1.22,3.198,8.09,2.49,.112)
for s in (-1,1):
    x=s*2.34
    panel(cherry,x,1.31,3.113,3.27,1.541,.09,.025)
    for y in (.136,.765,2.22):
        panel(cherry,x,y,3.072,3.35,.075,.124)
        panel(trim,x,y,3.003,3.35,.013,.022)
    for xx in [s*.691,s*3.981,s*2.321]:
        panel(cherry,xx,1.21,3.013,.07,2.42,.108,.019)
        panel(trim,xx,1.217,2.951,.012,2.28,.016)
    panel(teal,x,1.396,3.056,3.19,1.169,.07)
    lines(brass,x-1.619,x+1.619,.865,2.912,.019)
    for dx in [-1.54,0,1.54]:rod(rail,(x+dx,.865,2.91),(x+dx,.865,3.052),.024)
    # Book spines with rounded gilt headbands
    bx=s*1.538
    panel(dark,bx,1.397,3.019,1.341,1.032,.064)
    for y in (.935,1.272,1.614,1.937):
        panel(walnut,bx,y,2.991,1.386,.042,.155,.01)
        panel(trim,bx,y,2.907,1.386,.009,.011)
    for row in range(3):
        q=-.65
        while q<.519:
            w=rng.uniform(.041,.103)
            h=rng.uniform(.197,.28)
            xx=bx+q+w*.5
            col=rng.choice([sage,mat,'Cloth_bd9661',seat,teal,edge])
            y=.958+row*.338
            z=rng.uniform(2.937,2.964)
            panel(col,xx,y+h*.5,z,w-.003,h,.042)
            for yy in [y+.03,y+h-.033]:panel(trim,xx,yy,z-.023,w*.93,.007,.006)
            q+=w
    # End walls with travel artwork and brass map frames
    frame('Shell',(s*4.049,0,1.58),-90*s)
    panel(walnut,0,1.191,0,3.23,2.53,.088)
    for y in (.107,.787,2.173):
        panel(cherry,0,y,.065,3.22,.071,.092)
        panel(brass,0,y,.114,3.21,.009,.008)
    panel(cherry,0,1.49,.096,1.284,.948,.073,.06)
    panel(trim,0,1.49,.136,1.205,.892,.018,.037)
    plane('Poster_ffffff',(0,1.49,.146),1.141,.813)
    frame('Shell')
    for x in [s*3.1,s*.686]:
        rod(rail,(x,1.64,3.),(x,1.64,2.843),.024,12)
        turn(gold,(x,1.64,2.83),[(.038,-.123),(.072,-.063),(.072,.123),(.066,.133),(0,.137)],steps=24)
        for y in [-.1,.095,.114]:
            turn(brass,(x,1.64+y,2.83),[(.076,-.007),(.076,.008)],steps=24)
    for x in [s*.539,s*.588]:panel(trim,x,1.08,3.053,.019,2.16,.055)
panel(cherry,0,1.081,3.102,1.159,2.169,.099,.045)
panel(teal,0,1.074,3.036,1.002,2.067,.059,.029)
panel(trim,0,1.444,2.99,.764,1.03,.056,.084)
panel('Frost_c29463',0,1.444,2.963,.72,.992,.042,.079)
panel(cherry,0,1.45,2.927,.721,.232,.056,.02)
plane('Exit_ffffff',(0,1.45,2.895),.69,.19,-X,Y)
rod(brass,(.427,.824,2.92),(.427,1.282,2.92),.018)
for y in [.84,1.27]:rod(rail,(.427,y,2.92),(.427,y,3.04),.014)

# Wing-backed chairs upholstered in bottle green with leather piping.
# Orient the local seat forward along -Z. Reuse each chair mesh in the car.
frame('Chair')
flat(cherry,0,.283,0,.71,.611,.282,.061)
flat(trim,0,.407,0,.726,.625,.013,.045)
flat(seat,0,.5,-.043,.776,.712,.19,.084)
ring(edge,(0,.542,-.043),.765,.7,.087,[(0,0,0),(0,.008,0)],X,-Z,steps=5)
panel(cherry,0,.86,.285,.749,.988,.137,.1)
for j in range(5):
    x=(j-2)*.132
    panel(seat,x,.905,.191,.139,.738,.161,.058)
    stud(trim,x,.952,.11,.008)
panel('Hide_773d2b',0,1.296,.211,.761,.219,.235,.089)
for y in (1.212,1.372):
    lines(edge,-.33,.33,y,.115,.004)
for s in (-1,1):
    panel(cherry,s*.369,.538,-.02,.058,.371,.596,.015)
    flat(edge,s*.364,.747,-.055,.105,.642,.094,.048)
    lines(brass,s*.363-.028,s*.363+.028,.707,-.375,.009)

# Two cafe tables. The central table is a wider desk. Weighty pedestals and
# inset aprons let the seat camera look down without seeing through furniture.
for bay in (-1,0,1):
    x=bay*2.68
    frame('Tables',(x,0,0))
    width,depth,cz=(1.48,.757,.541) if bay==0 else (.946,1.232,.824)
    turn(rail,(0,0,cz),[(0,.01),(.266,.01),(.26,.045),(.11,.075),(.063,.135),(.046,.587),(.174,.693)],steps=20)
    for m,y,w,d,h in [(cherry,.702,width,depth,.09),(brass,.73,width+.008,depth+.009,.009),('Deck_a86338',.755,width,depth,.03)]:
        flat(m,0,y,cz,w,d,h,.114)
    ring(rail,(0,.7705,cz),width-.054,depth-.054,.088,[(0,0,90),(.004,0,90)],X,-Z,steps=6)
    # Pleated enamel pendants on side tables, green opaline desk light in centre
    lx=-.519 if bay==0 else 0
    z=.402
    frame('Tables',(x+lx,.77,z))
    turn(trim,(0,0,0),[(0,0),(.099,.003),(.102,.012),(.079,.022),(.064,.024),(.042,.037),(.021,.063),(.012,.095),(.012,.307)],steps=36)
    for y in [.022,.089,.241,.264]:
        turn(brass,(0,y,0),[(.012,-.006),(.021,-.002),(.021,.006),(.012,.01)],steps=24)
    if bay==0:
        arc=[(.148*cos(a),.293+.119*sin(a),0.) for a in [pi+i*pi/28 for i in range(29)]]
        chain(brass,arc,.008)
        # Extrude a semicircular glass hood with rolled rims.
        for i in range(24):
            a=(i+.5)*pi/24
            plane('Opal_377462',(0,.31+.095*sin(a),.095*cos(a)),.281,.0126,X,Y*cos(a)-Z*sin(a))
        for side in (-1,1):
            chain(rail,[(side*.142,.31+.096*sin(a),.096*cos(a)) for a in [pi*i/24 for i in range(25)]],.005)
            lines(brass,-.144,.144,.307,side*.096,.005)
            rod(trim,(side*.137,.311,0),(side*.159,.311,0),.017,18)
        rod(gold,(-.122,.307,0),(.122,.307,0),.026,28)
        flat('Glow_ffd486',0,.301,.0,.272,.175,.009,.004)
        lines(gold,-.137,.137,.298,.093,.003)
        rod(brass,(.095,.301,.039),(.095,.145,.039),.0018,6)
        turn(brass,(.095,.145,.039),[(0,-.012),(.009,-.006),(.005,.009),(0,.012)],steps=16)
    else:
        turn('Glow_ffb55a',(0,.318,0),[(.132,-.018),(.132,.003),(.092,.101),(.068,.11)],steps=64,flutes=21,amp=.0021)
        for y,r in [(.297,.134),(.325,.127),(.427,.073)]:turn(trim,(0,y,0),[(r,-.004),(r,.005)],steps=32)
        turn(trim,(0,.427,0),[(0,0),(.075,0),(.058,.016),(.018,.028),(.008,.049),(0,.05)],steps=25)
    # Tea and porcelain, gilt lip, saucer, a spoon.
    cx,cz=(-.303,.661) if not bay else (-bay*.159,.879)
    frame('Tables',(x+cx,.771,cz),15+bay*75)
    turn(pale,(0,0,0),[(0,0),(.056,0),(.091,.018),(.086,.021),(.056,.009),(0,.008)],steps=40)
    if not bay:frame('Cup',(x+cx,.771,cz),15+bay*75)
    turn(pale,(0,.01,0),[(0,0),(.031,0),(.034,.006),(.034,.013),(.049,.031),(.056,.087),(.051,.086),(.027,.012),(0,.009)],steps=40)
    turn(brass,(0,.095,0),[(.056,-.002),(.056,.002)],steps=48)
    turn('Paint_361d14',(0,.085,0),[(0,0),(.052,.001)],steps=40)
    chain(pale,[(-.044-.036*cos(a),.055+.027*sin(a),0.) for a in [-1.81+i*3.54/19 for i in range(20)]],.006)
    if not bay:frame('Tables',(x+cx,.771,cz),15+bay*75)
    lines(rail,.013,.147,.024,.059,.004)
    flat(rail,.025,.024,.059,.041,.023,.007,.011)
    # Liner notes and folded reading matter
    px,pz=(.133,.731) if not bay else (.095,1.135)
    frame('Tables',(x+px,.772,pz),-12+bay*35)
    flat(teal,0,.009,0,.347,.212,.018,.008)
    plane(book if bay>=0 else 'Pages_ffffff',(0,.019,0),.34,.205,X,-Z)
    lines(brass,-.139,.055,.024,.087,.004)
# Artwork for the late set and doorway
def card(size,bg):
    global pic,pen
    pic=Image.new('RGB',size,bg)
    pen=ImageDraw.Draw(pic)
def text(x,y,t,n,colour='#eacce0',face='DejaVuSans'):
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/'+face+'.ttf',n)
    pen.text((x,y),t,fill=colour,font=font,anchor='mm')
card((768,212),'#243f3c')
pen.rectangle((10,10,757,201),outline='#c69d58',width=4)
text(384,70,'S L E E P E R    0 7',54,'#e6c481')
text(384,145,'RETURN TO COMPARTMENT',34,'#d5c8a7')
pic.save(game/'media/exit.png')
card((800,480),'#163131')
pen.rectangle((12,12,787,467),outline='#e4b376',width=3)
pen.ellipse((469,49,725,305),fill='#e59c4d')
for i,col in enumerate(['#b47144','#884a36','#552d2d','#2b282b']):
    pen.polygon([(355,450)]+[(355+k,223+i*44+35*sin(k/64+2*i)) for k in range(410)]+[(764,450)],fill=col)
text(202,96,'02   /   37',40,'#e0a459')
text(202,215,'Late Set',73,'#ead6a4','DejaVuSerif')
text(203,359,'STEREO    ●    FM',28,'#ceb177')
pic.save(game/'media/songbook.png')
save(game/'world/lookout.glb')
