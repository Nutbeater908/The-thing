shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grit : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 loc;
void vertex(){loc=VERTEX;}
void fragment(){
    float x=loc.x+loc.z;
    float y=loc.y;
    vec3 n=texture(grit,vec2(x*.23,y*.86)).rgb-.5;
    float band=y+.024*n.g+.10*sin(.78*x)+.014*n.b;
    vec3 dirt=mix(vec3(.091,.061,.037),vec3(.23,.153,.085),.45+.21*sin(band*25.0)+.19*cos(band*6.35));
    float soil=1.-smoothstep(.025,.143,UV.y);
    vec3 cliff=mix(dirt,vec3(.056,.041,.02),soil);
    ALBEDO=cliff*(1.0+.58*n.r-.23*n.g);
    ROUGHNESS=.89;
}
