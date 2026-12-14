class_name LobsterSonicSnap
extends LobsterMove
## Chasquido sónico: se planta, alza las pinzas y las cierra de golpe en cada
## pulso de la canción, alternando. Cada chasquido revienta una burbuja de
## presión que suelta un ABANICO de burbujas hacia adonde va el raider; el
## último, con las dos pinzas a la vez y en el primer pulso de un compás si
## llega pronto, abre un ANILLO de burbujas con huecos alrededor de ella.
## Las burbujas son del campo de proyectiles de la langosta (BulletField con
## bubble_field.gdshader): vuelan a la altura del pecho, una cobertura las
## frena y no se saltan. Se esquiva de costado, entre las burbujas del
## abanico, y por un hueco del anillo.

enum Step { RAISE, SNAPPING, REST }

@export_group("Chasquido sónico")
## Chasquidos con agresividad 0 (el último es el remate de las dos pinzas).
@export var snaps: int = 6
## Chasquidos extra con agresividad 1.
@export var extra_snaps_at_full_aggression: int = 2
## Segundos con las pinzas en alto antes del primer chasquido (se estira hasta el pulso siguiente de la canción).
@export var raise_seconds: float = 0.6
## Pulsos entre un chasquido y el siguiente (1 = uno por pulso, 0.5 = dos por pulso).
@export var snap_beats: float = 1.0
## Fracción de su velocidad con que se acerca al raider mientras chasquea (0-1).
@export_range(0.0, 1.0) var advance_factor: float = 0.25
## Segundos quieta después del remate: una ventana para pegarle.
@export var recover: float = 0.6
## Sonido de cada chasquido y del remate (filas de Sfx.SOUND_LIBRARY).
@export var snap_sfx: StringName = &"lobster_sonic"
@export var finale_sfx: StringName = &"lobster_sonic_big"

@export_group("Abanico")
## Burbujas de cada abanico.
@export var fan_count: int = 5
## Apertura del abanico, en grados.
@export var fan_degrees: float = 56.0
## Metros por segundo a los que vuelan las burbujas.
@export var bubble_speed: float = 11.0
## Radio de cada burbuja, en metros (lo que golpea).
@export var bubble_radius: float = 0.55
## Metros que vuelan antes de reventar.
@export var bubble_reach: float = 34.0
## Daño de cada burbuja a un raider en pie (valor base).
@export var bubble_damage: float = 4.0
## Segundos que se adelanta al raider para apuntar el abanico.
@export var lead_seconds: float = 0.35
## Tope de ese adelanto, en metros, para un raider a velocidad base.
@export var max_lead: float = 4.0

@export_group("Remate")
## Burbujas del anillo del remate (las de los huecos no salen).
@export var ring_count: int = 26
## Huecos del anillo y ancho de cada uno, en grados.
@export var ring_gaps: int = 2
@export var ring_gap_degrees: float = 42.0
## Metros por segundo del anillo.
@export var ring_speed: float = 8.0
## Radio de cada burbuja del anillo, en metros.
@export var ring_bubble_radius: float = 0.7
## Segundos de más que puede esperar el remate para caer en el primer pulso de un compás (si no, cae en el pulso siguiente).
@export var downbeat_slack: float = 0.45

var _step: Step = Step.RAISE
var _timer: float = 0.0
var _snaps_left: int = 0
var _target: Node3D = null
var _left: bool = true


func scale_damage(multiplier: float) -> void:
	bubble_damage *= multiplier


func begin(target: Node3D) -> void:
	_target = target
	_snaps_left = maxi(aggression_count(snaps, extra_snaps_at_full_aggression), 2)
	_step = Step.RAISE
	_timer = on_beat(raise_seconds)
	_left = boss.rig.lead_left
	boss.rig.set_pose(LobsterRig.Pose.THREAT)
	boss.rig.set_anger(0.6)


func tick(delta: float) -> bool:
	_timer -= delta
	match _step:
		Step.RAISE, Step.SNAPPING:
			_follow()
			if _timer <= 0.0:
				_snap()
		Step.REST:
			return _timer <= 0.0
	return false


func cancel() -> void:
	boss.face_along(Vector3.ZERO)
	boss.rig.set_anger(0.0)
	boss.rig.set_pose(LobsterRig.Pose.STALK)


# --- privados ---------------------------------------------------------------------

## Entre chasquidos mira al raider y se le acerca de a poco.
func _follow() -> void:
	if not has_target(_target):
		return
	var toward := LobsterAim.flat_direction(boss.global_position, _target.global_position,
			-boss.global_transform.basis.z)
	boss.face_along(toward)
	if advance_factor > 0.0:
		boss.walk(toward * advance_factor)


func _snap() -> void:
	mark_strike()
	_snaps_left -= 1
	if _snaps_left <= 0:
		_finale()
		return
	var claw := boss.rig.claw_point(_left)
	var from := boss.floor_point(claw)
	var aim := _aim_point()
	var heading := aim - from
	heading.y = 0.0
	if heading.length_squared() < 0.01:
		heading = -boss.global_transform.basis.z
	boss.sea_fx.bubbles().fan(from, heading.normalized(), fan_count, deg_to_rad(fan_degrees),
			scaled(bubble_speed), bubble_damage, bubble_radius, scaled(bubble_reach),
			BulletField.Style.ORB, false, 0.0)
	boss.rig.lead_left = _left
	boss.rig.set_pose(LobsterRig.Pose.SNAP)
	boss.rig.gesture(&"snap_left" if _left else &"snap_right")
	boss.sea_fx.sonic(claw, heading.normalized(), false)
	boss.feel.shock(LobsterFeel.Shock.LIGHT, from)
	Sfx.play(snap_sfx)
	_left = not _left
	_step = Step.SNAPPING
	# El que viene después del último chasquido suelto es el remate.
	if _snaps_left == 1:
		_timer = on_downbeat(beats(snap_beats), downbeat_slack)
		boss.rig.set_pose(LobsterRig.Pose.THREAT)
		boss.rig.set_anger(1.0)
	else:
		_timer = on_beat(beats(snap_beats), minf(snap_beats, 1.0))


## Las dos pinzas a la vez: un anillo de burbujas con huecos alrededor de ella.
func _finale() -> void:
	var center := boss.floor_point(boss.core_point())
	var gaps := PackedVector2Array()
	var base := randf() * TAU
	for index: int in maxi(ring_gaps, 0):
		gaps.append(Vector2(base + TAU * float(index) / float(maxi(ring_gaps, 1)),
				deg_to_rad(ring_gap_degrees)))
	boss.sea_fx.bubbles().ring(center, ring_count, scaled(ring_speed), bubble_damage,
			ring_bubble_radius, scaled(bubble_reach), base, gaps)
	boss.rig.set_pose(LobsterRig.Pose.SLAM)
	boss.rig.set_anger(0.0)
	boss.sea_fx.sonic(boss.core_point(), Vector3.ZERO, true)
	boss.feel.shock(LobsterFeel.Shock.HEAVY, center)
	Sfx.play(finale_sfx)
	_step = Step.REST
	_timer = on_beat(recover)
	boss.face_along(Vector3.ZERO)


## Adónde va el raider (o al frente, si ya no hay a quién apuntar).
func _aim_point() -> Vector3:
	if not has_target(_target):
		return boss.global_position - boss.global_transform.basis.z * 8.0
	return LobsterAim.predicted(_target, lead_seconds, max_lead)

