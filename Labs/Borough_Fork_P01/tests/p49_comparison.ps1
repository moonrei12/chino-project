$ErrorActionPreference='Stop'
$lab=Split-Path -Parent $PSScriptRoot
$u=[Text.UTF8Encoding]::new($false)
foreach ($k in @("taxi","empty")){
$src=if ($k -eq "taxi") {'_qa/p49_backup/fork.gd'} else {'scripts/fork.gd'}
$f=[IO.File]::ReadAllText((Join-Path $lab $src)).Replace('res://scripts/borough_rows.gd','res://_qa/p49_backup/borough_rows.gd')
[IO.File]::WriteAllText((Join-Path $lab ("_qa/p49_"+$k+".gd")),$f,$u)
$c=[IO.File]::ReadAllText((Join-Path $lab 'fork.tscn')).Replace('res://scripts/fork.gd',("res://_qa/p49_"+$k+".gd"))
[IO.File]::WriteAllText((Join-Path $lab ("_qa/p49_"+$k+".tscn")),$c,$u)
}
