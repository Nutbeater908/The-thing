shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_test_disabled, depth_draw_never, fog_disabled;
uniform vec3 tint : source_color;
void fragment(){
    float edge=pow(1.-abs(dot(normalize(NORMAL),VIEW)),2.);
    ALBEDO=mix(tint,vec3(.83,.97,1.),.04+.87*edge);
    ALPHA=.26+.57*edge;
}
