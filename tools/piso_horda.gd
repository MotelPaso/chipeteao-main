extends Node
## Piso de horda: el juego MÍNIMO con la carga pedida, para saber si 240 FPS
## son posibles en esta máquina antes de culpar al código del juego. Arma un
## suelo plano, N zombis reales (la malla, el esqueleto y la caminata de
## zombie.tscn) que persiguen a 4 puntos con move_and_slide, y una vista de
## 1920x1080 por punto (4K nativo en pantalla dividida). Sin mapa, sin HUD,
## sin armas, sin IA ni efectos: todo juego con esa horda cuesta al menos esto.
##
## Uso (con ventana; mide igual que tools/BenchRendimiento.tscn):
##   godot --fixed-fps 60 --path . res://tools/PisoHorda.tscn
##   godot --fixed-fps 60 --rendering-method mobile --path . res://tools/PisoHorda.tscn
## Variables de entorno (opcionales):
##   BONK_FLOOR_ENEMIES=<n>   zombis (por defecto 240)
##   BONK_FLOOR_VIEWS=<n>     vistas (1 a 4; por defecto 4)
##   BONK_FLOOR_PHYSICS=0     los zombis no usan física (solo se dibujan y animan)
##   BONK_FLOOR_ANIM=0        los esqueletos no animan
##   BONK_FLOOR_SHADOWS=1     el sol proyecta sombras (4 cortes)
##   BONK_FLOOR_MSAA=<0-3>    MSAA de cada vista (0 = apagado, 2 = 4x)
##   BONK_BENCH_TAG=<texto>   etiqueta de la línea de resultado

const ZOMBIE := preload("res://assets/models/enemies/zombie/zombie.tscn")
const ENEMY_SCRIPT := preload("res://tools/piso_horda_enemy.gd")
const TARGET_FRAME_MS: float = 1000.0 / 240.0

@export_group("Carga")
## Zombis en la horda.
@export var enemies: int = 240
## Vistas de pantalla dividida (una por punto perseguido).
@export var views: int = 4
## Lado del suelo, en metros.
@export var ground_size: float = 240.0
## Radio del círculo que recorre cada punto perseguido, en metros.
@export var lap_radius: float = 12.0

@export_group("Medición")
## Segundos de juego antes de medir (la horda se junta alrededor de su punto).
@export var warmup_seconds: float = 8.0
## Segundos de juego medidos.
@export var measure_seconds: float = 20.0

var _targets: Array[Node3D] = []
var _cameras: Array[Camera3D] = []
var _view_rids: Array[RID] = []
var _samples: PackedFloat32Array = PackedFloat32Array()
var _gpu_sum: float = 0.0
var _render_cpu_sum: float = 0.0
var _frame: int = 0
var _last_usec: int = 0
var _time: float = 0.0
var _tag: String = ""
## Tiempo del paso de física (scripts y motor) en los frames que tuvieron uno,
## y del proceso de cada frame, en ms (de Performance).
var _physics_ms: PackedFloat32Array = PackedFloat32Array()
var _process_ms_sum: float = 0.0
var _last_physics_frame: int = -1


func _ready() -> void:
	_read_env()
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		# Que la revisión de la pantalla de Settings no vuelva a poner el VSync guardado.
		Settings.display.hold_sync()
	var world := Node3D.new()
	add_child(world)
	_build_world(world)
	_build_views()
	_build_horde(world)
	print("PisoHorda: start tag=%s enemies=%d views=%d physics=%s anim=%s shadows=%s msaa=%s window=%s" % [
			_tag, enemies, views, OS.get_environment("BONK_FLOOR_PHYSICS") != "0",
			OS.get_environment("BONK_FLOOR_ANIM") != "0", OS.get_environment("BONK_FLOOR_SHADOWS") == "1",
			OS.get_environment("BONK_FLOOR_MSAA"), DisplayServer.window_get_size()])


func _process(delta: float) -> void:
	_time += delta
	for i in _targets.size():
		var angle := _time * 0.5 + TAU * float(i) / float(_targets.size())
		var center := _cluster_center(i)
		_targets[i].global_position = center + Vector3(cos(angle), 0.0, sin(angle)) * lap_radius
		var player := _targets[i].global_position
		var behind := Vector3(cos(angle + PI * 0.5), 0.0, sin(angle + PI * 0.5))
		_cameras[i].global_position = player - behind * 5.0 + Vector3.UP * 2.6
		_cameras[i].look_at(player + Vector3.UP * 1.0)
	var now := Time.get_ticks_usec()
	var ms := float(now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	_frame += 1
	if _frame <= roundi(warmup_seconds * _game_fps()):
		return
	_samples.append(ms)
	_process_ms_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if Engine.get_physics_frames() != _last_physics_frame:
		_last_physics_frame = Engine.get_physics_frames()
		_physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	_render_cpu_sum += RenderingServer.get_frame_setup_time_cpu()
	for rid in _view_rids:
		_gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		_render_cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	if _samples.size() >= roundi(measure_seconds * _game_fps()):
		_finish()


func _finish() -> void:
	set_process(false)
	var sorted := _samples.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	var on_time := 0
	for ms in sorted:
		total += ms
		if ms <= TARGET_FRAME_MS * 1.5:
			on_time += 1
	var low_count := maxi(1, n / 100)
	var low_total := 0.0
	for i in low_count:
		low_total += sorted[n - 1 - i]
	print(("PisoHorda: result tag=%s frames=%d ms avg=%.3f p50=%.3f p95=%.3f p99=%.3f max=%.2f"
			+ " fps_avg=%.1f fps_low1=%.1f on_time_240=%.3f gpu_ms=%.3f render_cpu_ms=%.3f") % [
			_tag, n, total / n, sorted[int((n - 1) * 0.5)], sorted[int((n - 1) * 0.95)],
			sorted[int((n - 1) * 0.99)], sorted[n - 1], 1000.0 * n / total,
			1000.0 * low_count / low_total, float(on_time) / n, _gpu_sum / n, _render_cpu_sum / n])
	var physics_sorted := _physics_ms.duplicate()
	physics_sorted.sort()
	var physics_total := 0.0
	for value in physics_sorted:
		physics_total += value
	var count := maxi(physics_sorted.size(), 1)
	print("PisoHorda: steps tag=%s physics_ticks=%d physics_ms avg=%.3f p95=%.3f max=%.3f process_ms avg=%.3f" % [
			_tag, physics_sorted.size(), physics_total / count,
			physics_sorted[int((count - 1) * 0.95)] if not physics_sorted.is_empty() else 0.0,
			physics_sorted[count - 1] if not physics_sorted.is_empty() else 0.0, _process_ms_sum / n])
	get_tree().quit()


func _build_world(world: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.68, 0.62)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.7, 0.64)
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var holder := WorldEnvironment.new()
	holder.environment = environment
	world.add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.shadow_enabled = OS.get_environment("BONK_FLOOR_SHADOWS") == "1"
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(ground_size, ground_size)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.6, 0.45)
	plane.material = material
	ground.mesh = plane
	world.add_child(ground)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	# BONK_FLOOR_GROUND=box: suelo de caja en vez de mapa de alturas (el del
	# juego), para ver si el costo de los cuerpos viene de su contacto con él.
	if OS.get_environment("BONK_FLOOR_GROUND") == "box":
		var box := BoxShape3D.new()
		box.size = Vector3(ground_size, 1.0, ground_size)
		shape.shape = box
		shape.position = Vector3(0.0, -0.5, 0.0)
	else:
		var heights := HeightMapShape3D.new()
		var side := int(ground_size) + 1
		heights.map_width = side
		heights.map_depth = side
		shape.shape = heights
	body.add_child(shape)
	world.add_child(body)


func _build_views() -> void:
	get_viewport().disable_3d = true
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var window := Vector2(DisplayServer.window_get_size())
	if DisplayServer.get_name() == "headless":
		window = Vector2(3840, 2160)
	var msaa := OS.get_environment("BONK_FLOOR_MSAA")
	for i in views:
		var rect := SplitScreen.cell_rect(i, views)
		var container := SubViewportContainer.new()
		container.anchor_left = rect.position.x
		container.anchor_top = rect.position.y
		container.anchor_right = rect.end.x
		container.anchor_bottom = rect.end.y
		container.stretch = true
		layer.add_child(container)
		var viewport := SubViewport.new()
		viewport.size = Vector2i((rect.size * window).round())
		viewport.msaa_3d = int(msaa) as Viewport.MSAA if msaa.is_valid_int() else Viewport.MSAA_DISABLED
		viewport.world_3d = get_viewport().world_3d
		container.add_child(viewport)
		var camera := Camera3D.new()
		camera.fov = 70.0
		viewport.add_child(camera)
		camera.current = true
		_cameras.append(camera)
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
		_view_rids.append(viewport.get_viewport_rid())
		var target := Node3D.new()
		add_child(target)
		_targets.append(target)


func _build_horde(world: Node3D) -> void:
	var physics := OS.get_environment("BONK_FLOOR_PHYSICS") != "0"
	var animate := OS.get_environment("BONK_FLOOR_ANIM") != "0"
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in enemies:
		var cluster := i % views
		var center := _cluster_center(cluster)
		var spot := center + Vector3(rng.randf_range(-14.0, 14.0), 0.0, rng.randf_range(-14.0, 14.0))
		# BONK_FLOOR_BODIES=0: sin cuerpo físico (un Node3D), para separar el
		# costo del paso de física del de dibujar.
		var body: Node3D = Node3D.new() if OS.get_environment("BONK_FLOOR_BODIES") == "0" \
				else CharacterBody3D.new()
		if body is CharacterBody3D:
			(body as CharacterBody3D).collision_layer = 2
			var mask := OS.get_environment("BONK_FLOOR_MASK")
			(body as CharacterBody3D).collision_mask = mask.to_int() if mask.is_valid_int() else 1
			var shape := CollisionShape3D.new()
			var capsule := CapsuleShape3D.new()
			capsule.radius = 0.42
			capsule.height = 1.2
			shape.shape = capsule
			shape.position = Vector3(0.0, 0.6, 0.0)
			body.add_child(shape)
			body.set_script(ENEMY_SCRIPT)
			body.set("target", _targets[cluster])
			body.set_physics_process(physics)
		# BONK_FLOOR_VISUAL=0: el cuerpo sin el modelo del zombi (solo su forma de
		# choque), para separar el costo de la física del de sus hijos.
		if OS.get_environment("BONK_FLOOR_VISUAL") == "0":
			world.add_child(body)
			body.global_position = spot
			continue
		var visual := ZOMBIE.instantiate()
		# BONK_FLOOR_POSE_HZ: pose_updates_per_second de cada zombi (0 = el
		# reproductor anima solo en cada frame, sin el reparto de poses).
		var pose_hz := OS.get_environment("BONK_FLOOR_POSE_HZ")
		if pose_hz.is_valid_float():
			visual.set("pose_updates_per_second", pose_hz.to_float())
		body.add_child(visual)
		world.add_child(body)
		body.global_position = spot
		if not animate:
			# Fuera del reloj de poses y sin avanzar solo: el esqueleto queda en
			# su pose inicial.
			(visual as ZombieRig).stop_animating()
		_tune_skeletons.call_deferred(visual)


## BONK_FLOOR_SKEL: sim_off apaga el PhysicalBoneSimulator3D interno que el
## motor le cuelga a cada esqueleto; manual deja los modificadores del
## esqueleto sin procesar solos en cada frame. Para medir cuánto cuestan.
func _tune_skeletons(visual: Node) -> void:
	var mode := OS.get_environment("BONK_FLOOR_SKEL")
	for node in visual.find_children("*", "Skeleton3D", true, false):
		var skeleton := node as Skeleton3D
		if mode == "manual":
			skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		if mode == "sim_off":
			for child in skeleton.get_children(true):
				if child is SkeletonModifier3D:
					(child as SkeletonModifier3D).active = false


## Centro del grupo `i`: los cuatro grupos lejos entre sí, como cuatro
## raiders repartidos por la arena.
func _cluster_center(i: int) -> Vector3:
	var corner := Vector2(i % 2, i / 2) * 2.0 - Vector2.ONE
	return Vector3(corner.x, 0.0, corner.y) * ground_size * 0.25


func _read_env() -> void:
	_tag = OS.get_environment("BONK_BENCH_TAG")
	var count := OS.get_environment("BONK_FLOOR_ENEMIES")
	if count.is_valid_int():
		enemies = maxi(count.to_int(), 0)
	var view_count := OS.get_environment("BONK_FLOOR_VIEWS")
	if view_count.is_valid_int():
		views = clampi(view_count.to_int(), 1, 4)


## Frames por segundo de juego (el --fixed-fps del lanzamiento, ver
## BenchRendimiento._game_fps).
static func _game_fps() -> float:
	var fps := OS.get_environment("BONK_BENCH_FPS")
	return fps.to_float() if fps.is_valid_float() and fps.to_float() > 0.0 else 60.0
