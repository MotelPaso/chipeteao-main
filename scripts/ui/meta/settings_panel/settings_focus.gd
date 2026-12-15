class_name SettingsFocus
extends RefCounted
## Navegación con control y teclado de Ajustes, cableada a mano (la búsqueda
## automática de Godot salta a lo que queda DETRÁS del panel). Arriba/abajo,
## Tab y Shift+Tab recorren las filas en el orden dado, como una sola lista
## que da la vuelta; una fila es un Control o una fila de botones
## (Array[Button]), y entrar a una fila de botones cae en la opción
## encendida. Es estático y nunca va en una escena: aquí no hay valores para
## editar.


## Cablea `rows` (izquierda/derecha incluidas) y devuelve nada: vuelve a
## llamarse cuando cambia una opción encendida.
static func link(rows: Array) -> void:
	for row: Variant in rows:
		if row is Control:
			MenuFocus.wire(row, SIDE_LEFT, row)
			MenuFocus.wire(row, SIDE_RIGHT, row)
		else:
			link_button_row(row)
	aim(rows)


## Arriba/abajo (y Tab) de cada fila a la de al lado, hacia la opción
## encendida si la vecina es una fila de botones.
static func aim(rows: Array) -> void:
	var count := rows.size()
	for i in count:
		var above := entry(rows[(i - 1 + count) % count])
		var below := entry(rows[(i + 1) % count])
		for member: Control in members(rows[i]):
			MenuFocus.wire(member, SIDE_TOP, above)
			MenuFocus.wire(member, SIDE_BOTTOM, below)
			member.focus_previous = member.get_path_to(above)
			member.focus_next = member.get_path_to(below)


## Izquierda/derecha dentro de una fila de botones; en los extremos se queda.
static func link_button_row(row: Array[Button]) -> void:
	for i in row.size():
		MenuFocus.wire(row[i], SIDE_LEFT, row[maxi(i - 1, 0)])
		MenuFocus.wire(row[i], SIDE_RIGHT, row[mini(i + 1, row.size() - 1)])


## El control al que se llega desde otra fila: la fila misma o su opción
## encendida (la primera si ninguna lo está).
static func entry(row: Variant) -> Control:
	if row is Control:
		return row
	for button: Button in row:
		if button.button_pressed:
			return button
	return (row as Array)[0]


static func members(row: Variant) -> Array:
	return [row] if row is Control else row
