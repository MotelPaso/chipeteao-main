@echo off
REM Benchmark del reescalado: juega una partida real en pantalla completa en
REM el monitor mas grande y mide los FPS de cada modo de reescalado con 1, 2
REM y 4 jugadores. Dura unos 15 minutos y se cierra solo.
REM Uso: tools\benchmark-reescalado.bat "C:\ruta\Godot_v4.7-stable_win64.exe"
REM      (o define la variable GODOT con esa ruta). Resultados en benchmarks\
setlocal
if not "%~1"=="" set "GODOT=%~1"
if "%GODOT%"=="" set "GODOT=godot"
cd /d "%~dp0.."
"%GODOT%" --path . res://scenes/tests/BenchReescalado.tscn
echo.
echo Listo. Tabla en: %CD%\benchmarks
start "" "%CD%\benchmarks"
pause
