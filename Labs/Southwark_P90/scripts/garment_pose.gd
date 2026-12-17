extends Node
## Corrective pairs for mild/deep flexion, driven by the final skeleton in rig space.
const FOLDS=preload("res://scripts/fabric_folds.gdshader")
const SHAPES=["Elbow","ElbowFold","Shoulder","Reach","Knee","KneeFold","Hip","Seated"]
const BONES=["UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot"]
var rig:Skeleton3D
var body:MeshInstance3D
var chest:int
var chest_rest:Basis
var joints:Array[PackedInt32Array]=[]
var keys:Array[PackedInt32Array]=[]
var last=[Vector4.ZERO,Vector4.ZERO]
static var materials={}
var samples=0

func bind(skeleton:Skeleton3D,mesh:MeshInstance3D):
	rig=skeleton
	body=mesh
	chest=rig.find_bone("UpperChest")
	if chest<0 or body==null:return false
	chest_rest=rig.get_bone_global_rest(chest).basis.inverse()
	for side in ["Left","Right"]:
		var indices=PackedInt32Array()
		var shapes=PackedInt32Array()
		for bone in BONES:indices.append(rig.find_bone(side+bone))
		for key in SHAPES:shapes.append(body.find_blend_shape_by_name(key+"_"+side.left(1)))
		if indices.has(-1) or shapes.has(-1):return false
		joints.append(indices)
		keys.append(shapes)
	var original=body.mesh.surface_get_material(0) as StandardMaterial3D
	if original==null:return false
	if not materials.has(original):
		var mat=ShaderMaterial.new()
		mat.shader=FOLDS
		mat.set_shader_parameter("fabric_base",original.albedo_texture)
		mat.set_shader_parameter("fabric_normal",original.normal_texture)
		mat.set_shader_parameter("base_normal_strength",original.normal_scale)
		mat.set_shader_parameter("fabric_orm",original.roughness_texture)
		materials[original]=mat
	body.material_override=materials[original]
	rig.skeleton_updated.connect(apply_final_pose)
	return true

func set_weight(index:int,value:float):
	if absf(value-body.get_blend_shape_value(index))>.0005:
		body.set_blend_shape_value(index,value)

func apply_final_pose():
	if not body.is_visible_in_tree():return
	var torso=(rig.get_bone_global_pose(chest).basis*chest_rest).orthonormalized()
	for i in 2:
		var b=joints[i]
		var k=keys[i]
		var elbow=rig.get_bone_global_pose(b[1]).origin
		var knee=rig.get_bone_global_pose(b[4]).origin
		var arm=rig.get_bone_global_pose(b[0]).origin.direction_to(elbow)
		var thigh=rig.get_bone_global_pose(b[3]).origin.direction_to(knee)
		var e=rad_to_deg(arm.angle_to(rig.get_bone_global_pose(b[2]).origin-elbow))
		var n=rad_to_deg(thigh.angle_to(rig.get_bone_global_pose(b[5]).origin-knee))
		var h=rad_to_deg(thigh.angle_to(-torso.y))
		var deep=smoothstep(78.,119.,e)
		var reach=smoothstep(.31,.94,arm.dot(torso.z))
		var lift=smoothstep(-.98,-.37,arm.dot(torso.y))
		var folded=smoothstep(76.,118.,n)
		var seated=smoothstep(68.,113.,h)
		set_weight(k[0],smoothstep(15.,82.,e)*(1.-deep))
		set_weight(k[1],deep)
		set_weight(k[2],lift*(1.-reach))
		set_weight(k[3],reach)
		set_weight(k[4],smoothstep(14.,78.,n)*(1.-folded))
		set_weight(k[5],folded)
		set_weight(k[6],smoothstep(15.,74.,h)*(1.-seated))
		set_weight(k[7],seated)
		var wrinkle=Vector4(smoothstep(15.,108.,e),maxf(lift*.67,reach*.84),smoothstep(20.,115.,n),smoothstep(16.,110.,h))
		if wrinkle.distance_squared_to(last[i])>.000001:
			body.set_instance_shader_parameter("fold_left" if i==0 else "fold_right",wrinkle)
			last[i]=wrinkle
	samples+=1
