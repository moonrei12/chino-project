shader_type spatial;
uniform sampler2D relief:hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D packed_orm:filter_linear_mipmap_anisotropic;
void fragment(){
	float r = length(UV-.5);
	if (r>.489) discard;
	vec3 orm=texture(packed_orm,UV).rgb;
	ALBEDO=mix(vec3(.049,.036,.021),vec3(.157,.166,.166),orm.b)*orm.r;
	NORMAL_MAP=texture(relief,UV).rgb;
	ROUGHNESS=orm.g;
	METALLIC=orm.b;
	AO=orm.r;
}
