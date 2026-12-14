extends RefCounted
# Runtime GPU chains for the crowd's VAT mesh. No collision layer or AI feedback.
const SKIN=preload("res://assets/people/fall_skin.res")
const STRIDE=24
var rd:RenderingDevice
var program:RID
var pipeline:RID
var uniforms:RID
var actors:RID
var anchors:RID
var history:RID
var output:RID
var texture:=Texture2DRD.new()
var active:=false
var packet:=PackedFloat32Array()
var count:=0

func setup(limit:int,material:ShaderMaterial):
	if not RenderingServer.get_rendering_device(): return
	material.set_shader_parameter("fall_weights",SKIN)
	material.set_shader_parameter("fall_joints",texture)
	var pivots:PackedFloat32Array=SKIN.get_meta("anchors")
	RenderingServer.call_on_render_thread(_create.bind(limit,pivots.to_byte_array()))

func _create(limit:int,pivots:PackedByteArray):
	rd=RenderingServer.get_rendering_device()
	var src:=RDShaderSource.new()
	src.source_compute=SOLVER
	var code:=rd.shader_compile_spirv_from_source(src)
	if not code.compile_error_compute.is_empty():
		push_error(code.compile_error_compute)
		return
	program=rd.shader_create_from_spirv(code)
	pipeline=rd.compute_pipeline_create(program)
	actors=rd.storage_buffer_create(STRIDE*4*limit)
	anchors=rd.storage_buffer_create(pivots.size(),pivots)
	history=rd.storage_buffer_create(16*16*limit)
	var fmt:=RDTextureFormat.new()
	fmt.width=16
	fmt.height=limit
	fmt.format=RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	fmt.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	output=rd.texture_create(fmt,RDTextureView.new())
	rd.texture_clear(output,Color(0,0,0,0),0,1,0,1)
	texture.texture_rd_rid=output
	var bindings:Array[RDUniform]=[]
	for rid in [actors,anchors,history,output]:
		var u:=RDUniform.new()
		u.binding=bindings.size()
		u.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE if rid==output else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.add_id(rid)
		bindings.append(u)
	uniforms=rd.uniform_set_create(bindings,program,0)
	active=rd.uniform_set_is_valid(uniforms)

func add(index:int,t:Transform3D,f,floor_y:float):
	var b:=t.basis
	var v:Vector3=f.d*f.v+Vector3.UP*f.up
	packet.append_array(PackedFloat32Array([
		b.x.x,b.x.y,b.x.z,0., b.y.x,b.y.y,b.y.z,0., b.z.x,b.z.y,b.z.z,0.,
		t.origin.x,t.origin.y,t.origin.z,floor_y,
		index,f.age,f.pose.r,f.pose.g, v.x,v.y,v.z,f.side]))
	count+=1

func flush(dt:float):
	if not count: return
	var params:=PackedFloat32Array([count,dt,0.,0.]).to_byte_array()
	RenderingServer.call_on_render_thread(_dispatch.bind(packet.to_byte_array(),params,ceili(count/16.)))
	packet.clear()
	count=0

func _dispatch(bytes:PackedByteArray,params:PackedByteArray,groups:int):
	rd.buffer_update(actors,0,bytes.size(),bytes)
	var list:=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list,pipeline)
	rd.compute_list_bind_uniform_set(list,uniforms,0)
	rd.compute_list_set_push_constant(list,params,16)
	rd.compute_list_dispatch(list,groups,1,1)
	rd.compute_list_end()

func dispose():
	RenderingServer.call_on_render_thread(_free_buffers)

func _free_buffers():
	if not rd: return
	active=false
	texture.texture_rd_rid=RID()
	for rid in [uniforms,pipeline,program,history,anchors,actors,output]:
		if rid.is_valid(): rd.free_rid(rid)

const SOLVER="""
#version 450
// One invocation per chain. Joints persist in world space between physics ticks.
layout(local_size_x=64) in;
layout(set=0,binding=0,std430) readonly buffer Actors { vec4 inputs[]; };
layout(set=0,binding=1,std430) readonly buffer Walk { vec4 pivots[]; };
layout(set=0,binding=2,std430) buffer History { vec4 points[]; };
layout(set=0,binding=3,rgba32f) uniform writeonly image2D skin;
layout(push_constant,std430) uniform Params { float count, dt, pad0, pad1; } pc;
vec3 unit(vec3 v, vec3 fallback) {
	return dot(v,v)>1e-9 ? normalize(v) : fallback;
}
vec4 arc(vec3 a, vec3 b) {
	vec3 u=normalize(a), v=normalize(b);
	return normalize(vec4(cross(u,v),max(0.001,1.0+dot(u,v))));
}
vec3 rotate_q(vec4 q, vec3 v) { return v+2.0*cross(q.xyz,cross(q.xyz,v)+q.w*v); }
vec3 joint(int idx,float phase,float slump) {
	int a=int(phase);
	vec3 v=mix(pivots[12*a+idx].xyz,pivots[12*((a+1)%24)+idx].xyz,fract(phase));
	return v+vec3(0,-.12,.22)*smoothstep(.87,1.72,v.y)*slump;
}
vec3 predict(vec3 p, vec3 prev, float ground) {
	vec3 v=(p-prev)*.964;
	if (p.y<ground+.008) v.xz*=.58;
	return p+v-vec3(0,9.81*pc.dt*pc.dt,0);
}
vec3 cone(vec3 v, vec3 axis, float limit) {
	float k=dot(v,axis);
	if(k>=limit) return v;
	vec3 tangent=v-axis*k;
	if(dot(tangent,tangent)<1e-8) return axis;
	return axis*limit+normalize(tangent)*sqrt(1.0-limit*limit);
}
// Project onto the floor circle on the parent sphere: no limb stretching.
vec3 floor_limit(vec3 a,vec3 p,float len,float level,vec3 outward){
	if(p.y>=level) return p;
	float dy=clamp(level-a.y,-len,len);
	vec3 xz=unit(vec3(p.x-a.x,0.,p.z-a.z),unit(vec3(outward.x,0.,outward.z),vec3(1,0,0)));
	return a+vec3(0,dy,0)+xz*sqrt(max(0.,len*len-dy*dy));
}
void main(){
	int id=int(gl_GlobalInvocationID.x);
	if(id>=int(pc.count)*4) return;
	int limb=id%4, base=(id/4)*6;
	bool arm=limb<2;
	vec3 origin=inputs[base+3].xyz;
	float ground=inputs[base+3].w;
	mat3 rot=mat3(inputs[base].xyz,inputs[base+1].xyz,inputs[base+2].xyz);
	vec4 data=inputs[base+4], initial=inputs[base+5];
	int actor=int(data.x), key=4*(actor*4+limb);
	float phase=fract(data.z)*24.;
	vec3 a=joint(limb*3,phase,data.w);
	vec3 b=joint(limb*3+1,phase,data.w);
	vec3 c=joint(limb*3+2,phase,data.w);
	vec3 root=origin+rot*a;
	vec3 ab=rot*(b-a), bc=rot*(c-b);
	float l1=length(ab), l2=length(bc);
	float sign_x=(limb%2==0?1.:-1.);
	vec3 out_dir=normalize(rot[0])*sign_x;
	vec3 forward=normalize(rot[2]);
	vec3 rest=normalize(ab+out_dir*(arm?.095:.035));
	vec3 old_b=points[key].xyz, old_c=points[key+1].xyz;
	vec3 prev_b=points[key+2].xyz, prev_c=points[key+3].xyz;
	if(data.y<1.5*pc.dt) {
		old_b=root+ab;
		old_c=old_b+bc;
		vec3 kick=out_dir*(arm?1.65:.74)+forward*(initial.w*sign_x+(arm?.5:-.3));
		prev_b=old_b-pc.dt*(initial.xyz*.84+kick*.57);
		prev_c=old_c-pc.dt*(initial.xyz*.69+kick);
	}
	float floor_b=ground+(arm?.073:.095);
	float floor_c=ground+(arm?.095:.125);
	vec3 p=predict(old_b,prev_b,floor_b), q=predict(old_c,prev_c,floor_c);
	// Limit shoulder/hip swing, constrain elbow/knee bending, project contact.
	for(int iter=0;iter<5;iter++) {
		p.y=max(p.y,floor_b);
		q.y=max(q.y,floor_c);
		vec3 mid=unit(q-p,normalize(bc));
		vec3 delta=(q-p)-mid*l2;
		p+=.36*delta;
		q-=.64*delta;
		vec3 upper=cone(unit(p-root,rest),rest,arm?-.48:.36);
		upper=unit(upper+out_dir*max(0.,(arm?-.09:-.17)-dot(upper,out_dir)),rest);
		p=floor_limit(root,root+upper*l1,l1,floor_b,out_dir);
		upper=(p-root)/l1;
		vec3 lower=unit(q-p,upper);
		vec3 hinge=unit(cross(out_dir,upper),forward)*sign_x*(arm?-1.:1.);
		float lateral=clamp(dot(lower,out_dir),dot(upper,out_dir)-.28,dot(upper,out_dir)+.28);
		lower=unit(lower+out_dir*(lateral-dot(lower,out_dir)),upper);
		lower=unit(lower+hinge*max(0.,-.095-dot(lower,hinge)),upper);
		lower=cone(lower,upper,arm?-.56:-.41);
		q=floor_limit(p,p+lower*l2,l2,floor_c,out_dir);
	}
	points[key]=vec4(p,1);
	points[key+1]=vec4(q,1);
	points[key+2]=vec4(old_b,1);
	points[key+3]=vec4(old_c,1);
	mat3 inv=inverse(rot);
	vec3 at=inv*(p-root), tip=inv*(q-p);
	vec4 upper_q=arc(b-a,at), lower_q=arc(c-b,tip);
	int col=limb*4;
	imageStore(skin,ivec2(col,actor),upper_q);
	imageStore(skin,ivec2(col+1,actor),vec4(a-rotate_q(upper_q,a),p.y-floor_b));
	imageStore(skin,ivec2(col+2,actor),lower_q);
	imageStore(skin,ivec2(col+3,actor),vec4(a+at-rotate_q(lower_q,b),q.y-floor_c));
}
"""