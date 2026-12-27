@echo off
powershell -NoProfile -Command "$lnk = [Environment]::GetFolderPath('Startup') + '\Live_Monitor.lnk'; if (Test-Path $lnk) { Remove-Item $lnk -Force; Write-Host 'Auto-start removed.' } else { Write-Host 'Auto-start shortcut not found.' }"
pause
