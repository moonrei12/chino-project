param([string]$Source=(Join-Path $PSScriptRoot '..\..\Borough_Fork_P01'))
# Package the local, already-imported Borough art without modifying either project's imports.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$base=(Resolve-Path -LiteralPath $Source).Path
$game=Split-Path $PSScriptRoot
$path=Join-Path $PSScriptRoot '.borough.zip'
$pack=[IO.Compression.ZipFile]::Open("$path.new",'Create')
try {
    $files=foreach($dir in @('assets','scripts','systems','textures','.godot/imported')) {
        Get-ChildItem -LiteralPath (Join-Path $base $dir) -File -Recurse -Force
    }
    $files+=Get-Item -LiteralPath (Join-Path $base 'fork.tscn'),(Join-Path $base 'common.tres')
    foreach ($f in $files) {
        $key=$f.FullName.Substring($base.Length+1).Replace('\','/')
        if ($f.Extension -in '.uid','.md5','.md','.gdignore') {continue}
        if ($key.StartsWith('scripts/')) {$key='boroughcode/'+$key.Substring(8)}
        if (Test-Path -LiteralPath (Join-Path $game $key)) {continue}
        if ($f.Extension -in '.gd','.tscn','.tres','.gdshader','.gdshaderinc') {
            $entry=$pack.CreateEntry($key)
            $stream=$entry.Open()
            try {
                $text=[IO.File]::ReadAllText($f.FullName).Replace('res://scripts/','res://boroughcode/')
                $bytes=[Text.Encoding]::UTF8.GetBytes($text)
                $stream.Write($bytes,0,$bytes.Length)
            } finally {$stream.Dispose()}
        } elseif (!(Test-Path -LiteralPath ($f.FullName+'.import'))) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($pack,$f.FullName,$key,[IO.Compression.CompressionLevel]::NoCompression)
        }
    }
} finally {$pack.Dispose()}
Move-Item -LiteralPath "$path.new" -Destination $path -Force
Get-Item -Force -LiteralPath $path | Select-Object Name,Length
