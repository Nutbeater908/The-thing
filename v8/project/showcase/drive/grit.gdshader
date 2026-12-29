shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float age;
uniform float weight;
uniform float gain;
uniform float seed;
uniform float light;
varying float chip;
varying float opacity;
varying float variant;

float hash(vec2 p) {
    vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));
    v+=dot(v,v.yzx+19.19);
    return fract((v.x+v.y)*v.z);
}
float noise(vec2 p){
    vec2 a=floor(p),b=fract(p);
    b=b*b*(3.-2.*b);
    return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);
}

void vertex(){
    float n=UV2.x;
    chip=UV2.y;
    variant=hash(vec2(n,seed));
    float b=hash(vec2(n+8.,seed+2.));
    float angle=n*2.39996+.45*variant+seed;
    vec2 dir=vec2(cos(angle),sin(angle));
    // Rectangular sole, with a little more air expelled along its long edges.
    vec2 rim=dir/max(abs(dir.x)/.68,abs(dir.y)/.32);
    float t=clamp(age/(.32+.18*b),0.,1.);
    float spread=(1.-(1.-t)*(1.-t))*(.35+.74*variant)*(.35+.75*weight);
    vec2 size=vec2(.56+.64*t,.24+.38*t)*(.61+.57*b)*(.58+.55*weight);
    float height=.039+size.y*(.18+.28*variant)+.09*t;
    opacity=gain*weight*(.34+.29*b)*(1.-smoothstep(.02,1.,t));
    if(chip>.5) {
        float flight=.11+.22*variant;
        float u=clamp(age/flight,0.,1.);
        height=.013+4.9*age*max(0.,flight-age);
        spread=age*(.6+2.9*b)*weight;
        size=vec2(.022,.015)*(.72+1.05*b)*(.6+.55*weight);
        opacity=gain*weight*.83*(1.-smoothstep(.64,1.,u));
    }
    vec2 base=rim+spread*dir;
    vec3 center=vec3(base.x,height,base.y);
    vec3 offset=vec3((UV.x-.5)*size.x,(.5-UV.y)*size.y,0.);
    POSITION=PROJECTION_MATRIX*(MODELVIEW_MATRIX*vec4(center,1.)+vec4(offset,0.));
}

void fragment(){
    vec2 p=UV*2.-1.;
    float a=1.-smoothstep(.0,1.,dot(p,p));
    vec3 color;
    if(chip>.5){
        color=mix(vec3(.13,.12,.1),vec3(.36,.325,.29),variant);
        a=1.-smoothstep(.6,1.,dot(p,p));
    }else{
        float f=noise(p*3.1+variant*73.+vec2(0.,age*2.))*.69+noise(p*8.+variant*25.)*.31;
        a*=smoothstep(.18,.73,f)*smoothstep(0.,.24,UV.y);
        color=mix(vec3(.34,.315,.27),vec3(.7,.675,.62),.58*f+.42*variant);
    }
    ALBEDO=color*light;
    ALPHA=clamp(opacity*a,0.,1.);
}
