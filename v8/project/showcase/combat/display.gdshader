shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Optics only. Etched sights and gauges are drawn later at native resolution.
// Never move UVs: the world and the solution reported by the barrel must coincide.
uniform sampler2D image : hint_screen_texture, repeat_disable, filter_linear;
uniform float line_strength : hint_range(0.0,0.14) = 0.052;
uniform float phosphor : hint_range(0.0,1.0) = 0.52;
uniform float edge_falloff : hint_range(0.0,0.7) = 0.28;
const vec3 LUMA=vec3(.27,.62,.11);
float grain(vec2 p){
    return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))))-.5;
}
void fragment(){
    vec2 p=SCREEN_UV;
    vec2 s=SCREEN_PIXEL_SIZE;
    vec2 dims=1./s;
    vec2 q=abs(2.*p-1.);
    vec3 src=texture(image,p).rgb;
    vec3 halo=.25*(texture(image,p+vec2(1.8*s.x,0.)).rgb+texture(image,p-vec2(1.8*s.x,0.)).rgb+
                   texture(image,p+vec2(0.,1.25*s.y)).rgb+texture(image,p-vec2(0.,1.25*s.y)).rgb);
    vec3 c=src+.115*halo*smoothstep(.38,.92,dot(halo,LUMA));
    float y=dot(c,LUMA);
    vec3 tube=vec3(.76,1.07,.91)*pow(max(y,.0),.94)+vec3(.004,.033,.024);
    c=mix(c,tube,phosphor);
    // Leave signal colours legible under the phosphor tint.
    c+=vec3(.105,.021,.0)*max(src.r-src.g,0.);
    float scan=cos(FRAGCOORD.y*2.094395102);
    float rolloff=dot(q*q,q*q);
    c*=1.-edge_falloff*smoothstep(.12,2.,rolloff);
    c*=1.+line_strength*scan;
    c+=grain(floor(FRAGCOORD.xy))*.015;
    // Rounded edge of the monitor glass and a slim recessed lip.
    vec2 d=(q-1.)*dims*.5+vec2(45.);
    float edge=length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-36.;
    c*=1.-.5*smoothstep(-14.,0.,edge);
    vec3 shell=vec3(.055,.071,.069)+grain(FRAGCOORD.xy)*.036;
    shell+=vec3(.11,.10,.075)*(1.-smoothstep(.2,1.6,abs(edge-4.)));
    c=mix(c,shell,smoothstep(-.65,.65,edge));
    COLOR=vec4(c,1.);
}
