shader_type spatial;
render_mode cull_disabled,depth_draw_never,specular_disabled;
varying flat vec3 params;
float hash(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p){
	vec2 q=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash(q),hash(q+vec2(1,0)),u.x),mix(hash(q+vec2(0,1)),hash(q+1.),u.x),u.y);
}
uniform sampler2D district_depth:hint_depth_texture,filter_nearest,repeat_disable;
global uniform vec4 district_fx;
void vertex(){
	params=INSTANCE_CUSTOM.xyz;
	float w=.31+(.75+.52*params.y)*pow(params.x,.72)+params.x*.54;
	// Taper new wisps while letting older ones disperse naturally.
	VERTEX.xy*=w*INSTANCE_CUSTOM.w;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float r=length(p);
	if(r>=1.)discard;
	vec2 q=p*2.45+vec2(params.y*8.,params.x*.7);
	float f=.64*grain(q)+.24*grain(q*2.1)+.12*grain(q*4.35);
	float soft=smoothstep(.02,.72,1.-r+.72*(f-.5))*(1.-smoothstep(.6,1.,r));
	float broken=mix(.38,1.12,smoothstep(.22,.69,f));
	ALPHA=soft*broken*params.z*(.43-.30*params.x)*(1.-smoothstep(.27,1.,params.x));
	ALBEDO=vec3(.76,.77,.76)*(.66+.52*f-.22*p.y);
	NORMAL=normalize(vec3(p.x,-p.y,.75));
	if(district_fx.w>.5){
		float raw=textureLod(district_depth,SCREEN_UV,0.).r;
		vec4 scene=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw,1.);
		ALPHA*=smoothstep(0.,.33,VERTEX.z-scene.z/max(scene.w,.00001));
	}
}
void light(){
	DIFFUSE_LIGHT+=LIGHT_COLOR*(ATTENUATION/PI)*(.43+.49*max(dot(NORMAL,LIGHT),0.));
}
