shader_type canvas_item;
render_mode unshaded;
// No screen copy, no sampling scene pixels, no movement of optics or HUD.
// The outer glass has a metal lip. It rings briefly in the impacted sector.
uniform vec2 bearing;
uniform float age;
uniform float level;
uniform float phase;
uniform int kind; // 0 external, 1 stopped, 2 glanced, 3 pierced, 4 internal damage
void fragment() {
    vec2 q=UV*2.-1.;
    float edge=max(abs(q.x),abs(q.y));
    float rim=smoothstep(.60,1.,edge);
    float deflect=float(kind==2);
    float cut=float(kind>=3);
    float rattle=sin(age*78.)*exp(-age*16.);
    float angle=dot(q,vec2(-bearing.y,bearing.x));
    float facing=dot(q,bearing);
    float sweep=angle+deflect*(.28-1.45*age);
    float sector=smoothstep(.34,.93,facing)*exp(-sweep*sweep*(1.65+4.*deflect));
    float core=exp(-sweep*sweep*12.);
    float lip=1.-smoothstep(.0005,.005,abs(1.-edge-.014-.007*rattle));
    float track=1.-smoothstep(.0,.003,abs(1.-edge-.026-.004*rattle));
    float ridges=step(.52,fract(sweep*43.+phase));
    float echo=.74+.26*cos(age*65.);
    float steel=rim*(.33+.36*core)*echo+lip*.66+track*.48*ridges;
    vec3 paint=mix(vec3(.95,.55,.17),vec3(1.,.235,.074),cut);
    if(kind==0)paint=vec3(.72,.57,.37);
    if(kind==2)paint=vec3(.81,.84,.73);
    vec3 color=mix(paint,vec3(.99,.92,.72),lip*.4);
    float alpha=sector*level*steel*smoothstep(.59,.65,edge);
    COLOR=vec4(color,min(.86,alpha));
}
