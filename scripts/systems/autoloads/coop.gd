extends Node
## Autoload "Coop": configuración de la sesión de co-op local y cada ayudante
## que el resto del juego necesita para no suponer que "el jugador" es un
## solo nodo.
##
## - Sesión: player_count (1-4), un dispositivo por espacio (el espacio 0 es
##   teclado+mouse por defecto; los demás son ids de control) y un id de
##   CharacterCatalog por espacio. Lo configura el lobby de la pantalla de
##   selección; sobrevive a cambios de escena y a RunState.reset() igual que
##   GameConfig (Reintentar repite la misma party).
## - Entrada: en co-op cada espacio tiene su propio set de acciones del
##   InputMap ("p<slot>_move_left", etc.) atado SOLO a su dispositivo, así
##   cuatro personas pueden moverse a la vez sin pisarse. En solitario se
##   usan las acciones del proyecto (que además aceptan cualquier control,
##   así una persona puede jugar con control O teclado).
## - Consultas: jugador vivo más cercano o al azar, cantidad de vivos y una
##   foto del grupo por tick (el mismo truco para no reservar memoria que usa
##   EnemyBase con la horda). "Vivo" es "en el grupo player": un jugador
##   derribado sale del grupo hasta que lo reanimen, así todo sistema que
##   usa grupos (persecución enemiga, imán de gemas, interactuables) ignora
##   los cuerpos derribados sin hacer nada.

const MAX_PLAYERS: int = 4
## Dispositivo centinela del espacio de teclado+mouse.
const KEYBOARD_DEVICE: int = -1

## Acciones base que se clonan por espacio en co-op (deben existir en
## project.godot).
const BASE_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right",
	&"jump", &"sprint", &"interact",
	&"camera_mode", &"camera_zoom_in", &"camera_zoom_out",
	&"map_overlay",
]

## Zona muerta del stick derecho (0-1), compartida por toda cámara con control.
const LOOK_DEADZONE: float = 0.18
## Radianes por segundo de giro con el stick a fondo (antes de la
## sensibilidad del usuario).
const LOOK_SPEED: float = 2.6

## Botones del control (nombres de Xbox): A salta, X corre/derrapa,
## Y interactúa.
const PAD_JUMP_BUTTON := JOY_BUTTON_A
const PAD_SPRINT_BUTTON := JOY_BUTTON_X
const PAD_INTERACT_BUTTON := JOY_BUTTON_Y
## El equivalente de Tab en el control: Back/Select, donde todo juego pone
## el mapa.
const PAD_MAP_BUTTON := JOY_BUTTON_BACK

## Aviso en pantalla mientras haya espacios sin control (%s = "J2" o
## "J2 y J3").
const PAD_LOST_FORMAT: String = "%s sin control: reconéctalo"
## Aviso cuando ese espacio vuelve a tener control (%d = jugador).
const PAD_KEYBOARD_LEFT_FORMAT: String = "%s sin control: usa teclado"
const PAD_BACK_FORMAT: String = "%s: control conectado"
## Cada cuántos segundos de juego se repite el aviso de un control que falta,
## y cuántas veces como máximo por cada desconexión.
const PAD_LOST_REPEAT_SECONDS: float = 15.0
const PAD_LOST_REPEATS: int = 3
## Lo que dura un cartel de controles antes de mostrar el siguiente.
const PAD_BANNER_SECONDS: float = 3.5

## El control de un espacio de co-op se desconectó (connected = false) o
## volvió (true, quizás con otro id). La partida sigue; ese jugador queda
## quieto hasta que vuelva.
signal slot_pad_changed(slot: int, connected: bool)

var player_count: int = 1
## Dispositivo por espacio: KEYBOARD_DEVICE o un id de control.
var devices: Array[int] = [KEYBOARD_DEVICE]
## Id de CharacterCatalog por espacio; el espacio 0 copia
## GameConfig.selected_character_id.
var character_ids: Array[String] = []

## Foto del grupo "player" por tick de física (ver la de enemigos en
## EnemyBase): una horda de 200 pregunta por el jugador más cercano en cada
## tick, así el array del grupo se arma una vez por tick y no por enemigo.
var _players_snapshot: Array[Node3D] = []
## Controles de la sesión que se desconectaron y no han vuelto (ver
## is_device_lost). Se arma en configure() y lo mantiene joy_connection_changed.
var _lost_devices: Array[int] = []
## Control que tomó el espacio de teclado (J1 con teclado porque al empezar
## faltaba un control, y el control se prendió en plena partida); -1 = ninguno.
## Ese espacio sigue aceptando teclado y mouse además del control.
var _keyboard_slot_pad: int = -1
## Avisos de control esperando un HUD de partida (y que la pausa termine: este
## autoload se detiene con el árbol, así el cartel no se pierde detrás del
## menú de pausa o de las cartas).
## Se guarda por espacio (no texto) para que un mismo jugador no salga dos
## veces si desconecta y reconecta durante la pausa.
var _pending_back: Array[int] = []
var _pending_keyboard_left: Array[int] = []
## HUD (instance id) al que ya se le avisó de los espacios sin control; uno
## nuevo (otra partida, Reintentar) vuelve a recibir el aviso.
var _hud_told_id: int = 0
## Segundos de juego desde el último aviso de espacios sin control: otros
## carteles lo tapan, así que se repite cada PAD_LOST_REPEAT_SECONDS, unas
## pocas veces (alguien que se fue no debe tapar los carteles toda la partida).
var _lost_told_ago: float = 0.0
var _lost_repeats_left: int = 0
## Segundos que faltan para que el cartel anterior de controles termine: los
## avisos salen de a uno, así ninguno se corta ni tapa a otro.
var _banner_wait: float = 0.0
var _players_snapshot_frame: int = -1


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	set_process(false)


func is_coop() -> bool:
	return player_count > 1


## true si el control `device` de la sesión se desconectó y no ha vuelto (el
## teclado nunca se pierde). Las pantallas que solo escuchan al control de un
## jugador lo usan para no quedar trabadas si ese control se desconecta.
func is_device_lost(device: int) -> bool:
	return device != KEYBOARD_DEVICE and _lost_devices.has(device)


## La llama el lobby de selección justo antes de empezar una partida (y una
## vez con count 1 para volver a solitario). Rearma las acciones por espacio.
func configure(count: int, slot_devices: Array[int], slot_characters: Array[String]) -> void:
	player_count = clampi(count, 1, MAX_PLAYERS)
	# Se arma espacio por espacio, NO con resize(): un Array[int] rellena con
	# 0, y 0 es el id del PRIMER control conectado, no el centinela del
	# teclado; un espacio sin dispositivo debe caer al teclado.
	var resolved: Array[int] = []
	resolved.resize(player_count)
	for slot: int in player_count:
		resolved[slot] = slot_devices[slot] if slot < slot_devices.size() else KEYBOARD_DEVICE
	devices = resolved
	_lost_devices.clear()
	_keyboard_slot_pad = -1
	_pending_back.clear()
	_pending_keyboard_left.clear()
	_hud_told_id = 0
	_lost_told_ago = 0.0
	_lost_repeats_left = PAD_LOST_REPEATS
	_banner_wait = 0.0
	var connected := Input.get_connected_joypads()
	for device: int in devices:
		if device != KEYBOARD_DEVICE and not connected.has(device):
			_lost_devices.append(device)
	set_process(is_coop() and not _lost_slots().is_empty())
	character_ids = slot_characters.duplicate()
	character_ids.resize(player_count)
	invalidate_players()
	if player_count > 0 and not character_ids[0].is_empty():
		GameConfig.selected_character_id = character_ids[0]
	_rebuild_slot_actions()


## Id de personaje con que aparece un espacio; los vacíos usan la selección
## de solitario (espacio 0) o el valor por defecto del catálogo.
func character_for_slot(slot: int) -> String:
	if slot < character_ids.size() and not character_ids[slot].is_empty():
		return character_ids[slot]
	return GameConfig.selected_character_id


func device_for_slot(slot: int) -> int:
	return devices[slot] if slot < devices.size() else KEYBOARD_DEVICE


## true si en co-op la entrada de `device` (un id de control o
## KEYBOARD_DEVICE para teclado y mouse) es del espacio `slot`.
func slot_accepts_device(slot: int, device: int) -> bool:
	var own := device_for_slot(slot)
	if device == own:
		return true
	return own == KEYBOARD_DEVICE and _keyboard_slot_pad >= 0 and device == _keyboard_slot_pad


## true si una pantalla que solo escucha al dueño de `slot` (las cartas de
## mejora) debe dejar contestar a cualquiera: el espacio quedó sin control, o
## es J1 en teclado y se le cayó el control que estaba usando (en la feria
## nadie está en el teclado, así la carta no deja el juego detenido).
func slot_pick_open(slot: int) -> bool:
	if is_slot_lost(slot):
		return true
	return device_for_slot(slot) == KEYBOARD_DEVICE and _keyboard_slot_pad >= 0 \
			and is_device_lost(_keyboard_slot_pad)


## true si el espacio quedó sin con qué jugar: su control se desconectó (o el
## control que tomó el espacio de teclado). Las pantallas que solo escuchan al
## dueño dejan contestar a cualquiera mientras tanto.
func is_slot_lost(slot: int) -> bool:
	# El espacio del teclado nunca queda sin con qué jugar: si se le cae el
	# control que adoptó, sigue con teclado y mouse.
	return is_device_lost(device_for_slot(slot))


## Nombre de acción que debe leer un espacio. En solitario (y para un
## espacio fuera de rango) se usa la acción del proyecto, así siguen
## funcionando los atajos existentes y los eventos de cualquier control.
func action(slot: int, base: StringName) -> StringName:
	if not is_coop() or slot >= player_count:
		return base
	return StringName("p%d_%s" % [slot, base])


## Vector de mirada del stick derecho para el dispositivo de un espacio, con
## zona muerta, en [-1, 1] por eje. El espacio de teclado (y el solitario)
## acepta también CUALQUIER control conectado.
func look_vector(slot: int) -> Vector2:
	var device := device_for_slot(slot)
	if device != KEYBOARD_DEVICE:
		return _pad_look(device)
	if is_coop():
		# En co-op el espacio de teclado es dueño del mouse; los controles son
		# de los demás, salvo el que tomó este espacio en plena partida.
		return _pad_look(_keyboard_slot_pad) if _keyboard_slot_pad >= 0 else Vector2.ZERO
	var best := Vector2.ZERO
	for pad: int in Input.get_connected_joypads():
		var candidate := _pad_look(pad)
		if candidate.length_squared() > best.length_squared():
			best = candidate
	return best


func _pad_look(device: int) -> Vector2:
	if is_device_lost(device):
		# Un control desconectado puede dejar su último valor de eje guardado:
		# la cámara no debe seguir girando sola.
		return Vector2.ZERO
	var raw := Vector2(
			Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
	if raw.length() < LOOK_DEADZONE:
		return Vector2.ZERO
	# Reescala para que el movimiento empiece en cero justo pasada la zona muerta.
	return raw.normalized() * minf((raw.length() - LOOK_DEADZONE) / (1.0 - LOOK_DEADZONE), 1.0)


# --- Consultas de party (la respuesta a "¿qué jugador?" de todo sistema) -----

## Jugador VIVO más cercano a `from`, o null si nadie está en pie. Reemplaza
## a get_first_node_in_group("player") en todo uso por posición
## (persecución enemiga, imán de gemas, anillos de spawn).
func nearest_player(tree: SceneTree, from: Vector3) -> Node3D:
	var nearest: Node3D = null
	var best := INF
	for player: Node3D in _players_this_tick(tree):
		if not _is_standing(player):
			continue
		var dist := from.distance_squared_to(player.global_position)
		if dist < best:
			best = dist
			nearest = player
	return nearest


## Un jugador vivo al azar, uniforme (anclas de anillo de spawn), o null.
## Orden del RNG: un pick_random por llamada.
func random_player(tree: SceneTree) -> Node3D:
	var alive: Array[Node3D] = alive_players(tree)
	return alive.pick_random() if not alive.is_empty() else null


func alive_players(tree: SceneTree) -> Array[Node3D]:
	var alive: Array[Node3D] = []
	for player: Node3D in _players_this_tick(tree):
		if _is_standing(player):
			alive.append(player)
	return alive


func alive_player_count(tree: SceneTree) -> int:
	return alive_players(tree).size()


## Tira la foto por tick. Llámala cuando la party cambie fuera del borde
## normal del tick (un espacio derribado o reanimado, una sesión nueva).
func invalidate_players() -> void:
	_players_snapshot_frame = -1
	_players_snapshot.clear()


## Quien lee la foto vuelve a revisar el grupo en vez de confiar en la
## caché: este archivo promete que un raider derribado sale del grupo, y una
## foto vieja rompería esa promesa justo en el frame en que alguien cae.
static func _is_standing(player: Node3D) -> bool:
	return is_instance_valid(player) and player.is_inside_tree() \
			and player.is_in_group(&"player")


func _players_this_tick(tree: SceneTree) -> Array[Node3D]:
	var frame := Engine.get_physics_frames()
	if frame != _players_snapshot_frame:
		_players_snapshot_frame = frame
		_players_snapshot.clear()
		for node: Node in tree.get_nodes_in_group(&"player"):
			var player := node as Node3D
			if player != null:
				_players_snapshot.append(player)
	return _players_snapshot


# --- Acciones del InputMap por espacio --------------------------------------

## (Re)crea "p<slot>_<acción>" para cada espacio de co-op, atada solo a su
## dispositivo: los de teclado clonan los eventos de teclado del proyecto y
## los de control reciben stick+botones fijados a su id. Primero se borran
## las acciones viejas, así cambiar dispositivos entre partidas queda limpio.
func _rebuild_slot_actions() -> void:
	_clear_slot_actions()
	if not is_coop():
		return
	for slot: int in player_count:
		_build_slot_actions(slot)


## Crea las acciones de un espacio para su dispositivo actual (antes borra
## las que tuviera, por si el control cambió de id al reconectarse).
func _build_slot_actions(slot: int) -> void:
	var device := device_for_slot(slot)
	for base: StringName in BASE_ACTIONS:
		var slot_action := action(slot, base)
		if InputMap.has_action(slot_action):
			InputMap.erase_action(slot_action)
		InputMap.add_action(slot_action, 0.5)
		if device == KEYBOARD_DEVICE:
			for event: InputEvent in InputMap.action_get_events(base):
				if event is InputEventKey or event is InputEventMouseButton:
					InputMap.action_add_event(slot_action, event.duplicate())
			if _keyboard_slot_pad >= 0:
				for event: InputEvent in _pad_events_for(base, _keyboard_slot_pad):
					InputMap.action_add_event(slot_action, event)
		else:
			for event: InputEvent in _pad_events_for(base, device):
				InputMap.action_add_event(slot_action, event)


# --- Controles que se desconectan en plena partida ---------------------------

## Un control se desconecta: su espacio suelta todo lo que tenía apretado
## (si no, ese jugador seguiría corriendo solo) y se avisa en pantalla hasta
## que vuelva. Al volver, si trae el mismo id las acciones siguen sirviendo;
## si Windows le da otro id, lo toma el primer espacio que perdió su control.
## Un control nuevo sin espacio perdido toma el espacio de teclado, si hay
## uno (en la feria nadie juega con teclado: J1 queda en teclado solo si un
## control estaba apagado al apretar Iniciar).
func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not is_coop():
		return
	var slot := devices.find(device)
	if slot == -1 and device == _keyboard_slot_pad:
		slot = devices.find(KEYBOARD_DEVICE)
	if not connected:
		if slot == -1:
			return
		if not _lost_devices.has(device):
			_lost_devices.append(device)
		_pending_back.erase(slot)
		if devices[slot] == KEYBOARD_DEVICE:
			# J1 sigue con teclado: no se le sueltan las teclas que tiene
			# apretadas (Godot ya limpia el estado del control que se fue).
			if not _pending_keyboard_left.has(slot):
				_pending_keyboard_left.append(slot)
		else:
			for base: StringName in BASE_ACTIONS:
				var slot_action := action(slot, base)
				if InputMap.has_action(slot_action):
					Input.action_release(slot_action)
			_hud_told_id = 0
			_lost_repeats_left = PAD_LOST_REPEATS
		set_process(true)
		slot_pad_changed.emit(slot, false)
		return
	var was_lost := _lost_devices.has(device)
	_lost_devices.erase(device)
	if slot != -1 and not was_lost:
		return
	if slot == -1:
		for candidate: int in player_count:
			if devices[candidate] != KEYBOARD_DEVICE and is_device_lost(devices[candidate]):
				slot = candidate
				# El id viejo ya no es de nadie: si vuelve, es un control nuevo.
				_lost_devices.erase(devices[slot])
				devices[slot] = device
				_build_slot_actions(slot)
				break
	if slot == -1:
		var keyboard_slot := devices.find(KEYBOARD_DEVICE)
		if keyboard_slot == -1 or (_keyboard_slot_pad >= 0 \
				and not is_device_lost(_keyboard_slot_pad)):
			return
		slot = keyboard_slot
		_keyboard_slot_pad = device
		_build_slot_actions(slot)
	# Un zumbido corto: con controles iguales, así quien lo prendió sabe que
	# es el de ese jugador.
	# Solo en partida: en el menú se confundiría con el zumbido del lobby.
	if get_tree().get_first_node_in_group(&"hud") != null:
		Input.start_joy_vibration(device, 0.3, 0.6, 0.3)
	_pending_keyboard_left.erase(slot)
	if not _pending_back.has(slot):
		_pending_back.append(slot)
	set_process(true)
	slot_pad_changed.emit(slot, true)


## Muestra los avisos cuando hay un HUD de partida y el juego no está en
## pausa (este nodo se detiene con el árbol). Mientras falte algún control, un
## HUD nuevo también recibe el aviso.
func _process(delta: float) -> void:
	# La espera del cartel anterior corre aunque no quede nada que decir: si
	# no, quedaría congelada y el próximo aviso saldría 3,5 s tarde.
	_banner_wait = maxf(_banner_wait - delta, 0.0)
	var lost := _lost_slots()
	if not is_coop() or (lost.is_empty() and _pending_back.is_empty() \
			and _pending_keyboard_left.is_empty()):
		if _banner_wait <= 0.0:
			set_process(false)
		return
	# El HUD es un CanvasLayer; oculto (una escena del jefe) el cartel no se
	# vería, así que el aviso espera.
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud == null or not bool(hud.get(&"visible")):
		return
	_lost_told_ago += delta
	if _banner_wait > 0.0:
		return
	# Un aviso por cartel, una línea corta: announce reemplaza el texto y el
	# cartel compacto de ui-v2 tiene una sola línea. Lo que falta va primero.
	var line := ""
	if not lost.is_empty() and (hud.get_instance_id() != _hud_told_id \
			or (_lost_repeats_left > 0 and _lost_told_ago >= PAD_LOST_REPEAT_SECONDS)):
		if hud.get_instance_id() == _hud_told_id:
			_lost_repeats_left -= 1
		_hud_told_id = hud.get_instance_id()
		_lost_told_ago = 0.0
		line = PAD_LOST_FORMAT % _slot_names(lost)
	elif not _pending_keyboard_left.is_empty():
		line = PAD_KEYBOARD_LEFT_FORMAT % _slot_names(_pending_keyboard_left)
		_pending_keyboard_left.clear()
	elif not _pending_back.is_empty():
		var back: Array[int] = []
		for slot: int in _pending_back:
			if not lost.has(slot):
				back.append(slot)
		_pending_back.clear()
		if not back.is_empty():
			line = PAD_BACK_FORMAT % _slot_names(back)
	if not line.is_empty():
		hud.call(&"announce", line)
		_banner_wait = PAD_BANNER_SECONDS
	elif lost.is_empty():
		set_process(false)


## Controles que usaba el grupo: uno por espacio con control, más el que
## adoptó el espacio de teclado. El lobby lo usa para notar uno dormido.
func party_pad_count() -> int:
	var count := 0
	for device: int in devices:
		if device != KEYBOARD_DEVICE:
			count += 1
	if _keyboard_slot_pad >= 0:
		count += 1
	return count


## "J2", "J2 y J3", "J2, J3 y J4".
func _slot_names(slots: Array[int]) -> String:
	var sorted_slots := slots.duplicate()
	sorted_slots.sort()
	var names: Array[String] = []
	for slot: int in sorted_slots:
		names.append("J%d" % (slot + 1))
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + " y " + names[-1]


## Espacios que hoy no tienen con qué jugar.
func _lost_slots() -> Array[int]:
	var lost: Array[int] = []
	for slot: int in player_count:
		if is_slot_lost(slot):
			lost.append(slot)
	return lost


func _clear_slot_actions() -> void:
	for slot: int in MAX_PLAYERS:
		for base: StringName in BASE_ACTIONS:
			var slot_action := StringName("p%d_%s" % [slot, base])
			if InputMap.has_action(slot_action):
				InputMap.erase_action(slot_action)


## Eventos de control para una acción base, fijados a `device`: stick
## izquierdo para moverse y botones para el resto (como los atajos de
## cualquier control de project.godot).
func _pad_events_for(base: StringName, device: int) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	match base:
		&"move_forward":
			events.append(_axis_event(device, JOY_AXIS_LEFT_Y, -1.0))
		&"move_back":
			events.append(_axis_event(device, JOY_AXIS_LEFT_Y, 1.0))
		&"move_left":
			events.append(_axis_event(device, JOY_AXIS_LEFT_X, -1.0))
		&"move_right":
			events.append(_axis_event(device, JOY_AXIS_LEFT_X, 1.0))
		&"jump":
			events.append(_button_event(device, PAD_JUMP_BUTTON))
		&"sprint":
			events.append(_button_event(device, PAD_SPRINT_BUTTON))
			events.append(_button_event(device, JOY_BUTTON_LEFT_SHOULDER))
		&"interact":
			events.append(_button_event(device, PAD_INTERACT_BUTTON))
		&"map_overlay":
			events.append(_button_event(device, PAD_MAP_BUTTON))
		&"camera_mode":
			events.append(_button_event(device, JOY_BUTTON_RIGHT_STICK))
		&"camera_zoom_in":
			events.append(_button_event(device, JOY_BUTTON_DPAD_UP))
		&"camera_zoom_out":
			events.append(_button_event(device, JOY_BUTTON_DPAD_DOWN))
	return events


func _axis_event(device: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


func _button_event(device: int, button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	return event
