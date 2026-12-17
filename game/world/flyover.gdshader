shader_type spatial;
render_mode unshaded,world_vertex_coords,fog_disabled;
uniform float advance;
uniform float flow;
uniform bool ultra;
varying flat int kind;
varying flat float car;
varying vec3 pos;
varying float distance_x;
varying float level;
void vertex(){
    kind=int(round(INSTANCE_CUSTOM.r*16.));
    car=round(INSTANCE_CUSTOM.g*16.);
    level=VERTEX.y;
    if(kind>=7){
        if(kind==8 && VERTEX.y>1.4){
            VERTEX.x=(VERTEX.x+advance)*.67-advance;
            VERTEX.z=mix(VERTEX.z,car<7.?-22.64:-25.18,.16);
        }
        VERTEX.x+=mod(car*51.+12.*sin(3.7*car)+flow*(car<7.?1080.:-1440.),360.);
    }
    distance_x=VERTEX.x+advance;
    float rise=smoothstep(3.,118.,distance_x)*(1.-smoothstep(216.,355.,distance_x));
    VERTEX.y-=18.*(1.-rise);
    pos=VERTEX;
}
void fragment(){
    float lamp=abs(mod(distance_x-2.,30.)-15.);
    float halo=exp(-lamp*.312);
    vec3 col=vec3(.048,.087,.123);
    vec3 amber=vec3(.94,.63,.32);
    if(kind<4){
        col*=.72+.22*float(kind);
        col+=vec3(.024,.033,.039)*step(.91,fract(distance_x*.26));
        col+=amber*halo*(kind==2?.39:.13);
        if(kind==1)col+=.18*vec3(.65,.72,.79)*smoothstep(.37,.51,level);
        if(kind==3)col*=.41+.33*smoothstep(-5.,-1.,level);
        if(kind==0 && ultra)col+=vec3(.49,.19,.06)*exp(-abs(level+.24)*29.)*step(.87,fract(distance_x*.22));
    }else if(kind==5)col=vec3(1.,.84,.56);
    else if(kind==6)col=vec3(.024,.058,.093);
    else if(kind==7 || kind==8){
        vec3 paint=mix(vec3(.039,.061,.095),vec3(.35,.34,.31),fract(car*.614));
        col=paint*(.56+.52*smoothstep(.41,1.,level))+amber*halo*.44;
        if(kind==8 && level<1.49 && abs(UV.x-.47)>.043)col=vec3(.034,.075,.114)+amber*halo*.15;
    }else if(kind==9)col=vec3(.01,.02,.037);
    else if(kind>=10)col=(car<7.)==(kind==10)?vec3(1.,.92,.68):vec3(.94,.092,.038);
    ALBEDO=col+vec3(.011,.022,.037);
}
