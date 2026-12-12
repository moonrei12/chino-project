## CORE-003: 화면/카메라 값만 받아 y=0 지면을 구한다. 교점이 없으면 null.
class_name GroundProjection
extends RefCounted


static func ray_to_ground(origin: Vector3, direction: Vector3) -> Variant:
	if not origin.is_finite() or not direction.is_finite() or is_zero_approx(direction.y):
		return null
	var distance: float = -origin.y / direction.y
	if distance < 0.0:
		return null
	var point: Vector3 = origin + direction * distance
	point.y = 0.0
	return point if point.is_finite() else null


## projection은 Camera3D.get_camera_projection(), transform은 get_camera_transform().
## 화면 좌표는 같은 Viewport 기준. 원근/직교 카메라 모두 지원한다.
static func screen_to_ground(screen_position: Vector2, viewport_size: Vector2,
		camera_transform: Transform3D, projection: Projection) -> Variant:
	if not screen_position.is_finite() or not viewport_size.is_finite():
		return null
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or projection.determinant() == 0.0:
		return null
	var ndc := Vector2(
		2.0 * screen_position.x / viewport_size.x - 1.0,
		1.0 - 2.0 * screen_position.y / viewport_size.y)
	var inverse: Projection = projection.inverse()
	var near_point: Vector4 = inverse * Vector4(ndc.x, ndc.y, -1.0, 1.0)
	var far_point: Vector4 = inverse * Vector4(ndc.x, ndc.y, 1.0, 1.0)
	if is_zero_approx(near_point.w) or is_zero_approx(far_point.w):
		return null
	var origin: Vector3 = camera_transform * (Vector3(near_point.x, near_point.y, near_point.z) / near_point.w)
	var end: Vector3 = camera_transform * (Vector3(far_point.x, far_point.y, far_point.z) / far_point.w)
	return ray_to_ground(origin, (end - origin).normalized())
