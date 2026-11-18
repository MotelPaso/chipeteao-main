extends Node
## Autoload MenuMusic: la canción de los menús. Suena mientras la escena
## actual sea una pantalla de menú (grupo "menu_screen", el mismo de
## MenuBackdrop), sigue sin cortarse al pasar de una pantalla a otra y se
## apaga con un fundido cuando entra una escena que no es menú (la partida).
## Al volver a un menú empieza otra vez desde el principio.
##
## Sale por el bus Music de Sfx (Sfx.MUSIC_BUS_NAME): el slider «Volumen de
## música» de Ajustes la sube y la baja, igual que a las canciones de los jefes.
## Si el archivo de la canción falta, los menús quedan en silencio sin errores.
## Cuando la canción termina vuelve a empezar; con Loop activado en su
## pestaña Importar el salto ni se nota. Sus valores se editan aquí o en el
## Inspector de scenes/ui/menu/MenuMusic.tscn.

## Nivel mínimo de los fundidos (0..1): 0.001 son -60 dB, ya no se oye.
const SILENT_LEVEL := 0.001

@export_group("Canción")
## Archivo de la canción (.mp3, .ogg o .wav). Vacío = menús en silencio.
@export_file("*.mp3", "*.ogg", "*.wav") var song_path: String = "res://assets/audio/music/mvc3_online_lobby.mp3"
## Volumen de la canción, en dB (0 = como viene el archivo; -6 = la mitad).
@export_range(-40.0, 6.0, 0.5) var volume_db: float = -6.0

@export_group("Fundidos")
## Segundos que tarda en subir al abrir el juego o al volver a un menú.
@export_range(0.0, 5.0, 0.05) var fade_in_time: float = 1.5
## Segundos que tarda en apagarse al empezar una partida.
@export_range(0.0, 5.0, 0.05) var fade_out_time: float = 1.0

var _player: AudioStreamPlayer = null
var _tween: Tween = null
## Nivel actual del fundido, de 0 (silencio) a 1 (volume_db).
var _level: float = 0.0


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "Player"
	_player.bus = Sfx.MUSIC_BUS_NAME
	_player.finished.connect(_on_song_finished)
	add_child(_player)
	get_tree().scene_changed.connect(_sync)
	_sync.call_deferred()


## Un autoload solo sale del árbol al cerrar el juego. Suelta la canción ahí:
## si sigue sonando, Godot avisa al salir que el archivo quedó en uso.
func _exit_tree() -> void:
	_player.stop()
	_player.stream = null


## Tras cada cambio de escena: canción si la escena es un menú, fundido a
## silencio si no.
func _sync() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.is_in_group(MenuBackdrop.MENU_GROUP):
		_start()
	else:
		_stop()


## Empieza la canción desde el principio; si se estaba apagando, la recupera
## desde donde iba.
func _start() -> void:
	if not _player.playing:
		var song := _load_song()
		if song == null:
			return
		_player.stream = song
		_set_level(0.0)
		_player.play()
	_fade_to(1.0, fade_in_time)


func _stop() -> void:
	if _player.playing:
		_fade_to(0.0, fade_out_time)


## Lleva el volumen al nivel pedido (0..1) en `duration` segundos; al llegar
## a 0 detiene la canción. Corre en pausa y en hit-stop (proceso Always e
## ignora la escala de tiempo).
func _fade_to(level: float, duration: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.tween_method(_set_level, _level, level, duration)
	if level <= 0.0:
		_tween.tween_callback(_player.stop)


## Solo llega aquí una canción importada sin Loop: la repite desde el inicio.
func _on_song_finished() -> void:
	_player.play()


func _set_level(level: float) -> void:
	_level = level
	_player.volume_db = volume_db + linear_to_db(maxf(level, SILENT_LEVEL))


## La canción de song_path, o null si el archivo no está.
func _load_song() -> AudioStream:
	if song_path.is_empty() or not ResourceLoader.exists(song_path, "AudioStream"):
		return null
	return load(song_path) as AudioStream
