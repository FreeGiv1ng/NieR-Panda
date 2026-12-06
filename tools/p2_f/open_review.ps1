[CmdletBinding()]
param(
    [ValidateSet('F1', 'F2', 'F4', 'F5', 'Review')]
    [string]$View = 'F1',
    [string]$Godot,
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$baseline = 'b6dd82c5567a3b735a500474c667ea1585a0b0dc'
$sceneFolder = 'scenes/visual_tests/p2_f'
$entries = @{
    F1 = @("res://$sceneFolder/inspection.tscn")
    F2 = @("res://$sceneFolder/concurrency.tscn")
    F4 = @('--script', 'res://tools/p2_f/input_manual.gd', '--', '--p2b-input-log')
    F5 = @("res://$sceneFolder/audio/preview.tscn")
}
$menu = $View -eq 'Review'
if ($menu) {
    $entries.F4 = @('--script', 'res://tools/p2_f/input_review.gd', '--', '--p2b-input-log')
    $entries.F5 = @('res://tools/p2_f/audio_review.tscn')
}

if (!$Godot) {
    $localEngine = Join-Path (Get-Item $repoRoot).PSDrive.Root 'Godot/Godot_v4.7.2-stable_win64_console.exe'
    if (Test-Path -LiteralPath $localEngine -PathType Leaf) {
        $Godot = $localEngine
    } else {
        $Godot = (Get-Command godot -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    }
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path

# File allowlist for the interactive diagnostics. The immutable base supplies all
# assets and prior scenes, including the room and viewport inspected by F4/F5.
$overlay = @(
    "$sceneFolder/inspection.tscn", "$sceneFolder/pressure.gd",
    "$sceneFolder/concurrency.tscn", "$sceneFolder/concurrency.gd",
    "$sceneFolder/audio/preview.tscn", "$sceneFolder/audio/preview.gd",
    "$sceneFolder/audio/track.gd", "$sceneFolder/audio/f5-tone.wav",
    'tools/p2_f/input_manual.gd'
)
if ($menu) {
    $overlay += @('tools/p2_f/input_review.gd', 'tools/p2_f/audio_review.tscn', 'tools/p2_f/audio_review.gd')
}
foreach ($item in $overlay) {
    if (!(Test-Path -LiteralPath (Join-Path $repoRoot $item) -PathType Leaf)) {
        throw "Missing local review file: $item"
    }
}
$git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
& $git -C $repoRoot cat-file -e "$baseline^{commit}"
if ($LASTEXITCODE -ne 0) { throw "Cannot resolve fixed baseline $baseline" }
$windowArgs = @('--resolution', '1920x1080', '--rendering-driver', 'vulkan')
if ($CheckOnly) {
    Write-Output "Resolved $View from $baseline with $($overlay.Count) local source files."
    Write-Output "Import: $Godot --path <clean-project> --headless --editor --import"
    $views = if ($menu) { 'F1', 'F2', 'F4', 'F5' } else { $View }
    foreach ($target in $views) {
        Write-Output "Open $target : $Godot --path <clean-project> $($windowArgs + $entries[$target] -join ' ')"
    }
    return
}
$version = & $Godot --version
if ($LASTEXITCODE -ne 0 -or ($version -join ' ') -notmatch '^4\.7\.2\.') {
    throw "Expected Godot 4.7.2, found: $version"
}
$work = Join-Path $repoRoot ('build/p2-f-review-' + [guid]::NewGuid().ToString('N'))
$project = Join-Path $work 'project'
$archive = Join-Path $work 'baseline.zip'
New-Item -ItemType Directory -Path $project -Force | Out-Null
& $git -C $repoRoot archive '--format=zip' "--output=$archive" $baseline assets scenes main.tscn project.godot
if ($LASTEXITCODE -ne 0) { throw 'Fixed runtime export failed' }
Expand-Archive -LiteralPath $archive -DestinationPath $project
foreach ($item in $overlay) {
    $src = Join-Path $repoRoot $item
    $dst = Join-Path $project $item
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
    Copy-Item -LiteralPath $src -Destination $dst
    foreach ($suffix in @('.uid', '.import')) {
        if (Test-Path -LiteralPath ($src + $suffix) -PathType Leaf) {
            Copy-Item -LiteralPath ($src + $suffix) -Destination ($dst + $suffix)
        }
    }
}
$prevAppData = $env:APPDATA
$prevLocalData = $env:LOCALAPPDATA
try {
    $env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $work 'appdata')).FullName
    $env:LOCALAPPDATA = (New-Item -ItemType Directory -Path (Join-Path $work 'localappdata')).FullName
    $importLog = Join-Path $work 'import.log'
    & $Godot --path $project --headless --editor --import --log-file $importLog
    if ($LASTEXITCODE -ne 0 -or (Select-String -Path $importLog -Pattern 'ERROR:' -Quiet)) {
        throw "Review import failed: $importLog"
    }
    Write-Output "Review copy: $project"
    $choices = @{ '1'='F1'; '2'='F2'; '3'='F4'; '4'='F5' }
    $session = 0
    do {
        $target = $View
        $logName = 'viewer.log'
        if ($menu) {
            Write-Host "`n1  XL 弹幕与 PANDA CORE     2  多事件与功能实体"
            Write-Host "3  物理鼠标与窗口          4  单轨试听"
            Write-Host "0  结束。关闭当前查看器后可回到此菜单。"
            Write-Host '请选择 [0-4] ' -NoNewline
            $choice = [Console]::ReadLine()
            if ($null -eq $choice -or $choice.Trim() -eq '0') { break }
            $target = $choices[$choice.Trim()]
            if (!$target) { continue }
            $session++
            $logName = '{0:D2}-{1}.log' -f $session,$target
        }
        $viewerLog = Join-Path $work $logName
        Write-Output "Viewer log: $viewerLog"
        $launchArgs = $windowArgs + $entries[$target]
        & $Godot --path $project --log-file $viewerLog @launchArgs
        if ($LASTEXITCODE -ne 0) { throw "Viewer exited with code $LASTEXITCODE. See $viewerLog" }
    } while ($menu)
} finally {
    $env:APPDATA = $prevAppData
    $env:LOCALAPPDATA = $prevLocalData
}
