shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, fog_disabled;
// Main components are neutral until the simulation records an injury or hit.
uniform vec3 tone : source_color = vec3(.45,.61,.65);
uniform float opacity = .83;
uniform bool hot = false;
uniform bool failed = false;
void fragment(){
    vec3 n=normalize(NORMAL);
    float edge=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.3);
    float fill=clamp(dot(n,normalize(vec3(-.45,.78,.55))),0.,1.);
    vec3 lit=tone*(.48+.58*fill)+vec3(.23,.32,.33)*edge*(failed?.25:1.);
    if(hot){lit+=tone*.15+vec3(.42,.56,.62)*(.09+.9*edge);}
    ALBEDO=lit;
    ALPHA=hot?max(opacity,.91):opacity;
}
