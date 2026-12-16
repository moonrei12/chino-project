// Four panel-local stamps in a single instance slot. Integer values fit the
// exact 24-bit mantissa range of float. Intensity zero denotes an unused slot.
instance uniform vec4 ash_sites=vec4(0.);
float soot_sample(vec3 p,float slot,float mottling){
 int bits=int(slot);
 vec3 center=vec3(float((bits>>4)&127)*.05-3.2,float((bits>>11)&63)*.08,float((bits>>17)&127)*.125-8.);
 float ink=float(bits&15)/15.;
 vec3 delta=(p-center)*vec3(1.15,1.05,.92);
 float r=length(delta)+mottling;
 return ink*(1.-smoothstep(.16,.93+1.13*ink,r));
}
float panel_soot(vec3 p,float texture_grain){
 if(ash_sites.x<.5)return 0.;
 float scatter=(texture_grain-.5)*.44;
 float soot=soot_sample(p,ash_sites.x,scatter);
 if(ash_sites.y>.5)soot=max(soot,soot_sample(p,ash_sites.y,scatter));
 if(ash_sites.z>.5)soot=max(soot,soot_sample(p,ash_sites.z,scatter));
 if(ash_sites.w>.5)soot=max(soot,soot_sample(p,ash_sites.w,scatter));
 return soot;
}
