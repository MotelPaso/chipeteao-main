class_name MythosJudgement
extends MythosMove
## Juicio solar (segunda fase): se alza sobre la arena y la parte en un damero
## de fuego. La mitad de las casillas se llena de fuego y estalla en columnas;
## enseguida le toca a la otra mitad, y así varias rondas, cada una más
## rápida. No se salta y las coberturas no salvan: hay que estar parado en una
## casilla que no esté marcada y cruzar a la de al lado antes de la ronda que
## sigue. La primera ronda marca la casilla donde está el raider. Con
## agresividad hay una ronda más. Cada estallido cae en un paso del pulso de
## la canción (round_step) y el último, si llega pronto, en un compás.

enum Step { WARN, REST }

@export_group("Juicio")
## Rondas con agresividad 0.
@export var rounds: int = 3
## Rondas extra con agresividad 1.
@export var extra_rounds_at_full_aggression: int = 1
## Segundos de aviso de la primera ronda (cada aviso se estira hasta el paso siguiente del pulso, ver round_step).
@export var warn_seconds: float = 1.7
## Multiplicador del aviso de cada ronda respecto de la anterior.
@export_range(0.5, 1.0) var warn_shrink: float = 0.82
## Aviso mínimo de una ronda, en segundos.
@export var warn_floor: float = 1.0
## Cada estallido menos el último cae en un múltiplo de esta fracción de pulso de la canción (0.5 = también en el contratiempo, 1 = solo en el pulso).
@export var round_step: float = 0.5
## Segundos de más que puede esperar el último estallido para caer en el primer pulso de un compás (si no, cae en el pulso siguiente).
@export var downbeat_slack: float = 0.5
## Lado de cada casilla, en metros.
@export var cell_size: float = 12.0
## Daño del estallido a cada raider en pie en una casilla marcada (valor base).
@export var damage: float = 42.0
## Columnas de fuego que se ven por raider en cada estallido (las casillas marcadas más cercanas).
@export var columns_per_raider: int = 4
## Radio y alto de cada columna, en metros.
@export var column_radius: float = 4.4
@export var column_height: float = 9.0
## Metros que se eleva mientras dura.
@export var lift_metres: float = 3.0
## Segundos quieto después del último estallido.
@export var recover: float = 0.6
## Aviso en el HUD al empezar.
@export var announce_text: String = "¡Juicio solar! Sal de las casillas encendidas"
## Sonido de cada aviso y de cada estallido (filas de Sfx.SOUND_LIBRARY).
@export var warn_sfx: StringName = &"judgement_warn"
@export var burst_sfx: StringName = &"judgement_burst"

var _step: Step = Step.WARN
var _timer: float = 0.0
## Aviso que pide la ronda en curso, antes de estirarlo hasta el pulso.
var _warn_wanted: float = 0.0
var _warn_total: float = 0.0
var _rounds_left: int = 0
var _set: int = 0
var _grid: SunGrid = null


func scale_damage(multiplier: float) -> void:
	damage *= multiplier


func begin(target: Node3D) -> void:
	_rounds_left = maxi(aggression_count(rounds, extra_rounds_at_full_aggression), 1)
	_dismiss()
	_grid = SunGrid.make()
	var parent := RunRoot.stage_parent(get_tree())
	(parent if parent != null else boss.get_parent()).add_child(_grid)
	_grid.lay(boss.fight_center(target.global_position), boss.fight_radius(), cell_size,
			randf() * TAU)
	_set = _grid.set_of(target.global_position)
	_warn_wanted = warn_seconds
	boss.rig.set_pose(MythosRig.Pose.NOVA)
	boss.rig.gesture(&"screech")
	boss.rig.set_nova(0.0)
	get_tree().call_group("boss_ui", "announce", announce_text)
	_start_round()


func tick(delta: float) -> bool:
	_timer -= delta
	if _step == Step.REST:
		return _timer <= 0.0
	var charge := 1.0 - clampf(_timer / maxf(_warn_total, 0.01), 0.0, 1.0)
	_grid.warn(_set, charge)
	boss.rig.set_nova(charge)
	boss.rig.lift = lift_metres
	boss.feel.dread(0.35 + 0.5 * charge)
	if _timer <= 0.0:
		_erupt()
	return false


func cancel() -> void:
	_dismiss()
	boss.rig.set_nova(-1.0)
	boss.rig.set_pose(boss.rest_pose())


# --- privados ---------------------------------------------------------------------

## Una ronda: estalla en un paso del pulso; la última, en un compás si llega pronto.
func _start_round() -> void:
	_step = Step.WARN
	_warn_total = on_downbeat(_warn_wanted, downbeat_slack) if _rounds_left <= 1 \
			else on_beat(_warn_wanted, round_step)
	_timer = _warn_total
	Sfx.play(warn_sfx)


## Estallan las casillas marcadas: quema a los raiders en pie que estén en
## una (sin mirar la altura: las columnas no se saltan) y le toca a la otra mitad.
func _erupt() -> void:
	var columns: Array[Vector3] = []
	for raider: Node3D in Coop.alive_players(get_tree()):
		if _grid.is_marked(raider.global_position, _set):
			var health := Health.find_in(raider)
			if health != null and not health.is_dead:
				health.take_damage(damage, false, boss)
		for spot: Vector3 in _grid.nearest_cells(_set, raider.global_position, columns_per_raider):
			if not columns.has(spot):
				columns.append(spot)
	_grid.erupt(_set)
	mark_strike(round_step)
	for spot: Vector3 in columns:
		FireBurst.spawn(Pools.FIRE_BURST_SCENE, boss.floor_point(spot), column_radius,
				column_height)
	_rounds_left -= 1
	var last := _rounds_left <= 0
	boss.rig.gesture(&"slam")
	boss.rig.pop_nova(4.0, 0.4)
	boss.feel.shock(MythosFeel.Shock.CATACLYSM if last else MythosFeel.Shock.HEAVY,
			boss.global_position)
	Sfx.play(burst_sfx)
	if last:
		_dismiss()
		_step = Step.REST
		_timer = recover
		boss.rig.set_nova(-1.0)
		boss.rig.set_pose(boss.rest_pose())
		return
	_set = 1 - _set
	_warn_wanted = maxf(_warn_wanted * warn_shrink, warn_floor)
	_start_round()


func _dismiss() -> void:
	if _grid != null and is_instance_valid(_grid):
		_grid.dismiss()
	_grid = null
