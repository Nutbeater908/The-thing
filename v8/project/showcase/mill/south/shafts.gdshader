shader_type fog;
void fog(){
 vec3 p=WORLD_POSITION;
 float j=14.16-p.y;
 float x=p.x-1.807*j;
 float z=p.z+1.334*j;
 float from_side=1.-smoothstep(1.06,2.96,abs(x-54.5));
 float from_south=1.-smoothstep(.68,2.13,abs(z-114.));
 float west=1.-smoothstep(1.17,1.98,abs(mod(z,4.)-2.));
 float south=1.-smoothstep(1.55,2.65,abs(mod(x-60.38,5.14)-2.57));
 float window=from_side*west*step(45.,z)*step(z,113.)*smoothstep(4.,8.,abs(z-80.));
 window+=from_south*south*smoothstep(8.,10.,abs(x-80.))*step(abs(x-80.),26.);
 float fog=window*smoothstep(.0,2.41,j)*smoothstep(.1,3.,p.y);
 DENSITY=.00029+.012*fog;
 EMISSION=vec3(.32,.282,.206)*fog;
 ALBEDO=vec3(.73,.767,.812);
}