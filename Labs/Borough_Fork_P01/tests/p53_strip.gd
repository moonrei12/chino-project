extends SceneTree

class Strip extends Node3D:
	var fork_mode:=true
	var common=preload("res://common.tres")

func _initialize():
	call_deferred("run")

func run():
	var scene=Strip.new()
	root.add_child(scene)
	var b=preload("res://scripts/balance.gd").new()
	var patch=Rect2(-3.,-2.,6.,4.)
	var normal="res://assets/southwark/asphalt_normal.png"
	b.paint_strip(scene,patch)
	var ok=scene.get_child_count()==0 and b.patches.size()==1 and not ResourceLoader.has_cached(normal)
	print("Borough skips separate normal ",ok)
	scene.fork_mode=false
	b.course=27
	b.paint_strip(scene,patch)
	var material=scene.get_child(0).material_override
	var valid=material.normal_enabled and material.normal_texture!=null and material.normal_texture.resource_path==normal
	print("Wet test strip still uses original normal ",valid)
	scene.free()
	quit(0 if ok and valid else 1)
