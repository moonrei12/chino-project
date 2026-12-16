shader_type spatial;
// The public-realm cylinder batch and pavement lights follow the same post order.
varying vec3 glass_white;
varying float height;
void vertex() {
    int index = INSTANCE_ID % 4;
    glass_white = index==0 ? vec3(1.,.86,.68) : (index==1 ? vec3(.90,.86,.76) :
                  (index==2 ? vec3(1.,.80,.58) : vec3(.846,.839,.77)));
    if(COLOR.r<.05)glass_white=vec3(.006);
    height = VERTEX.y;
}
void fragment() {
    float facing = clamp(dot(NORMAL,VIEW),0.,1.);
    float band = 1.0-smoothstep(.23,.5,abs(height));
    float core = (.23+.77*band)*(.5+.5*facing);
    ALBEDO = glass_white*.48;
    EMISSION = glass_white*(.14+1.69*core);
    ROUGHNESS = .34;
}
