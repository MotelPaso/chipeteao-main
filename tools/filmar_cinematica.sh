#!/usr/bin/env bash
# Filma la cinemática de llegada de un jefe en PNGs, para revisarla cuadro a
# cuadro sin jugar: un cuadro cada 0,2 s y hojas de contacto (20 cuadros por
# imagen, en orden). Corre una partida corta con el bot del soak, espera la
# cinemática, la filma entera más los primeros segundos de pelea y cierra.
#
# Uso: tools/filmar_cinematica.sh <langosta|mythos> [carpeta_de_salida]
#      GODOT=/ruta/a/godot tools/filmar_cinematica.sh mythos
#
# Salida (por defecto en filmaciones/<jefe>/, que git ignora):
#   c1_<n>_<acto>_<segundo>.png   cada cuadro, a 1280x720
#   sheet_c1_<n>.png              las hojas de contacto
#   film.log                      el log de la corrida
#
# Necesita dibujar, así que NO corre con --headless. En Windows la ventana va
# OCULTA (no aparece ni toma el foco) y sin sonido; en macOS y Linux se abre
# una ventana chica mientras dura (menos de dos minutos). En ningún caso
# captura el cursor (BONK_FREE_MOUSE): se puede seguir usando el computador.
# Variables: BONK_FILM_EVERY (segundos entre cuadros, 0.2), BONK_FILM_TAIL
# (segundos de pelea al final, 2), FILM_BOSS_AT (segundo de partida en que
# llega el jefe, 45: su presagio dura 30).
set -u

BOSS="${1:-}"
case "$BOSS" in
	langosta) MINI_AT="${FILM_BOSS_AT:-45}"; STAGE_AT=100000; RECIPE=river ;;
	mythos) MINI_AT=100000; STAGE_AT="${FILM_BOSS_AT:-45}"; RECIPE=lake ;;
	*)
		echo "Uso: tools/filmar_cinematica.sh <langosta|mythos> [carpeta_de_salida]" >&2
		exit 2
		;;
esac

cd "$(dirname "$0")/.." || exit 1
OUT="${2:-filmaciones/$BOSS}"
rm -rf "$OUT"
mkdir -p "$OUT" || exit 1
OUT="$(cd "$OUT" && pwd)"
GODOT="${GODOT:-godot}"
# Cuadros de sobra: el juego se cierra solo cuando termina de filmar.
FRAMES=9000

export BONK_ARENA="res://scenes/world/HollowWoods.tscn" BONK_GODMODE=1 BONK_SEED=4242
export BONK_GAME_SEED=4242 BONK_RELIEF_RECIPE="$RECIPE"
export BONK_MINI_BOSS_AT="$MINI_AT" BONK_STAGE_BOSS_AT="$STAGE_AT"
export BONK_FILM_QUIT=1 BONK_FREE_MOUSE=1

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*)
		# Ventana oculta: PowerShell lanza el ejecutable con ventana (no el
		# _console) sin mostrarlo. El log va a un archivo porque no hay consola.
		OUT_WIN="$(cygpath -w "$OUT")"
		export BONK_SAVE_PATH="$OUT_WIN\\save.json" BONK_FILM_DIR="$OUT_WIN"
		GODOT_GUI="${GODOT/_console.exe/.exe}"
		powershell.exe -NoProfile -Command "\$p = Start-Process -FilePath '$(cygpath -w "$GODOT_GUI")' \
			-ArgumentList @('--path', '\"$(cygpath -w "$PWD")\"', '--audio-driver', 'Dummy', \
			'--resolution', '1280x720', '--fixed-fps', '60', '--quit-after', '$FRAMES', \
			'--log-file', '\"$OUT_WIN\\film.log\"', 'res://scenes/tests/CinematicFilm.tscn') \
			-WindowStyle Hidden -PassThru; \$p.WaitForExit(); exit \$p.ExitCode"
		;;
	*)
		export BONK_SAVE_PATH="$OUT/save.json" BONK_FILM_DIR="$OUT"
		"$GODOT" --path . --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 \
			--quit-after "$FRAMES" res://scenes/tests/CinematicFilm.tscn >"$OUT/film.log" 2>&1
		;;
esac
STATUS=$?

if ! grep -q '^Film done: ' "$OUT/film.log" 2>/dev/null; then
	echo "FALLO: la cinemática no se filmó (exit $STATUS). Log: $OUT/film.log" >&2
	grep -n 'ERROR\|SCRIPT ERROR\|Film skipped' "$OUT/film.log" 2>/dev/null | head -8 >&2
	exit 1
fi
grep '^Film done: \|^Boss cinematic: started\|^Boss cinematic: ended\|^Boss cinematic: journey over' \
	"$OUT/film.log"
echo "Cuadros y hojas de contacto en: $OUT"
