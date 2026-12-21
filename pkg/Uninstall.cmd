@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PH_ROOT=%~dp0"
if not exist "%PH_ROOT%Uninstall.ps1" goto missing_package
if not exist "%PH_ROOT%PackageTools.ps1" goto missing_package
if not exist "%PH_ROOT%package-manifest.json" goto missing_package
if not exist "%PH_ROOT%SavedGames\Mods\tech\SU25A_PHONE\entry.lua" goto missing_package
if not exist "%PH_ROOT%DCSWorld\Scripts\Hooks\QuagglesInputCommandInjector.lua" goto missing_package
if not exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" goto missing_powershell
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%PH_ROOT%Uninstall.ps1" %*
set "PH_RESULT=%ERRORLEVEL%"
if not "%PH_RESULT%"=="0" echo Operation failed. Read the error above.
echo.
pause
exit /b %PH_RESULT%
:missing_package
echo.
echo [PACKAGE NOT FULLY EXTRACTED]
echo Please EXTRACT THE ENTIRE ZIP to a normal folder first.
echo Do NOT run this CMD directly inside a ZIP or archive application.
echo Keep the PS1 files, SavedGames and DCSWorld beside this CMD.
echo Then run this CMD from the fully extracted folder.
echo No installation or removal has been performed.
echo.
pause
exit /b 2
:missing_powershell
echo Windows PowerShell was not found in the standard Windows directory.
echo Use the manual installation instructions. No files changed.
pause
exit /b 3
