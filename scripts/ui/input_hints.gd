class_name InputHints
extends HBoxContainer
## Indicaciones de botones de los menús ("✕ Elegir  ○ Volver"), dibujadas con
## el addon Controller Icons (addons/controller_icons, MIT; arte CC0 de Xelu).
##
## Cada ícono es un ControllerIconTexture cuya ruta es una ACCIÓN de entrada,
## no un botón: muestra la tecla o el botón del control asignado a esa acción
## en el Input Map, así que reasignarla allí corrige todas las indicaciones.
## Con un mando conectado la fila muestra siempre sus glifos (Xbox /
## PlayStation / Switch, según el nombre del mando), aunque alguien toque el
## teclado o mueva el mouse; sin mando muestra el teclado. Conectar o
## desconectar un mando cambia los glifos al vuelo.
##
## Uso: add_child(InputHints.build([["ui_accept", "Elegir"],
##        ["ui_cancel", "Volver"]]))
## Una indicación con varios íconos (L1 y R1 para la misma palabra) lleva una
## lista de acciones: [["ui_tab_prev", "ui_tab_next"], "Categoría"].
## Se crea con build() y nunca va en una escena: edita los valores aquí.

## Lado del ícono (píxeles) y tamaño de fuente de su texto.
const ICON_SIZE := 32.0
const TEXT_SIZE := 16
## Espacio (píxeles) entre un ícono y su palabra, y entre dos indicaciones.
const ICON_GAP := 6
const HINT_GAP := 22
## Color del texto y grosor (píxeles) de su contorno de tinta: las indicaciones
## caen sobre el fondo 3D de la partida y de los menús.
const TEXT_COLOR := UiTheme.TEXT_NORMAL
const TEXT_OUTLINE := 4


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_apply_device()


## Una fila centrada de indicaciones que nunca toma el mouse ni el foco.
## `hints` es una lista de pares [acción o lista de acciones, texto].
static func build(hints: Array) -> InputHints:
	var row := InputHints.new()
	row.name = "InputHints"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", HINT_GAP)
	for hint: Array in hints:
		var actions: Array = hint[0] if hint[0] is Array else [hint[0]]
		row.add_child(_prompt(actions, String(hint[1])))
	return row


static func _prompt(actions: Array, text: String) -> HBoxContainer:
	var prompt := HBoxContainer.new()
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_constant_override("separation", ICON_GAP)
	for action: Variant in actions:
		prompt.add_child(_icon(String(action)))
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", TEXT_SIZE)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", UiTheme.INK)
	label.add_theme_constant_override("outline_size", TEXT_OUTLINE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_child(label)
	return prompt


static func _icon(action: String) -> TextureRect:
	var icon := TextureRect.new()
	# El servidor de pantalla headless (tools/verificar.sh corre todos los
	# harness con --headless) no traduce una tecla física a keycode, y el
	# addon registra un ERROR por cada glifo de teclado que resuelve allí; la
	# puerta lo cuenta como falla. Headless no se dibuja nada, así que el
	# ícono guarda su espacio y queda sin textura.
	if DisplayServer.get_name() != "headless":
		var texture := ControllerIconTexture.new()
		texture.path = action
		icon.texture = texture
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_apply_device()


## Con algún mando conectado fuerza los glifos de mando; sin mando deja que el
## addon muestre el teclado.
func _apply_device() -> void:
	var force := ControllerIconTexture.ForceType.NONE
	if not Input.get_connected_joypads().is_empty():
		force = ControllerIconTexture.ForceType.CONTROLLER
	for node: Node in find_children("*", "TextureRect", true, false):
		var texture := (node as TextureRect).texture as ControllerIconTexture
		if texture != null and texture.force_type != force:
			texture.force_type = force


## Fija la fila en la esquina inferior izquierda de un Control de pantalla
## completa; `margin` en píxeles.
func pin_bottom_left(margin: Vector2 = Vector2(24.0, 8.0)) -> void:
	alignment = BoxContainer.ALIGNMENT_BEGIN
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = margin.x
	offset_right = margin.x
	offset_top = -margin.y - ICON_SIZE
	offset_bottom = -margin.y
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_BEGIN
