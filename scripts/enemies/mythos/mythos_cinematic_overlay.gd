class_name MythosCinematicOverlay
extends CanvasLayer
## El cartel de las cinemáticas de Mythos (nodo Overlay de
## MythosCinematic.tscn): las franjas negras, el nombre del jefe con su
## subtítulo, la indicación de saltar y los destellos a pantalla completa. La
## cinemática dice qué mostrar y cuándo; cómo se ve vive aquí y en los nodos
## de la escena. El nombre entra como un SELLO: cae desde grande sobre la
## pantalla y rebota, una línea de luz se abre debajo y después aparece el
## subtítulo. Los destellos y el nombre toman el color de la segunda fase
## junto con el fuego (FireTint).

## El nombre terminó de caer: el golpe del sello.
signal title_landed

@export_group("Cartel")
## Segundos que tarda el nombre en caer sobre la pantalla.
@export var title_pop_seconds: float = 0.14
## Escala desde la que cae (más de 1 = viene desde la cámara).
@export var title_pop_from: float = 2.4
## Escala a la que se aplasta al caer.
@export var title_squash: float = 0.92
## Segundos que tarda en rebotar a su tamaño.
@export var title_settle_seconds: float = 0.2
## Segundos después de caer en que aparece el subtítulo.
@export var subtitle_delay: float = 0.15
## Segundos que tarda el subtítulo en aparecer.
@export var subtitle_fade_seconds: float = 0.3
## Segundos que tarda la línea de luz en abrirse bajo el nombre.
@export var streak_in_seconds: float = 0.14
## Opacidad a la que queda esa línea después del golpe (0-1).
@export_range(0.0, 1.0) var streak_rest_alpha: float = 0.55
## Espacio extra entre las letras del nombre, en píxeles.
@export var title_letter_spacing: int = 10
## Color del nombre en la segunda fase del jefe (en la primera manda el de la escena).
@export var reborn_title_color: Color = Color(0.72, 0.94, 1.0)
## Color del contorno del nombre en la segunda fase.
@export var reborn_title_outline_color: Color = Color(0.03, 0.08, 0.32)
## Alto de cada franja negra, como fracción del alto de la pantalla.
@export_range(0.0, 0.3) var bar_height_ratio: float = 0.11
## Segundos que tardan las franjas negras en entrar.
@export var bar_seconds: float = 0.7

@export_group("Destello")
## Color de los destellos a pantalla completa en la primera fase.
@export var flash_color: Color = Color(1.0, 0.82, 0.5)
## Color de los destellos en la segunda fase.
@export var reborn_flash_color: Color = Color(0.7, 0.92, 1.0)
## Segundos que dura cada destello.
@export var flash_seconds: float = 0.45
## Opacidad del destello con que termina una cinemática (0-1).
@export_range(0.0, 1.0) var end_flash_alpha: float = 0.85
## Opacidad de ese destello cuando la cámara ya volvió sola a la del raider (0-1).
@export_range(0.0, 1.0) var return_flash_alpha: float = 0.35

## True mientras muestra las franjas y el cartel de una cinemática.
var _staged: bool = false
var _title_shown: bool = false
var _flash_tween: Tween = null
var _title_tween: Tween = null
## Los colores del nombre que trae la escena (los de la primera fase).
var _title_color: Color = Color.WHITE
var _title_outline_color: Color = Color.BLACK

@onready var _bar_top: ColorRect = %BarTop
@onready var _bar_bottom: ColorRect = %BarBottom
@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _streak: ColorRect = %Streak
@onready var _skip_hint: BoxContainer = %SkipHint
@onready var _skip_bar: ProgressBar = %SkipBar
@onready var _flash: ColorRect = %Flash


func _ready() -> void:
	visible = false
	_title.add_theme_font_override("font", UiTheme.spaced_font(title_letter_spacing))
	_title_color = _title.get_theme_color(&"font_color")
	_title_outline_color = _title.get_theme_color(&"font_outline_color")
	_title.resized.connect(_center_pivots)
	_streak.resized.connect(_center_pivots)
	_center_pivots()


## Arma la indicación de saltar: `action` es la acción ya resuelta para el
## primer jugador y `text` lo que dice al lado.
func set_skip_hint(action: String, text: String,
		device: int = InputHints.FOLLOW_LAST) -> void:
	_skip_hint.add_child(InputHints.build([[action, text]], device))
	_skip_hint.move_child(_skip_bar, -1)


## Empieza una cinemática: entran las franjas y quedan listos el nombre
## (todavía invisible) y la indicación de saltar. Con `reborn` el nombre
## lleva los colores de la segunda fase.
func open(title: String, subtitle: String, reborn: bool) -> void:
	_kill_flash()
	_kill_title()
	var color := reborn_title_color if reborn else _title_color
	_title.text = title
	_subtitle.text = subtitle
	_title.add_theme_color_override(&"font_color", color)
	_title.add_theme_color_override(&"font_outline_color",
			reborn_title_outline_color if reborn else _title_outline_color)
	_title.modulate.a = 0.0
	_title.scale = Vector2.ONE
	_subtitle.modulate.a = 0.0
	_streak.color = Color(color, 0.0)
	_title_shown = false
	_flash.color = Color(_flash_tint(), 0.0)
	_set_staged(true)
	visible = true
	show_progress(0.0, INF, 0.0)


## Un frame de la cinemática: lleva `elapsed` segundos, el nombre cae en el
## segundo `title_at` y la acción de saltar va mantenida `skip` (0-1).
func show_progress(elapsed: float, title_at: float, skip: float) -> void:
	var height := bar_height_ratio \
			* smoothstep(0.0, 1.0, clampf(elapsed / maxf(bar_seconds, 0.01), 0.0, 1.0))
	_bar_top.anchor_bottom = height
	_bar_bottom.anchor_top = 1.0 - height
	_skip_bar.value = clampf(skip, 0.0, 1.0) * _skip_bar.max_value
	if _staged and not _title_shown and elapsed >= title_at:
		_pop_title()


## Termina la cinemática: se van las franjas, el nombre y la indicación.
func close() -> void:
	_set_staged(false)


## Un destello a pantalla completa de opacidad `alpha` (0-1).
func flash(alpha: float) -> void:
	_kill_flash()
	visible = true
	_flash.color = Color(_flash_tint(), alpha)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, flash_seconds)
	_flash_tween.tween_callback(_after_flash)


## El destello con que termina una cinemática (y el del golpe más fuerte del
## jefe); más suave si la cámara ya volvió sola a la del raider (`seamless`).
func flash_end(seamless: bool = false) -> void:
	flash(return_flash_alpha if seamless else end_flash_alpha)


## Quita todo ya (la arena se va o la partida terminó).
func clear() -> void:
	_kill_flash()
	_set_staged(false)
	visible = false


# --- privados ---------------------------------------------------------------------

## El nombre entra como un sello: cae desde title_pop_from, se aplasta y
## rebota; la línea de luz se abre debajo y después aparece el subtítulo.
func _pop_title() -> void:
	_title_shown = true
	_center_pivots()
	_kill_title()
	_title.modulate.a = 0.0
	_title.scale = Vector2.ONE * title_pop_from
	_streak.scale = Vector2(0.0, 1.0)
	_streak.color.a = 1.0
	_title_tween = create_tween()
	_title_tween.set_parallel(true)
	_title_tween.tween_property(_title, "modulate:a", 1.0, title_pop_seconds * 0.5)
	_title_tween.tween_property(_title, "scale", Vector2.ONE * title_squash, title_pop_seconds) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	_title_tween.chain().tween_callback(_on_title_landed)
	_title_tween.chain().tween_property(_title, "scale", Vector2.ONE, title_settle_seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_title_tween.parallel().tween_property(_streak, "scale:x", 1.0, streak_in_seconds) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_tween.parallel().tween_property(_streak, "color:a", streak_rest_alpha,
			title_settle_seconds)
	_title_tween.parallel().tween_property(_subtitle, "modulate:a", 1.0, subtitle_fade_seconds) \
			.set_delay(subtitle_delay)


func _on_title_landed() -> void:
	title_landed.emit()


func _set_staged(on: bool) -> void:
	_staged = on
	_bar_top.visible = on
	_bar_bottom.visible = on
	_title.visible = on
	_subtitle.visible = on
	_streak.visible = on
	_skip_hint.visible = on
	if not on:
		_kill_title()
		_title_shown = false


func _flash_tint() -> Color:
	return flash_color.lerp(reborn_flash_color, FireTint.amount())


## Con el destello apagado el overlay se va, salvo en plena cinemática: ahí
## siguen las franjas y el cartel.
func _after_flash() -> void:
	if not _staged:
		visible = false


## El nombre crece y la línea se abre alrededor de su centro.
func _center_pivots() -> void:
	_title.pivot_offset = _title.size * 0.5
	_streak.pivot_offset = _streak.size * 0.5


func _kill_flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null


func _kill_title() -> void:
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	_title_tween = null
