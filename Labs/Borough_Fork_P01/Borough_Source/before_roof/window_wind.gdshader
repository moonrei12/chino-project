shader_type spatial;
render_mode cull_disabled;
uniform bool wind=true;
uniform bool sill=false;
uniform float moment=0.;
varying vec2 cloth;
varying float fold;

void vertex(){
    float t=moment;
    float side=UV.x>1.5 ? 1. : -1.;
    cloth=vec2(UV.x-(side>0.?2.:0.),1.-UV.y);
    float u=cloth.x;
    float loose=1.-cloth.y;
    float gust=pow(.5+.5*cos(1.0472*t-.44),3.);
    float wave=sin(4.3*t-3.8*loose+1.87*side+u*1.52);
    float ripple=sin(7.38*t+5.2*cloth.y+u*4.6+side);
    fold=.5+.5*cos(19.2*u+.75*cloth.y);
    if(wind){
        if(sill){
            float edge=smoothstep(.32,1.,loose);
            VERTEX.y+=edge*(.025+.055*gust)*(.72+.61*wave);
            VERTEX.x+=.026*edge*ripple;
        }else{
            // Bend around the sash, leaving the upper seam pinned.
            float freedom=smoothstep(.04,1.,loose)*(.44+.56*u);
            float lift=(.12+.32*gust+.108*wave+.036*ripple)*freedom;
            VERTEX.z+=lift;
            VERTEX.x+=freedom*(.125*wave-.124*side*gust+.03*ripple);
            VERTEX.y+=.49*lift*lift+.055*freedom*(1.+ripple);
            NORMAL=normalize(NORMAL+vec3(0.,lift*.85,.11*ripple*freedom));
        }
    }
}
void fragment(){
    if(!FRONT_FACING)NORMAL=-NORMAL;
    float hem=1.-smoothstep(.012,.028,min(cloth.y,1.-cloth.x));
    ALBEDO=COLOR.rgb*(sill ? .96 : (.76+.26*fold-.19*hem));
    ROUGHNESS=.92;
    EMISSION=ALBEDO*(sill ? .036 : .106);
}