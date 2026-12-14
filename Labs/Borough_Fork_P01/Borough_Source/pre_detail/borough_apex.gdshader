shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool tiled=false;
uniform float rough=.67;
uniform float metal=0.;
uniform float glow=0.;
uniform float relief=.65;
uniform int breached=0;
varying vec3 building;
void vertex(){building=VERTEX;}
void fragment(){
 if (breached!=0 && building.y<3.48){
    float s=abs(building.x)*.5-building.z*.8660254;
    int bay=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    if ((breached & (1 << bay))!=0) discard;
 }
 vec3 paint=COLOR.rgb;
 METALLIC=metal;
 ROUGHNESS=rough;
 if(tiled){
    vec3 maps=texture(orm,UV).rgb;
    paint*=texture(stone,UV).rgb;
    float streak=sin(building.y*1.32+building.z*7.+building.x*6.)*.5+.5;
    paint*=.86+.10*streak;
    ROUGHNESS=maps.g;
    AO=maps.r;
    NORMAL_MAP=texture(bump_map,UV).rgb;
    NORMAL_MAP_DEPTH=relief;
 }
 float soot=1.-smoothstep(.0,1.2,building.y);
 float sill=1.-smoothstep(.0,.46,min(abs(building.y-4.38),min(abs(building.y-7.96),abs(building.y-11.10))));
 ALBEDO=paint*(1.-.29*soot-.14*sill);
 EMISSION=paint*glow;
 if(!FRONT_FACING) NORMAL=-NORMAL;
}