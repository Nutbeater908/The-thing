// XZ pairs come from the actual contact_pad transforms. W is the stance weight.
uniform vec4 patrol_feet[6];
uniform int patrol_count=0;
float patrol_contact(vec2 p) {
    float shade=1.0;
    for (int i=0; i<patrol_count; i+=2) {
        vec4 a=patrol_feet[i];
        vec4 b=patrol_feet[i+1];
        vec2 mid=p-.5*(a.xy+b.xy);
        if (dot(mid,mid)>25.) continue;
        float coverage=.22*exp(-dot(mid,mid)*.38);
        for(int j=0;j<2;j++){
            vec4 contact_pad=patrol_feet[i+j];
            vec2 d=p-contact_pad.xy;
            vec2 axis=vec2(cos(contact_pad.z),sin(contact_pad.z));
            vec2 local=vec2(dot(d,axis)*1.12,dot(d,vec2(-axis.y,axis.x))*2.14);
            coverage+=.59*contact_pad.w*exp(-dot(local,local)*2.0);
        }
        shade*=1.-clamp(coverage,0.,.91);
    }
    return shade;
}