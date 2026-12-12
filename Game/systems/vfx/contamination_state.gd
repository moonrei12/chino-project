## VFX-001. Positions and radii use the target root's local space (metres).
class_name ContaminationState
extends RefCounted

signal changed
signal wetness_changed

## Fixed shader layout. The active limit comes from cont_settings_default.
const KINDS: Array[String] = ["blood", "sewage", "mud", "water", "dust"]
const SPLAT_CAPACITY: int = 32

var settings: Dictionary
var kinds: Dictionary = {}
var coverage: Dictionary = {}
var wetness: Dictionary = {}
var fill_height: Dictionary = {}
var splats: Array[Dictionary] = []
# A local splash counts for thresholds but must never paint the entire model.
var _coating: Dictionary = {}


func _init(config: Dictionary, records: Array[Dictionary]) -> void:
	configure(config, records)


func configure(config: Dictionary, records: Array[Dictionary]) -> void:
	settings = config
	for record: Dictionary in records:
		var kind: String = record["id"].trim_prefix("cont_")
		kinds[kind] = record
		_coating[kind] = minf(_coating.get(kind, 0.0), record["max_coverage"])
		wetness[kind] = wetness.get(kind, 0.0)
		fill_height[kind] = fill_height.get(kind, 0.0)
	while splats.size() > int(settings["max_splats"]):
		splats.remove_at(_weakest_index())
	for spot: Dictionary in splats:
		spot["strength"] = minf(spot["strength"], kinds[spot["kind"]]["max_coverage"])
	_refresh()


func clear() -> void:
	splats.clear()
	for kind: String in KINDS:
		_coating[kind] = 0.0
	_refresh()


func add(kind: String, amount: float, opts: Dictionary = {}) -> void:
	if not kinds.has(kind) or not is_finite(amount) or amount <= 0.0:
		return
	var spec: Dictionary = kinds[kind]
	if opts.has("local_pos"):
		var radius: Variant = opts.get("radius", spec["splat_radius_m"])
		if opts["local_pos"] is Vector3 and (radius is int or radius is float):
			add_splat(kind, opts["local_pos"], radius, amount)
		return
	if kind == "water":
		_rinse(amount * settings["water_rinse"])
	_deposit(kind, amount, opts)
	_refresh()


func _deposit(kind: String, amount: float, opts: Dictionary) -> void:
	var spec: Dictionary = kinds[kind]
	_coating[kind] = minf(_coating[kind] + amount, spec["max_coverage"])
	var height: float = spec["fill_height"] * _coating[kind] / spec["max_coverage"]
	var custom: Variant = opts.get("fill_height")
	if (custom is float or custom is int) and is_finite(custom):
		height = clampf(custom, 0.0, 1.0)
	fill_height[kind] = maxf(fill_height[kind], height)
	var moisture: Variant = opts.get("wetness")
	if (moisture is int or moisture is float) and is_finite(moisture):
		wetness[kind] = maxf(wetness[kind], clampf(moisture, 0.0, 1.0))
	else:
		_wet(kind, amount)


func add_splat(kind: String, local_pos: Vector3, radius: float, strength: float) -> void:
	if not kinds.has(kind) or not local_pos.is_finite() or not is_finite(radius) or radius <= 0.0:
		return
	if not is_finite(strength) or strength <= 0.0:
		return
	if splats.size() >= int(settings["max_splats"]):
		splats.remove_at(_weakest_index())
	splats.append({"kind": kind, "local_pos": local_pos, "radius": radius,
		"strength": minf(strength, kinds[kind]["max_coverage"])})
	_wet(kind, strength)
	_refresh()


func _weakest_index() -> int:
	var weakest: int = 0
	for i: int in range(1, splats.size()):
		if splats[i]["strength"] < splats[weakest]["strength"]:
			weakest = i
	return weakest


func _wet(kind: String, amount: float) -> void:
	wetness[kind] = minf(1.0, wetness[kind] + amount * kinds[kind]["initial_wetness"])


func wash(amount: float) -> void:
	if not is_finite(amount) or amount <= 0.0:
		return
	_rinse(amount)
	_deposit("water", amount, {})
	_refresh()


func _rinse(amount: float) -> void:
	for kind: String in KINDS:
		if kind != "water":
			_coating[kind] = maxf(0.0, _coating[kind] - amount * kinds[kind]["wash_efficiency"])
	for i: int in range(splats.size() - 1, -1, -1):
		var spot: Dictionary = splats[i]
		if spot["kind"] != "water":
			spot["strength"] -= amount * kinds[spot["kind"]]["wash_efficiency"]
			if spot["strength"] <= 0.0:
				splats.remove_at(i)


func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var drying: bool = false
	for kind: String in KINDS:
		if wetness[kind] > 0.0:
			wetness[kind] = maxf(0.0, wetness[kind] - delta * kinds[kind]["dry_per_s"])
			drying = true
	if wetness["water"] == 0.0 and coverage["water"] > 0.0:
		_refresh()
	elif drying:
		wetness_changed.emit()


func _refresh() -> void:
	if wetness["water"] == 0.0:
		_coating["water"] = 0.0
		splats = splats.filter(func(spot: Dictionary) -> bool: return spot["kind"] != "water")
	for kind: String in KINDS:
		coverage[kind] = _coating[kind]
		if _coating[kind] == 0.0:
			fill_height[kind] = 0.0
	for spot: Dictionary in splats:
		var kind: String = spot["kind"]
		coverage[kind] = minf(coverage[kind] + spot["strength"], kinds[kind]["max_coverage"])
	for kind: String in KINDS:
		if coverage[kind] == 0.0:
			wetness[kind] = 0.0
	changed.emit()


func is_clean() -> bool:
	return coverage.values().max() == 0.0


func is_drying() -> bool:
	for kind: String in KINDS:
		if wetness[kind] > 0.0:
			return true
	return false


func active_effects(kind: String, target_id: String) -> Array:
	var spec: Dictionary = kinds[kind]
	if coverage[kind] < spec["threshold"]:
		return []
	if spec["target"] != "all" and not target_id.begins_with(spec["target"] + "_"):
		return []
	return spec["effects"]


# Static shader parameters are only needed on bind and data reload.
func surface_params(target_id: String) -> Dictionary:
	var is_tank: bool = target_id.begins_with("tank_")
	var profile: Dictionary = settings["tank" if is_tank else "crew"]
	var params: Dictionary = {"is_tank": is_tank}
	for key: String in ["blotch_scale_m", "droplet_scale_m", "streak_width_m", "streak_length_m",
			"spray_threshold", "streak_threshold"]:
		params[key] = profile[key]
	for key: String in ["tank_deposit_height", "tank_spray_span", "tank_track_center", "tank_front_start",
			"tank_fan_strength", "warp_strength", "cavity_strength", "relief_m", "edge_width",
			"splat_distortion", "dust_side", "max_opacity", "roughness_variation", "detail_strength"]:
		params[key] = settings[key]
	return params


func layer_params() -> PackedVector4Array:
	var layers := PackedVector4Array()
	for kind: String in KINDS:
		layers.append(Vector4(_coating[kind], wetness[kind], fill_height[kind], kinds[kind]["opacity"]))
	return layers


func to_shader_params() -> Dictionary:
	var spheres := PackedVector4Array()
	var strengths := PackedVector4Array()
	spheres.resize(SPLAT_CAPACITY)
	strengths.resize(SPLAT_CAPACITY)
	for i: int in splats.size():
		var spot: Dictionary = splats[i]
		var pos: Vector3 = spot["local_pos"]
		spheres[i] = Vector4(pos.x, pos.y, pos.z, spot["radius"])
		strengths[i] = Vector4(KINDS.find(spot["kind"]), spot["strength"], 0.0, 0.0)
	return {"layers": layer_params(), "splat_count": splats.size(),
		"splat_spheres": spheres, "splat_info": strengths}
