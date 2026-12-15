class_name BossBeat
extends RefCounted
## El pulso de la pelea de un jefe: lo que sus ataques preguntan para que sus
## golpes caigan a tiempo con la canción (la BossSong que suena, con su bpm).
## Lo crea cada jefe en su _ready (BossBeat.new(self, bpm de respaldo)) y lo
## avanza en cada frame de física (tick). Sin canción con pulso (un mapa sin
## música, una prueba suelta) lleva su propio reloj al bpm de respaldo: los
## ataques se portan igual, solo que sin canción que seguir.
##
## Cómo se usa desde un ataque: en vez de esperar `s` segundos, espera
## to_grid(s): lo que falta hasta el primer pulso que llega después de esos
## segundos. Con `step` 0.5 vale también el medio pulso (un contratiempo) y
## con to_bar(), solo el primer pulso de un compás. Cada golpe que cae se
## anota con mark(): al terminar la pelea, summary() dice cuántos cayeron a
## tiempo (la línea "<título> beat:" de los soaks).
## Ninguna escena usa este script: se crea con new().

# --- Edita aquí ---------------------------------------------------------------
## Fracción de pulso dentro de la que un golpe anotado cuenta como «a tiempo».
const ON_BEAT_TOLERANCE: float = 0.12
## Segundos entre dos búsquedas de la canción que suena.
const SONG_CHECK_SECONDS: float = 0.25
## Segundos que un punto de la grilla puede quedar antes de lo pedido y
## valer igual: un paso de física (a 48 por segundo) y algo de margen. Sin
## esto, algo que se repite cada pulso y cae un paso tarde se saltaría el
## pulso siguiente.
const SNAP_SLACK_SECONDS: float = 0.03

## Pulsos por minuto cuando no suena ninguna canción con pulso.
var fallback_bpm: float = 120.0

var _owner: Node = null
var _song: BossSong = null
var _check_left: float = 0.0
## Reloj propio (segundos) para cuando no hay canción con pulso.
var _clock: float = 0.0
## Golpes anotados, los que cayeron a tiempo y el peor desfase (en pulsos).
var _marks: int = 0
var _on_beat: int = 0
var _worst: float = 0.0
var _song_marks: int = 0


func _init(owner: Node, fallback: float = 120.0) -> void:
	_owner = owner
	fallback_bpm = maxf(fallback, 1.0)


## Un frame de física: avanza el reloj propio y, cada tanto, busca la canción.
func tick(delta: float) -> void:
	_clock += delta
	_check_left -= delta
	if _check_left <= 0.0 or (_song != null and not _song.has_pulse()):
		_check_left = SONG_CHECK_SECONDS
		_find_song()


## La canción que marca el pulso ahora, o null (va el reloj propio).
func song() -> BossSong:
	if _song != null and (not is_instance_valid(_song) or not _song.has_pulse()):
		_song = null
	return _song


## Pulsos por minuto de ahora.
func bpm() -> float:
	var current := song()
	return current.bpm if current != null else fallback_bpm


## Segundos que dura un pulso.
func period() -> float:
	return 60.0 / bpm()


## Segundos que duran `count` pulsos.
func beats(count: float) -> float:
	return count * period()


## Pulsos por compás y el pulso con que empieza uno.
func beats_per_bar() -> int:
	var current := song()
	return maxi(current.beats_per_bar, 1) if current != null else 4


func bar_start() -> int:
	var current := song()
	return current.bar_start_beat if current != null else 0


## Pulsos desde el primero (con decimales).
func beat_now() -> float:
	var current := song()
	if current != null:
		return current.beat_now()
	return _clock / period()


## Segundos desde ahora hasta el primer punto de la grilla (un pulso de cada
## `step`, corrida `offset` pulsos) que queda a `min_seconds` o más (o apenas
## antes: SNAP_SLACK_SECONDS).
func to_grid(min_seconds: float, step: float = 1.0, offset: float = 0.0) -> float:
	var length := period()
	var now := beat_now()
	var wanted := maxf(min_seconds, 0.0)
	var earliest := now + (wanted - SNAP_SLACK_SECONDS) / length
	var grid := maxf(step, 0.01)
	var target := ceilf((earliest - offset) / grid) * grid + offset
	return maxf((target - now) * length, 0.0)


## Segundos hasta el primer comienzo de compás a `min_seconds` o más.
func to_bar(min_seconds: float) -> float:
	return to_grid(min_seconds, float(beats_per_bar()), float(bar_start()))


## Para un golpe grande: el primer comienzo de compás a `min_seconds` o más si
## llega dentro de `max_extra` segundos de más; si no, el primer pulso.
func landing(min_seconds: float, max_extra: float) -> float:
	var bar := to_bar(min_seconds)
	if bar - min_seconds <= max_extra:
		return bar
	return to_grid(min_seconds)


## Anota un golpe que cae ahora: cuánto se desfasó del pulso (o del medio
## pulso con `step` 0.5).
func mark(step: float = 0.5) -> void:
	var grid := maxf(step, 0.01)
	var now := beat_now()
	var error := absf(now - roundf(now / grid) * grid)
	_marks += 1
	if song() != null:
		_song_marks += 1
	if error <= ON_BEAT_TOLERANCE:
		_on_beat += 1
	_worst = maxf(_worst, error)


## Resumen de los golpes anotados, para la línea de log del final de la pelea.
func summary() -> String:
	return "strikes=%d on_beat=%d worst=%.2f bpm=%.1f with_song=%d" % [
			_marks, _on_beat, _worst, bpm(), _song_marks]


func _find_song() -> void:
	if _owner == null or not is_instance_valid(_owner) or not _owner.is_inside_tree():
		return
	var current := BossSong.current(_owner.get_tree())
	_song = current if current != null and current.has_pulse() else null
