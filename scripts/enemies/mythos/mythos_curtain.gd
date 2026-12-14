class_name MythosCurtain
extends MythosMove
## Cortina de fuego: cruza el borde de la arena de punta a punta dejando una
## pared de orbes que, un instante después, avanza y barre la arena entera.
## Cada cortina trae unos pocos huecos (uno siempre al alcance del raider):
## hay que encontrar el hueco y cruzarla. Tiende varias seguidas, cada una
## desde otro lado, y se cruzan en el medio. Los orbes no se saltan; una
## cobertura los frena. Con agresividad tiende una cortina más. Cada
## cortina arranca en un paso del pulso de la canción (go_step): la tiende
## lo justo más despacio para llegar.

enum Step { APPROACH, LAY, REST }

@export_group("Cortina")
## Cortinas con agresividad 0.
@export var walls: int = 2
## Cortinas extra con agresividad 1.
@export var extra_walls_at_full_aggression: int = 1
## Segundos que tarda en volar hasta donde empieza cada cortina.
@export var approach_seconds: float = 0.55
## Segundos que tarda en tenderla, volando de punta a punta, como mínimo (se estira para que la cortina arranque en el paso siguiente del pulso, ver go_step).
@export var lay_seconds: float = 0.85
## Segundos que la cortina espera, ya tendida, antes de avanzar.
@export var hold_seconds: float = 0.5
## Metros por segundo a los que avanza.
@export var wall_speed: float = 11.5
## Metros del centro de la arena a los que la tiende (nunca más allá del borde).
@export var start_distance: float = 44.0
## Grados entre el rumbo de una cortina y el de la siguiente.
@export var turn_degrees: float = 115.0
## Metros entre un orbe y el siguiente (menos que su ancho más el de un raider: no se pasa entre dos).
@export var spacing: float = 1.7
## Radio de cada orbe, en metros.
@export var orb_radius: float = 0.6
## Huecos de cada cortina.
@export var gaps: int = 2
## Ancho de cada hueco, en metros.
@export var gap_width: float = 6.5
## Uno de los huecos queda como mucho a estos metros de la línea por donde le llegaría al raider.
@export var gap_near_target: float = 9.0
## Daño de cada orbe (valor base).
@export var orb_damage: float = 20.0
## Segundos quieto después de la última cortina.
@export var recover: float = 0.5
## Sonido al empezar a tender cada cortina (fila de Sfx.SOUND_LIBRARY).
@export var lay_sfx: StringName = &"curtain_lay"
## Sonido cuando la cortina arranca (fila de Sfx.SOUND_LIBRARY).
@export var go_sfx: StringName = &"curtain_go"
## Cada cortina arranca en un múltiplo de esta fracción de pulso de la canción (0.5 = también en el contratiempo, 1 = solo en el pulso).
@export var go_step: float = 0.5

var _step: Step = Step.APPROACH
var _target: Node3D = null
var _timer: float = 0.0
var _walls_left: int = 0
var _center: Vector3 = Vector3.ZERO
var _radius: float = 30.0
## Hacia dónde avanza la cortina en curso y a lo largo de qué línea se tiende.
var _heading: Vector3 = Vector3.FORWARD
var _along: Vector3 = Vector3.RIGHT
var _from: Vector3 = Vector3.ZERO
var _line_start: Vector3 = Vector3.ZERO
var _half: float = 0.0
var _out: float = 0.0
## Centros de los huecos, en metros a lo largo de la línea desde su medio.
var _holes := PackedFloat32Array()
var _laid: int = 0
var _turn: float = 1.0
var _go_sounded: bool = false
## Segundos que tarda en tenderse la cortina en curso.
var _lay_total: float = 0.0
## Cuánto falta para que arranque la última cortina tendida (si falta).
var _go_left: float = 0.0
var _go_pending: bool = false


func scale_damage(multiplier: float) -> void:
	orb_damage *= multiplier


func begin(target: Node3D) -> void:
	_target = target
	_walls_left = maxi(aggression_count(walls, extra_walls_at_full_aggression), 1)
	_center = boss.fight_center(target.global_position)
	_radius = boss.fight_radius()
	_turn = 1.0 if randf() < 0.5 else -1.0
	_go_pending = false
	# La primera viene desde el lado donde está él.
	var across := _center - boss.global_position
	across.y = 0.0
	if across.length_squared() < 4.0:
		across = target.global_position - boss.global_position
		across.y = 0.0
	_plan(across.normalized() if across.length_squared() > 0.01 else Vector3.FORWARD)


func tick(delta: float) -> bool:
	_timer -= delta
	_tick_go(delta)
	match _step:
		Step.APPROACH:
			var t := 1.0 - clampf(_timer / maxf(approach_seconds, 0.01), 0.0, 1.0)
			boss.glide_to(_from.lerp(_line_start, t * t * (3.0 - 2.0 * t)))
			if _timer <= 0.0:
				_step = Step.LAY
				# La tiende lo justo más despacio para que arranque en un paso del pulso.
				_lay_total = maxf(on_beat(lay_seconds + hold_seconds, go_step) - hold_seconds,
						0.05)
				_timer = _lay_total
				_laid = 0
				boss.face_along(_along)
				boss.rig.set_trail(true)
				Sfx.play(lay_sfx)
		Step.LAY:
			var t := 1.0 - clampf(_timer / maxf(_lay_total, 0.01), 0.0, 1.0)
			# Arranca y frena con suavidad: la recorre más rápido por el medio.
			var done := t * t * (3.0 - 2.0 * t)
			boss.glide_to(_line_start + _along * (_half * 2.0 * done))
			_lay_up_to(done)
			if _timer <= 0.0:
				_after_wall()
		Step.REST:
			if not _go_sounded and _timer <= recover:
				_go_sounded = true
				Sfx.play(go_sfx)
			return _timer <= 0.0
	return false


func cancel() -> void:
	boss.rig.set_trail(false)
	boss.face_along(Vector3.ZERO)
	boss.rig.set_pose(boss.rest_pose())


## Traza una cortina que avanza hacia `heading`: la línea donde se tiende, de
## borde a borde, y sus huecos.
func _plan(heading: Vector3) -> void:
	_walls_left -= 1
	_heading = heading
	_along = Vector3(-heading.z, 0.0, heading.x)
	_out = minf(start_distance, _radius - 4.0)
	_half = sqrt(maxf(_radius * _radius - _out * _out, 1.0)) - 1.0
	var middle := _center - _heading * _out
	_line_start = boss.floor_point(middle - _along * _half)
	_holes.clear()
	var beside := 0.0
	if is_instance_valid(_target) and _target.is_inside_tree():
		beside = (_target.global_position - middle).dot(_along)
	var room := maxf(_half - gap_width, 0.0)
	_holes.append(clampf(beside + randf_range(-gap_near_target, gap_near_target), -room, room))
	for extra: int in maxi(gaps - 1, 0):
		var at := randf_range(-room, room)
		# Lejos del primero: dos huecos pegados serían uno solo.
		if absf(at - _holes[0]) < gap_width * 2.0:
			at = _holes[0] + gap_width * 2.5 * (1.0 if _holes[0] < 0.0 else -1.0)
		_holes.append(at)
	_from = boss.global_position
	_timer = approach_seconds
	_step = Step.APPROACH
	_go_sounded = false
	boss.face_along(_line_start - _from)
	boss.rig.set_pose(MythosRig.Pose.GLIDE)
	boss.rig.gesture(&"screech")


## Deja los orbes que tocan hasta la fracción `done` del recorrido: esperan
## donde nacen y arrancan todos juntos cuando la cortina queda tendida.
func _lay_up_to(done: float) -> void:
	var slots := int(_half * 2.0 / maxf(spacing, 0.1)) + 1
	var until := mini(int(done * float(slots)) + 1, slots)
	var field := boss.bullets()
	while _laid < until:
		var offset := -_half + spacing * float(_laid)
		_laid += 1
		if _in_hole(offset):
			continue
		var from := _center - _heading * _out + _along * offset
		from.y = _line_start.y
		# Hasta el borde de enfrente: la cuerda del círculo por ese punto.
		var reach := _out + sqrt(maxf(_radius * _radius - offset * offset, 0.0))
		field.shoot(from, _heading, wall_speed, orb_damage, orb_radius, reach,
				BulletField.Style.ORB, false, maxf(_timer, 0.0) + hold_seconds, 0.0, 0.0, true)


## Anota el golpe cuando arranca la cortina tendida.
func _tick_go(delta: float) -> void:
	if not _go_pending:
		return
	_go_left -= delta
	if _go_left <= 0.0:
		_go_pending = false
		mark_strike(go_step)


func _in_hole(offset: float) -> bool:
	for hole: float in _holes:
		if absf(offset - hole) <= gap_width * 0.5:
			return true
	return false


## La cortina que acaba de tender arranca hold_seconds después de que se
## terminó de tender (lo que se pasó este frame ya corre).
func _after_wall() -> void:
	_go_left = hold_seconds + _timer
	_go_pending = true
	boss.rig.set_trail(false)
	boss.feel.shock(MythosFeel.Shock.LIGHT, boss.global_position)
	if _walls_left > 0:
		_plan(_heading.rotated(Vector3.UP, deg_to_rad(turn_degrees) * _turn))
		return
	_step = Step.REST
	_timer = recover + hold_seconds
	boss.face_along(Vector3.ZERO)
	boss.rig.set_pose(boss.rest_pose())
