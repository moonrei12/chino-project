extends TestCase


func _sources() -> Dictionary:
	var sources: Dictionary = {}
	for table: String in DataSchema.VERSIONS:
		sources[table + ".json"] = FileAccess.get_file_as_string("res://data/" + table + ".json")
	return sources


func test_schema_display_ranges() -> void:
	var sources: Dictionary = _sources()
	var document: Dictionary = JSON.parse_string(sources["camera.json"])
	var record: Dictionary = document["cameras"][0]
	assert_eq(CameraTunerModel.FIELDS.size(), 15)
	for field: String in CameraTunerModel.FIELDS:
		var bounds: Dictionary = CameraTunerModel.display_range(field, record[field])
		var type: String = DataSchema.record_shape("cameras")[field]
		match type:
			"positive", "nonnegative":
				assert_eq(bounds["min"], CameraTunerModel.OPEN_BOUND_MARGIN if type == "positive" else 0.0)
				assert_eq(bounds["max"], maxf(record[field] * 4.0, 1.0))
				assert_true(bounds["allow_greater"])
			"camera_pitch":
				assert_true(bounds["min"] > 0.0 and bounds["min"] < 0.01)
				assert_true(bounds["max"] < 90.0 and bounds["max"] > 89.99)
				assert_true(not bounds["allow_greater"])
			"camera_fov":
				assert_eq(bounds["min"], 1.0)
				assert_eq(bounds["max"], 179.0)
			"ratio":
				assert_eq(bounds["min"], 0.0)
				assert_eq(bounds["max"], 1.0)
			"number":
				assert_eq(bounds["min"], -180.0)
				assert_eq(bounds["max"], 180.0)
		# Every displayed endpoint obeys the actual schema type.
		var errors: Array[String] = []
		DataSchema.validate(bounds["min"], type, field, {}, errors)
		DataSchema.validate(bounds["max"], type, field, {}, errors)
		assert_eq(errors, [])
	assert_eq(CameraTunerModel.display_range("shake_max_offset_m", 0.0)["max"], 1.0)


func test_updates_preserve_other_fields_records_and_meta() -> void:
	var document: Dictionary = JSON.parse_string(_sources()["camera.json"])
	var other: Dictionary = document["cameras"][0].duplicate(true)
	other["id"] = "camera_other"
	document["cameras"].push_front(other)
	document["cameras"][1]["_note"] = "keep annotation"
	var original: Dictionary = document.duplicate(true)
	var updated: Dictionary = CameraTunerModel.update_document(document, {"fov_deg": 60.0, "id": "camera_bad", "zoom_step_m": 999.0})
	assert_eq(document, original, "input is not mutated")
	assert_eq(updated["_meta"], document["_meta"])
	assert_eq(updated["cameras"][0], other)
	assert_eq(updated["cameras"][1]["fov_deg"], 60.0)
	updated["cameras"][1]["fov_deg"] = document["cameras"][1]["fov_deg"]
	assert_eq(updated, document, "only selected camera tuning fields change")


func test_values_round_trip() -> void:
	var record: Dictionary = JSON.parse_string(_sources()["camera.json"])["cameras"][0]
	var values: Dictionary = CameraTunerModel.values_from_record(record)
	assert_eq(values.size(), 15)
	assert_eq(CameraTunerModel.record_from_values(record, values), record)
	values["pitch_deg"] = 50.0
	assert_ne(record["pitch_deg"], values["pitch_deg"], "values are independent")


func test_serialization_preserves_order_and_precision() -> void:
	var document: Dictionary = JSON.parse_string(_sources()["camera.json"])
	document["cameras"][0]["follow_speed"] = 1.23456789012345
	var serialized: String = CameraTunerModel.serialize(document)
	assert_true(serialized.contains("\n\t\"_meta\": {\n\t\t\"table\""))
	assert_true(serialized.find('"default_height_m"') < serialized.find('"min_height_m"'))
	assert_true(not serialized.contains("\n  "))
	assert_eq(JSON.parse_string(serialized), document)


func test_constraints_refuse_writable_text() -> void:
	for invalid: Dictionary in [{"min_height_m": 99.0}, {"look_ahead_mouse_deadzone_m": 20.0}, {"pitch_deg": 90.0}, {"fire_shake_strength": 1.1}]:
		var prepared: Dictionary = CameraTunerModel.prepare_save(_sources(), invalid)
		assert_true(not prepared["errors"].is_empty(), str(invalid))
		assert_true(not prepared.has("text"), "invalid data cannot be written")


func test_valid_save_and_all_sources_validation() -> void:
	var sources: Dictionary = _sources()
	var prepared: Dictionary = CameraTunerModel.prepare_save(sources, {"fov_deg": 62.0, "follow_speed": 1000.0})
	assert_eq(prepared["errors"], [])
	assert_eq(prepared["record"]["fov_deg"], 62.0)
	assert_eq(prepared["record"]["follow_speed"], 1000.0, "slider limit is not a data limit")
	sources["weapons.json"] = "{}"
	prepared = CameraTunerModel.prepare_save(sources, {"fov_deg": 62.0})
	assert_true(not prepared["errors"].is_empty())
	assert_true(not prepared.has("text"), "other files must validate too")


func test_reconcile_heights_keeps_order_and_edited_value() -> void:
	var base: Dictionary = {"min_height_m": 8.0, "default_height_m": 24.0, "max_height_m": 34.0, "fov_deg": 50.0}
	var raised: Dictionary = base.duplicate()
	raised["default_height_m"] = 40.0
	raised = CameraTunerModel.reconcile_heights(raised, "default_height_m")
	assert_eq([raised["min_height_m"], raised["default_height_m"], raised["max_height_m"]], [8.0, 40.0, 40.0])
	var low_floor: Dictionary = base.duplicate()
	low_floor["min_height_m"] = 30.0
	low_floor = CameraTunerModel.reconcile_heights(low_floor, "min_height_m")
	assert_eq([low_floor["min_height_m"], low_floor["default_height_m"], low_floor["max_height_m"]], [30.0, 30.0, 34.0])
	var low_ceiling: Dictionary = base.duplicate()
	low_ceiling["max_height_m"] = 5.0
	low_ceiling = CameraTunerModel.reconcile_heights(low_ceiling, "max_height_m")
	assert_eq([low_ceiling["min_height_m"], low_ceiling["default_height_m"], low_ceiling["max_height_m"]], [5.0, 5.0, 5.0])
	assert_eq(low_ceiling["fov_deg"], 50.0)
	var prepared: Dictionary = CameraTunerModel.prepare_save(_sources(), raised)
	assert_eq(prepared["errors"], [], "reconciled heights save")
