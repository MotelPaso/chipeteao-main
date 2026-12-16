class_name MythosCinematic
extends Node3D
## Las cinemáticas de Mythos. Mythos instancia esta escena bajo la arena
## cuando llega; como cuelga de la arena, muere con ella. Tiene dos ACTOS, y
## en los dos pasa lo mismo: el MUNDO se congela (WorldFreeze: arena,
## raiders, director y reloj), el HUD se oculta, en co-op queda una sola
## vista a pantalla completa y arranca la canción de esa fase.
##   LA LLEGADA (play). Lo que hace el fénix lo lleva el nodo Entrance y los
##     planos, el nodo Camera. Suena la canción de la primera fase (nodo
##     Music) y dura calm_seconds.
##   EL RENACER (play_rebirth), entre la primera fase y la segunda. Lo lleva
##     el nodo Rebirth con su cámara, suena la canción de la segunda fase
##     (nodo MusicReborn) y dura rebirth_seconds.
## Cada acto dura lo que la calma con que empieza su canción: cuando termina,
## Mythos pelea justo en el golpe de la música. El cartel (franjas, nombre,
## saltar y destellos) lo dibuja el nodo Overlay.
##
## EL RELOJ es tiempo de juego: un acto dura lo mismo en toda partida, con
## canción o sin ella, y la canción sigue ese reloj (BossSong.follow).
## Este nodo es PAUSABLE: el menú de pausa detiene el acto y la canción.
##
## SALTAR. Cualquier raider mantiene su acción de saltar (skip_action_name):
## la pelea sigue ya, la canción salta al final de su calma y el mapa a como
## queda al terminar el acto.
##
## DÓNDE. La llegada pasa donde Mythos aparece, salvo que el viaje le dé la
## percha de su arena (set_stage, MythosArrivalStage): ahí golpea el ídolo y
## planea hasta donde pelea.
##
## SALIDAS. Fin de partida (muerte de toda la party o extracción), cambio de
## etapa y «Salir al menú» pasan todas por _teardown(): devuelve el mundo, el
## HUD, la pantalla dividida y la cámara, y para las canciones.
## Contratos por nombre (los lee el harness): grupos "boss_cinematic" y
## "cinematic_camera"; is_calm_active, calm_elapsed, calm_progress y
## skip_action; y las líneas "Boss cinematic:".

enum Act { ARRIVAL, REBIRTH }

const GROUP := &"boss_cinematic"
const CAMERA_GROUP := &"cinematic_camera"
## El HUD, la pantalla dividida y la cámara, compartidos con la otra cinemática de jefe.
const BossScreen := preload("res://scripts/enemies/mythos/boss_screen.gd")
## Metros sobre el jefe alrededor de los que flotan las brasas del mapa
## durante un acto.
const EMBER_FOCUS_HEIGHT: float = 3.0
## Nombre de cada acto en el log, en el orden de Act.
const ACT_NAMES: Array[String] = ["arrival", "rebirth"]

@export_group("Calma")
## Segundos de calma al principio de la canción de la primera fase: lo que dura la llegada.
@export var calm_seconds: float = 15.24
## Segundos de calma al principio de la canción de la segunda fase: lo que dura el renacer.
@export var rebirth_seconds: float = 9.7
## Segundos finales de la llegada en que la cámara vuelve sola a la del raider, para que la pelea empiece sin corte (0 = corta con el destello; en co-op siempre corta).
@export var return_seconds: float = 0.35

@export_group("Saltar")
## Acción que cada raider mantiene para saltar una cinemática.
@export var skip_action_name: StringName = &"interact"
## Segundos que hay que mantenerla.
@export var skip_hold_seconds: float = 0.8
## Texto de la indicación de saltar.
@export var skip_hint_text: String = "Mantén para saltar"

@export_group("Cartel")
## Texto bajo el nombre del jefe en la llegada.
@export var subtitle_text: String = "El fénix de las brasas"
## Texto bajo su nombre nuevo en el renacer.
@export var reborn_subtitle_text: String = "Renacido de sus cenizas"
## Sonido del nombre al caer (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var title_sfx: StringName = &"boss_title"
## Temblor de cámara cuando el nombre cae, en metros de pantalla.
@export var title_shake: float = 0.25
## Fuerza con que el nombre sacude la imagen al caer (0-1).
@export_range(0.0, 1.0) var title_hit: float = 0.4

var _boss: Mythos = null
var _transformation: HellTransformation = null
var _freeze: WorldFreeze = WorldFreeze.new()
var _act: Act = Act.ARRIVAL
## Lo que dura el acto en curso y la canción que lo acompaña.
var _act_seconds: float = 8.0
var _song: BossSong = null
var _active: bool = false
var _elapsed: float = 0.0
## True mientras este nodo tiene tomados el mundo, el HUD y la cámara.
var _taken_over: bool = false
var _skip: MythosSkipHold = MythosSkipHold.new()
## Dónde pasa la llegada: donde aparece, o la percha de la arena del viaje.
var _arrival_stage: MythosArrivalStage = MythosArrivalStage.new()
## True si la cámara ya volvió sola a la del raider.
var _returned: bool = false

@onready var _camera: MythosCinematicCamera = $Camera
@onready var _entrance: MythosEntrance = $Entrance
@onready var _rebirth: MythosRebirthAct = $Rebirth
@onready var _rebirth_camera: MythosRebirthCamera = $Rebirth/Camera
@onready var _music: BossSong = $Music
@onready var _music_reborn: BossSong = $MusicReborn
@onready var _overlay: MythosCinematicOverlay = $Overlay
@onready var _punch: CinematicPunch = $Punch


func _ready() -> void:
	add_to_group(GROUP)
	_camera.add_to_group(CAMERA_GROUP)
	_rebirth_camera.add_to_group(CAMERA_GROUP)
	_entrance.shake_requested.connect(_camera.shake)
	_entrance.flash_requested.connect(_overlay.flash)
	_entrance.hit_requested.connect(_on_hit_requested)
	_entrance.rush_requested.connect(_punch.set_rush)
	_overlay.title_landed.connect(_on_title_landed)
	_rebirth.shake_requested.connect(_rebirth_camera.shake)
	_rebirth.flash_requested.connect(_overlay.flash)
	# En co-op salta J1: el ícono es el de su mando (o su teclado).
	_overlay.set_skip_hint(String(Coop.action(0, skip_action_name)), skip_hint_text,
			PadGlyphs.device_for(0) if Coop.is_coop() else InputHints.FOLLOW_LAST)
	_song = _music
	set_process(false)


func _exit_tree() -> void:
	_teardown("exit_tree")


func _process(delta: float) -> void:
	if not _active:
		return
	if not is_instance_valid(_boss) or not _boss.is_inside_tree():
		_teardown("boss_gone")
		return
	_elapsed += delta
	_advance_act(calm_progress(), delta)
	_punch.tick(delta)
	_overlay.show_progress(_elapsed, _title_fraction() * _act_seconds,
			_skip.fraction(skip_hold_seconds))
	_song.follow(_elapsed, delta)
	if _skip.tick(delta, skip_action_name, skip_hold_seconds):
		_finish(true)
	elif _elapsed >= _act_seconds:
		_finish(false)


# --- lo que piden Mythos y el harness ---------------------------------------------

## La llegada: congela el mundo, toma la pantalla y pone la canción de la
## primera fase. Al terminar llama a Mythos.finish_calm().
func play(boss: Mythos, transformation: HellTransformation) -> void:
	if _active:
		return
	_boss = boss
	_transformation = transformation
	_begin_act(Act.ARRIVAL, calm_seconds, _music)


## El renacer, con Mythos ya en cenizas: la canción de la primera fase le
## deja el lugar a la de la segunda. True si esta cinemática lo lleva; al
## terminar llama a Mythos.finish_rebirth().
func play_rebirth(boss: Mythos) -> bool:
	if _active or not is_inside_tree() or not RunState.run_active:
		return false
	_boss = boss
	if _music_reborn.has_song():
		_music.hand_over()
	_begin_act(Act.REBIRTH, rebirth_seconds, _music_reborn)
	return true


func is_calm_active() -> bool:
	return _active


## Segundos de juego que lleva el acto en curso.
func calm_elapsed() -> float:
	return _elapsed


## Avance del acto en curso (0-1).
func calm_progress() -> float:
	return clampf(_elapsed / maxf(_act_seconds, 0.01), 0.0, 1.0)


## Segundos de la llegada que pasan hasta que Mythos golpea el suelo: desde
## ahí arde el bosque.
func impact_seconds() -> float:
	return calm_seconds * _entrance.impact_fraction


## Nombre base de la acción de saltar (el harness la mantiene).
func skip_action() -> StringName:
	return skip_action_name


## La percha de la arena del viaje (MythosJourney la da antes de la llegada):
## la llegada golpea ahí y planea hasta donde pelea.
func set_stage(stage: MythosArrivalStage) -> void:
	_arrival_stage = stage if stage != null else MythosArrivalStage.new()


## Donde golpea `boss` al llegar (lo que arde primero).
func landing_point(boss: Node3D) -> Vector3:
	return _arrival_stage.landing(boss)


## El plano en curso de la llegada (MythosCinematicCamera.Shot; -1 sin llegada)
## y su cámara: el viaje mide con ellos lo que tapa cada plano.
func arrival_shot() -> int:
	return _camera.shot_index() if _active and _act == Act.ARRIVAL else -1


func arrival_camera() -> Camera3D:
	return _camera


## Dónde está el fénix ahora en la llegada (lo que sigue la cámara).
func bird_point() -> Vector3:
	return _entrance.bird_point()


## El viaje que lleva esta cinemática (MythosJourney) ya saltó su parte: el
## acto en curso termina ya, como si alguien hubiera mantenido la acción.
func skip() -> void:
	if _active:
		_finish(true)


## True si la llegada tiene canción (el viaje lo dice en su línea de log).
func has_arrival_song() -> bool:
	return _music.has_song()


## Alto de cada franja negra del cartel, como fracción del alto de la
## pantalla (el viaje pone las suyas iguales desde el bosque).
func bar_height_ratio() -> float:
	return _overlay.bar_height_ratio


## Los segundos de la llegada en que caen sus golpes: el anillo, el ascenso,
## la cima, el golpe contra el suelo, la salida de la columna y el grito.
func beat_times() -> PackedFloat32Array:
	var times := PackedFloat32Array()
	for fraction: float in [_entrance.comet_until, _entrance.ring_until, _entrance.apex_fraction,
			_entrance.impact_fraction, _entrance.reveal_fraction, _entrance.roar_fraction]:
		times.append(fraction * calm_seconds)
	return times


## El segundo de la llegada en que entra el cartel con su nombre.
func title_seconds() -> float:
	return _entrance.roar_fraction * calm_seconds


## El jefe murió: la canción que esté sonando se apaga de a poco. Si en
## `rebirth_in` segundos va a renacer, la de la segunda fase queda avisada.
func fade_out_song(rebirth_in: float = -1.0) -> void:
	_music_reborn.fade_out()
	_music.fade_out(_music_reborn.cue(rebirth_in, rebirth_seconds) if rebirth_in >= 0.0 else INF)


## Destello a pantalla completa: el del golpe con que termina un acto.
## Mythos lo pide de nuevo en su ataque más fuerte.
func flash() -> void:
	_overlay.flash_end()


# --- actos ------------------------------------------------------------------------

## Arranca un acto de `seconds` segundos con la canción `song`.
func _begin_act(act: Act, seconds: float, song: BossSong) -> void:
	_act = act
	_act_seconds = seconds
	_song = song
	_elapsed = 0.0
	_skip.reset()
	_active = true
	_returned = false
	# El encuadre mide la escenografía: tiene que pasar antes de congelarla.
	_stage_act()
	_take_over()
	_song.set_pausable(true)
	_song.start(seconds)
	var manager := get_tree().get_first_node_in_group("run_manager")
	if manager != null and manager.has_signal("run_ended") \
			and not manager.is_connected("run_ended", _on_run_ended):
		manager.connect("run_ended", _on_run_ended)
	set_process(true)
	_advance_act(0.0, 0.0)
	print("Boss cinematic: started calm=%.2fs song=%s audio=%s act=%s" % [
			seconds, _song.has_song(), AudioServer.get_driver_name(), ACT_NAMES[_act]])


## Fija el encuadre del acto y arranca lo que hace el fénix: dónde está el
## jefe y de qué lado está la party.
func _stage_act() -> void:
	var facing := Vector3.BACK
	# Queda de frente al plano héroe (-Z es su frente), con las alas abiertas
	# hacia la cámara.
	if _act == Act.ARRIVAL:
		facing = _arrival_stage.stage(_boss, _camera, _entrance, _act_seconds)
	else:
		var boss_point := _boss.global_position
		var toward := MythosArrivalStage.party_offset(get_tree(), boss_point)
		var away := toward.normalized() if toward.length_squared() > 0.01 else Vector3.BACK
		_rebirth_camera.frame(boss_point, away)
		facing = _rebirth_camera.hero_side()
		_rebirth.begin(_boss, _transformation, boss_point, _act_seconds)
	_boss.rotation.y = atan2(-facing.x, -facing.z)


## Un frame del acto: lo que hace el fénix, la cámara y hacia dónde mira.
## Las brasas del mapa se quedan alrededor del jefe.
func _advance_act(progress: float, delta: float) -> void:
	var view := _act_camera()
	if _act == Act.ARRIVAL:
		_entrance.advance(progress)
		_camera.shoot(progress, _entrance.bird_point(), _boss.rig.body_height(), delta)
		_return_camera()
	else:
		_rebirth.advance(progress)
		_rebirth_camera.shoot(progress, _boss.rig.body_height(), delta)
	if progress >= _title_fraction():
		# Ya a la vista, no le saca los ojos de encima a la cámara.
		_boss.rig.gaze_at(view.global_position)
	if _transformation != null and is_instance_valid(_transformation):
		_transformation.set_focus(_boss.global_position + Vector3.UP * EMBER_FOCUS_HEIGHT)


func _act_camera() -> Camera3D:
	return _camera if _act == Act.ARRIVAL else _rebirth_camera


## En los últimos return_seconds de la llegada la cámara vuelve sola a la del
## raider: la pelea empieza sin corte. En co-op no: ahí la pantalla vuelve a
## dividirse.
func _return_camera() -> void:
	var left := _act_seconds - _elapsed
	if return_seconds <= 0.0 or left >= return_seconds or Coop.is_coop():
		return
	_camera.return_to(BossScreen.camera_before(self), 1.0 - left / return_seconds)
	_returned = true


## La entrada pide un golpe en la imagen, centrado en el fénix.
func _on_hit_requested(strength: float, wave: float) -> void:
	var at := CinematicPunch.screen_point(_act_camera(), _entrance.bird_point())
	_punch.hit(strength, at)
	_punch.shockwave(wave, at)


## El nombre terminó de caer: su golpe.
func _on_title_landed() -> void:
	if not _active:
		return
	_act_camera().call(&"shake", title_shake, 0.35)
	_punch.hit(title_hit)
	Sfx.play(title_sfx)


## Fracción del acto (0-1) en que aparece el nombre: con el grito.
func _title_fraction() -> float:
	return _entrance.roar_fraction if _act == Act.ARRIVAL else _rebirth.roar_fraction


func _stop_act() -> void:
	if _entrance != null:
		_entrance.stop()
	if _rebirth != null:
		_rebirth.stop()


## El acto terminó (o alguien lo saltó): devuelve la pantalla y avisa al jefe.
func _finish(skipped: bool) -> void:
	_active = false
	set_process(false)
	_stop_act()
	var song_target := _elapsed + _song.lead_seconds
	if skipped:
		if _transformation != null and is_instance_valid(_transformation):
			_transformation.finish_now()
			if _act == Act.REBIRTH and is_instance_valid(_boss):
				# Si el fuego de la segunda fase todavía no había salido, sale ya.
				_transformation.ascend(_boss.global_position, 0.0)
			_transformation.ascend_now()
		song_target = _act_seconds + _song.lead_seconds
		_song.jump_to(_act_seconds)
		if _act == Act.ARRIVAL:
			_entrance.light_braziers_now()
	_release()
	# Desde aquí la canción ya no sigue a la cinemática: no se corta con las
	# pausas del juego (subidas de nivel, vendedor, menú de pausa).
	_song.set_pausable(false)
	_overlay.flash_end(_returned and not skipped)
	print(("Boss cinematic: ended after=%.2fs skipped=%s song_target=%.2f song_actual=%s"
			+ " resyncs=%d act=%s") % [_elapsed, skipped, song_target, _song.position_text(),
			_song.resyncs(), ACT_NAMES[_act]])
	if not is_instance_valid(_boss):
		return
	if _act == Act.ARRIVAL:
		_boss.finish_calm(_elapsed, skipped)
	else:
		_boss.finish_rebirth(_elapsed, skipped)


## Toma el mundo y la pantalla. Lo que se toma aquí se devuelve en _release().
func _take_over() -> void:
	var keep: Array[Node] = [self, _boss]
	if _transformation != null and is_instance_valid(_transformation):
		keep.append(_transformation)
	# Los braseros de la arena se encienden con el golpe, en plena llegada.
	if _act == Act.ARRIVAL:
		keep.append_array(get_tree().get_nodes_in_group(MythosEntrance.BRAZIER_GROUP))
	_freeze.freeze(get_tree(), keep)
	# Los números de daño que estaban en el aire quedarían ahí todo el acto.
	Pools.release_live_of(Pools.DAMAGE_POPUP_SCENE)
	BossScreen.take(self, _act_camera())
	if _act == Act.ARRIVAL:
		_overlay.open(_boss.boss_title, subtitle_text, false)
	else:
		_overlay.open(_boss.reborn_title(), reborn_subtitle_text, true)
	_taken_over = true


## Devuelve el mundo, el HUD, la pantalla dividida y la cámara. Se puede
## llamar siempre.
func _release() -> void:
	if not _taken_over:
		return
	_taken_over = false
	_freeze.thaw()
	# El viewport raíz vuelve a tener la MISMA cámara que tenía antes de la
	# cinemática, en solitario y en co-op, y el HUD vuelve con la última
	# cinemática de jefe que suelta la pantalla (BossScreen).
	BossScreen.release(self, _act_camera())
	_overlay.close()
	_punch.clear()
	if _transformation != null and is_instance_valid(_transformation):
		_transformation.set_focus(Vector3.INF)


## La única salida de emergencia: fin de partida, arena que se va, jefe que
## desaparece. Deja todo como lo espera una partida recién empezada.
func _teardown(reason: String) -> void:
	var was_busy := _active or _taken_over \
			or (_music != null and (_music.is_live() or _music_reborn.is_live()))
	_active = false
	set_process(false)
	_stop_act()
	_release()
	if _overlay != null:
		_overlay.clear()
	if _music != null:
		_music.halt()
		_music_reborn.halt()
	if was_busy:
		print("Boss cinematic: teardown reason=%s" % reason)


func _on_run_ended(_victory: bool) -> void:
	_teardown("run_ended")
