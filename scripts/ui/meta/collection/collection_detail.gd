class_name CollectionDetail
extends DetailPanel
## Panel de detalle de la Colección (CollectionDetail.tscn): la entrada que el
## jugador está mirando, en grande, con su nombre, una línea corta, la
## descripción y sus estadísticas (cada una con su icono). Las cartas de la
## cuadrícula son compactas; el texto largo vive aquí.
##
## El dibujo grande es un CollectionArt. La foto de un raider o de un enemigo
## llega de su estudio sacada al tamaño real de ese dibujo (photo_pixels),
## distinta de la foto chica de la carta.
##
## La pantalla solo pasa la entrada de CollectionEntries (show_entry) y la
## foto; el panel decide cómo se ve y cómo entra.

const STAT_CHIP_SCENE: PackedScene = preload("res://scenes/ui/meta/StatIconChip.tscn")

@export_group("Líneas")
## Lado de la ficha del icono de cada línea de estadística, en píxeles.
@export var line_chip_size: float = 34.0
## Tamaño de fuente de cada línea, en píxeles.
@export var line_font_size: int = 15
## Color del texto de cada línea.
@export var line_color: Color = UiTheme.TEXT_NORMAL
## Separación entre la ficha y su texto, en píxeles.
@export var line_separation: int = 10
## Ancho mínimo del texto de cada línea, en píxeles: evita que una línea
## recién creada se parta letra por letra antes de conocer su ancho real.
@export var line_min_text_width: float = 160.0

## Id de la entrada que muestra el panel.
var entry_id: String = ""

@onready var _art: CollectionArt = %Art
@onready var _name: Label = %Name
@onready var _caption: Label = %Caption
@onready var _text: Label = %Text
@onready var _lines: VBoxContainer = %Lines


## Muestra esa entrada de CollectionEntries. Si cambió, el contenido entra con
## un fundido y un deslizamiento corto; `animate` apagado lo deja quieto.
func show_entry(entry: Dictionary, animate: bool = true) -> void:
	# Al cerrar la pantalla, la carta con foco lo pierde cuando este panel ya
	# salió del árbol: no queda nada que mostrar.
	if not is_inside_tree():
		return
	var changed := String(entry.id) != entry_id
	# La primera entrada aparece quieta: la anima la entrada de la pantalla.
	var first := entry_id.is_empty()
	entry_id = String(entry.id)
	var tint: Color = entry.get("tint", UiTheme.BORDER_DIM)
	_tint_border(tint)
	_name.text = String(entry.get("name", ""))
	var caption := String(entry.get("caption", ""))
	_caption.text = caption
	# Vacía se vuelve invisible pero conserva su alto: el texto de abajo no
	# salta al pasar de una entrada a otra.
	_caption.modulate.a = 0.0 if caption.is_empty() else 1.0
	_text.text = String(entry.get("body", ""))
	if not changed:
		return
	_art.show_entry(entry)
	_fill_lines(entry.get("lines", []))
	if animate and not first:
		_play_swap()


## Pone en el dibujo grande la foto de la entrada que se muestra. Se ignora
## si la foto es de otra entrada (llegó tarde, el jugador ya se movió).
func set_photo(photo_entry_id: String, photo: Texture2D) -> void:
	if photo_entry_id == entry_id:
		_art.set_photo(photo)


## Tamaño en píxeles reales de la foto del dibujo grande (lo que se le pide
## al estudio).
func photo_pixels() -> Vector2i:
	return _art.photo_pixels()


func _fill_lines(lines: Array) -> void:
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	# Si ninguna línea lleva icono (un mapa, un arma), no se reserva su hueco.
	var any_icon := false
	for line: Variant in lines:
		if line is Dictionary and not String((line as Dictionary).get("stat", "")).is_empty():
			any_icon = true
	for line: Variant in lines:
		if not line is Dictionary:
			continue
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", line_separation)
		var stat := String((line as Dictionary).get("stat", ""))
		var chip := STAT_CHIP_SCENE.instantiate() as StatIconChip
		chip.chip_size = line_chip_size
		chip.show_stat(stat)
		# Una línea sin stat conserva el hueco de la ficha: los textos quedan
		# alineados en una sola columna.
		chip.modulate.a = 0.0 if stat.is_empty() else 1.0
		chip.visible = any_icon
		row.add_child(chip)
		var label := Label.new()
		label.text = String((line as Dictionary).get("text", ""))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x = line_min_text_width
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", line_font_size)
		label.add_theme_color_override("font_color", line_color)
		row.add_child(label)
		_lines.add_child(row)
	# Las líneas nuevas cambian el alto mínimo del contenido en este mismo
	# frame; se vuelve a ajustar cuando el layout ya se asentó, o Content
	# quedaría con el alto de un estado intermedio.
	_fit_content.call_deferred()
