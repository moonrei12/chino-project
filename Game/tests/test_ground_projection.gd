extends TestCase


func test_ray_ground_intersection_and_misses() -> void:
	assert_eq(GroundProjection.ray_to_ground(Vector3(2, 10, 4), Vector3(1, -2, -1)), Vector3(7, 0, -1))
	assert_eq(GroundProjection.ray_to_ground(Vector3(2, 0, 4), Vector3.DOWN), Vector3(2, 0, 4))
	assert_eq(GroundProjection.ray_to_ground(Vector3.UP, Vector3.UP), null)
	assert_eq(GroundProjection.ray_to_ground(Vector3.UP, Vector3.RIGHT), null)
	assert_eq(GroundProjection.ray_to_ground(Vector3.UP, Vector3.ZERO), null)
	assert_eq(GroundProjection.ray_to_ground(Vector3(INF, 1, 0), Vector3.DOWN), null)


func test_perspective_center_and_screen_axes() -> void:
	var transform := Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0, 0)), Vector3(3, 10, 4))
	var projection: Projection = Projection.create_perspective(90.0, 2.0, 0.1, 100.0)
	var size := Vector2(200, 100)
	var center: Vector3 = GroundProjection.screen_to_ground(size / 2.0, size, transform, projection)
	assert_true(center.is_equal_approx(Vector3(3, 0, 4)))
	var right: Vector3 = GroundProjection.screen_to_ground(Vector2(150, 50), size, transform, projection)
	assert_true(right.is_equal_approx(Vector3(13, 0, 4)))
	var top: Vector3 = GroundProjection.screen_to_ground(Vector2(100, 0), size, transform, projection)
	assert_true(top.is_equal_approx(Vector3(3, 0, -6)))


func test_orthographic_and_invalid_viewport() -> void:
	var transform := Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0, 0)), Vector3(0, 10, 0))
	var projection: Projection = Projection.create_orthogonal(-10, 10, -5, 5, 0.1, 100)
	var point: Vector3 = GroundProjection.screen_to_ground(Vector2(150, 25), Vector2(200, 100), transform, projection)
	assert_true(point.is_equal_approx(Vector3(5, 0, -2.5)))
	var distant_projection: Projection = Projection.create_orthogonal(-10, 10, -5, 5, 0.1, 4000)
	var distant_point: Vector3 = GroundProjection.screen_to_ground(Vector2(150, 25), Vector2(200, 100), transform, distant_projection)
	assert_true(distant_point.is_equal_approx(point), "small determinant is still a valid orthographic projection")
	assert_eq(GroundProjection.screen_to_ground(Vector2.ZERO, Vector2.ZERO, transform, projection), null)
	assert_eq(GroundProjection.screen_to_ground(Vector2.ZERO, Vector2(-1, 100), transform, projection), null)
	transform.basis = Basis.from_euler(Vector3(PI / 2.0, 0, 0))
	assert_eq(GroundProjection.screen_to_ground(Vector2(100, 50), Vector2(200, 100), transform, projection), null)
