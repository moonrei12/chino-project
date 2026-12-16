extends Node3D
# Cosmetic bodies are isolated from the street's blocking collision layers.
const DEBRIS=1<<25
const STREET=1<<26
const CAP=20
var live:Array=[]
var retired:Array=[]
var made=0
var grounded=0
var lifetime=0.
static var carton_mesh:ArrayMesh
static var carton_mat:StandardMaterial3D
static var door_mesh={}

static func for_scene(g):
	var pool=g.get_node_or_null("FleetDebris")
	if not pool:
		pool=new()
		pool.name="FleetDebris"
		g.add_child(pool)
		var ground=StaticBody3D.new()
		ground.collision_layer=STREET
		ground.collision_mask=0
		var floor_shape=CollisionShape3D.new()
		floor_shape.shape=WorldBoundaryShape3D.new()
		ground.add_child(floor_shape)
		pool.add_child(ground)
	return pool

func _physics_process(dt):
	lifetime+=dt
	for i in range(live.size()-1,-1,-1):
		var item=live[i]
		var rigid=item[0]
		if rigid.position.y< -4.:
			rigid.queue_free()
			live.remove_at(i)
		elif rigid.sleeping or lifetime-item[1]>7.:
			grounded+=1
			rigid.freeze=true
			rigid.collision_layer=0
			rigid.collision_mask=0
			retired.append(rigid)
			live.remove_at(i)
			if retired.size()>24:retired.pop_front().queue_free()
	if live.is_empty():set_physics_process(false)

func release(owner_body,pose:Transform3D,sz:Vector3,kg:float,linear:Vector3,spin:Vector3,visual:Node3D):
	if live.size()>=CAP:live.pop_front()[0].queue_free()
	var rigid=RigidBody3D.new()
	rigid.mass=kg
	rigid.collision_layer=DEBRIS
	rigid.collision_mask=STREET|DEBRIS|1|2|8|32
	rigid.continuous_cd=true
	rigid.angular_damp=.83
	rigid.physics_material_override=PhysicsMaterial.new()
	rigid.physics_material_override.friction=.72
	rigid.physics_material_override.bounce=.13
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=sz
	rigid.add_child(col)
	rigid.add_child(visual)
	rigid.transform=pose
	add_child(rigid)
	rigid.add_collision_exception_with(owner_body)
	rigid.linear_velocity=linear.limit_length(9.)
	rigid.angular_velocity=spin
	live.append([rigid,lifetime])
	made+=1
	set_physics_process(true)
	return rigid

static func block(st,at,sz,col):
	var b=BoxMesh.new()
	b.size=sz
	var arrays=b.get_mesh_arrays()
	for i in arrays[Mesh.ARRAY_INDEX]:
		st.set_color(col)
		st.set_normal(arrays[1][i])
		st.add_vertex(arrays[0][i]+at)

static func parcel(sz:Vector3):
	if not carton_mesh:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		block(st,Vector3.ZERO,Vector3.ONE,Color("98613b"))
		block(st,Vector3.ZERO,Vector3(.144,1.009,1.009),Color("c49258"))
		block(st,Vector3(.22,.506,-.13),Vector3(.26,.005,.38),Color("cfbea2"))
		for side in [-1.,1.]:
			block(st,Vector3(.505*side,.13,.19),Vector3(.01,.34,.34),Color("d5c6a1"))
			for k in 6:
				block(st,Vector3(.511*side,.16,.09+.031*k),Vector3(.005,.19,.011+.004*(k%3)),Color("48382d"))
		st.index()
		carton_mesh=st.commit()
		carton_mat=StandardMaterial3D.new()
		carton_mat.vertex_color_use_as_albedo=true
		carton_mat.roughness=.84
	var obj=MeshInstance3D.new()
	obj.mesh=carton_mesh
	obj.material_override=carton_mat
	obj.scale=sz
	return obj

# Six slots per source, including empty slots. Build only in the baker or on
# missing/stale data. Keep coordinates in the source frame for all instances.
static func panels(mesh:Mesh):
	var a=mesh.surface_get_arrays(0)
	var uv=a[Mesh.ARRAY_TEX_UV2]
	var idx=a[Mesh.ARRAY_INDEX]
	var leaves=[]
	leaves.resize(6)
	for j in range(0,idx.size(),3):
		var tag=uv[idx[j]]
		var slot=(roundi(tag.x)-1)*2+int(tag.y>0.)
		if slot<0 or slot>=6:continue
		if not leaves[slot]:
			leaves[slot]=SurfaceTool.new()
			leaves[slot].begin(Mesh.PRIMITIVE_TRIANGLES)
		var st=leaves[slot]
		for k in 3:
			var i=idx[j+k]
			st.set_normal(a[1][i])
			st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
			st.add_vertex(a[0][i])
	for i in leaves.size():
		if leaves[i]:
			leaves[i].index()
			leaves[i]=leaves[i].commit()
	return leaves

static func prepare(kind:String,entry:Array):
	var mesh=entry[1]
	var path="res://assets/borough/Panel47/"+kind+"_"+entry[0]+".res"
	var data=load(path) if ResourceLoader.exists(path) else null
	var use_cache=data and data.get_meta("indices")==mesh.surface_get_array_index_len(0) and FileAccess.get_modified_time(mesh.resource_path)<=FileAccess.get_modified_time(path)
	var leaves=data.get_meta("leaves") if use_cache else panels(mesh)
	var mat=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture=entry[2].get_shader_parameter("base_map")
	mat.albedo_color=entry[2].get_shader_parameter("tint")
	mat.roughness=.52
	for panel in leaves:
		if panel:panel.surface_set_material(0,mat)
	door_mesh[mesh.get_instance_id()]=leaves

static func leaf(obj,slot:int,center:Vector3):
	var leaves=door_mesh.get(obj.mesh.get_instance_id())
	if not leaves or slot<0 or slot>=leaves.size() or not leaves[slot]:return null
	var inst=MeshInstance3D.new()
	inst.mesh=leaves[slot]
	inst.position=-center
	return inst
