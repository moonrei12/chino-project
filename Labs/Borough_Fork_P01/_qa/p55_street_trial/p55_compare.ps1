$ErrorActionPreference='Stop'
$lab=Split-Path -Parent $PSScriptRoot
$god='D:\work space\Godot_v4.8\Godot_v4.8-stable_win64.exe'
$tags=@('new_v1','base_v1','base_v2','new_v2','new_v3','base_v3','base_v4','new_v4','new_v5','base_v5','base_v6','new_v6')
if($args -contains '-second'){ $tags=$tags[6..11] }
foreach($tag in $tags){
 $benchArgs="--path . --windowed --resolution 1920x1080 --disable-vsync --gpu-profile --log-file _qa/p55_$tag.log --script res://tests/p55_live.gd -- $tag fleet_streets"
 $p=Start-Process -FilePath $god -WorkingDirectory $lab -ArgumentList $benchArgs -PassThru
 Write-Output "$tag $($p.Id)"
 if(!$p.WaitForExit(65000)){throw "Timeout $tag"}
 if($p.ExitCode -ne 0){throw "Test failed $tag"}
}
