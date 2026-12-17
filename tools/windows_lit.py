"""Windows Still Lit. Six original stereo pieces for the 02:37 receiver.
Each four-chord group spans eight bars. Pitches are MIDI numbers. The solo
answers adapt to the top voices of each chord. No audio samples or network.
"""
from functools import lru_cache
import sys
import numpy as np
import score
from score import time, tau, SR, mix, filt
from moonlight import HARMONY, timbre
from night_set import voice

# Stem, tempo, beats per bar, transposition, form, principal and middle themes.
PIECES = [
    ('concrete_rain',76,4,-2,'ADFE AECF DGCE AFGC FEGS bFCG DEfa FGEA AGFD CEFS DEAe AEAA',
     (76,71,72,69,67,64,69),(64,67,71,69,74,76,72)),
    ('last_passenger',83,4,2,'FCLA DSEG FCLA CEaD FGeA DCBG fCEG bDEa GEFG FCLE DSEG CLAG FCGC',
     (67,72,76,79,76,74,71),(69,67,65,64,65,67,72)),
    ('antenna_gardens',52,3,0,'LCEF GDAE GCEF DEGA bFCG fDfC bGSL CDGA LCEF DEAG FLGC',
     (71,76,78,79,74,67,69),(72,74,69,64,67,62,64)),
    ('beyond_reservoir',48,4,-4,'ACFG DFEA CFDA fCGb EFAe DAGE AFCE FGeA',
     (69,64,71,72,67,64,60),(60,64,69,67,71,74,69)),
    ('coffee_0237',72,4,1,'DGCa DGCC EaDC FEAS bEfC DSEG FaDe DGCE aDSC DGCa DGCE DGCc',
     (65,69,72,71,67,62,64),(76,72,71,67,69,74,65)),
    ('empty_restaurant',65,3,-1,'CFfC AaDG CEFG CFaD SGCE fCbF DGeA FaDG BEaD GCFG CFfC EGCF DSEA DGCc',
     (76,74,71,72,69,64,67),(69,65,64,62,65,69,71)),
]
# Attack positions measured as fractions of a two-bar phrase.
TIMES=[
    (0,.124,.188,.363,.564,.737,.815),(.06,.19,.31,.378,.57,.63,.812),
    (.082,.243,.38,.496,.566,.746,.88),(.015,.197,.364,.42,.576,.742,.83),
    (.026,.213,.306,.52,.59,.706,.834),(.003,.14,.331,.48,.57,.691,.866),
]
@lru_cache(maxsize=124)
def tone(name,n,duration,stroke):
    if name not in ('felt','copper','glass','air','cello','spark'):
        return timbre(name,n,duration)
    t=time(duration+3.7)
    phase=tau*(440*2**((n-69)/12))*t
    off=np.maximum(0,t-duration)
    if name in ('felt','copper'):
        # Strike velocity changes the tine and hammer spectra. Each key has
        # a slightly different pair of strings and a quiet released damper.
        hard=name=='copper'
        speed=.43+stroke*.22
        v=phase+.035*np.sin(25*t+n)
        index=(.36+hard*.57)*speed*np.exp(-3.7*t)+.09*np.exp(-t)
        y=np.sin(v+index*np.sin(2.006*v))+.27*np.sin(v*1.0016)
        y+=.22*np.sin(2.001*v)*np.exp(-1.46*t)+.14*speed*np.sin((5.07 if hard else 3.009)*v)*np.exp(-6.*t)
        y+=.05*np.sin(4.016*v+.23)*np.exp(-2.6*t)
        env=(1-np.exp(-t*(68+hard*47)))*np.exp(-(.59+.01*(n-60))*t-3.96*off)
        env*=.93+.07*np.cos(25*t+.1*n)
    elif name=='glass':
        v=phase+.16*np.sin(2.7*t+n)
        y=np.sin(v)+.33*np.sin(2.012*v)*np.exp(-.71*t)+.11*np.sin(3.93*v)*np.exp(-2.2*t)
        env=(1.-np.exp(-t*10.))*np.exp(-.42*t-.92*off)
    elif name=='air':
        v=phase+.36*np.sin(1.3*t+.4*n)
        y=.47*np.sin(v)+.31*np.sin(1.0018*v)+.32*np.sin(.9981*v)+.19*np.sin(2*v+.9*np.sin(1.67*t))
        env=(1.-np.exp(-t*.97))*(.85+.15*np.sin(.74*t+n))*np.exp(-1.11*off)
    elif name=='cello':
        v=phase+.14*np.sin(28*t+.36*np.sin(.41*t))+.73*np.sin(.65*t)
        y=np.sin(v)+.32*np.sin(2*v)+.17*np.sin(3*v)+.053*np.sin(4*v)
        env=(1.-np.exp(-3.9*t))*np.exp(-.227*t-1.49*off)
    else:
        v=phase+.11*np.sin(22*t)
        y=np.sin(v+.78*np.exp(-2.07*t)*np.sin(v))+.24*np.sin(1.004*v)
        env=(1.-np.exp(-25*t))*np.exp(-1.7*t-5.*off)
    return (y*env*np.clip((t[-1]-t)*6.,0,1)).astype('f')

def render(i):
    stem,bpm,m,shift,groups,phrase,middle=PIECES[i]
    assert all(len(group)==4 for group in groups.split())
    form=groups.replace(' ','')
    beat=60/bpm
    bars=2*m
    size=round((len(form)*bars*beat+9)*SR)
    out=np.zeros((size,2),'f')
    rng=score.rng=np.random.default_rng(510237+i)
    t=time(1.53)
    low=np.sin(tau*(46*t+1.56*(1.-np.exp(-24*t))))*(1-np.exp(-82*t))*np.exp(-8*t)
    brush=filt(rng.normal(size=len(t)),[540,4470],'bandpass')
    sweep=brush*(1.-np.exp(-10.*t))*np.exp(-4.6*t)
    snare=brush*(1.-np.exp(-52.*t))*np.exp(-18*t)
    previous=None
    for j,ch in enumerate(form):
        root,notes=HARMONY[ch]
        s,k=divmod(j,4)
        f=s/(len(form)//4-1)
        entrance=s==0
        bridge=.424<=f<.646
        last=s==len(form)//4-1
        full=not (entrance or bridge or last)
        at=1.25+j*bars*beat
        # Select a nearby inversion. Preserve the smooth bass-independent
        # inner parts across the bridge, then open out for the reprise.
        voicings=[list(notes[a:])+[q+12 for q in notes[:a]] for a in range(3)]
        v=notes[:4] if previous is None else min(voicings,key=lambda w:sum(abs(x-y) for x,y in zip(w,previous))+.66*abs(w[0]-53))[:4]
        previous=v
        def note(kind,pitch,start,length,gain,pan=0.,hit=1):
            wave=tone(kind,pitch+shift,round(length*beat,2),hit)
            mix(out,at+start*beat+rng.uniform(-.013,.014),wave,gain*rng.uniform(.917,1.046),pan)
        if j==len(form)-1:
            for a,n in enumerate(v):note('felt',n,.173*a,4.,.121,.16*a-.29)
            note('cello' if i<4 else 'upright',root+12,.04,4.,.17)
            continue
        if i<2:
            for a,n in enumerate(v):
                note('air' if i==0 or bridge else 'velour',n,.09*a,bars-.08,.119,(-1)**a*.51)
            if not entrance and not last:
                note('sub',root,0,m-.26,.31)
                if full:note('sub',root+(7 if k==1 else 0),m+.5,1.51,.24)
            if full:
                for a,step in enumerate((0,3,6,9,12,14) if i==0 else (1,4,6,7,10,13)):
                    note('spark' if i==0 else 'nylon',v[(k+a+1)%4]-12,step*.5,.56,.108,.34)
                for pos in ((0.,2.52,4.03,7.) if not i else (0.,1.52,4.04,5.53)):
                    mix(out,at+beat*pos,low,.197)
                for pos in [2.06,6.09]:mix(out,at+pos*beat,snare,.083,-.28)
            if (s%3==2 or bridge) and k==2:note('glass',notes[0]+12,1.,2.22,.124,.55)
        elif i<4:
            for a,n in enumerate(v):
                note('air' if i==2 else 'bow',n,.52*a,bars+.51,.109,(-1)**a*.62)
            if k!=3 or bridge:note('cello' if i==3 else 'viola',root+12,.33,bars-.46,.186)
            if full and k%2==0:
                for a,pos in enumerate([.0,.65,m+.47]):
                    note('glass' if i==2 else 'felt',v[(a+k)%4],pos,1.85,.132,.42-a*.32)
            if bridge and k!=2:note('harmonic',v[1]+12,m-.25,2.37,.09,-.36)
        else:
            for bar in range(2):
                pos=bar*m
                # Shell voicings leave a gap at the centre for the solo.
                for a in [0,1,3]:
                    note('copper' if i==4 else 'nylon',v[a],pos+.028*a+(.61 if bar else 0),m*.72,.151 if i==4 else .225,-.36,bar)
                if entrance or last:continue
                note('upright',root+(7 if bar and ch not in 'be' else 0),pos,1.73,.362)
                if full:
                    target=HARMONY[form[j+1]][0] if bar else root+7
                    note('upright',target-1,pos+m-1,.79,.21)
                    mix(out,at+(pos+1.02)*beat,sweep,.139,.44)
                    mix(out,at+(pos+m-.36)*beat,snare,.063,-.34)
            if k==2 and full:note('glass',v[1]+12,m+.64,1.72,.078,.4)
        if j<2 or (last and k>0):continue
        motif=middle if bridge else phrase
        answer=(s+k)%2==1
        lead=('copper','wire','glass','cello','breath','felt')[i]
        if bridge:lead=('wire','copper','viola','harmonic','copper','breath')[i]
        for a,onset in enumerate(TIMES[i]):
            if k==3 and a>3 or (not full and a in (1,4)) or (i in (2,3) and a%2):continue
            target=motif[(6-a if answer else a)]
            if a in (0,2,4,6) or bridge:
                target=min((x+o for x in notes for o in (0,12,24)),key=lambda x:abs(target-x))
            when=onset*bars+(.15 if answer else 0.)
            length=(2.82 if i in (2,3) else (1.31 if a in (0,3,6) else .67))
            note(lead,target,when,length,.246 if lead=='wire' else .154,.12,a%3)
            if k==2 and full and a==3:note('felt',v[2],when+.91,1.45,.106,-.53)
    if i<4:
        for beats,gain in [(.75,.131),(1.5,.067)] if i<2 else [(1.5,.189),(3.5,.09)]:
            n=round(beats*beat*SR)
            out[n:]+=out[:-n,::-1].copy()*gain
    out=score.room(out,[4.6,4.1,7.8,8.5,3.05,3.7][i])
    out=filt(out,[32,7100],'bandpass')
    fade=np.linspace(0,1,5*SR,dtype='f')[:,None]
    out[:len(fade)]*=fade
    out[-len(fade):]*=fade[::-1]
    score.write(stem,out,.091 if i in (2,3) else .105,.443,quality=4)
    for cache in (tone,timbre,voice):cache.cache_clear()

def street():
    # A seamless, muffled street bed. Circular filtering and two independent
    # tyre passes keep this much quieter than the rails.
    t=time(53.)
    rng=score.rng=np.random.default_rng(5102380)
    out=np.zeros((len(t),2),'f')
    for ch in range(2):
        floor=filt(rng.normal(size=len(t)),[90,530],'bandpass')
        out[:,ch]+=floor*.23+np.sin(tau*(98*t+.21*np.sin(tau*7*t/53)))*.022
    for at in (4.3,14.8,24.4,31.6,46.1):
        dur=rng.uniform(3.,5.4)
        v=time(dur)
        passing=filt(rng.normal(size=len(v)),[240,1680],'bandpass')
        sweep=np.sin(np.pi*v/dur)**3
        engine=np.sin(tau*(110*v+4.8*np.sin(np.pi*v/dur)))
        y=sweep*(.176*engine+passing*.44)
        out[round(at*SR):round(at*SR)+len(v)]+=y[:,None]*np.array([1-v/dur,v/dur]).T
    n=SR
    out[:n]=out[:n]*t[:n,None]+out[-n:]*(1-t[:n,None])
    score.write('street',out[:-n],.061,.231,quality=3)

if __name__=='__main__':
    names=[track[0] for track in PIECES]
    for item in sys.argv[1:] or names+['street']:
        if item=='street':street()
        else:render(names.index(item))
