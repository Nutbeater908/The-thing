shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D cover : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D grit : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float running_time=0.;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    vec2 q=p.xz;
    vec2 st=q/30.;
    float river=texture(cover,st*.99935+.000325).a;
    float shore=1.-smoothstep(.43,.77,river);
    float t=running_time*.008;
    vec2 stretch=vec2(.23,.56);
    vec3 coarse=texture(grit,q*.14).rgb-.5;
    vec3 wave=texture(grit,q*stretch+coarse.rg*.018-vec2(t,.002)).rgb-.5;
    vec3 foam=texture(grit,vec2(.18,.75)*q+vec2(-t*.7,t*.36)).rgb-.5;
    vec3 c=mix(vec3(.006,.029,.052),vec3(.026,.105,.113),clamp(.38+coarse.g+shore*.52,0.,1.));
    c=mix(c,vec3(.32,.34,.2),.33*shore);
    vec3 norm=normalize(vec3(.035*wave.g+.026*coarse.g,1.,.109*wave.r+.078*foam.b+.051*coarse.b));
    vec3 eye=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
    float fresnel=pow(clamp(1.-eye.y,0.,1.),2.);
    float glint=smoothstep(.13,.35,wave.r*.57+foam.b*.64+coarse.r*.36);
    float edge=(1.-smoothstep(.005,.046,abs(river-.503+wave.b*.03)));
    NORMAL=normalize(mat3(VIEW_MATRIX)*norm);
    ALBEDO=OUTPUT_IS_SRGB ? sqrt(c) : c;
    EMISSION=vec3(.095,.152,.17)*(.075+fresnel*.41+.36*glint)+vec3(.21,.233,.203)*edge*(.44+foam.g);
    ROUGHNESS=.22+foam.r*.11;
    SPECULAR=.50;
}
