// Per-wreck, car-local contact memory. Shared by glass, paint and shadow pass.
instance uniform vec4 print_a=vec4(0.);
instance uniform vec4 print_b=vec4(0.);
instance uniform vec4 print_c=vec4(0.);
instance uniform vec3 print_from=vec3(0.);
instance uniform vec3 print_to=vec3(0.);
instance uniform vec4 panel_state=vec4(0.);

void read_strip(vec2 p,vec4 strip,float lo,float hi,inout vec4 best){
 if(strip.w>0.){
  vec2 q=vec2(dot(p,strip.xy)-strip.z,dot(p,vec2(-strip.y,strip.x)));
  float f=strip.w*(1.-smoothstep(-.19,.07,max(lo-q.y,q.y-hi)));
  float load=f*(1.-smoothstep(.19,.50,abs(q.x)));
  if(load>best.z)best=vec4(q,load,atan(strip.y,strip.x));
 }
}
vec4 pressure_at(vec2 p){
 vec4 result=vec4(0.);
 read_strip(p,print_a,print_from.x,print_to.x,result);
 read_strip(p,print_b,print_from.y,print_to.y,result);
 read_strip(p,print_c,print_from.z,print_to.z,result);
 return result;
}
mat3 bend_panels(vec3 bind,float tag,float tyre,inout vec3 p){
 mat3 rot=mat3(1.);
 float fall=max(0.,bind.y-p.y);
 if(print_a.w>0. && tyre<.5 && fall>.008){
  vec4 q=pressure_at(bind.xz);
  float sheet=smoothstep(.25,1.28,bind.y);
  float buckle=(.072+.095*sheet)*smoothstep(.01,.46,fall)*sheet;
  float shoulder=smoothstep(.21,.46,abs(q.x))*(1.-smoothstep(.46,.605,abs(q.x)));
  float crease=1.-smoothstep(.01,.31,abs(q.y-.36*panel_state.z+.71*q.x));
  p.y-=buckle*(q.z*(.93+.135*crease)-.115*shoulder*smoothstep(0.,.08,q.z));
  p.xz+=vec2(cos(q.w),sin(q.w))*q.x*q.z*buckle*.76;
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
