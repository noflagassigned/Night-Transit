"""Periodic cloud cover, backlit ridges and thin banks of low mist."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

def field(seed,nx,ny):
    y,x=np.mgrid[:512,:1024]
    rng=np.random.default_rng(seed)
    density=np.zeros_like(y,dtype=float)
    for power in range(7):
        ry,rx=ny<<power,nx<<power
        f=rng.standard_normal((ry,rx))
        density+=.54**power*map_coordinates(f,(y*ry/512,x*rx/1024),mode='grid-wrap',order=3)
    return density/density.std()

if __name__=='__main__':
    layer=field(237,7,8)
    edge=np.roll(layer,-4,axis=0)-layer
    mist=field(23757,12,16)
    channels=np.stack([.48+.21*layer,.4+.54*edge,.5+.19*mist],axis=2)
    Image.fromarray((255*channels.clip(0,1)).astype('uint8')).save(
        Path(__file__).resolve().parents[1]/'game/media/weather_map.png')
