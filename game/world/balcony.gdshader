shader_type spatial;
render_mode unshaded,fog_disabled;
global uniform vec4 outside_state;
varying vec3 surface;
varying flat float vent;
void vertex(){
    vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    float level=INSTANCE_CUSTOM.r;
    vent=INSTANCE_CUSTOM.g;
    surface=vec3(.043,.089,.139)*(.37+.73*level+.37*n.y);
    surface+=vec3(.132,.182,.213)*max(0.,n.y)*level;
    surface+=vec3(.096,.061,.04)*level*max(0.,-n.y);
}
void fragment(){
    float edge=1.-smoothstep(.0,.056,min(UV.y,1.-UV.y));
    ALBEDO=surface*(.79+.27*edge);
    if(vent>.5){
        vec2 pt=UV-.5;
        float r=length(pt);
        float blades=sin(5.*atan(pt.y,pt.x)+r*6.+outside_state.w);
        float disk=(1.-smoothstep(.385,.46,r))*(.32+.68*smoothstep(.08,.14,r));
        ALBEDO*=1.-disk*(.65+.20*blades);
    }
}
