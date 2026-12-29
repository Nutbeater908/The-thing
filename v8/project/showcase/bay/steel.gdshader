shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 enamel = vec3(1.);
uniform float highlight = 0.;
uniform float verdict = 0.;
uniform float underbody = 0.;
uniform bool card = false;
varying vec3 wp;
varying vec3 wn;

void vertex(){
	wp = VERTEX;
	wn = MODEL_NORMAL_MATRIX*NORMAL;
}
float hash(vec3 x){
	x=fract(x*.1031);
	x+=dot(x,x.yzx+33.33);
	return fract((x.x+x.y)*x.z);
}
void fragment(){
	vec3 n = normalize(wn);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW,0.)).xyz);
	float metal = clamp(UV.y,0.,1.);
	float ao = clamp(UV.x+.035,.12,1.);
	vec3 base=pow(COLOR.rgb,vec3(2.2));
	base *= mix(enamel,vec3(1.),smoothstep(.28,.72,metal));
	float gloss=pow(1.-max(0.,dot(v,n)),3.);
	vec3 key=normalize(vec3(.42,.85,.6));
	vec3 cool=normalize(vec3(-.26,.67,-.85));
	vec3 fill=normalize(vec3(-.91,.18,.27));
	vec3 rose=vec3(1.,.72,.44);
	vec3 sky=vec3(.64,.84,1.);
	vec3 lit=vec3(.195,.237,.284)+.109*n.y;
	lit += vec3(1.35,1.26,1.11)*max(0.,dot(n,key));
	lit += sky*1.05*max(0.,dot(n,cool)) + rose*.71*max(0.,dot(n,fill));
	vec3 r = reflect(-v,n);
	vec3 g = sky*pow(max(0.,dot(r,cool)),19.)*.35 + vec3(1.,.94,.81)*pow(max(0.,dot(r,key)),22.)*.32;
	g+=rose*.27*pow(max(0.,dot(r,fill)),18.);
	g+=vec3(.89,.95,1.)*(.15*smoothstep(.7,.88,r.y)+.19*smoothstep(.85,.97,abs(r.z))*smoothstep(-.1,.45,r.y));
	vec3 c=base*lit*(.78+.22*ao)+g*(.27+.84*metal);
	if(underbody>.0){
		float shoulder=smoothstep(-2.85,-.7,(INV_VIEW_MATRIX*vec4(VERTEX,1.)).y);
		c*=vec3(.94,.99,1.0)*(1.-.29*shoulder);
		c+=pow(max(0.,dot(r,cool)),8.)*vec3(.031,.054,.068);
	}
	c+=gloss*(.022+.143*max(n.y,0.))*sky;
	c*=ao*(.938+.046*hash(floor(wp*162.))+.078*hash(floor(wp*52.)));
	if(card)c*=1.38;
	if(underbody<.5 && UV.y>1.7)c=vec3(.13,.68,.54);
	c*=1.13/(1.+c*.39);
	c+=highlight*(.033+.29*gloss)*vec3(.86,.94,1.);
	if(verdict<0.) c=mix(c,vec3(.87,.19,.036),.28+.36*gloss);
	vec3 display=pow(c,vec3(.454545));
	ALBEDO=OUTPUT_IS_SRGB ? display : c;
}
