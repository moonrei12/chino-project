$ErrorActionPreference='Stop'
$lab=Split-Path -Parent $PSScriptRoot
$god='D:\work space\Godot_v4.8\Godot_v4.8-stable_win64.exe'
foreach($label in @('baseline','updated')){
 $args51="--path . --windowed --resolution 1920x1080 --disable-vsync --log-file _qa/p51_$label.log --script res://tests/p51_live.gd -- fleet_streets $label"
 $proc=Start-Process -FilePath $god -WorkingDirectory $lab -ArgumentList $args51 -PassThru
 Write-Output "$label $($proc.Id)"
 if($label -eq 'baseline'){
  if(!$proc.WaitForExit(98000)){throw 'baseline timeout'}
  if($proc.ExitCode -ne 0){throw 'baseline failed'}
 }
}