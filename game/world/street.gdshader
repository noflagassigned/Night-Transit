shader_type spatial;
render_mode unshaded, fog_disabled, world_vertex_coords;
uniform sampler2D fronts : filter_linear_mipmap, repeat_disable;
uniform sampler2D arcades : filter_linear_mipmap, repeat_disable;
uniform float district;
uniform float bakery;
uniform float road_y;
uniform float distance_x;
uniform vec2 traffic;
global uniform vec4 atmosphere;
uniform float rainfall;
uniform bool industry;
varying flat int part;
varying vec3 p;
varying flat float slot;

float car_x(float i){
    float offset=i<4.?traffic.x:traffic.y;
    return mod(mod(i,4.)*40.+offset+80.-distance_x,160.)-80.;
}
void vertex(){
    part=int(round(INSTANCE_CUSTOM.r*16.));
    slot=round(INSTANCE_CUSTOM.g*16.);
    if(part>=3 && part<=7)VERTEX.x+=car_x(slot);
    if(part==4 && VERTEX.y-road_y>1.3){
        VERTEX.x=mix(VERTEX.x,car_x(slot),.33);
        VERTEX.z=mix(VERTEX.z,slot<4.?-22.:-26.45,.18);
    }
    if(part==8 || part==9)VERTEX.x+=mod(16.*slot+80.-distance_x,160.)-80.;
    if((part==1 || part==2) && VERTEX.y-road_y>3.)VERTEX.y+=district*3.58;
    p=VERTEX;
}
float hash(vec2 key){
    vec3 v=fract(key.xyx*vec3(.103,.107,.137));
    v+=dot(v,v.yxz+13.9);
    return fract((v.x+v.y)*v.z);
}
vec3 shop(float x,float h,float level){
    float id=mod(floor(x*.125),60.);
    float seed=hash(vec2(id,61.));
    vec3 arcade=vec3(0.);
    if(district>.001){
        float store=1.+mod(id*7.+floor(id/3.)+floor(id/8.),11.);
        bool bread=id==bakery;
        if(bread)store=0.;
        float across=fract(x*.125);
        vec2 tile=vec2(mod(store,4.),floor(store/4.));
        vec2 st=vec2(across,clamp(1.-h/7.2,.021,.98));
        vec3 glass=textureLod(arcades,(tile+st)/vec2(4.,3.),level).rgb;
        float light=.46+.46*seed;
        if(bread){
            light=.98;
            if(st.y<.32 && abs(across-.5)<.13){
                float approach=mod(bakery*8.+4.-distance_x+240.,480.)-240.;
                glass*=1.-.89*smoothstep(2.,18.,approach);
            }
        }
        arcade=glass*light;
        if(district>=.999)return arcade;
    }
    // Alternate trades and lighting even on an otherwise uniform block.
    float index=mod(3.*id+floor(id*.25)+2.*floor(id*.1),8.);
    if(industry && seed<.77)index=5.;
    vec2 cell=vec2(mod(index,4.),floor(index*.25));
    vec2 uv=vec2(fract(x*.125),1.-clamp(h/3.62,.036,.964));
    vec3 light=textureLod(fronts,(cell+uv)/vec2(4.,2.),level).rgb;
    return mix(light*(.34+.64*smoothstep(.12,.52,seed)),arcade,district);
}
void fragment(){
    float x=p.x+distance_x;
    float y=p.y-road_y;
    vec3 col=vec3(.027,.056,.085);
    float lamp=abs(mod(x+8.,16.)-8.);
    if(part==0){
        // Reflect the shop plane through the road. The water is attached
        // to the street, so the soft elongated highlights have no screen crawl.
        float asphalt=hash(floor(vec2(x*9.,p.z*27.)));
        float ripple=asphalt-.5+.18*sin(x*5.4+p.z*44.);
        vec3 ray=p-CAMERA_POSITION_WORLD;
        float t=(-32.-p.z)/min(-.1,ray.z);
        float h=-ray.y*t;
        vec3 strip=shop(x+ray.x*t+.37*ripple,h+1.12*ripple,3.9);
        float wetness=.08+.92*rainfall;
        col+=vec3(.098,.146,.192)*atmosphere.z*(.48+.52*asphalt);
        float spec=(1.-smoothstep(2.8+district*2.,4.9+district*2.,h+ripple))*(.2+.43*asphalt)*wetness;
        col+=vec3(.24,.34,.42)*(.04+.13*asphalt);
        col+=strip*spec;
        // A worn crossing is between the two stopping positions at 112 and 126 m.
        float crossing=1.-smoothstep(1.76,2.04,abs(mod(x-39.,160.)-80.));
        float bars=1.-smoothstep(.22,.34,abs(fract(p.z)-.5));
        col+=vec3(.105,.136,.132)*mix(step(.49,fract(x*.16667))*(1.-smoothstep(.046,.14,abs(p.z+23.7))),
            bars*(.56+.35*asphalt)*(1.-smoothstep(4.,4.35,abs(p.z+24.2))),crossing);
        col+=vec3(.33,.24,.126)*exp(-.36*lamp-.107*abs(p.z+28.))*wetness;
        for(int i=0;i<8;i++){
            float car=car_x(float(i));
            float dz=p.z+(i<4?22.:26.45);
            float dx=p.x-car+.19*ripple;
            vec2 l=vec2(dx,dz);
            float head=i<4?1.:-1.;
            l.x-=head*2.48;
            vec2 r=vec2((dx+head*2.09)*1.68,dz*.72);
            col+=(vec3(.62,.52,.36)/(1.+dot(l,l))+vec3(.59,.059,.025)/(1.+dot(r,r)))*wetness;
        }
    }else if(part==1){
        col=shop(x,y,1.3);
    }else if(part==2){
        col+=vec3(.08,.09,.098)+vec3(.28,.19,.09)*exp(-lamp*.6);
    }else if(part==3 || part==4){
        float top=step(part==3?.94:1.45,y);
        float side=fract(slot*.37);
        vec3 body=mix(vec3(.044,.081,.109),vec3(.21,.23,.21),side);
        if(slot==2. || slot==6.)body=vec3(.18,.047,.026);
        float pane=step(.964,y)*step(y,1.39)*step(.042,abs(UV.x-.51))*step(.037,min(UV.x,1.-UV.x));
        col=body*(.37+.63*top)+vec3(.066,.093,.112)*smoothstep(.62,.76,y);
        col=mix(col,vec3(.021,.042,.06)+vec3(.062,.089,.116)*(1.-UV.y),pane);
        col+=vec3(.32,.24,.132)*exp(-lamp*.69)*(.46+top);
        col+=vec3(.079,.094,.113)*(1.-smoothstep(.01,.053,abs(y-.73)));
    }else if(part==7){
        float hub=length(UV-.5);
        if(hub>.52)discard;
        col=vec3(.016,.024,.034)+vec3(.093,.115,.138)*(1.-smoothstep(.18,.31,hub));
    }else if(part==5 || part==6){
        bool head=(slot<4.)==(part==5);
        col=head?vec3(1.,.94,.72):vec3(.97,.16,.054);
    }else if(part==9){
        col=vec3(.98,.79,.48);
    }else if(part==10){
        col*=.6+.34*fract(x*.25)+.45*step(-.33,y);
    }else if(part==11){
        col+=vec3(.084,.108,.129)*(.56+.35*cos(x*.392699));
    }
    ALBEDO=mix(col,vec3(.093,.159,.235),.13+.25*atmosphere.x);
}
