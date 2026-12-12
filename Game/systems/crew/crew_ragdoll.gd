## 여성 장교 v06. 보행 중 부분 시뮬레이션과 사망 시 전신 전환.
class_name CrewRagdoll
extends PhysicalBoneSimulator3D

var _bones: Dictionary[StringName, PhysicalBone3D] = {}
var _settings: Dictionary
var _hit_time: float = 0.0
var _hit_root: StringName


func configure(settings: Dictionary) -> void:
	_settings = settings
	_stop_hit()
	for part: String in ["Hips", "Spine", "Chest", "UpperChest", "Head"]:
		_setup_bone(part, settings.parts[part])
	for side: String in ["Left", "Right"]:
		for part: String in ["UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"]:
			_setup_bone(side + part, settings.parts[part])


func _setup_bone(bone_name: StringName, part: Dictionary) -> void:
	var bone: PhysicalBone3D = _bones.get(bone_name)
	if not bone:
		bone = PhysicalBone3D.new()
		bone.name = bone_name
		bone.bone_name = bone_name
		# 살아 있는 동안 충돌은 CharacterBody3D가 맡는다. 물리 본끼리도 충돌하지 않는다.
		bone.collision_layer = 0
		bone.collision_mask = 0
		var collider := CollisionShape3D.new()
		collider.shape = CapsuleShape3D.new()
		bone.add_child(collider)
		add_child(bone)
		_bones[bone_name] = bone
	var shape: CapsuleShape3D = bone.get_child(0).shape
	shape.radius = part.radius_m
	shape.height = part.height_m
	bone.mass = part.mass_kg
	bone.angular_damp = _settings.angular_damp
	bone.body_offset = Transform3D(Basis.IDENTITY, Vector3.UP * part.center_m)
	if bone_name != &"Hips":
		bone.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		# 콘의 비틀림 축 X를 v06 본의 길이 축 Y에 맞춘다.
		bone.joint_rotation = Vector3(0, 0, PI / 2.0)
		bone.set("joint_constraints/swing_span", part.swing_deg)
		bone.set("joint_constraints/twist_span", part.twist_deg)


func hit(bone_name: StringName, impulse: Vector3, motion: Vector3) -> void:
	var target: PhysicalBone3D = _bones.get(bone_name, _bones[&"UpperChest"])
	var spine: int = _bones[&"Spine"].get_bone_id()
	var ancestor: int = target.get_bone_id()
	while ancestor != -1 and ancestor != spine:
		ancestor = get_skeleton().get_bone_parent(ancestor)
	if ancestor == -1:
		target = _bones[&"UpperChest"]
	if _hit_root != target.bone_name:
		_stop_hit()
		_hit_root = target.bone_name
		for bone: PhysicalBone3D in _bones.values():
			bone.gravity_scale = _settings.hit_gravity_scale
		physical_bones_start_simulation([_hit_root])
		_inherit_velocity(motion)
	_hit_time = 0.0
	influence = _settings.hit_influence
	target.apply_central_impulse(impulse.limit_length(target.mass * _settings.hit_limit_mps))


func advance_hit(delta: float) -> void:
	if _hit_root == &"":
		return
	_hit_time += delta
	if _hit_time >= _settings.hit_duration_s:
		_stop_hit()
	else:
		influence = _settings.hit_influence * CrewImpactModel.hit_weight(
			_hit_time, _settings.hit_duration_s, _settings.angular_damp)


func _stop_hit() -> void:
	if is_simulating_physics():
		physical_bones_stop_simulation()
	_hit_root = &""
	influence = 0.0


func collapse(motion: Vector3, world_mask: int) -> void:
	_stop_hit()
	for bone: PhysicalBone3D in _bones.values():
		bone.collision_mask = world_mask
		bone.gravity_scale = 1.0
	influence = 1.0
	physical_bones_start_simulation()
	_inherit_velocity(motion)


func _inherit_velocity(motion: Vector3) -> void:
	for bone: PhysicalBone3D in _bones.values():
		if bone.is_simulating_physics():
			bone.linear_velocity = motion
			bone.angular_velocity = Vector3.ZERO
