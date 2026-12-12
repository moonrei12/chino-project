@tool
extends RefCounted
## Retopologized kit. The eight GLBs share a tangent-space atlas and reusable paint materials.
const PARTS := {
	"saloon": preload("res://assets/southwark/fleet/saloon.glb"),
	"cab": preload("res://assets/southwark/fleet/cab.glb"),
	"van": preload("res://assets/southwark/fleet/van.glb"),
	"bus": preload("res://assets/southwark/fleet/bus.glb"),
	"barrier": preload("res://assets/southwark/fleet/barrier.glb"),
	"bin": preload("res://assets/southwark/fleet/bin.glb"),
	"bag": preload("res://assets/southwark/fleet/bag.glb"),
	"cabin": preload("res://assets/southwark/fleet/cabin.glb")
}
var finishes: Dictionary = {}

func place(parent: Node3D, part: String, tint: String="ffffff", yaw: float=0.) -> Node3D:
	if not finishes.has(tint):
		var mat := ShaderMaterial.new()
		mat.shader=preload("res://systems/southwark/coachwork.gdshader")
		mat.set_shader_parameter("enamel",preload("res://assets/southwark/fleet/fleet_color.png"))
		mat.set_shader_parameter("packed_orm",preload("res://assets/southwark/fleet/fleet_orm.png"))
		mat.set_shader_parameter("relief",preload("res://assets/southwark/fleet/fleet_norm.png"))
		mat.set_shader_parameter("grime",preload("res://assets/southwark/asphalt.png"))
		mat.set_shader_parameter("livery",Color(tint))
		finishes[tint]=mat
	var obj: Node3D=PARTS[part].instantiate()
	obj.rotation.y=yaw
	parent.add_child(obj)
	_bind(obj,finishes[tint])
	return obj

func _bind(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		n.material_override=mat
		n.visibility_range_end=75.
	for child: Node in n.get_children():
		_bind(child,mat)
