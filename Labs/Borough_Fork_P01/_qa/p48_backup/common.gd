extends Resource
# Shared game settings. Scene-local for isolated runs and Inspector changes.
const HARD=1
const WALL=2
const TANK=4
const GATE=8
const FOOT=16
const WORLD=HARD|WALL
const DRIVE=WORLD|GATE

@export_group("Outer walls")
@export_range(4.,10.,.1) var facade_full_speed=8.5

@export_group("Hull contact")
@export_range(20000.,100000.,500.) var mass_kg:float=preload("res://scripts/inertia.gd").BASE_KG
@export var hull_size=Vector3(3.65,1.35,5.95)
@export var hull_center_y=.85
@export_range(0.,1.5,.01) var wheel_travel_gain=1.5
@export_range(0.,2.,.01) var crowd_speed_gate=.5
@export_range(0.,.5,.005) var moving_margin=.025
@export var resting_margin=Vector2(.275,.265)
@export_range(0.,1.,.01) var sweep_radius=.42
@export_range(0.,2.,.01) var sweep_min_speed=.55

@export_group("Track grade")
@export_range(50000.,450000.,1000.) var brake_force=260000.
@export_range(100000.,2000000.,10000.) var brake_rate=780000.
@export_range(.1,.9,.01) var concrete_grip=.50
@export_range(10000.,190000.,1000.) var lift_off_force=124000.
@export_range(.1,.9,.01) var asphalt_grip=.50
@export_range(.1,.9,.01) var paving_grip=.52
@export_range(.05,.8,.01) var wet_grip=.44
@export_range(.05,.85,.01) var wet_concrete_grip=.48
@export_range(.5,1.,.01) var slide_ratio=.85
@export_range(.8,1.8,.05) var balance_height=1.34
@export_range(.08,.28,.01) var contact_travel=.17
@export_range(.25,.65,.01) var underbody=.41
@export_range(.10,1.,.01) var track_grip=.60
@export_range(100000.,420000.,1000.) var climb_force=270000.

@export_group("Visual effects")
@export_range(0.,2.,.05) var brightness=1.
@export_range(0.,2.,.05) var daylight_gain=1.
@export_range(0.,2.,.05) var night_gain=1.
@export_subgroup("Flash")
@export_range(0.,12.,.05) var flash_energy=3.5
@export_range(.02,.5,.005) var flash_seconds=.1
@export_range(.1,30.,.1) var flash_range=12.
@export_color_no_alpha var flash_color=Color("ffdfbc")
@export_subgroup("Impact")
@export_range(0.,32.,.05) var impact_energy=14.
@export_range(.02,1.,.005) var impact_seconds=.23
@export_range(.1,30.,.1) var impact_range=14.
@export_color_no_alpha var impact_color=Color("ffac55")
@export_range(0.,2.,.05) var flame_gain=1.
@export_range(0.,2.,.05) var overlay_gain=1.

func gain(night:bool)->float:
	return brightness*(night_gain if night else daylight_gain)

func half_size()->Vector2:
	return Vector2(hull_size.x,hull_size.z)*.5

func moving_extent()->Vector2:
	return half_size()+Vector2.ONE*moving_margin

func resting_extent()->Vector2:
	return half_size()+resting_margin

func flash_at(remaining:float,night:bool)->float:
	return gain(night)*flash_energy*clampf(remaining/maxf(.001,flash_seconds),0.,1.)

func impact_at(elapsed:float,night:bool)->float:
	var t=clampf(1.-elapsed/maxf(.001,impact_seconds),0.,1.)
	return gain(night)*impact_energy*t*t


@export_group("Damage")
@export_range(1.,500.) var hull_hp=100.
@export_range(0.,50.) var impact_damage=18.
@export_range(0.,.3,.005) var self_damage=.075
@export_range(0.,20.,.5) var fire_dps=5.
@export_range(1.,300.) var tree_hp=135.
@export_range(1.,300.) var lamp_hp=105.
@export_range(1.,300.) var fence_hp=65.

@export_group("Transient lighting")
@export_range(2,12) var light_slots:int=6
@export var flash_shadows=true
@export_range(0.,.8,.01) var flash_clearance=.34


@export_group("Prop fire")
@export_range(1,96) var prop_fire_limit:int=32
@export_range(1,24) var prop_flames:int=12
@export_range(0,4) var prop_lights:int=2
@export var prop_spread=true


@export_group("Concrete")
@export_range(100.,5000.,50.) var divider_mass=4000.
@export_range(100.,5000.,50.) var street_divider_mass=2900.
@export_range(.2,1.,.01) var divider_static=.84
@export_range(1.,100.,1.) var divider_crack_kj=13.
@export_range(20.,300.,1.) var divider_break_kj=125.
@export_range(.15,1.,.05) var divider_friction=.70
@export_range(24,96,4) var rubble_limit:int=60
@export_range(500.,3000.,50.) var rubble_density=2100.
@export_range(1.,12.,.1) var rubble_kick=7.8
