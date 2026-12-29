shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float age = 0.0;
uniform float seed;
uniform vec3 surface_axis;
uniform bool soil;
uniform bool on_pilot;
varying float heat;
varying float grain;
varying float alpha;
varying float spark;
varying float phase;
varying float nearby;

float hash(vec2 p){
    vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));
    v+=dot(v,v.yzx+19.19);
    return fract((v.x+v.y)*v.z);
}
float noise(vec2 p){
    vec2 a=floor(p),b=fract(p);
    b=b*b*(3.-2.*b);
    return mix(mix(hash(a),hash(a+vec2(1.,0.)),b.x),mix(hash(a+vec2(0.,1.)),hash(a+1.),b.x),b.y);
}

void vertex(){
    float i=float(INSTANCE_ID);
    grain=hash(vec2(i,seed));
    float j=hash(vec2(i+91.,seed));
    float k=hash(vec2(i+3.,seed+6.));
    float a=i*2.399963+seed+.61*grain;
    vec3 n=surface_axis;
    vec3 tangent=normalize(cross(n,abs(n.y)>.95 ? vec3(1.,0.,0.) : vec3(0.,1.,0.)));
    vec3 dir=normalize(tangent*cos(a)+cross(n,tangent)*sin(a)+n*(.16+1.05*k));
    float dist=length(MODELVIEW_MATRIX[3].xyz);
    nearby=1.-smoothstep(2.,on_pilot ? 7. : 4.7,dist);
    spark=step(17.5,i);
    heat=step(11.5,i);
    vec2 xy=vec2(UV.x-.5,.5-UV.y);
    vec3 center;
    vec2 size;
    vec2 offset;
    if(spark>.5){
        phase=clamp(age/(.13+.22*j),0.,1.);
        float speed=5.3+9.*grain;
        center=dir*speed*age+vec3(0.,-5.3*age*age,0.);
        vec2 span=(mat3(MODELVIEW_MATRIX)*(dir*speed-vec3(0.,10.6*age,0.))).xy;
        vec2 along=span/max(length(span),.001);
        offset=along*xy.x*(.11+.34*k)*(1.-phase*.61)+vec2(-along.y,along.x)*xy.y*(.027+.028*k);
        alpha=(1.-smoothstep(.26,1.,phase))*.95;
    }else{
        if(heat>.5){
            phase=clamp(age/(.088+.10*j),0.,1.);
            center=dir*(.046+age*(1.5+2.3*k))+vec3(0.,age*.72,0.);
            size=vec2(1.,.91)*(.63+.61*grain)*(.78+1.22*phase);
            alpha=1.-smoothstep(.04,1.,phase);
        }else{
            phase=clamp(age/(.63+.50*j),0.,1.);
            center=dir*(.078+(1.-exp(-3.6*age))*(.75+1.45*k))+vec3(0.,age*(.32+age*.72),0.);
            size=vec2(1.08,.91)*(.5+1.76*sqrt(phase))*(.83+.61*grain);
            alpha=smoothstep(0.,.14,phase)*(1.-smoothstep(.17,1.,phase))*(soil ? .64 : .47);
        }
        offset=xy*size;
    }
    vec4 view=MODELVIEW_MATRIX*vec4(center,1.);
    alpha*=smoothstep(.35,1.85,-view.z)*(1.-nearby*.88);
    offset*=1.-.58*nearby;
    if(alpha<.001)offset=vec2(0.);
    POSITION=PROJECTION_MATRIX*(view+vec4(offset,0.,0.));
}

void fragment(){
    vec2 p=UV*2.-1.;
    float opacity=alpha*(1.-smoothstep(.1,1.,dot(p,p)));
    vec3 color;
    if(spark>.5){
        color=mix(vec3(1.6,1.25,.66),vec3(1.,.43,.16),phase);
    }else{
        vec2 uv=p*2.4+vec2(grain*73.,phase*.64);
        float f=noise(uv)*.58+noise(uv*2.25+grain*28.)*.29+noise(uv*5.7)*.13;
        float density=f+.26*(1.-length(p));
        if(heat>.5){
            color=mix(vec3(1.,.30,.06),vec3(1.64,1.28,.80),smoothstep(.18,.88,density-.38*phase));
            opacity*=smoothstep(.12,.80,density);
        }else{
            color=mix(soil ? vec3(.33,.27,.22) : vec3(.22,.23,.23),
                      soil ? vec3(.76,.69,.57) : vec3(.65,.65,.64),clamp(.81*f+.28*grain+.15*phase,0.,1.));
            opacity*=smoothstep(.25,.74,density);
        }
    }
    vec2 lens=SCREEN_UV-.5;
    lens.x*=VIEWPORT_SIZE.x/VIEWPORT_SIZE.y;
    opacity*=1.-nearby*(1.-smoothstep(.035,.11,length(lens)));
    ALBEDO=OUTPUT_IS_SRGB ? color : pow(color,vec3(2.2));
    ALPHA=opacity;
}
