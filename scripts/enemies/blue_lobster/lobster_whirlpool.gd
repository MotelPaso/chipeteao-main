class_name LobsterWhirlpool
extends LobsterMove
## Remolino: enrosca la cola y, en el primer pulso de un compás, se pone a
## girar sobre sí misma y el agua gira con ella. Durante unos compases el
## remolino ARRASTRA a los raiders que estén cerca hacia ella (en espiral:
## más fuerte cuanto más cerca) y en cada pulso suelta un ANILLO de burbujas
## con huecos que van girando. El último compás avisa con un disco a su
## alrededor y, al cerrarse, un COLETAZO aplasta todo lo que quedó cerca.
## Se esquiva nadando contra la corriente (derrapar no se deja arrastrar),
## pasando por los huecos de los anillos y saliendo del disco antes del
## golpe. También arrastra a las minas del cementerio: si alguna le llega,
## le estalla encima.

enum Step { COIL, SPIN, REST }

@export_group("Remolino")
## Segundos que enrosca la cola antes de girar (gira desde el primer pulso de un compás si llega pronto).
@export var coil_seconds: float = 0.7
## Compases que dura el remolino con agresividad 0.
@export var bars: int = 3
## Compases extra con agresividad 1.
@export var extra_bars_at_full_aggression: int = 1
## Metros alrededor de ella hasta donde arrastra.
@export var pull_radius: float = 17.0
## Metros por segundo con que arrastra hacia ella en el borde y justo a su lado.
@export var pull_edge_speed: float = 1.8
@export var pull_near_speed: float = 3.8
## Metros por segundo con que arrastra de costado (el giro del agua).
@export var swirl_speed: float = 2.4
## Grados que gira la langosta en cada pulso (se redondea a vueltas enteras en todo el remolino).
@export var spin_degrees_per_beat: float = 150.0
## Veces que arrastra más fuerte a las minas que a los raiders.
@export var mine_pull_factor: float = 1.8
## Sonido del agua que gira (fila de Sfx.SOUND_LIBRARY; dura unos 5,5 s).
@export var vortex_sfx: StringName = &"lobster_vortex"

@export_group("Anillos de burbujas")
## Pulsos entre un anillo y el siguiente.
@export var ring_every_beats: float = 2.0
## Burbujas de cada anillo (las de los huecos no salen).
@export var ring_count: int = 18
## Huecos de cada anillo y ancho de cada uno, en grados.
@export var ring_gaps: int = 3
@export var ring_gap_degrees: float = 44.0
## Grados que giran los huecos de un anillo al siguiente.
@export var ring_turn_degrees: float = 31.0
## Metros por segundo de los anillos.
@export var ring_speed: float = 7.0
## Radio de cada burbuja, en metros.
@export var bubble_radius: float = 0.5
## Metros que vuelan antes de reventar.
@export var ring_reach: float = 26.0
## Daño de cada burbuja a un raider en pie (valor base).
@export var bubble_damage: float = 3.0

@export_group("Coletazo final")
## Pulsos antes del coletazo en que aparece su disco de aviso.
@export var slam_warn_beats: float = 4.0
## Segundos antes del coletazo en que el disco cambia de color: la ventana para salir.
@export var slam_lock_seconds: float = 0.45
## Radio del coletazo, en metros.
@export var slam_radius: float = 6.5
## Daño del coletazo a cada raider dentro del disco (valor base).
@export var slam_damage: float = 9.0
## Metros sobre el suelo por encima de los cuales el coletazo no alcanza.
@export var slam_height_window: float = 1.4
## Segundos quieta después del coletazo: una ventana para pegarle.
@export var recover: float = 0.8
## Sonido del coletazo (fila de Sfx.SOUND_LIBRARY).
@export var slam_sfx: StringName = &"lobster_slam"

var _step: Step = Step.COIL
var _timer: float = 0.0
var _ring_timer: float = 0.0
var _ring_turn: float = 0.0
var _center: Vector3 = Vector3.ZERO
var _warned: bool = false
var _locked: bool = false
var _clockwise: bool = true
var _fx: Maelstrom = null
## True mientras suena el agua que gira (voz de Sfx que se puede cortar).
var _sound_on: bool = false
## Grados que gira en todo el remolino (vueltas enteras, así al terminar
## vuelve a su frente sin saltar) y segundos que dura.
var _spin_total: float = 360.0
var _spin_length: float = 1.0


func _exit_tree() -> void:
	_stop_sound()


func scale_damage(multiplier: float) -> void:
	bubble_damage *= multiplier
	slam_damage *= multiplier


func begin(_target: Node3D) -> void:
	_step = Step.COIL
	_timer = on_downbeat(coil_seconds, 0.6)
	_clockwise = randf() < 0.5
	boss.rig.side = 1.0 if _clockwise else -1.0
	boss.rig.set_pose(LobsterRig.Pose.COIL)
	boss.rig.set_anger(0.6)
	boss.face_along(Vector3.ZERO)


func tick(delta: float) -> bool:
	_timer -= delta
	match _step:
		Step.COIL:
			if _timer <= 0.0:
				_start_spin()
		Step.SPIN:
			_tick_spin(delta)
		Step.REST:
			return _timer <= 0.0
	return false


func cancel() -> void:
	_stop_fx()
	boss.rig.spin = 0.0
	boss.rig.set_dust(false)
	boss.rig.set_anger(0.0)
	boss.rig.set_pose(LobsterRig.Pose.STALK)


# --- privados ---------------------------------------------------------------------

func _start_spin() -> void:
	_step = Step.SPIN
	_center = boss.floor_point(boss.core_point())
	var count := maxi(aggression_count(bars, extra_bars_at_full_aggression), 1)
	var per_bar := float(boss.beat.beats_per_bar()) if boss.beat != null else 4.0
	_timer = beats(per_bar * float(count))
	_spin_length = maxf(_timer, 0.1)
	_spin_total = 360.0 * maxf(roundf(per_bar * float(count) * spin_degrees_per_beat / 360.0), 1.0)
	_ring_timer = 0.0
	_ring_turn = randf() * TAU
	_warned = false
	_locked = false
	boss.rig.set_pose(LobsterRig.Pose.SWEEP)
	boss.rig.set_dust(true)
	boss.rig.set_anger(0.8)
	_fx = boss.sea_fx.maelstrom(_center, scaled(pull_radius), _timer, _clockwise)
	# Voz cortable y no un disparo: si el remolino se corta (caparazón roto,
	# muerte, congelado), el agua deja de sonar con él.
	_stop_sound()
	Sfx.acquire_loop(vortex_sfx)
	_sound_on = true


func _tick_spin(delta: float) -> void:
	var spun := _spin_total * clampf(1.0 - _timer / _spin_length, 0.0, 1.0)
	boss.rig.spin = spun * (1.0 if _clockwise else -1.0)
	_pull_raiders()
	if boss.mines != null:
		boss.mines.drift_toward(_center, scaled(pull_near_speed) * mine_pull_factor,
				scaled(pull_radius), delta)
	_ring_timer -= delta
	if _ring_timer <= 0.0 and _timer > beats(0.5):
		_send_ring()
		_ring_timer = on_beat(beats(ring_every_beats), minf(ring_every_beats, 1.0))
	if not _warned and _timer <= beats(slam_warn_beats):
		_warned = true
		Telegraph.spawn_disc(boss, _center, scaled(slam_radius), maxf(_timer, 0.05),
				boss.telegraph_color)
		boss.rig.set_anger(1.0)
	if _warned and not _locked and _timer <= slam_lock_seconds:
		_locked = true
		Telegraph.spawn_disc(boss, _center, scaled(slam_radius), maxf(_timer, 0.05),
				boss.impact_color)
	if _warned:
		boss.feel.dread(0.8)
	if _timer <= 0.0:
		_slam()


## Arrastra a cada raider en pie que esté cerca: hacia ella y de costado.
func _pull_raiders() -> void:
	var reach := scaled(pull_radius)
	var turn_sign := 1.0 if _clockwise else -1.0
	for raider: Node3D in Coop.alive_players(boss.get_tree()):
		if not raider.has_method(&"add_drift"):
			continue
		var offset := _center - raider.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > reach or distance < 0.6:
			continue
		var inward := offset / distance
		var closeness := 1.0 - distance / reach
		var tangent := Vector3(-inward.z, 0.0, inward.x) * turn_sign
		var pull := inward * scaled(lerpf(pull_edge_speed, pull_near_speed, closeness))
		raider.call(&"add_drift", pull + tangent * scaled(swirl_speed) * (0.4 + 0.6 * closeness))


## Un anillo de burbujas con huecos que giran de un anillo al siguiente.
func _send_ring() -> void:
	mark_strike()
	_ring_turn += deg_to_rad(ring_turn_degrees) * (1.0 if _clockwise else -1.0)
	var gaps := PackedVector2Array()
	for index: int in maxi(ring_gaps, 0):
		gaps.append(Vector2(_ring_turn + TAU * float(index) / float(maxi(ring_gaps, 1)),
				deg_to_rad(ring_gap_degrees)))
	boss.sea_fx.bubbles().ring(_center, ring_count, scaled(ring_speed), bubble_damage, bubble_radius,
			scaled(ring_reach), _ring_turn, gaps)


func _slam() -> void:
	mark_strike()
	boss.rig.spin = 0.0
	boss.rig.set_dust(false)
	boss.rig.set_anger(0.0)
	boss.rig.set_pose(LobsterRig.Pose.SLAM)
	boss.rig.gesture(&"tail_slap")
	var hit := boss.strike_ground([_center], scaled(slam_radius), slam_height_window,
			slam_damage)
	boss.sea_fx.whirl_slam(_center, scaled(slam_radius))
	boss.feel.shock(LobsterFeel.Shock.CRUSHING if not hit.is_empty()
			else LobsterFeel.Shock.HEAVY, _center)
	Sfx.play(slam_sfx)
	_stop_fx()
	_step = Step.REST
	_timer = on_beat(recover)


func _stop_fx() -> void:
	if _fx != null and is_instance_valid(_fx):
		_fx.close()
	_fx = null
	_stop_sound()


func _stop_sound() -> void:
	if _sound_on:
		_sound_on = false
		Sfx.release_loop(vortex_sfx)
