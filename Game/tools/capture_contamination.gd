## Run in a window. Pass an absolute output directory after -- to override the default.
extends Node3D

const DEFAULT_OUTPUT: String = "D:/work space/tank/captures_2026-12-13_vfx001"
const FIXTURE: String = "res://data/fixtures/contamination_capture.json"
const IDLE: PackedScene = preload("res://assets/characters/anim/anim_human_idle.glb")
const SHOTS: Dictionary = {
	"00_clean": "기본 상태", "01_blood": "피", "02_sewage": "구정물",
	"03_mud": "진흙", "04_water_wet": "맑은 물", "05_dust": "먼지",
	"06_mixed_wet": "혼합  ·  젖은 상태", "07_mixed_dried": "혼합  ·  건조 후", "08_washed": "세척 후",
}
const COMPARISONS: Dictionary = {
	"blood": ["00_clean", "01_blood"],
	"mud": ["00_clean", "03_mud"],
	"sewage": ["00_clean", "02_sewage"],
	"dust": ["00_clean", "05_dust"],
	"wet_dry_wash": ["06_mixed_wet", "07_mixed_dried", "08_washed"],
}

@onready var targets: Array[Contaminable] = [$Tiger/Contaminable, $Arthur/Contaminable]
var _fixture: Dictionary
var _output: String = DEFAULT_OUTPUT


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		_output = args[0]
	if not _output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(_output) != OK:
		push_error("Cannot create output directory " + _output)
		get_tree().quit(1)
		return
	_fixture = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	get_window().size = Vector2i(1600, 900)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	$Tiger/HeadlightL.visible = false
	$Tiger/HeadlightR.visible = false
	_pose_crew()
	var close_ups: Dictionary = {}
	for shot: String in SHOTS:
		_apply_shot(shot)
		$Caption.text = shot.left(2) + "   /   " + SHOTS[shot]
		if shot == "08_washed":
			$Caption.text += "  ·  %d초 경과" % int(_fixture["after_wash_seconds"])
		for camera: Camera3D in [$Top, $Close]:
			camera.make_current()
			for frame: int in 5:
				await RenderingServer.frame_post_draw
			var image: Image = get_viewport().get_texture().get_image()
			var file: String = _output.path_join(shot + "_" + String(camera.name).to_lower() + ".png")
			if image.get_size() != Vector2i(1600, 900) or image.save_png(file) != OK:
				push_error("Capture failed " + file)
				get_tree().quit(1)
				return
			print("Saved ", file)
			if camera == $Close:
				close_ups[shot] = image
	for group: String in COMPARISONS:
		var path: String = _output.path_join("compare_" + group + ".jpg")
		if _save_comparison(path, COMPARISONS[group], close_ups) != OK:
			push_error("Comparison failed " + path)
			get_tree().quit(1)
			return
		print("Saved ", path)
	get_tree().quit()


# The Korean caption is already part of each frame. Stack the exact PNG pixels at full resolution.
func _save_comparison(path: String, shots: Array, close_ups: Dictionary) -> Error:
	var first: Image = close_ups[shots[0]]
	var size: Vector2i = first.get_size()
	var sheet := Image.create_empty(size.x, size.y * shots.size(), false, first.get_format())
	for i: int in shots.size():
		sheet.blit_rect(close_ups[shots[i]], Rect2i(Vector2i.ZERO, size), Vector2i(0, i * size.y))
	return sheet.save_jpg(path, 0.85)


func _pose_crew() -> void:
	var source: Node = IDLE.instantiate()
	var src: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	var library := AnimationLibrary.new()
	library.add_animation("idle", src.get_animation(src.get_animation_list()[0]))
	var player := AnimationPlayer.new()
	$Arthur/Model.add_child(player)
	player.add_animation_library("", library)
	player.play("idle")
	player.seek(0.0, true)
	player.pause()
	source.free()


func _apply_shot(shot: String) -> void:
	for target: Contaminable in targets:
		# Wet, dried and washed are successive operations on exactly the same spots.
		if shot == "07_mixed_dried":
			target.state.advance(_fixture["dry_seconds"])
			continue
		if shot == "08_washed":
			Events.emit_event(&"washed", {"target_id": target.target_id, "amount": _fixture["wash_amount"]})
			target.state.advance(_fixture["after_wash_seconds"])
			continue
		target.state.clear()
		if shot == "00_clean":
			continue
		var kind: String = shot.get_slice("_", 1)
		if kind == "mixed":
			for layer: String in _fixture["mixed"]:
				_apply_layer(target.target_id, layer, _fixture["mixed"][layer])
		if kind in ["blood", "mixed"]:
			for spot: Array in _fixture["blood"][target.target_id]:
				_apply_layer(target.target_id, "blood", {
					"local_pos": Vector3(spot[0], spot[1], spot[2]), "radius": spot[3], "amount": spot[4]})
		else:
			_apply_layer(target.target_id, kind, _fixture[kind])


func _apply_layer(target_id: String, kind: String, options: Dictionary) -> void:
	var payload: Dictionary = {"target_id": target_id, "kind": kind}
	payload.merge(options)
	Events.emit_event(&"contaminated", payload)
