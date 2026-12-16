## DATA-002: versioned, explicit JSON shapes. No gameplay defaults live here.
class_name DataSchema
extends RefCounted

const VERSIONS: Dictionary = {
	"tanks": 5, "crew": 1, "weapons": 1, "enemies": 1, "buildings": 1,
	"camera": 3, "effects": 1, "items": 1,
}
const ITEM_CATEGORIES: Dictionary = {
	"food_": ["food"], "spc_": ["special", "material"], "med_": ["medicine"],
	"eqp_": ["equipment"], "ammo_": ["ammo"], "tank_": ["tank_supply"],
}
const ITEM_ICON_DIR: String = "res://assets/icons/items/"
const COLLECTIONS: Dictionary = {
	"tanks": {"tanks": "tank_"},
	"crew": {"roles": "crew_role_", "crew": "crew_"},
	"weapons": {"weapons": "wpn_", "ammo": "ammo_"},
	"enemies": {"enemies": "enemy_", "destructible_props": "prop_"},
	"buildings": {"materials": "mat_", "buildings": "bld_", "underground": "ug_"},
	"camera": {"cameras": "camera_"},
	"effects": {"effect_settings": "fxset_", "effect_keys": "fxkey_"},
	"items": {"items": ITEM_CATEGORIES},
}


static func record_shape(collection: String) -> Dictionary:
	var explosion: Dictionary = {"radius_m": "nonnegative", "damage": "nonnegative", "impulse": "nonnegative"}
	var armor_side: Dictionary = {"front": "nonnegative", "side": "nonnegative", "rear": "nonnegative", "roof": "nonnegative"}
	var shapes: Dictionary = {
		"items": {
			"id": "string", "name": "string", "category": "string", "icon": "string",
			"slot?": "item_slot", "stack?": "positive_int", "weight_kg?": "positive",
		},
		"cameras": {
			"id": "string", "default_height_m": "positive", "min_height_m": "positive",
			"max_height_m": "positive", "zoom_step_m": "positive", "follow_speed": "positive",
			"pitch_deg": "camera_pitch", "yaw_deg": "number", "fov_deg": "camera_fov",
			"look_ahead_mouse_max_m": "nonnegative", "look_ahead_mouse_deadzone_m": "nonnegative",
			"look_ahead_mouse_full_distance_m": "positive", "look_ahead_velocity_factor": "nonnegative",
			"look_ahead_velocity_max_m": "nonnegative", "look_ahead_total_max_m": "nonnegative",
			"look_ahead_speed": "positive", "shake_max_offset_m": "nonnegative",
			"shake_max_roll_deg": "nonnegative", "shake_decay_per_s": "positive",
			"shake_frequency_hz": "positive", "fire_shake_strength": "ratio",
		},
		"tanks": {
			"id": "string", "name": "string", "model": "string", "mass_kg": "positive", "hp": "positive",
			"hull": {
				"max_speed_mps": "positive", "reverse_speed_mps": "nonnegative",
				"accel_mps2": "positive", "brake_mps2": "positive",
				"turn_rate_dps": "positive", "pivot_turn": "bool", "yaw_accel": "positive",
				"friction_decel_mps2": "positive", "moving_turn_reduction": "ratio",
				"collision_size_m": "positive_vector3", "collision_center_m": "vector3",
			},
			"jolt_drive": {
				"center_of_mass_y_m": "positive", "pivot_threshold_mps": "positive",
				"inner_track_ratio": "positive_ratio",
				"engine": {
					"min_rpm": "positive", "max_rpm": "positive", "max_torque_nm": "positive",
					"torque_curve": "torque_curve", "inertia_kg_m2": "positive", "angular_damping": "nonnegative",
				},
				"transmission": {
					"gear_ratios": "forward_gears", "reverse_gear_ratios": "reverse_gears",
					"shift_up_rpm": "positive", "shift_down_rpm": "positive", "switch_time_s": "nonnegative",
					"clutch_release_time_s": "nonnegative", "switch_latency_s": "nonnegative", "clutch_strength": "positive",
				},
				"tracks": {
					"inertia_kg_m2": "positive", "angular_damping": "nonnegative",
					"max_brake_torque_nm": "positive", "differential_ratio": "positive",
				},
				"wheel_friction": {
					"longitudinal": "friction_curve", "lateral_deg": "angle_curve",
					"pivot_lateral_scale": "positive_ratio", "slip_speed_floor_mps": "positive",
					"solver_iterations": "positive_int",
				},
			},
			"running_gear": {
				"track_width_m": "positive", "roadwheel_radius_m": "positive",
				"sprocket_radius_m": "positive", "idler_radius_m": "positive",
				"wheel_rotation_sign": "direction_sign", "track_uv_per_m": "positive",
				"track_uv_axis": "uv_axis", "track_uv_sign": "direction_sign",
			},
			"suspension": {
				"wheels_per_side": "positive_int", "wheel_radius_m": "positive",
				"tread_contact_padding_m": "nonnegative", "maximum_compression_m": "positive",
				"maximum_droop_m": "positive", "frequency_hz": "positive", "damping_ratio": "positive",
				"maximum_spring_load": "positive", "rebound_damping_scale": "ratio",
				"anti_roll_strength": "ratio", "maximum_ground_angle_deg": "acute_angle",
				"minimum_normal_alignment": "positive_ratio", "visual_response": "positive",
				"accel_pitch_deg_per_mps2": "nonnegative", "lateral_roll_deg_per_mps2": "nonnegative",
				"max_pitch_deg": "acute_angle", "max_roll_deg": "acute_angle",
				"recoil_pitch_kick_dps": "nonnegative",
			},
			"turret": {"turn_rate_dps": "positive", "elevation_min": "number", "elevation_max": "number", "elevation_rate_dps": "positive"},
			"armor": {"hull": armor_side, "turret": armor_side, "slope_deg": {"hull_front": "number", "hull_rear": "number"}},
			"modules": [{"id": "string", "hp": "positive"}],
			"weapons": [{"slot": "string", "weapon_id": "ref:weapons", "ammo?": ["ref:ammo"], "ammo_capacity": "positive_int"}],
			"seats": [{"id": "string", "role": "ref:roles", "hatch": "string"}],
			"crush": {"min_speed_mps": "nonnegative", "max_victim_mass_kg": "positive"},
			"fuel_capacity_l": "positive", "fuel_per_km_l": "nonnegative",
			"lights": [{"id": "string", "range_m": "positive", "angle_deg": "positive"}],
			"source?": "string", "engine_hp?": "positive", "armor_profile?": "string",
			"hit_side_damage_mult?": {"front": "nonnegative", "side": "nonnegative", "rear": "nonnegative"},
			"main_gun": {
				"reload_s": "positive", "minimum_reload_s": "positive", "recoil_m": "nonnegative", "muzzle_velocity_mps": "positive",
				"recoil_cycle_s": "positive", "recoil_kick_s": "positive", "recoil_kick_cycle_ratio": "open_ratio", "recoil_initial_ratio": "ratio",
				"hull_recoil_velocity_mps": "nonnegative", "hull_recoil_decay_per_s": "positive",
				"muzzle_flash_s": "positive", "muzzle_flash_energy": "nonnegative", "muzzle_flash_range_m": "positive", "muzzle_flash_color": "rgb",
				"cannon_volume": "ratio", "cannon_audio_range_m": "positive", "cannon_audio_unit_size_m": "positive",
			},
			"fire_control": {"stationary_cone_deg": "cone", "moving_cone_deg": "cone", "turret_turning_cone_deg": "cone", "shrink_dps": "positive", "grow_dps": "positive", "moving_speed_threshold_mps": "nonnegative", "turning_threshold_dps": "nonnegative"},
			"audio": {"cannon": "string", "engine_idle": "string", "engine_load": "string", "tracks": "string"},
		},
		"roles": {"id": "string", "name": "string", "seat_effect": "string"},
		"crew": {"id": "string", "name": "string", "role": "ref:roles", "hp": "positive", "stats": {"aim": "stat", "driving": "stat", "mechanic": "stat", "morale": "stat"}, "weapon_id": "ref:weapons"},
		"weapons": {"id": "string", "name": "string", "type": "weapon_type", "reload_s": "positive", "range_m": "positive", "spread_deg": "cone", "muzzle_velocity_mps?": "positive", "rpm?": "positive", "damage?": "nonnegative", "penetration?": "nonnegative", "magazine?": "positive_int", "arc_deg?": "positive"},
		"ammo": {"id": "string", "name": "string", "damage": "nonnegative", "penetration": "nonnegative", "explosion": explosion},
		"enemies": {
			"id": "string", "name": "string", "mass_kg": "positive", "hp": "positive", "move_speed_mps": "nonnegative", "chase_speed_mps": "nonnegative", "crawl_speed_mps": "nonnegative",
			"attack": {"damage": "nonnegative", "interval_s": "positive", "range_m": "positive"},
			"senses": {"sight_m": "nonnegative", "sight_angle_deg": "positive", "hearing_m": "nonnegative", "light_attraction_m": "nonnegative"},
			"limbs": [{"id": "string", "hp": "positive", "damage_mult": "nonnegative", "on_sever": "string"}],
			"on_crushed": {"explode": "bool", "radius_m": "nonnegative", "damage": "nonnegative", "impulse": "nonnegative", "gib_count": "nonnegative_int"},
		},
		"destructible_props": {"id": "string", "name": "string", "hp": "positive", "mass_kg": "positive", "pieces": "positive_int", "crushable": "bool", "on_destroyed?": {"explode": "bool", "radius_m": "nonnegative", "damage": "nonnegative", "impulse": "nonnegative", "fire_light": "bool"}},
		"materials": {"id": "string", "hp_per_m2": "positive", "debris": "string"},
		"buildings": {"id": "string", "name": "string", "footprint_m": "footprint", "floors": "floors", "wall_material": "ref:materials", "support_columns": "nonnegative_int", "enterable": "bool", "basement_access?": "string"},
		"effect_settings": {"id": "string", "caps_enabled": "bool", "item_stat_bonus_cap": "nonnegative"},
		"effect_keys": {"id": "string", "name": "string", "unit": "effect_unit", "cap_min?": "number", "cap_max?": "number"},
		"underground": {"id": "string", "name": "string", "floor": "int", "access": ["string"], "tank_passable": "bool"},
	}
	return shapes[collection]


static func validate(value: Variant, shape: Variant, path: String, ids: Dictionary, errors: Array[String]) -> void:
	if shape is Dictionary:
		if not value is Dictionary:
			errors.append(path + ": expected object")
			return
		var error_count: int = errors.size()
		var allowed: Dictionary = {}
		for spec: String in shape:
			var key: String = spec.trim_suffix("?")
			allowed[key] = true
			if value.has(key):
				validate(value[key], shape[spec], path + "." + key, ids, errors)
			elif not spec.ends_with("?"):
				errors.append(path + "." + key + ": missing required field")
		for key: String in value:
			if key.begins_with("_"):
				if not value[key] is String:
					errors.append(path + "." + key + ": annotation must be a string")
			elif not allowed.has(key):
				errors.append(path + "." + key + ": unknown field")
		if shape.has("jolt_drive") and errors.size() == error_count:
			var drive: Dictionary = value["jolt_drive"]
			var gearbox: Dictionary = drive["transmission"]
			if not (drive["engine"]["min_rpm"] < gearbox["shift_down_rpm"]
					and gearbox["shift_down_rpm"] < gearbox["shift_up_rpm"]
					and gearbox["shift_up_rpm"] < drive["engine"]["max_rpm"]):
				errors.append(path + ".jolt_drive: expected min_rpm < shift_down_rpm < shift_up_rpm < max_rpm")
			if drive["center_of_mass_y_m"] >= value["hull"]["collision_center_m"][1]:
				errors.append(path + ".jolt_drive.center_of_mass_y_m: expected below hull center")
		return
	if shape is Array:
		if not value is Array:
			errors.append(path + ": expected array")
			return
		for i: int in value.size():
			validate(value[i], shape[0], "%s[%d]" % [path, i], ids, errors)
		return
	var valid: bool = false
	var numeric: bool = (value is int or value is float)
	if numeric:
		numeric = is_finite(float(value))
	match shape:
		"string": valid = value is String and not value.is_empty()
		"bool": valid = value is bool
		"number": valid = numeric
		"positive": valid = numeric and value > 0
		"nonnegative": valid = numeric and value >= 0
		"negative": valid = numeric and value < 0
		"forward_gears", "reverse_gears":
			valid = value is Array and not value.is_empty()
			if valid:
				for i: int in value.size():
					validate(value[i], "positive" if shape == "forward_gears" else "negative", "%s[%d]" % [path, i], ids, errors)
		"torque_curve", "friction_curve", "angle_curve":
			valid = _valid_curve(value, shape)
		"int": valid = numeric and value == floor(value)
		"positive_int": valid = numeric and value > 0 and value == floor(value)
		"nonnegative_int": valid = numeric and value >= 0 and value == floor(value)
		"stat": valid = numeric and value >= 0 and value <= 100
		"ratio": valid = numeric and value >= 0 and value <= 1
		"open_ratio": valid = numeric and value > 0 and value < 1
		"cone": valid = numeric and value >= 0 and value < 90
		"rgb":
			valid = value is Array and value.size() == 3
			if valid:
				for i: int in value.size():
					validate(value[i], "ratio", "%s[%d]" % [path, i], ids, errors)
		"direction_sign": valid = numeric and (value == -1.0 or value == 1.0)
		"uv_axis": valid = value is String and value in ["u", "v"]
		"positive_ratio": valid = numeric and value > 0 and value <= 1
		"acute_angle": valid = numeric and value > 0 and value < 90
		"vector3", "positive_vector3":
			valid = value is Array and value.size() == 3
			if valid:
				for i: int in value.size():
					validate(value[i], "positive" if shape == "positive_vector3" else "number", "%s[%d]" % [path, i], ids, errors)
		"camera_pitch": valid = numeric and value > 0 and value < 90
		"camera_fov": valid = numeric and value >= 1 and value <= 179
		"effect_unit": valid = value is String and value in ["pct", "pts"]
		"item_slot": valid = value is String and value in ["head", "body", "hands", "feet", "waist", "back", "accessory", "weapon_attach"]
		"weapon_type": valid = value is String and value in ["cannon", "mg", "smg", "rifle", "pistol"]
		"footprint":
			valid = value is Array and value.size() == 2
			if valid:
				for i: int in value.size():
					validate(value[i], "positive", "%s[%d]" % [path, i], ids, errors)
		"floors":
			valid = value is Array and not value.is_empty()
			if valid:
				var seen: Array = []
				for i: int in value.size():
					validate(value[i], "int", "%s[%d]" % [path, i], ids, errors)
					if value[i] in seen:
						errors.append(path + ": duplicate floor")
					seen.append(value[i])
		_:
			if shape.begins_with("ref:"):
				valid = value is String and ids.get(value, "") == shape.trim_prefix("ref:")
	if not valid:
		errors.append("%s: expected %s, got %s" % [path, shape, str(value)])


static func _valid_curve(value: Variant, kind: String) -> bool:
	if not value is Array or value.size() < 2:
		return false
	var previous: float = -INF
	for point: Variant in value:
		if not point is Array or point.size() != 2:
			return false
		for coordinate: Variant in point:
			if not (coordinate is int or coordinate is float) or not is_finite(coordinate) or coordinate < 0:
				return false
		if point[0] <= previous or (kind == "angle_curve" and point[0] > 90):
			return false
		if kind == "torque_curve" and point[1] > 1:
			return false
		previous = point[0]
	return value.front()[0] == 0 and (kind != "torque_curve" or previous == 1)
