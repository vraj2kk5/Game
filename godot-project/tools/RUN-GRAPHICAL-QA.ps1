# Local visual QA only. Does not upload screenshots, alter game saves, or install software.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$exe = Join-Path $root 'APEX-HORIZON.exe'
$pack = Join-Path $root 'APEX-HORIZON.pck'
$manifestPath = Join-Path $root 'build-manifest.json'
if (-not (Test-Path $exe) -or -not (Test-Path $pack) -or -not (Test-Path $manifestPath)) {
    throw 'Extract the complete release folder with its executable, PCK and manifest.'
}
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
if ($manifest.pack_only) { throw 'A matching full Windows build is required.' }
foreach ($name in @('APEX-HORIZON.exe','APEX-HORIZON.pck')) {
    $entry = $manifest.files | Where-Object { $_.name -eq $name } | Select-Object -First 1
    if (-not $entry) { throw "Missing checksum for $name" }
    $filePath = Join-Path $root $name
    $hash = (Get-FileHash $filePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -ne $entry.sha256) { throw "Checksum mismatch for $name. Re-extract the correct release." }
}
$report = Join-Path $root ('QA-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$screenshots = Join-Path $report 'screenshots'
New-Item -ItemType Directory -Path $screenshots -Force | Out-Null
Copy-Item $manifestPath (Join-Path $report 'build-manifest.json')
$benchmark = Join-Path $report 'benchmark.log'
$captureLog = Join-Path $report 'capture.log'

function Invoke-Game([string]$ArgsLine, [string]$Step) {
    Write-Host $Step
    $process = Start-Process -FilePath $exe -ArgumentList $ArgsLine -WorkingDirectory $root -PassThru
    if (-not $process.WaitForExit(300000)) {
        # It is only the process we started. Do not terminate a separate game instance.
        Stop-Process -Id $process.Id -ErrorAction SilentlyContinue
        throw "QA step timed out: $Step"
    }
    if ($process.ExitCode -ne 0) { throw "QA step failed: $Step (exit $($process.ExitCode)). See $report" }
}
Invoke-Game ('--log-file "{0}" -- --benchmark' -f $benchmark) 'Running graphical benchmark. Keep the game window unobstructed.'
$results = @(Select-String -Path $benchmark -Pattern 'BENCHMARK_RESULT' | ForEach-Object { $_.Line })
if ($results.Count -ne 5) { throw "Expected 5 graphical benchmark results; received $($results.Count). See $benchmark" }
Invoke-Game ('--log-file "{0}" -- --capture-suite "--qa-output={1}"' -f $captureLog, $screenshots) 'Capturing game views and menus.'
$images = @(Get-ChildItem -Path $screenshots -Filter '*.png' -File)
if ($images.Count -ne 13) { throw "Capture suite incomplete: $($images.Count) images. See $captureLog" }
$runtimeErrors = @(Select-String -Path @($benchmark, $captureLog) -Pattern '^ERROR:|SCRIPT ERROR:|Parse Error:')
if ($runtimeErrors.Count -gt 0) { throw "Runtime errors detected. Review $benchmark and $captureLog" }
$summary = @(
    "APEX HORIZON local graphical QA",
    "Source commit: $($manifest.source_commit)",
    "Screenshots captured: $($images.Count)",
    "Visual quality still needs human review; this is not a complete interactive driving test.",
    ""
) + @(Select-String -Path $benchmark -Pattern 'BENCHMARK_START|BENCHMARK_RESULT' | ForEach-Object { $_.Line })
$summary | Set-Content -Encoding UTF8 (Join-Path $report 'summary.txt')
Write-Host ($summary -join [Environment]::NewLine)
Write-Host "QA report: $report"
