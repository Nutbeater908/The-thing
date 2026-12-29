shader_type canvas_item;
render_mode unshaded;
// Same enamel as the maintenance bench. Each panel has a distinct wear pattern.
uniform vec2 extent;
uniform vec2 shift;
uniform float side = 1.;
float noise(vec2 p){
  vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
  q+=dot(q,q.yzx+33.33);
  return fract((q.x+q.y)*q.z);
}
float grain(vec2 p){
  vec2 a=floor(p);
  vec2 f=fract(p);f=f*f*(3.-2.*f);
  return mix(mix(noise(a),noise(a+vec2(1.,0.)),f.x),mix(noise(a+vec2(0.,1.)),noise(a+vec2(1.)),f.x),f.y);
}
void fragment(){
  vec2 p=UV*extent;
  vec2 bevel=min(p,extent-p);
  float edge=min(bevel.x,bevel.y);
  p+=shift;
  float age=grain(p*.022)+.41*grain(p*.081)+.35*grain(p*.35);
  float fleck=noise(floor(p));
  float sheen=.92+.18*(1.-UV.y)+.022*cos(UV.x*4.);
  vec3 c=mix(vec3(.124,.15,.14),vec3(.247,.277,.242),side)*sheen;
  c+=.023*(age-.84)+.037*(fleck-.5);
  float rim=1.-smoothstep(1.,10.,edge);
  float wear=smoothstep(1.05,1.32,age+fleck*.08)*rim;
  float bevel_light = (bevel.y<bevel.x ? (UV.y<.5 ? 1. : -.86) : (UV.x<.5 ? .54 : -.40));
  c*=.34+.66*smoothstep(.8,4.,edge);
  c+=bevel_light*vec3(.114,.108,.089)*(1.-smoothstep(0.,2.5,abs(edge-4.)));
  c-=.049*(1.-smoothstep(0.,1.,abs(edge-7.)));
  c+=vec3(.22,.19,.14)*wear;
  c+=.08*smoothstep(1.1,1.3,age+fleck*.24)*rim;
  COLOR=vec4(c,1.);
}
