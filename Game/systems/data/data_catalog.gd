## DATA-002: transactional parsing, validation and lookup, without scene nodes or I/O.
class_name DataCatalog
extends RefCounted

var _records: Dictionary = {}
var _collections: Dictionary = {}
var _locations: Dictionary = {}
var _resolved: Dictionary = {}
var _visiting: Dictionary = {}
var _errors: Array[String] = []


## sources maps filenames (e.g. tanks.json) to JSON text. Failed loads retain all records.
func load_sources(sources: Dictionary) -> bool:
	var candidate := DataCatalog.new()
	if not candidate._build(sources):
		_errors = candidate._errors.duplicate()
		return false
	_records = candidate._records
	_collections = candidate._collections
	_locations = candidate._locations
	_errors.clear()
	return true


func get_record(id: String) -> Dictionary:
	return _records.get(id, {}).duplicate(true)


func has_record(id: String) -> bool:
	return _records.has(id)


## Collection names are unique across files; roles, ammo, etc. are also collections.
func get_records(collection: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ids: Array = _records.keys()
	ids.sort()
	for id: String in ids:
		if _collections[id] == collection:
			result.append(get_record(id))
	return result


func get_errors() -> Array[String]:
	return _errors.duplicate()


func _build(sources: Dictionary) -> bool:
	for table: String in DataSchema.VERSIONS:
		if not sources.has(table + ".json"):
			_errors.append(table + ".json: missing required file")
	var filenames: Array = sources.keys()
	filenames.sort()
	for filename: String in filenames:
		var table: String = filename.get_basename()
		if filename != table + ".json" or not DataSchema.VERSIONS.has(table):
			_errors.append(filename + ": unknown data file")
			continue
		if not sources[filename] is String:
			_errors.append(filename + ": expected JSON text")
			continue
		var parser := JSON.new()
		if parser.parse(sources[filename]) != OK:
			_errors.append("%s:%d: %s" % [filename, parser.get_error_line(), parser.get_error_message()])
			continue
		_index_document(table, parser.data)
	if not _errors.is_empty():
		return false
	var resolved_records: Dictionary = {}
	for id: String in _records:
		resolved_records[id] = _resolve_at(id, [])
	if not _errors.is_empty():
		return false
	_records = resolved_records
	for id: String in _records:
		var record: Dictionary = _records[id]
		var collection: String = _collections[id]
		DataSchema.validate(record, DataSchema.record_shape(collection), _locations[id], _collections, _errors)
		_validate_constraints(record, collection, _locations[id])
	return _errors.is_empty()


func _index_document(table: String, document: Variant) -> void:
	var filename: String = table + ".json"
	if not document is Dictionary:
		_errors.append(filename + ": expected root object")
		return
	var meta: Variant = document.get("_meta")
	DataSchema.validate(meta, {"table": "string", "version": "positive_int", "note": "string"}, filename + "._meta", {}, _errors)
	if meta is Dictionary:
		if not meta.get("table") is String or meta["table"] != table:
			_errors.append(filename + "._meta.table: must match filename")
		var version: Variant = meta.get("version")
		if not (version is int or version is float) or version != DataSchema.VERSIONS[table]:
			_errors.append(filename + "._meta.version: unsupported version")
	var groups: Dictionary = DataSchema.COLLECTIONS[table]
	for key: String in document:
		if key != "_meta" and not groups.has(key):
			_errors.append(filename + "." + key + ": unknown collection")
	var id_pattern := RegEx.new()
	id_pattern.compile("^[a-z][a-z0-9]*(_[a-z0-9]+)*$")
	for collection: String in groups:
		var rows: Variant = document.get(collection)
		if not rows is Array:
			_errors.append(filename + "." + collection + ": expected array")
			continue
		var rule: Variant = groups[collection]
		var prefixes: Array = rule.keys() if rule is Dictionary else [rule]
		for i: int in rows.size():
			var path: String = "%s.%s[%d]" % [filename, collection, i]
			var row: Variant = rows[i]
			if not row is Dictionary:
				_errors.append(path + ": expected object")
				continue
			var id: Variant = row.get("id")
			if not id is String:
				_errors.append(path + ".id: expected string")
				continue
			var valid_id: bool = false
			for prefix: String in prefixes:
				if id.begins_with(prefix) and id.length() > prefix.length():
					valid_id = true
					break
			valid_id = valid_id and id_pattern.search(id) != null
			if collection == "crew" and id.begins_with("crew_role_"):
				valid_id = false
			if not valid_id:
				_errors.append(path + ".id: invalid ID for " + collection)
				continue
			if _records.has(id):
				_errors.append(path + ".id: duplicate ID " + id)
				continue
			_records[id] = row
			_collections[id] = collection
			_locations[id] = path + "(" + id + ")"


## Cache/visiting keys include the field path: unrelated fields can copy each other safely.
func _resolve_at(id: String, segments: Array) -> Variant:
	var key: String = id + ":" + JSON.stringify(segments)
	var location: String = _locations[id] + ":" + JSON.stringify(segments)
	if _resolved.has(key):
		return _copy_value(_resolved[key])
	if _visiting.has(key):
		_errors.append(location + ": same_as cycle")
		return null
	_visiting[key] = true
	var value: Variant = _records[id]
	# An inherited ancestor redirects the full path; expanding it here would
	# revisit the current child and falsely report a cycle.
	for i: int in segments.size():
		if value is String and value.begins_with("same_as:"):
			var inherited: Variant = _resolve_reference(id, value, segments, location)
			_visiting.erase(key)
			_resolved[key] = inherited
			return _copy_value(inherited)
		var segment: Variant = segments[i]
		if value is Dictionary and value.has(segment):
			value = value[segment]
		elif value is Array and segment is int and segment >= 0 and segment < value.size():
			value = value[segment]
		else:
			_errors.append(location + ": same_as source field is missing")
			_visiting.erase(key)
			return null
	var result: Variant = value
	if value is String and value.begins_with("same_as:"):
		result = _resolve_reference(id, value, segments, location)
	elif value is Dictionary:
		result = {}
		for field: String in value:
			if field.begins_with("_"):
				result[field] = _copy_value(value[field])
			else:
				result[field] = _resolve_at(id, segments + [field])
	elif value is Array:
		result = []
		for i: int in value.size():
			result.append(_resolve_at(id, segments + [i]))
	_visiting.erase(key)
	_resolved[key] = result
	return _copy_value(result)


func _resolve_reference(id: String, marker: String, segments: Array, location: String) -> Variant:
	var target: String = marker.trim_prefix("same_as:")
	if not _records.has(target) or _collections[target] != _collections[id]:
		_errors.append(location + ": same_as target must exist in the same collection: " + target)
		return null
	return _resolve_at(target, segments)


func _validate_constraints(record: Dictionary, collection: String, path: String) -> void:
	if collection == "items":
		var id: String = record["id"]
		var prefix: String = id.get_slice("_", 0) + "_"
		if record.get("category") not in DataSchema.ITEM_CATEGORIES[prefix]:
			_errors.append(path + ".category: invalid category for " + prefix)
		if record.has("slot") != (prefix == "eqp_"):
			_errors.append(path + ".slot: required only for equipment")
		var icon_dir: String = DataSchema.ITEM_ICON_DIR
		if record.get("icon") not in [icon_dir + id + ".png", icon_dir + "_missing.png"]:
			_errors.append(path + ".icon: expected item PNG or shared placeholder")
	if collection == "cameras":
		var low: Variant = record.get("min_height_m")
		var high: Variant = record.get("max_height_m")
		var initial: Variant = record.get("default_height_m")
		if (low is int or low is float) and (high is int or high is float) and (initial is int or initial is float):
			if low > high or initial < low or initial > high:
				_errors.append(path + ": expected min_height_m <= default_height_m <= max_height_m")
		var deadzone: Variant = record.get("look_ahead_mouse_deadzone_m")
		var full_distance: Variant = record.get("look_ahead_mouse_full_distance_m")
		if (deadzone is int or deadzone is float) and (full_distance is int or full_distance is float):
			if deadzone >= full_distance:
				_errors.append(path + ": expected look_ahead_mouse_deadzone_m < look_ahead_mouse_full_distance_m")
	if collection == "weapons":
		var required: Array[String] = ["rpm", "damage", "penetration", "magazine"]
		if record.get("type") is String and record["type"] == "cannon":
			required = ["muzzle_velocity_mps"]
		for field: String in required:
			if not record.has(field):
				_errors.append(path + "." + field + ": required for weapon type")
	if collection == "effect_keys":
		var cap_low: Variant = record.get("cap_min")
		var cap_high: Variant = record.get("cap_max")
		if (cap_low is int or cap_low is float) and (cap_high is int or cap_high is float) and cap_low > cap_high:
			_errors.append(path + ": cap_min exceeds cap_max")
	if collection == "tanks" and record.get("turret") is Dictionary:
		var turret: Dictionary = record["turret"]
		var low: Variant = turret.get("elevation_min")
		var high: Variant = turret.get("elevation_max")
		if (low is int or low is float) and (high is int or high is float) and low > high:
			_errors.append(path + ".turret: elevation_min exceeds elevation_max")


static func _copy_value(value: Variant) -> Variant:
	if value is Dictionary or value is Array:
		return value.duplicate(true)
	return value
