shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D texture_map : filter_linear_mipmap, repeat_enable;
uniform float pitch;
uniform float phase;
uniform float rain;
varying vec3 p;
varying vec3 n;
varying vec3 base;
varying flat float part;

void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    p.x+=phase;
    n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    base=INSTANCE_CUSTOM.rgb;
    part=round(INSTANCE_CUSTOM.a*5.);
}

void fragment(){
    vec3 amber=vec3(1.,.715,.432);
    vec3 blue=vec3(.18,.295,.405);
    float bay=fract(p.x/pitch+.5)-.5;
    vec3 delta=vec3(-bay*pitch,2.94-p.y,-6.69-p.z);
    float dist=dot(delta,delta);
    float pool=1./(1.+dist*.082);
    float lamp=.115+max(0.,dot(n,normalize(delta)));
    vec3 rgb=base*(blue+amber*lamp*pool*1.21);
    if(part==3.){
        rgb=base*(1.+.09*abs(n.y));
    } else if(part==1. && n.y>.7){
        vec2 tile=p.xz*vec2(16./pitch,1.68);
        vec2 s=abs(fract(tile)-.5);
        float seam=smoothstep(.456,.50,max(s.x,s.y));
        vec3 stone=texture(texture_map,tile*.32).gbr;
        float rough=stone.r-.5;
        float line=1.-smoothstep(.12,.14,abs(p.z+4.71));
        float pattern=1.-smoothstep(.19,.29,length(fract(tile*vec2(6.,5.))-.5));
        vec3 paving=mix(vec3(.247,.257,.267),vec3(.84,.56,.206)*(.87+.27*pattern),line);
        paving*=.92+.44*rough-.33*seam;
        rgb=paving*(blue+amber*pool*.93);
        // Analytic mirror image of the lamps, broken up by shallow puddles.
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
        vec2 hit=p.xz+ray.xz*3.13/max(ray.y,.063);
        float dx=abs(fract(hit.x/pitch+.5)-.5)*pitch;
        // The second row of lights is above the farther track.
        float smear=abs(hit.y+16.73+rough*2.73);
        float sheen=exp(-smear*.42)*exp(-max(0.,dx-1.)*1.78);
        float wet=rain*(.59+.88*stone.b);
        rgb+=amber*wet*sheen*(.92+1.23*rough);
        float reflected=exp(-abs(bay*pitch+rough*.68)*1.17);
        rgb+=amber*wet*reflected*(.126+.16*stone.b);
        rgb+=vec3(.11,.176,.237)*wet*(.73+.27*cos(tile.x*2.36));
        rgb*=1.-.71*exp(-length((abs(vec2(bay*pitch,p.z))-vec2(pitch*.5,8.6))*vec2(1.,.73))*2.7);
        rgb*=1.-.64*smoothstep(11.,17.,-p.z);
    } else if(part==2.){
        float rib=abs(fract(p.x*20./pitch)-.5);
        rgb+=(.093+.029*smoothstep(.413,.49,rib))*amber*pool;
    } else {
        rgb+=amber*pow(max(0.,dot(normalize(delta),normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL)))),22.)*pool*.53;
        rgb+=vec3(.052,.094,.131)*max(0.,n.y);
    }
    if(part!=3.)rgb+=amber*.091*exp(-.962*dist);
    ALBEDO=rgb;
}
