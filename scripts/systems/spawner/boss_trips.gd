class_name BossTrips
extends RefCounted
## Los VIAJES de los dos huecos de jefe a la arena propia de su jefe (lo usa
## BossSchedule): la fila de cada hueco en BossArenaCatalog, cuándo empieza
## su presagio, cuándo se pide el viaje, qué hueco lo pidió y si el equipo
## está en camino o allá. Lo que pasa cuando el jefe nace o el viaje termina
## lo decide el horario (on_trip_boss, on_trip_over); aquí solo va el estado
## del viaje de cada hueco. Nada de aquí nombra a un jefe: todo sale de la fila.

## Qué hueco pidió el viaje en curso.
enum Slot { NONE, MINI, STAGE }

# --- edita aquí --------------------------------------------------------------
## Segundos que dura como mínimo un presagio que empieza tarde (otro jefe
## retuvo a este más allá de su hora): con eso el presagio nunca se salta.
## Un presagio que empieza a tiempo dura lo de su fila.
const LATE_OMEN_SECONDS: float = 10.0
# -----------------------------------------------------------------------------

var _spawner: EnemySpawner = null
var _slot: Slot = Slot.NONE
## Por hueco (índice Slot.MINI o Slot.STAGE): su fila (vacía = llega al
## mapa), si ya se leyó, si su presagio empezó y si el equipo está en camino
## o en su arena.
var _encounters: Array[Dictionary] = [{}, {}, {}]
var _read: Array[bool] = [false, false, false]
var _omen_started: Array[bool] = [false, false, false]
var _away: Array[bool] = [false, false, false]
## Segundo de etapa en que termina el presagio de cada hueco: ahí arranca su viaje.
var _omen_ends: Array[float] = [0.0, 0.0, 0.0]
## True si el viaje del jefe de etapa se rindió antes de que naciera: desde
## ahí llega al mapa, por el camino de un jefe sin fila.
var _stage_failed: bool = false


func _init(spawner: EnemySpawner) -> void:
	_spawner = spawner


## La fila del hueco `slot`, o vacía si su jefe llega al mapa.
func encounter(slot: Slot) -> Dictionary:
	if slot == Slot.STAGE and _stage_failed:
		return {}
	if not _read[slot]:
		_read[slot] = true
		var scene := _spawner.mini_boss_scene if slot == Slot.MINI else _spawner.stage_boss_scene
		_encounters[slot] = BossArenaCatalog.for_boss(scene)
	return _encounters[slot]


## Segundos de presagio del hueco `slot`: los de su fila, o 0 sin arena propia.
## Durante el presagio los demás jefes esperan.
func lead(slot: Slot) -> float:
	return maxf(float(encounter(slot).get("omen_seconds", 0.0)), 0.0)


## True desde que empezó el presagio del hueco `slot`.
func omen_started(slot: Slot) -> bool:
	return _omen_started[slot]


## True mientras el equipo está en camino a la arena del hueco `slot`, o en ella.
func is_away(slot: Slot) -> bool:
	return _away[slot]


## El hueco que pidió el viaje en curso.
func slot() -> Slot:
	return _slot


## Un tick del hueco `slot`, cuyo jefe llega a los `due` segundos de etapa:
## su presagio empieza lead() antes (con menos tiempo por delante dura lo que
## quede, y si empieza tarde dura al menos LATE_OMEN_SECONDS: nunca se salta)
## y cuando termina se pide el viaje a `host`, en nombre de `schedule`.
## Devuelve true el tick en que el viaje arrancó; si no pudo empezar (toda la
## party derribada, un fundido en curso) se reintenta en el próximo tick. Una
## arena que no carga no se vuelve a pedir: el jefe de etapa llega entonces
## al mapa.
func tick(slot: Slot, host: BossArenaHost, schedule: RefCounted, due: float) -> bool:
	var row := encounter(slot)
	var now := RunState.stage_time
	if not _omen_started[slot]:
		if now < due - lead(slot):
			return false
		_omen_started[slot] = true
		_omen_ends[slot] = due
		if now >= due:
			_omen_ends[slot] = now + minf(lead(slot), LATE_OMEN_SECONDS)
		host.begin_omen(row, maxf(_omen_ends[slot] - now, 0.0))
	if now < _omen_ends[slot]:
		return false
	_slot = slot
	_away[slot] = true
	if host.begin_trip(row, schedule):
		return true
	_slot = Slot.NONE
	_away[slot] = false
	if slot == Slot.STAGE and host.cannot_reach(row):
		give_up_stage()
	return false


## BossArenaHost terminó el viaje sin cambiar de etapa: el equipo no está
## fuera. Devuelve el hueco que lo había pedido.
func trip_over() -> Slot:
	var slot := _slot
	_slot = Slot.NONE
	if slot != Slot.NONE:
		_away[slot] = false
	return slot


## El viaje del jefe de etapa se rindió antes de que naciera: llega al mapa.
func give_up_stage() -> void:
	_stage_failed = true
	# Línea de log para los soaks: desde aquí el jefe de etapa llega al mapa.
	print("BossSchedule: stage boss trip gave up at %.1fs; it comes to the map"
			% RunState.stage_time)


## Interruptor del harness (BONK_MINI_BOSS_AGAIN): el hueco del minijefe
## vuelve a empezar desde su presagio.
func reset_mini() -> void:
	_omen_started[Slot.MINI] = false
	_away[Slot.MINI] = false
