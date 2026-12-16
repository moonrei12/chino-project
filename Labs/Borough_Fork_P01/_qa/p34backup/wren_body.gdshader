shader_type spatial;
render_mode cull_disabled;
instance uniform float charred=0.;
instance uniform int failed_lenses=0;
instance uniform vec3 print_drag=vec3(0.);
uniform sampler2D enamel:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D packed_orm:filter_linear_mipmap_anisotropic;
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D dust:filter_linear_mipmap,repeat_enable;
varying vec3 rest;
varying float drop;

#include "res://scripts/surface_wear.gdshaderinc"
#include "res://scripts/wren_pressure.gdshaderinc"
void vertex(){
 rest=CUSTOM0.xyz;
 NORMAL=normalize(CUSTOM1.xyz*255.-vec3(128.));
 TANGENT=normalize(CUSTOM2.xyz*255.-vec3(128.));
 mat3 rot=bend_panels(rest,CUSTOM1.w*255.,UV2.y,VERTEX);
 NORMAL=rot*NORMAL;
 TANGENT=rot*TANGENT;
 BINORMAL=cross(NORMAL,TANGENT)*(CUSTOM2.w*2.-1.);
 drop=(UV2.x-VERTEX.y)*(1.-UV2.y);
}
float flakes(vec2 p){ return panel_field(p).x+.5; }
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
 // Keep the reflections continuous across triangle and UV boundaries.
 if(damage>.001){
  vec2 dent=(rest.xz+vec2(.23,.21))*vec2(1.15,1.51);
  float roof=smoothstep(.97,1.44,rest.y);
  vec2 slope=dent*(1.-smoothstep(.11,.96,length(dent)))*.29*roof;
  if(paint>.5 && rest.y>.54){
   int run_id;
   vec4 contact=pressure_at(rest.xz,run_id);
   slope+=clamp(folds(rest.xz,contact.z).yz,vec2(-.56),vec2(.56))*smoothstep(.50,.98,rest.y);
  }
  vec3 tilt=mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(slope.x,0.,slope.y);
  NORMAL=normalize(NORMAL-tilt*damage);
  float scuff=clamp(abs(orm.g-.28)*1.7,0.,1.);
  ALBEDO=mix(ALBEDO,vec3(.126,.117,.108),.115*damage*paint);
  ROUGHNESS=mix(ROUGHNESS,.545+.069*scuff,damage*.85);
  NORMAL_MAP_DEPTH*=1.-.52*damage;
 }
 // A moving track transfers dark grime, streaks and grit. The link pattern
 // is broken up by uneven pressure, remaining paint and sliding contact.
 if(print_a.w>0. && drop>.038 && paint>.5 && rest.y>.63 && FRONT_FACING){
  int which;
  vec4 q=pressure_at(rest.xz,which);
  float force=q.z*smoothstep(.038,.355,drop)*smoothstep(.63,.87,rest.y);
  if(force>.001){
   float slide=which==0?print_drag.x:(which==1?print_drag.y:print_drag.z);
   vec2 axis=vec2(cos(q.w),sin(q.w));
   vec2 local=q.xy+vec2(panel_state.z*12.,0.);
   float patchiness=flakes(local*vec2(5.6,3.6));
   float grit=flakes(local*vec2(17.,11.));
   float fleck=flakes(local*vec2(84.,61.));
   float warp=(patchiness-.5)*.102+(grit-.5)*.037;
   float across=abs(q.x+warp);
   float edge=1.-smoothstep(.26,.424,across+.058*(fleck-.5));
   float pad=q.y*5.42+.24*across+panel_state.z+.41*(grit-.5)+.23*(fleck-.5);
   float aa=clamp(fwidth(pad)*.67,.04,.33);
   float d=abs(fract(pad)-.5);
   float land=1.-smoothstep(.205-aa,.205+aa,d);
   float lug=land*smoothstep(.31,.77,patchiness*.51+grit*.32+fleck*.17);
   float grit_spots=smoothstep(.67,.84,fleck)*smoothstep(.38,.73,grit);
   float grain_line=flakes(vec2(local.x*95.+warp*3.,local.y*1.94));
   float score=flakes(vec2(local.x*183.+warp*3.,local.y*3.2));
   float dragging=(.14+.86*slide)*smoothstep(.27,.77,grain_line*.7+score*.3);
   float dirty=force*(edge*(.36+.51*grit+.22*lug+.23*fleck)+.84*grit_spots);
   float skid=force*edge*clamp(.29*land+1.46*dragging+.36*grit+.17*patchiness,0.,1.);
   float mud=clamp(dirty*(.44+.66*patchiness+.57*fleck),0.,1.);
   float scratch=smoothstep(.61,.87,score)*smoothstep(.39,.79,grain_line)*slide;
   float worn=force*edge*(lug*(.57+.48*fleck)+.98*scratch);
   float bare=smoothstep(.37,.79,worn)*(1.-fire);
   ALBEDO=mix(ALBEDO,mix(vec3(.029,.023,.019),vec3(.129,.096,.064),grit),mud);
   ALBEDO=mix(ALBEDO,vec3(.009,.009,.008)*(.68+.72*fleck),skid);
   ALBEDO=mix(ALBEDO,vec3(.081,.074,.066),smoothstep(.15,.56,worn)*.51);
   ALBEDO=mix(ALBEDO,vec3(.245,.237,.22)*(.39+.65*fleck),bare);
   METALLIC=mix(METALLIC*(1.-max(skid,mud)),.91,bare);
   ROUGHNESS=mix(mix(ROUGHNESS,.80+.1*grit,max(mud,skid)),.43+.20*grit,bare);
   CLEARCOAT*=1.-force;
   float bank=smoothstep(.16,.32,across)*(1.-smoothstep(.32,.50,across));
   vec2 slope=axis*(sign(q.x)*bank*.49+.13*(fleck-.5)+.16*scratch);
   NORMAL=normalize(NORMAL-mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(slope.x,0.,slope.y)*smoothstep(0.,.48,force));
  }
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
