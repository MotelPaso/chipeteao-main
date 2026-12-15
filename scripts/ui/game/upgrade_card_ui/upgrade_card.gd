class_name UpgradeCard
extends Button
## Una carta del selector de mejoras (UpgradeCardUI.tscn la instancia tres
## veces), con el lenguaje sticker del menú: marco de papel con contorno de
## tinta y sombra dura, apenas girado; con foco se endereza y se levanta, y
## las otras cartas de la fila se apagan un poco.
## La rareza se lee sin depender del fondo: franja de su color por dentro del
## contorno, cinta con su nombre y rombos de rango. El cuerpo es papel apenas
## teñido de ese color (body_tint), para que el texto de tinta se lea de un
## vistazo.
## El selector solo le pasa datos: show_rolled() con una mejora sorteada por
## UpgradePool, o show_choice() con una opción que armó quien abrió la
## elección. La carta decide el color (rareza, o tipo si es algo nuevo), el
## icono y cómo se escriben los números. Tamaños de letra y márgenes están en
## los nodos de UpgradeCard.tscn.

## Rareza (id de UpgradePool.RARITIES) cuya carta respira con brillo.
const SHINE_RARITY := "Legendary"
## Prefijo del target de las cartas que invierten en un arma ("weapon/<NodeName>").
const WEAPON_TARGET_PREFIX := "weapon/"
## Flecha de UpgradePool en las vistas previas ("7 -> 9") y la que se muestra.
const ARROW_IN := " -> "
const ARROW_OUT := " → "
## Primera línea de las vistas previas de algo nuevo: la cinta ya lo dice.
const NEW_LINE_PREFIX := "Nuevo\n"
## Espacio que no corta línea: pega la última palabra corta del título a la
## anterior («Vitalidad 1» baja junta, el «1» nunca queda solo).
const NO_BREAK_SPACE := "\u00a0"

@export_group("Marco")
## Giro de la carta en reposo, en grados (cada carta de UpgradeCardUI.tscn
## lleva el suyo). Con foco se endereza.
@export var tilt_degrees: float = -1.5
## Grosor del contorno de tinta, en píxeles.
@export var border_width: int = 5
## Radio de las esquinas, en píxeles.
@export var corner_radius: int = 18
## Sombra dura en reposo y con foco (desplazamiento en píxeles).
@export var shadow_offset: Vector2 = Vector2(0.0, 7.0)
@export var shadow_offset_lifted: Vector2 = Vector2(0.0, 13.0)
## Segundos del cambio de pose (reposo, foco).
@export var pose_time: float = 0.12

@export_group("Rareza")
## Cuánto del color de la rareza (o del tipo) tiñe el papel del cuerpo:
## 0 = papel, 1 = color pleno. Bajo, para que el texto se lea de un vistazo.
@export_range(0.0, 1.0) var body_tint: float = 0.22
## Brillo de las otras cartas de la fila mientras una tiene el foco o el
## mouse (multiplica su color; blanco = no se apagan).
@export var unlit_modulate: Color = Color(0.86, 0.86, 0.88)

@export_group("Colores por tipo")
## Color de una carta de arma nueva (el crema de «Armas» en la Colección):
## tiñe el cuerpo y pinta la franja.
@export var new_weapon_color: Color = UiTheme.PAPER
## Franja de una carta de arma nueva: su color es papel, así que la franja
## va de tinta y se suma al contorno.
@export var new_weapon_edge_color: Color = UiTheme.INK
## Color de una carta de tomo nuevo (el azul de «Tomos» en la Colección).
@export var new_tome_color: Color = UiTheme.SHARD_BLUE
## Color de una opción que no trae color propio.
@export var default_choice_color: Color = UiTheme.ACCENT_AMBER
## Color del texto sobre el cuerpo de la carta.
@export var ink_color: Color = UiTheme.INK

@export_group("Cinta")
## Texto de la cinta de una carta de arma nueva.
@export var new_weapon_ribbon: String = "Arma nueva"
## Texto de la cinta de una carta de tomo nuevo.
@export var new_tome_ribbon: String = "Tomo nuevo"
## Color del texto de la cinta (va sobre una píldora de tinta, igual que los
## rombos de rango).
@export var ribbon_text_color: Color = UiTheme.PAPER
## Espaciado extra entre letras de la cinta, en píxeles.
@export var ribbon_letter_spacing: int = 2

@export_group("Icono")
## Lado de la ficha de papel del icono, en píxeles.
@export var icon_size: float = 96.0
## Aire entre el contorno de la ficha y el dibujo, en píxeles.
@export var icon_padding: float = 12.0
## Sombra dura de la ficha (desplazamiento en píxeles).
@export var icon_shadow_offset: Vector2 = Vector2(0.0, 4.0)
## Stat de una carta de arma (WEAPON_STAT_DEFS de UpgradePool) -> icono de
## StatIcons. Un stat que no está aquí muestra el ícono del arma (GameIcons).
@export var weapon_stat_icons: Dictionary[String, String] = {
	"damage": "damage",
	"size": "area",
	"count": "projectiles",
	"crit": "crit_chance",
	"crit_damage": "crit_damage",
	"duration": "duration",
	"lifesteal": "lifesteal",
}

@export_group("Texto")
## Letras máximas de la última palabra del título que se pega a la anterior,
## para que un rango («1», «III») no quede solo en una línea. 0 = no se pega.
@export var title_glue_max_letters: int = 3
## Tamaño de letra de las líneas de efecto con números («Daño 7 → 9»), en píxeles.
@export var effect_font_size: int = 23
## Tamaño de letra de la descripción de un arma nueva, en píxeles.
@export var flavor_font_size: int = 19

@export_group("Arma")
## Chapa de abajo con el arma y su nivel: nombre y "N1 → N2". El nivel se
## cuenta desde 1 (un arma recién ganada es N1).
@export var weapon_level_template: String = "%s  ·  %s"
## Color del texto de esa chapa (va sobre una píldora de tinta).
@export var weapon_text_color: Color = UiTheme.PAPER

@export_group("Brillo")
## Color al que sube el marco de una carta legendaria en cada respiro (valores
## sobre 1 lo iluminan).
@export var shine_color: Color = Color(1.18, 1.12, 1.0)
## Segundos de cada mitad del respiro (subir o bajar).
@export var shine_half_time: float = 0.7

@export_group("Movimiento")
## Escala de la carta con el cursor o el foco encima.
@export var hover_grow: float = 1.06
## Escala de la carta al presionarla.
@export var press_squash: float = 0.97

## Brillo en bucle de una carta legendaria; null si no hay uno corriendo.
var _shine: Tween = null
var _pose_tween: Tween = null
var _dim_tween: Tween = null
var _style: StyleBoxFlat

@onready var _frame: Panel = %Frame
@onready var _ring: Panel = %Ring
@onready var _edge: RarityEdge = %Edge
@onready var _ribbon: PanelContainer = %Ribbon
@onready var _pips: RarityPips = %RarityPips
@onready var _rarity_label: Label = %RarityLabel
@onready var _icon_slot: Control = %IconSlot
@onready var _icon_chip: PanelContainer = %IconChip
@onready var _icon: TextureRect = %Icon
@onready var _glyph: Label = %Glyph
@onready var _title_label: Label = %TitleLabel
@onready var _desc_label: Label = %DescLabel
@onready var _weapon_label: Label = %WeapLabel


func _ready() -> void:
	# El botón no dibuja nada propio: su aspecto entero es el marco.
	var none := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, none)
	_style = UiTheme.flat(default_choice_color, corner_radius)
	_style.set_border_width_all(border_width)
	_style.border_color = UiTheme.INK
	UiTheme.add_hard_shadow(_style, shadow_offset)
	_frame.add_theme_stylebox_override("panel", _style)
	_edge.fit_inside(border_width, corner_radius)
	_ring.add_theme_stylebox_override("panel", UiTheme.focus_ring(corner_radius))
	_ring.visible = false
	_frame.rotation_degrees = tilt_degrees
	_frame.resized.connect(_center_pivot)
	_style_icon_chip()
	_ribbon.add_theme_stylebox_override("panel", UiTheme.badge_box(UiTheme.INK, UiTheme.INK))
	_rarity_label.add_theme_color_override("font_color", ribbon_text_color)
	_rarity_label.add_theme_font_override("font", UiTheme.spaced_font(ribbon_letter_spacing))
	UiTheme.style_badge(_weapon_label, weapon_text_color, UiTheme.INK, UiTheme.INK)
	UiTheme.attach_motion(self, hover_grow, press_squash)
	for signal_name: StringName in [&"focus_entered", &"focus_exited",
			&"mouse_entered", &"mouse_exited"]:
		connect(signal_name, _refresh_pose)


## Una mejora sorteada (fila de UpgradePool.roll_offer). `weapon_level` es el
## upgrade_level actual del arma a la que apunta la carta (0 = recién ganada;
## -1 si no apunta a un arma que se tenga).
func show_rolled(item: Dictionary, weapon_level: int = -1) -> void:
	var entry: Dictionary = item.entry
	var rarity: Dictionary = item.rarity
	var kind := String(entry.get("kind", "stat"))
	var is_new := bool(entry.get("is_new", false))
	var body_color := rarity.color as Color
	var edge_color := body_color
	var rank := Rarity.index_of(String(rarity.name)) + 1
	# rarity.name es un id (precios de cofre, filas de objetos y pisos de
	# min_rarity dependen de él): solo se traduce aquí, camino a la pantalla.
	var ribbon := UpgradePool.rarity_display(String(rarity.name))
	var description := String(item.description)
	var font_size := effect_font_size
	if kind == "new_weapon":
		var weapon := UpgradePool.weapon_by_id(String(entry.get("weapon_id", "")))
		body_color = new_weapon_color
		edge_color = new_weapon_edge_color
		rank = 0
		ribbon = new_weapon_ribbon
		description = _sentence(String(weapon.get("flavor", "")))
		font_size = flavor_font_size
		_show_texture(GameIcons.weapon(String(entry.get("weapon_id", ""))))
	elif kind == "tome":
		if is_new:
			body_color = new_tome_color
			edge_color = new_tome_color
			rank = 0
			ribbon = new_tome_ribbon
		var tome_effects: Array = Tome.by_id(String(entry.tome_id)).get("effects", [])
		_show_stat_icon(String((tome_effects[0] as Dictionary).stat) \
				if not tome_effects.is_empty() else "")
	else:
		_show_entry_icon(entry)
	if String(rarity.name) == String(Rarity.BASE.name):
		rank = 0
	_paint(body_color, edge_color, ribbon, rank)
	_title_label.text = _glued_title(String(item.title))
	_set_description(description, font_size)
	_show_weapon(String(entry.get("target", "")), weapon_level)
	if String(rarity.name) == SHINE_RARITY:
		_start_shine()
	else:
		stop_shine()


## Una opción armada por quien abrió la elección ({title, description, color}
## y, opcionales, ribbon y stat): la cinta lleva `ribbon` (la rareza del altar
## de carga) o si no `tag`, y se oculta si queda vacía; `stat` pone su icono.
func show_choice(option: Dictionary, tag: String) -> void:
	var color: Color = option.get("color", default_choice_color)
	_paint(color, color, String(option.get("ribbon", tag)), 0)
	var stat := String(option.get("stat", ""))
	_icon_slot.visible = not stat.is_empty()
	if not stat.is_empty():
		_show_stat_icon(stat)
	_title_label.text = _glued_title(String(option.get("title", "")))
	_set_description(String(option.get("description", "")), effect_font_size)
	# Las opciones no apuntan a un arma: así el nombre de arma de una carta
	# sorteada nunca queda en una de elección.
	_weapon_label.visible = false
	stop_shine()


## Mata el brillo en bucle. Usa set_loops() e ignora la escala de tiempo en una
## capa que procesa siempre: si queda corriendo, sigue escribiendo
## self_modulate en una carta oculta el resto de la partida.
func stop_shine() -> void:
	if _shine != null and _shine.is_valid():
		_shine.kill()
	_shine = null
	if _frame != null:
		_frame.self_modulate = Color.WHITE


## Cuerpo de papel teñido de `body_color`, franja `edge_color` y cinta con ese
## texto (vacía la oculta) y `rank` rombos llenos (0 = sin rombos).
func _paint(body_color: Color, edge_color: Color, ribbon: String, rank: int) -> void:
	_style.bg_color = UiTheme.PAPER.lerp(Color(body_color, 1.0), body_tint)
	_edge.paint(edge_color)
	_rarity_label.text = ribbon.to_upper()
	_ribbon.visible = not ribbon.is_empty()
	_pips.show_rank(rank, Rarity.TIERS.size() if rank > 0 else 0, edge_color)


## Sin descripción (altar de carga) el título queda solo, en el centro.
func _set_description(text: String, font_size: int) -> void:
	_desc_label.add_theme_font_size_override("font_size", font_size)
	if text.begins_with(NEW_LINE_PREFIX):
		text = text.substr(NEW_LINE_PREFIX.length())
	_desc_label.text = text.replace(ARROW_IN, ARROW_OUT)
	_desc_label.visible = not _desc_label.text.is_empty()


## Icono de una carta de arma: el de su primer stat, o el ícono del arma si
## ese stat no tiene icono (cartas propias del arma, rebotes, empuje). Sin
## stat ni arma, el escudo de reserva.
func _show_entry_icon(entry: Dictionary) -> void:
	var effects: Array = entry.get("effects", [])
	if not effects.is_empty():
		var stat := String((effects[0] as Dictionary).get("stat", ""))
		if weapon_stat_icons.has(stat):
			_show_stat_icon(weapon_stat_icons[stat])
			return
	var target := String(entry.get("target", ""))
	if target.begins_with(WEAPON_TARGET_PREFIX):
		var node_name := target.get_slice("/", 1)
		_show_texture(GameIcons.weapon(UpgradePool.weapon_id_for_node(node_name)))
		return
	_show_texture(GameIcons.fallback())


func _show_stat_icon(stat: String) -> void:
	_icon_slot.visible = true
	_icon.texture = StatIcons.texture(stat)
	_icon.visible = true
	_glyph.visible = false


## Un dibujo propio (arma, reserva) en la ficha; la sigla nunca se muestra.
func _show_texture(texture: Texture2D) -> void:
	_icon_slot.visible = true
	_icon.texture = texture
	_icon.visible = true
	_glyph.visible = false


## Chapa del arma que mejora la carta, con su nivel actual y el siguiente.
func _show_weapon(target: String, weapon_level: int) -> void:
	if not target.begins_with(WEAPON_TARGET_PREFIX):
		_weapon_label.visible = false
		return
	var weapon_name := UpgradePool.weapon_display_name(target.get_slice("/", 1))
	if weapon_level >= 0:
		var levels := (UiTheme.WEAPON_LEVEL_ABBREV % (weapon_level + 1)) + ARROW_OUT \
				+ (UiTheme.WEAPON_LEVEL_ABBREV % (weapon_level + 2))
		_weapon_label.text = weapon_level_template % [weapon_name, levels]
	else:
		_weapon_label.text = weapon_name
	_weapon_label.visible = true


func _style_icon_chip() -> void:
	var chip := UiTheme.flat(UiTheme.PAPER, UiTheme.RADIUS)
	chip.set_border_width_all(3)
	chip.border_color = UiTheme.INK
	chip.set_content_margin_all(icon_padding)
	UiTheme.add_hard_shadow(chip, icon_shadow_offset)
	_icon_chip.add_theme_stylebox_override("panel", chip)
	_icon_chip.custom_minimum_size = Vector2.ONE * icon_size


## "barre un arco" -> "Barre un arco.": el flavor del catálogo va en minúscula
## y sin punto porque la Colección lo usa igual.
func _sentence(text: String) -> String:
	if text.is_empty():
		return text
	text = text.left(1).to_upper() + text.substr(1)
	return text if text.ends_with(".") else text + "."


func _center_pivot() -> void:
	_frame.pivot_offset = _frame.size * 0.5


## Con foco o mouse el marco se endereza, su sombra cae más lejos y aparece el
## anillo; en reposo vuelve a su giro. Interrumpible: parte de donde está.
func _refresh_pose() -> void:
	var lit := _is_lit()
	_ring.visible = has_focus()
	z_index = 1 if lit else 0
	if _pose_tween != null and _pose_tween.is_valid():
		_pose_tween.kill()
	_pose_tween = create_tween().set_parallel()
	_pose_tween.set_ignore_time_scale(true)
	_pose_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_pose_tween.tween_property(_frame, "rotation_degrees",
			0.0 if lit else tilt_degrees, pose_time)
	_pose_tween.tween_property(_style, "shadow_offset",
			shadow_offset_lifted if lit else shadow_offset, pose_time)
	_refresh_row()


## Con una carta encendida (foco o mouse), las demás de la fila se apagan un
## poco para que la elegible destaque también de lejos; si ninguna lo está,
## todas a pleno. Usa el modulate del marco: el de la raíz es del reparto.
func _refresh_row() -> void:
	var row: Array[UpgradeCard] = []
	var any_lit := false
	for sibling: Node in get_parent().get_children():
		var card := sibling as UpgradeCard
		if card != null and card.visible:
			row.append(card)
			any_lit = any_lit or card._is_lit()
	for card: UpgradeCard in row:
		card._dim_to(unlit_modulate if any_lit and not card._is_lit() else Color.WHITE)


func _is_lit() -> bool:
	return has_focus() or is_hovered()


func _dim_to(target: Color) -> void:
	if _dim_tween != null and _dim_tween.is_valid():
		_dim_tween.kill()
	_dim_tween = create_tween()
	_dim_tween.set_ignore_time_scale(true)
	_dim_tween.tween_property(_frame, "modulate", target, pose_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


## Brillo lento: el marco respira más claro (el texto no cambia).
func _start_shine() -> void:
	stop_shine()
	_shine = create_tween().set_loops()
	_shine.set_ignore_time_scale(true)
	_shine.tween_property(_frame, "self_modulate", shine_color, shine_half_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shine.tween_property(_frame, "self_modulate", Color.WHITE, shine_half_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## El título con su última palabra pegada a la anterior si es corta
## (title_glue_max_letters).
func _glued_title(title: String) -> String:
	var at := title.rfind(" ")
	if at <= 0 or title.length() - at - 1 > title_glue_max_letters:
		return title
	return title.substr(0, at) + NO_BREAK_SPACE + title.substr(at + 1)
