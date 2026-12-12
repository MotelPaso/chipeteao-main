class_name PadGlyph
extends RefCounted
## El ícono del botón real de UN jugador: el tutorial y las cartas co-op lo
## usan para que cada celda muestre el botón del control de su dueño (Y de
## Xbox, △ de PlayStation, X de Switch...) y no el del último control que se
## tocó en la sala. Encima del addon Controller Icons (addons/controller_icons):
## PadKind decide el tipo de cada control y el addon dibuja su glifo; aquí
## solo se elige a qué dispositivo mirar. Para nombres de botón en texto y
## avisos del mundo está PadGlyphs.
## Nunca va en una escena: edita aquí.

## Dispositivo "el de los menús": en solitario el ícono sigue la regla de
## InputHints (con algún control conectado, sus botones; sin control, el
## teclado).
const FOLLOW_LAST := -2


## Ícono para `path`: una acción del Input Map ("interact", "ui_pick") o una
## ruta genérica del addon ("joypad/l_stick"). `device` es el control del
## jugador, Coop.KEYBOARD_DEVICE para teclado y mouse, o FOLLOW_LAST.
## Headless devuelve null: el servidor de pantalla sin ventana no resuelve
## teclas y el addon registraría un ERROR por glifo (ver input_hints.gd).
static func icon(path: String, device: int) -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var texture := ControllerIconTexture.new()
	texture.path = path
	aim(texture, device)
	return texture


## Apunta un ícono ya creado al dispositivo de un jugador.
static func aim(texture: ControllerIconTexture, device: int) -> void:
	if device == FOLLOW_LAST:
		# La regla de InputHints: con algún mando conectado, glifos de mando
		# aunque se toque el teclado; sin mando, el teclado.
		if Input.get_connected_joypads().is_empty():
			texture.force_type = ControllerIconTexture.ForceType.NONE
		else:
			texture.force_type = ControllerIconTexture.ForceType.CONTROLLER
		texture.force_device = ControllerIconTexture.ForceDevice.ANY
	elif device == Coop.KEYBOARD_DEVICE:
		texture.force_type = ControllerIconTexture.ForceType.KEYBOARD_MOUSE
		texture.force_device = ControllerIconTexture.ForceDevice.ANY
	else:
		texture.force_type = ControllerIconTexture.ForceType.CONTROLLER
		texture.force_device = clampi(device, 0, ControllerIconTexture.ForceDevice.ANY - 1) \
				as ControllerIconTexture.ForceDevice


## Apunta todos los íconos bajo `root` (una fila de InputHints, por ejemplo)
## al dispositivo de un jugador.
static func aim_all(root: Node, device: int) -> void:
	if root == null:
		return
	for node: Node in root.find_children("*", "TextureRect", true, false):
		var texture := (node as TextureRect).texture as ControllerIconTexture
		if texture != null:
			aim(texture, device)


## El dispositivo de un espacio para estos íconos: en solitario el de los
## menús (FOLLOW_LAST); en co-op, el del jugador según PadGlyphs (el espacio de
## teclado que tomó un control muestra los botones de ese control).
static func device_for_slot(slot: int) -> int:
	if not Coop.is_coop():
		return FOLLOW_LAST
	return PadGlyphs.device_for(slot)
