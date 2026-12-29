shader_type spatial;
uniform sampler2D grit : filter_linear_mipmap_anisotropic,repeat_enable;
varying vec2 loc;
void vertex(){ loc=(MODEL_MATRIX*vec4(VERTEX,1.)).xz-vec2(15.); }
void fragment(){
    vec3 a=texture(grit,loc*.37).rgb;
    vec3 b=texture(grit,loc*.052).rgb;
    float oil=.65+.23*a.r+.32*b.g+.14*a.g;
    float d=max(abs(loc.x),abs(loc.y))-16.;
    float v=clamp(smoothstep(-.25,1.65,d)*(1.-smoothstep(1.8,11.,d)),0.,1.);
    vec2 seam=abs(fract((loc+vec2(4.5,5.25))/vec2(9.,10.5))-.5);
    float line=smoothstep(.0002,.0025,min(seam.x,seam.y));
    ALBEDO=vec3(.022,.027,.026)*oil*(.2+v*.8)*(.3+.7*line);
    ROUGHNESS=.73;
    SPECULAR=.086;
    NORMAL=normalize(NORMAL+.046*(a-.5));
}
