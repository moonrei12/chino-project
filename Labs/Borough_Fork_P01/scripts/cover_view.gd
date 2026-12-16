extends RefCounted
# Only the batches crossed by the camera-to-hull segments receive the cut material.
var groups=[]
var variants={}
var shared_shaders={}
var active=0
var enabled=true
const CLIP="""
instance uniform vec4 cover_center;
instance uniform float cover_aperture = 0.;
void fragment(){
	if (!IN_SHADOW_PASS && cover_center.w>0.) {
		vec3 w=(INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz;
		float r=length(w.xz-cover_center.xz);
		float open=1.0-smoothstep(35.,40.,r);
		if(cover_aperture>0.0){
			// Measure on the plane through the hull, independent of roof height.
			vec3 c=(VIEW_MATRIX*vec4(cover_center.xyz+vec3(0.,1.45,0.),1.)).xyz;
			float radius=length(VERTEX.xy*(c.z/min(VERTEX.z,-.001))-c.xy);
			open*=1.-smoothstep(cover_aperture-3.2,cover_aperture,radius);
		}
		open*=smoothstep(cover_center.y+.36,cover_center.y+.65,w.y)*cover_center.w;
		float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
		if(open>grain) discard;
	}
"""
const BASIC="""shader_type spatial;
uniform vec4 base:source_color=vec4(1.);
uniform bool vertex_color=false;
void fragment(){
	ALBEDO=base.rgb*(vertex_color?COLOR.rgb:vec3(1.));
	ROUGHNESS=.77;
}
"""
func variant(src):
	if src and src.has_meta("apex_clip"):return src
	var key=src.get_instance_id() if src else 0
	if variants.has(key):return variants[key]
	var code:String=src.shader.code if src is ShaderMaterial and src.shader.code.contains("void fragment()") else BASIC
	var mat:ShaderMaterial=src.duplicate() if src is ShaderMaterial else ShaderMaterial.new()
	if not shared_shaders.has(code):
		var shader=Shader.new()
		shader.code=code.replace("void fragment() {","void fragment(){").replace("void fragment(){",CLIP)
		shared_shaders[code]=shader
	mat.shader=shared_shaders[code]
	if src is StandardMaterial3D:
		mat.set_shader_parameter("base",src.albedo_color)
		mat.set_shader_parameter("vertex_color",src.vertex_color_use_as_albedo)
	variants[key]=mat
	return mat

func add(root:Node3D,box:AABB,recess:bool=false):
	var nodes=root.find_children("*","GeometryInstance3D",true,false)
	if root is GeometryInstance3D:nodes.append(root)
	var group={"root":root,"box":box,"parts":[],"mix":0.,"hold":0.,"radius":6.8,"recess":recess,
		"broad":box.grow(4.3),"shell":root.has_method("shell_entry")}
	for node in nodes:
		if not (node is MeshInstance3D or node is MultiMeshInstance3D or node is Label3D):continue
		group.parts.append({"node":node,"src":null,"variant":null})
	groups.append(group)

func setup(g):
	# Prepare the two shared cut shaders once. New damage only uploads cut rectangles.
	for code in [BASIC,g.kit.paint("brick").shader.code]:
		var s=Shader.new()
		s.code=code.replace("void fragment() {","void fragment(){").replace("void fragment(){",CUT).replace("void fragment(){",CLIP)
		cutters[code]=s
	# Building shells, walls and their broken facades only. Props retain their own materials.
	for n in g.get_children():
		if n.has_meta("footprint"):
			var d=n.get_meta("footprint")
			add(n,AABB(Vector3(-d.x,0.,-d.z),Vector3(d.x*2.,d.y+.7,d.z*2.)))
		elif n.has_meta("screen_wall"):
			add(n,n.get_meta("screen_wall"))
			# Only authored, fixed buildings qualify. Newly spawned rubble and
			# movable sections always take the normal per-tick path.
			if g.fork_mode:groups.back().fixed_wall=true
	for wall in g.walls:
		add(wall.visual,AABB(Vector3(-.3,-3.75,-1.),Vector3(3.1,7.8,2.)))
		add(wall.rubble,AABB(Vector3(-.5,0.,-1.),Vector3(2.7,7.8,2.)),true)

	warm_materials(g)
	if g.fork_mode and DisplayServer.get_name()!="headless":
		prime_frontages()

# Hidden instances alone do not compile every draw pipeline. Render the
# visible street once with the real cut shader, its aperture still closed.
# Restore intact materials only if no damage or active cut took ownership.
func prime_frontages():
	var pending=[]
	for section in groups:
		if section.root.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		for part in section.parts:
			var obj=part.node
			if not obj is MeshInstance3D:continue
			if not obj.has_meta("damage_finish") and not obj.name.ends_with("_Glaze"):continue
			part.src=obj.material_override
			part.variant=variant(part.src)
			obj.material_override=part.variant
			pending.append([section,part])
	RenderingServer.frame_post_draw.connect(restore_frontages.bind(pending),CONNECT_ONE_SHOT)

func restore_frontages(pending:Array):
	for pair in pending:
		var part=pair[1]
		if pair[0].mix>0. or not is_instance_valid(part.node):continue
		if part.variant and part.node.material_override==part.variant:
			part.node.material_override=part.src
		part.variant=null

# Godot Forward+ can prepare pipelines from hidden instances during map loading.
# Use the real vertex formats, including MultiMesh colors and model attributes.
func warm_materials(g):
	var root:=Node3D.new()
	root.name="FacadeShaderWarmup"
	root.hide()
	g.add_child(root)
	var known:Dictionary={}
	for section in groups:
		for part in section.parts:
			var source=part.node
			if not (source is MeshInstance3D or source is MultiMeshInstance3D):continue
			var src=source.material_override
			if not src:continue
			var code:String=src.shader.code if src is ShaderMaterial else BASIC
			var batch:bool=source is MultiMeshInstance3D
			var key=[code,batch,source.multimesh.use_colors if batch else false]
			if known.has(key):continue
			known[key]=true
			var materials=[variant(src)]
			if cutters.has(code) and batch:
				var cut:ShaderMaterial=src.duplicate() if src is ShaderMaterial else ShaderMaterial.new()
				cut.shader=cutters[code]
				materials.append(cut)
			for material in materials:
				var instance
				if batch:
					instance=MultiMeshInstance3D.new()
					instance.multimesh=source.multimesh
				else:
					instance=MeshInstance3D.new()
					instance.mesh=source.mesh
				instance.material_override=material
				root.add_child(instance)

# The front of a damaged bay is empty. Do not punch a second, temporary
# hole through its lining when the player and camera are both street-side.
func street_side(box:AABB,eye:Vector3,center:Vector3)->bool:
	for k in [0,2]:
		if eye[k]<box.position[k] and center[k]<=box.position[k]+.025:return true
		if eye[k]>box.end[k] and center[k]>=box.end[k]-.025:return true
	return false

func cut_open(section:Dictionary,entry:Vector3)->bool:
	if entry.y>=3.48:return false
	for r:Vector4 in section.cuts.values():
		if entry.x>=r.x and entry.z>=r.y and entry.x<=r.z and entry.z<=r.w:return true
	return false

# The centre is always tested first. Transform the remaining 14 points
# only if a section needs more than a centre check this tick.
var offsets:=PackedVector3Array()
var probes:=PackedVector3Array()
func _init():
	offsets.append(Vector3(0.,1.6,0.))
	for x:float in [-1.48,0.,1.48]:
		for z:float in [-2.48,-1.24,0.,1.24,2.48]:
			if x!=0. or z!=0.:offsets.append(Vector3(x,1.25,z))
	probes.resize(offsets.size())

# A segment joining two endpoints that move <= GUARD can move at most
# GUARD at every interpolation fraction. Test the padded WORLD bounds
# of the original local broad phase. Do not cull actual scene geometry.
const GUARD:=1.5
var candidates:Array[Dictionary]=[]
var last_eye:Vector3
var last_center:Vector3
var indexed:=-1

func select_sections(eye:Vector3,center:Vector3):
	if indexed==groups.size() and last_eye.distance_squared_to(eye)<GUARD*GUARD and last_center.distance_squared_to(center)<GUARD*GUARD:
		return
	last_eye=eye
	last_center=center
	indexed=groups.size()
	candidates.clear()
	for section:Dictionary in groups:
		if section.has("fixed_wall") and section.mix==0. and section.hold==0.:
			var root:Node3D=section.root
			if not is_instance_valid(root):continue
			var bounds:AABB=root.global_transform*section.broad
			if bounds.grow(GUARD+.01).intersects_segment(eye,center)==null:continue
		candidates.append(section)

func step(g,dt:float):
	var pedestrian:bool=g.on_foot and g.fork_mode
	var center:Vector3=g.walker.global_position+Vector3.UP if pedestrian else g.tank.global_position
	var eye:Vector3=g.camera.global_position
	var mesh:Transform3D=g.tank_mesh.global_transform
	var sampled:=0
	var mounted:bool=enabled and (not g.on_foot or pedestrian)
	active=0
	select_sections(eye,center)
	for section:Dictionary in candidates:
		var root:Node3D=section.root
		if not is_instance_valid(root):continue
		var hits:=0
		var middle:=false
		var near:=mounted and root.global_position.distance_squared_to(center)<2500.
		# Do not skip hold timers or the final restore on a fading section.
		if not near and section.mix==0. and section.hold==0.:continue
		var eligible:bool=mounted and root.is_visible_in_tree()
		if eligible and near:
			var inv:=root.global_transform.affine_inverse()
			var start:=inv*eye
			var box:AABB=section.box
			var focus:=inv*center
			var cut:bool=section.has("cuts")
			var broad:AABB=section.broad
			if broad.intersects_segment(start,focus)!=null:
				var shell:bool=section.shell
				var outside:bool=(cut or section.recess) and street_side(box,start,focus)
				for i in (1 if pedestrian else probes.size()):
					# Edge probes behind an intact view of the deck must not fade
					# the facade facing us. Keep genuine overhead and foreground hits.
					if outside and i>0:break
					if i>=sampled:
						probes[i]=center if pedestrian else mesh*offsets[i]
						sampled=i+1
					var entry=root.shell_entry(start,inv*probes[i]) if shell else box.intersects_segment(start,inv*probes[i])
					if entry==null:continue
					if cut and cut_open(section,root.global_transform*entry):continue
					if section.recess and start.x<box.position.x and entry.y<3.32:continue
					hits+=1
					if i==0:middle=true
					if hits>=11:break # aperture smoothstep saturates at 11
		# Ignore a single grazing corner. Hold across brief gaps in adjacent walls.
		var open:=middle or hits>=2
		if not open and section.hold==0. and section.mix==0.:continue
		if open:section.hold=.067
		else:section.hold=maxf(0.,section.hold-dt) if eligible else 0.
		var keep:bool=open or section.hold>0.
		if not keep and section.mix==0.:continue
		if keep:active+=1
		var amount:=1. if keep else 0.
		section.mix=move_toward(section.mix,amount,dt*(6.8 if keep else 4.7))
		if open:
			var radius:=lerpf(6.8,40.,smoothstep(5.,11.,float(hits)))
			section.radius=lerpf(section.radius,radius,1.-exp(-dt*9.))
		if section.mix==0.:section.radius=6.8
		var alpha:=smoothstep(0.,1.,section.mix)
		for part in section.parts:
			var node=part.node
			if not is_instance_valid(node):continue
			if node is Label3D:
				node.transparency=alpha
				continue
			if part.has("damaged") or node.has_meta("apex_clip"):
				node.set_instance_shader_parameter("cover_center",Vector4(center.x,center.y,center.z,alpha))
				node.set_instance_shader_parameter("cover_aperture",section.radius)
				continue
			if section.mix==0.:
				if part.variant and node.material_override==part.variant:node.material_override=part.src
				part.variant=null
				continue
			if part.variant==null or node.material_override!=part.variant:
				part.src=node.material_override
				var base=part.src
				if not base and node is MeshInstance3D:base=node.get_active_material(0)
				part.variant=variant(base)
				node.material_override=part.variant
			node.set_instance_shader_parameter("cover_center",Vector4(center.x,center.y,center.z,alpha))
			node.set_instance_shader_parameter("cover_aperture",section.radius)
# Separate permanent exterior damage from the temporary camera opening.
const CUT="""
uniform int cut_total = 0;
uniform vec4 cuts[32];
void fragment(){
	vec3 hit_world=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	if(hit_world.y<3.48){
		for(int i=0;i<cut_total;i++){
			vec4 r=cuts[i];
			if(hit_world.x>=r.x && hit_world.z>=r.y && hit_world.x<=r.z && hit_world.z<=r.w)discard;
		}
	}
"""
var cutters={}
func breach(root:Node3D,id:int,rect:Rect2):
	for section in groups:
		if section.root!=root:continue
		if not section.has("cuts"):section.cuts={}
		section.cuts[id]=Vector4(rect.position.x,rect.position.y,rect.end.x,rect.end.y)
		var cuts=PackedVector4Array(section.cuts.values())
		cuts.resize(32)
		for part in section.parts:
			var node=part.node
			if not node is MultiMeshInstance3D:continue
			if not part.has("damaged"):
				var src=part.src if part.variant else node.material_override
				if not src:continue
				var code:String=src.shader.code if src is ShaderMaterial else BASIC
				if not cutters.has(code):
					var shader=Shader.new()
					shader.code=code.replace("void fragment() {","void fragment(){").replace("void fragment(){",CUT).replace("void fragment(){",CLIP)
					cutters[code]=shader
				var mat:ShaderMaterial=src.duplicate() if src is ShaderMaterial else ShaderMaterial.new()
				mat.shader=cutters[code]
				if src is StandardMaterial3D:
					mat.set_shader_parameter("vertex_color",src.vertex_color_use_as_albedo)
					mat.set_shader_parameter("base",src.albedo_color)
				part.damaged=mat
				part.src=mat
				node.material_override=mat
				part.variant=null
			part.damaged.set_shader_parameter("cut_total",section.cuts.size())
			part.damaged.set_shader_parameter("cuts",cuts)
		return
