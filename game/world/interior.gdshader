shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

#include "res://world/highlights.gdshaderinc"

// Gamma-space art direction for the Compatibility renderer. Calibrated for this seat.
global uniform vec4 travel_light; // warm level, stripe centre, tunnel, neighbouring train
uniform vec3 paint;
uniform int kind;
uniform float power;
global uniform vec4 room; // dome, corridor opening, receiver on sideboard, covers
global uniform vec4 optics; // pane reflection, moisture, window phase, flask lift
uniform bool ultra=false;
uniform sampler2D finish_map : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D reflected_bank : filter_linear_mipmap,repeat_enable;
global uniform vec4 atmosphere;
global uniform vec4 encounter;
global uniform vec4 cabin_light;
global uniform vec4 outside_state; // crossing exposure, bank U, passing light, vent phase
uniform sampler2D ground : filter_linear_mipmap,repeat_disable;
uniform sampler2D veneer : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D light_map : filter_linear_mipmap,repeat_disable;
uniform sampler2D prop_map : filter_linear_mipmap,repeat_disable;
uniform bool quilt_mesh=false;
uniform float draw;
uniform float dial;
uniform sampler2D detail : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D print_map : filter_linear_mipmap,repeat_disable;

varying vec3 p;
varying vec3 norm;
varying float fold;

void vertex() {
    fold=1.;
    if(quilt_mesh){
        float end=smoothstep(.34,1.87,VERTEX.z);
        VERTEX.z+=.121*room.w*end;
        VERTEX.y+=room.w*(.082*end+.041*smoothstep(.49,1.44,VERTEX.z))*(1.-smoothstep(.26,.462,abs(VERTEX.x-.96)));
    }
    if(kind==5 || kind==6) {
        // Open gathers release progressively, with a hem still visible when shut.
        float s=sign(VERTEX.x);
        VERTEX.z+=.042*smoothstep(.73,.87,UV.y);
        float phase=UV.x*62.83185+.45*sin(UV.y*6.+UV.x*8.)+.26*sin(UV.x*12.);
        VERTEX.x=mix(VERTEX.x,s*(1.212-1.224*UV.x),draw);
        VERTEX.z+=.015*draw*sin(phase*.5);
        NORMAL.x*=1.-.62*draw;
        fold=.72+.28*cos(phase);
    }
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    norm=MODEL_NORMAL_MATRIX*NORMAL;
}
float patch(vec2 pt,vec2 span,float fall) {
    return 1.-smoothstep(0.,fall,length(max(abs(pt)-span,vec2(0.))));
}
void fragment() {
    vec3 n=normalize(norm);
    vec3 eye=normalize(CAMERA_POSITION_WORLD-p);
    vec3 color=paint;
    vec3 light=vec3(-.535,1.27,.303)-p;
    float d=length(light);
    vec3 l=normalize(light);
    float front=max(0.,dot(n,l));
    float edge=pow(clamp(1.-abs(dot(n,eye)),0.,1.),3.);
    vec3 halfv=normalize(l+eye);
    float shine=max(0.,dot(halfv,n));
    float gloss=.16;
    float smoothness=42.;
    float grain=.5;
    float weave=1.;
    float metal=0.;
    if(kind==22){
        // Cool steel edges and faint ochre reflected on the passing girders.
        vec3 steel=paint*(.74+.26*abs(n.z))+vec3(.037,.073,.102)*max(n.y,0.);
        steel+=vec3(.117,.084,.047)*travel_light.x*(edge+.31)*max(.0,-n.x);
        ALBEDO=steel*(1.-travel_light.z*.94);
    }
    else {
    vec3 wood=vec3(.5);
    if(kind==2){
        // One cut through the trunk, fitted to this board. R is pigment,
        // G is the rubbed finish, B is micro-slope along the cut.
        wood=texture(veneer,vec2(.5+p.x/1.414,(p.z-.018)/.844)).rgb;
        grain=wood.r;
        float worn=smoothstep(.802,.852,p.z);
        color*=vec3(.95,.935,.91)*(.21+1.57*grain);
        color+=vec3(.092,.071,.051)*(worn+.41*smoothstep(.61,.84,grain));
        gloss=.13+.51*wood.g;
        smoothness=42.+130.*wood.g;
    } else if(kind==1) {
        vec2 plane=abs(n.y)>.55?p.xz:p.xy;
        if(abs(n.x)>.6) plane=p.zy;
        if (kind==1 && p.z<.05) plane=plane.yx;
        grain=texture(detail,plane*vec2(1.1,2.05)).r;
        color*=.33+grain*1.20;
        float patina=texture(detail,plane*vec2(.59,2.7)+.359).g;
        color*=.89+.24*patina;
        color+=vec3(.086,.058,.043)*smoothstep(.76,.96,patina)*smoothstep(.22,.64,edge);
        color+=vec3(.038,.018,.006)*smoothstep(.67,.91,grain);
        gloss=.24+grain*.24;
        smoothness=68.+100.*grain;
    } else if(kind==3 || kind==4) {
        metal=1.;
        gloss=kind==3?1.05:.68;
        float brush=texture(detail,vec2(p.x+p.z,p.y)*vec2(1.1,13.)).r;
        float tarnish=texture(detail,(p.xy+p.zy)*1.73).g;
        smoothness=52.+brush*92.;
        gloss*=.55+.45*brush+.41*tarnish;
        color*=.53+brush*.44+tarnish*.42;
    } else if (kind>=5 && kind<=8) {
        vec2 tc=kind<7?vec2(UV.x*.91,UV.y*2.3):(p.zz+p.xx+vec2(p.y*.15,p.y*2.));
        weave=texture(detail,tc*1.4).b;
        color*=(.6+weave*.74)*fold;
        if(kind==8) {
            float v=abs(fract(p.z*24.)-.5);
            color*=.91+.12*smoothstep(.29,.35,fract(p.y*36.+v));
        }
        gloss=.055;
    } else if(kind==23||kind==24||kind==25){
        vec2 tc=abs(n.y)>.71?p.xz:p.xy+p.zy;
        float fiber=texture(detail,tc*2.9).b;
        float lint=texture(detail,tc*.53).g;
        color*=.64+.53*fiber+.23*lint;
        if(kind==23){
            vec2 rug=vec2(p.x/2.85+.5,p.z/3.2);
            color*=texture(ground,rug).r;
            float dash=abs(fract(p.z*14.+abs(fract(p.x*8.)-.5))-.5);
            color*=.69+.2*smoothstep(.08,.21,dash)+.19*step(.387,abs(p.x));
        }
        if(kind==25){
            vec2 check=abs(fract(p.xz*vec2(6.,5.))-.5);
            color*=.92+.10*step(.29,check.x)+.11*step(.346,check.y);
            color+=vec3(.10,.071,.044)*smoothstep(.45,.493,max(check.x,check.y));
        }
        gloss=.042;
    } else if(kind>=31 && kind<=33){
        color=texture(print_map,UV).rgb;
        gloss=.126;
    } else if(kind==9) {
        color*=.56+.88*texture(detail,(p.xy+p.zy)*2.).g;
        gloss=.34; smoothness=58.;
    } else if(kind==10 || kind==11) {
        gloss=.68;smoothness=280.;
        float clay=texture(detail,(p.xy+p.zy)*4.).g;
        color*=.87+clay*.25;
    } else if(kind>=15 && kind<22) {
        color=texture(print_map,UV).rgb;
        gloss=.085;
    }
    // Resolve small imperfections only on the near materials. Finger marks
    // break up the reflected light, rather than painting a print on the object.
    vec3 wear=vec3(0.,0.,.5);
    if(ultra && ((kind>=1 && kind<=10) || (kind>=23 && kind<=25))){
        vec2 local=abs(n.y)>.65?p.xz:(abs(n.x)>.72?p.zy:p.xy);
        vec2 finish_uv=kind==2?local*vec2(.716,1.17)+vec2(.5,0.):local*2.1;
        if(kind==5 || kind==6)finish_uv=UV*vec2(2.8,5.9);
        wear=texture(finish_map,finish_uv).rgb;
        if(kind==2 || kind==1){
            color+=vec3(.164,.094,.051)*wear.r;
            gloss*=1.-.63*wear.r;
        } else if(metal>.5 || kind==10){
            gloss*=1.-.59*wear.g;
            smoothness*=1.-.66*wear.g;
            color*=.986+.055*wear.b;
        } else if(kind==9){
            float high=texture(detail,local*5.).g;
            color*=.75+.46*high+.12*wear.b;
            gloss*=.65+.68*high;
            color+=vec3(.185,.106,.054)*smoothstep(.26,.91,edge)*high;
        } else {
            color*=.8+.40*wear.b;
            gloss+=.118*wear.b*edge;
        }
    }
    // Window fill, floor bounce and shaded corners. Restrict shade spill above the lamp.
    float skylight=(1.-.9*travel_light.z)*(1.-.80*draw)*exp(-max(0.,p.z)*1.13)*(.49+.51*max(dot(n,normalize(vec3(-p.x,1.4-p.y,-.35))),0.));
    float hood=1.-.78*smoothstep(-.14,.16,p.y-1.29);
    float illum=power*hood*(.112+.82*front)/(.21+2.15*d*d);
    float ao=1.;
    // Concentrate the lamp over the table and preserve cool rim light.
    illum*=1.-.32*smoothstep(.34,1.18,d);
    if (kind==8) {
        float ridge=abs(fract((p.z-.086)/.172)-.5);
        ao*=.61+.39*smoothstep(.01,.22,.5-ridge);
        ao*=.58+.42*smoothstep(.68,.84,p.y);
    }
    if(kind==3 && p.x<-.401 && p.z>.17) illum*=.47;
    if(p.z<.07 && p.y>.85) illum*=.61;
    if(p.z<.07 && p.y<.82) illum*=.36;
    // Baked with the actual static meshes. Moving objects have independent
    // visibility maps. R includes one diffuse bounce, G looks towards the
    // aperture and B measures short-range hemispherical occlusion.
    float key_visibility=1.;
    float sky_visibility=1.;
    if(kind==2) {
        vec2 uv=vec2(p.x/1.414+.5,(p.z-.018)/1.688);
        vec3 transfer=texture(light_map,uv).rgb*vec3(1.25,1.,1.);
        vec3 receiver=texture(prop_map,uv).rgb;
        vec3 flask=texture(prop_map,uv+vec2(0.,.5)).rgb;
        transfer*=mix(receiver,vec3(1.),smoothstep(0.,.24,room.z));
        transfer*=mix(flask,vec3(1.),smoothstep(0.,.20,optics.w));
        key_visibility=.094+.906*transfer.r;
        sky_visibility=.16+.84*transfer.g;
        ao=.18+.82*transfer.b;
        illum*=(.46+.83*(1.-smoothstep(.33,.85,d)))*key_visibility;
        skylight*=sky_visibility;
    } else if(p.z<.07 && p.z>-.021 && kind!=22){
        vec2 uv=clamp(vec2(.5+p.x/2.52,.5+(2.02-p.y)/2.8),vec2(.005,.505),vec2(.995));
        vec3 transfer=texture(light_map,uv).rgb;
        illum*=.32+.85*transfer.r;
        ao*=.39+.61*transfer.b;
    }
    if(p.z<.84 && p.y>.77 && p.y<.813 && kind!=2 && !quilt_mesh) ao*=.65+.35*smoothstep(.770,.795,p.y);
    if (p.z<.065) ao*=1.-.44*smoothstep(.66,.93,abs(p.x));
    skylight*=1.-.26*atmosphere.y+.16*atmosphere.z;
    vec3 fill=vec3(.088,.101,.132)+vec3(.156,.265,.412)*skylight;
    vec3 amber=vec3(1.,.697,.388);
    float stripe=abs(p.x+.64*travel_light.y+.38*p.z-.19*p.y);
    float light_window=exp(-stripe*stripe*3.6)*travel_light.x;
    vec3 sweep=vec3(1.,.57,.24)*light_window*.71+vec3(.17,.24,.31)*travel_light.w;
    // The moving band follows the actual tram, fading behind the curtains.
    float cast=p.x+encounter.x*1.39+.24*p.z-.17*p.y;
    sweep+=cabin_light.x*vec3(.26,.177,.068)*exp(-cast*cast*1.71);
    sweep+=vec3(.068,.112,.147)*travel_light.x*(.31+.69*atmosphere.w)*exp(-stripe*stripe*.76);
    sweep*=sky_visibility*(1.-.93*draw)*(.35+.65*max(dot(n,normalize(vec3(.12,.42,-1.))),0.));
    // Warm dome, translucent landing light, bounced lamp light and wipes
    // of light moving across the walls and sleeper linen.
    vec3 overhead=vec3(0.,2.19,1.59)-p;
    float down=max(.0,dot(n,normalize(overhead)));
    float dome=room.x*(.136+.64*down/(.57+.36*dot(overhead,overhead)));
    dome*=.79+.21*smoothstep(0.,.52,2.31-p.y);
    float slit=1.-smoothstep(.04,.59,abs(p.x+.24+.16*(p.z-2.)));
    float corridor=(.032+room.y*.58*slit)*smoothstep(1.36,3.24,p.z);
    float side=max(abs(p.x)-1.157,0.);
    ao*=1.-.33*smoothstep(.09,.26,side)*smoothstep(.026,.32,p.z);
    if(kind!=23 && p.y<.23)ao*=.52+.48*smoothstep(0.,.23,p.y);
    if(p.z>2.6 && p.y<.918 && p.x>.64)ao*=1.-.61*room.z*patch(p.xz-vec2(.99,2.78),vec2(.13,.165),.048);
    if(p.z>1.9 && p.y>2.06)ao*=.97-.38*smoothstep(2.80,3.19,p.z);
    if(p.z>.8 && p.x>.5 && p.y<.77)ao*=.66+.34*smoothstep(.39,.61,p.y);
    vec3 secondary=vec3(1.,.774,.537)*dome+vec3(.85,.611,.286)*corridor;
    secondary+=vec3(.14,.087,.048)*power*min(1.,p.z*.64)*(.3+.7*max(0.,n.y));
    vec3 rgb=(color*(fill+amber*(illum+power*.052)+sweep+secondary)+sweep*metal*.27)*ao;
    rgb+=metal*secondary*.125+vec3(1.,.75,.47)*pow(max(0.,dot(n,normalize(eye+normalize(overhead)))),smoothness)*dome*gloss*.71;
    rgb+=vec3(.10,.167,.24)*edge*skylight*(.49+metal);
    rgb+=amber*(key_visibility*power*gloss*pow(shine,smoothness)*.61/(.52+2.6*d*d))*ao;
    // lacquer and metal reflect the blue glass
    vec3 r=reflect(-eye,n);
    vec2 reflected=p.xy+r.xy*max(0.,-p.z/min(-.01,r.z));
    float sky=patch(reflected-vec2(0,1.31),vec2(.74,.36),.14)*step(r.z,0.)*(1.-draw);
    rgb+=vec3(.106,.206,.26)*sky*gloss*sky_visibility*(.58+edge*1.55);
    rgb+=metal*paint*(.03+.18*abs(n.y)+.23*edge)*(.54+.46*power);
    if(kind==2 && n.y>.85){
        // The varnish reflects a dim silhouette of the objects resting on it.
        // Trace only to the height of each object and soften along the grain.
        vec2 path=r.xz/max(.16,r.y);
        float slope=wood.b-.5;
        vec2 scuff=vec2(.026*(grain-.5),.12*slope);
        path.y+=slope*.20;
        vec2 cup=p.xz+path*.058+scuff-vec2(-.285,.457);
        vec2 base=p.xz+path*.091+scuff-vec2(.303,.297);
        float shadow=patch(base,vec2(.177,.115),.077)*(1.-room.z);
        float enamel=1.-smoothstep(.027,.085,length(cup*vec2(1.,.61)));
        float glaze=.16+1.14*wood.g+.22*slope;
        float brass=patch(base-vec2(.11,.057),vec2(.092,.098),.09)*dial*(1.-room.z);
        float gleam=patch(p.xz+path*.53+scuff-vec2(-.535,.303),vec2(.034,.091),.178);
        rgb*=1.-shadow*.27;
        rgb+=glaze*ao*optics.x*(amber*(.148*enamel*power+.072*brass+.21*gleam*power*key_visibility)+sky*vec3(.021,.04,.064));
        vec2 spec=p.xz+path*.55+scuff-vec2(-.535,.337);
        spec*=vec2(3.9,1.73);
        float rounded=1./(1.+dot(spec,spec));
        float stripe_glow=exp(-abs(p.x+.54+.32*(p.z-.3))*12.);
        float varnish=glaze*glaze*(.53+.69*edge);
        rgb+=amber*power*varnish*(.29*rounded+.157*stripe_glow)*ao*key_visibility;
        rgb+=varnish*(.43*sweep+sky*sky_visibility*vec3(.014,.027,.049))*ao;
        rgb+=vec3(.18,.115,.064)*smoothstep(.61,.97,edge)*power*grain*ao;
    }
    if(kind==10 || metal>.5){
        float ambient=(1.-draw)*(1.-travel_light.z)*exp(-.52*max(.0,p.z));
        rgb+=carriage_highlights(r,n,l,paint,power,ambient,metal)*optics.x;
        if(kind==10) {
            // Warm bounce from the table. Glaze darkens into the foot ring.
            float wrap=clamp(.54+.46*dot(n,l),0.,1.);
            rgb+=paint*amber*power*(.22*wrap*wrap+.078*max(0.,-n.y));
            rgb+=vec3(.09,.128,.162)*smoothstep(.69,.98,abs(n.x))*ambient;
            // Narrow vertical highlights reflected in the curved glaze.
            float lip=smoothstep(.883,.898,p.y);
            float glaze_band=1.-smoothstep(.025,.145,abs(r.x+.69));
            float slit_light=smoothstep(.79,.99,-r.x);
            rgb+=vec3(.36,.22,.124)*glaze_band*power*(.62+.38*lip);
            rgb+=vec3(.118,.224,.28)*ambient*slit_light*(.38+.62*edge);
            rgb+=sweep*(.07+.48*lip+.26*slit_light);
            rgb*=.51+.49*smoothstep(.78,.831,p.y);
        }
        if(metal>.5){
            float rim=1.-smoothstep(.04,.16,abs(r.y+.04));
            float glint=1.-smoothstep(.02,.12,abs(r.x-.77));
            rgb*=.71+.29*smoothstep(-.3,.2,r.y);
            rgb+=gloss*(amber*rim*power*.32+glint*vec3(.13,.21,.31)*ambient);
            rgb+=sweep*gloss*(.06+.86*rim+.58*glint);
        }
    }
    if(ultra && (kind==2 || metal>.5 || kind==10 || kind==9)){
        // Directional highlights track the same skyline as the window. Rough
        // varnish spreads the bank lights more widely than glazed ceramic.
        float visibility=sky*sky_visibility*ao*optics.x*(1.-travel_light.z);
        if(outside_state.x>.001 && visibility>.001){
            float u=outside_state.y+.228*r.x/max(.14,-r.z);
            float v=clamp(.911-abs(r.y)*.93,.12,.911);
            float softness=kind==2?3.7+1.6*(1.-wood.g):2.16;
            vec4 glow=textureLod(reflected_bank,vec2(u,v),softness);
            rgb+=visibility*outside_state.x*glow.rgb*glow.a*gloss*(.37+edge*.92);
        }
        float beacon=exp(-abs(r.x+.59*travel_light.y)*13.)*outside_state.z;
        float fleck=.34*wear.r+.78*wear.g;
        rgb+=visibility*amber*beacon*(.52+fleck)*gloss;
        rgb+=ao*optics.x*fleck*((.21*power*front+.61*pow(shine,12.)*power)*amber+sweep);
        if(kind==2){
            float cup_foot=length(p.xz-vec2(-.285,.457));
            rgb*=1.-.32*(1.-smoothstep(.037,.085,cup_foot));
            rgb+=amber*power*ao*key_visibility*wear.r*(.075+.61*edge);
        }
        if(kind==10 || metal>.5)rgb+=amber*power*ao*max(.0,-n.y)*.087;
    }
    if(kind==11)rgb=rgb*.56+vec3(.077,.045,.018)*power+sweep*.16;
    if(kind==12) {
        float v=clamp((p.y-1.281)*6.41,0.,1.);
        float pleat=.924+.109*cos(UV.x*301.59);
        float fibre=texture(detail,UV*vec2(2.4,.58)).b;
        float inner=1.-smoothstep(.04,.62,abs(v-.31));
        vec3 fabric=paint*vec3(1.09,.89,.59)*(.94-.53*v+.24*fibre)*pleat;
        fabric*=.75+.25*smoothstep(.0,.13,min(v,1.-v));
        fabric+=vec3(.32,.22,.12)*inner*pleat;
        rgb=mix(rgb,fabric,power);
    }
    if(kind==13) rgb+=power*paint;
    if(kind==14) rgb+=dial*paint;
    if(kind==15) {
        rgb+=dial*color*vec3(1.19,1.,.76);
        float dial_sheen=1.-smoothstep(.016,.18,abs(UV.x+.18*UV.y+.6*r.x-.39));
        rgb+=vec3(.134,.153,.16)*dial_sheen*optics.x*(.37+.63*power);
    }
    if(kind==19){
        float sheen=1.-smoothstep(.05,.83,abs(UV.x+.31*UV.y+.87*r.x));
        rgb+=color*(amber*power*(.039+.208*sheen)+sweep*.48);
        rgb+=color*vec3(.034,.069,.094)*smoothstep(.61,1.,UV.x)*skylight;
    }
    if(kind==16)rgb+=color*(.11+.13*power);
    if(kind==10)rgb+=paint*power*vec3(.12,.082,.048);
    if(kind==26)rgb=mix(rgb,paint*.88,room.x);
    if(kind==27)rgb+=paint*.125;
    if(kind==28){
        float mist=texture(detail,p.xy*vec2(3.,1.)).g;
        float rib=.93+.07*cos(p.x*394.);
        float dlight=smoothstep(.07,.44,abs(p.x));
        rgb=rgb*.32+paint*(.214+.11*mist)*rib*(.67+.33*dlight);
    }
    if(kind==29)rgb=paint*.74;
    if(kind==30){
        vec2 uv=vec2(fract(UV.x*.23-optics.z),UV.y*.38+.36);
        rgb=texture(print_map,uv).rgb*vec3(.55,.67,.74)+paint*.29;
    }
    if(p.z>3.23 && kind!=30)rgb+=color*.31*vec3(.95,.76,.48)*(1.-.22*cos(5.*p.x));
    if(kind==32)rgb+=color*.27;
    ALBEDO=rgb;
    }
}
