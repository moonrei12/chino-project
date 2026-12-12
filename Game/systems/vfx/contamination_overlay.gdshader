shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

// Shared by the pieces of one target. Per-mesh rows map VERTEX into its rest frame.
instance uniform vec4 root_row_0 : instance_index(0) = vec4(1.0, 0.0, 0.0, 0.0);
instance uniform vec4 root_row_1 : instance_index(1) = vec4(0.0, 1.0, 0.0, 0.0);
instance uniform vec4 root_row_2 : instance_index(2) = vec4(0.0, 0.0, 1.0, 0.0);
// Keep stamped details and seams visible even under several opaque stains.
uniform sampler2D base_scene : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 height_range;
uniform bool is_tank;
uniform vec2 tank_extent;
uniform float tank_deposit_height;
uniform float tank_spray_span;
uniform float tank_track_center;
uniform float tank_front_start;
uniform float tank_fan_strength;
uniform float blotch_scale_m;
uniform float droplet_scale_m;
uniform float streak_width_m;
uniform float streak_length_m;
uniform float spray_threshold;
uniform float streak_threshold;
uniform float warp_strength;
uniform float cavity_strength;
uniform float relief_m;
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

// Tetrahedral gradient noise in metres. Adjacent faces sample the same 3D field.
vec3 gradient(vec3 cell) {
	vec3 h = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yxz + 33.33);
	return normalize(fract((h.xxy + h.yxx) * h.zyx) * 2.0 - 1.0);
}

float simplex(vec3 p) {
	vec3 cell = floor(p + dot(p, vec3(1.0 / 3.0)));
	vec3 a = p - cell + dot(cell, vec3(1.0 / 6.0));
	vec3 rank = step(a.yzx, a);
	vec3 first = min(rank, 1.0 - rank.zxy);
	vec3 second = max(rank, 1.0 - rank.zxy);
	vec3 b = a - first + 1.0 / 6.0;
	vec3 c = a - second + 1.0 / 3.0;
	vec3 d = a - 0.5;
	vec4 falloff = max(0.5 - vec4(dot(a, a), dot(b, b), dot(c, c), dot(d, d)), 0.0);
	falloff *= falloff;
	vec4 slopes = vec4(dot(a, gradient(cell)), dot(b, gradient(cell + first)),
			dot(c, gradient(cell + second)), dot(d, gradient(cell + 1.0)));
	return 100.0 * dot(falloff * falloff, slopes);
}

// Suppress octaves smaller than a pixel before thresholding the result.
float filtered_noise(vec3 p, float footprint) {
	return simplex(p) * (1.0 - smoothstep(0.16, 0.55, footprint));
}

float fbm(vec3 p, float footprint) {
	vec3 warp = vec3(simplex(p + 7.2), simplex(p.zxy - 3.8), simplex(p.yzx + 17.5));
	p += warp_strength * warp;
	return 0.54 * filtered_noise(p, footprint)
			+ 0.28 * filtered_noise(p.yzx * 2.03 + 11.2, footprint * 2.03)
			+ 0.15 * filtered_noise(p.zxy * 4.17 - 5.3, footprint * 4.17)
			+ 0.08 * filtered_noise(p * 8.49 + 21.6, footprint * 8.49);
}

float threshold(float field, float softness) {
	float width = max(softness, 0.5 * fwidth(field));
	return smoothstep(-width, width, field);
}

// Shallow contacts can stop the coating below the vehicle's normal splash line.
float band(float height, float fill, float stain) {
	float edge = fill - height + edge_width * (stain - 0.5) * 3.0;
	return threshold(edge, edge_width);
}

// Surface gradient from virtual film thickness, in view space. No UVs required.
vec3 film_normal(vec3 normal, vec3 position, float thickness) {
	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec3 u = cross(dy, normal);
	vec3 v = cross(normal, dx);
	float determinant = dot(dx, u);
	vec3 slope = dFdx(thickness) * u + dFdy(thickness) * v;
	return normalize(normal - slope * sign(determinant) / max(abs(determinant), 1e-9));
}

void fragment() {
	vec3 n = normalize(object_normal);
	float height = (object_pos.y - height_range.x) / height_range.y;
	float pixel = max(length(dFdx(object_pos)), length(dFdy(object_pos)));
	float upright = 1.0 - smoothstep(0.12, 0.85, abs(n.y));
	float upward = smoothstep(-0.03, 0.84, n.y);
	vec3 base = textureLod(base_scene, SCREEN_UV, 0.0).rgb;
	float lightness = dot(base, vec3(0.2126, 0.7152, 0.0722));
	// Dark seams and downward faces approximate sheltered recesses.
	float cavity = cavity_strength * max(max(-n.y, 0.0), 1.0 - smoothstep(0.0, 0.17, lightness));

	float pools = fbm(object_pos / blotch_scale_m, pixel / blotch_scale_m);
	vec3 spray_pos = object_pos / droplet_scale_m;
	float clumps = filtered_noise(spray_pos.yzx * 0.31 - 14.5, pixel * 0.31 / droplet_scale_m);
	float grain = filtered_noise(spray_pos + 5.4, pixel / droplet_scale_m);
	float fine = filtered_noise(spray_pos.zxy * 2.64 - 8.6, pixel * 2.64 / droplet_scale_m);
	vec3 stream_pos = object_pos / vec3(streak_width_m, streak_length_m, streak_width_m);
	stream_pos.y *= 0.52;
	stream_pos.xz += vec2(pools, clumps) * vec2(0.22, 0.065);
	float trails = filtered_noise(stream_pos, pixel / streak_width_m);
	float run = upright * threshold(trails - streak_threshold, 0.10);
	// The centre of each rivulet travels farther than its edges.
	float runoff = streak_length_m * run * mix(0.45, 1.0, smoothstep(0.0, 0.48, trails - streak_threshold));
	float stain = 0.5 + 0.64 * pools + 0.23 * clumps + 0.18 * grain + 0.12 * fine;

	float deposit = 1.0;
	float spray_height = 0.0;
	float impact = 1.0;
	float fan = 0.0;
	if (is_tank) {
		vec2 hull = object_pos.xz / tank_extent;
		float track = smoothstep(0.60, 1.0, abs(hull.x) / tank_track_center);
		float front = smoothstep(tank_front_start, 1.01, -hull.y);
		float rise = height / tank_deposit_height;
		// Rear spray opens out from the two tracks as it travels up the skirts.
		float spread = 0.09 + 0.26 * clamp(rise, 0.0, 1.5);
		vec2 origin = vec2(abs(hull.x) - tank_track_center, hull.y - 0.64 - 0.22 * rise);
		fan = tank_fan_strength * (1.0 - smoothstep(0.0, spread, length(origin)))
				* smoothstep(0.38, 1.0, rise);
		float sheltered = track * upward * (1.0 - smoothstep(0.89, 1.05, rise));
		float level = rise - 0.14 * track - 0.18 * max(-n.y, 0.0) + 0.14 * upward - 0.48 * fan;
		level -= 0.22 * sheltered;
		deposit = 1.0 - smoothstep(0.22, 1.28, level - 0.32 * pools - 0.11 * clumps);
		spray_height = clamp((height - tank_deposit_height) / tank_spray_span, 0.0, 1.0);
		impact = (1.0 - smoothstep(0.75, 1.33, level)) * max(front, track * 0.78);
	}

	// Small islands survive the falloff above the main film. Only the fine
	// spray remains near the roof, clustered around the larger splashes.
	float clusters = 0.38 * pools + 0.37 * clumps + 0.15 * run + 0.34 * fan;
	float drops = 0.75 * grain + 0.28 * fine - 0.35 * spray_height;
	float beads = 0.84 * fine + 0.14 * grain - 0.07;
	float spray = threshold(max(drops, beads) + clusters - spray_threshold - 0.24 * spray_height, 0.075);
	float residue = stain + cavity + 0.18 * run;
	float mud = smoothstep(0.25, 0.64, residue);
	float sewage = smoothstep(0.27, 0.65, 0.76 * residue + 0.24 * (0.5 + trails));
	float water = smoothstep(0.19, 0.55, 0.5 * residue + 0.5 * (0.5 + pools) + 0.1 * run);
	if (is_tank) {
		float clots = threshold(residue + 0.50 * deposit - 0.81, 0.15);
		float film = deposit * (0.63 + 0.37 * mud);
		float flecks = spray * (1.0 - 0.55 * spray_height);
		mud = max(max(film, clots * smoothstep(0.0, 0.28, deposit)), flecks);
		float rivulets = max(flecks, run * sqrt(deposit) * smoothstep(0.10, 0.54, stain));
		sewage = max(mix(0.32, 1.0, sewage) * deposit, rivulets);
		water = max(water * deposit, rivulets);
	}

	float mask[5];
	float blood = threshold(stain + 0.26 * run - 0.66, 0.065);
	mask[BLOOD] = layers[BLOOD].x * max(blood * impact, spray * 0.72);
	mask[SEWAGE] = layers[SEWAGE].x * band(height, layers[SEWAGE].z, residue) * sewage;
	mask[MUD] = layers[MUD].x * band(height, layers[MUD].z, stain) * mud;
	mask[WATER] = layers[WATER].x * band(height, layers[WATER].z, stain) * water;
	mask[DUST] = layers[DUST].x * mix(dust_side, 1.0, upward) * smoothstep(0.22, 0.70, stain);

	float rim = 0.59 + splat_distortion * (0.90 * (stain - 0.5) + 0.17 * grain + 0.15 * fine);
	for (int i = 0; i < splat_count; i++) {
		int kind = int(splat_info[i].x);
		vec4 sphere = splat_spheres[i];
		vec3 offset = object_pos - sphere.xyz;
		float distance_to_hit = length(offset) / sphere.w;
		// Extend liquid below the impact only, never sideways over a horizontal face.
		if (kind != DUST) {
			offset.y += min(max(-offset.y, 0.0), runoff);
		}
		float bias = kind == BLOOD ? impact : deposit;
		float core = threshold(rim * sqrt(bias) - length(offset) / sphere.w, 0.065)
				* smoothstep(0.0, 0.4, bias);
		float mist = spray * (1.0 - smoothstep(0.62, 1.48, distance_to_hit));
		float spot = kind == DUST ? 1.0 - smoothstep(0.0, 1.0, distance_to_hit) : max(core, mist);
		mask[kind] = max(mask[kind], spot * splat_info[i].y);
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
		vec4 surface = mix(dry_finish[k], wet_finish[k], wet);
		float a = mask[k] * layers[k].w;
		if (k == BLOOD) {
			// Dense centres absorb transmitted light. The thin rim is less glossy.
			a *= (2.0 - mask[k]) * (1.0 - 0.06 * smoothstep(0.20, 0.68, -grain - 0.38 * fine));
			surface.rgb *= 1.31 - 0.40 * mask[k] + 0.25 * pools + 0.18 * clumps + 0.10 * fine;
			surface.a += wet * (1.0 - mask[k]) * 0.32;
		} else {
			a *= k == MUD ? 0.96 + 0.04 * fine : 0.92 + 0.08 * fine;
			surface.rgb *= max(0.30, 1.0 + 0.27 * pools + 0.18 * clumps + 0.29 * grain + 0.24 * fine);
		}
		if (k == WATER) {
			a *= wet;
		}
		finish = mix(finish, surface, a);
		spec = mix(spec, mix(reflection[k].x, reflection[k].y, wet), a);
		opacity = mix(opacity, 1.0, a);
	}
	float thickness = max(mask[BLOOD] * (0.8 + 0.25 * pools + 0.10 * grain),
			max(mask[MUD] * (0.84 + 0.30 * grain + 0.24 * fine), 0.44 * max(mask[WATER], mask[SEWAGE])));
	NORMAL = film_normal(NORMAL, VERTEX, thickness * relief_m);
	if (opacity < 0.002) {
		discard;
	}
	float detail = mix(1.0, 0.14 + smoothstep(0.0, 0.38, lightness), detail_strength);
	// Recover contrast in dark tread grooves even under opaque dried residue.
	detail += detail_strength * mask[BLOOD] * 0.35 * smoothstep(0.01, 0.12, lightness)
			* (1.0 - smoothstep(0.12, 0.32, lightness));
	ALBEDO = (finish.rgb / opacity) * detail;
	ROUGHNESS = clamp(finish.a / opacity + roughness_variation * grain * 0.5, 0.0, 1.0);
	SPECULAR = spec / opacity;
	ALPHA = min(opacity, max_opacity);
}
