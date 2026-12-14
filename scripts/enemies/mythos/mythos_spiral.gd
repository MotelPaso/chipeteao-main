class_name MythosSpiral
extends MythosMove
## Espiral de brasas (segunda fase): se alza girando sobre sí mismo y suelta
## orbes en varios brazos que rotan y se abren por toda la arena, mientras
## cada tanto le lanza un abanico de dardos a cada raider. Los brazos aceleran
## y frenan su giro, así los huecos entre ellos se abren y se cierran: se
## esquiva caminando con un hueco y saltando los dardos (los orbes no se
## saltan; una cobertura frena las dos cosas). Con agresividad salen más
## brazos y dura más. A tiempo con la canción: el primer orbe y cada abanico
## salen en un pulso, y cada tanda de orbes en un paso del pulso (orb_step).

@export_group("Espiral")
## Segundos de carga antes del primer orbe (se estira hasta el pulso siguiente de la canción).
@export var windup: float = 0.9
## Segundos que dura, con agresividad 0.
@export var seconds: float = 6.5
## Multiplicador de la duración con agresividad 1.
@export var seconds_at_full_aggression: float = 1.35
## Brazos con agresividad 0.
@export var arms: int = 5
## Brazos extra con agresividad 1.
@export var extra_arms_at_full_aggression: int = 2
## Segundos entre un orbe y el siguiente de cada brazo, como mínimo (se estira hasta el paso siguiente del pulso, ver orb_step).
@export var step_seconds: float = 0.1
## Cada tanda de orbes sale en un múltiplo de esta fracción de pulso de la canción (0.25 = en cada cuarto de pulso).
@export var orb_step: float = 0.25
## Grados que giran los brazos entre un orbe y el siguiente.
@export var turn_degrees: float = 5.2
## Cuánto oscila ese giro, en grados (los brazos se abren y se cierran).
@export var sway_degrees: float = 4.0
## Segundos de cada vaivén del giro.
@export var sway_seconds: float = 3.2
## Metros por segundo de cada orbe.
@export var orb_speed: float = 7.0
## Radio de cada orbe, en metros.
@export var orb_radius: float = 0.5
## Metros que recorre cada orbe.
@export var reach: float = 58.0
## Daño de cada orbe (valor base).
@export var orb_damage: float = 14.0
## Metros que se eleva mientras dura.
@export var lift_metres: float = 2.6
## Segundos quieto después del último orbe.
@export var recover: float = 0.6
## Sonido de la espiral, cada tanto (fila de Sfx.SOUND_LIBRARY).
@export var launch_sfx: StringName = &"spiral_pulse"
## Cada cuántas tandas suena (con orb_step 0.25, 4 = una vez por pulso).
@export var sfx_every: int = 8

@export_group("Dardos apuntados")
## Segundos entre un abanico de dardos y el siguiente, como mínimo (se estira hasta el pulso siguiente de la canción; 0 = ninguno).
@export var dart_interval: float = 1.4
## Dardos de cada abanico.
@export var darts: int = 5
## Ancho de cada abanico, en grados.
@export var dart_spread_degrees: float = 30.0
## Metros por segundo de cada dardo.
@export var dart_speed: float = 15.0
## Radio de cada dardo, en metros.
@export var dart_radius: float = 0.34
## Daño de cada dardo (valor base).
@export var dart_damage: float = 12.0
## Segundos que se adelanta al raider para apuntar.
@export var dart_lead_seconds: float = 0.7
## Tope de ese adelanto, en metros, para un raider a velocidad base.
@export var dart_max_lead: float = 5.0

var _timer: float = 0.0
var _windup_total: float = 0.0
var _left: float = 0.0
var _total: float = 0.0
var _step_left: float = 0.0
var _dart_left: float = 0.0
var _angle: float = 0.0
var _turn: float = 1.0
var _shots: int = 0
var _recovering: bool = false


func scale_damage(multiplier: float) -> void:
	orb_damage *= multiplier
	dart_damage *= multiplier


func begin(_target: Node3D) -> void:
	_windup_total = on_beat(windup)
	_timer = _windup_total
	_total = seconds * aggression_lerp(1.0, seconds_at_full_aggression)
	_left = _total
	_step_left = 0.0
	# El primer abanico sale en un pulso, pasado un poco más de medio intervalo.
	_dart_left = on_beat(_windup_total + dart_interval * 0.6) - _windup_total
	_angle = randf() * TAU
	_turn = -_turn
	_shots = 0
	_recovering = false
	boss.rig.set_pose(MythosRig.Pose.CAST)
	boss.rig.gesture(&"spin")
	boss.rig.set_nova(0.25)


func tick(delta: float) -> bool:
	_timer -= delta
	if _recovering:
		return _timer <= 0.0
	var charge := 1.0 - clampf(_timer / maxf(_windup_total, 0.01), 0.0, 1.0)
	boss.rig.lift = lift_metres * charge
	if _timer > 0.0:
		boss.feel.dread(charge * 0.5)
		return false
	_left -= delta
	_step_left -= delta
	boss.feel.dread(0.4)
	if _step_left <= 0.0:
		_volley()
		_step_left = on_beat(step_seconds, orb_step)
	_tick_darts(delta)
	if _left <= 0.0:
		_recovering = true
		_timer = recover
		boss.rig.set_nova(-1.0)
		boss.rig.set_pose(boss.rest_pose())
	return false


func cancel() -> void:
	boss.rig.set_nova(-1.0)
	boss.rig.set_pose(boss.rest_pose())


## Un orbe por brazo, y los brazos giran un paso (que va y viene).
func _volley() -> void:
	var count := maxi(aggression_count(arms, extra_arms_at_full_aggression), 1)
	var origin := boss.floor_point(boss.global_position)
	var field := boss.bullets()
	for index: int in count:
		var angle := _angle + TAU * float(index) / float(count)
		field.shoot(origin, Vector3(cos(angle), 0.0, sin(angle)), orb_speed, orb_damage,
				orb_radius, reach)
	mark_strike(orb_step)
	var sway := sin(TAU * (_total - _left) / maxf(sway_seconds, 0.1))
	_angle += deg_to_rad(turn_degrees + sway_degrees * sway) * _turn
	_shots += 1
	if _shots % maxi(sfx_every, 1) == 1:
		# Sigue girando sobre sí mismo mientras dura.
		boss.rig.gesture(&"spin")
		Sfx.play(launch_sfx)


## Cada tanto, un abanico de dardos adonde va cada raider en pie.
func _tick_darts(delta: float) -> void:
	if dart_interval <= 0.0:
		return
	_dart_left -= delta
	if _dart_left > 0.0:
		return
	_dart_left = on_beat(dart_interval)
	mark_strike()
	var origin := boss.floor_point(boss.global_position)
	for raider: Node3D in Coop.alive_players(get_tree()):
		var aim := MythosBolts.predicted(raider, dart_lead_seconds, dart_max_lead) - origin
		aim.y = 0.0
		if aim.length_squared() > 0.01:
			boss.bullets().fan(origin, aim, darts, deg_to_rad(dart_spread_degrees), dart_speed,
					dart_damage, dart_radius, reach)
