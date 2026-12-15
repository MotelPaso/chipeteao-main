class_name DisplayOptions
extends Node
## La pantalla del juego: modo de ventana (ventana, sin bordes o completa),
## sincronización (VSync, VRR con su tope de FPS, o sin VSync) con el límite
## de FPS de Ajustes (FrameLimit: manda el tope más bajo), salida HDR con
## su calibración de brillo y el tonemap de las arenas, y el atenuado en reposo
## de «Cuidado OLED» (el hijo ScreenIdleDim). Es el nodo Display del autoload
## Settings, que lo crea desde scenes/systems/DisplayOptions.tscn: Settings
## guarda cada ajuste en SaveData y llama aquí para aplicarlo. Los valores se
## editan en esa escena (Inspector).
##
## Lo que fija la línea de comandos gana al arrancar: con --disable-vsync o
## --max-fps no se aplica la sincronización guardada, y con --fullscreen o
## --maximized no se toca el modo de ventana; así una medición no depende de
## los ajustes del jugador. Un benchmark que apaga el VSync por su cuenta lo
## protege igual con hold_sync(). Cambiar el ajuste en el panel sí lo aplica.
##
## HDR: con SaveData.hdr encendido (por defecto) el juego pide salida HDR solo
## si la pantalla de la ventana la admite AHORA: en Windows, con el HDR de
## Windows activado y el driver D3D12 (Godot 4.7 no saca HDR con Vulkan en
## Windows; el proyecto usa Vulkan, que rinde más, y el HDR pide lanzar con
## --rendering-driver d3d12); en Mac, con Metal en una pantalla EDR. En
## cualquier otro caso no se pide nada y la imagen es la de siempre: pedir HDR
## obliga al viewport raíz a dibujar el 2D en lineal, y eso cambia un poco la
## mezcla de la interfaz aunque la pantalla sea SDR.

## Avisa cuando el juego empieza o deja de verse en HDR (el panel de Ajustes
## actualiza su ayuda con esto).
signal hdr_changed(active: bool)

## Sincronización, el índice de SaveData.sync_mode y el orden de los botones.
enum SyncMode {
	## Cada imagen espera a la pantalla: sin cortes, algo más de latencia.
	VSYNC,
	## VSync con tope de FPS bajo la tasa de refresco, para G-Sync y FreeSync.
	VRR,
	## Sin VSync: la menor latencia, con cortes en la imagen. El único tope es
	## el «Límite de FPS» de Ajustes.
	UNCAPPED,
}
## Modo de ventana, el orden de los botones (SaveData guarda fullscreen y
## fullscreen_exclusive).
enum WindowKind {
	## Ventana con bordes.
	WINDOWED,
	## Pantalla completa compartida: en Windows Godot la hace 2 px más alta que
	## la pantalla, así Windows la sigue componiendo como una ventana más.
	BORDERLESS,
	## Pantalla completa exclusiva: menos latencia y el VRR de «solo pantalla
	## completa» de NVIDIA funciona.
	EXCLUSIVE,
}

## Dónde guarda un Environment su tonemap original mientras está en AgX, para
## volver exacto al apagar el HDR. Duplicar el Environment (como hacen
## SkyTint y HellSky) copia también esta marca.
const HDR_SDR_LOOK_META := &"sdr_tonemap"
## Segundos sin cambios en el brillo HDR antes de escribir su línea en la consola (una por ajuste, no por muesca).
const HDR_CALIBRATION_LOG_DELAY: float = 0.5

@export_group("Sincronización")
## Margen del tope VRR por imagen, en milisegundos: cada imagen tarda esto más
## que un refresco (240 Hz -> 223 FPS, 144 Hz -> 138, 60 Hz -> 58), así el
## juego nunca toca el techo donde el VSync vuelve a frenar y suma latencia.
@export var vrr_frame_margin_ms: float = 0.3
## Tasa de refresco que se supone si el sistema no informa la de la pantalla, en Hz.
@export var fallback_refresh_hz: float = 60.0

@export_group("Revisión de la pantalla")
## Segundos entre revisiones: encender o apagar el HDR de Windows, mover la
## ventana a otro monitor o cambiar su tasa de refresco se nota en a lo más esto.
@export var poll_seconds: float = 2.0
## Píxeles que debe moverse el mouse para contar como un toque del jugador.
@export var mouse_wake_pixels: float = 2.0
## Inclinación de una palanca (0-1) que cuenta como un toque del jugador; menos es deriva.
@export var stick_wake_deadzone: float = 0.35

# Filmic (el de las arenas) no aprovecha HDR: su curva termina en el blanco de
# una pantalla SDR. Con HDR las arenas pasan a AgX, que estira las luces hasta
# el máximo de la pantalla. Exposición, contraste y blanco dejan los medios
# tonos como con Filmic (a lo más un 2 % de diferencia en sRGB entre negro y el
# blanco de Filmic); lo que cambia son las luces fuertes (sol, fuego, magia),
# que ya no se queman en blanco.
@export_group("HDR")
## Multiplica la exposición de cada arena en HDR (más = todo más claro).
@export var hdr_agx_exposure_scale: float = 1.85
## Contraste de AgX en HDR.
@export var hdr_agx_contrast: float = 1.35
## Blanco de AgX en HDR (Godot lo multiplica por el margen HDR de la pantalla;
## más = luces más largas antes de llegar al máximo).
@export var hdr_agx_white: float = 2.0

## True mientras la ventana saca HDR de verdad y las arenas usan AgX.
static var _hdr_look := false
## Time.get_ticks_msec() del último toque del jugador (tecla, botón, mouse o palanca).
static var _last_input_msec: int = 0

## La línea de comandos fijó la sincronización o el modo de ventana al arrancar.
var _sync_from_cli := false
var _window_from_cli := false
## Un benchmark retiene la sincronización que puso (hold_sync).
var _sync_held := false
## Tope de FPS que pone la sincronización elegida (el de VRR); 0 = ninguno.
var _sync_cap := 0
## Tasa de refresco con que se calculó el tope de la sincronización actual.
var _applied_refresh_hz := 0.0
var _poll_timer: Timer
var _calibration_log_timer: Timer


func _ready() -> void:
	_last_input_msec = Time.get_ticks_msec()
	if not is_headless():
		# Una diferencia con el proyecto al arrancar solo puede venir de la
		# línea de comandos: nada más corrió antes que los autoloads.
		_sync_from_cli = DisplayServer.window_get_vsync_mode() != int(ProjectSettings.get_setting(
				"display/window/vsync/vsync_mode", DisplayServer.VSYNC_ENABLED)) \
				or Engine.max_fps != int(ProjectSettings.get_setting("application/run/max_fps", 0))
		_window_from_cli = DisplayServer.window_get_mode() != int(ProjectSettings.get_setting(
				"display/window/size/mode", DisplayServer.WINDOW_MODE_WINDOWED))
	# Cada arena que entra recibe el tonemap que corresponde, y la ventana
	# avisa cuando el HDR se enciende o se apaga por fuera (Windows, otro monitor).
	get_tree().node_added.connect(_on_node_added)
	get_tree().root.output_max_linear_value_changed.connect(
			func(_value: float) -> void: refresh_hdr())
	_poll_timer = Timer.new()
	_poll_timer.wait_time = poll_seconds
	_poll_timer.timeout.connect(_on_poll)
	add_child(_poll_timer)
	_poll_timer.start()
	_calibration_log_timer = Timer.new()
	_calibration_log_timer.one_shot = true
	_calibration_log_timer.timeout.connect(_print_hdr_calibration)
	add_child(_calibration_log_timer)


func _input(event: InputEvent) -> void:
	if _is_player_touch(event):
		note_input()


## Aplica todo lo guardado: la ventana primero, porque el HDR y la tasa de
## refresco dependen de la pantalla donde queda.
func apply_all() -> void:
	if _window_from_cli:
		print("Graphics: window mode from the command line (mode=%d)" % DisplayServer.window_get_mode())
	else:
		apply_window_mode()
	if _sync_from_cli:
		print("Graphics: sync from the command line (vsync=%d max_fps=%d)" % [
				DisplayServer.window_get_vsync_mode(), Engine.max_fps])
	elif not _sync_held:
		apply_sync()
	apply_hdr_calibration()
	refresh_hdr()
	_print_hdr_support()


## --- Modo de ventana ----------------------------------------------------------

## El modo de ventana guardado en SaveData (el panel muestra esto).
static func window_kind() -> WindowKind:
	if not SaveData.fullscreen:
		return WindowKind.WINDOWED
	return WindowKind.EXCLUSIVE if SaveData.fullscreen_exclusive else WindowKind.BORDERLESS


## En modo feria siempre va a pantalla completa (la guardada si es una de las
## dos, si no la exclusiva), sin cambiar lo guardado.
func apply_window_mode() -> void:
	_window_from_cli = false
	if is_headless():
		return
	var mode := DisplayServer.WINDOW_MODE_WINDOWED
	if SaveData.fullscreen or GameConfig.feria_mode:
		mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN \
				if SaveData.fullscreen_exclusive or not SaveData.fullscreen \
				else DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	# Si la ventana cambió de pantalla, la revisión periódica recalcula el
	# tope y el HDR de la nueva.
	print("Graphics: window mode=%d size=%s screen=%s" % [DisplayServer.window_get_mode(),
			DisplayServer.window_get_size(), DisplayServer.screen_get_size(
					DisplayServer.window_get_current_screen())])


## --- Sincronización -----------------------------------------------------------

## Tasa de refresco de la pantalla de la ventana, en Hz.
func refresh_hz() -> float:
	if is_headless():
		return fallback_refresh_hz
	var rate := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	return rate if rate > 0.0 else fallback_refresh_hz


## El tope de FPS del modo VRR para una pantalla de `rate_hz`: cada imagen
## tarda vrr_frame_margin_ms más que un refresco.
func vrr_fps_cap(rate_hz: float) -> int:
	var frame_ms := 1000.0 / maxf(rate_hz, 1.0)
	return maxi(floori(1000.0 / (frame_ms + vrr_frame_margin_ms)), 1)


## VSync y tope de FPS de SaveData.sync_mode, con el límite de FPS de Ajustes
## (SaveData.max_fps): manda el tope más bajo. Sin ventana no hay nada que
## sincronizar y el tope queda el del proyecto (las pruebas headless).
func apply_sync() -> void:
	_sync_from_cli = false
	_sync_held = false
	if is_headless():
		return
	var rate := refresh_hz()
	_applied_refresh_hz = rate
	var vsync := DisplayServer.VSYNC_ENABLED
	_sync_cap = 0
	match SaveData.sync_mode:
		SyncMode.VRR:
			_sync_cap = vrr_fps_cap(rate)
		SyncMode.UNCAPPED:
			vsync = DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = FrameLimit.combine(_sync_cap, SaveData.max_fps)
	# Una línea por aplicación (convención de RunManager): lo que se busca en
	# la consola para saber con qué sincronización corre el juego.
	print("Graphics: sync=%s vsync=%d max_fps=%d refresh=%.2f limit=%d" % [
			SyncMode.keys()[clampi(SaveData.sync_mode, 0, SyncMode.size() - 1)].to_lower(),
			DisplayServer.window_get_vsync_mode(), Engine.max_fps, rate, SaveData.max_fps])


## Solo el límite de FPS de Ajustes, junto al tope de la sincronización: no
## toca el VSync, así que con la sincronización de la línea de comandos
## (--disable-vsync) el límite se suma a ella. Lo llama el panel al elegir
## otro límite. Sin ventana no hay nada que limitar.
func apply_fps_limit() -> void:
	if is_headless():
		return
	Engine.max_fps = FrameLimit.combine(_sync_cap, SaveData.max_fps)
	print("Graphics: max_fps=%d limit=%d sync_cap=%d vsync=%d" % [Engine.max_fps,
			SaveData.max_fps, _sync_cap, DisplayServer.window_get_vsync_mode()])


## Recalcula el tope si la ventana cambió a una pantalla con otra tasa de
## refresco. No toca nada si la sincronización viene de la línea de comandos
## o está retenida (hold_sync).
func apply_sync_if_refresh_changed() -> void:
	if _sync_from_cli or _sync_held or is_headless():
		return
	if absf(refresh_hz() - _applied_refresh_hz) > 0.5:
		apply_sync()


## Retiene el VSync y el tope de FPS que la ventana tiene ahora, hasta que el
## panel elija otra sincronización: ni apply_all() ni la revisión de la pantalla
## vuelven a poner los guardados. Para los benchmarks que apagan el VSync y
## pasan la ventana a otro monitor.
func hold_sync() -> void:
	_sync_held = true
	print("Graphics: sync held (vsync=%d max_fps=%d)" % [
			DisplayServer.window_get_vsync_mode(), Engine.max_fps])


## --- Reposo -------------------------------------------------------------------

## Segundos desde el último toque del jugador (lo leen ScreenIdleDim y el HUD).
static func idle_seconds() -> float:
	return float(Time.get_ticks_msec() - _last_input_msec) / 1000.0


## Cuenta como toque del jugador (también lo llama quien ve una tecla apretada
## sin evento, ver ScreenIdleDim).
static func note_input() -> void:
	_last_input_msec = Time.get_ticks_msec()


func _is_player_touch(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventJoypadButton or event is InputEventScreenTouch:
		return event.is_pressed()
	if event is InputEventMouseMotion:
		return (event as InputEventMouseMotion).relative.length() >= mouse_wake_pixels
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= stick_wake_deadzone
	return false


## --- HDR ----------------------------------------------------------------------

## True si la ventana principal puede sacar HDR ahora mismo: el motor lo trae
## en esta plataforma, el driver lo hace (en Windows, D3D12) y la pantalla y el
## sistema lo tienen activado. Sin ventana, nunca.
static func hdr_available() -> bool:
	if is_headless():
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_HDR_OUTPUT):
		return false
	return DisplayServer.window_is_hdr_output_supported()


## True en Windows mientras el juego no corre con Direct3D 12, el único driver
## con que Godot 4.7 saca HDR ahí (el panel lo explica en su ayuda). Sin ventana, nunca.
static func hdr_needs_d3d12() -> bool:
	return not is_headless() and OS.get_name() == "Windows" \
			and RenderingServer.get_current_rendering_driver_name() != "d3d12"


## True mientras el juego se ve en HDR (para el panel y las pruebas).
static func hdr_active() -> bool:
	return _hdr_look


## Brillo del blanco normal y del máximo HDR de SaveData (0 = Auto: lo que
## dicen Windows y la pantalla). Rige solo mientras la ventana saca HDR; con
## Auto, el blanco sigue el «brillo del contenido SDR» de Windows.
func apply_hdr_calibration() -> void:
	if is_headless() or not DisplayServer.has_feature(DisplayServer.FEATURE_HDR_OUTPUT):
		return
	DisplayServer.window_set_hdr_output_reference_luminance(
			SaveData.hdr_paper_white if SaveData.hdr_paper_white > 0.0 else -1.0)
	DisplayServer.window_set_hdr_output_max_luminance(
			SaveData.hdr_peak if SaveData.hdr_peak > 0.0 else -1.0)
	# Una línea por ajuste y no por muesca: sale cuando el brillo deja de cambiar.
	_calibration_log_timer.start(HDR_CALIBRATION_LOG_DELAY)


## Pide o deja de pedir HDR según el ajuste y la pantalla actual. Corre al
## arrancar, al cambiar el ajuste y en cada revisión de la pantalla.
func refresh_hdr() -> void:
	var root := get_tree().root
	var want := SaveData.hdr and hdr_available()
	if root.hdr_output_requested != want:
		root.hdr_output_requested = want
	_sync_hdr_look()


## La imagen de un viewport lista para guardar como PNG. Con HDR el 2D se
## dibuja en lineal y get_image() devuelve flotantes lineales, que en un PNG
## salen oscuros: aquí pasan a sRGB de 8 bits (lo que pasa del blanco SDR se
## recorta). Para las capturas de las pruebas, que con una pantalla HDR corren
## con HDR encendido.
static func viewport_image(viewport: Viewport) -> Image:
	var texture := viewport.get_texture()
	var image := texture.get_image() if texture != null else null
	if image != null and image.get_format() in [Image.FORMAT_RGBAH, Image.FORMAT_RGBAF,
			Image.FORMAT_RGBH, Image.FORMAT_RGBF]:
		image.convert(Image.FORMAT_RGBA8)
		image.linear_to_srgb()
	return image


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Una línea al arrancar con lo que hace falta saber si el HDR no prende: si la
## pantalla lo admite y con qué driver corre el juego.
static func _print_hdr_support() -> void:
	if is_headless():
		return
	var driver := RenderingServer.get_current_rendering_driver_name()
	print("Graphics: hdr_supported=%s driver=%s" % [hdr_available(), driver])
	if hdr_needs_d3d12():
		print("Graphics: HDR on Windows needs D3D12 (--rendering-driver d3d12)")


## La línea del brillo HDR en efecto, si la ventana puede sacar HDR.
func _print_hdr_calibration() -> void:
	if hdr_available():
		print("Graphics: hdr_luminance white=%.0f peak=%.0f max_linear=%.2f" % [
				DisplayServer.window_get_hdr_output_current_reference_luminance(),
				DisplayServer.window_get_hdr_output_current_max_luminance(),
				DisplayServer.window_get_output_max_linear_value()])


func _on_poll() -> void:
	refresh_hdr()
	apply_sync_if_refresh_changed()


## Lleva las arenas y las vistas al estado real de la ventana: AgX y vistas en
## HDR solo si la ventana efectivamente saca HDR.
func _sync_hdr_look() -> void:
	var root := get_tree().root
	var on := root.hdr_output_requested and not is_headless() \
			and DisplayServer.window_is_hdr_output_enabled()
	if on == _hdr_look:
		return
	_hdr_look = on
	# Una línea por cambio (convención de RunManager), para los soaks y para
	# ver en la consola si el HDR prendió.
	print("Graphics: hdr=%s max_linear=%.2f" % [on, root.get_output_max_linear_value()])
	for node: Node in root.find_children("*", "WorldEnvironment", true, false):
		_apply_hdr_tonemap(node as WorldEnvironment)
	for node: Node in get_tree().get_nodes_in_group(Settings.WORLD_VIEW_GROUP):
		(node as SubViewport).use_hdr_2d = on
	hdr_changed.emit(on)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		_apply_hdr_tonemap(node as WorldEnvironment)


## Pone el Environment de una arena en AgX (HDR) o lo devuelve a su tonemap
## original (SDR). Solo toca las arenas que dibuja la ventana: los retratos 3D
## de los menús viven en SubViewports propios que siguen en SDR.
func _apply_hdr_tonemap(world_environment: WorldEnvironment) -> void:
	var environment := world_environment.environment
	if environment == null or world_environment.get_viewport() != get_tree().root:
		return
	if _hdr_look:
		if environment.has_meta(HDR_SDR_LOOK_META) \
				or environment.tonemap_mode != Environment.TONE_MAPPER_FILMIC:
			return
		environment.set_meta(HDR_SDR_LOOK_META, [environment.tonemap_mode,
				environment.tonemap_exposure, environment.tonemap_agx_contrast,
				environment.tonemap_agx_white])
		environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		environment.tonemap_exposure *= hdr_agx_exposure_scale
		environment.tonemap_agx_contrast = hdr_agx_contrast
		environment.tonemap_agx_white = hdr_agx_white
	elif environment.has_meta(HDR_SDR_LOOK_META):
		var sdr: Array = environment.get_meta(HDR_SDR_LOOK_META)
		environment.tonemap_mode = sdr[0]
		environment.tonemap_exposure = sdr[1]
		environment.tonemap_agx_contrast = sdr[2]
		environment.tonemap_agx_white = sdr[3]
		environment.remove_meta(HDR_SDR_LOOK_META)
