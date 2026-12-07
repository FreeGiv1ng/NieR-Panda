param(
    [ValidateSet('empty', 'data', 'process', 'core', 'report')] [string] $Stage,
    [string] $Engine = $env:GODOT_EXE
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (!$Engine) {
    $entry = Get-Command 'Godot_v4.7.2-stable_win64_console.exe','godot.exe' -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($entry) {
        $Engine = $entry.Source
    } else {
        $Engine = Join-Path ([IO.Path]::GetPathRoot($project)) 'Godot\Godot_v4.7.2-stable_win64_console.exe'
    }
}
if (!(Test-Path -LiteralPath $Engine -PathType Leaf)) {
    throw 'Godot executable required. Set GODOT_EXE or pass -Engine with its full path.'
}
if (!$Stage) {
    Write-Host '1  PURGE / empty slot and tutorial'
    Write-Host '2  CP-01 / DATA (R1, R2, R3)'
    Write-Host '3  CP-02 / PROCESS (R4, R5, R5-S)'
    Write-Host '4  CP-BOSS / CORE'
    Write-Host '5  SYSTEM RESTORED / saved report'
    $choice = Read-Host 'Choose 1-5 (Enter = 1)'
    $Stage = @{''='empty'; '1'='empty'; '2'='data'; '3'='process'; '4'='core'; '5'='report'}[$choice.Trim()]
    if (!$Stage) { throw 'Choose an entry from 1 to 5.' }
}
$cache = Join-Path $project '.godot\imported'
if (!(Get-ChildItem -LiteralPath $cache -Filter 'purge.svg-*.ctex' -ErrorAction SilentlyContinue)) {
    & $Engine --headless --path $project --import
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
& $Engine --path $project --script res://tools/p5_wave1/practice.gd -- $Stage
exit $LASTEXITCODE
