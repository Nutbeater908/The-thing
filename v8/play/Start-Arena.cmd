@echo off
setlocal
cd /d "%~dp0"
set "backend=forward_plus"
if /I "%~1"=="gl" set "backend=gl_compatibility"
set "entry=--arena"
if /I "%~2"=="deploy" set "entry=--arena --deploy"
if /I "%~2"=="range" set "entry=--arena --range"
if /I "%~2"=="steel" set "entry=--arena --deploy --steel"
if /I "%~2"=="content" set "entry=--content"
set "arena=%~dp0TheThing-V8-Arena-R6.exe"
if /I "%~1"=="gl" if exist "%~dp0R6-GL\TheThing-V8-Arena-R6.exe" set "arena=%~dp0R6-GL\TheThing-V8-Arena-R6.exe"
if exist "%arena%" (
    start "" "%arena%" --rendering-method %backend% -- %entry%
    exit /b
)
if not defined GODOT_EXE for %%G in (godot.exe) do set "GODOT_EXE=%%~$PATH:G"
if not defined GODOT_EXE if exist "D:\godot\Godot_v4.7.1-stable_win64.exe" set "GODOT_EXE=D:\godot\Godot_v4.7.1-stable_win64.exe"
if exist "%GODOT_EXE%" (
    start "" "%GODOT_EXE%" --rendering-method %backend% --path "%~dp0..\project" -- %entry%
    exit /b
)
echo Import v8\project\project.godot in Godot 4.7.1 and set GODOT_EXE to its executable.
pause
exit /b 1
