// All diffuse response authored in display space, then converted for the selected renderer.
uniform sampler3D bounce_map:filter_linear,repeat_disable;
uniform bool linear_space=false;
vec3 enc(vec3 value){
 value=max(value,vec3(0.));
 return linear_space?pow(value,vec3(2.2)):value;
}
vec3 indirect(vec3 p,vec3 n){
 vec3 uvw=(p+.42*n).xzy/vec3(160.,176.,24.);
 vec3 edge=min(uvw,1.-uvw);
 float mask=smoothstep(0.,.045,min(edge.x,edge.y))*(1.-smoothstep(.87,1.,uvw.z));
 vec4 b=mix(vec4(.83,0.,.08,0.),texture(bounce_map,uvw),mask);
 vec2 a=abs(p.xz-vec2(80.,79.));
 float room=smoothstep(-.1,3.8,min(26.-a.x,35.-a.y));
 vec2 shopdist=abs(p.xz-vec2(132.,110.));
 float shop=smoothstep(0.,2.5,min(17.-shopdist.x,15.-shopdist.y))*(1.-smoothstep(11.6,12.3,p.y));
 float overhead=mix(.41,1.06,n.y*.5+.5);
 vec3 sky=vec3(.476,.582,.689)*(.21+.79*sqrt(b.r))*overhead;
 vec3 reflected=vec3(.172,.122,.069)*b.b*(.64-.32*n.y);
 float incidence=clamp(dot(n,vec3(-.735,.4067,.542)),0.,1.);
 vec3 beam=vec3(.872,.728,.476)*b.g*(.18+.82*incidence)*(room+shop*.69);
 float side=exp(-abs(p.z-80.)*.159)*smoothstep(2.,22.,a.x);
 float line=exp(-abs(a.x)*.155);
 vec3 diffuse=vec3(.136,.188,.239)*room*(side+.58*line+b.a*.88);
 diffuse+=vec3(.141,.185,.211)*shop*(.48+.88*b.a);
 return sky+reflected+beam+diffuse;
}
