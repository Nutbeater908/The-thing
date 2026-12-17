shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
vec3 at_pixel(vec2 uv, mat4 inv) {
	float d=textureLod(scene_depth,uv,0.).r;
	vec4 pos=inv*vec4(uv*2.-1.,d*2.-1.,1.);
	return pos.xyz/pos.w;
}
vec3 nearest_slope(vec3 p, vec2 center, vec2 step_uv, mat4 inv) {
	vec3 a=at_pixel(center+step_uv,inv)-p, b=p-at_pixel(center-step_uv,inv);
	return abs(a.z)<abs(b.z) ? a : b;
}
void fragment(){
	vec2 uv=SCREEN_UV, px=1./VIEWPORT_SIZE;
	vec3 p=at_pixel(uv,INV_PROJECTION_MATRIX);
	float occ=0.;
	if(-p.z<36.) {
		vec3 a=nearest_slope(p,uv,vec2(px.x,0.),INV_PROJECTION_MATRIX);
		vec3 b=nearest_slope(p,uv,vec2(0.,px.y),INV_PROJECTION_MATRIX);
		vec3 n=normalize(cross(a,b));
		float phase=6.283185*fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		vec2 d=vec2(cos(phase),sin(phase));
		float radius=clamp(.42*.5*PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y/(-p.z),6.,98.);
		for(int i=0;i<32;i++){
			float f=(float(i)+.5)/32.;
			vec2 q=uv+round(d*(1.65+radius*f*f))*px;
			vec3 v=at_pixel(q,INV_PROJECTION_MATRIX)-p;
			float dist2=max(dot(v,v),.000001);
			float coverage=clamp(dot(n,v)*inversesqrt(dist2)-.068,0.,1.);
			occ+=coverage*(1.-smoothstep(.001,.25,dist2));
			d=mat2(vec2(-.737369,.67549),vec2(-.67549,-.737369))*d;
		}
		occ*=1.-smoothstep(28.,36.,-p.z);
	}
	ALBEDO=vec3(max(.53,exp(-2.17*occ/32.)));
	ALPHA=1.;
}
