@echo off
REM Abre Bonkraiders en modo feria (BONK_FERIA=1): siempre en pantalla
REM completa, sin boton Salir ni Caceria diaria, peleas de jefe mas cortas y
REM victoria al superar la etapa; tras 60 s sin tocar nada, el menu muestra la
REM pantalla de espera. Para cerrar el juego: Alt+F4.
REM Uso: doble clic. Busca Godot 4.7 en este orden: la ruta que reciba como
REM primer argumento, la variable GODOT, "godot" en el PATH y GODOT_DEFAULT.
setlocal

REM --- Edita aqui -------------------------------------------------------------
REM Ruta de Godot 4.7 si no esta en el PATH ni en la variable GODOT.
set "GODOT_DEFAULT=%USERPROFILE%\Tools\Godot\Godot_v4.7-stable_win64.exe"
REM Texto grande para TV: 1.25 agranda la interfaz en partidas de un jugador
REM (en co-op queda en 1.0); 1.0 = tamano normal.
set "BONK_UI_SCALE=1.25"
REM ----------------------------------------------------------------------------

set "BONK_FERIA=1"
if not "%~1"=="" set "GODOT=%~1"
if "%GODOT%"=="" (
    where godot >nul 2>nul && set "GODOT=godot"
)
if "%GODOT%"=="" set "GODOT=%GODOT_DEFAULT%"
if /i not "%GODOT%"=="godot" if not exist "%GODOT%" (
    echo No encuentro Godot 4.7 en "%GODOT%".
    echo Edita la linea GODOT_DEFAULT de este archivo con la ruta de Godot.
    pause
    exit /b 1
)

cd /d "%~dp0"
if not exist ".godot\imported" (
    echo Primera vez en esta carpeta: Godot importa los archivos del juego.
    echo Tarda unos minutos y despues el juego se abre solo.
    start "" /wait "%GODOT%" --headless --path . --import
)
start "" "%GODOT%" --path .
