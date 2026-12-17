shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D city : filter_linear_mipmap,repeat_enable;
uniform sampler2D outskirts : filter_linear_mipmap,repeat_enable;
uniform sampler2D valley : filter_linear_mipmap,repeat_enable;
uniform sampler2D pines : filter_linear_mipmap,repeat_enable;
uniform sampler2D waterfront : filter_linear_mipmap,repeat_enable;
uniform sampler2D sky_map : filter_linear_mipmap,repeat_enable;
uniform sampler2D alpine : filter_linear_mipmap,repeat_enable;
uniform sampler2D harbour : filter_linear_mipmap,repeat_enable;
uniform sampler2D waves : filter_linear_mipmap,repeat_enable;
uniform sampler2D bank : filter_linear_mipmap,repeat_enable;
uniform sampler2D span_map : filter_linear_mipmap,repeat_disable;
uniform sampler2D living : filter_linear_mipmap,repeat_enable;
uniform float run_m;
uniform sampler2D vapour : filter_linear_mipmap,repeat_enable;
global uniform vec4 atmosphere; // mist, cover, falling snow, asphalt wetness
global uniform vec4 service; // tram paint, keel, aircraft altitude, hour phase
global uniform vec4 encounter; // vehicle centres in view slopes
uniform float metre;
uniform bool ultra=false;
uniform float tide;
uniform bool economy=false;
uniform float station_phase;
uniform float tree_phase;
uniform float offset;
uniform float scale;
uniform float span=1.;
uniform float illumination;
uniform vec4 travel; // plate A, plate B, blend, panorama phase
varying vec3 pos;
void vertex() {
    // Trim each distant quad to the view through the actual glazing. These
    // cutout materials use discard, so shading hidden pixels can be costly.
    // Preserve the original projection at the new vertices, including the
    // fourfold span of the observation lounge. Allow a small frame margin.
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 eye=CAMERA_POSITION_WORLD;
    vec2 extent=span>1.?vec2(3.94,.82):vec2(.94,.53);
    vec2 centre=vec2(0.,span>1.?1.342:1.306);
    float projection=(eye.z-pos.z)/max(.01,eye.z+.036);
    vec2 sight=eye.xy+(centre-eye.xy)*projection;
    vec2 cropped=clamp(pos.xy,sight-extent*projection,sight+extent*projection);
    vec2 delta=(cropped-pos.xy)/vec2(span,1.);
    VERTEX.xy+=delta;
    UV+=delta*vec2(.2,-.5)/(-pos.z);
    pos.xy=cropped;
}
// The sky uses direction alone. The water, shore and trees each have a
// different speed, leaving the reflection beneath the moon as we move.
vec3 night_sky(vec2 ray,float region){
    // Each vista frames the moon differently. Let the disc recede into
    // cloud before the other appears, even in an oblique crossfade.
    vec2 uv=vec2(.5+ray.x*.25,clamp((.72-ray.y)/.75,.002,.998));
    vec3 heavens=texture(sky_map,uv).rgb;
    float moon_d=length((uv-vec2(.577,.5534))*vec2(4.,.75));
    if(atmosphere.y>.025){
        // Two independently moving banks. Keep the silver edge attached
        // to the same field as the density during the full crossing.
        vec2 flow=vec2(.23*ray.x+service.w*11.,.56-.61*ray.y);
        vec3 cloud=textureLod(vapour,flow,.14).rgb;
        float higher=economy?.5:textureLod(vapour,flow*vec2(1.7,1.2)-vec2(service.w*9.7,.29),1.).b;
        float amount=smoothstep(.02,.86,cloud.r+.32*higher+.47*atmosphere.y-.38);
        vec3 tint=vec3(.052,.096,.158)+vec3(.064,.106,.146)*(1.-cloud.r);
        tint+=vec3(.23,.31,.42)*exp(-moon_d*6.)*(.39+.82*cloud.g)*(1.-.7*amount);
        heavens=mix(heavens,tint,amount*atmosphere.y*.97);
    }
    if(!economy && abs(ray.x+encounter.w)<.065){
        vec2 jet=ray-vec2(-encounter.w,service.z+.029*ray.x);
        float altitude=length(jet*vec2(.78,1.));
        float beacon=.46+.28*cos(service.w*6.283185*1220.);
        heavens+=vec3(.84,.54,.26)*exp(-altitude*244.)*beacon*(1.-atmosphere.y);
        heavens+=vec3(.19,.27,.36)*exp(-length(jet-vec2(.009,.002))*311.)*(1.-atmosphere.y);
    }
    if(travel.x!=travel.y && travel.z>-.6 && travel.z<1.6){
        float progress=region==travel.x?travel.z:1.-travel.z;
        float cloud=smoothstep(.05,.50,progress);
        float limb=length((uv-vec2(.577,.5534))*vec2(4.,.75));
        float veil=cloud*(1.-smoothstep(.045,.18,limb));
        return mix(heavens,textureLod(sky_map,uv,7.).rgb*.76,veil);
    }
    return heavens;
}
vec3 coast(vec2 ray,vec2 plane){
    vec2 uv=vec2(plane.x,(plane.y-352.)/512.);
    float depth=max(0.,plane.y-606.);
    if(depth<=0.){
        vec4 headland=texture(harbour,vec2(uv.x,clamp(uv.y,.003,.997)));
        return mix(night_sky(ray+vec2(0.,.112),6.),headland.rgb,headland.a);
    }
    float near_water=smoothstep(0.,295.,depth);
    vec2 p=vec2(plane.x*6.+tide,log(1.+depth*.014)*1.7-tide);
    vec3 slope=texture(waves,p).rgb-.5;
    if(!economy)slope+=.41*(texture(waves,p*vec2(2.,1.5)+vec2(-tide*4.,tide*3.)).bgr-.5);
    float rough=.0013+near_water*.022;
    float shimmer=clamp(1.+slope.y*1.9,.19,1.75);
    // Sample finite footprint radiance, avoiding LOD spikes on sharp crests.
    vec2 water_uv=vec2(uv.x+slope.x*rough,min(.991,uv.y-.14*near_water));
    vec3 water=textureLod(harbour,water_uv,economy?1.35:.62).rgb;
    float column=abs(ray.x-.308+slope.x*(.071+near_water*.48));
    float stripe=1.-smoothstep(.003,.10+.19*near_water,column);
    float sparkle=smoothstep(-.31,.33,slope.y+.24*slope.z);
    water*=mix(1.,shimmer,.88);
    water+=vec3(.67,.80,.92)*stripe*(.16+sparkle*.85)*exp(-depth*.0028);
    water+=vec3(.026,.047,.067)*slope.y;
    return water*(1.-.56*smoothstep(180.,605.,depth));
}
// A 4.3 km distant bank, a 2.18 km suspension bridge and the ferry are
// projected independently. Mirror the same sightline for each water plane.
vec4 crossing_bridge(float u,float height,float mip){
    float v=(376.-height*876.)/512.;
    vec4 bridge=textureLod(span_map,vec2(u,clamp(v,.005,.74)),mip);
    bridge.a*=smoothstep(.0,.04,min(u,1.-u))*step(0.,v)*step(v,.74);
    return bridge;
}
vec4 packet(float u,float height,float mip){
    float v=(501.-height*1250.)/512.;
    vec4 ferry=textureLod(span_map,vec2(.25*clamp(u,.0,1.),clamp(v,.76,.992)),mip);
    ferry.a*=step(0.,u)*step(u,1.)*step(.76,v)*step(v,.992);
    return ferry;
}
vec3 river(vec2 ray){
    float dx=metre-1070.;
    float far_u=.5+dx/4300.+ray.x*.228;
    float bridge_u=.5+dx/2180.+ray.x*.34;
    float boat_u=.5+(ray.x+dx*.0062)*2.55;
    float h=ray.y+.046;
    float under=max(-h,0.);
    vec3 air=vec3(.071,.135,.221)*exp(-abs(h)*4.2);
    vec2 drift=vec2(far_u*7.+tide,log(1.+under*11.)*1.81-tide);
    vec3 slope=vec3(0.);
    if(under>0.){
        slope=textureLod(waves,drift,.43).rgb-.5;
        if(!economy)slope+=.43*(textureLod(waves,drift*vec2(2.3,2.1)+vec2(-4.,3.)*tide,.88).bgr-.5);
        if(ultra)slope+=.22*(textureLod(waves,drift*vec2(3.5,1.8)+vec2(3.,-4.)*tide,1.55).grb-.5);
    }
    float gloss=clamp(.83+slope.y*1.37+slope.z*.56,.15,1.85);
    float radius=.001+min(.39,under)*.058;
    float wobble=slope.x*radius;
    float y=abs(h)+slope.z*radius*1.36;
    vec2 bank_uv=vec2(far_u+wobble,clamp((535.-y*863.)/576.,.006,.94));
    vec4 far=textureLod(bank,bank_uv,h<0.?1.52:.26);
    vec3 sky=night_sky(ray+vec2(.046,.033),9.);
    vec3 col=mix(sky+air,far.rgb*vec3(.89,.97,1.07)+.59*air,far.a);
    if(h<0.){
        vec3 glow=textureLod(bank,vec2(far_u+wobble,.912),2.39).rgb;
        vec3 water=far.rgb*far.a*.43+glow*vec3(.91,.86,.82)*exp(-5.5*under);
        col=vec3(.013,.04,.073)+water*gloss+.17*air;
        float silver=exp(-abs(ray.x-.261+slope.x*.23)*15.-5.*under);
        col+=vec3(.25,.39,.52)*silver*gloss;
    }
    // Traffic lights cross the deck in both directions. Highlights continue
    // down through the rippled reflection with the same longitudinal phase.
    float pier=ray.y+.085;
    float height=abs(pier);
    float u=bridge_u;
    if(pier<0.){
        u+=1.64*wobble;
        height+=radius*(slope.z+2.*slope.y);
    }
    vec4 iron=crossing_bridge(u,height,pier<0.?1.06:.32);
    vec3 steel=iron.rgb+.19*air;
    if(pier<0.){
        steel*=.58*gloss;
        iron.a*=.58*(1.-smoothstep(.03,.30,-pier));
    }
    col=mix(col,steel,iron.a);
    float lane=abs(fract(u*59.-tide*11.)-.5);
    float tail=abs(fract(u*73.+tide*7.4)-.5);
    vec3 lamps=vec3(1.,.8,.45)*exp(-lane*19.)+vec3(.85,.18,.062)*exp(-tail*22.);
    col+=lamps*exp(-abs(height-.133)*294.)*(pier<0.?.59*gloss:1.);
    float keel=ray.y+.182;
    if(boat_u>-.09 && boat_u<1.92 && keel<.104){
        float z=keel>=0.?boat_u:boat_u+7.*wobble;
        vec4 ferry=packet(z,abs(keel)+(keel<0.?radius*slope.z*1.3:0.),keel<0.?1.46:.34);
        vec3 hull=ferry.rgb+.099*air;
        if(keel<0.)hull*=.57*gloss;
        col=mix(col,hull,ferry.a);
        float wake=abs(abs(keel+.012*slope.x)-max(0.,boat_u-.47)*.022);
        col+=vec3(.12,.23,.285)*exp(-wake*115.)*smoothstep(.5,1.1,boat_u)*(1.-smoothstep(1.,1.86,boat_u))*gloss;
    }
    if(ultra && h>0.){
        float line=length(ray-vec2(1.66-.0016*metre,.274+.028*cos(metre*.003)));
        col+=vec3(.8,.50,.28)*(.57+.29*cos(39.*tide))*exp(-line*332.);
    }
    return col*(1.-.45*smoothstep(.15,.53,under));
}
// Repeating ground motion is separate from the vehicle schedules.
vec4 cutout(float x,float h,float start,float width,float lod){
    vec2 pixel=vec2(start+clamp(x,0.,1.)*width,1536.+234.-h*width);
    vec4 art=textureLod(living,pixel/vec2(4096.,2048.),lod);
    art.a*=step(0.,x)*step(x,1.)*step(1541.,pixel.y)*step(pixel.y,1780.);
    return art;
}
vec3 window_run(vec2 ray,float region){
    bool sea=region==11.;
    bool tram=region==12.;
    float u=.37+ray.x*.225+run_m/(sea?3600.:(tram?1800.:1200.));
    float h=ray.y+(sea?.046:.107);
    float depth=max(0.,-h);
    float floor_y=sea?399.:455.;
    float row=(region-10.)*512.;
    vec2 ripple=vec2(0.);
    float shine=1.;
    if(h<0.){
        vec2 phase=vec2(u*8.,log(1.+depth*11.)*1.42);
        if(sea)phase+=vec2(tide,-tide);
        vec3 wave=textureLod(waves,phase,.72).rgb-.5;
        if(!economy)wave+=.46*(textureLod(waves,phase*vec2(3.,2.),1.1).bgr-.5);
        shine=clamp(.83+wave.g*1.66+wave.b,.16,1.81);
        ripple=wave.rb*(.004+.043*depth)*(sea?1.:.28+.36*atmosphere.w);
    }
    float y=clamp(floor_y-(abs(h)+ripple.y)*922.,4.,504.);
    vec4 shore=textureLod(living,vec2(u+ripple.x,(row+y)/2048.),h<0.?1.54:.26);
    shore.a*=smoothstep(4.,15.,y);
    vec3 fog=vec3(.068,.134,.219)*exp(-abs(h)*4.);
    vec3 sky=night_sky(ray,region)+fog;
    vec3 col=mix(sky,shore.rgb+fog*.37,shore.a);
    if(h<0.){
        vec3 lamps=textureLod(living,vec2(u+ripple.x,(row+floor_y-17.)/2048.),2.9).rgb;
        col=vec3(.012,.031,.061)+(.45*shore.rgb*shore.a+lamps*exp(-depth*7.1))*shine;
        if(sea){
            col+=vec3(.29,.44,.61)*shine*exp(-abs(ray.x-.308+ripple.x*12.)*14.-depth*4.)*(1.-.87*atmosphere.y);
        }else{
            vec3 asphalt=vec3(.031,.052,.078)*(.84+.18*shine)+.09*lamps;
            asphalt+=atmosphere.z*vec3(.14,.18,.21)*(.8+.24*shine);
            col=mix(asphalt,col,.08+.77*atmosphere.w);
        }
    }
    if(sea){
        if(!economy && abs(ray.x+encounter.z)<.29){
            float pier_y=h+.018;
            float q=.5+(ray.x+encounter.z)*2.42;
            vec4 pier=cutout(q+(pier_y<0.?ripple.x:0.),(abs(pier_y)+(pier_y<0.?ripple.y:0.))*2.42,2160.,310.,pier_y<0.?1.47:.42);
            col=mix(col,pier.rgb+fog*.34,pier.a*(pier_y<0.?.34*shine:1.));
        }
        float keel=ray.y+service.y;
        float boat=.5+(ray.x+encounter.y)*2.68;
        if(boat>-.16 && boat<1.8 && abs(keel)<.102){
            vec4 hull=keel<0.?packet(boat+ripple.x*4.,-keel+ripple.y,1.2):packet(boat,keel,.27);
            col=mix(col,hull.rgb*(keel<0.?.55*shine:1.)+fog*.19,hull.a);
            col+=vec3(.08,.15,.21)*shine*exp(-abs(abs(keel)-max(0.,boat-.6)*.017)*182.)*smoothstep(.5,1.,boat)*(1.-smoothstep(1.,1.8,boat));
        }
    } else if(h<.27){
        float ground=h+.042;
        float height=abs(ground)+(ground<0.?ripple.y:0.);
        float wet=ground<0.?1.:0.;
        float place=fract(.5+ray.x*.19+run_m/360.+wet*ripple.x);
        vec4 shelter=cutout((place-.5)*11.+.5,height*1.93,980.,600.,.8+wet);
        vec3 foreground=mix(col,shelter.rgb,shelter.a);
        if(!economy){
            float walk=fract(place+.10+.057*sin(tide*6.283185*.47));
            // In wet weather one umbrella pauses under the awning.
            float sheltering=1.-smoothstep(.22,.58,atmosphere.w);
            float walker=.5+(place-.46)*140.;
            vec4 waiting=cutout(walker,height*12.,1770.,160.,1.4+wet);
            foreground=mix(foreground,waiting.rgb,waiting.a*(1.-sheltering));
            float step_h=.0016*sin(tide*6.283185*55.);
            vec4 person=cutout((walk-.5)*140.+.5,(height+step_h)*12.,1610.,160.,1.6+wet);
            foreground=mix(foreground,person.rgb,person.a);
        }
        if(tram){
            // Separate rail and wire, moving independently of the distant skyline.
            float line=abs(fract(place*6.)-.5);
            float pole=(1.-smoothstep(.001,.0035,line))*step(height,.158);
            foreground=mix(foreground,vec3(.021,.045,.061),pole);
            float car=.5+(ray.x+encounter.x+wet*ripple.x)*1.62;
            if(car>0. && car<1.){
                vec4 streetcar=cutout(car,height*1.62,.0,936.,.38+wet);
                // Change paint on cool steel, retaining incandescent windows.
                float steel=smoothstep(.035,.105,streetcar.g-streetcar.r);
                vec3 enamel=service.x>1.5?vec3(.39,.144,.079):vec3(.12,.247,.413);
                if(service.x>.5)streetcar.rgb=mix(streetcar.rgb,enamel,steel*.85);
                foreground=mix(foreground,streetcar.rgb,streetcar.a);
            }
            foreground=mix(foreground,vec3(.031,.058,.085),1.-smoothstep(.001,.003,abs(height-.008)));
        }
        col=mix(foreground,mix(col,foreground,(.035+.31*atmosphere.w)*shine),wet);
    }
    if(tram)col=mix(col,vec3(.025,.049,.067),1.-smoothstep(.0004,.0017,abs(h-.10)));
    return col*(1.-.54*smoothstep(.15,.53,depth));
}
vec3 horizon(vec2 ray,float region,vec3 homes){
    if(region>=10.)return window_run(ray,region);
    if(region==9.)return river(ray);
    if(region<.5) {
        if(scale<.99)return homes;
        // A slower skyline behind the two closer residential depth layers.
        vec2 distant=vec2(ray.x*.31+offset+.435,clamp((.51-ray.y)*1.58,.003,.997));
        vec4 towers=texture(waterfront,distant);
        vec3 sky=night_sky(ray+vec2(.364,.141),region);
        vec3 air=vec3(.064,.128,.191)*(1.-smoothstep(-.012,.51,ray.y));
        vec3 blocks=towers.rgb*vec3(.63,.73,.91)+air;
        return mix(sky+air,blocks,towers.a*.96);
    }
    vec2 plane=vec2(ray.x*.25+travel.w,(.579-ray.y)*1024.);
    if(region==4.){
        vec4 towers=texture(waterfront,vec2(plane.x,clamp((plane.y-86.)/768.,.003,.997)));
        vec3 backdrop=night_sky(ray+vec2(-.32,.019),region);
        return mix(backdrop+vec3(.038,.061,.087),towers.rgb,towers.a);
    }
    if(region==6.)return coast(ray,plane);
    if(region==7.){
        vec4 peaks=texture(alpine,vec2(plane.x,clamp((plane.y-40.)/720.,.003,.997)));
        vec3 ridge=mix(night_sky(ray+vec2(.04,.018),region),peaks.rgb,peaks.a);
        vec4 row=texture(pines,vec2(ray.x*.25+tree_phase,clamp(.514-ray.y,.003,.992)));
        return mix(ridge,row.rgb*.52,row.a*.95);
    }
    vec2 tc=vec2(ray.x*.25+travel.w,clamp(.579-ray.y,.003,.996)*.25+.25*(region-1.));
    if(region>4.5){
        if(region>7.5)tc.x=station_phase+ray.x*.25;
        vec3 far_bank=texture(valley,tc-vec2(0.,1.)).rgb;
        if(region==5.){
            vec2 near_uv=vec2(ray.x*.25+tree_phase,clamp(.512-ray.y,.002,.99));
            vec4 row=texture(pines,near_uv);
            far_bank=mix(far_bank,row.rgb,row.a);
        }
        return far_bank;
    }
    return texture(outskirts,tc).rgb;
}
void fragment(){
    vec2 uv=(UV-.5)*vec2(1.25*span,2.)*scale+vec2(offset,.579);
    uv.y=clamp(uv.y,.005,.99);
    vec2 dir=(pos.xy-CAMERA_POSITION_WORLD.xy)/(CAMERA_POSITION_WORLD.z-pos.z);
    float k=travel.x==travel.y?0.:smoothstep(0.,1.,travel.z+dir.x*.53);
    vec3 homes=vec3(0.);
    if(scale<.99 && (travel.x==0. || travel.y==0.)){
        vec4 tex=texture(city,uv);
        if(tex.a<.48)discard;
        homes=tex.rgb*illumination;
    }
    // Most frames see only one region. Avoid shading the next panorama
    // until the transition actually reaches this part of the window.
    vec3 col;
    if(k<=0.)col=horizon(dir,travel.x,homes);
    else if(k>=1.)col=horizon(dir,travel.y,homes);
    else col=mix(horizon(dir,travel.x,homes),horizon(dir,travel.y,homes),k);
    if(atmosphere.x>.01){
        vec2 bank_uv=vec2(dir.x*.42+travel.w+17.*service.w,.41-dir.y*1.68);
        float drift=economy?.5:textureLod(vapour,bank_uv,.66).b;
        float height_falloff=exp(-abs(dir.y+.019)*3.35);
        float veil=clamp(atmosphere.x*(.52+.55*drift+.26*height_falloff)*(scale<.99?.49:1.),0.,.92);
        vec3 aerosol=vec3(.101,.168,.218)*(.61+.48*drift+.28*height_falloff);
        col=mix(col,aerosol,veil)+min(col,vec3(.76))*veil*.23;
    }
    ALBEDO=col;
}
