// Shared with the refit bench: local metres and the same three enamel scales.
uniform bool open_field=false;
uniform sampler2D dirt : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 grain_pos;
varying vec3 grain_n;

// Paint inserts the selected display-space coat here, before illumination.
vec3 field_pigment(vec3 c) { return c; }

vec3 finish_sample() {
    vec3 nl=abs(normalize(grain_n));
    vec2 st=nl.y>.77?grain_pos.xz:(nl.x>nl.z?grain_pos.zy:grain_pos.xy);
    return vec3(texture(dirt,st*.78).r,texture(dirt,st*6.2).r,texture(dirt,st*19.).r);
}
void enamel(vec3 c, vec3 p, vec3 n, vec3 eye, float m, float ao, float eye_limit,
        out vec3 paint, out vec3 radiance, out float gloss) {
    vec3 g=finish_sample();
    float proximity=1.-smoothstep(12.,44.,length(eye));
    eye=normalize(eye);
    float edge=proximity*smoothstep(.13,.54,length(fwidth(n)))*smoothstep(.39,.68,g.y);
    float rim=pow(1.-clamp(dot(n,eye),0.,1.),3.);
    float grain=.72+.32*g.x+.16*g.y+.08*g.z;
    c*=sqrt(grain)*mix(.77,1.,ao);
    c=mix(c,vec3(.60,.569,.51),edge*.18);
    vec3 bounce=vec3(0.);
    if(!open_field) bounce=indirect(p,n);
    // Real direct light and shadows supply the key. The steelworks uses
    // its baked sky/fixture field; outdoors use the renderer's ambient sky.
    vec3 refl=reflect(-eye,n);
    float strip=smoothstep(.10,.19,refl.y)*(1.-smoothstep(.27,.56,refl.y));
    float band=pow(max(0.,dot(refl,normalize(vec3(-.77,.32,.51)))),14.);
    vec3 glint=vec3(.255,.295,.36)*(strip+.51*smoothstep(.56,.79,refl.y))+
               vec3(.39,.34,.29)*band;
    vec3 shine=glint*(.07+.59*m+.43*rim)*eye_limit;
    vec3 fill=c*(open_field?vec3(.095,.09,.082):bounce*.97+vec3(.085,.072,.058));
    paint=enc(c);
    radiance=enc((fill+.048*rim*eye_limit)*ao)+enc(shine*ao);
    gloss=clamp(.553+.16*(g.x-.5)+.14*(g.y-.5)-.238*m-.12*edge,.19,.68);
}
