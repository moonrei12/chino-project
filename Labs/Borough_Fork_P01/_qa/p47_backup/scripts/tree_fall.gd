extends RefCounted
# A damped falling pivot. The pavement grate stays anchored.
var axis:Vector3
var theta=0.
var omega=0.
var length=3.
var landed=false
var rest=false
var bounce=0
var basis:Basis
var end_angle=1.40

func _init(node:Node3D,direction:Vector3,speed:float):
	basis=node.basis
	axis=Vector3.UP.cross(direction).normalized()
	length=clampf(node.get_meta("fall_length",3.),2.,4.)
	omega=.23+minf(speed,10.)*.107
	end_angle=acos(clampf(1.04/(length*1.53),.16,.27))

func step(dt:float,node:Node3D):
	if rest: return
	var gravity=9.81/length*sin(theta)
	var resistance=.21*omega+.052*omega*absf(omega)
	omega+=(gravity-resistance)*dt
	theta+=omega*dt
	if theta>=end_angle:
		theta=end_angle
		landed=true
		bounce+=1
		omega=-omega*.16
		if absf(omega)<.085 or bounce>=3:
			omega=0.
			rest=true
	node.basis=Basis(axis,theta)*basis
