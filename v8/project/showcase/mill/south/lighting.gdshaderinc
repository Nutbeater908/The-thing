#include "indirect.gdshaderinc"
uniform sampler2D dirt:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D contact:filter_linear_mipmap,repeat_disable;
varying vec3 ws;
varying vec3 norm;
void vertex(){
 ws=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 norm=MODEL_NORMAL_MATRIX*NORMAL;
}
float hash(vec2 p){
 vec3 k=fract(p.xyx*vec3(.1031,.103,.0973));
 k+=dot(k,k.yzx+33.33);
 return fract((k.x+k.y)*k.z);
}
float grid(vec2 p,vec2 w){
 vec2 d=max(fwidth(p),vec2(.0001));
 vec2 s=(abs(fract(p-.5)-.5)-w)/d;
 return (1.-smoothstep(-.28,.62,min(s.x,s.y)))*(1.-smoothstep(.19,.85,max(d.x,d.y)));
}
float sq(vec2 a){return dot(a,a);}
float hall(vec2 p){
 vec2 m=abs(p-vec2(80.,79.));
 float depth=min(26.-m.x,35.-m.y);
 return smoothstep(-.3,4.9,depth)*(1.-.52*exp(-pow(abs(p.y-80.)*.19,2.))*(.5+smoothstep(0.,25.,m.x)*.5));
}
