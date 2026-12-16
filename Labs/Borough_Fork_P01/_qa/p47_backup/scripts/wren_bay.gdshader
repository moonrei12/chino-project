shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pigment:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D detail_map:filter_linear_mipmap_anisotropic,repeat_disable;
instance uniform bool flat_preview=false;
#include "res://scripts/wren_pressure.gdshaderinc"
#include "res://scripts/vehicle_soot.gdshaderinc"
varying vec3 bay_rest;
void vertex(){
 bay_rest=VERTEX;
 if(flat_preview && VERTEX.y>.5 && (COLOR.r>.5 || abs(VERTEX.x)>.779 || VERTEX.z< -2.165 || VERTEX.z> -.91)){
  VERTEX.y=.65;
  if(COLOR.r>.5)NORMAL=vec3(0.,1.,0.);
 }
 VERTEX.x-=sign(VERTEX.x)*side_fold(VERTEX);
 TANGENT=normalize(cross(NORMAL,abs(NORMAL.z)>.97?vec3(0.,1.,0.):vec3(0.,0.,1.)));
 BINORMAL=cross(NORMAL,TANGENT);
}
void fragment(){
 vec4 c=texture(pigment,UV);
 vec4 m=texture(detail_map,UV);
 ALBEDO=mix(vec3(.014,.015,.017),1.52*c.rgb,COLOR.r);
 ROUGHNESS=mix(.74,c.a,COLOR.r);
 METALLIC=m.a*COLOR.r;
 NORMAL_MAP=vec3(m.rg,1.);
 NORMAL_MAP_DEPTH=COLOR.r;
 AO=m.b;
 float ash=panel_soot(bay_rest,m.b);
 ALBEDO=mix(ALBEDO,vec3(.017,.014,.012),ash);
 ROUGHNESS=mix(ROUGHNESS,.94,ash);
 METALLIC*=1.-ash;
}
