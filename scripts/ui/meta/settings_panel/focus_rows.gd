class_name FocusRows
extends VBoxContainer
## Columna de filas de Ajustes (nodos Left y Right de SettingsPanel.tscn): dibuja una
## banda detrás de la fila que tiene el foco, así el mando ve la fila entera
## (etiqueta, control y valor) y no solo el interruptor o el slider.
## Una fila con un solo control lleva además el anillo amarillo de foco; en
## una fila con varios (la calidad gráfica) el anillo lo lleva el botón con
## foco y la banda solo marca la fila. Las filas son los HBoxContainer hijos.
## Moverse entre filas es instantáneo: es navegación de teclado y mando.

@export_group("Banda")
## Color de relleno de la banda detrás de la fila con foco.
@export var band_color: Color = UiTheme.CARD_BG
## Cuánto sobresale la banda de la fila, en píxeles (horizontal, vertical).
@export var band_padding: Vector2 = Vector2(14.0, 6.0)
## Radio de las esquinas de la banda, en píxeles.
@export var band_radius: int = 12

## Fila con el foco ahora; null si el foco está fuera de las filas.
var _row: Control = null
var _band: StyleBoxFlat
var _ring: StyleBoxFlat


func _ready() -> void:
	_band = UiTheme.flat(band_color, band_radius)
	_ring = UiTheme.focus_ring(band_radius)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	sort_children.connect(queue_redraw)


func _on_focus_changed(control: Control) -> void:
	var row := _row_of(control)
	if row != _row:
		_row = row
		queue_redraw()


## La fila (hijo HBoxContainer de esta columna) que contiene `control`.
func _row_of(control: Control) -> Control:
	var node: Node = control
	while node != null and node.get_parent() != self:
		node = node.get_parent()
	return node as HBoxContainer


func _draw() -> void:
	if _row == null or not is_instance_valid(_row) or not _row.visible:
		return
	var rect := _row.get_rect().grow_individual(band_padding.x, band_padding.y,
			band_padding.x, band_padding.y)
	draw_style_box(_band, rect)
	if _focusables_in(_row) == 1:
		draw_style_box(_ring, rect)


func _focusables_in(row: Control) -> int:
	var count := 0
	for node: Node in row.find_children("*", "Control", true, false):
		if (node as Control).focus_mode != Control.FOCUS_NONE:
			count += 1
	return count
