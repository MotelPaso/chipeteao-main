extends Node
## Benchmark del reescalado: juega una partida real (el bot del soak de
## ArenaProbe, inmortal y con semilla fija) en pantalla completa, sin vsync ni
## tope de FPS, y mide cada modo de reescalado del menú de Ajustes con 1, 2 y
## 4 jugadores (pantalla dividida). Primero llena la horda hasta una carga de
## partida avanzada; después mide cada modo dos veces, de ida y de vuelta, para
## que la horda que cambia no favorezca al primero. Al terminar escribe la
## tabla en benchmarks/ (ver BenchReport) y cierra el juego.
## Se lanza con tools/benchmark-reescalado.bat (Windows) o .sh (Mac y Linux).
##
## Variables de entorno (opcionales):
##   BONK_BENCH_PLAYERS=1,2,4  tamaños de grupo a medir, en ese orden
##   BONK_BENCH_QUICK=1        tiempos mínimos: solo prueba que todo corre
##   BONK_BENCH_OUT=<carpeta>  dónde escribir los resultados

const PROBE_SCENE := preload("res://scenes/tests/ArenaProbe.tscn")
const SAVE_PATH := "user://bench_reescalado_save.json"
## Valor de BONK_*_BOSS_AT que deja a los jefes fuera de la medición: su
## viaje a otra arena cambiaría la escena a mitad de un modo.
const BOSS_NEVER := "100000"

## Modos a medir, de mejor a peor imagen: el recomendado es el primero que
## llega a la meta. `id` es la clave del JSON y de la comparación entre
## máquinas: no renombrar. {T} se cambia por FSR 2.2 o MetalFX.
const MODES: Array[Dictionary] = [
	{"id": "nativo", "quality": 0, "upscaler": 0, "label": "Nativo (sin reescalar)"},
	{"id": "temporal_calidad", "quality": 0, "upscaler": 1, "label": "{T} Calidad"},
	{"id": "temporal_equilibrado", "quality": 0, "upscaler": 2, "label": "{T} Equilibrado"},
	{"id": "fsr1_75", "quality": 1, "upscaler": 0, "label": "FSR 1 + preset Media"},
	{"id": "temporal_rendimiento", "quality": 0, "upscaler": 3, "label": "{T} Rendimiento"},
	{"id": "fsr1_50", "quality": 2, "upscaler": 0, "label": "FSR 1 + preset Baja"},
]

enum Phase { FILL, SETTLE, MEASURE, NEXT_GROUP, DONE }

@export_group("Duración")
## Segundos de juego medidos por modo y por pasada (son dos pasadas).
@export var measure_seconds: float = 10.0
## Segundos de espera tras cambiar de modo, antes de medir.
@export var settle_seconds: float = 3.0
## Espera la primera vez que aparece un modo (compila sus shaders), en segundos.
@export var first_settle_seconds: float = 6.0
## Tope de segundos para llenar la horda antes de empezar a medir.
@export var fill_max_seconds: float = 120.0
## Mínimo de segundos de partida antes de medir, aunque la horda ya esté llena.
@export var fill_min_seconds: float = 20.0

@export_group("Partida")
## Enemigos vivos con que empieza la medición (el tope del juego es 240).
@export var horde_target: int = 160
## Multiplicador de enemigos por oleada durante todo el benchmark: llena la
## horda y la sostiene, así cada modo se mide con una carga parecida.
@export var spawn_boost: float = 12.0
## Tamaños de grupo a medir (BONK_BENCH_PLAYERS lo reemplaza).
@export var player_counts: Array[int] = [1, 2, 4]
## Semilla del juego y del recorrido del bot: misma partida en cada máquina.
@export var game_seed: int = 4242
## FPS que debe sostener el 1% más lento para llamar «fluido» a un modo.
@export var target_fps: float = 60.0

@export_group("Indicador en pantalla")
## Tamaño de letra del aviso de progreso, en píxeles.
@export var overlay_font_size: int = 22
## Color del aviso de progreso.
@export var overlay_color: Color = Color(1.0, 0.95, 0.6)

var _phase: Phase = Phase.FILL
var _phase_time: float = 0.0
var _last_usec: int = 0
var _group_index: int = 0
var _probe: Node = null
var _report: BenchReport = null
var _temporal_name: String = ""
## Índices de MODES en el orden en que se miden en este grupo (ida y vuelta).
var _schedule: Array[int] = []
var _step: int = -1
var _settle_for: float = 0.0
var _measured: float = 0.0
var _seen_modes: Dictionary = {}
## Por id de modo: tiempos de frame (ms), suma de enemigos y resolución 3D.
var _samples: Dictionary = {}
var _enemy_sum: Dictionary = {}
var _render: Dictionary = {}
var _label: Label = null


func _ready() -> void:
	_read_env_overrides()
	_temporal_name = _temporal_upscaler_name()
	_prepare_window()
	_prepare_harness_env()
	_build_overlay()
	_report = BenchReport.new(target_fps, _temporal_name)
	print("Bench: gpu=%s driver=%s temporal=%s window=%s players=%s max_fps=%d vsync=%d" % [
			RenderingServer.get_video_adapter_name(),
			RenderingServer.get_current_rendering_driver_name(), _temporal_name,
			DisplayServer.window_get_size(), player_counts, Engine.max_fps,
			DisplayServer.window_get_vsync_mode()])
	_start_group()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := float(now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	_phase_time += ms / 1000.0
	match _phase:
		Phase.FILL:
			_tick_fill()
		Phase.SETTLE:
			if _phase_time >= _settle_for:
				_phase = Phase.MEASURE
				_phase_time = 0.0
				_measured = 0.0
		Phase.MEASURE:
			_tick_measure(ms)
		Phase.NEXT_GROUP:
			if _phase_time >= 1.0:
				_start_group()
	_update_overlay()


## --- Grupos de jugadores ----------------------------------------------------

## Arranca una partida nueva con el tamaño de grupo que toca.
func _start_group() -> void:
	var players := player_counts[_group_index]
	OS.set_environment("BONK_PLAYERS", str(players))
	# ArenaProbe solo configura Coop con 2+; uno solo se fija aquí para que no
	# herede el grupo de la partida anterior.
	if players == 1:
		var devices: Array[int] = [Coop.KEYBOARD_DEVICE]
		var characters: Array[String] = [GameConfig.selected_character_id]
		Coop.configure(1, devices, characters)
	get_tree().paused = false
	_probe = PROBE_SCENE.instantiate()
	add_child(_probe)
	_samples.clear()
	_enemy_sum.clear()
	_render.clear()
	_schedule = _build_schedule()
	_step = -1
	_phase = Phase.FILL
	_phase_time = 0.0
	print("Bench: group players=%d start" % players)


## Ida y vuelta por los modos disponibles en esta máquina.
func _build_schedule() -> Array[int]:
	var order: Array[int] = []
	for i in MODES.size():
		if int(MODES[i].upscaler) == 0 or Settings.temporal_upscaler_available():
			order.append(i)
	var back := order.duplicate()
	back.reverse()
	order.append_array(back)
	return order


func _finish_group() -> void:
	var rows: Array[Dictionary] = []
	for mode: Dictionary in MODES:
		if not _samples.has(mode.id):
			continue
		var samples: PackedFloat32Array = _samples[mode.id]
		var enemies := float(_enemy_sum[mode.id]) / maxf(samples.size(), 1.0)
		rows.append(BenchReport.make_row(mode, _mode_label(mode),
				_mode_scale(mode), _render[mode.id], samples, enemies))
	var players := player_counts[_group_index]
	_report.add_group(players, rows)
	for row: Dictionary in rows:
		print("Bench: players=%d mode=%s fps_avg=%.1f fps_low1=%.1f p95_ms=%.2f enemies=%d frames=%d"
				% [players, row.id, row.fps_avg, row.fps_low1, row.p95_ms, row.enemies, row.frames])
	_probe.queue_free()
	_probe = null
	get_tree().paused = false
	_group_index += 1
	if _group_index < player_counts.size():
		_phase = Phase.NEXT_GROUP
		_phase_time = 0.0
	else:
		_finish_all()


func _finish_all() -> void:
	_phase = Phase.DONE
	var out_dir := _output_dir()
	var path := _report.write(out_dir)
	print(_report.markdown())
	print("Bench: done report=%s" % path)
	get_tree().quit()


## --- Fases ------------------------------------------------------------------

func _tick_fill() -> void:
	get_tree().set_group(&"enemy_spawner", "spawn_count_multiplier", spawn_boost)
	var enemies := get_tree().get_node_count_in_group(&"enemies")
	var full := _phase_time >= fill_min_seconds and enemies >= horde_target
	if full or _phase_time >= fill_max_seconds:
		print("Bench: horde ready enemies=%d after %.0fs" % [enemies, _phase_time])
		_next_step()


func _tick_measure(ms: float) -> void:
	# Los frames con el árbol en pausa (las cartas de mejora) no son partida.
	if ms <= 0.0 or get_tree().paused:
		return
	var mode: Dictionary = MODES[_schedule[_step]]
	var samples: PackedFloat32Array = _samples[mode.id]
	samples.append(ms)
	_samples[mode.id] = samples
	_enemy_sum[mode.id] = int(_enemy_sum[mode.id]) \
			+ get_tree().get_node_count_in_group(&"enemies")
	_measured += ms / 1000.0
	if _measured >= measure_seconds:
		_next_step()


func _next_step() -> void:
	_step += 1
	if _step >= _schedule.size():
		_finish_group()
		return
	var mode: Dictionary = MODES[_schedule[_step]]
	SaveData.graphics_quality = int(mode.quality)
	SaveData.upscaler = int(mode.upscaler)
	Settings.apply_graphics()
	# Un spawner nuevo (cambio de etapa) volvería a su multiplicador de escena.
	get_tree().set_group(&"enemy_spawner", "spawn_count_multiplier", spawn_boost)
	if not _samples.has(mode.id):
		_samples[mode.id] = PackedFloat32Array()
		_enemy_sum[mode.id] = 0
	_render[mode.id] = _render_resolution()
	_settle_for = settle_seconds if _seen_modes.has(mode.id) else first_settle_seconds
	_seen_modes[mode.id] = true
	_phase = Phase.SETTLE
	_phase_time = 0.0


## --- Ayudantes --------------------------------------------------------------

func _mode_label(mode: Dictionary) -> String:
	return String(mode.label).replace("{T}", _temporal_name)


func _mode_scale(mode: Dictionary) -> float:
	if int(mode.upscaler) > 0:
		return Settings.FSR2_SCALE_BY_UPSCALER[int(mode.upscaler)]
	return Settings.RENDER_SCALE_BY_QUALITY[int(mode.quality)]


## Píxeles 3D reales: los de la ventana, o los de cada vista en pantalla dividida.
func _render_resolution() -> String:
	var views := get_tree().get_nodes_in_group(Settings.WORLD_VIEW_GROUP)
	var viewport: Viewport = get_viewport()
	var size := Vector2(DisplayServer.window_get_size())
	var suffix := ""
	if not views.is_empty() and views[0] is SubViewport:
		viewport = views[0]
		size = Vector2((viewport as SubViewport).size)
		suffix = " ×%d vistas" % views.size()
	var scaled := size * viewport.scaling_3d_scale
	return "%dx%d%s" % [roundi(scaled.x), roundi(scaled.y), suffix]


func _temporal_upscaler_name() -> String:
	if not Settings.temporal_upscaler_available():
		return "no disponible"
	if Settings.temporal_scaling_mode() == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL:
		return "MetalFX"
	return "FSR 2.2"


func _output_dir() -> String:
	var custom := OS.get_environment("BONK_BENCH_OUT")
	if not custom.is_empty():
		return custom
	var project := ProjectSettings.globalize_path("res://benchmarks")
	# En un juego exportado res:// es de solo lectura.
	if OS.has_feature("editor") or DirAccess.dir_exists_absolute(project):
		return project
	return ProjectSettings.globalize_path("user://benchmarks")


func _read_env_overrides() -> void:
	var counts := OS.get_environment("BONK_BENCH_PLAYERS")
	if not counts.is_empty():
		var parsed: Array[int] = []
		for part in counts.split(",", false):
			if part.strip_edges().is_valid_int():
				parsed.append(clampi(part.strip_edges().to_int(), 1, Coop.MAX_PLAYERS))
		if not parsed.is_empty():
			player_counts = parsed
	if OS.get_environment("BONK_BENCH_QUICK") == "1":
		measure_seconds = 1.0
		settle_seconds = 0.5
		first_settle_seconds = 0.5
		fill_min_seconds = 2.0
		fill_max_seconds = 4.0


## Pantalla completa en la pantalla más grande (el monitor 4K, no la del
## portátil), sin vsync ni tope: se mide lo que la máquina puede dar.
func _prepare_window() -> void:
	Engine.max_fps = 0
	# Headless lo enciende solo y topa en ~145 FPS; con ventana viene apagado.
	OS.low_processor_usage_mode = false
	if DisplayServer.get_name() == "headless":
		return
	var best := DisplayServer.window_get_current_screen()
	for screen in DisplayServer.get_screen_count():
		var size := DisplayServer.screen_get_size(screen)
		var best_size := DisplayServer.screen_get_size(best)
		if size.x * size.y > best_size.x * best_size.y:
			best = screen
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(best)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# La revisión de la pantalla de Settings ve la tasa de refresco de este
	# monitor y volvería a poner la sincronización guardada (la de ArenaProbe
	# trae VSync).
	Settings.display.hold_sync()


## Lo que lee ArenaProbe: guardado propio y limpio, raider inmortal, misma
## semilla en cada máquina y jefes fuera de la medición.
func _prepare_harness_env() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		var file := ProjectSettings.globalize_path(SAVE_PATH + suffix)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	OS.set_environment("BONK_SAVE_PATH", SAVE_PATH)
	OS.set_environment("BONK_GODMODE", "1")
	OS.set_environment("BONK_GAME_SEED", str(game_seed))
	OS.set_environment("BONK_SEED", str(game_seed))
	OS.set_environment("BONK_MINI_BOSS_AT", BOSS_NEVER)
	OS.set_environment("BONK_STAGE_BOSS_AT", BOSS_NEVER)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", overlay_font_size)
	_label.add_theme_color_override("font_color", overlay_color)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)
	add_child(layer)


func _update_overlay() -> void:
	if _label == null or _phase == Phase.DONE:
		return
	var players := player_counts[mini(_group_index, player_counts.size() - 1)]
	var head := "BENCHMARK REESCALADO · %d jugador%s · grupo %d/%d" % [
			players, "" if players == 1 else "es", _group_index + 1, player_counts.size()]
	var detail := ""
	match _phase:
		Phase.FILL:
			detail = "llenando la horda: %d/%d enemigos (%.0f s)" % [
					get_tree().get_node_count_in_group(&"enemies"), horde_target, _phase_time]
		Phase.SETTLE, Phase.MEASURE:
			var mode: Dictionary = MODES[_schedule[_step]]
			var what := "estabilizando" if _phase == Phase.SETTLE \
					else "midiendo %.0f/%.0f s" % [_measured, measure_seconds]
			detail = "modo %d/%d: %s · %s" % [_step + 1, _schedule.size(), _mode_label(mode), what]
		Phase.NEXT_GROUP:
			detail = "cambiando de grupo…"
	_label.text = "%s\n%s\nNo toques nada: se cierra solo al terminar." % [head, detail]
