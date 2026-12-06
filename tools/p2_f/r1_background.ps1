param([Parameter(Mandatory)][string]$OutputFile)
$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false)
$prior = @{}
$lastTime = $null
while ($true) {
    $now = [DateTimeOffset]::UtcNow
    $running = @(Get-Process)
    $sample = @{}
    $secondsByName = @{}
    foreach ($process in $running) {
        if ($process.Id -eq 0 -or $null -eq $process.CPU) { continue }
        $key = "$($process.Id)/$($process.ProcessName)"
        $cpu = [double]$process.CPU
        $sample[$key] = $cpu
        if ($prior.ContainsKey($key) -and $cpu -ge $prior[$key]) {
            $secondsByName[$process.ProcessName] += $cpu - $prior[$key]
        }
    }
    $top = @($secondsByName.GetEnumerator() | Sort-Object Value -Descending |
        Select-Object -First 10 | ForEach-Object { [ordered]@{name=$_.Key;cpu_s=$_.Value} })
    $record = [ordered]@{
        utc = $now.ToString('o')
        elapsed_s = if ($null -ne $lastTime) { ($now-$lastTime).TotalSeconds } else { $null }
        process_count = $running.Count
        readable_cpu_count = $sample.Count
        helldivers2_present = [bool]($running.ProcessName -contains 'helldivers2')
        top_cpu_seconds = $top
    }
    [IO.File]::AppendAllText($OutputFile, (($record | ConvertTo-Json -Compress -Depth 4) + [Environment]::NewLine), $encoding)
    $lastTime = $now
    $prior = $sample
    Start-Sleep -Seconds 5
}
