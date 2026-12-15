class_name LobsterMines
extends Node
## Las minas del cementerio de barcos (nodo Mines de BlueLobster.tscn): la
## mecánica con que el equipo le rompe el caparazón a la Langosta Azul. Al
## empezar la pelea bajan unas minas viejas al claro (SeaMine) y, cuando
## faltan, baja otra cada tanto. A los raiders no les hacen nada; si la
## LANGOSTA toca una con el cuerpo o con un golpe (un pinzazo, la caída del
## Salto, la Embestida, el Coletazo, una salida de la Emboscada, un géiser),
## la mina estalla. Si la langosta queda dentro del estallido, le saca vida y
## le abre una grieta en el caparazón (nodo Shell). El Remolino las arrastra
## hacia ella. El juego del equipo: ponerse detrás de una mina para que su
## ataque le pase por encima.
## Contrato por nombre para el harness: grupo SeaMine.GROUP y la línea
## "<título> mine:".

@export_group("Minas")
## Escena de una mina.
@export var mine_scene: PackedScene = preload("res://scenes/enemies/blue_lobster/SeaMine.tscn")
## Minas a la vez en el claro, como mucho.
@export var max_mines: int = 3
## Pulsos de la canción entre una mina nueva y la siguiente (si falta alguna).
@export var respawn_beats: float = 16.0
## Metros desde el centro del claro entre los que caen las minas.
@export var ring_min: float = 8.0
@export var ring_max: float = 34.0
## Metros que cada mina nueva guarda con la langosta, con cada raider y con las otras minas.
@export var keep_from_boss: float = 9.0
@export var keep_from_raiders: float = 4.0
@export var keep_apart: float = 10.0
## Metros entre el cuerpo de la langosta (cabeza, centro, cola o una pinza) y una mina para que estalle.
@export var contact_radius: float = 2.0
## Metros del estallido: si la langosta queda dentro, le abre una grieta.
@export var blast_radius: float = 6.0
## Sonido del estallido (fila de Sfx.SOUND_LIBRARY).
@export var blast_sfx: StringName = &"sea_mine_blast"
## Aviso del HUD al empezar la pelea, para quien no sabe cómo se le rompe el caparazón (vacío = sin aviso).
@export var start_hint_text: String = "Haz que pise las minas: le rompen el caparazón"

var _boss: BlueLobster = null
var _mines: Array[SeaMine] = []
var _respawn_left: float = 0.0
var _active: bool = false


## La pelea empieza: bajan las primeras minas.
func begin(boss: BlueLobster) -> void:
	_boss = boss
	_active = boss.boss_field() != null and mine_scene != null
	if not _active:
		return
	refill()
	_respawn_left = _beats(respawn_beats)
	if not start_hint_text.is_empty():
		boss.get_tree().call_group("boss_ui", "announce", start_hint_text)


## Un frame de pelea: baja una mina si falta y hace estallar las que la
## langosta toca con el cuerpo.
func tick(delta: float) -> void:
	if not _active:
		return
	_prune()
	if _mines.size() < max_mines:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			_respawn_left = _beats(respawn_beats)
			_drop_one()
	if _boss.rig.lift > 1.5 or _boss.rig.sink > 0.5:
		# En el aire (el Salto) o bajo tierra (la Emboscada) no las toca.
		return
	var parts := [_boss.global_position, _boss.core_point(), _boss.rig.tail_point(),
			_boss.rig.claw_point(true), _boss.rig.claw_point(false)]
	for mine: SeaMine in _mines.duplicate():
		if not mine.is_armed():
			continue
		for part: Vector3 in parts:
			if _flat_distance(part, mine.global_position) <= contact_radius:
				_detonate(mine, &"body")
				break


## Baja minas hasta llenar max_mines (al empezar y cuando se le rompe el caparazón).
func refill() -> void:
	if not _active:
		return
	_prune()
	for _index: int in maxi(max_mines - _mines.size(), 0):
		_drop_one()


## Un golpe de suelo de la langosta en `spots` (radio `radius`): estallan
## las minas que alcanza.
func struck(spots: Array[Vector3], radius: float) -> void:
	if not _active:
		return
	for mine: SeaMine in _mines.duplicate():
		if not mine.is_armed():
			continue
		for spot: Vector3 in spots:
			if _flat_distance(spot, mine.global_position) <= radius:
				_detonate(mine, &"strike")
				break


## La langosta cruzó de `from` a `to` arrasando `half_width` metros a cada lado.
func struck_along(from: Vector3, to: Vector3, half_width: float) -> void:
	if not _active:
		return
	var span := Vector2(to.x - from.x, to.z - from.z)
	for mine: SeaMine in _mines.duplicate():
		if not mine.is_armed():
			continue
		var offset := Vector2(mine.global_position.x - from.x, mine.global_position.z - from.z)
		var along := clampf(offset.dot(span) / maxf(span.length_squared(), 0.0001), 0.0, 1.0)
		if offset.distance_to(span * along) <= half_width + contact_radius * 0.5:
			_detonate(mine, &"charge")


## El Remolino: arrastra hacia `center` las minas a menos de `reach` metros.
func drift_toward(center: Vector3, speed: float, reach: float, delta: float) -> void:
	for mine: SeaMine in _mines:
		if not mine.is_armed():
			continue
		var offset := Vector3(center.x - mine.global_position.x, 0.0,
				center.z - mine.global_position.z)
		var distance := offset.length()
		if distance > reach or distance < 0.1:
			continue
		mine.drift(offset / distance * minf(speed * delta, distance))


## La langosta murió: las minas que quedan se hunden sin estallar.
func clear() -> void:
	_active = false
	for mine: SeaMine in _mines:
		if is_instance_valid(mine):
			mine.sink_away()
	_mines.clear()


# --- privados ---------------------------------------------------------------------

func _detonate(mine: SeaMine, cause: StringName) -> void:
	var at := mine.global_position
	mine.explode()
	_mines.erase(mine)
	_boss.sea_fx.mine_blast(at)
	_boss.feel.shock(LobsterFeel.Shock.HEAVY, at)
	Sfx.play(blast_sfx)
	# Si la tocó con el cuerpo, el estallido le llega siempre; un golpe suyo
	# que la alcanzó de lejos (un géiser) solo si ella queda cerca.
	var reached := cause == &"body" \
			or _flat_distance(_boss.global_position, at) <= blast_radius \
			or _flat_distance(_boss.core_point(), at) <= blast_radius
	if reached:
		_boss.shell.crack(at)
	# Línea de log para los soaks: qué la hizo estallar y si le llegó.
	print("%s mine: cause=%s hit=%s at %.1fs" % [_boss.boss_title, cause, reached,
			RunState.stage_time])


## Baja una mina en un lugar libre del claro, lejos de la langosta, de los
## raiders y de las otras minas.
func _drop_one() -> void:
	var field := _boss.boss_field()
	if field == null:
		return
	var center := field.global_position
	for _try: int in 24:
		var angle := randf() * TAU
		var distance := lerpf(ring_min, ring_max, sqrt(randf()))
		var xz := Vector2(center.x + cos(angle) * distance, center.z + sin(angle) * distance)
		if not field.can_place(xz, 1.5) or not _keeps_clear(xz):
			continue
		var mine := mine_scene.instantiate() as SeaMine
		var parent := RunRoot.stage_parent(get_tree())
		if parent == null:
			parent = _boss.get_parent()
		parent.add_child(mine)
		mine.global_position = _boss.floor_point(Vector3(xz.x, center.y, xz.y))
		_mines.append(mine)
		return


func _keeps_clear(xz: Vector2) -> bool:
	if xz.distance_to(Vector2(_boss.global_position.x, _boss.global_position.z)) < keep_from_boss:
		return false
	for raider: Node3D in Coop.alive_players(get_tree()):
		if xz.distance_to(Vector2(raider.global_position.x, raider.global_position.z)) \
				< keep_from_raiders:
			return false
	for mine: SeaMine in _mines:
		if xz.distance_to(Vector2(mine.global_position.x, mine.global_position.z)) < keep_apart:
			return false
	return true


func _prune() -> void:
	for index: int in range(_mines.size() - 1, -1, -1):
		if not is_instance_valid(_mines[index]) or not _mines[index].is_inside_tree():
			_mines.remove_at(index)


func _beats(count: float) -> float:
	if _boss != null and _boss.beat != null:
		return _boss.beat.beats(count)
	return count * 60.0 / LobsterMove.FALLBACK_BPM


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
