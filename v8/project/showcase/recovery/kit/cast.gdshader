shader_type canvas_item;
render_mode unshaded;
uniform vec2 dims;
uniform vec2 offset;
uniform vec3 tint:source_color;
float hash(vec2 p){
    vec3 t=fract(p.xyx*vec3(.1031,.103,.0973));t+=dot(t,t.yzx+31.32);
    return fract((t.x+t.y)*t.z);
}
float noise(vec2 p) {
    vec2 i=floor(p),s=fract(p);s=s*s*(3.-2.*s);
    return mix(mix(hash(i),hash(i+vec2(1,0)),s.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),s.x),s.y);
}
void fragment(){
    vec2 p=UV*dims;
    vec2 edge=min(p,dims-p);
    float d=min(edge.x,edge.y);
    vec2 v=p+offset;
    float g=hash(floor(v*1.3));
    float cloud=noise(v*.022)*.65+noise(v*.09)*.24+noise(v*.7)*.17;
    float side=1.-smoothstep(1.,18.,d);
    vec3 c=tint*(.9+.14*(1.-UV.y)+.14*sin(UV.x*3.));
    c+=.108*(g-.5)+.128*(cloud-.54);
    float wear=smoothstep(.64,.91,cloud+g*.18)*side;
    c=mix(c,vec3(.57,.536,.408),wear*.79);
    c+=.19*step(.86,cloud+.142*g)*side;
    c*=.47+.53*smoothstep(0.,4.,d);
    c+=.34*(1.-smoothstep(0.,1.4,abs(d-2.1)))*(.78+wear);
    COLOR=vec4(c,1.);
}
