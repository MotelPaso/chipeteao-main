class_name MythosCorona
extends MythosMove
## Corona solar: se alza, carga un sol sobre la cabeza y suelta anillos de
## orbes que se abren por toda la arena, uno tras otro. Cada anillo trae
## huecos, y los huecos giran de un anillo al siguiente: se esquiva corriendo
## con el hueco o esperando al que viene. Los orbes no se saltan; una
## cobertura los frena. Con agresividad salen más anillos y más seguidos.
## El primer anillo sale en un pulso de la canción y los demás en un paso
## del pulso (ring_step).

enum Step { CHARGE, RINGS, REST }

@export_group("Corona")
## Segundos de carga antes del primer anillo, con agresividad 0 (se estira hasta el pulso siguiente de la canción).
@export var windup: float = 1.1
## Multiplicador de la carga con agresividad 1.
@export var windup_at_full_aggression: float = 0.7
## Anillos con agresividad 0.
@export var rings: int = 5
## Anillos extra con agresividad 1.
@export var extra_rings_at_full_aggression: int = 3
## Segundos entre un anillo y el siguiente, como mínimo, con agresividad 0 (se estira hasta el paso siguiente del pulso, ver ring_step).
@export var ring_interval: float = 0.85
## Multiplicador de esa espera con agresividad 1.
@export var ring_interval_at_full_aggression: float = 0.72
## Orbes de un anillo entero (los huecos le sacan algunos).
@export var orbs: int = 40
## Huecos de cada anillo.
@export var gaps: int = 3
## Ancho de cada hueco, en grados.
@export var gap_degrees: float = 30.0
## Grados que giran los huecos de un anillo al siguiente.
@export var gap_turn_degrees: float = 38.0
## Grados entre el raider y el hueco más cercano del primer anillo.
@export var first_gap_degrees: float = 55.0
## Metros por segundo a los que se abre cada anillo.
@export var orb_speed: float = 9.5
## Radio de cada orbe, en metros.
@export var orb_radius: float = 0.55
## Metros que recorre cada orbe.
@export var reach: float = 62.0
## Daño de cada orbe (valor base).
@export var orb_damage: float = 16.0
## Metros que se eleva mientras carga.
@export var lift_metres: float = 2.2
## Segundos quieto después del último anillo.
@export var recover: float = 0.5
## Sonido de la carga (fila de Sfx.SOUND_LIBRARY).
@export var charge_sfx: StringName = &"corona_charge"
## Sonido de cada anillo (fila de Sfx.SOUND_LIBRARY).
@export var ring_sfx: StringName = &"corona_ring"
## Cada anillo después del primero sale en un múltiplo de esta fracción de pulso de la canción (0.5 = también en el contratiempo, 1 = solo en el pulso).
@export var ring_step: float = 0.5

var _step: Step = Step.CHARGE
var _timer: float = 0.0
var _charge_total: float = 0.0
var _rings_left: int = 0
var _gap_angle: float = 0.0
## Hacia qué lado giran los huecos (1 o -1): cambia en cada corona.
var _turn: float = 1.0


func scale_damage(multiplier: float) -> void:
	orb_damage *= multiplier


func begin(target: Node3D) -> void:
	_step = Step.CHARGE
	_charge_total = on_beat(windup * aggression_lerp(1.0, windup_at_full_aggression))
	_timer = _charge_total
	_rings_left = maxi(aggression_count(rings, extra_rings_at_full_aggression), 1)
	_turn = -_turn
	var to_target := target.global_position - boss.global_position
	_gap_angle = atan2(to_target.z, to_target.x) + deg_to_rad(first_gap_degrees) * _turn
	boss.rig.set_pose(MythosRig.Pose.NOVA)
	boss.rig.gesture(&"screech")
	boss.rig.set_nova(0.0)
	Sfx.play(charge_sfx)


func tick(delta: float) -> bool:
	_timer -= delta
	match _step:
		Step.CHARGE:
			var charge := 1.0 - clampf(_timer / maxf(_charge_total, 0.01), 0.0, 1.0)
			boss.rig.set_nova(charge * 0.7)
			boss.rig.lift = lift_metres * charge
			boss.feel.dread(charge * 0.6)
			if _timer <= 0.0:
				_step = Step.RINGS
				_release()
		Step.RINGS:
			boss.feel.dread(0.45)
			if _timer <= 0.0:
				_release()
		Step.REST:
			return _timer <= 0.0
	return false


func cancel() -> void:
	boss.rig.set_nova(-1.0)
	boss.rig.set_pose(boss.rest_pose())


## Un anillo: los huecos van donde toca y giran para el siguiente.
func _release() -> void:
	var origin := boss.floor_point(boss.global_position)
	var holes := PackedVector2Array()
	for index: int in maxi(gaps, 0):
		holes.append(Vector2(_gap_angle + TAU * float(index) / float(maxi(gaps, 1)),
				deg_to_rad(gap_degrees)))
	boss.bullets().ring(origin, orbs, orb_speed, orb_damage, orb_radius, reach, _gap_angle,
			holes)
	_gap_angle += deg_to_rad(gap_turn_degrees) * _turn
	mark_strike(ring_step)
	boss.rig.gesture(&"flap")
	boss.rig.pop_nova(orb_radius * 6.0, 0.35)
	boss.feel.shock(MythosFeel.Shock.LIGHT, origin)
	Sfx.play(ring_sfx)
	_rings_left -= 1
	if _rings_left > 0:
		_timer = on_beat(ring_interval * aggression_lerp(1.0, ring_interval_at_full_aggression),
				ring_step)
		return
	_step = Step.REST
	_timer = recover
	boss.rig.set_nova(-1.0)
	boss.rig.set_pose(boss.rest_pose())
