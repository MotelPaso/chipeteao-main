class_name DuendeLanzadardosRig
extends Node3D
## Cuerpo del Duende Lanzadardos (assets/models/enemies/duende_lanzadardos/duende_lanzadardos.tscn):
## reemplaza al Hostigador (Skirmisher) con animaciones de Mixamo (idle / run).
## El hijo AnimationEnabler (VisibleOnScreenEnabler3D) pausa la animación cuando
## el enemigo está fuera de cámara para mantener el rendimiento en hordas.
## Su modelo es pesado (varias mallas con esqueleto) y los duendes son buena
## parte de la horda: como el zombi, recalcula la pose a lo más
## pose_updates_per_second veces por segundo, con los turnos repartidos por el
## reloj compartido (ZombieRig.PoseClock); con FPS bajos (menos de 1.25 veces
## ese ritmo) anima solo en cada frame. Las herramientas de medición llaman
## stop_animating() por nombre para dejarlo quieto.

@export_group("Animación")
## Animación que repite mientras está quieto.
@export var idle_animation: StringName = &"idle"
## Animación que repite mientras corre.
@export var run_animation: StringName = &"run"
## Multiplica la velocidad de la animación de carrera, que además sigue a la rapidez del duende.
@export var run_speed_scale: float = 1.25
## Si es true, cada duende empieza su animación en otro punto, para que la horda no se mueva al unísono.
@export var desync_start: bool = true

@export_group("Rendimiento")
## Veces por segundo, como mucho, que se recalcula la pose del esqueleto (a más FPS cada duende se salta frames, repartidos entre la horda). 0 = en cada frame.
@export var pose_updates_per_second: float = 60.0

var _ap: AnimationPlayer = null
var _body: CharacterBody3D = null
var _current_anim: StringName = &""
## Turno en el reloj de poses; null si el duende anima en cada frame o se detuvo.
var _turn: ZombieRig.PoseTurn = null


func _ready() -> void:
	var p: Node = get_parent()
	while p != null:
		if p is CharacterBody3D:
			_body = p as CharacterBody3D
			break
		p = p.get_parent()

	_ap = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _ap == null:
		return
	for anim_name in [idle_animation, run_animation]:
		if _ap.has_animation(anim_name):
			var anim := _ap.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
	_ap.deterministic = false
	# El mismo desfase por id de instancia reparte el inicio de la animación y
	# el turno de pose.
	var buckets := ZombieRig.PHASE_BUCKETS
	var phase := float(get_instance_id() % buckets) / float(buckets)
	if _ap.has_animation(idle_animation):
		_play_anim(idle_animation, 1.0)
		if desync_start and _body != null:
			var anim := _ap.get_animation(idle_animation)
			if anim != null and anim.length > 0.0:
				_ap.seek(phase * anim.length, true)
		else:
			_ap.seek(0.0, true)
	if pose_updates_per_second > 0.0:
		# El reloj decide cuándo se recalcula la pose; el AnimationEnabler, si el
		# duende anima (can_process del reproductor).
		_turn = ZombieRig.PoseTurn.new(_ap, pose_updates_per_second, phase)
		ZombieRig.pose_clock().join(_turn)


## Un duende que vuelve al árbol (viaje a la arena de un jefe) se anota de
## nuevo en el reloj (_ready no se repite).
func _enter_tree() -> void:
	if _turn != null:
		ZombieRig.pose_clock().join(_turn)


func _exit_tree() -> void:
	if _turn != null:
		ZombieRig.pose_clock().leave(_turn)


func _process(_delta: float) -> void:
	if _ap == null or _body == null:
		return
	var hspeed := Vector2(_body.velocity.x, _body.velocity.z).length()
	if hspeed > 0.25 and _ap.has_animation(run_animation):
		_play_anim(run_animation, clampf(hspeed / 3.2, 0.85, 1.65) * run_speed_scale)
	elif _ap.has_animation(idle_animation):
		_play_anim(idle_animation, 1.0)


## Deja al duende quieto en su pose actual: sale del reloj de poses, su
## reproductor ya no avanza solo y deja de cambiar de animación. Para las
## herramientas de medición (la llaman por nombre), con el duende ya en el árbol.
func stop_animating() -> void:
	set_process(false)
	if _turn != null:
		ZombieRig.pose_clock().leave(_turn)
		_turn = null
	if _ap != null:
		_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _play_anim(anim_name: StringName, speed_scale: float) -> void:
	if _current_anim != anim_name:
		_current_anim = anim_name
		_ap.play(anim_name, 0.18)
	_ap.speed_scale = speed_scale
