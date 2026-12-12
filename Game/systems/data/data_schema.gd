## DATA-002: versioned, explicit JSON shapes. No gameplay defaults live here.
class_name DataSchema
extends RefCounted

const VERSIONS: Dictionary = {
	"tanks": 3, "crew": 1, "weapons": 1, "enemies": 1, "buildings": 1,
	"camera": 1, "effects": 1, "crew_locomotion": 2,
}
const COLLECTIONS: Dictionary = {
	"tanks": {"tanks": "tank_"},
	"crew": {"roles": "crew_role_", "crew": "crew_"},
	"crew_locomotion": {"crew_locomotion": "crew_locomotion_"},
	"weapons": {"weapons": "wpn_", "ammo": "ammo_"},
	"enemies": {"enemies": "enemy_", "destructible_props": "prop_"},
	"buildings": {"materials": "mat_", "buildings": "bld_", "underground": "ug_"},
	"camera": {"cameras": "camera_"},
	"effects": {"effect_settings": "fxset_", "effect_keys": "fxkey_"},
}


static func record_shape(collection: String) -> Dictionary:
	var gait: Dictionary = {
		"max_speed_mps": "positive", "accel_mps2": "positive", "decel_mps2": "positive",
		"turn_rate_dps": "positive", "clip_speed_mps": "positive", "contact_s": "nonnegative",
	}
	var explosion: Dictionary = {"radius_m": "nonnegative", "damage": "nonnegative", "impulse": "nonnegative"}
	var condition: Dictionary = {"move": "number", "crew_accel": "number"}
	var capsule: Dictionary = {"mass_kg": "positive", "radius_m": "positive", "height_m": "positive", "center_m": "number"}
	var joint: Dictionary = capsule.merged({"swing_deg": "turn_angle", "twist_deg": "turn_angle"})
	var armor_side: Dictionary = {"front": "nonnegative", "side": "nonnegative", "rear": "nonnegative", "roof": "nonnegative"}
	var shapes: Dictionary = {
		"crew_locomotion": {
			"id": "string", "walk": gait, "run": gait, "sprint": gait,
			"max_step_s": "positive", "in_place_dps": "positive", "turn_ramp_s": "positive",
			"pivot_deg": "turn_angle", "start_turn_deg": "turn_angle", "plant_release_half_life_s": "positive",
			"gravity_mps2": "positive", "floor_snap_m": "positive", "uphill_gain": "ratio", "downhill_gain": "ratio",
			"contact_height_m": "positive", "arrival_radius_m": "positive",
			"impact": {
				"mass_kg": "positive", "friction_mps2": "positive", "max_push_mps": "positive",
				"contact_margin_m": "positive", "crew_transfer": "ratio",
				"control_loss_mps": "positive", "recovery_s": "positive",
				"stumble_mps": "positive", "knockdown_mps": "positive",
				"stumble_s": "positive", "knockdown_s": "positive", "stumble_retention": "ratio",
				"pitch_deg": "positive", "roll_deg": "positive",
			},
			"conditions": {"injured": condition, "loaded": condition, "rubble": condition, "water": condition},
			"ragdoll": {
				"hit_duration_s": "positive", "hit_influence": "ratio", "hit_limit_mps": "positive",
				"hit_gravity_scale": "nonnegative", "angular_damp": "nonnegative",
				"parts": {
					"Hips": capsule, "Spine": joint, "Chest": joint, "UpperChest": joint, "Head": joint,
					"UpperArm": joint, "LowerArm": joint, "Hand": joint,
					"UpperLeg": joint, "LowerLeg": joint, "Foot": joint,
				},
			},
			"demo": {
				"blast_distance_m": "positive", "blast_radius_m": "positive", "blast_impulse_ns": "positive",
				"shove_impulse_ns": "positive", "shot_impulse_ns": "positive",
				"box_mass_kg": "positive", "box_speed_mps": "positive", "box_distance_m": "positive", "box_size_m": "positive",
				"close_offset_m": "vector3", "close_fov_deg": "camera_fov", "close_pan_m": "number",
			},
			"lean": {
				"forward_gain": "nonnegative", "side_gain": "nonnegative",
				"forward_limit_deg": "positive", "side_limit_deg": "positive", "hips_share": "ratio",
				"forward_half_life_s": "positive", "side_half_life_s": "positive",
			},
			"ponytail": {
				"extension_m": "positive", "inertia_gain": "nonnegative", "force_limit": "nonnegative",
				"joints": [{"bone": "string", "stiffness": "nonnegative", "drag": "ratio",
					"gravity": "nonnegative", "radius_m": "positive"}],
				"capsules": [{"bone": "string", "radius_m": "positive", "height_m": "positive",
					"offset_m": "vector3", "rotation_xyzw": "quaternion"}],
			},
		},
		"cameras": {
			"id": "string", "default_height_m": "positive", "min_height_m": "positive",
			"max_height_m": "positive", "zoom_step_m": "positive", "follow_speed": "positive",
			"pitch_deg": "camera_pitch", "fov_deg": "camera_fov",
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
			"turret": {"turn_rate_dps": "positive", "elevation_min": "number", "elevation_max": "number", "elevation_rate_dps?": "positive"},
			"armor": {"hull": armor_side, "turret": armor_side, "slope_deg": {"hull_front": "number", "hull_rear": "number"}},
			"modules": [{"id": "string", "hp": "positive"}],
			"weapons": [{"slot": "string", "weapon_id": "ref:weapons", "ammo?": ["ref:ammo"], "ammo_capacity": "positive_int"}],
			"seats": [{"id": "string", "role": "ref:roles", "hatch": "string"}],
			"crush": {"min_speed_mps": "nonnegative", "max_victim_mass_kg": "positive"},
			"fuel_capacity_l": "positive", "fuel_per_km_l": "nonnegative",
			"lights": [{"id": "string", "range_m": "positive", "angle_deg": "positive"}],
			"source?": "string", "engine_hp?": "positive", "armor_profile?": "string",
			"hit_side_damage_mult?": {"front": "nonnegative", "side": "nonnegative", "rear": "nonnegative"},
			"main_gun?": {"reload_s": "positive", "recoil_m": "nonnegative", "muzzle_velocity_mps": "positive"},
			"fire_control?": {"stationary_cone_deg": "nonnegative", "moving_cone_deg": "nonnegative", "turret_turning_cone_deg": "nonnegative", "shrink_dps": "positive", "grow_dps": "positive"},
			"audio?": {"cannon": "string", "engine_idle": "string", "engine_load": "string", "tracks": "string"},
		},
		"roles": {"id": "string", "name": "string", "seat_effect": "string"},
		"crew": {"id": "string", "name": "string", "role": "ref:roles", "hp": "positive", "stats": {"aim": "stat", "driving": "stat", "mechanic": "stat", "morale": "stat"}, "weapon_id": "ref:weapons"},
		"weapons": {"id": "string", "name": "string", "type": "weapon_type", "reload_s": "positive", "range_m": "positive", "spread_deg": "nonnegative", "muzzle_velocity_mps?": "positive", "rpm?": "positive", "damage?": "nonnegative", "penetration?": "nonnegative", "magazine?": "positive_int", "arc_deg?": "positive"},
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
		"int": valid = numeric and value == floor(value)
		"positive_int": valid = numeric and value > 0 and value == floor(value)
		"nonnegative_int": valid = numeric and value >= 0 and value == floor(value)
		"stat": valid = numeric and value >= 0 and value <= 100
		"ratio": valid = numeric and value >= 0 and value <= 1
		"turn_angle": valid = numeric and value > 0 and value <= 180
		"quaternion":
			valid = value is Array and value.size() == 4
			if valid:
				for i: int in value.size():
					validate(value[i], "number", "%s[%d]" % [path, i], ids, errors)
		"vector3", "positive_vector3":
			valid = value is Array and value.size() == 3
			if valid:
				for i: int in value.size():
					validate(value[i], "positive" if shape == "positive_vector3" else "number", "%s[%d]" % [path, i], ids, errors)
		"camera_pitch": valid = numeric and value > 0 and value < 90
		"camera_fov": valid = numeric and value >= 1 and value <= 179
		"effect_unit": valid = value is String and value in ["pct", "pts"]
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
