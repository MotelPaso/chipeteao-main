class_name AttractScreen
extends Control
## Pantalla de espera del menú principal (AttractScreen.tscn, hija de
## MainMenu.tscn): tras `idle_seconds` sin que nadie toque nada, el menú se
## aparta, el mapa 3D del fondo queda a la vista y pasan los raiders uno por
## uno con «Presiona cualquier botón». Cualquier tecla, botón, clic o
## movimiento de palanca la cierra, y esa entrada no llega al menú (no elige
## la tarjeta con foco). Pensada para la feria: el juego se muestra solo
## mientras nadie juega. Sin sonido.
##
## main_menu.gd le pasa con watch() lo que debe apartar, el fondo que aclara
## y el estudio de fotos; su aspecto y sus tiempos son los exports de aquí.

@export_group("Espera")
## Segundos sin tocar nada en el menú antes de que aparezca (0 = nunca).
@export var idle_seconds: float = 60.0
## Segundos tras cerrarla en que se ignoran las pulsaciones, para que la que
## la cerró no siga de largo al menú.
@export var close_grace: float = 0.3
## Distancia (píxeles) que el mouse debe moverse para contar como actividad.
@export var mouse_wake_pixels: float = 6.0
## Inclinación de palanca (0-1) que cuenta como actividad.
@export_range(0.1, 1.0) var stick_wake: float = 0.5

@export_group("Desfile")
## Segundos que se queda cada raider antes de dar paso al siguiente.
@export var parade_seconds: float = 2.8
## Solo pasan los raiders ya desbloqueados en este guardado.
@export var parade_only_unlocked: bool = false
## Inclinación (grados) de la tarjeta del raider; alterna de lado en cada uno.
@export var card_tilt: float = 3.0
## Escala desde la que entra cada tarjeta (crece hasta 1).
@export var card_start_scale: float = 0.95
## Duración de la entrada de cada tarjeta, en segundos.
@export var card_in_time: float = 0.35
## Duración de la salida de cada tarjeta, en segundos.
@export var card_out_time: float = 0.18

@export_group("Fundidos")
## Duración de la aparición de la pantalla, en segundos.
@export var fade_in_time: float = 0.5
## Duración del cierre al tocar algo, en segundos (corto: responde al toque).
@export var fade_out_time: float = 0.15
## Opacidad del velo oscuro del menú mientras se ve la pantalla de espera:
## más bajo deja ver más el mapa.
@export_range(0.0, 1.0) var backdrop_alpha: float = 0.45

@export_group("Aviso")
## Opacidad más baja del latido de «Presiona cualquier botón».
@export_range(0.0, 1.0) var prompt_low_alpha: float = 0.55
## Duración de medio latido, en segundos.
@export var prompt_pulse_time: float = 0.9

## Escondida, apareciendo, a la vista o cerrándose.
enum State { HIDDEN, SHOWING, SHOWN }

var _state: State = State.HIDDEN
var _idle: float = 0.0
var _grace: float = 0.0
var _parade_left: float = 0.0
var _parade_index: int = -1
var _tilt_sign: float = 1.0
var _hidden_nodes: Array[CanvasItem] = []
var _backdrop: CanvasItem = null
var _studio: PortraitStudio = null
var _rows: Array[Dictionary] = []
var _fade: Tween = null
var _pulse: Tween = null
var _card_tween: Tween = null

@onready var _card: PanelContainer = %ParadeCard
@onready var _photo: TextureRect = %ParadePhoto
@onready var _name: Label = %ParadeName
@onready var _prompt: Control = %Prompt


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PAPER, UiTheme.INK, 12.0, 12.0))
	var pill := UiTheme.badge_box(UiTheme.PANEL_BG)
	pill.content_margin_left = 22.0
	pill.content_margin_right = 22.0
	pill.content_margin_top = 6.0
	pill.content_margin_bottom = 8.0
	_prompt.add_theme_stylebox_override("panel", pill)
	_card.resized.connect(func() -> void: _card.pivot_offset = _card.size * 0.5)


func _process(delta: float) -> void:
	if _grace > 0.0:
		_grace -= delta
	if _state == State.HIDDEN:
		if idle_seconds > 0.0 and _owner_visible():
			_idle += delta
			if _idle >= idle_seconds:
				_open()
		return
	_parade_left -= delta
	if _parade_left <= 0.0:
		_next_raider()


func _input(event: InputEvent) -> void:
	if not _is_activity(event):
		return
	_idle = 0.0
	if _state != State.HIDDEN:
		_close()
		get_viewport().set_input_as_handled()
	elif _grace > 0.0 and event.is_pressed():
		get_viewport().set_input_as_handled()


## Lo que la pantalla aparta al aparecer (`apart`), el velo del fondo que
## aclara (`backdrop`) y el estudio que saca las fotos de los raiders.
func watch(apart: Array[CanvasItem], backdrop: CanvasItem, studio: PortraitStudio) -> void:
	_hidden_nodes = apart
	_backdrop = backdrop
	_studio = studio


func is_showing() -> bool:
	return _state != State.HIDDEN


## Abre la pantalla ya (lo usa también la sonda de capturas).
func open_now() -> void:
	if _state == State.HIDDEN:
		_open()


func _owner_visible() -> bool:
	var parent := get_parent() as CanvasItem
	return parent == null or parent.is_visible_in_tree()


## Tecla, botón o clic apretado, palanca inclinada o mouse movido de verdad.
func _is_activity(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		return event.is_pressed()
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= stick_wake
	if event is InputEventMouseMotion:
		return (event as InputEventMouseMotion).relative.length() >= mouse_wake_pixels
	return false


func _open() -> void:
	_state = State.SHOWING
	_rows = _parade_rows()
	_card.modulate.a = 0.0
	_parade_index = -1
	_parade_left = 0.0
	visible = true
	_kill(_fade)
	_fade = create_tween().set_parallel()
	_fade.tween_property(self, "modulate:a", 1.0, fade_in_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for node: CanvasItem in _hidden_nodes:
		_fade.tween_property(node, "modulate:a", 0.0, fade_in_time)
	if _backdrop != null:
		_fade.tween_property(_backdrop, "modulate:a", backdrop_alpha, fade_in_time)
	_fade.chain().tween_callback(func() -> void: _state = State.SHOWN)
	_start_pulse()
	print("Attract screen: opened after %.0fs idle" % _idle)


func _close() -> void:
	_state = State.HIDDEN
	_idle = 0.0
	_grace = close_grace
	_kill(_fade)
	_kill(_pulse)
	_kill(_card_tween)
	_fade = create_tween().set_parallel()
	_fade.tween_property(self, "modulate:a", 0.0, fade_out_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for node: CanvasItem in _hidden_nodes:
		_fade.tween_property(node, "modulate:a", 1.0, fade_out_time)
	if _backdrop != null:
		_fade.tween_property(_backdrop, "modulate:a", 1.0, fade_out_time)
	_fade.chain().tween_callback(func() -> void: visible = false)


## Las filas del catálogo que pasan: con modelo que existe (y desbloqueadas,
## si así se pide). Sin ninguna, la tarjeta queda oculta.
func _parade_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in CharacterCatalog.CHARACTER_LIBRARY:
		var model := String(row.get("model_scene", ""))
		if model.is_empty() or not ResourceLoader.exists(model, "PackedScene"):
			continue
		if parade_only_unlocked and not SaveData.is_unlocked(String(row.id)):
			continue
		rows.append(row)
	_card.visible = not rows.is_empty()
	return rows


## Saca la tarjeta actual y entra la del raider siguiente.
func _next_raider() -> void:
	_parade_left = parade_seconds
	if _rows.is_empty():
		return
	_parade_index = (_parade_index + 1) % _rows.size()
	var row := _rows[_parade_index]
	_kill(_card_tween)
	_card_tween = create_tween()
	# Sale la anterior (rápido), cambia el raider y entra la nueva creciendo.
	if _card.modulate.a > 0.0:
		_card_tween.tween_property(_card, "modulate:a", 0.0, card_out_time) \
				.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_card_tween.tween_callback(_show_row.bind(row))
	_card_tween.tween_property(_card, "modulate:a", 1.0, card_in_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_card_tween.parallel().tween_property(_card, "scale", Vector2.ONE, card_in_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _show_row(row: Dictionary) -> void:
	_name.text = String(row.display_name)
	_tilt_sign = -_tilt_sign
	_card.rotation_degrees = card_tilt * _tilt_sign
	_card.scale = Vector2.ONE * card_start_scale
	_card.modulate.a = 0.0
	if _studio == null:
		_photo.texture = null
		return
	var pixels := PhotoTake.pixel_size(_photo)
	var id := String(row.id)
	var face := _studio.cached(id, pixels)
	_photo.texture = face
	if face == null:
		_studio.request(row, pixels, func(done_id: String, photo: Texture2D) -> void:
			if _state != State.HIDDEN and _name.text == String(row.display_name) \
					and done_id == id:
				_photo.texture = photo)


func _start_pulse() -> void:
	_kill(_pulse)
	_prompt.modulate.a = 1.0
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_prompt, "modulate:a", prompt_low_alpha, prompt_pulse_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse.tween_property(_prompt, "modulate:a", 1.0, prompt_pulse_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
