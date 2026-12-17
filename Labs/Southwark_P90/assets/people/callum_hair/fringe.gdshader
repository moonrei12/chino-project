shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, diffuse_burley, specular_schlick_ggx;
uniform sampler2D curl_map : source_color, filter_linear_mipmap, repeat_enable;
uniform float pigment : hint_range(0.1, 2.0) = 0.95;
void fragment() {
    vec4 lock = texture(curl_map, UV, 0.65);
    float streak = clamp(lock.r * 2.5,0.0,1.0);
    float spread = min(0.32, 0.45*fwidth(lock.a));
    ALPHA = smoothstep(0.19 - spread, 0.53 + spread, lock.a);
    ALPHA_SCISSOR_THRESHOLD = 0.28;
    ALPHA_ANTIALIASING_EDGE = 0.16;
    ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(curl_map, 0));
    ALBEDO = lock.rgb * pigment;
    ROUGHNESS = mix(0.71,0.54,streak);
    SPECULAR = 0.15;
    ANISOTROPY = 0.55;
    ANISOTROPY_FLOW = normalize(vec2(0.16 * (streak - 0.5),1.0));
}
