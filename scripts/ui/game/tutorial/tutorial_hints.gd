class_name TutorialHints
extends CanvasLayer
## Tutorial corto para quien juega por primera vez, dentro de la partida y sin
## pantallas aparte: un cartelito centrado en la vista de cada jugador (toda la
## pantalla en solitario) con el botón real de SU control.
##
## Pasos, uno por vez y por jugador:
##   1. «Muévete» con el stick (o W A S D): solo si a los move_delay segundos
##      todavía no caminó; se va cuando ya caminó move_done_distance con su
##      stick o sus teclas (un empujón no cuenta). Quien ya sabe jugar nunca
##      lo ve.
##   2. «Tu arma ataca sola: junta las gemas para subir de nivel»: unos
##      segundos, solo para quien necesitó el paso 1 y sigue en el nivel 1.
##   3. Las cartas ya muestran «Elegir» con su botón (UpgradeCardUI); aquí no
##      se repite.
##   4. Rescate (co-op): cuando alguien cae, quien todavía no levantó a nadie
##      en esta partida ve «Mantén [botón] junto a J2 para revivir» durante
##      revive_seconds.
## Mira al HUD: si el HUD se oculta (cinemáticas de jefe, menús que tapan la
## partida), esto también; y con el juego en pausa no se ve. Tampoco para un
## jugador cuyo control se desconectó, que no puede hacer lo que pide.
## El cartel no tapa el HUD: si cae sobre algo que el HUD muestra (la barra del
## jefe, los climas, el minimapa, el aviso de botín) se desliza al lugar libre
## más cercano dentro de la vista del jugador (ver avoid_travel); si no hay
## ninguno, se esconde hasta que lo haya.
## Es el nodo TutorialHints de RunSystems.tscn; se edita en el Inspector.

enum Step { MOVE, ATTACK, DONE }

@export_group("Tutorial")
## Apaga todo el tutorial (por ejemplo, para una partida de prueba).
@export var enabled: bool = true
## Segundos sin caminar antes de mostrar «Muévete».
@export var move_delay: float = 2.5
## Metros que hay que caminar (con el stick o las teclas) para dar por
## aprendido el movimiento.
@export var move_done_distance: float = 2.5
## Segundos que se muestra el aviso del arma automática.
@export var attack_seconds: float = 5.0
## Segundos que se muestra el aviso de rescate después de cada caída.
@export var revive_seconds: float = 10.0
## Texto del paso de movimiento.
@export var move_text: String = "Muévete"
## Texto del paso del arma automática.
@export var attack_text: String = "Tu arma ataca sola: junta las gemas para subir de nivel"
## Texto del rescate antes del botón.
@export var revive_lead_text: String = "Mantén"
## Texto del rescate después del botón; %s son los jugadores caídos («J2» o
## «J2 y J4»).
@export var revive_tail_template: String = "junto a %s para revivir"
## Une los dos últimos jugadores caídos en el aviso de rescate.
@export var names_last_joiner: String = " y "

@export_group("Cartel")
## Altura del centro del cartel en solitario (0 arriba, 1 abajo): entre los
## pies del raider y la barra de abajo. Más arriba tapa al raider.
@export_range(0.0, 1.0) var anchor_height: float = 0.80
## Altura del centro del cartel dentro de la vista de cada jugador en co-op:
## sobre la cabeza del raider, que en una vista partida llega casi al borde de
## abajo, y bajo lo que el HUD pone arriba. Más abajo tapa al raider.
@export_range(0.0, 1.0) var coop_anchor_height: float = 0.28
## Tamaño de la letra, en píxeles a 1280x720 en solitario (en co-op se
## multiplica por coop_scale).
@export var font_size: int = 20
## Lado de cada ícono de botón, en píxeles a la misma escala que la letra.
@export var icon_size: float = 34.0
## Escala del cartel en co-op (la vista de cada jugador es más chica que la
## pantalla).
@export_range(0.3, 1.0) var coop_scale: float = 0.8
## Ancho máximo del cartel, como fracción del ancho de la vista: si el texto no
## cabe, se parte en dos líneas en vez de meterse bajo el minimapa.
@export_range(0.3, 1.0) var max_width: float = 0.6
## Cuánto se corre primero el cartel hacia arriba o abajo para no tapar el
## HUD, como fracción del alto de la vista. Si así no encuentra lugar libre,
## busca en toda su vista; si ni así hay lugar, el cartel se esconde hasta que
## lo haya. Al correrse esquiva también a su raider (ver raider_height).
@export_range(0.0, 0.5) var avoid_travel: float = 0.18
## Cuánto se corre primero hacia los lados, como fracción del ancho de la vista.
@export_range(0.0, 0.5) var avoid_side: float = 0.3
## Alto, en metros, de la caja que el cartel esquiva alrededor de su raider
## cuando tiene que correrse (de los pies hacia arriba; el ancho es dos tercios del alto).
## Si solo tapando al raider deja libre el HUD, lo tapa antes que esconderse.
@export var raider_height: float = 2.0
## Píxeles (a 1280x720) que deja libres alrededor de lo que esquiva.
@export var avoid_margin: float = 6.0
## Segundos entre revisiones de lo que el HUD tiene alrededor del cartel.
@export var avoid_interval: float = 0.2
## Segundos que tarda el cartel en deslizarse a su nuevo lugar.
@export var avoid_slide_seconds: float = 0.15
## Margen interior del cartel, en píxeles a la misma escala que la letra.
@export var padding: Vector2 = Vector2(16.0, 8.0)
## Segundos del fundido al aparecer y desaparecer.
@export var fade_seconds: float = 0.25

@export_group("Escena")
## El HUD de la partida: si se oculta, el tutorial también. El cartel esquiva
## lo que dibuja, y también los nodos del grupo «tutorial_avoid» (la tarjeta
## de aviso de un jefe, StickerNotice, que vive en su propia capa).
@export var hud: CanvasLayer

## Por espacio de jugador.
class Slot:
	extends RefCounted
	var index: int = 0
	var scale: float = 1.0
	var step: Step = Step.MOVE
	var last_position: Vector3 = Vector3.INF
	var walked: float = 0.0
	var timer: float = 0.0
	var revived_someone: bool = false
	var cell: Control = null
	var box: PanelContainer = null
	## Corrimiento del cartel desde su punto de anclaje, para esquivar el HUD.
	var shift: Vector2 = Vector2.ZERO
	## El cuerpo de este jugador (para esquivar a su raider al correrse).
	var body: Node3D = null
	## true mientras no hay lugar libre para el cartel: se esconde (su celda
	## se oculta) y el aviso del arma no gasta su tiempo.
	var blocked: bool = false
	var row: HBoxContainer = null
	var lead: Label = null
	var label: Label = null
	var shown_key: String = ""

var _slots: Array[Slot] = []
var _root: Control = null
## Segundos desde la última caída de un compañero (INF: nadie cayó).
var _since_down: float = INF
var _downed_before: Array[String] = []
## Rectángulos (en píxeles de la pantalla) de lo que el HUD dibuja ahora.
var _occluders: Array[Rect2] = []
var _avoid_timer: float = 0.0


func _ready() -> void:
	add_to_group(&"tutorial_hints")
	_root = Control.new()
	_root.name = "Cells"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var count := Coop.player_count if Coop.is_coop() else 1
	for i in count:
		_slots.append(_build_slot(i, count))
	if hud != null:
		hud.visibility_changed.connect(_on_hud_visibility_changed)
	PadGlyphs.changed.connect(_on_pads_changed)


## Un mando se conectó o cambió de dueño (o de tipo con el mismo id): cada
## cartel se vuelve a armar con los íconos nuevos en su próxima pasada.
func _on_pads_changed() -> void:
	for slot: Slot in _slots:
		slot.shown_key = "?"  # distinta de toda clave real, también de la vacía


## El HUD se oculta también con el juego en pausa (un menú que tapa la
## partida), cuando _process no corre: el cartel se apaga en el acto.
func _on_hud_visibility_changed() -> void:
	if not hud.visible:
		_root.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _root != null:
		_root.visible = false


func _process(delta: float) -> void:
	var on := enabled and RunState.run_active and (hud == null or hud.visible)
	_root.visible = on
	if not on:
		return
	var bodies := _bodies_by_slot()
	var downed := _downed_names(bodies)
	_track_downs(downed, delta)
	var revive_on := not downed.is_empty() and _since_down < revive_seconds
	for slot: Slot in _slots:
		var body: Node3D = bodies.get(slot.index)
		slot.body = body
		if body == null or _is_down(body) or _is_choosing(body) \
				or Coop.is_slot_lost(slot.index):
			# Sin fundido: el cartel no queda encima del «CAÍDO» ni de las cartas.
			_show(slot, "", "", [], "", true)
			continue
		_advance(slot, body, delta)
		# El dispositivo va en la clave: si cambia (un control toma el teclado o
		# vuelve con otro id) se rehace el ícono aunque el texto sea el mismo.
		var device := "@%d" % PadGlyph.device_for_slot(slot.index)
		if revive_on and not slot.revived_someone:
			var names := _join_names(downed)
			_show(slot, "revive:" + names + device, revive_lead_text, ["interact"],
					revive_tail_template % names)
		elif slot.step == Step.MOVE and slot.timer >= move_delay:
			var paths := _move_paths(slot.index)
			_show(slot, "move:" + ",".join(paths) + device, "", paths, move_text)
		elif slot.step == Step.ATTACK:
			_show(slot, "attack", "", [], attack_text)
		else:
			_show(slot, "")
	_avoid_timer -= delta
	if _avoid_timer <= 0.0:
		_avoid_timer = avoid_interval
		_collect_occluders()
		for slot: Slot in _slots:
			if slot.box.visible:
				_place(slot, true)


## Avanza los pasos de un jugador según lo que ya hizo. El aviso del arma es
## solo para quien necesitó el de movimiento.
func _advance(slot: Slot, body: Node3D, delta: float) -> void:
	match slot.step:
		Step.MOVE:
			slot.timer += delta
			# Solo cuenta lo caminado con su propio stick o teclas: un golpe o
			# un compañero que lo empuja no le enseña a moverse.
			var here := body.global_position
			if slot.last_position != Vector3.INF and _wants_to_move(body):
				slot.walked += Vector2(here.x - slot.last_position.x,
						here.z - slot.last_position.z).length()
			slot.last_position = here
			if slot.walked >= move_done_distance:
				var needed_help := slot.timer >= move_delay
				slot.step = Step.ATTACK if needed_help and RunState.level <= 1 else Step.DONE
				slot.timer = 0.0
		Step.ATTACK:
			if not slot.blocked:
				slot.timer += delta
			if slot.timer >= attack_seconds or RunState.level > 1:
				slot.step = Step.DONE


## true si el jugador está apretando su stick o sus teclas de movimiento.
func _wants_to_move(body: Node3D) -> bool:
	if not body.has_method("slot_action"):
		return true
	var input := Input.get_vector(body.call("slot_action", &"move_left"),
			body.call("slot_action", &"move_right"), body.call("slot_action", &"move_forward"),
			body.call("slot_action", &"move_back"))
	return input.length() > 0.2


## Cuenta el tiempo desde la última caída: cada compañero que cae vuelve a
## mostrar el aviso de rescate por revive_seconds.
func _track_downs(downed: Array[String], delta: float) -> void:
	for name_tag: String in downed:
		if not _downed_before.has(name_tag):
			_since_down = 0.0
	_downed_before = downed
	_since_down += delta


## Lo llama PlayerRevive cuando un jugador termina de levantar a otro: desde
## ahí ese jugador ya no ve el aviso de rescate.
func note_revive(rescuer_slot: int) -> void:
	if rescuer_slot >= 0 and rescuer_slot < _slots.size():
		_slots[rescuer_slot].revived_someone = true


func _bodies_by_slot() -> Dictionary:
	var out := {}
	for group: StringName in [&"player", &"downed_players"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var body := node as Node3D
			if body != null and body.get("player_index") != null:
				out[int(body.get("player_index"))] = body
	return out


func _downed_names(bodies: Dictionary) -> Array[String]:
	var names: Array[String] = []
	if not Coop.is_coop():
		return names
	for slot: int in bodies:
		if _is_down(bodies[slot]):
			names.append("J%d" % (slot + 1))
	names.sort()
	return names


## «J2», «J2 y J4», «J2, J3 y J4».
func _join_names(names: Array[String]) -> String:
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + names_last_joiner + names[-1]


func _is_down(body: Node3D) -> bool:
	return body.has_method("is_downed") and bool(body.call("is_downed"))


func _is_choosing(body: Node3D) -> bool:
	return body.has_method("is_choosing_card") and bool(body.call("is_choosing_card"))


## Íconos del paso de movimiento: el stick del control, o W A S D. En
## solitario sigue a lo último que se tocó, teclado o control.
func _move_paths(slot: int) -> Array[String]:
	var device := PadGlyph.device_for_slot(slot)
	var keyboard := device == Coop.KEYBOARD_DEVICE
	if device == PadGlyph.FOLLOW_LAST:
		keyboard = ControllerIcons.get_last_input_type() \
				== ControllerIcons.InputType.KEYBOARD_MOUSE
	if keyboard:
		return ["move_forward", "move_left", "move_back", "move_right"]
	return ["joypad/l_stick"]


## Arma la celda de un jugador: un Control del tamaño de su vista con el
## cartel centrado a la altura anchor_height (coop_anchor_height en co-op), a
## escala coop_scale en co-op.
func _build_slot(index: int, count: int) -> Slot:
	var slot := Slot.new()
	slot.index = index
	var rect := SplitScreen.cell_rect(index, count)
	var cell := Control.new()
	cell.name = "Cell%d" % (index + 1)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.anchor_left = rect.position.x
	cell.anchor_top = rect.position.y
	cell.anchor_right = rect.end.x
	cell.anchor_bottom = rect.end.y
	_root.add_child(cell)
	slot.cell = cell
	slot.scale = coop_scale if count > 1 else 1.0
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL_BG,
			UiTheme.BORDER_DIM, padding.x * slot.scale, padding.y * slot.scale))
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	var height := coop_anchor_height if count > 1 else anchor_height
	box.anchor_top = height
	box.anchor_bottom = height
	box.modulate.a = 0.0
	box.visible = false
	cell.add_child(box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(8.0 * slot.scale))
	box.add_child(row)
	slot.lead = _text_label(slot.scale)
	row.add_child(slot.lead)
	slot.label = _text_label(slot.scale)
	row.add_child(slot.label)
	slot.box = box
	slot.row = row
	return slot


func _text_label(scale: float) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UiTheme.text_font())
	label.add_theme_font_size_override("font_size", int(round(font_size * scale)))
	label.add_theme_color_override("font_color", UiTheme.TEXT_BRIGHT)
	return label


## Muestra el cartel de un jugador como «lead [íconos] text»; con key vacía lo
## oculta (al instante con `instant`). Solo rehace los íconos cuando cambia lo
## que dice.
func _show(slot: Slot, key: String, lead: String = "", paths: Array[String] = [],
		text: String = "", instant: bool = false) -> void:
	if key == slot.shown_key:
		return
	slot.shown_key = key
	UiTheme.kill_meta_tween(slot.box, &"tutorial_fade")
	if key.is_empty() and instant:
		slot.box.modulate.a = 0.0
		slot.box.hide()
		return
	if key.is_empty():
		var out := slot.box.create_tween()
		slot.box.set_meta(&"tutorial_fade", out)
		out.tween_property(slot.box, "modulate:a", 0.0, fade_seconds)
		out.tween_callback(slot.box.hide)
		return
	for child: Node in slot.row.get_children():
		if child != slot.label and child != slot.lead:
			slot.row.remove_child(child)
			child.queue_free()
	var device := PadGlyph.device_for_slot(slot.index)
	for path: String in paths:
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.custom_minimum_size = Vector2.ONE * icon_size * slot.scale
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = PadGlyph.icon(path, device)
		slot.row.add_child(icon)
		slot.row.move_child(icon, slot.row.get_child_count() - 2)
	slot.lead.text = lead
	slot.lead.visible = not lead.is_empty()
	slot.label.text = text
	var was_up := slot.box.visible and slot.box.modulate.a > 0.0
	slot.box.show()
	_fit_width(slot)
	_collect_occluders()
	_place(slot, was_up)
	var tween := slot.box.create_tween()
	slot.box.set_meta(&"tutorial_fade", tween)
	tween.tween_property(slot.box, "modulate:a", 1.0, fade_seconds)


## Si el cartel pasa de max_width, parte el texto final en dos líneas: después
## de los dos puntos si hay, si no por el espacio más cercano a la mitad (un
## salto fijo mide bien; el autowrap de Label calcula el alto antes de tener
## ancho y estira el cartel).
func _fit_width(slot: Slot) -> void:
	var limit := (slot.box.get_parent() as Control).size.x * max_width
	if limit <= 0.0 or slot.box.get_combined_minimum_size().x <= limit:
		return
	var text := slot.label.text
	var middle := text.length() >> 1
	var cut := text.find(": ") + 1
	if cut <= 0:
		cut = -1
	for offset: int in range(middle + 1 if cut < 0 else 0):
		for at: int in [middle - offset, middle + offset]:
			if at > 0 and at < text.length() and text[at] == " ":
				cut = at
				break
		if cut >= 0:
			break
	if cut >= 0:
		slot.label.text = text.substr(0, cut) + "\n" + text.substr(cut + 1)


## Ajusta el cartel a su contenido y lo centra en su punto de anclaje, en el
## lugar libre de _occluders que da _free_shift (los offsets son relativos al
## ancla, así que el cartel crece hacia los dos lados). Con `slide`, y si el
## cartel ya estaba a la vista, se desliza en avoid_slide_seconds en vez de
## saltar. Sin lugar libre, esconde la celda del cartel.
func _place(slot: Slot, slide: bool = false) -> void:
	var size := slot.box.get_combined_minimum_size()
	var found := _free_shift(slot, size)
	var was_blocked := slot.blocked
	slot.blocked = found.is_empty()
	slot.cell.visible = not slot.blocked
	if slot.blocked:
		return
	slot.shift = found[0]
	var target := [-size.x * 0.5 + slot.shift.x, size.x * 0.5 + slot.shift.x,
			-size.y * 0.5 + slot.shift.y, size.y * 0.5 + slot.shift.y]
	var sides := [&"offset_left", &"offset_right", &"offset_top", &"offset_bottom"]
	var same := true
	for k: int in 4:
		if not is_equal_approx(slot.box.get(sides[k]), target[k]):
			same = false
	if same:
		return
	UiTheme.kill_meta_tween(slot.box, &"tutorial_slide")
	# Solo se desliza si cambió de lugar con el mismo tamaño: al cambiar el
	# texto, unos offsets a medio camino más angostos que el cartel lo
	# correrían hacia un lado.
	if not slide or was_blocked or avoid_slide_seconds <= 0.0 \
			or not slot.box.size.is_equal_approx(size):
		for k: int in 4:
			slot.box.set(sides[k], target[k])
		return
	var tween := slot.box.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slot.box.set_meta(&"tutorial_slide", tween)
	for k: int in 4:
		tween.tween_property(slot.box, NodePath(sides[k]), target[k], avoid_slide_seconds)


## Dónde poner el cartel (corrimiento desde su ancla) para que no tape nada de
## _occluders ni se salga de su vista: [corrimiento], o [] si no hay lugar
## libre. Sin corrimiento si ahí está libre; si no, donde ya estaba, si sigue
## libre y cerca (así no salta de un lado a otro); si no, el lugar libre más
## cercano, primero hasta avoid_travel del alto y avoid_side del ancho y
## después en toda la vista. A igual distancia prefiere alejarse del raider
## (hacia abajo bajo sus pies en solitario, hacia arriba sobre su cabeza).
func _free_shift(slot: Slot, size: Vector2) -> Array:
	var cell := slot.cell.get_global_rect()
	if cell.size.x <= 0.0 or size.x <= 0.0:
		return [Vector2.ZERO]
	var anchor := Vector2(cell.position.x + cell.size.x * 0.5,
			cell.position.y + cell.size.y * slot.box.anchor_top)
	var margin := avoid_margin * _ui_scale()
	var near: Array[Rect2] = []
	for rect: Rect2 in _occluders:
		if rect.intersects(cell):
			near.append(rect.grow(margin))
	# Esquina del cartel sin corrimiento, y cuánto puede correrse sin salir de
	# su vista (deja el mismo margen con el borde).
	var base := anchor - size * 0.5
	var room := cell.grow(-margin)
	var lo := room.position - base
	var hi := room.end - size - base
	if lo.x > hi.x + 0.01 or lo.y > hi.y + 0.01:
		return []
	if _fits(base, size, Vector2.ZERO, near, lo, hi):
		return [Vector2.ZERO]
	# Al correrse, esquiva también a su raider; si así no hay lugar, mejor
	# taparlo que esconder el cartel.
	var raider := _raider_rect(slot, cell)
	if raider.has_area():
		var with_raider: Array[Rect2] = []
		with_raider.append_array(near)
		with_raider.append(raider.grow(margin))
		var found := _search(slot, base, size, cell, with_raider, lo, hi)
		if not found.is_empty():
			return found
	return _search(slot, base, size, cell, near, lo, hi)


## La búsqueda de _free_shift contra `near`: el lugar anterior si sigue libre
## y cerca, si no el libre más cercano, primero cerca y después en toda la
## vista. [] si no hay ninguno.
func _search(slot: Slot, base: Vector2, size: Vector2, cell: Rect2, near: Array[Rect2],
		lo: Vector2, hi: Vector2) -> Array:
	var near_x := minf(cell.size.x * avoid_side, maxf(-lo.x, hi.x))
	var near_y := cell.size.y * avoid_travel
	var old := slot.shift
	if old != Vector2.ZERO and absf(old.x) <= near_x + 0.01 and absf(old.y) <= near_y + 0.01 \
			and _fits(base, size, old, near, lo, hi):
		return [old]
	var away := 1.0 if slot.box.anchor_top > 0.5 else -1.0
	var step := maxf(4.0, 8.0 * _ui_scale())
	for tier: int in 2:
		var x_lo := maxf(lo.x, -near_x) if tier == 0 else lo.x
		var x_hi := minf(hi.x, near_x) if tier == 0 else hi.x
		var y_reach := near_y if tier == 0 else cell.size.y
		var best := Vector2.INF
		var best_cost := INF
		var k := 0
		while k * step < best_cost and k * step <= y_reach + 0.01:
			for dir: float in ([away, -away] if k > 0 else [1.0]):
				var dy := k * step * dir
				if dy < lo.y - 0.01 or dy > hi.y + 0.01:
					continue
				var dx := _row_free_dx(base, size, dy, near, x_lo, x_hi)
				if dx != INF and absf(dx) + absf(dy) < best_cost:
					best = Vector2(dx, dy)
					best_cost = absf(dx) + absf(dy)
			k += 1
		if best_cost < INF:
			return [best]
	return []


## Caja en pantalla del raider de `slot` (pies a raider_height, ancho dos tercios
## del alto), o un Rect2 vacío si no se puede saber (sin cuerpo, sin cámara,
## detrás de la cámara). Usa la cámara que dibuja la celda de ese jugador.
func _raider_rect(slot: Slot, cell: Rect2) -> Rect2:
	if slot.body == null or not is_instance_valid(slot.body) or raider_height <= 0.0:
		return Rect2()
	var camera: Camera3D = null
	if _slots.size() > 1:
		var split := get_tree().get_first_node_in_group(&"split_screen")
		var view: Node = null
		if split != null:
			view = split.get_node_or_null("View%d" % (slot.index + 1))
		if view != null and view.get_child_count() > 0 and view.get_child(0) is Viewport:
			camera = (view.get_child(0) as Viewport).get_camera_3d()
	else:
		camera = get_viewport().get_camera_3d()
	if camera == null:
		return Rect2()
	var feet := slot.body.global_position
	var head := feet + Vector3.UP * raider_height
	if camera.is_position_behind(feet) or camera.is_position_behind(head):
		return Rect2()
	var view_size := camera.get_viewport().get_visible_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return Rect2()
	var to_cell := cell.size / view_size
	var a := camera.unproject_position(feet) * to_cell + cell.position
	var b := camera.unproject_position(head) * to_cell + cell.position
	var tall := absf(a.y - b.y)
	return Rect2(Vector2(a.x - tall * 0.33, minf(a.y, b.y)), Vector2(tall * 0.66, tall))


## true si el cartel corrido en `shift` queda dentro de su vista y sin tocar
## nada de `near`.
static func _fits(base: Vector2, size: Vector2, shift: Vector2, near: Array[Rect2],
		lo: Vector2, hi: Vector2) -> bool:
	if shift.x < lo.x - 0.01 or shift.x > hi.x + 0.01 \
			or shift.y < lo.y - 0.01 or shift.y > hi.y + 0.01:
		return false
	var box := Rect2(base + shift, size)
	for rect: Rect2 in near:
		if box.intersects(rect):
			return false
	return true


## En la fila `dy`, el corrimiento horizontal libre más cercano a 0 dentro de
## [x_lo, x_hi], o INF si la fila está tapada entera. Junta los tramos de dx
## donde el cartel tocaría algo y mira sus bordes.
static func _row_free_dx(base: Vector2, size: Vector2, dy: float, near: Array[Rect2],
		x_lo: float, x_hi: float) -> float:
	if x_lo > x_hi + 0.01:
		return INF
	var top := base.y + dy
	var bottom := top + size.y
	var spans: Array[Vector2] = []
	for rect: Rect2 in near:
		if rect.position.y < bottom and rect.end.y > top:
			# El cartel toca `rect` si su dx cae dentro de este tramo abierto.
			spans.append(Vector2(rect.position.x - size.x - base.x, rect.end.x - base.x))
	if spans.is_empty():
		return clampf(0.0, x_lo, x_hi)
	spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var merged: Array[Vector2] = [spans[0]]
	for i: int in range(1, spans.size()):
		var last := merged[merged.size() - 1]
		if spans[i].x < last.y:
			merged[merged.size() - 1] = Vector2(last.x, maxf(last.y, spans[i].y))
		else:
			merged.append(spans[i])
	var candidates: Array[float] = [clampf(0.0, x_lo, x_hi), x_lo, x_hi]
	for span: Vector2 in merged:
		candidates.append(span.x)
		candidates.append(span.y)
	var best := INF
	for dx: float in candidates:
		if dx < x_lo - 0.01 or dx > x_hi + 0.01 or absf(dx) >= absf(best):
			continue
		var free := true
		for span: Vector2 in merged:
			if dx > span.x + 0.01 and dx < span.y - 0.01:
				free = false
				break
		if free:
			best = dx
	return best


## Unidades de la interfaz por píxel de 1280x720 (1 salvo en una ventana más
## alta que 16:9, que estira el lienzo hacia abajo).
func _ui_scale() -> float:
	return maxf(_root.get_global_rect().size.y, 1.0) / 720.0


## Junta los rectángulos de lo que se ve en el HUD y en los nodos del grupo
## «tutorial_avoid»: textos, barras, paneles e íconos; no los contenedores
## invisibles ni lo que cubre media pantalla (fondos y destellos).
func _collect_occluders() -> void:
	_occluders.clear()
	var screen := _root.get_global_rect().get_area()
	var roots: Array[Node] = []
	if hud != null:
		roots.append(hud)
	roots.append_array(get_tree().get_nodes_in_group(&"tutorial_avoid"))
	for node: Node in roots:
		_collect_from(node, 1.0, screen)


func _collect_from(node: Node, alpha: float, screen: float) -> void:
	if node is CanvasLayer and not (node as CanvasLayer).visible:
		return
	var item := node as CanvasItem
	if item != null:
		if not item.visible:
			return
		alpha *= item.modulate.a
		if alpha < 0.05:
			return
	var control := node as Control
	if control != null and _draws(control) and control.self_modulate.a * alpha >= 0.05:
		var rect := _drawn_rect(control)
		if rect.get_area() > 1.0 and rect.get_area() < screen * 0.25:
			_occluders.append(rect)
	for child: Node in node.get_children():
		_collect_from(child, alpha, screen)


## Lo que el Control ocupa en pantalla. Un Label de una línea sin autowrap
## puede ser mucho más ancho que su texto (un aviso centrado a lo ancho): ahí
## se esquiva solo el texto, alineado como lo dibuja.
static func _drawn_rect(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	var label := control as Label
	if label == null or label.autowrap_mode != TextServer.AUTOWRAP_OFF \
			or label.horizontal_alignment == HORIZONTAL_ALIGNMENT_FILL \
			or label.is_layout_rtl() or label.text.contains("\n") \
			or not (label.get_theme_stylebox(&"normal") is StyleBoxEmpty):
		return rect
	var scale := control.get_global_transform().get_scale()
	# El tamaño mínimo no cuenta el contorno; con recorte o puntos
	# suspensivos tampoco el ancho del texto, que se mide con su letra.
	var outline := float(label.get_theme_constant(&"outline_size"))
	var text := label.get_minimum_size()
	if label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		var font := label.get_theme_font(&"font")
		var shown := label.text.to_upper() if label.uppercase else label.text
		text.x = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1,
				label.get_theme_font_size(&"font_size")).x
	text = (text + Vector2.ONE * outline) * scale
	if text.x >= rect.size.x and text.y >= rect.size.y:
		return rect
	text = text.min(rect.size)
	var free := rect.size - text
	var at := rect.position
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			at.x += free.x * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			at.x += free.x
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_FILL:
			at.y += free.y * 0.5
		VERTICAL_ALIGNMENT_BOTTOM:
			at.y += free.y
	return Rect2(at, text)


## true si el Control dibuja algo propio (no es solo un contenedor).
static func _draws(control: Control) -> bool:
	if control is Label:
		return not (control as Label).text.is_empty()
	return control is ProgressBar or control is TextureRect or control is Panel \
			or control is PanelContainer or control is ColorRect or control is Button \
			or control is TextureProgressBar or control is NinePatchRect \
			or control is RichTextLabel
