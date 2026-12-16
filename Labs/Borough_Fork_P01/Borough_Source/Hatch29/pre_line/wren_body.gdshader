shader_type spatial;
render_mode cull_disabled;
instance uniform float charred=0.;
instance uniform int failed_lenses=0;
uniform sampler2D enamel:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D packed_orm:filter_linear_mipmap_anisotropic;
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D dust:filter_linear_mipmap,repeat_enable;
varying vec3 rest;
varying float drop;
#include "res://systems/southwark/buckle.gdshaderinc"
#include "res://scripts/surface_wear.gdshaderinc"
void vertex(){
 rest=CUSTOM0.xyz;
 NORMAL=normalize(CUSTOM1.xyz*255.-vec3(128.));
 TANGENT=normalize(CUSTOM2.xyz*255.-vec3(128.));
 BINORMAL=cross(NORMAL,TANGENT)*(CUSTOM2.w*2.-1.);
 drop=(UV2.x-VERTEX.y)*(1.-UV2.y);
}
void fragment(){
 vec3 orm=texture(packed_orm,UV).rgb;
 vec3 base=texture(enamel,UV).rgb;
 float paint=step(.34,orm.b)*(1.-step(.75,orm.b))*step(base.r,base.b*.76);
 float grain=texture(dust,vec2(rest.z+.45*rest.x,rest.y+.61*rest.x)*.84).g;
 // Keep the building runoff map off intact sheet metal and glazing surrounds.
 float film=.067+(.065+.105*grain)*(1.-smoothstep(.08,.46,rest.y));
 float fire=charred*(.77+grain*.3);
 ALBEDO=mix(base*(1.04-.38*film),vec3(.034,.026,.018),fire);
 METALLIC=orm.b*(1.-film)*(1.-.8*fire);
 ROUGHNESS=clamp(orm.g+.057*paint+.21*film+.68*fire,.135,.95);
 AO=orm.r;
 NORMAL_MAP=texture(relief,UV).rgb;
 NORMAL_MAP_DEPTH=.73;
 float damage=smoothstep(.038,.46,drop);
 CLEARCOAT=paint*.40*(1.-damage)*(1.-fire);
 CLEARCOAT_ROUGHNESS=.24+.25*film;
 if(damage>.001){
  vec3 nn=NORMAL;vec3 c=ALBEDO;float m=METALLIC;float r=ROUGHNESS;
  buckle(nn,c,m,r,VERTEX,rest.xy+.42*rest.z,damage,0.,grain);
  float crease=1.-smoothstep(.04,.29,abs(sin(1.66*rest.z+.55*rest.x+sin(1.5*rest.x+rest.z*.65)*.43)));
  float scrape=damage*paint*crease*smoothstep(.24,.71,grain);
  float ridge=1.-smoothstep(.0,.26,abs(sin(4.7*rest.z+.71*rest.x+1.32*sin(2.95*rest.x+.84*rest.z))));
  scrape=max(scrape,paint*damage*ridge*(.17+.53*grain));
  c=mix(c,vec3(.20,.194,.171),.31*damage*grain);
  NORMAL=nn;ALBEDO=mix(c,vec3(.34,.32,.28),scrape*.72);METALLIC=m;ROUGHNESS=max(r,.47*damage);
 }
 int i=(rest.x<0.?0:1)+(rest.z<0.?0:2);
 // Atlas y=1536..1696, flipped by glTF. Only the two main light tiles.
 bool head_or_tail=UV.y>.171875 && UV.y<.25 && UV.x<.5 && abs(rest.z)>1.90;
 if(head_or_tail && (failed_lenses&(1<<i))!=0){
    ALBEDO*=.15;ROUGHNESS=.66;METALLIC=.08;
 }
 // Inner door skins and headlining visible through the opposing windows.
 if(!FRONT_FACING){
  NORMAL=-NORMAL;
  ALBEDO=vec3(.014,.016,.020);
  NORMAL_MAP_DEPTH=0.; METALLIC=0.; CLEARCOAT=0.; ROUGHNESS=.84;
 }
 if(worn_patch(rest,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;
}