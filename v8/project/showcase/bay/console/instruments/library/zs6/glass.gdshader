shader_type canvas_item;
render_mode unshaded;
uniform vec4 phosphor : source_color = vec4(.39, 1., .57, 1.);
uniform float brightness : hint_range(0.0, 1.6) = 1.0;
uniform float curvature : hint_range(0., .10) = .019;
uniform float scan : hint_range(0., .6) = .26;
uniform float glow : hint_range(0., 1.0) = .63;
uniform float glass : hint_range(0., 1.0) = .53;
uniform float grain : hint_range(0., .1) = .022;
uniform float frequency : hint_range(0., .1) = .009;
uniform float power : hint_range(0.,1.) = 1.;
uniform bool bypass = false;
uniform bool fine = true;
uniform int style = 0;
uniform float oversample=1.;
uniform sampler2D past : filter_linear, repeat_disable;
uniform bool persistence=false;
uniform float trail_floor=.026;
// A drawing area is specified in signal pixels. Other portions keep the tube's normal glow.
uniform vec4 diagram_rect = vec4(0.);
float random(vec2 v){
  vec3 s=fract(vec3(v.xyx)*vec3(.1031,.103,.0973));
  s+=dot(s,s.yzx+33.33);
  return fract((s.x+s.y)*s.z);
}
float intensity(sampler2D t,vec2 u) {
  return dot(texture(t,clamp(u,vec2(.001),vec2(.999))).rgb,vec3(.299,.587,.114));
}
float crosslight(sampler2D t,vec2 u,vec2 d) {
  return .25*(intensity(t,u+vec2(d.x,0.))+intensity(t,u-vec2(d.x,0.))+intensity(t,u+vec2(0.,d.y))+intensity(t,u-vec2(0.,d.y)));
}
void fragment(){
  vec2 q=UV*2.-1.;
  float old=style==2?1.:0.;
  // Fractional sag is measured against the length of each line on the actual display.
  // A change of aspect must not multiply the bow of a horizontal rule on a portrait tube.
  vec2 footprint=max(fwidth(UV),vec2(1.e-6));
  float aspect=footprint.y/footprint.x;
  vec2 bend=min(vec2(.045),curvature*vec2(1./aspect,aspect));
  vec2 uv=.5+.5*q*(1.+bend*q.yx*q.yx);
  uv.y=(uv.y-.5)/max(.002, power)+.5;
  vec2 corner=.145*min(vec2(1.),vec2(1./aspect,aspect));
  vec2 b=.145*((abs(q)-1.)/corner+1.);
  float edge=length(max(b,vec2(0.)))+min(max(b.x,b.y),0.)-.145;
  float mask=1.-smoothstep(-.009,.002,edge);
  float clock=floor(TIME*23.);
  float noise=random(floor(FRAGCOORD.xy)+clock);
  vec2 px=TEXTURE_PIXEL_SIZE*oversample;
  float lines=uv.y/px.y*.67;
  float fade=1.-smoothstep(.38,.89,fwidth(lines));
  float raster=1.-scan*fade*(.5+.5*cos(6.283185*lines));
  float source=intensity(TEXTURE,uv);
  // Resolve subpixel rules against the output pixel, especially on small instruments.
  float minify=smoothstep(.74,1.35,max(footprint.x/px.x,footprint.y/px.y));
  if(minify>0. && style!=0){
    vec2 r=.25*footprint;
    float coverage=.25*(intensity(TEXTURE,uv+r)+intensity(TEXTURE,uv-r)
                       +intensity(TEXTURE,uv+vec2(r.x,-r.y))+intensity(TEXTURE,uv+vec2(-r.x,r.y)));
    source=mix(source,coverage,minify);
  }
  float halo=0.;
  if(fine){
    halo=.63*crosslight(TEXTURE,uv,px*1.16)+.37*crosslight(TEXTURE,uv,px*2.9);
  }
  vec2 local=uv/px-diagram_rect.xy;
  vec2 margin=min(local,diagram_rect.zw-local);
  float drawing=smoothstep(0.,4.,min(margin.x,margin.y));
  // The near and far samples already measure adjacent strokes. No extra texture reads.
  float packed_lines=drawing*smoothstep(.10,.57,halo);
  float spread=1.-.48*drawing-.39*packed_lines;
  float vignette=1.-.16*dot(q,q);
  float light=brightness*(source*(1.08+.13*source)+glow*halo*spread)*raster;
  if(style!=0){
    // Wider horizontal spot, gentle loss of focus at the rim.
    float edge_focus=dot(q,q);
    vec2 radius=px*vec2(.41+.52*old,.26+.26*old)*(1.+(.11+.31*old)*edge_focus);
    float across=.5*(intensity(TEXTURE,uv+vec2(radius.x,0.))+intensity(TEXTURE,uv-vec2(radius.x,0.)));
    float dy=.5*(intensity(TEXTURE,uv+vec2(0.,radius.y))+intensity(TEXTURE,uv-vec2(0.,radius.y)));
    float focus=mix(source,across,(.34+.13*old)*(1.-.43*drawing));
    focus=mix(focus,dy,(.17+.13*old)*(1.-.31*drawing));
    float roll=uv.y/px.y*.50;
    float detail=1.-smoothstep(.37,.66,fwidth(roll));
    float line=1.-detail*(.22+.125*old)*(.5+.5*cos(6.283185*roll));
    float gain=.985+.033*random(floor(uv/px/vec2(7.,2.)))-.012*old;
    vignette-=.047*old*edge_focus;
    float trail=0.;
    if(persistence){
      float prev=texture(past,clamp(uv,vec2(0.),vec2(1.))).r;
      trail=max(0.,prev-focus-trail_floor)*.55;
    }
    float mist=0.;
    if(fine && style==2){
      mist=.58*crosslight(TEXTURE,uv,px*vec2(4.5,3.65))+.42*crosslight(TEXTURE,uv,px*vec2(7.9,6.5));
    }
    float core=focus*(.97-.13*old+(.070+.125*old)*drawing);
    float pen=core+glow*(.67+.32*old)*halo*spread+mist*.30*spread*spread+trail*(1.-.62*packed_lines);
    light=brightness*line*gain*(1.06*pen/(1.+.064*pen));
    light*=1.+old*.018*random(vec2(floor(roll),clock));
  }
  float band=exp(-pow(abs(fract(uv.y*.71-TIME*.19)-.5)*5.,2.));
  light*=1.+frequency*(sin(TIME*30.)+band*1.4+random(vec2(clock,0.)));
  light*=smoothstep(0.,.014,min(uv.y,1.-uv.y))*power;
  vec3 beam=phosphor.rgb*light+vec3(.45,.29,.44)*pow(light*.77,3.);
  if(style!=0)beam=phosphor.rgb*light+vec3(.34,.20,.33)*pow(.65*light,3.);
  vec3 tube=vec3(.007,.018,.018)+phosphor.rgb*power*(.022+.06*vignette*vignette+.009*band);
  float refl=exp(-pow(abs(q.y+.94-q.x*.06+q.x*q.x*.2)*14.,2.))*.092;
  refl+=.085*pow(max(0.,1.-length((q+vec2(.66,.84))*vec2(.83,1.54))),2.);
  refl+=.045*pow(max(0.,1.-abs(edge+.026)*40.),2.);
  vec3 col=(beam+tube)*vignette+vec3(.85,.94,1.)*glass*refl;
  col+=grain*(noise-.45)*(.5+power)*(1.+.62*old);
  if(style==2)col+=power*(glass*vec3(.013,.019,.014)+phosphor.rgb*.02*band);
  col*=1.-.61*smoothstep(-.06,0.,edge);
  if(bypass) col=texture(TEXTURE,UV).rgb;
  COLOR=vec4(mix(vec3(.009,.012,.012),col,mask),1.);
}
