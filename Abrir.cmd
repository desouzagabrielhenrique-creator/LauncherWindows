@echo off
setlocal DisableDelayedExpansion
set "ENGINE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "ENGINE=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%ENGINE%" -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Launcher.ps1"
set "RESULT=%errorlevel%"
if not "%RESULT%"=="0" pause
exit /b %RESULT%
