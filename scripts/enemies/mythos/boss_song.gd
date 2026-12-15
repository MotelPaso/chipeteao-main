class_name BossSong
extends AudioStreamPlayer
## Una canción de un jefe (nodos Music y MusicReborn de MythosCinematic.tscn:
## una por fase). La cinemática le dice cuándo arrancar y qué reloj seguir;
## este nodo sabe sonar por el bus de música, volver al final de la calma
## cuando la canción se acaba, quedarse pegado al reloj del juego y apagarse
## de a poco. Con lead_seconds la canción va ADELANTADA a su acto: lo fuerte
## de la canción llega esos segundos antes de que el acto termine. Si el acto
## se anuncia con tiempo (cue: el renacer, mientras Mythos parece muerto)
## arranca sola esos segundos antes; si no, empieza ya avanzada.
##
## EL RELOJ lo lleva la cinemática, en tiempo de juego. Con un driver de audio
## real la canción se reacomoda si se desfasa de ese reloj; con el driver
## "Dummy" (corridas sin ventana) su posición nunca se lee, porque ahí corre
## con el reloj de pared y daría una calma distinta en cada corrida.
## EL PULSO: con bpm la canción dice dónde cae cada pulso y cada compás
## (song_seconds, beat_now). Los ataques del jefe lo leen con BossBeat para
## caer a tiempo, y la canción que suena escribe cada frame el uniform global
## boss_beat (1 en cada pulso, se apaga hasta el siguiente), que hace latir
## lo que brilla en la pelea.
## Contratos por nombre (los lee el harness): grupo "boss_music" y las líneas
## "Boss music:".

const GROUP := &"boss_music"
## Segundos mínimos entre dos reacomodos de la canción.
const RESYNC_COOLDOWN: float = 0.5
## Volumen, en dB, al que la canción cuenta como apagada.
const SILENT_DB: float = -60.0
## Uniform global (project.godot, [shader_globals]) con el latido del pulso.
const PULSE_GLOBAL := &"boss_beat"

@export_group("Canción")
## Canción del jefe. Vacío = la cinemática y la pelea corren sin música.
@export var song: AudioStream
## Volumen de la canción, en dB: 0 = el del archivo, más arriba puede saturar (el slider «Música» de Ajustes va encima).
@export var song_volume_db: float = -6.0
## Desfase en segundos entre la canción y el reloj de la calma a partir del cual se reacomoda la canción.
@export var resync_threshold: float = 0.12
## Segundos que tarda la canción en apagarse cuando el jefe muere.
@export var fade_seconds: float = 5.0
## Segundos que tarda en apagarse cuando la reemplaza la canción de otra fase.
@export var handover_seconds: float = 1.2
## Segundos que la canción va adelantada a su acto: arranca así de antes y su parte fuerte cae esos segundos antes de que el acto termine (0 = cae justo al terminar).
@export var lead_seconds: float = 0.0

@export_group("Pulso")
## Pulsos por minuto de la canción (0 = la canción no marca el pulso y los ataques van a su propio ritmo).
@export var bpm: float = 0.0
## Segundo de la canción en que cae su primer pulso. Ajuste fino: si los golpes se oyen adelantados, súbelo de a 0,01; si se oyen atrasados, bájalo.
@export var first_beat_seconds: float = 0.0
## Pulsos por compás.
@export var beats_per_bar: int = 4
## Pulso (contado desde first_beat_seconds, desde 0) con que empieza un compás: el golpe fuerte de la canción.
@export var bar_start_beat: int = 0
## Cuánto late lo que brilla en cada pulso (0 = nada) y cuánto más en el primero de cada compás.
@export_range(0.0, 1.0) var pulse_strength: float = 0.7
@export_range(0.0, 1.0) var bar_accent: float = 0.3
## Rapidez con que se apaga el latido después de cada pulso (más = más seco).
@export var pulse_decay: float = 5.0

var _dummy_audio: bool = false
## True desde start() hasta que la canción se corta o termina de apagarse.
var _live: bool = false
var _resync_left: float = 0.0
var _resyncs: int = 0
var _fade_tween: Tween = null
## Aviso pendiente (cue): segundos que faltan para arrancar sola, desde qué
## segundo de la canción y adónde vuelve cuando se acaba.
var _cue_left: float = 0.0
var _cue_pending: bool = false
var _cue_from: float = 0.0
var _cue_loop_from: float = 0.0
## True si arrancó sola, antes que su acto, y el acto todavía no empezó.
var _early: bool = false
## Reloj de la canción con el driver "Dummy" (segundos de la canción, en
## tiempo de juego), adónde vuelve al acabarse y cuánto dura.
var _clock: float = 0.0
var _loop_from: float = 0.0
var _length: float = 0.0
## Frame en que la cinemática fijó el reloj (follow): ese frame no avanza solo.
var _follow_frame: int = -1
## Orden en que arrancó: la canción actual es la última que arrancó.
var _start_order: int = 0
## True si este nodo está escribiendo el latido global.
var _pulsing: bool = false
static var _starts: int = 0


func _ready() -> void:
	add_to_group(GROUP)
	bus = Sfx.MUSIC_BUS_NAME
	_dummy_audio = AudioServer.get_driver_name() == "Dummy"
	set_process(false)


func _exit_tree() -> void:
	_stop_pulse()


## Corre mientras hay un aviso pendiente (cuenta, en tiempo de juego, lo que
## falta para arrancar antes que su acto) y mientras la canción suena (su
## reloj sin driver real y el latido del pulso).
func _process(delta: float) -> void:
	if _cue_pending:
		_cue_left -= delta
		if _cue_left <= 0.0:
			_cue_pending = false
			_early = true
			_begin(_cue_loop_from, _cue_from)
			print("Boss music: started ahead of its act lead=%.2fs" % lead_seconds)
	if not _live:
		if not _cue_pending:
			set_process(false)
		return
	if _dummy_audio and _follow_frame != Engine.get_process_frames():
		_advance_clock(delta)
	_write_pulse()


## La canción que suena ahora (la última que arrancó de las que siguen en
## curso), o null.
static func current(tree: SceneTree) -> BossSong:
	var best: BossSong = null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var song := node as BossSong
		if song != null and song.is_live() and (best == null or song._start_order > best._start_order):
			best = song
	return best


## Segundo de la canción que se oye ahora (con el driver "Dummy", su reloj en
## tiempo de juego), o -1 si no suena.
func song_seconds() -> float:
	if not _live:
		return -1.0
	if _dummy_audio:
		return _clock
	return maxf(get_playback_position() + AudioServer.get_time_since_last_mix()
			- AudioServer.get_output_latency(), 0.0)


## True si la canción marca el pulso (tiene bpm) y está sonando.
func has_pulse() -> bool:
	return _live and bpm > 0.0


## Segundos que dura un pulso.
func seconds_per_beat() -> float:
	return 60.0 / maxf(bpm, 1.0)


## Pulsos desde el primero de la canción hasta lo que se oye ahora (con
## decimales: 12.5 = a mitad del pulso 12).
func beat_now() -> float:
	return (song_seconds() - first_beat_seconds) / seconds_per_beat()


## True si hay una canción puesta.
func has_song() -> bool:
	return song != null


## True mientras la canción está en curso, aunque el juego esté en pausa
## (`playing` lee false con el árbol pausado).
func is_live() -> bool:
	return _live


## Avisa que el acto de esta canción empieza en `wait` segundos. Si va
## adelantada (lead_seconds) arranca sola esos segundos antes, o ya mismo y
## avanzada si el aviso llegó con menos tiempo. Devuelve los segundos que
## faltan para que suene (INF si no va a sonar antes que su acto).
func cue(wait: float, loop_from: float) -> float:
	if song == null or lead_seconds <= 0.0 or _live:
		return INF
	_cue_left = maxf(wait - lead_seconds, 0.0)
	_cue_pending = true
	_cue_from = maxf(lead_seconds - wait, 0.0)
	_cue_loop_from = loop_from
	set_process(true)
	return _cue_left


## Arranca la canción con su acto. Cuando se acaba vuelve a `loop_from`
## segundos (el final de la calma), no al principio. Si ya venía sonando
## adelantada (cue) no se corta; si va adelantada y nadie la avisó, empieza
## avanzada lead_seconds.
func start(loop_from: float) -> void:
	if song == null:
		return
	_cue_pending = false
	if _early and _live:
		_early = false
		return
	_begin(loop_from, lead_seconds)


## Mantiene la canción pegada a `clock` (los segundos de juego que lleva la
## calma), con su adelanto. Se llama cada frame mientras la calma corre.
func follow(clock: float, delta: float) -> void:
	_resync_left = maxf(_resync_left - delta, 0.0)
	if _dummy_audio and _live:
		# Sin driver real el reloj de la canción es el de la calma.
		_clock = clock + lead_seconds
		_follow_frame = Engine.get_process_frames()
		return
	if song == null or _dummy_audio or not playing or _resync_left > 0.0:
		return
	var heard := get_playback_position() + AudioServer.get_time_since_last_mix() \
			- AudioServer.get_output_latency()
	if absf(heard - clock - lead_seconds) > resync_threshold:
		seek(clock + lead_seconds)
		_resync_left = RESYNC_COOLDOWN
		_resyncs += 1


## Con `on` la canción se detiene cuando el juego se pausa (durante la calma,
## para que siga pegada a la cinemática); sin él sigue sonando aunque el
## juego se pause por una subida de nivel, un vendedor o el menú de pausa.
func set_pausable(on: bool) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_ALWAYS


## Lleva la canción adonde estaría a los `seconds` de su acto (alguien saltó
## la cinemática).
func jump_to(seconds: float) -> void:
	if song != null and playing:
		seek(seconds + lead_seconds)
		_clock = seconds + lead_seconds


## Posición de la canción para el log: "n/a" sin canción o sin driver real.
func position_text() -> String:
	if song == null or _dummy_audio:
		return "n/a"
	return "%.2f" % get_playback_position()


## Veces que la canción se reacomodó contra el reloj desde que arrancó.
func resyncs() -> int:
	return _resyncs


## El jefe murió: la canción se apaga de a poco y después se detiene. Con
## `within` no tarda más que esos segundos (ni menos que handover_seconds):
## otra canción está por entrar.
func fade_out(within: float = INF) -> void:
	_fade(minf(fade_seconds, maxf(within, handover_seconds)))


## Le deja el lugar a la canción de otra fase: se apaga rápido.
func hand_over() -> void:
	_fade(handover_seconds)


## Corta la canción ya (la arena se va o la partida terminó).
func halt() -> void:
	_kill_fade()
	set_process(false)
	_cue_left = 0.0
	_cue_pending = false
	_early = false
	_live = false
	_stop_pulse()
	stop()


## Pone a sonar la canción desde el segundo `from`; al acabarse vuelve a
## `loop_from`.
func _begin(loop_from: float, from: float) -> void:
	_kill_fade()
	stream = _looped_copy(song, loop_from)
	volume_db = song_volume_db
	play(from)
	_live = true
	_resyncs = 0
	_resync_left = RESYNC_COOLDOWN
	_clock = from
	_loop_from = loop_from
	_length = song.get_length()
	_starts += 1
	_start_order = _starts
	set_process(true)


## Una copia de la canción que, al terminar, vuelve a `loop_from` y no al
## principio. Sobre una copia: el recurso importado es compartido.
func _looped_copy(source: AudioStream, loop_from: float) -> AudioStream:
	var copy := source.duplicate() as AudioStream
	if copy is AudioStreamMP3:
		(copy as AudioStreamMP3).loop = true
		(copy as AudioStreamMP3).loop_offset = loop_from
	elif copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = true
		(copy as AudioStreamOggVorbis).loop_offset = loop_from
	elif copy is AudioStreamWAV:
		var wav := copy as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = int(round(loop_from * float(wav.mix_rate)))
		wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
	return copy


func _fade(seconds: float) -> void:
	if not playing:
		return
	_kill_fade()
	print("Boss music: fading out over %.1fs" % seconds)
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "volume_db", SILENT_DB, seconds)
	_fade_tween.tween_callback(_stop_faded)


func _stop_faded() -> void:
	_live = false
	_stop_pulse()
	stop()
	print("Boss music: stopped")


## Avanza el reloj sin driver real; al acabarse vuelve a `_loop_from`.
func _advance_clock(delta: float) -> void:
	_clock += delta
	if _length > _loop_from + 0.5 and _clock >= _length:
		_clock = _loop_from + fmod(_clock - _length, _length - _loop_from)


## La canción actual escribe el latido: 1 en cada pulso, que se apaga hasta el
## siguiente, más fuerte en el primero de cada compás.
func _write_pulse() -> void:
	if bpm <= 0.0 or BossSong.current(get_tree()) != self:
		return
	var beat := beat_now()
	var whole := floori(beat)
	var accent := bar_accent if posmod(whole - bar_start_beat, maxi(beats_per_bar, 1)) == 0 \
			else 0.0
	var pulse := (pulse_strength + accent) * exp(-(beat - float(whole)) * pulse_decay)
	RenderingServer.global_shader_parameter_set(PULSE_GLOBAL, clampf(pulse, 0.0, 1.0))
	_pulsing = true


func _stop_pulse() -> void:
	if not _pulsing:
		return
	_pulsing = false
	RenderingServer.global_shader_parameter_set(PULSE_GLOBAL, 0.0)


func _kill_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
