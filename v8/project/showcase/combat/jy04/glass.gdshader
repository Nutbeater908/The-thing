shader_type canvas_item;
render_mode unshaded, blend_disabled;
// One colour read at the original coordinate. No reprojection, blur or
// offsets. Scope marks are drawn after the camera transfer curve.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment(){
    vec3 src=textureLod(picture,SCREEN_UV,0.).rgb;
    float lum=dot(src,vec3(.2126,.7152,.0722));
    vec2 q=abs(2.*UV-1.);
    float edge=dot(q*q,q*q);
    float vig=1.-.24*smoothstep(.12,1.74,edge);
    float shadow=1.-smoothstep(.13,.54,lum);
    float gain=1.+.092*shadow-.042*smoothstep(.74,1.,lum);
    // Passive optics. Phosphor, scan lines and status changes belong on
    // instrument faces only. No time, hit or random signal drives the lens.
    COLOR=vec4(src*vec3(.976,1.,.96)*(vig*gain),1.);
}
