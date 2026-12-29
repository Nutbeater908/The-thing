shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grit : filter_linear_mipmap_anisotropic,repeat_enable;
void fragment(){
    float s=abs(UV.x);
    float v=UV.y;
    vec3 c=texture(grit,vec2(UV.x*.132,v*1.08)).rgb-.5;
    float w=max(.01,fwidth(s));
    vec3 soil=vec3(.37,.279,.161);
    vec3 asphalt=mix(vec3(.165,.141,.116),vec3(.34,.27,.19),smoothstep(.78,.96,s));
    float tyre=1.-smoothstep(.02,.16,abs(s-.4));
    asphalt*=1.-.13*tyre;
    float ink=1.-smoothstep(.0,w+.041,s);
    ink*=clamp(.6+1.8*c.b,.0,1.)*smoothstep(.2,.23,fract(v*3.1));
    asphalt=mix(asphalt,vec3(.75,.6,.32),ink);
    vec3 surface=v<90.?asphalt:soil*(.96+.13*tyre);
    ALBEDO=surface*(.99+.38*c.r+.26*c.g);
    ROUGHNESS=.94;
}
