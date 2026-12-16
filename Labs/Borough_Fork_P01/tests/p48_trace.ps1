$ErrorActionPreference='Stop'
$lab=Split-Path -Parent $PSScriptRoot
$u=[Text.UTF8Encoding]::new($false)
$src=[IO.File]::ReadAllText((Join-Path $lab 'scripts/main.gd')).Replace("`r","")
$src=$src.Replace("func _physics_process(dt: float) -> void:","var t48=[]`nfunc _physics_process(dt: float) -> void:`n`tvar row48=PackedInt64Array()`n`trow48.resize(27)`n`tt48.append(row48)")
$a='	shot_pose.strip()'
$b="	t48[-1][0]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	concrete.step(self,dt)'
$b="	t48[-1][1]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	for coach in coaches:'
$b="	t48[-1][2]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	cooldown=maxf(0,cooldown-dt)'
$b="	t48[-1][3]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	facades.release()'
$b="	t48[-1][4]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	speed=terrain.advance(self,throttle,turn,brake,dt)'
$b="	t48[-1][5]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	var actual_yaw=inertia.yaw_rate+balance.bias'
$b="	t48[-1][6]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	var motion=terrain.sweep(tank.transform,(-tank.basis.z*speed*cos(terrain.grade)+tank.basis.x*balance.side_v)*dt)'
$b="	t48[-1][7]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	var collision=tank.move_and_collide(motion) if motion.length_squared()>0.0 else null'
$b="	t48[-1][8]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	var travel=tank.position-start'
$b="	t48[-1][9]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	var plastic_work=_resolve_vehicles(travel,angle,dt,extra)'
$b="	t48[-1][10]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	_update_suspension(dt,0. if collision or terrain.blocked else (speed-previous_speed)/dt,angle/dt)'
$b="	t48[-1][11]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	suspension.align(self)'
$b="	t48[-1][12]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	var bank_limit=stance.BANK'
$b="	t48[-1][13]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	var k=1-exp(-dt*16)'
$b="	t48[-1][14]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='		_aim(dt)'
$b="		t48[-1][15]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	if surface_hits:surface_hits.step(dt)'
$b="	t48[-1][16]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	blast.step(crowd.parked,dt)'
$b="	t48[-1][17]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	_step_props(dt)'
$b="	t48[-1][18]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	matter.step(self,dt)'
$b="	t48[-1][19]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	if dirty_grid:'
$b="	t48[-1][20]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	crowd.step(dt,focus,tank,moving)'
$b="	t48[-1][21]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	motors.update(measured,inertia.yaw_rate,inertia.load_factor,on_foot,dt,belt_motion,belt_uv,maxf(burden.strength,wave.load_ratio if packed_trial else 0.))'
$b="	t48[-1][22]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	cover.step(self,dt)'
$b="	t48[-1][23]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	guide.show_radii=diagnostic'
$b="	t48[-1][24]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$a='	if flash_time>0:'
$b="	t48[-1][25]=Time.get_ticks_usec()`n"+$a
$needle="`n"+$a+"`n"
$pos=$src.IndexOf($needle,$src.IndexOf('func _physics_process('))
if ($pos -lt 0) {throw $a}
$src=$src.Insert($pos+1,$b.Substring(0,$b.Length-$a.Length))
$src=$src.Replace('# Stationary turns',"`tt48[-1][26]=Time.get_ticks_usec()`n# Stationary turns")
[IO.File]::WriteAllText((Join-Path $lab '_qa/p48_main.gd'),$src,$u)
foreach($f in @('scripts/fork.gd','fork.tscn')){
 $dst=if ($f.EndsWith('gd')){'_qa/p48_fork.gd'}else{'_qa/p48.tscn'}
 $c=[IO.File]::ReadAllText((Join-Path $lab $f)).Replace('scripts/main.gd','_qa/p48_main.gd').Replace('scripts/fork.gd','_qa/p48_fork.gd')
 [IO.File]::WriteAllText((Join-Path $lab $dst),$c,$u)
}
