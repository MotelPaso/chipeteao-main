class_name SettingsPanel
extends Control
## La ÚNICA superficie de ajustes, instanciada en dos anfitriones: como
## subpanel del PauseMenu (bajo un árbol en pausa; funciona porque la capa de
## pausa procesa siempre) y como capa sobre el selector de personaje (botón
## Ajustes). Los sliders y los interruptores escriben a través del autoload
## Settings, que aplica en vivo y agrupa la escritura en SaveData; close()
## vacía el guardado pendiente y emite closed para que el anfitrión restaure
## su propia UI. Esc también lo cierra mientras está visible.

signal closed

## El volumen es un porcentaje 0-100 en todo el juego (SettingsApply lo pasa
## a dB); el rango de la sensibilidad es el de SaveData, que también acota el
## valor guardado.
const VOLUME_MIN := 0.0
const VOLUME_MAX := 100.0

@export_group("Textos")
## Indicación del botón de aceptar, bajo Volver.
@export var accept_hint_text: String = "Elegir"
## Indicación del botón de cancelar, bajo Volver.
@export var cancel_hint_text: String = "Volver"
## Valor junto al slider de sensibilidad (%.2f = multiplicador).
@export var sensitivity_format: String = "%.2fx"
## Valor junto a los sliders de volumen (%d = porcentaje; %% es el signo %).
@export var volume_format: String = "%d%%"

@export_group("Entrada")
## Escala desde la que crece el panel al abrirse.
@export var open_start_scale: float = 0.94
## Duración del fundido de entrada del panel, en segundos.
@export var open_fade_time: float = 0.14
## Duración del crecimiento con rebote del panel, en segundos.
@export var open_grow_time: float = 0.2

@export_group("Panel")
## Margen interior del panel, en píxeles (horizontal, vertical).
@export var panel_margin: Vector2 = Vector2(32.0, 24.0)

@export_group("Sliders")
## Color del canal (el fondo) de los sliders.
@export var slider_track_color: Color = Color(0.05, 0.06, 0.09, 0.9)
## Color del borde del canal de los sliders.
@export var slider_track_border_color: Color = Color(0.0, 0.0, 0.0, 0.6)
## Grosor del borde del canal de los sliders, en píxeles.
@export var slider_track_border_width: int = 1
## Alto que suma el canal arriba y abajo de la línea, en píxeles.
@export var slider_track_margin: float = 4.0
## Radio de las esquinas del canal y del relleno de los sliders, en píxeles.
@export var slider_corner_radius: int = 4
## Cuánto se oscurece el turquesa (UiTheme.ACCENT) en el relleno de los sliders (0-1).
@export var slider_fill_darken: float = 0.15
## Grosor de la marca clara en el borde de avance del relleno, en píxeles.
@export var slider_fill_edge_width: int = 2
## Cuánto se aclara el turquesa en esa marca (0-1).
@export var slider_fill_edge_lighten: float = 0.3
## Cuánto se aclara el agarrador con el mouse encima (0-1).
@export var slider_grabber_hover_lighten: float = 0.25
## Ayuda de Calidad, Equilibrado y Rendimiento: con ellos la escala del 3D la
## fija el reescalado, y la calidad gráfica solo cambia las sombras del sol.
## El ancho máximo de la ayuda está en cada botón (WrappedTooltipButton).
@export_multiline var upscale_temporal_tooltip: String = "Dibuja el 3D a menor resolución y lo reconstruye con FSR 2 (MetalFX en Mac). Así, la calidad gráfica solo cambia las sombras."
## Ayuda de esas tres opciones cuando el juego no corre con Forward+.
@export_multiline var upscale_unavailable_tooltip: String = "No disponible: el reescalado temporal necesita el renderizador Forward+."
## Ayuda de «HDR automático» mientras el juego se ve en HDR.
@export_multiline var hdr_on_tooltip: String = "La pantalla tiene HDR activo y el juego lo está usando: las luces fuertes brillan más que el blanco normal."
## Ayuda de «HDR automático» cuando esta pantalla no saca HDR ahora.
@export_multiline var hdr_off_tooltip: String = "El juego usa HDR solo si la pantalla lo admite y está activado (en Windows: Configuración > Pantalla > Usar HDR, con D3D12). Ahora se ve como siempre."
## Ayuda de «HDR automático» cuando el jugador lo apagó.
@export_multiline var hdr_disabled_tooltip: String = "Apagado: el juego se ve en SDR aunque la pantalla tenga HDR."

@onready var _panel: PanelContainer = %Panel
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _ambient_slider: HSlider = %AmbientSlider
@onready var _music_slider: HSlider = %MusicSlider
@onready var _sensitivity_slider: HSlider = %SensitivitySlider
@onready var _sensitivity_value: Label = %SensitivityValue
@onready var _sfx_value: Label = %SfxValue
@onready var _ambient_value: Label = %AmbientValue
@onready var _music_value: Label = %MusicValue
@onready var _fullscreen_check: CheckButton = %FullscreenCheck
@onready var _hdr_check: CheckButton = %HdrCheck
@onready var _fps_check: CheckButton = %FpsCheck
@onready var _ground_check: CheckButton = %GroundCheck
## Preset gráfico: un botón por índice de SaveData.graphics_quality (Alta,
## Media, Baja, en ese orden), en un ButtonGroup. No es un OptionButton: el
## panel no tiene ningún popup, y una lista desplegable sería una superficie
## más que estilizar y recorrer con control.
@onready var _quality_buttons: Array[Button] = [%QualityHigh as Button,
		%QualityMedium as Button, %QualityLow as Button]
## Reescalado: un botón por índice de SaveData.upscaler (Auto, y Calidad,
## Equilibrado, Rendimiento con FSR 2 o MetalFX), en su propio ButtonGroup.
@onready var _upscale_buttons: Array[Button] = [%UpscaleAuto as Button,
		%UpscaleQuality as Button, %UpscaleBalanced as Button,
		%UpscalePerformance as Button]
@onready var _back_button: Button = %BackButton
@onready var _dim: ColorRect = $Dim
@onready var _title_label: Label = %TitleLabel

var _open_tween: Tween = null
var _close_tween: Tween = null


func _ready() -> void:
	visible = false
	_apply_styles()
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_ambient_slider.value_changed.connect(_on_ambient_changed)
	_music_slider.value_changed.connect(_on_music_changed)
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_hdr_check.toggled.connect(_on_hdr_toggled)
	Settings.hdr_changed.connect(_on_hdr_changed)
	_fps_check.toggled.connect(_on_fps_toggled)
	_ground_check.toggled.connect(_on_ground_toggled)
	var quality_group := ButtonGroup.new()
	for index in _quality_buttons.size():
		var button := _quality_buttons[index]
		button.button_group = quality_group
		button.toggled.connect(_on_quality_toggled.bind(index))
	var upscale_group := ButtonGroup.new()
	for index in _upscale_buttons.size():
		var button := _upscale_buttons[index]
		button.button_group = upscale_group
		button.toggled.connect(_on_upscale_toggled.bind(index))
	_back_button.pressed.connect(close)
	_link_focus()
	# Indicaciones de botones bajo Volver; siguen al último dispositivo usado.
	_back_button.get_parent().add_child(InputHints.build([
			["ui_accept", accept_hint_text], ["ui_cancel", cancel_hint_text]]))


func _unhandled_input(event: InputEvent) -> void:
	if visible and not _is_closing() and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Entrada del anfitrión: sincroniza cada control con lo guardado y aparece
## con un pop rápido (interrumpible; close fija el estado final).
func open() -> void:
	_refresh_controls()
	_finish_close()
	visible = true
	_back_button.grab_focus()
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_dim.modulate.a = 1.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * open_start_scale
	_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel()
	_open_tween.set_ignore_time_scale(true)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, open_fade_time)
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, open_grow_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Guarda y avisa en el acto; el panel sale con un ease-out corto
## (UiRoles.modal_out) y se oculta al terminar.
func close() -> void:
	if not visible or _is_closing():
		return
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_close_tween = UiRoles.modal_out(_dim, _panel, _finish_close)
	Settings.flush_save()
	closed.emit()


func _finish_close() -> void:
	if _close_tween != null and _close_tween.is_valid():
		_close_tween.kill()
	_close_tween = null
	visible = false
	_dim.modulate.a = 1.0
	_panel.scale = Vector2.ONE
	_panel.modulate.a = 1.0


func _is_closing() -> bool:
	return _close_tween != null and _close_tween.is_valid()


## set_value_no_signal para que refrescar nunca vuelva a aplicar (ni a
## guardar). La etiqueta lee el slider, no SaveData: Range ajusta lo asignado
## a su paso, y la etiqueta debe decir lo mismo que muestra el agarrador.
func _refresh_controls() -> void:
	_sfx_slider.set_value_no_signal(SaveData.sfx_volume)
	_ambient_slider.set_value_no_signal(SaveData.ambient_volume)
	_music_slider.set_value_no_signal(SaveData.music_volume)
	_sensitivity_slider.set_value_no_signal(SaveData.mouse_sensitivity)
	_fullscreen_check.set_pressed_no_signal(SaveData.fullscreen or GameConfig.feria_mode)
	# En modo feria la pantalla completa no se puede apagar.
	_fullscreen_check.disabled = GameConfig.feria_mode
	_fps_check.set_pressed_no_signal(SaveData.show_fps)
	_ground_check.set_pressed_no_signal(SaveData.show_ground_cover)
	_hdr_check.set_pressed_no_signal(SaveData.hdr)
	_refresh_hdr_tooltip()
	for index in _quality_buttons.size():
		_quality_buttons[index].set_pressed_no_signal(index == SaveData.graphics_quality)
	# Sin Forward+ las opciones temporales no hacen nada (el juego queda en
	# Auto): se ven apagadas y el panel muestra Auto, que es lo que corre.
	var temporal_ok := Settings.temporal_upscaler_available()
	var shown_upscaler := SaveData.upscaler if temporal_ok else 0
	for index in _upscale_buttons.size():
		var button := _upscale_buttons[index]
		if index > 0:
			button.disabled = not temporal_ok
			# Apagado tampoco recibe el foco: izquierda/derecha desde Auto no
			# debe caer en una opción que no hace nada.
			button.focus_mode = Control.FOCUS_ALL if temporal_ok else Control.FOCUS_NONE
			button.tooltip_text = upscale_temporal_tooltip if temporal_ok \
					else upscale_unavailable_tooltip
		button.set_pressed_no_signal(index == shown_upscaler)
	if not temporal_ok:
		var auto := _upscale_buttons[0]
		auto.focus_neighbor_left = NodePath(".")
		auto.focus_neighbor_right = NodePath(".")
	_refresh_sensitivity_label(_sensitivity_slider.value)
	_refresh_volume_labels()
	_aim_at_chosen_buttons()


## Navegación con control y teclado, cableada a mano. Con la búsqueda
## automática de Godot, ui_up desde Volver salta a las cartas del selector
## que quedan DETRÁS de este panel (son enfocables y, medidas borde a borde,
## quedan más cerca que las filas de arriba). Cada fila nombra a sus vecinos
## y la columna da la vuelta, así que el foco nunca sale del panel:
##   Efectos ↕ Ambiente ↕ Música ↕ Sensibilidad ↕ Pantalla completa ↕ HDR
##   ↕ FPS ↕ Pasto y piedras ↕ Calidad (Alta ↔ Media ↔ Baja)
##   ↕ Reescalado (Auto ↔ Calidad ↔ Equilibrado ↔ Rendimiento) ↕ Volver
##   ↕ (de vuelta a Efectos)
## Izquierda/derecha sobre un slider mueve su valor (lo hace HSlider); sobre
## un control simple no va a ningún lado en vez de salir del panel.
func _link_focus() -> void:
	var column: Array[Control] = [_sfx_slider, _ambient_slider, _music_slider,
			_sensitivity_slider, _fullscreen_check, _hdr_check, _fps_check, _ground_check,
			_quality_buttons[0], _upscale_buttons[0], _back_button]
	MenuFocus.link_loop(column, true)
	for here in column:
		MenuFocus.wire(here, SIDE_LEFT, here)
		MenuFocus.wire(here, SIDE_RIGHT, here)
	_link_button_row(_quality_buttons, _ground_check, _upscale_buttons[0])
	_link_button_row(_upscale_buttons, _quality_buttons[0], _back_button)
	_aim_at_chosen_buttons()


static func _link_button_row(row: Array[Button], above: Control, below: Control) -> void:
	for i in row.size():
		var button := row[i]
		MenuFocus.wire(button, SIDE_TOP, above)
		MenuFocus.wire(button, SIDE_BOTTOM, below)
		MenuFocus.wire(button, SIDE_LEFT, row[maxi(i - 1, 0)])
		MenuFocus.wire(button, SIDE_RIGHT, row[mini(i + 1, row.size() - 1)])


## Entrar a una fila de botones desde arriba o abajo cae en la opción que
## está ENCENDIDA, no siempre en la primera.
func _aim_at_chosen_buttons() -> void:
	var quality := _chosen(_quality_buttons)
	var upscale := _chosen(_upscale_buttons)
	MenuFocus.wire(_ground_check, SIDE_BOTTOM, quality)
	for button in _upscale_buttons:
		MenuFocus.wire(button, SIDE_TOP, quality)
	for button in _quality_buttons:
		MenuFocus.wire(button, SIDE_BOTTOM, upscale)
	MenuFocus.wire(_back_button, SIDE_TOP, upscale)


static func _chosen(row: Array[Button]) -> Button:
	for button in row:
		if button.button_pressed:
			return button
	return row[0]


func _refresh_sensitivity_label(value: float) -> void:
	_sensitivity_value.text = sensitivity_format % value


func _on_sfx_changed(value: float) -> void:
	Settings.set_sfx_volume(value)
	_refresh_volume_labels()


func _on_ambient_changed(value: float) -> void:
	Settings.set_ambient_volume(value)
	_refresh_volume_labels()


func _on_music_changed(value: float) -> void:
	Settings.set_music_volume(value)
	_refresh_volume_labels()


## Los volúmenes se leen como porcentaje junto a su slider, igual que el
## multiplicador de sensibilidad: las cuatro filas terminan en un número.
func _refresh_volume_labels() -> void:
	_sfx_value.text = volume_format % roundi(_sfx_slider.value)
	_ambient_value.text = volume_format % roundi(_ambient_slider.value)
	_music_value.text = volume_format % roundi(_music_slider.value)


func _on_sensitivity_changed(value: float) -> void:
	Settings.set_mouse_sensitivity(value)
	_refresh_sensitivity_label(value)


func _on_fullscreen_toggled(on: bool) -> void:
	Settings.set_fullscreen(on)


func _on_hdr_toggled(on: bool) -> void:
	Settings.set_hdr(on)
	_refresh_hdr_tooltip()


func _on_hdr_changed(_active: bool) -> void:
	_refresh_hdr_tooltip()


func _refresh_hdr_tooltip() -> void:
	if not SaveData.hdr:
		_hdr_check.tooltip_text = hdr_disabled_tooltip
	elif Settings.hdr_active():
		_hdr_check.tooltip_text = hdr_on_tooltip
	else:
		_hdr_check.tooltip_text = hdr_off_tooltip


func _on_fps_toggled(on: bool) -> void:
	Settings.set_show_fps(on)


func _on_ground_toggled(on: bool) -> void:
	Settings.set_show_ground_cover(on)


## Un ButtonGroup también APAGA la opción anterior; solo el botón que se
## encendió trae una decisión.
func _on_quality_toggled(on: bool, index: int) -> void:
	if on:
		Settings.set_graphics_quality(index)
		_aim_at_chosen_buttons()


func _on_upscale_toggled(on: bool, index: int) -> void:
	if on:
		Settings.set_upscaler(index)
		_aim_at_chosen_buttons()


## Los límites de los sliders salen del código que acota los valores
## guardados, no de la escena: dos copias de 0.3-2.0 se separan el día que
## una cambia.
func _apply_ranges() -> void:
	for slider: HSlider in [_sfx_slider, _ambient_slider, _music_slider]:
		slider.min_value = VOLUME_MIN
		slider.max_value = VOLUME_MAX
	_sensitivity_slider.min_value = SaveData.MIN_MOUSE_SENSITIVITY
	_sensitivity_slider.max_value = SaveData.MAX_MOUSE_SENSITIVITY


## Sistema de diseño UiTheme: panel compartido, sliders con canal lleno y
## agarrador redondo, interruptores de píldora, botones de calidad con estado
## seleccionado y botón Volver. El título, las etiquetas y los encabezados de sección (SONIDO /
## CONTROLES / PANTALLA) tienen su aspecto en la escena.
func _apply_styles() -> void:
	_apply_ranges()
	_panel.add_theme_stylebox_override("panel",
			UiTheme.panel(UiTheme.PANEL_BG, UiTheme.BORDER_DIM, panel_margin.x, panel_margin.y))
	var grabber := UiTheme.grabber_icon(UiTheme.ACCENT)
	var grabber_hi := UiTheme.grabber_icon(
			UiTheme.ACCENT.lightened(slider_grabber_hover_lighten))
	for slider: HSlider in [_sfx_slider, _ambient_slider, _music_slider,
			_sensitivity_slider]:
		var track := UiTheme.flat(slider_track_color, slider_corner_radius)
		track.set_border_width_all(slider_track_border_width)
		track.border_color = slider_track_border_color
		track.content_margin_top = slider_track_margin
		track.content_margin_bottom = slider_track_margin
		slider.add_theme_stylebox_override("slider", track)
		var fill := UiTheme.flat(UiTheme.ACCENT.darkened(slider_fill_darken),
				slider_corner_radius)
		fill.border_width_right = slider_fill_edge_width
		fill.border_color = UiTheme.ACCENT.lightened(slider_fill_edge_lighten)
		slider.add_theme_stylebox_override("grabber_area", fill)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill)
		slider.add_theme_icon_override("grabber", grabber)
		slider.add_theme_icon_override("grabber_highlight", grabber_hi)
		slider.add_theme_icon_override("grabber_disabled", grabber)
		# El foco de una fila lo dibuja la banda de FocusRows (nodo VBox).
		slider.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for check: CheckButton in [_fullscreen_check, _hdr_check, _fps_check, _ground_check]:
		UiTheme.style_toggle(check)
		check.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Los presets elegidos usan el estado seleccionado de UiTheme
	# (amarillo con tinta); el foco sigue siendo el anillo.
	for button: Button in _quality_buttons + _upscale_buttons:
		UiTheme.style_choice(button)
	UiRoles.style_title(_title_label)
	UiRoles.secondary(_back_button)
