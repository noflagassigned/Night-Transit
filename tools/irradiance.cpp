// Offline diffuse transfer for the sleeper. Build with lighting.py.
// Metres, +Y up. Trace the actual glTF triangles, double sided.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>

struct Vec {
    float x,y,z;
    Vec operator+(Vec b)const{return {x+b.x,y+b.y,z+b.z};}
    Vec operator-(Vec b)const{return {x-b.x,y-b.y,z-b.z};}
    Vec operator*(float k)const{return {x*k,y*k,z*k};}
    float operator[](int i)const{return i==0?x:i==1?y:z;}
};
float dot(Vec a,Vec b){return a.x*b.x+a.y*b.y+a.z*b.z;}
Vec cross(Vec a,Vec b){return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
Vec minv(Vec a,Vec b){return {std::min(a.x,b.x),std::min(a.y,b.y),std::min(a.z,b.z)};}
Vec maxv(Vec a,Vec b){return {std::max(a.x,b.x),std::max(a.y,b.y),std::max(a.z,b.z)};}
Vec unit(Vec a){return a*(1.f/std::sqrt(std::max(1.e-15f,dot(a,a))));}
struct Tri { Vec a,ab,ac,center,normal; float diffuse; };
struct Hit { float t; const Tri *face=nullptr; };
struct Ray { Vec p,v,inv; };
struct Box {
    Vec lo={100,100,100}, hi={-100,-100,-100};
    int start=0,end=0,left=0,right=0;
    bool overlaps(const Ray& r,float t)const{
        float a=.0001f;
        for(int i=0;i<3;++i){
            float u=(lo[i]-r.p[i])*r.inv[i],v=(hi[i]-r.p[i])*r.inv[i];
            a=std::max(a,std::min(u,v));
            t=std::min(t,std::max(u,v));
        }
        return a<=t;
    }
};
struct Scene {
    std::vector<Tri> triangles;
    std::vector<Box> tree;
    void add(Vec a,Vec b,Vec c,float albedo){
        Vec norm=cross(b-a,c-a);
        if(dot(norm,norm)>1.e-18f)
            triangles.push_back({a,b-a,c-a,(a+b+c)*(1.f/3),unit(norm),albedo});
    }
    int split(int begin,int end){
        int id=tree.size();
        tree.emplace_back();
        Box box;
        Vec low=box.lo,high=box.hi;
        for(int i=begin;i<end;++i){
            auto &t=triangles[i];
            low=minv(low,t.center);high=maxv(high,t.center);
            box.lo=minv(box.lo,minv(t.a,minv(t.a+t.ab,t.a+t.ac)));
            box.hi=maxv(box.hi,maxv(t.a,maxv(t.a+t.ab,t.a+t.ac)));
        }
        if(end-begin<=6){box.start=begin;box.end=end;}
        else {
            int mid=(begin+end)/2;
            Vec size=high-low;
            int axis=size.x>size.y?0:1;
            if(size.z>size[axis])axis=2;
            auto base=triangles.begin();
            std::nth_element(base+begin,base+mid,base+end,[axis](const Tri& a,const Tri& b){
                return a.center[axis]<b.center[axis];
            });
            box.left=split(begin,mid);box.right=split(mid,end);
        }
        tree[id]=box;
        return id;
    }
    bool cast(const Ray& r,int node,Hit &h,bool any)const{
        auto &b=tree[node];
        if(!b.overlaps(r,h.t))return false;
        if(b.left){
            bool a=cast(r,b.left,h,any);
            if(a && any)return true;
            return cast(r,b.right,h,any)||a;
        }
        bool found=false;
        for(int i=b.start;i<b.end;++i){
            const auto &f=triangles[i];
            Vec q=cross(r.v,f.ac);
            float d=dot(f.ab,q);
            if(std::abs(d)<1.e-11f)continue;
            Vec s=r.p-f.a;
            float u=dot(s,q)/d;
            if(u<0 || u>1)continue;
            Vec k=cross(s,f.ab);
            float v=dot(k,r.v)/d;
            if(v<0 || u+v>1)continue;
            float t=dot(k,f.ac)/d;
            if(t>.0001f && t<h.t){
                h={t,&f}; found=true;
                if(any)return true;
            }
        }
        return found;
    }
    Hit ray(Vec p,Vec v,float limit=1.f,bool any=true)const{
        Ray r={p,v,{1.f/(v.x+1.e-21f),1.f/(v.y+1.e-21f),1.f/(v.z+1.e-21f)}};
        Hit hit{limit};
        cast(r,0,hit,any);
        return hit;
    }
};
struct Random {
    uint32_t bits;
    float sample(){
        bits^=bits<<13;bits^=bits>>17;bits^=bits<<5;
        return (bits>>8)*(1.f/16777216.f);
    }
};
constexpr float tau=6.28318530718f;
constexpr Vec lamp={-.535f,1.275f,.303f};
const Scene* scenes[4];

// Output is in the same order as the shader channels. Lamp, glazing, diffuse
// occlusion. The static maps include a cosine-weighted first diffuse bounce.
Vec shade(int set,Vec p,int samples,Random& rng){
    const auto &geo=*scenes[set];
    const bool wall=set==3;
    const bool fixed=set==0 || wall;
    float warm=0,cool=0,ambient=0,bounce=0;
    if(!fixed){
        // The two movable objects influence only part of the tabletop.
        if(set==1 && p.x<-.21f)return {1,1,1};
        if(set==2 && p.x>-.14f)return {1,1,1};
    }
    for(int n=0;n<samples;++n){
        float a=tau*(.61803399f*n+.09f*rng.sample());
        float r=.098f*std::sqrt((n+rng.sample())/samples);
        Vec bulb=lamp+Vec{r*std::cos(a),.021f*(rng.sample()-.5f),r*std::sin(a)};
        if(!geo.ray(p,bulb-p).face)warm+=1;
        Vec window={1.56f*(rng.sample()-.5f),.88f+.83f*rng.sample(),-.035f};
        if(!geo.ray(p,window-p).face)cool+=1;
        float z=std::sqrt(rng.sample()),rho=std::sqrt(1.f-z*z);
        float phi=tau*rng.sample();
        Vec hemi={rho*std::cos(phi),z,rho*std::sin(phi)};
        if(wall)std::swap(hemi.y,hemi.z);
        auto hit=geo.ray(p,hemi,fixed?1.36f:.44f,false);
        if(!hit.face){ambient+=1;continue;}
        ambient+=1.f-std::exp(-hit.t*8.f);
        if(fixed){
            Vec at=p+hemi*(hit.t-.0002f);
            Vec l=bulb-at;
            Vec normal=hit.face->normal;
            if(dot(normal,hemi)>0)normal=normal*-1.f;
            float cosine=dot(normal,unit(l));
            if(cosine>0 && !geo.ray(at,l).face)
                bounce+=hit.face->diffuse*cosine/(.18f+dot(l,l));
        }
    }
    return Vec{warm+.57f*bounce,cool,ambient}*(1.f/samples);
}

int main(int argc,char **argv){
    if(argc!=2)return 1;
    Scene meshes[4];
    float rec[11];
    while(std::fread(rec,sizeof(rec),1,stdin)==1){
        int set=int(rec[0]);
        auto point=[&](int i)->Vec{return {rec[i],rec[i+1],rec[i+2]};};
        meshes[set].add(point(2),point(5),point(8),rec[1]);
    }
    for(int i=0;i<4;++i){
        if(meshes[i].triangles.empty())return 2;
        meshes[i].split(0,meshes[i].triangles.size());
        scenes[i]=&meshes[i];
    }
    constexpr int w=640,h=384;
    int samples=std::atoi(argv[1]);
    for(int set=0;set<4;++set){
        std::vector<Vec> map(w*h);
        #pragma omp parallel for schedule(dynamic, 4)
        for(int y=0;y<h;++y)for(int x=0;x<w;++x){
            float u=(x+.5f)/w-.5f,v=(y+.5f)/h;
            Vec p=set==3 ? Vec{u*2.52f,2.02f-v*1.4f,.054f}
                         : Vec{u*1.414f,.77017f,.018f+v*.844f};
            Random rng{uint32_t((x+y*w+1)*2654435761U)};
            map[y*w+x]=shade(set,p,samples,rng);
        }
        std::fwrite(map.data(),sizeof(Vec),map.size(),stdout);
        std::fprintf(stderr,"Map %d / %zu triangles\n",set,meshes[set].triangles.size());
    }
}
