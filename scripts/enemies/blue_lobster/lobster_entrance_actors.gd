class_name LobsterEntranceActors
extends Node
## LOS CUERPOS de la cinemática de la Langosta Azul (hijo Actors de
## LobsterEntrance.tscn): lo que hacen la langosta y el equipo en el fondo del
## mar mientras la cámara corre. Los raiders se esconden mientras el equipo
## «cae» y vuelven a verse al tocar fondo. La langosta nace escondida y hace
## lo que le pide el plano que entra (LobsterEntranceShot.event):
##   bury      espera enterrada bajo su montículo, donde pelea
##   prowl     ronda bajo la arena hacia el equipo, en una curva: solo asoman
##             los ojos y las antenas, como una aleta
##   submerge  se hunde del todo: no queda nada a la vista
##   erupt     sale de la arena de golpe frente al equipo y queda suspendida
##             en lo alto hasta el momento que sigue
##   slam      cae y golpea el suelo
##   dart      retrocede de un coletazo hasta donde pelea
## Durante la cinemática lo que se mueve por la arena es su MODELO (el rig): el
## cuerpo físico no se mueve de donde pelea, y al terminar el modelo está otra
## vez sobre él. La pose y el gesto de cada plano los pone el director.
## release() deja a todos como los quiere la pelea.

@export_group("Ronda bajo la arena")
## Metros entre el equipo y el lugar por donde sale la langosta, sobre la línea que va de donde ella pelea al equipo.
@export var emerge_gap: float = 7.0
## Metros detrás de donde pelea (lejos del equipo) desde los que empieza a rondar.
@export var prowl_back: float = 6.0
## Metros hacia un costado desde los que empieza (negativo = hacia el otro).
@export var prowl_side: float = -14.0
## Metros hacia el costado contrario que se abre la curva antes de enfilar al equipo.
@export var prowl_swing: float = 20.0
## Segundos que tarda en recorrer la curva: tiene que llegar antes del momento `submerge`.
@export var prowl_seconds: float = 3.35
## Metros que va hundida mientras ronda: solo asoman los ojos y las antenas.
@export var prowl_depth: float = 1.2
## Segundos que tarda en hundirse del todo cuando se esconde.
@export var submerge_seconds: float = 0.22

@export_group("Salida de la langosta")
## Metros que la langosta espera enterrada antes de salir.
@export var buried_depth: float = 2.8
## Metros bajo la arena desde los que arranca la salida: su alto en la pose de salida, para que empiece tapada entera.
@export var emerge_depth: float = 6.5
## Segundos que tarda en quedar a ras de la arena.
@export var emerge_seconds: float = 0.14
## Metros que salta al salir.
@export var eruption_height: float = 7.0
## Segundos que tarda en caer desde lo alto. El golpe contra el suelo cae justo en el plano o momento que sigue al de la salida.
@export var fall_seconds: float = 0.18

@export_group("Coletazo hacia atrás")
## Segundos que tarda en llegar hasta donde pelea.
@export var dart_seconds: float = 0.6
## Metros que se levanta del suelo a mitad de camino.
@export var dart_hop: float = 0.35

var _boss: BlueLobster = null
var _rig: LobsterRig = null
## Dónde y cómo estaba el modelo respecto del cuerpo, para devolverlo igual.
var _home: Transform3D = Transform3D.IDENTITY
## Donde pelea (los pies del cuerpo), por donde sale y hacia dónde queda el equipo.
var _fight_spot: Vector3 = Vector3.ZERO
var _emerge_spot: Vector3 = Vector3.ZERO
var _toward: Vector3 = Vector3.BACK
## La curva de la ronda: empieza, se abre y termina por donde sale.
var _prowl_from: Vector3 = Vector3.ZERO
var _prowl_bend: Vector3 = Vector3.ZERO
## Dónde está el modelo ahora, a ras de suelo, y hacia dónde mira.
var _spot: Vector3 = Vector3.ZERO
var _facing: Vector3 = Vector3.BACK
## Segundos que lleva en cada cosa (< 0 = no está en eso).
var _prowling: float = -1.0
var _sinking: float = -1.0
var _erupting: float = -1.0
var _darting: float = -1.0
## Segundos de la salida en que toca el suelo.
var _land_at: float = 1.0
## Los raiders escondidos mientras el equipo «cae».
var _hidden_party: Array[Node3D] = []


## Empieza el fondo del mar: la langosta recién nacida queda escondida y de
## frente al equipo, y los raiders también se esconden. Ya están parados en la
## arena, y la cámara que baja los vería esperándose a sí mismos.
func enter(boss: BlueLobster, party: Array[Node3D]) -> void:
	_boss = boss
	_rig = boss.rig
	_prowling = -1.0
	_sinking = -1.0
	_erupting = -1.0
	_darting = -1.0
	_plan(party)
	# El cuerpo mira al equipo desde ya: así queda cuando empiece la pelea.
	boss.global_rotation.y = atan2(-_toward.x, -_toward.z)
	_home = _rig.transform
	_spot = _fight_spot
	_facing = _toward
	_rig.visible = false
	_rig.fidgets = false
	_rig.set_near_fade(false)
	_rig.add_visual_layer(LobsterEntranceCamera.ISOLATION_LAYER)
	for raider: Node3D in party:
		if is_instance_valid(raider) and raider.visible:
			raider.visible = false
			_hidden_party.append(raider)


## Lo que pide el plano que entra (ver arriba). `span` son los segundos hasta
## el plano o momento siguiente, `fx` los efectos del viaje y `arena` la arena
## del jefe, donde el equipo toca fondo.
func play(event: StringName, span: float, fx: LobsterAbductionFx, arena: BossArena) -> void:
	if event == &"land":
		fx.set_descent(false)
		show_party()
		if arena != null:
			fx.land(arena.spawn_origin())
		return
	if not is_instance_valid(_boss):
		return
	match event:
		&"bury":
			_stop_moving(fx)
			_spot = _fight_spot
			_facing = _toward
			_rig.visible = true
			_rig.sink = buried_depth
			_rig.set_mound(1.0)
			_rig.set_dust(true)
		&"prowl":
			_stop_moving(fx)
			_prowling = 0.0
			_rig.visible = true
			_rig.sink = prowl_depth
			_rig.set_pose(LobsterRig.Pose.TUNNEL)
			_rig.snap_to_pose()
			_rig.set_mound(1.0)
			_rig.set_dust(true)
			fx.set_wake(true)
		&"submerge":
			_prowling = -1.0
			_sinking = 0.0
			_spot = _emerge_spot
			_rig.set_mound(0.0)
			_rig.set_dust(false)
			fx.set_wake(false)
		&"erupt":
			_stop_moving(fx)
			_spot = _emerge_spot
			_facing = _toward
			_erupting = 0.0
			_land_at = maxf(span, emerge_seconds + fall_seconds + 0.05) if is_finite(span) \
					else emerge_seconds + fall_seconds + 0.6
			_rig.visible = true
			_rig.set_dust(false)
			fx.erupt(_floor(_emerge_spot))
		&"slam":
			_erupting = -1.0
			_rig.sink = 0.0
			_rig.lift = 0.0
			_rig.set_mound(0.0)
			fx.slam(_floor(_spot))
		&"dart":
			_darting = 0.0
			_rig.set_dust(true)
			fx.set_wake(true)
			fx.dart_from(_floor(_spot))
	_place()


## Un frame del fondo del mar: la langosta mira a `eye` (la cámara) y sigue con
## lo que esté haciendo. `fx` son los efectos del viaje.
func tick(delta: float, eye: Vector3, fx: LobsterAbductionFx) -> void:
	if not is_instance_valid(_boss):
		return
	if _rig.visible:
		_rig.gaze_at(eye)
	if _prowling >= 0.0:
		_prowling += delta
		_pose_prowl(clampf(_prowling / maxf(prowl_seconds, 0.01), 0.0, 1.0))
	if _sinking >= 0.0:
		_sinking += delta
		var gone := clampf(_sinking / maxf(submerge_seconds, 0.01), 0.0, 1.0)
		_rig.sink = lerpf(prowl_depth, emerge_depth, gone)
		if gone >= 1.0:
			_sinking = -1.0
	if _erupting >= 0.0:
		_erupting += delta
		_pose_eruption(_erupting)
	if _darting >= 0.0:
		_darting += delta
		var along := clampf(_darting / maxf(dart_seconds, 0.01), 0.0, 1.0)
		# Sale disparada y frena al llegar.
		var eased := 1.0 - pow(1.0 - along, 2.5)
		_spot = _emerge_spot.lerp(_fight_spot, eased)
		_rig.lift = dart_hop * sin(along * PI)
		if along >= 1.0:
			_darting = -1.0
			_rig.lift = 0.0
			_rig.set_dust(false)
			fx.set_wake(false)
	_place()
	fx.follow_wake(_floor(_spot))


## Dónde está la langosta ahora, a ras de suelo (donde caen sus efectos).
func boss_spot() -> Vector3:
	return _floor(_spot)


## Vuelven a verse los raiders escondidos.
func show_party() -> void:
	for raider: Node3D in _hidden_party:
		if is_instance_valid(raider):
			raider.visible = true
	_hidden_party.clear()


## Deja al equipo a la vista y a la langosta como la quiere la pelea: sobre
## su cuerpo, a ras de suelo y mirando al frente. Se puede llamar siempre.
func release() -> void:
	show_party()
	_prowling = -1.0
	_sinking = -1.0
	_erupting = -1.0
	_darting = -1.0
	if not is_instance_valid(_boss):
		return
	_rig.transform = _home
	_rig.visible = true
	_rig.fidgets = true
	_rig.sink = 0.0
	_rig.lift = 0.0
	_rig.set_mound(0.0)
	_rig.set_dust(false)
	_rig.set_near_fade(true)
	_rig.gaze_ahead()
	_boss = null


# --- privados ---------------------------------------------------------------------

## Mide la arena: dónde pelea, hacia dónde queda el equipo, por dónde sale y
## la curva por la que ronda.
func _plan(party: Array[Node3D]) -> void:
	_fight_spot = _boss.global_position
	var center := Vector3.ZERO
	var count := 0
	for raider: Node3D in party:
		if is_instance_valid(raider):
			center += raider.global_position
			count += 1
	center = center / float(count) if count > 0 else _fight_spot + Vector3.BACK
	var offset := center - _fight_spot
	offset.y = 0.0
	var gap := offset.length()
	_toward = offset / gap if gap > 0.01 else Vector3.BACK
	# Sale entre donde pelea y el equipo; si están muy cerca, donde pelea.
	_emerge_spot = _fight_spot + _toward * maxf(gap - emerge_gap, 0.0)
	var side := _toward.cross(Vector3.UP)
	_prowl_from = _fight_spot - _toward * prowl_back + side * prowl_side
	_prowl_bend = _fight_spot.lerp(_emerge_spot, 0.5) - side * signf(prowl_side) * prowl_swing


## La ronda cuando lleva `along` (0-1): un punto de la curva y el rumbo con
## que la recorre. Va rápido casi hasta el final y frena al llegar.
func _pose_prowl(along: float) -> void:
	var u := 1.0 - pow(1.0 - along, 1.6)
	_spot = _prowl_point(u)
	var ahead := _prowl_point(minf(u + 0.02, 1.0)) - _prowl_point(maxf(u - 0.02, 0.0))
	ahead.y = 0.0
	if ahead.length_squared() > 0.0001:
		_facing = ahead.normalized()
	if along >= 1.0:
		_prowling = -1.0


func _prowl_point(u: float) -> Vector3:
	return _prowl_from.lerp(_prowl_bend, u).lerp(_prowl_bend.lerp(_emerge_spot, u), u)


## La salida a los `seconds` segundos. Primero sube de corrido desde
## emerge_depth metros bajo la arena hasta quedar a ras; después salta
## eruption_height metros frenando, queda casi quieta en lo alto y cae en
## fall_seconds para tocar el suelo justo en _land_at.
func _pose_eruption(seconds: float) -> void:
	if seconds < emerge_seconds:
		_rig.sink = emerge_depth * (1.0 - seconds / maxf(emerge_seconds, 0.001))
		_rig.lift = 0.0
		return
	_rig.sink = 0.0
	var fall_from := _land_at - fall_seconds
	if seconds < fall_from:
		var up := clampf((seconds - emerge_seconds) / maxf(fall_from - emerge_seconds, 0.001),
				0.0, 1.0)
		_rig.lift = eruption_height * (1.0 - pow(1.0 - up, 3.0))
		return
	var down := clampf((seconds - fall_from) / maxf(fall_seconds, 0.001), 0.0, 1.0)
	_rig.lift = eruption_height * (1.0 - down * down)
	if down >= 1.0:
		_erupting = -1.0
		_rig.lift = 0.0


## Corta lo que estuviera haciendo (el plano que entra pide otra cosa).
func _stop_moving(fx: LobsterAbductionFx) -> void:
	_prowling = -1.0
	_sinking = -1.0
	_erupting = -1.0
	_darting = -1.0
	_rig.lift = 0.0
	fx.set_wake(false)


## Pone el modelo donde está la langosta ahora, mirando hacia donde mira.
func _place() -> void:
	_rig.global_position = _floor(_spot)
	_rig.global_rotation = Vector3(0.0, atan2(-_facing.x, -_facing.z), 0.0)


## `point` a la altura del suelo de la arena.
func _floor(point: Vector3) -> Vector3:
	var terrain := Terrain.find(get_tree())
	if terrain == null:
		return point
	return Vector3(point.x, terrain.height_at(point.x, point.z), point.z)
