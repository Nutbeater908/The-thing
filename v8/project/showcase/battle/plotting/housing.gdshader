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
  float sheen=.85+.16*(1.-UV.y)+.07*cos(UV.x*4.);
  vec3 c=mix(vec3(.165,.19,.177),vec3(.307,.333,.284),side)*sheen;
  c+=.038*(age-.84)+.048*(fleck-.5);
  float rim=1.-smoothstep(1.5,13.,edge);
  float wear=smoothstep(1.02,1.39,age+fleck*.08)*rim;
  c+=vec3(.13,.08,.035)*wear;
  c*=.52+.48*smoothstep(1.,5.,edge);
  c+=vec3(.27,.265,.212)*(1.-smoothstep(0.,1.6,abs(edge-2.3)))*(.64+wear);
  c+=.075*smoothstep(1.24,1.35,age+fleck*.16)*rim;
  c+=.043*(1.-smoothstep(1.,5.,bevel.y))*(1.-step(.5,UV.y));
  c*=1.-.28*(1.-smoothstep(1.,7.,bevel.y))*step(.5,UV.y);
  COLOR=vec4(c,1.);
}
