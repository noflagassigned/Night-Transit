"""89.2 Night Weather. Twelve scores for five duos and two studies.
Original synthesis at 32 kHz. Run with a space-separated list of stems
to print only those masters. Each harmony spans two measures.
"""
from functools import lru_cache
import sys
import numpy as np
import score
from score import time, tau, mix, SR, filt
from office_hours import note, sound, tone, HARMONY

# Voice, answering voice, key shift, meter, tempo, changes, motifs (relative
# rhythmic placement is independent from pitch). Spaces group eight bars.
SCORES=[
 ('wet_timetable','felt','vibes',0,4,58,'CAFG CDAS FDEA DBLG CFAE bNTf FCGS DACD CFDA AEFC',
  (67,72,74,71,69,64,67),(60,65,64,62,60)),
 ('pooled_light','tape','harp',-3,3,49,'ADeF cDAG FEAD DCEG CcFA LGEC bFNT MCED SFeA DCAG EADG',
  (76,69,71,74,72,69),(71,67,64,65,69)),
 ('airshaft','reed','suitcase',2,4,71,'DGCe ADGL CeAG DGCa FDAG CcFE bNTb PfCG DGLG CFAD DGCa LGDC',
  (69,67,64,62,64,67,60),(62,64,69,72)),
 ('blue_distance','glass','organ',-5,4,46,'FCDA EASC DGFE DGCa bTfM bGDF CEAS FCDF',
  (72,76,79,81,76,74,72),(64,67,69,65,62)),
 ('weatherglass','vibes','tines',1,3,52,'CeAG LCDG FEAS DGCa EALC bNTf bNTb fGcA DCGA eFDG CAGL DCFC',
  (64,69,71,72,67,65,62),(72,71,67,64,62)),
 ('cedar_room','nylon','reed',-2,4,64,'AGCD CfEG cFAD DGLG CeAF EDeG bTFM NfHC FDeA AGCD CFDA',
  (72,67,64,69,65,62,64),(59,62,64,67,69)),
 ('breakwater','cello','mist',3,4,48,'FESA DCGF CAEG FECH bNbT FDEG CEFG DASF',
  (57,60,64,62,57,55,60),(64,62,60,59,55)),
 ('eaves','suitcase','brass',-4,3,57,'DeAG LGCc FCDA GCeA DFAc DGLG CcFH bNbT fMTb CcAF DGCF EACG CeAC',
  (68,72,74,69,67,64,60),(69,72,76,74,71)),
 ('low_cloud','organ','tape',4,4,52,'AFDG CEGS FCAD EAFG ACeG bFNG MTFC EGCA FDEA',
  (67,64,60,62,65,69,72),(60,64,62,59)),
 ('first_flakes','vibes','glass',-1,3,44,'CDFE DAFG CAFE DGCH FEAG bTfN MTCG DFEA CGFD CDAF',
  (76,74,69,72,71,67,69),(65,69,72,74)),
 ('rain_shadow','tape','felt',-5,4,68,'CeDG CDFA eGLG CcFD AEaD GLeA bFNT MTFH cFAG ADFE CGCD AFDC',
  (64,72,69,74,67,71,69),(67,69,72,67,65)),
 ('clearing','harp','vibes',2,4,51,'DCAS FEAD GCFA ECDH bNGF DHEC AGFS DCFD EADC',
  (65,64,60,67,72,76,74),(72,67,64,60,62)),
]
# Times over two bars, some breaths before or after the bar line.
PHRASES=[(.0,.124,.231,.393,.51,.70,.79),(.083,.243,.36,.54,.63,.84,.91),
         (.18,.249,.34,.48,.67,.82,.90),(.01,.15,.21,.37,.44,.63,.84),
         (.11,.27,.356,.52,.72,.794,.85),(.02,.169,.333,.427,.58,.75,.825)]

@lru_cache(112)
def voice(name,n,hold):
    if name not in ('tape','vibes'):
        return note(name,n,hold,1)
    t=time(hold+4.3)
    omega=tau*440*2**((n-69)/12.)
    p=omega*(t+.00015*np.sin(t*2.871)+.000018*np.sin(23*t+.73*n))
    if name=='tape':
        # Two slightly unstable playback heads, with a softened tine transient.
        y=.6*np.sin(p+.59*np.sin(2.006*p)*np.exp(-3.15*t))+.39*np.sin(.9985*p)
        y+=.17*np.sin(2.003*p)*np.exp(-1.2*t)
        y*=np.exp(-.52*t-1.79*np.maximum(0,t-hold))*(1-np.exp(-29*t))
    else:
        y=np.sin(p)+.17*np.sin(p*3.971)*np.exp(-4.4*t)+.04*np.sin(p*9.2)*np.exp(-9*t)
        y*=np.exp(-.61*t-1.22*np.maximum(0,t-hold))*(1-np.exp(-58*t))*(.88+.12*np.sin(24*t))
    return (y*np.minimum(1,(t[-1]-t)*11)).astype('f')

def render(i):
    stem,solo,other,key,metre,bpm,changes,head,reply=SCORES[i]
    beat=60/bpm
    span=2*metre*beat
    chords=changes.replace(' ','')
    length=span*len(chords)+11
    assert 290<length<360,(stem,length)
    bus=np.zeros((round(length*SR),2),'f')
    rng=score.rng=np.random.default_rng(237570+i)
    t=time(2.)
    brush=filt(rng.normal(size=len(t)),[750,4600],"bandpass")*(1-np.exp(-11*t))*np.exp(-3.7*t)
    jazz=i in (2,5,7,10)
    broad=i in (3,6,8,11)
    last=None
    for j,symbol in enumerate(chords):
        a,b=divmod(j,4)
        start=2+j*span
        u=j/(len(chords)-1)
        bridge=.48<u<.665
        thin=u<.102 or u>.90 or (bridge and b==0)
        arch=.61+.37*np.sin(np.pi*u)**1.6
        bass,keys=HARMONY[symbol]
        positions=[list(keys[k:])+[x+12 for x in keys[:k]] for k in (0,1,2)]
        harmony=min(positions,key=lambda v:sum(abs(x-y) for x,y in zip(v,last or keys))+.86*abs(v[0]-53))
        last=harmony
        def put(name,n,at,duration,level,pan):
            wav=voice(name,n+key,round(duration*span,2))
            mix(bus,start+span*at+rng.uniform(-.022,.022),wav,level*rng.uniform(.917,1.04)*arch,pan)
        # Suspensions drift across the bar. A lighter, separately articulated
        # chord answers the beat in the small combo arrangements.
        if not jazz or bridge or thin:
            for k in (0,2,3):
                put('air' if i%3==1 else 'mist',harmony[k],.043*k,1.07 if broad else .79,
                    .122 if broad else .075,(-1)**k*.49)
        if j>0 and not (bridge and b==1):
            put('upright' if jazz else 'sub',bass,.01,.19 if jazz else .63,.247 if jazz else .159,.03)
        if not broad or b%2==0:
            for k in (0,1,3):
                put('tape' if i%2 else 'suitcase',harmony[k],.018*k+.043*(j%3),.34,.127,-.34+.11*k)
        if jazz and not thin and not bridge:
            put('upright',bass+(7 if b==1 else 12),.52,.23,.192,-.08)
            if b==3:put('upright',HARMONY[chords[j+1]][0]+1,.876,.112,.119,-.09)
            mix(bus,start+beat*(1.03 if b%2 else 1.58),brush,.081,.36)
            mix(bus,start+beat*(metre+1.05),brush,.054,-.41)
            for k in (1,2):put('tape',harmony[k],.60+.014*k,.19,.112,-.24)
        if j<2 or j==len(chords)-1:continue
        if bridge or b==3 or (a%3==2 and b==1):
            motif=reply[::-1] if bridge else reply
            for k,n in enumerate(motif):
                if thin and k%2:continue
                put(other,n,.14+.159*k,.32 if broad else .157,.148,.37)
            continue
        phrase=PHRASES[(i+b+(a%3 if u<.74 else 0))%6]
        for k,n in enumerate(head):
            if (k+a)%5==0 or (thin and k>2) or (broad and k%2):continue
            if k in (0,len(head)-1) or (b==2 and k%2):
                n=min((p+o for p in keys for o in (-12,0,12,24)),key=lambda p:abs(p-n))
            if a%3==1 and b==1 and k>2:n-=12
            duration=.34 if broad else (.235 if k%3==0 else .121)
            put(solo,n,phrase[k],duration,.202 if not broad else .164,.16)
        if b==2 and .28<u<.87:
            put(other,harmony[1],.52,.37,.135,-.39)
    # Slow cross-channel reflections. Six seconds of decay precede the fade.
    for delay,mul in [(.75,.154),(1.5,.071)]:
        n=round(beat*delay*SR)
        bus[n:]+=bus[:-n,::-1].copy()*mul
    bus=score.room(bus,7.8 if broad else 4.5)
    bus=filt(bus,[30,6200 if broad else 7400],'bandpass')
    fade=np.linspace(0,1,SR*5,dtype='f')[:,None]
    bus[:len(fade)]*=fade
    bus[-len(fade):]*=fade[::-1]
    score.write(stem,bus,.093,.41,quality=4)
    for f in (note,voice,sound,tone):f.cache_clear()

def surfaces():
    # Circular, independently timed sound beds. No alerts, thunder or voices.
    for i,(name,seconds) in enumerate([('shore',43),('suspension',29),('canopy',37)]):
        rng=np.random.default_rng(570+i)
        t=time(seconds+1)
        air=np.zeros((len(t),2),'f')
        for k in (0,1):
            wind=filt(rng.standard_normal(len(t)),[87,620],'bandpass')
            if i==0:
                air[:,k]=wind*(.37+.205*np.cos(t*1.47+.28*k+.8*np.sin(t*.92)))
                for f in (71,109,142,220):
                    air[:,k]+=.039*np.sin(tau*f*t+.61*np.sin(1.37*t)+k*.63)*(.47+.22*np.cos(.48*t))
            elif i==1:
                air[:,k]=.047*wind
                for f in (48.1,78.4,106.2,155.0):
                    air[:,k]+=.03*np.sin(tau*f*t+.93*np.sin(3.3*t)+k*.25)*(.43+.095*np.cos(t*9.3))
            else:air[:,k]=.14*wind
        if i==2:
            for _ in range(1100):
                p=time(.24)
                f=rng.uniform(320,1320)
                water=(np.sin(tau*f*p)+.3*np.sin(tau*f*1.74*p))*np.exp(-p*rng.uniform(32,88))*(1-np.exp(-220*p))
                mix(air,rng.uniform(.1,seconds+.62),water,.041,rng.uniform(-.9,.9))
        if i==1:
            for sec in np.arange(.8,seconds,.974):
                p=time(.56)
                for extra in (0,.157):
                    hit=filt(rng.normal(size=len(p)),[65,282],'bandpass')*np.exp(-9*p)*(1-np.exp(-90*p))
                    mix(air,sec+extra,hit,.31,.16)
        f=np.linspace(0,np.pi/2,SR)[:,None]
        air[:SR]=air[:SR]*np.sin(f)+air[-SR:]*np.cos(f)
        score.write(name,air[:-SR],.041,.177,quality=4)

if __name__=="__main__":
    for i,row in enumerate(SCORES):
        if len(sys.argv)==1 or row[0] in sys.argv[1:]:render(i)
    if len(sys.argv)==1 or 'effects' in sys.argv[1:]:surfaces()
