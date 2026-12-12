## 여성 장교 v06 리그 어댑터. 수동 평가로 실제 물리 이동과 같은 틱에 발을 맞춘다.
class_name CrewLocomotionAnimation
extends AnimationTree

@export var skeleton: Skeleton3D

var ragdoll: CrewRagdoll
var _lean: CrewLean
var _spring: SpringBoneSimulator3D
var _previous_velocity := Vector3.ZERO
var _hair: Dictionary


func configure(model: CrewLocomotionModel, config: Dictionary) -> void:
	active = false
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	var player: AnimationPlayer = get_node(anim_player)
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = 0.0
	space.max_space = config.sprint.max_speed_mps
	space.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE
	var durations := Vector4.ZERO
	for i: int in CrewLocomotionModel.CLIPS.size():
		var clip: String = CrewLocomotionModel.CLIPS[i]
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		# 원본 GLB 애니메이션 리소스는 공유한다. 루프와 왼발 착지 오프셋은 이 트리에만 둔다.
		node.use_custom_timeline = true
		node.timeline_length = player.get_animation(clip).length
		node.loop_mode = Animation.LOOP_LINEAR
		durations[i] = node.timeline_length
		var speed: float = 0.0
		if i != CrewLocomotionModel.Gait.IDLE:
			speed = config[clip].max_speed_mps
			node.start_offset = config[clip].contact_s
		space.add_blend_point(node, speed, -1, clip)
	model.set_clip_durations(durations)
	var graph := AnimationNodeBlendTree.new()
	graph.add_node(&"Gait", space)
	graph.add_node(&"Stride", AnimationNodeTimeScale.new())
	graph.connect_node(&"Stride", 0, &"Gait")
	graph.connect_node(&"output", 0, &"Stride")
	tree_root = graph
	if not _lean:
		_lean = CrewLean.new()
		_lean.model = model
		skeleton.add_child(_lean)
	_lean.hips_share = config.lean.hips_share
	_lean.release_half_life = config.plant_release_half_life_s
	if not ragdoll:
		ragdoll = CrewRagdoll.new()
		ragdoll.name = "Ragdoll"
		skeleton.add_child(ragdoll)
	ragdoll.configure(config.ragdoll)
	_setup_ponytail(config.ponytail)
	active = true
	advance(0.0)


func update_pose(model: CrewLocomotionModel, actual: Vector3, delta: float) -> void:
	ragdoll.advance_hit(delta)
	set("parameters/Gait/blend_position", model.ground_speed)
	set("parameters/Stride/scale", model.playback_speed)
	advance(delta)
	# 스켈레톤 중심 모드에서 사라지는 병진 관성과 선회 시 바깥쪽 힘을 실제 속도차로 전달.
	actual.y = 0.0
	var inertia: Vector3 = (_previous_velocity - actual) * (_hair.inertia_gain / delta)
	_spring.external_force = inertia.limit_length(_hair.force_limit)
	_previous_velocity = actual


func collapse(motion: Vector3, world_mask: int) -> void:
	active = false
	_lean.active = false
	ragdoll.collapse(motion, world_mask)


func _setup_ponytail(settings: Dictionary) -> void:
	_hair = settings
	if _spring:
		_spring.free()
	_spring = SpringBoneSimulator3D.new()
	_spring.name = "Ponytail"
	skeleton.add_child(_spring)
	var joints: Array = settings.joints
	_spring.set_setting_count(1)
	_spring.set_root_bone_name(0, joints.front().bone)
	_spring.set_end_bone_name(0, joints.back().bone)
	_spring.set_extend_end_bone(0, true)
	_spring.set_end_bone_direction(0, SkeletonModifier3D.BONE_DIRECTION_PLUS_Y)
	_spring.set_end_bone_length(0, settings.extension_m)
	_spring.set_center_from(0, SpringBoneSimulator3D.CENTER_FROM_NODE)
	_spring.set_center_node(0, ^"..")
	_spring.set_individual_config(0, true)
	for i: int in joints.size():
		var joint: Dictionary = joints[i]
		_spring.set_joint_rotation_axis(0, i, SkeletonModifier3D.ROTATION_AXIS_ALL)
		_spring.set_joint_stiffness(0, i, joint.stiffness)
		_spring.set_joint_drag(0, i, joint.drag)
		_spring.set_joint_gravity(0, i, joint.gravity)
		_spring.set_joint_gravity_direction(0, i, Vector3.DOWN)
		_spring.set_joint_radius(0, i, joint.radius_m)
	_spring.set_enable_all_child_collisions(0, true)
	for row: Dictionary in settings.capsules:
		var capsule := SpringBoneCollisionCapsule3D.new()
		capsule.name = row.bone
		_spring.add_child(capsule)
		capsule.set_bone_name(row.bone)
		capsule.set_radius(row.radius_m)
		capsule.set_height(row.height_m)
		capsule.set_inside(false)
		var p: Array = row.offset_m
		var q: Array = row.rotation_xyzw
		capsule.set_position_offset(Vector3(p[0], p[1], p[2]))
		capsule.set_rotation_offset(Quaternion(q[0], q[1], q[2], q[3]).normalized())
	_spring.reset()
