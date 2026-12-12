extends Node
## Prueba del reconocimiento de mandos y sus botones (PadKind, PadGlyphs,
## PromptGlyph3D) con mandos simulados: no hacen falta mandos de verdad.
## headless: tipos, nombres y textos. Con pantalla (xvfb-run, --rendering-driver
## opengl3) además revisa los íconos y guarda capturas si BONK_GLYPH_SHOTS
## apunta a una carpeta.
##   godot --headless res://scenes/tests/PadGlyphProbe.tscn

## Mandos como los reporta SDL3 en Godot 4.7 (nombre, vendor, product).
const PADS: Dictionary = {
	# get_joy_info da los ids como texto decimal; el 11 prueba texto hexadecimal.
	0: {"name": "DualSense Wireless Controller", "vendor_id": "1356", "product_id": "3302", "expect": &"playstation", "style": 4},
	1: {"name": "PS5 Controller", "vendor_id": 0x054C, "product_id": 0x0CE6, "expect": &"playstation", "style": 4},
	2: {"name": "XInput Controller", "vendor_id": 0, "product_id": 0, "xinput": true, "expect": &"xbox", "style": 9},
	3: {"name": "Xbox Series X Controller", "vendor_id": 0x045E, "product_id": 0x0B12, "expect": &"xbox", "style": 10},
	4: {"name": "Xbox 360 Controller", "vendor_id": 0x045E, "product_id": 0x028E, "expect": &"xbox", "style": 9},
	5: {"name": "PS4 Controller", "vendor_id": 0x054C, "product_id": 0x09CC, "expect": &"playstation", "style": 3},
	6: {"name": "Nintendo Switch Pro Controller", "vendor_id": 0x057E, "product_id": 0x2009, "expect": &"nintendo", "style": 7},
	7: {"name": "USB Gamepad", "vendor_id": 0x0079, "product_id": 0x0006, "expect": &"generic", "style": 9},
	8: {"name": "PowerA Xbox Series X Controller", "vendor_id": 0x20D6, "product_id": 0x2001, "expect": &"xbox", "style": 10},
	9: {"name": "Sony Interactive Entertainment Wireless Controller", "vendor_id": 0x054C, "product_id": 0x0CE6, "expect": &"playstation", "style": 4},
	10: {"name": "HORIPAD 4 (PS4 Controller)", "vendor_id": 0x0F0D, "product_id": 0x0066, "expect": &"playstation", "style": 3},
	11: {"name": "DualSense Edge Wireless Controller", "vendor_id": "054c", "product_id": "0df2", "expect": &"playstation", "style": 4},
	12: {"name": "PowerA Fusion Pro Controller", "vendor_id": "8406", "product_id": "16385", "expect": &"generic", "style": 9},
	13: {"name": "Nacon Revolution Pro Controller", "vendor_id": "5227", "product_id": "1", "expect": &"generic", "style": 9},
	14: {"name": "Wireless Controller", "raw_name": "Wireless Controller", "vendor_id": "1356", "product_id": "3302", "expect": &"playstation", "style": 4},
}
## Botón esperado por familia: [interact, jump, pause_game, sprint].
const NAMES: Dictionary = {
	&"playstation": ["Triángulo", "Cruz", "Options", "Cuadrado"],
	&"xbox": ["Y", "A", "Menú", "X"],
	&"nintendo": ["X", "B", "+", "Y"],
	&"generic": ["Y", "A", "Menú", "X"],
}
## Archivo de ícono esperado para "interact" por estilo del addon.
const ICON_FILES: Dictionary = {
	3: "ps4/triangle", 4: "ps5/triangle", 7: "switch/x", 9: "xbox360/y", 10: "xboxone/y",
}

var _fails: int = 0
var _checks: int = 0
var _shots := OS.get_environment("BONK_GLYPH_SHOTS")
var _display := DisplayServer.get_name() != "headless"


func _ready() -> void:
	for d: int in PADS:
		var pad: Dictionary = PADS[d]
		PadKind.test_pads[d] = {"name": pad.name, "raw_name": pad.get("raw_name", ""),
				"vendor_id": pad.vendor_id, "product_id": pad.product_id}
	_test_kinds()
	_test_names()
	_test_slots()
	await _test_prompts()
	await _test_revive()
	await _test_lobby_and_hints()
	_test_reconnect()
	print("PadGlyphProbe: %d checks, %d fails" % [_checks, _fails])
	PadKind.test_pads.clear()
	get_tree().quit(1 if _fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		push_error("PadGlyphProbe FAIL: " + what)


func _test_kinds() -> void:
	for d: int in PADS:
		var pad: Dictionary = PADS[d]
		var fam := PadKind.family_for(d)
		_check(fam == pad.expect, "%s -> %s (esperaba %s)" % [pad.name, fam, pad.expect])
		var style := PadKind.style_for(d, ControllerSettings.Devices.XBOX360)
		_check(style == int(pad.style), "%s estilo %d (esperaba %d)" % [pad.name, style, pad.style])
		if _display:
			var tex := PadGlyphs.texture_for_device(d, "interact")
			var want: String = ICON_FILES[int(pad.style)]
			_check(tex != null and want in tex.resource_path,
					"%s ícono %s (esperaba %s)" % [pad.name, tex.resource_path if tex else "null", want])
	_check(PadKind.family_for(-1) == PadKind.KEYBOARD, "teclado")
	_check(PadKind.family_for(40) == PadKind.GENERIC, "dispositivo inexistente = genérico")
	_check(PadKind.parse_id("1356") == 0x054C and PadKind.parse_id("054c") == 0x054C
			and PadKind.parse_id("0x054C") == 0x054C and PadKind.parse_id(1356) == 0x054C
			and PadKind.parse_id("") == 0, "ids decimal, hex y número")


func _test_names() -> void:
	var actions := ["interact", "jump", "pause_game", "sprint"]
	for d: int in PADS:
		var want: Array = NAMES[PADS[d].expect]
		for i in actions.size():
			var got := PadGlyphs.button_name_for_device(d, actions[i])
			var expected: String = want[i]
			# Los que se dibujan como Xbox 360 (y los genéricos) dicen Start.
			if actions[i] == "pause_game" and int(PADS[d].style) == 9:
				expected = "Start"
			_check(got == expected, "%s %s = %s (esperaba %s)" % [PADS[d].name, actions[i], got, expected])
	_check(PadGlyphs.button_name_for_device(-1, "interact") == "E", "teclado interact = E")
	_check(PadGlyphs.button_name_for_device(-1, "jump") == "Espacio", "teclado jump = Espacio")


## Feria: 2 DualSense + 1 genérico XInput + 1 Xbox, cada uno con lo suyo.
func _test_slots() -> void:
	var devs: Array[int] = [0, 1, 2, 3]
	var chars: Array[String] = ["", "", "", ""]
	Coop.configure(4, devs, chars)
	var want := [&"playstation", &"playstation", &"xbox", &"xbox"]
	for slot in 4:
		_check(PadGlyphs.family(slot) == want[slot], "J%d familia %s" % [slot + 1, PadGlyphs.family(slot)])
	_check(PadGlyphs.fill("{interact} Abrir", 0) == "[Triángulo] Abrir", "fill J1: " + PadGlyphs.fill("{interact} Abrir", 0))
	_check(PadGlyphs.fill("[E] Abrir", 2) == "[Y] Abrir", "fill J3: " + PadGlyphs.fill("[E] Abrir", 2))
	_check(PadGlyphs.fill("{jump} y {back}", 1) == "[Cruz] y [Círculo]", "fill J2: " + PadGlyphs.fill("{jump} y {back}", 1))
	var fams := PadGlyphs.connected_families()
	_check(fams.has(&"playstation") and fams.has(&"xbox") and fams.has(&"nintendo"), "familias conectadas %s" % [fams])
	var kb_devs: Array[int] = [-1, 0, 6]
	Coop.configure(3, kb_devs, ["", "", ""] as Array[String])
	_check(PadGlyphs.family(0) == PadKind.KEYBOARD, "J1 teclado")
	_check(PadGlyphs.family(2) == PadKind.NINTENDO, "J3 Switch")
	_check(PadGlyphs.prompt(0, "interact") == "[E]", "J1 [E]")


## Un aviso del mundo con un raider de cada tipo cerca.
func _test_prompts() -> void:
	var devs: Array[int] = [0, 2, 3, 6]
	Coop.configure(4, devs, ["", "", "", ""] as Array[String])
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3.4, 6)
	add_child(cam)
	cam.current = true
	var light := DirectionalLight3D.new()
	add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.18, 0.22, 0.2)
	add_child(env)
	var shrine := Interactable.new()
	shrine.prompt_text = "[E] Abrir cofre — 30 pts"
	add_child(shrine)
	var body := _fake_player(0)
	add_child(body)
	body.position = Vector3(1, 0, 0)
	shrine._on_body_entered(body)
	await get_tree().process_frame
	var expect := {0: "Triángulo", 1: "Y", 2: "Y", 3: "X"}
	for slot in 4:
		body.set("player_index", slot)
		shrine._refresh_prompt()
		await get_tree().process_frame
		var label: Label3D = shrine._prompt
		var icon := label.get_node_or_null("GlyphIcon") as Sprite3D
		if _display:
			_check(icon != null and icon.visible, "J%d aviso con ícono" % (slot + 1))
			var after := label.get_node_or_null("GlyphAfter") as Label3D
			_check(after != null and after.text == "Abrir cofre — 30 pts" and label.text == "",
					"J%d texto partido '%s' / '%s'" % [slot + 1, label.text, after.text if after else ""])
			if not _shots.is_empty():
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(
						_shots.path_join("aviso_J%d_%s.png" % [slot + 1, PadKind.family_for(devs[slot])]))
		else:
			_check(label.text == "[%s] Abrir cofre — 30 pts" % expect[slot], "J%d aviso '%s'" % [slot + 1, label.text])
	# Dos raiders en el anillo: manda el más cercano.
	var other := _fake_player(2)
	add_child(other)
	other.position = Vector3(5, 0, 0)
	body.set("player_index", 0)
	body.position = Vector3(1, 0, 0)
	shrine._on_body_entered(other)
	await get_tree().process_frame
	_check(shrine._glyph_device == 0, "el más cercano (J1, DualSense)")
	other.position = Vector3(0.2, 0, 0)
	body.position = Vector3(6, 0, 0)
	await get_tree().create_timer(0.6).timeout
	_check(shrine._glyph_device == 3, "ahora el más cercano es J3 (Xbox): %d" % shrine._glyph_device)
	shrine._on_body_exited(other)
	_check(shrine._glyph_device == 0, "sale J3: vuelve J1")
	shrine.queue_free()
	body.queue_free()
	other.queue_free()


## Cartel de reanimar: el botón del compañero más cercano; al rescatar, solo
## el porcentaje.
func _test_revive() -> void:
	var devs: Array[int] = [0, 3]
	Coop.configure(2, devs, ["", ""] as Array[String])
	var prompt := RevivePrompt.new()
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.font_size = 52
	prompt.outline_size = 14
	prompt.position = Vector3(0, 2.0, 0)
	add_child(prompt)
	prompt.open()
	for dev: int in [0, 3]:
		prompt.refresh(false, 0.0, dev)
		await get_tree().process_frame
		var icon := prompt.get_node_or_null("GlyphIcon") as Sprite3D
		var fam := PadKind.family_for(dev)
		if _display:
			_check(icon != null and icon.visible, "reanimar %s con ícono" % fam)
			if not _shots.is_empty():
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(
						_shots.path_join("reanimar_%s.png" % fam))
		else:
			var want := "CAÍDO — mantén [%s] cerca" % ("Triángulo" if dev == 0 else "Y")
			_check(prompt.text == want, "reanimar '%s'" % prompt.text)
	prompt.refresh(true, 0.42, 3)
	var icon2 := prompt.get_node_or_null("GlyphIcon") as Sprite3D
	_check(prompt.text == "Reviviendo... 42%", "rescatando '%s'" % prompt.text)
	_check(icon2 == null or not icon2.visible, "rescatando sin ícono")
	prompt.refresh(false, 0.4, 3)
	if _display:
		_check(icon2 != null and icon2.visible, "suelta: vuelve el ícono")
	else:
		_check(prompt.text == "CAÍDO — mantén [Y] cerca", "suelta: '%s'" % prompt.text)
	prompt.close()
	prompt.queue_free()


## Botones de la sala co-op y ayudas con el mando fijo de un jugador.
func _test_lobby_and_hints() -> void:
	var lobby: CoopLobby = load("res://scripts/ui/meta/character_select/coop_lobby.gd").new()
	var shoulders: String = lobby._shoulders_text()
	_check("LB/RB" in shoulders and "L1/R1" in shoulders and "L/R" in shoulders,
			"gatillos de la sala: " + shoulders)
	lobby.free()
	var row := InputHints.build([["interact", "Abrir"]], 0)
	var rect := (row.get_child(0) as Control).get_child(0) as TextureRect
	if _display:
		var tex := rect.texture as ControllerIconTexture
		_check(tex != null and tex.force_type == ControllerIconTexture.ForceType.CONTROLLER
				and int(tex.force_device) == 0, "ayuda fija al mando 0")
	row.free()
	if not _display or _shots.is_empty():
		return
	# Hoja de muestra: cada tipo de mando con su ícono de jugador y sus ayudas.
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(40, 40)
	layer.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	for dev: int in [-1, 0, 2, 3, 6, 7]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 18)
		var button := Button.new()
		button.custom_minimum_size = Vector2(170, 36)
		button.text = "%s" % PadKind.display_name(dev)
		button.icon = PadGlyphs.texture_for_device(dev, "ui_accept")
		button.add_theme_constant_override("icon_max_width", 18)
		line.add_child(button)
		line.add_child(InputHints.build([["ui_accept", "Elegir"], ["ui_cancel", "Volver"],
				["interact", "Interactuar"], ["jump", "Saltar"], ["pause_game", "Pausa"]], dev))
		col.add_child(line)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join("sala_y_ayudas.png"))
	layer.queue_free()


## Se desconecta un mando y entra otro con el mismo número.
func _test_reconnect() -> void:
	var devs: Array[int] = [0, 2]
	Coop.configure(2, devs, ["", ""] as Array[String])
	_check(PadGlyphs.family(1) == &"xbox", "J2 Xbox antes")
	PadKind.test_pads[2] = {"name": "DualSense Wireless Controller", "vendor_id": 0x054C, "product_id": 0x0CE6}
	_check(PadGlyphs.family(1) == &"playstation", "J2 ahora DualSense")
	_check(PadGlyphs.prompt(1, "interact") == "[Triángulo]", "J2 prompt " + PadGlyphs.prompt(1, "interact"))


func _fake_player(slot: int) -> Node3D:
	var script := GDScript.new()
	script.source_code = "extends Node3D\nvar player_index: int = %d\n" % slot
	script.reload()
	var node := Node3D.new()
	node.set_script(script)
	node.add_to_group(&"player")
	return node
