"""One local CPU model per listening session. Only the session path is in argv."""
import array
import json
import os
from pathlib import Path
import sys
import time
import wave

ROOT = Path(__file__).resolve().parent
MODEL = "kokoro-int8-multi-lang-v1_0"

def engine(folder):
    sys.path.insert(0,str(folder))
    if os.name=="nt":
        global dll_path
        dll_path=os.add_dll_directory(str(folder/"sherpa_onnx/lib"))
    import sherpa_onnx as s
    os.chdir(folder/MODEL)
    k=s.OfflineTtsKokoroModelConfig("model.int8.onnx","voices.bin","tokens.txt",
        lexicon="lexicon-us-en.txt,lexicon-zh.txt",data_dir="espeak-ng-data")
    c=s.OfflineTtsConfig(model=s.OfflineTtsModelConfig(kokoro=k,num_threads=2))
    if not c.validate():
        raise ValueError("Invalid Kokoro data")
    return s.OfflineTts(c),s.GenerationConfig

def render(model, req, dest):
    tts,config=model
    text=req["text"].strip()
    if not text or len(text)>700:
        raise ValueError("Invalid phrase")
    g=config()
    g.sid=int(req["voice"])
    g.speed=min(1.5,max(.7,float(req["speed"])))
    if g.sid<45:
        g.extra={"lang":"es" if g.sid in (28,29) else ("en-gb" if g.sid>=20 else "en-us")}
    audio=tts.generate(text,g)
    samples=audio.samples
    if not samples or not 0<audio.sample_rate<=48000:
        raise ValueError("No speech")
    peak=max(abs(min(samples)),max(samples))
    # Bound sentence peaks and feather both cuts. Leave breath and pauses intact.
    gain=min(1.35,.69/max(.001,peak))*32767
    pcm=array.array("h",(int(x*gain) for x in samples))
    for i in range(min(240,len(pcm)//2)):
        pcm[i]=int(pcm[i]*i/240)
        pcm[-1-i]=int(pcm[-1-i]*i/240)
    with wave.open(str(dest),"wb") as f:
        f.setparams((1,2,audio.sample_rate,0,"NONE",""))
        f.writeframes(pcm.tobytes())

def serve(folder):
    if os.name=="nt":
        import ctypes
        win=ctypes.windll.kernel32
        win.SetPriorityClass(win.GetCurrentProcess(),0x4000)
    else:
        os.nice(5)
    model=engine(ROOT/"kokoro-v1")
    ticket=folder/"request"
    last=time.monotonic()
    while folder.is_dir() and time.monotonic()-last<120:
        if not ticket.exists():
            time.sleep(.045)
            continue
        data=json.loads(ticket.read_text("utf8"))
        ticket.unlink()
        temp=folder/"audio.tmp"
        try:
            render(model,data,temp)
            temp.replace(folder/"speech.wav")
        except Exception:
            (folder/"failed").touch()
            return
        last=time.monotonic()

if __name__=="__main__":
    if sys.argv[1]=="--check":
        stage=Path(sys.argv[2]).resolve()
        sample=stage/"test.wav"
        render(engine(stage),{"voice":3,"speed":1,"text":"Rain fell softly on the glass."},sample)
        if sample.stat().st_size<4800:
            raise ValueError("Check failed")
        sample.unlink()
    else:
        serve(Path(sys.argv[1]).resolve())
