@echo off
setlocal
echo Reparo de arquivos do Windows. Esta operacao pode demorar.
"%SystemRoot%\System32\Dism.exe" /Online /Cleanup-Image /RestoreHealth
if errorlevel 1 (
  echo O DISM retornou erro. A verificacao SFC nao sera iniciada.
  pause
  exit /b 1
)
"%SystemRoot%\System32\sfc.exe" /scannow
set "RESULT=%errorlevel%"
echo Codigo retornado pelo SFC: %RESULT%
pause
exit /b %RESULT%

