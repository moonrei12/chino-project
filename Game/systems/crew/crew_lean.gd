## 애니메이션 평가 뒤, 포니테일 시뮬레이션 전에만 적용되는 자세 보정.
class_name CrewLean
extends SkeletonModifier3D

var model: CrewLocomotionModel
var hips_share: float
var release_half_life: float
var planted_foot: int = -1
var _anchor := Vector3.ZERO
var _offset := Vector3.ZERO


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var hips: int = skeleton.find_bone("Hips")
	var spine: int = skeleton.find_bone("Spine")
	# v06의 정면은 로컬 +Z다. Root의 기저가 달라 스켈레톤 공간에서 회전한다.
	var tilt := Quaternion.from_euler(Vector3(model.lean_forward, 0, -model.lean_side))
	_rotate(skeleton, hips, Quaternion.IDENTITY.slerp(tilt, hips_share))
	var hit: Vector2 = model.impact.tilt
	var reaction := Quaternion.from_euler(Vector3(hit.x, 0, -hit.y))
	_rotate(skeleton, spine, reaction * Quaternion.IDENTITY.slerp(tilt, 1.0 - hips_share))

	# 제자리 회전 중 낮은 발목 하나의 월드 XZ를 고정한다. 충돌체는 이동하지 않는다.
	if model.phase == CrewLocomotionModel.Phase.PIVOT and model.impact.velocity.is_zero_approx():
		if planted_foot == -1:
			var left: int = skeleton.find_bone("LeftFoot")
			var right: int = skeleton.find_bone("RightFoot")
			planted_foot = left if _ankle(skeleton, left).y <= _ankle(skeleton, right).y else right
			_anchor = _ankle(skeleton, planted_foot) + _offset
		_offset = _anchor - _ankle(skeleton, planted_foot)
		_offset.y = 0.0
	else:
		planted_foot = -1
		_offset *= exp(-log(2.0) * delta / release_half_life)
	if not _offset.is_zero_approx():
		var pose: Transform3D = skeleton.get_bone_global_pose(hips)
		pose.origin += skeleton.global_basis.inverse() * _offset
		skeleton.set_bone_global_pose(hips, pose)


func _rotate(skeleton: Skeleton3D, bone: int, rotation: Quaternion) -> void:
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(rotation) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _ankle(skeleton: Skeleton3D, bone: int) -> Vector3:
	return skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
