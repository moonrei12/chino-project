extends Control
var vehicle: RigidBody3D
var face := SystemFont.new()
var small := SystemFont.new()
var speed := 0
var street := ""
var mode := ""
var paused := false

func bind(body: RigidBody3D) -> void:
	vehicle = body
	face.font_names = PackedStringArray(["Bahnschrift","Arial"])
	face.font_weight = 700
	small.font_names = PackedStringArray(["Bahnschrift","Arial"])
	small.font_weight = 500
	process_mode = Node.PROCESS_MODE_ALWAYS
	queue_redraw()

func _process(_delta: float) -> void:
	if not is_instance_valid(vehicle):return
	var pos := vehicle.global_position
	var next := "BLACKFRIARS RD" if absf(pos.x)<11. else ("THE CUT" if pos.x<0 else "UNION ST")
	if absf(pos.x)>39. or absf(pos.z)>40.:next="SOUTHWARK"
	var kmh := roundi(Vector2(vehicle.linear_velocity.x,vehicle.linear_velocity.z).length()*3.6)
	var current := "TANK" if InputRouter.mode()==InputMode.Mode.TANK else "SQUAD  /  TAB"
	if speed!=kmh or next!=street or paused!=get_tree().paused or current!=mode:
		street=next
		speed=kmh
		paused=get_tree().paused
		mode=current
		queue_redraw()

func _print_at(font: Font,at: Vector2,txt: String,px: int,col: Color) -> void:
	draw_string_outline(font,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(0,0,0,.54))
	draw_string(font,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _draw() -> void:
	var ivory := Color("f3f2e9")
	var amber := Color("ffc263")
	var margin := 27.
	draw_rect(Rect2(margin,margin,4,44),Color("f0963a"))
	_print_at(face,Vector2(43,42),"OUTBREAK   /   DAY  01",15,amber)
	_print_at(face,Vector2(43,68),"LONDON   •   SE1",23,ivory)
	_print_at(small,Vector2(28,size.y-31),street,15,ivory)
	_print_at(face,Vector2(size.x-135,size.y-29),"%02d"%speed,34,ivory)
	_print_at(small,Vector2(size.x-85,size.y-30),"KM/H",14,ivory)
	draw_rect(Rect2(size.x-135,size.y-20,103,3),Color(0,0,0,.55))
	draw_rect(Rect2(size.x-135,size.y-20,103*clampf(speed/46.,0,1),3),amber)
	if paused or mode!="TANK":
		_print_at(face,Vector2(size.x*.5-53,51),"PAUSED" if paused else mode,20,amber)
