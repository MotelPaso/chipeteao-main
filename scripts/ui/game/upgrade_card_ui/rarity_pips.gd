class_name RarityPips
extends Control
## Rombos de rango en la cinta de una carta de nivel (nodo RarityPips de
## UpgradeCard.tscn): uno lleno por escalón de rareza (Poco común 1 …
## Legendario 4) y los que faltan vacíos. Así la rareza se lee por forma,
## no solo por color. Se dibuja solo cuando cambia (show_rank).

@export_group("Rombos")
## Lado de cada rombo, en píxeles.
@export var pip_size: float = 13.0
## Espacio entre rombos, en píxeles.
@export var pip_gap: float = 4.0
## Contorno de los rombos vacíos, en píxeles.
@export var empty_outline_width: float = 2.0
## Color del contorno de un rombo vacío (va sobre la píldora de tinta).
@export var empty_color: Color = UiTheme.TEXT_FAINT

var _filled: int = 0
var _total: int = 0
var _color: Color = Color.WHITE


## `filled` rombos del color dado sobre `total`; total 0 oculta la fila.
func show_rank(filled: int, total: int, color: Color) -> void:
	_filled = filled
	_total = total
	_color = color
	visible = total > 0
	custom_minimum_size = Vector2(total * pip_size + maxf(total - 1, 0) * pip_gap, pip_size)
	queue_redraw()


func _draw() -> void:
	var top := (size.y - pip_size) * 0.5
	for i in _total:
		var center := Vector2(i * (pip_size + pip_gap) + pip_size * 0.5, top + pip_size * 0.5)
		var half := pip_size * 0.5
		var points := PackedVector2Array([center + Vector2(0, -half), center + Vector2(half, 0),
				center + Vector2(0, half), center + Vector2(-half, 0)])
		var closed := points.duplicate()
		closed.append(points[0])
		if i < _filled:
			draw_colored_polygon(points, _color)
			# Un trazo fino del mismo color suaviza los bordes del relleno.
			draw_polyline(closed, _color, 1.0, true)
		else:
			draw_polyline(closed, empty_color, empty_outline_width, true)
