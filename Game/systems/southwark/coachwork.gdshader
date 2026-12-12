shader_type spatial;
uniform sampler2D enamel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D packed_orm : filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 livery : source_color = vec3(1.);
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){
	vec3 base=texture(enamel,UV).rgb;
	vec3 orm=texture(packed_orm,UV).rgb;
	float is_paint=smoothstep(.34,.53,base.g)*(1.-smoothstep(.5,.68,orm.b))*smoothstep(.16,.27,orm.b);
	float weather=texture(grime,local_pos.xz*.31+local_pos.y*.23).g;
	float grit=texture(grime,local_pos.xz*.087+local_pos.y*.28).r;
	float dirt=(.7+.68*weather+.15*grit);
	vec3 layer=mix(base,base*livery*1.36,is_paint)*dirt;
	float splash=(1.-smoothstep(.16,.73,local_pos.y))*.65*weather;
	ALBEDO=mix(layer,vec3(.143,.107,.083),splash);
	ROUGHNESS=clamp(orm.g+(weather-.36)*.58+splash,.143,.91);
	METALLIC=orm.b;
	AO=orm.r;
	SPECULAR=.47;
	NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=.75;
	CLEARCOAT=is_paint*.43;
	CLEARCOAT_ROUGHNESS=.197;
}
