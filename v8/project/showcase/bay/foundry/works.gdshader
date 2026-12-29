shader_type spatial;
// Match V8's original assembly coordinates while shading in metres.
const float U = .4576043068640646;
const vec3 origin = vec3(0., -7.08, 0.);
uniform vec3 eye_position;
uniform vec2 load_on_beds=vec2(1.);
uniform float natural=1.;
uniform sampler2D dirt : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 wp;
varying vec3 normal_w;
varying vec3 border;
varying flat vec4 pig;
varying flat float seed;
float hash(vec2 f){
 vec3 q=fract(f.xyx*.1031); q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
void vertex(){
 wp=((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin)*U;
 vec3 span=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz))*U;
 normal_w=normalize(mat3(MODEL_MATRIX)*(NORMAL/span));
 
 border=VERTEX*span;
 pig=INSTANCE_CUSTOM;
 seed=hash((MODEL_MATRIX[3].xz+vec2(MODEL_MATRIX[3].y-origin.y))*U);
}
float fleck(vec2 st){return texture(dirt,st).r;}
float striation(float u,float w){
 float aa=max(fwidth(u),.00001);
 return 1.-smoothstep(w-aa*.4,w+aa*.6,abs(fract(u+.5)-.5));
}
void fragment(){
 // Cut away intruding geometry in front of the turntable when inspecting
 // underneath or orbiting inside walls and workstands. Leave the far bay intact.
 vec3 eye=((INV_VIEW_MATRIX[3].xyz)-origin)*U;
 vec3 relative=eye-vec3(0.,2.15,0.);
 float depth=dot(wp-vec3(0.,2.15,0.),relative);
 float beyond=max(1.95,length(relative));
 if(distance(INV_VIEW_MATRIX[3].xyz,eye_position)<.02){
  if(eye.y<.27 && ((wp.y<=.265 && depth>-1.2*beyond) || (wp.y<3.35 && length(wp.xz)<7.9))) discard;
  if(wp.y>.264 && depth>2.95*beyond) discard;
 }

 vec3 n=abs(normal_w);
 vec2 uv=n.y>.71 ? wp.xz : (n.x>n.z? wp.zy:wp.xy);
 float a=fleck(uv*.093);
 float b=fleck(uv*.57);
 float c=fleck(uv*2.41);
 float d=fleck(uv*11.);
 float coarse=a*.52+b*.32+c*.16;
 float vertical=fleck(uv*vec2(1.48,.075));
 vec3 base=pow(max(pig.rgb,vec3(.006)),vec3(2.2));
 float id=round(pig.a);
 float shine=.3;
 float metal=.26;
 float rough=.61+(c-.5)*.25;
 float val=.67+coarse*.50+d*.19+(seed-.5)*.12;
 vec3 emission=vec3(0.);
 vec3 dims=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz))*U;
 vec3 edges=max(vec3(0.),dims*.5-abs(border));
 float edge=min(max(edges.x,edges.y),min(max(edges.x,edges.z),max(edges.z,edges.y)));
 float lip=1.-smoothstep(.001,.014,edge);
 if(id==1.){
  vec2 f=uv/vec2(3.,3.);
  float seam=max(striation(f.x,.0017),striation(f.y,.0017));
  val=(.39+coarse*.93+d*.36)*(1.-seam*.63)*(.86+.22*hash(floor(f)));
  float patches=smoothstep(.568,.681,coarse+.17*(c-.5));
  float stain=smoothstep(.56,.627,b*.81+.19*a+.09*(d-.5));
  float track=(1.-smoothstep(.08,.135,abs(abs(wp.z)-2.64)))*smoothstep(.28,.55,vertical);
  val*=1.-patches*.48-stain*.21-track*.29;
  rough=.68-patches*.36-stain*.09;
  vec3 dir=reflect(-normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz),normalize(normal_w));
  float r=smoothstep(.03,.29,dir.y)*(1.-smoothstep(.32,.64,dir.y));
  float hits=r*pow(abs(dir.x),6.);
  float portal=r*smoothstep(.90,.985,-dir.z);
  emission+=(.08+.62*stain+.38*patches)*vec3(.039,.058,.085)*(portal+hits*.42)*natural;
  emission+=vec3(.028,.015,.007)*hits*(.16+.36*stain);
  shine=.4;
  metal=0.;
  float bay=length(max(abs(wp.xz)-vec2(3.95,1.42),vec2(0.)));
  val*=.18+.82*smoothstep(-.08,.89,bay);
  val*=.52+.48*smoothstep(0.,.89,abs(abs(wp.x)-11.8));
  float local=min(length((wp.xz-vec2(-2.86,2.67))*vec2(1.,1.48)), min(length((wp.xz-vec2(-4.56,-1.16))*vec2(.56,1.02)),length((wp.xz-vec2(3.19,-3.69))*vec2(.72,1.24))));
  val*=.3+.7*smoothstep(.02,1.,local);
  float feet=min(length(wp.xz-vec2(3.16,-9.04)),length(wp.xz-vec2(-6.08,-3.23)));
  val*=.32+.68*smoothstep(.05,.53,feet);
 }else if(id==2. || id==3.){
  metal=0.;rough=.86;
  vec2 grid=uv/vec2(.445,.166);
  grid.x+=.5*mod(floor(grid.y),2.);
  if(id==3.) {
   float mortar=max(striation(grid.x,.019),striation(grid.y,.049));
   val*=mix(.59+.74*hash(floor(grid)),1.43,mortar*.76);
   base=mix(base,vec3(.13,.125,.11),mortar*.42);
  }
  val*=.44+.63*coarse+.39*vertical;
  base=mix(base,base*vec3(.44,.51,.53),1.-smoothstep(.02,1.36,wp.y));
  if(id==2.) val*=1.-.38*striation(uv.y*.42,.004);
 }else if(id==4.){
  base*=.58;
  metal=.16;rough=.29;
  emission=base*(.12+.43*seed)*(.59+.5*coarse);
 }else if(id==7.||id==8.||id==14.){
  emission=base*(id==7.?3.6:(id==14.?5.:.54))*(.87+.26*seed);
  if(id==8.) {
   float pane=hash(floor(uv*vec2(1.92,1.37)));
   float patina=.25+.24*coarse+.39*vertical+.37*pane;
   emission*=natural*patina*mix(.26,1.,smoothstep(5.,14.,wp.y));
   base*=.072;
   if(wp.y<11.5)emission*=vec3(.61,.79,1.)*.55;
  }
  base*=.15;metal=.01;
 }else if(id==11.){
  metal=0.;rough=.84;
 }else if(id==12.){
  val*=.62+fleck(uv*vec2(.24,9.))*.73;
  rough=.78;metal=0.;
 }else{
  float rust=smoothstep(.65,.81,vertical*.47+a*.42+c*.11+lip*.135);
  if(id==6. || id==9.){
   float stripe=step(.5,fract((uv.x+uv.y)*2.1));
   if(id==6.)base=mix(base,vec3(.017,.018,.016),stripe);
   base=mix(base,vec3(.076,.072,.065),smoothstep(.56,.697,c*.6+b*.4));
  }
  if(id==13.){val*=.72+.29*smoothstep(.27,.37,fract(uv.x*5.));}
  if(id==10.){metal=.72;rough=.37+.21*(c-.5);}
  if(id==5.){
   vec2 q=vec2(uv.x+uv.y,uv.x-uv.y)*13.;
   val*=.77+.31*max(striation(q.x,.095),striation(q.y,.095));
   float gap=length(max(abs(vec2(wp.x-.1,abs(wp.z)-.83))-vec2(.68,.298),vec2(0.)));
   if(abs(wp.y-.25)<.02)val*=mix(1.,.17+.83*smoothstep(.0,.178,gap),wp.z<0.?load_on_beds.x:load_on_beds.y);
   metal=.56;
  }
  base=mix(base,vec3(.14,.055,.021),rust*.69);
  val*=.68+.62*coarse;
  float wear=lip*smoothstep(.33,.68,c*.55+d*.45);
  base=mix(base,vec3(.245,.23,.19),wear*.51);
  rough-=.19*wear;
 }
 ALBEDO=base*val;
 ROUGHNESS=clamp(rough,.12,.93);
 METALLIC=metal;
 SPECULAR=shine;
 EMISSION=emission;

 if(OUTPUT_IS_SRGB) {
  ALBEDO=pow(max(ALBEDO,vec3(0.)),vec3(.49));
  EMISSION=pow(max(EMISSION,vec3(0.)),vec3(.62));
  SPECULAR*=.62;
 }
}
