shader_type spatial;
render_mode cull_disabled,depth_prepass_alpha;
#include "res://scripts/vehicle_soot.gdshaderinc"
instance uniform int lost_panes=0;
varying vec3 rest;
varying float drop;
#include "res://scripts/surface_wear.gdshaderinc"
#include "res://scripts/wren_pressure.gdshaderinc"
void vertex(){rest=CUSTOM0.xyz;NORMAL=normalize(CUSTOM1.xyz*255.-vec3(128.));drop=UV2.x-VERTEX.y;
 NORMAL=bend_panels(rest,CUSTOM1.w*255.,0.,VERTEX)*NORMAL;}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 int row=rest.z<.21 ? 1 : (rest.z<1.28 ? 2 : 3);
 int id=2*row+(rest.x<0.?0:1);
 bool shattered=(lost_panes&(1<<id))!=0;
 vec2 local=abs(rest.x)>.76 ? rest.zy : vec2(rest.x,rest.z+sign(rest.z)*(-.26*rest.y));
 float rim=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
 float breakage=smoothstep(.054,.221,drop);
 // The broad panes share a frame. Torsion can break the far corner too.
 if(abs(rest.x)<.75 && (rest.z<-.19 || rest.z>1.37)){
  int pair_mask=3<<(row*2);
  if((lost_panes&pair_mask)!=0)breakage=max(breakage,.82);
 }
 if(shattered)breakage=1.;
 float edge=0.;
 if(breakage>.0){
   vec2 g=local*vec2(9.,10.);
   float a=9.;float b=9.;
   for(int y=-1;y<=1;y++){
    for(int x=-1;x<=1;x++){
     vec2 d=vec2(float(x),float(y));
     vec2 r=fract(sin(vec2(dot(floor(g)+d,vec2(17.,123.)),dot(floor(g)+d,vec2(67.,24.))))*4531.);
     vec2 p=d+.12+.76*r-fract(g);
     float h=dot(p,p);b=min(b,max(a,h));a=min(a,h);
    }
   }
   edge=(1.-smoothstep(.016,.072,b-a))*breakage;
   float chip=fract(sin(dot(floor(local*43.),vec2(57.12,21.53)))*3197.);
   if(breakage>.8 && rest.y>1.003+chip*.056 && rest.y<1.435-.048*chip && abs(rest.x)<.887-.021*chip)discard;
 }
 float charred=panel_soot(rest,.5);
 ALBEDO=mix(vec3(.028,.055,.074),vec3(.42,.53,.56),edge)*(1.-.8*charred);
 ROUGHNESS=.119+.27*breakage+.35*charred;
 METALLIC=.24;
 SPECULAR=.67;
 ALPHA=clamp(.57+.38*rim+.27*edge+.31*charred,.1,.98);
 if(worn_patch(rest,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;
}
