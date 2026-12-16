shader_type spatial;
uniform sampler2D poses : filter_nearest, repeat_disable;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap;
varying vec3 tint;
uniform sampler2D fall_weights : filter_nearest, repeat_disable;
uniform sampler2D fall_joints : filter_nearest, repeat_disable;
vec3 turned(vec4 q, vec3 v) {
	return v+2.0*cross(q.xyz,cross(q.xyz,v)+q.w*v);
}
void deform(int bone, int row, float w, vec3 v, vec3 n, inout vec3 p, inout vec3 normal) {
	if (w < .001 || bone < 1) return;
	int col=(bone-1)*2;
	vec4 q=texelFetch(fall_joints,ivec2(col,row),0);
	vec3 shift=texelFetch(fall_joints,ivec2(col+1,row),0).xyz;
	p+=w*(turned(q,v)+shift-v);
	normal+=w*(turned(q,n)-n);
}
void vertex() {
	float f = fract(INSTANCE_CUSTOM.x)*24.0;
	int a = int(f)*2;
	int b = (a+2)%48;
	VERTEX = mix(texelFetch(poses,ivec2(VERTEX_ID,a),0).rgb,texelFetch(poses,ivec2(VERTEX_ID,b),0).rgb,fract(f));
	NORMAL = normalize(mix(texelFetch(poses,ivec2(VERTEX_ID,a+1),0).rgb,texelFetch(poses,ivec2(VERTEX_ID,b+1),0).rgb,fract(f)));
	float slump = smoothstep(.87,1.72,VERTEX.y)*INSTANCE_CUSTOM.y;
	VERTEX.z += slump*.22;
	VERTEX.y -= slump*.12;
	// Only reacting instances use the two spare channels of the walk batch.
	if (INSTANCE_CUSTOM.z >= 1.5) {
		int row=int(round(INSTANCE_CUSTOM.z))-2;
		vec4 skin=texelFetch(fall_weights,ivec2(VERTEX_ID,0),0);
		vec3 v=VERTEX, n=NORMAL;
		deform(int(skin.x),row,skin.z,v,n,VERTEX,NORMAL);
		deform(int(skin.y),row,skin.w,v,n,VERTEX,NORMAL);
		NORMAL=normalize(NORMAL);
	} else if (INSTANCE_CUSTOM.z > 0.0) {
		float bend = INSTANCE_CUSTOM.z;
		float lateral = INSTANCE_CUSTOM.w*2.0-1.0;
		float torso = smoothstep(.81,1.12,VERTEX.y);
		float shin = 1.0-smoothstep(.35,.57,VERTEX.y);
		float leg = smoothstep(-.06,.06,VERTEX.x)*2.0-1.0;
		float hinge = bend*(torso*.46+shin*(.65+.38*leg*lateral));
		float c = cos(hinge);
		float s = sin(hinge);
		mat2 tilt = mat2(vec2(c,s),vec2(-s,c));
		vec2 pivot = vec2(mix(.47,.94,torso),0.0);
		VERTEX.yz = pivot+tilt*(VERTEX.yz-pivot);
		NORMAL.yz = tilt*NORMAL.yz;
		float twist = bend*lateral*torso*.63;
		c = cos(twist);
		s = sin(twist);
		mat2 turn = mat2(vec2(c,s),vec2(-s,c));
		VERTEX.xz = turn*VERTEX.xz;
		NORMAL.xz = turn*NORMAL.xz;
	}
	tint=COLOR.rgb;
}
void fragment(){
	vec3 c=texture(diffuse_map,UV).rgb;
	ALBEDO=mix(c,vec3(dot(c,vec3(.21,.72,.07))),.28)*tint;
	ROUGHNESS=.79;
}