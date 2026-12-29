shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Rays in Frame coordinates meet the same convex half-spaces as armor.gd.
uniform vec4 plane[40];
uniform vec4 film[40];
// Exclusive ends of up to three adjoining castings; one for the M1.
uniform ivec3 cells=ivec3(12);
uniform bool split_hull=false;
uniform vec3 top_lens;
uniform vec3 low_lens;
uniform mat4 local_frame;
uniform bool shell=false;
uniform bool protection=false;
uniform bool explosive=false;
uniform float thickness=0.;
uniform float penetration=0.;
uniform float bounce_cos=0.;
uniform float threshold_mm=2.;
uniform ivec2 optic_first=ivec2(2147483647);
uniform vec2 optic_cost=vec2(0.);
uniform vec2 jet=vec2(0.);
uniform vec3 upper_tint : source_color;
uniform vec3 lower_tint : source_color;
uniform int selected=-2;
uniform vec3 tint : source_color;
varying vec3 pos;
varying vec3 eye;
varying float instrument;
void vertex(){
    pos=(local_frame*vec4(VERTEX,1.)).xyz;
    eye=(local_frame*inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
    instrument=VERTEX_ID>=optic_first.y ? 2. : (VERTEX_ID>=optic_first.x ? 1. : 0.);
    if(split_hull){
        vec3 dp=abs(pos-top_lens);
        vec3 dl=abs(pos-low_lens);
        if(dp.x<.245 && dp.y<.11 && dp.z<.365)instrument=1.;
        if(dl.x<.101 && dl.y<.088 && dl.z<.176)instrument=2.;
    }
}
void fragment(){
    // source_color uniforms are already linear on Forward+. The plate table
    // and legend palette are authored in display space. Shade them together.
    vec3 base=OUTPUT_IS_SRGB ? tint : pow(max(tint,vec3(0.)),vec3(.454545));
    int idx=-1;
    float seam=0.;
    float gap_to_plate=0.;
    if(shell){
        vec3 ray=normalize(pos-eye);
        float first=10000.;
        float lo=-10000.;float hi=10000.;float next=-10000.;
        float dist=length(pos-eye);
        int found=-1;
        for(int j=0;j<40;j++){
            if(j>=cells.z)break;
            float nd=dot(plane[j].xyz,ray);
            float gap=plane[j].w-dot(plane[j].xyz,eye);
            if(nd < -.000001){
                float d=gap/nd;
                if(d>lo){next=lo;lo=d;found=j;}else{next=max(next,d);}
            }else if(nd>.000001){hi=min(hi,gap/nd);}
            else if(gap<0.){hi=-10000.;}
            if(j+1==cells.x || j+1==cells.y || j+1==cells.z){
                if(found>=0 && hi>max(lo,dist) && lo<first){
                    first=lo;
                    idx=found;
                    seam=1.-smoothstep(.001,.012,lo-next);
                }
                lo=-10000.;hi=10000.;next=-10000.;found=-1;
            }
        }
        if(idx>=0){
            base=film[idx].rgb;
            gap_to_plate=first-dist;
        }
    }
    bool lens=shell && instrument>.5 && (idx<0 || gap_to_plate>.0001);
    if(lens){
        base=instrument<1.5 ? upper_tint : lower_tint;
        if(!OUTPUT_IS_SRGB)base=pow(max(base,vec3(0.)),vec3(.454545));
        seam=0.;
    }
    // The heat map uses the same plate envelope and first-hit rule as shoot().
    // Triangle normals are face normals, independent of smooth shading.
    vec3 face=cross(dFdx(VERTEX),dFdy(VERTEX));
    if(protection){
        float cosine=abs(dot(normalize(face),VIEW));
        float mm=thickness;
        if(idx>=0){
            cosine=abs(dot(normalize(pos-eye),plane[idx].xyz));
            mm=film[idx].w;
        }
        if(explosive && !shell)cosine=1.;
        float available=penetration;
        if(lens){
            // A lens has flat resistance. Only armor behind it can ricochet.
            float cost=instrument<1.5 ? optic_cost.x : optic_cost.y;
            if(explosive || idx<0 || penetration<=cost){
                cosine=1.;
                mm=cost;
            }else{
                available-=cost;
                if(jet.x>0.){
                    available*=1.-clamp(jet.y,0.,1.)*min(1.,gap_to_plate/jet.x);
                    if(gap_to_plate>jet.x)available=0.;
                }
            }
        }
        float margin=available-mm/max(.001,clamp(cosine,0.,1.));
        if(penetration<=0. || mm<=0.){base=vec3(.38,.41,.42);}
        else if(cosine<=bounce_cos){base=vec3(.25,.59,.85);}
        else if(abs(margin)<=threshold_mm){base=vec3(.99,.72,.18);}
        else if(margin>0.){base=vec3(.22,.69,.49);}
        else{base=vec3(.91,.29,.18);}
    }
    if(lens)idx=cells.z+(instrument<1.5 ? 0 : 1);
    vec3 n=normalize(NORMAL);
    float rim=pow(1.-abs(dot(n,VIEW)),3.);
    float light=.50+.52*max(dot(n,normalize(vec3(-.38,.78,.53))),0.);
    vec3 rgb=base*light+vec3(.22,.24,.18)*rim;
    if(idx==selected){rgb=mix(rgb,vec3(1.,.72,.04),.40)+vec3(.72,.51,.09)*max(seam,rim);}
    else{rgb=mix(rgb,vec3(.79,.86,.62),seam*.50);}
    ALBEDO=OUTPUT_IS_SRGB ? rgb : pow(max(rgb,vec3(0.)),vec3(2.2));
}
