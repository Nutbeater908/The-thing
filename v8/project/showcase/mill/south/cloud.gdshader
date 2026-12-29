shader_type sky;
uniform sampler2D overcast:filter_linear_mipmap,repeat_enable;
uniform bool linear_space=false;
void sky(){
 vec2 st=vec2(fract(atan(EYEDIR.z,EYEDIR.x)/6.2831853),clamp(1.-asin(clamp(EYEDIR.y,0.,1.))/1.570796,.005,.998));
 vec3 deck=textureLod(overcast,vec2(fract(st.x+.221),st.y),1.).rgb;
 float horizon=exp(-max(EYEDIR.y,0.)*6.7);
 float gap=max(.0,dot(EYEDIR,vec3(-.735,.4067,.542)));
 float bloom=pow(gap,6.);
 vec3 tone=mix(deck*vec3(.71,.826,.934)+vec3(.012,.042,.063),vec3(.624,.681,.707),horizon*.88);
 tone+=vec3(.38,.227,.086)*bloom;
 tone+=vec3(1.,.804,.52)*pow(gap,196.)*.258;
 COLOR=linear_space?pow(max(tone,vec3(.0)),vec3(2.2)):tone;
}