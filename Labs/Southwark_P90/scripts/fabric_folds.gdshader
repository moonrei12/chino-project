shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D fabric_base : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D fabric_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D fabric_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float base_normal_strength = 0.75;
uniform float wrinkle_strength : hint_range(0.,2.) = 1.0;
// Keep the uniform set on the instance so squad members can share the same material.
instance uniform vec4 fold_left = vec4(0.);
instance uniform vec4 fold_right = vec4(0.);
varying vec3 cloth;

void vertex(){
	bool left = UV2.x > 0.5;
	float s = (UV2.x - (left ? 0.52 : 0.0)) / 0.225;
	float t = UV2.y - 0.5;
	vec4 bend = left ? fold_left : fold_right;
	cloth = vec3(s,t,min(1.0,dot(bend, COLOR)));
}

void fragment(){
	ALBEDO = texture(fabric_base, UV).rgb;
	vec3 orm = texture(fabric_orm, UV).rgb;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	vec3 normal_sample = texture(fabric_normal, UV).rgb;
	// Rest-space coordinates keep ridges sewn to the garment as UV seams move.
	float u = cloth.x;
	float v = cloth.y;
	float mask = cloth.z;
	float broad = 21.0*u + 16.0*v;
	float wave = 132.0*u + 3.45*sin(broad) + 0.82*sin(38.0*v - 23.0*u);
	float crest = sin(wave) - 0.26*cos(2.0*wave+0.32);
	float cross_fold = sin(171.0*u - 49.0*v + 2.35*sin(22.0*u+28.0*v));
	float fade = 1.0-smoothstep(0.75,2.4,fwidth(wave));
	float profile = 0.5+0.5*sin(29.0*v-16.0*u);
	float h = wrinkle_strength*mask*fade*(0.00155*crest*(0.32+0.68*profile)+0.00085*cross_fold*(1.0-profile));
	vec3 a = dFdx(VERTEX);
	vec3 b = dFdy(VERTEX);
	vec3 r = cross(b,NORMAL);
	vec3 s = cross(NORMAL,a);
	float det = dot(a,r);
	vec3 grad = sign(det)*(r*dFdx(h)+s*dFdy(h))/max(abs(det),0.00000001);
	vec2 slopes = vec2(dot(grad,TANGENT),dot(grad,BINORMAL));
	vec2 xy = (normal_sample.xy*2.0-1.0)*base_normal_strength - clamp(slopes,vec2(-0.48),vec2(0.48));
	NORMAL_MAP = vec3(xy*0.5+0.5,normal_sample.b);
	NORMAL_MAP_DEPTH=1.0;
}
