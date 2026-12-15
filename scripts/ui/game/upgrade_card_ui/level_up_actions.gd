class_name LevelUpActions
extends HBoxContainer
## Fila de botones bajo las cartas de subida de nivel (nodo Actions de
## UpgradeCardUI.tscn): Rerolear (vuelve a sortear la oferta), Saltar (cierra
## sin elegir) y Destruir (borra una carta de algo que NO tienes: esa arma o
## ese tomo no vuelve a salir en la incursión). Cada botón cobra puntos del
## raider que elige, con precios independientes: el primer uso es gratis y
## cada uso sube el precio del siguiente según `prices`, hasta agotarse.
## Los usos se cuentan por raider y por incursión (meta del cuerpo).
## Esta fila solo cobra y dibuja; qué hace cada botón lo decide UpgradeCardUI.

signal reroll_pressed
signal skip_pressed
signal banish_pressed

const REROLL: StringName = &"reroll"
const SKIP: StringName = &"skip"
const BANISH: StringName = &"banish"
## Meta del raider con los usos de cada botón en esta incursión.
const USES_META: StringName = &"level_up_action_uses"

@export_group("Precios")
## Precio de cada uso, en orden: el primero es gratis y el último es el tope.
## Cuantas entradas haya, tantos usos tiene cada botón (10 = máximo 10).
@export var prices: Array[int] = [0, 25, 50, 90, 140, 200, 270, 340, 420, 500]

@export_group("Textos")
## Nombre de cada botón (texto para el jugador).
@export var reroll_text: String = "Rerolear"
@export var skip_text: String = "Saltar"
@export var banish_text: String = "Destruir"
## Texto del botón Destruir mientras se elige qué carta destruir.
@export var banish_cancel_text: String = "Cancelar"
## Cómo se muestra el precio junto al nombre (%s = nombre, %d = puntos).
@export var price_template: String = "%s · %d pts"
## Precio cero.
@export var free_template: String = "%s · gratis"
## Usos agotados.
@export var exhausted_template: String = "%s · agotado"

var _reroll: Button = null
var _skip: Button = null
var _banish: Button = null


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	alignment = BoxContainer.ALIGNMENT_CENTER
	_reroll = _make_button(reroll_pressed)
	_skip = _make_button(skip_pressed)
	_banish = _make_button(banish_pressed)
	UiRoles.secondary(_reroll)
	UiRoles.secondary(_skip)
	UiRoles.danger(_banish)


func _make_button(on_press: Signal) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(220.0, 52.0)
	button.pressed.connect(func() -> void: on_press.emit())
	add_child(button)
	return button


## Los botones, en orden (para enlazar el foco con las cartas).
func buttons() -> Array[Button]:
	return [_reroll, _skip, _banish]


## Redibuja precios y estados para `player`. `can_banish` dice si hay alguna
## carta destruible en pantalla; `banish_mode`, si se está eligiendo cuál.
func refresh(player: Node, can_banish: bool, banish_mode: bool) -> void:
	_paint(_reroll, reroll_text, player, REROLL, not banish_mode)
	_paint(_skip, skip_text, player, SKIP, not banish_mode)
	if banish_mode:
		_banish.text = banish_cancel_text
		_banish.disabled = false
	else:
		_paint(_banish, banish_text, player, BANISH, can_banish)


func _paint(button: Button, label: String, player: Node, action: StringName,
		usable: bool) -> void:
	var price := price_of(player, action)
	if price < 0:
		button.text = exhausted_template % label
	elif price == 0:
		button.text = free_template % label
	else:
		button.text = price_template % [label, price]
	button.disabled = not usable or not can_afford(player, action)


## Lo que cuesta el próximo uso de `action` para `player`, o -1 si ya no
## quedan usos.
func price_of(player: Node, action: StringName) -> int:
	var used := _uses(player).get(action, 0) as int
	if used >= prices.size():
		return -1
	return prices[used]


func can_afford(player: Node, action: StringName) -> bool:
	var price := price_of(player, action)
	if price < 0 or player == null:
		return false
	return price == 0 or int(player.get("points")) >= price


## Cobra el próximo uso de `action` a `player` y lo cuenta. false si no
## quedan usos o no le alcanzan los puntos (entonces no cobra nada).
func charge(player: Node, action: StringName) -> bool:
	if not can_afford(player, action):
		return false
	var price := price_of(player, action)
	if price > 0 and not bool(player.call("spend_points", price)):
		return false
	var uses := _uses(player)
	uses[action] = (uses.get(action, 0) as int) + 1
	player.set_meta(USES_META, uses)
	return true


static func _uses(player: Node) -> Dictionary:
	if player == null or not player.has_meta(USES_META):
		return {}
	return player.get_meta(USES_META) as Dictionary
