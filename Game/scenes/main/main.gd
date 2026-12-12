extends Node3D

@onready var district: Node3D = $Southwark
@onready var tiger: CharacterBody3D = $Tiger

func _ready() -> void:
	var map: Dictionary = preload("res://data/locations/southwark.json").data
	GameState.start_run(int(map.seed))
	$Daylight.light_energy = map.sun_energy
	$WorldEnvironment.environment.ambient_light_energy = map.sky_energy
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	district.start(tiger,$Camera,Rng.fresh("southwark"))
	$HUD/Readout.bind(tiger)
	$Camera.far = 155.0

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_R:
		if not $CameraTuner.visible and GameState.state()==GameState.State.RUN:
			GameState.end_run(&"abandoned")
			get_tree().reload_current_scene.call_deferred()
