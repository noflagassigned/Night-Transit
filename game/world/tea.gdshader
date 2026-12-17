shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The tea is an open disc, separate from the mug and the pouring stream.
global uniform vec4 travel_light;
global uniform vec4 optics;
uniform float power;
uniform float draw;
varying vec3 p;

void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec2 delta=p.xz-vec2(-.285,.457);
    float depth=length(delta);
    float rim=smoothstep(.040,.046,depth);
    float ripples=sin(410.*depth-TIME*10.)*optics.w;
    vec3 eye=normalize(CAMERA_POSITION_WORLD-p);
    float sky=(1.-draw)*(1.-travel_light.z);
    float stripe=exp(-3.6*pow(abs(p.x+.64*travel_light.y+.38*p.z-.19*p.y),2.));
    float gleam=1.-smoothstep(.03,.45,abs(eye.x+delta.x*13.+.09*ripples));
    vec3 amber=vec3(1.,.54,.24);
    float lamp=power*(.054+.15*rim+.051*gleam*rim);
    vec3 cool=vec3(.052,.107,.152)*sky*(.17+.27*gleam+.05*ripples);
    vec3 tea=vec3(.028,.015,.011)+amber*lamp+cool*optics.x;
    tea+=stripe*sky*travel_light.x*amber*(.17+.12*gleam);
    ALBEDO=tea;
}
