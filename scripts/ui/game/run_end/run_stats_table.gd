class_name RunStatsTable
extends PanelContainer
## Tabla de estadísticas de la pantalla de fin (RunEndScreen.tscn >
## StatsPanel): una fila por dato (tiempo, nivel, bajas, jefes, daño) y una
## columna por jugador. En solo hay una sola columna, sin cabecera; en co-op
## cada columna lleva arriba la chapa J1-J4 con el color del jugador, y lo que
## es igual para todos (el tiempo) va una sola vez arriba, a todo el ancho.
## La pantalla le pasa los valores ya calculados (fill); aquí vive cómo se ven.

@export_group("Textos")
## Nombre de cada fila, en orden: tiempo, nivel, bajas, jefes, daño.
@export var row_titles: Array[String] = [
	"Tiempo", "Nivel", "Bajas", "Jefes derribados", "Daño total",
]
## Chapa de la columna de cada jugador en co-op (%d = número de jugador).
@export var player_tag_format: String = "J%d"

@export_group("Letra")
## Tamaño de letra del nombre de cada fila, en píxeles.
@export var title_font_size: int = 22
## Color del nombre de cada fila.
@export var title_color: Color = UiTheme.TEXT_DIM
## Tamaño de letra de los valores, en píxeles.
@export var value_font_size: int = 26
## Color de los valores (en co-op el color de cada jugador va en su chapa).
@export var value_color: Color = UiTheme.PAPER
## Grosor del contorno de tinta de los valores, en píxeles.
@export var value_outline: int = 6
## Tamaño de letra de la chapa de jugador, en píxeles.
@export var tag_font_size: int = 20

@export_group("Medidas")
## Margen interior del panel, en píxeles (horizontal, vertical).
@export var panel_margin: Vector2 = Vector2(28.0, 16.0)
## Ancho mínimo de la columna de nombres, en píxeles.
@export var title_column_width: float = 220.0
## Ancho mínimo de cada columna de valores, en píxeles.
@export var value_column_width: float = 132.0
## Espacio entre columnas y entre filas, en píxeles.
@export var column_gap: int = 18
@export var row_gap: int = 6

var _content: VBoxContainer = null


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL_BG, UiTheme.BORDER_DIM,
			panel_margin.x, panel_margin.y))


## Rehace la tabla. `columns` tiene un Array de valores ya escritos por cada
## jugador, en el orden de row_titles; `slots` es el número de jugador de cada
## columna, o vacío en solo (sin cabecera). `shared` lleva {fila: texto} para
## las filas que son iguales para todos: salen una vez, arriba, a todo el ancho.
func fill(columns: Array[PackedStringArray], slots: Array[int],
		shared: Dictionary = {}) -> void:
	if _content != null:
		_content.queue_free()
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", row_gap)
	add_child(_content)
	for row in row_titles.size():
		if shared.has(row):
			_content.add_child(_shared_row(row_titles[row], str(shared[row])))
	var grid := GridContainer.new()
	grid.columns = 1 + columns.size()
	grid.add_theme_constant_override("h_separation", column_gap)
	grid.add_theme_constant_override("v_separation", row_gap)
	_content.add_child(grid)
	if not slots.is_empty():
		grid.add_child(Control.new())  # esquina vacía sobre los nombres
		for slot: int in slots:
			grid.add_child(_player_tag(slot))
	for row in row_titles.size():
		if shared.has(row):
			continue
		grid.add_child(_title_cell(row_titles[row]))
		for column: PackedStringArray in columns:
			grid.add_child(_value_cell(column[row] if row < column.size() else "-"))


## Fila de un dato del grupo: el nombre en la columna de nombres y el valor
## centrado sobre las columnas de los jugadores.
func _shared_row(title: String, value: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", column_gap)
	line.add_child(_title_cell(title))
	var cell := _value_cell(value)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(cell)
	return line


func _title_cell(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = title_column_width
	label.add_theme_font_override("font", UiTheme.text_font())
	label.add_theme_font_size_override("font_size", title_font_size)
	label.add_theme_color_override("font_color", title_color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _value_cell(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = value_column_width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UiTheme.display_font())
	label.add_theme_font_size_override("font_size", value_font_size)
	label.add_theme_color_override("font_color", value_color)
	label.add_theme_color_override("font_outline_color", UiTheme.INK)
	label.add_theme_constant_override("outline_size", value_outline)
	return label


func _player_tag(slot: int) -> Control:
	var box := CenterContainer.new()
	var tag := Label.new()
	tag.text = player_tag_format % (slot + 1)
	tag.add_theme_font_size_override("font_size", tag_font_size)
	UiTheme.style_badge(tag, UiTheme.INK, MapDraw.player_color(slot))
	box.add_child(tag)
	return box
