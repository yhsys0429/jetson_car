@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "ROOT=%~dp0."
set "DISTRO=Ubuntu-24.04"
if not "%ROOT:~0,2%"=="\\" goto launch
for /f "tokens=1,2,* delims=\" %%A in ("%ROOT%") do (
    if /i not "%%B"=="Ubuntu-24.04" (
        echo Open this project from Ubuntu-24.04 or a Windows drive.
        goto failed
    )
    set "ROOT=/%%C"
)
set "ROOT=%ROOT:\=/%"
:launch
echo WSL "%DISTRO%" "%ROOT%"
wsl.exe -d %DISTRO% --cd "%ROOT%" --exec bash jetson/tools/menu.sh
if "%errorlevel%"=="0" exit /b 0
echo.
echo Check the project path and WSL distribution: %DISTRO%
wsl.exe --list --verbose
if /i not "%DISTRO%"=="Ubuntu-24.04" goto failed
wsl.exe -d Ubuntu-24.04 --exec true >nul 2>&1
if "%errorlevel%"=="0" goto failed
choice /M "Install WSL Ubuntu-24.04"
if errorlevel 2 goto failed
wsl.exe --install -d Ubuntu-24.04
echo Finish Ubuntu account setup, restart if requested, then open run.bat again.
:failed
pause
exit /b 1
