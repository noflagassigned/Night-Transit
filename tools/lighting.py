"""Bake lamp, window and contact transfer from the original sleeper GLB.

Run with Python 3, NumPy, SciPy, Pillow and a C++17 compiler supporting OpenMP.
Only the PNGs are needed by Godot. glTF layout matches the writer in mesh.py.
"""
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

TOOLS = Path(__file__).resolve().parent
GAME = TOOLS.parent/'game'


def geometry():
    glb = (GAME/'world/sleeper.glb').read_bytes()
    length = struct.unpack_from('<I', glb, 12)[0]
    doc = json.loads(glb[20:20+length])
    def values(i):
        acc = doc['accessors'][i]
        view = doc['bufferViews'][acc['bufferView']]
        dtype = {5125:'<u4', 5126:'<f4'}[acc['componentType']]
        return np.frombuffer(glb, dtype, view['byteLength']//4,
                             offset=28+length+view['byteOffset']).reshape(-1,3)
    for mesh in doc['meshes']:
        name = mesh['name']
        for part in mesh['primitives']:
            material = doc['materials'][part['material']]['name']
            kind, rgb = material.split('_', 1)
            color = np.array([int(rgb[i:i+2],16) for i in (0,2,4)])/255.
            xyz = values(part['attributes']['POSITION'])
            indices = values(part['indices'])
            if name=='Flask':
                xyz = xyz + [-.495,.770,.602]
            yield name, kind, color, xyz[indices]


def blockers():
    batches = []
    for name, kind, color, tri in geometry():
        if name in ('Receiver','Flask'):
            layers = [1 if name=='Receiver' else 2]
        elif name in ('Lamp','Tea','Book','Paper','Bench','Window'):
            if kind in ('Glow','Silk'):continue
            layers = [0,3]
        elif name=='Table' and kind=='Deck':
            layers = [3]
        else:
            continue
        for layer in layers:
            batch = np.empty((len(tri),11),'<f4')
            batch[:,0] = layer
            batch[:,1] = color @ [.24,.65,.11]
            batch[:,2:] = tri.reshape(-1,9)
            batches.append(batch)
    return np.concatenate(batches).tobytes()


def bake():
    with tempfile.TemporaryDirectory() as temp:
        exe = Path(temp)/'light'
        subprocess.run(['g++','-O3','-std=c++17','-fopenmp',str(TOOLS/'irradiance.cpp'),
                        '-o',str(exe)],check=True)
        result = subprocess.run([str(exe),'48'],input=blockers(),stdout=subprocess.PIPE,
                                check=True,env=dict(os.environ, OMP_NUM_THREADS='2'))
    planes = np.frombuffer(result.stdout,'<f4').reshape(4,384,640,3)
    # R has headroom for the first bounce, G is the cool aperture, B is AO.
    for name, indices in [('light_table',[0,3]), ('light_props',[1,2])]:
        rows=[]
        for i in indices:
            data=planes[i].copy()
            if i in (0,3):data[:,:,0]*=.8
            for c,sigma in enumerate([1.1,1.65,.86]):
                data[:,:,c]=gaussian_filter(data[:,:,c],sigma,mode='nearest')
            rows.append(np.clip(data*255+.5,0,255).astype(np.uint8))
        Image.fromarray(np.vstack(rows)).save(GAME/'media'/f'{name}.png')


if __name__=='__main__':
    bake()
