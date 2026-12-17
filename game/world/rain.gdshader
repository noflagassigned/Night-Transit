shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D view_tex : hint_screen_texture, filter_linear,repeat_disable;
uniform sampler2D rivulets : filter_nearest, repeat_enable;
uniform sampler2D return_light : filter_linear_mipmap, repeat_disable;
uniform sampler2D residue : filter_linear_mipmap,repeat_enable;
uniform float wind;
uniform float intensity;
uniform bool lounge=false;
global uniform vec4 travel_light;
global uniform vec4 atmosphere;
global uniform vec4 cabin_light;
uniform int tier;
uniform float clock;
uniform float distance_m;
uniform float power;
global uniform vec4 room;
global uniform vec4 optics;
uniform vec2 wipe_at;
uniform float wiped;
uniform float dial;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}

vec3 hash(vec2 id){
    vec3 p=fract(vec3(id.xyx)*vec3(.1031,.11369,.13787));
    p+=dot(p,p.yzx+19.19);
    return fract((p.xxy+p.yzz)*p.zyx);
}
// Pinned beads and drifting water. XY is a lens normal, Z is coverage, W is a thin trail.
vec4 drops(vec2 xy,float t,float size,float travel){
    vec2 scale=vec2(size,size/(1.+2.*travel));
    vec2 grid=xy*scale;
    float col=floor(grid.x);
    float speed=hash(vec2(col,19.)).x;
    grid.y+=speed*19.-travel*(t*(.35+.51*speed)+sin(t*.9+speed*35.)*.24);
    vec2 id=floor(grid);
    vec3 seed=hash(id);
    vec2 st=fract(grid)-.5;
    st.x+=(seed.x-.5)*.62+travel*(.043*sin(xy.y*136.+seed.y*36.)-.12*st.y);
    st.y+=(seed.y-.5)*.47;
    float supply=travel>0.?cabin_light.z:intensity;
    float chance=smoothstep(seed.z,seed.z+.08,supply*.97);
    float r=(.061+.128*seed.y*seed.y)*(.81+.23*sin(6.28*seed.x+t*.39));
    // Shallow residual beads shrink as the local film evaporates.
    r*=.59+.41*smoothstep(.01,.51,intensity+.12*seed.z);
    vec2 v=st*vec2(1.,1.+travel*.8)/r;
    float l=length(v);
    float mask=(1.-smoothstep(.67,1.,l))*chance;
    float track=(1.-smoothstep(.05,.42,abs(v.x)))*smoothstep(-.46,-.21,st.y)*(1.-smoothstep(-.13,.02,st.y))*travel*chance;
    return vec4(v*mask,mask,track);
}
// Each path maps to one of 64 live pairs of beads. Both follow the same
// curve so the pinned bead flows into its neighbour without a lateral jump.
vec4 channel(vec2 xy){
    float h=xy.y+1.996;
    float across=(xy.x+wind*h)*23.5;
    float lane=floor(across);
    vec3 seed=hash(vec2(lane,32.));
    vec4 pair=textureLod(rivulets,vec2((lane+.5)/64.,.5),0.);
    float offset=(fract(across)-.5+(seed.x-.5)*.39)/23.5;
    offset+=.0019*sin(h*51.+seed.z*16.)+.00062*sin(h*167.+lane);
    vec2 moving=vec2(offset,(h-pair.r)*.72)/pair.g;
    vec2 pinned=vec2(offset,h-pair.b)/pair.a;
    float presence=smoothstep(seed.y*.96,seed.y*.96+.18,intensity);
    float a=1.-smoothstep(.55,1.09,length(moving));
    float b=1.-smoothstep(.48,1.08,length(pinned));
    if(tier>=4){
        // The pinned bead stays visible down to the contact radius used in
        // rivulets.gd. A small meniscus joins it to the falling drop.
        float gap=pair.b-pair.r-1.24*pair.g-pair.a;
        float joining=1.-smoothstep(0.,.0035,gap);
        float neck=joining*(1.-smoothstep(.17,.57,abs(moving.x)));
        neck*=step(pair.r,h)*step(h,pair.b);
        moving.y*=1.-.64*neck;
        pinned.y*=1.-.77*neck;
        a=max(a,neck);
    } else b*=smoothstep(.033,.073,pair.b-pair.r);
    float length_m=.11+(.10+.28*intensity)*seed.x;
    float along=pair.r-h;
    float neck=.26+.10*cos(h*113.+seed.z*19.)+.08*sin(h*271.);
    float tail=1.-smoothstep(.014,length_m,along);
    float trail=(1.-smoothstep(.035,neck+.31*tail,abs(moving.x)))*tail*step(0.,along);
    trail*=.52+.48*smoothstep(-1.,.3,sin(h*55.+seed.y*16.));
    return vec4(moving*a+pinned*b,min(1.,a+b),trail)*presence;
}

// A flake's projected speed, streak and defocus depend on depth. Grid
// translation is continuous at the hour boundary. Keep it behind the glass.
float flurry(vec2 dir,float size,float depth){
    vec2 uv=dir*size+clock*vec2(depth*7.,depth*1.65);
    vec2 id=floor(uv);
    vec3 seed=hash(id);
    vec2 st=fract(uv)-.5;
    st+=(seed.xy-.5)*.56;
    st.y+=.058*cos(clock*3.14159265+seed.z*48.);
    st.y-=.236*st.x;
    st.x*=.51;
    float r=.022+.048*seed.x;
    float fade=1.-smoothstep(.0,r,length(st));
    return fade*smoothstep(seed.z,seed.z+.14,atmosphere.z*.74);
}

void fragment(){
    vec2 xy=vec2(pos.x,-pos.y);
    vec4 water=vec4(0.);
    if(intensity>.01){
        water=drops(xy,clock,56.,0.);
        vec4 running=tier>0?channel(xy):drops(xy,clock,19.,1.);
        // Wash pin drops away behind each moving bead. The overlapping normals
        // make the two beads read as one larger lens while they meet.
        water*=1.-clamp(running.w+running.z,0.,1.);
        water+=running;
        vec2 slant=xy;
        if(tier>=4)slant.x+=wind*(xy.y+1.996)*.88;
        if(tier>0)water+=drops(slant-8.4,clock,30.,.67)*.84;
        if(tier>1)water+=drops(xy+.011,clock,116.,0.)*.68;
    }
    vec3 film=tier>0?texture(residue,pos.xy*vec2(.455,.933)+vec2(.5,-.73)).rgb-.5:vec3(0.);
    float swipe=length(vec2(1.,1.8)*(pos.xy-wipe_at)+.018*sin(pos.yx*83.));
    float wet=1.-wiped*(1.-smoothstep(.225,.357,swipe));
    water*=wet;
    vec2 df=1./VIEWPORT_SIZE;
    // Convex water lenses bend the background most strongly at their rim.
    float lens=clamp(water.z,0.,1.);
    vec2 center=SCREEN_UV-water.xy*(.008+.012*lens);
    float edge=smoothstep(.58,.915,max(abs(pos.x),abs(pos.y-1.31)*2.));
    float bay=clamp(floor(pos.x/2.68+.5),-1.,1.);
    if(lounge)edge=smoothstep(.82,1.177,max(abs(pos.x-2.68*bay),abs(pos.y-1.342)*1.59));
    float fog=clamp(edge+film.r*.68+.34*film.b,0.,1.);
    float mist=(fog*fog+.20*optics.y)*intensity*wet*(1.-.88*water.w);
    if(tier>=4){
        float curve=dot(water.xy,water.xy);
        center-=water.xy*min(.032,.045*curve)*lens;
        float frost=texture(residue,pos.yx*vec2(3.5,1.97)).r;
        mist=clamp(mist*(.68+.68*frost)+.26*edge*film.g*wet*intensity,0.,1.);
    }
    center+=wet*vec2(film.g,film.b)*(.00035+.0018*mist+.002*water.w);
    vec3 city=textureLod(view_tex,center,0.).rgb;
    // Fixed opposed taps preserve straight mullions. Keep the clear centre
    // in focus and let diffused highlights spread at the damp edges.
    vec2 radius=df*(.83+intensity*.39+mist*2.54+lens*1.43);
    vec2 u=radius*vec2(.91,.39);
    vec2 v=radius*vec2(-.39,.91);
    vec3 b=textureLod(view_tex,center+u,0.).rgb+textureLod(view_tex,center-u,0.).rgb;
    if(tier>0) {
        b+=textureLod(view_tex,center+v,0.).rgb+textureLod(view_tex,center-v,0.).rgb;
        if(tier>1) {
            b+=textureLod(view_tex,center+u+v,0.).rgb+textureLod(view_tex,center-u-v,0.).rgb;
            b+=textureLod(view_tex,center+u-v,0.).rgb+textureLod(view_tex,center-u+v,0.).rgb;
            b*=.5;
        }
        b*=.5;
    }
    b*=.5;
    vec3 scene=mix(city,b,clamp(.17+.24*intensity+.37*mist+.13*lens-.12*water.w,.08,.93));
    if(tier>=4){
        // Scatter in the damp layer between beads. Keep the direct view
        // sharp while letting hot points bloom into the wet perimeter.
        vec2 span=u*(2.38+mist);
        vec2 axis=v*(2.38+mist);
        vec3 glow=textureLod(view_tex,center+span,0.).rgb+textureLod(view_tex,center-span,0.).rgb;
        glow+=textureLod(view_tex,center+axis,0.).rgb+textureLod(view_tex,center-axis,0.).rgb;
        glow*=.25;
        scene=mix(scene,glow,.28*mist);
        scene+=max(glow-b,vec3(0.))*(mist*.36+intensity*wet*(.084+.33*lens));
    }
    if(atmosphere.z>.001){
        vec3 view=pos-CAMERA_POSITION_WORLD;
        vec2 dir=view.xy/max(.10,-view.z);
        float flakes=flurry(dir,37.,1.);
        if(tier>0)flakes+=.93*flurry(dir+1.57,22.,1.5);
        if(tier>1)flakes+=.56*flurry(dir+2.47,12.,2.);
        scene+=flakes*vec3(.56,.69,.79)*(.72+.3*travel_light.x);
    }
    scene*=vec3(.68,.79,.89);
    scene+=vec3(.058,.128,.15)*mist;
    scene+=vec3(.016,.019,.022)*film.g*wet*(.16+mist);
    scene+=vec3(.004,.01,.015)*intensity;
    // Passing maintenance lights smear softly along the tunnel wall.
    float tx=fract((pos.x+distance_m*.134)*.47);
    vec3 tube=vec3(.014,.024,.038)+vec3(.19,.113,.047)*smoothstep(.08,.0+0.32,abs(tx-.5))*exp(-abs(pos.y-1.55)*24.);
    scene=mix(scene,tube,travel_light.z);
    vec3 background=scene;
    scene+=vec3(1.,.76,.49)*room.x*.048*exp(-abs(pos.y-1.77)*7.);
    scene*=1.-edge*.32;
    // Virtual images behind the pane. The lamp, shade and dial move with the eye.
    vec3 eye=normalize(pos-CAMERA_POSITION_WORLD);
    if(!lounge && tier>0 && optics.x>.001){
        // Rear wall is about 3.1 m behind the reflected plane. The capture
        // looks towards +Z, so both texture axes run opposite to cabin XY.
        vec2 ray=eye.xy/min(-.04,eye.z);
        vec2 point=pos.xy-vec2(0.,1.31)-ray*3.14;
        vec2 uv=.5-point/vec2(6.69,4.18)+water.xy*.017;
        float extent=max(abs(uv.x-.5),abs(uv.y-.5));
        float mask=1.-smoothstep(.42,.5,extent);
        vec3 wall=textureLod(return_light,uv,2.07+.9*mist+.6*lens).rgb;
        if(tier>=4){
            // A fainter second return from the other face of the glazing.
            vec2 offset=vec2(.001,-.0016)+ray*vec2(.004,.006);
            wall=mix(wall,textureLod(return_light,uv+offset,2.62+mist).rgb,.22);
        }
        float bright=max(scene.r,max(scene.g,scene.b));
        float contrast=1.-smoothstep(.03,.32,bright);
        float lamp_off=(1.-room.x)*(1.-smoothstep(.155,.22,uv.y));
        float door=1.-smoothstep(.056,.12,abs(uv.x-.5));
        float bounce=(.046+.24*power+.66*room.x+.14*room.y);
        float grazing=1.-abs(eye.z);
        float sheen=(.163+.22*contrast+.56*travel_light.z+.13*edge+.39*grazing*grazing)*bounce;
        sheen*=1.+.12*film.r*wet;
        scene+=wall*mask*sheen*(1.-.89*lamp_off)*(1.-.63*door*room.y);
    }
    float depth=lounge?-.438:-.339;
    float lx=lounge?(bay==0.?-.519:bay*2.68):-.535;
    vec2 lamp=water.xy*.019+pos.xy+eye.xy*(depth/eye.z)-vec2(lx,lounge?1.122:1.358);
    float width=.104-.4*lamp.y;
    float shade=(1.-smoothstep(width-.012,width+.012,abs(lamp.x)))*(1.-smoothstep(.061,.085,abs(lamp.y)));
    if(lounge && bay==0.)shade=(1.-smoothstep(.131,.149,abs(lamp.x)))*(1.-smoothstep(.04,.055,abs(lamp.y)));
    vec2 radio=pos.xy+eye.xy*(-.46/eye.z)-vec2(.37,.945);
    float tuned=(1.-smoothstep(.07,.099,abs(radio.x)))*(1.-smoothstep(.02,.05,abs(radio.y)));
    float halo=exp(-length(lamp)*5.5);
    vec3 warm=vec3(1.,.596,.24);
    vec2 stem=pos.xy+eye.xy*(-.339/eye.z);
    float shaft=1.-smoothstep(.006,.017,abs(stem.x+.58));
    tuned*=1.-room.z;
    if(lounge)shaft=0.;
    scene+=power*warm*.102*shaft*step(.85,stem.y)*step(stem.y,1.32);
    if(lounge && bay==0.)scene+=power*vec3(.021,.13,.076)*shade;
    float folds=.9+.1*cos(lamp.x*216.);
    scene+=power*warm*(.128*shade*folds+.095*halo)+warm*.106*tuned*dial;
    float sweep=travel_light.x*exp(-abs(pos.x+.41*travel_light.y)*3.);
    scene+=warm*sweep*.095;
    float reflection=travel_light.z;
    vec2 cabinet=pos.xy+eye.xy*(-.36/eye.z)-vec2(.306,.89);
    float rim=1.-smoothstep(.0,.018,max(abs(cabinet.x)-.208,abs(cabinet.y)-.104));
    scene+=reflection*(warm*power*(.16*shade+.14*halo)+warm*tuned*dial*.18+rim*vec3(.058,.039,.025));
    scene=mix(background,scene,optics.x);
    scene*=clamp(1.-.27*lens+.087*water.w,.63,1.10);
    vec2 glint=water.xy-vec2(-.24,-.37);
    float pin=(1.-smoothstep(.006,.071,dot(glint,glint)))*lens;
    float base=max(water.y,0.);
    float crescent=base*base;
    scene+=vec3(.37,.49,.61)*(.53*pin+.71*crescent);
    scene+=b*(.77*pin+.36*base+.24*water.w);
    scene+=vec3(.043,.082,.11)*water.w*(1.-.52*mist);
    scene+=warm*power*halo*(max(water.y-water.x,0.)*.46+.45*pin);
    scene+=warm*sweep*(.52*pin+.46*crescent+.07*water.w);
    if(tier>=3){
        // A moving source traces the lower rim of a bead. Leave the wiped
        // patch dry and keep the specular response tied to the street outside.
        float rim_light=smoothstep(.04,.29,dot(water.xy,water.xy))*lens;
        vec3 source=max(city,b);
        float flare=smoothstep(.13,.67,max(source.r,source.b));
        scene+=source*flare*(.32*rim_light+.17*water.w);
        if(tier==5){
            vec2 delta=vec2(.0018+.0045*edge,.0028)+water.xy*.024;
            vec3 ghost=textureLod(view_tex,center+delta,0.).rgb;
            scene+=max(ghost-.235,vec3(0.))*(.25*rim_light+.14*mist+.04*edge);
            scene=mix(scene,city*vec3(.72,.82,.92),.22*clamp(water.w,0.,1.));
        }
    }
    ALBEDO=scene;
}
