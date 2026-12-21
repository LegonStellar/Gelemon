@echo off
REM Builds the web version and zips it for itch.io. Usage: tools\export_web.cmd
REM Writes build\web\ and build\gelemon-web.zip (index.html at the zip root).
REM Needs the Godot 4.8 web export template (Editor, Manage Export Templates).
cd /d "%~dp0.."
if "%GODOT_BIN%"=="" (echo Set GODOT_BIN to your Godot 4.8 executable & exit /b 1)
if exist build\web rmdir /s /q build\web
if exist build\gelemon-web.zip del /q build\gelemon-web.zip
mkdir build\web
"%GODOT_BIN%" --headless --import >NUL 2>&1
"%GODOT_BIN%" --headless --path . --export-release "Web" build/web/index.html
if errorlevel 1 (echo Export failed. Are the Godot 4.8 web export templates installed? & exit /b 1)
if not exist build\web\index.html (echo Export failed: build\web\index.html is missing. & exit /b 1)
powershell -NoProfile -Command "Compress-Archive -Path 'build\web\*' -DestinationPath 'build\gelemon-web.zip' -Force"
if errorlevel 1 (echo Zipping failed. & exit /b 1)
echo Done: build\gelemon-web.zip
exit /b 0
