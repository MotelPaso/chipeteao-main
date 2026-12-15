class_name SettingsDisplayRows
extends Node
## Las filas de pantalla del panel de Ajustes (nodo DisplayRows de
## SettingsPanel.tscn): modo de pantalla, sincronización, HDR automático, su
## brillo y su pico, y Cuidado OLED. Conecta cada control con la API set_* de
## Settings, los pone en lo guardado al abrir el panel y guarda sus textos. Las
## filas de brillo y pico HDR solo se ven mientras el juego se ve en HDR. El
## panel cablea el foco con screen_rows() (columna izquierda) y sync_row()
## (columna derecha, junto al límite de FPS) y les da estilo con choices(),
## toggles() y sliders().

## Cambió qué filas se ven o qué opción está elegida: el panel recablea el
## foco y su nota del límite de FPS.
signal rows_changed

@export_group("Textos")
## Valor de un deslizador de brillo HDR en su primera muesca (sigue a Windows y a la pantalla).
@export var auto_text: String = "Auto"
## Valor de un deslizador de brillo HDR (%d = nits).
@export var nits_format: String = "%d nits"

@export_group("Deslizadores HDR")
## Paso del deslizador «Brillo HDR», en nits; su primera muesca, un paso bajo el mínimo, es Auto.
@export var white_step: float = 10.0
## Paso del deslizador «Pico HDR», en nits; su primera muesca, un paso bajo el mínimo, es Auto.
@export var peak_step: float = 50.0

@export_group("Ayudas")
## Ayuda de «Ventana».
@export_multiline var windowed_tooltip: String = "El juego en una ventana con bordes."
## Ayuda de «Sin bordes».
@export_multiline var borderless_tooltip: String = "Pantalla completa compartida: cambiar de programa es instantáneo, pero Windows la dibuja como una ventana más (algo más de latencia; con NVIDIA, el G-Sync solo funciona aquí si está activado también para ventanas)."
## Ayuda de «Completa».
@export_multiline var exclusive_tooltip: String = "Pantalla completa exclusiva: la menor latencia, y el G-Sync o FreeSync funcionan siempre. Al cambiar de programa la pantalla se oscurece un instante."
## Ayuda de «VSync» (%d = Hz de la pantalla).
@export_multiline var vsync_tooltip: String = "Cada imagen espera a la pantalla (%d Hz): nunca se corta, con algo más de latencia."
## Ayuda de «VRR» (el primer %d = tope de FPS, el segundo = Hz de la pantalla).
@export_multiline var vrr_tooltip: String = "Para monitores G-Sync o FreeSync: VSync con tope de %d FPS, justo bajo los %d Hz de la pantalla, así la pantalla sigue al juego sin cortes ni latencia extra. En una pantalla sin VRR se ven tirones."
## Ayuda de «Sin VSync».
@export_multiline var uncapped_tooltip: String = "Sin VSync: la menor latencia, pero la imagen puede cortarse en franjas. El único tope de FPS es el «Límite de FPS»."
## Ayuda de «HDR automático» mientras el juego se ve en HDR.
@export_multiline var hdr_on_tooltip: String = "La pantalla tiene HDR activo y el juego lo está usando: las luces fuertes brillan más que el blanco normal."
## Ayuda de «HDR automático» cuando esta pantalla no saca HDR ahora.
@export_multiline var hdr_off_tooltip: String = "El juego usa HDR solo si la pantalla lo admite y está activado (en Windows: Configuración > Pantalla > Usar HDR). Ahora se ve como siempre."
## Ayuda de «HDR automático» en Windows cuando el juego no corre con Direct3D 12, el único driver con HDR ahí.
@export_multiline var hdr_driver_tooltip: String = "En Windows, el juego usa HDR solo si se inicia con Direct3D 12 (opción --rendering-driver d3d12) y el HDR de Windows está activado. Ahora se ve como siempre."
## Ayuda de «HDR automático» cuando el jugador lo apagó.
@export_multiline var hdr_disabled_tooltip: String = "Apagado: el juego se ve en SDR aunque la pantalla tenga HDR."
## Ayuda de «Brillo HDR».
@export_multiline var hdr_white_tooltip: String = "Brillo del blanco normal en HDR: la interfaz y los tonos medios. Auto sigue el «brillo del contenido SDR» de Windows; con menos brillo, las luces fuertes destacan más."
## Ayuda de «Pico HDR».
@export_multiline var hdr_peak_tooltip: String = "Brillo de las luces más fuertes (sol, fuego, magia). Auto usa el que informa la pantalla; súbelo solo si tu monitor llega a más en su modo HDR."
## Ayuda de «Cuidado OLED».
@export_multiline var oled_tooltip: String = "Para pantallas OLED: baja el brillo del HUD tras un rato sin tocar nada y, si sigues sin tocar nada, oscurece toda la pantalla, para que las imágenes quietas no queden marcadas."

## Un botón por DisplayOptions.WindowKind y por DisplayOptions.SyncMode, en
## ese orden, cada fila en su ButtonGroup.
@onready var _window_buttons: Array[Button] = [%WindowWindowed as Button,
		%WindowBorderless as Button, %WindowExclusive as Button]
@onready var _sync_buttons: Array[Button] = [%SyncVsync as Button,
		%SyncVrr as Button, %SyncUncapped as Button]
@onready var _hdr_check: CheckButton = %HdrCheck
@onready var _white_row: Control = %HdrWhiteRow
@onready var _white_slider: HSlider = %HdrWhiteSlider
@onready var _white_value: Label = %HdrWhiteValue
@onready var _peak_row: Control = %HdrPeakRow
@onready var _peak_slider: HSlider = %HdrPeakSlider
@onready var _peak_value: Label = %HdrPeakValue
@onready var _oled_check: CheckButton = %OledCheck


func _ready() -> void:
	# Antes de conectar: fijar el rango acota el valor y emitiría value_changed.
	_apply_ranges()
	var window_group := ButtonGroup.new()
	for index in _window_buttons.size():
		_window_buttons[index].button_group = window_group
		_window_buttons[index].toggled.connect(_on_window_toggled.bind(index))
	var sync_group := ButtonGroup.new()
	for index in _sync_buttons.size():
		_sync_buttons[index].button_group = sync_group
		_sync_buttons[index].toggled.connect(_on_sync_toggled.bind(index))
	_hdr_check.toggled.connect(_on_hdr_toggled)
	Settings.hdr_changed.connect(_on_hdr_changed)
	_white_slider.value_changed.connect(_on_white_changed)
	_peak_slider.value_changed.connect(_on_peak_changed)
	_oled_check.toggled.connect(_on_oled_toggled)
	_window_buttons[DisplayOptions.WindowKind.WINDOWED].tooltip_text = windowed_tooltip
	_window_buttons[DisplayOptions.WindowKind.BORDERLESS].tooltip_text = borderless_tooltip
	_window_buttons[DisplayOptions.WindowKind.EXCLUSIVE].tooltip_text = exclusive_tooltip
	_white_slider.tooltip_text = hdr_white_tooltip
	_peak_slider.tooltip_text = hdr_peak_tooltip
	_oled_check.tooltip_text = oled_tooltip


## Pone cada control en lo guardado sin volver a aplicar nada
## (set_*_no_signal), con las ayudas y las filas HDR al día.
func refresh() -> void:
	# En modo feria la ventana no se puede elegir: se muestra la pantalla
	# completa que corre.
	var kind := DisplayOptions.window_kind()
	if GameConfig.feria_mode and kind == DisplayOptions.WindowKind.WINDOWED:
		kind = DisplayOptions.WindowKind.EXCLUSIVE
	var windowed := _window_buttons[DisplayOptions.WindowKind.WINDOWED]
	windowed.disabled = GameConfig.feria_mode
	windowed.focus_mode = Control.FOCUS_NONE if GameConfig.feria_mode else Control.FOCUS_ALL
	for index in _window_buttons.size():
		_window_buttons[index].set_pressed_no_signal(index == kind)
	for index in _sync_buttons.size():
		_sync_buttons[index].set_pressed_no_signal(index == SaveData.sync_mode)
	_refresh_sync_tooltips()
	_hdr_check.set_pressed_no_signal(SaveData.hdr)
	_white_slider.set_value_no_signal(_slider_value(SaveData.hdr_paper_white, _white_slider))
	_peak_slider.set_value_no_signal(_slider_value(SaveData.hdr_peak, _peak_slider))
	_refresh_values()
	_oled_check.set_pressed_no_signal(SaveData.oled_care)
	_refresh_hdr_rows()


## Las filas de PANTALLA de arriba abajo, para el foco del panel (ver
## SettingsFocus): un control solo o los botones de una elección (solo los que
## se pueden enfocar). Las filas HDR ocultas no están.
func screen_rows() -> Array:
	var out: Array = [_focusable(_window_buttons), _hdr_check]
	if _white_row.visible:
		out.append(_white_slider)
	if _peak_row.visible:
		out.append(_peak_slider)
	out.append(_oled_check)
	return out


## La fila «Sincronización» (sus botones que se pueden enfocar), que va en la
## columna derecha, sobre el límite de FPS.
func sync_row() -> Array[Button]:
	return _focusable(_sync_buttons)


## Botones de elección de esta sección (el panel les da el estilo de UiTheme).
func choices() -> Array[Button]:
	var out: Array[Button] = []
	out.append_array(_window_buttons)
	out.append_array(_sync_buttons)
	return out


## Interruptores de esta sección.
func toggles() -> Array[CheckButton]:
	var out: Array[CheckButton] = [_hdr_check, _oled_check]
	return out


## Deslizadores de esta sección.
func sliders() -> Array[HSlider]:
	var out: Array[HSlider] = [_white_slider, _peak_slider]
	return out


## Los límites salen de SaveData, que también acota lo guardado; la primera
## muesca, un paso bajo el mínimo, es Auto (se guarda como 0).
func _apply_ranges() -> void:
	_white_slider.step = white_step
	_white_slider.min_value = SaveData.MIN_HDR_PAPER_WHITE - white_step
	_white_slider.max_value = SaveData.MAX_HDR_PAPER_WHITE
	_peak_slider.step = peak_step
	_peak_slider.min_value = SaveData.MIN_HDR_PEAK - peak_step
	_peak_slider.max_value = SaveData.MAX_HDR_PEAK


## Nits guardados (0 = Auto) -> valor del deslizador.
static func _slider_value(nits: float, slider: HSlider) -> float:
	return slider.min_value if nits <= 0.0 else nits


## Valor del deslizador -> nits que se guardan (0 = Auto).
static func _slider_nits(value: float, slider: HSlider) -> float:
	return 0.0 if value <= slider.min_value else value


## Los botones de `row` que se pueden enfocar, como Array[Button] (lo que pide
## SettingsFocus).
static func _focusable(row: Array[Button]) -> Array[Button]:
	var out: Array[Button] = []
	for button in row:
		if button.focus_mode != Control.FOCUS_NONE:
			out.append(button)
	return out


func _refresh_values() -> void:
	_white_value.text = _value_text(_slider_nits(_white_slider.value, _white_slider))
	_peak_value.text = _value_text(_slider_nits(_peak_slider.value, _peak_slider))


func _value_text(nits: float) -> String:
	return auto_text if nits <= 0.0 else nits_format % roundi(nits)


## La tasa y el tope cambian con la pantalla, así que se leen al abrir.
func _refresh_sync_tooltips() -> void:
	var rate := roundi(Settings.refresh_hz())
	_sync_buttons[DisplayOptions.SyncMode.VSYNC].tooltip_text = vsync_tooltip % rate
	_sync_buttons[DisplayOptions.SyncMode.VRR].tooltip_text = vrr_tooltip % [
			Settings.vrr_fps_cap(), rate]
	_sync_buttons[DisplayOptions.SyncMode.UNCAPPED].tooltip_text = uncapped_tooltip


## Ayuda del interruptor HDR y filas de calibración: se ven solo con HDR en uso.
func _refresh_hdr_rows() -> void:
	_hdr_check.tooltip_text = _hdr_tooltip()
	var calibrating := Settings.hdr_active()
	if _white_row.visible == calibrating:
		return
	# Una fila que se oculta con el foco lo suelta y el control queda sin nada
	# enfocado: el foco pasa antes al interruptor HDR, justo encima.
	if not calibrating and (_white_slider.has_focus() or _peak_slider.has_focus()):
		_hdr_check.grab_focus()
	for row: Control in [_white_row, _peak_row]:
		row.visible = calibrating
	# Una fila oculta tampoco recibe el foco.
	for slider: HSlider in sliders():
		slider.focus_mode = Control.FOCUS_ALL if calibrating else Control.FOCUS_NONE
	rows_changed.emit()


## La ayuda del interruptor HDR según el ajuste, la pantalla y el driver: en
## Windows, sin Direct3D 12 activar el HDR de Windows no basta.
func _hdr_tooltip() -> String:
	if not SaveData.hdr:
		return hdr_disabled_tooltip
	if Settings.hdr_active():
		return hdr_on_tooltip
	if DisplayOptions.hdr_needs_d3d12():
		return hdr_driver_tooltip
	return hdr_off_tooltip


func _on_window_toggled(on: bool, kind: int) -> void:
	if on:
		Settings.set_window_kind(kind)
		rows_changed.emit()


func _on_sync_toggled(on: bool, mode: int) -> void:
	if on:
		Settings.set_sync_mode(mode)
		rows_changed.emit()


func _on_hdr_toggled(on: bool) -> void:
	Settings.set_hdr(on)
	_refresh_hdr_rows()


func _on_hdr_changed(_active: bool) -> void:
	_refresh_hdr_rows()


func _on_white_changed(value: float) -> void:
	Settings.set_hdr_paper_white(_slider_nits(value, _white_slider))
	_refresh_values()


func _on_peak_changed(value: float) -> void:
	Settings.set_hdr_peak(_slider_nits(value, _peak_slider))
	_refresh_values()


func _on_oled_toggled(on: bool) -> void:
	Settings.set_oled_care(on)
