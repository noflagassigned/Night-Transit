shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://world/highlights.gdshaderinc"

// A repeated bay in carriage space. Keep occlusion and the moving light
// stripe in world coordinates even on the shared chair and wall meshes.
global uniform vec4 travel_light;
global uniform vec4 room;
global uniform vec4 optics;
uniform int kind;
uniform vec3 paint;
uniform sampler2D detail : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D print_map : filter_linear_mipmap,repeat_disable;
uniform float power;
varying vec3 at;
varying vec3 norm;

void vertex() {
    at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    norm=MODEL_NORMAL_MATRIX*NORMAL;
}
float patch(vec2 q,vec2 halfsize,float fall) {
    return 1.-smoothstep(0.,fall,length(max(abs(q)-halfsize,vec2(0.))));
}
void fragment() {
    vec3 n=normalize(norm);
    vec3 eye=normalize(CAMERA_POSITION_WORLD-at);
    float edge=pow(clamp(1.-abs(dot(n,eye)),0.,1.),3.);
    float bay=clamp(floor(at.x/2.68+.5),-1.,1.);
    vec3 p=at-vec3(bay*2.68,0.,0.);
    bool desk=abs(bay)<.5;
    vec3 light=vec3(desk?-.519:0.,1.072,.402)-p;
    float rr=dot(light,light);
    vec3 ray=normalize(light);
    float front=max(dot(n,ray),0.);
    vec3 albedo=paint;
    float gloss=.12;
    float metal=0.;
    vec2 uv=abs(n.y)>.6?at.xz:(abs(n.x)>.6?at.zy:at.xy);
    vec3 grain=texture(detail,uv*vec2(1.,2.2)).rgb;
    if(kind==1 || kind==2){
        albedo*=.31+1.21*grain.r+.093*grain.g;
        gloss=.23+.29*grain.r;
    }else if(kind==3){
        albedo*=.71+.49*grain.g;
        gloss=.67;
        metal=1.;
    }else if(kind==4){
        float pore=texture(detail,uv*3.1).g;
        albedo*=.59+.83*pore;
        gloss=.34;
    }else if(kind==5){
        float stitch=abs(fract((p.x+abs(fract(p.z*9.)-.5)*.15)*7.)-.5);
        albedo*=.48+.66*grain.b+.19*smoothstep(.32,.42,stitch);
        gloss=.03;
    }else if(kind==6 || kind==7){
        gloss=.83;
    }else if(kind>=11){
        albedo=texture(print_map,UV).rgb;
    }
    float exterior=(1.-.94*travel_light.z)*exp(-p.z*.79);
    vec3 amber=vec3(1.,.708,.409);
    float dome=room.x*(.16+.32*max(0.,n.y)+.13*abs(n.z));
    float stripe=exp(-pow(abs(p.x+.74*travel_light.y+.4*p.z),2.)*3.)*travel_light.x;
    vec3 bounce=vec3(.103,.115,.143)+vec3(.18,.32,.49)*exterior*(.58+.42*max(-n.z,0.));
    vec3 passing=(vec3(.65,.37,.154)*stripe+vec3(.169,.266,.342)*travel_light.w)*(.3+.7*max(0.,-n.z));
    float glow=power*(.075+.78*front)/(.184+3.42*rr);
    if(metal>0.)glow*=.49;
    glow*=1.-.79*smoothstep(1.01,1.21,p.y);
    float rear=min(abs(abs(at.x)-.686),abs(abs(at.x)-3.1));
    vec3 sconce=vec3(rear,at.y-1.64,at.z-2.83);
    float aisle=.071/(.092+dot(sconce,sconce))+.167*smoothstep(2.31,3.06,p.z);
    aisle*=.54+.46*power;
    float upper=.268*exp(-abs(2.32-p.y)*6.)*(.42+.58*power);
    float ao=1.;
    if(kind==2){
        vec2 q=p.xz;
        vec2 cup=desk?vec2(-.303,.661):vec2(-bay*.159,.879);
        vec2 card=desk?vec2(.133,.731):vec2(.095,1.135);
        ao*=.32+.68*smoothstep(.093,.178,length(q-cup));
        ao*=1.-.55*patch(q-card,vec2(.155,.083),.037);
        ao*=1.-.57*patch(light.xz,vec2(.05,.05),.091);
        if(desk)ao*=1.-.73*patch(q-vec2(.364,.408),vec2(.199,.084),.06);
        glow*=1.-.74*patch(q-cup-vec2(.05,.055),vec2(.048,.04),.065);
        glow*=.77;
    }
    if(at.y<.155) {
        vec2 chair=desk?vec2(abs(p.x),p.z-1.427):vec2(abs(p.x)-.877,p.z-1.076);
        ao*=1.-.72*patch(chair,vec2(.324,.295),.21);
        ao*=.44+.56*smoothstep(.21,.86,length(p.xz-vec2(0.,.76)));
        ao*=.55+.45*smoothstep(0.,.24,min(3.1-p.z,p.z));
    }
    if(p.y<.71 && p.z<1.51)ao*=.49+.51*smoothstep(.44,.84,abs(p.x));
    if(p.z<.067)ao*=.64+.36*smoothstep(0.,.22,1.34-abs(p.x));
    if(kind==4){
        ao*=.74+.26*smoothstep(.54,.73,p.y);
        bounce+=vec3(.046,.067,.08)*smoothstep(.5,1.35,p.y);
    }
    float shine=pow(max(dot(n,normalize(eye+ray)),.0),kind==6?121.:62.);
    vec3 rgb=(albedo*(bounce+amber*(glow+dome+aisle+upper+.051*power)+passing))*ao;
    rgb+=amber*gloss*power*shine*.395/(.29+rr)*ao;
    vec3 reflection=reflect(-eye,n);
    vec2 window_hit=at.xy+reflection.xy*(-at.z/min(-.003,reflection.z));
    window_hit.x=mod(window_hit.x+1.34,2.68)-1.34;
    float window=patch(window_hit-vec2(0.,1.34),vec2(1.09,.675),.138)*step(reflection.z,0.);
    rgb+=(vec3(.127,.242,.35)*window*gloss+vec3(.089,.14,.21)*edge*exterior)*(.66+metal)*optics.x;
    rgb+=metal*(paint*(.064+.24*abs(n.y)+.27*edge)+passing*.28);
    if(kind==2){
        float streak=exp(-abs(light.x)*9.);
        rgb+=amber*power*streak*(.047+.14*grain.r)*ao;
    }
    if(metal>.5 || kind==6){
        rgb+=carriage_highlights(reflection,n,ray,paint,power,exterior,metal)*optics.x;
    }
    if(kind==6)rgb+=albedo*power*(vec3(.11,.066,.021)+vec3(.062,.086,.106)*edge);
    if(kind==7){
        rgb+=power*(vec3(.048,.27,.154)*(.64+.44*grain.g)+vec3(.168,.185,.084)*exp(-abs(p.y-1.079)*31.));
    }
    if(kind==8){
        float lit=at.z>2.?(.36+.32*power):power;
        float glow_gradient=1.15-.37*smoothstep(1.07,1.21,p.y)+.072*cos(UV.x*131.95);
        if(at.z>2.)glow_gradient=1.04+.097*cos(UV.x*131.95)-.33*smoothstep(.055,.15,abs(p.y-1.64));
        rgb=mix(rgb,paint*glow_gradient,lit);
    }
    if(kind==9)rgb+=paint*(.36+.29*room.x+.14*power);
    if(kind==10)rgb=paint*(.34+.12*grain.g+.036*cos(at.x*178.));
    if(kind==11)rgb+=albedo*.47;
    if(kind==12)rgb+=albedo*.31;
    if(kind>=13)rgb+=albedo*.131;
    ALBEDO=rgb;
}
