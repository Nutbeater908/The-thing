shader_type spatial;
uniform sampler2D dirt : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float daylight=1.;
uniform bool cannon=false;
uniform bool cabin=false;
uniform bool finish=true;
uniform bool standard=false;
uniform float highlight=0.;
uniform float verdict=0.;
varying vec3 local;
varying vec3 wn;
void vertex(){
 local=VERTEX;
 if(!cannon&&!cabin&&UV.y>.95) {
  vec3 axis=vec3(-.622518,.782605,0.);
  vec3 offset=VERTEX-vec3(-.657386,-3.648787,0.);
  vec3 radial=normalize(offset-axis*dot(offset,axis));
  if(dot(radial,NORMAL)>.982)NORMAL=radial;
 }
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 n=normalize(wn);
 vec2 st=abs(n.y)>.77?local.xz:(abs(n.x)>abs(n.z)?local.zy:local.xy);
 float a=texture(dirt,st*.78).r;
 float b=texture(dirt,st*6.2).r;
 float c=texture(dirt,st*19.).r;
 float metal=cannon?.56:clamp(UV.y,0.,1.);
 float occlusion=cannon?1.:clamp(UV.x+.06,.14,1.);
 vec3 col=cannon?max(COLOR.rgb,vec3(.009)):pow(COLOR.rgb,vec3(2.2));
 float rubbed=finish?smoothstep(.13,.54,length(fwidth(n)))*smoothstep(.39,.68,b):0.;
 if(!finish){a=.5;b=.5;c=.5;}
 col*=.77+.31*a+.12*b+.12*c;
 col=mix(col,vec3(.32,.29,.225),rubbed*.31);
 bool optic=cabin&&(UV.y>1.1||COLOR.g-COLOR.r>.28);
 if(standard)col*=vec3(.33,.607,.9);
 ALBEDO=col*mix(.54,1.,occlusion);
 METALLIC=metal*.78;
 ROUGHNESS=clamp(.54+.15*(a-.5)+.15*(b-.5)-.195*metal-rubbed*.12,.16,.72);
 SPECULAR=.46;
 AO=occlusion;
 AO_LIGHT_AFFECT=.55;
 vec3 viewdir=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 float fresnel=pow(1.-max(0.,dot(n,viewdir)),3.);
 // Cheap, directional window and luminaire reflections in the static repair bay.
 vec3 R=reflect(-viewdir,n);
 float skylight=smoothstep(.38,.87,R.y);
 float panes=smoothstep(.106,.235,R.y)*(1.-smoothstep(.28,.478,R.y))*smoothstep(.32,.72,abs(R.x));
 float hot=pow(max(0.,dot(R,normalize(vec3(-.88,.34,.34)))),18.);
 float strip=pow(max(0.,dot(R,normalize(vec3(.4,.85,.6)))),13.);
 vec3 lightmap=vec3(.071,.103,.15)*daylight*(.8*skylight+panes)+vec3(.18,.135,.092)*(strip+hot);
 EMISSION=optic?vec3(.074,.65,.58):occlusion*(vec3(.025,.039,.056)*fresnel+lightmap*(.057+metal*.52+fresnel*.57));

 EMISSION+=vec3(.86,.94,1.)*highlight*(.046+.33*fresnel);
 if(verdict<0.) {
  ALBEDO=mix(ALBEDO,vec3(.87,.19,.036),.36+.30*fresnel);
  EMISSION+=vec3(.24,.03,.004);
 }

 if(OUTPUT_IS_SRGB) {
  ALBEDO=pow(max(ALBEDO,vec3(0.)),vec3(.46));
  EMISSION=pow(max(EMISSION,vec3(0.)),vec3(.58));
  SPECULAR*=.42;
  METALLIC*=.58;
 }
}
