shader_type canvas_item;
render_mode unshaded;
void fragment() {
    float tint=smoothstep(.03,.19,COLOR.g-COLOR.r);
    COLOR.rgb=mix(COLOR.rgb,vec3(COLOR.g)*vec3(.95,.99,1.0),tint);
}
