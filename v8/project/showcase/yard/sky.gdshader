shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled,shadows_disabled;
uniform int weather;
uniform sampler2D tex: source_color,filter_linear_mipmap,repeat_disable;
varying vec3 ray;
void vertex(){
    POSITION=vec4(VERTEX.xy, -0.99999,1.);
    vec4 p=INV_PROJECTION_MATRIX*vec4(VERTEX.xy,1.,1.);
    ray=(INV_VIEW_MATRIX*vec4(p.xyz,0.)).xyz;
}
void fragment(){
    vec3 r=normalize(ray);
    float heading=atan(r.x,-r.z);
    float u=.5+asin(sin(heading*2.))*0.317;
    float height=clamp(atan(r.y,length(r.xz)),0.-.37,.82);
    float v=clamp(.542-1.25*height,.004,.981);
    if(weather!=0)v=clamp(v*1.5,.005,.99);
    vec3 sky=texture(tex,vec2(u,v)).rgb;
    float zen=smoothstep(.29,.92,height);
    vec3 col=weather==3?vec3(.09,.132,.19):weather==0?vec3(.427,.608,.744):vec3(.187,.242,.296);
    ALBEDO=mix(sky,col,zen);
}
