// XY is cloud travel on the street plane, Z sun strength, W material blend.
global uniform vec4 district_fx;

vec3 street_sky(vec3 world, float broad) {
    vec2 q=(world.xz-vec2(.892,1.185)*world.y+district_fx.xy);
    // Finite bands of different wavelengths for slow, broad cloud shadows.
    float cover=.50+.24*sin(dot(q,vec2(.117,.071)))+.19*sin(dot(q,vec2(-.067,.19)))+.08*sin(dot(q,vec2(.26,.17)));
    float cloud=smoothstep(.36,.75,cover)*district_fx.z;
    vec3 value=mix(vec3(1.),vec3(.774,.811,.86),cloud);
    return mix(vec3(1.),value*(1.+vec3(.23,.17,.12)*(broad-.5)),district_fx.w);
}
