extends Control

# Orthogonal controls for placement and lens. Pan is in map metres, along the view.
const PROFILE="user://camera_view.cfg"
const DEFAULT=[42.,33.,62.66792334,28.00917671,0.,0.]
const FIELDS=[
	["height","카메라 높이",8.,65.,.5," m"],
	["fov","화각  FOV",16.,68.,.5,"°"],
	["pitch","내려다보는 각도",38.,89.5,.5,"°"],
	["yaw","좌우 회전",-180.,180.,.5,"°"],
	["pan_x","좌우 이동",-8.,8.,.1," m"],
	["pan_y","앞뒤 이동",-8.,8.,.1," m"]]
const AMBER=Color("ffaf53")
const INK=Color("12191e")
const TEXT=Color("f5f6f7")
const MUTED=Color("b8c3cf")
var values=DEFAULT.duplicate()
var saved=DEFAULT.duplicate()
var sliders:Array[HSlider]=[]
var numbers:Array[Label]=[]
var panel:PanelContainer
var launcher:Button
var note:Label
var save_button:Button
var revert_button:Button
var path:=""
var offset:=Vector3(10.,42.,18.8)
var pan:=Vector3.ZERO
var fov:=33.
var last_error:=false

func _style(color:Color,r:int=6,border:Color=Color.TRANSPARENT)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=color
	s.set_corner_radius_all(r)
	s.set_border_width_all(1)
	s.border_color=border
	return s

func _label(row:Control,caption:String,pt:int,color:Color)->Label:
	var l=Label.new()
	l.text=caption
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return l

func _button(row:Control,caption:String,action:Callable,accent:=false)->Button:
	var b=Button.new()
	b.text=caption
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.custom_minimum_size=Vector2(0,39)
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_stylebox_override("normal",_style(AMBER if accent else Color("26323c"),6,AMBER if accent else Color("43505a")))
	b.add_theme_stylebox_override("hover",_style(Color("ffc783") if accent else Color("364854"),6,AMBER))
	b.add_theme_stylebox_override("pressed",_style(Color("e6953f") if accent else Color("4b5862")))
	for state in ["font_color","font_hover_color","font_pressed_color"]:b.add_theme_color_override(state,INK if accent else TEXT)
	b.pressed.connect(action)
	row.add_child(b)
	return b

func _row(stack:VBoxContainer)->HBoxContainer:
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	stack.add_child(row)
	return row

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var face=SystemFont.new()
	face.font_names=PackedStringArray(["Malgun Gothic","맑은 고딕","Noto Sans CJK KR"])
	theme=Theme.new()
	theme.default_font=face
	path=PROFILE
	if get_tree().has_meta("recorded_keys"):
		path="res://_qa/camera_test.cfg" if get_tree().get_meta("camera_test",false) else ""
	if get_parent().get_parent().get("fork_mode")==true and not FileAccess.file_exists(PROFILE):
		path="res://saved_view.cfg"
		_load_settings()
		path=PROFILE
	else:
		_load_settings()
	launcher=_button(self,"C    카메라",toggle)
	launcher.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	launcher.position=Vector2(size.x-152,24)
	launcher.size=Vector2(128,42)
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position=Vector2(size.x-422,24)
	panel.custom_minimum_size=Vector2(398,0)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	var outer=_style(Color("11191ff9"),12,Color("46525c"))
	outer.shadow_size=10
	outer.shadow_color=Color(0,0,0,.32)
	outer.set_content_margin_all(21.)
	panel.add_theme_stylebox_override("panel",outer)
	var stack=VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	panel.add_child(stack)
	var header=_row(stack)
	_label(header,"카메라 설정",23,TEXT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(header,"  닫기  C  ",toggle)
	_label(stack,"시점 프리셋",15,MUTED)
	var choices=_row(stack)
	for pair in [["기본값",DEFAULT],["탑다운",[40.,33.,87.,0.,0.,0.]],["근접",[25.,31.,56.,28.,0.,0.]],["광각",[48.,44.,63.,28.,0.,0.]]]:
		_button(choices,pair[0],apply.bind(pair[1])).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var thumb=Image.new()
	thumb.load_svg_from_string('<svg width="18" height="18" xmlns="http://www.w3.org/2000/svg"><circle cx="9" cy="9" r="8" fill="#ffaf53"/><circle cx="9" cy="9" r="3" fill="#192027"/></svg>')
	var icon=ImageTexture.create_from_image(thumb)
	for i in FIELDS.size():
		var field=FIELDS[i]
		var line=_row(stack)
		_label(line,field[1],17,TEXT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		numbers.append(_label(line,"",17,AMBER))
		var b=HSlider.new()
		b.min_value=field[2]
		b.max_value=field[3]
		b.step=field[4]
		b.custom_minimum_size.y=22
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.add_theme_icon_override("grabber",icon)
		b.add_theme_icon_override("grabber_highlight",icon)
		for key in ["slider","grabber_area","grabber_area_highlight"]:
			var rail=_style(Color("44515e") if key=="slider" else AMBER,3)
			rail.content_margin_top=2
			rail.content_margin_bottom=2
			b.add_theme_stylebox_override(key,rail)
		stack.add_child(b)
		sliders.append(b)
		b.value_changed.connect(_change.bind(i))
	stack.add_child(HSeparator.new())
	note=_label(stack,"",15,MUTED)
	var actions=_row(stack)
	revert_button=_button(actions,"저장값 복원",restore)
	save_button=_button(actions,"저장   Ctrl+S",save,true)
	for b in [revert_button,save_button]:b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	apply(saved)
	panel.hide()

func _load_settings():
	if path.is_empty() or not FileAccess.file_exists(path):return
	var config=ConfigFile.new()
	if config.load(path)!=OK:return
	for i in FIELDS.size():
		var field=FIELDS[i]
		var v=config.get_value("view",field[0],DEFAULT[i])
		if (v is float or v is int) and is_finite(v):
			saved[i]=clampf(v,field[2],field[3])

func _change(v:float,i:int):
	values[i]=v
	_refresh()

func apply(next:Array):
	values=next.duplicate()
	for i in sliders.size():sliders[i].set_value_no_signal(values[i])
	_refresh()

func _refresh():
	var yaw=deg_to_rad(values[3])
	var back=Vector3(sin(yaw),0,cos(yaw))
	offset=Vector3.UP*values[0]+back*((values[0]-.8)/tan(deg_to_rad(values[2])))
	pan=Vector3.UP.cross(back)*values[4]-back*values[5]
	fov=values[1]
	for i in numbers.size():
		numbers[i].text=("%.1f"%values[i])+FIELDS[i][5]
	note.text="변경됨   ·   닫아도 현재 구도를 유지합니다" if values!=saved else "저장한 구도는 다음 실행에도 적용됩니다"
	note.add_theme_color_override("font_color",MUTED)

func save():
	if path.is_empty():return
	var config=ConfigFile.new()
	for i in FIELDS.size():config.set_value("view",FIELDS[i][0],values[i])
	last_error=config.save(path)!=OK
	if not last_error:saved=values.duplicate()
	note.text="설정을 저장하지 못했습니다" if last_error else "저장 완료   ·   다음 실행에도 적용됩니다"
	note.add_theme_color_override("font_color",Color("ff805c") if last_error else Color("90dab6"))

func restore():
	apply(saved)

func toggle():
	panel.visible=not panel.visible
	launcher.visible=not panel.visible
	if not panel.visible:
		for b in sliders:b.release_focus()

func _input(event):
	if not (event is InputEventKey) or not event.pressed or event.echo:return
	if get_tree().has_meta("recorded_keys") and event.device!=61:return
	if event.physical_keycode==KEY_C and not event.ctrl_pressed and not ("capture_side" in OS.get_cmdline_user_args()):
		toggle()
	elif panel.visible and event.physical_keycode==KEY_ESCAPE:
		toggle()
	elif panel.visible and event.ctrl_pressed and event.physical_keycode==KEY_S:
		save()
	else:return
	get_viewport().set_input_as_handled()
