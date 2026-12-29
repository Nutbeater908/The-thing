shader_type spatial;
#include "res://showcase/combat/contact.gdshaderinc"
render_mode specular_disabled;
uniform sampler2D contact:filter_linear_mipmap,repeat_disable;
uniform sampler2D paving:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool terrain=false;
uniform vec3 foot=vec3(0.0);
uniform vec3 pad_l=vec3(0.);
uniform vec3 pad_r=vec3(0.);
uniform float cutoff=120.;
varying vec3 ws;
varying vec3 norm;
void vertex(){
 ws=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 norm=MODEL_NORMAL_MATRIX*NORMAL;
}
float grid(vec2 p, float w){
 vec2 d=max(fwidth(p),vec2(.0001));
 vec2 s=(abs(fract(p-.5)-.5)-w)/d;
 return (1.-smoothstep(-.15,.64,min(s.x,s.y)))*(1.-smoothstep(.16,.5,max(d.x,d.y)));
}
void fragment(){
 if(ws.y>cutoff)discard;
 vec2 st=ws.xz/vec2(160.,176.);
 float h=max(0.,ws.y);
 vec3 col=COLOR.rgb;
 float shadow=texture(contact,st).r;
 if(terrain){
  col=texture(paving,st).rgb;
  float joints=grid(ws.xz/4.,.0028);
  float major=grid(ws.xz/20.,.0015);
  col*=1.-joints*.102-major*.058;
  col*=mix(.33,1.,shadow)*patrol_contact(ws.xz);
 }else{
  float occ=mix(.69,1.,smoothstep(0.,1.6,h));
  col*=mix(occ,1.,max(norm.y,0.)*.66);
  if(abs(norm.y)<.03){
   vec2 proj=vec2(dot(ws.xz,vec2(norm.z,-norm.x)),ws.y);
   col*=1.-grid(proj/4.,.002)*.053;
  }
 }
 if(norm.y>.87){
  vec3 d=ws-foot;
  vec3 a=ws-pad_l;vec3 b=ws-pad_r;
  col*=1.-.21*exp(-dot(d,d)*.32)-.49*exp(-dot(a,a)*2.3)-.49*exp(-dot(b,b)*2.3);
 }
 ALBEDO=col;
 ROUGHNESS=.96;
}
