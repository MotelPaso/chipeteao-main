@tool
class_name PadKind
extends RefCounted
## Qué tipo de mando es cada dispositivo, para dibujar SUS botones (Cruz /
## Círculo en PlayStation, A / B en Xbox, B / A en Nintendo). Lo usan el addon
## Controller Icons (Mapper.gd) para elegir el juego de íconos y PadGlyphs
## para los avisos por jugador.
##
## Godot 4.7 lee los mandos con SDL3: Input.get_joy_name es el nombre que da
## SDL ("DualSense Wireless Controller", "PS4 Controller", "Xbox Series X
## Controller", "Nintendo Switch Pro Controller"...) y get_joy_info trae el
## vendor_id / product_id USB. Se decide primero por el fabricante (no
## depende del idioma ni del driver) y después por el nombre; lo que no se
## reconoce cae en el estilo de respaldo del addon (Xbox 360).
##
## Los botones son POSICIONALES en todos: JOY_BUTTON_A es siempre el de abajo
## (A en Xbox, Cruz en PlayStation, B en Nintendo), así que la misma acción
## queda en el mismo lugar del mando y solo cambia el dibujo.

## Familias, para textos y para decidir qué mostrar.
const KEYBOARD := &"keyboard"
const XBOX := &"xbox"
const PLAYSTATION := &"playstation"
const NINTENDO := &"nintendo"
const GENERIC := &"generic"

const VENDOR_SONY := 0x054C
const VENDOR_MICROSOFT := 0x045E
const VENDOR_NINTENDO := 0x057E
## DualSense y DualSense Edge; cualquier otro mando de Sony usa los dibujos
## de PS4 (mismos símbolos).
const SONY_PS5_PRODUCTS: Array[int] = [0x0CE6, 0x0DF2]
## Mandos de Microsoft con dibujo de Xbox 360 (cable, receptor inalámbrico,
## mando de juego para Windows). Los demás de Microsoft son Xbox One/Series.
const MICROSOFT_360_PRODUCTS: Array[int] = [0x028E, 0x028F, 0x0291, 0x02A1, 0x0719]

## Solo para las pruebas sin mandos: dispositivo -> {"name", "raw_name",
## "vendor_id", "product_id"} (ids como en get_joy_info). Vacío en el juego.
static var test_pads: Dictionary = {}


## Estilo de íconos del addon (ControllerSettings.Devices) para `device`.
## `fallback` es el del addon (settings.tres) para mandos desconocidos.
static func style_for(device: int, fallback: int) -> int:
	var known := _known_style(device)
	return fallback if known == ControllerSettings.Devices.NONE else known


## Familia del dispositivo: KEYBOARD para -1, GENERIC si no se reconoce.
static func family_for(device: int) -> StringName:
	if device < 0:
		return KEYBOARD
	match _known_style(device):
		ControllerSettings.Devices.PS4, ControllerSettings.Devices.PS5:
			return PLAYSTATION
		ControllerSettings.Devices.SWITCH:
			return NINTENDO
		ControllerSettings.Devices.XBOX360, ControllerSettings.Devices.XBOXONE:
			return XBOX
	return GENERIC


## Nombre corto para mostrar en el selector ("DualSense", "Xbox"...).
static func display_name(device: int) -> String:
	if device < 0:
		return "Teclado"
	match _known_style(device):
		ControllerSettings.Devices.PS5:
			return "DualSense"
		ControllerSettings.Devices.PS4:
			return "PlayStation"
		ControllerSettings.Devices.SWITCH:
			return "Switch"
		ControllerSettings.Devices.XBOX360, ControllerSettings.Devices.XBOXONE:
			return "Xbox"
	return "Mando"


## ¿Está conectado? (Input o, en pruebas, test_pads).
static func pad_connected(device: int) -> bool:
	if device < 0:
		return false
	if test_pads.has(device):
		return true
	return Input.get_connected_joypads().has(device)


## Mandos conectados, en orden (Input o, en pruebas, test_pads).
static func connected_devices() -> Array[int]:
	var out: Array[int] = []
	if not test_pads.is_empty():
		for d: Variant in test_pads.keys():
			out.append(int(d))
		out.sort()
		return out
	out.assign(Input.get_connected_joypads())
	return out


static func _known_style(device: int) -> int:
	if device < 0:
		return ControllerSettings.Devices.NONE
	var name := ""
	var raw := ""
	var info: Dictionary = {}
	if test_pads.has(device):
		info = test_pads[device]
		name = String(info.get("name", ""))
	elif Input.get_connected_joypads().has(device):
		# get_joy_info de un id desconocido escribe un ERROR: solo conectados.
		name = Input.get_joy_name(device)
		info = Input.get_joy_info(device)
	else:
		return ControllerSettings.Devices.NONE
	raw = String(info.get("raw_name", ""))
	var vendor := parse_id(info.get("vendor_id", 0))
	var product := parse_id(info.get("product_id", 0))
	# 1. Fabricante.
	match vendor:
		VENDOR_SONY:
			if SONY_PS5_PRODUCTS.has(product):
				return ControllerSettings.Devices.PS5
			return ControllerSettings.Devices.PS4
		VENDOR_NINTENDO:
			return ControllerSettings.Devices.SWITCH
		VENDOR_MICROSOFT:
			if MICROSOFT_360_PRODUCTS.has(product) or "360" in name:
				return ControllerSettings.Devices.XBOX360
			return ControllerSettings.Devices.XBOXONE
	# 2. Nombre (mandos con licencia y clones que SDL reconoce por nombre).
	return _style_from_name((name + " | " + raw).to_lower())


## vendor_id / product_id de get_joy_info: Godot los da como texto decimal
## ("1356" = 0x054C). Por si alguna versión los diera en hexadecimal
## ("054c") o como número, se aceptan las tres formas.
static func parse_id(value: Variant) -> int:
	if value is int:
		return value
	var s := String(value).strip_edges().to_lower()
	if s.is_empty():
		return 0
	if s.begins_with("0x"):
		return s.hex_to_int()
	if s.is_valid_int():
		return s.to_int()
	if s.is_valid_hex_number():
		return ("0x" + s).hex_to_int()
	return 0


## Xbox antes que Nintendo: "PowerA Fusion Pro Controller" es de Xbox, y
## "Pro Controller" solo no dice de quién es.
static func _style_from_name(n: String) -> int:
	if "dualsense" in n or "ps5" in n:
		return ControllerSettings.Devices.PS5
	if "dualshock" in n or "ps4" in n or "ps3" in n or "playstation" in n:
		return ControllerSettings.Devices.PS4
	if "360" in n or "xinput" in n:
		return ControllerSettings.Devices.XBOX360
	if "xbox" in n or "x-box" in n:
		return ControllerSettings.Devices.XBOXONE
	if "nintendo" in n or "switch" in n or "joy-con" in n:
		return ControllerSettings.Devices.SWITCH
	return ControllerSettings.Devices.NONE
