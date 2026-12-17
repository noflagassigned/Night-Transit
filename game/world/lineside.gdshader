shader_type spatial;
render_mode unshaded,fog_disabled,cull_disabled;
uniform bool train;
uniform sampler2D livery : filter_linear_mipmap,repeat_enable;
uniform float transit;
uniform float traffic;
void fragment(){
    if(train) {
        vec2 st=vec2(UV.x*4.,UV.y);
        vec3 car=texture(livery,st).rgb;
        if(fract(st.x)<.018)car*=.20;
        ALBEDO=car*.86;
    } else {
        // Concrete viaduct, steel expansion joints and running lights.
        vec2 p=vec2(UV.x+transit,UV.y);
        vec3 surf=vec3(.038,.081,.112);
        float pier=fract(p.x*16.);
        if(p.y>.28) {
            surf=vec3(.019,.046,.072)+vec3(.013,.021,.027)*step(.85,pier);
            surf+=vec3(.032,.048,.056)*(1.-smoothstep(.3,.37,p.y));
            if(p.y<.314||abs(p.y-.425)<.009) surf+=vec3(.041,.06,.064);
            if(p.y>.46) surf*=.52;
        } else {
            float lamp_u=fract(p.x*6.);
            if(p.y<.038) surf=vec3(.083,.138,.181);
            for(int i=0;i<2;i++) {
                float u=fract(p.x+float(i)*.23+traffic*(i==0?1.:-.6));
                float seed=fract(sin(floor(u*9.)+143.)*103.17);
                vec2 q=vec2(fract(u*9.)-.5*seed-.19,p.y-.10-float(i)*.108);
                float body=step(abs(q.x),.103)*step(abs(q.y),.049);
                float lamp=1.-smoothstep(.005,.029,length(vec2(q.x+(i==0?.085:-.085),q.y*.57)));
                surf=mix(surf,vec3(.021,.045,.063),body)+lamp*(i==0?vec3(.86,.68,.47):vec3(.76,.23,.13));
                if(body>.5 && abs(q.y+.028)<.009 && abs(q.x)<.049)surf+=vec3(.063,.091,.108);
            }
            surf+=vec3(.64,.38,.18)*exp(-100.*abs(lamp_u-.5));
        }
        ALBEDO=surf;
    }
}
