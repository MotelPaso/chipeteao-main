#!/usr/bin/env bash
# Benchmark del reescalado: juega una partida real en pantalla completa en el
# monitor más grande y mide los FPS de cada modo de reescalado con 1, 2 y 4
# jugadores. Dura unos 15 minutos y se cierra solo.
# Uso: tools/benchmark-reescalado.sh [ruta al ejecutable de Godot 4.7]
#      (o define GODOT). Resultados en benchmarks/
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${1:-${GODOT:-}}"
if [ -z "$GODOT" ]; then
	if [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
		GODOT=/Applications/Godot.app/Contents/MacOS/Godot
	else
		GODOT=godot
	fi
fi
"$GODOT" --path . res://scenes/tests/BenchReescalado.tscn
echo
echo "Listo. Tabla en: $(pwd)/benchmarks"
