param([string]$Engine=$env:GODOT)
$ErrorActionPreference="Stop"
if (-not $Engine) { $Engine="godot" }
$root=Split-Path $PSScriptRoot
foreach ($name in "Southwark_P90","Borough_Fork_P01") {
    $project=Join-Path $root $name
    & $Engine --headless --path "$project" --import | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Godot import failed for $name" }
}
& "$PSScriptRoot\Build.ps1"
