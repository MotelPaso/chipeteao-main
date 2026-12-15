class_name BossChargePips
extends Control
## La cuenta de CARGA de un jefe bajo su barra de vida (nodo BossChargePips,
## hijo de BossBar en HUD.tscn): una fila de plumas, llenas las que el equipo
## ya juntó. Se muestra solo si el jefe lleva esa cuenta; BossBar le pasa el
## jefe que sigue (bind). Contrato por nombre con el jefe, opcional:
## charge_source() devuelve el nodo que lleva la cuenta, con
##   charge_changed(have, need), charge_have(), charge_need()
## y, opcional, charge_style(): la forma de cada marca (&"feather", plumas,
## si no la dice; &"shell", placas de caparazón).
## Hoy la llevan Mythos (sus plumas solares, que cargan el golpe solar) y la
## Langosta Azul (las grietas de su caparazón, que le abren las minas).
## En solitario va bajo la barra, o bajo los rombos de fase si el jefe los
## tiene (BossBar llama a place_below). En co-op SeamStrip la pone al lado de
## la barra, dentro de la franja, y allí es una sola pluma con la cuenta
## («4/9»): con hasta 11 plumas la fila entera no cabe ni se lee en la TV.

@export_group("Plumas")
## Ancho y alto de cada pluma, en píxeles.
@export var pip_size: Vector2 = Vector2(13.0, 22.0)
## Separación entre plumas, en píxeles.
@export var pip_gap: float = 9.0
## Grosor del borde de tinta de cada pluma, en píxeles.
@export var outline: float = 3.0
## Color de una pluma ya juntada.
@export var filled_color: Color = Color(1.0, 0.8, 0.25)
## Color de una pluma que falta.
@export var empty_color: Color = Color(0.14, 0.2, 0.22)
## Segundos que late la pluma recién juntada, y cuánto crece (1 = no crece).
@export var pop_seconds: float = 0.3
@export var pop_scale: float = 1.5
## Píxeles entre la barra (o la fila de rombos de fase) y la fila de plumas.
@export var row_gap: float = 10.0

@export_group("Co-op (franja)")
## Ancho y alto de la pluma en la franja, en píxeles del lienzo de 1280x720.
@export var compact_pip_size: Vector2 = Vector2(10.0, 17.0)
## Grosor del borde de tinta de la pluma en la franja, en píxeles.
@export var compact_outline: float = 2.0
## Texto de la cuenta al lado de la pluma: juntadas y las que hacen falta.
@export var compact_count_format: String = "%d/%d"
## Tamaño de letra de la cuenta, en píxeles.
@export var compact_font_size: int = 16
## Color de la cuenta (lleva contorno de tinta).
@export var compact_text_color: Color = Color(1.0, 0.957, 0.863)
## Contorno de tinta de la cuenta, en píxeles.
@export var compact_text_outline: int = 4
## Píxeles entre la pluma y la cuenta.
@export var compact_text_gap: float = 5.0

var _source: Node = null
## Forma de las marcas del jefe que sigue: &"feather" o &"shell".
var _style: StringName = &"feather"
var _have: int = 0
var _need: int = 0
var _pop_left: float = 0.0
## En la franja de co-op (set_compact).
var _compact: bool = false
## La barra del jefe: en la franja ya no es su padre y se muestra solo con ella.
var _bar: Control = null


func _ready() -> void:
	visible = false
	set_process(false)
	place_below(0.0)


func _process(delta: float) -> void:
	_pop_left = maxf(_pop_left - delta, 0.0)
	queue_redraw()
	if _pop_left <= 0.0:
		set_process(false)


func _draw() -> void:
	if _need <= 0:
		return
	if _compact:
		_draw_count()
		return
	var step := pip_size.x + pip_gap
	var start := size.x * 0.5 - step * float(_need - 1) * 0.5
	for index: int in _need:
		var center := Vector2(start + step * float(index), size.y * 0.5)
		var grow := 1.0
		if index == _have - 1 and _pop_left > 0.0:
			grow = lerpf(1.0, pop_scale, _pop_left / maxf(pop_seconds, 0.01))
		var half := pip_size * 0.5 * grow
		draw_colored_polygon(_shape(center, half + Vector2.ONE * outline), UiTheme.INK)
		draw_colored_polygon(_shape(center, half), filled_color if index < _have else empty_color)
		if _style == &"shell" and index < _have:
			_draw_crack(center, half)


## Pasa a la forma de la franja de co-op. La llama BossBar.set_compact con
## ella misma (`bar`); el lugar al lado de la barra se lo da SeamStrip.
func set_compact(bar: Control) -> void:
	_compact = true
	_bar = bar
	bar.visibility_changed.connect(_refresh_visible)
	pip_size = compact_pip_size
	outline = compact_outline
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_fit_row()


## Pone la fila `depth` píxeles más abajo del borde inferior de la barra (lo
## que ocupan los rombos de fase; 0 sin rombos), más row_gap. En la franja
## no hace nada: allí la acomoda su contenedor.
func place_below(depth: float) -> void:
	if _compact:
		return
	offset_top = depth + row_gap
	offset_bottom = offset_top + pip_size.y + outline * 2.0


## Sigue la carga de `boss` (null o un jefe que no la lleva: se oculta).
func bind(boss: Node3D) -> void:
	if _source != null and is_instance_valid(_source) \
			and _source.is_connected(&"charge_changed", _on_charge_changed):
		_source.disconnect(&"charge_changed", _on_charge_changed)
	_source = null
	_need = 0
	var source: Node = boss.call(&"charge_source") \
			if boss != null and boss.has_method(&"charge_source") else null
	if source != null and source.has_signal(&"charge_changed") \
			and source.has_method(&"charge_have") and source.has_method(&"charge_need"):
		_source = source
		source.connect(&"charge_changed", _on_charge_changed)
		_have = int(source.call(&"charge_have"))
		_need = int(source.call(&"charge_need"))
		_style = StringName(str(source.call(&"charge_style"))) \
				if source.has_method(&"charge_style") else &"feather"
	_refresh_visible()
	_fit_row()
	queue_redraw()


# --- privados ---------------------------------------------------------------------

func _on_charge_changed(have: int, need: int) -> void:
	if have > _have:
		_pop_left = pop_seconds
		set_process(true)
	_have = have
	_need = need
	_refresh_visible()
	_fit_row()
	queue_redraw()


## Visible si el jefe lleva la cuenta y, en la franja, si su barra se ve.
func _refresh_visible() -> void:
	visible = _need > 0 and (_bar == null or _bar.visible)


## En la franja el contenedor reparte el lugar por tamaño mínimo: la pluma
## y la cuenta más ancha posible («9/9»), así no baila al juntar.
func _fit_row() -> void:
	if not _compact:
		return
	var widest := compact_count_format % [_need, _need]
	var text := UiTheme.display_font().get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT,
			-1, compact_font_size)
	custom_minimum_size = Vector2(
			pip_size.x + outline * 2.0 + compact_text_gap + text.x + compact_text_outline,
			maxf(pip_size.y + outline * 2.0, text.y))


## La forma de la franja: una pluma, siempre del color de una juntada (es el
## ícono; sobre la tinta de la franja una vacía no se ve), y la cuenta.
func _draw_count() -> void:
	var grow := 1.0
	if _pop_left > 0.0:
		grow = lerpf(1.0, pop_scale, _pop_left / maxf(pop_seconds, 0.01))
	var center := Vector2(outline + pip_size.x * 0.5, size.y * 0.5)
	var half := pip_size * 0.5 * grow
	draw_colored_polygon(_shape(center, half + Vector2.ONE * outline), UiTheme.INK)
	draw_colored_polygon(_shape(center, half), filled_color)
	var font := UiTheme.display_font()
	var text := compact_count_format % [_have, _need]
	var spot := Vector2(pip_size.x + outline * 2.0 + compact_text_gap + compact_text_outline * 0.5,
			(size.y - font.get_height(compact_font_size)) * 0.5 + font.get_ascent(compact_font_size))
	draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, compact_font_size,
			compact_text_outline, UiTheme.INK)
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, compact_font_size,
			compact_text_color)


## La forma de una marca según el jefe: pluma o placa de caparazón.
func _shape(center: Vector2, half: Vector2) -> PackedVector2Array:
	return _plate(center, half) if _style == &"shell" else _plume(center, half)


## Una placa de caparazón: un hexágono echado, más ancho que alto.
func _plate(center: Vector2, half: Vector2) -> PackedVector2Array:
	var wide := half.y * 0.95
	var tall := half.y * 0.7
	return PackedVector2Array([center + Vector2(-wide, 0.0),
			center + Vector2(-wide * 0.5, -tall), center + Vector2(wide * 0.5, -tall),
			center + Vector2(wide, 0.0), center + Vector2(wide * 0.5, tall),
			center + Vector2(-wide * 0.5, tall)])


## La grieta de una placa ya agrietada: un zigzag de tinta que la cruza.
func _draw_crack(center: Vector2, half: Vector2) -> void:
	var wide := half.y * 0.95
	var tall := half.y * 0.7
	draw_polyline(PackedVector2Array([center + Vector2(-wide * 0.2, -tall),
			center + Vector2(wide * 0.1, -tall * 0.3), center + Vector2(-wide * 0.15, tall * 0.2),
			center + Vector2(wide * 0.15, tall)]), UiTheme.INK, maxf(outline * 0.6, 1.5))


## Una pluma de pie: punta arriba, panza al medio y cañón abajo.
func _plume(center: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0.0, -half.y),
			center + Vector2(half.x, -half.y * 0.15), center + Vector2(half.x * 0.45, half.y * 0.7),
			center + Vector2(0.0, half.y), center + Vector2(-half.x * 0.45, half.y * 0.7),
			center + Vector2(-half.x, -half.y * 0.15)])
