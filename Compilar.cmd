@echo off
setlocal
set "CSC=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%SystemRoot%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo Compilador .NET Framework indisponivel. Abra pelo Abrir.cmd.
  exit /b 1
)
"%CSC%" /nologo /target:winexe /win32icon:"%~dp0LauncherWindows.ico" /win32manifest:"%~dp0LauncherWindows.manifest" /reference:System.Windows.Forms.dll /out:"%~dp0LauncherWindows.exe" "%~dp0LauncherStarter.cs"
exit /b %errorlevel%

