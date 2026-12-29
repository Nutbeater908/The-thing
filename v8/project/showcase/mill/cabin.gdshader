shader_type spatial;
render_mode ambient_light_disabled,specular_disabled,fog_disabled;
uniform int weather;
uniform sampler2D details : filter_linear_mipmap,repeat_disable;
uniform bool proof;
uniform bool undercarriage;
uniform bool use_welded_atlas=true;
uniform bool patrol;
uniform float sunlight;
varying vec3 world;
varying vec3 object;
varying vec3 wn;
varying vec3 direct_color;
varying float gloss;
float hash21(vec2 p) {
    vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
    q+=dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float field(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1)),f.x),f.y);
}

float pool(vec3 d){
    return exp(-dot(d,d));
}
// Broad pools are tied to fixtures, never to the camera.
vec3 work_light(vec3 pos,vec3 normal,vec3 base,float wetness,float metal,vec3 eye){
    float up=clamp(normal.y*.7+.56,.03,1.);
    float apron=pos.y<.32?1.:0.;
    float power=weather==3?1.27:weather==2?.514:.638;
    vec3 orange=vec3(1.,.538,.186);
    vec3 bone=vec3(.745,.842,.864);
    vec3 illum=vec3(0.);
    float spill=0.;
    if(pos.x<6.){
        // The two bay lintel fixtures and pole over the delivery lane.
        float shutter=pool((pos-vec3(-22.8,4.467,-13.97))/vec3(4.73,3.68,3.9));
        float delivery=pool((pos-vec3(-14.17,3.64,-12.3))/vec3(5.67,7.94,8.4));
        float shelter=pool((pos-vec3(-25.69,1.18,-5.36))/vec3(5.9,9.2,5.83));
        illum+=mix(bone,orange,.36)*shutter*.258+orange*.221*delivery+bone*.282*shelter;
        spill+=apron*(.41*shutter+.25*delivery+.29*shelter);
    }
    if(pos.x>7.){
        float house=pool((pos-vec3(20.27,1.7,-3.916))/vec3(1.65,1.76,2.23));
        float step_light=pool((pos-vec3(23.16,1.29,-3.517))/vec3(1.37,1.83,1.77));
        float roadway=pool((pos-vec3(25.60,.37,-4.96))/vec3(3.97,5.38,4.19));
        illum+=orange*(.483*step_light+.174*house+.48*roadway);
        illum+=bone*.236*pool((pos-vec3(24.63,4.12,-27.47))/vec3(6.28,8.11,8.071));
        spill+=apron*(.61*step_light+.25*house+.423*roadway);
    }
    if(pos.z< -24.&&pos.z> -51.){
        float dx=mod(pos.x+7.2+4.2,8.4)-4.2;
        float spots=pool(vec3(dx/3.9,(pos.y-5.9)/9.87,(pos.z+37.17)/4.33));
        illum+=mix(bone,orange,.54)*.369*spots;
    }
    // Blue-green yard spill from the mast and sodium cross-light, shaped
    // along the direction of the fixtures into the open centre of the yard.
    if(pos.y<12.&&pos.z> -36.){
        float aisle=pool((pos-vec3(-5.1,1.35,-3.76))/vec3(6.88,6.2,6.48));
        float span=pool((pos-vec3(11.1,1.041,-7.56))/vec3(6.361,5.35,7.928));
        vec3 reflected_dir=reflect(-eye,normal);
        float filament=pow(clamp(dot(reflected_dir,normalize(vec3(-13.8,11.91,-20.4)-pos)),0.,1.),46.);
        float trail=pow(clamp(dot(reflected_dir,normalize(vec3(25.2,11.91,-30.4)-pos)),0.,1.),32.);
        illum+=bone*aisle*.42+orange*span*.474;
        illum+=(.053+wetness*.295)*(.94*bone*filament+.847*orange*trail);
    }
    float shine=pow(1.-max(.0,dot(normal,eye)),3.);
    return power*(illum*(.085+base*(.71+.26*up)+metal*.09*shine)*up+orange*spill*(.122+.376*wetness));
}


void vertex(){
    object=VERTEX;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=(MODEL_MATRIX*vec4(NORMAL,0.)).xyz;
}
void fragment(){
    vec2 coord=vec2(.40699865,.77973082)+object.xy/vec2(3.4,-2.125);
    vec4 map=texture(details,coord,-.45);
    float match_z=1.-smoothstep(.019,.097,abs(map.g*1.06081-object.z));
    if(undercarriage || !use_welded_atlas) match_z=0.;
    vec2 slope=map.ba*2.-1.;
    vec3 master=normalize(vec3(-slope.x,slope.y,sqrt(max(0.,1.-dot(slope,slope)))));
    vec3 detail_n=normalize((MODEL_MATRIX*vec4(master,0.)).xyz);
    vec3 orig_n=normalize(wn);
    vec3 n=normalize(mix(orig_n,detail_n,match_z*.54*smoothstep(.44,.95,dot(orig_n,detail_n))));
    NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
    vec3 v=normalize(CAMERA_POSITION_WORLD-world);
    vec3 r=reflect(-v,n);
    float occ=mix(UV.x*.68,map.r,match_z);
    float ao=clamp(1.-occ*(undercarriage?1.22:.86),.31,1.);
    float metal=clamp(UV.y,0.,1.);
    float f=clamp(dot(n,v),0.,1.);
    float rim=pow(1.-f,3.);
    float top=smoothstep(-.91,.95,n.y);
    vec2 uv=object.xy+vec2(object.z*.52,object.z*.37);
    float blot=field(uv*8.1)*.7+field(uv*vec2(42.,3.7))*.3;
    vec3 c=COLOR.rgb*(.927+.143*blot);
    if (patrol && !undercarriage) {
        // Two oxide-red identification bands follow the unmodified hull.
        float line = 1.0-smoothstep(.116,.124,abs(object.y-.194));
        line += 1.0-smoothstep(.023,.030,abs(object.y-.002));
        float paint = smoothstep(.18,.44,c.r)*(1.0-smoothstep(.74,.98,metal));
        c = mix(c,c*vec3(1.19,.317,.212),clamp(line*paint,0.0,1.0));
    }
    vec3 tone=weather==3?vec3(.738,.797,.922):weather==2?vec3(.909,.962,1.):weather==1?vec3(.906,.883,.924):vec3(1.,.954,.911);
    float wash=smoothstep(-.2,.9,dot(n,normalize(vec3(.42,1.,.7))));
    vec3 amb=c*mix(vec3(.342,.29,.26),vec3(1.21,1.229,1.258),top)*(.925+.35*wash);
    amb+=vec3(.019,.023,.03);
    vec3 sky=mix(vec3(.055,.052,.046),vec3(.223,.274,.339),smoothstep(-.25,.59,r.y));
    float glint=pow(max(0.,dot(r,normalize(vec3(.05,.85,.63)))),16.);
    amb+=sky*(.07+metal*.185+.41*rim)+(.039+.087*metal)*glint;
    amb*=tone*mix(.87,1.,sunlight);
    float sky_top=smoothstep(.28,.94,n.y);
    vec3 edge_sky=mix(vec3(.102,.128,.176),vec3(.245,.148,.08),float(weather<2)*sunlight);
    amb+=edge_sky*(sky_top*.31+rim*.11);
    float master_edge=clamp(length(fwidth(map.r))*.71,0.,.53);
    amb*=1.-master_edge*match_z*.51;
    vec3 bounce=vec3(0.);
    if(!proof && weather!=0){
        bounce=work_light(world,n,c,.02,metal,v)*(weather==1?.36:weather==2?.33:.86);
    }
    float fade=weather==3?.81:weather==2?.94:1.;
    amb*=fade*(1.-smoothstep(.5,.92,n.y)*.167);
    if(UV.y>1.7)amb=vec3(.07,.724,.57);
    vec3 rim_color=weather==3?vec3(.48,.597,.827):weather==2?vec3(.57,.64,.68):vec3(.85,.683,.53);
    float high=smoothstep(.5,.93,n.y);
    if(undercarriage){
        float polished=smoothstep(.897,.962,metal);
        float grain=field(uv*135.0);
        amb*=mix(.91,1.02,top)*(.854+.19*blot+.105*grain);
        float band=smoothstep(.54,.68,abs(r.z))*(1.-smoothstep(.77,.927,abs(r.z)));
        float strip=pow(max(0.,dot(r,normalize(vec3(.54,.63,.54)))),23.);
        vec3 chrome=vec3(.114,.122,.135)+vec3(.27,.288,.31)*smoothstep(-.27,.18,r.y);
        chrome+=vec3(.88,.86,.81)*(strip*.81+band*.71+glint*.52);
        chrome*=tone*mix(.79,1.1,sunlight);
        amb=mix(amb,chrome,polished);
        c*=mix(1.,.16,polished);
    }
    EMISSION=(amb+bounce+high*rim_color*.082)*ao;
    direct_color=c*(.72+.28*ao);
    gloss=metal;
    ALBEDO=vec3(1.);
}
void light(){
    float nl=max(dot(NORMAL,LIGHT),0.);
    vec3 warm=vec3(1.,.764,.478);
    float spec=pow(max(dot(reflect(-LIGHT,NORMAL),VIEW),0.),32.);
    vec3 contribution=warm*(direct_color*(smoothstep(.0,.18,nl)*.39+nl*.62)+spec*gloss*.33);
    if(weather==1)contribution*=vec3(.63,.5,.407);
    DIFFUSE_LIGHT+=ATTENUATION*contribution*.47;
}
