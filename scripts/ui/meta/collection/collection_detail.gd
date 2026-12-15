class_name CollectionDetail
extends DetailPanel
## Panel de detalle de la Colección (CollectionDetail.tscn): la entrada que el
## jugador está mirando, con su dibujo, su nombre, una chapa con el tipo o la
## rareza en su color, la descripción, sus estadísticas con número grande e
## icono, cómo se consigue y sus contadores. Las cartas de la cuadrícula son
## compactas; el texto largo vive aquí, en tamaños que se leen en una TV a
## 2-3 m.
##
## El dibujo grande es un CollectionArt; encima, en un raider o un enemigo
## descubierto, va UN retrato 3D vivo que se gira a mano (CharacterPortrait o
## EnemyPortrait, en LiveSlot). Se crea solo cuando hace falta y solo dibuja
## mientras se ve. Debajo queda la foto del estudio, que se ve mientras el
## modelo carga.
##
## La pantalla pasa la entrada de CollectionEntries (show_entry), la foto y,
## una vez, todas las entradas de la categoría (reserve_for); el panel decide
## cómo se ve y cómo entra.

## Info ya tiene su alto reservado (reserve_for): el dibujo tiene su tamaño
## final y se le pueden pedir fotos a su medida.
signal layout_ready

const STAT_CHIP_SCENE: PackedScene = preload("res://scenes/ui/meta/StatIconChip.tscn")
const RAIDER_PORTRAIT_SCENE: PackedScene = preload(
		"res://scenes/ui/meta/character_select/CharacterPortrait.tscn")
const ENEMY_PORTRAIT_SCENE: PackedScene = preload(
		"res://scenes/ui/meta/collection/EnemyPortrait.tscn")

@export_group("Chapa")
## Cuánto del color de la entrada tiñe el papel de la chapa (0 = papel,
## 1 = color pleno). Bajo, como el cuerpo de las cartas de nivel, para que el
## texto de tinta se lea con cualquier rareza; el borde lleva el color pleno.
@export_range(0.0, 1.0) var caption_tint: float = 0.35
## Color del texto de la chapa.
@export var caption_text_color: Color = UiTheme.INK

@export_group("Estadísticas")
## Lado de la ficha del icono de cada estadística, en píxeles.
@export var stat_chip_size: float = 46.0
## Tamaño de fuente del número grande, en píxeles.
@export var stat_value_size: int = 30
## Tamaño de fuente del nombre de la estadística, en píxeles.
@export var stat_label_size: int = 16
## Color del número grande.
@export var stat_value_color: Color = UiTheme.PAPER
## Color del nombre de la estadística.
@export var stat_label_color: Color = UiTheme.TEXT_DIM
## Tamaño de fuente de las notas a todo el ancho (la pasiva), en píxeles.
@export var note_font_size: int = 19
## Separación entre la ficha y su texto, en píxeles.
@export var stat_separation: int = 10

@export_group("Contadores")
## Tamaño de fuente del número de un contador, en píxeles.
@export var counter_value_size: int = 30
## Tamaño de fuente del texto de un contador, en píxeles.
@export var counter_label_size: int = 18
## Color del número de un contador.
@export var counter_value_color: Color = UiTheme.ACCENT
## Color del texto de un contador.
@export var counter_label_color: Color = UiTheme.TEXT_NORMAL

## Id de la entrada que muestra el panel.
var entry_id: String = ""

## Alto reservado de Info por categoría (vive toda la sesión).
static var _reserved: Dictionary[String, float] = {}

var _entry: Dictionary = {}
var _reserving: bool = false
var _raider_portrait: CharacterPortrait = null
var _enemy_portrait: EnemyPortrait = null

@onready var _art: CollectionArt = %Art
@onready var _live_slot: Control = %LiveSlot
@onready var _info: VBoxContainer = %Info
@onready var _name: Label = %Name
@onready var _caption: Label = %Caption
@onready var _text: Label = %Text
@onready var _stats: GridContainer = %Stats
@onready var _notes: VBoxContainer = %Notes
@onready var _how: Control = %How
@onready var _how_text: Label = %HowText
@onready var _counters: HFlowContainer = %Counters


## Muestra esa entrada de CollectionEntries. Si cambió, el contenido entra con
## un fundido y un deslizamiento corto; `animate` apagado lo deja quieto.
func show_entry(entry: Dictionary, animate: bool = true) -> void:
	# Al cerrar la pantalla, la carta con foco lo pierde cuando este panel ya
	# salió del árbol: no queda nada que mostrar.
	if not is_inside_tree():
		return
	_entry = entry
	if _reserving:
		return
	var changed := String(entry.id) != entry_id
	# La primera entrada aparece quieta: la anima la entrada de la pantalla.
	var first := entry_id.is_empty()
	entry_id = String(entry.id)
	_tint_border(entry.get("tint", UiTheme.BORDER_DIM))
	if not changed:
		return
	_fill_text(entry)
	_art.show_entry(entry)
	_show_live(entry)
	if animate and not first:
		_play_swap()


## Reserva para Info el alto de la entrada más larga de `entries` (una
## categoría, `key`): el dibujo se queda con el resto y no cambia de tamaño al
## pasar de una a otra. Mide cada entrada ya acomodada (un frame cada una,
## con el texto oculto) la primera vez; después usa lo medido. Al terminar
## emite layout_ready.
func reserve_for(key: String, entries: Array[Dictionary]) -> void:
	if not _reserved.has(key):
		_reserving = true
		_info.modulate.a = 0.0
		var tallest := 0.0
		for entry: Dictionary in entries:
			_fill_text(entry)
			await get_tree().process_frame
			if not is_inside_tree():
				return
			tallest = maxf(tallest, _info.get_combined_minimum_size().y)
		_reserved[key] = ceilf(tallest)
		_reserving = false
		_info.modulate.a = 1.0
	_info.custom_minimum_size.y = _reserved[key]
	if not _entry.is_empty():
		entry_id = ""
		show_entry(_entry, false)
	await get_tree().process_frame
	if is_inside_tree():
		layout_ready.emit()


## Pone en el dibujo grande la foto de la entrada que se muestra. Se ignora
## si la foto es de otra entrada (llegó tarde, el jugador ya se movió).
func set_photo(photo_entry_id: String, photo: Texture2D) -> void:
	if photo_entry_id == entry_id:
		_art.set_photo(photo)


## Tamaño en píxeles reales de la foto del dibujo grande (lo que se le pide
## al estudio).
func photo_pixels() -> Vector2i:
	return _art.photo_pixels()


## True mientras hay un retrato 3D vivo (para los arneses de prueba).
func shows_live_model() -> bool:
	return (_raider_portrait != null and _raider_portrait.visible \
			and _raider_portrait.shows_model()) \
			or (_enemy_portrait != null and _enemy_portrait.visible)


## El retrato vivo que se ve ahora, o null.
func live_portrait() -> Control:
	if _raider_portrait != null and _raider_portrait.visible:
		return _raider_portrait
	if _enemy_portrait != null and _enemy_portrait.visible:
		return _enemy_portrait
	return null


func _fill_text(entry: Dictionary) -> void:
	_name.text = String(entry.get("name", ""))
	var caption := String(entry.get("caption", ""))
	_caption.text = caption
	_caption.visible = not caption.is_empty()
	var tint: Color = entry.get("tint", UiTheme.BORDER_DIM)
	UiTheme.style_badge(_caption, caption_text_color,
			UiTheme.PAPER.lerp(Color(tint, 1.0), caption_tint), tint)
	var body := String(entry.get("body", ""))
	_text.text = body
	_text.visible = not body.is_empty()
	_fill_lines(entry.get("lines", []))
	var how := String(entry.get("how", ""))
	_how_text.text = how
	_how.visible = not how.is_empty()
	_fill_counters(entry.get("counters", []))
	# Las filas nuevas cambian el alto mínimo del contenido en este mismo
	# frame; se vuelve a ajustar cuando el layout ya se asentó.
	_fit_content.call_deferred()


func _fill_lines(lines: Array) -> void:
	_clear(_stats)
	_clear(_notes)
	for line: Variant in lines:
		if not line is Dictionary:
			continue
		var row := line as Dictionary
		var value := String(row.get("value", ""))
		if value.is_empty():
			_notes.add_child(_note_row(String(row.get("stat", "")), String(row.get("text", ""))))
		else:
			_stats.add_child(_stat_tile(String(row.get("stat", "")), value,
					String(row.get("text", ""))))
	# Un solo stat usa todo el ancho, así su nombre no se parte en dos líneas.
	_stats.columns = clampi(_stats.get_child_count(), 1, 2)
	_stats.visible = _stats.get_child_count() > 0
	_notes.visible = _notes.get_child_count() > 0


## Ficha de una estadística: icono, número grande y su nombre debajo.
func _stat_tile(stat: String, value: String, text: String) -> Control:
	var tile := HBoxContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_constant_override("separation", stat_separation)
	tile.add_child(_chip(stat))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", -4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_label(value, stat_value_size, stat_value_color, true))
	var name_label := _label(text, stat_label_size, stat_label_color, false)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(name_label)
	tile.add_child(column)
	return tile


## Nota a todo el ancho con su icono (sin icono si `stat` está vacío).
func _note_row(stat: String, text: String) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", stat_separation)
	if not stat.is_empty():
		row.add_child(_chip(stat))
	var label := _label(text, note_font_size, UiTheme.TEXT_NORMAL, false)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	return row


## Contadores: «Recogido 1 vez» con el número grande en medio del texto.
func _fill_counters(counters: Array) -> void:
	_clear(_counters)
	for counter: Variant in counters:
		if not counter is Dictionary:
			continue
		var parts := String((counter as Dictionary).format).split("%d")
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		for i: int in parts.size():
			if i > 0:
				row.add_child(_label(str(int((counter as Dictionary).value)),
						counter_value_size, counter_value_color, true))
			if not parts[i].strip_edges().is_empty():
				row.add_child(_label(parts[i].strip_edges(), counter_label_size,
						counter_label_color, false))
		_counters.add_child(row)
	_counters.visible = _counters.get_child_count() > 0


func _chip(stat: String) -> StatIconChip:
	var chip := STAT_CHIP_SCENE.instantiate() as StatIconChip
	chip.chip_size = stat_chip_size
	chip.show_stat(stat)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return chip


func _label(text: String, font_size: int, color: Color, display: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if display:
		label.add_theme_font_override("font", UiTheme.display_font())
	return label


func _clear(box: Node) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


## El retrato 3D vivo, cuando la entrada tiene modelo y está descubierta. Un
## retrato que no aplica se oculta (un SubViewport oculto no dibuja). Con
## retrato vivo el marco de abajo no muestra su foto.
func _show_live(entry: Dictionary) -> void:
	var art := String(entry.get("art", ""))
	var open := not bool(entry.get("locked", false))
	var raider := open and art == CollectionEntries.ART_RAIDER and entry.has("row")
	var enemy := open and art == CollectionEntries.ART_ENEMY \
			and not String(entry.get("scene", "")).is_empty()
	if raider:
		if _raider_portrait == null:
			_raider_portrait = RAIDER_PORTRAIT_SCENE.instantiate() as CharacterPortrait
			_live_slot.add_child(_raider_portrait)
			_raider_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_raider_portrait.show_character(entry.row as Dictionary)
	if _raider_portrait != null:
		_raider_portrait.visible = raider
		_raider_portrait.process_mode = Node.PROCESS_MODE_INHERIT if raider \
				else Node.PROCESS_MODE_DISABLED
	if enemy:
		if _enemy_portrait == null:
			_enemy_portrait = ENEMY_PORTRAIT_SCENE.instantiate() as EnemyPortrait
			_live_slot.add_child(_enemy_portrait)
		_enemy_portrait.show_enemy(String(entry.scene))
	elif _enemy_portrait != null:
		_enemy_portrait.clear()
	# Una sola imagen en el recuadro: con retrato vivo, el marco esconde su
	# foto y su inicial (quedan de respaldo si el vivo no pudo mostrarse).
	_art.set_live(live_portrait() != null)
