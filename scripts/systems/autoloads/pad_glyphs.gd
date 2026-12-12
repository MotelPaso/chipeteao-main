extends Node
## Botones por jugador: cada raider ve los de SU mando (o su teclado). El
## tipo de mando lo decide PadKind; los dibujos son los del addon Controller
## Icons (arte CC0 de Xelu). Para el menú, donde no hay jugador, slot = -1
## sigue al último dispositivo usado, como el addon.
##
## Uso:
##   PadGlyphs.texture(slot, "interact")   -> Texture2D (null sin pantalla)
##   PadGlyphs.button_name(slot, "jump")   -> "A", "Cruz", "B", "Espacio"...
##   PadGlyphs.prompt(slot, "interact")    -> "[Y]", "[Triángulo]", "[E]"
##   PadGlyphs.fill("{interact} Abrir", slot) -> reemplaza las marcas {acción}
##   PadGlyphs.changed                     -> se conectó, cambió o se reasignó un mando
##
## Para avisos flotantes (Label3D) usa PromptGlyph3D, que pone el ícono.

## Se emite (diferido, una vez por frame) cuando se conecta o desconecta un
## mando o cuando un jugador cambia de mando. Quien muestre botones vuelve a
## pedirlos. No sigue al "último dispositivo usado" (en co-op cambia a cada
## rato): para eso está ControllerIcons.input_type_changed.
signal changed

## Marcas que acepta fill(): {marca} -> acción del Input Map.
const TOKENS: Dictionary = {
	"interact": "interact",
	"accept": "ui_accept",
	"back": "ui_cancel",
	"jump": "jump",
	"sprint": "sprint",
	"pause": "pause_game",
	"map": "map_overlay",
	"camera": "camera_mode",
}
## Marca antigua de los avisos del mundo ("[E] Abrir cofre").
const LEGACY_INTERACT_TOKEN := "[E]"

## Nombre de cada botón (posición SDL) por familia. Para textos sin ícono.
const _NAMES: Dictionary = {
	PadKind.XBOX: {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_BACK: "Vista", JOY_BUTTON_START: "Menú", JOY_BUTTON_GUIDE: "Xbox",
		JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
	},
	PadKind.PLAYSTATION: {
		JOY_BUTTON_A: "Cruz", JOY_BUTTON_B: "Círculo", JOY_BUTTON_X: "Cuadrado", JOY_BUTTON_Y: "Triángulo",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		JOY_BUTTON_BACK: "Crear", JOY_BUTTON_START: "Options", JOY_BUTTON_GUIDE: "PS",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	},
	PadKind.NINTENDO: {
		JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
		JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
		JOY_BUTTON_BACK: "−", JOY_BUTTON_START: "+", JOY_BUTTON_GUIDE: "HOME",
		JOY_BUTTON_LEFT_STICK: "palanca izq.", JOY_BUTTON_RIGHT_STICK: "palanca der.",
	},
}
const _DPAD_NAMES: Dictionary = {
	JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓",
	JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→",
}
const _TRIGGER_NAMES: Dictionary = {
	PadKind.XBOX: ["LT", "RT"],
	PadKind.PLAYSTATION: ["L2", "R2"],
	PadKind.NINTENDO: ["ZL", "ZR"],
}

var _emit_queued := false


func _ready() -> void:
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: queue_changed())
	Coop.slot_pad_changed.connect(func(_s: int, _c: bool) -> void: queue_changed())


## Pide emitir `changed` al final del frame (varios avisos juntos = uno).
func queue_changed() -> void:
	if _emit_queued:
		return
	_emit_queued = true
	_emit_changed.call_deferred()


func _emit_changed() -> void:
	_emit_queued = false
	changed.emit()


## Dispositivo del jugador `slot` (-1 = teclado). Con slot < 0, el último
## dispositivo usado en el menú.
func device_for(slot: int) -> int:
	if slot < 0:
		if ControllerIcons.get_last_input_type() == ControllerIcons.InputType.CONTROLLER:
			return ControllerIcons._last_controller
		return Coop.KEYBOARD_DEVICE
	var device := Coop.device_for_slot(slot)
	# El jugador de teclado que tomó un mando en partida (Coop lo guarda aparte):
	# juega con ese mando, así que ve sus botones.
	if device == Coop.KEYBOARD_DEVICE and Coop.is_coop() \
			and Coop._keyboard_slot_pad >= 0 and not Coop.is_device_lost(Coop._keyboard_slot_pad):
		return Coop._keyboard_slot_pad
	return device


## Familia del mando del jugador (PadKind.KEYBOARD, XBOX, PLAYSTATION,
## NINTENDO o GENERIC).
func family(slot: int) -> StringName:
	return PadKind.family_for(device_for(slot))


## Ícono del botón de `action` en el mando (o teclado) del jugador. null sin
## pantalla (el addon falla con teclas en headless) o si la acción no tiene
## botón para ese dispositivo.
func texture(slot: int, action: String) -> Texture2D:
	return texture_for_device(device_for(slot), action)


func texture_for_device(device: int, action: String) -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	if device < 0:
		return ControllerIcons.parse_path(action, ControllerIcons.InputType.KEYBOARD_MOUSE, -1)
	return ControllerIcons.parse_path(action, ControllerIcons.InputType.CONTROLLER, device)


## Nombre del botón de `action` para el jugador: "A", "Cruz", "B" (Nintendo),
## "E", "Espacio"... "?" si la acción no tiene botón.
func button_name(slot: int, action: String) -> String:
	return button_name_for_device(device_for(slot), action)


func button_name_for_device(device: int, action: String) -> String:
	if device < 0:
		return _key_name(action)
	var event := _pad_event(action)
	if event == null:
		return "?"
	var fam := PadKind.family_for(device)
	if fam == PadKind.GENERIC:
		fam = PadKind.XBOX
	if event is InputEventJoypadButton:
		var button: int = (event as InputEventJoypadButton).button_index
		if _DPAD_NAMES.has(button):
			return _DPAD_NAMES[button]
		if button == JOY_BUTTON_BACK or button == JOY_BUTTON_START:
			var old := _old_menu_names(device)
			if not old.is_empty():
				return old[0] if button == JOY_BUTTON_BACK else old[1]
		var names: Dictionary = _NAMES[fam]
		return String(names.get(button, "Botón %d" % button))
	if event is InputEventJoypadMotion:
		var axis: int = (event as InputEventJoypadMotion).axis
		if axis == JOY_AXIS_TRIGGER_LEFT:
			return String(_TRIGGER_NAMES[fam][0])
		if axis == JOY_AXIS_TRIGGER_RIGHT:
			return String(_TRIGGER_NAMES[fam][1])
		return "palanca"
	return "?"


## Nombre del botón de `action` en el dispositivo `device` (-1 = teclado),
## sin corchetes: "Cruz", "A", "E". Mismo que button_name_for_device, con el
## orden de argumentos que usa el tutorial.
func glyph_text(action: StringName, device: int) -> String:
	return button_name_for_device(device, String(action))


## Ícono del botón de `action` en `device` (-1 = teclado); null sin pantalla.
func glyph_texture(action: StringName, device: int) -> Texture2D:
	return texture_for_device(device, String(action))


## Back/Start y Share/Options de los mandos que el addon dibuja como Xbox 360
## (también los genéricos) o PS4, para que el texto diga lo mismo que el
## ícono. Vacío para los demás.
func _old_menu_names(device: int) -> PackedStringArray:
	match PadKind.style_for(device, ControllerSettings.Devices.XBOX360):
		ControllerSettings.Devices.XBOX360:
			return PackedStringArray(["Back", "Start"])
		ControllerSettings.Devices.PS4:
			return PackedStringArray(["Share", "Options"])
	return PackedStringArray()


## "[Y]", "[Triángulo]", "[E]"...
func prompt(slot: int, action: String) -> String:
	return "[%s]" % button_name(slot, action)


## Reemplaza {interact}, {accept}, {back}, {jump}, {sprint}, {pause}, {map},
## {camera} y el antiguo "[E]" por los botones del jugador `slot`.
func fill(text: String, slot: int) -> String:
	var out := text.replace(LEGACY_INTERACT_TOKEN, prompt(slot, "interact"))
	if not "{" in out:
		return out
	for token: String in TOKENS:
		var mark := "{%s}" % token
		if mark in out:
			out = out.replace(mark, prompt(slot, String(TOKENS[token])))
	return out


## Familias de los mandos conectados, sin repetir, en orden de dispositivo.
func connected_families() -> Array[StringName]:
	var out: Array[StringName] = []
	for device: int in PadKind.connected_devices():
		var fam := PadKind.family_for(device)
		if fam == PadKind.GENERIC:
			fam = PadKind.XBOX
		if not out.has(fam):
			out.append(fam)
	return out


func _pad_event(action: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return event
	return null


func _key_name(action: String) -> String:
	if not InputMap.has_action(action):
		return "?"
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			var code := key.keycode
			if code == KEY_NONE and DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
			if code == KEY_NONE:
				code = key.physical_keycode
			match code:
				KEY_SPACE:
					return "Espacio"
				KEY_ESCAPE:
					return "Esc"
				KEY_ENTER, KEY_KP_ENTER:
					return "Enter"
				KEY_SHIFT:
					return "Shift"
				KEY_TAB:
					return "Tab"
			return OS.get_keycode_string(code)
		if event is InputEventMouseButton:
			match (event as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT:
					return "Clic"
				MOUSE_BUTTON_RIGHT:
					return "Clic der."
	return "?"
