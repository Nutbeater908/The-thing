shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
uniform vec4 tint : source_color;
void fragment() {
    vec3 n = normalize(NORMAL);
    float rim = pow(1.0 - abs(dot(n, VIEW)), 2.6);
    float sky = 0.5 + 0.5 * n.y;
    float glint = pow(max(dot(n,normalize(vec3(-0.5,0.65,0.8))),0.0),12.0);
    float key = max(dot(n,normalize(vec3(-0.45,0.72,0.6))),0.0);
    ALBEDO = tint.rgb * (0.19 + 0.24*sky + 0.66*key + 0.25*rim) + vec3(0.17*glint);
}
