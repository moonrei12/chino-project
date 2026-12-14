shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
instance uniform float seed_offset=0.;
instance uniform float elapsed=2.;
instance uniform float breach_depth=3.;
varying vec3 coord;
void vertex(){
 vec3 p=VERTEX;
 float magnitude=smoothstep(.0,3.,breach_depth);
 float t=clamp((elapsed-.37*max(UV.x,0.))/.71,0.,1.);
 float settle=smoothstep(.04,.65,t);
 float lift=(UV.x<0.?0.:.32+UV.x*.92)*(1.-t*t);
 p.y*=mix(.46,1.,magnitude)*(.16+.84*settle);
 p.y+=lift+max(0.,sin(t*18.8))*t*(1.-t)*.34;
 p.z*=p.z<0.?min(1.,(breach_depth+.12)/1.95):(.56+.44*magnitude)*(.57+.43*settle);
 VERTEX=p;
 coord=p+vec3(seed_offset);
}
void fragment(){
 vec3 t=texture(weather,coord.xz*.51+coord.y*vec2(.38,.32)).rgb;
 vec3 grain=texture(weather,coord.xz*1.69+coord.y*vec2(-1.,.7)).rgb;
 float f=.57+.39*t.r+.42*(grain.b-.39)+.24*t.b;
 ALBEDO=COLOR.rgb*f;
 ROUGHNESS=UV.y>1.5?.18:(UV.y>.5?.57:.91);
 METALLIC=UV.y>1.5?.21:(UV.y>.5?.38:.0);
 AO=.58+.4*t.r;
}