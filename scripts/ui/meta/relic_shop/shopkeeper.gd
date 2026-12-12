class_name Shopkeeper
extends Control
## El vendedor de la Armería (Shopkeeper.tscn): un herrero viejo y gruñón,
## personaje propio del juego, a la izquierda de la lista de reliquias, con un
## globo de diálogo sobre la cabeza. La Armería solo le avisa qué pasó
## (say(Shopkeeper.Line.BOUGHT), look_at(id de la reliquia)); las frases, las
## caras, el globo y el movimiento viven aquí y en la escena.
##
## Caras: normal mientras miras, contento unos segundos al comprar y molesto
## cuando no alcanza. Cada cambio de cara lleva un rebote corto desde los pies.
## Frases: cada situación tiene varias y nunca repite la última que dijo de
## esa situación. Mirar una mejora espera a que el foco se quede quieto, y no
## pisa una reacción (compra, no alcanza) mientras dura.
##
## Movimiento: el globo aparece con un golpe corto de escala y opacidad cada
## vez que cambia la frase, y el herrero respira muy despacio mientras la
## pantalla está abierta. Solo scale y modulate.

## Qué le pasó al jugador en la tienda; cada valor tiene sus frases y su cara.
enum Line {
	OPEN, ## Abrió la Armería.
	BOUGHT, ## Compró un rango.
	CANT_AFFORD, ## No le alcanzan las esquirlas.
	MAXED, ## La compra llevó la reliquia a su rango máximo.
	SOLD_OUT, ## Todas las reliquias están al máximo.
	LOOK, ## Está mirando una mejora (frases de look_lines o generic_look_lines).
	LEAVE, ## Está por irse de la Armería (el foco llegó a Volver).
}

## Las caras del herrero.
enum Face { NORMAL, HAPPY, ANGRY }

## Clave de look_at() para despedirse (frases de leave_lines) en vez de
## comentar una mejora.
const LEAVE_KEY := "_leave"

@export_group("Frases")
## Al abrir la Armería.
@export var open_lines: Array[String] = [
	"¿Qué quieres, pequeño superviviente?",
	"Mira sin tocar. Tocar cuesta esquirlas.",
	"Pasa, pero límpiate las botas.",
	"¿Otra vez tú? Ya, mira no más.",
	"Todo recién forjado. Bueno, casi.",
]
## Al mirar una mejora: id de la reliquia (fila de RelicCatalog) -> sus frases.
@export var look_lines: Dictionary[String, Array] = {
	"relic_fury": ["Pega más fuerte. Yo pego más fuerte igual.", "Quema harto. No lo toques con la lengua."],
	"relic_vitality": ["Roble del bueno. Aguanta más que tú.", "Para que dures más de dos minutos."],
	"relic_haste": ["Silba cuando atacas. Bonito, ¿no?", "Rápido como mi paciencia. O sea, poco."],
	"relic_fortune": ["Bigote de la suerte. No preguntes de quién.", "Con esto hasta las cartas te quieren."],
	"relic_stride": ["Para arrancar más rápido. Te va a servir.", "Huele a mar, pero corre igual."],
	"relic_hide": ["Percebes de verdad. Pican, pero protegen.", "Fea, pero te salva el pellejo."],
}
## Al mirar una mejora que no tiene frases propias en look_lines.
@export var generic_look_lines: Array[String] = [
	"Buena elección. Todas son buenas. Son mías.",
	"Eso lo forjé yo. Se nota, ¿cierto?",
]
## Al comprar un rango.
@export var bought_lines: Array[String] = [
	"Trato hecho. No acepto devoluciones.",
	"¡Eso! Vuelve cuando quieras. Con esquirlas.",
	"Buena compra. Te queda mejor que a mí.",
	"Al tiro te lo envuelvo. Ya, listo.",
]
## Cuando las esquirlas no alcanzan.
@export var cant_afford_lines: Array[String] = [
	"Con eso no te vendo ni el polvo.",
	"Aquí no se fía, compadre.",
	"Junta más esquirlas y conversamos.",
	"¿Y las esquirlas? ¿Te las comiste?",
]
## Cuando la compra llevó la reliquia a su rango máximo.
@export var maxed_lines: Array[String] = [
	"Más de eso ya no cabe en ti.",
	"Al máximo. Ni yo le saco más.",
]
## Cuando todas las reliquias están al máximo.
@export var sold_out_lines: Array[String] = [
	"Me dejaste sin mercancía. Largo.",
	"No me queda nada. ¿Contento?",
]
## Cuando está por irse (el foco llegó a Volver).
@export var leave_lines: Array[String] = [
	"Ya, anda. Y no te mueras tan luego.",
	"Vuelve con más esquirlas.",
	"Cierra la puerta al salir.",
]

@export_group("Caras")
## Dibujo del herrero mientras miras.
@export var normal_texture: Texture2D = preload("res://assets/ui/vendor/blacksmith_normal.png")
## Dibujo del herrero contento (compraste).
@export var happy_texture: Texture2D = preload("res://assets/ui/vendor/blacksmith_happy.png")
## Dibujo del herrero molesto (no alcanza).
@export var angry_texture: Texture2D = preload("res://assets/ui/vendor/blacksmith_angry.png")
## Segundos que se queda contento después de una compra.
@export var happy_seconds: float = 2.6
## Segundos que se queda molesto cuando no alcanza.
@export var angry_seconds: float = 2.2
## Segundos que la frase de entrada se queda antes de que mirar una mejora la reemplace.
@export var open_hold_seconds: float = 2.0
## Segundos que el foco debe quedarse en una mejora antes de comentarla.
@export var look_delay: float = 0.45

@export_group("Globo")
## Fondo del globo de diálogo.
@export var bubble_color: Color = UiTheme.PAPER
## Contorno del globo y de su punta.
@export var bubble_border_color: Color = UiTheme.INK
## Color del texto del globo.
@export var text_color: Color = UiTheme.INK
## Tamaño de fuente de la frase, en píxeles (se lee desde el sillón).
@export var text_font_size: int = 23
## Grosor del contorno del globo, en píxeles.
@export var bubble_border_width: int = 4
## Radio de las esquinas del globo, en píxeles.
@export var bubble_radius: int = UiTheme.RADIUS + 4
## Margen interno del globo, en píxeles (lados, arriba/abajo).
@export var bubble_padding: Vector2 = Vector2(18.0, 12.0)
## Sombra dura bajo el globo (desplazamiento en píxeles).
@export var bubble_shadow_offset: Vector2 = Vector2(0.0, 5.0)
## Inclinación del globo, en grados (un sticker pegado un poco chueco).
@export var bubble_tilt_degrees: float = -1.5

@export_group("Animación")
## Escala desde la que aparece el globo al cambiar de frase.
@export var bubble_start_scale: float = 0.88
## Duración de la aparición del globo, en segundos.
@export var bubble_time: float = 0.18
## Aplastado del rebote al cambiar de cara (ancho, alto; 1 = sin rebote).
@export var bounce_squash: Vector2 = Vector2(1.06, 0.93)
## Segundos que tarda en aplastarse al cambiar de cara.
@export var bounce_in_time: float = 0.06
## Segundos que tarda en volver a su forma, con un pequeño rebote.
@export var bounce_out_time: float = 0.24
## Escala vertical máxima del herrero al respirar (1 = quieto).
@export var breath_scale: float = 1.012
## Segundos que tarda en inhalar; exhalar tarda lo mismo.
@export var breath_half_period: float = 1.6

var _face: Face = Face.NORMAL
var _bubble_tween: Tween = null
var _bounce_tween: Tween = null
## Segundos que faltan para que la cara vuelva a normal (0 = ya está normal).
var _face_left: float = 0.0
## Segundos en que una frase nueva de mirar no puede reemplazar a la actual.
var _hold_left: float = 0.0
## Mejora que espera comentario y cuánto falta para comentarla.
var _pending_look: String = ""
var _look_left: float = 0.0
## Última frase dicha por cada situación (clave = Line o id de reliquia).
var _last_pick: Dictionary = {}

@onready var _speech: Control = %Speech
@onready var _bubble: PanelContainer = %Bubble
@onready var _text: Label = %Text
@onready var _tail: Polygon2D = %Tail
@onready var _tail_outline: Line2D = %TailOutline
@onready var _figure_frame: Control = %FigureFrame
@onready var _figure: TextureRect = %Figure


func _ready() -> void:
	_style_bubble()
	_figure.texture = normal_texture
	# El globo crece desde su punta (de donde sale la voz) y el herrero respira
	# y rebota desde los pies; los tamaños los decide el layout.
	_speech.resized.connect(_place_pivots)
	_figure_frame.resized.connect(_place_pivots)
	_place_pivots()
	_breathe()


func _process(delta: float) -> void:
	_hold_left = maxf(_hold_left - delta, 0.0)
	if _face_left > 0.0:
		_face_left -= delta
		if _face_left <= 0.0:
			_set_face(Face.NORMAL)
	if _pending_look.is_empty():
		return
	_look_left -= delta
	if _look_left > 0.0 or _hold_left > 0.0:
		return
	var key := _pending_look
	_pending_look = ""
	var lines: Array = leave_lines if key == LEAVE_KEY else look_lines.get(key, generic_look_lines)
	_show_text(_pick(key, lines))


## El herrero dice una frase de `line` y pone la cara que le toca; el globo
## reaparece con un golpe corto. Llamar otra vez a mitad del golpe lo reinicia.
func say(line: Line) -> void:
	_pending_look = ""
	match line:
		Line.BOUGHT, Line.MAXED, Line.SOLD_OUT:
			_react(Face.HAPPY, happy_seconds)
		Line.CANT_AFFORD:
			_react(Face.ANGRY, angry_seconds)
		Line.OPEN:
			_hold_left = open_hold_seconds
	_show_text(_pick(str(line), _lines_for(line)))


## El jugador dejó el foco en la mejora `relic_id` (o en Volver, con
## LEAVE_KEY): la comenta si el foco se queda quieto look_delay segundos y no
## hay una reacción en curso.
func look_at(relic_id: String) -> void:
	if _hold_left > 0.0 and _face != Face.NORMAL:
		return
	_pending_look = relic_id
	_look_left = look_delay


## La cara que tiene puesta ahora (la lee la sonda de capturas).
func face() -> Face:
	return _face


func _lines_for(line: Line) -> Array:
	match line:
		Line.BOUGHT:
			return bought_lines
		Line.CANT_AFFORD:
			return cant_afford_lines
		Line.MAXED:
			return maxed_lines
		Line.SOLD_OUT:
			return sold_out_lines
		Line.LEAVE:
			return leave_lines
		Line.LOOK:
			return generic_look_lines
	return open_lines


## Una frase al azar de `lines` que no sea la última que salió con `key`.
func _pick(key: String, lines: Array) -> String:
	if lines.is_empty():
		return ""
	var index := randi() % lines.size()
	if lines.size() > 1 and index == int(_last_pick.get(key, -1)):
		index = (index + 1 + randi() % (lines.size() - 1)) % lines.size()
	_last_pick[key] = index
	return String(lines[index])


func _react(face_value: Face, seconds: float) -> void:
	_set_face(face_value)
	_face_left = seconds
	_hold_left = seconds


func _set_face(face_value: Face) -> void:
	if face_value == _face:
		return
	_face = face_value
	match face_value:
		Face.HAPPY:
			_figure.texture = happy_texture
		Face.ANGRY:
			_figure.texture = angry_texture
		_:
			_figure.texture = normal_texture
	_bounce()


## Rebote corto desde los pies: se aplasta un instante y vuelve con un leve
## pasarse. Repetirlo lo reinicia desde la forma normal.
func _bounce() -> void:
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
	_figure_frame.scale = Vector2.ONE
	_bounce_tween = create_tween()
	_bounce_tween.set_ignore_time_scale(true)
	_bounce_tween.tween_property(_figure_frame, "scale", bounce_squash, bounce_in_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(_figure_frame, "scale", Vector2.ONE, bounce_out_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_text(text: String) -> void:
	_text.text = text
	if _bubble_tween != null and _bubble_tween.is_valid():
		_bubble_tween.kill()
	_speech.scale = Vector2.ONE * bubble_start_scale
	_speech.modulate.a = 0.0
	_bubble_tween = create_tween().set_parallel()
	_bubble_tween.set_ignore_time_scale(true)
	_bubble_tween.tween_property(_speech, "scale", Vector2.ONE, bubble_time) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_bubble_tween.tween_property(_speech, "modulate:a", 1.0, bubble_time) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


func _style_bubble() -> void:
	var box := UiTheme.flat(bubble_color, bubble_radius)
	box.border_color = bubble_border_color
	box.set_border_width_all(bubble_border_width)
	box.content_margin_left = bubble_padding.x
	box.content_margin_right = bubble_padding.x
	box.content_margin_top = bubble_padding.y
	box.content_margin_bottom = bubble_padding.y
	UiTheme.add_hard_shadow(box, bubble_shadow_offset)
	_bubble.add_theme_stylebox_override("panel", box)
	_text.add_theme_font_override("font", UiTheme.display_font())
	_text.add_theme_font_size_override("font_size", text_font_size)
	_text.add_theme_color_override("font_color", text_color)
	_tail.color = bubble_color
	_tail_outline.default_color = bubble_border_color
	_tail_outline.width = bubble_border_width
	_speech.rotation_degrees = bubble_tilt_degrees


## Respiración: el herrero se estira apenas hacia arriba y vuelve, sin parar,
## mientras la pantalla esté abierta (el Tween muere con este nodo).
func _breathe() -> void:
	var tween := create_tween().set_loops()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_figure, "scale:y", breath_scale, breath_half_period) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_figure, "scale:y", 1.0, breath_half_period) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _place_pivots() -> void:
	_speech.pivot_offset = Vector2(_tail.position.x, _speech.size.y)
	_figure_frame.pivot_offset = Vector2(_figure_frame.size.x * 0.5, _figure_frame.size.y)
	_figure.pivot_offset = Vector2(_figure.size.x * 0.5, _figure.size.y)
