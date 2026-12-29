shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform vec4 pigment : source_color = vec4(1.);
uniform bool batch = false;
uniform float frame = 0.;
uniform float pixels = 12.;
uniform float bearing = 0.;
varying vec2 film;
varying vec4 dye;

// The original local Y axis and origin are still the world-space trace.
// Expand only the perpendicular axis in view pixels for a stable projected width.
void vertex(){
    float id=batch?floor(INSTANCE_CUSTOM.x*15.+.5):frame;
    float span=batch?INSTANCE_CUSTOM.y*64.:pixels;
    vec4 center=PROJECTION_MATRIX*MODELVIEW_MATRIX[3];
    vec4 axis=PROJECTION_MATRIX*MODELVIEW_MATRIX[1];
    vec2 dir=(axis.xy*center.w-center.xy*axis.w)*VIEWPORT_SIZE;
    dir=length(dir)>.00001?normalize(dir):vec2(1.,0.);
    span*=clamp(VIEWPORT_SIZE.y/900.,.84,2.75);
    vec4 pos=center;
    vec2 st=UV;
    if(id<3.5){
        pos+=axis*VERTEX.y;
        pos.xy+=vec2(dir.y,-dir.x)*VERTEX.x*span*(2./VIEWPORT_SIZE)*pos.w;
        film=(vec2(0.,id*64.)+vec2(1.-UV.y,UV.x)*vec2(511.,63.)+.5)/512.;
    }else{
        if(id==9.||id==10.) {
            // Incoming shell or missile suspended on the recorded path.
            vec2 tangent=vec2(cos(bearing),sin(bearing));
            vec4 flight=PROJECTION_MATRIX*MODELVIEW_MATRIX[0];
            vec2 f=(flight.xy*center.w-center.xy*flight.w)*VIEWPORT_SIZE;
            tangent=length(f)>.00001?normalize(f):tangent;
            pos.xy+=(tangent*(VERTEX.x-.5)+vec2(-tangent.y,tangent.x)*VERTEX.y)*span*(2./VIEWPORT_SIZE)*center.w;
        } else {
            pos.xy+=VERTEX.xy*span*(2./VIEWPORT_SIZE)*center.w;
        }
        film=(vec2(mod(id,4.),floor(id/4.)+1.)*128.+st*127.+.5)/512.;
    }
    POSITION=pos;
    dye=batch?COLOR:pigment;
}
void fragment(){
    vec4 pixel=texture(sheet, film);
    ALBEDO=pixel.rgb*dye.rgb;
    ALPHA=pixel.a*dye.a;
}
