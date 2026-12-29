shader_type canvas_item;
render_mode unshaded;
// A short pressure pulse along the bottom and sides of the glass.
// No scene texture, displaced pixels, depth changes or camera motion.
uniform float amplitude;
uniform float side;
void fragment(){
    vec2 q=UV*2.-1.;
    float rim=smoothstep(.69,1.23,length(q*vec2(.9,1.)));
    float bias=(.78+.22*side*q.x)*smoothstep(-.92,.93,q.y);
    COLOR=vec4(.063,.053,.041,amplitude*rim*bias);
}
