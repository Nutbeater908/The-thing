shader_type spatial;
render_mode unshaded, fog_disabled, depth_prepass_alpha;
uniform vec3 ink : source_color = vec3(.32,.95,.67);
void fragment(){
	float e=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	float l=clamp(dot(NORMAL,normalize(vec3(-.32,.77,.59))),0.,1.);
	float shade=(.43+.43*l+.20*e)*(.41+.59*UV.x);
	ALBEDO=ink*shade+vec3(.08*e);
	ALPHA=.62+.32*e;
}
