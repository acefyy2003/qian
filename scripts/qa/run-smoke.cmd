@echo off
REM 冒烟专用入口（Windows）：APPDATA + 游戏内 QA 根双重隔离。
REM 用法：scripts\qa\run-smoke.cmd [1280x720^|1920x1080^|2560x1440]
setlocal
set SCRIPT_DIR=%~dp0
set PROJECT_DIR=%SCRIPT_DIR%..\..
set SIZE=%1
if "%SIZE%"=="" set SIZE=1920x1080
set STAMP=%DATE:~0,4%%DATE:~5,2%%DATE:~8,2%-%TIME:~0,2%%TIME:~3,2%%TIME:~6,2%
set STAMP=%STAMP: =0%
set ROOT=%PROJECT_DIR%\qa_runs\%STAMP%-%RANDOM%
if not "%BLACKTIDE_QA_ROOT%"=="" set ROOT=%BLACKTIDE_QA_ROOT%
set BLACKTIDE_RUN_ID=%STAMP%-%RANDOM%
set BLACKTIDE_QA_ROOT=%ROOT%
set XDG_DATA_HOME=%ROOT%\xdg
set APPDATA=%ROOT%\appdata
set SMOKE_SIZE=%SIZE%
if not exist "%ROOT%\logs" mkdir "%ROOT%\logs"
if not exist "%APPDATA%" mkdir "%APPDATA%"
echo [QA-WRAPPER] root=%ROOT% size=%SIZE%
if "%GODOT_BIN%"=="" set GODOT_BIN=godot
"%GODOT_BIN%" --path "%PROJECT_DIR%" -- --smoke > "%ROOT%\logs\stdout-smoke.log" 2>&1
echo exit=%ERRORLEVEL%
endlocal
