extends Node3D
# Reusable low-poly proxy art; materials are original procedural placeholders.
var mats: Dictionary = {}
var meshes: Dictionary = {}

func mat(key: String, color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	if mats.has(key):
		return mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	mats[key] = m
	return m

func tiled(key: String, repeat: Vector3) -> StandardMaterial3D:
	var cache = key + str(repeat)
	if mats.has(cache):
		return mats[cache]
	var m = StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/" + key + "_albedo.png")
	m.normal_enabled = true
	m.normal_texture = load("res://textures/" + key + "_normal.png")
	m.roughness = 1.0
	m.roughness_texture = load("res://textures/" + key + "_rough.png")
	m.uv1_triplanar = true
	m.uv1_scale = repeat
	mats[cache] = m
	return m

func box(parent: Node3D, p: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var key = str(size)
	if not meshes.has(key):
		var mesh = BoxMesh.new()
		mesh.size = size
		meshes[key] = mesh
	var node = MeshInstance3D.new()
	node.mesh = meshes[key]
	node.material_override = material
	parent.add_child(node)
	node.position = p
	return node

func cylinder(parent: Node3D, p: Vector3, r: float, h: float, material: Material, sides: int = 12) -> MeshInstance3D:
	var key = "C" + str([r,h,sides])
	if not meshes.has(key):
		var mesh = CylinderMesh.new()
		mesh.top_radius = r
		mesh.bottom_radius = r
		mesh.height = h
		mesh.radial_segments = sides
		mesh.rings = 1
		meshes[key] = mesh
	var node = MeshInstance3D.new()
	node.mesh = meshes[key]
	node.material_override = material
	parent.add_child(node)
	node.position = p
	return node

func group(parent: Node3D, p: Vector3 = Vector3.ZERO) -> Node3D:
	var node = Node3D.new()
	parent.add_child(node)
	node.position = p
	return node

func tank_art(parent: Node3D) -> Dictionary:
	var root = group(parent)
	var sand = mat("sand",Color("a59a72"),0.72,0.22)
	var dark = mat("track",Color("363739"),0.83,0.55)
	var steel = mat("steel",Color("655f50"),0.66,0.5)
	box(root,Vector3(0,0.91,0),Vector3(2.9,0.9,5.9),sand)
	box(root,Vector3(0,1.41,-0.18),Vector3(3.15,0.16,5.8),sand)
	box(root,Vector3(0,0.49,2.89),Vector3(2.8,0.6,0.16),steel)
	var tracks: Array = []
	for side in [-1,1]:
		box(root,Vector3(side*1.54,0.55,0),Vector3(0.65,0.85,6.0),dark)
		for i in range(8):
			var wheel = cylinder(root,Vector3(side*1.87,0.46,-2.4+i*0.68),0.36,0.12,steel,16)
			wheel.rotation.z = PI/2
		for i in range(21):
			var link = box(root,Vector3(side*1.54,1.0,-2.8+i*0.28),Vector3(0.67,0.055,0.105),steel)
			tracks.append(link)
		box(root,Vector3(side*1.62,1.48,0),Vector3(0.72,0.09,5.95),sand)
		var lamp = cylinder(root,Vector3(side*1.24,1.56,-2.8),0.12,0.14,steel)
		lamp.rotation.x = PI/2
		box(root,Vector3(side*1.12,1.53,2.03),Vector3(0.63,0.09,1.17),dark)
		for j in range(6):
			box(root,Vector3(side*1.12,1.59,1.53+j*0.19),Vector3(0.63,0.035,0.065),steel)
		cylinder(root,Vector3(side*0.72,1.13,3.04),0.15,0.83,steel)
	var turret = group(root,Vector3(0,1.52,-0.3))
	cylinder(turret,Vector3(0,0.43,0),1.31,0.86,sand,12)
	box(turret,Vector3(0,0.41,-0.87),Vector3(1.75,0.78,0.74),sand)
	var barrel = cylinder(turret,Vector3(0,0.42,-2.95),0.115,3.7,sand,16)
	barrel.rotation.x = PI/2
	var muzzle = cylinder(turret,Vector3(0,0.42,-4.75),0.19,0.35,steel,12)
	muzzle.rotation.x = PI/2
	cylinder(turret,Vector3(-0.55,0.93,0.25),0.34,0.22,steel,12)
	cylinder(turret,Vector3(0.57,0.9,0.2),0.28,0.08,sand,12)
	return {"root":root,"turret":turret,"tracks":tracks}

func car(parent: Node3D, kind: String, color: Color) -> Node3D:
	var g = group(parent)
	var bus = kind == "bus"
	var l = 10.8 if bus else 4.25
	var w = 2.55 if bus else 1.78
	var paint = mat("paint_"+str(color),color,0.41,0.35)
	var glass = mat("glass",Color("2b414a"),0.23,0.33)
	var rubber = mat("rubber",Color("28292a"),0.94)
	var trim = mat("trim",Color("b1b1aa"),0.43,0.65)
	var tail = mat("tail",Color("8d2622"),0.3)
	var white = mat("headlamp",Color("deded2"),0.25)
	box(g,Vector3(0,0.58,0),Vector3(w,0.72,l),paint)
	box(g,Vector3(0,0.39,-l*0.5),Vector3(w*0.99,0.22,0.17),trim)
	box(g,Vector3(0,0.39,l*0.5),Vector3(w*0.99,0.22,0.17),trim)
	var roof = 4.25 if bus else 1.52
	var cabin_l = l-0.35 if bus else 2.02
	box(g,Vector3(0,(roof+0.95)*0.5,0.15 if not bus else 0),Vector3(w*0.91,roof-0.95,cabin_l),paint)
	for side in [-1,1]:
		for j in range(2 if not bus else 8):
			var z = -0.39+j*0.94 if not bus else -4.4+j*1.15
			for y in ([1.28] if not bus else [1.7,3.34]):
				box(g,Vector3(side*w*0.46,y,z),Vector3(0.025,0.39 if not bus else 0.81,0.81 if not bus else 0.99),glass)
		for z in [-l*0.32,l*0.32]:
			var wheel = cylinder(g,Vector3(side*w*0.49,0.35,z),0.35 if not bus else 0.48,0.22,rubber,12)
			wheel.rotation.z = PI/2
			var hub = cylinder(g,Vector3(side*w*0.52,0.35,z),0.18,0.24,trim,10)
			hub.rotation.z = PI/2
		box(g,Vector3(side*w*0.34,0.69,-l*0.5-0.015),Vector3(0.29,0.15,0.04),white)
		box(g,Vector3(side*w*0.34,0.69,l*0.5+0.015),Vector3(0.26,0.15,0.04),tail)
	for zsign in [-1,1]:
		for y in ([1.27] if not bus else [1.7,3.34]):
			box(g,Vector3(0,y,zsign*cabin_l*0.5+(0.15 if not bus else 0)),Vector3(w*0.77,0.41 if not bus else 0.83,0.03),glass)
	box(g,Vector3(0,roof,0.15 if not bus else 0),Vector3(w*0.92,0.09,cabin_l),paint)
	return g

func prop(parent: Node3D, kind: String) -> Node3D:
	var g = group(parent)
	var white = mat("barrier_white",Color("d1cbb8"))
	var red = mat("barrier_red",Color("b04232"))
	var metal = mat("pole",Color("595e5d"),0.62,0.7)
	match kind:
		"barrier":
			box(g,Vector3(0,0.47,0),Vector3(1.55,0.63,0.22),white)
			for i in range(4):
				box(g,Vector3(-0.56+i*0.37,0.48,0.122),Vector3(0.18,0.54,0.025),red)
				box(g,Vector3(-0.56+i*0.37,0.48,-0.122),Vector3(0.18,0.54,0.025),red)
			for x in [-0.6,0.6]:
				box(g,Vector3(x,0.1,0),Vector3(0.22,0.2,0.66),metal)
		"crate":
			box(g,Vector3(0,0.34,0),Vector3(0.69,0.68,0.69),mat("wood",Color("a28354")))
			for x in [-0.26,0.26]:
				box(g,Vector3(x,0.35,-0.36),Vector3(0.09,0.68,0.04),mat("wood_trim",Color("6d5538")))
		"cone":
			box(g,Vector3(0,0.045,0),Vector3(0.47,0.09,0.47),metal)
			var mesh = CylinderMesh.new()
			mesh.bottom_radius=0.19
			mesh.top_radius=0.045
			mesh.height=0.55
			mesh.radial_segments=10
			var node=MeshInstance3D.new()
			node.mesh=mesh
			node.material_override=mat("orange",Color("cb602c"))
			g.add_child(node)
			node.position.y=0.35
		"lamp":
			cylinder(g,Vector3(0,2.25,0),0.078,4.5,metal)
			box(g,Vector3(0.45,4.48,0),Vector3(0.95,0.12,0.16),metal)
			box(g,Vector3(0.85,4.39,0),Vector3(0.48,0.1,0.27),white)
		"bin":
			box(g,Vector3(0,0.46,0),Vector3(0.62,0.92,0.64),mat("bin",Color("3f5546")))
			box(g,Vector3(0,0.95,0),Vector3(0.7,0.08,0.72),metal)
		"fence":
			for x in [-0.75,-0.45,-0.15,0.15,0.45,0.75]:
				box(g,Vector3(x,0.6,0),Vector3(0.045,1.2,0.045),metal)
			for y in [0.24,1.0]:
				box(g,Vector3(0,y,0),Vector3(1.65,0.045,0.05),metal)
	return g
