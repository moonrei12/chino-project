shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 stroke;
uniform float intensity;
void vertex(){
	vec3 view_axis=mat3(VIEW_MATRIX)*stroke;
	vec3 center=MODELVIEW_MATRIX[3].xyz;
	vec4 a=PROJECTION_MATRIX*vec4(center-.5*view_axis,1.);
	vec4 b=PROJECTION_MATRIX*vec4(center+.5*view_axis,1.);
	vec2 d=normalize((b.xy/max(.001,b.w)-a.xy/max(.001,a.w))*VIEWPORT_SIZE+vec2(.00001));
	vec4 clip=mix(a,b,UV.x);
	clip.xy+=vec2(-d.y,d.x)*(UV.y-.5)*13.*clip.w/VIEWPORT_SIZE;
	POSITION=clip;
}
void fragment(){
	float u=UV.x;
	float v=abs(UV.y-.5)*2.;
	float tail=smoothstep(0.,.86,u)*(1.-smoothstep(.88,1.,u));
	float hot=exp(-v*v*21.)*tail;
	float glow=exp(-v*v*4.)*tail;
	ALBEDO=vec3(1.,.34,.048)*glow*.87+vec3(2.8,1.89,.64)*hot;
	ALPHA=intensity;
}
