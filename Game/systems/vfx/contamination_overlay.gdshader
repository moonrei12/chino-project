shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

// Shared by the pieces of one target. Per-mesh rows map VERTEX into its rest frame.
instance uniform vec4 root_row_0 : instance_index(0) = vec4(1.0, 0.0, 0.0, 0.0);
instance uniform vec4 root_row_1 : instance_index(1) = vec4(0.0, 1.0, 0.0, 0.0);
instance uniform vec4 root_row_2 : instance_index(2) = vec4(0.0, 0.0, 1.0, 0.0);
// Keep stamped details and seams visible even under several opaque stains.
uniform sampler2D base_scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 height_range;
uniform float noise_tiles;
uniform float streak_scale;
uniform float edge_width;
uniform float splat_distortion;
uniform float dust_side;
uniform float max_opacity;
uniform float roughness_variation;
uniform float detail_strength;

// Order matches ContaminationState.KINDS and SPLAT_CAPACITY.
const int BLOOD = 0;
const int SEWAGE = 1;
const int MUD = 2;
const int WATER = 3;
const int DUST = 4;
uniform vec4 layers[5]; // global coverage, wetness, fill height, opacity
uniform vec4 dry_finish[5]; // linear RGB, roughness
uniform vec4 wet_finish[5];
uniform vec2 reflection[5];
uniform int splat_count;
uniform vec4 splat_spheres[32];
uniform vec4 splat_info[32];

varying vec3 object_pos;
varying vec3 object_normal;

void vertex() {
	vec4 p = vec4(VERTEX, 1.0);
	object_pos = vec3(dot(root_row_0, p), dot(root_row_1, p), dot(root_row_2, p));
	mat3 rows = mat3(root_row_0.xyz, root_row_1.xyz, root_row_2.xyz);
	object_normal = normalize(inverse(rows) * NORMAL);
}

// Continuous value noise. The same point always has the same pattern across UV seams.
float hash_cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise_plane(vec2 p) {
	vec2 grid = floor(p);
	vec2 w = fract(p);
	w = w * w * (3.0 - 2.0 * w);
	return mix(mix(hash_cell(grid), hash_cell(grid + vec2(1.0, 0.0)), w.x),
			mix(hash_cell(grid + vec2(0.0, 1.0)), hash_cell(grid + vec2(1.0)), w.x), w.y);
}

float triplanar(vec3 p, vec3 weights) {
	return dot(weights, vec3(noise_plane(p.zy), noise_plane(p.xz), noise_plane(p.xy)));
}

float band(float height, float fill, float stain) {
	float edge = height - fill + edge_width * (0.5 - stain) * 3.0;
	return 1.0 - smoothstep(-edge_width, edge_width, edge);
}

void fragment() {
	vec3 n = normalize(object_normal);
	vec3 w = n * n;
	w *= w;
	w /= dot(w, vec3(1.0));
	vec3 p = object_pos * (noise_tiles / height_range.y);
	float height = (object_pos.y - height_range.x) / height_range.y;
	float pools = triplanar(p + 4.23, w);
	float clumps = triplanar(p * 4.1 + 11.07, w);
	float grain = triplanar(p * 18.7, w);
	float fine = triplanar(p * 55.3, w);
	float trails = triplanar(p * vec3(streak_scale * 3.5, 0.78, streak_scale * 3.5), w);
	float streak = smoothstep(0.55, 0.88, trails) * (1.0 - abs(n.y));
	float stain = 0.38 * pools + 0.32 * clumps + 0.2 * grain + 0.1 * fine + 0.18 * streak;
	float breakup = smoothstep(0.28, 0.66, stain);
	float flakes = smoothstep(0.57, 0.69, 0.52 * grain + 0.48 * fine);

	float mask[5];
	mask[BLOOD] = layers[BLOOD].x * smoothstep(0.55, 0.65, stain + flakes * 0.085);
	mask[SEWAGE] = layers[SEWAGE].x * band(height, layers[SEWAGE].z, 0.6 * stain + 0.4 * trails)
			* smoothstep(0.27, 0.65, 0.64 * stain + 0.36 * trails);
	mask[MUD] = layers[MUD].x * band(height, layers[MUD].z, stain + 0.18 * flakes)
			* smoothstep(0.25, 0.64, stain + 0.1 * flakes);
	mask[WATER] = layers[WATER].x * band(height, layers[WATER].z, stain)
			* smoothstep(0.19, 0.55, 0.48 * pools + 0.52 * stain + 0.1 * streak);
	mask[DUST] = layers[DUST].x * mix(dust_side, 1.0, smoothstep(-0.03, 0.84, n.y)) * breakup;

	for (int i = 0; i < splat_count; i++) {
		vec4 sphere = splat_spheres[i];
		vec3 offset = (object_pos - sphere.xyz) / sphere.w;
		// Longer narrow runs under the point of impact on upright panels.
		offset.y /= 1.0 + step(offset.y, 0.0) * streak;
		float distance_to_hit = length(offset);
		float rim = 0.64 + splat_distortion * (1.55 * (stain - 0.5) + 0.46 * (grain - 0.5) + 0.3 * (fine - 0.5));
		float spot = 1.0 - smoothstep(rim - 0.07, rim + 0.07, distance_to_hit);
		float spray = flakes * smoothstep(0.43, 0.64, clumps) * (1.0 - smoothstep(rim, rim + 0.65, distance_to_hit));
		int kind = int(splat_info[i].x);
		mask[kind] = max(mask[kind], max(spot, spray) * splat_info[i].y);
	}

	// Composite in one transparent pass, returning unpremultiplied material properties.
	float opacity = 0.0;
	vec4 finish = vec4(0.0);
	float spec = 0.0;
	const int order[5] = {4, 1, 2, 0, 3};
	for (int j = 0; j < 5; j++) {
		int k = order[j];
		float wet = layers[k].y;
		if (k == DUST) {
			wet = max(wet, max(mask[WATER] * layers[WATER].y,
					max(mask[SEWAGE] * layers[SEWAGE].y, mask[MUD] * layers[MUD].y)));
		}
		float a = mask[k] * layers[k].w * (0.84 + 0.16 * smoothstep(0.25, 0.65, fine));
		if (k == WATER) {
			a *= wet;
		}
		vec4 surface = mix(dry_finish[k], wet_finish[k], wet);
		surface.rgb *= 0.2 + 0.55 * clumps + 0.56 * grain + 0.48 * fine;
		finish = mix(finish, surface, a);
		spec = mix(spec, mix(reflection[k].x, reflection[k].y, wet), a);
		opacity = mix(opacity, 1.0, a);
	}
	if (opacity < 0.002) {
		discard;
	}
	vec3 base = textureLod(base_scene, SCREEN_UV, 0.0).rgb;
	float lightness = dot(base, vec3(0.2126, 0.7152, 0.0722));
	float detail = mix(1.0, 0.14 + smoothstep(0.0, 0.38, lightness), detail_strength);
	ALBEDO = (finish.rgb / opacity) * detail;
	ROUGHNESS = clamp(finish.a / opacity + roughness_variation * (grain - 0.5), 0.0, 1.0);
	SPECULAR = spec / opacity;
	ALPHA = min(opacity, max_opacity);
}
