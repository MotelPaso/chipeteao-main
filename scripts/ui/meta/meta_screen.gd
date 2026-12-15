class_name MetaScreen
extends Control
## Chasis compartido de las dos pantallas de lista entre partidas (Registro de
## misiones y Armería): son la misma pantalla con distintas filas. Mismo fondo
## de niebla, mismo título ámbar espaciado, misma insignia, mismo botón
## Volver, misma entrada escalonada y el mismo conteo animado de esquirlas.
## Todo lo que NO es contenido de filas vive aquí, así un arreglo llega a las
## dos a la vez. (La Colección tiene sus propias pantallas: collection.gd y
## scripts/ui/meta/collection/.)
##
## Contrato de escena (QuestLog.tscn / RelicShop.tscn): un hijo Center con
## todo el contenido, %BadgeLabel, %List (VBoxContainer dentro de un
## ScrollContainer) y %BackButton. Volver y ui_cancel regresan al menú
## principal. El título vive entero en la escena (texto, fuente, color), y el
## color de texto de %BadgeLabel en la escena también pinta su píldora.
##
## Ganchos de las subclases: _tracks_shards(), _slides_in(), _extra_hints() y
## _build_rows(list). Momentos compartidos que llama una subclase: payoff()
## (comprar en la Armería; el registro tiene su propio reclamo), reject() (no
## alcanza) y rebuild().

## Margen interno (píxeles) de la tarjeta de cada fila: lados y arriba/abajo.
const CARD_MARGIN_H := 16.0
const CARD_MARGIN_V := 10.0
## Grosor del borde de la tarjeta de cada fila, en píxeles, y su brillo
## exterior en los estados "ganados" (tamaño en píxeles y alfa).
const CARD_BORDER_WIDTH := 2
const CARD_GLOW_SIZE := 8
const CARD_GLOW_ALPHA := 0.32
## Solo animan su entrada las filas que caben en pantalla; una lista de 40
## filas se abriría como una presentación de diapositivas.
const ENTRANCE_ROWS := 8
## Píxeles que se desplaza la lista con ui_up / ui_down cuando no hay un
## botón de fila al que mover el foco (ver _input).
const SCROLL_STEP := 110

@export_group("Textos")
## Indicación del botón de aceptar, bajo Volver.
@export var accept_hint_text: String = "Elegir"
## Indicación del botón de cancelar, bajo Volver.
@export var back_hint_text: String = "Volver"

@export_group("Lista")
## Aire que la lista deja alrededor del botón con foco al desplazarse, en
## píxeles: lo que ocupa su anillo de foco y lo que crece al enfocarse.
@export var focus_scroll_margin: float = 12.0
@export_group("Animación")
## Duración de la aparición de cada fila en la entrada, en segundos.
@export var entrance_fade_time: float = 0.18
## Retraso extra entre una fila y la siguiente en la entrada, en segundos.
@export var entrance_stagger: float = 0.04
## Duración del conteo animado del saldo de esquirlas, en segundos.
@export var count_time: float = 0.4
## Escala máxima del golpe de la insignia de saldo al cambiar.
@export var badge_pop_scale: float = 1.2
## Duración del golpe de la insignia de saldo, en segundos.
@export var badge_pop_time: float = 0.3
## Brillo (modulate) de la fila al pagar (reclamar o comprar).
@export var payoff_flash_color: Color = Color(1.7, 1.45, 0.85)
## Duración de la subida del destello de pago, en segundos.
@export var payoff_flash_in_time: float = 0.08
## Duración de la bajada del destello de pago, en segundos.
@export var payoff_flash_out_time: float = 0.2

@onready var _badge_label: Label = %BadgeLabel
@onready var _list: VBoxContainer = %List
@onready var _back_button: Button = %BackButton
@onready var _title_label: Label = %TitleLabel
## Todo el contenido de la pantalla (título, lista, Volver), sin el fondo: lo
## que MenuNav hace entrar y salir.
@onready var _content: Control = $Center
## El ScrollContainer de la lista (toda escena MetaScreen pone %List en uno).
@onready var _scroll: ScrollContainer = _list.get_parent() as ScrollContainer

var _count_tween: Tween = null


func _ready() -> void:
	var badge := _badge_label.get_theme_color(&"font_color")
	UiTheme.style_badge(_badge_label, badge, UiTheme.PANEL_BG,
			badge.darkened(UiTheme.BADGE_EDGE_DARKEN))
	_badge_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiRoles.style_title(_title_label)
	UiRoles.secondary(_back_button)
	# Indicaciones de botones bajo Volver; siguen al último dispositivo usado.
	MenuNav.setup_screen(_back_button, _on_back_pressed, _back_button.get_parent(),
			[["ui_accept", accept_hint_text], ["ui_cancel", back_hint_text]] + _extra_hints())
	if _scroll != null:
		# Un control que recorre los botones de las filas debe ver el enfocado,
		# con su anillo entero.
		_scroll.follow_focus = true
		get_viewport().gui_focus_changed.connect(_on_focus_changed)
	if _tracks_shards():
		SaveData.shards_changed.connect(_on_shards_changed)
		refresh_badge()
	rebuild()
	# Una sola entrada: si la pantalla llegó deslizándose desde el menú, sus
	# filas ya vienen con ella y no se escalonan además.
	if not MenuNav.arrive(_content, _slides_in()):
		play_entrance()
	# El foco empieza en el primer botón de fila (Reclamar, Comprar): es lo
	# que se viene a hacer aquí. Sin botones de fila, en Volver.
	var row_buttons := _row_buttons()
	(row_buttons[0] if not row_buttons.is_empty() else _back_button).grab_focus()


func _exit_tree() -> void:
	# SaveData sobrevive a cada pantalla: la conexión se va con nosotros.
	if SaveData.shards_changed.is_connected(_on_shards_changed):
		SaveData.shards_changed.disconnect(_on_shards_changed)


## Esc sale, igual que en el resto del juego (la pausa, los ajustes y la
## ruleta también lo respetan).
func _unhandled_input(event: InputEvent) -> void:
	MenuNav.back_on_cancel(self, event, _on_back_pressed)


## Desplazamiento con control o flechas. El foco solo recorre BOTONES y la
## mayoría de las filas no tiene ninguno (cada misión sin reclamar), así que arriba/abajo desplazan la lista cuando mover el foco se
## saltaría filas que siguen fuera de vista:
##   - una lista sin botones: siempre (Volver conserva el foco);
##   - abajo desde el ÚLTIMO botón de fila / arriba desde el PRIMERO: mientras
##     quede lista en esa dirección; después sigue hacia Volver.
## Corre en _input, antes de que la GUI mueva el foco, para tomar la
## pulsación primero.
func _input(event: InputEvent) -> void:
	if _scroll == null or not is_visible_in_tree():
		return
	var direction := 0
	if event.is_action_pressed("ui_down", true):
		direction = 1
	elif event.is_action_pressed("ui_up", true):
		direction = -1
	if direction == 0 or not _can_scroll(direction):
		return
	var buttons := _row_buttons()
	var focus_owner := get_viewport().gui_get_focus_owner()
	var at_list_edge: bool = buttons.is_empty() \
			or (direction == 1 and focus_owner == buttons.back()) \
			or (direction == -1 and focus_owner == buttons.front())
	if at_list_edge:
		_scroll.scroll_vertical += direction * SCROLL_STEP
		get_viewport().set_input_as_handled()


func _can_scroll(direction: int) -> bool:
	var bar := _scroll.get_v_scroll_bar()
	if direction > 0:
		return _scroll.scroll_vertical < int(bar.max_value - bar.page)
	return _scroll.scroll_vertical > 0


func _on_back_pressed() -> void:
	MenuNav.go(_content, ScenePaths.MAIN_MENU, MenuNav.Direction.BACK)


# --- insignia ---------------------------------------------------------

func refresh_badge() -> void:
	set_badge_count(SaveData.shards)


func set_badge_count(value: int) -> void:
	_badge_label.text = UiTheme.SHARDS_BALANCE % value


## El aviso de saldo llega en forma síncrona desde claim_quest /
## purchase_relic, es decir, ANTES de que empiece el conteo: repintar con él
## mostraría el número final un frame y luego saltaría atrás a contar.
func _on_shards_changed(_balance: int) -> void:
	if _count_tween != null and _count_tween.is_valid():
		return
	refresh_badge()


func _count_balance(before: int, after: int) -> void:
	set_badge_count(before)  # parte del valor viejo, nunca del nuevo
	if _count_tween != null and _count_tween.is_valid():
		_count_tween.kill()
	_count_tween = create_tween()
	_count_tween.set_ignore_time_scale(true)
	_count_tween.tween_method(_set_badge_step, float(before), float(after), count_time)
	_count_tween.tween_callback(refresh_badge)  # termina en el saldo real
	UiTheme.pop(_badge_label, badge_pop_scale, badge_pop_time)


func _set_badge_step(value: float) -> void:
	set_badge_count(int(value))


# --- momentos compartidos ---------------------------------------------

## El momento de pago (comprar un rango en la Armería): cuenta el
## saldo hacia arriba o abajo, hace destellar la fila en oro y reordena la
## lista cuando termina el destello.
func payoff(row: Control, before: int, after: int, sound: StringName) -> void:
	Sfx.play(sound)
	_count_balance(before, after)
	if not is_instance_valid(row):
		rebuild()
		return
	var flash := create_tween()
	flash.set_ignore_time_scale(true)
	flash.tween_property(row, "modulate", payoff_flash_color, payoff_flash_in_time)
	flash.tween_property(row, "modulate", Color.WHITE, payoff_flash_out_time)
	flash.tween_callback(rebuild)


## Vaivén suave de "no alcanza" (UiTheme.reject con el perfil de filas).
## Parte siempre de la pose recta: insistir en el botón lo reinicia.
func reject(row: Control) -> void:
	if not is_instance_valid(row):
		return
	row.rotation_degrees = 0.0
	row.modulate = Color.WHITE
	UiTheme.reject(row, UiTheme.REJECT_SWINGS_ROW, UiTheme.REJECT_SWING_TIMES_ROW)


## remove_child ANTES de queue_free: un hijo liberado este frame sigue en el
## contenedor hasta que termina el frame, así que agregar primero las filas
## nuevas duplicaría la altura del contenedor un frame y haría saltar el
## ScrollContainer lejos de la fila que el jugador acaba de usar.
##
## El foco sobrevive a la reconstrucción: el botón que un control acaba de
## presionar (Comprar, Reclamar) está en una de las filas liberadas, y sin
## esto el foco moriría con ella.
func rebuild() -> void:
	var focused_slot := -1
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is Button:
		focused_slot = _row_buttons().find(focus_owner as Button)
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_build_rows(_list)
	var buttons := _link_row_focus()
	if focused_slot >= 0:
		if buttons.is_empty():
			_back_button.grab_focus()
		else:
			buttons[mini(focused_slot, buttons.size() - 1)].grab_focus()


## Todos los botones de las filas (Comprar, Reclamar), de arriba abajo.
func _row_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for node: Node in _list.find_children("*", "Button", true, false):
		var button := node as Button
		if button.focus_mode != Control.FOCUS_NONE:
			buttons.append(button)
	return buttons


## Encadena los botones de las filas y Volver en un ciclo para el control:
## abajo recorre las filas en orden y termina en Volver, arriba desde Volver
## va a la última fila. Con la búsqueda automática de Godot, la última fila
## (medio oculta bajo el borde de la lista) pierde contra Volver, que queda
## más cerca en pantalla, y nunca se alcanza.
func _link_row_focus() -> Array[Button]:
	var buttons := _row_buttons()
	if buttons.is_empty():
		_back_button.focus_neighbor_top = NodePath()
		_back_button.focus_neighbor_bottom = NodePath()
		return buttons
	var loop: Array[Control] = []
	loop.append_array(buttons)
	loop.append(_back_button)
	MenuFocus.link_loop(loop)
	return buttons


## Aparición escalonada de las primeras filas. Sale antes con la lista vacía:
## un Tween sin tweeners avisa por stderr y los soaks buscan eso.
func play_entrance() -> void:
	var rows: Array[Control] = []
	for child: Node in _list.get_children():
		var row := child as Control
		if row != null:
			rows.append(row)
		if rows.size() >= ENTRANCE_ROWS:
			break
	if rows.is_empty():
		return
	var tween := create_tween().set_parallel()
	tween.set_ignore_time_scale(true)
	for i in rows.size():
		var settled := rows[i].modulate
		rows[i].modulate = Color(settled.r, settled.g, settled.b, 0.0)
		tween.tween_property(rows[i], "modulate:a", settled.a, entrance_fade_time) \
				.set_delay(entrance_stagger * i)


# --- cromo compartido de las filas ------------------------------------

## El aspecto de tarjeta de toda fila de las tres pantallas: cuerpo
## redondeado, borde en el acento y brillo opcional para los estados
## "ganados" (medidas en las constantes CARD_* del comienzo).
static func card_style(accent: Color, glow: bool) -> StyleBoxFlat:
	var style := UiTheme.flat(UiTheme.CARD_BG, UiTheme.RADIUS)
	style.border_color = accent
	style.set_border_width_all(CARD_BORDER_WIDTH)
	if glow:
		UiTheme.add_glow(style, accent, CARD_GLOW_SIZE, CARD_GLOW_ALPHA)
	style.content_margin_left = CARD_MARGIN_H
	style.content_margin_right = CARD_MARGIN_H
	style.content_margin_top = CARD_MARGIN_V
	style.content_margin_bottom = CARD_MARGIN_V
	return style


static func label(label_text: String, font_size: int, color: Color) -> Label:
	var text_label := Label.new()
	text_label.text = label_text
	text_label.add_theme_font_size_override("font_size", font_size)
	text_label.add_theme_color_override("font_color", color)
	return text_label


# --- ganchos de las subclases -----------------------------------------

## False en una pantalla cuya insignia no es un saldo de esquirlas (escribe
## su propio texto al reconstruir).
func _tracks_shards() -> bool:
	return true


## False en una pantalla que prefiere su propia entrada al deslizamiento
## desde el menú: debe hacerla ella (sobrescribiendo _ready o play_entrance),
## porque con el deslizamiento apagado nadie más la llama.
func _slides_in() -> bool:
	return true


## Indicaciones de botones extra bajo Volver, después de Elegir y Volver:
## pares [acción o lista de acciones, texto] como los de InputHints.build.
func _extra_hints() -> Array:
	return []


## Llena la lista. Se llama al abrir y después de cada pago.
func _build_rows(_list_node: VBoxContainer) -> void:
	pass


func _on_focus_changed(control: Control) -> void:
	MenuFocus.reveal.call_deferred(_scroll, control, focus_scroll_margin)
