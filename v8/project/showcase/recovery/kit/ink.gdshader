shader_type canvas_item;
render_mode unshaded;
float grain(vec2 p){
    vec3 t=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
    t+=dot(t,t.yzx+33.33);
    return fract((t.x+t.y)*t.z);
}
varying vec2 pos;
void vertex(){pos=VERTEX;}
void fragment(){
    float g=grain(floor(pos*1.89));
    float worn=smoothstep(.76,1.,g);
    COLOR.a*=.976-worn*.45-.115*grain(floor(pos*.154));
}
