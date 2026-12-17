"""The Long Crossing • written eight-bar phrases, soloists and replies.
Render with python3 tools/crossing_score.py [stem ...]. No external samples.
"""
from functools import lru_cache
import sys

import numpy as np
import score
from score import SR, mix, time, filt, tau
from windows_lit import tone
from moonlight import HARMONY

# Each chord occupies two bars. Four sections overlap: lift, bridge, reprise, coda.
# Solo and answering line are independent, with silence between their phrases.
PIECES = [
    ('long_crossing', 74, 4, -4, 'DFAC DFES DAFG CEGS AFCD bFGS bNfC DGSF EACF DAFG DSEG DFAD',
     [69,72,76,74,69,65,64,62], [60,64,65,69,67], 'brass','felt'),
    ('peripheral_roads', 85, 4, 1, 'ECFA ECDA FLSG CEFA ECDG CELA HbTF MCFE FDSG FLEA CESA ECFA ECDA ECeA',
     [71,74,76,71,69,64,67,62], [64,60,62,67,65], 'prism','nylon'),
    ('beneath_water', 50, 3, 0, 'ACFD CAEG CFAE DGHE bNMT fCFA DGSF CEAD AEFD DCGE CDFA',
     [72,67,64,65,69,67,62,64], [60,64,67,71,65], 'harp','cello'),
    ('aircraft_lights', 46, 4, -2, 'FCEG FEAS CfNb TfMG DAGE CFES GDFG CSFC',
     [65,67,72,71,67,76,74,71], [64,60,62,65,64], 'organ','glass'),
    ('table_for_one', 79, 4, 3, 'CaeA DGLG CFDG CcFD AeDG bPCE NTbG fCBa DFGS CEaD GCFM DCAG CDFC',
     [76,72,69,71,74,67,64,62], [60,62,64,67,71], 'reed','copper'),
    ('bakery_upstairs', 68, 3, -1, 'AFce DAeA DFAG CcFA CEaD LGFG bTfC bPbF fCDE aDGC EAFD GCSA FEDG FDeA DGeA',
     [69,67,72,71,69,64,65,62], [65,64,60,62,64], 'felt','organ')
]
RHYTHMS = [
    (0,.126,.25,.395,.553,.69,.813,.914),(.061,.184,.312,.375,.562,.62,.741,.88),
    (0,.171,.249,.33,.496,.59,.76,.89),(.12,.18,.31,.52,.563,.66,.73,.868),
    (0,.102,.225,.312,.477,.578,.69,.87),(.08,.168,.26,.325,.515,.667,.72,.903)
]


@lru_cache(maxsize=94)
def sound(name, key, hold, touch):
    if name not in ('brass','reed','organ','harp','mist'):
        return tone(name,key,hold,touch)
    t=time(hold+3.2)
    phase=tau*440*2**((key-69)/12)*t
    rel=np.maximum(0.,t-hold)
    pressure=(1.-np.exp(-2.4*t))*(1.-np.exp(-1.9*np.maximum(0.,hold-t)))
    v=phase+.21*pressure*np.sin(tau*4.61*t+.18*np.sin(5.*t))
    if name=='harp':
        # Inharmonic upper strings fade first. One side of the soundboard
        # rings over into the next chord, especially at the slower tempo.
        y=np.zeros_like(t)
        for i in range(1,8):
            bend=i*np.sqrt(1.+.00021*i*i)
            y+=np.sin(phase*bend)*np.cos(.46*i+.09*key)*np.exp(-(.33+.19*i)*t)/i
        y+=.7*np.sin(phase*1.0013)*np.exp(-.45*t)
        env=(1.-np.exp(-t*86.))*np.exp(-.97*rel)
    elif name=='mist':
        y=.42*np.sin(.9986*v)+.44*np.sin(v)+.36*np.sin(v*1.0021)
        y+=.16*np.sin(2.001*v+.68*np.cos(t*1.14))
        env=(1-np.exp(-.89*t))*(.64+.13*np.cos(t*.87+key))*np.exp(-.94*rel)
    elif name=='organ':
        y=.81*np.sin(v)+.26*np.sin(2.002*v)+.32*np.sin(3.*v)+.074*np.sin(5.01*v)
        y*=.88+.12*np.cos(t*29.+key*.4)
        env=(1.-np.exp(-7*t))*np.exp(-.25*t-2.*rel)
    elif name=='brass':
        v+=.51*np.exp(-6*t)
        y=np.sin(v+(.13+.41*pressure)*np.sin(v))+.11*pressure*np.sin(3.*v)
        env=(1.-np.exp(-7.*t))*np.exp(-.24*t-3.1*rel)
    else:
        noise=np.random.default_rng(key+417).normal(size=len(t))
        breath=filt(noise,[412,2150],'bandpass')
        y=np.sin(v)+.29*np.sin(3.002*v)+.1*np.sin(5*v)+.14*pressure*np.sin(2*v)
        y+=breath*(.029+.12*np.exp(-8.*t))
        env=(1-np.exp(-16.*t))*np.exp(-.38*t-4.*rel)
    return (y*env*np.clip((t[-1]-t)*6.,0.,1.)).astype('f')


def render(i):
    stem,bpm,meter,shift,score_form,call,answer,lead,reply=PIECES[i]
    parts=score_form.split()
    assert all(len(part)==4 for part in parts)
    harmony=''.join(parts)
    beat=60./bpm
    span=meter*2
    out=np.zeros((round((len(harmony)*span*beat+10)*SR),2),'f')
    rng=score.rng=np.random.default_rng(520237+i)
    t=time(1.84)
    brush=filt(rng.normal(size=len(t)),[680,5240],'bandpass')
    swish=brush*(1.-np.exp(-7.*t))*np.exp(-3.6*t)
    rim=brush*(1.-np.exp(-37.*t))*np.exp(-21*t)
    drum=np.sin(tau*(44.*t+1.8*(1.-np.exp(-19*t))))*np.exp(-7.*t)*(1.-np.exp(-60*t))
    previous=None
    for j,letter in enumerate(harmony):
        s,k=divmod(j,4)
        arc=s/(len(parts)-1)
        change=.401<arc<.647
        rest=s in (0,len(parts)-1)
        main=not (rest or change)
        root,notes=HARMONY[letter]
        at=1.25+j*span*beat
        choices=[list(notes[p:])+[x+12 for x in notes[:p]] for p in range(3)]
        voices=(choices[0] if previous is None else min(choices,key=lambda v:sum(
            abs(a-b) for a,b in zip(v,previous))+.43*abs(v[0]-53)))[:4]
        previous=voices

        def play(kind,n,pos,dur,amp,pan=0.,touch=1):
            wave=sound(kind,n+shift,round(dur*beat,2),touch)
            mix(out,at+beat*pos+rng.uniform(-.015,.015),wave,amp*rng.uniform(.925,1.04),pan)

        def chord_tone(n):
            return min((x+p for x in notes for p in (-12,0,12,24)),key=lambda x:abs(x-n))

        if j==len(harmony)-1:
            for a,n in enumerate(voices):play('harp' if i<4 else 'felt',n,a*.23,span-1,.144,.22*a-.32)
            play('cello',root+12,0,span-.8,.202)
            continue
        if i<4:
            for a,n in enumerate(voices):
                play('mist' if not change else 'air',n,a*(.064 if i<2 else .31),span+.43,.144,(-1)**a*.56)
        if i in (0,1):
            if not rest:play('sub',root,0,meter-.45,.3)
            if main:
                play('sub',root+(7 if k%2 else 0),meter+.48,2.22,.21)
                ticks=(0,3,5,8,11,12,14) if i==0 else (1,2,5,7,8,10,13,15)
                for a,v in enumerate(ticks):
                    play('spark' if i==0 else 'tines',voices[(a+s)%4]-12,v*.5,.52,.101,.33)
                for n in ([0.,3.51,5.5] if i==0 else [0.,1.48,4.03,6.6]):
                    mix(out,at+n*beat,drum,.197)
                for n in (2.04,6.06):mix(out,at+n*beat,rim,.084,-.25)
            elif change and k%2:play('cello',root+12,.62,span-1.1,.13,-.17)
        elif i in (2,3):
            play('cello' if i==2 else 'viola',root+12,.32,span-.49,.18)
            if not rest:
                for a,u in enumerate((.08,.31,.54,.812)):
                    if k==3 and a>1:continue
                    play('glass' if i==3 else 'nylon',voices[(s+a)%4],u*span,1.83,.11,.5-.31*a)
            if main and k==2:play('harmonic',voices[1]+12,meter+.24,2.,.08,.45)
        else:
            for bar in range(2):
                p=bar*meter
                for a in [0,1,3]:
                    play('copper' if i==4 else 'felt',voices[a],p+a*.036+(.61 if bar else 0.),meter*.67,.155,-.38,bar)
                if rest:continue
                play('upright',root+(7 if bar and k!=3 else 0),p,1.92,.35)
                if main:
                    dest=HARMONY[harmony[j+1]][0] if bar else root+7
                    play('upright',dest+(1 if k==1 else -1),p+meter-1,.82,.199)
                    mix(out,at+(p+.98)*beat,swish,.129,.38)
                    mix(out,at+(p+meter-.302)*beat,rim,.078,-.45)
        if j<2 or (rest and k>0):continue
        # Alternate phrases. Leave the fourth pair of bars to a different
        # player, and let the principal voice rest entirely in the bridge.
        if change or k==3:
            for a,n in enumerate(answer):
                if (a+k)%4==0:continue
                play(reply,chord_tone(n+(5 if change else 0)),(.075+a*.169)*span,1.67,.162,-.225)
        else:
            melody=call if k!=1 else call[2:]+call[:2]
            for a,u in enumerate(RHYTHMS[i]):
                if (a%2 and i in (2,3)) or (rest and a%3) or (k==1 and a>=5):continue
                n=melody[a]
                if a%2==0 or s%3==1:n=chord_tone(n)
                play(lead,n,u*span,2.31 if i in (2,3) else (.76 if a%2 else 1.05),
                     .177 if lead!='harp' else .22,.17,a%3)
            if arc>.66 and k==1:
                play(reply,chord_tone(answer[s%5]),span*.73,1.74,.124,-.21)
    if i<4:
        for wait,gain in ((.75,.124),(1.50,.065)) if i<2 else ((1.5,.18),(3.5,.088)):
            delay=round(wait*beat*SR)
            out[delay:]+=out[:-delay,::-1].copy()*gain
    out=score.room(out,[5.8,4.4,8.8,9.2,3.5,3.9][i])
    out=filt(out,[31,7420],'bandpass')
    fade=np.linspace(0,1,5*SR,dtype='f')[:,None]
    out[:len(fade)]*=fade
    out[-len(fade):]*=fade[::-1]
    score.write(stem,out,.092 if i in (2,3) else .104,.437,quality=4)
    sound.cache_clear()
    tone.cache_clear()


if __name__=='__main__':
    for number,piece in enumerate(PIECES):
        if len(sys.argv)==1 or piece[0] in sys.argv[1:]:
            render(number)
