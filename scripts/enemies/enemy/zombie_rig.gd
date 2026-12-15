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
##   _process por zombi. El Duende Lanzadardos (DuendeLanzadardosRig) se anota
##   en el mismo reloj.
## - La importación del .glb (office_worker_basic_zombie.glb.import) salta el
##   bigote y la «quemadura»: dos mallas que el modelo trae con alfa 0 y que
##   solo se verían al recibir un destello o un tinte (shiny, veneno).
##
## Las herramientas de medición (tools/bench_ablation.gd, tools/piso_horda.gd)
## llaman stop_animating() por nombre para dejar la horda sin animar.

## Turnos de pose distintos repartidos por id de instancia (como el desfase de la caminata).
const PHASE_BUCKETS: int = 997


## El turno de pose de un cuerpo anotado en el PoseClock: su reproductor, cada
## cuánto recalcula la pose y cuánta animación lleva sin aplicar. Lo guarda el
## cuerpo, así puede salir del reloj y volver (el viaje a la arena de un jefe)
## sin perder su lugar en el reparto.
class PoseTurn:
	extends RefCounted

	var player: AnimationPlayer = null
	## pose_updates_per_second del cuerpo.
	var updates_per_second: float = 0.0
	## Segundos entre dos poses.
	var period: float = 0.0
	## Segundos de animación sin aplicar a la pose todavía.
	var debt: float = 0.0

	## `phase` (0-1) es el punto del turno en que arranca el cuerpo: así la
	## horda no recalcula todas sus poses en el mismo frame.
	func _init(animation_player: AnimationPlayer, rate: float, phase: float) -> void:
		player = animation_player
		updates_per_second = rate
		period = 1.0 / rate
		debt = phase * period


## Reloj de poses de la horda: en cada frame (señal process_frame del árbol,
## justo antes de los _process) recorre los turnos anotados y avanza la
## animación de los que ya juntaron uno. Una llamada por frame en vez de un
## _process por cuerpo: con cientos de cuerpos, sus _process cuestan más de lo
## que el reparto ahorra.
class PoseClock:
	extends RefCounted

	## Con FPS por debajo de esto por el ritmo de poses, cada reproductor anima
	## solo en cada frame: avanzarlo a mano cuesta algo más que su propio
	## proceso, y a esos FPS el reparto ya no se salta ningún frame.
	const THROTTLE_FPS_RATIO: float = 1.25
	## Segundos entre revisiones de los FPS (Engine los promedia por segundo).
	const MODE_CHECK_SECONDS: float = 1.0

	var turns: Array[PoseTurn] = []
	## True mientras el reloj reparte las poses (FPS altos).
	var throttling: bool = true
	var _tree: SceneTree = null
	var _check_left: float = 0.0

	## Anota un turno y pone a su reproductor en el modo del reloj; un turno ya
	## anotado queda como está.
	func join(turn: PoseTurn) -> void:
		if turns.has(turn):
			return
		if _tree == null:
			_tree = Engine.get_main_loop() as SceneTree
			_tree.process_frame.connect(_tick)
		turn.player.callback_mode_process = _mode()
		turns.append(turn)

	func leave(turn: PoseTurn) -> void:
		turns.erase(turn)

	func _mode() -> AnimationMixer.AnimationCallbackModeProcess:
		return AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if throttling \
				else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

	func _tick() -> void:
		if turns.is_empty():
			return
		var delta := _tree.root.get_process_delta_time()
		_check_left -= delta
		if _check_left <= 0.0:
			_check_left = MODE_CHECK_SECONDS
			# El ritmo del primer turno decide por todos (zombis y duendes usan 60).
			var wanted := Engine.get_frames_per_second() \
					> turns[0].updates_per_second * THROTTLE_FPS_RATIO
			if wanted != throttling:
				throttling = wanted
				for turn: PoseTurn in turns:
					turn.player.callback_mode_process = _mode()
		if not throttling:
			return
		for turn: PoseTurn in turns:
			var player := turn.player
			# Fuera de cámara (AnimationEnabler) o congelado, la animación se pausa.
			if not player.can_process():
				continue
			turn.debt += delta
			if turn.debt >= turn.period:
				player.advance(turn.debt)
				turn.debt = 0.0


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

## El reloj compartido de los zombis y los duendes vivos (ver pose_clock()).
static var _clock: PoseClock = null

var _player: AnimationPlayer = null
## Turno en el reloj de poses; null si el zombi anima en cada frame o se detuvo.
var _turn: PoseTurn = null


func _ready() -> void:
	var player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null or not player.has_animation(walk_animation):
		push_warning("ZombieRig: animation '%s' not found" % walk_animation)
		return
	_player = player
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
	# reproductor), el reloj decide cuándo. Cada zombi arranca en otro punto de
	# su turno.
	_turn = PoseTurn.new(player, pose_updates_per_second, phase)
	pose_clock().join(_turn)


## La etapa sale del árbol durante el viaje a la arena de un jefe y vuelve
## después: un zombi que vuelve se anota de nuevo en el reloj (_ready no se
## repite).
func _enter_tree() -> void:
	if _turn != null:
		pose_clock().join(_turn)


func _exit_tree() -> void:
	if _turn != null:
		pose_clock().leave(_turn)


## El reloj de poses de toda la horda (se crea con el primer cuerpo que se anota).
static func pose_clock() -> PoseClock:
	if _clock == null:
		_clock = PoseClock.new()
	return _clock


## Deja la caminata quieta en su pose actual: sale del reloj de poses y su
## reproductor ya no avanza solo. Para las herramientas de medición (la llaman
## por nombre), con el zombi ya en el árbol.
func stop_animating() -> void:
	if _turn != null:
		pose_clock().leave(_turn)
		_turn = null
	if _player != null:
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
