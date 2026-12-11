@echo off
rem Mimesis launcher: choose a profile at each start (bin\mimesis.ps1).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0bin\mimesis.ps1" %*
pause
