class_name ShardCounter
extends VBoxContainer
## «ESQUIRLAS GANADAS» de la pantalla de fin (RunEndScreen.tscn > Shards), en
## una columna centrada: el rótulo, el ícono con el número grande (cuenta
## hacia arriba al aparecer) y la nota. Las esquirlas de la partida son las recompensas de las misiones
## que completó; se cobran en el registro de misiones, y la nota lo dice.

@export_group("Textos")
## Rótulo sobre el número.
@export var caption_text: String = "ESQUIRLAS GANADAS"
## Nota bajo el número cuando hay esquirlas por cobrar, con una misión nueva
## y con varias (%d = misiones).
@export var claim_note_singular: String = "Reclámalas en Misiones (1 misión nueva)"
@export var claim_note_format: String = "Reclámalas en Misiones (%d misiones nuevas)"
## Nota bajo el número cuando la partida no completó misiones.
@export var empty_note_text: String = "Completa misiones para ganar esquirlas"

@export_group("Aspecto")
## Lado del ícono de esquirla, en píxeles.
@export var icon_size: float = 64.0
## Tamaño de letra del rótulo, en píxeles.
@export var caption_font_size: int = 20
## Color del rótulo.
@export var caption_color: Color = UiTheme.TEXT_DIM
## Tamaño de letra del número, en píxeles.
@export var number_font_size: int = 60
## Color del número (azul de esquirla: el color de la moneda).
@export var number_color: Color = UiTheme.SHARD_BLUE
## Grosor del contorno de tinta del número, en píxeles.
@export var number_outline: int = 12
## Tamaño de letra de la nota, en píxeles.
@export var note_font_size: int = 19
## Color de la nota.
@export var note_color: Color = UiTheme.TEXT_DIM

@export_group("Cuenta")
## Segundos que tarda el número en subir de 0 a su valor.
@export var count_time: float = 0.6
## Retraso antes de empezar a contar, en segundos.
@export var count_delay: float = 0.35

var _count_tween: Tween = null
var _shown: int = 0

@onready var _icon: TextureRect = %ShardIcon
@onready var _caption: Label = %ShardCaption
@onready var _number: Label = %ShardNumber
@onready var _note: Label = %ShardNote


func _ready() -> void:
	_icon.custom_minimum_size = Vector2.ONE * icon_size
	_caption.text = caption_text
	_caption.add_theme_font_override("font", UiTheme.display_font(1))
	_caption.add_theme_font_size_override("font_size", caption_font_size)
	_caption.add_theme_color_override("font_color", caption_color)
	_number.add_theme_font_override("font", UiTheme.display_font())
	_number.add_theme_font_size_override("font_size", number_font_size)
	_number.add_theme_color_override("font_color", number_color)
	_number.add_theme_color_override("font_outline_color", UiTheme.INK)
	_number.add_theme_constant_override("outline_size", number_outline)
	_note.add_theme_font_size_override("font_size", note_font_size)
	_note.add_theme_color_override("font_color", note_color)


## Muestra `amount` esquirlas de `quests` misiones nuevas y cuenta desde 0.
## Ignora la escala de tiempo: la pantalla abre en pausa y puede caer en hit-stop.
func show_amount(amount: int, quests: int) -> void:
	if quests <= 0:
		_note.text = empty_note_text
	else:
		_note.text = claim_note_singular if quests == 1 else claim_note_format % quests
	if _count_tween != null and _count_tween.is_valid():
		_count_tween.kill()
	# El ancho del número final queda reservado: la fila no se corre mientras cuenta.
	var font := _number.get_theme_font(&"font")
	_number.custom_minimum_size.x = font.get_string_size(str(maxi(amount, 0)),
			HORIZONTAL_ALIGNMENT_LEFT, -1, number_font_size).x
	_set_shown(0)
	if amount <= 0:
		return
	_count_tween = create_tween()
	_count_tween.set_ignore_time_scale(true)
	_count_tween.tween_method(_set_shown, 0, amount, count_time).set_delay(count_delay) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_count_tween.tween_callback(Sfx.play.bind(&"gem_pickup"))


func _set_shown(value: int) -> void:
	_shown = value
	_number.text = str(value)
