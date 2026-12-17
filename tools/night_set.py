"""The late set. Nine instrumental recordings from the same small studio.
Run from the repository with python tools/night_set.py [slug ...].
The room and all instruments are synthesized locally. No sample files.
"""
from functools import lru_cache
import subprocess
import sys
import numpy as np
import score
from score import time, tau, mix, filt, room, OUT, SR
from overnight import sound
from programme import instrument

# Bass, inner parts and upper extension. Voice leading stays close through the
# cycle of fifths. The lower-case substitutions are reserved for the bridge.
CHORDS = {
    'C': (36, (52,55,59,62,67)), 'A': (33, (52,55,59,60,64)),
    'F': (29, (52,55,57,60,64)), 'G': (31, (50,53,57,59,64)),
    'D': (38, (53,57,60,64,69)), 'E': (40, (50,55,59,62,67)),
    'S': (31, (53,55,57,60,62)), 'B': (35, (50,53,57,62,65)),
    'f': (29, (51,55,56,60,63)), 'b': (34, (53,57,60,62,65)),
    'a': (33, (49,55,59,64,67)), 'e': (40, (50,56,59,64,68)),
    'c': (40, (52,55,57,60,64)), 'L': (38, (52,54,57,60,64)),
}
# Each letter spans two measures. Four letters make one eight-bar phrase.
# A call, its reply and a contrasting bridge are written pitches, not random
# walks. The final return recalls the opening gesture over a different bass.
SETS = [
    ('sodium', 74, 4, -2, 'FAEC FAES DACE FCEG AFEA DSEG bFCE DFeA FAEC FDGS AEFC DSEA',
     'wire', '70 67 64 62 64', '64 67 69 72 71', '72 69 65 64 60'),
    ('last_tram', 81, 4, 1, 'ACFD AEGS CFEA FDGC ACEG FDGS bFcD fCEe ACFD EDSG FACD SGCA DEFA',
     'pulse', '64 71 69 67 62','67 69 72 69 64','62 65 67 69 72'),
    ('relay', 66, 4, -4, 'DSEC DFEA FCEG ASFD DSEA fCbF GSLG DSEC ACFc DGCF DSGC',
     'reel','69 67 65 60 62','72 71 67 69 65','65 63 60 65 67'),
    ('tideline', 51, 4, 0, 'CFAC DSEA FDCA bFCS DEAF fCDG cFSA FDGC CFAC',
     'harmonic','67 72 71 67 64','64 62 67 60 64','69 65 67 64 60'),
    ('reservoir', 46, 4, 2, 'FDEG CFDS FcDC bCFf FDEG CSAD DFCS FcfC',
     'bow','65 64 60 57 60','67 69 65 64 62','72 74 69 65 60'),
    ('snowglass', 54, 4, -3, 'EAFC GDFC cFAD FACG DSbF bFSG AFEG FDCA EASC',
     'vibes','71 72 67 64 62','69 65 64 62 60','67 65 62 60 57'),
    ('booth', 78, 4, -1, 'CEaD SGCF EDGC FAaD SGCE FaDG bFfC BEeA CEaD SGCA FCDE DGCc DGCC',
     'reed','67 69 64 62 60','69 72 71 67 64','65 67 69 72 74'),
    ('sugar', 71, 4, 3, 'FEAD GCEA aDGC ECFA DSEG bFfC ADLG FEAD GCEA DGSF DAFC FSCC',
     'nylon','64 65 67 72 69','62 60 64 65 62','67 70 69 65 62'),
    ('half_waltz', 69, 3, -3, 'DCFG CFES EaDG cFDG AEGC FCDE fCbF DLGG CEaD SGCA DCEF fCDG CFaD SGCC FDGC',
     'felted','74 69 72 67 65','69 71 67 64 62','65 64 60 62 65'),
]

@lru_cache(maxsize=160)
def voice(name,n,d):
    if name not in ('wire','reel','bow','harmonic','nylon','celeste'):
        return sound(name,n,d)
    t=time(d+3.85)
    p=t*tau*440*2**((n-69)/12.)
    if name=='bow':
        # Two bows swell out of phase with a softer low resonant body.
        v=p+.18*np.sin(30*t)*np.minimum(1,t*.7)
        wave=.59*np.sin(v)+.45*np.sin(.9981*v)+.245*np.sin(2.001*v)+.116*np.sin(3*v)
        env=(1-np.exp(-1.28*t))*(.81+.16*np.sin(1.5*t))*np.exp(-1.5*np.maximum(t-d,0))
    elif name=='reel':
        v=p+.37*np.sin(4.21*t)+.064*np.cos(29*t)
        wave=np.sin(v+.6*np.sin(v))+.41*np.sin(1.002*v)+.09*np.sin(v*3.004)
        env=(1-np.exp(-10*t))*np.exp(-.35*t-3.2*np.maximum(t-d,0))
    elif name=='harmonic':
        wave=np.sin(p)+.24*np.sin(2.003*p)+.12*np.sin(p*3.997)*np.exp(-1.5*t)
        env=(1-np.exp(-4.66*t))*np.exp(-.34*t-1.61*np.maximum(t-d,0))
    elif name=='celeste':
        wave=np.sin(p+.26*np.exp(-7*t)*np.sin(4.106*p))+.22*np.sin(2.001*p)
        env=(1-np.exp(-34*t))*np.exp(-.91*t-2.1*np.maximum(t-d,0))
    else:
        # Pluck position controls the harmonic nulls on the two string types.
        wire=name=='wire'
        wave=0
        for h in range(1,9):
            amp=np.sin(np.pi*(.18 if wire else .31)*h)/(h**1.47)
            phase=p*h*(1+(.00018 if wire else .00005)*h*h)
            wave+=amp*np.sin(phase+.081*h*np.sin(19*t))*np.exp(-(.19+.34*h)*t)
        wave+=.17*np.sin(1.0029*p)*np.exp(-t*.56)
        env=(1-np.exp(-113*t))*np.exp(-5.*np.maximum(t-d,0))
    return (wave*env*np.clip((t[-1]-t)*6,0,1)).astype('f')

def render(index):
    name,bpm,bar,trans,plan,solo,*themes=SETS[index]
    genre=index//3
    theme=[list(map(int,melody.split())) for melody in themes]
    form=plan.split()
    beat=60/bpm
    rng=score.rng=np.random.default_rng(23740+index)
    out=np.zeros((round((len(form)*bar*8*beat+6)*SR),2),'f')
    x=time(.73)
    drum=np.sin(tau*(48*x+1.18*(1-np.exp(-26*x))))*np.exp(-8.4*x)*(1-np.exp(-95*x))
    brush=[filt(rng.normal(size=len(x)),[930,4530],'bandpass')*np.exp(-d*x)*(1-np.exp(-54*x)) for d in (6,15,27)]
    def put(part,n,at,d,vol,pos=0):
        mix(out,1.5+beat*(start+at)+rng.uniform(-.012,.012),voice(part,n+trans,round(d*beat,2)),vol*rng.uniform(.91,1.06),pos)
    for s,phrase in enumerate(form):
        stage=s/(len(form)-1)
        bridge=.44<stage<.65
        lift=.12<stage<.44 or .68<stage<.92
        for j,chord in enumerate(phrase):
            start=(s*4+j)*2*bar
            root,v=CHORDS[chord]
            # Deliberate open space at the end of each track.
            if s==len(form)-1 and j==3:
                for k,pitch in enumerate(v[:4]):put('keys' if genre==2 else 'harmonic',pitch,.12*k,4.2,.122,k*.19-.31)
                continue
            if genre==0:
                for k in range(4):
                    put(['reel','fog','haze'][index] if not bridge else 'bow',v[k],k*.084,7.45,.117,(-1)**k*.49)
                if s and not bridge:
                    put('sub',root,0,3.55,.314)
                    put('sub',root+(7 if j%2 else 0),4.54,2.33,.203)
                if lift:
                    pattern=([0,1.51,3,4.51,6.53],[0,.52,1.5,3,4,5.5,7],[.49,2,3.49,5.53])[index]
                    for k,t in enumerate(pattern):put('pulse' if index!=1 else 'wire',v[(k+j)%4]-12,t,.74,.153,.37)
                    for t in ([0,3.53,4.55,6] if index!=2 else [0,2.52,4.5]):
                        mix(out,1.5+(start+t)*beat,drum,.194)
                    for t in [1.5,2,3.5,5.54,6,7.54]:
                        mix(out,1.5+(start+t)*beat,brush[1 if t%2==0 else 2],.062,-.25)
            elif genre==1:
                for k in range(4):
                    put(['glass','haze','bow'][index-3],v[k],.62*k,8.42,.113,(-1)**k*.59)
                if j!=3:put('fog' if index!=4 else 'bow',root+12,.35,7.97,.155)
                if lift and j%2:
                    for k in range(3):put('celeste',v[3-k]+12,2.88+k*1.37,2.9,.075,.46-k*.42)
                if bridge:put('harmonic',v[1]-12,3.3,3.7,.165,-.35)
            else:
                for u in range(2):
                    offset=u*bar
                    onset=(.63 if u else .025) if index!=7 else (.03 if u else .49)
                    for k in (0,1,3):
                        put('keys' if index!=8 else 'nylon',v[k],offset+onset+.036*k,bar*.65,.162,-.32)
                    if s>0:
                        put('upright',root+7*u,offset,1.8,.383,.04)
                        if lift:
                            approach=CHORDS[phrase[(j+1)%4]][0]-1 if u else root+12
                            put('upright',approach,offset+bar-1,.81,.167)
                            mix(out,1.5+(start+offset+1.04)*beat,brush[0],.092,.36)
                            mix(out,1.5+(start+offset+bar-.33)*beat,brush[2],.062,-.35)
                if bridge:put('bow',v[1],.3,bar*1.9,.127,.41)
            if s==0 and j<2 or s==len(form)-1 and j>0:continue
            phrase_notes=theme[2 if bridge else (j+(s%3==2))%2]
            onsets=[[.49,1.52,2.51,4.02,6.54],[.41,2.48,4.27,5.87,7.13],[.67,1,1.67,3,4.66]][genre]
            for k,note in enumerate(phrase_notes):
                if (not lift and k in (1,3)) or (j==3 and k>1) or (genre==1 and k>=3):continue
                # Land the two accented notes on the new harmony, keeping passing notes.
                if k in (0,4) or bridge:
                    note=min([n+d for n in v for d in (0,12)],key=lambda p:abs(p-note))
                t=onsets[k]+(.52 if s%3==1 and j==1 else 0)
                lead='celeste' if bridge and genre!=1 else solo
                put(lead,note,t,[1.58,3.18,1.09][genre],.242 if lead in ('wire','nylon') else .167,.14)
                if j==2 and k==2 and lift:
                    put('keys' if genre!=2 else 'vibes',v[3],t+1.5,1.8,.124,-.48)
    if genre!=2:
        for d,vol in [(.75,.133),(1.5,.065)] if genre==0 else [(1.5,.21),(3.75,.132)]:
            offset=round(d*beat*SR)
            out[offset:]+=vol*out[:-offset,::-1].copy()
    out=room(out,[4.1,8.7,3.35][genre])
    out=filt(out,[34,6750],'bandpass')
    fade=np.linspace(0.,1.,5*SR,dtype='f')[:,None]
    out[:len(fade)]*=fade
    out[-len(fade):]*=fade[::-1]
    score.write(name,out,[.108,.092,.108][genre],.46,quality=4)
    for cache in (voice,sound,instrument):cache.cache_clear()

if __name__=='__main__':
    wanted=sys.argv[1:] or [s[0] for s in SETS]
    for slug in wanted:render([s[0] for s in SETS].index(slug))
