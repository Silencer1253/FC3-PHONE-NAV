@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PH_ROOT=%~dp0"
if not exist "%PH_ROOT%Check_Update.ps1" goto missing_package
if not exist "%PH_ROOT%PackageTools.ps1" goto missing_package
if not exist "%PH_ROOT%package-manifest.json" goto missing_package
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%PH_ROOT%Check_Update.ps1"
set "PH_RESULT=%ERRORLEVEL%"
echo.
pause
exit /b %PH_RESULT%
:missing_package
echo Please EXTRACT THE ENTIRE ZIP to a normal folder first, then run this CMD from there.
echo.
pause
exit /b 2
