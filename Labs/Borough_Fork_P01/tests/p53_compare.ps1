$ErrorActionPreference='Stop'
$lab=Split-Path -Parent $PSScriptRoot
$god='D:\work space\Godot_v4.8\Godot_v4.8-stable_win64.exe'
foreach($tag in @('new_v1','base_v1','base_v2','new_v2','new_v3','base_v3')){
 $args53="--path . --windowed --resolution 1920x1080 --disable-vsync --gpu-profile --log-file _qa/p53_$tag.log --script res://tests/p53_live.gd -- $tag fleet_streets"
 $p=Start-Process -FilePath $god -WorkingDirectory $lab -ArgumentList $args53 -PassThru
 Write-Output "$tag $($p.Id)"
 if(!$p.WaitForExit(65000)){throw "Timeout $tag"}
 if($p.ExitCode -ne 0){throw "Test failed $tag"}
}
