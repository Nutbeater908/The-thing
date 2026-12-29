shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, depth_test_disabled, depth_draw_never;
uniform vec4 tint : source_color;
uniform bool highlight = false;
void fragment() {
    vec3 n = normalize(NORMAL);
    float rim = pow(1.0 - abs(dot(n, VIEW)), 2.3);
    float key = max(0.,dot(n, normalize(vec3(-0.45,0.75,0.56))));
    if (highlight) {
        vec3 edge = tint.rgb.r < 0.1 ? vec3(0.48,0.095,0.045) : vec3(0.23,0.12,0.03);
        ALBEDO = tint.rgb * (0.54 + 0.65 * key) + edge*rim;
        ALPHA = 0.95;
    } else {
        ALBEDO = tint.rgb * (0.48 + 0.56*key + 0.65*rim);
        ALPHA = tint.a * (0.065 + 0.50*rim);
    }
}
