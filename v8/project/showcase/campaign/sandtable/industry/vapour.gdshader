shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// One draw for seven plumes. Each puff drifts from its actual stack mouth.
// The simulation supplies the clock, so paused inspection freezes the vapour.
uniform float seconds = 0.0;
varying float age;
varying float steam;
varying float alpha_scale;
varying float variation;

void vertex() {
    steam = INSTANCE_CUSTOM.g;
    variation = INSTANCE_CUSTOM.b * 6.283185;
    alpha_scale = INSTANCE_CUSTOM.a;
    age = fract(INSTANCE_CUSTOM.r + seconds * mix(0.177, 0.108, steam));
    float lift = age * (1.01 - steam * 0.23);
    float phase = variation + age * 5.0;
    vec3 drift = vec3(0.87 * age * age + 0.068 * age * sin(phase),
                      lift + 0.047 * age * sin(phase * 2.),
                     -0.35 * age * age + 0.09 * age * cos(phase));
    float radius = mix(0.136, 0.32, steam) + 0.52 * age + age * sin(phase) * 0.075;
    vec4 centre = VIEW_MATRIX * (MODEL_MATRIX * vec4(0.,0.,0.,1.) + vec4(drift,0.));
    POSITION = PROJECTION_MATRIX * (centre + vec4(VERTEX.xy * radius,0.,0.));
}

void fragment() {
    vec2 u = 2.0 * UV - 1.0;
    float edge = dot(u,u) + .078 * sin(variation + u.y * 7.) * sin(age * 2. + u.x * 9.);
    float opacity = (1.0 - smoothstep(.03,.95,edge)) * smoothstep(.0,.08,age) * (1.0 - smoothstep(.05,1.,age));
    vec3 smoke = mix(vec3(.37,.345,.298),vec3(.675,.648,.589),age);
    vec3 colour = mix(smoke,vec3(.87,.86,.812),steam);
    ALBEDO = mix(colour, pow(colour, vec3(2.2)), float(!OUTPUT_IS_SRGB));
    ALPHA = opacity * alpha_scale;
}
