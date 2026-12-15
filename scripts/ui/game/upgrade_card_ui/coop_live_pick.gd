class_name CoopLivePick
extends Node
## Co-op: el selector de cartas sin detener la partida. Va como hijo de
## UpgradeCardUI (nodo LivePick). En vez de pausar el árbol para todos, el
## selector se dibuja achicado dentro de la vista del jugador dueño de la
## carta y los demás siguen jugando. Mientras elige, ese raider se queda
## quieto y no recibe daño (Player.set_choosing_card). Si no elige en
## pick_seconds, se elige sola la carta marcada, así nadie queda congelado y
## protegido para siempre. En solitario no hace nada: el selector pausa como
## siempre.
##
## Mientras la elección corre sin pausa, el selector deja de procesar cuando
## otra capa pausa el árbol (menú de pausa, tienda, cambio de etapa): queda
## quieto debajo y sigue al volver, con la misma carta marcada. Durante la
## cinemática de un jefe se esconde y la cuenta se detiene.

## La cuenta regresiva cambió (segundos enteros que quedan).
signal seconds_changed(seconds_left: int)
## Se acabó el tiempo: el selector elige la carta marcada.
signal timed_out
## La partida terminó con la elección abierta: el selector debe plegarse.
signal run_ended

@export_group("Co-op sin pausa")
## En co-op, elegir carta no detiene la partida de los demás. Apágalo para
## volver a pausar a todos en cada subida de nivel.
@export var enabled: bool = true
## Segundos que tiene el dueño para elegir antes de que se elija sola la
## carta marcada.
@export var pick_seconds: float = 12.0
## Margen (fracción de la vista del jugador, 0-0.2) que queda libre alrededor
## del selector achicado.
@export_range(0.0, 0.2) var cell_margin: float = 0.02
## Tamaño mínimo del selector, como fracción de la pantalla (0-1). Si la vista
## del dueño es más chica (un cuarto con 4 jugadores, media pantalla con 2),
## el selector crece hasta aquí aunque tape un poco las vistas vecinas: a
## 2-3 m las cartas de un cuarto de pantalla no se leen.
@export_range(0.3, 1.0) var min_screen_share: float = 0.6

## true mientras una elección corre sin pausa.
var active: bool = false

var _owner: Node = null
var _left: float = 0.0
var _last_shown: int = -1
var _counting: bool = false
## true si esta elección hizo visible el mouse (el dueño juega con teclado).
var _freed_mouse: bool = false
## true mientras la cinemática de un jefe tiene la pantalla.
var _cinematic: bool = false
## La carta que tenía el foco cuando otra capa pausó el árbol.
var _marked: Control = null
## La capa que se achicó, para volver a ajustarla si cambia la ventana.
var _layer: CanvasLayer = null


## ¿La próxima elección debe correr sin pausa?
func wants_live() -> bool:
	return enabled and Coop.is_coop()


## Empieza una elección sin pausa para `recipient`: mueve la capa `layer` a la
## vista de ese jugador y lo deja quieto y protegido. Se puede llamar de nuevo
## con otro dueño (elecciones encadenadas).
func begin(layer: CanvasLayer, recipient: Node) -> void:
	active = true
	_counting = false
	_set_owner(recipient)
	_layer = layer
	var viewport := layer.get_viewport()
	if not viewport.size_changed.is_connected(_refit):
		viewport.size_changed.connect(_refit)
	_fit_layer(layer, int(recipient.get("player_index")))
	# Otra capa que pausa el árbol (pausa, tienda) deja este selector quieto
	# debajo: sin esto seguiría tomando la entrada del dueño en plena pausa.
	_apply_cinematic(layer)
	_fit_mouse()


## Arranca (o reinicia) la cuenta regresiva: se llama cuando las cartas ya
## están a la vista.
func start_countdown() -> void:
	if not active:
		return
	_left = pick_seconds
	_last_shown = -1
	_counting = true
	_emit_seconds()


## Detiene la cuenta (por ejemplo, durante el gesto de la carta elegida).
func stop_countdown() -> void:
	_counting = false


## Termina la elección sin pausa y devuelve la capa a pantalla completa.
func end(layer: CanvasLayer) -> void:
	if not active:
		return
	active = false
	_counting = false
	_set_owner(null)
	_marked = null
	layer.transform = Transform2D.IDENTITY
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_show_children(layer, true)
	_recapture_mouse()


## La cinemática de un jefe toma o suelta la pantalla (BossScreen): el
## selector se esconde y no toma entrada ni descuenta segundos mientras dura.
func set_cinematic(layer: CanvasLayer, on: bool) -> void:
	_cinematic = on
	if active:
		_apply_cinematic(layer)


func _process(delta: float) -> void:
	if not active or not _counting:
		return
	# Segundos reales: el hit-stop y la cámara lenta no alargan la cuenta.
	_left -= delta / Engine.time_scale if Engine.time_scale > 0.0 else 0.0
	_emit_seconds()
	if _left <= 0.0:
		_counting = false
		timed_out.emit()


## Otra capa pausó o soltó el árbol con la elección abierta (también en el
## respiro antes de que aparezcan las cartas).
func _notification(what: int) -> void:
	if not active:
		return
	if what == NOTIFICATION_PAUSED:
		if not RunState.run_active:
			run_ended.emit()
			return
		_marked = get_viewport().gui_get_focus_owner()
	elif what == NOTIFICATION_UNPAUSED:
		# Diferido: la capa que soltó la pausa captura el mouse justo después.
		_fit_mouse.call_deferred()


## Devuelve el foco a la carta que estaba marcada antes de la pausa. Devuelve
## false si no queda ninguna (quien llama enfoca la primera).
func restore_focus(cards: Array) -> bool:
	var marked := _marked
	_marked = null
	for card: Control in cards:
		if card.visible and card.has_focus():
			return true
	if is_instance_valid(marked) and marked in cards and marked.visible:
		marked.grab_focus()
		return true
	return false


## La carta que se elige sola al acabarse el tiempo: la marcada, o la primera
## visible. -1 si no queda ninguna.
static func timeout_index(cards: Array) -> int:
	var fallback := -1
	for i in cards.size():
		var card := cards[i] as Control
		if not card.visible:
			continue
		if card.has_focus():
			return i
		if fallback < 0:
			fallback = i
	return fallback


func _exit_tree() -> void:
	# La escena se libera con una elección abierta (se sale de la partida):
	# el raider no debe quedar quieto ni protegido si sobrevive a la capa.
	_set_owner(null)


## Mouse visible solo si el dueño juega con teclado (para hacer clic en las
## cartas). Se llama al empezar y al volver de una pausa, que lo captura.
func _fit_mouse() -> void:
	if not is_instance_valid(_owner):
		return
	var slot := int(_owner.get("player_index"))
	if not Coop.slot_accepts_device(slot, Coop.KEYBOARD_DEVICE):
		_recapture_mouse()
	elif Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_freed_mouse = true


## Devuelve el mouse a la cámara si esta elección lo había soltado.
func _recapture_mouse() -> void:
	if not _freed_mouse:
		return
	_freed_mouse = false
	if RunState.run_active and not get_tree().paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _apply_cinematic(layer: CanvasLayer) -> void:
	layer.process_mode = Node.PROCESS_MODE_DISABLED if _cinematic \
			else Node.PROCESS_MODE_PAUSABLE
	_show_children(layer, not _cinematic)


func _show_children(layer: CanvasLayer, shown: bool) -> void:
	for child: Node in layer.get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = shown


func _emit_seconds() -> void:
	var shown := maxi(ceili(_left), 0)
	if shown == _last_shown:
		return
	_last_shown = shown
	seconds_changed.emit(shown)


func _set_owner(recipient: Node) -> void:
	if is_instance_valid(_owner) and _owner != recipient \
			and _owner.has_method(&"set_choosing_card"):
		_owner.call(&"set_choosing_card", false)
	_owner = recipient
	if is_instance_valid(_owner) and _owner.has_method(&"set_choosing_card"):
		_owner.call(&"set_choosing_card", true)


## La ventana cambió de tamaño con la elección abierta: la capa vuelve a
## caber en la vista del dueño.
func _refit() -> void:
	if active and is_instance_valid(_layer) and is_instance_valid(_owner):
		_fit_layer(_layer, int(_owner.get("player_index")))


## Escala y mueve toda la capa para que su pantalla completa quede centrada
## en la vista del jugador `slot` (la misma celda que dibuja SplitScreen), al
## menos del tamaño min_screen_share y siempre dentro de la pantalla.
func _fit_layer(layer: CanvasLayer, slot: int) -> void:
	var screen := layer.get_viewport().get_visible_rect().size
	var cell := SplitScreen.cell_rect(slot, Coop.player_count)
	var cell_pos := cell.position * screen
	var cell_size := cell.size * screen
	var inner := cell_size * (1.0 - 2.0 * cell_margin)
	var scale := minf(maxf(minf(inner.x / screen.x, inner.y / screen.y),
			min_screen_share), 1.0)
	var drawn := screen * scale
	var offset := cell_pos + (cell_size - drawn) * 0.5
	offset = offset.clamp(Vector2.ZERO, screen - drawn)
	layer.transform = Transform2D(0.0, Vector2(scale, scale), 0.0, offset)
