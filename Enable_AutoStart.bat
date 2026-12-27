@echo off
set "SCRIPT_DIR=%~dp0"
powershell -NoProfile -Command "$wsh = New-Object -ComObject WScript.Shell; $sc = $wsh.CreateShortcut([Environment]::GetFolderPath('Startup') + '\Live_Monitor.lnk'); $sc.TargetPath = '%SCRIPT_DIR%Start_Live_Monitor.vbs'; $sc.WorkingDirectory = '%SCRIPT_DIR%'; $sc.Description = 'Live CPU, RAM, and Internet Speed Monitor'; $sc.Save()"
echo Live Monitor added to Windows Startup!
start "" wscript.exe "%SCRIPT_DIR%Start_Live_Monitor.vbs"
pause
