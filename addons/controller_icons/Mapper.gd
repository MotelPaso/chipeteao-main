func _convert_joypad_path(path: String, device: int, fallback: ControllerSettings.Devices, force_controller_icon_style = ControllerSettings.Devices.NONE) -> String:
	match _get_joypad_type(device, fallback, force_controller_icon_style):
		ControllerSettings.Devices.PS4:
			return _convert_joypad_to_ps4(path)
		ControllerSettings.Devices.PS5:
			return _convert_joypad_to_ps5(path)
		ControllerSettings.Devices.SWITCH:
			return _convert_joypad_to_switch(path)
		ControllerSettings.Devices.XBOX360:
			return _convert_joypad_to_xbox360(path)
		ControllerSettings.Devices.XBOXONE:
			return _convert_joypad_to_xboxone(path)
		_:
			return ""

## Only five icon sets ship with the game, so similar pads share one:
## a PS3 pad shows the PS4 art (same symbols), Joy-Cons show the
## Switch art and any newer Xbox pad the Xbox One art. Anything else (Steam,
## Stadia, generic pads...) falls back to settings.joypad_fallback.
## Bonkraiders: the type is decided per device by PadKind
## (scripts/systems/pad_kind.gd): USB vendor/product first, then SDL's name,
## so every co-op player gets the art of THEIR pad.
func _get_joypad_type(device, fallback, force_controller_icon_style):
	if force_controller_icon_style != ControllerSettings.Devices.NONE:
		return force_controller_icon_style
	var available := PadKind.connected_devices()
	if available.is_empty():
		return fallback
	# A player's pad that disconnected keeps a neutral look (the fallback)
	# instead of borrowing another player's pad. Only the "last used" path
	# (device -1) falls back to whatever is connected.
	if device is int and device >= 0 and not device in available:
		return fallback
	if not device in available:
		device = ControllerIcons._last_controller
	if not device in available:
		device = available.front()
	return PadKind.style_for(device, fallback)

func _convert_joypad_to_playstation(path: String):
	match path.substr(path.find("/") + 1):
		"a":
			return path.replace("/a", "/cross")
		"b":
			return path.replace("/b", "/circle")
		"x":
			return path.replace("/x", "/square")
		"y":
			return path.replace("/y", "/triangle")
		"lb":
			return path.replace("/lb", "/l1")
		"rb":
			return path.replace("/rb", "/r1")
		"lt":
			return path.replace("/lt", "/l2")
		"rt":
			return path.replace("/rt", "/r2")
		_:
			return path

func _convert_joypad_to_ps4(path: String):
	path = _convert_joypad_to_playstation(path.replace("joypad", "ps4"))
	match path.substr(path.find("/") + 1):
		"select":
			return path.replace("/select", "/share")
		"start":
			return path.replace("/start", "/options")
		"share":
			return path.replace("/share", "/")
		_:
			return path

func _convert_joypad_to_ps5(path: String):
	path = _convert_joypad_to_playstation(path.replace("joypad", "ps5"))
	match path.substr(path.find("/") + 1):
		"select":
			return path.replace("/select", "/share")
		"start":
			return path.replace("/start", "/options")
		"home":
			return path.replace("/home", "/assistant")
		"share":
			return path.replace("/share", "/microphone")
		_:
			return path

func _convert_joypad_to_switch(path: String):
	path = path.replace("joypad", "switch")
	match path.substr(path.find("/") + 1):
		"a":
			return path.replace("/a", "/b")
		"b":
			return path.replace("/b", "/a")
		"x":
			return path.replace("/x", "/y")
		"y":
			return path.replace("/y", "/x")
		"lb":
			return path.replace("/lb", "/l")
		"rb":
			return path.replace("/rb", "/r")
		"lt":
			return path.replace("/lt", "/zl")
		"rt":
			return path.replace("/rt", "/zr")
		"select":
			return path.replace("/select", "/minus")
		"start":
			return path.replace("/start", "/plus")
		"share":
			return path.replace("/share", "/square")
		# The Switch art has no stick-click icons; show the stick itself.
		"l_stick_click":
			return path.replace("/l_stick_click", "/l_stick")
		"r_stick_click":
			return path.replace("/r_stick_click", "/r_stick")
		_:
			return path

func _convert_joypad_to_xbox360(path: String):
	path = path.replace("joypad", "xbox360")
	match path.substr(path.find("/") + 1):
		"select":
			return path.replace("/select", "/back")
		_:
			return path

func _convert_joypad_to_xbox_modern(path: String):
	match path.substr(path.find("/") + 1):
		"select":
			return path.replace("/select", "/view")
		"start":
			return path.replace("/start", "/menu")
		_:
			return path

func _convert_joypad_to_xboxone(path: String):
	return _convert_joypad_to_xbox_modern(path.replace("joypad", "xboxone"))
