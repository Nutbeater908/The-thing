shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "lighting.gdshaderinc"
uniform sampler2D metal_map:filter_linear_mipmap,repeat_enable;
uniform sampler2D wall_map:filter_linear_mipmap_anisotropic,repeat_enable;
void fragment(){
 if(-VERTEX.z<.78 || (-VERTEX.z<1.60 && UV.x>20.5 && UV.x<23.5))discard;
 vec3 n=normalize(norm);
 vec3 ax=abs(n);
 vec2 p=(ax.y>.64)?ws.xz:vec2(ax.z>ax.x?ws.x:ws.z,ws.y);
 float h=ws.y;
 vec3 base=COLOR.rgb;
 float sub=texture(dirt,p*.23).r-.43;
 float wash=texture(dirt,p*vec2(.071,.029)+.193).r-.43;
 vec3 oxid=texture(metal_map,p*.181).rgb;
 float rock=texture(wall_map,p*.175).r-.51;
 float m=floor(UV.x+.5);
 vec2 e=min(UV2,1.-UV2)/max(vec2(.00001),fwidth(UV2));
 float lip=1.-smoothstep(.12,1.31,min(e.x,e.y));
 float fres=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),3.);
 float stain=.4*sub+.62*wash+.59*rock;
 float foot=1.-smoothstep(.0,1.77,h+sub*.51);
 float rough=.79;
 float conductor=0.;
 vec3 glow=vec3(0.);
 float gloss=.287;
 if(m<.5){
   vec2 cell=p*vec2(3.21,8.81);
   float fade=1.-smoothstep(.15,1.37,fwidth(cell.y));
   cell.x+=.5*mod(floor(cell.y),2.);
   float joint=grid(cell,vec2(.017,.046));
   float value=(hash(floor(cell))-.5)*fade;
   vec3 brick=mix(base,vec3(.386,.361,.321),.563);
   base=mix(brick*(.935+value*.18),vec3(.353,.304,.268),joint*.75);
   float rain=smoothstep(.01,.13,wash)*max(0.,1.-abs(h-10.)*.26);
   base*=1.+stain*.42-.10*rain;
   rough=.91;
 }else if(m<3.5){
   vec2 form=p*vec2(.365,.78);
   base*=.98+stain*.65+.067*(hash(floor(form))-.5)-grid(form,vec2(.003,.007))*.12;
   base+=vec3(.03)*lip;
 }else if(m>=17.5&&m<20.5){
   vec2 glass=UV2*vec2(8.,4.);
   float sheet=hash(floor(glass)+floor(COLOR.rg*110.));
   float frame=grid(glass,vec2(.028,.033));
   float lintel=smoothstep(.0,.44,fract(glass.y));
   float interior=(1.-smoothstep(.1,1.2,abs(abs(ws.x-80.)-26.)))*max(0.,-n.x*sign(ws.x-80.));
   interior+= (1.-smoothstep(.1,1.2,abs(abs(ws.z-79.)-35.)))*max(0.,-n.z*sign(ws.z-79.));
   vec3 tint=mix(vec3(.245,.326,.38),vec3(.521,.637,.697),UV2.y*.54+sheet*.46);
   tint+=vec3(.251,.245,.213)*interior;
   if(m==20.||sheet>.987)tint=vec3(.864,.623,.349);
   if(sheet<.042)tint*=.25;
   glow=tint*(1.-frame*.92)*(.78+.12*lintel)*(.84+.31*fres)*(.981+wash*.22);
   base*=.13;
   rough=.362;gloss=.22;
 }else if(m>20.5&&m<23.5){
   glow=(m==21.)?vec3(1.32,.972,.599):base*1.219;
   if(m==23.)glow*=.76+.22*sin(TIME*2.55);
   base*=.11;
 }else{
   float rustmask=smoothstep(.67,.82,oxid.r-oxid.b*.72+wash*.23);
   float cut=clamp(lip*.6+foot+.16,0.,1.);
   base*=.989+(oxid.g-.53)*.16+stain*.275;
   base=mix(base,vec3(.365,.216,.146)*(.961+wash),rustmask*cut*.65);
   base+=vec3(.051,.046,.041)*lip*(.73+oxid.g*.45);
   rough=clamp(.647+sub*.24+.14*rustmask-.164*lip,.27,.88);
   conductor=.13;
   if(m==17.||m==27.){
      float t=m==17.?p.x*5.2:p.y*7.25;
      float wave=fract(t);
      float ramp=smoothstep(.02,.17,wave)-smoothstep(.64,.91,wave);
      base*=mix(1.,.80+.251*ramp,1.-smoothstep(.31,.92,fwidth(t)));
   }
   if(m==26.||m==7.||m==6.){
      rough=m==7.?.339:.503;
      conductor=.31;
      vec3 rv=reflect(-normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz),n);
      glow+=vec3(.099,.123,.151)*pow(clamp(rv.y*.7+.3,0.,1.),6.);
   }
   if(m==11.||m==12.)base*=vec3(.928,.967,1.01);
   if(m==8.||m==24.){rough=.841;gloss=.14;conductor=.01;}
 }
 float ao=mix(.24,1.,UV.y)*(.99-.25*foot);
 base=max(base,vec3(.012))*ao;
 if(m==26.)base=mix(base,vec3(.277,.301,.315)*ao,.23);
 vec3 shade=indirect(ws,n);
 ALBEDO=enc(base);
 EMISSION=enc(base*shade+glow);
 AO=ao;
 ROUGHNESS=rough;
 METALLIC=conductor;
 SPECULAR=gloss;
}