class_name ControlsCard
extends PanelContainer
## Tarjeta de controles (ControlsCard.tscn): moverse, saltar, correr,
## interactuar, mapa y pausa, con los botones del control de cada jugador
## (Xbox, PlayStation, Switch o teclado; los dibuja PadGlyph). Va en el
## selector de personaje y en el menú de pausa.
##
## Con un jugador las filas van en `solo_columns` columnas de «botón + texto».
## Con varios es una tabla: una columna por jugador, con su chapa J1-J4
## arriba, porque cada uno puede tener un control distinto.
##
## Quien la usa pasa solo los dispositivos: show_devices(), show_party() (la
## partida, para la pausa) o follow_lobby() (el selector). Textos, tamaños y
## columnas son los exports de aquí; cada escena que la usa pone sus columnas.

@export_group("Textos")
## Título con un solo jugador ("" lo oculta).
@export var title_text: String = "Controles"
## Título en el selector co-op, con el jugador que está eligiendo (%d = 1-4).
@export var player_title_format: String = "Controles de J%d"
## Nombre de cada fila.
@export var move_text: String = "Moverse"
@export var jump_text: String = "Saltar"
@export var sprint_text: String = "Correr"
@export var interact_text: String = "Interactuar"
@export var map_text: String = "Mapa"
@export var pause_text: String = "Pausa"
## Línea al pie ("" la oculta): el arma dispara sola, no hay botón de ataque.
@export var footnote_text: String = "Tu arma ataca sola"

@export_group("Tamaños")
## Columnas de «botón + texto» con un solo jugador.
@export var solo_columns: int = 1
## Lado de cada ícono de botón, en píxeles.
@export var icon_size: float = 30.0
## Tamaño de letra de las filas y del pie, en píxeles.
@export var font_size: int = 18
## Tamaño de letra del título, en píxeles.
@export var title_font_size: int = 20
## Escala de las cuatro teclas de moverse en la tabla de varios jugadores,
## para que la columna del teclado no sea mucho más ancha que las de control.
@export_range(0.4, 1.0) var table_keys_scale: float = 0.62
## Ancho de un ícono de tecla (Espacio, Shift, Tab) como múltiplo de su
## alto: el dibujo de esas teclas es apaisado.
@export var key_width_scale: float = 1.7
## Separación entre columnas y entre filas, en píxeles.
@export var cell_gap: Vector2 = Vector2(16.0, 6.0)
## Aire dentro del borde de la tarjeta (horizontal, vertical), en píxeles.
@export var padding: Vector2 = Vector2(16.0, 12.0)

@export_group("Colores")
## Fondo de la tarjeta.
@export var back_color: Color = UiTheme.PANEL_BG
## Color del título.
@export var title_color: Color = UiTheme.ACCENT
## Color de las filas.
@export var text_color: Color = UiTheme.TEXT_NORMAL
## Color de la línea al pie.
@export var footnote_color: Color = UiTheme.TEXT_DIM

## Acciones del Input Map de cada fila, en orden; "move" son las cuatro de
## movimiento (la palanca izquierda o W A S D).
const ROWS: Array[StringName] = [&"move", &"jump", &"sprint", &"interact",
	&"map_overlay", &"pause_game"]
const MOVE_KEYS: Array[String] = ["move_forward", "move_left", "move_back", "move_right"]
const STICK_PATH := "joypad/l_stick"

var _devices: Array[int] = [PadGlyph.FOLLOW_LAST]
var _title_slot: int = -1
var _lobby: CoopLobby = null

@onready var _title: Label = %Title
@onready var _grid: GridContainer = %Grid
@onready var _footnote: Label = %Footnote


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel(back_color, UiTheme.INK, padding.x, padding.y))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override("font", UiTheme.display_font())
	_title.add_theme_font_size_override("font_size", title_font_size)
	_title.add_theme_color_override("font_color", title_color)
	_footnote.add_theme_font_size_override("font_size", font_size - 2)
	_footnote.add_theme_color_override("font_color", footnote_color)
	_grid.add_theme_constant_override("h_separation", int(cell_gap.x))
	_grid.add_theme_constant_override("v_separation", int(cell_gap.y))
	Input.joy_connection_changed.connect(func(_pad: int, _on: bool) -> void: _rebuild())
	PadGlyphs.changed.connect(_rebuild)
	# En solitario los íconos siguen al último dispositivo tocado.
	ControllerIcons.input_type_changed.connect(func(_type: int, _pad: int) -> void:
		if _devices.size() == 1 and _devices[0] == PadGlyph.FOLLOW_LAST:
			_rebuild())
	_rebuild()


## Un dispositivo por jugador (-1 teclado, 0+ un control, o
## PadGlyph.FOLLOW_LAST para «el de los menús»). `title_slot` >= 0 pone en el
## título qué jugador es (selector co-op).
func show_devices(devices: Array[int], title_slot: int = -1) -> void:
	_devices = devices if not devices.is_empty() else [PadGlyph.FOLLOW_LAST]
	_title_slot = title_slot
	if is_node_ready():
		_rebuild()


## Los jugadores de la partida en curso: la pausa la llama al abrirse.
func show_party() -> void:
	var devices: Array[int] = []
	for slot in maxi(Coop.player_count, 1):
		devices.append(PadGlyph.device_for_slot(slot))
	show_devices(devices)


## Sigue al selector: en solitario, los botones de los menús; en co-op, los del
## jugador que está eligiendo, y cambia con él.
func follow_lobby(lobby: CoopLobby) -> void:
	_lobby = lobby
	lobby.party_changed.connect(_on_lobby_changed)
	lobby.slots_rebuilt.connect(_on_lobby_changed)
	_on_lobby_changed()


func _on_lobby_changed() -> void:
	if _lobby == null:
		return
	if not _lobby.is_party():
		show_devices([PadGlyph.FOLLOW_LAST])
		return
	var slot := _lobby.editing_slot()
	var devices := CoopLobby.slot_devices_for(_lobby.party_size(), Input.get_connected_joypads())
	show_devices([devices[slot] if slot < devices.size() else Coop.KEYBOARD_DEVICE], slot)


func _rebuild() -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_title.text = player_title_format % (_title_slot + 1) if _title_slot >= 0 else title_text
	_title.visible = not _title.text.is_empty()
	_footnote.text = footnote_text
	_footnote.visible = not footnote_text.is_empty()
	if _devices.size() == 1:
		_grid.columns = maxi(solo_columns, 1)
		for action: StringName in ROWS:
			var cell := _icons(action, _devices[0])
			cell.add_child(_label(_row_text(action)))
			_grid.add_child(cell)
		return
	_grid.columns = _devices.size() + 1
	_grid.add_child(Control.new())
	for slot in _devices.size():
		_grid.add_child(_player_tag(slot))
	for action: StringName in ROWS:
		_grid.add_child(_label(_row_text(action)))
		for device: int in _devices:
			var cell := _icons(action, device, table_keys_scale)
			cell.alignment = BoxContainer.ALIGNMENT_CENTER
			_grid.add_child(cell)


## Los íconos de una fila para un dispositivo: un botón, o cuatro teclas para
## moverse con teclado.
func _icons(action: StringName, device: int, keys_scale: float = 1.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	var paths: Array[String] = [String(action)]
	var keyboard := _is_keyboard(device)
	var cell := Vector2(icon_size * (key_width_scale if keyboard else 1.0), icon_size)
	if action == &"move":
		paths.assign(MOVE_KEYS if keyboard else [STICK_PATH])
		cell = Vector2.ONE * icon_size * (keys_scale if keyboard else 1.0)
	for path: String in paths:
		var icon := TextureRect.new()
		icon.texture = PadGlyph.icon(path, device)
		icon.custom_minimum_size = cell
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	return row


## True si ese dispositivo se ve como teclado. El de los menús sigue la regla
## de PadGlyph: con un control conectado, control; si no, lo último tocado.
func _is_keyboard(device: int) -> bool:
	if device == PadGlyph.FOLLOW_LAST:
		if not Input.get_connected_joypads().is_empty():
			return false
		return ControllerIcons.get_last_input_type() == ControllerIcons.InputType.KEYBOARD_MOUSE
	return device == Coop.KEYBOARD_DEVICE


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", text_color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Chapa «J2» en el color del jugador, como en el HUD y el mapa.
func _player_tag(slot: int) -> Label:
	var tag := Label.new()
	tag.text = UiTheme.PLAYER_TAG % (slot + 1)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", font_size - 2)
	UiTheme.style_badge(tag, UiTheme.INK, MapDraw.player_color(slot))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return tag


func _row_text(action: StringName) -> String:
	match action:
		&"move":
			return move_text
		&"jump":
			return jump_text
		&"sprint":
			return sprint_text
		&"interact":
			return interact_text
		&"map_overlay":
			return map_text
	return pause_text
