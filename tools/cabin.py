"""02:37 • Detailed compartment kit. Run from any directory."""
from pathlib import Path
from mesh import *
out=Path(__file__).resolve().parents[1]/'game/world'
brass='Brass_c89354'
nickel='Metal_837468'
dark='Metal_363533'
rubber='Matt_191a1b'
oak='Wood_965935'
trim='Wood_583524'
wall='Wood_79492c'
paint='Matt_435453'
cream='Matt_e8d6ab'
cloth='Cloth_284342'
leather='Leather_462e21'
piping='Leather_90684b'
def board(material,x,y,z,w,h,d,rad=.008):
    slab(material,(x,y,z),w,h,d,rad)
def flat(m,x,y,z,w,d,h,r=.008,b=0):
    slab(m,(x,y,z),w,d,h,r,b,X,-Z)
def screw(x,y,z,r=.006,m=brass):
    rod(m,(x,y,z),(x,y,z+.003),r)
    board(dark,x,y,z+.0032,r*1.46,.001,.0004,0)

# A continuous curved rubber seal and a rolled metal frame, set into walnut.
frame('Window')
p=(0,1.306,.0)
ring(wall,p,3.96,3.12,1.238,[(0,0,90),(1.092,0,90)],steps=24)
for m,profile in [
    (trim,[(0,.0,0),(.009,.028,28),(.025,.036,77),(.048,.036,90),(.055,.032,124)]),
    (brass,[(.033,.036,0),(.035,.039,80),(.038,.039,100),(.041,.036,155)]),
    (nickel,[(.054,.032,78),(.062,.037,83),(.078,.037,90),(.094,.023,132),(.111,-.016,165)]),
    (rubber,[(.108,-.016,70),(.115,-.009,90),(.124,-.009,109),(.130,-.034,178)]),
    (dark,[(.076,.039,100),(.081,.033,135),(.085,.033,118)])]:
    ring(m,p,1.916,1.078,.217,profile,steps=18)
for s in (-1,1):
    for j in range(7): screw((j-3)*.221,1.306+s*.47,.037,.004,nickel)
    for y in (1.022,1.30,1.58): screw(.89*s,y,.038,.004,nickel)
    board(trim,1.273*s,1.28,.011,.028,2.6,.047)
    board(brass,1.273*s,1.28,.036,.005,2.6,.002,0)
board(trim,0,.786,.046,1.973,.05,.17)
board(brass,0,.808,.124,1.95,.006,.012,.003)
for y in (.59,.619,1.91,1.95,2.13):
    board(trim,0,y,0,3.7,.021,.054)
board('Matt_2b3538',0,2.21,0,3.7,.251,.048)
for k in range(22):
    board(dark,(k-10.5)*.067,2.18,.025,.049,.065,.005)
# Ceiling shell in berth.py
# compartment nameplate and blind rail
board(dark,0,1.841,.052,.334,.071,.011)
board(brass,0,1.841,.058,.326,.065,.006)
plane('Plate_ffffff',(0,1.841,.0615),.31,.054)
for s in [-1,1]: screw(.154*s,1.841,.062,.004)
rod(brass,(-1.24,1.856,.113),(1.24,1.856,.113),.012)
frame('Pane')
plane('Glass_ffffff',(0,1.306,-.036),1.762,.932)

# Double pleat curtains; UV.x is distance from wall. Vertex shader draws the free edge.
for s,name in [(-1,'DrapeLeft'),(1,'DrapeRight')]:
    frame(name)
    for m,lo,hi,extra in [('Velvet_37524e',0,1,0),('Hem_8e7051',.027,.033,.001),('Hem_8e7051',.967,.97,.001),('Hem_b39265',.974,.977,.002)]:
        rows=36 if not extra else 2
        cols=160
        for j in range(rows+1):
            v=lo+(hi-lo)*j/rows
            for i in range(cols+1):
                u=i/cols
                a=u*TAU*10+.45*sin(v*6+u*8)+.26*sin(12*u)
                fold=.026*cos(a)+.005*sin(a*2)+.008*sin(u*21)
                zz=.138+fold+.013*sin(v*3)+extra
                xx=s*(1.212-u*(.445-.111*sin(v*pi)**1.2+.023*cos(v*TAU)))
                yy=1.841-1.15*v+.008*sin(u*35)*v
                n=np.array([-s*sin(a)*1.6,-.03*cos(a),.41])
                k=vertex(m,(xx,yy,zz),n,u,v)
                if i*j: join(m,k-cols-2,k-cols-1,k,k-1,s<0)
    for i in range(11):
        xx=s*(1.212-i*.046)
        chain(brass,[(xx,1.854+.029*cos(a),.113+.029*sin(a)) for a in np.linspace(0,TAU,18)],.003)
# Side seating: upholstered bench, welt cords, fluting and leather crown
for s in [-1]:
    frame('Bench',(.977*s,0,0),-90*s)
    # local Z faces aisle
    board(trim,s*.94,.406,-.03,1.9,.39,.43,.038)
    board('Weave_274242',s*.95,.588,-.054,1.82,.235,.58,.096)
    for i in range(10):
        a=s*(.172+i*.172)
        board('Weave_2a4141',a,1.015,-.237,.174,.87,.224,.073)
        board(cloth,a+s*.086,1.02,-.133,.009,.714,.015,.004)
    board(leather,s*.953,1.507,-.186,1.81,.276,.27,.099)
    for yy,zz in [(.658,.212),(.521,.212),(1.407,-.068),(1.577,-.054)]:
        rod(piping,(s*.105,yy,zz),(s*1.804,yy,zz),.006)
    board(trim,s*.94,1.675,-.27,1.905,.056,.195,.021)
    board(brass,s*.94,1.68,-.17,1.884,.008,.014,.004)
    board(paint,s*.94,1.97,-.328,1.919,.59,.122,.014)
    board(wall,s*.94,2.261,-.247,1.95,.069,.33,.013)
    for a in (.28,1.1,1.65):
        screw(s*a,1.674,-.166)
    board(trim,s*.095,1.015,-.214,.081,.857,.26,.038)
    board(brass,s*.095,1.024,-.081,.023,.721,.009,.008)
    for y in (.718,1.302):screw(s*.095,y,-.074,.006)
    # hanging woven antimacassar
    if s==1:
        board('Weave_ab9671',.805,1.498,-.046,.38,.296,.035,.017)
        for y in (1.368,1.374,1.389):
            board('Cloth_6d5241',.805,y,-.026,.378,.003,.002,.001)
        for i in range(31):
            xx=.62+i*.012
            rod('Cloth_a38467',(xx,1.35,-.046),(xx+.002,1.334,-.041),.002,6)
frame('Table')
flat(trim,0,.716,.44,1.384,.82,.076,.092,.016)
flat(brass,0,.739,.44,1.387,.826,.009,.09,.003)
flat('Deck_975633',0,.755,.44,1.38,.82,.03,.089,.009)
ring('Brass_af7337',(0,.7704,.44),1.317,.757,.06,[(0,0,90),(.002,0,90)],X,-Z)
ring('Wood_583721',(0,.7703,.44),1.302,.742,.054,[(0,0,90),(.001,0,90)],X,-Z)
# Heater grille below window
board(dark,0,.392,.086,1.23,.354,.09,.03)
for j in range(10): board(nickel,0,.26+.029*j,.133,1.14,.011,.02,.005)
# Heavy, low brass base and turned column. A hooked neck suspends a silk shade.
frame('Lamp',(.102,-.073,-.034))
cx=-.637
foot=(-.682,.843,.337)
turn(dark,foot,[(0,0),(.092,0),(.098,.006),(.098,.011),(.094,.014),(0,.016)],steps=80)
turn(brass,foot,[(0,.013),(.094,.013),(.096,.015),(.093,.021),(.086,.024),(.078,.025),(.074,.031),(.051,.034),(.038,.042),(.032,.048),(.032,.058),(0,.058)],steps=80)
turn(dark,foot,[(0,.054),(.031,.054),(.032,.061),(.026,.065),(.019,.068),(.016,.076),(.014,.135),(.012,.18),(.011,.205),(0,.211)])
for h in [.087,.096,.122]:
    rod(brass,(-.682,.843+h,.337),(-.682,.847+h,.337),.016,30)
rod(brass,(-.682,1.04,.337),(-.682,1.50,.337),.0105,24)
for y in (1.056,1.425,1.492):
    turn(brass,(-.682,y,.337),[(0,-.021),(.015,-.018),(.018,-.006),(.018,.007),(.012,.021),(0,.022)])
chain(brass,[(-.682,1.493,.337),(-.681,1.535,.337),(-.671,1.551,.337),(cx,1.551,.337),(cx,1.52,.337)],.009)
turn(dark,(cx,1.514,.337),[(0,-.03),(.043,-.02),(.044,0),(.023,.017),(0,.017)])
turn('Silk_ffca75',(cx,1.354,.337),[(.123,0),(.12,.01),(.067,.146),(.062,.154)],steps=192,flutes=48,amp=.0022)
turn('Glow_ffe8ad',(cx,1.354,.337),[(0,.002),(.117,0),(.12,.004)])
for y,r in [(1.354,.127),(1.363,.124),(1.50,.07),(1.51,.067)]:
    turn(brass,(cx,y,.337),[(r-.005,-.003),(r,-.003),(r+.001,0),(r,.003),(r-.005,.003)],steps=80)
for j in range(29):
    turn(brass,(-.56,1.346-j*.006,.354),[(0,-.003),(.0026,0),(0,.003)],steps=8)
turn(brass,(-.56,1.167,.354),[(0,-.013),(.009,-.011),(.009,-.004),(.004,.01),(0,.01)])
# Table receiver, metal edge mouldings, perforated grille, glass scale and knurled knobs.
frame('Receiver',(.303,.77,.297),-14)
for x in [-.154,.154]:
    for z in [-.062,.062]: flat(rubber,x,.011,z,.05,.042,.022)
board('Wood_643922',0,.124,0,.446,.215,.167,.023)
board('Metal_b89257',0,.124,.081,.436,.205,.013,.019)
board('Matt_29302b',0,.124,.09,.424,.195,.01,.017)
board('Metal_c8ac7a',-.11,.124,.096,.175,.168,.01,.009)
plane('Grille_ffffff',(-.11,.124,.102),.17,.161)
for y in [.061,.188]:
    for x in [-.183,-.037]: screw(x,y,.103,.0035)
board(dark,-.112,.088,.106,.086,.022,.008,.003)
plane('Brand_fffffe',(-.112,.088,.111),.083,.018)
board(brass,.096,.161,.097,.19,.085,.011,.009)
board(rubber,.096,.161,.104,.184,.079,.008,.006)
plane('Tuner_ffffff',(.096,.161,.109),.176,.071)
for i in range(5):
    board(cream,.033+i*.029,.108,.102,.024,.009,.018,.003)
for x in (.036,.154):
    for radius,z,m in [(.031,.098,brass),(.027,.106,dark),(.021,.117,nickel),(.019,.12,'Metal_c79d67')]:
        rod(m,(x,.066,z),(x,.066,z+.01),radius,40)
    for a in np.linspace(0,TAU,38):
        dx,dz=cos(a)*.026,sin(a)*.026
        rod(dark,(x+dx,.066+dz,.109),(x+dx,.066+dz,.119),.0012,6)
    board(rubber,x,.079,.131,.002,.009,.001,0)
rod('Pilot_ff8c41',(.096,.066,.096),(.096,.066,.1),.004)
for s in (-1,1):
    board(brass,s*.15,.236,0,.026,.022,.041,.007)
    rod(dark,(s*.15,.24,.0),(s*.135,.271,.0),.012)
rod(leather,(-.143,.27,0),(.143,.27,0),.015)
rod(brass,(-.129,.283,0),(.129,.283,0),.002)
# Mug with glaze rings, rolled lip, tea and coaster
frame('Tea',(-.285,.77,.457),-4)
turn('Leather_492c1d',(0,0,0),[(0,0),(.079,.001),(.08,.005),(.078,.008),(0,.008)],steps=80)
turn('Ceramic_e9d7b2',(0,.008,0),[(0,0),(.038,0),(.04,.004),(.04,.008),(.046,.016),(.052,.119),(.051,.122),(.047,.12),(.044,.02),(0,.016)],steps=80)
for height,r in [(.031,.0468),(.036,.0471),(.128,.052)]:
    turn('Ceramic_215052',(0,height,0),[(r-.001,-.002),(r+.0006,-.002),(r+.0006,.001),(r-.003,.003)],steps=80)
turn('Tea_402115',(0,.114,0),[(0,0),(.0465,0),(.047,.001)],steps=64)
chain('Ceramic_decca8',[(-.044-.043*cos(a),.077+.036*sin(a),0) for a in np.linspace(-1.66,1.66,29)],.0075,14)
# Quiet physical details: printed ticket, linen-bound book and pencil
frame('Book',(.395,.77,.643),-17)
for y,h,m in [(.003,.006,cloth),(.019,.027,'Matt_c5ad87'),(.034,.005,cloth)]:
    flat(m,0,y,0,.264,.175,h,.005)
for i in range(5): board('Matt_977b56',0,.009+i*.005,.0878,.25,.0005,.001,0)
plane('Cover_ffffff',(0,.037,0),.256,.167,X,-Z)
rod('Leather_233739',(-.13,.02,-.087),(-.13,.02,.087),.019)
rod('Matt_dfac5a',(-.093,.045,.068),(.095,.045,.06),.005,6)
rod(brass,(.081,.045,.061),(.103,.045,.06),.0054)
frame('Paper',(-.059,.771,.628),11)
flat('Matt_edd8ab',0,.001,0,.248,.11,.0016,.002)
plane('Ticket_ffffff',(0,.002,0),.245,.108,X,-Z)

# True 3D roadside silhouettes, distant depth planes
for name,z in [('Horizon',-770),('District',-210),('Apartments',-83)]:
    frame(name)
    plane(name+'_ffffff',(0,0,z),-z*5,-z*2)
frame('Pole')
mast='Unlit_0c1825'
for x in [-.096,.096]:
    board(mast,x,0,0,.062,11,.146,0)
for i in range(21):
    y=i*.5-5
    rod(mast,(-.09,y,0),(.09,y+.36,0),.021,5)
board(mast,0,2,.15,.56,.14,.28,0)
for h in [1.7,2,2.3]:
    rod(mast,(0,h,0),(0,h,.6),.053,8)
    rod('Unlit_344250',(0,h,.47),(0,h,.59),.08,8)
board('Unlit_544532',0,-1.35,.13,.29,.137,.01,0)
frame('Lines')
for y in [-2.26,-2.01,-1.78,1.88,2.23]:
    board(mast,0,y,-9.,60,.019,.017,0)
for y in (-2.03,-1.81):
    board(mast,0,y,-5,35,.081,.082,0)
# Steel bridge approaches, lit only by maintenance fixtures.
frame('Bridge')
for i in range(13):
    x=6*i-36
    board(mast,x,.0,0,.32,11,.37,0)
    board('Unlit_182430',x-.139,0,.194,.039,11,.028,0)
    rod(mast,(x,-4,0),(x+5.94,4,0),.128,6)
    board('Unlit_172431',x,1.89,.182,.66,.28,.31,0)
    board('Unlit_da9758',x,1.83,.35,.52,.07,.01,0)
for y in (-1.32,-.78,2.7):
    board(mast,0,y,.13,72,.145,.24,0)
    board('Unlit_23303b',0,y+.062,.25,72,.023,.02,0)
board(mast,0,-1.92,.11,72,1.11,.29,0)
# Additional hardware behind upper trim
frame('Window')
for x in [-.62,.62]:
    board(nickel,x,1.733,.03,.128,.026,.026,.009)
    for t in [-.051,.051]:screw(x+t,1.733,.044,.004)
    board(dark,x,1.717,.045,.067,.041,.016,.005)
    board(brass,x,1.711,.059,.044,.021,.026,.004)
import berth
save(out/'sleeper.glb')
