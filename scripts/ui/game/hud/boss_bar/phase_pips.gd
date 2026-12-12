class_name BossPhasePips
extends Node
## Rombos de fase de la barra del jefe (hijo PhasePips de BossBar en HUD.tscn):
## uno por fase si el jefe lleva la cuenta (señal lives_changed y métodos
## lives_left() y lives_total()), con las fases gastadas apagadas. Van
## centrados bajo la barra; en la franja de co-op, dentro y a la derecha.
## BossBar los dibuja desde su _draw con draw(), así tiemblan con ella.

## Las fases cambiaron: BossBar vuelve a leer el nombre y el color del jefe.
signal changed

## Píxeles del contorno de tinta alrededor de cada rombo.
const OUTLINE: float = 3.0

@export_group("Fases")
## Tamaño de cada rombo de fase, en píxeles.
@export var pip_size: float = 16.0
## Separación entre rombos, en píxeles.
@export var pip_gap: float = 12.0
## Píxeles entre la barra y la fila de rombos.
@export var pip_drop: float = 16.0
## Color de una fase ya gastada.
@export var pip_spent_color: Color = Color(0.14, 0.2, 0.22)

@export_group("Co-op (franja)")
## Tamaño de cada rombo de fase en la franja, en píxeles.
@export var compact_pip_size: float = 5.0
## Separación entre rombos en la franja, en píxeles.
@export var compact_pip_gap: float = 7.0

var _boss: Node3D = null
var _lives_left: int = 0
var _lives_total: int = 0
## En la franja de co-op (set_compact).
var _compact: bool = false


## Pasa a la forma de la franja de co-op. La llama BossBar.set_compact.
func set_compact() -> void:
	_compact = true
	pip_size = compact_pip_size
	pip_gap = compact_pip_gap


## Sigue las fases de `boss` si lleva la cuenta (ver la cabecera).
func bind(boss: Node3D) -> void:
	unbind()
	if not (boss.has_signal(&"lives_changed") and boss.has_method(&"lives_left")
			and boss.has_method(&"lives_total")):
		return
	_boss = boss
	boss.connect(&"lives_changed", _on_lives_changed)
	_lives_left = int(boss.call(&"lives_left"))
	_lives_total = int(boss.call(&"lives_total"))


func unbind() -> void:
	if _boss != null and is_instance_valid(_boss) \
			and _boss.is_connected(&"lives_changed", _on_lives_changed):
		_boss.disconnect(&"lives_changed", _on_lives_changed)
	_boss = null
	_lives_total = 0


## Píxeles que la fila de rombos ocupa bajo el borde inferior de la barra,
## contorno incluido: 0 sin fila o en la franja (allí van dentro de la barra).
## BossBar pone las plumas de carga debajo.
func depth_below() -> float:
	if _compact or _lives_total <= 1:
		return 0.0
	return pip_drop + pip_size + OUTLINE


## Dibuja los rombos en `canvas` (la barra) alrededor de `frame`, su marco.
## `fill` es el color de una fase viva; `border_width`, el marco de la barra.
func draw(canvas: CanvasItem, frame: Rect2, fill: Color, border_width: float) -> void:
	if _lives_total <= 1:
		return
	var step := pip_size + pip_gap
	var half := pip_size * 0.5
	var start := frame.get_center().x - step * float(_lives_total - 1) * 0.5
	var row_y := frame.end.y + pip_drop + half
	if _compact:
		# En la franja no hay lugar debajo: los rombos van dentro, a la derecha.
		start = frame.end.x - border_width - pip_gap - half \
				- step * float(_lives_total - 1)
		row_y = frame.get_center().y
	for index: int in _lives_total:
		var center := Vector2(start + step * float(index), row_y)
		canvas.draw_colored_polygon(_diamond(center, half + OUTLINE), UiTheme.INK)
		canvas.draw_colored_polygon(_diamond(center, half),
				fill if index < _lives_left else pip_spent_color)


static func _diamond(center: Vector2, reach: float) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(0.0, -reach), center + Vector2(reach, 0.0),
			center + Vector2(0.0, reach), center + Vector2(-reach, 0.0)])


func _on_lives_changed(left: int, total: int) -> void:
	_lives_left = left
	_lives_total = total
	changed.emit()
