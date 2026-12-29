shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform int weather = 1;
uniform float highlight = 0.;
uniform float verdict = 0.;
uniform bool card = false;
uniform bool proof = false;
uniform bool upper_prism = false;
uniform bool field_steel = false;
varying vec3 metal;
void vertex(){
    metal = COLOR.rgb;
}
void fragment(){
    vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz;
    // Packed GLB vertex colours are linear. Compatibility outputs in display space.
    vec3 c = pow(max(metal,vec3(.006)),vec3(.46));
    float sky = .45+.35*wn.y;
    vec3 fill = proof ? vec3(.59,.64,.7) : (weather == 3 ? vec3(.16,.23,.32) : (weather==2 ? vec3(.49,.55,.59) : vec3(.42,.44,.53)));
    vec3 rim = mix(vec3(.122,.119,.1),vec3(.61,.72,.87),sky)*.074;
    float edge = pow(1.0-clamp(dot(NORMAL,VIEW),.0,1.0),3.0);
    vec3 reflected = (INV_VIEW_MATRIX * vec4(reflect(-VIEW,NORMAL),0.)).xyz;
    float stripe = smoothstep(.20,.57,reflected.y)*(1.-smoothstep(.68,.93,reflected.y));
    vec3 sky_light = vec3(.102,.121,.149)*(stripe+.47*smoothstep(.54,.84,wn.y));
    EMISSION = c*(fill*(sky+.12)+vec3(.24,.217,.19)) + 1.9*rim*edge + sky_light;
    ALBEDO = c*.77;
    // The high prism looks along both tubes at grazing angles. Limit the
    // bright edge term and return the display-space fill to scene linear.
    if(upper_prism || field_steel){
        vec3 steel = c*(fill*(sky+.12)+vec3(.155,.148,.14))+.57*rim*edge+.73*sky_light;
        EMISSION = OUTPUT_IS_SRGB ? steel : pow(max(steel,vec3(0.)),vec3(2.2));
        ALBEDO = (OUTPUT_IS_SRGB ? c : pow(max(c,vec3(.0)),vec3(2.2)))*.54;
    }
    if(card) EMISSION += .64*c;
    EMISSION += highlight*(.035+.24*edge)*vec3(.84,.93,1.);
    if(verdict<0.) EMISSION += vec3(.38,.08,.03);
}
void light(){
    float n = max(dot(NORMAL,LIGHT),0.);
    float h = max(dot(NORMAL,normalize(LIGHT+VIEW)),0.);
    vec3 tint = proof ? vec3(1.) : vec3(.96,.66,.43);
    // Avoid a full white tube when a grazing sun is reflected in dark steel.
    if(field_steel || upper_prism){
        DIFFUSE_LIGHT += (ALBEDO*(n*.60)+vec3(pow(h,38.)*.09))*ATTENUATION*tint;
    }else DIFFUSE_LIGHT += (n*.53+pow(h,38.)*.34)*ATTENUATION*tint;
}
