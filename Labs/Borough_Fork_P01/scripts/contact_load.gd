extends RefCounted
# Work per unit moving mass, accumulated only while material is actually yielding.
var climb:=0.0
var strength:=0.0
var work:=0.0
var total:=0.0
var force:=0.0
var count:=0
var active:=false
var folding_car:=false

func clear():
	folding_car=false
	climb=0.
	work=0.0
	total=0.0
	strength=0.0
	force=0.0
	active=false
	count=0

func sample(joules_per_kg:float,ds:float,dt:float,rise:float,mass_ratio:float):
	# Potential energy of lifting the hull per unit mass. A spent path
	# does not add resistance, even though its wreck remains visible.
	climb=9.81*rise if joules_per_kg>.000001 else 0.
	# The material work belongs to the obstacle. Lift per kg stays g * dh.
	work=joules_per_kg/mass_ratio+climb
	total+=work
	active=work>0.0000001
	var target=0.0
	if active and ds>.00001:
		target=minf(5.65/mass_ratio,work/ds)
	# Drivetrain compliance bridges the short gaps between successive pillars.
	force=lerpf(force,target,1-exp(-dt*(16 if target>force else 11)))
	if force<.008 or ds<.00001: force=0.
	strength=clampf(force/3.8,0,1)

func apply(previous:float,requested:float,dt:float)->float:
	if force<=0 or requested*previous<=0: return requested
	var v=absf(requested)
	var drive=maxf(0.,v-absf(previous))/dt
	var available=lerpf(drive*.35,force,smoothstep(2.3,6.7,v))
	if folding_car:
		# A moving car can consume drive work. Preserve crawl and braking authority.
		available=lerpf(drive*.47,force,smoothstep(1.15,3.25,v))
	var drag=minf(available,force)
	return signf(requested)*maxf(0,v-drag*dt)