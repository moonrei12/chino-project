extends RefCounted
# Each rail is a rigid line on the convex envelope of its contacts.
# Find the lowest centre compatible with both ends, then constrain slope.
const ARM=2.6
const STEP=.52
const PITCH=.207
const BANK=.084
var left=PackedFloat32Array()
var right=PackedFloat32Array()
var centre=PackedFloat32Array()
var attitude=Vector3.ZERO
var rise=0.0
var top=0.0

func _init():
	for rail in [left,right,centre]: rail.resize(11)

func beam(rail:PackedFloat32Array)->Vector2:
	var y=rail[5]
	for front in 5:
		var a=5-front
		for rear in range(6,11):
			var b=rear-5
			y=maxf(y,(rail[front]*b+rail[rear]*a)/float(a+b))
	var lo=-PITCH
	var hi=PITCH
	for j in range(1,6):
		var span=j*STEP
		lo=maxf(lo,(rail[5-j]-y)/span)
		hi=minf(hi,(y-rail[5+j])/span)
	var slope=clampf(clampf(0,minf(lo,hi),maxf(lo,hi)),-PITCH,PITCH)
	# Contact outside the allowed pitch range must raise the chassis too.
	for j in 11: y=maxf(y,rail[j]+(j-5)*STEP*slope)
	return Vector2(y,slope)

func solve():
	var l=beam(left)
	var r=beam(right)
	var mid=beam(centre)
	var bank=clampf((r.x-l.x)/2.76,-BANK,BANK)
	var height=maxf(l.x+bank*1.38,r.x-bank*1.38)
	var lw=maxf(l.x,0.)+.07
	var rw=maxf(r.x,0.)+.07
	var slope=(l.y*lw+r.y*rw)/(lw+rw)
	if mid.x>height:
		slope=lerpf(slope,mid.y,smoothstep(0,.16,mid.x-height))
		height=mid.x
	var old=attitude.y
	attitude=Vector3(atan(slope),height,atan(bank))
	rise=maxf(0,height-old)
	top=maxf(top,height)
