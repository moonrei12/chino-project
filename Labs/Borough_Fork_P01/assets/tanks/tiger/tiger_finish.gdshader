shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Linear PBR input. RGB wear stores oxide, exposed edge and paint fade.
uniform sampler2D paint_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_map : filter_linear_mipmap_anisotropic, repeat_enable;

group_uniforms Coating;
uniform float paint_value : hint_range(0.45, 1.25, 0.01) = 1.0;
uniform float chroma : hint_range(0.55, 1.25, 0.01) = 0.91;
uniform float sun_fade : hint_range(0.0, 1.5, 0.01) = 0.70;
uniform float oxidation : hint_range(0.0, 1.6, 0.01) = 0.90;
uniform float edge_steel : hint_range(0.0, 1.5, 0.01) = 1.0;
group_uniforms Relief;
uniform float normal_strength : hint_range(0.0, 1.75, 0.01) = 1.09;
uniform float contact_strength : hint_range(0.0, 1.25, 0.01) = 0.91;
uniform float direct_occlusion : hint_range(0.0, 0.7, 0.01) = 0.30;
uniform float finish_bias : hint_range(-0.2, 0.2, 0.01) = 0.025;

void fragment() {
	vec3 paint = texture(paint_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 wear = texture(wear_map, UV).rgb;
	vec3 relief = texture(detail_normal, UV).rgb;
	float steel = clamp(wear.g * edge_steel, 0.0, 1.0);
	float rust = clamp(wear.r * oxidation, 0.0, 1.0) * (1.0 - steel);
	float fade = wear.b * sun_fade * (1.0 - rust);
	float luma = dot(paint, vec3(0.2126, 0.7152, 0.0722));
	vec3 base = mix(vec3(luma), paint, chroma);
	base *= mix(vec3(0.99, 1.0, 0.975) * paint_value, vec3(0.96), steel);
	base = mix(base, vec3(luma * 1.07, luma, luma * 0.79), fade * 0.33);
	base = mix(base, vec3(0.115, 0.042, 0.015), rust * 0.35);
	base = mix(base, vec3(0.205, 0.202, 0.19), steel * 0.48);
	float gloss_breakup = clamp(orm.g + finish_bias + rust * 0.115 - steel * 0.095, 0.27, 0.96);
	// Suppress distant specular sparkle when many texels fall in one screen pixel.
	vec2 texel = UV * vec2(textureSize(detail_normal, 0));
	float footprint = max(length(dFdx(texel)), length(dFdy(texel)));
	float far_mix = smoothstep(2.0, 10.0, footprint);
	ALBEDO = max(base, vec3(0.0));
	METALLIC = clamp(max(orm.b, steel * 0.98) * (1.0 - rust * 0.84), 0.0, 1.0);
	ROUGHNESS = mix(gloss_breakup, max(gloss_breakup, 0.51), far_mix);
	SPECULAR = mix(0.405, 0.50, steel);
	AO = clamp(1.0 - (1.0 - orm.r) * contact_strength, 0.05, 1.0);
	AO_LIGHT_AFFECT = direct_occlusion;
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - 0.14 * far_mix);
}
