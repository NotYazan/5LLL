# After a feature commit: run this, then commit ONLY Load.lua (+ README) as pin release.
# PIN becomes git HEAD — customer URL commit MUST match PIN inside Load.lua.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$sha = (git rev-parse --short HEAD).Trim()
if (-not $sha) { throw "Not a git repo or no commits." }

$releasePath = Join-Path $root "Release.lua"
$loadPath = Join-Path $root "Load.lua"
if (-not (Test-Path $releasePath)) { throw "Missing Release.lua" }
if (-not (Test-Path $loadPath)) { throw "Missing Load.lua" }

$relText = Get-Content -Raw -Path $releasePath
if ($relText -notmatch 'return\s*\{([\s\S]*?)\}\s*$') {
    throw "Release.lua: expected return { ... }"
}
$inner = $Matches[1].TrimEnd()
$manifestBlock = "--<RELEASE_MANIFEST> sync from Release.lua via tools/Set-Pin.ps1`nlocal Release = {`n$inner`n}`n--</RELEASE_MANIFEST>"

$content = Get-Content -Raw -Path $loadPath
$content = $content -replace 'local PIN = "[^"]+"', "local PIN = `"$sha`""
$pattern = '(?s)--<RELEASE_MANIFEST>.*?--</RELEASE_MANIFEST>'
if ($content -notmatch $pattern) { throw "Load.lua: missing RELEASE_MANIFEST markers." }
$content = [regex]::Replace($content, $pattern, $manifestBlock)

Set-Content -Path $loadPath -Value $content -NoNewline
Write-Host "Release manifest synced; Load.lua PIN -> $sha"
Write-Host "Next: git add Load.lua; git commit -m Pin release $sha; git push"
Write-Host "Customer: loadstring(game:HttpGet(`"https://raw.githubusercontent.com/NotYazan/5LLL/$sha/Load.lua?_=`" .. os.time()))()"