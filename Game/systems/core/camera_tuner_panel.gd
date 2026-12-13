## CORE-010: 파일 I/O와 GUI 어댑터. 편집/검증 규칙은 CameraTunerModel에 둔다.
extends CanvasLayer

@export var camera: Camera3D
@export var save_path: String = "res://data/camera.json"

var _defaults: Dictionary
var _values: Dictionary
var _sources: Dictionary
var _sliders: Dictionary = {}
var _numbers: Dictionary = {}
var _panel: PanelContainer
var _status: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_defaults = DataDB.get_record(CameraTunerModel.RECORD_ID)
	_values = CameraTunerModel.values_from_record(_defaults)
	_sources = _read_sources()
	_build_panel()
	InputRouter.register_mouse_region(_panel)
	hide()


func _exit_tree() -> void:
	InputRouter.unregister_mouse_region(_panel)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_camera_panel") and not event.is_echo():
		visible = not visible
		get_viewport().set_input_as_handled()


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -380.0
	_panel.mouse_force_pass_scroll_events = false
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	_panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_force_pass_scroll_events = false
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var title := Label.new()
	title.text = "카메라 조정 · F2 닫기"
	column.add_child(title)
	for field: String in CameraTunerModel.FIELDS:
		var label := Label.new()
		label.text = CameraTunerModel.FIELDS[field]
		column.add_child(label)
		var row := HBoxContainer.new()
		column.add_child(row)
		var bounds: Dictionary = CameraTunerModel.display_range(field, _defaults[field])
		var slider := HSlider.new()
		slider.name = field
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.focus_mode = Control.FOCUS_NONE
		var number := SpinBox.new()
		number.custom_minimum_size.x = 120.0
		for widget: Range in [slider, number]:
			widget.min_value = bounds["min"]
			widget.max_value = bounds["max"]
			widget.step = bounds["step"]
			widget.value = _values[field]
			widget.mouse_force_pass_scroll_events = false
			row.add_child(widget)
		number.allow_greater = bounds["allow_greater"]
		number.allow_lesser = bounds["allow_lesser"]
		number.set_value_no_signal(_values[field])
		_sliders[field] = slider
		_numbers[field] = number
		slider.value_changed.connect(_on_value_changed.bind(field))
		number.value_changed.connect(_on_value_changed.bind(field))
	_add_button(column, "흔들림 테스트", "ShakeTest", func() -> void: camera.shake(1.0))
	_add_button(column, "camera.json에 저장", "Save", save_config)
	_add_button(column, "되돌리기", "Revert", revert_config)
	_add_button(column, "기본값", "Defaults", restore_defaults)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)


func _add_button(parent: Control, text: String, node_name: String, callback: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_force_pass_scroll_events = false
	button.pressed.connect(callback)
	parent.add_child(button)


func _on_value_changed(value: float, field: String) -> void:
	_values[field] = value
	_values = CameraTunerModel.reconcile_heights(_values, field)
	_sync_controls()
	_preview(field == "default_height_m")


func _sync_controls() -> void:
	for field: String in CameraTunerModel.FIELDS:
		# 숫자 칸이나 높이 자동 맞춤으로 슬라이더 범위를 넘으면 범위를 넓혀 값이 잘리지 않게 한다.
		if _values[field] > _sliders[field].max_value:
			_sliders[field].max_value = _values[field]
		_sliders[field].set_value_no_signal(_values[field])
		_numbers[field].set_value_no_signal(_values[field])


func _preview(reset_height: bool = true) -> bool:
	var prepared: Dictionary = CameraTunerModel.prepare_save(_sources, _values, false)
	if not prepared["errors"].is_empty():
		_show_status("미리보기 멈춤(값 오류): " + "\n".join(prepared["errors"]), true)
		return false
	camera.apply_config(prepared["record"], reset_height)
	_show_status("미리보기 적용됨 · 저장 전", false)
	return true


func restore_defaults() -> void:
	_values = CameraTunerModel.values_from_record(_defaults)
	_sync_controls()
	_preview()


func revert_config() -> bool:
	_sources = _read_sources()
	var catalog := DataCatalog.new()
	if not catalog.load_sources(_sources) or not catalog.has_record(CameraTunerModel.RECORD_ID):
		_show_status("파일 복구 실패: " + "\n".join(catalog.get_errors()), true)
		return false
	_values = CameraTunerModel.values_from_record(catalog.get_record(CameraTunerModel.RECORD_ID))
	_sync_controls()
	return _preview()


## 저장 경로를 주입하면 기존 파일을 기준으로 편집하며, 새 경로는 원본 문서로 시작한다.
func _read_sources() -> Dictionary:
	var sources: Dictionary = {}
	for filename: String in DirAccess.get_files_at(DataDB.DATA_DIRECTORY):
		if filename.ends_with(".json"):
			var path: String = DataDB.DATA_DIRECTORY.path_join(filename)
			if filename == "camera.json" and FileAccess.file_exists(save_path):
				path = save_path
			var file := FileAccess.open(path, FileAccess.READ)
			if file != null:
				sources[filename] = file.get_as_text()
	return sources


func save_config() -> bool:
	# Re-read at save time to preserve unrelated external edits and validate all current files.
	_sources = _read_sources()
	var prepared: Dictionary = CameraTunerModel.prepare_save(_sources, _values)
	if not prepared["errors"].is_empty():
		_show_status("저장 거부: " + "\n".join(prepared["errors"]), true)
		return false
	var existed: bool = FileAccess.file_exists(save_path)
	var original: PackedByteArray = FileAccess.get_file_as_bytes(save_path) if existed else PackedByteArray()
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		_show_status("파일 쓰기 실패: %s (%d)" % [save_path, FileAccess.get_open_error()], true)
		return false
	file.store_string(prepared["text"])
	file.flush()
	var error: Error = file.get_error()
	file.close()
	if error != OK or not DataDB.reload():
		# A reload failure (e.g. another file changed concurrently) restores the original bytes.
		if existed:
			var rollback := FileAccess.open(save_path, FileAccess.WRITE)
			if rollback != null:
				rollback.store_buffer(original)
				rollback.close()
		else:
			DirAccess.remove_absolute(save_path)
		_show_status("저장 실패: 쓰기/리로드 오류. " + "\n".join(DataDB.get_errors()), true)
		return false
	_sources["camera.json"] = prepared["text"]
	camera.apply_config(prepared["record"])
	_show_status("저장 완료: " + save_path, false)
	return true


func _show_status(message: String, failed: bool) -> void:
	_status.text = message
	_status.add_theme_color_override("font_color", Color.RED if failed else Color.LIGHT_GREEN)
