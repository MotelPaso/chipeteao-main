extends MetaScreen
## Armería: gasta esquirlas en rangos permanentes de reliquias (filas de
## RelicCatalog; SaveData guarda los rangos y PlayerStats los aplica en cada
## partida). Una fila por reliquia: el icono del stat que mejora (StatIconChip
## lo saca del campo `stat` del catálogo), nombre con «Rango 2/5» y sus puntos,
## línea de efecto y un botón de compra con el precio del rango siguiente
## (atenuado y en rojo si no alcanza), o «MÁXIMO» con un check al llegar al tope. Comprar hace destellar la fila y descuenta el saldo
## (MetaScreen.payoff), igual que reclamar una misión; un rango que no
## alcanza recibe el vaivén de rechazo compartido.
##
## A la izquierda de la lista está el vendedor (%Shopkeeper, Shopkeeper.tscn).
## Esta pantalla solo le avisa qué pasó (abrió, miró una mejora, compró, no
## alcanza, llegó al rango máximo, todo al máximo, está por irse); él decide qué
## decir y qué cara poner.

## Ficha con el icono del stat de cada reliquia.
const STAT_CHIP_SCENE: PackedScene = preload("res://scenes/ui/meta/StatIconChip.tscn")

@export_group("Filas")
## Tamaño de fuente del nombre de la reliquia, en píxeles.
@export var name_font_size: int = 22
## Color del nombre de la reliquia.
@export var name_color: Color = UiTheme.TEXT_BRIGHT
## Tamaño de fuente de la línea de efecto, en píxeles.
@export var effect_font_size: int = 19
## Color de la línea de efecto.
@export var effect_color: Color = UiTheme.TEXT_DIM
## Tamaño mínimo del botón de compra, en píxeles (ancho, alto).
@export var buy_button_size: Vector2 = Vector2(160.0, 40.0)
## Tamaño de fuente del precio, en píxeles.
@export var price_font_size: int = 20
## Separación entre el icono, la columna de la reliquia y la del precio, en píxeles.
@export var columns_separation: int = 16
## Separación vertical entre la línea del nombre y la del efecto, en píxeles.
@export var info_separation: int = 2

@export_group("Rango")
## Tamaño de fuente de «Rango 2/5», en píxeles.
@export var rank_font_size: int = 16
## Color de «Rango 2/5».
@export var rank_color: Color = UiTheme.TEXT_DIM
## Lado de cada punto de rango, en píxeles.
@export var pip_size: int = 14
## Espacio entre dos puntos de rango, en píxeles.
@export var pip_gap: int = 5
## Grosor del borde de cada punto, en píxeles.
@export var pip_border_width: int = 2
## Relleno de un rango comprado (verde: progreso).
@export var pip_owned_color: Color = UiTheme.ACCENT_MINT
## Borde de un rango que falta.
@export var pip_empty_border: Color = UiTheme.TEXT_FAINT

@export_group("Precio")
## Cuerpo del botón cuando el precio no alcanza (atenuado).
@export var cant_afford_body: Color = Color("14383f")
## Texto del precio cuando no alcanza (rojo suave).
@export var cant_afford_text: Color = Color("ff8f7a")
## Color de «MÁXIMO» y de su check (verde: completado).
@export var maxed_color: Color = UiTheme.ACCENT_MINT
## Tamaño de fuente de «MÁXIMO», en píxeles.
@export var maxed_font_size: int = 19
## Lado del check junto a «MÁXIMO», en píxeles.
@export var maxed_icon_size: int = 26
## Espacio entre el check y «MÁXIMO», en píxeles.
@export var maxed_gap: int = 6
## Check junto a «MÁXIMO».
@export var maxed_icon: Texture2D = preload("res://assets/ui/icons/check.svg")

@export_group("Textos")
## Rango comprado sobre el total (%d = rango, %d = máximo).
@export var rank_format: String = "Rango %d/%d"
## Sello de una reliquia en su rango máximo (va en lugar del precio).
@export var maxed_text: String = "MÁXIMO"

## True cuando la pantalla terminó de abrir: el foco inicial (lo pone
## MetaScreen) no cuenta como mirar una mejora.
var _opened: bool = false

@onready var _shopkeeper: Shopkeeper = %Shopkeeper


func _ready() -> void:
	super()
	_shopkeeper.say(Shopkeeper.Line.SOLD_OUT if _all_maxed() else Shopkeeper.Line.OPEN)
	_back_button.focus_entered.connect(_on_back_focused)
	_opened = true


## Con el foco en Volver el herrero se despide: al apretarlo la pantalla se va
## en un instante y la frase no alcanzaría a leerse.
func _on_back_focused() -> void:
	if _opened:
		_shopkeeper.look_at(Shopkeeper.LEAVE_KEY)


func _on_buy_focused(relic_id: String) -> void:
	if _opened:
		_shopkeeper.look_at(relic_id)


func _build_rows(list_node: VBoxContainer) -> void:
	for relic: Dictionary in RelicCatalog.RELIC_LIBRARY:
		list_node.add_child(_build_row(relic))


func _on_buy_pressed(relic_id: String, row: PanelContainer) -> void:
	var before := SaveData.shards
	if not SaveData.purchase_relic(relic_id):
		reject(row)
		_shopkeeper.say(Shopkeeper.Line.CANT_AFFORD)
		return
	payoff(row, before, SaveData.shards, &"chest_open")
	if _all_maxed():
		_shopkeeper.say(Shopkeeper.Line.SOLD_OUT)
	elif _is_maxed(RelicCatalog.by_id(relic_id)):
		_shopkeeper.say(Shopkeeper.Line.MAXED)
	else:
		_shopkeeper.say(Shopkeeper.Line.BOUGHT)


func _is_maxed(relic: Dictionary) -> bool:
	return SaveData.relic_rank(String(relic.id)) >= int(relic.max_ranks)


func _all_maxed() -> bool:
	for relic: Dictionary in RelicCatalog.RELIC_LIBRARY:
		if not _is_maxed(relic):
			return false
	return true


func _build_row(relic: Dictionary) -> PanelContainer:
	var relic_id := String(relic.id)
	var rank := SaveData.relic_rank(relic_id)
	var max_ranks := int(relic.max_ranks)
	var capped := rank >= max_ranks
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", MetaScreen.card_style(
			maxed_color if capped else UiTheme.BORDER_DIM, capped))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", columns_separation)
	row.add_child(columns)

	var chip := STAT_CHIP_SCENE.instantiate() as StatIconChip
	chip.show_stat(String(relic.get("stat", "")))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(chip)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", info_separation)
	columns.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", columns_separation)
	info.add_child(head)
	var title := MetaScreen.label(String(relic.display_name), name_font_size, name_color)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_rank_meter(rank, max_ranks))
	var effect := MetaScreen.label(_effect_line(relic), effect_font_size, effect_color)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(effect)

	if capped:
		columns.add_child(_maxed_stamp())
	else:
		columns.add_child(_buy_button(relic_id, rank, row))
	return row


## «Rango 2/5» y un punto por rango: lleno el comprado, hueco el que falta.
func _rank_meter(rank: int, max_ranks: int) -> HBoxContainer:
	var meter := HBoxContainer.new()
	meter.add_theme_constant_override("separation", pip_gap)
	var caption := MetaScreen.label(rank_format % [rank, max_ranks], rank_font_size, rank_color)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.add_child(caption)
	meter.add_child(Control.new())  # aire entre el texto y los puntos
	for i in max_ranks:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(pip_size, pip_size)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var owned := i < rank
		var box := UiTheme.flat(pip_owned_color if owned else Color.TRANSPARENT, pip_size / 2)
		box.set_border_width_all(pip_border_width)
		box.border_color = UiTheme.INK if owned else pip_empty_border
		pip.add_theme_stylebox_override("panel", box)
		meter.add_child(pip)
	return meter


## Precio del rango siguiente. Si no alcanza, el botón se atenúa y el número
## se pone rojo, pero sigue tomando el foco: apretarlo hace enojar al herrero.
func _buy_button(relic_id: String, rank: int, row: PanelContainer) -> Button:
	var cost := RelicCatalog.next_rank_cost(relic_id, rank)
	var buy := Button.new()
	buy.text = UiTheme.SHARDS_AMOUNT % cost
	buy.custom_minimum_size = buy_button_size
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.add_theme_font_size_override("font_size", price_font_size)
	buy.pressed.connect(_on_buy_pressed.bind(relic_id, row))
	buy.focus_entered.connect(_on_buy_focused.bind(relic_id))
	if SaveData.can_afford(cost):
		UiRoles.primary(buy)
	else:
		UiTheme.style_button(buy, cant_afford_body, true)
		for color_name: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_hover_pressed_color"]:
			buy.add_theme_color_override(color_name, cant_afford_text)
	return buy


## «MÁXIMO» con un check, en el lugar y del ancho del botón de compra.
func _maxed_stamp() -> HBoxContainer:
	var stamp := HBoxContainer.new()
	stamp.custom_minimum_size = buy_button_size
	stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stamp.alignment = BoxContainer.ALIGNMENT_CENTER
	stamp.add_theme_constant_override("separation", maxed_gap)
	var check := TextureRect.new()
	check.texture = maxed_icon
	check.custom_minimum_size = Vector2(maxed_icon_size, maxed_icon_size)
	check.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stamp.add_child(check)
	var done := MetaScreen.label(maxed_text, maxed_font_size, maxed_color)
	done.add_theme_font_override("font", UiTheme.display_font())
	stamp.add_child(done)
	return stamp


## La línea de efecto es una plantilla del catálogo ("Todo el daño %s por
## rango.") rellenada con el texto del monto por rango. Protegida: una fila
## traducida que pierde el %s daría un error de formato en tiempo de
## ejecución y dejaría esa fila en blanco.
func _effect_line(relic: Dictionary) -> String:
	var template := String(relic.description)
	if not template.contains("%s"):
		push_warning("RelicCatalog: description without '%%s' in '%s'" % String(relic.id))
		return template
	return template % String(relic.amount_text)
