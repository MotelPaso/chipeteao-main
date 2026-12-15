class_name RarityEdge
extends Panel
## La franja del color de la rareza de una carta de nivel (nodo Edge de
## UpgradeCard.tscn): solo borde, justo por dentro del contorno de tinta del
## marco. Junto con la cinta y los rombos hace que la rareza no dependa del
## color del fondo. UpgradeCard le dice dónde va el contorno y de qué color
## pintarse.

## Grosor de la franja, en píxeles.
@export var edge_width: int = 8

var _style: StyleBoxFlat


## Se mete `inset` píxeles por dentro del marco (el grosor del contorno de
## tinta), con esquinas de `outer_radius` menos ese grosor.
func fit_inside(inset: int, outer_radius: int) -> void:
	_style = StyleBoxFlat.new()
	_style.draw_center = false
	_style.set_border_width_all(edge_width)
	_style.set_corner_radius_all(maxi(outer_radius - inset, 0))
	add_theme_stylebox_override("panel", _style)
	offset_left = inset
	offset_top = inset
	offset_right = -inset
	offset_bottom = -inset


func paint(color: Color) -> void:
	_style.border_color = color
