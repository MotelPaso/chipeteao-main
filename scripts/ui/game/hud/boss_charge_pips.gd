class_name BossChargePips
extends Control
## La cuenta de CARGA de un jefe bajo su barra de vida (nodo BossChargePips,
## hijo de BossBar en HUD.tscn): una fila de plumas, llenas las que el equipo
## ya juntó. Se muestra solo si el jefe lleva esa cuenta; BossBar le pasa el
## jefe que sigue (bind). Contrato por nombre con el jefe, opcional:
## charge_source() devuelve el nodo que lleva la cuenta, con
##   charge_changed(have, need), charge_have(), charge_need()
## Hoy la lleva Mythos: sus plumas solares, que cargan el golpe solar.
## Ocupa el lugar de los rombos de fase de BossBar: un jefe que muestre las
## dos cosas necesita correr una de las dos filas.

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

var _source: Node = null
var _have: int = 0
var _need: int = 0
var _pop_left: float = 0.0


func _ready() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_pop_left = maxf(_pop_left - delta, 0.0)
	queue_redraw()
	if _pop_left <= 0.0:
		set_process(false)


func _draw() -> void:
	if _need <= 0:
		return
	var step := pip_size.x + pip_gap
	var start := size.x * 0.5 - step * float(_need - 1) * 0.5
	for index: int in _need:
		var center := Vector2(start + step * float(index), size.y * 0.5)
		var grow := 1.0
		if index == _have - 1 and _pop_left > 0.0:
			grow = lerpf(1.0, pop_scale, _pop_left / maxf(pop_seconds, 0.01))
		var half := pip_size * 0.5 * grow
		draw_colored_polygon(_plume(center, half + Vector2.ONE * outline), UiTheme.INK)
		draw_colored_polygon(_plume(center, half), filled_color if index < _have else empty_color)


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
	visible = _need > 0
	queue_redraw()


# --- privados ---------------------------------------------------------------------

func _on_charge_changed(have: int, need: int) -> void:
	if have > _have:
		_pop_left = pop_seconds
		set_process(true)
	_have = have
	_need = need
	visible = _need > 0
	queue_redraw()


## Una pluma de pie: punta arriba, panza al medio y cañón abajo.
func _plume(center: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0.0, -half.y),
			center + Vector2(half.x, -half.y * 0.15), center + Vector2(half.x * 0.45, half.y * 0.7),
			center + Vector2(0.0, half.y), center + Vector2(-half.x * 0.45, half.y * 0.7),
			center + Vector2(-half.x, -half.y * 0.15)])
