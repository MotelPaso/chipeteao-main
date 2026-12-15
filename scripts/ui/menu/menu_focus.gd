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


## Corre `scroll` lo justo para que se vea entero lo que rodea a `control`:
## `margin` píxeles alrededor (el anillo de foco y lo que crece al enfocarse).
## El follow_focus de Godot solo mira el control, así que el anillo de una
## carta en la orilla de la lista quedaba cortado. Se llama diferido, después
## de ese follow_focus.
static func reveal(scroll: ScrollContainer, control: Control, margin: float) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(control) \
			or not scroll.is_ancestor_of(control):
		return
	var box := scroll.get_global_rect()
	var rect := control.get_global_rect().grow(margin)
	if rect.position.y < box.position.y:
		scroll.scroll_vertical += floori(rect.position.y - box.position.y)
	elif rect.end.y > box.end.y:
		scroll.scroll_vertical += ceili(rect.end.y - box.end.y)
