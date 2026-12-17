"""Private sleeper. Import at the end of cabin.py to share the same mesh assembly."""
from mesh import *
wood='Wood_804527'
trim='Wood_44271c'
oak='Wood_a4613e'
bronze='Brass_d0a573'
iron='Metal_524b43'
chrome='Metal_b5a68b'
dark='Matt_151d21'
cream='Matt_d9cdae'
green='Cloth_345552'
leather='Leather_613825'
pale='Cloth_ded2b2'
jade='Matt_2e4b49'
lamp='Ceiling_ffd491'
def box(m,x,y,z,w,h,d,r=.007):
    slab(m,(x,y,z),w,h,d,r,steps=3)
def top(m,x,y,z,w,d,h,r=.007):
    slab(m,(x,y,z),w,d,h,r,U=X,V=-Z,steps=4)
def pipe(m,p,q,r):
    rod(m,p,q,r,12)
def border(m,x,y,z,w,h,r=.025,edge=.006):
    ring(m,(x,y,z),w,h,r,[(0,0,90),(edge,.002,90)],steps=6)
def case(x,y,z,w,h,d):
    box(leather,x,y,z,w,h,d,.039)
    border('Leather_a96f48',x,y,z+d*.5+.001,w-.021,h-.021,.032,.006)
    for s in [-1,1]:
        xx=x+s*w*.294
        box(trim,xx,y,z,.054,h+.006,d+.004,.008)
        box(bronze,xx,y+h*.13,z+d*.5+.006,.055,.043,.009)
        box(trim,xx,y+h*.13,z+d*.5+.011,.038,.03,.002)
        for yy in (-1,1):
            box(iron,x+s*(w/2-.026),y+yy*(h/2-.029),z+d*.5,.047,.046,.012,.013)
    chain(iron,[(x-.078,y+h*.5,z),(x-.078,y+h*.5+.038,z),(x+.078,y+h*.5+.038,z),(x+.078,y+h*.5,z)],.01)
    pipe(leather,(x-.067,y+h*.5+.04,z),(x+.067,y+h*.5+.04,z),.013)
def print_frame(name,x,y,z,w,h):
    box(trim,x,y,z,w+.042,h+.046,.038,.011)
    box(cream,x,y,z+.02,w+.019,h+.022,.004,.006)
    border(bronze,x,y,z+.023,w+.028,h+.034,.009,.003)
    plane(name+'_ffffff',(x,y,z+.024),w,h)
# Shell, rounded crown, bedside panelling and contrasting floor runner
frame('Shell')
box('Carpet_66423a',0,-.05,1.605,2.87,.10,3.255,0)
box('Linen_baa984',0,2.365,1.614,2.89,.145,3.29,0)
for s in [-1,1]:
    box(wood,1.456*s,1.145,1.6,.09,2.34,3.27,0)
    box(trim,1.39*s,.095,1.6,.054,.175,3.19)
    box(bronze,1.36*s,.178,1.6,.006,.006,3.19,0)
    for x in (.35,.373):
        box('Cloth_c59764',x*s,.002,1.985,.008,.002,2.42,0)
    for x in (.37,1.07):
        box(trim,s*x,2.279,1.58,.032,.034,3.17)
        box(bronze,s*x,2.26,1.58,.005,.004,3.15,0)
    for z in (.095,1.24,2.32,3.095):
        box(trim,1.39*s,1.20,z,.039,2.15,.038)
        box(bronze,1.368*s,1.2,z,.004,2.125,.004,0)
    box(trim,1.354*s,2.2,1.59,.128,.167,3.199,.024)
    box(oak,1.333*s,2.117,1.59,.155,.031,3.199)
    box(bronze,1.254*s,2.125,1.59,.009,.006,3.199,0)
    for y in (.74,1.84):
        box(trim,s*1.384,y,1.59,.054,.054,3.18)
        box(bronze,s*1.355,y,1.59,.005,.009,3.16,0)
# Table foot & seat at end of table, tucked in to leave aisle free
pipe(iron,(0,.023,.481),(0,.722,.481),.052)
turn(bronze,(0,0,.481),[(0,.015),(.145,.015),(.145,.032),(.08,.055),(.04,.09)])
top(trim,.02,.247,.961,.82,.442,.436,.068)
top('Weave_365957',.02,.49,.97,.848,.475,.143,.077)
top('Leather_a9663e',.02,.508,.97,.851,.478,.009,.077)
for x in (-.235,.264):box(bronze,x,.291,1.184,.058,.022,.014)
# Overhead frosted dome luminaire and two air vents
for m,y,w,h,d in [(trim,2.271,.43,.04,.811),(bronze,2.247,.407,.017,.789),(iron,2.228,.38,.03,.768),(lamp,2.205,.344,.045,.736)]:
    top(m,0,y,1.599,w,d,h,.09)
for z in (1.343,1.853):top(bronze,0,2.18,z,.35,.01,.011,.003)
for z in (.33,2.858):
    top(iron,0,2.286,z,.522,.22,.013,.042)
    for j in range(14):top(dark,.032*(j-6.5),2.277,z,.018,.145,.005,.008)
# Left of the seat, hanging leather coat, brass hooks and tall fluted cabinetry
frame('Hooks',(-1.405,0,3.195),90)
for x in (.26,.75,1.15):
    box(oak,x,1.49,.024,.399,.631,.036,.026)
    border(trim,x,1.49,.045,.354,.576,.026,.009)
    box(iron,x,1.723,.057,.063,.122,.018,.012)
    chain(bronze,[(x,1.687,.058),(x,1.68,.117),(x,1.69,.152),(x,1.736,.172)],.011)
    rod(bronze,(x,1.723,.167),(x,1.754,.167),.016)
    for j in range(6):box(trim,x+.045*(j-2.5),.529,.025,.023,.51,.015,.007)
for s in [-1,1]:
    pipe(oak,(.81,1.697,.158),(.81+s*.24,1.57,.158),.021)
    box('Cloth_484234',.81+s*.094,1.068,.142,.21,1.031,.167,.091)
    box('Cloth_554f42',.81+s*.20,1.19,.164,.105,.746,.197,.049)
    chain('Cloth_776450',[(.81+s*.12,1.57,.159),(.81+s*.088,1.61,.245),(.81+s*.083,1.53,.276),(.81+s*.023,1.29,.252)],.029)
    box('Cloth_34332f',.81+s*.118,.84,.233,.124,.135,.019,.014)
for i in range(5):pipe(iron,(.788,1.24-.11*i,.224),(.788,1.24-.11*i,.233),.009)
# Basket shelf over the bench. Two leather bags and furled soft luggage.
frame('Rack',(-1.39,0,1.95),90)
for j in range(6):pipe(chrome,(.02,1.77,.153+j*.08),(1.8,1.77,.153+j*.08),.01)
for x in (.02,.90,1.8):
    box(iron,x,1.774,.336,.035,.034,.54)
    chain(bronze,[(x,2.08,.122),(x,1.775,.592),(x,1.775,.62),(x,1.87,.62)],.012)
pipe(bronze,(.006,1.872,.62),(1.82,1.872,.62),.012)
case(.464,1.927,.367,.68,.278,.338)
case(1.324,1.913,.371,.534,.256,.299)
# Bed base with handle pulls, inset drawers, welt and fitted sheet
frame('Berth')
top(trim,.986,.20,1.327,.848,2.109,.353,.039)
for z in (.657,1.32,1.986):
    box(wood,.551,.237,z,.02,.21,.625)
    pipe(bronze,(.52,.261,z-.077),(.52,.261,z+.077),.012)
    for j in (-1,1):pipe(bronze,(.52,.261,z+j*.064),(.563,.261,z+j*.064),.009)
top('Linen_ddd1b5',.986,.435,1.327,.821,2.098,.152,.078)
top('Cloth_a49070',.986,.466,1.327,.824,2.103,.007,.067)
box(trim,.983,.516,2.407,.839,.905,.052,.018)
box('Leather_603b2b',.982,.688,2.367,.813,.474,.092,.076)
for i in range(6):box('Leather_805039',.664+i*.127,.702,2.323,.123,.413,.047,.051)
box(bronze,.987,.955,2.41,.835,.013,.052)
# Lofted cushion with a pinched edge, creases, rolled seams
def surface(m,fn,nu,nv):
    def P(u,v):return np.asarray(fn(u,v))
    for j in range(nv+1):
        v=j/nv
        for i in range(nu+1):
            u=i/nu
            n=np.cross(P(u,v+.0001)-P(u,v-.0001),P(u+.0001,v)-P(u-.0001,v))
            k=vertex(m,P(u,v),n,u,v)
            if i*j:join(m,k-nu-2,k-1,k,k-nu-1)
def pillow(u,v):
    a=u*2-1;b=v*2-1
    f=max(0,(1-a*a)*(1-b*b))
    return (.978+.361*a*(1-.058*b*b)+b*.026,.554+.119*f**.48+.038*b+.012*sin(u*43+b)*b*b+.012*sin(v*27)*a*a,2.079+.202*b*(1-.08*a*a)-a*.021)
surface('Linen_f5e7cf',pillow,46,32)
top(pale,.981,.53,2.083,.676,.36,.067,.068)
chain('Linen_b8a784',[pillow(u,0) for u in np.linspace(0,1,49)],.004,6)
frame('Duvet')
def quilt(u,v):
    a=u*2-1
    x=.96+.460*a
    z=.33+1.537*v+.032*cos(7*u+1)+.052*a*v*v
    ripple=.017*sin(19*u+2*sin(v*8))+.013*cos(12*u+v*9)+.009*sin(31*u+11*v)+.006*cos(61*u-6*v)
    y=.584+.055*(1-a*a)+ripple-.184*max(0,1-8.3*u)**1.6-.045*max(0,1-14*v)
    y-=.009*abs(cos(v*24+sin(4*u)))**12
    return x,y,z
surface('Quilt_41615c',quilt,77,82)
for v,c in [(.122,pale),(.135,pale),(.807,bronze),(.818,pale)]:
    chain(c,[quilt(u,v) for u in np.linspace(0,1,65)],.0024,6)
def cuff(u,v):
    x,y,z=quilt(u,.84+.176*v)
    return x,y+.004+.03*sin(pi*v)+.011*cos(u*5),z+.02*cos(11*u)*v
surface('Linen_ebdbba',cuff,65,18)
for v in (.04,.09,.992):chain('Cloth_988364',[cuff(u,v) for u in np.linspace(0,1,65)],.003,6)
surface('Quilt_38504b',lambda u,v:(quilt(u,1)[0],quilt(u,1)[1]-.128*v,quilt(u,1)[2]+.011*sin(v*pi)),52,6)
# Bedside cabinet. The top accepts the portable receiver.
frame('Nightstand')
box(wood,.997,.413,2.797,.778,.788,.559,.028)
top(trim,.997,.828,2.784,.829,.613,.068,.041)
top(oak,.997,.86,2.784,.819,.61,.014,.041)
for i in range(3):
    box(trim,.603,.21+i*.228,2.793,.025,.212,.502)
    box(oak,.585,.21+i*.228,2.793,.012,.183,.465)
    pipe(bronze,(.556,.21+i*.228,2.73),(.556,.21+i*.228,2.856),.011)
frame('Prints',(1.392,0,0),-90)
print_frame('Poster',1.54,1.338,.029,.953,.508)
for i in range(3):
    box(trim,2.79,1.38+i*.123,.09,.515,.022,.168)
    box('Matt_c7bb97',2.79,1.442+i*.123,.047,.468,.105,.016,.008)
    plane('Stamps_ffffff',(2.79,1.443+i*.123,.059),.461,.098)
# Rounded brass clock above the bedside. Hands turn independently.
frame('Clock',(1.32,1.352,2.205),-90)
turn(iron,(0,0,-.084),[(0,0),(.144,0),(.152,.012),(.15,.113),(.143,.12),(0,.12)],axis=Z,steps=56)
turn(bronze,(0,0,.032),[(.15,0),(.145,.01),(.131,.012),(.128,.002)],axis=Z,steps=56)
turn('Face_e3d4b0',(0,0,.036),[(0,0),(.129,0),(.129,.002),(0,.002)],axis=Z,steps=56)
for i in range(60):
    v=np.array((cos(i*TAU/60),sin(i*TAU/60),0.))
    pipe(dark,v*(.101 if i%5==0 else .115)+Z*.039,v*.123+Z*.039,.003 if i%5==0 else .00145)
for id,l in [('Hour',.071),('Minute',.096)]:
    frame(id)
    box(dark,0,l/2,0,.009,l,.003,.004)
    pipe(bronze,(0,0,-.001),(0,0,.006),.009)
# Fluted thermos flask and pouring arc
frame('Flask')
turn('Metal_4b6657',(0,0,0),[(0,0),(.042,0),(.048,.014),(.048,.233),(.042,.25),(.032,.26),(0,.261)],steps=48)
for y in (.014,.219,.25):turn(chrome,(0,y,0),[(.048,0),(.049,.002),(.049,.012),(.046,.015)],steps=44)
turn(iron,(0,.26,0),[(0,0),(.034,.001),(.035,.024),(.027,.029),(0,.029)],steps=28)
chain(iron,[(-.041,.057,0),(-.077,.075,0),(-.077,.19,0),(-.041,.199,0)],.008)
box(bronze,0,.153,.048,.024,.039,.002,.005)
frame('Pour')
pipe('Tea_995426',(0,0,0),(0,1,0),.0035)
# Transom and rear wall, a real opening to a short illuminated corridor
frame('Bulkhead',(0,0,3.19),180)
for s in [-1,1]:
    box(wood,.924*s,1.153,-.04,1.008,2.32,.108,0)
    box(trim,.44*s,1.024,.022,.07,2.077,.105)
    box(bronze,.413*s,1.03,.077,.008,2.035,.006,0)
    for x in (.68,.95,1.22):
        box(oak,s*x,1.39,.021,.25,.813,.029)
        border(trim,s*x,1.39,.039,.221,.746,.018,.007)
    for y in (.165,.873,1.916):
        box(trim,s*.922,y,.041,.946,.065,.056)
    box('Panel_728379',.538*s,1.15,.054,.106,.194,.022,.012)
    box(cream,.538*s,1.17,.076,.036,.059,.032)
box(trim,0,2.185,0,1.01,.324,.151,.029)
box(bronze,0,2.032,.082,.975,.012,.012)
frame('Door',(0,0,3.156),180)
box(trim,0,1.01,0,.844,2.02,.046,.023)
box(jade,0,1.01,.022,.794,1.963,.018,.018)
border(bronze,0,1.01,.033,.762,1.924,.023,.008)
box(iron,0,1.436,.04,.65,.888,.033,.057)
box('Frost_ffe2ae',0,1.435,.053,.606,.839,.022,.042)
border(bronze,0,1.436,.068,.623,.86,.048,.009)
box(trim,0,.505,.035,.626,.757,.018,.024)
box(wood,0,.505,.045,.587,.708,.017,.023)
for z in (.203,.245,.287,.329,.371,.413):box(iron,0,z,.061,.413,.016,.018)
box(bronze,.284,.917,.064,.082,.24,.014,.015)
pipe(iron,(.284,.845,.111),(.284,1.001,.111),.013)
for y in (.845,1.):pipe(bronze,(.284,y,.071),(.284,y,.115),.017)
box(bronze,0,1.438,.075,.294,.115,.018,.018)
plane('Number_ffffff',(0,1.438,.085),.278,.104)
frame('Passage',(0,0,4.317),180)
box(jade,0,1.18,0,8.,2.4,.14,0)
box(trim,0,-.06,.58,8.,.115,1.39,0)
box(cream,0,2.17,.58,8.,.052,1.39,0)
for y in (.131,.844,1.87):
    box(trim,0,y,.116,8.,.061,.064)
pipe(bronze,(-3,.81,.249),(3,.81,.249),.016)
for i in range(-2,3):
    x=i*1.4
    box(iron,x,1.35,.087,1.246,.834,.067,.083)
    box('HallGlass_233e54',x,1.35,.123,1.162,.754,.029,.072)
    box(bronze,x,1.64,.156,1.17,.023,.012)
    box(iron,x+.67,1.102,.154,.064,2.117,.058)
    box(bronze,x+.67,1.102,.187,.006,2.117,.007,0)
    pipe(bronze,(x,.818,.122),(x,.818,.252),.013)
    box('Sconce_ffcc81',x+.59,1.963,.307,.482,.068,.084,.024)
