"""The Living Window. Written phrases, improvised inner voices and original oscillators.
Each row describes two-bar changes, the pickup, the answer and the return.
"""
import sys
from functools import lru_cache
import numpy as np
from crossing_score import HARMONY, sound, tone
import score
from score import SR, time, mix, tau, filt

# Tempo, metre, key offset, lead, responder, form and two related motifs.
SUITE = [
 ("district",77,4,2,"prism","tines","AEFD ACES FAEC DSFA bGFE DSEG bFEA fNCE AEFD CGFA DSEA FDEA","76 71 69 72 71 64","64 67 69 72 67"),
 ("last_service",82,4,-1,"brass","spark","DFCE DAFE GCLA FADE SGFD EHCF bNFc TFGS fDEA DAFG DFCA EFGD bFAD","65 72 74 76 72 69","62 64 69 67 65"),
 ("inland",49,4,-3,"glass","harp","FCAE DAFE CAFE FSEG bNMT CHFG AFCG DAFF","69 76 74 72 67 64","65 69 72 79 76"),
 ("soundings",47,3,1,"air","bells","CFDA FCED ACSD bTFN MCTf DFEA FLGD CFDA FCEA SGCC","76 79 74 72 64 67","67 62 69 71 72"),
 ("awning",72,4,-2,"reed","felt","EaDG CFaD EAFG DGCa DGCE fNMT bGCE BEaD FaDe DGCa EFAG DGCC","71 69 67 64 62 65","67 69 72 74 71"),
 ("cupboard",66,3,2,"felt","nylon","FDGS CcDA DGLG CDFC EGCF bNMT fCEa DGFa DEfC CcDA FGeA DFED GCFf DGSF","72 69 65 64 62 67","60 64 65 67 72"),
 ("carbon_copy",81,4,0,"celeste","reed","CDGC EAFG CEGS CFfC DGEA BECF DfCb bNMT DGEa DGCE CFfC CEDG CSCC","76 74 67 69 71 72","64 60 62 65 67"),
 ("aquarium",62,3,-1,"bells","organ","AFCD eAEF DFEA CFAE bNCE fTFG DGLG CFEA aDSF CFED EADG CFEA DEAA","69 72 76 79 76 71","69 67 60 62 64"),
 ("closing_ledger",74,4,-4,"organ","celeste","DGCE aDFG CFAD SGCF fCEa DFNG bNME TFGS DGeA DGCE FADE SGCC","62 69 72 71 65 64","65 64 60 62 67"),
 ("tea_break",69,3,3,"nylon","brass","CEAF DGCa DGCE CFfC AFCE BEaD bFNT fCGE FGLG CFfC CcAD EAFG DGeA FCFa DGCC","67 76 72 69 65 67","64 67 74 72 71"),
 ("desk_fan",84,4,-2,"brass","bells","FCED FGCE DGLG CcAD DGCE aDFG bGCF fCTb NTFG DGeA DGCF FGCE DGeA CFDF","69 67 65 72 74 76","65 62 60 64 69"),
 ("night_audit",68,4,1,"felt","organ","ADEF DGeA DCEA FADG bFfC NSTb fCEa DGCE ACFE DAFG DGeA","64 72 71 69 67 62","69 65 64 62 60")
]
RHYTHM=[(.0,.185,.252,.49,.622,.816),(.06,.124,.304,.39,.58,.79),
        (.0,.24,.341,.51,.67,.88),(.125,.256,.415,.62,.74,.826),
        (.04,.186,.331,.49,.585,.834),(.01,.169,.32,.57,.75,.9)]

@lru_cache(112)
def note(kind,n,d,touch):
    if kind not in ("celeste","bells","suitcase"):
        return sound(kind,n,d,touch)
    t=time(d+2.4)
    v=tau*440*2**((n-69)/12)*t
    # Slow drift in the motor, tone bars ringing behind a soft felt strike.
    v+=.06*np.sin(t*6.42+.31*n)+.012*np.sin(t*27)
    if kind=="suitcase":
        index=(.38+.19*touch)*np.exp(-4*t)+.108
        y=np.sin(v+index*np.sin(2.003*v))+.29*np.sin(.998*v)+.11*np.sin(3.01*v)*np.exp(-1.7*t)
        env=(1-np.exp(-49*t))*np.exp(-.52*t-3*np.maximum(0,t-d))*(.88+.12*np.cos(26*t))
    else:
        y=np.sin(v)+.33*np.sin(1.002*v)+.14*np.sin((4.013 if kind=="bells" else 2.66)*v)*np.exp(-3.6*t)
        env=(1-np.exp(-65*t))*np.exp(-(.74 if kind=="bells" else 1.25)*t-1.48*np.maximum(0,t-d))
    return (y*env*np.minimum(1,(t[-1]-t)*10)).astype("f")

def render(i):
    stem,bpm,meter,shift,lead,reply,form,hook,echo=SUITE[i]
    melody=list(map(int,hook.split()))
    answer=list(map(int,echo.split()))
    beat=60/bpm
    span=2*meter
    progression=form.replace(" ","")
    duration=span*len(progression)*beat+9
    assert 290<duration<360, (stem,duration)
    out=np.zeros((round(duration*SR),2),"f")
    rng=score.rng=np.random.default_rng(56000+i)
    t=time(1.6)
    noise=filt(rng.normal(size=len(t)),[700,5900],"bandpass")
    brush=noise*(1-np.exp(-14*t))*np.exp(-5*t)
    tick=noise*np.exp(-29*t)*(1-np.exp(-131*t))
    kick=np.sin(tau*(47*t+1.9*(1-np.exp(-17*t))))*np.exp(-8*t)*(1-np.exp(-52*t))
    last=None
    for j,ch in enumerate(progression):
        section,k=divmod(j,4)
        start=1.4+span*j*beat
        pos=j/len(progression)
        breakaway=.407<pos<.615
        edges=section in (0,len(progression)//4-1)
        root,keys=HARMONY[ch]
        shapes=[list(keys[p:])+[x+12 for x in keys[:p]] for p in range(3)]
        chord=min(shapes,key=lambda v:sum(abs(a-b) for a,b in zip(v,last or keys))+.75*abs(54-v[0]))
        last=chord
        def put(voice,n,at,d,vel,pan=0,touch=1):
            wave=note(voice,n+shift,round(beat*d,2),touch)
            mix(out,start+at*beat+rng.uniform(-.017,.017),wave,vel*rng.uniform(.9,1.045),pan)
        def resolve(n):
            return min([p+o for p in keys for o in (-12,0,12,24)],key=lambda pitch:abs(n-pitch))
        if j==len(progression)-1:
            for a,n in enumerate(chord[:4]):put("suitcase",n,.14*a,4,.17,a*.24-.41)
            put("cello",root+12,.22,4.7,.173)
            continue
        if i<4:
            for a,n in enumerate(chord[:4]):
                put("mist" if i%2==0 else "air",n,a*.25,span+.24,.149,(-1)**a*.48)
            if i<2 and not edges:
                put("sub",root,0,2.62,.33)
                put("sub",root+7,meter+.51,1.43,.199)
                if not breakaway:
                    for a in ((0,2.48,4,7) if not i else (0,3.48,5.54)):
                        mix(out,start+beat*a,kick,.21)
                    for a in range(8):
                        if (a+section)%4:put("spark",chord[(a+section)%4],a+.48,.42,.082,-.38)
            if i>=2:
                put("cello",root+12,.13,span-.2,.22)
                if k!=3:put("harp",chord[2],.21,span*.63,.18,-.36)
        else:
            for bar in range(2):
                p=bar*meter
                if bar and (edges or (breakaway and k%2)):continue
                for a in (0,1,3):
                    at=p+.035*a+(0 if not bar else [.48,.02,.63,.3][i%4])
                    put("suitcase" if i>=6 else "copper",chord[a],at,meter*.74,.158,-.28,bar)
                if edges:continue
                put("upright",root+(7 if bar and k%2==0 else 0),p,1.73,.36)
                if not breakaway:
                    if bar:put("upright",HARMONY[progression[j+1]][0]-1,p+meter-.8,.64,.157)
                    mix(out,start+(p+1.04)*beat,brush,.147,.38)
                    mix(out,start+(p+meter-.36)*beat,tick,.091,-.3)
                    if i in (6,8,10):mix(out,start+p*beat,kick,.098)
                if i>=6 and k==2 and bar:put("bells",chord[2]+12,p+.6,1.32,.083,.36)
        if j<3 or (edges and k>1):continue
        if breakaway or k==3:
            for a,n in enumerate(answer):
                if (a+section)%4!=0:put(reply,resolve(n+(5 if breakaway else 0)),span*(.05+.178*a),1.34,.149,-.23)
        else:
            phrase=melody[2:]+melody[:2] if k==1 else melody
            for a,at in enumerate(RHYTHM[i%6]):
                if (i in (2,3) and a%2) or (k==2 and a>=4) or (edges and a%3):continue
                n=phrase[a]+(2 if section%3==2 else 0)
                if a%2==0 or section%3==2:n=resolve(n)
                put(lead,n,span*at,2.71 if i in (2,3) else (.79 if a%2 else 1.18),.184,.17,a%3)
            if k==2 and pos>.67:put(reply,resolve(answer[section%5]),span*.76,1.29,.137,-.37)
    if i<4:
        wait=round(beat*SR*(1.5 if i>=2 else .75))
        out[wait:]+=out[:-wait,::-1].copy()*.147
    out=score.room(out,7.3 if i<4 else 3.3)
    if i>=6:
        out+=rng.normal(0,.00046,out.shape).astype("f")
        np.tanh(out*1.21,out=out)
    out=filt(out,[32,5860 if i>=6 else 7500],"bandpass")
    fade=np.linspace(0,1,5*SR,dtype="f")[:,None]
    out[:len(fade)]*=fade
    out[-len(fade):]*=fade[::-1]
    score.write(stem,out,.094 if i in (2,3) else .101,.429,quality=4)
    note.cache_clear()
    sound.cache_clear()
    tone.cache_clear()

if __name__=="__main__":
    for index,row in enumerate(SUITE):
        if len(sys.argv)==1 or row[0] in sys.argv[1:]:render(index)
