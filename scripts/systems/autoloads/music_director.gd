extends Node
## Autoload "MusicDirector" (scenes/systems/MusicDirector.tscn): la música de
## fondo de todo el juego, una sola para todos los raiders.
##   - Fuera de la partida (menú, selector, Colección, Armería, Misiones,
##     ajustes) suena el tema del menú, sin reiniciarse al cambiar de pantalla.
##   - En la partida suena el tema del mapa (tabla map_themes). Un mapa sin
##     fila va en silencio.
##   - Mientras hay un viaje a la arena de un jefe (BossArenaHost) o suena una
##     canción de jefe (BossSong), el tema del mapa baja a silencio y queda en
##     pausa; al volver al mapa retoma donde iba.
##   - El menú de pausa baja el volumen; la subida de nivel no lo toca.
##   - Al terminar la partida (victoria, derrota) o salir, vuelve el del menú.
## Nunca suenan dos temas juntos: el que entra espera a que el que sale llegue
## a silencio. Todo sale por el bus Music (slider «Volumen de música»).
## Contratos por nombre (los lee el harness): status_text() y las líneas
## "Music:".

## Qué tema corresponde: el del menú o el del mapa.
enum Want { MENU, MAP }

## Grupo del menú de pausa (pause_menu.gd se agrega a él).
const PAUSE_MENU_GROUP := &"pause_menu"
## Grupo del nodo raíz de la partida (run_root.gd).
const RUN_ROOT_GROUP := &"run_root"
## Volumen, en dB, con el que un tema cuenta como apagado.
const SILENT_DB: float = -80.0

@export_group("Temas")
## Tema de todas las pantallas fuera de la partida. Vacío = menú en silencio.
@export var menu_theme: AudioStream = preload("res://assets/audio/music/menu_theme.ogg")
## Tema de cada mapa: id del mapa (fila de MapCatalog) -> ruta del archivo. Un mapa sin fila va en silencio; para darle tema, agrega una línea.
@export var map_themes: Dictionary[String, String] = {
	"hollow_woods": "res://assets/audio/music/stage_hollow_woods.ogg",
	"ash_dunes": "res://assets/audio/music/stage_ash_dunes.ogg",
}
## Volumen del tema del menú, en dB (0 = el del archivo, ya igualado con las canciones de jefe).
@export var menu_volume_db: float = 0.0
## Volumen de los temas de mapa, en dB (0 = el del archivo, ya igualado con las canciones de jefe).
@export var map_volume_db: float = 0.0

@export_group("Fundidos")
## Segundos que tarda en entrar el tema del menú (al abrir el juego y al volver de una partida).
@export var menu_fade_in_seconds: float = 1.0
## Segundos que tarda en irse el tema del menú al empezar la partida.
@export var menu_fade_out_seconds: float = 0.5
## Segundos que tarda en entrar el tema del mapa al empezar la partida o la etapa.
@export var map_fade_in_seconds: float = 1.0
## Segundos que tarda en irse el tema del mapa al terminar la partida o salir al menú.
@export var map_fade_out_seconds: float = 1.5
## Segundos que tarda en callarse el tema del mapa cuando empieza un jefe con canción o viaje.
@export var boss_fade_out_seconds: float = 1.5
## Segundos que tarda en volver el tema del mapa cuando el jefe terminó y el equipo vuelve al mapa.
@export var boss_fade_in_seconds: float = 2.0

@export_group("Pausa")
## Cuánto baja la música con el menú de pausa abierto, en dB (-6 = la mitad de la amplitud).
@export var pause_volume_db: float = -6.0
## Segundos que tarda en bajar o volver el volumen al abrir o cerrar la pausa.
@export var pause_fade_seconds: float = 0.25

var _menu_player: AudioStreamPlayer = null
var _map_player: AudioStreamPlayer = null
## Nivel de cada tema, de 0 (silencio) a 1 (su volumen).
var _menu_level: float = 0.0
var _map_level: float = 0.0
## Baja actual de la pausa, en dB (0 = sin pausa).
var _duck_db: float = 0.0
## Tema puesto en _map_player: "<partida>:<id del mapa>"; vacío = ninguno.
var _map_key: String = ""
## Id del mapa del tema puesto, para el log.
var _map_id: String = ""
## True mientras el tema del mapa espera en pausa a que termine un jefe.
var _map_held: bool = false
## True si la entrada en curso del tema del mapa es una vuelta tras un jefe.
var _map_resuming: bool = false
var _last_want: Want = Want.MENU


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_menu_player = _make_player(&"MenuTheme")
	_menu_player.stream = menu_theme
	_map_player = _make_player(&"MapTheme")


func _process(delta: float) -> void:
	var want := _want()
	var key := _current_map_key() if want == Want.MAP else ""
	var boss := want == Want.MAP and _boss_active()
	_tick_menu(want, delta)
	_tick_map(want, key, boss, delta)
	var duck_target := pause_volume_db if _pause_open() else 0.0
	var duck_step := absf(pause_volume_db) * delta / maxf(pause_fade_seconds, 0.01)
	_duck_db = move_toward(_duck_db, duck_target, duck_step)
	_apply_volume(_menu_player, menu_volume_db, _menu_level)
	_apply_volume(_map_player, map_volume_db, _map_level)


## Qué suena y a qué volumen, para el harness: tema, estado, nivel y dB.
func status_text() -> String:
	return "menu[%s lvl=%.2f vol=%.1fdB pos=%.2fs] map[%s %s lvl=%.2f vol=%.1fdB pos=%.2fs] pause_duck=%.1fdB" % [
			_state_of(_menu_player, false), _menu_level, _menu_player.volume_db,
			_menu_player.get_playback_position(),
			_map_id if not _map_id.is_empty() else "-", _state_of(_map_player, _map_held),
			_map_level, _map_player.volume_db, _map_player.get_playback_position(), _duck_db]


# --- el tema del menú ------------------------------------------------------------

func _tick_menu(want: Want, delta: float) -> void:
	var target := 1.0 if want == Want.MENU and _map_level <= 0.0 and menu_theme != null else 0.0
	if target > 0.0 and not _menu_player.playing:
		_menu_player.play()
		print("Music: menu theme in")
	var seconds := menu_fade_in_seconds if target > _menu_level else menu_fade_out_seconds
	_menu_level = _fade(_menu_level, target, seconds, delta)
	if _menu_level <= 0.0 and _menu_player.playing:
		_menu_player.stop()
		print("Music: menu theme out")


# --- el tema del mapa --------------------------------------------------------------

func _tick_map(want: Want, key: String, boss: bool, delta: float) -> void:
	# Otro mapa (o una partida nueva): el tema que está sale y después entra el suyo.
	if key != _map_key and _map_level <= 0.0:
		_swap_map(key)
	var target := 0.0
	if want == Want.MAP and key == _map_key and not boss and _menu_level <= 0.0 \
			and _map_player.stream != null:
		target = 1.0
	if target > 0.0 and _map_level <= 0.0:
		_start_map()
	var seconds := map_fade_out_seconds
	if target > _map_level:
		seconds = boss_fade_in_seconds if _map_resuming else map_fade_in_seconds
	elif boss:
		seconds = boss_fade_out_seconds
	_map_level = _fade(_map_level, target, seconds, delta)
	if _map_level > 0.0 or not _map_player.playing or _map_held:
		return
	if boss and key == _map_key:
		_map_held = true
		_map_player.stream_paused = true
		print("Music: map theme %s held for boss at %.2fs" % [_map_id,
				_map_player.get_playback_position()])
	else:
		_map_player.stop()
		print("Music: map theme %s out" % _map_id)


## Arranca el tema del mapa, o lo retoma donde quedó si esperaba a un jefe.
func _start_map() -> void:
	if _map_held:
		_map_held = false
		_map_player.stream_paused = false
		_map_resuming = true
		print("Music: map theme %s resumed at %.2fs" % [_map_id,
				_map_player.get_playback_position()])
	elif not _map_player.playing:
		_map_player.play()
		_map_resuming = false
		print("Music: map theme %s in" % _map_id)


## Cambia el tema puesto por el del mapa de `key` (vacío = ninguno).
func _swap_map(key: String) -> void:
	_map_player.stop()
	_map_player.stream_paused = false
	_map_held = false
	_map_resuming = false
	_map_key = key
	_map_id = key.get_slice(":", 1) if not key.is_empty() else ""
	_map_player.stream = null
	if _map_id.is_empty():
		return
	var path := String(map_themes.get(_map_id, ""))
	if path.is_empty():
		print("Music: map %s has no theme" % _map_id)
		return
	_map_player.stream = load(path) as AudioStream
	if _map_player.stream == null:
		push_warning("MusicDirector: cannot load map theme '%s'." % path)


# --- lo que mira del juego ------------------------------------------------------------

## Tema que corresponde ahora: el del mapa con una partida en curso, el del menú si no.
func _want() -> Want:
	var tree := get_tree()
	if tree.current_scene == null:
		return _last_want  # en pleno cambio de escena
	var run_root := tree.get_first_node_in_group(RUN_ROOT_GROUP)
	_last_want = Want.MAP if run_root != null and RunState.run_active else Want.MENU
	return _last_want


## "<partida>:<id del mapa>": cambia con cada partida nueva y con cada etapa.
## En pleno cambio de escena la partida todavía no existe: se queda con la
## llave actual hasta que la escena nueva esté lista.
func _current_map_key() -> String:
	var run_root := get_tree().get_first_node_in_group(RUN_ROOT_GROUP)
	if run_root == null:
		return _map_key
	return "%d:%s" % [run_root.get_instance_id(), GameConfig.selected_map_id]


## True mientras hay un viaje a la arena de un jefe o suena una canción de jefe.
func _boss_active() -> bool:
	var host := BossArenaHost.find(get_tree())
	if host != null and host.is_busy():
		return true
	for node: Node in get_tree().get_nodes_in_group(BossSong.GROUP):
		var song := node as BossSong
		if song != null and song.is_live():
			return true
	return false


func _pause_open() -> bool:
	var menu := get_tree().get_first_node_in_group(PAUSE_MENU_GROUP) as CanvasLayer
	return menu != null and menu.visible


# --- privados ---------------------------------------------------------------------

func _make_player(player_name: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = Sfx.MUSIC_BUS_NAME
	player.volume_db = SILENT_DB
	add_child(player)
	return player


## Lleva `level` hacia `target` a un paso que recorre 0..1 en `seconds`.
func _fade(level: float, target: float, seconds: float, delta: float) -> float:
	return move_toward(level, target, delta / maxf(seconds, 0.01))


func _apply_volume(player: AudioStreamPlayer, base_db: float, level: float) -> void:
	if level <= 0.0:
		player.volume_db = SILENT_DB
		return
	player.volume_db = maxf(base_db + linear_to_db(level) + _duck_db, SILENT_DB)


func _state_of(player: AudioStreamPlayer, held: bool) -> String:
	if held:
		return "held"
	if player.stream == null:
		return "none"
	return "playing" if player.playing else "stopped"
