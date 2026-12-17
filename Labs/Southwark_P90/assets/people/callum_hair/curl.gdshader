shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D curl_map : source_color, filter_linear_mipmap, repeat_enable;
uniform float pigment : hint_range(0.1, 2.0) = 0.79;
void fragment() {
    vec4 lock = texture(curl_map, UV);
    float streak = clamp(lock.r * 2.5,0.0,1.0);
    ALBEDO = lock.rgb * pigment;
    ROUGHNESS = mix(0.71,0.54,streak);
    SPECULAR = 0.21;
    ANISOTROPY = 0.55;
    ANISOTROPY_FLOW = normalize(vec2(0.16 * (streak - 0.5),1.0));
}
