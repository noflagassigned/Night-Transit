"""Score and render the first receiver programme, rails and rain from seed.
No samples. Linear floating-point stereo bus, circular tails for playback.
"""
from pathlib import Path
import json, subprocess
import numpy as np
from scipy import signal
from scipy.ndimage import gaussian_filter1d

OUT = Path(__file__).resolve().parents[1]/'game/media'
SR = 32000
tau = 2*np.pi
rng = np.random.default_rng(23791)
def time(seconds):
    return np.arange(round(SR*seconds),dtype=np.float64)/SR

def filt(y, hz, kind='lowpass', order=2):
    return signal.sosfilt(signal.butter(order,hz,kind,fs=SR,output='sos'),y,axis=0).astype('f')

def mix(buf, sec, wave, gain, pan=0.):
    """Equal power pan, fold release over boundary."""
    offset=round(sec*SR)%len(buf)
    tone=wave.astype('f')[:,None]*np.array([gain*np.sqrt(1-pan),gain*np.sqrt(1+pan)],'f')
    n=min(len(buf)-offset,len(wave))
    buf[offset:offset+n]+=tone[:n]
    if n<len(wave): buf[:len(wave)-n]+=tone[n:]

def write(name,y, rms, ceiling, quality=6):
    y-=y.mean(axis=0)
    y*=rms/np.sqrt(np.mean(y**2))
    y=ceiling*np.tanh(y/ceiling)
    print(name,len(y)/SR,'seconds, peak',np.abs(y).max(),'RMS',np.sqrt(np.mean(y**2)),flush=True)
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ac','2','-ar',str(SR),'-i','-','-c:a','libvorbis','-q:a',str(quality),str(OUT/(name+'.ogg'))],input=y.astype('<f').tobytes(),check=True)

def room(y, length=5.2):
    t=time(length)
    for ch in range(2):
        ir=filt(rng.standard_normal(len(t)),[160,4400],'bandpass')*np.exp(-t*6/length)*(1-np.exp(-t*7))
        ir[:1200]=0
        ir/=np.linalg.norm(ir)
        echo=signal.oaconvolve(y[:,ch],ir.astype('f'))
        echo[:len(ir)-1]+=echo[len(y):]
        y[:,ch]+=.38*echo[:len(y)]
    return y

def note(voice,midi,hold):
    f=440*2**((midi-69)/12)
    t=time(hold+{'fog':3.8,'reed':2.4,'sub':.55,'keys':2.5,'bell':3.8}[voice])
    p=t*tau*f
    if voice=='fog':
        # slow, chorused strings. Two detuned oscillators with separate drift
        a=p*1.002+.2*np.sin(tau*.31*t)
        b=p*.9978+.27*np.sin(tau*.4*t+1.2)
        y=(np.sin(a)+np.sin(b)+.24*np.sin(2*b)+.11*np.sin(3*a))*.53
        env=(1-np.exp(-t*1.2))*np.exp(-np.maximum(0,t-hold)*1.9)
    elif voice=='sub':
        y=np.sin(p)+.32*np.sin(2*p)+.1*np.sin(3*p)
        env=(1-np.exp(-t*9))*np.exp(-np.maximum(0,t-hold)*12)
    elif voice=='reed':
        y=np.sin(p+.08*np.sin(t*26)+.27*np.sin(p*2.001))+.17*np.sin(p*2)+.09*np.sin(p*.5)
        env=(1-np.exp(-t*7))*np.exp(-t*.41-np.maximum(0,t-hold)*2.6)
    else:
        bell=voice=='bell'
        # inharmonic tine transient settling into a round electric piano
        index=(.28 if bell else .63)*np.exp(-t*4)+.13*np.exp(-t*.7)
        y=np.sin(p+index*np.sin(p*(3.498 if bell else 2.002)))+.18*np.sin(p*2.003)+.045*np.sin(p*4.994)*np.exp(-t*2)
        env=(1-np.exp(-t*(30 if bell else 95)))*np.exp(-t*(.56 if bell else .93)-np.maximum(0,t-hold)*2.5)
    return y*env*np.minimum(1,(t[-1]-t)*10)

def score():
    beat=60/72
    # harmonic waypoints, open inversions in F# minor, two bars per change
    chords={
        'D':(38,[54,57,61,64,69]), 'E':(40,[54,56,59,62,66]),
        'F':(30,[52,56,57,61,68]), 'C':(37,[52,56,59,63,68]),
        'A':(33,[52,56,59,61,64]), 'B':(35,[50,54,57,61,66]),
        'G':(32,[52,56,59,64,66]), 'S':(37,[54,56,59,61,68]),
    }
    # exposition, answers, lift, spectral bridge, return and coda
    forms=['DAFE','DEFC','DBFE','DAEG','BCAF','DEFS','BDEA','FCDS','DBAE','DEFC','DBFS','FAED']
    # onset in beats, note, held beats. Intentional rests between phrases.
    phrases=[
        [(1,69,1.45),(2.65,73,.6),(3.5,76,2),(6.4,73,1)],
        [(.55,71,.63),(1.5,69,2.5),(5,64,2)],
        [(0,68,1.5),(2,69,1),(3.5,73,2.3),(6.5,68,.72)],
        [(0,66,3),(4.5,64,1),(5.55,61,1.75)],
    ]
    buf=np.zeros((round(len(forms)*32*beat*SR),2),'f')
    events=[]
    def play(voice,n,when,dur,gain,pan):
        onset=when*beat+rng.uniform(-.018,.018)
        level=gain*rng.uniform(.9,1.07)
        events.append([voice,int(n),round(onset,4),round(dur*beat,4),round(level,5),round(pan,4)])
        mix(buf,onset,note(voice,n,dur*beat),level,pan)
    for section,form in enumerate(forms):
        for bar,key in enumerate(form):
            bass,tones=chords[key]
            at=section*32+bar*8
            for i,n in enumerate(tones[:4]):
                play('fog',n,at-.3+.12*i,7.85,.122,(-1)**i*.47)
            if 0<section<11:
                play('sub',bass,at,6.2,.32,0)
                if section in (3,4,5,8,9):
                    play('sub',bass+12,at+6.55,1,.19,0)
            patt=[[0,2,3],[1,2,4],[0,1,3],[0,2,4]][(bar+section)%4]
            for i,k in enumerate(patt):
                play('keys',tones[k],at+.09*i,3.9,.23,-.16+.14*i)
            if section!=6:
                for i,k in enumerate((2,4,3) if bar%2 else (4,2,1)):
                    play('keys',tones[k],at+[3.52,4.55,5.99][i],1.9,.13,.32-i*.18)
            if section in (1,2,3,5,8,9,10):
                shift=section in (3,5,9)
                for i,(pos,n,dur) in enumerate(phrases[bar]):
                    if section in (2,10) and i==1: continue
                    # adapt accents to current chord, keep passing tones
                    if shift or i==0:
                        n=min([v+o for v in tones for o in (0,12)],key=lambda x:abs(x-n-(3 if shift else 0)))
                    play('reed' if section in (3,5,8) else 'keys',n,at+pos+(.35 if shift else 0),dur,.23,-.09)
            if section in (0,4,6,7,11):
                play('bell',tones[2+(bar%2)]+12,at+2.53,3,.093,.44)
                if bar%2: play('bell',tones[1]+12,at+5,2,.088,-.39)
            if section in (3,4,5,8,9):
                t=time(.56)
                for offset in (0,3.5,5.98):
                    mix(buf,(at+offset)*beat,np.sin(tau*(48*t+1.65*(1-np.exp(-t*26))))*np.exp(-t*9),.25)
                for offset in (2.03,6.03):
                    hiss=filt(rng.normal(size=len(t)),[430,3400],'bandpass')
                    mix(buf,(at+offset)*beat,hiss*np.exp(-t*16)*(1-np.exp(-t*170)),.09,-.28)
    (OUT.parent.parent/'project'/'score.json').write_text(json.dumps(dict(seed=23791,bpm=72,form=forms,events=events),separators=(',',':')))
    dry=buf.copy()
    for channel in (0,1):
        for i in range(1,4):
            buf[:,channel]+=.29**i*np.roll(dry[:,(channel+i)%2],round(.75*beat*SR*i))
    write('last_light',filt(room(buf),[35,7300],'bandpass'),.115,.56)

def ambience():
    n=SR*72
    t=np.arange(n)/SR
    def noise(): return rng.normal(size=n)
    rails=np.zeros((n,2),'f')
    # A shared low undercarriage resonance, then independent sidewall flex
    common=filt(noise(),[38,144],'bandpass')*.56+np.sin(tau*t*47+.8*np.sin(t*tau/9))*.013
    for ch in range(2):
        rails[:,ch]=common+filt(noise(),[77,390],'bandpass')*.19+filt(noise(),[420,2100],'bandpass')*.031
    for i in range(50):
        at=i*1.44+rng.normal()*.009
        gain=rng.uniform(.73,1.15)
        x=time(.82)
        for delay,level in [(0,1),(.163,.64),(.72,.23),(.87,.17)]:
            y=sum(np.sin(tau*x*f)*np.exp(-x*d)*v for f,d,v in [(71,10,.44),(116,15,.31),(216,19,.18),(578,25,.08)])
            y+=filt(rng.normal(size=len(x)),[160,1490],'bandpass')*np.exp(-x*17)
            mix(rails,at+delay,y*(1-np.exp(-x*95)),.16*gain*level,rng.uniform(-.34,.34))
    write('rails',rails,.083,.36)
    rain=np.zeros((n,2),'f')
    for ch in range(2):
        rain[:,ch]=(.86+.1*np.sin(t*tau/18+ch)+.06*np.cos(t*tau/8))*(
            filt(noise(),[300,5200],'bandpass')*.078+filt(noise(),[136,710],'bandpass')*.18)
    x=time(.16)
    for i in range(5300):
        f=rng.uniform(450,2600)
        drip=(np.sin(tau*f*x*(1+x*1.7))+.54*rng.normal(size=len(x)))*np.exp(-x*rng.uniform(68,245))*(1-np.exp(-x*780))
        mix(rain,rng.uniform(0,72),drip,rng.uniform(.02,.14),rng.uniform(-1,1))
    for a in [rain]:
        # cross blend the two edges of the noise floor
        k=SR
        u=np.linspace(0,np.pi/2,k)[:,None]
        a[:k]=a[:k]*np.sin(u)+a[-k:]*np.cos(u)
    write('rain',rain[:-SR],.061,.29)

if __name__=='__main__':
    ambience()
    score()
