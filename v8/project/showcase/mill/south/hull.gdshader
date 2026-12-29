shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "indirect.gdshaderinc"
#include "finish.gdshaderinc"
uniform int weather;
uniform sampler2D details : filter_linear_mipmap,repeat_disable;
uniform bool proof;
uniform bool undercarriage;
uniform bool use_welded_atlas=true;
uniform bool patrol;
uniform float sunlight;
varying vec3 world;
varying vec3 wn;

void vertex(){
    grain_pos=VERTEX;
    grain_n=NORMAL;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
    vec3 n=normalize(wn);
    float occ=UV.x*.68;
    if(use_welded_atlas && !undercarriage){
        vec2 coord=vec2(.40699865,.77973082)+grain_pos.xy/vec2(3.4,-2.125);
        vec4 map=texture(details,coord,-.45);
        float match_z=1.-smoothstep(.019,.097,abs(map.g*1.06081-grain_pos.z));
        vec2 slope=map.ba*2.-1.;
        vec3 master=normalize(vec3(-slope.x,slope.y,sqrt(max(0.,1.-dot(slope,slope)))));
        vec3 detail_n=normalize((MODEL_MATRIX*vec4(master,0.)).xyz);
        n=normalize(mix(n,detail_n,match_z*.54*smoothstep(.44,.95,dot(n,detail_n))));
        occ=mix(occ,map.r,match_z);
    }
    NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
    float ao=clamp(1.-occ*(undercarriage?1.22:.86),.31,1.);
    float metal=clamp(UV.y,0.,1.);
    vec3 c=COLOR.rgb;
    c=field_pigment(c);
    if (patrol && !undercarriage) {
        // Two oxide-red identification bands follow the unmodified hull.
        float line = 1.0-smoothstep(.116,.124,abs(grain_pos.y-.194));
        line += 1.0-smoothstep(.023,.030,abs(grain_pos.y-.002));
        float paint = smoothstep(.18,.44,c.r)*(1.0-smoothstep(.74,.98,metal));
        c = mix(c,c*vec3(1.19,.317,.212),clamp(line*paint,0.0,1.0));
    }

    vec3 pigment;
    vec3 radiant;
    float gloss;
    enamel(c,world,n,CAMERA_POSITION_WORLD-world,metal,ao,1.,pigment,radiant,gloss);
    bool optic=!undercarriage && (UV.y>1.1 || COLOR.g-COLOR.r>.28);
    ALBEDO=pigment;
    EMISSION=optic?enc(vec3(.115,.525,.578)):radiant;
    ROUGHNESS=optic?.17:gloss;
    METALLIC=metal*(linear_space?.78:.46);
    SPECULAR=linear_space?.46:.2;
    AO=ao;
    AO_LIGHT_AFFECT=.55;
}
