shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform int weather;
uniform bool proof;
void fragment(){
    if(proof||weather==0)discard;
    vec2 q=UV;
    float r=length(q*vec2(1.,1.09));
    float core=.33*exp(-r*23.8)+.13*exp(-r*6.846);
    float halo=core+.035*exp(-r*r*8.7);
    float down=max(.0,q.y);
    float side=abs(q.x)/(.071+down*.42);
    float beam=exp(-side*side*1.9)*smoothstep(.015,.075,down)*(1.-smoothstep(.114,1.52,down));
    halo+=beam*.12*COLOR.b;
    float strength=weather==1?.698:weather==2?.961:1.283;
    ALBEDO=mix(vec3(.646,.812,1.),vec3(1.,.58,.198),COLOR.g);
    ALPHA=halo*strength*COLOR.r;
}
