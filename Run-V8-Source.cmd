@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Repository root or standalone V8 workspace. Never run the root preview or a play build.
set "project=%~dp0v8\project"
if not exist "%~dp0v8\" set "project=%~dp0project"
if not exist "%project%\project.godot" goto :missing
if not exist "%project%\showcase\t2\trial.gd" goto :missing

set "engine=%GODOT_EXE%"
for %%G in (godot.exe Godot_v4.7.1-stable_win64.exe) do if not defined engine set "engine=%%~$PATH:G"
if not defined engine set "engine=D:\godot\Godot_v4.7.1-stable_win64.exe"
if not exist "%engine%" (
    echo Set GODOT_EXE to Godot 4.7.1 stable or add godot.exe to PATH. 1>&2
    exit /b 1
)

if /i "%~1"=="--editor" goto :run
if exist "%project%\.godot\global_script_class_cache.cfg" goto :run
echo Importing V8 for the first run...
"%engine%" --headless --path "%project%" --import
if errorlevel 1 exit /b 1

:run
"%engine%" --path "%project%" %*
exit /b %errorlevel%

:missing
echo Cannot find the V8 project in "%project%". 1>&2
exit /b 1
