shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// A short, feathered shaft in front of the lens. The lamp's local -Z is its beam axis.
void vertex() {
	float along = UV.y * 1.9 - .16;
	VERTEX = vec3((UV.x - .5) * (.42 + max(0.,along)*.84*.70), 0., -along);
}

void fragment() {
	float d = UV.y * 1.9 - .16;
	float edge = abs(UV.x * 2. - 1.);
	float core = exp(-edge*edge*10. - d*d*110.);
	float mist = (1. - smoothstep(0.,1.,edge)) * smoothstep(-.04,.08,d) * (1.-smoothstep(.0,1.72,d));
	ALBEDO = vec3(1.,.94,.78);
	ALPHA = core*.78 + mist*.105;
}
