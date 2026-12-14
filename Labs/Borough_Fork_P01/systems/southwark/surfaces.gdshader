shader_type spatial;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D packed_orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 corner;
uniform bool frontage = false;
uniform float scale_m = 4.0;
uniform float reflectivity = .82;
uniform vec3 tint:source_color = vec3(1.0);
varying vec3 world_pos;
varying vec3 world_n;
void vertex(){
	world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 n=abs(world_n);
	vec2 uv=world_pos.xz;
	if(n.y<.6)uv=vec2(n.x>n.z?world_pos.z:world_pos.x,-world_pos.y);
	uv=frontage ? UV : uv/scale_m;
	vec2 q = corner + .004 + fract(uv)*.492;
	vec3 al = textureGrad(atlas,q,dFdx(uv)*.492,dFdy(uv)*.492).rgb;
	vec3 orm=textureGrad(packed_orm,q,dFdx(uv)*.492,dFdy(uv)*.492).rgb;
	vec2 bump=textureGrad(relief,q,dFdx(uv)*.492,dFdy(uv)*.492).xy-.5;
	ALBEDO = al*tint;
	ROUGHNESS=clamp(orm.g*reflectivity/.8,.16,.99);
	AO=orm.r;
	METALLIC=orm.b;
	SPECULAR=.39;
	if (frontage){
		NORMAL_MAP=vec3(.5+bump,1.);
		NORMAL_MAP_DEPTH=1.53;
		EMISSION=al*vec3(.097,.071,.04);
	}else{
		vec3 slope=n.y>.6?vec3(bump.x,0.,-bump.y):vec3(n.x>n.z?0.:bump.x,bump.y,n.x>n.z?bump.x:0.);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*slope*3.4);
	}
}
