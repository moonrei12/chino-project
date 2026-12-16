$ErrorActionPreference='Stop'
$lab=Split-Path -Parent $PSScriptRoot
$u=[Text.UTF8Encoding]::new($false)
$dir=Join-Path $lab "_qa/p52_trace"
if(!(Test-Path -LiteralPath $dir)){New-Item -ItemType Directory -Path $dir |Out-Null}
$files=@("main","fork","panels","crush_profile","coach_motion")
foreach($file in @('main.gd','fork.gd','panels.gd','crush_profile.gd','coach_motion.gd','fork.tscn')){
 $src=if($file -eq 'fork.tscn'){'fork.tscn'}else{"scripts/$file"}
 $s=[IO.File]::ReadAllText((Join-Path $lab $src)).Replace("`r","")
 foreach($ref in $files){$s=$s.Replace("res://scripts/$ref.gd","res://_qa/p52_trace/$ref.gd")}
 if ($file -eq 'panels.gd'){
  $s=$s.Replace('func refresh(f):',"var time52:=0`nvar changes52:=0`nvar writes52:=0`nfunc refresh(f):`n`tvar before52=Time.get_ticks_usec()")
  if($s.Contains('if resized:shape.shape.size=size')){$s=$s.Replace('if resized:shape.shape.size=size',"if resized:`n`t`t`twrites52+=1`n`t`t`tshape.shape.size=size")}else{
  $s=$s.Replace("shape.shape.size=size","writes52+=1`n`t`tshape.shape.size=size")}
  $s=$s.Replace('cells[i]=AABB(center-size*.5,size)',"if cells[i]!=AABB(center-size*.5,size):changes52+=1`n`t`tcells[i]=AABB(center-size*.5,size)")
  $s=$s.Replace("func along(","`ttime52+=Time.get_ticks_usec()-before52`n`nfunc along(")
 }
 if($file -eq 'main.gd'){
  $s=$s.Replace('func _physics_process(dt: float) -> void:',"var trace52=[]`nfunc _physics_process(dt: float) -> void:`n`tvar start52=Time.get_ticks_usec()")
  $s=$s.Replace('var plastic_work=_resolve_vehicles(travel,angle,dt,extra)',"var stamp52=Time.get_ticks_usec()`n`tvar plastic_work=_resolve_vehicles(travel,angle,dt,extra)`n`tvar done52=Time.get_ticks_usec()")
  $s=$s.Replace('func _drive(dt: float) -> void:',"var stamp52=0`nvar done52=0`nfunc _drive(dt: float) -> void:").Replace('var stamp52=Time','stamp52=Time').Replace('var done52=Time','done52=Time')
  $s=$s.Replace('# Stationary turns',@"
	var end52=Time.get_ticks_usec()
	var panel=0
	var writes=0
	var changes=0
	var rev=0
	var peak=0.
	var events=0
	for c in coaches:
		var f=c.p.profile.form
		panel+=f.time52
		writes+=f.writes52
		changes+=f.changes52
		rev+=f.revision
		peak=maxf(peak,c.p.profile.peak)
		events+=c.events
	trace52.append([end52,end52-start52,done52-stamp52,panel,writes,changes,rev,peak,events,wrecks.size(),wren_chips.glass_count,wren_chips.trim_count,tyre_scrub.written])
# Stationary turns
"@)
 }
 [IO.File]::WriteAllText((Join-Path $dir $file),$s,$u)
}