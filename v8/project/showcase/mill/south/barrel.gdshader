shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "indirect.gdshaderinc"
#include "finish.gdshaderinc"
uniform bool upper_prism=false;
uniform int weather=1;
uniform float highlight=0.;
uniform float verdict=0.;
uniform bool card=false;
uniform bool proof=false;
uniform bool patrol=false;
uniform float sunlight;
uniform bool has_store_paint=false;
uniform sampler2D store_paint : repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool flexible_belt=false;
uniform mat4 belt_end;
varying vec3 pos;
varying vec3 nor;
void vertex(){
 grain_pos=VERTEX;
 grain_n=NORMAL;
 if (flexible_belt) {
    float k=clamp((VERTEX.z-.78943)/.27956,0.,1.);
    VERTEX=mix(VERTEX,(belt_end * vec4(VERTEX,1.)).xyz,k);
    NORMAL=normalize(mix(NORMAL,mat3(belt_end)*NORMAL,k));
 }
 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 nor=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
 vec3 c=pow(max(COLOR.rgb,vec3(.006)),vec3(.454545));
 if (has_store_paint && UV.y > 0.00001) c*=texture(store_paint, UV).rgb;
 c=field_pigment(c);
 vec3 pigment;
 vec3 radiant;
 float gloss;
 enamel(c,pos,normalize(nor),CAMERA_POSITION_WORLD-pos,.56,1.,upper_prism?.55:1.,pigment,radiant,gloss);
 ALBEDO=pigment;
 EMISSION=radiant+vec3(highlight*.06);
 ROUGHNESS=gloss;
 METALLIC=linear_space?.43:.25;
 SPECULAR=linear_space?.46:.2;
}
