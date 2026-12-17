"""Bake the night sky and distant scenery in cylindrical strips for Godot.
One unit of view-plane slope spans 1024 texels. All geometry, terrain,
light transport approximations and colour fields are generated from seeds.
No external art or image inputs. Run from the project root.
"""
from pathlib import Path
import sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image, ImageDraw

OUT=Path(__file__).resolve().parents[1]/'game/media'
W=4096
X=np.arange(W,dtype='f')[None,:]
def col(*values):
    return np.array(values,dtype='f')

def smooth(a,b,v):
    t=np.clip((v-a)/(b-a),0,1)
    return t*t*(3.-2.*t)

def noise(rng,h,nx,ny,w=W):
    # A periodic bicubic value field. Horizontal wrap has no endpoint duplicate.
    g=rng.standard_normal((ny,nx),dtype='f')
    y=np.arange(h,dtype='f')[:,None]*(ny/h)
    x=np.arange(w,dtype='f')[None,:]*(nx/w)
    return nd.map_coordinates(g,np.broadcast_arrays(y,x),order=3,mode='grid-wrap')

def field(rng,h,nx,ny,depth,decay=.55,w=W):
    a=np.zeros((h,w),'f')
    for i in range(depth):
        a+=noise(rng,h,nx<<i,ny<<i,w)*decay**i
    return a

def save(name,rgb,alpha=None):
    values=np.clip(rgb+.5,0,255).astype('uint8')
    if alpha is not None:
        values=np.dstack((values,np.clip(alpha*255+.5,0,255).astype('uint8')))
    Image.fromarray(values).save(OUT/(name+'.png'),compress_level=6)
    print(name,values.shape,flush=True)

def bloom(rgb,amount=1.):
    source=np.maximum(0,rgb-122.)*smooth(145,195,rgb.max(axis=2))[:,:,None]
    halo=np.zeros_like(rgb)
    for radius,weight in [(1.65,.40),(5.6,.53),(14.,.67)]:
        halo+=weight*nd.gaussian_filter(source,(radius,radius,0),mode=('nearest','wrap','nearest'))
    return rgb+amount*halo

def sky():
    rng=np.random.default_rng(237461)
    h=768
    y=np.arange(h,dtype='f')[:,None]-144.
    # Optical depth increases with the grazing angle towards the sea.
    ay=np.maximum(0,1.-(600.-y)/650.)
    dx=X-.577*W
    dy=y-281.
    d=np.hypot(dx,dy)
    corona=np.exp(-d/165.)
    air=field(rng,h,9,7,6)
    low=field(rng,h,18,25,6)
    base=col(5,10,23)+ay[:,:,None]**2*col(47,73,113)
    dusk=smooth(424,600,y)*(.72+noise(rng,h,14,3)*.17)
    base=base+dusk[:,:,None]*col(83,43,28)+corona[:,:,None]*col(99,115,137)
    base+=np.exp(-d[:,:,None]/58.)*col(83,76,52)
    # Sparse pinpoints with a few cool diffraction halos.
    stars=np.zeros((h,W),'f')
    ids=rng.integers([0,0],[h-220,W],(4000,2))
    stars[ids[:,0],ids[:,1]]=rng.power(.44,len(ids))*166.
    stars+=nd.gaussian_filter(stars,1.7)*1.9
    base+=stars[:,:,None]*col(1,.97,.93)
    # A mottled lunar surface with a falloff around its limb.
    face=field(rng,h,216,46,4)
    disc=(1.-smooth(34.,35.6,d))[:,:,None]
    rock=col(249,245,221)+(np.minimum(face,0)*17.-d*.21)[:,:,None]
    base+=(rock-base)*disc
    # Two differently stretched banks of vapour. Light scatters most strongly
    # through a thin bank, while a deep cloud still has a silver upper edge.
    bank=air*.78+low*.33-.82*np.exp(-d/98.)
    bank+=.57*smooth(310,530,y)
    cover=smooth(-.48,1.38,bank)
    rim=np.maximum(0,bank-np.roll(bank,6,axis=0))
    cloud=col(7,16,32)+smooth(110,590,y)[:,:,None]*col(27,30,47)
    cloud=cloud+(corona*(.65+rim*.86))[:,:,None]*col(125,137,147)
    cloud+=(np.minimum(rim,1.)*9.-bank*3.4)[:,:,None]
    base+=(cloud-base)*cover[:,:,None]*.83
    # Fine silver lining where the moon breaks through the clouds.
    fringe=np.minimum(1,abs(bank-np.roll(bank,3,axis=0)))
    base+=(fringe*corona*cover)[:,:,None]*col(62,68,76)
    veil=smooth(.33,2.42,low)*smooth(60,360,y)
    base+=veil[:,:,None]*(col(24,25,31)+col(66,65,59)*corona[:,:,None])
    save('moon_sky',base)

def ripples():
    rng=np.random.default_rng(237763)
    # Signed surface slopes in RG. Blue holds the shorter capillary waves.
    p=field(rng,512,13,58,5,.55,512)
    q=field(rng,512,21,89,4,.54,512)
    normal=np.stack((p,q,noise(rng,512,89,184,512)),axis=2)
    save('wave_slopes',128.+normal*42.)

def ridge(rng,base,span,scale,harmonics=6):
    return base+field(rng,1,scale,1,harmonics,.52)[0]*span

def coast():
    rng=np.random.default_rng(237462)
    h=512
    y=np.arange(h,dtype='f')[:,None]
    # Horizon is scanline 244. Distant headlands give way to overlapping bays.
    rgb=np.zeros((h,W,3),'f')
    alpha=np.zeros((h,W),'f')
    for i,tint in enumerate(((50,69,92),(42,62,81),(27,43,61),(13,25,41))):
        edge=ridge(rng,159+i*25,22.-2*i,10+5*i)
        edge+=(26.-5*i)*np.cos((X[0]/W-.577)*tau*4.+i*1.86)+13.*np.sin(X[0]*tau/W*11.+i*3.)
        edge=np.clip(edge+ridge(rng,0,4.,91),81+i*22,240.)
        band=smooth(-1.,1.,y-edge)
        wisps=field(rng,h,27,22,5)
        hill=col(*tint)+smooth(137,247,y+wisps*11.)[:,:,None]*col(24,26,30)
        hill+=((.38+smooth(-1.,2.,wisps))*4.)[:,:,None]
        rgb+=band[:,:,None]*(hill-rgb)
        alpha=np.maximum(alpha,band)
    img=Image.fromarray(rgb.astype('uint8'))
    draw=ImageDraw.Draw(img)
    lights=[]
    # Tiny houses and individual lit rooms around the shore. Use grouped
    # streets separated by stretches of exposed rock.
    towns=ridge(rng,.4,1.47,17)+ridge(rng,0.,.76,37)
    for x in range(0,W,4):
        centre=towns[x]
        if centre+rng.normal()<-.55:continue
        for row in range(3):
            top=int(243-row*5-rng.uniform(1,9)-max(0,centre)*rng.uniform(1,10))
            w=int(rng.integers(6,16))
            tone=int(rng.integers(21,48))+row*3
            draw.rectangle((x,top,x+w,247),(tone,tone+9,tone+21))
            draw.line((x,top,x+w,top),(42,53,68))
            if rng.random()<.56:
                lights.append((x+int(rng.integers(2,w)),top+2,rng.random()))
            alpha[top:,x:x+w+1]=1.
    # Lighthouse, lantern room, wraparound gallery, roof, keeper's cottage.
    for x in (444,2726,3655):
        draw.polygon([(x-116,254),(x-77,248),(x-60,241),(x-6,231),(x+49,239),
                      (x+69,247),(x+97,252)],(12,22,35))
        draw.rectangle((x-47,223,x-11,237),(75,73,68))
        draw.polygon([(x-51,223),(x-43,215),(x-20,215),(x-8,223)],(28,33,43))
        for off in (-42,-32,-23):lights.append((x+off,228,.62))
        for line in range(112):
            w=6+line*.058
            stone=(176,176,159) if int(line/23)%2==0 else (142,59,44)
            for u in range(-int(w),int(w)+1):
                v=.35+.57*max(0.,np.cos(u/w*1.49+.78))
                draw.point((x+u,123+line),tuple(int(c*v) for c in stone))
            if line in [29,62,94]:
                draw.rectangle((x-4,123+line,x-2,128+line),(24,29,39))
        draw.rectangle((x-12,118,x+12,123),(19,29,42))
        draw.rectangle((x-8,102,x+8,117),(235,185,104))
        for off in (-8,-3,3,8):draw.line((x+off,102,x+off,117),(54,52,46))
        draw.polygon([(x-12,102),(x,93),(x+12,102)],(35,36,44))
        draw.line((x,85,x,96),(35,35,38))
        for off in range(-13,16,4):draw.line((x+off,112,x+off,119),(29,37,43))
        draw.line((x-13,112,x+13,112),(48,45,39))
        lights.append((x,109,2.))
    before=rgb.astype('uint8')
    rgb=np.asarray(img,dtype='f')
    alpha[np.any(rgb!=before,axis=2)]=1.
    rng.shuffle(lights)
    strength=np.zeros((W,3),'f')
    for x,yy,p in lights:
        x%=W
        c=(col(127,201,255) if p<.16 else col(349,144+78*p,57+73*p))*(.54+.7*p)
        rgb[yy:yy+2,x:x+2]+=c
        strength[x]+=c*min(1.,p)*(.62 if p<1. else 2.9)
        if p>1:
            rgb[yy-3:yy+4,x-5:x+6]+=col(400,262,101)
    # Bake a column of reflected radiance under each light. The animated
    # wave normal field later redistributes this energy across the harbour.
    dist=np.maximum(y-248,0.)
    water=col(10,23,42)+np.exp(-dist[:,:,None]/100.)*col(33,45,58)
    shafts=nd.gaussian_filter1d(strength,2.2,axis=0,mode='wrap')
    wide=nd.gaussian_filter1d(strength,15.,axis=0,mode='wrap')
    water=water+np.exp(-dist[:,:,None]/96.)*(shafts*.73+wide*.51)
    rgb[254:]=water[254:]
    alpha[244:]=1.
    rgb=bloom(rgb,1.85)
    alpha=np.maximum(alpha,smooth(52,163,rgb[:,:,0]))
    save('harbour',rgb,alpha)

tau=2*np.pi
def summit():
    # Generate a ridged height field, then project it orthographically into
    # a distant backdrop. A depth search on each ray resolves self occlusion.
    rng=np.random.default_rng(237463)
    depth=512
    z=np.arange(depth,dtype='f')[:,None]
    h=720
    y=np.arange(h,dtype='f')[:,None]
    warp=field(rng,depth,26,7,5)*11.
    profile=np.zeros(W,'f')
    for centre,alt,width in [(180,265,.79),(654,342,.94),(814,222,1.2),(1239,253,.65),
                              (1607,315,1.3),(1917,421,1.02),(2126,279,.93),
                              (2661,330,.95),(2887,382,1.16),(3391,260,.80),(3722,301,.88)]:
        distance=abs(X[0]-centre)
        profile=np.maximum(profile,alt-width*np.minimum(distance,W-distance))
    profile=.73*profile+57+ridge(rng,0,22.,17)+ridge(rng,0,6.,81)
    spine=308+ridge(rng,0,34,12)
    envelope=np.maximum(0.,profile-abs(z-spine+warp)*1.11)
    # Warp aligned faults down the mountain. Octave amplitude is damped on scree.
    relief=np.zeros_like(warp)
    for j in range(7):
        n=noise(rng,depth,29<<j,3<<j)
        cut=nd.map_coordinates(n,np.broadcast_arrays(z,X+warp+.28*z),order=1,mode='grid-wrap')
        relief+=(.70-abs(cut))*31.*.54**j
    height=108.+envelope+relief*(.58+.64*smooth(20,190,envelope))
    height+=.105*(z-300)+np.minimum(0,(z-255)*.45)
    height+=field(rng,depth,57,12,5)*9.
    dz,dx=np.gradient(height)
    slope=np.hypot(dx,dz)
    diffuse=np.clip((.49-.67*dx+.39*dz)/np.sqrt(1.+slope**2),0,1)
    # Cast light from the right across the crests. A second, shorter
    # occlusion field separates the gullies from the broad illuminated faces.
    shadow=np.zeros_like(height)
    for k in (2,7,16,30,50,76,112):
        shadow=np.maximum(shadow,np.roll(height,(int(.34*k),-k),axis=(0,1))-height-k*.46)
    sunlight=1.-smooth(0.,19.,shadow)
    snow=smooth(217,336,height+field(rng,depth,79,11,4)*24.-np.minimum(slope,7.)*10.)
    rock=col(15,26,44)+diffuse[:,:,None]*col(31,37,39)
    ice=col(43,60,79)+diffuse[:,:,None]*col(19,26,33)
    lit=(sunlight*(.24+.76*diffuse))[:,:,None]
    ice+=lit*col(80,77,69)
    rock+=lit*col(53,52,47)
    color=rock+(ice-rock)*snow[:,:,None]
    projected=636.-height+.16*(z-285.)
    nearest=np.minimum.accumulate(projected,axis=0)
    canvas=np.zeros((h,W,3),'f')
    for x in range(W):
        row=np.searchsorted(-nearest[:,x],-y[:,0],side='left')
        canvas[:,x]=color[np.minimum(row,depth-1),x]
    alpha=smooth(-.5,.5,y-nearest[-1])
    # High cirrus catches the moon above the foothills. Valleys fill with
    # colder suspended moisture, veiling each more distant tree line.
    haze=field(rng,h,17,28,6)
    air=smooth(283,535,y+haze*15.)*.82
    canvas+=(col(67,87,110)-canvas)*air[:,:,None]
    for i in range(4):
        edge=ridge(rng,421+55*i,31.-i*3,7+2*i)
        edge+=np.sin(X[0]*tau/W*(3+i)+i*1.27)*32.
        forest=noise(rng,1,1540,1)[0]
        f=edge+forest*(1.2+i*.44)
        coverage=smooth(-1.,1.,y-f)
        alpha=np.maximum(alpha,coverage)
        tint=col(36,59,83)*(1-i*.24)
        band=tint+(smooth(0,105,y-edge)*(1.-i*.21))[:,:,None]*col(33,41,44)
        canvas+=coverage[:,:,None]*(band-canvas)
    wisps=smooth(-.3,2.4,haze)*np.exp(-((y-494.)/101.)**2)
    canvas+=wisps[:,:,None]*col(19,23,24)
    # Small villages along the switchbacks.
    for x in rng.integers(0,W,52):
        yy=rng.integers(497,576)
        for _ in range(rng.integers(5,36)):
            xx=int(x+rng.normal()*30)%W
            top=yy+int(rng.normal()*6+np.sin(xx*.06)*5)
            canvas[top:top+2,xx:xx+3]+=col(275,174,68)*rng.uniform(.34,1.41)
    canvas*=1.-smooth(605,718,y)[:,:,None]*.23
    canvas+=col(9,14,19)*smooth(485,720,y)[:,:,None]
    save('alpine',bloom(canvas,1.15),alpha)

def firs():
    # Needles move as one filtered layer, rather than thousands of alpha
    # cards. Keep gaps between stands and wrap the branches across the seam.
    rng=np.random.default_rng(237464)
    h=1024
    img=Image.new('RGBA',(W,h))
    pen=ImageDraw.Draw(img)
    for i in range(2):
        for x in rng.integers(0,W,95 if i==0 else 45):
            k=1.+.5*np.sin(tau*x/W*5.)+.27*np.sin(tau*x/W*11.)
            if k<.73:continue
            span=rng.uniform(177.,325.)*k+(120 if i else 0.)
            width=span*rng.uniform(.084,.178)
            lean=rng.uniform(-15,15)
            shade=int(rng.integers(5,14))+(8 if i==0 else 0)
            ink=(shade,shade+8,shade+13)
            for u in [x]+([x+W] if x<130 else [x-W] if x>W-130 else []):
                pen.polygon([(u+lean,h-span),(u-4,h),(u+4,h)],ink)
                # Cones of boughs with drooping secondary fans and broken tips.
                for j in range(int(span/4)):
                    t=rng.uniform(.022,.92)
                    y=h-span*(1-t)
                    px=u+lean*(1-t)
                    reach=width*t**.69*rng.uniform(.36,1.16)*rng.choice([-1.,1.])
                    fall=abs(reach)*rng.uniform(.19,.68)-3.
                    tone=shade+int(rng.integers(-3,5))
                    c=(tone,tone+8,tone+13)
                    pen.polygon([(px,y-8),(px+reach,y+fall),(px,y+14)],c)
                    for l in range(7):
                        ratio=rng.uniform(.25,1.)
                        tip=px+reach*ratio
                        end=y+fall*ratio
                        pen.line((tip,end,tip+reach*.11,end+rng.uniform(-4.,12.)),c,2)
    img.save(OUT/'firs.png')
    print('firs',img.size,flush=True)

TASKS={'firs':firs,'sky':sky,'ripples':ripples,'coast':coast,'summit':summit}
if __name__=='__main__':
    for task in sys.argv[1:] or TASKS:TASKS[task]()
