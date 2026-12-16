class_name LobsterEntranceOverlay
extends CanvasLayer
## Lo que la cinemática de la Langosta Azul dibuja encima de la imagen (nodo
## Overlay de LobsterEntrance.tscn): las franjas de cine, el destello del
## corte, el AGUA que inunda la pantalla en el rapto y el VÓRTICE por el que
## cae el equipo (nodo Flood, con flood_cover.gdshader), el CARTEL con su
## nombre y la indicación de saltar. La cinemática dice qué mostrar y cuándo;
## cómo se ve vive aquí y en los nodos de la escena.
## El cartel es una tarjeta como las del menú principal: un marco de color
## con contorno de tinta y sombra dura, apenas girado. Entra como un SELLO:
## una franja de luz cruza la pantalla, la tarjeta cae desde grande y rebota,
## y debajo se asoma una etiqueta de tinta con su título. Solo gira el MARCO
## (nodo CardFrame): el texto no es hijo suyo y queda siempre recto.

## La tarjeta terminó de caer: el golpe del sello.
signal card_landed

@export_group("Franjas de cine")
## Alto de cada franja negra, como fracción del alto de la pantalla.
@export_range(0.0, 0.3) var bar_height_ratio: float = 0.1
## Segundos que tardan las franjas en entrar y en irse.
@export var bar_seconds: float = 0.55

@export_group("Cartel")
## Texto de la etiqueta bajo su nombre.
@export var subtitle_text: String = "Reina del Cementerio de barcos"
## Color del marco de la tarjeta.
@export var card_color: Color = UiTheme.SHARD_BLUE
## Giro del marco, en grados (el texto no gira).
@export var card_tilt_degrees: float = -2.0
## Grosor del contorno de tinta, en píxeles.
@export var card_border_width: int = 6
## Radio de las esquinas, en píxeles.
@export var card_corner_radius: int = 20
## Sombra dura de la tarjeta (desplazamiento en píxeles).
@export var card_shadow_offset: Vector2 = Vector2(0.0, 10.0)
## Segundos que tarda la tarjeta en caer sobre la pantalla.
@export var card_pop_seconds: float = 0.13
## Escala desde la que cae (1 = sin crecer; más de 1 = viene desde la cámara).
@export var card_pop_from: float = 2.6
## Escala a la que se aplasta al caer y segundos que tarda en rebotar.
@export var card_squash: float = 0.9
@export var card_settle_seconds: float = 0.16
## Segundos después de caer en que asoma la etiqueta y lo que tarda en entrar.
@export var tag_delay: float = 0.1
@export var tag_pop_seconds: float = 0.2
## Giro de la etiqueta, en grados.
@export var tag_tilt_degrees: float = 3.0
## Segundos que tarda el cartel en irse cuando la cinemática lo saca.
@export var card_out_seconds: float = 0.18

@export_group("Franja de luz del cartel")
## Color de la franja que cruza la pantalla justo antes de la tarjeta.
@export var streak_color: Color = Color(0.92, 0.98, 1.0)
## Segundos que tarda en cruzar y en apagarse.
@export var streak_in_seconds: float = 0.07
@export var streak_fade_seconds: float = 0.3

@export_group("Agua en la pantalla")
## Segundo del rapto en que el agua empieza a subir por la pantalla.
@export var flood_from: float = 4.4
## Sonido de la pantalla que se inunda (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var flood_sfx: StringName = &"abduction_flood"
## Segundos que tarda el agua en volverse un vórtice cuando ya tapó la pantalla.
@export var vortex_in_seconds: float = 0.3
## Sonido de la caída por el vórtice (fila de Sfx.SOUND_LIBRARY; vacío = ninguno).
@export var vortex_sfx: StringName = &"abduction_dive"
## Segundos que tarda el vórtice en abrirse desde el centro con el primer plano del fondo del mar.
@export var uncover_seconds: float = 0.45

@export_group("Saltar")
## Segundos desde el corte hasta que aparece la indicación de saltar: el rapto va primero.
@export var skip_hint_delay: float = 1.2
## Opacidad (0-1) de la placa de tinta detrás de la indicación de saltar: sin ella no se lee sobre la arena clara.
@export_range(0.0, 1.0) var skip_plate_alpha: float = 0.55
## Píxeles que esa placa sobresale alrededor de la indicación.
@export var skip_plate_margin: float = 8.0

@export_group("Destello")
## Color de los destellos a pantalla completa.
@export var flash_color: Color = Color(0.86, 0.96, 1.0)
## Opacidad del destello del corte (0-1).
@export_range(0.0, 1.0) var cut_flash_alpha: float = 0.25
## Segundos que dura el destello del corte.
@export var cut_flash_seconds: float = 0.14
## Opacidad del destello con que termina la entrada (0-1).
@export_range(0.0, 1.0) var end_flash_alpha: float = 0.8
## Opacidad de ese destello cuando la cámara ya volvió sola a la del raider (0-1).
@export_range(0.0, 1.0) var return_flash_alpha: float = 0.3
## Segundos que dura el destello del final.
@export var end_flash_seconds: float = 0.4

## True mientras muestra el cartel y la indicación de una entrada.
var _staged: bool = false
var _card_shown: bool = false
## Segundo de la entrada en que se abrió (el corte); -1 hasta el primer frame.
var _opened_at: float = -1.0
var _flash_tween: Tween = null
var _card_tween: Tween = null
var _streak_tween: Tween = null
var _bar_tween: Tween = null
var _skip_plate: StyleBoxFlat = null
## Cuánto de su alto muestran las franjas ahora (0-1).
var _bars: float = 0.0
## True mientras el agua tapa la pantalla entera.
var _covered: bool = false
var _flood_sounded: bool = false
var _vortex_sounded: bool = false
## Segundo del fondo del mar en que la pantalla empezó a destaparse (< 0 = sigue tapada).
var _uncover_from: float = -1.0

@onready var _card: Control = %Card
@onready var _card_frame: Panel = %CardFrame
@onready var _title: Label = %Title
@onready var _tag: Control = %Tag
@onready var _tag_frame: Panel = %TagFrame
@onready var _subtitle: Label = %Subtitle
@onready var _streak: ColorRect = %Streak
@onready var _bar_top: ColorRect = %BarTop
@onready var _bar_bottom: ColorRect = %BarBottom
@onready var _skip_hint: BoxContainer = %SkipHint
@onready var _skip_bar: ProgressBar = %SkipBar
@onready var _flash: ColorRect = %Flash
@onready var _flood: ColorRect = %Flood


func _ready() -> void:
	visible = false
	var style := UiTheme.flat(card_color, card_corner_radius)
	style.border_color = UiTheme.INK
	style.set_border_width_all(card_border_width)
	UiTheme.add_hard_shadow(style, card_shadow_offset)
	_card_frame.add_theme_stylebox_override("panel", style)
	_title.add_theme_font_override("font", UiTheme.display_font())
	_title.add_theme_color_override("font_color", UiTheme.INK)
	var tag_style := UiTheme.flat(UiTheme.INK, roundi(card_corner_radius * 0.5))
	_tag_frame.add_theme_stylebox_override("panel", tag_style)
	_subtitle.add_theme_font_override("font", UiTheme.display_font())
	_subtitle.add_theme_color_override("font_color", UiTheme.PAPER)
	_card.visible = false
	_tag.visible = false
	_flood.visible = false
	_streak.color = Color(streak_color, 0.0)
	_skip_plate = UiTheme.flat(Color(UiTheme.INK, skip_plate_alpha),
			roundi(card_corner_radius * 0.5))
	_skip_hint.draw.connect(_draw_skip_plate)
	_card.resized.connect(_center_pivots)
	_tag.resized.connect(_center_pivots)
	_center_pivots()
	_set_bars(0.0)


## Arma la indicación de saltar: `action` es la acción ya resuelta para el
## primer jugador y `text` lo que dice al lado.
func set_skip_hint(action: String, text: String,
		device: int = InputHints.FOLLOW_LAST) -> void:
	_skip_hint.add_child(InputHints.build([[action, text]], device))
	_skip_hint.move_child(_skip_bar, -1)


## El corte: desde aquí hay entrada en pantalla. Entran las franjas, quedan
## listos el cartel (aún sin mostrar) y la indicación de saltar, y va el
## destello del corte.
func open(title: String) -> void:
	_title.text = title
	_subtitle.text = subtitle_text
	_card.visible = false
	_tag.visible = false
	_card_shown = false
	_staged = true
	_opened_at = -1.0
	_flood_sounded = false
	_vortex_sounded = false
	_uncover_from = -1.0
	_skip_hint.visible = false
	visible = true
	_slide_bars(1.0)
	_flash_to(cut_flash_alpha, cut_flash_seconds)


## Un frame de la entrada: lleva `elapsed` segundos, el cartel entra en el
## segundo `title_at` y la acción de saltar va mantenida `skip` (0-1).
func show_progress(elapsed: float, title_at: float, skip: float) -> void:
	_skip_bar.value = clampf(skip, 0.0, 1.0) * _skip_bar.max_value
	if not _staged:
		return
	if _opened_at < 0.0:
		_opened_at = elapsed
	_skip_hint.visible = elapsed - _opened_at >= skip_hint_delay
	if not _card_shown and elapsed >= title_at:
		_pop_card()


## Saca el cartel antes de que termine la cinemática (la langosta toma su
## guardia). Sin cartel en pantalla no hace nada.
func dismiss_card() -> void:
	if not _card_shown or not _card.visible:
		return
	_kill(_card_tween)
	_card_tween = create_tween().set_parallel(true)
	for part: Control in [_card, _tag]:
		_card_tween.tween_property(part, "modulate:a", 0.0, card_out_seconds)
		_card_tween.tween_property(part, "scale", Vector2.ONE * 1.12, card_out_seconds) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_card_tween.chain().tween_callback(_hide_card)


## El agua sobre la pantalla. `level` es cuánto subió (0 = nada, 1 = la tapa
## entera), `vortex` cuánto gira ya como un vórtice (0-1) y `eye` cuánto se
## abrió su centro hacia lo que hay detrás (0 = cerrado, 1 = ya no queda agua).
func show_flood(level: float, vortex: float, eye: float) -> void:
	var shown := level > 0.0 and eye < 1.0
	_covered = level >= 1.0 and eye <= 0.0
	_flood.visible = shown
	if not shown:
		return
	var material := _flood.material as ShaderMaterial
	material.set_shader_parameter(&"level", clampf(level, 0.0, 1.0))
	material.set_shader_parameter(&"vortex", clampf(vortex, 0.0, 1.0))
	material.set_shader_parameter(&"eye", clampf(eye, 0.0, 1.0))


## Un frame del rapto, que va en su segundo `seconds` de `total`: el agua
## sube por la pantalla desde flood_from y al final la tapa entera.
func flood_rising(seconds: float, total: float) -> void:
	var level := clampf((seconds - flood_from) / maxf(total - flood_from, 0.01), 0.0, 1.0)
	if level > 0.0 and not _flood_sounded:
		_flood_sounded = true
		Sfx.play(flood_sfx)
	show_flood(level, 0.0, 0.0)


## Un frame de la caída, con la pantalla ya tapada: lleva `seconds` segundos
## cayendo por el vórtice.
func dive(seconds: float) -> void:
	if not _vortex_sounded:
		_vortex_sounded = true
		Sfx.play(vortex_sfx)
	show_flood(1.0, clampf(seconds / maxf(vortex_in_seconds, 0.01), 0.0, 1.0), 0.0)


## La pantalla empieza a destaparse en el segundo `seconds` del fondo del mar.
## Solo cuenta la primera vez que se pide.
func begin_uncover(seconds: float) -> void:
	if _uncover_from < 0.0:
		_uncover_from = seconds


## Un frame del fondo del mar, en su segundo `seconds`: el vórtice tapa la
## pantalla hasta begin_uncover() y después se abre desde el centro.
func flood_clearing(seconds: float) -> void:
	var eye := 0.0 if _uncover_from < 0.0 \
			else (seconds - _uncover_from) / maxf(uncover_seconds, 0.01)
	show_flood(1.0, 1.0, eye)


## True mientras el agua tapa la pantalla entera.
func is_covered() -> bool:
	return _covered and visible


## Termina la cinemática: se van el cartel, el agua, las franjas y la
## indicación, con un destello (más suave si la cámara ya volvió sola a la
## del raider: `seamless`).
func close(seamless: bool = false) -> void:
	_set_staged(false)
	show_flood(0.0, 0.0, 1.0)
	_slide_bars(0.0)
	_flash_to(return_flash_alpha if seamless else end_flash_alpha, end_flash_seconds)


## Quita todo ya (la arena se va o la partida terminó).
func clear() -> void:
	_kill(_flash_tween)
	_kill(_bar_tween)
	_set_staged(false)
	show_flood(0.0, 0.0, 1.0)
	_set_bars(0.0)
	_flash.color.a = 0.0
	_streak.color.a = 0.0
	visible = false


# --- privados ---------------------------------------------------------------------

## El cartel entra como un sello: la franja de luz cruza, la tarjeta cae
## desde card_pop_from, se aplasta y rebota, y después asoma la etiqueta.
func _pop_card() -> void:
	_card_shown = true
	_center_pivots()
	_kill(_card_tween)
	_card.visible = true
	_card.modulate.a = 0.0
	_card.scale = Vector2.ONE * card_pop_from
	_card_frame.rotation_degrees = card_tilt_degrees * -4.0
	_tag.visible = false
	_streak.color = Color(streak_color, 1.0)
	_streak.scale = Vector2(0.0, 1.0)
	_kill(_streak_tween)
	_streak_tween = create_tween()
	_streak_tween.tween_property(_streak, "scale:x", 1.0, streak_in_seconds)
	_streak_tween.tween_property(_streak, "color:a", 0.0, streak_fade_seconds)
	_card_tween = create_tween()
	_card_tween.set_parallel(true)
	_card_tween.tween_property(_card, "modulate:a", 1.0, card_pop_seconds * 0.5)
	_card_tween.tween_property(_card, "scale", Vector2.ONE * card_squash, card_pop_seconds) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	_card_tween.tween_property(_card_frame, "rotation_degrees", card_tilt_degrees,
			card_pop_seconds).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	_card_tween.chain().tween_callback(_on_card_landed)
	_card_tween.chain().tween_property(_card, "scale", Vector2.ONE, card_settle_seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_card_tween.chain().tween_interval(maxf(tag_delay - card_settle_seconds, 0.0))
	_card_tween.chain().tween_callback(_pop_tag)


func _on_card_landed() -> void:
	card_landed.emit()


## La etiqueta asoma desde atrás de la tarjeta.
func _pop_tag() -> void:
	if not _card_shown:
		return
	_tag.visible = true
	_tag.modulate.a = 1.0
	_tag.scale = Vector2(0.2, 1.0)
	_tag_frame.rotation_degrees = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_tag, "scale", Vector2.ONE, tag_pop_seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_tag_frame, "rotation_degrees", tag_tilt_degrees, tag_pop_seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hide_card() -> void:
	_card.visible = false
	_tag.visible = false


func _set_staged(on: bool) -> void:
	_staged = on
	_kill(_card_tween)
	_kill(_streak_tween)
	if not on:
		_hide_card()
		_card_shown = false
		_streak.color.a = 0.0
		_skip_hint.visible = false


## Las franjas van hacia `amount` (0 = fuera, 1 = adentro) en bar_seconds.
func _slide_bars(amount: float) -> void:
	_kill(_bar_tween)
	_bar_tween = create_tween()
	_bar_tween.tween_method(_set_bars, _bars, amount, bar_seconds) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bar_tween.tween_callback(_after_flash)


func _set_bars(amount: float) -> void:
	_bars = amount
	var height := bar_height_ratio * amount
	_bar_top.anchor_bottom = height
	_bar_bottom.anchor_top = 1.0 - height
	_bar_top.visible = amount > 0.0
	_bar_bottom.visible = amount > 0.0


## Un destello a pantalla completa de opacidad `alpha` que se apaga en `seconds`.
func _flash_to(alpha: float, seconds: float) -> void:
	_kill(_flash_tween)
	visible = true
	_flash.color = Color(flash_color, alpha)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, seconds)
	_flash_tween.tween_callback(_after_flash)


## Con el destello apagado y las franjas afuera el overlay se va, salvo en
## plena entrada.
func _after_flash() -> void:
	if not _staged and _bars <= 0.0 and _flash.color.a <= 0.0:
		visible = false


## La placa de tinta detrás de la indicación de saltar (se dibuja en su
## contenedor, por debajo de la tecla, el texto y la barra).
func _draw_skip_plate() -> void:
	_skip_hint.draw_style_box(_skip_plate,
			Rect2(Vector2.ZERO, _skip_hint.size).grow(skip_plate_margin))


## La tarjeta, su marco y la etiqueta crecen y giran alrededor de su centro;
## la franja de luz se abre desde el medio.
func _center_pivots() -> void:
	_card.pivot_offset = _card.size * 0.5
	_card_frame.pivot_offset = _card_frame.size * 0.5
	_tag.pivot_offset = _tag.size * 0.5
	_tag_frame.pivot_offset = _tag_frame.size * 0.5
	_streak.pivot_offset = _streak.size * 0.5


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
