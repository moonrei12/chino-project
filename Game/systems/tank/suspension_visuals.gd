## TANK-007/009: read the physical wheel travel. The rigid body owns all tilt.
extends Node

var _wheels: Array[Node3D] = []
var _rest_y: PackedFloat64Array = []


func bind_wheels(count: int) -> PackedVector3Array:
	var body: Node3D = get_parent()
	var wheels: Array[Node3D] = []
	for side: String in ["L", "R"]:
		for station: int in count:
			var path: String = "Model/Tiger/Hull2/Wheel_%s_%02d" % [side, station + 1]
			var wheel := body.get_node_or_null(path) as Node3D
			if wheel == null:
				push_error("SuspensionVisuals: missing " + path)
				return PackedVector3Array()
			wheels.append(wheel)
	for i: int in _wheels.size():
		_wheels[i].position.y = _rest_y[i]
	_wheels = wheels
	_rest_y.clear()
	var rests := PackedVector3Array()
	for wheel: Node3D in _wheels:
		_rest_y.append(wheel.position.y)
		rests.append(body.to_local(wheel.global_position))
	return rests


func apply_compressions(compressions: PackedFloat64Array) -> void:
	for i: int in _wheels.size():
		_wheels[i].position.y = _rest_y[i] + compressions[i]
