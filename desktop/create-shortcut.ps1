# Creates SWARAA Desktop and Start Menu shortcuts with custom Black & Light Yellow icon.
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$vbsPath = Join-Path $scriptDir "SWARAA.vbs"
$icoPath = Join-Path $scriptDir "swaraa.ico"

if (-not (Test-Path $icoPath)) {
    python (Join-Path $scriptDir "make_icon.py")
}

$wsh = New-Object -ComObject WScript.Shell

$desktopPath = [Environment]::GetFolderPath("Desktop")
$desktopLink = $wsh.CreateShortcut((Join-Path $desktopPath "SWARAA.lnk"))
$desktopLink.TargetPath = "wscript.exe"
$desktopLink.Arguments = "`"$vbsPath`""
$desktopLink.WorkingDirectory = $scriptDir
$desktopLink.IconLocation = "$icoPath,0"
$desktopLink.Description = "SWARAA — Personal Telugu Music & Live FM Radio"
$desktopLink.Save()

$startMenuDir = [Environment]::GetFolderPath("Programs")
$startLink = $wsh.CreateShortcut((Join-Path $startMenuDir "SWARAA.lnk"))
$startLink.TargetPath = "wscript.exe"
$startLink.Arguments = "`"$vbsPath`""
$startLink.WorkingDirectory = $scriptDir
$startLink.IconLocation = "$icoPath,0"
$startLink.Description = "SWARAA — Personal Telugu Music & Live FM Radio"
$startLink.Save()

Write-Output "Created Desktop shortcut: $(Join-Path $desktopPath 'SWARAA.lnk')"
Write-Output "Created Start Menu shortcut: $(Join-Path $startMenuDir 'SWARAA.lnk')"
