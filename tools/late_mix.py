"""Produce a personal AAC listening copy of the nine new tracks in radio order."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
SEQUENCE=[
    ('sodium','Sodium Blue'), ('tideline','Tideline'), ('booth','Corner Booth'),
    ('last_tram','Last Tram'), ('reservoir','Reservoir'), ('sugar','Sugar Paper'),
    ('relay','Relay'), ('snowglass','Snow on Glass'), ('half_waltz','Half a Waltz')]
OVERLAP=4
def probe(path):
    cmd=['ffprobe','-v','error','-show_chapters','-show_format','-of','json',str(path)]
    return json.loads(subprocess.check_output(cmd))
def render(dest):
    metadata=[';FFMETADATA1','title=Night Transit — The Late Set','artist=Noflagassigned','album=Night Transit • 02:37']
    filters=[]
    inputs=[]
    clock=0.
    for i,(slug,title) in enumerate(SEQUENCE):
        src=ROOT/'game/media'/(slug+'.ogg')
        inputs.extend(['-i',str(src)])
        duration=float(probe(src)['format']['duration'])
        start=clock
        clock+=duration-(OVERLAP if i+1<len(SEQUENCE) else 0)
        metadata.extend(['[CHAPTER]','TIMEBASE=1/1000','START='+str(round(start*1000)),
                         'END='+str(round(clock*1000)),'title='+title])
        if i:
            filters.append(f'[{prev}][{i}:a]acrossfade=d={OVERLAP}:c1=qsin:c2=qsin[m{i}]')
        prev=f'm{i}' if i else '0:a'
    with tempfile.TemporaryDirectory() as temp:
        notes=Path(temp)/'set.txt'
        notes.write_text('\n'.join(metadata)+'\n',encoding='utf8')
        subprocess.run(['ffmpeg','-y','-v','error',*inputs,'-i',str(notes),
            '-filter_complex',';'.join(filters),'-map',f'[{prev}]','-map_chapters',str(len(SEQUENCE)),
            '-map_metadata',str(len(SEQUENCE)),'-ar','44100','-c:a','aac','-b:a','160k',
            '-movflags','+faststart',str(dest)],check=True)
    result=probe(dest)
    assert [c['tags']['title'] for c in result['chapters']]==[name for _,name in SEQUENCE]
    assert abs(clock-float(result['format']['duration']))<.1
    print(dest,round(clock,1),'seconds',dest.stat().st_size,'bytes')
if __name__=='__main__':
    out=ROOT.parent/'deliverables'
    out.mkdir(exist_ok=True)
    render(out/'Night-Transit-v04-Late-Set.m4a')
