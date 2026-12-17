"""Additional 02:37 transmissions. Reuse score.py instruments, with a different
meter, ensemble and harmonic vocabulary on each part of the dial."""
from functools import lru_cache
from pathlib import Path
import sys
import numpy as np
import score
from score import mix,note,room,write,time,tau,OUT,filt

# Three connected harmonic arcs per piece. Each digit spans two measures.
sets=[
    ('copper',  0, 77, 4,  3, ['0245','0172','4306','5021','5670','1335','4201','0035','1462','4205','2356','0132']),
    ('platform',0, 69, 4, -2, ['6014','3621','7045','6234','1506','2432','0521','5032','6014','0721','3546','3240']),
    ('estuary', 1, 52, 4, -4, ['0350','4076','5702','1430','0614','2205','7563','5314','0030']),
    ('ferry',   1, 54, 4,  1, ['5407','3245','0142','5576','6150','3146','4051','6024','5136']),
    ('islands', 1, 47, 4,  4, ['3520','0514','0352','6163','4700','3452','5713','1603']),
    ('velvet',  2, 76, 4, -2, ['0123','0156','4567','0412','3501','2467','0365','2541','0137','5671','0143','6700']),
    ('linen',   2, 72, 3,  2, ['4510','1236','0247','6341','0123','4512','3450','2671','4235','2361','0125','4637','0553','5741','2340','4530']),
    ('weekend', 2, 68, 4,  0, ['2014','1567','0341','4205','3147','1256','4723','2350','6751','1256','2310'])
]
# MIDI bass, shell voicing, colour notes. Never draw pitches from an unbounded range.
major=[(38,[54,57,61,64,69]),(40,[54,56,59,62,66]),(30,[52,56,57,61,68]),(37,[52,56,59,63,68]),
       (33,[52,56,59,61,64]),(35,[50,54,57,61,66]),(32,[52,56,59,64,66]),(37,[54,56,59,61,68])]
lounge=[(36,[52,55,59,62,67]),(33,[52,55,59,60,64]),(38,[53,57,60,64,69]),(31,[53,57,59,64,67]),
        (29,[52,55,57,60,64]),(40,[50,55,59,62,67]),(33,[49,55,59,64,67]),(31,[53,57,60,62,67])]
@lru_cache(maxsize=160)
def instrument(part,n,length):
    if part in ['fog','bell','sub','keys','reed']:
        return np.asarray(note(part,n,length),dtype='f')
    t=time(length+2.8)
    phase=t*tau*440*2**((n-69)/12)
    if part=='glass':
        wave=.68*np.sin(phase+.34*np.sin(.29*t))+.44*np.sin(phase*1.0015)+.2*np.sin(phase*2.003)+.07*np.sin(phase*3.99)
        env=(1-np.exp(-t*.58))*np.exp(-np.maximum(t-length,0)*2.5)
    elif part=='upright':
        wave=np.sin(phase)+.48*np.sin(2.003*phase)*np.exp(-1.3*t)+.22*np.sin(phase*3)*np.exp(-4*t)
        env=(1-np.exp(-t*120))*np.exp(-t*1.27-9*np.maximum(t-length,0))
    elif part=='felt':
        wave=sum(a*np.sin(phase*b)*np.exp(-t*(.34+b*.21)) for a,b in [(1,1),(.41,2.0009),(.21,3.006),(.073,4.012),(.056,5.03)])
        env=(1-np.exp(-t*67))*np.exp(-4*np.maximum(t-length,0))
    else:
        wave=np.tanh(1.8*(np.sin(phase)+.21*np.sin(phase*2)+.19*np.sin(phase*1.004)))
        env=(1-np.exp(-t*18))*np.exp(-t*.53-4*np.maximum(t-length,0))
    return (wave*env).astype('f')

def render(index):
    name,genre,bpm,beats,transpose,forms=sets[index]
    rng=score.rng=np.random.default_rng(8007+index)
    bpm=float(bpm)
    beat=60/bpm
    length=beat*8*beats*len(forms)
    buf=np.zeros((round(length*score.SR),2),'f')
    def voice(part,n,when,dur,level,pan=0.):
        mix(buf,when*beat+rng.uniform(-.014,.014),instrument(part,n+transpose,round(dur*beat,2)),level*rng.uniform(.9,1.06),pan)
    for s,form in enumerate(forms):
        stage=s/(len(forms)-1)
        busy=.14<stage<.45 or .61<stage<.94
        for j,key in enumerate(form):
            t=(s*8+j*2)*beats
            root,v=(lounge if genre==2 else major)[int(key)]
            if genre==0:
                for k in range(4): voice('fog',v[k],t+.09*k,7.1,.117,(-1)**k*.5)
                for k in (0,2,4): voice('poly',v[k],t+(k*.036),2.6,.146,.15)
                if .04<stage<.95:
                    voice('sub',root,t,4.85,.31)
                    voice('sub',root+12,t+5.5,1.51,.17)
                if s%3!=1:
                    motif=[(1,2),(2.53,3),(4,4),(6.54,3)] if index==0 else [(0,4),(1.51,3),(3.5,4),(6,2)]
                    for pos,z in motif:
                        if not busy and pos<3: continue
                        voice('keys' if stage<.62 else 'reed',v[(z+j//2)%5]+(12 if z==2 else 0),t+pos,1.67,.212,-.24)
                if busy:
                    x=time(.55)
                    drum=np.sin(tau*(49*x+1.31*(1-np.exp(-x*31))))*np.exp(-9*x)*(1-np.exp(-180*x))
                    for o in [0,3.54,4.54,6]: mix(buf,(t+o)*beat,drum,.226)
                    for o in [1.5,2.01,5.5,6.01,7.54]:
                        air=filt(rng.normal(size=len(x)),[820,4400],'bandpass')*np.exp(-28*x)*(1-np.exp(-x*310))
                        mix(buf,(t+o)*beat,air,.053,-.18)
            elif genre==1:
                for k in [0,1,2,3]:
                    voice('glass',v[k],t+k*.7,9.45,.103,.63*(-1)**k)
                if s%3!=2: voice('fog',root+12,t,8.4,.177,0)
                if j%2==0 or busy:
                    voice('glass',v[3]+(12 if stage>.45 else 0),t+2.66,4.45,.082,.48)
                    voice('bell',v[(j+index)%3]+12,t+(3.41 if index==3 else 1.74),3.16,.126,-.37)
                if busy and j!=2:
                    for k in range(3): voice('felt',v[(index+k+j)%5],t+4.+k*.88,2.96,.082,(k-1)*.47)
            else:
                # Relaxed swing, offbeat comping and answers. Waltz on the second programme.
                for b in range(2):
                    now=t+b*beats
                    start=.07 if b==0 else .64
                    for k in (0,1,3):
                        voice('keys',v[k],now+start+.029*k,beats*.6,.16,-.2)
                    if .02<stage<1:
                        voice('upright',root if b==0 else root+7,now,1.54,.42,.02)
                        if busy:
                            voice('upright',root+12,now+beats-1,.65,.197)
                            x=time(.82)
                            brush=filt(rng.normal(size=len(x)),[1020,3450],'bandpass')*np.exp(-7*x)*(1-np.exp(-x*21))
                            mix(buf,(now+1.04)*beat,brush,.053,.39)
                if j!=3 or busy:
                    lead=[[3,4,2,1],[2,3,4,2],[4,3,2,0]][index-5]
                    for k,z in enumerate(lead):
                        if s%4==2 and k==2:continue
                        pos=[.66,1.,1.66,2.67][k] if beats==3 else [1.,1.66,3.,4.64][k]
                        voice('felt',v[z]+(12 if k<2 or j==1 else 0),t+pos,.91 if k!=3 else 2.,.183,.2)
                if s in (3,5,8) and j%2: voice('bell',v[4]+12,t+beats+1.1,1.8,.069,.45)
    if genre==1:
        for d in [1.5,3.,5.5]: buf+=.19*np.roll(buf[:,::-1],round(d*score.SR),axis=0)
    buf=room(buf,[4.6,9.,3.4][genre])
    # Rounded track edges for tuning and programme transitions.
    ramp=np.linspace(0,1,round(score.SR*3.3),dtype='f')[:,None]
    buf[:len(ramp)]*=ramp
    buf[-len(ramp):]*=ramp[::-1]
    write(name,filt(buf,[35,5900],'bandpass'),[.115,.091,.112][genre],.49)
    instrument.cache_clear()

def field():
    # Damped truck rumble, air vent motor, sparse paper and fabric turns.
    rng=np.random.default_rng(1958)
    n=score.SR*64
    wind=np.zeros((n,2),'f')
    for ch in range(2):
        wind[:,ch]=filt(rng.normal(size=n),[90,920],'bandpass')*.29+filt(rng.normal(size=n),[32,98],'bandpass')*.62
    for t in (6.,24.,49.):
        x=time(1.81)
        for a in (.3,.82):
            rustle=filt(rng.normal(size=len(x)),[360,3100],'bandpass')*np.exp(-((x-a)/.183)**2)
            mix(wind,t,rustle,.115,-.6)
    write('carriage',wind,.052,.21)
    for ch in range(2):
        wind[:,ch]=filt(rng.normal(size=n),[74,234],'bandpass')*.53+filt(rng.normal(size=n),[277,2657],'bandpass')*.086
    write('passage',wind,.085,.29)
    n=score.SR*3
    write('tuning',filt(rng.normal(size=(n,2)),[430,3750],'bandpass'),.046,.18)

if __name__=='__main__':
    field()
    for i in range(len(sets)):render(i)
