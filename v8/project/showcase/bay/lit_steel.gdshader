shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled;

// The two illuminated modes share the exact same light rig and contact pass.
// In B the original enamel colour, metal channel, grain and orientation stay intact.
uniform samplerCube workshop : filter_linear_mipmap;
uniform bool finish = false;
uniform vec3 enamel = vec3(1.);
uniform float highlight = 0.;
uniform float verdict = 0.;
uniform float underbody = 0.;
uniform bool standard = false;
varying vec3 model_p;
varying vec3 world_n;
varying vec3 world_p;
varying vec3 bounce;
varying vec3 sun_base;
varying vec3 sun_spec;
varying vec3 inspection;

void vertex() {
	model_p=VERTEX;
	vec3 local_n=NORMAL;
	// The heavy rod is a machined cylinder. Preserve end caps and bevels.
	if(finish && underbody>.5 && UV.y>.95){
		vec3 axis=vec3(-.622518,.782605,0.);
		vec3 offset=VERTEX-vec3(-.657386,-3.648787,0.);
		vec3 radial=normalize(offset-axis*dot(offset,axis));
		if(dot(radial,NORMAL)>.982) local_n=radial;
	}
	world_n=MODEL_NORMAL_MATRIX*local_n;
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float sat(float x){return clamp(x,0.,1.);}
float hash(vec3 x){
	x=fract(x*.1031);
	x+=dot(x,x.yzx+33.33);
	return fract((x.x+x.y)*x.z);
}
float field(vec3 p){
	vec3 i=floor(p),d=fract(p);
	d=d*d*(3.-2.*d);
	vec2 a=vec2(1.,0.);
	return mix(
		mix(mix(hash(i),hash(i+a.xyy),d.x),mix(hash(i+a.yxy),hash(i+a.xxy),d.x),d.y),
		mix(mix(hash(i+a.yyx),hash(i+a.xyx),d.x),mix(hash(i+a.yxx),hash(i+1.),d.x),d.y),d.z);
}
float filtered(vec3 p,float rate,float step_size){
	return (field(p*rate)-.5)*(1.-smoothstep(.38,1.45,step_size*rate));
}
// Reflect a finite diffuse light panel. Increasing roughness broadens its
// apparent edges and lowers peak radiance without erasing the physical shape.
vec3 panel(vec3 r, vec3 delta, vec3 u, vec3 v, vec2 half_size, float width, vec3 color) {
	vec3 k=cross(u,v);
	float denom=dot(r,k);
	float face=dot(delta,k);
	float t=abs(face)/max(abs(denom),.01);
	vec3 hit=r*t-delta;
	float blur=.035+width*t;
	vec2 box=abs(vec2(dot(hit,u),dot(hit,v)));
	vec2 factor=half_size/(half_size+blur*.72);
	vec2 fall=1.-smoothstep(half_size-blur,half_size+blur*1.4,box);
	return color*fall.x*fall.y*factor.x*factor.y*smoothstep(0.,.14,denom*sign(face));
}

vec3 reflections(vec3 r,vec3 p,float rough) {
	vec3 extent=vec3(34.,17.,34.);
	vec3 d=p-vec3(0.,9.92,0.);
	vec3 side_sign=mix(vec3(-1.),vec3(1.),step(vec3(0.),r));
	vec3 ray=(side_sign*extent-d)/(side_sign*max(abs(r),vec3(.00001)));
	vec3 local=p+min(min(ray.x,ray.y),ray.z)*r-vec3(0.,-1.45,0.);
	vec3 room=textureLod(workshop,local,clamp(rough*9.+.6,0.,8.)).rgb;
	float grey=dot(room,vec3(.25,.65,.1));
	room=mix(room,vec3(grey),smoothstep(.15,.36,rough)*.76);
	vec3 env=pow(room,vec3(2.2))*mix(2.1,.58,smoothstep(.18,.49,rough)) + mix(vec3(.024,.022,.02),vec3(.16,.191,.219),smoothstep(-.23,.76,r.y));
	float width=rough*rough*.91;
	vec3 x=vec3(1.,0.,0.), y=vec3(0.,1.,0.), z=vec3(0.,0.,1.);
	env+=panel(r,vec3(3.9,8.7,3.2)-p,x,z,vec2(4.7,2.15),width,vec3(6.4,6.05,5.6));
	env+=panel(r,vec3(4.,7.8,-6.1)-p,x,z,vec2(3.45,2.75),width,vec3(4.2,4.5,4.95));
	env+=panel(r,vec3(6.5,3.2,-4.4)-p,y,z,vec2(4.55,2.3),width,vec3(5.5,6.,6.8));
	env+=panel(r,vec3(-4.3,.7,7.5)-p,x,y,vec2(1.01,5.7),width,vec3(6.1,5.9,5.5));
	env+=panel(r,vec3(-5.3,6.4,-2.)-p,x,z,vec2(2.95,6.1),width,vec3(7.2,7.5,8.1));
	env+=panel(r,vec3(-7.7,-.2,1.2)-p,y,z,vec2(5.,.72),width,vec3(2.,2.65,3.1));
	env+=panel(r,vec3(2.1,1.45,-9.3)-p,x,y,vec2(4.9,1.7),width,vec3(3.3,4.,4.85));
	env+=panel(r,vec3(6.8,-1.35,-.1)-p,z,y,vec2(1.28,4.6),width,vec3(3.3,3.1,2.97));
	env+=panel(r,vec3(.75,1.2,9.5)-p,x,y,vec2(3.9,.37),width,vec3(2.05,2.21,2.54));
	return env;
}

void fragment(){
	vec3 n=normalize(world_n);
	vec3 eye=normalize(CAMERA_POSITION_WORLD-world_p);
	float ao=clamp(UV.x+.035,.12,1.);
	// The cabin uses values above 1 for glass and the observation light.
	float metal=clamp(UV.y,0.,1.);
	vec3 base=pow(COLOR.rgb,vec3(2.2))*mix(enamel,vec3(1.),smoothstep(.28,.72,metal));
	float rough=.5;
	vec3 p=model_p;
	float scale=max(length(dFdx(p)),length(dFdy(p)));
	float edge=length(fwidth(n));
	float raise=0.;
	vec3 glow=vec3(0.);
	float grain=.938+.046*hash(floor(p*162.))+.078*hash(floor(p*52.));
	if(finish){
		float cloud=filtered(p,1.65,scale)*.59+filtered(p,4.9,scale)*.39+filtered(p,13.,scale)*.23;
		float patch=filtered(p,23.,scale);
		float pebble=filtered(p,61.,scale);
		float micro=filtered(p,133.,scale);
		float casing=1.-smoothstep(.28,.41,metal);
		float dark=1.-smoothstep(.021,.04,base.g);
		float seal=max(1.-smoothstep(.07,.12,metal),dark);
		float glass=max(smoothstep(.22,.35,COLOR.g-COLOR.r),step(1.1,UV.y)*(1.-underbody));
		float paint=casing*(1.-max(seal,glass));
		float chrome=max(smoothstep(.91,.95,metal),float(standard && COLOR.r>.60))*(1.-glass);
		float rubber=1.-smoothstep(.01,.04,metal);
		float rough_cast=smoothstep(.34,.5,metal)*(1.-smoothstep(.62,.77,metal));
		float polished=smoothstep(.61,.83,metal);
		float lip=smoothstep(.058,.47,edge)*(1.-smoothstep(.021,.068,scale));
		float rub=smoothstep(.035,.33,patch+cloud*.47+pebble*.31)*lip*paint;
		float cavity=(1.-ao)*(1.-ao);
		float dirt=smoothstep(.15,.78,cavity+.42*cloud+.17*patch);
		float water=filtered(p*vec3(3.8,.32,4.2),4.7,scale*3.8);
		rough=mix(.51,.36,polished)+.04*rough_cast;
		rough=mix(rough,.46+cloud*.155+patch*.086+pebble*.09,paint);
		rough=mix(rough,.74,seal);
		base*=1.+(.41*cloud+.093*patch+.05*pebble+.07*water)*(.63+.37*paint);
		base=mix(base,base*vec3(.45,.41,.36),dirt*.63);
		base=mix(base,vec3(.235,.225,.193),rub*.65);
		rough=mix(rough,.32,rub);
		metal=mix(metal,.78,rub);
		// Chrome rod axis is local, so marks turn with each individual leg.
		float along=dot(p,normalize(vec3(-.6225,.7826,0.)));
		float fine=filtered(vec3(along*7.,p.z,p.x),53.,scale*7.);
		rough=mix(rough,.199+fine*.07+patch*.036,chrome);
		base=mix(base,vec3(.524,.536,.524)*(1.+cloud*.12),chrome);
		metal=mix(metal,.965,chrome);
		float dust=(1.-smoothstep(-4.95,-4.5,p.y))*underbody;
		base=mix(base,vec3(.026,.023,.021)+vec3(.034,.025,.015)*(cloud+.33),rubber);
		base+=max(0.,dust*(.52+cloud)*.026)*vec3(1.,.81,.62);
		rough=mix(rough,.195,glass);
		glow=glass*(underbody>.5 ? vec3(.33,.86,.71) : step(1.7,UV.y)*vec3(.13,.68,.54));
		raise=(pebble*.00042+patch*.00097+micro*.00035)*(.27+.63*paint+.64*rough_cast+.55*rubber)*(1.-.91*chrome);
		grain=1.;
	}
	vec3 a=dFdx(world_p),b=dFdy(world_p);
	vec3 t=cross(b,n),s=cross(n,a);
	float jac=dot(a,t);
	vec3 slope=(dFdx(raise)*t+dFdy(raise)*s)*sign(jac)/max(.000001,abs(jac));
	n=normalize(n-clamp(slope,vec3(-.07),vec3(.07)));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	vec3 r=reflect(-eye,n);
	float facing=sat(dot(n,eye));
	vec3 fres=mix(vec3(.04),base,metal);
	float sheen=pow(1.-facing,5.);
	vec3 response=fres+(max(vec3(1.-rough),fres)-fres)*sheen;
	vec3 from_roof=mix(vec3(.135,.122,.107),vec3(.52,.59,.665),smoothstep(-.68,1.,n.y));
	vec3 north=normalize(vec3(-5.3,6.4,-2.)-world_p);
	vec3 side=normalize(vec3(2.1,1.45,-9.3)-world_p);
	vec3 door=normalize(vec3(-7.7,-.2,1.2)-world_p);
	vec3 task=normalize(vec3(6.5,3.2,-4.4)-world_p);
	vec3 strip=normalize(vec3(-4.3,.7,7.5)-world_p);
	vec3 illum=from_roof + vec3(.65,.729,.845)*sat(dot(n,north))
		+vec3(.48,.61,.79)*sat(dot(n,side))+vec3(.23,.287,.34)*sat(dot(n,door))
		+vec3(.49,.61,.79)*sat(dot(n,task))+vec3(.39,.372,.35)*sat(dot(n,strip));
	float shade=mix(1.,1.-.37*smoothstep(-3.15,-.77,world_p.y),underbody);
	float exposed=ao*shade;
	vec3 diffuse=base*(1.-.84*metal);
	vec3 env=reflections(r,world_p,rough);
	float roof_light=smoothstep(-1.5,2.85,world_p.y);
	vec3 edge_light=vec3(.31,.353,.394)*pow(1.-facing,3.)*sat(dot(n,north)+.27);
	bounce=(illum*diffuse*exposed+env*response*exposed*exposed*(1.18-.58*rough)+edge_light*exposed+glow)*grain;
	// The upper armour already faces the key. Keep its fill near the
	// midtone of the painted legs, retaining the roof panel reflections.
	bounce*=mix(.87,mix(.92,1.17,underbody),roof_light);
	sun_base=diffuse*mix(.33,1.,ao)*grain;
	sun_spec=response*(1.-rough*.74)*ao;
	inspection=vec3(highlight,verdict,rough);
	ALBEDO=vec3(1.);
}

void light(){
	float nl=max(dot(NORMAL,LIGHT),0.);
	float rough=inspection.z;
	float width=.055+rough*rough*.81;
	float h=clamp(dot(normalize(LIGHT+VIEW),NORMAL),0.,1.);
	float peak=width*width/(max(.001,1.-h*h+h*h*width*width));
	vec3 reflected=sun_spec*min(3.5,peak*peak/width)*.61;
	vec3 direct=(sun_base+reflected)*nl*vec3(1.42,1.365,1.27);
	vec3 c=bounce+direct*mix(.18,1.,ATTENUATION);
	float rim=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
	c=c*1.24/(1.+c*.69);
	c+=inspection.x*(.045+.34*rim+.35*smoothstep(.34,.76,rim))*vec3(1.,.79,.43);
	if(inspection.y<0.) c=mix(c,vec3(.87,.19,.036),.28+.36*rim);
	DIFFUSE_LIGHT+=max(c,vec3(0.));
}
