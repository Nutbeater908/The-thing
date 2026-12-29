shader_type spatial;
render_mode unshaded,depth_draw_never,cull_disabled,fog_disabled;
uniform sampler2D mist:filter_linear_mipmap,repeat_disable;
varying float mode;
varying float life;
varying float rnd;
void vertex(){
 mode=UV2.x;
 float radius=UV2.y;
 rnd=COLOR.r;
 vec3 p=VERTEX;
 float lamp=step(mode,1.);
 life=fract(TIME*(mode>3.5?.109:.038)+COLOR.g);
 if(mode>1.5){
   float scale=mode>3.5?.114:(mode<2.5?.82:1.18);
   float swell=life*(1.4-life);
   p+=vec3((31.*life*life+14.*life+7.*rnd*life),31.*swell,6.*(rnd-.5)*life)*scale;
   radius*=.36+life*1.46;
 }
 vec3 view=(VIEW_MATRIX*vec4(p,1.)).xyz;
 view.z+=lamp*min(.25,radius*.16);
 view.xy+=(UV-.5)*radius;
 POSITION=PROJECTION_MATRIX*vec4(view,1.);
}
void fragment(){
 vec2 uv=UV-.5;
 float d=length(uv)*2.;
 float soft=1.-smoothstep(.0,1.,d);
 vec3 color=vec3(1.,.581,.187);
 float val=.0;
 if(mode<1.5){
   if(mode>.5)color=vec3(.643,.822,1.);
   float streak=exp(-abs(uv.y)*74.)*exp(-abs(uv.x)*6.);
   val=(.126*soft*soft+.233*exp(-d*9.)+.045*streak)*smoothstep(1.12,3.2,-VERTEX.z);
 }else{
   float a=rnd*6.28+life*.62;
   mat2 rot=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
   float f=texture(mist,rot*uv*.61+vec2(.5)).r;
   val=f*soft*smoothstep(.0,.129,life)*(1.-smoothstep(.35,1.,life));
   color=(mode<2.5)?vec3(.181,.206,.234):vec3(.734,.758,.778);
   val*=(mode>3.5)?.079:.256;
 }
 ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
 ALPHA=val;
}