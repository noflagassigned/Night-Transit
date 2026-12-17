"""Original walnut veneer. R pigment, G polish and scratches, B grain slope."""
from pathlib import Path
import numpy as np
from scipy import ndimage as nd
from PIL import Image

rng=np.random.default_rng(237050)
H,W=768,1280
y,x=np.mgrid[0:H,0:W].astype('f')
def noise(h,w):
    value=rng.normal(size=(h,w)).astype('f')
    return nd.map_coordinates(value,[y*h/H,x*w/W],mode='grid-wrap',order=3)

# Sawn growth rings curve where the plane meets the heart of the trunk.
broad=noise(5,3)
drift=noise(12,6)
grain=y+6*broad+2.1*drift+.79*noise(47,15)+.22*noise(210,27)
radius=np.hypot(grain-455,146+71*np.cos(x*2*np.pi/W+.7)+9*drift)
phase=radius*.29+noise(22,5)*.36+noise(130,19)*.14
rings=.5+.5*np.cos(phase)
valleys=rings**6
# Long, broken vessel pores and short dense parallel fibres follow the cut.
def fibres(w):
    a=rng.standard_normal((H,w),dtype='f')
    return nd.map_coordinates(a,[grain,x*w/W],mode='grid-wrap',order=1)
fine=fibres(86)
pores=np.clip(fibres(180)-1.04,0,1.6)
rough=noise(76,26)
pixel=rng.standard_normal((H,W),dtype='f')
color=131+8*broad+6*drift+10*np.sin(radius*.037)+6*rings-24*valleys+9*fine-36*pores+2.2*pixel
# Restrained traces of use. Inclined scratches interrupt the reflection.
scratches=np.zeros_like(x)
for i in range(1150):
    length=int(np.clip(rng.exponential(12),2,95))
    t=np.arange(length)
    a=rng.uniform(0,6.28)
    xx=np.int32(rng.uniform(0,W)+np.cos(a)*t)%W
    yy=np.int32(rng.uniform(0,H)+np.sin(a)*t*.57)%H
    scratches[yy,xx]=np.sin(np.pi*t/length)*rng.uniform(.12,1.)
scratches=nd.gaussian_filter(scratches,.48)
# The rim, the narrow seam between boards, and two wiped cup traces.
rim=np.clip((y-696+drift*3)/62,0,1)**2
seam=abs(y-H*.536-.36*drift)
marks=np.zeros_like(x)
for u,v in [(303,455),(411,483)]:
    d=np.hypot(x-u,(y-v)*1.01)
    marks+=np.exp(-((d-51)/1.65)**2)*np.clip(.46+rough*.48,0,1)
color+=11*rim+32*scratches-14*marks-27*np.exp(-seam**2/.52)
polish=138+12*drift+9*rough-23*pores-81*scratches-25*rim-32*marks+5*fine
height=.08*color-5*scratches-3*np.exp(-seam**2/2)+noise(33,12)
slope=128+nd.gaussian_filter(height,(.83,1.55),order=(1,0))*45
fields=np.stack([color,polish,slope],axis=2).clip(0,255).astype('uint8')
Image.fromarray(fields).save(Path(__file__).resolve().parents[1]/'game/media/walnut.png')
