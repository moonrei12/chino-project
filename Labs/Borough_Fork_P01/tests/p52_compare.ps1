$ErrorActionPreference='Stop'
$lab=Split-Path -Parent $PSScriptRoot
$god='D:\work space\Godot_v4.8\Godot_v4.8-stable_win64.exe'
foreach($tag in @('base1','new1','new2','base2','base3','new3')){
 $args52="--path . --windowed --resolution 1920x1080 --disable-vsync --log-file _qa/p52_$tag.log --script res://tests/p52_live.gd -- $tag fleet_streets short"
 if ($tag -ne 'new3'){$args52+=' quit_after'}
 $p=Start-Process -FilePath $god -WorkingDirectory $lab -ArgumentList $args52 -PassThru
 Write-Output "$tag $($p.Id)"
 if($tag -ne 'new3'){
  if(!$p.WaitForExit(65000)){throw "Timeout $tag"}
  if($p.ExitCode -ne 0){throw "Test failed $tag"}
 }
}