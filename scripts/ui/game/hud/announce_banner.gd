class_name AnnounceBanner
extends Label
## Cartel de anuncios arriba al centro. announce() es el aviso normal (jefes,
## altares, eventos, objetos); announce_major() es el de recompensa
## (evoluciones, etapa nueva, supervivencia): dorado, con un golpe de escala y
## más tiempo en pantalla. El HUD los reenvía desde los grupos "hud" y "boss_ui".

@export_group("Aviso normal")
## Color del texto del aviso normal.
@export var normal_color: Color = Color(1.0, 1.0, 1.0)
## Segundos de aparición.
@export var fade_in_time: float = 0.3
## Segundos que el aviso queda en pantalla.
@export var hold_time: float = 2.4
## Segundos de desvanecido.
@export var fade_out_time: float = 0.6
@export_group("Aviso de recompensa")
## Color del texto del aviso de recompensa.
@export var major_color: Color = UiTheme.ACCENT_AMBER
## Segundos de aparición.
@export var major_fade_in_time: float = 0.15
## Segundos que el aviso queda en pantalla.
@export var major_hold_time: float = 3.2
## Segundos de desvanecido.
@export var major_fade_out_time: float = 0.6
## Escala máxima del golpe al aparecer.
@export var major_pop_scale: float = 1.35
## Duración del golpe, en segundos.
@export var major_pop_time: float = 0.4
@export_group("Letra")
## Espacio extra entre letras, en píxeles.
@export var letter_spacing: int = 1
@export_group("Co-op (franja)")
## Tamaño de letra en la franja de la partida, en píxeles.
@export var compact_font_size: int = 17
## Letra mínima en la franja cuando el aviso no cabe, en píxeles; si ni así
## cabe, se corta con «…» (ver StripFit).
@export var compact_min_font_size: int = 14
## Contorno en la franja, en píxeles.
@export var compact_outline_size: int = 5
## Escala máxima del golpe del aviso de recompensa en la franja.
@export var compact_major_pop_scale: float = 1.12
## Fondo de la ficha del cartel en la franja: lo separa de la banda y de las
## vistas de al lado.
@export var compact_back_color: Color = UiTheme.PANEL_BG

var _tween: Tween
## En la franja de co-op (set_compact): una línea que se ajusta al centro.
var _compact: bool = false


func _ready() -> void:
	add_theme_font_override("font", UiTheme.spaced_font(letter_spacing))


## Pasa a la forma de la franja de co-op: una línea al centro de la franja.
## La llama SeamStrip, que ya lo puso en su lugar.
func set_compact() -> void:
	_compact = true
	major_pop_scale = compact_major_pop_scale
	add_theme_font_size_override("font_size", compact_font_size)
	add_theme_constant_override("outline_size", compact_outline_size)
	# La ficha de las chapas de la franja, sin aire arriba ni abajo: la fila
	# de la franja es baja.
	var back := UiTheme.badge_box(compact_back_color)
	back.content_margin_top = 0.0
	back.content_margin_bottom = 0.0
	add_theme_stylebox_override("normal", back)
	pivot_offset = size * 0.5
	resized.connect(func() -> void:
		pivot_offset = size * 0.5
		_fit_compact())
	# El centro de la franja cambia de ancho (barra del jefe, ficha de aviso):
	# el cartel se vuelve a ajustar.
	get_parent_control().resized.connect(_fit_compact)


## Un cartel breve que se desvanece solo.
func announce(message: String) -> void:
	_reset_style()
	text = message
	_fit_compact()
	visible = true
	modulate.a = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, fade_in_time)
	_tween.tween_interval(hold_time)
	_tween.tween_property(self, "modulate:a", 0.0, fade_out_time)
	_tween.tween_callback(hide)


## El cartel de recompensa: color dorado, golpe de escala y más tiempo.
func announce_major(message: String) -> void:
	_reset_style()
	text = message
	_fit_compact()
	add_theme_color_override("font_color", major_color)
	visible = true
	modulate.a = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, major_fade_in_time)
	_tween.tween_interval(major_hold_time)
	_tween.tween_property(self, "modulate:a", 0.0, major_fade_out_time)
	_tween.tween_callback(func() -> void:
		hide()
		# Devuelve el color normal para el próximo anuncio simple.
		_reset_style())
	UiTheme.pop(self, major_pop_scale, major_pop_time)


## Limpia lo que dejó el cartel anterior (el color de recompensa, un golpe de
## escala a medias). Sin esto, un announce() dentro de la ventana de
## announce_major mata la animación que iba a limpiar, y todos los carteles
## siguientes de la partida quedan dorados y un poco agrandados.
func _reset_style() -> void:
	UiTheme.kill_meta_tween(self, &"ui_pop_tween")
	add_theme_color_override("font_color", normal_color)
	scale = Vector2.ONE


## En la franja, el aviso entra en el ancho del centro: achica la letra y, si
## no alcanza, se corta con «…». Cortado, la ficha toma todo ese ancho (un
## Label que recorta no pide ancho propio). La ficha queda centrada y del
## tamaño de su texto: un aviso corto no hereda el ancho del anterior.
func _fit_compact() -> void:
	if not _compact:
		return
	var room := StripFit.room(self)
	StripFit.fit(self, room, compact_font_size, compact_min_font_size)
	custom_minimum_size.x = maxf(room - StripFit.SLACK, 0.0) if clip_text else 0.0
	var half := get_combined_minimum_size() * 0.5
	offset_left = -half.x
	offset_right = half.x
	offset_top = -half.y
	offset_bottom = half.y
