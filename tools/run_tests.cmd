@echo off
REM Runs every GdUnit4 test headless. Usage: tools\run_tests.cmd [-a res://tests/test_x.gd]
cd /d "%~dp0.."
if "%GODOT_BIN%"=="" (echo Set GODOT_BIN to your Godot 4.8 executable & exit /b 1)
"%GODOT_BIN%" --headless --import >NUL 2>&1
if "%~1"=="" (
  call addons\gdUnit4\runtest.cmd --godot_binary "%GODOT_BIN%" --headless --ignoreHeadlessMode -a res://tests
) else (
  call addons\gdUnit4\runtest.cmd --godot_binary "%GODOT_BIN%" --headless --ignoreHeadlessMode %*
)
exit /b %ERRORLEVEL%
