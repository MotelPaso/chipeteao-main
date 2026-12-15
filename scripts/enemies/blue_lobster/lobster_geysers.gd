class_name LobsterGeysers
extends LobsterMove
## Géiseres: clava las pinzas en la arena y desde ella salen LÍNEAS de
## géiseres que avanzan como fichas de dominó, uno cada medio pulso de la
## canción, abiertas en abanico hacia adonde va el raider. Cada géiser avisa
## con su disco dos pulsos antes de brotar, así se ve venir la fila entera.
## Después de la primera tanda llega otra, apuntada de nuevo y con las líneas
## corridas medio abanico. Un géiser no se salta: se esquiva saliendo de la
## línea a tiempo. Donde hay una cobertura o termina el claro, esa línea no
## brota (la fila sigue después).

enum Step { STAB, ERUPTING, REST }

@export_group("Géiseres")
## Segundos que tarda en clavar las pinzas antes de la primera tanda (se estira hasta el pulso siguiente de la canción).
@export var stab_seconds: float = 0.55
## Líneas de cada tanda con agresividad 0.
@export var lines: int = 3
## Líneas extra con agresividad 1.
@export var extra_lines_at_full_aggression: int = 2
## Grados entre dos líneas de una tanda.
@export var spread_degrees: float = 30.0
## Tandas seguidas.
@export var waves: int = 2
## Pulsos entre el comienzo de una tanda y el de la siguiente.
@export var wave_gap_beats: float = 4.0
## Géiseres de cada línea.
@export var per_line: int = 9
## Metros entre dos géiseres de una línea, y del primero a ella.
@export var spacing: float = 3.3
@export var first_at: float = 3.4
## Pulsos entre un géiser y el siguiente de su línea (0.5 = uno cada medio pulso).
@export var step_beats: float = 0.5
## Pulsos que avisa cada géiser antes de brotar.
@export var warn_beats: float = 2.0
## Radio de cada géiser, en metros.
@export var radius: float = 1.9
## Daño de cada géiser a cada raider en pie dentro de su disco (valor base).
@export var damage: float = 6.0
## Metros sobre el suelo hasta los que alcanza (alto: un géiser no se salta).
@export var height_window: float = 3.2
## Segundos que se adelanta al raider para apuntar cada tanda.
@export var lead_seconds: float = 0.6
## Tope de ese adelanto, en metros, para un raider a velocidad base.
@export var max_lead: float = 5.0
## Segundos quieta después del último géiser: una ventana para pegarle.
@export var recover: float = 0.7
## Sonido al clavar las pinzas y de cada géiser (filas de Sfx.SOUND_LIBRARY).
@export var stab_sfx: StringName = &"lobster_dig"
@export var geyser_sfx: StringName = &"lobster_geyser"

var _step: Step = Step.STAB
var _timer: float = 0.0
var _target: Node3D = null
## Tandas que faltan por armar y segundos hasta la próxima.
var _waves_left: int = 0
var _wave_timer: float = 0.0
var _wave_index: int = 0
## Géiseres en camino: cada uno es [segundos para avisar, segundos para
## brotar, punto, ya avisó].
var _pending: Array[Array] = []


func scale_damage(multiplier: float) -> void:
	damage *= multiplier


func begin(target: Node3D) -> void:
	_target = target
	_step = Step.STAB
	_timer = on_beat(stab_seconds)
	_waves_left = maxi(waves, 1)
	_wave_index = 0
	_pending.clear()
	boss.rig.set_pose(LobsterRig.Pose.DIG)
	boss.rig.set_anger(0.7)
	boss.rig.set_dust(true)
	Sfx.play(stab_sfx)


func tick(delta: float) -> bool:
	_timer -= delta
	match _step:
		Step.STAB:
			_face_target()
			if _timer <= 0.0:
				_step = Step.ERUPTING
				_wave_timer = 0.0
		Step.ERUPTING:
			_tick_waves(delta)
			_tick_pending(delta)
			if _waves_left <= 0 and _pending.is_empty():
				_rest()
		Step.REST:
			return _timer <= 0.0
	return false


func cancel() -> void:
	_pending.clear()
	boss.face_along(Vector3.ZERO)
	boss.rig.set_dust(false)
	boss.rig.set_anger(0.0)
	boss.rig.set_pose(LobsterRig.Pose.STALK)


# --- privados ---------------------------------------------------------------------

func _tick_waves(delta: float) -> void:
	if _waves_left <= 0:
		return
	_wave_timer -= delta
	if _wave_timer > 0.0:
		return
	_plan_wave()
	_waves_left -= 1
	_wave_index += 1
	_wave_timer = on_beat(beats(wave_gap_beats))


## Arma una tanda: líneas en abanico desde ella hacia adonde va el raider.
## Cada géiser avisa warn_beats antes de brotar y brota step_beats después
## del anterior de su línea; todo cae en la grilla del pulso.
func _plan_wave() -> void:
	var origin := boss.floor_point(boss.core_point())
	var aim := _aim_point()
	var base := LobsterAim.flat_direction(origin, aim, -boss.global_transform.basis.z)
	var count := maxi(aggression_count(lines, extra_lines_at_full_aggression), 1)
	var shift := 0.5 if _wave_index % 2 == 1 else 0.0
	var field := boss.boss_field()
	var warn := beats(warn_beats)
	for line: int in count:
		var angle := (float(line) - float(count - 1) * 0.5 + shift) * deg_to_rad(spread_degrees)
		var direction := base.rotated(Vector3.UP, angle)
		for index: int in maxi(per_line, 1):
			var at := origin + direction * scaled(first_at + spacing * float(index))
			if field != null and not field.can_place(Vector2(at.x, at.z), 0.3):
				continue
			var erupt := warn + beats(step_beats * float(index))
			_pending.append([erupt - warn, erupt, boss.floor_point(at), false])
	boss.rig.gesture(&"clack")
	boss.face_along(base)


func _tick_pending(delta: float) -> void:
	var spots: Array[Vector3] = []
	for index: int in range(_pending.size() - 1, -1, -1):
		var entry := _pending[index]
		entry[0] = float(entry[0]) - delta
		entry[1] = float(entry[1]) - delta
		if not bool(entry[3]) and float(entry[0]) <= 0.0:
			entry[3] = true
			Telegraph.spawn_disc(boss, entry[2], scaled(radius), maxf(float(entry[1]), 0.05),
					boss.telegraph_color)
		if float(entry[1]) <= 0.0:
			_pending.remove_at(index)
			spots.append(entry[2])
	if not spots.is_empty():
		_erupt(spots)


## Brotan juntos los géiseres de este tick, con un solo golpe de suelo: dos
## discos que se pisan no le pegan dos veces al mismo raider.
func _erupt(spots: Array[Vector3]) -> void:
	boss.strike_ground(spots, scaled(radius), height_window, damage)
	for at: Vector3 in spots:
		boss.sea_fx.geyser(at, scaled(radius))
	mark_strike()
	Sfx.play(geyser_sfx)


func _rest() -> void:
	_step = Step.REST
	_timer = on_beat(recover)
	boss.face_along(Vector3.ZERO)
	boss.rig.set_dust(false)
	boss.rig.set_anger(0.0)
	boss.rig.set_pose(LobsterRig.Pose.STALK)
	boss.feel.shock(LobsterFeel.Shock.LIGHT, boss.global_position)


func _face_target() -> void:
	if has_target(_target):
		boss.face_along(LobsterAim.flat_direction(boss.global_position,
				_target.global_position, -boss.global_transform.basis.z))


## Adónde va el raider (o al frente, si ya no hay a quién apuntar).
func _aim_point() -> Vector3:
	if not has_target(_target):
		return boss.global_position - boss.global_transform.basis.z * 10.0
	return LobsterAim.predicted(_target, lead_seconds, max_lead)
