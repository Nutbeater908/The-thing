shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D cover : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D grit : filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 ws;
void vertex(){
    ws=VERTEX;
}
void fragment(){
    vec2 uv=ws.xz/30.;
    vec3 c=texture(cover,uv*.99935+.000325).rgb;
    vec3 n=texture(grit,ws.xz*.48).rgb-.50;
    vec3 m=texture(grit,ws.xz*.129+n.xy*.004).rgb-.50;
    float shade=texture(grit,ws.xz*.047).g;
    float escarpment=smoothstep(.35,1.5,ws.y);
    float strata=sin(ws.y*88.+ws.x*6.+ws.z*3.9+3.*m.y+2.*n.g);
    vec3 stone=vec3(1.0+.13*strata*escarpment);
    c*=stone*(.99+.49*n.r+.33*m.r+.17*m.g+.12*(shade-.5));
    vec3 waver=vec3(n.b+.45*m.b,n.r+.62*m.r,n.g+.52*m.g);
    NORMAL=normalize(NORMAL+ (.22+.32*escarpment)*mat3(VIEW_MATRIX)*waver);
    ALBEDO=c;
    ROUGHNESS=.937;
    SPECULAR=.14;
}
