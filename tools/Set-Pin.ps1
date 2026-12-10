# Sets Load.lua PIN to current git HEAD (short). Run after release commit, then commit pin + push.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$sha = (git rev-parse --short HEAD).Trim()
if (-not $sha) { throw "Not a git repo or no commits." }
$loadPath = Join-Path $root "Load.lua"
$content = Get-Content -Raw -Path $loadPath
$new = $content -replace 'local PIN = "[^"]+"', "local PIN = `"$sha`""
if ($new -eq $content) { throw "Load.lua: could not find 'local PIN = ...' line." }
Set-Content -Path $loadPath -Value $new -NoNewline
Write-Host "Load.lua PIN -> $sha"
Write-Host "Next: git add Load.lua README.md; git commit -m Pin release $sha; git push"
Write-Host "Customer URL: https://raw.githubusercontent.com/NotYazan/5LLL/$sha/Load.lua"