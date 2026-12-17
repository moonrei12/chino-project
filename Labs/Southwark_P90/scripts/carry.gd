extends RefCounted
# Shared meshes only. The hand keeps the original effects and inventory state.
var stored=[]
var lamp:Marker3D
var progress=0.
var duration=.22
var socket_ids=[]
var offsets=[]
var rig:Skeleton3D
static var fittings={}

# One cached, low-poly costume surface per occupied mount.
static func fitting(i:int):
	if fittings.has(i):return fittings[i]
	var art=preload("res://scripts/field_art.gd").new()
	art.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	art.st.set_smooth_group(-1)
	if i==0:
		art.form([[.010,.042,.088,.131],[.056,.036,.095,.164],[.159,.034,.089,.157],[.200,.036,.080,.126]],"2d2521")
		art.panel(.049,.039,.099,.017,.168,"483b30")
		art.panel(.130,.036,.094,.014,.157,"191b1c")
		art.panel(.012,.041,.064,.076,.082,"372e26",.060)
		art.panel(.062,.030,.008,.014,.014,"998364",-.050)
	else:
		# Strap over the left shoulder, returning beneath the other arm.
		var path=[Vector3(.115,1.295,-.135),Vector3(.128,1.36,-.081),Vector3(.131,1.403,-.024),Vector3(.124,1.402,.028),Vector3(.093,1.34,.102),Vector3(.04,1.254,.159),Vector3(-.049,1.148,.157),Vector3(-.14,1.055,.103),Vector3(-.166,1.049,.006),Vector3(-.147,1.039,-.092),Vector3(-.077,1.036,-.138)]
		var reference=Transform3D(Basis(Vector3.BACK,-.68)*Basis(Vector3.UP,-PI*.5),Vector3(-.025,1.103,-.132)).affine_inverse()
		for j in range(1,path.size()):
			var a=reference*path[j-1]
			var b=reference*path[j]
			var along=a.direction_to(b)
			var side=reference.basis*(Vector3.RIGHT if j<=4 else Vector3(.77,-.64,0) if j<=7 else Vector3.UP)
			side=side.slide(along).normalized()
			var base=art.st
			var low=a-side*.021-along*.004
			var high=b-side*.021+along*.004
			var corners=[low,high,high+side*.042,low+side*.042]
			for index in [0,1,2,0,2,3,2,1,0,3,2,0]:
				base.set_color(Color("393731").srgb_to_linear())
				base.set_uv(Vector2.ZERO)
				base.add_vertex(corners[index])
	art.st.generate_normals()
	art.st.index()
	var mesh=art.st.commit()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.85
	mesh.surface_set_material(0,mat)
	fittings[i]=mesh
	return mesh

func anchor(bone:String,label:String,rest:Transform3D):
	var node=BoneAttachment3D.new()
	node.name=label
	rig.add_child(node)
	node.bone_name=bone
	var id=rig.find_bone(bone)
	socket_ids.append(id)
	if rig.find_bone("Hem_Back_R")>=0:
		rest.origin=Vector3(-.232,1.067,.016) if bone=="Hips" else Vector3(-.027,1.197,-.175)
	var offset=rig.get_bone_global_rest(id).affine_inverse()*rest
	offsets.append(offset)
	var skin=MeshInstance3D.new()
	node.add_child(skin)
	skin.transform=offset
	var costume=MeshInstance3D.new()
	costume.mesh=fitting(stored.size())
	skin.add_child(costume)
	skin.hide()
	stored.append(skin)
	return node

func setup(skeleton:Skeleton3D):
	rig=skeleton
	# Behind the radio on the right hip. +Z in avatar space is forward.
	anchor("Hips","BeltCarry",Transform3D(Basis(Vector3.RIGHT,PI),Vector3(-.191,.984,.016)))
	# Local Y runs along the length. Point diagonally across the back.
	var diagonal=Basis(Vector3.BACK,-.68)*Basis(Vector3.UP,-PI*.5)
	var back=anchor("Chest","BackCarry",Transform3D(diagonal,Vector3(-.025,1.103,-.132)))
	lamp=Marker3D.new()
	back.add_child(lamp)
	lamp.position=rig.get_bone_global_rest(socket_ids[1]).affine_inverse()*Vector3(.093,1.318,.174)

func begin(running:bool):
	duration=.22 if running else .18

func advance(unit,dt):
	var m=unit.crew
	if m.aim or m.swing_left>0. or m.grabber>=0 or m.hp<=0 or m.reloading>=0. or unit.pulse>0.:
		progress=0.
	else:
		progress=move_toward(progress,1. if unit.running else 0.,dt/duration)
	refresh(unit)

func refresh(unit):
	var m=unit.crew
	for i in 2:
		var item=unit.gear[i]
		var present=not m.guns[i].is_empty()
		var held=present and i==unit.mode and not m.melee_selected and m.swing_left<=0. and progress<.5
		item.visible=held
		var skin=stored[i]
		skin.visible=present and not held
		if present:
			item.show_kind(m.guns[i].id)
			if skin.mesh!=item.body.mesh:
				skin.mesh=item.body.mesh
				skin.scale=item.body.scale
				var costume_scale=Vector3(.64,.65,.67) if i==0 else Vector3.ONE
				if i==1 and rig.find_bone("Hem_Back_R")>=0:costume_scale=Vector3(1.12,1.09,1.15)
				skin.get_child(0).scale=costume_scale/skin.scale

func reaching()->bool:
	return progress>0. and progress<1.

func hand_goal(slot:int)->Vector3:
	var mount=rig.get_bone_global_pose(socket_ids[slot])*offsets[slot]
	return mount.origin+Vector3(-.105,0.,-.032) if slot else mount.origin+Vector3(-.055,.012,.035)
