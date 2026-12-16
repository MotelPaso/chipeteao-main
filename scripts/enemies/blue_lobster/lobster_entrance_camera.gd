class_name LobsterEntranceCamera
extends Camera3D
## La cámara de la cinemática de la Langosta Azul (nodo Camera de
## LobsterEntrance.tscn). Sus hijos Shot (LobsterEntranceShot) son los planos,
## en orden: la cinemática le dice cuál toca y esta cámara se planta donde ese
## plano pide, sin transición (son cortes), y lo sostiene con su movimiento
## (un empujón, una subida o bajada, un giro, un mecerse), el zoom brusco y el
## temblor del golpe. Dónde va cada plano lo calcula LobsterEntranceFraming.
## Un plano encuadra a la langosta, al equipo, a su primer raider o al centro
## de la arena. Al equipo lo encuadra entero: se aleja lo que haga falta para
## que entren todos los raiders. Con aim_at_boss se para donde dice el plano y
## mira a la langosta: el equipo queda en primer plano. En un plano "aislado"
## solo ve a la langosta contra un fondo oscuro (nodo Backdrop) con su propia
## luz (nodo Light); para eso la langosta suma una capa visual propia
## (ISOLATION_LAYER).
## En los demás planos ve el mundo entero. Tampoco ahí tapa nada a quien
## filma: en el mapa de la etapa cada plano elige el lado y la altura desde
## los que lo sólido no se cruza, y la decoración que cruza la vista se
## esconde mientras dura el plano (LobsterEntranceSight).
## En los últimos segundos puede volver a la cámara del raider (return_to):
## la pelea empieza sin corte.

## Capa visual que solo llevan las piezas de la langosta, el fondo y la luz.
const ISOLATION_LAYER: int = 1 << 19
## Segundos que se le dan al último plano de un acto para medir su movimiento.
const LAST_SHOT_SPAN: float = 2.0
## Metros que la langosta puede moverse antes de volver a esconder lo que se cruza.
const REHIDE_METRES: float = 1.5

@export_group("Temblor")
## Metros que se sacude la cámara con un temblor de 1.
@export var shake_metres: float = 0.22
## Grados que se ladea con un temblor de 1.
@export var shake_roll_degrees: float = 1.6
## Segundos que tarda en asentarse el temblor de un golpe.
@export var shake_seconds: float = 0.5

@export_group("Zoom brusco")
## Segundos que tarda la apertura en llegar a la del plano después de entrar con fov_punch.
@export var fov_punch_seconds: float = 0.22

@export_group("Vista libre")
## Metros que la cámara queda por delante de lo que le tapa la vista en un plano en el mundo.
@export var sight_margin: float = 0.6
## Metros mínimos de la cámara a lo que mira cuando algo la obliga a acercarse.
@export var min_distance: float = 2.0
## Metros alrededor de la línea entre la cámara y lo que filma que quedan libres: la decoración y los enemigos que la cruzan se esconden mientras dura el plano.
@export var sight_clearance: float = 1.0
## La decoración de más de estos metros de radio nunca se esconde (el suelo, una meseta, una formación de roca).
@export var hide_radius_limit: float = 9.0

@export_group("Equipo")
## Metros de aire alrededor del equipo en un plano que lo encuadra.
@export var party_margin: float = 2.5

var _shots: Array[LobsterEntranceShot] = []
var _boss: BlueLobster = null
var _party: Array[Node3D] = []
var _shot: LobsterEntranceShot = null
var _shot_clock: float = 0.0
var _shake: float = 0.0
var _clock: float = 0.0
## Lo que la cámara ve en un plano en el mundo: todo menos la capa propia.
var _world_mask: int = 0
var _framing: LobsterEntranceFraming = null
var _sight: LobsterEntranceSight = null
## Dónde estaba la langosta la última vez que se escondió lo que cruza la vista.
var _hidden_for: Vector3 = Vector3.INF

@onready var _backdrop: MeshInstance3D = $Backdrop
@onready var _light: Light3D = $Light


func _ready() -> void:
	_world_mask = cull_mask & ~ISOLATION_LAYER
	_backdrop.layers = ISOLATION_LAYER
	_light.light_cull_mask = ISOLATION_LAYER
	_backdrop.visible = false
	_light.visible = false
	_sight = LobsterEntranceSight.new(get_tree())
	_sight.clearance = sight_clearance
	_sight.hide_radius_limit = hide_radius_limit
	for child: Node in get_children():
		var shot := child as LobsterEntranceShot
		if shot != null:
			_shots.append(shot)
	_framing = LobsterEntranceFraming.new(get_tree(), _shots)
	_framing.party_margin = party_margin
	_framing.min_distance = min_distance
	_framing.sight_margin = sight_margin


## Los segundos en que entra cada plano o momento del acto `act`, en orden.
func shot_times(act: LobsterEntranceShot.Act) -> PackedFloat32Array:
	var times := PackedFloat32Array()
	for shot: LobsterEntranceShot in _shots:
		if shot.act == act:
			times.append(shot.at_seconds)
	return times


## El plano o momento del acto `act` que toca a los `seconds` segundos de ese
## acto (-1 antes del primero).
func shot_at(act: LobsterEntranceShot.Act, seconds: float) -> int:
	var index := -1
	for candidate: int in _shots.size():
		if _shots[candidate].act == act and seconds >= _shots[candidate].at_seconds:
			index = candidate
	return index


## El primer plano de `act` (-1 si no tiene ninguno).
func first_shot(act: LobsterEntranceShot.Act) -> int:
	var times := shot_times(act)
	return shot_at(act, times[0]) if not times.is_empty() else -1


func shot(index: int) -> LobsterEntranceShot:
	return _shots[index] if index >= 0 and index < _shots.size() else null


## Segundos del acto en que entra el plano o momento que sigue al `index` en su
## acto (INF si es el último).
func next_time(index: int) -> float:
	for next: int in range(index + 1, _shots.size()):
		if _shots[next].act == _shots[index].act:
			return _shots[next].at_seconds
	return INF


## Prepara los planos del acto `act` en el mundo `arena`, con `party` (los
## raiders) y `boss` (null mientras no existe). En un mapa de etapa hay que
## llamarlo ANTES de congelarlo: congelado, el mapa sale de la física y la
## vista libre ya no se puede medir.
func stage(act: LobsterEntranceShot.Act, arena: Node3D, party: Array[Node3D],
		boss: BlueLobster) -> void:
	_sight.clear()
	_party = party
	_boss = boss
	_hidden_for = Vector3.INF
	_framing.stage(arena, party, boss)
	_sight.collect(arena, boss.global_position if boss != null else _framing.party_center(),
			boss)
	_framing.find_clear_views(act, get_world_3d().direct_space_state)


## Corta al plano `index`: la cámara queda plantada ahí desde este frame.
func cut_to(index: int) -> void:
	_sight.show_hidden()
	_shot = shot(index)
	if _shot == null:
		return
	_shot_clock = 0.0
	_shake = _shot.hit_shake
	cull_mask = ISOLATION_LAYER if _shot.isolated else _world_mask
	_backdrop.visible = _shot.isolated
	_light.visible = _shot.isolated
	_place(index)
	_hide_crossing(index)


## Un frame del plano en curso.
func shoot(delta: float) -> void:
	if _shot == null:
		return
	_clock += delta
	_shot_clock += delta
	_shake = move_toward(_shake, 0.0, delta / maxf(shake_seconds, 0.01))
	var index := _shots.find(_shot)
	_place(index)
	# La langosta se movió lejos de donde estaba en el corte: lo que ahora se
	# cruza también se esconde.
	if not _shot.isolated and _framing.films_boss(_shot) and _boss != null \
			and _hidden_for.distance_to(_boss.rig.center_point()) > REHIDE_METRES:
		_hide_crossing(index)


## Lleva la cámara hacia `target` (la del raider): con `weight` en 0 queda
## donde la puso el plano y en 1, igual que ella. Se llama después de shoot().
func return_to(target: Camera3D, weight: float) -> void:
	if target == null or weight <= 0.0:
		return
	var eased := smoothstep(0.0, 1.0, clampf(weight, 0.0, 1.0))
	global_transform = global_transform.interpolate_with(target.global_transform, eased)
	fov = lerpf(fov, target.fov, eased)


## Cuántas cosas escondió el plano en curso para que no tapen a quien filma.
func hidden_count() -> int:
	return _sight.hidden_count()


## Cuántas cosas siguen tapando a quien filma el plano en curso (tiene que
## dar 0): raiders, coberturas de la arena y decoración que no se escondió.
## En un plano con aim_at_boss los raiders van en primer plano a propósito y
## no cuentan.
func blocking_count() -> int:
	if _shot == null or _shot.isolated:
		return 0
	var covers: Array[PackedVector2Array] = []
	var bounds := get_tree().get_first_node_in_group(&"arena_bounds")
	if bounds != null and bounds.has_method(&"cover_outlines"):
		covers = bounds.call(&"cover_outlines")
	var raiders: Array[Node3D] = []
	if _shot.subject == LobsterEntranceShot.Subject.BOSS:
		raiders = _party
	return _sight.blocking(_framing.eyes(_shots.find(_shot)), _framing.targets(_shot), raiders,
			covers)


## Cuántos raiders quedan dentro del cuadro del plano en curso, de cuántos.
func party_in_view() -> Vector2i:
	var seen := 0
	for raider: Node3D in _party:
		if is_instance_valid(raider) and is_position_in_frustum(
				raider.global_position + Vector3.UP * LobsterEntranceFraming.RAIDER_AIM):
			seen += 1
	return Vector2i(seen, _party.size())


## Suma un temblor de `strength` (0-1) al plano en curso.
func shake(strength: float) -> void:
	_shake = clampf(maxf(_shake, strength), 0.0, 1.0)


## Devuelve a la vista lo que el plano en curso escondió (el mundo se va).
func show_hidden() -> void:
	_sight.show_hidden()


## La cinemática terminó: deja de ver solo a la langosta y devuelve lo escondido.
func release() -> void:
	_sight.clear()
	_framing.release()
	_shot = null
	_boss = null
	_party = []
	cull_mask = _world_mask | ISOLATION_LAYER
	_backdrop.visible = false
	_light.visible = false


# --- privados ---------------------------------------------------------------------

## Planta la cámara donde pide el plano `index`, mirando a lo que mira, con
## su mecerse, su temblor y su zoom brusco.
func _place(index: int) -> void:
	var progress := clampf(_shot_clock / maxf(_shot_span(index), 0.1), 0.0, 1.0)
	var at := _framing.camera_point(index, progress)
	# Llevada a mano: dos vaivenes lentos que no van juntos.
	if _shot.sway > 0.0:
		at += global_basis.x * sin(_clock * 1.9) * _shot.sway \
				+ global_basis.y * sin(_clock * 2.7 + 0.8) * _shot.sway * 0.6
	# El temblor: senos que no van juntos, sin tocar ningún RNG.
	var force := _shake * _shake
	var jolt := shake_metres * force
	at += global_basis.x * (sin(_clock * 71.0) + 0.5 * sin(_clock * 113.0 + 0.7)) * jolt \
			+ global_basis.y * (sin(_clock * 53.0 + 1.3) + 0.5 * sin(_clock * 97.0)) * jolt
	global_position = at
	var target := _framing.look_point(_shot)
	if at.distance_squared_to(target) > 0.0001:
		# Mirando casi a plomo hace falta otro "arriba" para no perder el horizonte.
		var steep := absf((target - at).normalized().y) > 0.98
		look_at(target, _framing.front(_shot) if steep else Vector3.UP)
	rotation.z = deg_to_rad(_shot.roll_degrees + shake_roll_degrees * force * sin(_clock * 61.0))
	# El zoom brusco: entra con la apertura corrida y llega a la del plano frenando.
	var punch := 1.0 - clampf(_shot_clock / maxf(fov_punch_seconds, 0.01), 0.0, 1.0)
	fov = clampf(_shot.fov + _shot.fov_punch * punch * punch, 5.0, 150.0)


## Segundos que dura el plano `index`: hasta que entra el siguiente de su acto
## que corta (los momentos que siguen con el mismo plano no lo terminan).
func _shot_span(index: int) -> float:
	if index < 0:
		return LAST_SHOT_SPAN
	for next: int in range(index + 1, _shots.size()):
		if _shots[next].act == _shots[index].act and not _shots[next].continues:
			return _shots[next].at_seconds - _shots[index].at_seconds
	return LAST_SHOT_SPAN


## Esconde lo que cruza la vista del plano `index` (decoración y enemigos).
func _hide_crossing(index: int) -> void:
	if _shot == null or _shot.isolated:
		return
	_sight.hide_crossing(_framing.eyes(index), _framing.targets(_shot), _boss)
	if _boss != null:
		_hidden_for = _boss.rig.center_point()
