' Silent launcher so SWARAA Desktop opens cleanly with NO flashing console window.
Set shell = CreateObject("WScript.Shell")
scriptDir = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & scriptDir & "\launch-swaraa.ps1"""
shell.Run cmd, 0, False
