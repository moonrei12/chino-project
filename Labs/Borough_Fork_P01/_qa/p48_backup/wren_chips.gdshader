shader_type spatial;
render_mode cull_disabled;
uniform float age_clock=0.;
varying float is_glass;
void vertex(){
 float t=max(0.,age_clock-INSTANCE_CUSTOM.w);
 is_glass=step(.5,COLOR.a);
 float ground=(COLOR.a-mix(.25,.75,is_glass))*2.+.014;
 vec3 v=INSTANCE_CUSTOM.xyz;
 float h=max(.02,MODEL_MATRIX[3].y-ground);
 float fall=sqrt(v.y*v.y+19.62*h);
 float hit=(v.y+fall)/9.81;
 float elapsed=max(0.,t-hit);
 float bounce=fall*mix(.19,.27,is_glass);
 float u=min(elapsed,2.*bounce/9.81);
 float lift=t<hit?t*(v.y-4.905*t):-h+u*(bounce-4.905*u);
 float path=min(t,hit)+.39*u;
 float seed=fract(float(INSTANCE_ID)*.618034);
 float spin=(path*(14.+seed*21.)+6.28*seed)*(1.-smoothstep(.01,.16,elapsed-u));
 float c=cos(spin),s=sin(spin);
 mat2 turn=mat2(vec2(c,s),vec2(-s,c));
 VERTEX.yz=turn*VERTEX.yz;
 NORMAL.yz=turn*NORMAL.yz;
 VERTEX*=1.-smoothstep(1.42+seed*.28,2.18,t);
 VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(v.x*path,lift,v.z*path);
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 ALBEDO=COLOR.rgb;
 ROUGHNESS=mix(.46,.16,is_glass);
 METALLIC=mix(.57,.31,is_glass);
 SPECULAR=.86;
 float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
 ALBEDO+=is_glass*rim*vec3(.31,.36,.38);
}