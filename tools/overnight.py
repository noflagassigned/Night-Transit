"""Six further sessions for the receiver plus interior foley. No sampled sources."""
import numpy as np
from functools import lru_cache
import score
from score import SR, time, tau, filt, write, room, mix
from programme import instrument, major, lounge

# File, bpm, key offset, beats to bar, harmony (two bars to a change),
# motifs (a single gesture, then a longer reply). The bridge changes registers.
pieces=[
 ('signal',74,-2,4,'0245 2301 6451 0241 5320 7202 1450 2143 0451 1202 0215 0240','1321 2143 3241 2102'),
 ('halogen',65,2,4,'5421 2302 5131 4272 1401 5763 6321 5421 5245 1214 5102','3120 1312 3412 0132'),
 ('shoals',46,0,4,'4035 3051 5324 2316 5405 0212 0512 4034','2101 3201 2420 1103'),
 ('cirrus',53,-4,4,'0264 1204 5137 2014 6450 4025 0246 0124 5022','3412 4321 2311 0134'),
 ('linenroom',69,1,3,'0365 2013 4270 5210 1450 3720 6361 2534 0541 3571 4365 2013 4270 5210 0650','3212 2131 4320 3423'),
 ('terrace',76,-3,4,'1030 6251 4721 2410 3015 2401 2140 7343 2401 4750 1030 1240','0310 2132 3210 1023')]
@lru_cache(maxsize=96)
def sound(id,n,d):
    if id not in ('felted','vibes','haze','pulse'):return instrument(id,n,d)
    x=time(d+3.8)
    p=tau*x*440*2**((n-69)/12.)
    if id=='felted':
        # Hammer, two differently damped strings and an inharmonic upper partial.
        body=np.sin(p)+.47*np.sin(1.00097*p)+.29*np.sin(2.003*p)*np.exp(-1.4*x)
        body+=.14*np.sin(3.012*p)*np.exp(-4*x)+.052*np.sin(5.07*p)*np.exp(-9*x)
        env=(1-np.exp(-88*x))*np.exp(-.83*x-3.2*np.maximum(0,x-d))
    elif id=='vibes':
        body=np.sin(p)+.1*np.sin(3.98*p)*np.exp(-4*x)
        env=(1-np.exp(-49*x))*(.84+.1*np.cos(26*x))*np.exp(-.47*x-2*np.maximum(0,x-d))
    elif id=='haze':
        body=np.sin(p+.35*np.sin(x*1.8))+.47*np.sin(p*.499+.2*np.cos(x*1.35))+.16*np.sin(2*p)
        env=(1-np.exp(-.53*x))*np.exp(-1.64*np.maximum(x-d,0))
    else:
        body=np.tanh(np.sin(p)+.48*np.sin(2.001*p)+.26*np.sin(3*p))
        env=(1-np.exp(-45*x))*np.exp(-1.56*x-5*np.maximum(x-d,0))
    return (body*env*np.clip((x[-1]-x)*8,0,1)).astype('f')

def render(i):
    name,bpm,shift,b,h,m=pieces[i]
    kind=i//2
    h=h.split()
    m=m.split()
    tick=60/bpm
    a=np.zeros((round(len(h)*b*8*tick*SR),2),'f')
    rng=score.rng=np.random.default_rng(23402+i)
    def add(id,n,beat,hold,gain,pan=0.):
        mix(a,tick*beat+rng.normal(0,.008),sound(id,n+shift,round(tick*hold,2)),gain*rng.uniform(.90,1.06),pan)
    for bar,path in enumerate(h):
        stage=bar/len(h)
        lift=.16<stage<.46 or .65<stage<.91
        middle=.46<=stage<.65
        for j,degree in enumerate(path):
            root,v=(lounge if kind==2 else major)[int(degree)]
            base=(bar*8+2*j)*b
            def play(id,n,t,d,g,p=0):add(id,n,t+base,d,g,p)
            if kind==0:
                for k in range(4):play(('haze','fog')[i%2],v[k],k*.073,7.3,.106,(-1)**k*.47)
                if 0<bar<len(h)-1:
                    play('sub',root,0,4.71,.34)
                    play('sub',root+7,5.65,1.58,.133)
                if lift:
                    for at,k in [(0,0),(1.5,1),(3,2),(3.5,3),(5.5,1),(7,2)]:
                        play('pulse',v[k]-12,at,.72,.117,.3)
                    x=time(.67)
                    drum=np.sin(tau*(46*x+1.05*(1-np.exp(-26*x))))*np.exp(-8*x)*(1-np.exp(-142*x))
                    for t in ([0,4,6.51] if j!=3 else [0,3,4]):mix(a,(base+t)*tick,drum,.23)
                    for t in (1.,2.,3.5,6.,7.5):
                        brush=filt(rng.normal(size=len(x)),[970,4500],'bandpass')*np.exp(-17*x)*(1-np.exp(-62*x))
                        mix(a,(base+t)*tick,brush,.077,.28)
            elif kind==1:
                for k in range(4):
                    play('haze' if k!=3 else 'glass',v[k],k*.812,8.3,.097,(-1)**k*.58)
                if bar%3!=2:play('fog',root+12,.5,8.5,.198)
                if lift:play('vibes',v[4],4.32,3.56,.149,-.2)
            else:
                for beat in [0,b]:
                    for k in [0,1,3]:
                        play('keys',v[k],beat+.05*k+(.68 if beat else 0),b*.63,.132,-.25)
                    if bar>0:
                        play('upright',root+(7 if beat else 0),beat,1.49,.34,.05)
                        if lift:
                            play('upright',root+12,beat+b-1,.67,.19)
                            x=time(.58)
                            mix(a,tick*(base+beat+1),filt(rng.normal(size=len(x)),[1590,4240],'bandpass')*np.exp(-8*x)*np.minimum(1,x*64),.097,-.37)
            melody=m[(j+int(middle))%4]
            inst=['keys','felted','vibes','glass','felted','vibes'][i]
            positions=[[.51,2.5,4,5.53],[.42,2.1,4.36,6.8],[.67,1.67,3.01,4.64]][kind]
            if bar==0 and j<2 or bar==len(h)-1 and j>0:continue
            for k,digit in enumerate(melody):
                if (not lift and k==1) or (kind==1 and k==3) or (j==3 and k>=2):continue
                n=v[int(digit)]+(12 if kind==2 and j==1 or middle and k==3 else 0)
                play(inst,n,positions[k],2.73 if kind==1 else 1.51,.209 if kind!=1 else .121,.22)
                if lift and k==2:play('bell' if kind<2 else 'keys',n,positions[k]+1.51,1.24,.062,-.52)
    if kind==1:a+=.23*np.roll(a[:,::-1],int(SR*tick*2.75),axis=0)
    a=room(a,[4.65,8,3.57][kind])
    ramp=np.linspace(0,1,round(SR*3.7),dtype='f')[:,None]
    a[:len(ramp)]*=ramp
    a[-len(ramp):]*=ramp[::-1]
    write(name,filt(a,[34,6700],'bandpass'),[.11,.091,.11][kind],.485)
    sound.cache_clear()
    instrument.cache_clear()

def effects():
    rng=score.rng=np.random.default_rng(372)
    length=59
    a=np.zeros((length*SR,2),'f')
    for ch in range(2):
        a[:,ch]=filt(rng.normal(size=len(a)),[95,631],'bandpass')
        for t in (8,9,10,11,12,13,41,42,43,44):
            x=time(.64)
            foot=filt(rng.normal(size=len(x)),[52,360],'bandpass')*np.exp(-9*x)*np.minimum(x*30,1)
            mix(a,t+rng.uniform(-.05,.05),foot,.93 if t<15 else .63,.4)
    write('corridor',a,.053,.24)
    a.fill(0)
    for ch in range(2):
        a[:,ch]=filt(rng.normal(size=len(a)),[240,1330],'bandpass')
    x=time(.18)
    for t in rng.uniform(0,length,5941):
        f=rng.uniform(166,590)
        y=(np.sin(tau*f*x)+np.sin(tau*f*1.66*x)*.53)*np.exp(-x*55)*np.minimum(x*532,1)
        mix(a,t,y,rng.uniform(.06,.33),rng.uniform(-1,1))
    write('roof',a,.051,.226)
    for name,d in [('tea',2.25),('slide',1.45),('step',.59),('cloth',.98)]:
        x=time(d)
        a=np.zeros((len(x),2),'f')
        for ch in range(2):
            limits={'tea':[510,2350],'slide':[124,525],'step':[52,300],'cloth':[560,3180]}[name]
            y=filt(rng.normal(size=len(x)),limits,'bandpass')
            if name=='tea':
                for t in rng.uniform(.32,1.78,203):
                    f=rng.uniform(336,1180)
                    u=time(.11)
                    mix(a,t,np.sin(tau*f*(u+u*u*2))*np.exp(-40*u)*np.minimum(400*u,1),.37)
                y*=.5
            if name=='step':y*=np.exp(-12*x)+.27*np.exp(-((x-.18)/.1)**2)
            a[:,ch]+=y
        a*=np.sin(np.pi*x/d)[:,None]**(.53 if name=='step' else 1.43)
        write(name,a,.051,.23)

if __name__=='__main__':
    effects()
    for i in range(6):render(i)
