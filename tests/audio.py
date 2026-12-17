"""Decode delivered audio including the programme lengths and mixer peak bound."""
import numpy as np
import subprocess
from pathlib import Path

root=Path(__file__).resolve().parents[1]/'game/media'
length=0.
peaks={}
def check(track):
    data=subprocess.check_output(['ffmpeg','-loglevel','error','-i',str(root/(track+'.ogg')),'-f','f32le','-'])
    a=np.frombuffer(data,'<f').reshape((-1,2))
    jump=abs(a[-1]-a[0]).max()
    rms=np.sqrt(np.mean(a[:len(a)//3200*3200].reshape((-1,6400))**2,axis=1))
    peak=abs(a).max()
    peaks[track]=float(peak)
    print(track,round(len(a)/32000,3),'seconds, peak',round(float(peak),4),'loop delta',round(float(jump),4))
    assert np.isfinite(a).all() and peak<.6 and abs(a.mean())<.003 and rms.max()<.3 and np.sqrt(np.mean(a*a))>.02
    if track in added:
        assert abs(a[:3200]).max()<.015 and abs(a[-3200:]).max()<.015
        assert rms.max()<.25 and np.percentile(rms,75)>np.percentile(rms,25)*1.08
        # Require distinct melodies and changing phrases, tolerating reprises.
        energy=rms[:len(rms)//120*120].reshape(-1,120)
        assert len(np.unique(energy.round(3),axis=0))==len(energy)
        fingerprints.add(hashlib.sha256(a.tobytes()).hexdigest())
    return len(a)/32000
music=['last_light','copper','platform','estuary','ferry','islands','velvet','linen','weekend','signal','halogen','shoals','cirrus','linenroom','terrace']
added=['sodium','last_tram','relay','tideline','reservoir','snowglass','booth','sugar','half_waltz']
moonlight=['arc_lamps','silk_circuit','moon_ladder','still_fjord','night_porter','blue_porcelain']
added+=moonlight
added+='concrete_rain last_passenger antenna_gardens beyond_reservoir coffee_0237 empty_restaurant'.split()
added+='long_crossing peripheral_roads beneath_water aircraft_lights table_for_one bakery_upstairs'.split()
added+='district last_service inland soundings awning cupboard carbon_copy aquarium closing_ledger tea_break desk_fan night_audit'.split()
added+='wet_timetable pooled_light airshaft blue_distance weatherglass cedar_room breakwater eaves low_cloud first_flakes rain_shadow clearing'.split()
import hashlib
fingerprints=set()
for title in music+added:
    duration=check(title)
    assert 290<duration<360
    length+=duration
total=max(peaks.values())*.67
for title,duration,gain in [('rain',71,.492*1.088),('rails',72,.57),('carriage',64,.24),('passage',64,.34),('tuning',3,.14),('roof',59,.224),('corridor',59,.22),('street',52,.093),('shore',43,.084),('suspension',29,.127),('canopy',37,.109)]:
    assert abs(check(title)-duration)<.1
    total+=peaks[title]*gain
actions=[]
for title,duration in [('tea',2.25),('slide',1.45),('step',.59),('cloth',.98)]:
    assert abs(check(title)-duration)<.03
    actions.append(peaks[title])
total+=max(actions)*.18
assert total<1,total
assert 356*60<length<359*60 and len(fingerprints)==len(added)
print('Sample peak bound at maximum settings, before resampling',total)
print('Programme',int(length//60),'minutes',round(length%60),'seconds')
