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
float abrasion_hash(vec2 p){
 vec3 r=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
 r+=dot(r,r.yzx+33.33);
 return fract((r.x+r.y)*r.z);
}
float flakes(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(abrasion_hash(i),abrasion_hash(i+vec2(1,0)),f.x),
            mix(abrasion_hash(i+vec2(0,1)),abrasion_hash(i+1.),f.x),f.y);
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
 // Never mix per-triangle derivatives into the crushed paint. Use a
 // smooth panel slope at the two anchors. Avoid the directional runoff texture.
 if(damage>.001){
  vec2 dent=(rest.xz+vec2(.23,.21))*vec2(1.15,1.51);
  float roof=smoothstep(.97,1.44,rest.y);
  vec2 slope=dent*(1.-smoothstep(.11,.96,length(dent)))*.29*roof;
  vec3 tilt=mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(slope.x,0.,slope.y);
  NORMAL=normalize(NORMAL-tilt*damage);
  float scuff=clamp(abs(orm.g-.28)*1.7,0.,1.);
  ALBEDO=mix(ALBEDO,vec3(.126,.117,.108),.115*damage*paint);
  ROUGHNESS=mix(ROUGHNESS,.545+.069*scuff,damage*.85);
  NORMAL_MAP_DEPTH*=1.-.52*damage;
 }
 // Spaced lugs abrade the load-bearing surface. Break the leading edges
 // into fine exposed steel and primer, with compact dirt between links.
 if(print_a.w>0. && drop>.038 && paint>.5 && rest.y>.63 && FRONT_FACING){
  vec4 q=pressure_at(rest.xz);
  float force=q.z*smoothstep(.038,.355,drop)*smoothstep(.63,.87,rest.y);
  if(force>.001){
   vec2 axis=vec2(cos(q.w),sin(q.w));
   float across=abs(q.x);
   vec2 local=vec2(q.x,q.y);
   float grit=flakes(local*vec2(12.,7.)+panel_state.z*23.);
   float fleck=flakes(local*vec2(68.,47.));
   float gouge=flakes(local*vec2(137.,3.7));
   float nick=grit*.53+fleck*.32+gouge*.15;
   float pad=q.y*5.42+.29*across+panel_state.z+.22*(nick-.5);
   float aa=clamp(fwidth(pad)*.65,.028,.29);
   float d=abs(fract(pad)-.5);
   float land=1.-smoothstep(.198-aa,.198+aa,d);
   float join=1.-smoothstep(.009,.038,abs(across-.187));
   float ridge=1.-smoothstep(.015,.055,abs(d-.149));
   float edge=1.-smoothstep(.285,.39,across+.11*(grit-.5));
   float cut=force*edge*(land*(1.-.75*join)+.4*smoothstep(.67,.92,gouge));
   float steel=smoothstep(.48,.735,cut*(nick+.196*ridge));
   float scrape=smoothstep(.23,.64,cut*(.12+nick));
   float bare=steel*(1.-fire);
   ALBEDO=mix(ALBEDO,vec3(.024,.022,.02),force*edge*(.23+.51*land+.14*grit));
   ALBEDO=mix(ALBEDO,vec3(.073,.065,.056),scrape*.75);
   ALBEDO=mix(ALBEDO,vec3(.31,.29,.275)*(.48+.63*fleck),bare);
   METALLIC=mix(METALLIC*(1.-force*.59),.93,bare);
   ROUGHNESS=mix(mix(ROUGHNESS,.77,force*.64),.41+.17*grit,bare);
   CLEARCOAT*=1.-force;
   float bank=smoothstep(.125,.33,across)*(1.-smoothstep(.33,.495,across));
   vec2 slope=axis*(sign(q.x)*bank*.59+.11*(nick-.5))+vec2(-axis.y,axis.x)*(fract(pad)-.5)*ridge*.36*edge*grit;
   NORMAL=normalize(NORMAL-mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(slope.x,0.,slope.y)*smoothstep(0.,.42,force));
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
