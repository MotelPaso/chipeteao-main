extends Node
## Autoload "Settings": el único que APLICA los ajustes guardados en
## SaveData (volumen de efectos, ambiente y música, sensibilidad del mouse,
## pantalla completa, HDR, contador de FPS, límite de FPS, vegetación del
## suelo, calidad gráfica y reescalado).
## Va después de Sfx para que existan los buses de código, y antes de
## cargar cualquier escena para que buses y modo de ventana estén bien desde
## el primer frame. El panel de ajustes escribe por la API set_* de aquí, que
## cambia SaveData, aplica el valor en vivo y agenda un guardado a disco
## (que se fuerza al cerrar el panel). Sin ventana, los buses mezclan en el
## driver falso y la llamada de ventana está resguardada.

## Los deslizadores van de 0 a 100 en línea recta sobre este rango de dB; el
## 0 además silencia el bus (-40 dB solo todavía se oye un poco).
const MIN_VOLUME_DB := -40.0
const MAX_VOLUME_DB := 0.0
## Segundos sin mover un deslizador antes de guardar el cambio a disco.
## Edita aquí: este autoload no tiene escena, así que no sale en el Inspector.
const SAVE_DEBOUNCE: float = 0.8

## --- Calidad gráfica --------------------------------------------------------
## Índice = SaveData.graphics_quality: 0 Alta, 1 Media, 2 Baja.
##
## POR QUÉ ESTAS DOS PERILLAS. La interfaz se estira en modo `canvas_items`,
## que dibuja el 3D a la resolución NATIVA de la ventana (pantalla completa
## en una MacBook retina es 3024x1964, 6.4 veces los 1280x720 de diseño). El
## costo por fragmento escala con esos píxeles, y las sombras de cuatro
## cortes del sol redibujan cada objeto hasta 100 m cuatro veces más. Son
## las dos palancas de GPU más grandes que no tocan el juego; el HUD se ve
## nítido a cualquier escala 3D porque el 2D se dibuja aparte.
## Alta es la imagen completa, sin recortes.
const RENDER_SCALE_BY_QUALITY: Array[float] = [1.0, 0.75, 0.5]
## Alcance de las sombras del sol por calidad, en metros; un negativo deja
## lo que trae la arena y cero apaga las sombras del sol.
const SUN_SHADOW_DISTANCE_BY_QUALITY: Array[float] = [-1.0, 60.0, 0.0]
## Cortes de sombra de Media: la mitad de las pasadas de los cuatro
## originales; a 60 m la cascada más lejana ya está bajo la niebla.
const REDUCED_SUN_SHADOW_MODE := DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
## MSAA del 3D por calidad; -1 deja el del proyecto (Proyecto > Renderizado >
## Antialiasing, hoy 4x). El MSAA multiplica la memoria y el ancho de banda
## de cada píxel, lo más caro para una gráfica integrada, y bajo la escala
## nativa FSR 1 ya suaviza los bordes. Rige para el viewport raíz y para cada
## vista de pantalla dividida (grupo WORLD_VIEW_GROUP), igual en las dos.
const MSAA_BY_QUALITY: Array[int] = [-1, Viewport.MSAA_2X, Viewport.MSAA_DISABLED]
## SubViewports por las que una partida en pantalla dividida dibuja el
## mundo. La escala 3D y el MSAA del viewport raíz no llegan a ellas, así que
## SplitScreen.build mete cada una en este grupo y la calidad se aplica
## también al grupo.
const WORLD_VIEW_GROUP := &"world_views"

## --- Reescalado temporal (FSR 2 / MetalFX) ---------------------------------
## Índice = SaveData.upscaler: 0 Auto, 1 Calidad, 2 Equilibrado, 3 Rendimiento.
## Auto deja la escala de la calidad gráfica (FSR 1 bajo la nativa). Los otros
## dibujan el 3D a esta fracción de la ventana y lo reconstruyen con los
## cuadros anteriores: MetalFX temporal en Mac (driver Metal) y FSR 2.2 en el
## resto. En 4K se ve casi nativo y le pide mucho menos a la gráfica. Las
## fracciones son las de AMD (1.5x, 1.7x y 2x por eje). Solo alivia a la GPU:
## la lógica del juego (CPU) no cambia.
const FSR2_SCALE_BY_UPSCALER: Array[float] = [-1.0, 0.67, 0.59, 0.5]
## Nitidez del filtro de FSR 2 (0 = la más nítida, 2 = sin filtro). Solo rige
## con reescalado temporal; Auto usa la del proyecto.
const FSR2_SHARPNESS := 0.2
## Dónde guarda un sol la configuración de sombras de su arena, para que
## volver a Alta la restaure en vez de adivinar los valores del motor.
const SUN_AUTHORED_META := &"authored_sun_shadow"

## --- HDR -------------------------------------------------------------------
## Con SaveData.hdr encendido (por defecto), el juego pide salida HDR solo si
## la pantalla donde está la ventana la admite AHORA: en Windows, con el HDR
## de Windows activado y el driver D3D12 (Godot 4.7 no saca HDR con Vulkan en
## Windows); en Mac, con Metal en una pantalla EDR (la de los MacBook Pro).
## En cualquier otro caso no se pide nada y la imagen es la de siempre: pedir
## HDR obliga al viewport raíz a dibujar el 2D en lineal, y eso cambia un poco
## la mezcla de la interfaz aunque la pantalla sea SDR.
## Segundos entre revisiones de la pantalla: activar o apagar el HDR de
## Windows, o mover la ventana a otro monitor, se nota en a lo más esto.
const HDR_POLL_SECONDS := 2.0
## Filmic (el de las arenas) no aprovecha HDR: su curva termina en el blanco
## de una pantalla SDR. Con HDR encendido las arenas pasan a AgX, que estira
## las luces hasta el máximo de la pantalla. Exposición, contraste y blanco
## están ajustados para que los medios tonos queden como con Filmic (a lo más
## un 2 % de diferencia en sRGB entre negro y el blanco de Filmic); lo que
## cambia son las luces fuertes (sol, fuego, magia), que ya no se queman en
## blanco.
const HDR_AGX_EXPOSURE_SCALE := 1.85
const HDR_AGX_CONTRAST := 1.35
const HDR_AGX_WHITE := 2.0
## Dónde guarda un Environment su tonemap original mientras está en AgX, para
## volver exacto al apagar el HDR. Duplicar el Environment (como hacen
## SkyTint y HellSky) copia también esta marca.
const HDR_SDR_LOOK_META := &"sdr_tonemap"

## Avisa cuando el juego empieza o deja de verse en HDR (el panel de Ajustes
## actualiza su ayuda con esto).
signal hdr_changed(active: bool)

## True mientras la ventana saca HDR de verdad y las arenas usan AgX.
static var _hdr_look := false

var _save_timer: Timer
var _hdr_timer: Timer


func _ready() -> void:
	# El menú de pausa abre el panel con el árbol pausado; el temporizador
	# del guardado tiene que seguir corriendo ahí.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.timeout.connect(_on_save_timeout)
	add_child(_save_timer)
	# Cada etapa trae su arena y su sol; la calidad tiene que llegar a cada
	# uno. RunState se registra antes que este autoload.
	RunState.stage_changed.connect(func(_index: int, _map_id: String) -> void:
		_apply_sun_shadows())
	# HDR: cada arena que entra recibe el tonemap que corresponde, y la
	# ventana avisa cuando el HDR se enciende o se apaga por fuera (Windows,
	# otro monitor).
	get_tree().node_added.connect(_on_node_added)
	get_tree().root.output_max_linear_value_changed.connect(
			func(_value: float) -> void: _refresh_hdr())
	_hdr_timer = Timer.new()
	_hdr_timer.wait_time = HDR_POLL_SECONDS
	_hdr_timer.timeout.connect(_refresh_hdr)
	add_child(_hdr_timer)
	_hdr_timer.start()
	apply_all()
	_print_hdr_support()


## Cerrar la ventana es la única salida que no pasa por el panel ni por la
## pausa: sin esto, un deslizador movido en el último instante se perdería
## porque solo lo sabía el temporizador.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_save()


## Aplica todo lo guardado al arrancar (y cuando el harness recarga).
func apply_all() -> void:
	_apply_bus_volume(Sfx.BUS_NAME, SaveData.sfx_volume)
	_apply_bus_volume(Sfx.AMBIENT_BUS_NAME, SaveData.ambient_volume)
	_apply_bus_volume(Sfx.MUSIC_BUS_NAME, SaveData.music_volume)
	# En modo feria siempre va a pantalla completa, sin cambiar lo guardado.
	_apply_fullscreen(SaveData.fullscreen or GameConfig.feria_mode)
	apply_ui_scale()
	apply_graphics()
	_refresh_hdr()
	FrameLimit.apply(SaveData.max_fps)


## --- API del panel (recorta, guarda, aplica en vivo, agenda el guardado) ----

func set_sfx_volume(value: float) -> void:
	SaveData.sfx_volume = clampf(value, 0.0, 100.0)
	_apply_bus_volume(Sfx.BUS_NAME, SaveData.sfx_volume)
	_request_save()


func set_ambient_volume(value: float) -> void:
	SaveData.ambient_volume = clampf(value, 0.0, 100.0)
	_apply_bus_volume(Sfx.AMBIENT_BUS_NAME, SaveData.ambient_volume)
	_request_save()


func set_music_volume(value: float) -> void:
	SaveData.music_volume = clampf(value, 0.0, 100.0)
	_apply_bus_volume(Sfx.MUSIC_BUS_NAME, SaveData.music_volume)
	_request_save()


func set_mouse_sensitivity(value: float) -> void:
	SaveData.mouse_sensitivity = clampf(value,
			SaveData.MIN_MOUSE_SENSITIVITY, SaveData.MAX_MOUSE_SENSITIVITY)
	# El jugador lee SaveData.mouse_sensitivity en cada evento del mouse, así
	# que el valor nuevo rige sin aviso.
	_request_save()


func set_fullscreen(on: bool) -> void:
	SaveData.fullscreen = on
	# En modo feria nadie puede volver a ventana desde Ajustes.
	_apply_fullscreen(on or GameConfig.feria_mode)
	_request_save()


## HDR automático: encendido, se usa cuando la pantalla lo admite; apagado,
## nunca se pide.
func set_hdr(on: bool) -> void:
	SaveData.hdr = on
	_refresh_hdr()
	_request_save()


## El HUD consulta SaveData.show_fps, así que cambiarlo rige en todas
## partes a la vez, incluso en un HUD que aún no existe (menú -> partida).
func set_show_fps(on: bool) -> void:
	SaveData.show_fps = on
	_request_save()


## Muestra u oculta la vegetación baja de la arena actual; las arenas
## siguientes la leen de SaveData al nacer (GroundCover._ready).
func set_show_ground_cover(on: bool) -> void:
	SaveData.show_ground_cover = on
	for node: Node in get_tree().get_nodes_in_group(GroundCover.GROUP):
		(node as Node3D).visible = on
	_request_save()


func set_graphics_quality(quality: int) -> void:
	SaveData.graphics_quality = clampi(quality, 0, SaveData.MAX_GRAPHICS_QUALITY)
	apply_graphics()
	_request_save()


## Límite de FPS en vivo (0 = sin límite). Convive con VSync: los dos topes
## valen a la vez y manda el más bajo.
func set_max_fps(fps: int) -> void:
	SaveData.max_fps = clampi(fps, 0, SaveData.MAX_FPS_CAP)
	FrameLimit.apply(SaveData.max_fps)
	_request_save()


func set_upscaler(upscaler: int) -> void:
	SaveData.upscaler = clampi(upscaler, 0, SaveData.MAX_UPSCALER)
	apply_graphics()
	_request_save()


## True si el reescalado elegido es temporal (cualquier opción menos Auto) y
## esta máquina lo puede hacer. FSR 2 y MetalFX existen solo en Forward+: si
## Godot arrancó en Compatibilidad (la red cuando no hay Vulkan, D3D12 ni
## Metal) o en Mobile, se queda en Auto, que ahí al menos conserva el MSAA.
static func uses_temporal_upscaler() -> bool:
	return SaveData.upscaler > 0 and temporal_upscaler_available()


## True si esta máquina puede reescalar en el tiempo: solo con Forward+. El
## panel apaga las tres opciones temporales cuando no.
static func temporal_upscaler_available() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## El reescalador temporal de esta máquina: MetalFX temporal con el driver
## Metal (Mac con Apple Silicon) si la gráfica lo trae, FSR 2.2 en cualquier
## otro caso. Se pregunta antes porque, sin MetalFX temporal, Godot no cae a
## FSR 2 sino a MetalFX espacial, que no suaviza bordes (y el MSAA ya va
## apagado).
static func temporal_scaling_mode() -> Viewport.Scaling3DMode:
	if RenderingServer.get_current_rendering_driver_name() == "metal":
		var device := RenderingServer.get_rendering_device()
		if device != null and device.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
			return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	return Viewport.SCALING_3D_MODE_FSR2


## La escala 3D en efecto (1.0 = nativa): la del reescalado temporal si está
## en uso, si no la de la calidad actual.
static func render_scale() -> float:
	if uses_temporal_upscaler():
		return FSR2_SCALE_BY_UPSCALER[clampi(SaveData.upscaler, 1,
				FSR2_SCALE_BY_UPSCALER.size() - 1)]
	return RENDER_SCALE_BY_QUALITY[clampi(SaveData.graphics_quality, 0,
			RENDER_SCALE_BY_QUALITY.size() - 1)]


## Da a un viewport la escala 3D en efecto. Con reescalado temporal, MetalFX
## o FSR 2 con FSR2_SHARPNESS. En Auto, FSR 1 bajo la nativa (un reescalador
## espacial que funciona en todo driver Forward+, Metal incluido) con la
## nitidez del proyecto, y bilineal simple en 1.0, donde no se escala nada.
static func apply_render_scale(viewport: Viewport) -> void:
	if viewport == null:
		return
	var scale := render_scale()
	viewport.scaling_3d_scale = scale
	if uses_temporal_upscaler():
		viewport.scaling_3d_mode = temporal_scaling_mode()
		viewport.fsr_sharpness = FSR2_SHARPNESS
	else:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 \
				else Viewport.SCALING_3D_MODE_BILINEAR
		viewport.fsr_sharpness = float(ProjectSettings.get_setting(
				"rendering/scaling_3d/fsr_sharpness", 0.2))
	# Las vistas de pantalla dividida son SubViewports: la ventana solo les
	# pasa HDR si dibujan en HDR ellas mismas. El viewport raíz lo maneja la
	# ventana al pedir HDR, así que aquí no se toca.
	if viewport is SubViewport and viewport.is_in_group(WORLD_VIEW_GROUP):
		viewport.use_hdr_2d = _hdr_look


## El MSAA 3D del viewport raíz en la calidad actual (el del proyecto en Alta).
## Con reescalado temporal va apagado: FSR 2 y MetalFX ya suavizan los
## bordes con su propio antialiasing temporal (MetalFX ni lo admite), y el
## MSAA encima solo cuesta.
static func msaa_3d() -> int:
	if uses_temporal_upscaler():
		return Viewport.MSAA_DISABLED
	var msaa: int = MSAA_BY_QUALITY[clampi(SaveData.graphics_quality, 0,
			MSAA_BY_QUALITY.size() - 1)]
	if msaa < 0:
		msaa = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0))
	return msaa


## Gancho de cierre del panel / salida al menú: guarda ya cualquier cambio
## pendiente.
func flush_save() -> void:
	if _save_timer.is_stopped():
		return
	_save_timer.stop()
	SaveData.save()


## --- Aplicación ---------------------------------------------------------------

## Valor del deslizador 0..100 -> dB del bus (0 -> -40, 50 -> -20, 100 -> 0).
static func volume_to_db(value: float) -> float:
	return lerpf(MIN_VOLUME_DB, MAX_VOLUME_DB, clampf(value, 0.0, 100.0) / 100.0)


static func _apply_bus_volume(bus_name: StringName, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, volume_to_db(value))
	AudioServer.set_bus_mute(idx, value <= 0.0)


## La calidad de SaveData sobre los viewports y el sol de la escena actual.
## Pública para el harness de soak, que apunta SaveData a su propio guardado
## después de que este autoload ya aplicó el del jugador.
func apply_graphics() -> void:
	_apply_view_quality(get_tree().root)
	# Las vistas de pantalla dividida llevan su propio MSAA: sin esto
	# seguirían con el de la calidad anterior (o con MSAA bajo FSR 2/MetalFX).
	for node: Node in get_tree().get_nodes_in_group(WORLD_VIEW_GROUP):
		_apply_view_quality(node as Viewport)
	_apply_sun_shadows()


## Escala 3D, reescalador y MSAA de un viewport. El orden importa en Mac:
## cada setter reconfigura los búferes, y MetalFX temporal con MSAA encendido
## avisa por consola. Al entrar al modo temporal se apaga el MSAA antes de
## cambiar el modo; al salir, el modo cambia antes de volver a prender el MSAA.
static func _apply_view_quality(viewport: Viewport) -> void:
	if uses_temporal_upscaler():
		viewport.msaa_3d = msaa_3d() as Viewport.MSAA
		apply_render_scale(viewport)
	else:
		apply_render_scale(viewport)
		viewport.msaa_3d = msaa_3d() as Viewport.MSAA


## Cada DirectionalLight3D bajo la escena actual: el sol de la arena en una
## partida, nada en la pantalla de selección. El primer toque guarda en la
## luz lo que traía la arena, que es a lo que vuelve Alta.
func _apply_sun_shadows() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var distance: float = SUN_SHADOW_DISTANCE_BY_QUALITY[clampi(
			SaveData.graphics_quality, 0, SUN_SHADOW_DISTANCE_BY_QUALITY.size() - 1)]
	var suns := scene.find_children("*", "DirectionalLight3D", true, false)
	# Una línea por aplicación (convención de RunManager): lo que un soak
	# busca para probar que la calidad llegó a su arena. La escala se lee del
	# viewport raíz y no de la tabla, así la línea dice lo que de verdad se
	# está dibujando.
	print("Graphics: quality=%d scale=%.2f suns=%d views=%d msaa=%d" % [
			SaveData.graphics_quality, get_tree().root.scaling_3d_scale, suns.size(),
			get_tree().get_node_count_in_group(WORLD_VIEW_GROUP),
			get_tree().root.msaa_3d])
	for node: Node in suns:
		var sun := node as DirectionalLight3D
		if not sun.has_meta(SUN_AUTHORED_META):
			sun.set_meta(SUN_AUTHORED_META, [sun.shadow_enabled,
					sun.directional_shadow_mode, sun.directional_shadow_max_distance])
		var authored: Array = sun.get_meta(SUN_AUTHORED_META)
		if distance < 0.0:
			sun.shadow_enabled = authored[0]
			sun.directional_shadow_mode = authored[1]
			sun.directional_shadow_max_distance = authored[2]
		elif distance == 0.0:
			sun.shadow_enabled = false
		else:
			sun.shadow_enabled = authored[0]
			sun.directional_shadow_mode = REDUCED_SUN_SHADOW_MODE
			sun.directional_shadow_max_distance = minf(distance, authored[2])


## --- HDR ---------------------------------------------------------------------

## True si la ventana principal puede sacar HDR ahora mismo: el motor lo
## trae en esta plataforma, el driver lo hace (en Windows, D3D12) y la
## pantalla y el sistema lo tienen activado. Sin ventana, nunca.
static func hdr_available() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_HDR_OUTPUT):
		return false
	return DisplayServer.window_is_hdr_output_supported()


## Una línea al arrancar con lo que hace falta saber si el HDR no prende:
## si la pantalla lo admite y con qué driver corre el juego.
static func _print_hdr_support() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var driver := RenderingServer.get_current_rendering_driver_name()
	print("Graphics: hdr_supported=%s driver=%s" % [hdr_available(), driver])
	if OS.get_name() == "Windows" and driver == "vulkan":
		print("Graphics: HDR on Windows needs D3D12 (--rendering-driver d3d12)")


## La imagen de un viewport lista para guardar como PNG. Con HDR el 2D se
## dibuja en lineal y get_image() devuelve flotantes lineales, que en un PNG
## salen oscuros: aquí pasan a sRGB de 8 bits (lo que pasa del blanco SDR se
## recorta). Para las capturas de las pruebas, que en un Mac con pantalla EDR
## corren con HDR encendido.
static func viewport_image(viewport: Viewport) -> Image:
	var texture := viewport.get_texture()
	var image := texture.get_image() if texture != null else null
	if image != null and image.get_format() in [Image.FORMAT_RGBAH, Image.FORMAT_RGBAF,
			Image.FORMAT_RGBH, Image.FORMAT_RGBF]:
		image.convert(Image.FORMAT_RGBA8)
		image.linear_to_srgb()
	return image


## True mientras el juego se ve en HDR (para el panel y las pruebas).
static func hdr_active() -> bool:
	return _hdr_look


## Pide o deja de pedir HDR según el ajuste y la pantalla actual. Corre al
## arrancar, al cambiar el ajuste y cada HDR_POLL_SECONDS.
func _refresh_hdr() -> void:
	var root := get_tree().root
	var want := SaveData.hdr and hdr_available()
	if root.hdr_output_requested != want:
		root.hdr_output_requested = want
	_sync_hdr_look()


## Lleva las arenas y las vistas al estado real de la ventana: AgX y vistas
## en HDR solo si la ventana efectivamente saca HDR.
func _sync_hdr_look() -> void:
	var root := get_tree().root
	var on := root.hdr_output_requested and DisplayServer.get_name() != "headless" \
			and DisplayServer.window_is_hdr_output_enabled()
	if on == _hdr_look:
		return
	_hdr_look = on
	# Una línea por cambio (convención de RunManager), para los soaks y para
	# ver en la consola si el HDR prendió.
	print("Graphics: hdr=%s max_linear=%.2f" % [on, root.get_output_max_linear_value()])
	for node: Node in root.find_children("*", "WorldEnvironment", true, false):
		_apply_hdr_tonemap(node as WorldEnvironment)
	for node: Node in get_tree().get_nodes_in_group(WORLD_VIEW_GROUP):
		(node as SubViewport).use_hdr_2d = on
	hdr_changed.emit(on)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		_apply_hdr_tonemap(node as WorldEnvironment)


## Pone el Environment de una arena en AgX (HDR) o lo devuelve a su tonemap
## original (SDR). Solo toca las arenas que dibuja la ventana: los retratos
## 3D de los menús viven en SubViewports propios que siguen en SDR.
static func _apply_hdr_tonemap(world_environment: WorldEnvironment) -> void:
	var environment := world_environment.environment
	if environment == null or world_environment.get_viewport() != world_environment.get_tree().root:
		return
	if _hdr_look:
		if environment.has_meta(HDR_SDR_LOOK_META) \
				or environment.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
			return
		environment.set_meta(HDR_SDR_LOOK_META, [environment.tonemap_mode,
				environment.tonemap_exposure, environment.tonemap_agx_contrast,
				environment.tonemap_agx_white])
		environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		environment.tonemap_exposure *= HDR_AGX_EXPOSURE_SCALE
		environment.tonemap_agx_contrast = HDR_AGX_CONTRAST
		environment.tonemap_agx_white = HDR_AGX_WHITE
	elif environment.has_meta(HDR_SDR_LOOK_META):
		var sdr: Array = environment.get_meta(HDR_SDR_LOOK_META)
		environment.tonemap_mode = sdr[0]
		environment.tonemap_exposure = sdr[1]
		environment.tonemap_agx_contrast = sdr[2]
		environment.tonemap_agx_white = sdr[3]
		environment.remove_meta(HDR_SDR_LOOK_META)


## Texto grande para TV (BONK_UI_SCALE): agranda el lienzo de toda la UI; las
## pantallas se acomodan al lienzo lógico más chico (1024x576 con 1.25).
## `coop` = partida en pantalla dividida, que se queda en 1.0 salvo que
## GameConfig.UI_SCALE_IN_COOP diga otra cosa.
func apply_ui_scale(coop: bool = false) -> void:
	var scale := GameConfig.ui_scale
	if coop and not GameConfig.UI_SCALE_IN_COOP:
		scale = 1.0
	get_tree().root.content_scale_factor = scale


static func _apply_fullscreen(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on
			else DisplayServer.WINDOW_MODE_WINDOWED)


func _request_save() -> void:
	# Timer.start(0) es un error en Godot; un retardo cero significa "guarda ya".
	if SAVE_DEBOUNCE <= 0.0:
		SaveData.save()
		return
	_save_timer.start(SAVE_DEBOUNCE)


func _on_save_timeout() -> void:
	SaveData.save()
