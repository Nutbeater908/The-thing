shader_type spatial;
render_mode specular_disabled;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 q=p.xz;
	vec3 t=texture(stone,q/9.).rgb;
	float rad=length(q);
	float detail=1.-smoothstep(9.,24.,rad);
	vec3 base=(t*.48+.025)*vec3(.76,.88,.96);
	float deck = 1.-smoothstep(5.16,5.18,rad);
	base=mix(base,vec3(.13,.157,.168)*(.76+.48*t),deck);
	float a=atan(q.y,q.x);
	float spoke=abs(sin(a*6.))*rad;
	if((spoke<.03 && rad>4.07 && rad<5.18)||abs(rad-4.1)<.036||abs(rad-5.11)<.05)base*=.17;
	if(abs(rad-4.76)<.11 && sin(a*32.+rad*8.)>.04)base=vec3(.59,.38,.12)*(.67+t);
	if(abs(rad-3.95)<.021||abs(rad-5.34)<.032)base=vec3(.41,.395,.305);
	if(min(abs(abs(q.x)-6.),abs(abs(q.y)-6.))<.071 && max(abs(q.x),abs(q.y))<6.05)base=vec3(.48,.337,.12);
	ALBEDO=base*(.42+.58*detail);
}
