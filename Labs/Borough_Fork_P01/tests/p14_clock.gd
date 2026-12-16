extends "res://tests/p13_drive.gd"

var buf=[]
var pre=0
var post=0
var first_phys=0
var tick_count=0
var start_process=0
var has_game=false
var phase_now=""

func _initialize():
	physics_frame.connect(on_tick)
	process_frame.connect(on_frame)
	RenderingServer.frame_pre_draw.connect(on_pre)
	RenderingServer.frame_post_draw.connect(on_post)
	super._initialize()

func on_tick():
	if first_phys==0:first_phys=Time.get_ticks_usec()
	tick_count+=1

func on_frame():
	start_process=Time.get_ticks_usec()

func on_pre():
	pre=Time.get_ticks_usec()

func on_post():
	var now=Time.get_ticks_usec()
	if recording and post>0 and start_process>=post and pre>=start_process:
		var st=first_phys if first_phys>post else start_process
		var rid=root.get_viewport_rid()
		buf.append([now, (now-post)*.001,(st-post)*.001,(start_process-st)*.001,(pre-start_process)*.001,(now-pre)*.001,tick_count,RenderingServer.viewport_get_measured_render_time_gpu(rid),RenderingServer.viewport_get_measured_render_time_cpu(rid),int(root.has_focus()),int(root.visible),DisplayServer.window_get_mode(),root.size.x,root.size.y,Engine.max_fps,DisplayServer.window_get_vsync_mode()])
	post=now
	first_phys=0
	tick_count=0

func begin(label):
	buf.clear()
	phase_now=label
	print("START ",label," ",OS.is_debug_build()," ",root.size," ",root.has_focus()," ",root.visible," ",DisplayServer.window_get_mode()," ",OS.low_processor_usage_mode)
	super.begin(label)

func finish():
	super.finish()
	var file=FileAccess.open(out+phase_now+".timing",FileAccess.WRITE)
	file.store_line("time_us,wall,gap,physics_span,idle_span,draw_span,ticks,gpu,cpu,focus,visible,mode,w,h,cap,vsync")
	for row in buf:file.store_csv_line(PackedStringArray(row))
	file.close()
