shader_type spatial;
render_mode unshaded;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 p=local.xy;
	float d=max(-p.y,0.);
	float beam=exp(-1.8*pow(abs(p.x)/(2.+d*.39),2.)-.43*d);
	vec3 steel=vec3(.073,.097,.113);
	steel+=vec3(.35,.293,.185)*beam*smoothstep(-.15,.14,-p.y);
	steel*=1.-.53*smoothstep(3.,3.82,abs(p.x));
	steel*=.89+.12*fract(sin(dot(floor(p*39.),vec2(43.31,14.37)))*8813.);
	ALBEDO=OUTPUT_IS_SRGB ? steel : pow(steel,vec3(2.2));
}
