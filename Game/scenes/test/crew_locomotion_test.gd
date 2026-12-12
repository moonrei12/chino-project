## CREW-006 전용 입력·계측. 우클릭은 CORE-003, 연속 보행 키는 시험 씬에만 둔다.
extends Node3D

const Gait = CrewLocomotionModel.Gait
const ACTIONS := {
	KEY_B: "B   Blast", KEY_F: "F   Shove", KEY_H: "H   Shot",
	KEY_V: "V   Ram", KEY_K: "K   Death", KEY_R: "R   Reset",
	KEY_I: "I   Injury", KEY_L: "L   Load", KEY_T: "T   Terrain",
}
const SURFACES: Array[String] = ["dry", "rubble", "water"]

@onready var _actor: CrewLocomotion = $Officer
@onready var _target: MeshInstance3D = $Target
@onready var _stats: Label = $Overlay/Panel/Rows/Stats
@onready var _inspect: CheckButton = $Overlay/Panel/Rows/Inspect
@onready var _close: Camera3D = $CloseUp

var _last_ankle := Vector3.ZERO
var _last_foot: int = -1
var _slide: float = 0.0
var _contact_height: float
var _arrival_radius: float
var _demo: Dictionary
var _box: RigidBody3D
var _terrain: int = 0
var _states: Array[String] = []
var _original_context: Dictionary
var _offset: Vector3


func _ready() -> void:
	if GameState.state() != GameState.State.RUN:
		GameState.start_run()
	InputRouter.set_mode(InputMode.Mode.SQUAD)
	InputRouter.squad_move_requested.connect(_move_to)
	_actor.animation.skeleton.skeleton_updated.connect(_measure_slide)
	DataDB.data_reloaded.connect(_load_settings)
	_load_settings()
	_original_context = Effects.engine.get_context(_actor.crew_id)
	_inspect.toggled.connect(func(enabled: bool) -> void:
		if enabled:
			_close.make_current()
		else:
			$Camera.make_current())
	for key: Key in ACTIONS:
		var button := Button.new()
		button.text = ACTIONS[key]
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_trigger.bind(key))
		$Overlay/Panel/Rows/Actions.add_child(button)
	_update_conditions()


func _load_settings() -> void:
	var config: Dictionary = DataDB.get_record(_actor.locomotion_id)
	_contact_height = config.contact_height_m
	_arrival_radius = config.arrival_radius_m
	_demo = config.demo
	var offset: Array = _demo.close_offset_m
	_offset = Vector3(offset[0], offset[1], offset[2])
	_close.fov = _demo.close_fov_deg
	_close.h_offset = _demo.close_pan_m


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_C:
		get_viewport().set_input_as_handled()
		_inspect.button_pressed = not _inspect.button_pressed
	elif event.physical_keycode in ACTIONS:
		get_viewport().set_input_as_handled()
		_trigger(event.physical_keycode)


func _trigger(key: Key) -> void:
	if key == KEY_R:
		get_tree().reload_current_scene()
		return
	if _actor.is_dead:
		return
	var side: Vector3 = _actor.global_basis.x
	match key:
		KEY_B:
			var origin: Vector3 = _actor.global_position - side * _demo.blast_distance_m
			Events.emit_event(&"explosion", {"position": origin, "radius_m": _demo.blast_radius_m,
				"impulse": _demo.blast_impulse_ns})
			_show_blast(origin)
		KEY_F:
			_actor.apply_impulse(side * _demo.shove_impulse_ns, &"shove")
		KEY_H:
			Events.emit_event(&"crew_hit", {"crew_id": _actor.crew_id, "bone": &"UpperChest",
				"impulse": side * _demo.shot_impulse_ns})
		KEY_V:
			_ram(side)
		KEY_K:
			_target.hide()
			Events.emit_event(&"crew_died", {"crew_id": _actor.crew_id})
		KEY_I, KEY_L:
			var tag: String = "injured" if key == KEY_I else "loaded"
			if tag in _states:
				_states.erase(tag)
			else:
				_states.append(tag)
			_update_conditions()
		KEY_T:
			_terrain = (_terrain + 1) % SURFACES.size()
			_update_conditions()


func _update_conditions() -> void:
	Effects.engine.set_context(_actor.crew_id, {"states": _states, "location_tags": [SURFACES[_terrain]]})
	$Overlay/Panel/Rows/Conditions.text = "%s     /     %s" % [
		SURFACES[_terrain].to_upper(), "  +  ".join(_states) if _states else "uninjured, no load"]


func _exit_tree() -> void:
	_actor.animation.skeleton.skeleton_updated.disconnect(_measure_slide)
	Effects.engine.set_context(_actor.crew_id, {"states": _original_context.get("states", []),
		"location_tags": _original_context.get("location_tags", [])})


func _show_blast(origin: Vector3) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _target.mesh
	add_child(ring)
	ring.global_position = origin
	var tween: Tween = ring.create_tween()
	var scale_to: float = _demo.blast_radius_m / ring.mesh.outer_radius
	tween.tween_property(ring, "scale", Vector3(scale_to, 1, scale_to), _actor.model.impact.settings.recovery_s)
	tween.tween_callback(ring.queue_free)


func _ram(direction: Vector3) -> void:
	if is_instance_valid(_box):
		_box.queue_free()
	_box = RigidBody3D.new()
	_box.name = "Ram"
	_box.mass = _demo.box_mass_kg
	_box.continuous_cd = true
	_box.physics_material_override = PhysicsMaterial.new()
	_box.physics_material_override.friction = 0.0
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * _demo.box_size_m
	collider.shape = shape
	_box.add_child(collider)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	mesh.material = $Wall.material
	visual.mesh = mesh
	_box.add_child(visual)
	add_child(_box)
	_box.global_position = _actor.global_position - direction * _demo.box_distance_m + Vector3.UP * shape.size.y * 0.5
	_box.linear_velocity = direction * _demo.box_speed_mps + _actor.model.velocity


func _move_to(point: Vector3) -> void:
	if _actor.is_dead:
		return
	_target.global_position = point
	_target.show()


func _physics_process(_delta: float) -> void:
	if _actor.is_dead:
		return
	if InputRouter.mode() != InputMode.Mode.SQUAD:
		_target.hide()
		_actor.set_intent(Vector3.ZERO, Gait.IDLE)
		return
	var axes: Vector2 = Input.get_vector("tank_left", "tank_right", "tank_forward", "tank_back")
	var direction := Vector3(axes.x, 0, axes.y)
	if not direction.is_zero_approx():
		_target.hide()
	elif _target.visible:
		direction = _target.global_position - _actor.global_position
		direction.y = 0.0
		if direction.length() <= _arrival_radius + _actor.model.stopping_distance():
			direction = Vector3.ZERO
			_target.hide()
	var gait: Gait = Gait.RUN
	if Input.is_physical_key_pressed(KEY_CTRL):
		gait = Gait.WALK
	elif Input.is_physical_key_pressed(KEY_SHIFT):
		gait = Gait.SPRINT
	_actor.set_intent(direction, gait)


## 혼합 속도와 재생 배율의 차이는 항상 거의 0이다. 보정이 끝난 발목의 실제 월드 이동을 측정한다.
func _measure_slide() -> void:
	if _actor.is_dead:
		return
	var skeleton: Skeleton3D = _actor.animation.skeleton
	var left: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("LeftFoot")).origin
	var right: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("RightFoot")).origin
	var foot: int = 0 if left.y <= right.y else 1
	var ankle: Vector3 = skeleton.to_global(left if foot == 0 else right)
	if not _actor.is_on_floor() or ankle.y - _actor.global_position.y > _contact_height:
		foot = -1
	_slide = 0.0
	if foot != -1 and foot == _last_foot:
		var drift: Vector3 = ankle - _last_ankle
		_slide = Vector2(drift.x, drift.z).length() / get_physics_process_delta_time()
	_last_ankle = ankle
	_last_foot = foot


func _process(_delta: float) -> void:
	var rig: CrewRagdoll = _actor.animation.ragdoll
	if _close.current:
		var focus: Vector3 = _actor.get_node("Collision").global_position
		if _actor.is_dead:
			focus = rig.get_node("Hips").global_position
		_close.look_at_from_position(focus + _offset, focus)
	if _actor.is_dead:
		var hips: PhysicalBone3D = rig.get_node("Hips")
		_stats.text = "DEAD   /   FULL RAGDOLL     Rig 100%%\nHips %.2f m/s     Height %.2f m\nR   Reset scene" % [
			hips.linear_velocity.length(), hips.global_position.y]
		return
	var m: CrewLocomotionModel = _actor.model
	var w: Vector4 = m.weights
	_stats.text = ("%s   /   %s     %.2f m/s     %+.0f°/s\n" % [
		CrewLocomotionModel.CLIPS[m.gait].to_upper(), CrewLocomotionModel.Phase.keys()[m.phase],
		m.ground_speed, rad_to_deg(m.yaw_rate)]
		+ "Pitch  %+.1f°     Lean  %+.1f°     Play  %.2f×\n" % [
			rad_to_deg(m.lean_forward), rad_to_deg(m.lean_side), m.playback_speed]
		+ "Idle %.2f   Walk %.2f   Run %.2f   Sprint %.2f\n" % [w.x, w.y, w.z, w.w]
		+ "Foot slide ≈ %.2f m/s     Stop %.2f m\n" % [_slide, m.stopping_distance()]
		+ "%s   Control %.0f%%   Drift %.2f m/s   Rig %.0f%%" % [
			CrewImpactModel.State.keys()[m.impact.state], m.impact.control * 100.0,
			m.impact.velocity.length(), rig.influence * 100.0])
