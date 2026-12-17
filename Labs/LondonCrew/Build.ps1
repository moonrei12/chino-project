param([string]$Source=(Join-Path $PSScriptRoot '..\Borough_Fork_P01'))
# Overlay just the P90 infantry subsystem. Never package a second Borough district.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$base=Join-Path (Split-Path $PSScriptRoot) 'Southwark_P90'
$pack=[IO.Compression.ZipFile]::Open((Join-Path $PSScriptRoot 'runtime.new.zip'),'Create')
function Add-TextEntry($key,$txt) {
    $stream=$pack.CreateEntry($key).Open()
    try {
        $bytes=[Text.Encoding]::UTF8.GetBytes($txt)
        $stream.Write($bytes,0,$bytes.Length)
    } finally {$stream.Dispose()}
}
function Read-Code($path) { [IO.File]::ReadAllText($path).Replace([string][char]13,'') }
function Convert-P90($text) {
    $text.Replace('res://scripts/','res://squad/p90/').Replace('res://data/','res://squad/data/')
}
function Add-Binary($key) {
    if(Test-Path -LiteralPath (Join-Path $Source $key)){throw "Conflicting Borough asset $key"}
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($pack,(Join-Path $base $key),$key,[IO.Compression.CompressionLevel]::NoCompression)
}
try {
    $uids=@{}
    $files=foreach($dir in @('assets/people','assets/icons/items','assets/response')){
        Get-ChildItem -LiteralPath (Join-Path $base $dir) -Filter *.import -File
    }
    $imported=@{}
    foreach ($f in $files) {
        $key=$f.FullName.Substring($base.Length+1).Replace('\','/')
        if ($key.StartsWith('assets/people/') -and $f.Name -notmatch '^crew_(tom_whitcombe|arthur_bell|chloe_bennett|callum_reid)[_.]'){continue}
        $config=Read-Code $f.FullName
        if ($config -match 'uid="(uid://[^"]+)"') {$uids[$Matches[1]]='res://'+$key.Substring(0,$key.Length-7)}
        Add-Binary $key
        foreach($m in [regex]::Matches($config,'(?m)^path[^=]*="res://([^"]+)"')){
            $path=$m.Groups[1].Value
            if(-not $imported.ContainsKey($path)){Add-Binary $path; $imported[$path]=$true}
        }
    }
    Add-Binary 'assets/people/low_walk.res'
    Add-TextEntry 'squad/uids.json' ($uids|ConvertTo-Json)
    foreach($file in 'curl_layer.gd','curl.gdshader','fringe.gdshader'){
        Add-Binary "assets/people/callum_hair/$file"
    }
    foreach($file in Get-ChildItem "$base/data" -Filter *.json){Add-TextEntry ("squad/data/"+$file.Name) (Read-Code $file.FullName)}
    foreach($file in Get-ChildItem "$base/scripts" -File | Where-Object Extension -in '.gd','.gdshader'){
        $code=Convert-P90 (Read-Code $file.FullName)
        if ($file.Name -eq 'actor.gd'){
            $code=$code.Replace('return 1.0 if id in RIG_RATIOS else 1.2','return 1.0')
        }
        if ($file.Name -eq 'route.gd'){
            # Inject the district's live nodes instead of instantiating another tank or camera.
            $code=$code.Replace('var tank=preload("res://assets/tanks/tiger/tiger.glb").instantiate()','var tank').Replace('var cam=Camera3D.new()','var cam')
            $code=$code.Replace('var level=preload("res://squad/p90/station.gd").new()','var level')
        }
        if ($file.Name -eq 'interface.gd'){
            $code=$code.Replace('F5  재시작     휠  줌','E  탑승     F  조명     Tab  장비')
        }
        Add-TextEntry ("squad/p90/"+$file.Name) $code
    }
    Add-TextEntry 'squad/p90/street.gd' (Convert-P90 (Read-Code "$base/london/street.gd"))
    # Preserve all Borough vehicle deformation, glass and paint work in the overlay.
    Add-TextEntry 'squad/car_wear.gdshaderinc' (Read-Code "$PSScriptRoot/car_wear.gdshaderinc")
    foreach($part in 'body','glass'){
        $shader=Read-Code "$Source/scripts/wren_$part.gdshader"
        $native='if(worn_patch(rest,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;'
        if(-not $shader.Contains($native)){throw "Wren impact code changed for $part"}
        $extra='float cavity; squad_chip(rest,normalize((vec4(NORMAL,0.)*VIEW_MATRIX*MODEL_MATRIX).xyz),ALBEDO,ROUGHNESS,METALLIC,EMISSION,cavity);'
        if($part -eq 'body'){$extra+=' CLEARCOAT*=1.-cavity; SPECULAR=.5-.45*cavity; NORMAL_MAP_DEPTH*=1.-cavity;'}
        Add-TextEntry "squad/wren_$part.gdshader" ($shader.Replace('res://scripts/surface_wear.gdshaderinc','res://squad/car_wear.gdshaderinc').Replace($native,$native+$extra))
    }
    Add-TextEntry 'squad/london.tscn' (Read-Code "$Source/fork.tscn").Replace('res://scripts/fork.gd','res://squad/london.gd')
    foreach($file in 'london.gd','squad.gd','street.gd','flight.gd','verify.gd','field_check.gd','optics_check.gd','focus_check.gd','sightline_check.gd','tuning_check.gd'){
        Add-TextEntry "squad/$file" (Read-Code "$PSScriptRoot/$file")
    }
} finally {$pack.Dispose()}
Move-Item -LiteralPath "$PSScriptRoot/runtime.new.zip" -Destination "$PSScriptRoot/tuning.zip" -Force
Get-Item -LiteralPath "$PSScriptRoot/tuning.zip" | Select-Object Name,Length
