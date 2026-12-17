extends SkeletonModifier3D
## Six spring-driven panels. World wind velocity in m/s.
@export var wind := Vector3.ZERO
@export_range(0.0, 2.0) var response := 1.0
const LIMIT := 0.19
var rig: Skeleton3D
var indices: Array[int] = []
var normals: Array[Vector3] = []
var axes: Array[Vector3] = []
var rest: Array[Quaternion] = []
var angle := PackedFloat32Array()
var speed := PackedFloat32Array()
var last: Transform3D
var phase := 0.0
var settled := true
var coat: MeshInstance3D
var chest: int
var shoulders: Array[Vector3i] = []
var hands: Array[int] = []

# Distribute forward reach across the clavicle and elbow. Keep both wrist
# transforms exactly where the animation and hand constraints put them.
func shape_reach(ids: Vector3i, hand: int, body: Basis, amount: float, side: float) -> void:
	var clav := rig.get_bone_parent(ids.x)
	var root := rig.get_bone_global_pose(clav)
	var upper := rig.get_bone_global_pose(ids.x)
	var lower := rig.get_bone_global_pose(ids.y)
	var palm := rig.get_bone_global_pose(hand)
	var reach := upper.origin.distance_to(palm.origin)
	var u := upper.origin.distance_to(lower.origin)
	var v := lower.origin.distance_to(palm.origin)
	amount *= smoothstep(.88,.96,reach/(u+v))
	if amount < .001:return
	var turn := Basis(body.y,-side*.105*amount)
	var start := root.origin + turn*(upper.origin-root.origin)
	var d := start.distance_to(palm.origin)
	if d >= u+v or d < .88*(u+v):return
	var line := start.direction_to(palm.origin)
	var along := (u*u-v*v+d*d)/(2.0*d)
	var pole := (body.x*side*.82-body.y).slide(line).normalized()
	var hinge := start+line*along+pole*sqrt(maxf(0.,u*u-along*along))
	var target := lower.origin.lerp(hinge,amount)
	var bend := (target-start).slide(line).normalized()
	if bend.is_zero_approx():return
	hinge = start+line*along+bend*sqrt(maxf(0.,u*u-along*along))
	var original := upper.origin.direction_to(lower.origin)
	var segment := start.direction_to(hinge)
	var rest_upper := turn * root.basis * rig.get_bone_rest(ids.x).basis
	var rest_dir := (rest_upper * rig.get_bone_rest(ids.y).origin).normalized()
	var swing := Basis(Quaternion(rest_dir,segment)) * rest_upper
	var rolled := Basis(Quaternion(original,segment)) * upper.basis
	var corrected := rolled.slerp(swing,.36*amount)
	var elbow_delta := Basis(Quaternion(lower.origin.direction_to(palm.origin),hinge.direction_to(palm.origin)))
	rig.set_bone_global_pose(clav,Transform3D(turn*root.basis,root.origin))
	rig.set_bone_global_pose(ids.x,Transform3D(corrected,start))
	rig.set_bone_global_pose(ids.y,Transform3D(elbow_delta*lower.basis,hinge))
	rig.set_bone_global_pose(hand,palm)

# Read the final animated arms relative to the chest. Keep the cloth
# correction independent of root yaw, locomotion and the hem simulation.
func update_caps() -> void:
	if shoulders.is_empty():return
	var body := rig.get_bone_global_pose(chest).basis * rig.get_bone_global_rest(chest).basis.inverse()
	var forward := body.z.normalized()
	var both := 1.0
	for ids in shoulders:
		var a := rig.get_bone_global_pose(ids.x).origin
		var b := rig.get_bone_global_pose(ids.y).origin
		var amount := smoothstep(.81, .96, forward.dot(a.direction_to(b)))
		both=minf(both,amount)
		if absf(coat.get_blend_shape_value(ids.z)-amount) > .0001:
			coat.set_blend_shape_value(ids.z,amount)
	if both>.001 and shoulders.size()==2:
		for k in 2:
			shape_reach(shoulders[k],hands[k],body.orthonormalized(),both,1. if k==0 else -1.)

func _ready() -> void:
	rig = get_skeleton()
	if not rig:
		push_error("Arthur jacket skeleton missing")
		active = false
		return
	chest=rig.find_bone("UpperChest")
	if coat!=null and chest>=0:
		for side in ["Left","Right"]:
			var a:=rig.find_bone(side+"UpperArm")
			var b:=rig.find_bone(side+"LowerArm")
			var shape:=coat.find_blend_shape_by_name("Cap_"+side)
			var h:=rig.find_bone(side+"Hand")
			if a>=0 and b>=0 and shape>=0 and h>=0:
				shoulders.append(Vector3i(a,b,shape))
				hands.append(h)
	for side in ["L", "R"]:
		for region in ["Front", "Side", "Back"]:
			var i := rig.find_bone("Hem_" + region + "_" + side)
			if i == -1:
				push_error("Arthur hem missing")
				active = false
				return
			var pivot := rig.get_bone_global_rest(i)
			var radial := pivot.origin - rig.get_bone_global_rest(rig.find_bone("Hips")).origin
			radial.y = 0
			radial = radial.normalized()
			indices.append(i)
			normals.append(radial)
			axes.append(pivot.basis.orthonormalized().inverse() * Vector3.DOWN.cross(radial))
			rest.append(rig.get_bone_rest(i).basis.get_rotation_quaternion())
	angle.resize(6)
	speed.resize(6)
	last = rig.global_transform.orthonormalized()

func _process_modification() -> void:
	if not is_visible_in_tree():return
	update_caps()
	var delta := get_process_delta_time()
	if delta <= 0.00001:
		return
	var now := rig.global_transform.orthonormalized()
	var offset := now.origin - last.origin
	var turn := last.basis.z.signed_angle_to(now.basis.z, Vector3.UP)
	last = now
	if delta > 0.18 or offset.length_squared() > 2.25:
		for i in 6:
			speed[i] = 0.0
			angle[i] = 0.0
			rig.set_bone_pose_rotation(indices[i], rest[i])
		settled = true
		return
	var air := now.basis.inverse() * (wind - offset / delta)
	air.y = 0
	var yaw := clampf(turn / delta, -6, 6)
	var moving := air.length_squared() > 0.0004 or absf(yaw) > 0.02
	if settled and not moving:
		return
	phase = fmod(phase + delta * (6.5 + minf(air.length(), 6.0)), TAU)
	var steps := maxi(1, ceili(delta * 90.0))
	var dt := delta / steps
	settled = not moving
	for i in 6:
		var n := normals[i]
		var load_out := maxf(0, air.dot(n)) * 0.033 + minf(air.length(), 5.0) * 0.005
		var turn_out := maxf(0, yaw * n.x) * 0.015
		var dst := clampf(response * (load_out + turn_out) * (0.92 + 0.13 * sin(phase + i * 1.75)), 0, LIMIT) if moving else 0.0
		var x := angle[i]
		var v := speed[i]
		for j in steps:
			v += ((dst - x) * 155.0 - 16.0 * v) * dt
			x = clampf(x + v * dt, 0, LIMIT)
			if x == 0 or x == LIMIT:
				v = 0
		if x < 0.0001 and absf(v) < 0.001 and not moving:
			x = 0
			v = 0
		else:
			settled = false
		speed[i] = v
		angle[i] = x
		rig.set_bone_pose_rotation(indices[i], rest[i] * Quaternion(axes[i], x))
