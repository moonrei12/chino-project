shader_type spatial;
varying vec3 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	// Object-space patina. Filter the grain out at gameplay distance.
	vec3 p = local_pos;
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	float detail = 1.0 - smoothstep(.002,.013,pixel);
	float wave = dot(p.xz,vec2(.72,1.0)) + .005*sin(24.*p.y+26.*p.z);
	float grain = sin(510.*wave+2.1*sin(138.*wave+5.*p.y));
	float stain = sin(39.*p.y+17.*p.x)*cos(61.*p.z-29.*p.y);
	float mottled = sin(167.*p.y+80.*p.x)*cos(122.*p.z+79.*p.x);
	float variation = .039*stain + .046*detail*mottled;
	ALBEDO = COLOR.rgb * (1.0 + variation + UV.x*.135*detail*grain);
	METALLIC = UV.y;
	ROUGHNESS = clamp(.565-.36*UV.y + variation + .025*UV.x*grain*detail,.28,.67);
}
