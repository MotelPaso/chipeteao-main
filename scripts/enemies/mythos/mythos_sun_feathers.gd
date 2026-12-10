class_name MythosSunFeathers
extends Node
## Las PLUMAS SOLARES de la pelea con Mythos (nodo Feathers de Mythos.tscn):
## lo que el jugador hace para pegarle de vuelta. Cada vez que Mythos termina
## un ataque se le caen unas plumas doradas que quedan flotando en la arena
## un rato; un raider en pie que toca una la junta. Cuando el equipo juntó
## las que hacen falta, sale el GOLPE SOLAR (MythosStagger.strike): le corta
## el ataque, barre sus proyectiles y le saca vida. La barra del jefe muestra
## la cuenta: BossBar le lee charge_changed, charge_have y charge_need a este
## nodo, que Mythos le entrega con charge_source().
## Las plumas son doradas en las dos fases: el dorado es del jugador.

## Cuántas plumas lleva juntadas el equipo y cuántas hacen falta.
signal charge_changed(have: int, need: int)

@export_group("Plumas")
## Plumas que caen cada vez que termina un ataque.
@export var per_attack: int = 2
## Plumas vivas a la vez, como mucho (las que no caben no caen).
@export var max_live: int = 6
## Segundos que una pluma espera en la arena antes de deshacerse.
@export var lifetime: float = 12.0
## Metros desde un raider a los que cae cada pluma, como mínimo y como máximo.
@export var distance_min: float = 8.0
@export var distance_max: float = 18.0
## Metros a los que un raider en pie la junta.
@export var collect_radius: float = 2.0
## Segundos que dura la onda dorada que deja al juntarla.
@export var collect_pop_seconds: float = 0.4
## Sonido al juntar una (fila de Sfx.SOUND_LIBRARY).
@export var collect_sfx: StringName = &"sun_feather"
## Aviso del HUD la primera vez que caen plumas en la pelea (el %d son las que hacen falta).
@export var hint_text: String = "Junta %d plumas doradas para el golpe solar"

@export_group("Golpe solar")
## Plumas que hacen falta para el golpe solar, con un raider solo.
@export var needed: int = 5
## Plumas extra que hacen falta por cada raider además del primero.
@export var extra_needed_per_player: int = 2

var _boss: Mythos = null
var _have: int = 0
## Cada pluma viva: su marca y los segundos que le quedan.
var _marks: Array[SunMark] = []
var _left := PackedFloat32Array()
var _hinted: bool = false


func _ready() -> void:
	_boss = get_parent() as Mythos


## Plumas que lleva juntadas el equipo.
func charge_have() -> int:
	return _have


## Plumas que hacen falta para el golpe solar.
func charge_need() -> int:
	return maxi(needed + extra_needed_per_player * maxi(Coop.player_count - 1, 0), 1)


## Mythos terminó el ataque `move`: se le caen plumas (el hostigamiento de
## fondo y el despegue no cuentan).
func attack_ended(move: MythosMove) -> void:
	if move == null or move is MythosHarass or move is MythosTakeoff:
		return
	var raiders := Coop.alive_players(get_tree())
	if raiders.is_empty():
		return
	for index: int in per_attack:
		if _marks.size() >= max_live:
			return
		var anchor := raiders[randi() % raiders.size()].global_position
		var angle := randf() * TAU
		var at := _boss.safe_point(anchor + Vector3(cos(angle), 0.0, sin(angle))
				* randf_range(distance_min, distance_max))
		_marks.append(SunMark.feather(self, at))
		_left.append(lifetime)
	if not _hinted and not _marks.is_empty():
		_hinted = true
		get_tree().call_group("boss_ui", "announce", hint_text % charge_need())


## Un frame de pelea: las plumas envejecen y un raider en pie que toca una la junta.
func tick(delta: float) -> void:
	if _marks.is_empty():
		return
	var raiders := Coop.alive_players(get_tree())
	for index: int in range(_marks.size() - 1, -1, -1):
		var mark := _marks[index]
		_left[index] -= delta
		var taken := false
		if is_instance_valid(mark):
			for raider: Node3D in raiders:
				var offset := raider.global_position - mark.global_position
				offset.y = 0.0
				if offset.length_squared() <= collect_radius * collect_radius:
					taken = true
					break
		if taken or _left[index] <= 0.0 or not is_instance_valid(mark):
			if is_instance_valid(mark):
				if taken:
					SunMark.pop(self, mark.global_position, collect_radius, collect_pop_seconds)
				mark.dismiss()
			_marks.remove_at(index)
			_left.remove_at(index)
		if taken:
			_collect()


## Deshace las plumas que quedan (Mythos cae en cenizas o muere). La cuenta se conserva.
func clear() -> void:
	for mark: SunMark in _marks:
		if is_instance_valid(mark):
			mark.dismiss()
	_marks.clear()
	_left.clear()


# --- privados ---------------------------------------------------------------------

func _collect() -> void:
	_have += 1
	var need := charge_need()
	Sfx.play(collect_sfx)
	if _have >= need:
		_have = 0
		charge_changed.emit(_have, need)
		_boss.stagger.strike()
		return
	charge_changed.emit(_have, need)
