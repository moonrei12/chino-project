// Per-wreck, car-local contact memory. Shared by glass, paint and shadow pass.
instance uniform vec4 print_a=vec4(0.);
instance uniform vec4 print_b=vec4(0.);
instance uniform vec4 print_c=vec4(0.);
instance uniform vec3 print_from=vec3(0.);
instance uniform vec3 print_to=vec3(0.);
instance uniform vec4 panel_state=vec4(0.);

void read_strip(vec2 p,vec4 strip,float lo,float hi,inout vec4 best,int slot,inout int which){
 if(strip.w>0.){
  vec2 q=vec2(dot(p,strip.xy)-strip.z,dot(p,vec2(-strip.y,strip.x)));
  float f=strip.w*(1.-smoothstep(-.19,.07,max(lo-q.y,q.y-hi)));
  float load=f*(1.-smoothstep(.19,.50,abs(q.x)));
  if(load>best.z){best=vec4(q,load,atan(strip.y,strip.x));which=slot;}
 }
}
vec4 pressure_at(vec2 p,out int which){
 which=0;
 vec4 result=vec4(0.);
 read_strip(p,print_a,print_from.x,print_to.x,result,0,which);
 read_strip(p,print_b,print_from.y,print_to.y,result,1,which);
 read_strip(p,print_c,print_from.z,print_to.z,result,2,which);
 return result;
}
// Car-local smooth noise and analytic slope. Shared by vertex displacement
// and paint normals so folds do not reveal the underlying triangle edges.
float panel_hash(vec2 p){
 vec3 r=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
 r+=dot(r,r.yzx+33.33);
 return fract((r.x+r.y)*r.z);
}
vec3 panel_field(vec2 p){
 vec2 i=floor(p),f=fract(p);
 vec2 t=f*f*(3.-2.*f),d=6.*f*(1.-f);
 float a=panel_hash(i),b=panel_hash(i+vec2(1,0));
 float c=panel_hash(i+vec2(0,1)),e=panel_hash(i+1.);
 vec2 row=mix(vec2(a,c),vec2(b,e),t.x);
 return vec3(mix(row.x,row.y,t.y)-.5,d*vec2(mix(b-a,e-c,t.y),row.y-row.x));
}
vec3 folds(vec2 pos,float pressure){
 vec2 p=pos+vec2(27.3,13.7)*panel_state.z;
 mat2 frame=mat2(vec2(.8,-.6),vec2(.6,.8));
 mat2 skew=mat2(vec2(.96,.28),vec2(-.28,.96));
 vec3 broad=panel_field((skew*p)*2.45);
 broad.yz=transpose(skew)*broad.yz;
 vec3 seam=panel_field((frame*p)*vec2(3.25,5.3)+vec2(7.8,3.2));
 // Sheet buckles around irregular narrow ridges between broad dents.
 float k=seam.x+.24*broad.x;
 float ridge=sqrt(k*k+.00068);
 vec2 grad=transpose(frame)*(seam.yz*vec2(3.25,5.3))+.24*2.45*broad.yz;
 vec3 buckle=vec3(.16-ridge,-grad*k/ridge);
 // A local diagonal crease rolls over as the hood and cabin fold.
 vec2 a=vec2(.68-panel_state.z,1.);
 float line=dot(pos,a)-.63+.56*panel_state.z;
 float f=sqrt(line*line+.0008);
 float u=clamp(1.-f*3.25,0.,1.);
 vec3 lip=vec3(u*u,-6.5*u*a*line/f);
 return (vec3(broad.x,2.45*broad.yz)*.111+buckle*.086+lip*.054)*(.38+.73*pressure);
}
mat3 bend_panels(vec3 bind,float tag,float tyre,inout vec3 p){
 mat3 rot=mat3(1.);
 float fall=max(0.,bind.y-p.y);
 if(tyre<.5 && fall>.008 && bind.y>.25){
  int run_id;
  vec4 q=pressure_at(bind.xz,run_id);
  float sheet=smoothstep(.25,1.28,bind.y);
  float buckle=(.072+.095*sheet)*smoothstep(.01,.46,fall)*sheet;
  float shoulder=smoothstep(.17,.40,abs(q.x))*(1.-smoothstep(.40,.52,abs(q.x)));
  vec3 pleat=folds(bind.xz,q.z);
  float skin=smoothstep(.50,.98,bind.y)*smoothstep(.025,.45,fall);
  p.y+=clamp(pleat.x,-.076,.081)*skin;
  p.y-=buckle*(q.z-.23*shoulder*smoothstep(0.,.13,q.z));
  p.xz+=vec2(cos(q.w),sin(q.w))*q.x*q.z*buckle*.76;
  p.xz+=skin*pleat.x*vec2(.13,-.09);
 }
 if(tag>2.5 && tag<3.5){
  p.y-=.094*smoothstep(.025,.19,fall)*(1.-smoothstep(-1.,-.63,bind.z));
 }
 if(tag>.5 && tag<1.5 && bind.x*panel_state.x>0.){
  float a=panel_state.x;
  float c=cos(a),s=sin(a);
  rot=mat3(vec3(c,0.,-s),vec3(0.,1.,0.),vec3(s,0.,c));
  vec3 hinge=vec3(sign(bind.x)*(.904+.108*smoothstep(.06,.68,fall)),0.,-.922);
  p=hinge+rot*(p-hinge);
  p.y=max(.014,p.y-.12*abs(s)*smoothstep(-.91,.24,bind.z));
 }else if(tag>1.5 && tag<2.5 && panel_state.y>0.){
  float a=panel_state.y;
  float c=cos(a),s=sin(a);
  rot=mat3(vec3(1.,0.,0.),vec3(0.,c,-s),vec3(0.,s,c));
  vec3 hinge=vec3(0.,1.41-min(fall,.86),1.56+min(.16,.16*fall));
  p=hinge+rot*(p-hinge);
 }
 return rot;
}
