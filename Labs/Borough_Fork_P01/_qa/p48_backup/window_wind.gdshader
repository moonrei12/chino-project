shader_type spatial;
render_mode cull_disabled;
uniform bool wind=true;
uniform bool sill=false;
uniform vec4 cloth_force=vec4(0.);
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
            // A short tug, then broader curling and diminishing flutter on the loose hems.
            float pull=cloth_force.x;
            float sway=cloth_force.y;
            float trail=sin(cloth_force.z-4.1*loose+1.93*side+u*2.76)*cloth_force.w;
            float bend=freedom*(pull*(.84+.16*wave)+.094*trail);
            lift=clamp(lift+bend,-.105,.89);
            VERTEX.z+=lift;
            VERTEX.x+=freedom*(.125*wave-.124*side*gust+.03*ripple+.20*sway+.085*trail-.11*side*pull);
            VERTEX.y+=.58*lift*lift+freedom*(.055*(1.+ripple)+.126*abs(pull)+.058*trail);
            NORMAL=normalize(NORMAL+vec3(.25*trail*freedom,lift*.85,.11*ripple*freedom));
        }
    }
}
void fragment(){
    if(!FRONT_FACING)NORMAL=-NORMAL;
    float hem=1.-smoothstep(.012,.028,min(cloth.y,1.-cloth.x));
    // Cloth and sill paper receive scene light only.
    ALBEDO=COLOR.rgb*(sill ? .475 : (.60+.27*fold-.17*hem));
    SPECULAR=sill ? .105 : .16;
    ROUGHNESS=.955;
}
