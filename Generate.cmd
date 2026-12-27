@echo off
setlocal DisableDelayedExpansion
set "SD_DEFAULT_BACKEND=Vulkan0"
if /i "%~1"=="cpu" set "SD_DEFAULT_BACKEND=cpu"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Generate.ps1"
set "RUN_RESULT=%errorlevel%"
if not "%RUN_RESULT%"=="0" echo Generation failed. If Vulkan was selected, try Generate.cmd cpu from a terminal.
pause
exit /b %RUN_RESULT%
