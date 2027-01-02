# Launches SWARAA as a standalone Windows Desktop App (no browser tabs or address bar).
# Automatically starts the local backend silently if it is not already running.

$ErrorActionPreference = "SilentlyContinue"
$root = Split-Path -Parent $PSScriptRoot
$backendDir = Join-Path $root "backend"
$entryJs = Join-Path $backendDir "dist\index.js"
$appUrl = "http://127.0.0.1:4000/"
$healthUrl = "http://127.0.0.1:4000/health"

function Test-SwaraaServer {
    try {
        $resp = Invoke-RestMethod -Uri $healthUrl -TimeoutSec 2
        return ($resp.status -eq "ok")
    } catch {
        return $false
    }
}

if (-not (Test-SwaraaServer)) {
    if (-not (Test-Path $entryJs)) {
        Start-Process -FilePath "npm.cmd" -ArgumentList "run","build" -WorkingDirectory $backendDir -WindowStyle Hidden -Wait
    }
    Start-Process -FilePath "node.exe" -ArgumentList "`"$entryJs`"" -WorkingDirectory $backendDir -WindowStyle Hidden
    for ($i = 0; $i -lt 25; $i++) {
        Start-Sleep -Milliseconds 400
        if (Test-SwaraaServer) { break }
    }
}

$browserCandidates = @(
    "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    "C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    "C:\Program Files\Google\Chrome\Application\chrome.exe"
)
$browser = $browserCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($browser) {
    $profileDir = Join-Path $env:LOCALAPPDATA "SWARAA-Desktop"
    Start-Process -FilePath $browser -ArgumentList @(
        "--app=$appUrl",
        "--user-data-dir=`"$profileDir`"",
        "--window-size=1220,820",
        "--disable-features=TranslateUI"
    )
} else {
    Start-Process $appUrl
}
