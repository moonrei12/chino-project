extends "res://scripts/fork.gd"

# Borough is the only owner of the map, camera, vehicle physics and weapons.
var infantry
var camera_from:Transform3D
var camera_mix=1.
var previous_lead=-1
var exit_message=""

func begin_blend():
	camera_from=camera.global_transform
	camera_mix=0.

class SquadCoax:
	extends "res://scripts/coax.gd"
	func step(g,dt:float,enabled:bool):
		var before=shots
		super.step(g,dt,enabled)
		if shots!=before:g.infantry.coax_fire()

# Keep the native boarding capsule and HUD binding, without running the old solo player.
class FootLink:
	extends RefCounted
	var crew=preload("res://scripts/chloe.gd").new()
	var aiming=false
	var hit_timer=0.
	func reset_input():pass
	func mount_change():pass
	func update(_dt):pass

func _make_foot()->void:
	super._make_foot()
	officer.reticle.free()
	officer.avatar.free()
	officer=FootLink.new()
	walker=foot
	movement=null

func _ready():
	flights.set_script(preload("res://squad/flight.gd"))
	# The base controller allocates these before setup. Release the unattached nodes.
	coax.sound.free()
	coax.visual_port.free()
	coax.trails.free()
	coax=SquadCoax.new()
	super._ready()
	infantry=preload("res://squad/squad.gd").new()
	infantry.name="SouthwarkSquad"
	add_child(infantry)
	get_window().title="Borough   /   London • Squad"
	print("SQUAD READY ",infantry.squad.size(),"   contacts ",infantry.swarm.units.size())
	if "tuning_check" in OS.get_cmdline_user_args():
		var tuning=preload("res://squad/tuning_check.gd").new()
		add_child(tuning)
		tuning.run.call_deferred(self)
	if "sightline_check" in OS.get_cmdline_user_args():
		var probe=preload("res://squad/sightline_check.gd").new()
		add_child(probe)
		probe.run.call_deferred(self)
	if "focus_check" in OS.get_cmdline_user_args():
		var focus_test=preload("res://squad/focus_check.gd").new()
		add_child(focus_test)
		focus_test.run.call_deferred(self)
	if "optics_check" in OS.get_cmdline_user_args():
		var optics=preload("res://squad/optics_check.gd").new()
		add_child(optics)
		optics.run.call_deferred(self)
	if "field_check" in OS.get_cmdline_user_args():
		var probe=preload("res://squad/field_check.gd").new()
		add_child(probe)
		probe.run.call_deferred(self)
	if "verify_crew" in OS.get_cmdline_user_args():
		var check=preload("res://squad/verify.gd").new()
		add_child(check)
		check.run.call_deferred(self)

func _unhandled_input(event:InputEvent)->void:
	if not infantry:return
	if infantry.inventory or infantry.ui.crowd_panel.opened or infantry.ui.help_open or infantry.lost:
		infantry._unhandled_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_Z:return # Do not create the separate benchmark crowd.
		if event.keycode in [KEY_N,KEY_M,KEY_F11] and not view_panel.panel.visible:
			super._unhandled_input(event)
			return
		if not on_foot and event.keycode in [KEY_E,KEY_F]:
			if not view_panel.panel.visible:pending_mount=true
			return
		if event.keycode in [KEY_TAB,KEY_I] and not view_panel.panel.visible:
			coax.cancel()
			pending_fire=false
			infantry._unhandled_input(event)
			return
	if on_foot:
		infantry._unhandled_input(event)
	else:
		super._unhandled_input(event)

func _held(code:Key)->bool:
	if infantry and (infantry.inventory or infantry.ui.crowd_panel.opened or infantry.ui.help_open):return false
	return super._held(code)

func _mount()->void:
	infantry.sync_tank()
	exit_message=""
	if on_foot:
		if not infantry.can_board():return
		super._mount()
		if not on_foot:infantry.board()
	else:
		if absf(speed)>.55:
			exit_message="SPACE   BRAKE TO DISEMBARK"
			return
		if infantry.events.vacancy(infantry)>=0:
			exit_message="FOUR CREW REQUIRED"
			return
		super._mount()
		if not on_foot:return
		if not infantry.disembark(foot.position):
			foot.hide()
			foot.position=Vector3(0,-100,0)
			on_foot=false
			return
	coax.cancel()
	pending_fire=false
	surface_hits.cancel()
	view_panel.set_process_input(not on_foot)
	begin_blend()
	previous_lead=infantry.lead

func _process(dt:float)->void:
	super._process(dt)
	if not on_foot and not diagnostic:
		population.text="WASD   DRIVE     SPACE   BRAKE     E / F   EXIT     TAB   GEAR     F6   CROWD     C   CAMERA     N   LIGHT"
		if board_time>0.:population.text=exit_message if exit_message!="" else board_note

func _physics_process(dt:float)->void:
	if infantry and on_foot and previous_lead!=infantry.lead:
		previous_lead=infantry.lead
		begin_blend()
	super._physics_process(dt)
	if not infantry or pending_reset or not is_inside_tree():return
	infantry.sync_tank()
	if not infantry.lost and not infantry.events.opened and not life.disabled:
		infantry.step_game(dt)
	var overlay=infantry.inventory or infantry.ui.crowd_panel.opened or infantry.ui.help_open or infantry.lost
	hud.get_parent().visible=not on_foot and not overlay
	view_panel.set_process_input(not on_foot and not overlay)
	if on_foot:
		var p=infantry.active().p
		foot.position=Vector3(p.x,0.,p.y)
		_update_camera(1.)
	if camera_mix<1.:
		camera_mix=minf(1.,camera_mix+dt/.30)
		camera.global_transform=camera_from.interpolate_with(camera.global_transform,smoothstep(0.,1.,camera_mix))

func _fire(aim:Dictionary={})->void:
	var n=shots.size()
	super._fire(aim)
	if infantry and shots.size()>n:infantry.swarm.noise(infantry.tank_pos,100.,false)
