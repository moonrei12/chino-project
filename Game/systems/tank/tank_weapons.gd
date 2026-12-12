## TANK-002/003: input, model pivots, physics queries and presentation adapter.
extends Node3D

signal shell_impact(position: Vector3, normal: Vector3, ammo_id: String)
signal coax_hit(position: Vector3, normal: Vector3)
signal main_fired
signal coax_fired

var aim: TurretAimModel
var gun: GunModel
var reload_progress: float:
	get:
		return gun.reload_progress if gun != null else 0.0
var _main: Dictionary
var _main_weapon: Dictionary
var _coax: Dictionary
var _ammo_id: String
var _turret_rest: Basis
var _gun_rest: Basis
var _recoil_rest: Vector3
var _flash_remaining: float = 0.0
var _main_requested: bool = false
var _last_hull_yaw: float = 0.0

@onready var _tank: CharacterBody3D = get_parent()
@onready var _turret: Node3D = $"../Model/Tiger/TurretPivot"
@onready var _gun_pivot: Node3D = $"../Model/Tiger/TurretPivot/GunPivot"
@onready var _recoil: Node3D = $"../Model/Tiger/TurretPivot/GunPivot/Gun_Recoil"
@onready var _muzzle: Node3D = $"../Model/Tiger/TurretPivot/GunPivot/Gun_Recoil/Muzzle"
@onready var _flash: OmniLight3D = $MuzzleFlash
@onready var _audio: AudioStreamPlayer3D = $CannonAudio


func _ready() -> void:
	_turret_rest = _turret.basis
	_gun_rest = _gun_pivot.basis
	_recoil_rest = _recoil.position
	_last_hull_yaw = _tank.rotation.y
	# TANK-007 서스펜션(전차+1)이 Model을 기울인 뒤 조준·포구광 위치를 계산한다.
	process_physics_priority = _tank.process_physics_priority + 2
	DataDB.data_reloaded.connect(_reload_config)
	InputRouter.action_requested.connect(_on_action_requested)
	_reload_config()


func _reload_config() -> void:
	var record: Dictionary = DataDB.get_record(_tank.tank_id)
	_main = record["main_gun"]
	for slot: Dictionary in record["weapons"]:
		if slot["slot"] == "main":
			_main_weapon = DataDB.get_record(slot["weapon_id"])
			# ammo is optional in the schema; a slot without it fires with no ammo id.
			var ammo: Array = slot.get("ammo", [])
			_ammo_id = ammo[0] if not ammo.is_empty() else ""
		elif slot["slot"] == "coax":
			_coax = DataDB.get_record(slot["weapon_id"])
	if aim == null:
		aim = TurretAimModel.new(record["turret"])
		gun = GunModel.new(_main, _coax, record["fire_control"])
	else:
		aim.configure(record["turret"])
		gun.configure(_main, _coax, record["fire_control"])
	_flash.light_energy = _main["muzzle_flash_energy"]
	_flash.omni_range = _main["muzzle_flash_range_m"]
	var color: Array = _main["muzzle_flash_color"]
	_flash.light_color = Color(color[0], color[1], color[2])
	_audio.stream = load(record["audio"]["cannon"]) as AudioStream
	_audio.volume_linear = _main["cannon_volume"]
	_audio.max_distance = _main["cannon_audio_range_m"]
	_audio.unit_size = _main["cannon_audio_unit_size_m"]


func _physics_process(delta: float) -> void:
	if GameState.state() != GameState.State.RUN:
		_main_requested = false
		return
	gun.step(delta)
	var hull_turn_dps: float = rad_to_deg(wrapf(_tank.rotation.y - _last_hull_yaw, -PI, PI)) / delta
	_last_hull_yaw = _tank.rotation.y
	aim.yaw_speed_dps = 0.0
	if InputRouter.mode() == InputMode.Mode.TANK:
		var target: Variant = InputRouter.mouse_ground_position()
		if target is Vector3:
			var parent: Node3D = _turret.get_parent()
			var local: Vector3 = _turret_rest.inverse() * (parent.global_basis.inverse() * (target - _turret.global_position))
			aim.step_yaw(local, delta)
			_turret.basis = _turret_rest * Basis(Vector3.UP, deg_to_rad(aim.yaw_deg))
			local = _gun_rest.inverse() * (_turret.global_basis.inverse() * (target - _gun_pivot.global_position))
			aim.step_elevation(local, delta)
			_gun_pivot.basis = _gun_rest * Basis(Vector3.RIGHT, deg_to_rad(aim.elevation_deg))
	gun.step_dispersion(_tank.velocity.length(), hull_turn_dps, aim.yaw_speed_dps, delta)
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	if InputRouter.mode() == InputMode.Mode.TANK and (_main_requested or InputRouter.is_action_pressed(&"fire_main")):
		_fire_main()
	_main_requested = false
	for shot: int in gun.step_coax(InputRouter.is_action_pressed(&"fire_coax"), delta):
		_fire_coax()
	_recoil.position = _recoil_rest + Vector3.BACK * gun.recoil_offset
	_flash.global_position = _muzzle.global_position
	_flash.visible = _flash_remaining > 0.0
	_audio.global_position = _muzzle.global_position


func _on_action_requested(action: StringName) -> void:
	if action == &"fire_main":
		# Queue short clicks too; physics queries must run in the physics tick.
		_main_requested = true


func _fire_main() -> void:
	if not gun.try_fire_main():
		return
	var direction: Vector3 = GunModel.spread_direction(_muzzle.global_basis.orthonormalized(), gun.dispersion_deg, Rng.stream("weapons"))
	var hit: Dictionary = _ray_hit(direction, _main_weapon["range_m"])
	if not hit.is_empty():
		shell_impact.emit(hit["position"], hit["normal"], _ammo_id)
	_tank.apply_recoil_velocity(_muzzle.global_basis.z.normalized() * _main["hull_recoil_velocity_mps"], _main["hull_recoil_decay_per_s"])
	_flash_remaining = _main["muzzle_flash_s"]
	_audio.global_position = _muzzle.global_position
	_audio.play()
	main_fired.emit()


func _fire_coax() -> void:
	var direction: Vector3 = GunModel.spread_direction(_muzzle.global_basis.orthonormalized(), _coax["spread_deg"], Rng.stream("weapons"))
	var hit: Dictionary = _ray_hit(direction, _coax["range_m"])
	if not hit.is_empty():
		coax_hit.emit(hit["position"], hit["normal"])
	coax_fired.emit()


func _ray_hit(direction: Vector3, range_m: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(_muzzle.global_position, _muzzle.global_position + direction * range_m)
	query.exclude = [_tank.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)
