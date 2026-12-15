extends CanvasLayer
## Selector de cartas: al subir de nivel (RunState.leveled_up) pausa el árbol,
## libera el mouse y ofrece 3 mejoras sorteadas de UpgradePool, todas de UN lado
## del grupo (armas o tomos/stats), que el título nombra; las elecciones extra
## mezclan ambos lados. Procesa siempre (process_mode ALWAYS) para que sus
## botones funcionen con todo lo demás en pausa.
##
## Los altares y el bloque de la suerte lo abren por el grupo "upgrade_ui":
## open_bonus_pick() da una elección gratis (con suerte extra o rareza mínima) y
## open_choice() muestra opciones que armó quien llama. Lo que llega con el
## selector abierto se encola (primero los niveles pendientes, después el resto)
## y se sirve en tandas seguidas antes de quitar la pausa.
##
## Cada carta es una instancia de UpgradeCard.tscn: este script decide qué
## mostrar y la coreografía (reparto, elección, cola); la carta decide cómo se
## ve. Todo el movimiento corre en esta capa ALWAYS e ignora la escala de
## tiempo, así que ni la pausa ni el hit-stop lo frenan. Cada reparto enfoca la
## primera carta y enlaza las vecinas izquierda/derecha: con el árbol pausado y
## Esc bloqueado, un selector que no se puede contestar con control o teclado
## congela la partida. Se elige con ui_pick, no con ui_accept, y cada reparto
## ignora la entrada un momento (hijo PickGate). En co-op no pausa: se dibuja en
## la vista del dueño y los demás siguen jugando (hijo LivePick).
##
## Bajo las cartas sorteadas va la fila Actions (LevelUpActions): Rerolear,
## Saltar y Destruir, que cobran puntos al raider que elige. Destruir pasa a
## «modo destruir»: se marca qué cartas se pueden destruir (solo lo que no
## tienes) y la carta que se aprieta se destruye y se repone con otra. Las
## elecciones armadas por quien llama (altares) no muestran la fila.

## Tipos de pedido en la cola (ver _open_request).
const KIND_BONUS := "bonus"
const KIND_CHOICE := "choice"

@export_group("Título")
## Margen interior del marco sticker del título, en píxeles (horizontal,
## vertical). El estilo del texto es el de todo título (UiRoles.style_title).
@export var title_frame_margin: Vector2 = Vector2(28.0, 8.0)

@export_group("Aviso del Tomo del Azar")
## Título del aviso de botín que lista las stats que movió el Tomo del Azar.
@export var gamble_toast_title: String = "Azar"
## Color de ese aviso.
@export var gamble_toast_color: Color = UiTheme.ACCENT_AMBER

@export_group("Textos")
## Título de una elección por nivel: número de nivel y el lado que ofrece.
@export var level_title_template: String = "Nivel %d — elige: %s"
## Chapa de co-op junto al título: quién elige (número del jugador dueño).
@export var recipient_tag_template: String = "J%d elige"
## Indicación del botón de aceptar bajo las cartas.
@export var accept_hint_text: String = "Elegir"
## Título en co-op sin pausa: el título y los segundos que quedan para elegir.
@export var countdown_title_template: String = "%s  ·  %d s"
## Título mientras se elige qué carta destruir.
@export var banish_title_text: String = "Elige qué destruir"

@export_group("Modo destruir")
## Tinte de las cartas que se pueden destruir mientras se elige.
@export var banish_target_tint: Color = Color(1.0, 0.55, 0.5)
## Tinte de las que no (lo que ya tienes).
@export var banish_locked_tint: Color = Color(1.0, 1.0, 1.0, 0.35)

@onready var _dim: ColorRect = %Dim
## Tiempos y escalas del reparto y de la elección (nodo Motion de esta escena).
@onready var _motion: UpgradePickMotion = $Motion
@onready var _level_label: Label = %LevelLabel
## Marco sticker del título; es lo que crece en el reparto.
@onready var _title_frame: PanelContainer = %TitleFrame
@onready var _player_tag: Label = %PlayerTag
## Elegir con ui_pick y la espera al aparecer (nodo PickGate de esta escena).
@onready var _pick_gate: PickGate = $PickGate
## Co-op: la elección corre sin pausar a los demás (nodo LivePick).
@onready var _live: CoopLivePick = $LivePick
@onready var _cards: Array[UpgradeCard] = [%Card1 as UpgradeCard, %Card2 as UpgradeCard,
		%Card3 as UpgradeCard]
## Rerolear, Saltar y Destruir (nodo Actions de esta escena).
@onready var _actions: LevelUpActions = %Actions

var _offer: Array[Dictionary] = []
## true desde la pausa hasta que aparecen las cartas: lo que llega en esa
## ventana se encola igual que si el selector ya estuviera a la vista.
var _opening: bool = false
## true si el altar de esta elección se liberó en la ventana previa: ya pagó la
## primera opción, así que al aparecer las cartas esa se marca como elegida.
var _settled_early: bool = false
var _pending_levels: int = 0
## Elecciones ganadas en espera, en orden de llegada: las tiradas extra y las
## opciones armadas comparten cola para que ninguna se adelante a la otra.
var _pending_bonus: Array[Dictionary] = []
## La elección en pantalla ({options, on_pick, tag}); vacía si es una oferta sorteada.
var _choice: Dictionary = {}
## Contexto de la tirada en pantalla (en cero para las elecciones por nivel).
var _luck_bonus: float = 0.0
var _min_rarity: String = ""
## Lado del grupo del que sale la elección en pantalla (UpgradePool SIDE_*);
## "" en las elecciones extra, que mezclan ambos lados.
var _side: String = ""
## true durante la animación de elección: ignora más clics, así un doble clic
## nunca aplica dos mejoras de la misma oferta.
var _picking: bool = false
## El raider dueño de esta elección (ver PickRecipients).
var _recipient: Node = null
var _recipients := PickRecipients.new()
## Título de la elección en pantalla, sin la cuenta regresiva.
var _title: String = ""
## true mientras se elige qué carta destruir (botón Destruir).
var _banish_mode: bool = false


func _ready() -> void:
	visible = false
	add_to_group("upgrade_ui")
	add_to_group(BlockingUi.GROUP)
	RunState.leveled_up.connect(_on_leveled_up)
	UiRoles.style_title(_level_label)
	_title_frame.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL_BG,
			UiTheme.BORDER_DIM, title_frame_margin.x, title_frame_margin.y))
	# Indicación de botón bajo las cartas; sigue al último dispositivo usado.
	var hints := InputHints.build([[PickGate.PICK_ACTION, accept_hint_text]])
	_title_frame.get_parent().add_child(hints)
	_pick_gate.hint = hints
	for i in _cards.size():
		_cards[i].pressed.connect(_on_card_pressed.bind(i))
	_actions.reroll_pressed.connect(_on_reroll)
	_actions.skip_pressed.connect(_on_skip)
	_actions.banish_pressed.connect(_on_banish)
	_live.seconds_changed.connect(_on_live_seconds)
	_live.timed_out.connect(_on_live_timed_out)
	_live.run_ended.connect(_cancel_pick)


## Contrato de PauseMenu ("ui_blocking"): true mientras esta capa es dueña de la
## pausa del árbol, incluida la ventana previa en la que todavía no se ve nada.
## Una elección co-op sin pausa no es dueña de nada: el menú de pausa y la
## tienda se pueden abrir encima.
func is_blocking() -> bool:
	return (visible or _opening) and not _live_on()


## True mientras una elección co-op sin pausa está abierta. Se consulta
## también antes de _ready y al salir del árbol (el grupo "ui_blocking" lo
## pregunta en cualquier momento), cuando el nodo hijo todavía no existe o ya
## se liberó.
func _live_on() -> bool:
	return is_instance_valid(_live) and _live.active


## Público (hoy lo llama el Altar de codicia, por el grupo "upgrade_ui"): una elección gratis
## fuera del flujo de nivel. luck_bonus es suerte temporal solo para esta tirada;
## min_rarity (p. ej. "Rare") pone piso a cada rareza sorteada. `recipient` es el
## raider dueño del premio: pásalo siempre que alguien PAGÓ la elección (el
## Altar de codicia cobra HP), o la rotación puede
## darle el premio a un compañero. Sin él se usa la rotación, así que los
## llamadores de 3 argumentos por call_group siguen funcionando. Se encola detrás
## de lo que ya esté abierto: un nivel y una elección extra del mismo frame nunca
## se pisan.
func open_bonus_pick(title: String, luck_bonus: float = 0.0, min_rarity: String = "",
		recipient: Node = null) -> void:
	if not RunState.run_active:
		return
	var request := {"kind": KIND_BONUS, "title": title, "luck_bonus": luck_bonus,
			"min_rarity": min_rarity, "recipient": recipient}
	_serve_or_queue(request)


## Público (altares, por el grupo "upgrade_ui"): una elección entre opciones que
## armó QUIEN LLAMA. `options` son filas listas para mostrar ({title,
## description, color} más lo que el llamador necesite de vuelta) y `on_pick`
## recibe la fila elegida. Aquí no se sortea rareza ni se toca UpgradePool: el
## llamador decide qué significa y esta capa pone el momento. `recipient` es el
## raider dueño de la elección (quien sostuvo el anillo del altar), y su nombre
## va en el título co-op.
func open_choice(title: String, options: Array[Dictionary], recipient: Node = null,
		on_pick: Callable = Callable(), tag: String = "") -> void:
	if not RunState.run_active or options.is_empty():
		return
	if options.size() > _cards.size():
		# Lo que sobra se descarta más abajo, y la opción que el llamador agrega
		# al FINAL suele ser la importante (la carta de rechazo del pozo de la
		# suerte): se avisa en vez de perderla en silencio.
		push_warning("UpgradeCardUI: %d options for %d cards — '%s' drops the surplus"
				% [options.size(), _cards.size(), title])
	_serve_or_queue({"kind": KIND_CHOICE, "title": title, "options": options,
			"recipient": recipient, "on_pick": on_pick, "tag": tag})


## Abre una elección ganada ahora o la encola detrás de la que ya está arriba.
## Un pedido que no puede abrirse (nadie en pie) vuelve a la cola en vez de
## perderse.
func _serve_or_queue(request: Dictionary) -> void:
	if visible or _opening:
		_pending_bonus.append(request)
		return
	if not _open_request(request):
		_pending_bonus.append(request)


func _on_leveled_up(new_level: int) -> void:
	# Si la partida terminó en el mismo frame, gana el fin de partida: desde ahí
	# la pantalla de fin (capa 20) es dueña de la pausa y del mouse.
	if not RunState.run_active:
		return
	if visible or _opening:
		_pending_levels += 1
		return
	if not _open_level_pick(new_level):
		_pending_levels += 1


## Las dos funciones que abren devuelven false si la elección no pudo abrirse
## (nadie en pie para recibirla), y quien llama la vuelve a encolar.
func _open_level_pick(new_level: int) -> bool:
	_luck_bonus = 0.0
	_min_rarity = ""
	_choice = {}
	# El lado se sortea contra el equipo de ESTE raider y va en el título, así
	# que el destinatario se resuelve antes que el título. _pick_recipient()
	# avanza la rotación una sola vez, y _open ya no puede fallar (su único
	# fallo es un destinatario nulo).
	var recipient := _pick_recipient()
	if recipient == null:
		return false
	_side = UpgradePool.roll_side(recipient)
	return _open(level_title_template % [new_level, UpgradePool.side_label(_side)],
			recipient)


## Sirve un pedido encolado de cualquier tipo. Ambos terminan en _open(), que
## comparte la pausa, el respiro previo y el título co-op.
func _open_request(request: Dictionary) -> bool:
	_side = ""
	if String(request.get("kind", KIND_BONUS)) == KIND_CHOICE:
		_luck_bonus = 0.0
		_min_rarity = ""
		_choice = request
		if _open(String(request.title), request.get("recipient", null) as Node):
			return true
		_choice = {}
		return false
	_choice = {}
	_luck_bonus = float(request.luck_bonus)
	_min_rarity = String(request.min_rarity)
	return _open(String(request.title), request.get("recipient", null) as Node)


func _open(title: String, requested_recipient: Node = null) -> bool:
	# Un premio pagado va a quien pagó; todo lo demás rota.
	var recipient := requested_recipient if is_instance_valid(requested_recipient) \
			else _pick_recipient()
	if recipient == null:
		# Todo el grupo caído (co-op): la oferta se sortea con las armas de un
		# CUERPO y no hay contra qué sortear. Se resuelve ANTES de pausar: un
		# selector vacío sobre un árbol pausado traba la partida.
		return false
	_recipient = recipient
	if _live.wants_live():
		_live.begin(self, recipient)
	else:
		get_tree().paused = true
	_pick_gate.live = _live_on()
	# En co-op contesta solo el control de quien recibe la carta.
	_pick_gate.owner_slot = int(recipient.get("player_index")) \
			if Coop.is_coop() else PickGate.ANY_SLOT
	_show_player_tag()
	_title = title
	_level_label.text = title
	_roll()
	if visible:
		# Elección encadenada (recién se presionó una carta): ya está en
		# pantalla, así que la oferta nueva entra con un reparto rápido.
		_deal(true)
		return true
	# La pausa entra de inmediato (ningún combate se cuela en la ventana previa);
	# las cartas aparecen tras un respiro para que se lea el pulso de nivel. El
	# temporizador corre en pausa e ignora la escala de tiempo del hit-stop.
	_opening = true
	var timer := get_tree().create_timer(_motion.reveal_delay, not _live_on(), false, true)
	timer.timeout.connect(_reveal, CONNECT_ONE_SHOT)
	return true


func _reveal() -> void:
	_opening = false
	# La partida puede terminar en la ventana previa (una gema te sube de nivel
	# al inicio del tick y un enemigo te mata antes de que acabe): desde ahí la
	# pantalla de fin es dueña de la pausa y del mouse, así que esta elección se
	# pliega en silencio en vez de dibujarse debajo.
	if not RunState.run_active:
		_cancel_pick()
		return
	if not _live_on():
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	visible = true
	_deal(false)
	if _settled_early:
		_settled_early = false
		_on_card_pressed(0)


## Reparte la oferta en pantalla (quick = cambio en el lugar entre elecciones
## encadenadas) y enfoca la primera carta. Con `new_countdown` en false (un
## Rerolear) la cuenta regresiva co-op sigue donde iba: volver a sortear no
## regala más segundos de elección.
func _deal(quick: bool, new_countdown: bool = true) -> void:
	_motion.deal(_dim, _title_frame, _cards, quick)
	_pick_gate.open()
	_focus_first_card()
	if new_countdown:
		_live.start_countdown()


## Acceso con teclado y control: sin un foco explícito nada aquí responde a
## ui_left/ui_right ni a ui_pick (PickGate aprieta la carta con foco), y con
## el árbol pausado y Esc bloqueado por el contrato "ui_blocking", quien juega
## solo con control queda atascado. El foco se vuelve a tomar en cada reparto
## (una elección encadenada cambia la oferta bajo el cursor).
func _focus_first_card() -> void:
	var visible_cards: Array[Button] = []
	for card: Button in _cards:
		if card.visible:
			visible_cards.append(card)
	if visible_cards.is_empty():
		return
	# Vecinas izquierda/derecha con vuelta, para que la fila navegue como un anillo.
	var buttons := _actions.buttons()
	for i in visible_cards.size():
		var previous := visible_cards[(i - 1 + visible_cards.size()) % visible_cards.size()]
		var next := visible_cards[(i + 1) % visible_cards.size()]
		visible_cards[i].focus_neighbor_left = previous.get_path()
		visible_cards[i].focus_neighbor_right = next.get_path()
		# Abajo, los botones de la fila Actions (si se ve).
		var below: Button = buttons[mini(i, buttons.size() - 1)]
		visible_cards[i].focus_neighbor_bottom = below.get_path() \
				if _actions.visible else visible_cards[i].get_path()
	for button: Button in buttons:
		button.focus_neighbor_top = visible_cards[0].get_path()
	visible_cards[0].grab_focus()


func _roll() -> void:
	_kill_shines()
	_set_banish_mode(false)
	_actions.visible = _choice.is_empty()
	if not _choice.is_empty():
		# Opciones del llamador: no hay nada que sortear, y _offer queda vacía
		# para que ninguna carta de aquí se aplique por UpgradePool.
		_offer = []
		var options: Array[Dictionary] = _choice.options
		var tag := String(_choice.get("tag", ""))
		for i in _cards.size():
			_cards[i].visible = i < options.size()
			if i < options.size():
				_cards[i].show_choice(options[i], tag)
		return
	# El grupo necesita al destinatario para ofrecer solo mejoras de SUS armas
	# y cartas de armas nuevas (se recalcula en cada tirada).
	var player := _resolve_recipient()
	_offer = UpgradePool.roll_offer(player, _cards.size(), _luck_bonus, _min_rarity, _side)
	for i in _cards.size():
		_cards[i].visible = i < _offer.size()
		if i < _offer.size():
			_cards[i].show_rolled(_offer[i], _weapon_level(player, _offer[i]))
	_refresh_actions()


## En co-op, la chapa con el color del jugador dueño dice quién elige.
func _show_player_tag() -> void:
	_player_tag.visible = Coop.is_coop()
	if not _player_tag.visible:
		return
	var slot := int(_recipient.get("player_index"))
	_player_tag.text = recipient_tag_template % (slot + 1)
	UiTheme.style_badge(_player_tag, UiTheme.INK, MapDraw.player_color(slot))


## Nivel de mejora actual del arma a la que apunta una carta sorteada, o -1
## si no apunta a un arma que el raider tenga (la carta muestra "N1 → N2").
func _weapon_level(player: Node, item: Dictionary) -> int:
	var target := String((item.entry as Dictionary).get("target", ""))
	if player == null or not target.begins_with(UpgradeCard.WEAPON_TARGET_PREFIX):
		return -1
	var weapon := player.get_node_or_null("Weapons/" + target.get_slice("/", 1))
	var level: Variant = weapon.get("upgrade_level") if weapon != null else null
	return int(level) if level != null else -1


func _on_card_pressed(index: int) -> void:
	if _picking:
		return
	if _banish_mode:
		_banish_card(index)
		return
	if not _choice.is_empty():
		_pick_choice(index)
		return
	if index >= _offer.size():
		return
	_picking = true
	_live.stop_countdown()
	Sfx.play(&"card_pick")
	# Se aplica de inmediato; solo el gesto visual espera. Va al mismo
	# destinatario para el que se sorteó la oferta (una mejora de arma debe caer
	# en el cuerpo que tiene esa arma): _resolve_recipient guarda su respuesta,
	# así la tirada y el clic nunca resuelven raiders distintos.
	var player := _resolve_recipient()
	if player != null:
		var rolled := UpgradePool.apply(_offer[index], player)
		if not rolled.is_empty():
			# Tomo del Azar: sin esto la apuesta es invisible; las stats cambian
			# pero nada en pantalla dice cuáles.
			_toast_gamble(rolled, player)
	_animate_pick(index)


## Devuelve la opción elegida a quien pidió la elección. El callback se valida
## antes: el altar que abrió este menú puede hundirse y liberarse con la
## elección en pantalla.
func _pick_choice(index: int) -> void:
	var options: Array[Dictionary] = _choice.options
	if index >= options.size():
		return
	_picking = true
	_live.stop_countdown()
	Sfx.play(&"card_pick")
	var callback: Callable = _choice.get("on_pick", Callable())
	var chosen: Dictionary = options[index]
	_choice = {}
	if callback.is_valid():
		callback.call(chosen)
	_animate_pick(index)


## Muestra la tirada del Tomo del Azar en el aviso de botín del HUD.
func _toast_gamble(boons: Array[Dictionary], player: Node) -> void:
	var index: Variant = player.get("player_index")
	var lines: PackedStringArray = []
	for boon: Dictionary in boons:
		lines.append(Tome.boon_text(boon))
	get_tree().call_group("hud", "show_loot", gamble_toast_title, "\n".join(lines),
			gamble_toast_color, int(index) if index != null else 0)


## --- Rerolear, Saltar y Destruir (fila Actions) -----------------------------

## Vuelve a sortear la oferta entera, del mismo lado.
func _on_reroll() -> void:
	if _picking or not _choice.is_empty():
		return
	if not _actions.charge(_resolve_recipient(), LevelUpActions.REROLL):
		_reject_actions()
		return
	Sfx.play(&"card_pick")
	_roll()
	_deal(true, false)


## Cierra esta elección sin tomar nada y sigue con la cola.
func _on_skip() -> void:
	if _picking or not _choice.is_empty():
		return
	if not _actions.charge(_resolve_recipient(), LevelUpActions.SKIP):
		_reject_actions()
		return
	_picking = true
	_set_banish_mode(false)
	_live.stop_countdown()
	Sfx.play(&"card_pick")
	_after_pick()


## Entra (o sale) del modo destruir. Solo cobra al destruir una carta.
func _on_banish() -> void:
	if _picking or not _choice.is_empty():
		return
	if _banish_mode:
		_set_banish_mode(false)
		return
	if not _any_banishable() or not _actions.can_afford(_resolve_recipient(),
			LevelUpActions.BANISH):
		_reject_actions()
		return
	_set_banish_mode(true)
	# El foco va a la primera carta destruible.
	for i in _offer.size():
		if UpgradePool.can_banish(_offer[i]):
			_cards[i].grab_focus()
			break


## Destruye la carta `index` (si se puede) y la repone con otra de la misma
## tirada que no repita las que quedan.
func _banish_card(index: int) -> void:
	if index >= _offer.size() or not UpgradePool.can_banish(_offer[index]):
		UiTheme.reject(_cards[index])
		return
	var player := _resolve_recipient()
	if not _actions.charge(player, LevelUpActions.BANISH):
		_reject_actions()
		_set_banish_mode(false)
		return
	UpgradePool.banish(_offer[index], player)
	Sfx.play(&"card_pick")
	_set_banish_mode(false)
	var keep: Array[Dictionary] = _offer.duplicate()
	var replacement := UpgradePool.roll_offer(player, 1, _luck_bonus, _min_rarity, _side, keep)
	_cards[index].stop_shine()
	if replacement.is_empty():
		# No queda nada más que ofrecer de este lado: la carta desaparece.
		_offer.remove_at(index)
		_roll_into_cards(player)
	else:
		_offer[index] = replacement[0]
		_cards[index].show_rolled(_offer[index], _weapon_level(player, _offer[index]))
		UiTheme.pop(_cards[index])
	_refresh_actions()
	_focus_first_card()


## Vuelve a dibujar _offer en las cartas (tras quitar una).
func _roll_into_cards(player: Node) -> void:
	for i in _cards.size():
		_cards[i].visible = i < _offer.size()
		if i < _offer.size():
			_cards[i].show_rolled(_offer[i], _weapon_level(player, _offer[i]))
	if _offer.is_empty():
		# Ya no hay nada que elegir: se sigue como si se hubiera saltado.
		_picking = true
		_after_pick()


func _set_banish_mode(on: bool) -> void:
	var was_on := _banish_mode
	_banish_mode = on
	# El tinte va en modulate (el dibujo de la carta es un hijo); solo se toca
	# al entrar o salir del modo, así no pisa el fundido del reparto.
	if on or was_on:
		for i in _cards.size():
			var tint := Color.WHITE
			if on and i < _offer.size():
				tint = banish_target_tint if UpgradePool.can_banish(_offer[i]) \
						else banish_locked_tint
			_cards[i].modulate = tint
	if is_node_ready() and not _title.is_empty():
		_level_label.text = banish_title_text if on else _title
	_refresh_actions()


func _any_banishable() -> bool:
	for offer: Dictionary in _offer:
		if UpgradePool.can_banish(offer):
			return true
	return false


func _refresh_actions() -> void:
	if not _actions.visible:
		return
	_actions.refresh(_resolve_recipient(), _any_banishable(), _banish_mode)


## Sin puntos o sin usos: la fila se sacude.
func _reject_actions() -> void:
	UiTheme.reject(_actions)


## Gesto de la carta elegida; tras él la cola sigue igual (primero niveles,
## después elecciones extra).
func _animate_pick(index: int) -> void:
	_motion.pick(_cards, index, _after_pick)


func _after_pick() -> void:
	_picking = false
	# Una elección encolada que no puede abrirse ahora (nadie en pie) vuelve a la
	# cola y el selector se cierra, en vez de quedarse con una oferta vieja sobre
	# un árbol pausado.
	if _pending_levels > 0:
		_pending_levels -= 1
		if _open_level_pick(RunState.level):
			return
		_pending_levels += 1
	if not _pending_bonus.is_empty():
		var request: Dictionary = _pending_bonus.pop_front()
		if _open_request(request):
			return
		_pending_bonus.push_front(request)
	_close()


func _pick_recipient() -> Node:
	return _recipients.next(get_tree())


## El raider dueño de esta elección, resuelto una vez y reutilizado: _roll() y
## _on_card_pressed() nunca pueden contestar distinto (la oferta se arma con las
## armas de un cuerpo y debe caer en ese mismo cuerpo).
func _resolve_recipient() -> Node:
	if _recipient != null and is_instance_valid(_recipient) and _recipient.is_inside_tree():
		return _recipient
	_recipient = PartySlots.lowest_standing(get_tree())
	return _recipient


## Mata los brillos en bucle de las cartas legendarias (ver UpgradeCard.stop_shine).
func _kill_shines() -> void:
	for card: UpgradeCard in _cards:
		card.stop_shine()


## Pliega el selector sin tocar la pausa ni el mouse: para cuando la partida
## terminó debajo y otra capa ya es dueña de ambos.
func _cancel_pick() -> void:
	_opening = false
	_settled_early = false
	_picking = false
	_pending_levels = 0
	_pending_bonus.clear()
	_choice = {}
	_kill_shines()
	_motion.stop()
	visible = false
	_live.end(self)


func _close() -> void:
	visible = false
	_kill_shines()
	_set_banish_mode(false)
	var was_live := _live_on()
	_live.end(self)
	# No deja movimiento viejo para la próxima apertura (el reparto reinicia todo).
	for card: Button in _cards:
		card.scale = Vector2.ONE
		card.modulate = Color.WHITE
		card.self_modulate = Color.WHITE
	# Solo suelta la pausa que tomó ESTA capa (contrato de pause_menu.gd). Si la
	# partida terminó debajo del selector, u otra capa que bloquea está arriba,
	# quitar la pausa aquí reanudaría el mundo detrás de la pantalla de fin y le
	# quitaría el mouse a sus botones.
	if was_live or not RunState.run_active or BlockingUi.other_open(get_tree(), self):
		return
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


## Un altar que se libera con su elección abierta o en cola la cobra ya, con la
## carta marcada (o la primera): después nadie la pagaría (ChargeShrine). En la
## ventana previa a mostrar las cartas se paga la primera, y al aparecer las
## cartas esa se marca como elegida sin volver a pagar.
func settle_choice(source: Object) -> void:
	for request: Dictionary in ChoiceRequests.take_from(_pending_bonus, source):
		ChoiceRequests.pay(request, 0)
	if not ChoiceRequests.pays_to(_choice, source):
		return
	if visible and not _opening and not _picking:
		_on_card_pressed(maxi(CoopLivePick.timeout_index(_cards), 0))
		return
	ChoiceRequests.pay(_choice, 0)
	_choice["on_pick"] = Callable()
	_settled_early = _opening


## La cinemática de un jefe toma (true) o suelta la pantalla (BossScreen).
func set_cinematic(active: bool) -> void:
	_live.set_cinematic(self, active)


## Al volver de otra capa que pausó el árbol, la carta marcada recupera el foco
## que le quitó esa capa (o la primera, si ya no hay ninguna).
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and _live_on() and visible \
			and not _live.restore_focus(_cards):
		_focus_first_card()


func _on_live_seconds(seconds_left: int) -> void:
	# En modo destruir el título sigue diciendo qué se elige.
	var title := banish_title_text if _banish_mode else _title
	_level_label.text = countdown_title_template % [title, seconds_left]


## Se acabó el tiempo del dueño: se elige la carta marcada (o la primera).
func _on_live_timed_out() -> void:
	_set_banish_mode(false)
	var index := CoopLivePick.timeout_index(_cards)
	if visible and not _picking and index >= 0:
		_on_card_pressed(index)
