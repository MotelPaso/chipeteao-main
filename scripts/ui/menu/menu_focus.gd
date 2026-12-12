class_name MenuFocus
extends RefCounted
## Ayudantes para cablear a mano la navegación con control y teclado de los
## menús (la búsqueda automática de Godot elige el control más cercano en
## cada dirección y deja caminos sin salida). Los usan el menú principal, la
## Colección, el selector, las pantallas meta y Ajustes.
## Es estático y nunca va en una escena: aquí no hay valores para editar.


## `from` va a `to` al moverse hacia `side`.
static func wire(from: Control, side: Side, to: Control) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))


## Encadena `column` de arriba abajo en un ciclo: abajo desde el último
## vuelve al primero y arriba desde el primero va al último. Con `tab_too`,
## Tab y Shift+Tab siguen el mismo orden.
static func link_loop(column: Array[Control], tab_too: bool = false) -> void:
	var count := column.size()
	for i in count:
		var here := column[i]
		var above := column[(i - 1 + count) % count]
		var below := column[(i + 1) % count]
		wire(here, SIDE_TOP, above)
		wire(here, SIDE_BOTTOM, below)
		if tab_too:
			here.focus_previous = here.get_path_to(above)
			here.focus_next = here.get_path_to(below)
