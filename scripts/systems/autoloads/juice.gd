extends Node
## Autoload "Juice": la capa de sensación de juego. Ayudantes centrales y
## baratos que todo sistema llama directo: sacudida de cámara por trauma,
## hit-stop con resguardo, destellos de golpe con material compartido,
## ráfagas de partículas de muerte, viñeta de daño, anillo de subida de
## nivel y el empujón de FOV al derrapar. Todo sigue andando en pausa (este
## nodo procesa siempre; las restauraciones corren con el árbol pausado) y
## sin ventana (las búsquedas de cámara y escena están resguardadas).
## Se carga desde scenes/systems/Juice.tscn: sus ajustes se editan en el
## Inspector de esa escena (o aquí, en los valores por defecto).

## Ayudantes de Juice, precargados (un autoload no depende de la caché de
## clases): la sacudida por trauma y los paneles de la viñeta de daño.
const CameraShake := preload("res://scripts/systems/autoloads/juice/camera_shake.gd")
const DamageVignette := preload("res://scripts/systems/autoloads/juice/damage_vignette.gd")

@export_group("Sacudida de cámara")
## Desplazamiento máximo de la cámara, en metros, con trauma completo.
@export var shake_max_offset: float = 0.4
## Velocidad de muestreo del ruido de la sacudida; más alto = más nervioso.
@export var shake_noise_speed: float = 10.0
## Trauma (0-1) que suma cada baja de la horda.
@export var kill_shake_strength: float = 0.05
## Segundos que tarda en apagarse la sacudida de una baja.
@export var kill_shake_duration: float = 0.25
## Las bajas de la horda acumulan trauma solo hasta este techo (0-1), así
## una matanza se siente como un retumbe y no como un terremoto.
@export var kill_shake_cap: float = 0.18
## Trauma (0-1) que suma un golpe recibido por el jugador.
@export var hurt_shake_strength: float = 0.08
## Segundos que tarda en apagarse la sacudida de un golpe recibido.
@export var hurt_shake_duration: float = 0.3
## Techo de trauma (0-1) que pueden acumular los golpes recibidos.
@export var hurt_shake_cap: float = 0.3
## Trauma (0-1) de la muerte de un jefe.
@export var boss_death_shake_strength: float = 0.35
## Segundos que tarda en apagarse la sacudida de la muerte de un jefe.
@export var boss_death_shake_duration: float = 0.6
## Trauma (0-1) de un golpe crítico.
@export var crit_shake_strength: float = 0.1
## Segundos que tarda en apagarse la sacudida de un crítico.
@export var crit_shake_duration: float = 0.25

@export_group("Hit-stop")
## Escala de tiempo (0-1) durante el micro hit-stop de un crítico.
@export var crit_stop_scale: float = 0.3
## Segundos reales que dura el hit-stop de un crítico (0 = sin pausa: con muchos críticos la pausa se siente como lag).
@export var crit_stop_duration: float = 0.0
## Segundos mínimos entre golpes de crítico: una build de críticos rápidos
## no debe encadenar el juego en cámara lenta permanente.
@export var crit_punch_cooldown: float = 0.35
## Escala de tiempo (0-1) durante el hit-stop de la muerte de un jefe.
@export var boss_death_stop_scale: float = 0.4
## Segundos reales que dura el hit-stop de la muerte de un jefe.
@export var boss_death_stop_duration: float = 0.5

@export_group("Destello de golpe")
## Segundos que dura el destello blanco de un cuerpo golpeado.
@export var flash_duration: float = 0.08
## Color y opacidad (alfa) del destello.
@export var flash_color: Color = Color(1.0, 1.0, 1.0, 0.7)

@export_group("Viñeta de daño")
## Color de la viñeta al recibir un golpe (solo se usa el RGB; el alfa no).
@export var vignette_color: Color = Color(0.82, 0.06, 0.05, 1.0)
## Opacidad máxima (0-1) de la viñeta al recibir un golpe.
@export var vignette_strength: float = 0.5
## Segundos que la viñeta se queda a pleno antes de empezar a desvanecerse.
@export var vignette_hold_time: float = 0.05
## Segundos que tarda la viñeta en desvanecerse.
@export var vignette_fade_time: float = 0.45

@export_group("FOV al derrapar")
## Grados que se abre el FOV de la cámara al derrapar.
@export var fov_kick_amount: float = 5.0
## Segundos que tarda en abrirse el FOV.
@export var fov_kick_in_time: float = 0.1
## Segundos que tarda en volver el FOV al soltar el derrape.
@export var fov_kick_out_time: float = 0.15

@export_group("Ráfagas")
## Mínimo de partículas de la ráfaga de muerte de un enemigo.
@export var death_burst_min: int = 4
## Máximo de partículas de la ráfaga de muerte de un enemigo.
@export var death_burst_max: int = 6
## Partículas de la ráfaga de muerte de un jefe. No lo subas por encima del
## `amount` de DeathBurst.tscn (24): la ráfaga se recorta a su buffer.
@export var boss_burst_amount: int = 24
## Partículas del destello dorado de cofres y santuarios.
@export var sparkle_amount: int = 6
## Color del destello dorado de cofres y santuarios.
@export var sparkle_color: Color = Color(1.0, 0.84, 0.3)

@export_group("Anillo de subida de nivel")
## Color del anillo que se expande a los pies del raider al subir de nivel.
@export var level_pulse_color: Color = UiTheme.XP_GREEN
## Segundos que tarda el anillo en expandirse y desvanecerse.
@export var level_pulse_duration: float = 0.5
## Opacidad inicial (0-1) del anillo.
@export var level_ring_alpha: float = 0.85
## Radio interior del anillo, en metros, antes de aplicarle las escalas.
@export var level_ring_inner_radius: float = 0.42
## Radio exterior del anillo, en metros, antes de aplicarle las escalas.
@export var level_ring_outer_radius: float = 0.55
## Altura sobre los pies del raider a la que nace el anillo, en metros.
@export var level_ring_height: float = 0.15
## Escala del anillo al nacer (x/z = ancho, y = grosor).
@export var level_ring_start_scale: Vector3 = Vector3(0.4, 0.55, 0.4)
## Escala del anillo al terminar (x/z = ancho, y = grosor).
@export var level_ring_end_scale: Vector3 = Vector3(4.6, 0.25, 4.6)

## Cámaras que mueve la capa de sensación. La pantalla dividida registra
## aquí la cámara propia (origen) de cada jugador, que es la que SplitScreen
## copia en la SubViewport que dibuja; con el grupo vacío (solo) se usa la
## cámara activa del viewport raíz.
const FEEL_CAMERA_GROUP: StringName = &"feel_camera"


## Registro de destello por dueño: las mallas tocadas y los overlays a
## devolver. Una entrada por cuerpo; golpes repetidos solo renuevan el tiempo.
class FlashState:
	extends RefCounted
	var meshes: Array[MeshInstance3D] = []
	var prev: Array[Material] = []
	## Nodo dueño del overlay COMPUESTO (EnemyBase.current_overlay), si lo hay:
	## preguntarle es mejor que devolver `prev`, que resucitaría un overlay
	## que el cuerpo soltó durante el destello.
	var overlay_owner: Node = null
	var time_left: float = 0.0


## Un empujón de FOV vivo. Uno por cámara, para que raiders de co-op que
## derrapan a la vez no se peleen por un solo FOV base.
class FovKick:
	extends RefCounted
	var camera: Camera3D = null
	var base_fov: float = 0.0
	var tween: Tween = null


# --- Estado de la sacudida ---
var _shake := CameraShake.new()
## Caché por frame de proceso de _feel_cameras() (la sacudida pregunta en
## cada tick).
var _feel_cameras_cache: Array[Camera3D] = []
var _feel_cameras_frame: int = -1

# --- Estado del hit-stop (un solo acumulador: se extiende, nunca se apila) ---
var _stop_left: float = 0.0
var _crit_cd_left: float = 0.0

# --- Estado del destello ---
var _flash_material: StandardMaterial3D
var _flashes: Dictionary[int, FlashState] = {}
var _expired_flash_keys: Array[int] = []

# --- Estado de la viñeta ---
var _vignette: DamageVignette = null

# --- Estado del empujón de FOV (una entrada por cámara empujada) ---
var _fov_kicks: Dictionary[int, FovKick] = {}
## Lista reusada para el barrido por tick, como _expired_flash_keys: no se
## puede borrar de un diccionario mientras se recorre.
var _expired_fov_keys: Array[int] = []

# --- Estado del pulso de nivel ---
## Frame de proceso del último anillo/sonido de nivel: RunState emite
## leveled_up una vez POR NIVEL, y una gema gorda puede dispararlo tres veces
## en un mismo frame.
var _level_pulse_frame: int = -1
## Malla del anillo de nivel, armada en la primera subida y compartida por
## todos los anillos siguientes. El material sí es uno por anillo
## (duplicado de _level_ring_material) porque el desvanecimiento escribe su
## alfa: GeometryInstance3D.transparency evitaría la copia, pero solo
## funciona en Forward+, y en el renderer Compatibility el anillo dejaría de
## desvanecerse.
var _level_ring_mesh: TorusMesh = null
var _level_ring_material: StandardMaterial3D = null


func _ready() -> void:
	# Las restauraciones (time_scale, sacudida, viñeta) deben seguir corriendo
	# mientras la UI de cartas o la pantalla final pausan el árbol.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Sin sombreado: el destello se ve solo con su albedo (flash_color), sin
	# luces ni emisión.
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = flash_color
	_build_vignette()
	RunState.leveled_up.connect(_on_leveled_up)


func _process(delta: float) -> void:
	# El hit-stop también escala el delta de _process; se divide de vuelta
	# para que la ventana del stop y el enfriamiento de crítico cuenten tiempo
	# real (sin escalar).
	var unscaled := delta / maxf(Engine.time_scale, 0.001)
	_crit_cd_left = maxf(_crit_cd_left - unscaled, 0.0)
	if _stop_left > 0.0:
		_stop_left -= unscaled
		if _stop_left <= 0.0:
			_stop_left = 0.0
			Engine.time_scale = 1.0
	_tick_flashes(delta)
	_tick_shake(delta)
	_tick_fov_kicks()


# --- Sacudida de cámara -----------------------------------------------------

## Suma `strength` de trauma a TODAS las vistas, que se disipa del todo en
## unos `duration` segundos. trauma_cap < 1 limita cuánto puede acumular ESTE
## tipo de sacudida (fuentes repetitivas); sacudidas mayores sin techo igual
## pasan.
func shake(strength: float, duration: float = 0.3, trauma_cap: float = 1.0) -> void:
	_shake.add(strength, duration, trauma_cap)


func _tick_shake(delta: float) -> void:
	if _shake.is_idle():
		return
	_shake.tick(delta, _feel_cameras(), shake_max_offset, shake_noise_speed)


# --- Hit-stop -----------------------------------------------------------------

## Baja breve de Engine.time_scale. Llamadas que se solapan toman la escala
## más lenta y el final más lejano en UN acumulador, y _process siempre
## restaura exactamente 1.0: el juego nunca queda lento.
func hit_stop(scale: float, duration: float) -> void:
	if duration <= 0.0:
		return
	var clamped := clampf(scale, 0.05, 1.0)
	if _stop_left > 0.0:
		Engine.time_scale = minf(Engine.time_scale, clamped)
		_stop_left = maxf(_stop_left, duration)
	else:
		Engine.time_scale = clamped
		_stop_left = duration


# --- Destello de golpe ---------------------------------------------------------

## Destello blanco en cada malla bajo mesh_owner (pasa el rig visual del
## enemigo). Un solo material de overlay compartido — nunca duplicado por
## golpe; los overlays previos (el brillo de élite) vuelven al terminar.
func flash(mesh_owner: Node3D) -> void:
	if mesh_owner == null or not is_instance_valid(mesh_owner):
		return
	var key := mesh_owner.get_instance_id()
	if _flashes.has(key):
		var active: FlashState = _flashes[key]
		active.time_left = flash_duration  # solo renueva: sin rebuscar ni reservar
		return
	var entry := FlashState.new()
	var owner_mesh := mesh_owner as MeshInstance3D
	if owner_mesh != null:
		entry.meshes.append(owner_mesh)
	for node: Node in mesh_owner.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh != null:
			entry.meshes.append(mesh)
	if entry.meshes.is_empty():
		return
	entry.overlay_owner = _overlay_owner(mesh_owner)
	for mesh: MeshInstance3D in entry.meshes:
		entry.prev.append(mesh.material_overlay)
		mesh.material_overlay = _flash_material
	entry.time_left = flash_duration
	_flashes[key] = entry


## El nodo dueño del overlay compuesto de `mesh_owner`, o null si nadie lo
## reclama. EnemyBase expone current_overlay() en el cuerpo y los
## llamadores pasan su hijo Visual, así que también se mira un nivel arriba.
static func _overlay_owner(mesh_owner: Node3D) -> Node:
	if mesh_owner.has_method(&"current_overlay"):
		return mesh_owner
	var parent := mesh_owner.get_parent()
	if parent != null and parent.has_method(&"current_overlay"):
		return parent
	return null


func _tick_flashes(delta: float) -> void:
	if _flashes.is_empty():
		return
	_expired_flash_keys.clear()
	for key: int in _flashes:
		var entry: FlashState = _flashes[key]
		entry.time_left -= delta
		if entry.time_left <= 0.0:
			_restore_flash(entry)
			_expired_flash_keys.append(key)
	for key: int in _expired_flash_keys:
		_flashes.erase(key)


## Termina un destello. Si el cuerpo compone su propio overlay (tinte de
## veneno, brillo de élite) se le pide la respuesta ACTUAL en vez de repetir
## la capturada al empezar: un veneno que termina durante el destello no
## debe volver con la restauración.
func _restore_flash(entry: FlashState) -> void:
	var composed: Material = null
	var owned := entry.overlay_owner != null and is_instance_valid(entry.overlay_owner)
	if owned:
		composed = entry.overlay_owner.call(&"current_overlay") as Material
	for i in entry.meshes.size():
		var mesh := entry.meshes[i]
		if is_instance_valid(mesh):
			mesh.material_overlay = composed if owned else entry.prev[i]


# --- Ráfagas de partículas ----------------------------------------------------

## Reproduce un DeathBurst de un disparo en `at`, teñido `color`. Va en pool:
## la ráfaga se devuelve sola a Pools al terminar.
func burst(at: Vector3, color: Color, amount: int) -> void:
	var fx := Pools.acquire_scene(Pools.DEATH_BURST_SCENE) as DeathBurst
	if fx == null:
		return
	fx.global_position = at
	fx.fire(color, maxi(amount, 1))


# --- Momentos de sensación (ajustes arriba; las llamadas son de una línea) --

func enemy_died(at: Vector3, color: Color) -> void:
	shake(kill_shake_strength, kill_shake_duration, kill_shake_cap)
	burst(at, color, randi_range(death_burst_min, death_burst_max))
	Sfx.play(&"enemy_die")


func boss_died(at: Vector3, color: Color) -> void:
	shake(boss_death_shake_strength, boss_death_shake_duration)
	hit_stop(boss_death_stop_scale, boss_death_stop_duration)
	burst(at, color, boss_burst_amount)
	Sfx.play(&"boss_die")


## Crítico: micro hit-stop y una sacudida algo mayor, con límite de ritmo
## para que una build de muchos críticos puntúe en vez de zumbar.
func crit_punch() -> void:
	if _crit_cd_left > 0.0:
		return
	_crit_cd_left = crit_punch_cooldown
	shake(crit_shake_strength, crit_shake_duration)
	hit_stop(crit_stop_scale, crit_stop_duration)


## Golpe recibido por un raider. En co-op pasa el raider golpeado: la
## sacudida y la viñeta quedan dentro de SU vista. En solitario (o sin
## raider) cubren toda la ventana.
func player_hurt(player: Node = null) -> void:
	var camera := _hurt_camera(player)
	_shake.add(hurt_shake_strength, hurt_shake_duration, hurt_shake_cap, camera)
	if _vignette != null:
		_vignette.pulse(_view_anchors(camera), vignette_strength, vignette_hold_time,
				vignette_fade_time)
	Sfx.play(&"player_hurt")


## Destello dorado de completado para cofres y santuarios.
func sparkle(at: Vector3) -> void:
	burst(at, sparkle_color, sparkle_amount)


# --- Empujón de FOV al derrapar ------------------------------------------------

## Abre `camera` mientras dura un derrape. Pasa la cámara PROPIA de quien
## derrapa: en pantalla dividida no hay cámara activa en el viewport raíz,
## así que la forma sin argumento no tiene qué empujar (y empujar todas las
## vistas abriría el FOV de quien no derrapa). SplitScreen copia el fov de
## la cámara origen a la vista que dibuja.
func fov_kick_begin(camera: Camera3D = null) -> void:
	var target := camera if camera != null else _active_camera()
	if target == null or not is_instance_valid(target):
		return
	var key := target.get_instance_id()
	var kick: FovKick = _fov_kicks.get(key, null)
	if kick == null:
		# Primer empujón en esta cámara: se guarda su FOV de reposo. Mientras
		# el tween de vuelta de la MISMA cámara sigue en curso, la base
		# guardada sigue valiendo: nunca se relee un fov en movimiento.
		kick = FovKick.new()
		kick.camera = target
		kick.base_fov = target.fov
		_fov_kicks[key] = kick
	_kill_fov_tween(kick)
	kick.tween = create_tween()
	kick.tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	kick.tween.tween_property(target, "fov", kick.base_fov + fov_kick_amount,
			fov_kick_in_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func fov_kick_end(camera: Camera3D = null) -> void:
	var target := camera if camera != null else _active_camera()
	if target == null:
		return
	var key := target.get_instance_id()
	var kick: FovKick = _fov_kicks.get(key, null)
	if kick == null:
		return
	if not is_instance_valid(kick.camera):
		_kill_fov_tween(kick)
		_fov_kicks.erase(key)
		return
	_kill_fov_tween(kick)
	kick.tween = create_tween()
	kick.tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	kick.tween.tween_property(kick.camera, "fov", kick.base_fov, fov_kick_out_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	kick.tween.tween_callback(_on_fov_restored.bind(key))


## Las entradas solo salen por los caminos normales (termina el tween de
## vuelta, o fov_kick_end encuentra la cámara ya liberada), y un raider cuya
## cámara muere A MITAD de un derrape no pasa por ninguno: la entrada
## quedaría en este autoload con una Camera3D muerta. Se barren aquí; el
## diccionario está vacío salvo durante un derrape, así que cuesta un if.
func _tick_fov_kicks() -> void:
	if _fov_kicks.is_empty():
		return
	_expired_fov_keys.clear()
	for key: int in _fov_kicks:
		var kick: FovKick = _fov_kicks[key]
		if is_instance_valid(kick.camera):
			continue
		_kill_fov_tween(kick)
		_expired_fov_keys.append(key)
	for key: int in _expired_fov_keys:
		_fov_kicks.erase(key)


func _on_fov_restored(key: int) -> void:
	_fov_kicks.erase(key)


func _kill_fov_tween(kick: FovKick) -> void:
	if kick.tween != null and kick.tween.is_valid():
		kick.tween.kill()


# --- Viñeta de daño -------------------------------------------------------------

func _build_vignette() -> void:
	_vignette = DamageVignette.new()
	_vignette.name = "DamageVignette"
	_vignette.setup(vignette_color)
	add_child(_vignette)


## La cámara propia del raider golpeado, solo en co-op: en solitario el golpe
## sacude la vista entera, como cualquier otra sacudida.
func _hurt_camera(player: Node) -> Camera3D:
	if player == null or not Coop.is_coop() or not player.has_method(&"view_camera"):
		return null
	return player.call(&"view_camera") as Camera3D


## Zona de la ventana (en anclas) donde se ve `camera`: la celda de su vista
## en la pantalla dividida, o la ventana entera si no hay división a la vista
## (solitario, o una cinemática de jefe que la oculta).
func _view_anchors(camera: Camera3D) -> Rect2:
	if camera == null:
		return DamageVignette.FULL_WINDOW
	# Por nombre: SplitScreen.view_anchors (split_screen.gd).
	var split := get_tree().get_first_node_in_group(&"split_screen") as Control
	if split == null or not split.is_visible_in_tree() or not split.has_method(&"view_anchors"):
		return DamageVignette.FULL_WINDOW
	var anchors: Rect2 = split.call(&"view_anchors", camera)
	return anchors if anchors.has_area() else DamageVignette.FULL_WINDOW


# --- Pulso de subida de nivel ---------------------------------------------------

func _on_leveled_up(_new_level: int) -> void:
	# RunState emite una vez POR NIVEL: una gema que vale tres niveles
	# dispararía esto tres veces en un frame (tres sonidos apilados y tres
	# anillos encimados). Uno por frame.
	var frame := Engine.get_process_frames()
	if frame == _level_pulse_frame:
		return
	_level_pulse_frame = frame
	Sfx.play(&"level_up")
	# Nivel compartido por la party: el anillo late a los pies de CADA
	# raider en pie (uno solo en solitario).
	for node: Node in get_tree().get_nodes_in_group(&"player"):
		var player := node as Node3D
		if player != null and player.is_inside_tree():
			_spawn_level_ring(player.global_position + Vector3.UP * level_ring_height)


## Anillo que se expande a los pies del jugador. Su tween ignora la
## pausa para que el pulso se vea bajo la UI de cartas.
func _spawn_level_ring(at: Vector3) -> void:
	var scene_root := RunRoot.stage_parent(get_tree())
	if scene_root == null:
		return
	if _level_ring_mesh == null:
		_build_level_ring_assets()
	var ring := MeshInstance3D.new()
	ring.mesh = _level_ring_mesh
	var material := _level_ring_material.duplicate() as StandardMaterial3D
	ring.material_override = material
	# Un material con alfa nunca llega a la pasada de sombras; decirlo
	# también lo saca del descarte de sombras.
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene_root.add_child(ring)
	ring.global_position = at
	ring.scale = level_ring_start_scale
	# Atado al ANILLO, no a este autoload: el anillo muere con la escena, y un
	# tween de Juice lo sobreviviría (salir al menú durante el pulso
	# animaría un objeto liberado).
	var tween := ring.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", level_ring_end_scale, level_pulse_duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, level_pulse_duration) \
			.set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


## Arma la malla compartida del anillo de nivel y el material que copia cada
## anillo (ver _level_ring_mesh). Perezoso: se arma en la primera subida de
## nivel.
func _build_level_ring_assets() -> void:
	_level_ring_mesh = TorusMesh.new()
	_level_ring_mesh.inner_radius = level_ring_inner_radius
	_level_ring_mesh.outer_radius = level_ring_outer_radius
	# Teselado explícito: el anillo crece a ~2.5 m, donde 32 cortes aún se
	# ven redondos; 8 lados alcanzan para el tubo delgado.
	_level_ring_mesh.rings = 32
	_level_ring_mesh.ring_segments = 8
	# Sin sombreado, como el destello: el anillo se ve solo con su albedo.
	_level_ring_material = StandardMaterial3D.new()
	_level_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_level_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_level_ring_material.albedo_color = Color(level_pulse_color, level_ring_alpha)


# --- Matemática compartida -----------------------------------------------------

## Peso de suavizado independiente del framerate para
## `lerp(a, b, Juice.damp(r, d))`. El obvio `rate * delta` es su aproximación
## de Euler: su error crece con delta y el tiempo de respuesta cambiaría con
## el framerate (bajo 10 fps se satura en 1.0 y deja de suavizar).
static func damp(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


# --- Búsquedas compartidas -----------------------------------------------------

## Cada cámara que la capa de sensación debe mover. En pantalla dividida el
## viewport raíz NO tiene cámara activa (la de cada jugador se desactiva a
## favor de una cámara seguidora dentro de una SubViewport), así que
## SplitScreen registra en FEEL_CAMERA_GROUP las cámaras origen que copia.
## Con caché por frame de proceso: la sacudida pregunta en cada tick.
func _feel_cameras() -> Array[Camera3D]:
	var frame := Engine.get_process_frames()
	if frame == _feel_cameras_frame:
		return _feel_cameras_cache
	_feel_cameras_frame = frame
	_feel_cameras_cache.clear()
	var tree := get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group(FEEL_CAMERA_GROUP):
			var camera := node as Camera3D
			if camera != null and camera.is_inside_tree():
				_feel_cameras_cache.append(camera)
	if _feel_cameras_cache.is_empty():
		var single := _active_camera()
		if single != null:
			_feel_cameras_cache.append(single)
	return _feel_cameras_cache


func _active_camera() -> Camera3D:
	var viewport := get_viewport()
	if viewport == null:
		return null
	return viewport.get_camera_3d()
