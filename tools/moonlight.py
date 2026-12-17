"""Moonlight, a six-piece suite for the receiver. All sources are oscillators
and shaped noise. Run python3 tools/moonlight.py [file stem ...] to rebuild.
A section is four pairs of measures. Each pair has its own melody and rests.
"""
from functools import lru_cache
import sys
import numpy as np
import score
from score import SR, time, tau, mix, filt
from night_set import CHORDS, voice
from overnight import sound
from programme import instrument

# The low strings sit below a small circle of closely voiced extensions.
HARMONY = dict(CHORDS, **{
    'M':(41,(51,55,57,62,65)), 'R':(37,(52,55,57,61,64)),
    'N':(32,(51,55,58,60,63)), 'T':(39,(50,55,58,62,65)),
    'H':(36,(50,53,55,60,65)), 'P':(43,(53,56,59,62,65)),
})
# stem, bpm, beats/measure, transposition, progression, melody, answer, bridge.
# The rhythms are relative to the two measures, separated by a breath.
PIECES = [
    ('arc_lamps',76,4,-3,'AFCE AFGS DAEF DSEG bFCA FDeA bNfC DFGS AFGC FDAE DSeA AFEA',
     (72,71,67,64,67,69),(64,69,71,72,76,74),(70,67,63,62,60,62)),
    ('silk_circuit',63,3,2,'DASF CEFG DASC fCGE DAFG DASA bTFf bGSE DAFC CEfC FEGS DASF DAED',
     (69,72,76,74,69,65),(67,64,62,60,64,67),(72,70,67,65,63,62)),
    ('moon_ladder',48,4,-2,'CHFD SCEA FDEA bFfC NTCb FDGS CHFE FSCC',
     (64,67,74,72,71,67),(76,74,69,67,64,60),(67,70,72,75,74,70)),
    ('still_fjord',45,3,1,'AEFG CFEA DAEF AFEA bTFf TNbG DFCG AEFG CFDG FCEA',
     (69,64,60,62,64,67),(72,71,69,67,64,65),(65,70,67,63,62,58)),
    ('night_porter',82,4,-1,'CFED SGCE aDGC CEaD GCFM bFfC NTbP EaeA DGLG CFED SGCE aDGP CDFC',
     (71,69,67,62,64,67),(74,76,72,71,67,69),(70,67,65,63,62,60)),
    ('blue_porcelain',69,3,3,'FCEa DGSF EADG CFaD GCFM bFfC DGLG EaeA NTbP DGeA FCEa DGCF EADG CFfC DSGC',
     (69,72,67,64,62,60),(64,67,69,74,72,71),(67,63,60,62,65,67)),
]

@lru_cache(maxsize=116)
def timbre(part,n,d):
    if part not in ('velour','prism','breath','tines','viola','resonator'):
        return voice(part,n,d)
    t=time(d+3.8)
    p=t*tau*440*2**((n-69)/12)
    off=np.maximum(0,t-d)
    if part=='velour':
        # A free-running pair of triangle waves behind a slow filter envelope.
        v=p+.26*np.sin(tau*.184*t+n)
        y=.52*(np.sin(v)+np.sin(.9979*v))
        y+=.13*np.sin(2.002*v)+.065*np.sin(3*v)*np.exp(-.47*t)
        e=(1-np.exp(-1.02*t))*np.exp(-1.64*off)
    elif part=='prism':
        v=p+.057*np.sin(t*27)*np.minimum(1.,t*3.)
        y=np.sin(v+.29*np.sin(v*1.998)*np.exp(-2.1*t))+.27*np.sin(v*1.005)
        e=(1-np.exp(-25*t))*np.exp(-.71*t-3.7*off)
    elif part=='breath':
        # Delayed vibrato and a small upwards scoop on the flugelhorn.
        v=p+.31*np.sin(t*29.)*(1-np.exp(-2.7*t))+.9*np.exp(-25*t)
        y=np.sin(v)+.34*np.sin(2*v)+.15*np.sin(3*v)+.048*np.sin(4*v)
        e=(1-np.exp(-14*t))*np.exp(-.51*t-5*off)
    elif part=='tines':
        v=p+.045*np.sin(t*21.)
        y=np.sin(v+(.64*np.exp(-5*t)+.12)*np.sin(2.003*v))
        y+=.17*np.sin(1.001*p)+.082*np.sin(5.064*p)*np.exp(-5*t)
        e=(1-np.exp(-118*t))*(.93+.07*np.cos(22*t))*np.exp(-.74*t-4.3*off)
    elif part=='viola':
        v=p+.19*np.sin(t*30.)+.31*np.sin(2.47*t)
        y=np.sin(v)+.24*np.sin(1.997*v)+.15*np.sin(3.005*v)+.064*np.sin(4*v)
        e=(1-np.exp(-2.1*t))*(.9+.10*np.cos(t*2.8))*np.exp(-.16*t-1.72*off)
    else:
        # A suspended metal plate with a soft beater and rotating dampers.
        y=np.sin(p)+.27*np.sin(2.018*p)*np.exp(-1.14*t)+.09*np.sin(4.12*p)*np.exp(-2*t)
        e=(1-np.exp(-9*t))*(.87+.13*np.sin(t*9.2))*np.exp(-.38*t-1.64*off)
    return (y*e*np.clip((t[-1]-t)*7.,0.,1.)).astype('f')

def render(i):
    name,bpm,meter,shift,sections,call,reply,bridge=PIECES[i]
    path=sections.replace(' ','')
    assert all(len(phrase)==4 for phrase in sections.split())
    beat=60./bpm
    length=meter*2
    rng=score.rng=np.random.default_rng(47610+i)
    out=np.zeros((round((len(path)*length*beat+8)*SR),2),'f')
    t=time(1.18)
    kick=np.sin(tau*(49*t+1.5*(1-np.exp(-21*t))))*(1-np.exp(-99*t))*np.exp(-8*t)
    brushes=[]
    for decay in (4.3,9.4,28.):
        brush=filt(rng.normal(size=len(t)),[850,4870],'bandpass')
        brushes.append(brush*(1.-np.exp(-54*t))*np.exp(-decay*t))
    # Write each part to the score clock. Timing deviations are under 15 ms.
    for j,ch in enumerate(path):
        root,v=HARMONY[ch]
        s,k=divmod(j,4)
        stage=s/(len(path)/4-1)
        at=1.45+j*length*beat
        active=.15<stage<.45 or .67<stage<.94
        middle=.45<=stage<=.66
        def play(part,n,pos,hold,amp,pan=0.):
            tone=timbre(part,n+shift,round(hold*beat,2))
            mix(out,at+beat*pos+rng.uniform(-.012,.014),tone,amp*rng.uniform(.91,1.045),pan)
        def hit(wave,pos,gain,pan=0.):
            mix(out,at+beat*pos+rng.uniform(-.01,.01),wave,gain,pan)
        if j==len(path)-1:
            play('viola' if i in (2,3) else 'upright',root+12,0,4.,.16)
            for a,n in enumerate(v[:4]):play('tines',n,a*.18,3.8,.114,-.36+a*.21)
            continue
        if i<2:
            for a,n in enumerate(v[:4]):
                play('velour' if not middle else 'bow',n,.074*a,length-.21,.127,(-1)**a*.49)
            if s and stage<1.:
                play('sub',root,0,meter-.42,.318)
                if not middle:play('sub',root+(7 if k==1 else 0),meter+.48,1.6,.194)
            if active:
                eighths=([0,3,6,8,10,14] if i==0 else [0,2,3,5,7,8,10])
                for h,tick in enumerate(eighths):
                    play('pulse' if i==0 else 'nylon',v[(k+h)%4]-12,tick/2.,.71,.142,.34)
                for pos in ((0,3.5,4.51,6.) if i==0 else (0,2.5,4.5)):hit(kick,pos,.208)
                for pos in (1.51,meter-.48,meter+1.5,length-.5):hit(brushes[2],pos,.072,-.29)
                hit(brushes[1],meter-1.,.091)
            if s%3==1:play('prism',v[2]+12,meter+.39,1.52,.086,-.57)
        elif i<4:
            for a,n in enumerate(v[:4]):
                play('velour' if i==2 else 'bow',n,.55*a,length+.37,.118,(-1)**a*.58)
            if k!=3 or active:play('viola' if i==3 else 'haze',root+12,.20,length-.36,.179)
            if active and k!=3:
                for a,pos in enumerate((.18,.84,meter+.54)):
                    play('felted' if i==2 else 'harmonic',v[(a+s)%4],pos,2.,.133,-.47+a*.17)
            if middle and k%2==0:play('resonator',v[1]+12,meter,3.2,.086,.47)
        else:
            for m in range(2):
                offset=m*meter
                # Delayed shell voicings leave space for brushes on the downbeat.
                for a in (0,1,3):
                    play('tines' if i==4 else 'nylon',v[a],offset+.03*a+(.64 if m else .04),
                         meter*.74,.162 if i==4 else .238,-.31)
                if s>0 and stage<1.:
                    play('upright',root+(7 if m and ch not in 'RP' else 0),offset,1.83,.39)
                    if active:
                        lead=HARMONY[path[j+1]][0]-1 if m else root+12
                        play('upright',lead,offset+meter-1.,.85,.197)
                        hit(brushes[0],offset+1.06,.10,.35)
                        hit(brushes[2],offset+meter-.34,.07,-.25)
                if active and k==1:play('vibes',v[2],offset+1.65,1.4,.092,.43)
        if j<2 or stage==1. and k>0:continue
        motif=bridge if middle else (reply if (k+s//2)%2 else call)
        solo=('prism','wire','resonator','viola','breath','felted')[i]
        if middle:solo=('wire','tines','viola','resonator','tines','breath')[i]
        rhythm=((.045,.186,.25,.439,.624,.829),(.044,.169,.328,.58,.73,.86),
                (.05,.263,.44,.55,.66,.85),(.08,.22,.39,.61,.76,.91),
                (.087,.207,.25,.459,.587,.78),(.112,.16,.33,.55,.66,.82))[i]
        for a,nominal in enumerate(motif):
            if k==3 and a>=3 or (not active and a in (1,4)) or (i in (2,3) and a%2):continue
            n=nominal
            if a in (0,2,5) or middle:
                n=min((pitch+octave for pitch in v for octave in (0,12)),key=lambda p:abs(nominal-p))
            pos=length*rhythm[a]+(.22 if k==2 and s%2 else 0.)
            hold=(2.9 if i in (2,3) else (1.42 if a in (2,5) else .79))
            play(solo,n,pos,hold,.258 if solo=='wire' else .164,.12)
            if active and k==2 and a==2:play('resonator',v[1],pos+1.,1.84,.088,-.48)
    if i<4:
        for delay,amt in ((.75,.135),(1.5,.072)) if i<2 else ((1.5,.18),(3.75,.095)):
            frames=round(delay*beat*SR)
            out[frames:]+=amt*out[:-frames,::-1].copy()
    out=score.room(out,[4.2,4.7,7.4,8.7,3.22,3.35][i])
    out=filt(out,[33,6900],'bandpass')
    ramp=np.linspace(0,1,5*SR,dtype='f')[:,None]
    out[:len(ramp)]*=ramp
    out[-len(ramp):]*=ramp[::-1]
    score.write(name,out,.092 if i in (2,3) else .108,.46,quality=4)
    for cache in (timbre,voice,sound,instrument):cache.cache_clear()

if __name__=='__main__':
    titles=[piece[0] for piece in PIECES]
    for slug in sys.argv[1:] or titles:render(titles.index(slug))
