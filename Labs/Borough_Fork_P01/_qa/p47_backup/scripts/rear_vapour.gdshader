shader_type spatial;
render_mode cull_disabled,depth_draw_never,specular_disabled;
uniform sampler2D field:filter_linear,repeat_enable;
varying flat vec3 mist;
uniform sampler2D district_depth:hint_depth_texture,filter_nearest,repeat_disable;
global uniform vec4 district_fx;
void vertex(){
	mist=INSTANCE_CUSTOM.xyz;
	float t=mist.x;
	float diameter=.108+(.78+.32*mist.y+.58*mist.z)*pow(t,.78);
	VERTEX.xy*=vec2(diameter,diameter*1.09);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float t=mist.x;
	vec2 p=UV*2.-1.;
	float r=dot(p,p);
	if(r>=1.)discard;
	vec2 q=p*.16+vec2(mist.y*2.72,t*.126+mist.y);
	vec3 a=texture(field,q).rgb;
	float n=dot(a,vec3(.48,.32,.2))+.3*(texture(field,q*2.83).g-.5);
	float edge=(1.-smoothstep(.01,.93,r+(n-.5)*1.55))*(1.-smoothstep(.65,1.,r));
	float opacity=mix(.26,.54,mist.z)*smoothstep(0.,.071,t)*(1.-smoothstep(.08,1.,t));
	ALPHA=edge*opacity*clamp(1.69-1.65*n,.12,1.);
	vec3 tint=mix(vec3(.28,.302,.32),vec3(.036,.034,.033),smoothstep(.04,.84,mist.z));
	ALBEDO=mix(tint,vec3(.245,.255,.26),t*.52)*(.65+.59*n-.22*p.y);
	NORMAL=normalize(vec3(p.x,-p.y,.84));
	if(district_fx.w>.5){
		float raw=textureLod(district_depth,SCREEN_UV,0.).r;
		vec4 scene=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw,1.);
		ALPHA*=smoothstep(0.,.33,VERTEX.z-scene.z/max(scene.w,.00001));
	}
}
void light(){
	DIFFUSE_LIGHT+=LIGHT_COLOR*(ATTENUATION/PI)*(.46+.42*max(dot(NORMAL,LIGHT),0.));
}