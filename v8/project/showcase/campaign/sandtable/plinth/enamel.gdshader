shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform sampler2D grit : filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 q;
varying vec3 face;
void vertex(){
    q=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    face=abs(mat3(MODEL_MATRIX)*NORMAL);
}
void fragment(){
    vec2 uv=q.xz+vec2(.35,.9)*q.y;
    vec3 dirt=texture(grit,uv*.104).rgb;
    vec3 wear=texture(grit,uv*.74).rgb;
    vec3 marks=texture(grit,vec2(q.x+q.z,.6*q.y+.83*q.z+.23*q.x)*vec2(.052,1.7)).rgb;
    float edge=1.-max(face.y,max(face.x,face.z));
    float chip=smoothstep(.74,.925,.23*wear.r+.25*wear.g+.22*marks.r+.27*dirt.b+.56*edge);
    float lightness=.76+.28*wear.r+.22*marks.g+.22*dirt.b;
    float copper=smoothstep(.24,.63,COLOR.r);
    vec3 paint=pow(COLOR.rgb,vec3(1.95))*lightness;
    vec3 tarnish=vec3(.14,.10,.067)*(.8+.53*wear.b);
    vec3 c=mix(paint,tarnish,chip*.82);
    ALBEDO=c;
    METALLIC=mix(.33,.60,copper);
    ROUGHNESS=clamp(.6-.21*copper+.22*(wear.r+marks.g-1.),.26,.88);
    vec3 noise_n=wear-.5;
    NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(.14*noise_n+.09*(marks-.5)));
    vec3 r=reflect(-VIEW,NORMAL);
    float gleam=.064+.095*pow(max(0.,dot(r,normalize(vec3(.25,.26,1.)))),27.);
    EMISSION=gleam*paint*(1.+1.32*copper);
}
