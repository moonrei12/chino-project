shader_type spatial;
uniform sampler2D elevation:source_color, repeat_enable,filter_linear_mipmap;
varying vec3 point;
void vertex(){
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec2 sample_point=vec2(dot(point,vec3(.053,0.,.057)),.88-point.y*.04);
	sample_point+=vec2(ray.x+ray.z,ray.y)*vec2(.21,.13);
	vec3 glass=texture(elevation,sample_point).rgb;
	float reflected=1.-smoothstep(.09,.7,abs(ray.y));
	vec3 indirect=mix(glass*.29,glass*.84,reflected);
	ALBEDO=vec3(.023,.051,.07)+indirect*vec3(.46,.66,.80);
	EMISSION=indirect*.087;
	METALLIC=.38;
	ROUGHNESS=.193+.057*abs(n.y);
	SPECULAR=.64;
}
