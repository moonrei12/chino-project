extends TestCase

const DB := preload("res://systems/data/data_db.gd")
const ICON_ONLY := ["med_bandage", "med_tourniquet", "med_antibiotic", "med_sedative", "med_firstaid"]


func _assert_icon(path: String) -> void:
	assert_true(ResourceLoader.exists(path, "Texture2D"), path)
	var texture := load(path) as Texture2D
	assert_true(texture != null, path)
	if texture == null:
		return
	assert_eq(texture.get_size(), Vector2(256, 256), path)
	# Headless rendering can report false for Texture2D.has_alpha(). Inspect the pixels.
	var image: Image = texture.get_image()
	assert_true(image != null, path)
	if image != null:
		assert_ne(image.detect_alpha(), Image.ALPHA_NONE, path)
		assert_true(image.has_mipmaps(), path)


func test_items_json_and_imported_icons() -> void:
	var db := DB.new()
	assert_true(db.reload(), str(db.get_errors()))
	var items: Array[Dictionary] = db.get_records("items")
	assert_eq(items.size(), 76)
	for item: Dictionary in items:
		var path: String = DataSchema.ITEM_ICON_DIR + item["id"] + ".png"
		assert_eq(item["icon"], path, item["id"])
		_assert_icon(item["icon"])
	for id: String in ICON_ONLY:
		assert_true(not db.has_record(id), id)
		_assert_icon(DataSchema.ITEM_ICON_DIR + id + ".png")
	assert_true(not db.has_record("eqp_camera"))
	db.free()


func test_item_classification_and_confirmed_values() -> void:
	var db := DB.new()
	assert_true(db.reload(), str(db.get_errors()))
	for id: String in ["tank_shell_he", "tank_mg_ammo", "tank_fuel_can", "tank_spare_parts"]:
		assert_eq(db.get_record(id).get("category"), "tank_supply", id)
	assert_eq(db.get_record("eqp_bandolier").get("slot"), "accessory")
	assert_eq(db.get_record("eqp_hip_bag").get("slot"), "back")
	assert_eq(db.get_record("food_canned").get("stack"), 3)
	assert_eq(db.get_record("food_canned").get("weight_kg"), 0.4)
	for id: String in ["food_cup_noodle", "med_unknown", "spc_junk"]:
		var item: Dictionary = db.get_record(id)
		assert_true(not item.is_empty() and not item.has("stack") and not item.has("weight_kg"), id)
	db.free()


func test_invalid_item_rows_are_rejected() -> void:
	var db := DB.new()
	var sources: Dictionary = db._read_sources()["sources"]
	db.free()
	var doc: Dictionary = JSON.parse_string(sources["items.json"])
	var row: Dictionary = {"id": "eqp_helmet", "name": "헬멧", "category": "equipment",
		"icon": DataSchema.ITEM_ICON_DIR + "eqp_helmet.png", "slot": "head"}
	for invalid: Array in [
		["id", "other_helmet"], ["category", "food"], ["slot", "unknown"], ["slot", null],
		["stack", 1.5], ["weight_kg", 0], ["icon", DataSchema.ITEM_ICON_DIR + "food_canned.png"],
	]:
		var changed: Dictionary = row.duplicate()
		var field: String = invalid[0]
		if invalid[1] == null:
			changed.erase(field)
		else:
			changed[field] = invalid[1]
		doc["items"] = [changed]
		sources["items.json"] = JSON.stringify(doc)
		var catalog := DataCatalog.new()
		assert_true(not catalog.load_sources(sources), str(invalid))
		assert_true("\n".join(catalog.get_errors()).contains("." + field + ":"), str(catalog.get_errors()))


func test_missing_icon_preserves_last_good_catalog() -> void:
	var db := DB.new()
	assert_true(db.reload(), str(db.get_errors()))
	var snapshot: Dictionary = db._read_sources()
	var doc: Dictionary = JSON.parse_string(snapshot["sources"]["items.json"])
	var missing: String = DataSchema.ITEM_ICON_DIR + "food_missing_test.png"
	doc["items"] = [{"id": "food_missing_test", "name": "테스트", "category": "food", "icon": missing}]
	snapshot["sources"]["items.json"] = JSON.stringify(doc)
	# This invalid snapshot intentionally emits a DataDB error without changing any files.
	assert_true(not db._reload_snapshot(snapshot))
	assert_true("\n".join(db.get_errors()).contains("missing texture " + missing))
	assert_true(db.has_record("food_canned") and not db.has_record("food_missing_test"))
	db.free()
