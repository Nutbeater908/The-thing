shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float seconds;
uniform int weather;
uniform float seed;
uniform vec3 color;
uniform float opacity;
float rand2(vec2 p) {
    vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
    q+=dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float field(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(rand2(i),rand2(i+vec2(1,0)),f.x),mix(rand2(i+vec2(0,1)),rand2(i+vec2(1)),f.x),f.y);
}
void fragment(){
    float h=1.-UV.y;
    vec2 p=vec2(UV.x*6.+seed+.29*seconds,h*3.8-.20*seconds);
    float a=field(p)*.44+field(2.25*p)*.33+field(5.1*p)*.17+field(9.3*p)*.06;
    float flow=UV.x-.69+h*(.12+.42*h)+(a-.5)*(.054+.23*h);
    float d=abs(flow)/(.019+h*.18);
    bool steam=color.r>.9;
    vec3 t=color;
    if(weather==1)t=steam?vec3(.563,.537,.485):vec3(.128,.125,.151);
    if(weather==2)t=steam?vec3(.502,.545,.547):vec3(.154,.167,.171);
    if(weather==3)t=steam?vec3(.336,.367,.456):vec3(.068,.087,.116);
    ALBEDO=t;
    ALPHA=opacity*(weather==0?1.:1.43)*exp(-d*d)*smoothstep(0.,.037,h)*(1.-smoothstep(.26,.94,h))*smoothstep(.16,.78,a);
}
