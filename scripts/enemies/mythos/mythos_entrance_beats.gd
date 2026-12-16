class_name MythosEntranceBeats
extends RefCounted
## LOS MOMENTOS de la entrada de Mythos, en orden (los usa MythosEntrance):
## cada uno es una fracción de la calma (0-1) y lo que pasa cuando la calma
## llega ahí. run_until() dispara, una sola vez y en orden, los que ya tocan.

## Cada momento es [fracción, lo que hace].
var _beats: Array[Array] = []
var _next: int = 0


## Empieza una lista nueva.
func clear() -> void:
	_beats.clear()
	_next = 0


## Suma un momento: en la fracción `at` de la calma pasa `run`.
func add(at: float, run: Callable) -> void:
	_beats.append([at, run])


## Ordena la lista (los momentos se suman en cualquier orden) y la deja lista
## para correr desde el principio.
func arrange() -> void:
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_next = 0


## Dispara los momentos que tocan con la calma en `progress` (0-1) y todavía
## no pasaron.
func run_until(progress: float) -> void:
	while _next < _beats.size() and progress >= float(_beats[_next][0]):
		_next += 1
		(_beats[_next - 1][1] as Callable).call()
