// Smooth local metal folds with sharp ridges. Return displacement and its
// analytic gradient so broad specular highlights follow the deformed roof.
uniform vec2 wheel_info;
uniform vec4 swing_limits=vec4(1.5);
uniform vec2 centre_limits=vec2(1.5);
uniform int shed=0;
uniform ivec4 seats=ivec4(0);
uniform ivec2 panes=ivec2(0);
varying float buckle_strength;
varying vec3 fold_slope;
vec3 rib(float a,vec2 da,float amp){
	float h=sin(a);
	float den=1.+3.8*h*h;
	return vec3(1./den-.46,da*(-7.6*h*cos(a)/(den*den)))*amp;
}
vec3 wrinkle(vec2 p,float seed){
	float w=dot(p,vec2(3.73,2.83))+seed;
	float s=sin(w);
	vec2 ds=cos(w)*vec2(3.73,2.83);
	float a=dot(p,vec2(4.65,5.73))+.83*s+seed;
	float b=dot(p,vec2(-6.81,3.24))-.71*s+seed*1.81;
	float c=dot(p,vec2(2.52,10.6))+.34*sin(b)-seed;
	return rib(a,vec2(4.65,5.73)+.83*ds,.089)
		+rib(b,vec2(-6.81,3.24)-.71*ds,.063)
		+rib(c,vec2(2.52,10.6)+.34*cos(b)*(vec2(-6.81,3.24)-.71*ds),.027);
}
int pane_id(vec3 p){
	if(abs(p.x)<1.06 && abs(p.z)>4.75)return p.z>0.?16:17;
	float z=-p.z;
	int j=0;
	if(p.y>2.55){
		j=int(z> -3.574)+int(z> -2.281)+int(z> -.986)+int(z>.311)+int(z>1.603)+int(z>2.894);
	}else{
		j=int(z> -3.881)+int(z> -2.674)+int(z> -1.41)+int(z> -.568)+int(z>.866)+int(z>2.053)+int(z>3.279);
	}
	return j+(p.x>0.?8:0);
}
