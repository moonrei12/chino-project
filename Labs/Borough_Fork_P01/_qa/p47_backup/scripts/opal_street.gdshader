shader_type spatial;
// The public-realm cylinder batch and pavement lights follow the same post order.
uniform bool daylight=false;
uniform float day_energy=4.1;
varying vec3 glass_white;
varying flat float failed;
varying float height;
void vertex() {
    int index = INSTANCE_ID % 4;
    glass_white = index==0 ? vec3(1.,.86,.68) : (index==1 ? vec3(.90,.86,.76) :
                  (index==2 ? vec3(1.,.80,.58) : vec3(.846,.839,.77)));
    failed=COLOR.r<.05 ? 1. : 0.;
    if(daylight)glass_white=pow((COLOR.rgb+.055)/1.055,vec3(2.4));
    height = VERTEX.y;
}
void fragment() {
    float facing = clamp(dot(NORMAL,VIEW),0.,1.);
    float band = 1.0-smoothstep(.23,.5,abs(height));
    float core = (.23+.77*band)*(.5+.5*facing);
    ALBEDO = glass_white*.48;
    EMISSION = glass_white*(.14+1.69*core);
    ROUGHNESS = .34;
    if(daylight){
        ALBEDO=glass_white;
        EMISSION=glass_white*day_energy;
        ROUGHNESS=.7;
    }
    if(failed>.5){
        // Opaque opal diffuser. Only the surrounding street lights and sky remain.
        ALBEDO=vec3(.39,.426,.42)*(.65+.35*band);
        EMISSION=vec3(0.);
        ROUGHNESS=.27+.09*(1.-band);
        SPECULAR=.52;
    }
}
