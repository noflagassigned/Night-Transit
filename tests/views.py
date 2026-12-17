"""Run on NIGHT_CAPTURES output, tolerant of resolution and renderer variation."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
source=Path(sys.argv[1])
def view(name):
    with Image.open(source/(name+'.png')) as im:
        print(name,im.size)
        assert im.width>=800 and im.height>=450
        return np.asarray(im.convert('RGB').resize((320,180)),dtype=float)
window=view('window')
unlit=view('unlit')
closed=view('closed')
receiver=view('receiver')
bridge=view('bridge')
ticket=view('ticket')
panel=view('panel')
def diff(a,b):
    return abs(a-b).mean()
assert 14<window.mean()<142
lamp=np.s_[35:67,48:90]
pane=np.s_[30:85,120:225]
assert window[lamp].mean()>unlit[lamp].mean()+35
assert window[pane][:,:,2].mean()>window[pane][:,:,0].mean()+10
assert closed[pane][:,:,2].mean()<window[pane][:,:,2].mean()*.65
assert diff(window,receiver)>15 and diff(window,bridge)>4
assert diff(window,ticket)>28 and diff(window,panel)>9
print('PASS warm lamp, cool pane, dark drapes, distinct views and overlays')
sleep=view('sleep')
assert sleep.max()==0
dim=view('dim')
standard=view('standard')
city=view('city')
def luma(a):
    return a@np.array([.2126,.7152,.0722])
assert luma(dim).mean()<luma(city).mean()<luma(standard).mean()
assert np.percentile(luma(city),99)<210 and np.percentile(luma(city),10)>1
print('Mean code luma on 0-255 scale (not panel brightness):',[(k,round(luma(v).mean(),2)) for k,v in [('OLED',city),('dim',dim),('standard',standard)]])
for name in ['fields','river','works','tunnel','passing','homes']:
    assert diff(view(name)[pane],window[pane])>7,name
assert diff(view('radio'),view('picture'))>2
print('PASS scene changes, menu pages, ordered grades and black sleep')
shuffle=view('shuffle')
shuffled_library=view('shuffle-library')
# Native 800p uses the taller panel origin with all eleven rows visible.
if Image.open(source/'shuffle.png').size==(1280,800):
    def amber_count(name,box):
        with Image.open(source/(name+'.png')) as im:
            ink=np.asarray(im.crop(box).convert('RGB'),dtype=np.int16)
        return ((ink[:,:,0]>135) & (ink[:,:,0]-ink[:,:,2]>40)).sum()
    assert amber_count('shuffle',(774,434,792,476))>40  # active row
    assert amber_count('shuffle',(1190,444,1230,474))>30  # toggle value
    assert amber_count('shuffle',(990,605,1210,627))>50  # bottom slider
    assert amber_count('shuffle-library',(940,132,1040,152))>80
    print('PASS shuffle row, last audio slider and library status')
cinema=view('cinema')
assert luma(dim).mean()<luma(cinema).mean()<luma(city).mean()
print("PASS Midnight Cinema exposure")
if any(source.glob("book-*.png")):
    assert diff(view("benchmark-book"), view("benchmark-street"))>6
    assert diff(view("benchmark-results"), view("benchmark-menu"))>5
    crossing=view("benchmark-river")
    assert diff(crossing,view("benchmark-street"))>7
    assert np.percentile(crossing[28:108,86:230,2],95)>60
    print("PASS transparent benchmark, results and lit Ultra crossing")
blackroom=view('blackroom')
assert 1<luma(blackroom).mean()<luma(dim).mean()
assert diff(view('arrival'),window)>13
assert diff(view('bunk'),view('arrival'))>12
bed=view('bed')
# A raised blanket used to occlude the entire window. Look for cool outside light.
assert bed[38:91,120:183,2].mean()>bed[38:91,120:183,0].mean()+8
assert diff(view('door'),view('ajar'))>8
assert diff(view('tea'),window)>9
assert diff(view('room'),view('oled'))>5
assert diff(view('help'),window)>10
assert diff(view('pages'),window)>24
assert diff(view('stats'),view('station'))>0.12
for name in ('forest','coast','mountains','station'):
    assert diff(view(name)[pane],city[pane])>4, name
# Check the fixed Deck shot separately so wider and letterboxed layouts
# can move the moon without tripping a screen-coordinate assertion.
if Image.open(source/'coast.png').size==(1280,800):
    coast=luma(view('coast'))
    assert coast[19:36,227:243].mean()>coast[19:36,190:205].mean()+30
    assert coast[69:90,223:246].mean()>coast[69:90,168:188].mean()+16
    print('PASS moon and reflection remain aligned on the coast')
for quality in ('battery','detail','desktop'):
    assert view(quality)[lamp].mean()>50, quality
# The calibration page should present direct code values, independent of menu brightness.
cal=view('calibrate')
levels=[cal[81,int(160+98*(i-3.5)/4),0] for i in range(8)]
print('Calibration patches at 1280 display width',levels)
if Image.open(source/'calibrate.png').width==1280:
    assert np.max(abs(np.array(levels)-[0,2,4,6,8,12,16,24]))<2
print('PASS room, bedding, tea, station, four tiers, calibration and Blackroom')
# Observation lounge. Look for the green lamp, cool skyline, warm desk, lift
# of the cup, three sightlines, selected catalogue and the signed return door.
panorama=view('panorama')
sip=view('sip')
aisle=view('aisle')
reading=view('reading')
cafe=view('cafe')
library=view('library')
late=view('late')
door=view('return')
off=view('lounge_dim')
assert panorama[32:63,119:180,2].mean()>panorama[32:63,119:180,0].mean()+18
assert panorama[140:161,71:145,0].mean()>off[140:161,71:145,0].mean()+12
assert diff(panorama[94:153,105:180],sip[94:153,105:180])>18
assert diff(reading,cafe)>18 and diff(aisle,panorama)>16
assert diff(library,panorama)>16 and diff(late,library)>12
assert luma(door).mean()>9 and diff(door,aisle)>8
with Image.open(source/'library.png') as im:
    if im.size==(1280,800):
        full_library=np.asarray(im.convert('RGB'),dtype=np.int16)
        x=50+236*4+4  # Fifth column, amber line three pixels inside the row.
        for row in range(12):
            y=int(227+27.5*row)
            ink=full_library[y-7:y+8,x-3:x+4]
            assert ((ink[:,:,0]-ink[:,:,2]>60)&(ink[:,:,0]>145)).sum()>15
        print('PASS twelve new recording labels in the 800p library')
wet, fog, clear, snow = [view(f'weather-{n}')[32:101,123:245] for n in range(4,8)]
assert diff(wet[42:],clear[42:])>7 and fog.std()<clear.std()*.85
assert diff(snow,clear)>5 and diff(snow,fog)>3
for i in range(5):
    frame=view(f'rain-route-{i}')
    assert frame.std()>12 and frame[34:89,125:214].std()>6
print('PASS residual reflections, reduced fog contrast, snow and five weather benchmark poses')
if (source/'last-tram.png').exists():
    new=[view(name) for name in ('sleeping-district','inland-sea','last-tram')]
    for i,frame in enumerate(new):
        glass=frame[32:101,123:245]
        assert 12<glass.mean()<120 and glass.std()>13
        assert diff(glass,new[i-1][32:101,123:245])>9
    print('PASS three distinct lit landscapes in Midnight Ultra')
print('PASS panoramic glass, desk and cup, lounge sightlines, signed door and music controls')

# Reader captures are only produced when a test library is supplied.
if any(source.glob("book-*.png")):
    shelf, page, ribbon, settings, focus, booth = [
        view('book-'+name) for name in ('shelf','page','ribbon','settings','focus','booth')
    ]
    assert diff(shelf,page)>5 and diff(settings,page)>5
    assert diff(booth[:,:95],page[:,:95])>8
    assert (luma(page[24:154,139:290])>100).sum()>240
    assert (luma(focus[24:154,90:230])>100).sum()>200
    if Image.open(source/'book-focus.png').size==(1280,800):
        # Black focus has no moving light in the side margins. A rust-red
        # bookmark appears in the header on the second page.
        assert focus[:,:60].max()==0 and focus[:,-60:].max()==0
        def ribbon_ink(img):
            area=img[:25,278:304]
            return ((area[:,:,0]>130)&(area[:,:,0]-area[:,:,1]>54)).sum()
        assert ribbon_ink(ribbon)>ribbon_ink(page)+30
    print('PASS shelf, readable page, ribbon, reading settings, black focus and booth')

    narrow, wide, tuned, radio, resumed = [
        view('book-'+name) for name in ('narrow','wide','station','radio','resumed')
    ]
    assert diff(narrow,wide)>9 and diff(radio,resumed)>9
    assert (luma(tuned[152:174,138:291])>65).sum()>75
    # At 800p the left edge of the page moves across the lamp. Check both
    # the revealed window and text at that position in the expanded view.
    if Image.open(source/'book-narrow.png').size==(1280,800):
        assert narrow[lamp].mean()>wide[lamp].mean()+30
        assert (luma(wide[20:158,95:158])>100).sum()>100
    print('PASS narrow and wide pages, tuning notice, radio and resumed reading')

    oled, glass, background, preview, blurred, booth_window = [
        view('book-'+name) for name in ('oled','glass','window','preview','blur','booth-window')
    ]
    assert diff(booth_window[:,:95],booth[:,:95])>5
    assert diff(preview[:,210:],blurred[:,210:])>3
    if Image.open(source/'book-glass.png').size==(1280,800):
        # Capture the exact same frame with the page on the left. The area
        # outside the 742 px column must stay free of overlays and blur.
        def full(name):
            with Image.open(source/('book-'+name+'.png')) as im:
                return np.asarray(im.convert('RGB'),dtype=np.int16)
        black, clear, scene, soft = map(full,('oled','glass','window','blur'))
        assert black[105:658,50:100].max()==0 and scene[:,800:].mean()>1
        for mode in (black,clear,soft):
            assert np.array_equal(mode[:,782:],scene[:,782:])
        # Transparent has no paper, ribbon or controls. Strong blur changes
        # the view under the type without softening the bright glyph cores.
        assert np.array_equal(clear[:90,:782],scene[:90,:782])
        assert np.array_equal(clear[717:,:782],scene[717:,:782])
        assert np.abs(clear[:,100:710]-soft[:,100:710]).mean()>.1
        letters=(clear[:,:782,0]>190) & (scene[:,:782,0]<100)
        assert letters.sum()>1000 and (soft[:,:782,0][letters]>180).mean()>.98
    print('PASS window camera, OLED black page, text-only mode, preview and local blur')
