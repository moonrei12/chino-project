shader_type spatial;
render_mode specular_disabled, cull_disabled, depth_draw_never, fog_disabled;

uniform float gain=1.;
uniform float age=0.;
uniform float seed=0.;
float hash(vec2 q) {
	vec3 p=fract(q.xyx*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise(vec2 p) {
	vec2 i=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);
}
uniform sampler2D district_depth:hint_depth_texture,filter_nearest,repeat_disable;
global uniform vec4 district_fx;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float t=age;
	vec2 p=(UV-.5)*2.;
	p.y+=.21*t;
	float r=length(p);
	vec2 q=p*(4.8-1.7*t)+vec2(seed,1.4*t);
	float f=noise(q)*.53+noise(q*2.1+vec2(0.,t))* .27+noise(q*4.4)*.13+noise(q*9.)*.07;
	float size=.16+.46*(1.-exp(-9.*t))+.09*t;
	float d=(r+.54*(.51-f))/size;
	float wisps=1.-smoothstep(.44,1.15,d);
	float burn=(1.-smoothstep(.012,.086,t))*smoothstep(.04,.91,1.-d+.46*f);
	vec3 ash=mix(vec3(.012,.01,.009),vec3(.105,.094,.088),clamp(f+.16-p.y*.38,0.,1.));
	vec3 flame=mix(vec3(.85,.33,.135),vec3(3.1,2.24,1.58),smoothstep(.43,.84,burn));
	NORMAL=normalize(vec3(p.x,-p.y,sqrt(max(.04,1.-dot(p,p)))));
	ALBEDO=ash*(1.-burn);
	EMISSION=flame*gain*burn*burn;
	ALPHA=wisps*(.76+.23*burn)*(1.-smoothstep(.18,1.16,t))*(1.-smoothstep(.83,1.,r));
	if(district_fx.w>.5){
		float raw=textureLod(district_depth,SCREEN_UV,0.).r;
		vec4 scene=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw,1.);
		ALPHA*=smoothstep(0.,.33,VERTEX.z-scene.z/max(scene.w,.00001));
	}
}
void light(){
	DIFFUSE_LIGHT+=LIGHT_COLOR*(ATTENUATION/PI)*(.35+.22*dot(NORMAL,LIGHT));
}
