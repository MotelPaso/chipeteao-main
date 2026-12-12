class_name DetailPanel
extends PanelContainer
## Base de los paneles de detalle de los menús (CharacterDetail en el
## selector, CollectionDetail en la Colección): el marco con borde del color
## de lo que se muestra y la entrada corta del contenido nuevo al cambiar.
## Cada panel hijo llena su contenido y llama a _tint_border y _play_swap.
##
## La escena trae Body (Control, no contenedor) con Body/Content
## (VBoxContainer) adentro: Content se desliza dentro de Body sin pelear con
## el layout.

@export_group("Panel")
## Cuánto se oscurece el color de lo que se muestra para el borde (0-1).
@export_range(0.0, 1.0) var border_darken: float = 0.2
## Margen interior del panel (horizontal, vertical), en píxeles.
@export var panel_margin: Vector2 = Vector2(16.0, 14.0)

@export_group("Movimiento")
## Píxeles que se desliza el contenido al cambiar (0 = solo fundido).
@export var slide_distance: float = 14.0
## Alfa (0-1) desde el que funde el contenido al cambiar.
@export_range(0.0, 1.0) var fade_from: float = 0.0
## Duración (segundos) del cambio.
@export var swap_time: float = 0.18

var _style: StyleBoxFlat = null
var _swap_tween: Tween = null

@onready var _body: Control = $Body
@onready var _content: VBoxContainer = $Body/Content


func _ready() -> void:
	_style = UiTheme.panel(UiTheme.PANEL_BG, UiTheme.BORDER_DIM,
			panel_margin.x, panel_margin.y)
	add_theme_stylebox_override("panel", _style)
	# Content toma el tamaño de Body, y Body copia su alto mínimo para que el
	# panel nunca quede más chico que su contenido.
	_body.resized.connect(_fit_content)
	_content.minimum_size_changed.connect(_fit_content)
	_fit_content()


## Pone el borde del panel del color `tint`, oscurecido por border_darken.
func _tint_border(tint: Color) -> void:
	_style.border_color = tint.darkened(border_darken)


## Entrada del contenido nuevo. Si llega otro cambio a medio camino, sigue
## desde donde va en vez de volver a empezar: recorrer cartas rápido con el
## control no hace parpadear el panel.
func _play_swap() -> void:
	var running := _swap_tween != null and _swap_tween.is_valid() \
			and _swap_tween.is_running()
	if running:
		_swap_tween.kill()
	else:
		_content.modulate.a = fade_from
		_content.position.x = slide_distance
	_swap_tween = create_tween().set_parallel()
	_swap_tween.set_ignore_time_scale(true)
	_swap_tween.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_property(_content, "modulate:a", 1.0, swap_time)
	_swap_tween.tween_property(_content, "position:x", 0.0, swap_time)


func _fit_content() -> void:
	if not is_inside_tree():
		return
	_body.custom_minimum_size.y = _content.get_combined_minimum_size().y
	_content.size = _body.size
