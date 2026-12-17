shader_type spatial;
render_mode unshaded,fog_disabled;
global uniform vec4 outside_state;
global uniform vec4 service;
global uniform vec4 atmosphere;
uniform float seed;
uniform vec2 units;
uniform float haze;
uniform float industrial;
uniform sampler2D rooms : filter_linear_mipmap,repeat_disable;
uniform sampler2D sills : filter_linear_mipmap,repeat_disable;
varying float side;
varying vec3 world_pos;
void vertex(){
    side=abs(NORMAL.x);
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float rand(vec2 id) {
    vec3 v=fract(id.xyx*vec3(.103,.107,.137)+seed);
    v+=dot(v,v.yxz+13.9);
    return fract((v.x+v.y)*v.z);
}
void fragment(){
    vec2 p=UV*vec2(mix(units.x,2.,side),units.y);
    vec2 st=fract(p), cell=floor(p);
    float key=rand(cell+side*17.);
    float style=fract(seed*1.777);
    float ledge=step(.86,st.y);
    vec3 facade=mix(vec3(.049,.085,.127),vec3(.122,.144,.161),style);
    facade*=1.-.39*side-.21*ledge-.32*(1.-smoothstep(.0,.15,st.y));
    facade+=.024*step(.945,st.y);
    facade*=.82+.18*smoothstep(.01,.17,st.x);
    vec2 opening=vec2(.249+style*.112,.278);
    opening=mix(opening,vec2(.407,.16),industrial);
    vec2 offset=st-vec2(.5,.465-.104*industrial);
    vec2 q=abs(offset)-opening;
    float edge=max(q.x,q.y);
    float bay=1.-smoothstep(-.015,.015,edge);
    facade*=.63+.37*smoothstep(.0,.043,edge);
    // Fixed window frame, a near sill and the illuminated wall behind it.
    vec3 ray=normalize(world_pos-CAMERA_POSITION_WORLD);
    vec2 index=floor(fract(key*vec2(81.745,33.231))*8.);
    vec2 glance=vec2(mix(ray.x,-ray.z,side),-ray.y);
    vec2 frame=vec2(.5)+offset*.41/opening;
    vec2 gx=dFdx(frame)*.125, gy=dFdy(frame)*.125;
    vec2 back=(index+clamp(frame+glance*.33,vec2(.06),vec2(.94)))*.125;
    vec2 front=(index+clamp(frame+glance*.058,vec2(.05),vec2(.95)))*.125;
    vec3 inside=textureGrad(rooms,back,gx,gy).rgb;
    float shade=textureGrad(sills,front,gx,gy).r;
    inside*=1.-shade*(1.-.65*industrial);
    inside*=.85+.23*fract(key*67.8);
    float threshold=.605+.11*industrial;
    float cycle=fract(service.w*(12.+floor(36.*style))+rand(cell+90.));
    float wake=smoothstep(.031,.046,cycle)*(1.-smoothstep(.48,.501,cycle));
    float lit=(key>threshold-.085 && key<threshold+.085?wake:step(threshold,key))*(.97-.32*side);
    // A few rooms spill lamplight on the adjacent concrete. The projecting
    // balcony in front of these bays obscures it at oblique angles.
    float spill=exp(-10.*max(.0,edge))*lit*(.14+.54*max(0.,offset.y));
    facade+=inside*spill;
    float pipe=1.-smoothstep(.011,.026,abs(st.x-.037));
    facade*=1.-.54*pipe;
    // Rain-darkened masonry, flashing, balcony drains and repeating sash shadows.
    vec2 courses=p*vec2(7.,17.);
    courses.x+=mod(floor(courses.y),2.)*.5;
    vec2 joint=abs(fract(courses)-.5);
    float mortar=smoothstep(.36,.5,max(joint.x,joint.y));
    float detail=1.-smoothstep(.21,.68,fwidth(courses.y));
    facade*=1.-detail*mortar*.23;
    facade+=vec3(.026,.05,.064)*(1.-smoothstep(.003,.016,abs(st.x-.024)));
    facade*=1.-.19*smoothstep(.72,.76,st.y)*smoothstep(.19,.0+1.,fract(st.x*17.+key));
    float curtain=step(offset.y,-.33+fract(key*13.)*.33);
    inside*=.98-.60*curtain;
    inside*=.40+.6*smoothstep(-opening.x,-opening.x+.021+.15*fract(key*77.),offset.x);
    // A small number of occupied flats have a blue television glow.
    float tv=smoothstep(.87,.95,rand(cell+30.))*lit*(1.-industrial);
    inside=mix(inside,inside*vec3(.48,.83,1.)+vec3(.02,.08,.15)*(.7+.3*sin(outside_state.w+key*36.)),tv);
    vec3 window=mix(vec3(.016,.04,.068),inside,lit);
    window+=vec3(.047,.084,.104)*(.7-.62*st.y);
    float bar=abs(offset.x+.11*(style-.5));
    if(industrial>.5) bar=abs(fract(3.*(offset.x+.5))-.5)*.33;
    window*=.17+.83*smoothstep(.010,.025,bar);
    window*=.34+.66*smoothstep(.012,.022,abs(offset.y+.118));
    vec3 col=mix(facade,window,bay);
    if(style>.46 && industrial<.5 && side<.5){
        float glass=smoothstep(.59,.68,st.y)*(1.-smoothstep(.73,.86,st.y));
        col*=1.-glass*.26;
        col*=1.-.37*smoothstep(.05,.13,abs(st.x-.5))*(1.-smoothstep(.0,.24,st.y));
    }
    if(UV.y<.017)col=vec3(.073,.123,.168);
    ALBEDO=mix(col,vec3(.092,.17,.234),haze*(.82+.61*smoothstep(.72,1.,UV.y))+.33*atmosphere.x);
}
