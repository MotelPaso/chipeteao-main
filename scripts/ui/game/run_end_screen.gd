extends CanvasLayer
## Pantalla de fin de partida (GDD 9.6): la abre RunManager.run_ended con las
## estadísticas de RunState. Su capa (20, en RunEndScreen.tscn) dibuja sobre
## las cartas de mejora y process_mode ALWAYS mantiene la animación y los botones
## vivos con el árbol en pausa. Otra vez recarga la partida (el _ready del
## jugador recaptura el mouse) y Menú hace la misma limpieza pero vuelve al
## selector de personaje.
##
## Los cuatro finales (cumplió la meta o no × murió o se extrajo) son filas de
## ENDINGS: texto y adorno viajan juntos, así que un quinto final es una fila
## más. El título siempre es el de toda pantalla (UiRoles); la pastilla de
## abajo dice «Derrota» en rojo o «Victoria» en verde.
##
## Contenido: la tabla de estadísticas (StatsPanel, una columna por jugador en
## co-op, con las cuentas del hijo RunTally), las esquirlas ganadas con su
## cuenta hacia arriba (Shards) y una línea de etapas y puntaje diario.
##
## Aspecto: la derrota cae grande con una sacudida y la victoria aterriza con
## un rebote y un brillo en bucle; luego entran escalonados la tabla, las
## esquirlas, la línea de notas y los botones (~0.8 s). Los botones se
## eligen con ui_pick, no con ui_accept, y responden pasada la espera del hijo
## PickGate: morir apretando Cruz no salta esta pantalla. Otra vez y Menú
## pasan por ScreenFade.leave_run, dueño de la limpieza, que mantiene el árbol
## en pausa durante el corte. Todos los
## tweens ignoran la escala de tiempo (una muerte puede caer en pleno
## hit-stop).

## Una fila por final. `victory` elige la pastilla, `shake` es el golpe de la
## derrota y `shimmer` el brillo en bucle del título.
const ENDINGS: Dictionary[String, Dictionary] = {
	"death_win": {
		"title": "INCURSIÓN COMPLETA", "subtitle": "¡Sobreviviste!",
		"victory": true, "shake": false, "shimmer": true,
	},
	"death_loss": {
		"title": "MORISTE", "subtitle": "La horda te alcanzó.",
		"victory": false, "shake": true, "shimmer": false,
	},
	"exit_win": {
		"title": "EXTRACCIÓN LOGRADA", "subtitle": "Saliste con vida.",
		"victory": true, "shake": false, "shimmer": true,
	},
	"exit_loss": {
		"title": "INCURSIÓN ABANDONADA", "subtitle": "Saliste antes de superar una etapa.",
		"victory": false, "shake": false, "shimmer": false,
	},
}

@export_group("Textos")
## Texto del botón Salir en modo feria, donde vuelve al menú principal.
@export var feria_quit_text: String = "Menú"
## Indicación del botón de aceptar, bajo los botones.
@export var accept_hint_text: String = "Elegir"
## Línea de etapas superadas en la partida (%d = etapas).
@export var stages_format: String = "Etapas superadas: %d"
## Línea de vueltas completas al circuito de mapas (%d = vueltas); solo sale con al menos una.
@export var laps_format: String = "Vueltas: %d"
## Línea de la Cacería diaria (%d = puntaje de esta partida, %d = mejor de hoy).
@export var daily_score_format: String = "Puntaje diario: %d — mejor de hoy: %d"
## Separador entre las partes de la línea de notas.
@export var notes_separator: String = "   ·   "

@export_group("Resultado")
## Texto de la pastilla en una derrota y en una victoria.
@export var defeat_text: String = "Derrota"
@export var victory_text: String = "Victoria"
## Color de la pastilla en una derrota (rojo: peligro) y en una victoria
## (verde: completado).
@export var defeat_color: Color = UiTheme.ACCENT_RED
@export var victory_color: Color = UiTheme.ACCENT_MINT

@export_group("Animación")
## Duración del fundido de entrada del atenuado, en segundos.
@export var dim_fade_time: float = 0.18
## Escala desde la que cae el título.
@export var title_start_scale: float = 1.9
## Duración del fundido de entrada del título, en segundos.
@export var title_fade_time: float = 0.12
## Duración de la caída del título en una derrota con golpe, en segundos.
@export var title_slam_time: float = 0.14
## Duración de la caída con rebote del título en los demás finales, en segundos.
@export var title_bounce_time: float = 0.2
## Primer giro de la sacudida de la derrota, en grados.
@export var shake_first_angle: float = -2.0
## Segundo giro de la sacudida de la derrota, en grados.
@export var shake_second_angle: float = 1.6
## Duración del primer giro de la sacudida, en segundos.
@export var shake_first_time: float = 0.04
## Duración del segundo giro y del regreso a recto, en segundos cada uno.
@export var shake_swing_time: float = 0.06
## Duración del fundido de estadísticas, recompensas y botones, en segundos.
@export var section_fade_time: float = 0.2
## Retraso de la primera sección tras abrir la pantalla, en segundos.
@export var section_delay: float = 0.22
## Retraso extra entre una sección y la siguiente, en segundos.
@export var section_stagger: float = 0.09
## Brillo (modulate) al que sube el título en el destello de la victoria.
@export var shimmer_color: Color = Color(1.3, 1.22, 1.0)
## Duración de cada mitad del destello, en segundos.
@export var shimmer_time: float = 0.9
## Espera antes de cada subida del destello, en segundos.
@export var shimmer_delay: float = 0.4

@onready var _root: Control = %Root
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _result_pill: Label = %ResultPill
@onready var _stats_table: RunStatsTable = %StatsPanel
@onready var _shards: ShardCounter = %Shards
@onready var _notes_label: Label = %NotesLabel
@onready var _tally: RunTally = %RunTally
@onready var _buttons_row: Control = %Buttons
@onready var _retry_button: Button = %RetryButton
@onready var _menu_button: Button = %MenuButton
## Elegir con ui_pick y la espera al aparecer (nodo PickGate de esta escena).
@onready var _pick_gate: PickGate = $PickGate

var _entrance_tween: Tween = null
var _shimmer_tween: Tween = null


func _ready() -> void:
	visible = false
	add_to_group(BlockingUi.GROUP)
	_apply_styles()
	# El contenedor reacomoda un frame DESPUÉS del cambio de texto y fuente
	# del título, así que el tamaño que lee _play_entrance todavía es el
	# viejo. Recentrar el pivote en cada cambio de tamaño mantiene la escala
	# anclada en el titular en vez de deslizarlo por la pantalla.
	_title_label.resized.connect(_center_title_pivot)
	# Indicación de botones bajo los botones; sigue al último dispositivo.
	var hints := InputHints.build([[PickGate.PICK_ACTION, accept_hint_text]])
	_buttons_row.get_parent().add_child(hints)
	_pick_gate.hint = hints
	_retry_button.pressed.connect(_on_retry_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	if GameConfig.feria_mode:
		_quit_button.text = feria_quit_text


## Contrato de BlockingUi (grupo BlockingUi.GROUP): la pantalla de fin es dueña
## de la pausa mientras está arriba, así que Esc no abre la pausa encima.
func is_blocking() -> bool:
	return visible


## Conectada a RunManager.run_ended en RunSystems.tscn. El árbol ya está en
## pausa cuando esto corre.
func open(victory: bool) -> void:
	if visible:
		return
	# Ningún reloj termina la partida: victoria es haber cumplido la meta de
	# supervivencia antes del final (muerte o extracción).
	# En modo feria la victoria la cierra el juego, no una extracción: se
	# muestra como incursión completa.
	var extracted := not _party_wiped() and not (GameConfig.feria_mode and victory)
	var ending: Dictionary = ENDINGS[_ending_key(victory, extracted)]
	_title_label.add_theme_color_override("font_color", ending.color as Color)
	_title_label.text = String(ending.title)
	_subtitle_label.text = String(ending.subtitle)
	_style_result(bool(ending.victory))
	_fill_table()
	_shards.show_amount(SaveData.last_reward_shards, SaveData.last_new_quest_ids.size())
	_notes_label.text = notes_separator.join(_note_parts())
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	visible = true
	_pick_gate.open()
	_retry_button.grab_focus()
	_play_entrance(ending)


func _ending_key(victory: bool, extracted: bool) -> String:
	if extracted:
		return "exit_win" if victory else "exit_loss"
	return "death_win" if victory else "death_loss"


## Notas del cierre de esta partida (RunManager lo corrió justo antes de
## emitir run_ended): etapas, vueltas y el puntaje de la Cacería diaria. Las
## misiones nuevas van con las esquirlas (Shards).
func _note_parts() -> PackedStringArray:
	var parts := PackedStringArray()
	parts.append(stages_format % RunState.stages_cleared_total)
	if RunState.laps_completed > 0:
		parts.append(laps_format % RunState.laps_completed)
	if GameConfig.daily_mode:
		parts.append(daily_score_format % [
				GameConfig.last_daily_score,
				SaveData.stat(DailyHunt.BEST_STAT_PREFIX + GameConfig.daily_date)])
	return parts


## Una columna por jugador. En solo valen los totales de la partida (bajas de
## cualquier fuente, jefes por el contador meta); en co-op cada columna son las
## cuentas de RunTally para ese jugador y el tiempo, igual para todos, va una
## sola vez (fila 0 de la tabla). El nivel es el del grupo.
func _fill_table() -> void:
	var total := int(RunState.run_time)
	var time_text := "%02d:%02d" % [floori(total / 60.0), total % 60]
	var level_text := str(RunState.level)
	var columns: Array[PackedStringArray] = []
	var slots: Array[int] = []
	var shared := {}
	if not Coop.is_coop():
		columns.append(PackedStringArray([time_text, level_text, _thousands(RunState.kills),
				str(_tally.bosses_total()), _thousands(roundi(_tally.damage(0)))]))
	else:
		shared[0] = time_text
		for slot in Coop.player_count:
			slots.append(slot)
			columns.append(PackedStringArray(["", level_text,
					_thousands(_tally.kills(slot)), str(_tally.bosses(slot)),
					_thousands(roundi(_tally.damage(slot)))]))
	_stats_table.fill(columns, slots, shared)


## 12345 -> "12.345": en la tele se lee mejor con separador de miles.
static func _thousands(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "." + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


func _style_result(victory: bool) -> void:
	_result_pill.text = victory_text if victory else defeat_text
	UiTheme.style_badge(_result_pill, UiTheme.INK, victory_color if victory else defeat_color)


## True cuando nadie del grupo sigue en pie (una muerte terminó la partida,
## no una extracción). Los cuerpos caídos en co-op salen del grupo "player",
## así que un grupo vacío al final significa que cayeron todos.
func _party_wiped() -> bool:
	for node: Node in get_tree().get_nodes_in_group("player"):
		var health := Health.find_in(node)
		if health != null and not health.is_dead:
			return false
	return true


## Aparece el atenuado, el título aterriza con impacto y luego entran
## escalonados estadísticas, recompensas y botones. Corre a través de la
## pausa (capa ALWAYS) e ignora el hit-stop.
func _play_entrance(ending: Dictionary) -> void:
	if _entrance_tween != null and _entrance_tween.is_valid():
		_entrance_tween.kill()
	if _shimmer_tween != null and _shimmer_tween.is_valid():
		_shimmer_tween.kill()
	_root.modulate.a = 0.0
	_center_title_pivot()
	_title_label.scale = Vector2.ONE * title_start_scale
	_title_label.modulate = Color(1, 1, 1, 0)
	_title_label.rotation_degrees = 0.0
	var staggered: Array[Control] = [_stats_table, _shards, _notes_label, _buttons_row]
	for section: Control in staggered:
		section.modulate.a = 0.0
	_entrance_tween = create_tween()
	_entrance_tween.set_ignore_time_scale(true)
	_entrance_tween.tween_property(_root, "modulate:a", 1.0, dim_fade_time)
	# Título: cae desde grande; el golpe sacude y lo demás suaviza.
	_entrance_tween.parallel().tween_property(_title_label, "modulate:a", 1.0,
			title_fade_time)
	if bool(ending.shake):
		_entrance_tween.parallel().tween_property(_title_label, "scale", Vector2.ONE,
				title_slam_time) \
				.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		_entrance_tween.tween_property(_title_label, "rotation_degrees", shake_first_angle,
				shake_first_time)
		_entrance_tween.tween_property(_title_label, "rotation_degrees", shake_second_angle,
				shake_swing_time)
		_entrance_tween.tween_property(_title_label, "rotation_degrees", 0.0, shake_swing_time)
	else:
		_entrance_tween.parallel().tween_property(_title_label, "scale", Vector2.ONE,
				title_bounce_time) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in staggered.size():
		_entrance_tween.parallel().tween_property(staggered[i], "modulate:a", 1.0,
				section_fade_time).set_delay(section_delay + section_stagger * i)
	if bool(ending.shimmer):
		# Brillo de la victoria: el título respira más claro, en bucle.
		_shimmer_tween = create_tween().set_loops()
		_shimmer_tween.set_ignore_time_scale(true)
		_shimmer_tween.tween_property(_title_label, "modulate",
				shimmer_color, shimmer_time).set_delay(shimmer_delay) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_shimmer_tween.tween_property(_title_label, "modulate", Color.WHITE, shimmer_time) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _center_title_pivot() -> void:
	_title_label.pivot_offset = _title_label.size * 0.5


func _on_retry_pressed() -> void:
	# Se revisa el retorno (screen_fade.gd lo pide): una pulsación que llega
	# durante un corte se DESCARTA.
	if not ScreenFade.leave_run():
		return


## La limpieza de Otra vez, pero de vuelta al selector para elegir otro
## raider (la elección en GameConfig sobrevive, así que el selector reabre
## en lo último elegido).
func _on_menu_pressed() -> void:
	if not ScreenFade.leave_run(ScenePaths.CHARACTER_SELECT):
		return


## Roles de UiRoles: título de pantalla, Otra vez como principal y Menú como
## secundario. La tabla y las esquirlas se pintan solas.
func _on_quit_pressed() -> void:
	# En modo feria nadie cierra el juego: vuelve al menú principal.
	if GameConfig.feria_mode:
		ScreenFade.leave_run(ScenePaths.MAIN_MENU)
		return
	Settings.flush_save()
	Sfx.stop_all_loops()
	get_tree().quit()


## Sistema de diseño UiTheme: panel de estadísticas con línea de acento y
## Reintentar turquesa como botón principal. La tipografía del título y del
## subtítulo vive en la escena; el color del título lo elige el final.
func _apply_styles() -> void:
	UiRoles.style_title(_title_label)
	UiRoles.primary(_retry_button)
	UiRoles.secondary(_menu_button)
