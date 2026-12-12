extends MetaScreen
## Registro de misiones (GDD 8), abierto desde la tarjeta Misiones del menú.
## Arriba un resumen grande (%Summary: completadas, saldo, esquirlas por
## reclamar y «Reclamar todo»), debajo las categorías como pestañas con icono
## (%Tabs: Para reclamar, Bajas, Jefes… según QuestTypes) y la lista de la
## categoría elegida: cada misión de QuestCatalog como una tarjeta sticker
## (QuestCard.tscn). En cada categoría van primero las listas para reclamar,
## luego las que siguen en curso y al final las reclamadas, atenuadas.
##
## Navegación: L1/R1 (Q/E en teclado) cambian de categoría desde cualquier
## parte; con la cruceta, arriba desde la lista sube a las pestañas, y
## izquierda/derecha sobre ellas también cambian. El foco empieza en la
## primera misión para reclamar.
##
## Reclamar: cae el sello «¡COMPLETADA!», las esquirlas vuelan al saldo
## (%ClaimFx), el saldo cuenta y la tarjeta se va a las completadas. SaveData
## acredita y guarda al instante, antes de la animación.

const CARD_SCENE: PackedScene = preload("res://scenes/ui/meta/QuestCard.tscn")
## Id de la pestaña de misiones para reclamar (no es un tipo de QuestTypes).
const CLAIMABLE_TAB := "claimable"
## Acciones del Input Map que cambian de categoría.
const TAB_PREV_ACTION := &"ui_tab_prev"
const TAB_NEXT_ACTION := &"ui_tab_next"

@export_group("Pestañas")
## Nombre de la pestaña de misiones listas para reclamar.
@export var claimable_title: String = "Para reclamar"
## Icono de la pestaña de misiones listas para reclamar.
@export var claimable_icon: Texture2D = preload("res://assets/ui/icons/quests/quest_tab_claim.svg")
## Indicación de L1/R1 bajo Volver.
@export var tabs_hint_text: String = "Categoría"

@export_group("Entrada")
## Espera entre la primera tarjeta y la segunda al abrir, en segundos.
@export var card_stagger: float = 0.06
## Cuánto se acorta cada espera respecto de la anterior (1 = todas iguales).
@export_range(0.5, 1.0) var card_stagger_shrink: float = 0.8
## Desde esta tarjeta todas llegan juntas: las de más abajo no se ven al abrir.
@export var card_stagger_cap: int = 6

## Categoría elegida (CLAIMABLE_TAB o un id de QuestTypes).
var _tab: String = ""
## True mientras corre la animación de reclamar: no se reclama otra ni se
## cambia de categoría hasta que termina.
var _claiming: bool = false

@onready var _summary: QuestSummary = %Summary
@onready var _tabs: QuestTabs = %Tabs
@onready var _fx: QuestClaimFx = %ClaimFx


func _ready() -> void:
	_tabs.tab_chosen.connect(_on_tab_chosen)
	_summary.claim_all_pressed.connect(_on_claim_all_pressed)
	super()
	if _row_buttons().is_empty() and _tabs.selected_button() != null:
		_tabs.selected_button().grab_focus()


## Con el foco en «Reclamar todo», arriba/abajo mueven el foco y no desplazan
## la lista (MetaScreen desplaza cuando no hay botones de fila).
func _input(event: InputEvent) -> void:
	var claim_all := _summary.claim_all_button()
	if claim_all != null and get_viewport().gui_get_focus_owner() == claim_all:
		return
	super(event)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	var direction := 0
	if event.is_action_pressed(TAB_PREV_ACTION):
		direction = -1
	elif event.is_action_pressed(TAB_NEXT_ACTION):
		direction = 1
	if direction == 0 or _claiming:
		return
	get_viewport().set_input_as_handled()
	var was_on_tabs := _tabs.owns(get_viewport().gui_get_focus_owner())
	_tabs.step(direction)
	var buttons := _row_buttons()
	if was_on_tabs or buttons.is_empty():
		_tabs.selected_button().grab_focus()
	else:
		buttons[0].grab_focus()


func _extra_hints() -> Array:
	return [[[String(TAB_PREV_ACTION), String(TAB_NEXT_ACTION)], tabs_hint_text]]


func _slides_in() -> bool:
	return false


## Entrada al abrir: las tarjetas llegan una tras otra con esperas que se
## acortan, y desde card_stagger_cap todas juntas. El resumen, las pestañas y
## Volver ya están ahí: una sola entrada por pantalla. Es decorativa: el foco
## y los botones funcionan desde el primer frame.
func play_entrance() -> void:
	var index := 0
	for child: Node in _list.get_children():
		var card := child as QuestCard
		if card != null:
			card.play_entrance(MenuNav.stagger_delay(index, card_stagger,
				card_stagger_cap, card_stagger_shrink))
			index += 1


func _build_rows(list_node: VBoxContainer) -> void:
	var by_tab := _sort_quests()
	var tab_rows: Array[Dictionary] = []
	var claimable: Array = by_tab.get(CLAIMABLE_TAB, [])
	if not claimable.is_empty():
		tab_rows.append({"id": CLAIMABLE_TAB, "title": claimable_title,
			"icon": claimable_icon, "badge": claimable.size()})
	for type_id: String in QuestTypes.ids():
		var rows: Array = by_tab.get(type_id, [])
		if rows.is_empty():
			continue
		var ready := rows.filter(func(row: Dictionary) -> bool:
			return row.state == QuestCard.State.CLAIMABLE).size()
		tab_rows.append({"id": type_id, "title": QuestTypes.title(type_id),
			"icon": QuestTypes.texture(type_id), "badge": ready})
	_tabs.set_tabs(tab_rows)
	if _tab.is_empty() or not by_tab.has(_tab):
		_tab = _tabs.selected_id()
	_tabs.select(_tab)
	_show_summary(by_tab)
	for row: Dictionary in by_tab.get(_tab, []):
		var card: QuestCard = CARD_SCENE.instantiate()
		list_node.add_child(card)
		card.show_quest(row.quest, row.state, SaveData.stat(String(row.quest.stat)))
		card.claim_pressed.connect(_on_claim_pressed.bind(card))


## Cada misión en su pestaña (id -> filas {quest, state}), en el orden de la
## lista: listas para reclamar, en curso y reclamadas. Las listas para
## reclamar van además en CLAIMABLE_TAB.
func _sort_quests() -> Dictionary:
	var by_tab: Dictionary = {}
	for state: QuestCard.State in [QuestCard.State.CLAIMABLE,
			QuestCard.State.IN_PROGRESS, QuestCard.State.CLAIMED]:
		for quest: Dictionary in QuestCatalog.QUEST_LIBRARY:
			if _state_of(String(quest.id)) != state:
				continue
			var row := {"quest": quest, "state": state}
			var type_id := QuestTypes.type_of(String(quest.stat))
			if not by_tab.has(type_id):
				by_tab[type_id] = []
			by_tab[type_id].append(row)
			if state == QuestCard.State.CLAIMABLE:
				if not by_tab.has(CLAIMABLE_TAB):
					by_tab[CLAIMABLE_TAB] = []
				by_tab[CLAIMABLE_TAB].append(row)
	return by_tab


func _state_of(quest_id: String) -> QuestCard.State:
	if SaveData.is_quest_claimed(quest_id):
		return QuestCard.State.CLAIMED
	if SaveData.is_quest_completed(quest_id):
		return QuestCard.State.CLAIMABLE
	return QuestCard.State.IN_PROGRESS


func _show_summary(by_tab: Dictionary) -> void:
	var completed := 0
	for quest: Dictionary in QuestCatalog.QUEST_LIBRARY:
		if _state_of(String(quest.id)) != QuestCard.State.IN_PROGRESS:
			completed += 1
	var pending := 0
	var claimable: Array = by_tab.get(CLAIMABLE_TAB, [])
	for row: Dictionary in claimable:
		pending += int(row.quest.reward)
	_summary.show_counts(completed, QuestCatalog.QUEST_LIBRARY.size(), pending,
			claimable.size())


## Agrega las pestañas y «Reclamar todo» al ciclo del control de MetaScreen:
## arriba desde la primera misión sube a la pestaña elegida, abajo desde
## Volver también, y desde las pestañas arriba va a «Reclamar todo» (o a
## Volver si está oculto).
func _link_row_focus() -> Array[Button]:
	var buttons := super()
	var chip := _tabs.selected_button()
	if chip == null:
		return buttons
	var first: Control = buttons[0] if not buttons.is_empty() else _back_button
	var claim_all := _summary.claim_all_button()
	_tabs.link_vertical(claim_all if claim_all != null else _back_button, first)
	MenuFocus.wire(first, SIDE_TOP, chip)
	MenuFocus.wire(_back_button, SIDE_BOTTOM, claim_all if claim_all != null else chip)
	if claim_all != null:
		MenuFocus.wire(claim_all, SIDE_TOP, _back_button)
		MenuFocus.wire(claim_all, SIDE_BOTTOM, chip)
	return buttons


func _on_tab_chosen(tab_id: String) -> void:
	if _claiming:
		_tabs.select(_tab)
		return
	_tab = tab_id
	rebuild()
	_scroll.scroll_vertical = 0


func _on_claim_pressed(quest_id: String, card: QuestCard) -> void:
	_claim([quest_id], [card])


func _on_claim_all_pressed() -> void:
	var ids: Array[String] = []
	for quest: Dictionary in QuestCatalog.QUEST_LIBRARY:
		if _state_of(String(quest.id)) == QuestCard.State.CLAIMABLE:
			ids.append(String(quest.id))
	var cards: Array[QuestCard] = []
	for child: Node in _list.get_children():
		var card := child as QuestCard
		if card != null and card.state() == QuestCard.State.CLAIMABLE:
			cards.append(card)
	_claim(ids, cards)


## El pago: SaveData acredita y guarda todo de una vez; después cae el sello
## en cada tarjeta a la vista, las esquirlas vuelan al saldo (que cuenta
## cuando llega la primera), las tarjetas se van y la lista se rearma.
func _claim(ids: Array[String], cards: Array[QuestCard]) -> void:
	if _claiming:
		return
	var before := SaveData.shards
	var paid := 0
	for quest_id: String in ids:
		paid += SaveData.claim_quest(quest_id)
	if paid <= 0:
		return
	_claiming = true
	var origins: Array[Vector2] = []
	var leave_time := 0.0
	var visible_area := _scroll.get_global_rect()
	for card: QuestCard in cards:
		card.stamp()
		leave_time = maxf(leave_time, card.leave_time)
		# Las esquirlas solo salen de tarjetas a la vista; las demás pagan
		# desde el resumen.
		if visible_area.has_point(card.reward_center()):
			origins.append(card.reward_center())
	if origins.is_empty():
		origins.append(_summary.pending_center())
	# claim_quest ya avisó el saldo nuevo; el contador vuelve al de antes y
	# cuenta cuando llega la primera esquirla.
	var after := SaveData.shards
	set_badge_count(before)
	var flight := _fx.fly(origins, _summary.balance_target(), func() -> void:
		Sfx.play(&"gem_pickup")
		_count_balance(before, after))
	var sequence := create_tween()
	sequence.set_ignore_time_scale(true)
	sequence.tween_interval(flight)
	for card: QuestCard in cards:
		sequence.tween_callback(card.leave)
	sequence.tween_interval(leave_time)
	sequence.tween_callback(_finish_claim)


## Rearma la lista con la tarjeta ya en las completadas. El foco sigue en la
## siguiente misión para reclamar; sin ninguna, va a la pestaña elegida.
func _finish_claim() -> void:
	_claiming = false
	rebuild()
	var buttons := _row_buttons()
	var focus_owner := get_viewport().gui_get_focus_owner()
	if buttons.has(focus_owner):
		return
	if not buttons.is_empty():
		buttons[0].grab_focus()
	elif _tabs.selected_button() != null:
		_tabs.selected_button().grab_focus()
