extends Node
## Benchmark de rendimiento: juega la misma partida (el bot del soak de
## ArenaProbe, inmortal y con semilla fija), llena la horda y mide cuánto tarda
## cada frame. Con --fixed-fps 60 cada frame avanza 1/60 s de partida: todas
## las corridas simulan lo mismo y el reloj real de un frame es lo que costó.
##
## Headless mide la CPU (scripts, física y árbol de escena; el renderer es
## falso). Con ventana suma la GPU: pantalla completa en el monitor más
## grande, sin vsync ni tope de FPS. Headless, Godot duerme hasta 6.9 ms por
## frame (modo de bajo consumo) y eso taparía cualquier mejora: aquí se apaga.
##
## Uso:
##   godot --headless --fixed-fps 60 --path . res://tools/BenchRendimiento.tscn
##   godot --fixed-fps 60 --path . res://tools/BenchRendimiento.tscn   (con GPU)
## Variables de entorno (opcionales):
##   BONK_BENCH_WARMUP=<s>   segundos de partida antes de medir
##   BONK_BENCH_SECONDS=<s>  segundos de partida medidos
##   BONK_BENCH_PLAYERS=<n>  raiders en la partida (1 a 4)
##   BONK_BENCH_FLOOR=1      piso del motor: escena vacía, sin partida
##   BONK_BENCH_TAG=<texto>  etiqueta de la línea de resultado
##   BONK_BENCH_OUT=<ruta>   además escribe los resultados en ese .json

const PROBE_SCENE := "res://scenes/tests/ArenaProbe.tscn"
const ABLATION := preload("res://tools/bench_ablation.gd")
const SAVE_PATH := "user://bench_rendimiento_save.json"
## Valor de BONK_*_BOSS_AT que deja a los jefes fuera: su viaje a otra arena
## cambiaría la escena a mitad de la medición.
const BOSS_NEVER := "100000"
## Un frame más lento que esto (ms) es un tirón que se nota (dos vsync de 60 Hz).
const HITCH_MS: float = 33.3
## Con BONK_BENCH_SPIKES=1 se imprime cada frame medido más lento que esto (ms).
const SPIKE_MS: float = 40.0
## Meta: un frame cada 1/240 s (ms).
const TARGET_FRAME_MS: float = 1000.0 / 240.0
## Frames dibujados antes de medir cuando la espera corre sin dibujar.
const SETTLE_FRAMES: int = 120
## Vida de cada enemigo con BONK_BENCH_IMMORTAL=1.
const IMMORTAL_HP: float = 1.0e9

@export_group("Duración")
## Segundos de partida antes de medir (la horda se llena y el raider sube de nivel).
@export var warmup_seconds: float = 120.0
## Segundos de partida medidos.
@export var measure_seconds: float = 60.0
## Frames que se miden en el piso del motor (escena vacía).
@export var floor_frames: int = 3000

@export_group("Partida")
## Multiplicador de enemigos por oleada durante toda la corrida: llena la
## horda y la sostiene, así cada corrida mide una carga parecida.
@export var spawn_boost: float = 12.0
## Raiders en la partida (BONK_BENCH_PLAYERS lo reemplaza).
@export var players: int = 1
## Semilla del juego y del recorrido del bot.
@export var game_seed: int = 4242

var _tag: String = ""
var _floor: bool = false
var _out_path: String = ""
var _frame: int = 0
var _warmup_frames: int = 0
var _measure_frames: int = 0
var _last_usec: int = 0
var _samples: PackedFloat32Array = PackedFloat32Array()
var _gpu_samples: PackedFloat32Array = PackedFloat32Array()
var _enemy_sum: int = 0
var _node_sum: int = 0
var _draw_sum: int = 0
var _prim_sum: int = 0
var _paused_frames: int = 0
var _started_usec: int = 0
var _done: bool = false
var _spikes: bool = false
var _native: bool = false
## Viewports cuyo tiempo de GPU se suma por frame: el raíz y cada vista 3D.
var _views: Array[RID] = []
var _view_sizes: Array[Vector2i] = []
var _render_cpu_sum: float = 0.0
## Las ablaciones de BONK_BENCH_ABLATE (ver bench_ablation.gd), vivas mientras se mide.
var _ablation: RefCounted = null
## Tiempo del paso de física (scripts y motor) en los frames que tuvieron uno, en ms.
var _physics_ms: PackedFloat32Array = PackedFloat32Array()
var _last_physics_frame: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_read_env()
	_prepare_engine()
	_warmup_frames = roundi(warmup_seconds * _game_fps())
	_measure_frames = roundi(measure_seconds * _game_fps())
	if _floor:
		_warmup_frames = 120
		_measure_frames = floor_frames
		_build_floor()
	else:
		_prepare_harness_env()
		var probe := (load(PROBE_SCENE) as PackedScene).instantiate()
		add_child(probe)
		# BONK_BENCH_IMMORTAL=1: la horda no muere (vida enorme), así se llena
		# hasta el tope y cada corrida mide la misma carga; los golpes, los
		# números de daño y los efectos de impacto siguen igual.
		if OS.get_environment("BONK_BENCH_IMMORTAL") == "1":
			get_tree().node_added.connect(_on_node_added_immortal)
		# BONK_BENCH_FAST_WARMUP=1: la espera no se dibuja (ver _process).
		if OS.get_environment("BONK_BENCH_FAST_WARMUP") == "1" and not _is_headless() \
				and _warmup_frames > SETTLE_FRAMES * 2:
			RenderingServer.render_loop_enabled = false
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_started_usec = Time.get_ticks_usec()
	print("BenchRend: start tag=%s floor=%s headless=%s window=%s players=%d warmup=%d measure=%d gpu=%s" % [
			_tag, _floor, _is_headless(), DisplayServer.window_get_size(), players,
			_warmup_frames, _measure_frames, RenderingServer.get_video_adapter_name()])


func _process(_delta: float) -> void:
	if _done:
		return
	var now := Time.get_ticks_usec()
	var ms := float(now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	_frame += 1
	if not _floor:
		get_tree().set_group(&"enemy_spawner", "spawn_count_multiplier", spawn_boost)
	# Espera rápida: sin dibujar hasta 2 s antes de medir (la partida corre
	# igual); esos 2 s compilan lo que falte y estabilizan la GPU.
	if _frame == _warmup_frames - SETTLE_FRAMES and not RenderingServer.render_loop_enabled:
		RenderingServer.render_loop_enabled = true
	if _frame <= _warmup_frames:
		return
	if _views.is_empty():
		_start_measuring_views()
	# En el arnés la partida cuelga de un nodo que siempre procesa: con las
	# cartas abiertas el árbol queda en pausa pero el mundo sigue andando y
	# dibujándose, así que esos frames también se miden (solo se cuentan).
	if get_tree().paused:
		_paused_frames += 1
	if _spikes and ms > SPIKE_MS:
		print("BenchSpike: frame=%d ms=%.1f enemies=%d nodes=%d paused=%s" % [_frame, ms,
				get_tree().get_node_count_in_group(&"enemies"),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), get_tree().paused])
	_samples.append(ms)
	if Engine.get_physics_frames() != _last_physics_frame:
		_last_physics_frame = Engine.get_physics_frames()
		_physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	var gpu := 0.0
	var render_cpu := RenderingServer.get_frame_setup_time_cpu()
	for rid: RID in _views:
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	_gpu_samples.append(gpu)
	_render_cpu_sum += render_cpu
	_enemy_sum += get_tree().get_node_count_in_group(&"enemies")
	_node_sum += int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_draw_sum += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_prim_sum += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if _samples.size() >= _measure_frames:
		_finish()


func _finish() -> void:
	_done = true
	var sorted := _samples.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	var hitches := 0
	for ms in sorted:
		total += ms
		if ms > HITCH_MS:
			hitches += 1
	var avg := total / float(n)
	# 1% bajo: el promedio del 1% de frames más lentos, pasado a FPS.
	var low_count := maxi(1, n / 100)
	var low_total := 0.0
	for i in low_count:
		low_total += sorted[n - 1 - i]
	var low1_ms := low_total / float(low_count)
	# A tiempo para 240 Hz: con ventana el monitor topa en 4.17 ms y un frame
	# que pierde el vsync cae a 8.33; la mitad entre los dos separa los casos.
	var on_time := 0
	var budget := TARGET_FRAME_MS if _is_headless() else TARGET_FRAME_MS * 1.5
	for ms in sorted:
		if ms <= budget:
			on_time += 1
	var gpu_sorted := _gpu_samples.duplicate()
	gpu_sorted.sort()
	var gpu_total := 0.0
	for g in _gpu_samples:
		gpu_total += g
	var result := {
		"on_time_240": float(on_time) / float(n),
		"gpu_ms_p99": gpu_sorted[int((gpu_sorted.size() - 1) * 0.99)] if not gpu_sorted.is_empty() else 0.0,
		"render_cpu_ms_avg": _render_cpu_sum / float(n),
		"physics_ms_avg": _avg(_physics_ms),
		"physics_ms_p95": _percentile(_physics_ms, 0.95),
		"views": str(_view_sizes),
		"tag": _tag,
		"floor": _floor,
		"headless": _is_headless(),
		"window": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"players": players,
		"frames": n,
		"paused_frames": _paused_frames,
		"ms_avg": avg,
		"ms_p50": sorted[int((n - 1) * 0.50)],
		"ms_p95": sorted[int((n - 1) * 0.95)],
		"ms_p99": sorted[int((n - 1) * 0.99)],
		"ms_max": sorted[n - 1],
		"fps_avg": 1000.0 / avg,
		"fps_low1": 1000.0 / low1_ms,
		"hitches": hitches,
		"gpu_ms_avg": gpu_total / float(maxi(1, _gpu_samples.size())),
		"enemies_avg": float(_enemy_sum) / float(n),
		"nodes_avg": float(_node_sum) / float(n),
		"draws_avg": float(_draw_sum) / float(n),
		"prims_avg": float(_prim_sum) / float(n),
		"wall_s": float(Time.get_ticks_usec() - _started_usec) / 1000000.0,
	}
	print(("BenchRend: result tag=%s frames=%d ms avg=%.3f p50=%.3f p95=%.3f p99=%.3f max=%.2f"
			+ " fps_avg=%.1f fps_low1=%.1f on_time_240=%.3f hitches=%d gpu_ms=%.3f gpu_p99=%.3f"
			+ " render_cpu_ms=%.3f physics_ms=%.3f physics_p95=%.3f enemies=%.1f nodes=%.0f draws=%.0f prims=%.0f paused=%d wall=%.1fs") % [
			_tag, n, result.ms_avg, result.ms_p50, result.ms_p95, result.ms_p99, result.ms_max,
			result.fps_avg, result.fps_low1, result.on_time_240, hitches, result.gpu_ms_avg,
			result.gpu_ms_p99, result.render_cpu_ms_avg, result.physics_ms_avg,
			result.physics_ms_p95, result.enemies_avg,
			result.nodes_avg, result.draws_avg, result.prims_avg, _paused_frames, result.wall_s])
	if not _out_path.is_empty():
		var file := FileAccess.open(_out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(result, "\t"))
	if OS.get_environment("BONK_BENCH_CENSUS") == "1":
		_print_census()
	get_tree().quit()


## Con BONK_BENCH_CENSUS=1: qué hay en el árbol al terminar (clases, escenas
## de las áreas y cuerpos), para leer el costo de la física contra lo que hay.
func _print_census() -> void:
	var by_class: Dictionary = {}
	var areas: Dictionary = {}
	var bodies: Dictionary = {}
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		by_class[node.get_class()] = int(by_class.get(node.get_class(), 0)) + 1
		if node is CollisionObject3D:
			var owner_scene := node.scene_file_path if not node.scene_file_path.is_empty() \
					else (node.owner.scene_file_path if node.owner != null else "")
			var co := node as CollisionObject3D
			var key := "%s %s layer=%d mask=%d" % [node.get_class(), owner_scene.get_file(),
					co.collision_layer, co.collision_mask]
			if node is Area3D:
				var area := node as Area3D
				key += " monitoring=%s monitorable=%s" % [area.monitoring, area.monitorable]
				areas[key] = int(areas.get(key, 0)) + 1
			else:
				bodies[key] = int(bodies.get(key, 0)) + 1
		for child in node.get_children(true):
			stack.append(child)
	for dict: Dictionary in [by_class, areas, bodies]:
		var keys := dict.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return dict[a] > dict[b])
		for key in keys.slice(0, 60):
			print("BenchCensus: %6d  %s" % [dict[key], key])
		print("BenchCensus: ---")


## Al terminar la espera: junta el viewport raíz y cada vista de pantalla
## dividida, les enciende la medición de tiempos y, con BONK_BENCH_NATIVE=1,
## lleva cada vista a los píxeles reales de su celda (sin el tope de
## SplitScreen), que es lo que pide «4K nativo» con varios jugadores.
func _start_measuring_views() -> void:
	var viewports: Array[Viewport] = [get_viewport()]
	for node in get_tree().get_nodes_in_group(Settings.WORLD_VIEW_GROUP):
		viewports.append(node as Viewport)
	for node in find_children("*", "SubViewport", true, false):
		if not viewports.has(node):
			viewports.append(node as Viewport)
	for viewport in viewports:
		if _native and viewport is SubViewport:
			# Como SplitScreen._fit_views, pero sin tope: la celda en unidades
			# del lienzo por la escala real de la ventana.
			var container := viewport.get_parent() as Control
			if container != null:
				var cell := container.size * container.scale
				var pixels := Vector2i((cell
						* get_viewport().get_final_transform().get_scale()).round())
				(viewport as SubViewport).size = pixels
				(viewport as SubViewport).size_2d_override = Vector2i(cell.round())
				container.scale = cell / Vector2(pixels)
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
		_views.append(viewport.get_viewport_rid())
		var size := viewport.get_visible_rect().size if viewport == get_viewport() \
				else Vector2((viewport as SubViewport).size)
		_view_sizes.append(Vector2i(size * viewport.scaling_3d_scale))
	print("BenchRend: measuring views=%s native=%s" % [_view_sizes, _native])
	var ablation: RefCounted = ABLATION.new(get_tree(), OS.get_environment("BONK_BENCH_ABLATE"))
	ablation.call("apply_all")
	_ablation = ablation


func _on_node_added_immortal(node: Node) -> void:
	if node is Health and node.get_parent() != null and node.get_parent().is_in_group(&"enemies"):
		_make_immortal.call_deferred(node)


## Diferido: corre después del escalado del spawner y de make_elite, que
## también tocan la vida máxima.
func _make_immortal(health: Health) -> void:
	if not is_instance_valid(health) or health.is_dead:
		return
	health.max_hp = IMMORTAL_HP
	health.heal_full()


## Escena mínima: una cámara mirando a la nada. Lo que cuesta un frame del
## motor, a esta resolución, sin nada que simular ni dibujar. Con más de un
## jugador arma una vista por jugador como la pantalla dividida, cada una a
## los píxeles nativos de su celda y con el MSAA del proyecto.
## BONK_BENCH_FLOOR_ENV=<escena> agrega el WorldEnvironment de esa arena
## (cielo, niebla y posproceso) para medir su costo sin geometría.
func _build_floor() -> void:
	var world := Node3D.new()
	add_child(world)
	var env_scene := OS.get_environment("BONK_BENCH_FLOOR_ENV")
	if not env_scene.is_empty():
		var arena := (load(env_scene) as PackedScene).instantiate()
		for node in arena.find_children("*", "WorldEnvironment", true, false):
			var env := WorldEnvironment.new()
			env.environment = (node as WorldEnvironment).environment
			world.add_child(env)
			break
		arena.free()
	if players <= 1:
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.make_current()
		get_viewport().msaa_3d = Settings.msaa_3d() as Viewport.MSAA
		return
	get_viewport().disable_3d = true
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var window := Vector2(DisplayServer.window_get_size())
	if _is_headless():
		window = Vector2(3840, 2160)
	for i in players:
		var rect := SplitScreen.cell_rect(i, players)
		var container := SubViewportContainer.new()
		container.anchor_left = rect.position.x
		container.anchor_top = rect.position.y
		container.anchor_right = rect.end.x
		container.anchor_bottom = rect.end.y
		layer.add_child(container)
		var viewport := SubViewport.new()
		viewport.size = Vector2i((rect.size * window).round())
		viewport.msaa_3d = Settings.msaa_3d() as Viewport.MSAA
		viewport.world_3d = get_viewport().world_3d
		container.add_child(viewport)
		var camera := Camera3D.new()
		viewport.add_child(camera)
		camera.current = true
	print("BenchRend: floor views=%d size=%s msaa=%d" % [players,
			Vector2i((SplitScreen.cell_rect(0, players).size * window).round()), Settings.msaa_3d()])


func _read_env() -> void:
	_tag = OS.get_environment("BONK_BENCH_TAG")
	_floor = OS.get_environment("BONK_BENCH_FLOOR") == "1"
	_out_path = OS.get_environment("BONK_BENCH_OUT")
	_spikes = OS.get_environment("BONK_BENCH_SPIKES") == "1"
	_native = OS.get_environment("BONK_BENCH_NATIVE") == "1"
	var boost := OS.get_environment("BONK_BENCH_BOOST")
	if boost.is_valid_float():
		spawn_boost = maxf(boost.to_float(), 0.0)
	var warmup := OS.get_environment("BONK_BENCH_WARMUP")
	if warmup.is_valid_float():
		warmup_seconds = maxf(warmup.to_float(), 0.0)
	var seconds := OS.get_environment("BONK_BENCH_SECONDS")
	if seconds.is_valid_float():
		measure_seconds = maxf(seconds.to_float(), 1.0)
	var count := OS.get_environment("BONK_BENCH_PLAYERS")
	if count.is_valid_int():
		players = clampi(count.to_int(), 1, Coop.MAX_PLAYERS)


## Sin tope de FPS, sin vsync y sin la siesta del modo de bajo consumo:
## se mide lo que la máquina puede dar.
func _prepare_engine() -> void:
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	if _is_headless():
		return
	var best := DisplayServer.window_get_current_screen()
	for screen in DisplayServer.get_screen_count():
		var size := DisplayServer.screen_get_size(screen)
		var best_size := DisplayServer.screen_get_size(best)
		if size.x * size.y > best_size.x * best_size.y:
			best = screen
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(best)
	# Pantalla completa EXCLUSIVA: la de ventana sin bordes pasa por el
	# compositor de Windows, que presenta al ritmo del monitor aun sin vsync.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
			if OS.get_environment("BONK_BENCH_BORDERLESS") != "1"
			else DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# La revisión de la pantalla de Settings ve la tasa de refresco de este
	# monitor y volvería a poner la sincronización guardada (la de ArenaProbe
	# trae VSync).
	Settings.display.hold_sync()
	print("BenchRend: display mode=%d vsync=%d max_fps=%d refresh=%.0f" % [
			DisplayServer.window_get_mode(), DisplayServer.window_get_vsync_mode(),
			Engine.max_fps, DisplayServer.screen_get_refresh_rate(best)])


## Lo que lee ArenaProbe: guardado propio y limpio, raider inmortal, misma
## semilla en cada corrida y jefes fuera de la medición.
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
	OS.set_environment("BONK_PLAYERS", str(players))


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Frames por segundo de partida: el valor de --fixed-fps con que se lanzó
## (BONK_BENCH_FPS lo repite; por defecto 60). Con --fixed-fps 240 cada frame
## avanza 1/240 s, como una partida real a 240 FPS: la física de 48 Hz cae en
## uno de cada cinco frames y no en cuatro de cada cinco.
static func _game_fps() -> float:
	var fps := OS.get_environment("BONK_BENCH_FPS")
	return fps.to_float() if fps.is_valid_float() and fps.to_float() > 0.0 else 60.0


static func _avg(values: PackedFloat32Array) -> float:
	var total := 0.0
	for value in values:
		total += value
	return total / float(maxi(values.size(), 1))


static func _percentile(values: PackedFloat32Array, fraction: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * fraction)]
