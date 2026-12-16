class_name MythosJourney
extends Node3D
## EL VIAJE de Mythos a su arena, de una sola pieza: del rapto en el mapa al
## cartel en la plaza del templo. Es la escena `cinematic_scene` de su fila en
## BossArenaCatalog: BossArenaHost la cuelga de sí mismo cuando empieza el
## viaje y llama a play(host).
##
## TRES PASOS:
##   1. EL BOSQUE (forest_seconds, sin canción), en el mapa de la etapa: la
##      sombra del fénix llega por el bosque, su silueta tapa el cielo sobre
##      el equipo y una columna de fuego se lleva a cada raider (nodo
##      Forest). Al final el fuego tapa la pantalla entera (nodo Overlay).
##   2. EL TÚNEL DE FUEGO, con la pantalla tapada (tunnel_seconds): el fuego
##      corre como un túnel por el que el equipo es llevado. Ahí dentro va EL
##      CAMBIO DE MUNDO: cover_frames frames con el equipo todavía en el mapa
##      (BossArenaHost.prepare_departure), después
##      BossArenaHost.enter_arena() y warmup_frames para que la arena se
##      dibuje una vez. No suena la canción ni corre el reloj de ningún plano:
##      el tirón del primer dibujo no atrasa ningún corte.
##   3. LA PLAZA: el acto de llegada de Mythos (la cinemática del nodo
##      Arrival, MythosCinematic), que dura la calma de su canción; la pelea
##      empieza cuando la canción entra de lleno. La llegada usa la percha y el
##      camino de llegada de la arena (MythosArrivalStage): la cámara vuela
##      sobre la jungla, Mythos golpea el ídolo y planea hasta donde pelea.
## Cada plano de los dos actos imprime su línea al terminar, con lo que tapó
## la vista (MythosJourneyShots).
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
@export var forest_seconds: float = 5.7
## Segundos del final del bosque en que el fuego sube hasta tapar la pantalla.
@export var cover_seconds: float = 1.2
## Sonido con que empieza el viaje (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var start_sfx: StringName = &"phoenix_call"
## Cuánto se oscurecen los bordes mientras la sombra se acerca (0-1).
@export_range(0.0, 1.0) var omen_dread: float = 0.8
## Temblor de cámara (0-1) cuando la silueta pasa sobre el equipo.
@export_range(0.0, 1.0) var shadow_shake: float = 0.6
## Fuerza con que ese paso sacude la imagen (0-1).
@export_range(0.0, 1.0) var shadow_hit: float = 0.55
## Temblor de cámara (0-1) cuando estalla cada columna de fuego.
@export_range(0.0, 1.0) var column_shake: float = 0.9
## Fuerza con que cada columna sacude la imagen (0-1).
@export_range(0.0, 1.0) var column_hit: float = 0.9
## Líneas de velocidad (0-1) mientras las columnas suben al cielo.
@export_range(0.0, 1.0) var rise_rush: float = 0.7

@export_group("Túnel de fuego")
## Segundos que el equipo va por el túnel de fuego, con la pantalla tapada: ahí dentro va el cambio de mundo.
@export var tunnel_seconds: float = 1.1
## Sonido del túnel (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var tunnel_sfx: StringName = &"fire_rush"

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
## Segundos de juego del bosque y del túnel.
var _clock: float = 0.0
var _tunnel_clock: float = 0.0
## Frames que faltan con la pantalla tapada: antes del cambio de mundo y después.
var _cover_left: int = 0
var _warmup_left: int = 0
## True mientras este nodo tiene tomados el mundo, el HUD y la cámara.
var _taken_over: bool = false
var _skip: MythosSkipHold = MythosSkipHold.new()
var _shots: MythosJourneyShots = MythosJourneyShots.new()
## True desde que alguien saltó el bosque hasta que termina el viaje.
var _skipping: bool = false

@onready var _camera: Camera3D = $Camera
@onready var _overlay: MythosJourneyOverlay = $Overlay
@onready var _arrival: MythosCinematic = $Arrival
@onready var _forest: MythosJourneyForest = $Forest
@onready var _punch: CinematicPunch = $Punch


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_camera.add_to_group(CAMERA_GROUP)
	_forest.shadow_crossed.connect(_on_shadow_crossed)
	_forest.column_rose.connect(_on_column_rose)
	set_process(false)


func _exit_tree() -> void:
	_teardown("exit_tree")


func _process(delta: float) -> void:
	match _step:
		Step.FOREST:
			_tick_forest(delta)
		Step.SWAP:
			_tick_swap(delta)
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
	_tunnel_clock = 0.0
	_skip.reset()
	_skipping = false
	# El acto del bosque mide el mapa: tiene que pasar antes de congelarlo.
	_begin_forest(host.party().bodies())
	var keep: Array[Node] = [self]
	_freeze.freeze(get_tree(), keep)
	# Los números de daño que estaban en el aire quedarían ahí todo el viaje.
	Pools.release_live_of(Pools.DAMAGE_POPUP_SCENE)
	var manager := get_tree().get_first_node_in_group("run_manager")
	if manager != null and manager.has_signal("run_ended") \
			and not manager.is_connected("run_ended", _on_run_ended):
		manager.connect("run_ended", _on_run_ended)
	print("Boss cinematic: started calm=%.2fs song=%s audio=%s act=forest" % [
			forest_seconds + tunnel_seconds + _arrival.calm_seconds, _arrival.has_arrival_song(),
			AudioServer.get_driver_name()])
	BossScreen.take(self, _camera)
	_overlay.open(_arrival.bar_height_ratio())
	_punch.set_dread(omen_dread)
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


## Segundos de juego que lleva el viaje: el bosque, el túnel y la plaza.
func calm_elapsed() -> float:
	return _clock + _tunnel_clock + (_arrival.calm_elapsed() if _step == Step.PLAZA else 0.0)


## Avance del viaje (0-1).
func calm_progress() -> float:
	return clampf(calm_elapsed() / maxf(forest_seconds + tunnel_seconds + _arrival.calm_seconds,
			0.01), 0.0, 1.0)


## En qué paso anda: "idle", "forest" (en el mapa), "swap" (el túnel y el
## cambio de mundo, con la pantalla tapada) o "plaza" (en el templo).
func act_name() -> StringName:
	return STEP_NAMES[_step]


## True mientras el fuego tapa la pantalla entera.
func is_screen_covered() -> bool:
	return _step == Step.SWAP or _overlay.is_covered()


## Nombre base de la acción de saltar (el harness la mantiene).
func skip_action() -> StringName:
	return skip_action_name


## Los segundos de viaje en que entra cada plano del bosque y cae cada golpe de la plaza.
func shot_times() -> PackedFloat32Array:
	var times := PackedFloat32Array([0.0, _forest.eclipse_from, _forest.shadow_until,
			_forest.rise_from])
	for seconds: float in _arrival.beat_times():
		times.append(forest_seconds + tunnel_seconds + seconds)
	return times


## El segundo de viaje en que entra el cartel con su nombre.
func title_seconds() -> float:
	return forest_seconds + tunnel_seconds + _arrival.title_seconds()


# --- los pasos --------------------------------------------------------------------

func _tick_forest(delta: float) -> void:
	_clock += delta
	_overlay.cover((_clock - (forest_seconds - cover_seconds)) / maxf(cover_seconds, 0.01))
	var shot := _forest.advance(_clock, _camera)
	_shots.frame(shot, _clock, _camera, _forest.subjects())
	if shot == MythosJourneyForest.Shot.RISE:
		_punch.set_dread(0.0)
		_punch.set_rush(rise_rush)
	_punch.tick(delta)
	if _taken_over and _skip.tick(delta, skip_action_name, skip_hold_seconds):
		_skipping = true
	if _skipping or _clock >= forest_seconds:
		_begin_swap()


## El fuego tapó la pantalla: empieza el túnel y, unos frames después, va el
## cambio de mundo.
func _begin_swap() -> void:
	_step = Step.SWAP
	_clock = minf(_clock, forest_seconds)
	_tunnel_clock = 0.0
	_overlay.rush(0.0)
	_punch.clear()
	Sfx.play(tunnel_sfx)
	_shots.clear()
	_forest.stop()
	if _host != null:
		_host.prepare_departure()
	_cover_left = maxi(cover_frames, 1)
	_warmup_left = 0


## Un frame del túnel: el fuego corre mientras, tapado por él, pasa el cambio
## de mundo. Termina cuando el templo ya se dibujó y el túnel duró lo suyo (o
## alguien lo saltó).
func _tick_swap(delta: float) -> void:
	if _tunnel_clock < tunnel_seconds:
		_tunnel_clock += delta
	_overlay.rush(_tunnel_clock)
	if _cover_left > 0:
		_cover_left -= 1
		if _cover_left == 0:
			_enter_world()
		return
	_warmup_left -= 1
	if _warmup_left > 0 or (_tunnel_clock < tunnel_seconds and not _skipping):
		return
	_begin_plaza()


## El cambio de mundo, con la pantalla tapada: el mapa se va, entra el templo y
## nace Mythos, que prepara su llegada (MythosArrival llama a arrive).
func _enter_world() -> void:
	var boss := _host.enter_arena() if _host != null else null
	if boss == null:
		_teardown("no_arena")
		return
	_arrival.set_stage(MythosArrivalStage.of_arena(_host.boss_arena()))
	# Medir la arena cuesta un tirón: con la pantalla tapada y sin canción.
	_begin_plaza_shots(boss)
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
	var camera := _arrival.arrival_camera()
	_shots.frame(_arrival.arrival_shot(), calm_elapsed(), camera, _bird_points(camera))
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
	_punch.clear()
	_shots.clear()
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
	_shots.clear()
	if _forest != null:
		_forest.stop()
	if _overlay != null:
		_overlay.clear()
	if _punch != null:
		_punch.clear()
	if was_busy:
		print("Boss cinematic: teardown reason=%s" % reason)


func _on_run_ended(_victory: bool) -> void:
	_teardown("run_ended")


## La silueta del fénix pasó sobre el equipo: tapa el cielo un instante.
func _on_shadow_crossed() -> void:
	_forest.shake(shadow_shake)
	_punch.hit(shadow_hit)


## Estalló la columna de un raider.
func _on_column_rose() -> void:
	_forest.shake(column_shake)
	_punch.hit(column_hit)


# --- privados ---------------------------------------------------------------------

## Arranca el acto del bosque con `party` y junta la decoración del mapa
## que podría tapar a los raiders en sus planos.
func _begin_forest(party: Array[Node3D]) -> void:
	var facing := Vector3.FORWARD
	if not party.is_empty():
		facing = -party[0].global_transform.basis.z
	var sun: DirectionalLight3D = null
	var stage := RunRoot.stage_parent(get_tree())
	if stage != null:
		for node: Node in stage.find_children("*", "DirectionalLight3D", true, false):
			sun = node as DirectionalLight3D
			break
	_forest.begin(party, sun, facing)
	var keep := Vector3.ZERO
	for raider: Node3D in party:
		keep += raider.global_position / float(party.size())
	var no_bodies: Array[Node3D] = []
	_shots.begin_act("forest", MythosJourneySight.stage_holders(get_tree()), [self], keep, true,
			no_bodies, _forest.shot_eyes)
	_forest.face_clear(_shots.large_blocking)


## Las líneas de la plaza: filman a Mythos y cuentan lo que lo tapa de la
## arena (menos él, el infierno y los raiders, que cuentan aparte). Corre en
## el cambio de mundo, con la arena ya armada y la pantalla tapada; `boss`
## es el jefe que acaba de nacer en ella.
func _begin_plaza_shots(boss: Node3D) -> void:
	var arena := _host.boss_arena() if _host != null else null
	var raiders: Array[Node3D] = []
	var skip: Array[Node] = [self]
	for group: StringName in [&"player", &"downed_players"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if node is Node3D:
				raiders.append(node as Node3D)
				skip.append(node)
	skip.append(boss)
	skip.append_array(get_tree().get_nodes_in_group(&"stage_transformation"))
	var holders: Array[Node] = []
	if arena != null:
		holders.append(arena)
	_shots.begin_act("plaza", holders, skip, Vector3.ZERO, false, raiders)


## Puntos del cuerpo de Mythos para medir si algo lo tapa: el centro y los
## bordes, respecto de cómo lo mira `camera`.
func _bird_points(camera: Camera3D) -> Array[Vector3]:
	var bird := _arrival.bird_point()
	var side := camera.global_basis.x if camera != null else Vector3.RIGHT
	return [bird, bird + side * 2.2, bird - side * 2.2, bird + Vector3.UP * 2.0,
			bird - Vector3.UP * 1.0]
