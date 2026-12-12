class_name QuestSummary
extends PanelContainer
## Resumen grande arriba del Registro de misiones (nodo Summary de
## QuestLog.tscn): misiones completadas sobre el total, el saldo de esquirlas
## (%BadgeLabel, al que vuelan las esquirlas al reclamar), las esquirlas que
## esperan en misiones por reclamar y el botón «Reclamar todo», que solo
## aparece con más de una lista.
## El registro le pasa los números (show_counts) y escucha claim_all_pressed;
## el aspecto vive aquí. Sus hijos están en QuestLog.tscn.

## El jugador apretó «Reclamar todo».
signal claim_all_pressed

@export_group("Panel")
## Fondo del resumen (papel de sticker).
@export var panel_color: Color = UiTheme.PAPER
## Contorno del resumen.
@export var border_color: Color = UiTheme.INK
## Grosor del contorno, en píxeles.
@export var border_width: int = 4
## Radio de las esquinas, en píxeles.
@export var corner_radius: int = UiTheme.RADIUS + 2
## Margen interno, en píxeles (lados, arriba/abajo).
@export var padding: Vector2 = Vector2(22.0, 10.0)
## Sombra dura bajo el resumen (desplazamiento en píxeles).
@export var shadow_offset: Vector2 = Vector2(0.0, 5.0)

@export_group("Letras")
## Tamaño de los rótulos chicos (Completadas, Por reclamar), en píxeles.
@export var caption_font_size: int = 16
## Color de los rótulos chicos.
@export var caption_color: Color = Color(UiTheme.INK, 0.7)
## Tamaño de los números grandes, en píxeles.
@export var value_font_size: int = 34
## Color de los números grandes.
@export var value_color: Color = UiTheme.INK
## Tamaño del saldo de esquirlas, en píxeles.
@export var balance_font_size: int = 24
## Tamaño del texto de «Reclamar todo», en píxeles.
@export var claim_all_font_size: int = 20

@export_group("Textos")
## Rótulo sobre las misiones completadas.
@export var completed_caption: String = "Completadas"
## Misiones completadas sobre el total.
@export var completed_format: String = "%d / %d"
## Rótulo sobre las esquirlas por reclamar.
@export var pending_caption: String = "Por reclamar"
## Esquirlas por reclamar.
@export var pending_format: String = "+%d"
## Botón que reclama todas las misiones listas.
@export var claim_all_text: String = "Reclamar todo"

@onready var _completed_caption: Label = %CompletedCaption
@onready var _completed_value: Label = %CompletedValue
@onready var _pending_caption: Label = %PendingCaption
@onready var _pending_value: Label = %PendingValue
@onready var _pending_icon: TextureRect = %PendingIcon
@onready var _balance: Label = %BadgeLabel
@onready var _balance_icon: TextureRect = %BalanceIcon
@onready var _claim_all: Button = %ClaimAllButton


func _ready() -> void:
	var box := UiTheme.flat(panel_color, corner_radius)
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	UiTheme.add_hard_shadow(box, shadow_offset)
	add_theme_stylebox_override("panel", box)
	for caption: Label in [_completed_caption, _pending_caption]:
		_style(caption, caption_font_size, caption_color)
	for value: Label in [_completed_value, _pending_value]:
		_style(value, value_font_size, value_color)
	_completed_caption.text = completed_caption
	_pending_caption.text = pending_caption
	_balance.add_theme_font_size_override("font_size", balance_font_size)
	_claim_all.text = claim_all_text
	UiRoles.primary(_claim_all)
	_claim_all.add_theme_font_size_override("font_size", claim_all_font_size)
	_claim_all.pressed.connect(claim_all_pressed.emit)


## Pinta los números: `completed` de `total` misiones completadas, `pending`
## esquirlas esperando en `claimable` misiones listas.
func show_counts(completed: int, total: int, pending: int, claimable: int) -> void:
	_completed_value.text = completed_format % [completed, total]
	_pending_value.text = pending_format % pending
	_pending_value.modulate.a = 1.0 if pending > 0 else 0.45
	_pending_icon.modulate.a = _pending_value.modulate.a
	var show_claim_all := claimable > 1
	_claim_all.visible = show_claim_all
	_claim_all.focus_mode = Control.FOCUS_ALL if show_claim_all else Control.FOCUS_NONE


## El botón «Reclamar todo», o null si está oculto.
func claim_all_button() -> Button:
	return _claim_all if _claim_all.visible else null


## El icono del saldo: ahí aterrizan las esquirlas al reclamar.
func balance_target() -> Control:
	return _balance_icon


## Centro del icono de las esquirlas por reclamar, en coordenadas de
## pantalla: de ahí salen las que no tienen tarjeta a la vista.
func pending_center() -> Vector2:
	return _pending_icon.get_global_rect().get_center()


func _style(label: Label, font_size: int, color: Color) -> void:
	label.add_theme_font_override("font", UiTheme.display_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
