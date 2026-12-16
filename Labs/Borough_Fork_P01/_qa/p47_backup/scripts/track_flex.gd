extends RefCounted
# One local rig per track. Wheel nodes spin, so sample only the change
# in their local height. The belt stays in the same space as the source.
const FRONT=-2.64
const REAR=2.56
const MID_Y=.058
var rig:Skeleton3D
var belt:MeshInstance3D
var guides=[]
var stations=PackedFloat32Array()
var heights=PackedFloat32Array()
var anchors=PackedVector3Array()
var enabled=true

func _init(node:MeshInstance3D,wheels:Array,side:float):
	belt=node
	for wheel in wheels:
		if wheel[3] and wheel[1]==side: guides.append(wheel)
	guides.sort_custom(func(a,b):return a[2].z<b[2].z)
	assert(guides.size()==8)
	rig=Skeleton3D.new()
	rig.name="Flex_"+node.name
	node.get_parent().add_child(rig)
	rig.transform=node.transform
	var skin=Skin.new()
	# Bone zero holds the return run, both end arcs and the outer anchors.
	rig.add_bone("Static")
	skin.add_bind(0,Transform3D.IDENTITY)
	stations.append(FRONT)
	for guide in guides:
		var z=guide[2].z
		stations.append(z)
		var origin=Vector3(0,MID_Y,z)
		anchors.append(origin)
		var id=rig.add_bone(guide[0].name)
		rig.set_bone_rest(id,Transform3D(Basis.IDENTITY,origin))
		rig.set_bone_pose_position(id,origin)
		skin.add_bind(id,Transform3D(Basis.IDENTITY,-origin))
	stations.append(REAR)
	heights.resize(stations.size())
	var src=node.mesh
	var dst=ArrayMesh.new()
	for surface in src.get_surface_count():
		var arrays=src.surface_get_arrays(surface)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var ids=PackedInt32Array()
		var weights=PackedFloat32Array()
		ids.resize(vertices.size()*4)
		weights.resize(vertices.size()*4)
		for i in vertices.size():
			var pt=vertices[i]
			var k=4*i
			weights[k]=1.
			if pt.y>.48 or pt.z<=FRONT or pt.z>=REAR: continue
			var j=stations.bsearch(pt.z)
			var t=inverse_lerp(stations[j-1],stations[j],pt.z)
			# Two neighbouring guides share each section, including tread edges.
			t=t*t*(3.-2.*t)
			ids[k]=j-1
			ids[k+1]=j if j<=guides.size() else 0
			weights[k]=1.-t
			weights[k+1]=t
		arrays[Mesh.ARRAY_BONES]=ids
		arrays[Mesh.ARRAY_WEIGHTS]=weights
		dst.add_surface_from_arrays(src.surface_get_primitive_type(surface),arrays)
		dst.surface_set_material(surface,src.surface_get_material(surface))
	node.mesh=dst
	node.skin=skin
	node.skeleton=node.get_path_to(rig)
	node.custom_aabb=src.get_aabb().grow(.18)

func sync():
	var changed=false
	for i in guides.size():
		var guide=guides[i]
		var dy=guide[0].position.y-guide[2].y if enabled else 0.
		if absf(dy-heights[i+1])>.000001:
			heights[i+1]=dy
			changed=true
	if not changed: return
	for i in guides.size():
		var j=i+1
		var a=(heights[j]-heights[j-1])/(stations[j]-stations[j-1])
		var b=(heights[j+1]-heights[j])/(stations[j+1]-stations[j])
		# A monotone tangent keeps a local crest from overshooting either wheel.
		var slope=2.*a*b/(a+b) if a*b>0 else 0.
		rig.set_bone_pose_position(j,anchors[i]+Vector3.UP*heights[j])
		rig.set_bone_pose_rotation(j,Quaternion(Vector3.RIGHT,-atan(slope)))
