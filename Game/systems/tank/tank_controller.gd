## TANK-001: Jolt CharacterBody3D adapter. Forward is hull-local -Z.
extends CharacterBody3D

@export var tank_id: String = "tank_tiger_test"

var _model: TankDriveModel

@onready var _collision: CollisionShape3D = $HullCollision


func _ready() -> void:
	DataDB.data_reloaded.connect(_reload_config)
	_reload_config()


func _reload_config() -> void:
	var record: Dictionary = DataDB.get_record(tank_id)
	if record.is_empty():
		push_error("TankController: missing tank data " + tank_id)
		set_physics_process(false)
		return
	var hull: Dictionary = record["hull"]
	if _model == null:
		_model = TankDriveModel.new(hull)
	else:
		_model.configure(hull)
	var dimensions: Array = hull["collision_size_m"]
	var center: Array = hull["collision_center_m"]
	var box := BoxShape3D.new()
	box.size = Vector3(dimensions[0], dimensions[1], dimensions[2])
	_collision.shape = box
	_collision.position = Vector3(center[0], center[1], center[2])
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _model == null:
		return
	_model.step(InputRouter.tank_movement(), delta)
	rotate_y(_model.angular_speed_rps * delta)
	var forward: Vector3 = -global_basis.z
	var vertical_speed: float = velocity.y
	velocity = forward * _model.speed_mps
	velocity.y = vertical_speed
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	_model.limit_speed_to_motion(velocity.dot(forward))
