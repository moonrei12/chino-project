extends Control
var mode=-1
var active=false
func set_state(k,lit):
	if mode==k and active==lit:return
	mode=k
	active=lit
	queue_redraw()
func _draw():
	var col=Color("ffc776") if active else Color("f5ead2")
	var gap=10. if active else 6.
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var a=dir*gap
		var b=dir*(gap+(7. if mode==1 else 4.))
		draw_line(a,b,Color("15191fd0"),4.,true)
		draw_line(a,b,col,1.6,true)
	draw_circle(Vector2.ZERO,1.6,col)
