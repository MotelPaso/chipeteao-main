class_name PickGate
extends Node
## Puerta de entrada de las pantallas que aparecen solas en medio del juego y
## se contestan eligiendo: las cartas de mejora y de altar (UpgradeCardUI) y
## el fin de partida (RunEndScreen). Va como hijo de la pantalla.
##
## - Eligen con ui_pick (E, Enter, Triángulo/Y), nunca con ui_accept: Espacio
##   y Cruz también saltan, y una pantalla que aparece en medio de un salto
##   no debe elegirse sola. ui_pick aprieta el botón con foco igual que un
##   clic: al bajar se aplasta (button_down) y al soltar elige.
##   El fin de partida acepta también ui_accept (accept_picks).
## - Al aparecer (open()) no acepta ninguna pulsación durante
##   input_grace_seconds, y después solo una pulsación NUEVA: una tecla que ya
##   venía apretada no elige ni al soltarse.
## - El clic del mouse sigue llegando a los botones, salvo durante la espera.
##   Moverse entre botones (flechas, cruceta) nunca se bloquea.
## Los demás menús (pausa, vendedor, ruleta, menú principal) siguen con
## ui_accept y no usan esto.

## owner_slot de "cualquier jugador" (el valor de solitario).
const ANY_SLOT: int = -1
## Acción que elige (project.godot).
const PICK_ACTION: StringName = &"ui_pick"
## Acción de aceptar de Godot: aquí se traga entera, así los botones no la ven.
const ACCEPT_ACTION: StringName = &"ui_accept"
## Acción que abre el menú de pausa (project.godot).
const PAUSE_ACTION: StringName = &"pause_game"
## Acciones de la cámara (rueda y cruceta arriba/abajo): las de los demás
## jugadores siguen hasta su raider aunque compartan botón con ui_up/ui_down.
const CAMERA_ACTIONS: Array[StringName] = [&"camera_zoom_in", &"camera_zoom_out"]
## Acciones con las que la interfaz de Godot mueve el foco o aprieta un botón.
const GUI_ACTIONS: Array[StringName] = [
	&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right", &"ui_up", &"ui_down",
	&"ui_focus_next", &"ui_focus_prev",
]

@export_group("Entrada")
## Segundos desde que aparece la pantalla en los que se ignora toda
## pulsación (teclado, mando y mouse).
@export var input_grace_seconds: float = 0.4

@export_group("Indicación")
## Opacidad (0-1) de la indicación de botón mientras dura la espera; se
## enciende del todo cuando ya se puede elegir.
@export_range(0.0, 1.0) var hint_waiting_alpha: float = 0.4
## Segundos que tarda la indicación en encenderse al terminar la espera.
@export var hint_ready_fade_time: float = 0.12

## Fila de indicaciones de la pantalla (InputHints): se atenúa durante la
## espera. Opcional; la asigna la pantalla dueña.
var hint: CanvasItem = null

## Momento de la última apertura, en microsegundos de reloj real (la pausa y
## el hit-stop no lo frenan).
var _opened_usec: int = 0
var _hint_tween: Tween = null
## Botón aplastado con ui_pick que espera la soltada para elegir.
var _held: BaseButton = null
## Co-op: solo el control (o teclado y mouse) de este jugador (espacio de
## Coop, desde 0) puede contestar la pantalla. ANY_SLOT = cualquiera, como en
## solitario. Lo fija la pantalla dueña en cada apertura. Si ese jugador se
## queda sin control, vuelve a contestar cualquiera, así la partida no queda
## trabada.
var owner_slot: int = ANY_SLOT
## Co-op sin pausa (CoopLivePick): los demás siguen jugando mientras el dueño
## elige. Sus pulsaciones que no mueven la interfaz (Y para interactuar,
## Start, la cámara) siguen hasta el juego; solo se les quitan las que
## moverían el foco o apretarían la carta. Si el dueño se queda sin control,
## nadie más contesta por él: elige la cuenta regresiva (así nadie pierde su
## Y para revivir). Lo fija la pantalla dueña.
var live: bool = false
## true si ui_accept (A, Cruz, Espacio) también elige. Solo para pantallas que
## llegan cuando nadie está saltando a propósito (el fin de partida): la espera
## y la regla de pulsación nueva ya frenan un salto que venía apretado.
var accept_picks: bool = false


func _ready() -> void:
	# Un mando que se conecta o cambia de dueño con la pantalla abierta.
	PadGlyphs.changed.connect(_aim_hint)


## La llama la pantalla cada vez que aparece (también entre elecciones
## encadenadas): reinicia la espera.
func open() -> void:
	_opened_usec = Time.get_ticks_usec()
	_release_held(false)
	if hint == null:
		return
	_aim_hint()
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	hint.modulate.a = hint_waiting_alpha
	_hint_tween = create_tween()
	_hint_tween.set_ignore_time_scale(true)
	_hint_tween.tween_property(hint, "modulate:a", 1.0, hint_ready_fade_time) \
			.set_delay(input_grace_seconds).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)


## true cuando ya pasó la espera desde la última apertura.
func is_ready() -> bool:
	return Time.get_ticks_usec() - _opened_usec >= int(input_grace_seconds * 1000000.0)


func _input(event: InputEvent) -> void:
	var screen := get_parent() as CanvasLayer
	if screen == null or not screen.visible:
		return
	var open_to_all := Coop.slot_pick_open(owner_slot) and not live
	if owner_slot != ANY_SLOT and Coop.is_coop() and not open_to_all:
		var from_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
		var device := event.device if from_pad else Coop.KEYBOARD_DEVICE
		if not Coop.slot_accepts_device(owner_slot, device):
			# El control de otro jugador: ni elige ni mueve el foco.
			if not live or _moves_interface(event):
				get_viewport().set_input_as_handled()
			return
	var click := event as InputEventMouseButton
	if click != null:
		if click.pressed and not is_ready():
			get_viewport().set_input_as_handled()
		return
	if not (event.is_action(PICK_ACTION) or event.is_action(ACCEPT_ACTION)):
		return
	# Se traga siempre (apretar y soltar): un botón con foco nunca recibe
	# ui_accept, y Enter (que está en las dos) se atiende solo aquí.
	get_viewport().set_input_as_handled()
	if _is_pick(event) and event.is_pressed() and not event.is_echo():
		if is_ready():
			_hold_focused()
	elif _is_pick(event) and event.is_released():
		_release_held(true)


## Los íconos de la fila muestran el botón del mando de owner_slot (en co-op
## cada uno ve el suyo); con ANY_SLOT siguen al último dispositivo usado.
func _aim_hint() -> void:
	if hint == null:
		return
	var device := PadGlyph.FOLLOW_LAST if owner_slot == ANY_SLOT \
			else PadGlyph.device_for_slot(owner_slot)
	PadGlyph.aim_all(hint, device)


## true si `event` es la acción que elige en esta pantalla.
func _is_pick(event: InputEvent) -> bool:
	return event.is_action(PICK_ACTION) or (accept_picks and event.is_action(ACCEPT_ACTION))


## Aplasta el botón con foco, si es de esta pantalla y se puede apretar.
func _hold_focused() -> void:
	_release_held(false)
	var button := get_viewport().gui_get_focus_owner() as BaseButton
	if not _can_press(button):
		return
	_held = button
	button.button_down.emit()


## Suelta el botón aplastado. Con `pick`, elige si sigue con foco y se puede
## apretar (como un clic que se suelta sobre el botón).
func _release_held(pick: bool) -> void:
	if not is_instance_valid(_held):
		_held = null
		return
	var button := _held
	_held = null
	button.button_up.emit()
	if pick and _can_press(button) and button.has_focus():
		button.pressed.emit()


## true si la interfaz reaccionaría a `event`: navegar, aceptar, cancelar o
## un clic (ui_pick no, porque los botones no lo escuchan; lo atiende esta
## puerta).
func _moves_interface(event: InputEvent) -> bool:
	for action: StringName in CAMERA_ACTIONS:
		if event.is_action(action):
			return false
	if event is InputEventMouseButton:
		return true
	# Esc también es ui_cancel, pero aquí abre el menú de pausa (ninguna carta
	# lo escucha): quien juega con teclado tiene que poder pausar.
	if event.is_action(PAUSE_ACTION):
		return false
	for action: StringName in GUI_ACTIONS:
		if event.is_action(action):
			return true
	return false


func _can_press(button: BaseButton) -> bool:
	return button != null and not button.disabled and button.is_visible_in_tree() \
			and get_parent().is_ancestor_of(button)
