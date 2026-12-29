shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform int weather;
uniform bool proof;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap,repeat_disable;
vec3 diffuse_light(vec3 c,float low,float high) {
    return c*smoothstep(low,high,dot(c,vec3(.299,.587,.114)));
}
void fragment(){
    vec2 p=SCREEN_UV;
    vec3 color=textureLod(frame,p,0.).rgb;
    vec3 near_color=textureLod(frame,p,1.75).rgb;
    vec3 middle=textureLod(frame,p,3.3).rgb;
    vec3 far_color=textureLod(frame,p,5.3).rgb;
    vec3 spill=.17*diffuse_light(near_color,.54,.94)+.136*diffuse_light(middle,.51,.89)+.138*diffuse_light(far_color,.47,.9);
    float luma=dot(color,vec3(.299,.587,.114));
    vec3 out_color=color+(1.-color)*spill*vec3(1.,.88,.74);
    out_color+=vec3(.024,.029,.035)*pow(1.-luma,3.);
    // Soft shoulder on the brightest specular edges.
    out_color-=vec3(.012,.017,.026)*smoothstep(.72,1.,luma);
    if(weather!=0){
        float strength=weather==1?.075:weather==2?.053:.119;
        vec3 halation=max(near_color-.36,vec3(0.))*.36+max(middle-.31,vec3(0.))*.22+max(far_color-.246,vec3(0.))*.19;
        out_color=color+(1.-color)*halation*strength;
        out_color+=vec3(.008,.012,.019)*pow(1.-luma,3.);
    }
    COLOR=vec4(proof?vec3(luma):out_color,1.);
}
