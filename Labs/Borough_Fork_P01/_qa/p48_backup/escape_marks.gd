extends Node3D

# Static scene dressing, independent of simulation. Ground marks follow the
# road's own fracture mask. Small raised surfaces use receiver-specific Decals.
const STONE=1<<18
const PIER=[preload("res://assets/borough/PierColor.res"),preload("res://assets/borough/PierNormal.res"),preload("res://assets/borough/PierORM.res")]
const SOLE=[preload("res://assets/borough/SoleColor.res"),preload("res://assets/borough/SoleNormal.res"),preload("res://assets/borough/SoleORM.res")]
var ground:Array[ShaderMaterial]=[]
var pier:Decal
var review:=false
var enabled:=true

func place_decal(label:String,maps:Array,mask:int,extent:Vector3,pose:Transform3D,opacity:float)->Decal:
	var mark=Decal.new()
	mark.name=label
	mark.texture_albedo=maps[0]
	mark.texture_normal=maps[1]
	mark.texture_orm=maps[2]
	mark.size=extent
	mark.cull_mask=mask
	mark.normal_fade=.55
	mark.modulate=Color(1.,1.,1.,opacity)
	mark.distance_fade_enabled=true
	mark.distance_fade_begin=66.
	mark.distance_fade_length=14.
	mark.transform=pose
	add_child(mark)
	return mark

func setup(g):
	var apex=g.get_node("Apex")
	name="Escape"
	apex.add_child(self)
	ground.assign([g.roadbed.mat,g.roadbed.flat.mesh.material])
	for surface in ground:
		surface.set_shader_parameter("escape_layer",preload("res://assets/borough/EscapeGround.res"))
		surface.set_shader_parameter("escape_center",Vector2(apex.position.x,apex.position.z))
		surface.set_shader_parameter("escape_yaw",apex.rotation.y)
		surface.set_shader_parameter("escape_enabled",true)
	# Only solid stone on the ground floor receives the vertical print.
	for mesh in apex.find_children("Arcade_Portland*","MeshInstance3D",true,false):
		mesh.layers|=STONE
	var angle=-PI/9.
	var outward=Vector3(sin(angle),0.,cos(angle))
	var basis_wall=Basis(Vector3.UP.cross(outward),outward,Vector3.DOWN)
	pier=place_decal("PierTransfer",PIER,STONE,Vector3(.24,.21,1.15),Transform3D(basis_wall,outward*(apex.R+.19)+Vector3.UP*1.19),1.)
	apex.bay_removed.connect(_on_bay_removed)
	# Irregular left and right heels across the footway, fading as mud wears off.
	var steps=[Vector3(-1.61,0.,3.03),Vector3(-2.19,0.,2.94),Vector3(-2.54,0.,2.37),Vector3(-3.17,0.,2.08),Vector3(-3.28,0.,1.39),Vector3(-3.81,0.,.94),Vector3(-3.92,0.,.31)]
	for i in steps.size():
		var heading=deg_to_rad(71.-i*6.+(-8. if i%2 else 8.))
		place_decal("Foot%d"%i,SOLE,g.roadbed.PAVING_RECEIVER,Vector3(.179,.052,.374),Transform3D(Basis(Vector3.UP,heading),steps[i]+Vector3.UP*.09),1.-i*.065)
	review="escape_review" in OS.get_cmdline_user_args()
	set_process_unhandled_input(review)
	if review:
		g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),apex.to_global(Vector3(2.3,0.,10.6)))
		g.pan_target=g.tank.rotation.y
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()

func _on_bay_removed(slot:int):
	if slot==0 and is_instance_valid(pier):
		pier.hide()
		pier.queue_free()

func show_marks(value:bool):
	enabled=value
	visible=value
	for surface in ground:surface.set_shader_parameter("escape_enabled",value)

func _unhandled_input(event:InputEvent):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_V:
		show_marks(not enabled)
		get_viewport().set_input_as_handled()
