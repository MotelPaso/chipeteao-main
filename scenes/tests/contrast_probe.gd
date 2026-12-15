extends Node
## Prueba de contraste de la UI medida por código (WCAG 2): cada texto contra
## el fondo sobre el que se dibuja. Cubre las cartas de nivel de cada rareza y
## tipo (también apagadas, cuando otra tiene el foco) y la chapa del detalle
## de la Colección con cada rareza. Una línea por par y al final el total.
##   godot --headless res://scenes/tests/ContrastProbe.tscn
## Umbrales: TEXT_MIN para el texto y NAME_MIN para el nombre de una mejora.

const CARD_SCENE: PackedScene = preload("res://scenes/ui/upgrade_card_ui/UpgradeCard.tscn")
const DETAIL_SCENE: PackedScene = preload(
		"res://scenes/ui/meta/collection/CollectionDetail.tscn")
## Contraste mínimo del texto común y del nombre de una mejora.
const TEXT_MIN := 4.5
const NAME_MIN := 7.0

var _fails: int = 0
var _checks: int = 0


func _ready() -> void:
	await _check_cards()
	await _check_collection_captions()
	print("ContrastProbe: %d checks, %d fails" % [_checks, _fails])
	await get_tree().process_frame
	get_tree().quit(1 if _fails > 0 else 0)


func _check_cards() -> void:
	var card := CARD_SCENE.instantiate() as UpgradeCard
	add_child(card)
	await get_tree().process_frame
	var items: Array[Dictionary] = []
	for tier: Dictionary in Rarity.TIERS:
		items.append({"entry": {"kind": "stat", "target": "weapon/Boomerang",
				"effects": [{"stat": "damage"}]}, "rarity": tier, "title": "x",
				"description": "y"})
	items.append({"entry": {"kind": "new_weapon", "weapon_id": "dart_pistol", "is_new": true},
			"rarity": Rarity.BASE, "title": "x", "description": "y"})
	items.append({"entry": {"kind": "tome", "tome_id": "tome_haste", "is_new": true},
			"rarity": Rarity.BASE, "title": "x", "description": "y"})
	for item: Dictionary in items:
		card.show_rolled(item, 0)
		_card_pairs(card, String(item.rarity.name) + "/" + String(item.entry.kind))
	card.show_choice({"title": "x", "description": "y"}, "")
	_card_pairs(card, "choice/default")
	card.queue_free()


func _card_pairs(card: UpgradeCard, tag: String) -> void:
	var body: Color = (card.get("_style") as StyleBoxFlat).bg_color
	var dim: Color = card.unlit_modulate
	var title := (card.get("_title_label") as Label).get_theme_color("font_color")
	var desc := (card.get("_desc_label") as Label).get_theme_color("font_color")
	_expect("card %s title" % tag, title, body, NAME_MIN)
	_expect("card %s desc" % tag, desc, body, TEXT_MIN)
	_expect("card %s title dimmed" % tag, title * dim, body * dim, NAME_MIN)
	_expect("card %s desc dimmed" % tag, desc * dim, body * dim, TEXT_MIN)
	_expect("card %s ribbon" % tag, card.ribbon_text_color, UiTheme.INK, TEXT_MIN)
	_expect("card %s weapon" % tag, card.weapon_text_color, UiTheme.INK, TEXT_MIN)


func _check_collection_captions() -> void:
	var detail := DETAIL_SCENE.instantiate()
	add_child(detail)
	await get_tree().process_frame
	var tint_share: float = detail.get("caption_tint")
	var text: Color = detail.get("caption_text_color")
	for tier: Dictionary in Rarity.TIERS:
		# La Colección oscurece el color de la rareza para sus entradas.
		var tint := (tier.color as Color).darkened(0.25)
		var bg := UiTheme.PAPER.lerp(tint, tint_share)
		_expect("collection caption %s" % tier.name, text, bg, TEXT_MIN)
	detail.queue_free()


func _expect(label: String, fg: Color, bg: Color, minimum: float) -> void:
	_checks += 1
	var value := ratio(fg, bg)
	var ok := value >= minimum
	if not ok:
		_fails += 1
	print("Contrast: %s %.2f (min %.1f) %s" % [label, value, minimum, "ok" if ok else "FAIL"])


## Contraste WCAG 2 entre dos colores opacos (1 a 21).
static func ratio(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	return 0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b)


static func _channel(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
