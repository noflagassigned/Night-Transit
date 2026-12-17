"""Small parametric modelling toolkit. Metres, Y up, outward +Z. Output editable glTF."""
from math import sin,cos,pi,sqrt,radians
from collections import defaultdict
import json,struct
import numpy as np

TAU=pi*2
X,Y,Z=np.eye(3)
groups=defaultdict(lambda:defaultdict(lambda:[[],[],[],[]]))
group='Cabin'
origin=np.zeros(3)
basis=np.eye(3)
def frame(name,p=(0,0,0),yaw=0,rot=0):
    global group,origin,basis
    group=name
    origin=np.array(p)
    a,b=radians(yaw),radians(rot)
    basis=np.array([[cos(a),0,sin(a)],[0,1,0],[-sin(a),0,cos(a)]])@np.array([[cos(b),-sin(b),0],[sin(b),cos(b),0],[0,0,1]])

def vertex(m,p,n,u,v):
    a,b,c,_=groups[group][m]
    a.append(basis@p+origin); b.append(basis@n)
    c.append((u,v))
    return len(a)-1
def join(m,a,b,c,d,reverse=False):
    groups[group][m][3].extend((a,c,b,a,d,c) if reverse else (a,b,c,a,c,d))

def plane(m,p,w,h,U=X,V=Y):
    a=np.array(p)
    n=np.cross(U,V)
    idx=[vertex(m,a+U*w*i/2+V*h*j/2,n,(i+1)/2,(1-j)/2) for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))]
    join(m,*idx)

def ring(m,p,w,h,r,profile,U=X,V=Y,steps=9,fill=False):
    """Swept fillet with continuous normals. Profile is inset, depth, normal angle."""
    W=np.cross(U,V)
    for k,(off,z,theta) in enumerate(profile):
        prev=None
        base=np.array(p)+z*W
        initial=len(groups[group][m][0])
        for corner in range(4):
            for j in range(steps+1):
                a=(corner+j/steps)*pi/2
                xx=(1 if corner in (0,3) else -1)*(w/2-r)+cos(a)*(r-off)
                yy=(1 if corner<2 else -1)*(h/2-r)+sin(a)*(r-off)
                tangent=U*cos(a)+V*sin(a)
                n=tangent*cos(radians(theta))+W*sin(radians(theta))
                i=vertex(m,base+U*xx+V*yy,n,xx/w+.5,.5-yy/h)
                if prev is not None and k: join(m,prev-count,i-count,i,prev)
                prev=i
        count=4*(steps+1)
        if k: join(m,i-count,initial-count,initial,i)
        if fill and k in (0,len(profile)-1):
            center=vertex(m,base,W*(1 if k else -1),.5,.5)
            for j in range(count):
                a,b=initial+j,initial+(j+1)%count
                groups[group][m][3].extend([center,a,b] if k else [center,b,a])

def slab(m,p,w,h,depth,r=0,edge=0,U=X,V=Y,steps=5):
    if not r:
        for a,b,c,A,B in [(w,h,depth,U,V),(depth,h,w,-np.cross(U,V),V),(w,depth,h,U,-np.cross(U,V))]:
            for i in (-1,1):
                plane(m,np.array(p)+np.cross(A,B)*c*.5*i,a,b,A*i,B)
        return
    b=min(r,depth*.49,edge or r*.55)
    z=depth/2
    profile=[(b,-z,-90),(b,-z,-90),(.27*b,-z+.27*b,-45),(0,-z+b,0),
             (0,z-b,0),(.27*b,z-.27*b,45),(b,z,90),(b,z,90)]
    ring(m,p,w,h,r,profile,U,V,steps,True)

def turn(m,p,profile,axis=Y,steps=40,flutes=0,amp=0):
    """Radius and height pairs from bottom to top. Arbitrary axis."""
    axis=np.array(axis)/np.linalg.norm(axis)
    U=np.cross(Y if abs(axis[1])<.99 else Z,axis)
    U/=np.linalg.norm(U)
    V=np.cross(axis,U)
    for row,(r,h) in enumerate(profile):
        r0,h0=profile[max(0,row-1)]
        r1,h1=profile[min(len(profile)-1,row+1)]
        for j in range(steps+1):
            a=j/steps*TAU
            out=U*cos(a)+V*sin(a)
            rad=r+amp*cos(flutes*a)
            n=out*(h1-h0)-axis*(r1-r0)
            n=n/max(.000001,np.linalg.norm(n))
            if amp: n+=(-U*sin(a)+V*cos(a))*sin(flutes*a)*.54
            v=vertex(m,p+h*axis+rad*out,n,j/steps,row/(len(profile)-1))
            if j and row: join(m,v-steps-2,v-steps-1,v,v-1)

def rod(m,p,q,r,steps=14):
    axis=np.subtract(q,p); length=np.linalg.norm(axis)
    b=min(.002,r*.32,length*.3)
    turn(m,p,[(0,0),(r-b,0),(r,b),(r,length-b),(r-b,length),(0,length)],axis,steps)
def chain(m,points,r,steps=10):
    # Sweep smoothly along a curved centre line
    up=None
    for k,p in enumerate(points):
        f=np.subtract(points[min(k+1,len(points)-1)],points[max(k-1,0)])
        f/=np.linalg.norm(f)
        if up is None: up=Y if abs(f[1])<.9 else X
        u=np.cross(up,f); u/=np.linalg.norm(u)
        up=np.cross(f,u)
        for j in range(steps+1):
            a=TAU*j/steps
            n=cos(a)*u+sin(a)*up
            v=vertex(m,p+r*n,n,j/steps,k/len(points))
            if k and j: join(m,v-steps-2,v-steps-1,v,v-1)

def save(path):
    binary=bytearray()
    doc=dict(asset=dict(version='2.0',generator='Night Transit • 02:37'),scene=0,scenes=[dict(nodes=[])],
             nodes=[],materials=[],meshes=[],accessors=[],bufferViews=[])
    def add(key,obj):
        i=len(doc[key]);doc[key].append(obj);return i
    def array(values,ty='VEC3'):
        idx=ty=='SCALAR'
        a=np.array(values,dtype='<u4' if idx else '<f4')
        view=add('bufferViews',dict(buffer=0,byteOffset=len(binary),byteLength=a.nbytes))
        binary.extend(a.tobytes())
        item=dict(bufferView=view,count=len(values),componentType=5125 if idx else 5126,type=ty)
        if ty=='VEC3': item.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
        return add('accessors',item)
    mats={}
    for name,parts in groups.items():
        prim=[]
        for m,(pos,n,uv,idx) in parts.items():
            if m not in mats:
                color=m.split('_')[-1]
                rgb=[(int(color[i:i+2],16)/255)**2.2 for i in (0,2,4)]
                mats[m]=add('materials',dict(name=m,doubleSided=True,pbrMetallicRoughness=dict(baseColorFactor=rgb+[1],metallicFactor=0.,roughnessFactor=.6)))
            norm=np.array(n)
            norm/=np.maximum(.000001,np.linalg.norm(norm,axis=1))[:,None]
            prim.append(dict(material=mats[m],indices=array(idx,'SCALAR'),attributes=dict(POSITION=array(pos),NORMAL=array(norm),TEXCOORD_0=array(uv,'VEC2'))))
        mesh=add('meshes',dict(name=name,primitives=prim))
        doc['scenes'][0]['nodes'].append(add('nodes',dict(name=name,mesh=mesh)))
    doc['buffers']=[dict(byteLength=len(binary))]
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(binary)+len(js),len(js),b'JSON')+js+struct.pack('<I4s',len(binary),b'BIN\0')+binary)
