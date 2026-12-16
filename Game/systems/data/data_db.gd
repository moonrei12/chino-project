## DATA-002: DataDB autoload. I/O and lifecycle only; rules live in DataCatalog.
extends Node

signal data_reloaded
signal reload_failed(errors: Array[String])

const DATA_DIRECTORY: String = "res://data"

var _catalog: DataCatalog = DataCatalog.new()
var _observed_sources: Dictionary = {}
var _observed_read_errors: Array[String] = []
var _last_errors: Array[String] = []
var _loaded: bool = false
var _started: bool = false


func _ready() -> void:
	_started = true
	reload()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _started and OS.is_debug_build():
		reload_if_changed()


func is_loaded() -> bool:
	return _loaded


func get_record(id: String) -> Dictionary:
	return _catalog.get_record(id)


func has_record(id: String) -> bool:
	return _catalog.has_record(id)


func get_records(collection: String) -> Array[Dictionary]:
	return _catalog.get_records(collection)


func get_errors() -> Array[String]:
	return _last_errors.duplicate()


## Explicit reload is also available in release builds. Failure preserves the last good data.
func reload() -> bool:
	return _reload_snapshot(_read_sources())


## Returns true only when changed files were successfully applied.
## Compare contents, not timestamps, so rapid/same-size edits are detected.
func reload_if_changed() -> bool:
	var snapshot: Dictionary = _read_sources()
	if snapshot["sources"] == _observed_sources and snapshot["errors"] == _observed_read_errors:
		return false
	return _reload_snapshot(snapshot)


func _reload_snapshot(snapshot: Dictionary) -> bool:
	_observed_sources = snapshot["sources"]
	_observed_read_errors.assign(snapshot["errors"])
	_last_errors = _observed_read_errors.duplicate()
	var candidate := DataCatalog.new()
	if _last_errors.is_empty() and not candidate.load_sources(_observed_sources):
		_last_errors = candidate.get_errors()
	for item: Dictionary in candidate.get_records("items"):
		var icon: String = item["icon"]
		# A stale .import can still resolve in the editor. Exports only ship the imported texture.
		var missing_source: bool = OS.has_feature("editor") and not FileAccess.file_exists(icon)
		if missing_source or not ResourceLoader.exists(icon, "Texture2D"):
			_last_errors.append("items.json.items(%s).icon: missing texture %s" % [item["id"], icon])
	if not _last_errors.is_empty():
		for message: String in _last_errors:
			push_error("DataDB: " + message)
		reload_failed.emit(get_errors())
		return false
	_catalog = candidate
	_loaded = true
	data_reloaded.emit()
	return true


func _read_sources() -> Dictionary:
	var sources: Dictionary = {}
	var errors: Array[String] = []
	var directory := DirAccess.open(DATA_DIRECTORY)
	if directory == null:
		errors.append(DATA_DIRECTORY + ": cannot open data directory")
		return {"sources": sources, "errors": errors}
	var filenames: PackedStringArray = directory.get_files()
	filenames.sort()
	for filename: String in filenames:
		if not filename.ends_with(".json"):
			continue
		var file := FileAccess.open(DATA_DIRECTORY.path_join(filename), FileAccess.READ)
		if file == null:
			errors.append(filename + ": cannot open file (error %d)" % FileAccess.get_open_error())
			continue
		var contents: String = file.get_as_text()
		var error: Error = file.get_error()
		file.close()
		if error != OK and error != ERR_FILE_EOF:
			errors.append(filename + ": cannot read file (error %d)" % error)
		else:
			sources[filename] = contents
	return {"sources": sources, "errors": errors}
