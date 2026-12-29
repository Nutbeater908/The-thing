shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, fog_disabled;
uniform bool shell=true;
uniform bool focused=false;
void fragment(){
    vec3 n=normalize(NORMAL);
    float edge=pow(1.-abs(dot(n,VIEW)),3.1);
    ALBEDO=mix(vec3(.035,.06,.07),vec3(.60,.83,.86),edge);
    ALPHA=shell?(.035+.20*edge):(.39+.15*edge);
    if(focused){ALBEDO=vec3(.54,.76,.8);ALPHA=.50+.3*edge;}
}
