extends RefCounted
var displayed:Array[Transform3D]=[]
var hp=PackedFloat32Array()
var time=PackedFloat32Array()
var duration=PackedFloat32Array()
var rhythm=PackedFloat32Array()
var motion_rng=RandomNumberGenerator.new()
var axis=PackedVector3Array()

func _init(n:int):
	displayed.resize(n)
	hp.resize(n)
	hp.fill(100.)
	time.resize(n)
	duration.resize(n)
	axis.resize(n)
	rhythm.resize(n)
	motion_rng.randomize()

func hurt(i:int,amount:float,dir:Vector3)->bool:
	hp[i]=maxf(0.,hp[i]-amount)
	if hp[i]<=0.:
		time[i]=0.
		return true
	duration[i]=.66+.011*amount
	time[i]=duration[i]
	rhythm[i]=motion_rng.randf_range(.7,1.4)
	axis[i]=Vector3.UP.cross(dir).normalized().rotated(Vector3.UP,motion_rng.randf_range(-.37,.37))
	return false

func paused(i:int,dt:float)->bool:
	if time[i]<=0.: return false
	time[i]=maxf(0.,time[i]-dt)
	return time[i]>0.

func pose(i:int,base:Transform3D)->Transform3D:
	if time[i]<=0.: return base
	var t=duration[i]-time[i]
	var angle=smoothstep(0.,.23*rhythm[i],t)*smoothstep(0.,.5/rhythm[i],time[i])*lerpf(.51,1.55,smoothstep(.75,1.2,duration[i]))
	base.basis=Basis(axis[i],angle)*base.basis
	base.origin.y+=.24*sin(angle)
	return base
