shader_type spatial;
#include "res://showcase/combat/contact.gdshaderinc"
render_mode ambient_light_disabled, specular_disabled, fog_disabled;

uniform sampler2D stone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pavement : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flakes : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seconds;
uniform bool proof;
uniform int kind;
uniform vec4 feet;
uniform vec2 tracks;
uniform vec4 shoe_axes;
uniform float bank;
varying vec3 wp;
varying vec3 wn;
varying vec3 lit;
varying float wet;

float hash21(vec2 p) {
    vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
    q+=dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float field(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1)),f.x),f.y);
}
void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=(MODEL_MATRIX*vec4(NORMAL,0.)).xyz;
}

uniform sampler2D ground : filter_linear,repeat_disable;
uniform sampler2D pool_view : filter_linear,repeat_disable;

uniform bool gantry;
uniform bool cabin;
varying float metallic_surface;
varying float refl_k;
float sq(float a){return a*a;}
float patch(vec2 p){return .48*field(p)+.3*field(p*2.53)+.15*field(p*5.72)+.07*field(p*13.4);}
uniform int weather;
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

void fragment(){
    float finish=UV.y;
    vec3 paint=COLOR.rgb;
    vec3 n=normalize(wn);
    vec3 axis=abs(n);
    vec2 uv=(axis.y>max(axis.x,axis.z))?wp.xz:vec2(axis.x>axis.z?wp.z:wp.x,-wp.y);
    vec3 eye=normalize(CAMERA_POSITION_WORLD-wp);
    vec3 reflected=reflect(-eye,n);
    float dist=length(CAMERA_POSITION_WORLD-wp);
    float angle=clamp(dot(n,eye),0.,1.);
    float fres=sq(sq(1.-angle));
    float screen_y=SCREEN_UV.y;
    float cone=exp(-sq((SCREEN_UV.x-.70)*4.6)-sq((screen_y-.34)*3.9));
    float haze=(bank==2.? .45 : bank==4.? .035 : .0);
    if(bank==2.) haze+=.15*smoothstep(110.,306.,dist)+.17*cone;
    else haze+=.15*smoothstep(34.,83.,dist)+.185*cone*smoothstep(27.,55.,dist);
    haze=clamp(haze,0.,.85);
    vec3 air=mix(vec3(.75,.73,.71),vec3(1.,.843,.665),cone);
    vec3 c=paint;
    vec3 refl=vec3(0.);
    float ao=clamp(UV.x,0.,.99);
    float contact=mix(.68,1.,smoothstep(.01,.57,wp.y));
    float macro=patch(uv*vec2(1.8,.54)+vec2(1.4,finish));
    vec3 ox=texture(rust,uv*vec2(.192,.138)+vec2(finish,.21)).rgb;
    vec3 granular=texture(pavement,uv*vec2(.32,.29)+vec2(.12,finish)).rgb;
    float grit=granular.r;
    float chalk=texture(stone,uv*vec2(.146,.237)).g;
    float pits=texture(flakes,uv*.26).r;
    float deposit=smoothstep(.53,.72,macro*.6+grit*.25+(1.-ox.b)*.15);
    float up=smoothstep(.04,.93,n.y);
    float sky=smoothstep(-.32,.73,reflected.y);
    metallic_surface=.4;
    wet=0.;
    refl_k=0.;
    if(kind==1||kind==5){
        vec3 mask=texture(wear,wp.xz/64.).rgb;
        float fine=texture(flakes,uv*.135).r;
        float gran=texture(pavement,uv*.105).r;
        float stain=patch(uv*vec2(.54,1.07)+vec2(.07,1.3))*.52+.275*patch(uv*vec2(.124,.118))+.13*fine+.075*grit;
        float grit_luma=.067+.386*chalk+.373*gran+.208*fine+.23*stain;
        c*=grit_luma+(.18*grit-.079);
        // Mildly damp aggregate, polished wheel paths and wet patches at the edges.
        if(kind==1){
            float wheel=abs(length(uv-vec2(7.,-10.))-13.+.047*grit);
            float sweep=(1.-smoothstep(.08,.204,wheel)+1.-smoothstep(.106,.201,abs(wheel-.344)));
            float track=abs(mod(wp.z+.24+sq(wp.x-5.)*.0015,3.31)-1.06);
            float ruts=1.-smoothstep(.089,.256,abs(track-.236));
            c*=1.-.36*mask.r-.275*mask.b-.09*ruts*(1.-deposit)-.125*sweep*smoothstep(.32,.63,macro);
            c=mix(c,vec3(.8,.55,.22),mask.g*smoothstep(.26,.54,gran)*.83);
            // Tarred saw cuts, grit lodged in chipped edges and shallow repairs.
            vec2 tile=wp.xz-vec2(2.58,-1.2);
            vec2 cell_id=floor(tile/4.5+.5);
            vec2 offset=tile-4.5*cell_id;
            vec2 joint=2.25-abs(offset);
            float nearest=min(joint.x,joint.y);
            float salt=field(wp.xz*7.8)*.39+.25*fine+.36*macro;
            float chip=smoothstep(.451,.681,salt);
            float dirt=exp(-nearest*11.7)*(.064+chip*.197);
            float seal=1.-smoothstep(.012,.033+chip*.084,nearest);
            c*=1.-dirt-.152*seal;
            float seed=hash21(cell_id+34.12);
            vec2 corner=abs(offset-vec2((seed-.54)*3.1,1.89-seed*1.81));
            float repaired=max(corner.x-.719-seed*.98,corner.y-.49);
            float fill=(1.-smoothstep(-.032,.025,repaired+.087*salt))*step(.743,seed);
            c=mix(c,c.bgr*vec3(.68,.702,.726)*(.83+.46*grit),fill*.94);
            vec2 stain_uv=wp.xz+vec2(-1.,-3.7);
            float swathe=abs(length(stain_uv*vec2(.62,1.))-5.3+macro*.074);
            float curve=1.-smoothstep(.034,.12,abs(swathe-.212));
            c*=1.-.226*curve*smoothstep(.35,.65,salt)*smoothstep(-5.,1.,wp.z);
            float edge_pool=(1.-smoothstep(.07,1.42,abs(wp.z-7.26)))*.087;
            float amount=stain+mask.b*.045+edge_pool-.052*seal-.028*fill;
            wet=smoothstep(.541,.607,amount);
            float clear=smoothstep(.548,.604,amount)*step(.86,n.y);
            c*=1.-.53*wet;
            vec2 wobble=vec2(macro-.5,fine-.38)*mix(.076,.013,clear);
            vec2 grab=clamp((vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+wobble),vec2(.001),vec2(.999));
            vec3 reflection=texture(pool_view,grab).rgb;
            float sun=exp(-sq((SCREEN_UV.x-.733)*8.))*(weather==0?1.:weather==1?.53:0.);
            refl_k=clear*(.35+.65*pow(1.-angle,.75));
            refl=reflection*refl_k*(.53+.29*fres)+vec3(.98,.71,.44)*sun*.022+vec3(.24,.28,.33)*fres*.11;
            c*=1.-refl_k*.38;
        }
        contact=1.;
        vec2 footprint=wp.xz/vec2(80.,64.)+vec2(.5,.75);
        ao=texture(ground,footprint).r*smoothstep(0.,.03,min(min(footprint.x,footprint.y),min(1.-footprint.x,1.-footprint.y)));
        if(kind==1){
            contact*=patrol_contact(wp.xz);
            float truck=length(max(abs(wp.xz-vec2(-11.53,-5.68))-vec2(3.68,.89),vec2(0)));
            contact*=1.-.56*exp(-truck*2.78);
            for(int i=0;i<2;i++){
                vec2 axis=vec2(shoe_axes[i*2],shoe_axes[i*2+1]);
                vec2 rel=wp.xz-vec2(feet[i*2],tracks[i]);
                vec2 diff=vec2(dot(rel,axis)*1.17,dot(rel,vec2(-axis.y,axis.x))*2.18);
                contact*=1.-feet[2*i+1]*.87*exp(-dot(diff,diff)*3.1);
            }
            c*=mix(1.,.79,smoothstep(.68,.96,SCREEN_UV.y));
        }
        refl*=contact;
    }else if(kind==2){
        float sun=exp(-length(reflected-vec3(.298,.14,-.945))*3.75);
        float grime=smoothstep(.43,.74,macro*.63+grit*.23+chalk*.14);
        float horizon=field(vec2(24.*reflected.x,2.))*.15;
        float clouds=field(reflected.xz*6.+reflected.y*4.);
        float high=smoothstep(horizon-.36,horizon+.34,reflected.y+.26*clouds);
        c*=.29;
        refl=mix(vec3(.048,.05,.059),vec3(.173,.235,.27),high)+vec3(.62,.485,.307)*sun;
        if(!cabin){
            float panel=field(floor(uv*vec2(1.17,1.36))*.96);
            float grey=field(reflected.xz*vec2(5.,4.)+reflected.y*vec2(6.,15.));
            refl*=.764+.2*panel+.155*grey;
            refl+=vec3(.081,.092,.103)*smoothstep(.427,.84,grey)*high;
        }
        refl*=.71+.21*finish+.16*high+.12*grit-grime*.22;
        refl+=vec3(.134,.092,.049)*step(.91,field(floor(uv*vec2(1.21,1.6))))*smoothstep(6.,7.,wp.y);
        if(cabin){
            float sky_band=smoothstep(.14,.5,reflected.y+.19*field(vec2(reflected.x*7.,3.))+.26*(wp.y-2.3));
            float frame_mask=1.-smoothstep(.01,.027,abs(wp.x+8.15+.179*(wp.y-2.5)));
            refl+=vec3(.072,.116,.153)*(.96+.36*reflected.y)+sky_band*vec3(.079,.095,.09);
            refl*=1.-.36*frame_mask;
            refl+=vec3(.044,.046,.039)*(1.-smoothstep(.198,.24,wp.y-1.76));
        }
        metallic_surface=.86;
    }else if(kind==3){
        c*=1.18;
    }else if(kind==11){
        c*=.78+.39*macro;
    }else if(kind==12){
        // Running bond, narrow mortar joints filtered at distance.
        vec2 g=vec2(uv.x*3.84,wp.y*11.43);
        float px=max(fwidth(g.y),.001);
        g.x+=mod(floor(g.y),2.)*.5;
        vec2 joint=abs(fract(g)-.5);
        float masonry=max(smoothstep(.431,.5,joint.x),smoothstep(.355,.497,joint.y));
        float kiln=hash21(floor(g)+finish);
        float life=1.-smoothstep(.33,.98,px);
        float wash=field(uv*vec2(1.64,.237)+finish);
        c*=.844+.32*wash+.235*grit+.32*(kiln-.5)*life;
        c=mix(c,vec3(.672,.615,.499),masonry*.558*life);
        c*=.775+.224*smoothstep(1.2,3.78,wp.y+wash);
        metallic_surface=.014;
    }else if(kind==15){
        vec2 q=vec2(wp.x+(wp.x< -33.8?35.759:31.866),wp.y-5.734);
        float l=length(q);
        float a=atan(q.y,q.x)-(wp.x< -33.8?seconds*1.45:seconds*1.12+.42)+l*.46;
        float blade=smoothstep(-.23,.16,sin(6.*a))*(1.-smoothstep(.933,1.04,l));
        c=mix(vec3(.07,.066,.067),vec3(.401,.436,.448)*(.77+.21*grit),blade);
        c=mix(c,vec3(.469,.391,.252),1.-smoothstep(.223,.261,l));
        metallic_surface=.144;
    }else if(kind==16){
        c*=.884+.186*grit;
        // Two dial faces are smaller than a hand in the travelling shot.
        vec2 clock_pos=(wp.xy-vec2(20.288,3.117))/.291;
        vec2 phone_pos=(wp.xy-vec2(24.523,1.771))/.159;
        float cr=length(clock_pos);
        float pr=length(phone_pos);
        if(cr<1. && wp.z> -4.1){
            float mark=smoothstep(.769,.85,cos(12.*atan(clock_pos.y,clock_pos.x)));
            c*=1.-.69*mark*smoothstep(.615,.685,cr);
        }
        if(pr<1. && wp.z> -3.9){
            float hole=max(.0,cos(10.*atan(phone_pos.y,phone_pos.x)));
            c*=1.-.8*hole*(1.-smoothstep(.071,.185,abs(pr-.776)));
        }
        metallic_surface=.09;
    }else if(kind==4){
        // Mill scale, strata at the sheared face, dry reddish oxidation on exposed edges.
        float layers=field(uv*vec2(.87,37.)+vec2(finish,0.));
        float worn=patch(uv*vec2(.79,5.07));
        float pitted=clamp(.51*grit+.34*macro+.24*layers,0.,1.);
        float scale=smoothstep(.408,.693,pitted*.51+.49*worn);
        c=mix(c*vec3(.84,.92,1.08),vec3(.512,.271,.146),scale*.62);
        c*=.68+.31*pitted+.18*layers+.16*grit;
        c*=mix(vec3(1.),ox,.44);
        c=mix(c,vec3(.73,.591,.446),smoothstep(.613,.77,worn)*.44);
        c*=.97+.2*up;
        refl=vec3(.25,.262,.31)*fres*.42;
        metallic_surface=.83;
    }else if(kind==7){
        c*=.53+.45*grit;
        metallic_surface=.04;
    }else if(kind==8){
        c*=.9+.099*grit+.064*macro;
        refl=(.02+fres*.19)*smoothstep(.18,.51,paint.r)*vec3(.77,.825,.93);
        metallic_surface=.67;
    }else if(kind==9){
        c*=.647+.33*grit+.245*field(uv*vec2(1.,47.));
        metallic_surface=.0;
    }else{
        float flow=field(uv*vec2(16.,.73)+finish);
        float oxid=smoothstep(.427,.765,.35*flow+.41*macro+.24*(1.-ox.b));
        float dirt=(1.-smoothstep(.1,2.78,wp.y+macro*.42))*.35;
        c*=mix(vec3(1.),ox,.28);
        c=mix(c,vec3(.277,.135,.077),oxid*.45);
        float streak=smoothstep(.59,.784,flow*.5+grit*.14+macro*.36);
        c*=.778+.28*chalk+.141*grit-streak*.24-dirt;
        if(kind==6){
            float chip=smoothstep(.57,.72,.37*macro+.32*grit+.26*flow+.05*(1.-pits));
            c=mix(c,vec3(.177,.129,.112),chip*.81);
            c*=.97+.1*fres+.048*flow;
            metallic_surface=.56;
        }
        refl=fres*vec3(.124,.136,.156)*.81;
        if(kind==10){c*=.78+.33*grit;refl*=.3;}
    }
    float top=clamp(n.y*.5+.5,0.,1.);
    float occlusion=clamp(1.-ao*(kind==6?.51:.73),.29,1.);
    if(kind==1||kind==5)occlusion=clamp(1.-ao*1.5,.19,1.);
    vec3 amb=(c*mix(vec3(.31,.261,.21),vec3(.637,.732,.841),top)+vec3(.013,.017,.026))*contact;
    if(kind==1)amb*=vec3(.827,.784,.76);
    if(gantry)amb+=paint*vec3(.229,.178,.138)*(.55+.55*macro);
    else if(kind==6)amb+=c*vec3(.072,.089,.1);
    if(kind==8)amb+=paint*vec3(.076,.097,.108);
    // Amber spill stays bound to the dispatch bay.
    vec3 rel=(wp-vec3(-22.8,2.65,-16.48))/vec3(4.37,3.2,6.);
    float glow=exp(-dot(rel,rel));
    vec3 bounce=vec3(.44,.219,.064)*glow*(.29+.98*c.r);
    vec3 office=(wp-vec3(20.27,2.17,-4.335))/vec3(1.686,1.47,1.536);
    float lamp=exp(-dot(office,office));
    vec3 porch=(wp-vec3(23.19,2.721,-3.813))/vec3(1.469,1.653,.993);
    float porch_light=exp(-dot(porch,porch));
    if(kind==12)amb+=c*vec3(.118,.117,.108);
    if(kind==10)amb+=c*vec3(.118,.123,.126);
    if(kind==6&&wp.x< -6.9&&wp.x> -15.8&&wp.z> -7.2&&wp.z< -4.05)amb+=c*vec3(.086,.143,.147);
    if(kind==16)amb+=c*vec3(.177,.136,.091);
    if(!proof){
        bounce+=vec3(.967,.557,.193)*(.381*lamp+.297*porch_light)*(.39+.85*c.r);
        vec3 street=(wp-vec3(25.60,3.44,-4.56))/vec3(1.88,4.08,2.335);
        bounce+=vec3(.297,.231,.155)*exp(-dot(street,street))*(.18+.878*c.r);
        if(kind==3||kind==11)amb=c;
    }else{
        bounce=vec3(0.);
        if(kind==3||kind==11)amb=c*.204;
    }
    if(weather!=0){
        bool dusk=weather==1;
        bool smog=weather==2;
        bool dark=weather==3;
        bool pavement_surface=kind==1||kind==5;
        float lightwell=exp(-sq((wp.x-2.1)*.067));
        float height_mask=1.-smoothstep(3.,27.,wp.y);
        float sky_y=CAMERA_POSITION_WORLD.y<0.?1.-screen_y:screen_y;
        float pin=exp(-sq((SCREEN_UV.x-.704)*5.01)-sq((sky_y-.381)*12.5));
        float amber=exp(-sq((SCREEN_UV.x-.70)*3.45)-sq((sky_y-.371)*6.38));
        float glow_sky=amber*.48+pin*.52;
        vec3 sky_mist=dusk?mix(vec3(.372,.382,.407),vec3(.867,.506,.299),glow_sky):smog?vec3(.501,.534,.525):mix(vec3(.189,.241,.329),vec3(.414,.336,.371),glow_sky*.695);
        air=sky_mist;
        float d=max(.0,dist-23.);
        float density=smog?.01049:dusk?.00655:.00752;
        haze=1.-exp(-d*density*(.66+.32*height_mask));
        if(bank==2.)haze=clamp(haze,smog?.592:.391,smog?.898:.735);
        if(bank==4.)haze=min(.52,haze);
        if(smog){
            // Optical path through smoke depends on elevation as well as
            // height. Keep the distant mill visible above the nearer pipe bridge.
            float low_fog=.39*(1.-smoothstep(3.,46.,wp.y))+.61*smoothstep(.144,.474,sky_y);
            if(bank==2.){
                float ruffle=field(wp.xy*vec2(.026,.067))-.5;
                haze=mix(.395,.673,low_fog)+.187*smoothstep(70.,278.,dist)+.094*ruffle;
            }else if(bank==4.)haze+=.094*low_fog*smoothstep(34.,87.,dist);
            air=mix(vec3(.241,.284,.304),vec3(.448,.477,.462),low_fog);
        }
        if(bank==3.)haze*=.797;
        if(bank==5.)haze=0.;
        float falloff=smoothstep(.05,.37,sky_y);
        if(bank==2.){
            air=mix(air*(smog?.832:.614),air,falloff);
            if(dusk)air+=vec3(.115,.061,.03)*pin;
        }
        vec3 tint=dusk?vec3(.62,.694,.797):smog?vec3(.747,.812,.804):vec3(.38,.482,.654);
        float luma=dot(amb,vec3(.262,.632,.106));
        amb=mix(amb,vec3(luma),smog?.207:.134)*tint;
        if(smog){
            float rimsky=dot(n,vec3(.16,.463,-.615));
            amb+=c*vec3(.221,.264,.265)*max(.0,rimsky)*(.33+.67*lightwell);
            if(bank==2.)amb*=.678;
        }
        if(dark){
            float circuit=1.-smoothstep(.0,2.23,abs(wp.y-14.121));
            float glimmer=1.-smoothstep(.26,2.42,abs(mod(wp.x+11.4,8.4)-4.2));
            if(gantry&&wp.z< -27.&&!proof)amb+=c*vec3(.393,.235,.128)*glimmer*circuit;
        }
        if(gantry)amb*=dusk?vec3(.968,.863,.852):smog?vec3(.959,.904,.796):vec3(.896,.823,.846);
        if(pavement_surface){
            float open_sky=.789+.226*lightwell;
            amb*=open_sky*(dark?.953:smog?1.125:1.);
            amb*=1.-.192*smoothstep(.70,.98,screen_y);
            if(kind==1){
                // Diffuse occlusion under the body also remains under cloud.
                vec2 bl=wp.xz-vec2((feet[0]+feet[2])*.5,(tracks.x+tracks.y)*.5);
                float body=exp(-sq(bl.x*.59)-sq(bl.y*.86))*clamp(feet[1]+feet[3],0.,1.);
                amb*=1.-.398*body;
            }
            refl*=dusk?.812:smog?.804:.925;
        }else{
            refl*=dusk?vec3(.579,.544,.565):smog?vec3(.447,.489,.521):vec3(.179,.235,.325);
            if(kind==2)refl*=.883;
        }
        bounce*=dusk?.888:smog?.62:.993;
        if(!proof){
            if(bank==4.||bank==3.)bounce+=work_light(wp,n,c,wet,metallic_surface,eye)*contact*mix(.44,1.,occlusion)*(dark?1.:smog?.61:.57);
            if(kind==3||kind==11){
                // Emissive glass and industrial bulbs keep their colour.
                bool beacon=paint.g<.5;
                float lum=kind==3?(beacon?.906:1.02):.934;
                amb=c*vec3(1.,.881,.717)*lum;
                if(kind==11)bounce*=.38;
                if(bank==2.&&dark)haze*=.67;
                occlusion=1.;
                haze*=.767;
            }
            if(kind==2&&!cabin&&wp.y>5.){
                float bay_x=wp.x<0.?wp.x+41.:wp.x-41.;
                float side_z=-wp.z-15.;
                float pane_h=wp.x<0.?12.6:10.65;
                vec2 grid=axis.z>axis.x?vec2(floor(bay_x/5.)*2.+step(2.419,mod(bay_x,5.)),floor((wp.y-pane_h+4.23)/1.28)):vec2(floor(side_z/6.)*2.+step(3.13,mod(side_z,6.)),floor((wp.y-pane_h+3.78)/1.24));
                float unit=field(floor(grid)*2.413+vec2(.25,1.754));
                float suite=smoothstep(.546,.77,unit);
                if(wp.z> -65.){
                    float pane=clamp(.73+finish*.24+.28*macro-.17*grit,.6,1.03);
                    vec3 glass=mix(vec3(.816,.53,.26),vec3(.577,.622,.569),smoothstep(.72,.93,unit));
                    bounce+=glass*(dark?.847:smog?.149:.321)*suite*pane;
                    refl*=1.-suite*.67;
                }
            }
        }
    }
    vec3 final_ambient=mix(amb*occlusion+refl*sqrt(occlusion)+bounce,air,haze);
    if(bank==5.)final_ambient=final_ambient*.84+vec3(.009,.011,.016);
    float edge=1.-.095*sq((SCREEN_UV.x-.5)*2.)-.193*smoothstep(.805,1.,screen_y);
    EMISSION=final_ambient*edge;
    ALBEDO=vec3(1.);
    lit=c*(1.-haze)*contact*edge*mix(.78,1.,occlusion);
}
void light(){
    float nl=max(dot(NORMAL,LIGHT),0.);
    float k=smoothstep(0.,.21,nl);
    vec3 warm=vec3(1.,.764,.478);
    float spec=pow(max(dot(reflect(-LIGHT,NORMAL),VIEW),0.),34.);
    vec3 direct=lit*warm*(k*.342+.534*nl);
    if(kind==1||kind==5){
        float sx=dot(normalize(LIGHT.xz),normalize(-VIEW.xz));
        float glint=pow(max(0.,sx),72.);
        direct=lit*warm*.384+warm*glint*(.057+wet*.106);
        if(kind==5)direct*=.55;
    }else direct+=warm*spec*.22*metallic_surface;
    if(kind==2)direct*=cabin?.39:.69;
    if(bank==5.&&kind==8)direct*=.68;
    if(weather==1){
        direct*=vec3(.36,.226,.164);
        if(kind==1||kind==5)direct*=.694;
    }
    DIFFUSE_LIGHT+=ATTENUATION*direct;
}
