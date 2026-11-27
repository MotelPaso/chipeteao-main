class_name MythosJourney
extends Node3D
## EL VIAJE de Mythos a su arena, de una sola pieza: del rapto en el mapa al
## cartel en la plaza del templo. Es la escena `cinematic_scene` de su fila en
## BossArenaCatalog: BossArenaHost la cuelga de sí mismo cuando empieza el
## viaje y llama a play(host).
##
## TRES PASOS:
##   1. EL BOSQUE (forest_seconds, sin canción), en el mapa de la etapa. Al
##      final el fuego tapa la pantalla entera (nodo Overlay).
##   2. EL CAMBIO DE MUNDO, con la pantalla tapada: cover_frames frames con el
##      equipo todavía en el mapa (BossArenaHost.prepare_departure), después
##      BossArenaHost.enter_arena() y warmup_frames para que la arena se
##      dibuje una vez. Ahí no corre ningún reloj ni suena la canción: el
##      tirón del primer dibujo no atrasa ningún corte.
##   3. LA PLAZA: el acto de llegada de Mythos (la cinemática del nodo
##      Arrival, MythosCinematic), que dura la calma de su canción; la pelea
##      empieza cuando la canción entra de lleno.
## Cuando Mythos nace en el templo, su nodo Arrival (MythosArrival) encuentra
## este viaje y usa SU cinemática en lugar de instanciar otra: la llegada y,
## más tarde, el renacer son de esa instancia. El viaje le pasa el mundo
## congelado y la pantalla al acto de la plaza (los toma ella y el viaje
## suelta los suyos en el mismo frame), así la calma es una sola ventana y
## el mundo vuelve una sola vez, cuando empieza la pelea. Entonces el viaje
## le paga al equipo lo que se llevó del suelo del mapa.
##
## El MUNDO está congelado de punta a punta (WorldFreeze) y la pantalla se
## toma en el primer frame del bosque (BossScreen): el último frame antes de
## la cinemática es la partida. Este nodo es PAUSABLE: el menú de pausa
## detiene el viaje (y la cinemática de la plaza, que también lo es).
##
## SALTAR. Cualquier raider mantiene su acción de saltar: en el bosque, el
## equipo cambia de mundo y la plaza termina en el acto (la canción al final
## de su calma); en la plaza lo atiende la cinemática de la llegada.
## SALIDAS. Fin de partida, cambio de etapa y «Salir al menú» pasan por
## _teardown(): devuelve el mundo, el HUD, la pantalla y la cámara.
## Contratos por nombre (los lee el harness): grupo "boss_cinematic" (desde
## _enter_tree, así responde antes que la cinemática hija), "cinematic_camera";
## is_calm_active, calm_elapsed, calm_progress, act_name, is_screen_covered,
## skip_action, shot_times y title_seconds; y las líneas "Boss cinematic:".

enum Step { IDLE, FOREST, SWAP, PLAZA }

const GROUP := &"boss_cinematic"
const CAMERA_GROUP := &"cinematic_camera"
## Nombre de cada paso para el harness, en el orden de Step.
const STEP_NAMES: Array[StringName] = [&"idle", &"forest", &"swap", &"plaza"]
## El HUD, la pantalla dividida y la cámara, compartidos con las otras cinemáticas de jefe.
const BossScreen := preload("res://scripts/enemies/mythos/boss_screen.gd")

@export_group("Bosque")
## Segundos del acto del bosque, del primer plano a la pantalla tapada por el fuego. Va sin canción.
@export var forest_seconds: float = 6.0
## Segundos del final del bosque en que el fuego sube hasta tapar la pantalla.
@export var cover_seconds: float = 1.4
## Sonido con que empieza el viaje (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var start_sfx: StringName = &"phoenix_call"
## Metros sobre el equipo desde los que mira la cámara del bosque.
@export var forest_camera_height: float = 9.0
## Metros detrás del equipo desde los que mira la cámara del bosque.
@export var forest_camera_back: float = 12.0

@export_group("Cambio de mundo")
## Frames con la pantalla tapada y el equipo todavía en el mapa, antes del cambio de mundo: el mapa recupera su cielo y terminan de irse los enemigos que estaban cayendo.
@export var cover_frames: int = 2
## Frames con la pantalla tapada, ya en el templo, antes de que arranquen la canción y el reloj de la plaza: lo que se dibuja por primera vez ahí cuesta un tirón.
@export var warmup_frames: int = 6

@export_group("Saltar")
## Acción que cada raider mantiene para saltar el viaje.
@export var skip_action_name: StringName = &"interact"
## Segundos que hay que mantenerla.
@export var skip_hold_seconds: float = 0.8

var _host: BossArenaHost = null
var _boss: Mythos = null
## Lo que la llegada de Mythos dejó listo para arrancar su calma.
var _begin_calm: Callable = Callable()
var _freeze: WorldFreeze = WorldFreeze.new()
var _step: Step = Step.IDLE
## Segundos de juego del bosque.
var _clock: float = 0.0
## Frames que faltan con la pantalla tapada: antes del cambio de mundo y después.
var _cover_left: int = 0
var _warmup_left: int = 0
## True mientras este nodo tiene tomados el mundo, el HUD y la cámara.
var _taken_over: bool = false
var _skip_held: float = 0.0
var _skip_armed: bool = false
## True desde que alguien saltó el bosque hasta que termina el viaje.
var _skipping: bool = false

@onready var _camera: Camera3D = $Camera
@onready var _overlay: MythosJourneyOverlay = $Overlay
@onready var _arrival: MythosCinematic = $Arrival


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_camera.add_to_group(CAMERA_GROUP)
	set_process(false)


func _exit_tree() -> void:
	_teardown("exit_tree")


func _process(delta: float) -> void:
	match _step:
		Step.FOREST:
			_tick_forest(delta)
		Step.SWAP:
			_tick_swap()
		Step.PLAZA:
			_tick_plaza(delta)


# --- lo que piden el anfitrión, la llegada de Mythos y el harness ------------------

## Arranca el viaje que lleva `host`: congela el mundo, toma la pantalla y
## empieza el bosque.
func play(host: BossArenaHost) -> void:
	if _step != Step.IDLE:
		return
	_host = host
	_step = Step.FOREST
	_clock = 0.0
	_skip_held = 0.0
	_skip_armed = false
	_skipping = false
	# El encuadre mide el mapa: tiene que pasar antes de congelarlo.
	_frame_forest(host.party().bodies())
	var keep: Array[Node] = [self]
	_freeze.freeze(get_tree(), keep)
	# Los números de daño que estaban en el aire quedarían ahí todo el viaje.
	Pools.release_live_of(Pools.DAMAGE_POPUP_SCENE)
	var manager := get_tree().get_first_node_in_group("run_manager")
	if manager != null and manager.has_signal("run_ended") \
			and not manager.is_connected("run_ended", _on_run_ended):
		manager.connect("run_ended", _on_run_ended)
	print("Boss cinematic: started calm=%.2fs song=%s audio=%s act=forest" % [
			forest_seconds + _arrival.calm_seconds, _arrival.has_arrival_song(),
			AudioServer.get_driver_name()])
	BossScreen.take(self, _camera)
	_taken_over = true
	Sfx.play(start_sfx)
	set_process(true)


## La cinemática de la llegada y del renacer de este viaje (MythosArrival la usa).
func arrival() -> MythosCinematic:
	return _arrival


## True mientras el viaje espera a que su jefe nazca en el templo.
func waiting_for_boss() -> bool:
	return _step == Step.SWAP and not _begin_calm.is_valid()


## MythosArrival: Mythos nació en el templo y su llegada quedó lista;
## `begin_calm` la arranca. El viaje la llama cuando termina el cambio de mundo.
func arrive(boss: Mythos, begin_calm: Callable) -> void:
	_boss = boss
	_begin_calm = begin_calm
	_freeze.keep(boss)


func is_calm_active() -> bool:
	return _step != Step.IDLE


## Segundos de juego que lleva el viaje: el bosque y la plaza (el cambio de
## mundo no cuenta: ahí no corre ningún reloj).
func calm_elapsed() -> float:
	return _clock + (_arrival.calm_elapsed() if _step == Step.PLAZA else 0.0)


## Avance del viaje (0-1).
func calm_progress() -> float:
	return clampf(calm_elapsed() / maxf(forest_seconds + _arrival.calm_seconds, 0.01), 0.0, 1.0)


## En qué paso anda: "idle", "forest" (en el mapa), "swap" (el cambio de
## mundo, con la pantalla tapada) o "plaza" (en el templo).
func act_name() -> StringName:
	return STEP_NAMES[_step]


## True mientras el fuego tapa la pantalla entera.
func is_screen_covered() -> bool:
	return _step == Step.SWAP or _overlay.is_covered()


## Nombre base de la acción de saltar (el harness la mantiene).
func skip_action() -> StringName:
	return skip_action_name


## Los segundos de viaje en que entra cada plano.
func shot_times() -> PackedFloat32Array:
	var times := PackedFloat32Array([0.0])
	for seconds: float in _arrival.beat_times():
		times.append(forest_seconds + seconds)
	return times


## El segundo de viaje en que entra el cartel con su nombre.
func title_seconds() -> float:
	return forest_seconds + _arrival.title_seconds()


# --- los pasos --------------------------------------------------------------------

func _tick_forest(delta: float) -> void:
	_clock += delta
	_overlay.cover((_clock - (forest_seconds - cover_seconds)) / maxf(cover_seconds, 0.01))
	if _tick_skip(delta):
		_skipping = true
	if _skipping or _clock >= forest_seconds:
		_begin_swap()


## El fuego tapó la pantalla: unos frames después, el cambio de mundo.
func _begin_swap() -> void:
	_step = Step.SWAP
	_clock = minf(_clock, forest_seconds)
	_overlay.cover(1.0)
	if _host != null:
		_host.prepare_departure()
	_cover_left = maxi(cover_frames, 1)
	_warmup_left = 0


func _tick_swap() -> void:
	if _cover_left > 0:
		_cover_left -= 1
		if _cover_left == 0:
			_enter_world()
		return
	_warmup_left -= 1
	if _warmup_left > 0:
		return
	_begin_plaza()


## El cambio de mundo, con la pantalla tapada: el mapa se va, entra el templo y
## nace Mythos, que prepara su llegada (MythosArrival llama a arrive).
func _enter_world() -> void:
	var boss := _host.enter_arena() if _host != null else null
	if boss == null:
		_teardown("no_arena")
		return
	_warmup_left = maxi(warmup_frames, 1)


## Arranca la llegada y le pasa el mundo y la pantalla: desde aquí los tiene
## ella, y el viaje suelta los suyos en este mismo frame.
func _begin_plaza() -> void:
	if not _begin_calm.is_valid():
		_teardown("no_arrival")
		return
	_step = Step.PLAZA
	_begin_calm.call()
	_release()
	_overlay.begin_clear()
	if _skipping:
		_arrival.skip()


func _tick_plaza(delta: float) -> void:
	_overlay.tick(delta)
	if not _arrival.is_calm_active():
		_finish()


## La llegada terminó (o alguien la saltó): la pelea ya empezó con el mundo
## devuelto, y el equipo cobra lo que se llevó del suelo del mapa.
func _finish() -> void:
	var skipped := _skipping
	var total := calm_elapsed()
	_step = Step.IDLE
	set_process(false)
	_overlay.clear()
	if _host != null:
		_host.settle_stage_loot()
	print("Boss cinematic: journey over after=%.2fs skipped=%s forest=%.2fs" % [
			total, skipped, _clock])


## Devuelve el mundo, el HUD, la pantalla dividida y la cámara. Se puede llamar siempre.
func _release() -> void:
	_freeze.thaw()
	if not _taken_over:
		return
	_taken_over = false
	BossScreen.release(self, _camera)


## La única salida de emergencia: fin de partida, mundo que se va, jefe que no
## llega. Deja todo como lo espera una partida recién empezada.
func _teardown(reason: String) -> void:
	var was_busy := _step != Step.IDLE or _taken_over or _freeze.is_frozen()
	_step = Step.IDLE
	set_process(false)
	_release()
	if _overlay != null:
		_overlay.clear()
	if was_busy:
		print("Boss cinematic: teardown reason=%s" % reason)


func _on_run_ended(_victory: bool) -> void:
	_teardown("run_ended")


# --- privados ---------------------------------------------------------------------

## La cámara del bosque, detrás y encima del equipo, mirándolo.
func _frame_forest(party: Array[Node3D]) -> void:
	var centroid := Vector3.ZERO
	for raider: Node3D in party:
		centroid += raider.global_position
	centroid /= float(maxi(party.size(), 1))
	var back := Vector3.BACK
	if not party.is_empty():
		back = party[0].global_transform.basis.z
		back.y = 0.0
		back = back.normalized() if back.length_squared() > 0.01 else Vector3.BACK
	_camera.global_position = centroid + back * forest_camera_back + Vector3.UP * forest_camera_height
	_camera.look_at(centroid + Vector3.UP * 1.2, Vector3.UP)


## True cuando algún raider mantuvo la acción de saltar lo suficiente. Quien
## la venía manteniendo desde antes (cargando un altar, reanimando) primero
## tiene que soltarla: nadie salta el viaje por accidente.
func _tick_skip(delta: float) -> bool:
	if not _taken_over:
		return false
	var pressed := false
	for slot: int in maxi(Coop.player_count, 1):
		if Input.is_action_pressed(Coop.action(slot, skip_action_name)):
			pressed = true
	if not _skip_armed:
		_skip_armed = not pressed
		pressed = false
	_skip_held = _skip_held + delta if pressed else 0.0
	return _skip_held >= skip_hold_seconds
