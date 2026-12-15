extends Node
## Arnés del foco con control en los menús. En cada tamaño de WINDOWS abre
## cada pantalla (menú, Ajustes, selector, Colección y cada categoría,
## Armería, Misiones) y la recorre solo con la cruceta de un control
## simulado, desde el foco inicial hacia todo lo que se alcance. También las
## de partida que se pueden abrir solas: el menú de pausa (con Start), su
## «¿Salir de la incursión?» y la pantalla de fin. Revisa:
##   - que al primer botón del control haya algo con foco;
##   - que ningún movimiento deje el foco en nada, en algo oculto o fuera de
##     la pantalla, ni con su anillo cortado (una lista con scroll debe
##     seguir al foco);
##   - que todo lo enfocable y visible de la pantalla sea alcanzable;
##   - que los otros tres controles (ranuras 1 a 3) también muevan el foco;
##   - que las flechas del teclado lleven al mismo lugar que la cruceta;
##   - que B / Círculo cierre la pantalla (vuelve atrás) o el panel.
## Las imágenes de los botones por tipo de control (PlayStation, Xbox,
## Switch, genérico) las revisa PadGlyphProbe; el foco no depende del tipo.
##
## No es parte de tools/verificar.sh. Se corre a mano:
##   BONK_SAVE_PATH=/tmp/x.json godot --headless --fixed-fps 60 \
##     res://scenes/tests/PadFocusProbe.tscn
## Desbloquea todo en el guardado que usa: dale uno de prueba con BONK_SAVE_PATH.
## PAD_FOCUS_ONLY=armeria,coleccion_weapons prueba solo esas pantallas.
## Salida:
##   PadFocusProbe: <pantalla> <ancho>x<alto> ok reached=<n>   una por caso
##   PadFocusProbe: <n> cases, <m> fails                       al final
## Cualquier falla es un push_error; sale con 1 si hubo alguna.

## Ventanas a probar: 16:9 (el lienzo de 1280x720 a 1x, 1.5x y 3x) y 16:10
## (lienzo de 1280x831).
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1512, 982),
	Vector2i(1920, 1080), Vector2i(3840, 2160)]
## Tope de controles visitados por pantalla (la Colección tiene decenas).
const MAX_VISITS: int = 160
## Frames tras cada botón: el foco cambia en el acto, el scroll sigue después.
const STEP_FRAMES: int = 3
const SETTLE_FRAMES: int = 40
## Píxeles de tolerancia al comparar el anillo con la pantalla y los recortes.
const SLACK: float = 0.75
const PAUSE_MENU := "res://scenes/ui/PauseMenu.tscn"
const RUN_END := "res://scenes/ui/RunEndScreen.tscn"
const DIRECTIONS: Array[JoyButton] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]


func _ready() -> void:
	_spawn.call_deferred()


func _spawn() -> void:
	var driver := Driver.new()
	driver.name = "PadFocusDriver"
	# La pausa y la pantalla de fin pausan el árbol: el arnés sigue igual.
	driver.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(driver)


class Driver extends Node:
	var _cases: int = 0
	var _fails: int = 0

	func _ready() -> void:
		_run.call_deferred()

	func _run() -> void:
		_prepare_save()
		var screens := _screens()
		var only := OS.get_environment("PAD_FOCUS_ONLY").split(",", false)
		if not only.is_empty():
			screens = screens.filter(func(screen: Dictionary) -> bool:
				return only.has(String(screen.tag)))
		for window: Vector2i in WINDOWS:
			get_tree().root.size = window
			for screen: Dictionary in screens:
				await _probe(screen, window)
		print("PadFocusProbe: %d cases, %d fails" % [_cases, _fails])
		get_tree().quit(1 if _fails > 0 else 0)

	## Todo desbloqueado y visto, así cada pantalla está completa.
	func _prepare_save() -> void:
		for row: Dictionary in CharacterCatalog.CHARACTER_LIBRARY:
			if not SaveData.unlocked_character_ids.has(String(row.id)):
				SaveData.unlocked_character_ids.append(String(row.id))
		for row: Dictionary in CollectionEntries.BESTIARY:
			SaveData.counters["kills_" + String(row.id)] = 2

	func _screens() -> Array[Dictionary]:
		var list: Array[Dictionary] = [
			{"tag": "menu", "path": ScenePaths.MAIN_MENU},
			{"tag": "ajustes", "path": ScenePaths.MAIN_MENU, "panel": true},
			{"tag": "selector", "path": ScenePaths.CHARACTER_SELECT},
			{"tag": "coleccion", "path": ScenePaths.COLLECTION},
			{"tag": "armeria", "path": ScenePaths.RELIC_SHOP},
			{"tag": "misiones", "path": ScenePaths.QUEST_LOG},
			{"tag": "pausa", "path": PAUSE_MENU, "open": "pause"},
			{"tag": "confirmar_salida", "path": PAUSE_MENU, "open": "confirm"},
			{"tag": "fin", "path": RUN_END, "open": "run_end"},
		]
		for category: String in [CollectionEntries.RAIDERS, CollectionEntries.ENEMIES,
				CollectionEntries.MAPS, CollectionEntries.ITEMS, CollectionEntries.TOMES,
				CollectionEntries.WEAPONS]:
			list.append({"tag": "coleccion_" + category,
					"path": ScenePaths.COLLECTION_BROWSER, "category": category})
		return list

	func _probe(screen: Dictionary, window: Vector2i) -> void:
		_cases += 1
		var where := "%s %dx%d" % [screen.tag, window.x, window.y]
		var fails_before := _fails
		if screen.has("category"):
			CollectionBrowser.category = String(screen.category)
		get_tree().change_scene_to_file(String(screen.path))
		await _frames(SETTLE_FRAMES)
		var scope: Node = get_tree().current_scene
		if screen.get("panel", false):
			var panel := scope.get_node("%SettingsPanel") as SettingsPanel
			panel.open()
			await _frames(SETTLE_FRAMES)
			scope = panel
		if screen.has("open"):
			scope = await _open_in_run(String(screen.open), scope)
		await _button(0, JOY_BUTTON_DPAD_DOWN)
		var start := _focus()
		if start == null or not scope.is_ancestor_of(start):
			_fail(where, "no focus in the screen after the first pad press (%s)" % _name(start))
			return
		var reached := await _walk(where, scope, start)
		_check_coverage(where, scope, reached)
		await _check_other_pads(where, start)
		await _check_keyboard(where, start)
		await _check_cancel(where, screen, scope)
		RunState.run_active = false
		get_tree().paused = false
		if _fails == fails_before:
			print("PadFocusProbe: %s ok reached=%d" % [where, reached.size()])

	## Recorre a lo ancho: desde cada control alcanzado prueba las cuatro
	## direcciones de la cruceta.
	func _walk(where: String, scope: Node, start: Control) -> Dictionary:
		var reached: Dictionary = {start: true}
		var queue: Array[Control] = [start]
		var visits := 0
		while not queue.is_empty() and visits < MAX_VISITS:
			var from: Control = queue.pop_front()
			visits += 1
			for direction: JoyButton in DIRECTIONS:
				if not is_instance_valid(from) or not from.is_visible_in_tree():
					break
				from.grab_focus()
				await _frames(1)
				await _button(0, direction)
				var to := _focus()
				if to == null:
					_fail(where, "focus lost moving %s from %s" % [_dir(direction), _name(from)])
					continue
				if to == from or reached.has(to):
					continue
				if not scope.is_ancestor_of(to):
					_fail(where, "%s from %s leaves the screen to %s" % [_dir(direction),
							_name(from), _name(to)])
					continue
				reached[to] = true
				queue.append(to)
				await _frames(STEP_FRAMES * 4)
				_check_visible(where, to)
		return reached

	## El control con foco está visible y su anillo entero dentro de la
	## ventana y de cada antecesor que recorta.
	func _check_visible(where: String, control: Control) -> void:
		if not control.is_visible_in_tree():
			_fail(where, "focus on hidden %s" % _name(control))
			return
		var ring := control.get_global_rect().grow(UiTheme.FOCUS_RING_EXPAND)
		var view := get_viewport().get_visible_rect().grow(SLACK)
		if not view.encloses(ring):
			_fail(where, "%s ring %s is outside the window %s" % [_name(control), ring, view])
		var parent := control.get_parent_control()
		while parent != null:
			if parent.clip_contents and not parent.get_global_rect().grow(SLACK).encloses(ring):
				_fail(where, "%s ring %s cut by %s %s" % [_name(control), ring,
						parent.name, parent.get_global_rect()])
			parent = parent.get_parent_control()

	## Todo lo enfocable y visible de la pantalla se alcanza con la cruceta.
	func _check_coverage(where: String, scope: Node, reached: Dictionary) -> void:
		for node: Node in scope.find_children("*", "Control", true, false):
			var control := node as Control
			if control.focus_mode != Control.FOCUS_ALL or not control.is_visible_in_tree():
				continue
			if not reached.has(control):
				_fail(where, "%s is focusable but no pad move reaches it" % _name(control))

	## Las ranuras 1 a 3 (otro control cada una) también mueven el foco.
	func _check_other_pads(where: String, start: Control) -> void:
		for device in range(1, 4):
			start.grab_focus()
			await _frames(1)
			var moved := false
			for direction: JoyButton in DIRECTIONS:
				await _button(device, direction)
				if _focus() != start:
					moved = true
					break
			if not moved:
				_fail(where, "pad %d cannot move the focus from %s" % [device, _name(start)])

	## Desde el foco inicial, cada flecha lleva al mismo control que la cruceta.
	func _check_keyboard(where: String, start: Control) -> void:
		var keys := {JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN,
				JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT}
		for direction: JoyButton in DIRECTIONS:
			if start is Slider and (direction == JOY_BUTTON_DPAD_LEFT \
					or direction == JOY_BUTTON_DPAD_RIGHT):
				continue
			start.grab_focus()
			await _frames(1)
			await _button(0, direction)
			var by_pad := _focus()
			start.grab_focus()
			await _frames(1)
			await _key(keys[direction])
			var by_key := _focus()
			if by_key != by_pad:
				_fail(where, "%s from %s: pad goes to %s, keyboard to %s" % [_dir(direction),
						_name(start), _name(by_pad), _name(by_key)])

	## Abre una pantalla de partida como lo hace el juego y devuelve lo que se
	## recorre: el panel de la pausa, su cuadro de confirmación o la pantalla
	## de fin entera.
	func _open_in_run(kind: String, scene: Node) -> Node:
		if kind == "run_end":
			scene.call("open", false)
			await _frames(SETTLE_FRAMES)
			return scene
		RunState.run_active = true
		await _button(0, JOY_BUTTON_START)
		await _frames(SETTLE_FRAMES)
		var panel := scene.get_node("Root/Center/MenuPanel")
		if kind == "pause":
			return panel
		(panel.get_node("VBox/ExtractButton") as Button).pressed.emit()
		await _frames(SETTLE_FRAMES)
		return scene.get_node("Root/Center/ConfirmLeave")

	## B / Círculo: el panel se cierra o la pantalla vuelve atrás. El menú
	## principal no tiene a dónde volver.
	func _check_cancel(where: String, screen: Dictionary, scope: Node) -> void:
		if screen.tag == "menu" or screen.tag == "fin":
			return
		var before := get_tree().current_scene
		await _button(0, JOY_BUTTON_B)
		await _frames(SETTLE_FRAMES)
		if screen.has("open"):
			if (scope as Control).is_visible_in_tree():
				_fail(where, "B does not close %s" % scope.name)
			if screen.open == "confirm" and not (before.get_node(
					"Root/Center/MenuPanel") as Control).is_visible_in_tree():
				_fail(where, "B on the confirmation does not go back to the pause menu")
		elif screen.get("panel", false):
			if (scope as Control).visible:
				_fail(where, "B does not close the panel")
		elif get_tree().current_scene == before:
			_fail(where, "B does not leave the screen")

	func _button(device: int, button: JoyButton) -> void:
		for pressed: bool in [true, false]:
			var event := InputEventJoypadButton.new()
			event.device = device
			event.button_index = button
			event.pressed = pressed
			Input.parse_input_event(event)
			await _frames(STEP_FRAMES)

	func _key(key: Key) -> void:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			Input.parse_input_event(event)
			await _frames(STEP_FRAMES)

	func _focus() -> Control:
		return get_viewport().gui_get_focus_owner()

	func _name(control: Control) -> String:
		if control == null:
			return "null"
		var scene := get_tree().current_scene
		return String(scene.get_path_to(control)) if scene != null and scene.is_ancestor_of(control) \
				else String(control.name)

	func _dir(button: JoyButton) -> String:
		return {JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down",
				JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right"}[button]

	func _fail(where: String, message: String) -> void:
		_fails += 1
		push_error("PadFocusProbe: %s: %s" % [where, message])

	func _frames(count: int) -> void:
		for i in count:
			await get_tree().process_frame
