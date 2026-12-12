extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/smoke_southwark.gd
var failures := 0

func _initialize() -> void:
	_check.call_deferred()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _ticks(n: int) -> void:
	for i: int in n:
		await physics_frame
	await process_frame

func _check() -> void:
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	await _ticks(12)
	var body: RigidBody3D = current_scene.get_node("Tiger")
	var city: Node3D = current_scene.get_node("Southwark")
	var lights: Array = city.props.pulses
	var start_light: float = lights[0].light_energy
	var count := get_nodes_in_group("street_props").size()
	_expect(count>95 and city.roads.chunks.size()==100,"missing city geometry")
	_expect(current_scene.get_node("Daylight").shadow_enabled,"sun shadows disabled")
	_expect(body.get_node("HeadlightL").shadow_enabled,"headlight shadow disabled")
	_expect(city.roads.material.get_shader_parameter("road_orm")!=null,"ORM map missing")
	var changed := false
	for i: int in 50:
		await process_frame
		if lights[0].light_energy!=start_light:
			changed=true
	_expect(changed,"beacon must pulse")
	_key(KEY_W,true)
	await _ticks(490)
	_key(KEY_W,false)
	print("After driving: ",body.global_position," broken ",city.effects.broken)
	_expect(body.position.z < -19.0 and body.contact_count() > 0,"tank blocked at the barrier")
	_expect(city.effects.broken>=2,"physical contact should break two barrier segments")
	_expect(get_nodes_in_group("street_props").size()<count,"broken bodies persisted")
	# A tile corner touches four separate collision shapes.
	var spot := Vector3.ZERO
	body.get_node("Weapons").emit_signal("shell_impact",spot,Vector3.UP,"smoke")
	await _ticks(5)
	_expect(city.roads.impacts==1,"impact signal did not reach terrain")
	for x: int in [-16,0]:
		for z: int in [-16,0]:
			var tile: StaticBody3D = city.roads.chunks[Vector2i(x,z)]
			_expect(tile.get_node("Bed").shape is ConcavePolygonShape3D,"missing collision rebuild")
			var p := Vector3(signf(x+.1)*.13,0,signf(z+.1)*.13)
			var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP,p+Vector3.DOWN)
			var result := body.get_world_3d().direct_space_state.intersect_ray(query)
			_expect(result.has("position") and result.position.y<-.24,"crater collider has a flat seam")
	for loc: Vector3 in [Vector3(-6.95,0,-2.6),Vector3(18.8,0,4.15),Vector3(11.25,0,8.7)]:
		city.impact(loc,Vector3.UP)
		await _ticks(2)
	_expect(not is_instance_valid(lights[0]),"destroyed police light is still alive")
	await _ticks(130)
	for i: int in 14:
		city.impact(spot,Vector3.UP)
		await _ticks(1)
	_expect(city.effects.rubble.size()<=city.settings.rubble_limit,"unbounded rubble")
	_expect(city.effects.bursts.size()<=city.settings.effect_limit,"unbounded particle sources")
	_key(KEY_R,true)
	await _ticks(10)
	_key(KEY_R,false)
	_expect(current_scene.get_node("Southwark").roads.impacts==0,"reset left craters")
	_expect(get_nodes_in_group("street_props").size()==count,"reset left debris")
	_expect(current_scene.get_node("Tiger").position.z>1.,"reset left vehicle in place")
	print("Southwark smoke: %d failures"%failures)
	quit(1 if failures else 0)
