shader_type canvas_item;
render_mode unshaded;
// The history viewport retains its last pixel. Source-over blending implements
// a quick rise and exponential decay, without sampling a target while writing it.
uniform float fade = .11;
void fragment(){
	float y=dot(texture(TEXTURE,UV).rgb,vec3(.299,.587,.114));
	COLOR=vec4(vec3(y),mix(fade,1.,min(1.,y*1.42)));
}
