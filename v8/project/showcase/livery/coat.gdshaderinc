// x = scheme, y = mask family, z = assembly-unit conversion, w = mirror phase.
// The bind-space position stays attached to the piece during aiming and gait.
instance uniform vec4 tt_coat = vec4(0.);
varying vec3 tt_pos;
varying float tt_mask;

float tt_mask_for(vec3 rgb, float channel, float kind) {
    // An explicit plain panel can be primed independently of its old finish.
    if (kind>3.5) return 1.;
    if (kind<.5) return 0.;
    float green=rgb.g-rgb.b;
    if (kind>2.5){
        // SS.11 and R04 use linear colours rather than the chassis' display values.
        return step(.021,green)*step(rgb.r,rgb.g+.014)*step(.07,rgb.g);
    }
    if (channel>.705 || channel<.145 || rgb.g-rgb.r>.13 || rgb.b>rgb.g+.028) return 0.;
    if (kind>1.5) return step(.341,rgb.g)*step(rgb.g,.54)*step(channel,.23);
    return smoothstep(.016,.044,green)*smoothstep(.158,.225,rgb.g);
}

float tt_rand(vec2 p){
    vec3 q=fract(p.xyx*vec3(.21379,.29371,.17432));
    q+=dot(q,q.yzx+16.79);
    return fract(q.x*q.y+q.z);
}
float tt_noise(vec2 p){
    vec2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(tt_rand(i),tt_rand(i+vec2(1,0)),f.x),
        mix(tt_rand(i+vec2(0,1)),tt_rand(i+vec2(1,1)),f.x),f.y);
}
float tt_step(float v,float edge,float width){
    return smoothstep(edge-width,edge+width,v);
}
vec3 tt_mixcoat(vec3 old, bool linear_rgb) {
    if (tt_coat.x<.5 || tt_mask<=.001) return old;
    vec3 p=tt_pos;
    vec2 q=vec2(p.x+.62*p.z-.15*p.y,p.y+.39*p.x-.64*p.z);
    vec3 paint;
    float aa=clamp(.53*length(fwidth(q)),.003,.09);
    // Oversprayed khaki, cream and ochre. Preserve large quiet planes.
    if (tt_coat.x<1.5){
        q=q*vec2(.93,1.63)+vec2(2.54,5.27);
        float patches=tt_noise(q)*.74+tt_noise(q*2.45)*.26;
        paint=mix(vec3(.673,.566,.391),vec3(.517,.397,.263),tt_step(patches,.654,.064+aa));
        paint=mix(paint,vec3(.787,.699,.523),1.-tt_step(patches,.343,.069+aa));
    } else if(tt_coat.x<2.5){
        // Large stencilled, intersecting blocks on a concrete-grey ground.
        vec2 st=vec2(p.x+.534*p.z+.045*p.y,p.y+.56*p.z-.072*p.x);
        st+=vec2(.32,.21);
        vec2 slab=st*vec2(1.05,1.68);
        slab.x+=floor(slab.y)*.378;
        float pane=tt_rand(floor(slab));
        vec2 l=fract(slab);
        float fold=tt_step(l.x-.435*l.y,.238,aa);
        float wedge=tt_step(l.y+.27*l.x,.358,aa);
        vec3 slate=vec3(.222,.265,.286);
        vec3 grey=vec3(.458,.492,.49);
        vec3 ash=vec3(.654,.656,.601);
        vec3 mist=vec3(.354,.391,.408);
        paint=pane<.20?slate:(pane<.52?grey:(pane<.707?ash:mist));
        if(pane>.80)paint=mix(slate,grey,fold);
        else if(pane>.22 && pane<.42)paint=mix(ash,grey,wedge);
        else if(pane<.14)paint=mix(mist,slate,fold);
    } else {
        // Olive ground, moss, umber and near-black ribbons.
        q=q*vec2(1.7,2.16)+vec2(1.83,7.45);
        vec2 sw=vec2(tt_noise(q*1.37),tt_noise(q.yx*1.2+6.7))-.5;
        vec2 u=q+sw*.613;
        float moss=.71*tt_noise(u)+.29*tt_noise(u*2.5);
        float earth=.72*tt_noise(u.yx*.87-1.63)+.28*tt_noise(u*2.1+8.5);
        paint=mix(vec3(.345,.394,.232),vec3(.186,.257,.171),tt_step(moss,.492,.014+aa));
        paint=mix(paint,vec3(.359,.267,.186),tt_step(earth,.59,.012+aa));
        paint=mix(paint,vec3(.111,.139,.111),tt_step(.63*moss+.37*(1.-earth),.64,.009+aa));
    }
    vec3 display=linear_rgb?pow(max(old,vec3(.0001)),vec3(.454545)):old;
    float luminance=dot(display,vec3(.275,.615,.11));
    float relief=clamp(.74+.68*luminance,.81,1.15);
    vec3 finish_color=paint*relief;
    return mix(old,linear_rgb?pow(finish_color,vec3(2.2)):finish_color,tt_mask);
}

// Field shaders add sky and key light to a display-coded base. Forward+
// consumes linear light, while the workshop already has its own conversion.
vec3 tt_fieldcoat(vec3 old) {
    if (tt_coat.x<.5 || tt_mask<=.001) return old;
    vec3 base=tt_mixcoat(old,false);
    float gain=tt_coat.x<1.5?.805:.89;
    vec3 coat=base*gain;
    if (!OUTPUT_IS_SRGB) coat=pow(coat,vec3(2.2));
    return mix(base,coat,tt_mask);
}
