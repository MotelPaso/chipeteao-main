class_name ZombieRig
extends Node3D
## Cuerpo del zombi oficinista (assets/models/enemies/zombie/zombie.tscn): el
## modelo .glb con esqueleto, girado para mirar a -Z como todo enemigo. Solo
## reproduce en bucle su caminata; la persecución, el destello de golpe y la
## caída al morir los pone EnemyBase sobre el nodo Visual que lo contiene.
##
## Rendimiento (el zombi es el enemigo más común de la horda):
## - El hijo AnimationEnabler (VisibleOnScreenEnabler3D) pausa la caminata
##   mientras el zombi está fuera de cámara: animar el esqueleto es lo más caro
##   del zombi y nadie ve a los de atrás. Bórralo de la escena para que animen
##   siempre. Sin ventana (soaks) no se dibuja nada, así que nunca entran
##   en pantalla y no animan.
## - La pose se recalcula a lo más pose_updates_per_second veces por segundo,
##   con los turnos repartidos entre zombis: a 240 FPS una horda que anima en
##   cada frame paga cuatro veces lo que a 60, sin que se vea distinto. La
##   avanza un solo reloj por frame para toda la horda (PoseClock), no un
##   _process por zombi.
## - La importación del .glb (office_worker_basic_zombie.glb.import) salta el
##   bigote y la «quemadura»: dos mallas que el modelo trae con alfa 0 y que
##   solo se veían al recibir un destello o un tinte (shiny, veneno).

## Turnos de pose distintos repartidos por id de instancia (como el desfase de la caminata).
const PHASE_BUCKETS: int = 997


## Reloj de poses de toda la horda: en cada frame (señal process_frame del
## árbol, justo antes de los _process) recorre los zombis vivos y avanza la
## caminata de los que ya juntaron un turno. Una llamada por frame en vez de
## una por zombi: con 240 zombis, 240 _process costaban más de lo que el
## reparto ahorraba a 60 FPS.
class PoseClock:
	extends RefCounted

	## Con FPS por debajo de esto por el ritmo de poses, cada reproductor anima
	## solo en cada frame: avanzarlo a mano cuesta algo más que su propio
	## proceso, y a esos FPS el reparto ya no se salta ningún frame.
	const THROTTLE_FPS_RATIO: float = 1.25
	## Segundos entre revisiones de los FPS (Engine los promedia por segundo).
	const MODE_CHECK_SECONDS: float = 1.0

	var rigs: Array[ZombieRig] = []
	## True mientras el reloj reparte las poses (FPS altos).
	var throttling: bool = true
	var _tree: SceneTree = null
	var _check_left: float = 0.0

	func join(rig: ZombieRig) -> void:
		if _tree == null:
			_tree = rig.get_tree()
			_tree.process_frame.connect(_tick)
		rig._player.callback_mode_process = _mode()
		rigs.append(rig)

	func leave(rig: ZombieRig) -> void:
		rigs.erase(rig)

	func _mode() -> AnimationMixer.AnimationCallbackModeProcess:
		return AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if throttling \
				else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

	func _tick() -> void:
		if rigs.is_empty():
			return
		var delta := _tree.root.get_process_delta_time()
		_check_left -= delta
		if _check_left <= 0.0:
			_check_left = MODE_CHECK_SECONDS
			var wanted := Engine.get_frames_per_second() \
					> rigs[0].pose_updates_per_second * THROTTLE_FPS_RATIO
			if wanted != throttling:
				throttling = wanted
				for rig: ZombieRig in rigs:
					rig._player.callback_mode_process = _mode()
		if not throttling:
			return
		for rig: ZombieRig in rigs:
			var player := rig._player
			# Fuera de cámara (AnimationEnabler) o congelado, la caminata se pausa.
			if not player.can_process():
				continue
			rig._pose_debt += delta
			if rig._pose_debt >= rig._pose_period:
				player.advance(rig._pose_debt)
				rig._pose_debt = 0.0


@export_group("Animación")
## Animación que repite mientras vive (las demás del modelo: Idle, Death1-4, OfficeWorker_FlinchLeft/Right).
@export var walk_animation: StringName = &"OfficeWorker_Walk"
## Velocidad de la caminata (1 = la del modelo, 2 = el doble de rápida).
@export var walk_speed_scale: float = 1.4
## Si es true, cada zombi empieza la caminata en otro punto, para que la horda no camine al unísono.
@export var desync_start: bool = true

@export_group("Rendimiento")
## Veces por segundo, como mucho, que se recalcula la pose del esqueleto (a más FPS cada zombi se salta frames, repartidos entre la horda). 0 = en cada frame.
@export var pose_updates_per_second: float = 60.0

## El reloj compartido de todos los zombis vivos.
static var _clock: PoseClock = null

var _player: AnimationPlayer = null
## Segundos de caminata sin aplicar a la pose todavía.
var _pose_debt: float = 0.0
var _pose_period: float = 0.0


func _ready() -> void:
	var player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null or not player.has_animation(walk_animation):
		push_warning("ZombieRig: animation '%s' not found" % walk_animation)
		return
	var animation := player.get_animation(walk_animation)
	animation.loop_mode = Animation.LOOP_LINEAR
	player.speed_scale = walk_speed_scale
	# Una sola animación a peso completo: sin el algoritmo determinista el
	# mezclador no reinicia cada pista antes de mezclar (la pose es la misma y
	# cuesta ~10% menos).
	player.deterministic = false
	player.play(walk_animation)
	var phase := float(get_instance_id() % PHASE_BUCKETS) / float(PHASE_BUCKETS)
	if desync_start:
		# Desfase por id de instancia y no por randf(): el RNG de la partida
		# es uno solo y un dado de más cambiaría las partidas con semilla.
		player.seek(phase * animation.length, true)
	if pose_updates_per_second <= 0.0:
		return
	# La pose la avanza el reloj (que pone el modo del reproductor al anotarlo):
	# el AnimationEnabler sigue decidiendo si el zombi anima (can_process del
	# reproductor), el reloj decide cuándo.
	_player = player
	_pose_period = 1.0 / pose_updates_per_second
	# Cada zombi arranca en otro punto de su turno: la horda no recalcula
	# todas sus poses en el mismo frame.
	_pose_debt = phase * _pose_period
	if _clock == null:
		_clock = PoseClock.new()
	_clock.join(self)


## La etapa sale del árbol durante el viaje a la arena de un jefe y vuelve
## después: un zombi que vuelve se anota de nuevo en el reloj (_ready no se
## repite).
func _enter_tree() -> void:
	if _clock != null and _player != null and not _clock.rigs.has(self):
		_clock.join(self)


func _exit_tree() -> void:
	if _clock != null and _player != null:
		_clock.leave(self)
