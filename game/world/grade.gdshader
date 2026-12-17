shader_type canvas_item;
render_mode unshaded;
uniform bool midnight=false;
uniform bool cinema=false;
uniform bool grain=false;
uniform float blacks;
uniform float shadows;
uniform float warmth;
uniform float vapor=1.;
uniform float rolloff;
uniform float vignette;
uniform vec2 lamp;
uniform vec2 dial;
uniform float light;
uniform float tuned;
uniform vec2 tea;
uniform float steam_scale;
uniform float seconds;
uniform float dim = 1.;
uniform float fade = 1.;
uniform vec4 page_rect=vec4(0.);
uniform float reading_blur=0.;
float hash(vec2 p) { return fract(52.982*fract(dot(p,vec2(.06711,.005837)))); }
void fragment() {
    vec2 uv=UV;
    vec3 scene=textureLod(TEXTURE,uv,0.).rgb;
    vec2 ratio=vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
    // Soften the train image before drawing the reader at native resolution.
    // A feathered edge leaves the other side of the window untouched.
    if (reading_blur>0.) {
        vec2 edge=min(uv-page_rect.xy,page_rect.zw-uv);
        float border=min(edge.x,edge.y);
        if (border>0.) {
            vec2 radius=vec2(1.,ratio.x)*reading_blur/1280.;
            vec2 tap=vec2(1.,0.);
            vec3 sum=scene;
            for (int i=0;i<12;i++) {
                vec2 delta=tap*radius*sqrt((float(i)+.5)/12.);
                sum+=textureLod(TEXTURE,uv+delta,0.).rgb;
                tap=mat2(vec2(-.73737,.67549),vec2(-.67549,-.73737))*tap;
            }
            scene=mix(scene,sum/13.,smoothstep(0.,.05,border));
        }
    }
    float d=length((uv-lamp)*ratio);
    float r=length((uv-dial)*ratio*vec2(.61,1.));
    // Two fine, slowly separating filaments above the cup.
    vec2 leaf=(tea-uv)*ratio/max(.01,steam_scale);
    if(vapor>0. && leaf.y>0. && leaf.y<.165 && abs(leaf.x)<.072) {
        float t=leaf.y*31.-seconds*1.57;
        float plume=.014*sin(t+1.2*sin(seconds*1.047))+.021*sin(leaf.y*49.-seconds*.733)*leaf.y*6.;
        float a=(leaf.x-plume)/(.006+leaf.y*.103);
        float b=(leaf.x+plume*.73+.012)/(.005+leaf.y*.092);
        float vapour=(exp(-a*a)+.64*exp(-b*b))*smoothstep(.002,.026,leaf.y)*(1.-smoothstep(.038,.16,leaf.y));
        scene+=vapor*vec3(.068,.058,.052)*vapour*(.4+.6*light)*(.78+.22*cos(t*1.7));
    }
    scene+=light*vec3(1.,.53,.16)*(.317*exp(-d*12.)+.063*exp(-d*4.8));
    scene+=tuned*vec3(1.,.43,.085)*.14*exp(-r*24.);
    scene=scene*(1.-.35*vignette*smoothstep(.28,.83,length((uv-.5)*vec2(1.2,1.))));
    // A short toe isolates pitch-black occluded surfaces. Soft shoulders keep
    // the blue shadows separate from timber even when the lamp is dimmed.
    vec3 lifted=max(scene*vec3(1.,.996,1.018)-vec3(.009),vec3(0.));
    vec3 low=lifted*smoothstep(vec3(.001),vec3(.076),lifted);
    scene=mix(scene,mix(lifted,low,.43),blacks);
    scene=scene*mix(vec3(1.),.86+.24*smoothstep(vec3(.04),vec3(.5),scene),blacks);
    scene-=rolloff*max(scene-.52,vec3(0.))*.36;
    if(cinema){
        // A fixed toe keeps the frame stable as bright windows go by. The
        // tungsten pool and the slate exterior separate by chroma, not masks.
        float y=dot(scene,vec3(.27,.64,.09));
        float gold=smoothstep(.012,.18,scene.r-scene.b);
        float night=smoothstep(.012,.13,scene.b-scene.r);
        scene*=mix(vec3(.78,.83,.88),vec3(1.096,1.052,1.026),smoothstep(.019,.25,y));
        scene*=vec3(1.)+gold*vec3(.046,.004,-.049)+night*vec3(-.07,.017,.063);
        scene+=light*vec3(.079,.036,.01)*exp(-d*16.);
        scene+=tuned*vec3(.047,.019,.004)*exp(-r*36.);
    }
    if(midnight){
        // A static response, independent of passing lamps and page brightness.
        float luma=dot(scene,vec3(.24,.68,.08));
        float blue=smoothstep(.01,.16,scene.b-scene.r);
        scene*=mix(vec3(.81,.86,.92),vec3(1.04,1.,.95),smoothstep(.024,.36,luma));
        scene*=mix(vec3(1.),vec3(.84,1.,1.09),blue);
        scene-=.16*max(scene-.45,vec3(0.));
    }
    if(grain){
        float grit=hash(FRAGCOORD.xy+mod(floor(seconds*12.),149.)*vec2(2.7,9.3))-.5;
        scene+=.024*grit*smoothstep(.022,.16,scene.g);
    }
    scene+=.008*(hash(FRAGCOORD.xy)-.5)*smoothstep(.01,.12,scene.g);
    scene+=shadows*.119*sqrt(max(scene,vec3(.0)))*(1.-smoothstep(.0,.36,scene));
    scene*=mix(vec3(1.),vec3(1.03,.875,.68),warmth);
    COLOR=vec4(scene*dim*fade,1.);
}
