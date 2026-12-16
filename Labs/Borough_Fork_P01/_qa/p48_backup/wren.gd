extends RefCounted
# Bind the two pre-cooked surfaces once. Per-car damage is always instanced.
static var shell:ShaderMaterial
static var windows:ShaderMaterial
static func install(root:Node3D):
	root.set_meta("wren",true)
	if shell==null:
		shell=ShaderMaterial.new()
		shell.shader=preload("res://scripts/wren_body.gdshader")
		shell.set_shader_parameter("enamel",preload("res://assets/borough/Hatch28/Wren_Color.png"))
		shell.set_shader_parameter("packed_orm",preload("res://assets/borough/Hatch28/Wren_ORM.png"))
		shell.set_shader_parameter("relief",preload("res://assets/borough/Hatch28/Wren_Normal.png"))
		shell.set_shader_parameter("road_film",preload("res://assets/borough/Hatch28/Wren_Film.res"))
		shell.set_shader_parameter("dust",preload("res://assets/borough/Variation.png"))
		windows=ShaderMaterial.new()
		windows.shader=preload("res://scripts/wren_glass.gdshader")
	for pane in [false,true]:
		var part=MeshInstance3D.new()
		part.name="Wren_Glass" if pane else "Wren_Body"
		part.mesh=preload("res://assets/borough/Hatch28/Wren_Glass.res") if pane else preload("res://assets/borough/Hatch28/Wren_Body.res")
		part.material_override=windows if pane else shell
		part.set_meta("impact_surface","glass" if pane else "body")
		part.visibility_range_end=75.
		# The sprung front door and boot can swing outside the rest bounds.
		part.extra_cull_margin=1.18
		if pane:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
