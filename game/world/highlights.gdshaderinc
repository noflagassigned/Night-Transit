// A broad rectangular window and a narrow warm source. Surface curvature
// and eye direction determine the highlights, without a second scene render.
vec3 carriage_highlights(vec3 r,vec3 n,vec3 to_lamp,vec3 paint_color,float lamp_power,float sky_power,float metal){
    float warm=max(0.,1.-abs(r.x-to_lamp.x)*1.82-abs(r.z-to_lamp.z)*.48);
    float cool=smoothstep(.12,.94,-r.z)*(1.-smoothstep(.22,.78,abs(r.y)));
    float bars=1.-.78*smoothstep(.09,.16,abs(r.x+.41));
    float upright=1.-abs(n.y);
    vec3 finish=mix(vec3(1.),.25+.75*paint_color,metal);
    vec3 reflection=vec3(1.,.71,.39)*lamp_power*warm*warm*(.22+.41*metal);
    reflection+=vec3(.32,.56,.76)*sky_power*cool*(.19+.44*bars);
    reflection+=vec3(.066,.084,.099)*metal*smoothstep(-.46,.26,r.y);
    return finish*reflection*(.41+.59*upright);
}
