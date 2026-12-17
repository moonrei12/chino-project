extends Node

# Attach to a Node below the GLB instance. Only the two hair materials are overridden.
const CURL = preload("curl.gdshader")
const TIP = preload("fringe.gdshader")

var edges: Array[MeshInstance3D] = []
var timer := 0.0

func _ready() -> void:
	for child in get_parent().find_children("*", "MeshInstance3D", true, false):
		for idx in child.mesh.get_surface_count():
			var src = child.get_active_material(idx)
			if not src is StandardMaterial3D or not src.resource_name.begins_with("CR_Curl"):
				continue
			var edge := "Edge" in str(src.resource_name)
			var mat := ShaderMaterial.new()
			mat.shader = TIP if edge else CURL
			mat.set_shader_parameter("curl_map", src.albedo_texture)
			child.set_surface_override_material(idx, mat)
			if edge:
				edges.append(child)
	set_process(not edges.is_empty())

func _process(delta: float) -> void:
	timer -= delta
	if timer > 0.0: return
	timer = 0.16
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	for hair in edges:
		var width := hair.get_aabb().size.x * hair.global_basis.x.length()
		var center := hair.to_global(hair.get_aabb().get_center())
		if cam.is_position_behind(center): continue
		var px := cam.unproject_position(center).distance_to(cam.unproject_position(center + cam.global_basis.x * width))
		# Separate thresholds prevent flicker at the transition.
		hair.visible = px > (26.0 if hair.visible else 34.0)
