extends SceneTree
const Actor=preload("res://scripts/actor.gd")
var path=ProjectSettings.globalize_path("res://").path_join("../Tom_Review/Motion/")
func _initialize():call_deferred("go")
func go():
	var group=OS.get_cmdline_user_args()[0]
	var model=Actor.create_avatar(Actor.TOM_ID)
	root.add_child(model)
	var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	var body:MeshInstance3D=model.find_children("*","MeshInstance3D",true,false)[0]
	if group=="no_folds":body.material_override.set_shader_parameter("wrinkle_strength",0.)
	var mat=body.mesh.surface_get_material(0)
	print("Material ",mat.roughness," ",mat.roughness_texture_channel," ",mat.metallic," ",mat.metallic_texture_channel," ",mat.normal_scale," ",mat.cull_mode," ",mat.metallic_specular," ",mat.albedo_color)
	print("Shapes ",body.get_blend_shape_count()," surface format ", body.mesh.surface_get_format(0))
	var a=model.find_children("*","AnimationPlayer",true,false)[0]
	a.active=false
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("85919c")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e6edff")
	env.ambient_light_energy=.72
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.environment=env
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	root.msaa_3d=Viewport.MSAA_4X
	for d in [[Vector3(-2,3,2),2.45,Color("fff4e3")],[Vector3(2,1,-2),2.2,Color("e4eeff")]]:
		var sun=DirectionalLight3D.new()
		root.add_child(sun)
		sun.light_color=d[2]
		sun.light_energy=d[1]
		sun.shadow_enabled=true
		sun.directional_shadow_max_distance=7.
		sun.shadow_bias=.015
		sun.look_at(-d[0])
	for spec in [
		[121,"kneel",Vector3(0,.70,.08),Vector3(-1,.09,.44),1.53],
		[121,"sleeve","RightLowerArm",Vector3(-1,.26,-.26),.49],
		[121,"knee","LeftLowerLeg",Vector3(1,.13,.62),.50],
		[121,"hip","LeftUpperLeg",Vector3(1,.24,.57),.62],
		[218,"shoulder","RightUpperArm",Vector3(-1,.5,-.86),.56],
		[250,"side",Vector3(0,.73,.05),Vector3(1,.12,-.52),1.63],
		[146,"low",Vector3(0,.81,.1),Vector3(-1,.27,-.57),1.82],
		[84,"run",Vector3(0,.89,.02),Vector3(1,.15,.29),1.95],
		[26,"chest","UpperChest",Vector3(-.68,.4,1),.89],
		[218,"angle","RightUpperArm",Vector3(-1,.04,.47),.63],
		[121,"bend","RightLowerArm",Vector3(-1,.36,.67),.53],
		[121,"denim","LeftLowerLeg",Vector3(.53,.49,-.91),.59],
		[121,"rear","RightLowerLeg",Vector3(-1,.3,.2),.47]]:
		var data=JSON.parse_string(FileAccess.get_file_as_string(path+"tom_%03d.json"%spec[0]))
		for j in sk.get_bone_count():
			var p=data[sk.get_bone_name(j)][0]
			var t=Transform3D(Vector3(p[0][0],p[0][1],p[0][2]),Vector3(p[1][0],p[1][1],p[1][2]),Vector3(p[2][0],p[2][1],p[2][2]),Vector3(p[3][0],p[3][1],p[3][2]))
			sk.set_bone_global_pose(j,t*sk.get_bone_global_rest(j))
		var c=spec[2] if typeof(spec[2])==TYPE_VECTOR3 else sk.get_bone_global_pose(sk.find_bone(spec[2])).origin
		cam.size=spec[4]
		cam.position=c+spec[3].normalized()*3.
		cam.look_at(c)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		print(spec[1]," ",sk.get_bone_global_pose(sk.find_bone("RightLowerArm")).origin," ",body.get_instance_shader_parameter("fold_right"))
		root.get_texture().get_image().save_png(path+group+"/"+spec[1]+".png")
	quit()
