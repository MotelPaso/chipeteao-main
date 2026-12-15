class_name QuestTabs
extends HBoxContainer
## Pestañas del Registro de misiones (%Tabs en QuestLog.tscn): una ficha
## sticker por categoría (Para reclamar, Bajas, Jefes…). Todas muestran su
## icono y, debajo, su nombre; la elegida va en amarillo. Una medalla en la
## esquina cuenta las misiones listas para reclamar de esa categoría.
## Con el control: izquierda/derecha recorren las fichas y elegir es mover el
## foco; L1/R1 los maneja el registro con step(). Quien la usa le pasa las
## filas (set_tabs) y escucha tab_chosen; el aspecto vive aquí.

## El jugador eligió otra categoría (con el foco, el mouse o step()).
signal tab_chosen(tab_id: String)

@export_group("Fichas")
## Fondo de una ficha sin elegir.
@export var chip_color: Color = UiTheme.CARD_BG
## Fondo de una ficha sin elegir bajo el mouse.
@export var chip_hover_color: Color = UiTheme.CARD_BG_HOVER
## Fondo de la ficha elegida.
@export var selected_color: Color = UiTheme.ACCENT
## Contorno de las fichas.
@export var border_color: Color = UiTheme.INK
## Grosor del contorno, en píxeles.
@export var border_width: int = UiTheme.BUTTON_BORDER_WIDTH
## Radio de las esquinas, en píxeles (el de los botones).
@export var corner_radius: int = UiTheme.BUTTON_RADIUS
## Sombra dura bajo cada ficha (desplazamiento en píxeles).
@export var shadow_offset: Vector2 = Vector2(0.0, 4.0)
## Margen interno de una ficha, en píxeles (lados, arriba/abajo).
@export var chip_padding: Vector2 = Vector2(12.0, 6.0)
## Lado del icono de cada ficha, en píxeles.
@export var icon_size: int = 36
## Alto mínimo de una ficha, en píxeles.
@export var chip_height: float = 54.0
## Ancho mínimo de una ficha, en píxeles (las de nombre corto).
@export var chip_min_width: float = 64.0
## Tamaño del nombre bajo el icono, en píxeles (14 = 21 px a 1080p).
@export var title_font_size: int = 14
## Color del nombre de la ficha elegida (va sobre el amarillo).
@export var title_color: Color = UiTheme.INK
## Color del nombre de las demás fichas (van sobre el fondo oscuro).
@export var idle_title_color: Color = UiTheme.TEXT_NORMAL

@export_group("Medalla")
## Fondo de la medalla con las misiones por reclamar (verde: completadas).
@export var badge_color: Color = UiTheme.ACCENT_MINT
## Tamaño del número de la medalla, en píxeles.
@export var badge_font_size: int = 16
## Lado de la medalla, en píxeles.
@export var badge_size: float = 26.0

var _ids: Array[String] = []
var _selected: String = ""
var _chips: Dictionary[String, Button] = {}
var _titles: Dictionary[String, String] = {}


## Arma las fichas con `rows` ({id, title, icon: Texture2D, badge: int}), en
## orden. Reusa las fichas si las categorías no cambiaron, así el foco no se
## pierde al reclamar.
func set_tabs(rows: Array[Dictionary]) -> void:
	var ids: Array[String] = []
	for row: Dictionary in rows:
		ids.append(String(row.id))
	if ids != _ids:
		_rebuild(rows, ids)
	for row: Dictionary in rows:
		_titles[String(row.id)] = String(row.title)
		_set_badge(_chips[String(row.id)], int(row.get("badge", 0)))
	if not _ids.has(_selected) and not _ids.is_empty():
		_selected = _ids[0]
	_restyle()


## Marca `tab_id` como elegida sin avisar (la usa el registro al abrir).
func select(tab_id: String) -> void:
	if _ids.has(tab_id):
		_selected = tab_id
		_restyle()


## Id de la categoría elegida.
func selected_id() -> String:
	return _selected


## Ficha de la categoría elegida, o null si no hay fichas.
func selected_button() -> Button:
	return _chips.get(_selected, null)


## True si `control` es una de las fichas.
func owns(control: Control) -> bool:
	return control is Button and _chips.values().has(control)


## Pasa a la categoría de al lado (`direction` = -1 o 1, da la vuelta), avisa
## con tab_chosen y devuelve su id.
func step(direction: int) -> String:
	if _ids.is_empty():
		return ""
	var index := (maxi(_ids.find(_selected), 0) + direction + _ids.size()) % _ids.size()
	_choose(_ids[index])
	return _selected


## Cablea arriba y abajo de todas las fichas: abajo va a `below`, arriba a
## `above` (cualquiera puede ser null).
func link_vertical(above: Control, below: Control) -> void:
	for chip: Button in _chips.values():
		chip.focus_neighbor_top = chip.get_path_to(above) if above != null else NodePath()
		chip.focus_neighbor_bottom = chip.get_path_to(below) if below != null else NodePath()


func _rebuild(rows: Array[Dictionary], ids: Array[String]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_chips.clear()
	_ids = ids
	for row: Dictionary in rows:
		var chip := _make_chip(row)
		add_child(chip)
		_chips[String(row.id)] = chip
	# Izquierda/derecha dan la vuelta dentro de la fila.
	for i in _ids.size():
		var chip := _chips[_ids[i]]
		MenuFocus.wire(chip, SIDE_LEFT, _chips[_ids[(i - 1 + _ids.size()) % _ids.size()]])
		MenuFocus.wire(chip, SIDE_RIGHT, _chips[_ids[(i + 1) % _ids.size()]])


func _make_chip(row: Dictionary) -> Button:
	var chip := Button.new()
	chip.name = "Tab_%s" % String(row.id)
	chip.icon = row.get("icon", null) as Texture2D
	chip.expand_icon = false
	# El icono arriba y el nombre debajo: así entran todos los nombres en la fila.
	chip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	chip.text = String(row.title)
	chip.custom_minimum_size = Vector2(chip_min_width, chip_height)
	chip.add_theme_constant_override("icon_max_width", icon_size)
	chip.add_theme_constant_override("h_separation", 2)
	chip.add_theme_font_override("font", UiTheme.display_font())
	chip.add_theme_font_size_override("font_size", title_font_size)
	chip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	chip.focus_entered.connect(_choose.bind(String(row.id)))
	chip.pressed.connect(_choose.bind(String(row.id)))
	var badge := Label.new()
	badge.name = "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(badge_size, badge_size)
	badge.add_theme_font_override("font", UiTheme.display_font())
	badge.add_theme_font_size_override("font_size", badge_font_size)
	badge.add_theme_color_override("font_color", UiTheme.INK)
	var box := UiTheme.flat(badge_color, int(badge_size * 0.5))
	box.border_color = border_color
	box.set_border_width_all(3)
	badge.add_theme_stylebox_override("normal", box)
	# Pegada a la esquina de arriba a la derecha: sigue el ancho de la ficha.
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.offset_left = -badge_size * 0.6
	badge.offset_right = badge_size * 0.4
	badge.offset_top = -badge_size * 0.4
	badge.offset_bottom = badge_size * 0.6
	chip.add_child(badge)
	return chip


func _set_badge(chip: Button, count: int) -> void:
	var badge := chip.get_node("Badge") as Label
	badge.visible = count > 0
	badge.text = str(count)


func _choose(tab_id: String) -> void:
	if tab_id == _selected:
		return
	_selected = tab_id
	_restyle()
	tab_chosen.emit(tab_id)


func _restyle() -> void:
	for id: String in _chips:
		var chip := _chips[id]
		var chosen := id == _selected
		chip.text = _titles.get(id, "")
		for color_name: String in ["font_color", "font_hover_color", "font_focus_color",
				"font_pressed_color", "font_hover_pressed_color"]:
			chip.add_theme_color_override(color_name, title_color if chosen else idle_title_color)
		var base := _chip_box(selected_color if chosen else chip_color)
		chip.add_theme_stylebox_override("normal", base)
		chip.add_theme_stylebox_override("hover",
				base if chosen else _chip_box(chip_hover_color))
		chip.add_theme_stylebox_override("pressed", base)
		chip.add_theme_stylebox_override("focus", UiTheme.focus_ring(corner_radius))


func _chip_box(color: Color) -> StyleBoxFlat:
	var box := UiTheme.flat(color, corner_radius)
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.content_margin_left = chip_padding.x
	box.content_margin_right = chip_padding.x
	box.content_margin_top = chip_padding.y
	box.content_margin_bottom = chip_padding.y
	UiTheme.add_hard_shadow(box, shadow_offset)
	return box
