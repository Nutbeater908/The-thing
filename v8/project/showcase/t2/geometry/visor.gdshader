shader_type spatial;
render_mode ambient_light_disabled,specular_disabled,fog_disabled;
// Smoked glass with a single bright reflection. No stencil paint on these faces.
varying vec3 pos;
void vertex(){
 pos=VERTEX;
}
void fragment(){
 vec3 v=normalize(VIEW);
 vec3 n=normalize(NORMAL);
 vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-v,n),0.)).xyz;
 float g=pow(1.-max(.0,dot(n,v)),3.);
 float prism=smoothstep(.292,.384,r.y)*(1.-smoothstep(.4,.537,r.y));
 float beam=smoothstep(.86,.94,cos((r.x+r.z*.74)*14.91+r.y*2.8));
 bool optic=COLOR.b>COLOR.r;
 vec3 glass=pow(COLOR.rgb,vec3(1.6));
 vec3 env=vec3(.233,.326,.453)*(g*.5+prism*.4+beam*.27);
 vec3 base=glass*(optic?.67:.49)+env+glass*smoothstep(-.4,.5,r.y)*.37;
 float aperture=(pos.z*.527+pos.x*.413+pos.y)*31.2+r.z*.64;
 float sheen=pow(max(.0,cos(aperture)),8.);
 base+=(optic?vec3(.055,.172,.208):glass*.16)*sheen;
 if(!optic)base*=.94+.06*cos(pos.z*411.);
 ALBEDO=glass*.44;
 EMISSION=base;
 if(OUTPUT_IS_SRGB){
  ALBEDO=pow(ALBEDO,vec3(.52));
  EMISSION=pow(EMISSION,vec3(.63));
 }
}
void light(){
 float ring=pow(max(.0,dot(reflect(-LIGHT,NORMAL),VIEW)),32.);
 DIFFUSE_LIGHT+=ATTENUATION*ring*.85*LIGHT_COLOR;
}
