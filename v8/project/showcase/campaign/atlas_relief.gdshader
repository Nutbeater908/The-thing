shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D territory:filter_linear,repeat_disable;
varying vec3 point;
varying vec3 slope;

void vertex(){
    point=VERTEX;
    slope=NORMAL;
}

float grid(vec2 v){
    vec2 s=abs(fract(v-.5)-.5)/max(fwidth(v),vec2(.0001));
    return 1.-smoothstep(.0,1.,min(s.x,s.y));
}

float noise_at(vec2 p){
    vec3 k=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    k+=dot(k,k.yzx+33.33);
    return fract((k.x+k.y)*k.z);
}

void fragment(){
    vec2 uv=point.xz/30.;
    float height=point.y;
    vec3 n=normalize(slope);
    float territory_side=texture(territory,uv).r;
    float edge=abs(territory_side-.5)/max(fwidth(territory_side),.0001);
    vec3 light=normalize(vec3(-.9,.56,-.75));
    float relief=dot(n,light)-light.y;
    float grain=noise_at(floor(point.xz*120.))-.5;
    float fleck=noise_at(floor(point.xz*34.))-.5;
    float dark_hatch=1.-smoothstep(.04,.225,abs(fract((point.x+point.z)*3.)-.5));
    vec3 tint=mix(vec3(.080,.264,.329),vec3(.382,.172,.113),smoothstep(.3,.7,territory_side));
    vec3 color=tint*.74+vec3(.06,.061,.06);
    color=mix(color,vec3(.406,.398,.339),smoothstep(.31,1.33,height)*.72);
    color+=relief*.33+vec3(.058,.058,.05)*height+grain*.047+fleck*.04;
    float h=height*11.;
    float delta=max(.001,fwidth(h));
    float contour=1.-smoothstep(.0,.88,abs(fract(h-.5)-.5)/delta);
    color+=contour*smoothstep(.008,.12,height)*(1.-smoothstep(.34,.88,delta))*.093;
    color+=.017*grid(point.xz)+.065*grid(point.xz*.2);
    color=mix(color,tint*1.65,.4*(1.-smoothstep(.1,.49,abs(territory_side-.5))));
    color-=dark_hatch*.064*(1.-smoothstep(.20,.48,abs(territory_side-.5)));
    color*=.5+.5*smoothstep(1.,3.,edge);
    color=mix(color,vec3(1.,.807,.48),1.-smoothstep(.6,1.75,edge));
    color*=.85+.15*smoothstep(.0,1.,min(min(point.x,point.z),min(30.-point.x,30.-point.z)));
    ALBEDO=clamp(color,vec3(.032),vec3(.985));
}
