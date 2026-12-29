shader_type spatial;
#include "res://showcase/combat/contact.gdshaderinc"
render_mode specular_disabled;

// Inputs are metric. Tracks, joints and signs are painted into the two batches.
// The top of the slab remains the walking and projectile surface everywhere.
uniform sampler2D concrete : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable;
uniform sampler2D signs : filter_linear_mipmap, repeat_disable;
uniform bool terrain=false;
uniform vec3 foot=vec3(0.0);
uniform vec3 pad_l=vec3(0.0);
uniform vec3 pad_r=vec3(0.0);
varying vec3 ws;
varying vec3 norm;

void vertex(){
    ws=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    norm=MODEL_NORMAL_MATRIX*NORMAL;
}

float edge(float distance_to_edge,float pixel) {
    return 1.-smoothstep(-pixel,pixel,distance_to_edge);
}
float stripe(float x,float radius,float pixel) {
    return edge(abs(x)-radius,pixel)*min(1.,radius*1.9/pixel);
}
float tile(vec2 p,vec2 pitch,vec2 pixel){
    vec2 joint=abs(fract(p/pitch+.5)-.5)*pitch;
    return max(stripe(joint.x,.016,pixel.x),stripe(joint.y,.016,pixel.y));
}
float box2d(vec2 p,vec2 half_size,vec2 pixel) {
    vec2 d=abs(p)-half_size;
    return edge(d.x,pixel.x)*edge(d.y,pixel.y);
}
float chevron(vec2 p,float size,float px) {
    return edge(abs(p.y)-size,px)*stripe(p.x+abs(p.y)*.82,size*.23,px);
}

vec3 pavement(vec2 p,float grain,vec2 pixel){
    vec2 q=abs(p-vec2(280.,180.));
    vec3 tone=vec3(.566,.59,.57);
    float across=box2d(q,vec2(182.,12.),pixel);
    float along=box2d(q-vec2(175.,0.),vec2(9.,152.5),pixel);
    float crossroad=box2d(q-vec2(68.,0.),vec2(8.,49.5),pixel);
    float south=box2d(p-vec2(280.,320.),vec2(56.,6.),pixel);
    float way=max(max(across,along),max(crossroad,south));
    tone=mix(tone,vec3(.447,.478,.474),way);
    vec2 slab=p-vec2(0.,180.);
    tone*=1.-.16*tile(slab,vec2(5.,5.),pixel)-.09*tile(slab,vec2(25.,25.),pixel);

    // Interrupted road edges and staging chevrons at the two apron exits.
    float side=stripe(q.y-10.8,.115,pixel.y)*across*(1.-max(along,crossroad))*smoothstep(18.,21.,q.x);
    side=max(side,stripe(abs(q.x-175.)-7.9,.115,pixel.x)*along*(1.-across));
    float dashed=stripe(q.y,.095,pixel.y)*edge(abs(fract(p.x/9.)-.5)-.23,pixel.x/9.)*across*smoothstep(16.,18.,q.x);
    float arrow=chevron(vec2(q.y-25.,q.x-157.),2.35,max(pixel.x,pixel.y));
    arrow=max(arrow,chevron(vec2(133.-q.x,q.y-33.),2.35,max(pixel.x,pixel.y)));
    arrow=max(arrow,chevron(vec2(92.-q.x,q.y-5.),1.7,max(pixel.x,pixel.y)));
    tone=mix(tone,vec3(.91,.89,.78),max(dashed,.78*side)*.83);
    tone=mix(tone,vec3(.99,.78,.36),arrow*.84);

    // Recessed rails with flush ties. At long distance resolve to dark ballast.
    float z=abs(p.y-46.)-8.;
    float track=edge(q.x-196.,pixel.x)*edge(abs(z)-2.35,pixel.y);
    float ties=stripe((fract(p.x/1.1)-.5)*1.1,.15,pixel.x)*edge(abs(z)-1.58,pixel.y);
    float rail=abs(z)-.79;
    vec3 bed=vec3(.314,.351,.357)+vec3(.102,.082,.064)*ties;
    bed-=.16*stripe(rail,.16,pixel.y);
    bed+=.45*stripe(rail,.064,pixel.y);
    tone=mix(tone,bed,track);
    tone*=.87+.23*grain;
    tone*=mix(.30,1.,texture(contact,p/vec2(560.,360.)).r)*patrol_contact(p);
    vec3 d=ws-foot;
    vec3 l=ws-pad_l;
    vec3 r=ws-pad_r;
    tone*=1.-.21*exp(-dot(d,d)*.32)-.49*exp(-dot(l,l)*2.3)-.49*exp(-dot(r,r)*2.3);
    return tone;
}

vec3 formwork(vec2 uv,vec2 span,vec2 pixel,float grain,vec3 tint,float index){
    vec2 boundary=.5*span-abs(uv);
    float rim=min(boundary.x,boundary.y);
    float base=uv.y+.5*span.y;
    float cap=.5*span.y-uv.y;
    vec3 color=tint*(.88+.19*grain);
    color*=1.-.15*tile(uv+span*.5,vec2(4.5,2.25),pixel);
    if(abs(norm.y)<.1){
        float face=edge(1.3-cap,pixel.y)*edge(1.2-base,pixel.y);
        float metal=1.-step(.5,index);
        color*=mix(.57,1.,smoothstep(.0,1.8,ws.y));
        color*=1.-.27*edge(base-.62,pixel.y)-.16*edge(cap-.15,pixel.y);
        color*=1.-.13*stripe(cap-.36,.023,pixel.y);
        vec3 band=vec3(.28,.385,.405);
        if(index>=21.)band=vec3(.77,.535,.216);
        if(index>=31.)band=vec3(.57,.385,.289);
        if(index>=39.)band=vec3(.93,.635,.208);
        if(index>=40.){
            float stripe_id=step(.5,fract(cap/14.))*edge(cap-28.,pixel.y);
            color=mix(color,vec3(.62,.31,.235),stripe_id*.83);
        }else if(index>=2.){
            color=mix(color,band,stripe(cap-.78,.29,pixel.y)*.90);
            float w=min(11.,min(span.x*.78,span.y*.99));
            vec2 at=vec2(uv.x,-uv.y-.03*span.y)/vec2(w,w*.625)+vec2(.5);
            vec2 cell=vec2(mod(index,8.),floor(index/8.));
            float ink=texture(signs,(cell+clamp(at,vec2(.015),vec2(.985)))/vec2(8.,5.)).r;
            color=mix(color,vec3(.155,.212,.221),ink*face*.96);
            float shoulder=edge(abs(boundary.x-1.3)-.47,pixel.x)*face;
            color=mix(color,band,.83*shoulder);
            // Large paired arrows direct both western and eastern spawns out
            // of their blind, covered recesses. Left and right are both safe.
            if(index==22. && span.x>50.){
                float mark=chevron(vec2(abs(uv.x)-17.,uv.y),2.6,max(pixel.x,pixel.y));
                color=mix(color,vec3(.205,.272,.269),mark);
            }
        }else if(metal>.5){
            color*=1.-.225*edge(boundary.x-.19,pixel.x);
            float marking=stripe(base-2.25,.7,pixel.y)*step(4.,span.y);
            color=mix(color,vec3(.895,.66,.272),marking*.9);
        }else if(span.y<3.3){
            color=mix(color,vec3(.92,.70,.28),.75*stripe(cap-.42,.16,pixel.y));
        }
    }
    color+=vec3(.067)*(1.-smoothstep(.0,.15,rim));
    return color;
}
void fragment(){
    vec2 pixel=max(fwidth(UV),vec2(.002));
    float grain=texture(concrete,UV/12.).r*.62+texture(concrete,UV.yx/45.).r*.38;
    vec3 c;
    if(terrain){
        c=pavement(ws.xz,grain,pixel);
    }else{
        c=formwork(UV,UV2,pixel,grain,COLOR.rgb,floor(COLOR.a*255.+.5));
    }
    ALBEDO=OUTPUT_IS_SRGB?c:pow(max(c,vec3(.0)),vec3(2.2));
    ROUGHNESS=.98;
}
