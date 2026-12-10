@echo off
rem RedLarp launcher: choose a profile at each start (bin\redlarp.ps1).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0bin\redlarp.ps1" %*
pause
