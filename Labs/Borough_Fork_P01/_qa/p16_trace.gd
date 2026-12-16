extends "res://tests/p14_clock.gd"
var last_sections=[]
func on_post():
	var delta=Time.get_ticks_usec()-post
	super.on_post()
	if not recording or not phase_now.ends_with("_drive"):return
	var sections=[]
	for group in g.cover.groups:
		if group.mix>0.:sections.append(str(group.root.name))
	if sections!=last_sections or delta>16500:
		print("TEST ",frames.size()," frame ",delta," pos ",g.tank.position," mix ",sections," ",Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)," ",Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)," ",Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE))
		last_sections=sections
