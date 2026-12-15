extends CanvasLayer
## HUD de la partida (capa 5; el selector de cartas, capa 10, dibuja encima).
## Este nodo raíz lleva la vida, la XP, el nivel, el reloj, las bajas, los
## puntos, la dificultad y la etapa. Lo demás son componentes en HUD.tscn,
## cada uno con su aspecto en sus propiedades: racha (%StreakLabel), anuncios
## (%AnnounceLabel), jefe (%BossBar, %BossArrow), ficha de dificultad
## (%DifficultyChip), barra de vida (%HpBar, un HpGauge), franjas de equipo
## (%BuildStrip, %BagStrip), power-ups (%PowerUpRow), botín (%LootToast), FPS
## (%FpsBadge), clima (%WeatherBadge), sonda de depuración (%PerfProbe), mapas
## (%ViewWidgets) y co-op (%CoopHud con un PlayerPanel por vista y %SeamStrip,
## la franja de la partida sobre la costura). En solitario cada parte queda
## donde la pone HUD.tscn. Mientras haya una capa modal abierta (%ModalWatch)
## el HUD se oculta. Con «Cuidado OLED», IdleDim (un HudIdleDim) le baja el
## brillo tras un rato sin tocar nada.
##
## API por grupo: los demás sistemas llegan aquí con call_group("hud" o
## "boss_ui", "<método>", ...), es decir, por el NOMBRE del método. No cambies
## estos nombres sin buscar cada llamada (grep -rn '"hud"\|"boss_ui"' scripts):
##   announce(message)                 jefes, altares, eventos, objetos
##   announce_major(message)           evoluciones, etapa nueva, supervivencia
##   begin_event_batch() / event_batch_kind(kind) / end_event_batch()
##                                     WorldDirector: junta los avisos de un
##                                     pulso por minuto en una sola lista
##   show_loot(title, description, color, player_index)  bolsas, power-ups, cartas
##   track_boss(boss, title)           BossBase al entrar a la arena
##   track_objective(node)             WorldDirector (portal de salida)
##   show_stage_tag(stage_index, lap)  RunRoot y RunSystems
##   on_stage_started(arena)           WorldDirector, al empezar cada etapa
##   set_quake_offset(shift)           WeatherDirector (terremoto)
##   set_cinematic(active)             la cinemática de un jefe (mythos_cinematic.gd)
##   set_maps_away(away)               BossArenaHost, mientras el equipo está en la arena de un jefe
##   show_seam_notice(title, subtitle) / hide_seam_notice()
##                                     StickerNotice en co-op: su aviso va a la franja
##   hp_color(current, max_hp)         MapPlayers (mapa de Tab), por has_method
## El soak (scenes/tests/arena_probe.gd) lee `offset` de este nodo por el grupo "hud".

@export_group("Experiencia")
## Color de la barra de XP (UiTheme.XP_GREEN, el verde de las gemas de XP).
@export var xp_color: Color = UiTheme.XP_GREEN
## Fondo de la franja de XP.
@export var xp_trough_color: Color = UiTheme.BAR_TROUGH
## Línea inferior de la franja de XP.
@export var xp_line_color: Color = UiTheme.INK
## Radio de las esquinas de la franja de XP y de su relleno, en píxeles (0 = cuadrada).
@export var xp_corner_radius: int = 0
## Grosor de la línea inferior de la franja de XP, en píxeles.
@export var xp_line_width: int = 1
@export_group("Barras")
## Segundos que tarda la barra de XP en llegar a su nuevo valor (la de vida
## tiene el suyo en HpGauge).
@export var bar_tween_time: float = 0.15
@export_group("Textos")
## Reloj de la partida: minutos y segundos.
@export var timer_format: String = "%02d:%02d"
## Contador de bajas.
@export var kills_format: String = "Bajas: %d"
## Puntos del jugador en solitario (en co-op, points_format de PlayerPanel).
@export var points_format: String = UiTheme.POINTS_AMOUNT
## Etiqueta de etapa en la primera vuelta; empieza en E1.
@export var stage_format: String = "E%d"
## Etiqueta de etapa desde la segunda vuelta: etapa y vuelta.
@export var stage_lap_format: String = "E%d · V%d"
@export_group("Animación")
## Escala máxima del golpe del nivel al subir.
@export var level_pop_scale: float = 1.3
## Duración del golpe del nivel, en segundos.
@export var level_pop_time: float = 0.3
## Escala máxima del golpe de los puntos al cambiar (solitario).
@export var points_pop_scale: float = 1.15
## Duración del golpe de los puntos, en segundos (solitario).
@export var points_pop_time: float = 0.18
@export_group("Letra")
## Espacio extra entre los números del reloj, en píxeles.
@export var timer_letter_spacing: int = 1

## Vida del jugador en solitario (null en co-op).
var _health: Health
var _xp_value_tween: Tween = null
var _last_kills: int = 0
## Último segundo entero pintado en el reloj: el texto cambia una vez por
## segundo, y darle formato cada cuadro rehace el layout de la fuente espaciada.
var _shown_second: int = -1
## Avisos juntados durante un pulso por minuto: {"text", "kind"}.
var _batch: Array[Dictionary] = []
var _batching: bool = false
var _batch_kind: String = ""
## Las dos razones para ocultar el HUD: una cinemática y una capa modal.
var _cinematic: bool = false
var _modal: bool = false

@onready var _hp_bar: HpGauge = %HpBar
@onready var _xp_bar: ProgressBar = %XpBar
@onready var _level_label: Label = %LevelLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _kills_label: Label = %KillsLabel
@onready var _points_label: Label = %PointsLabel
@onready var _difficulty: DifficultyChip = %DifficultyChip
@onready var _stage_label: Label = %StageLabel
@onready var _streak: StreakPopup = %StreakLabel
@onready var _announce: AnnounceBanner = %AnnounceLabel
@onready var _event_burst: EventBurst = %EventBurst
@onready var _boss_bar: BossBar = %BossBar
@onready var _boss_arrow: BossArrow = %BossArrow
@onready var _build_strip: LoadoutStrip = %BuildStrip
@onready var _bag_strip: LoadoutStrip = %BagStrip
@onready var _powerup_row: PowerUpRow = %PowerUpRow
@onready var _coop_hud: CoopHud = %CoopHud
@onready var _loot_toast: LootToast = %LootToast
@onready var _view_widgets: ViewWidgets = %ViewWidgets
@onready var _modal_watch: ModalWatch = %ModalWatch


func _ready() -> void:
	add_to_group("boss_ui")
	add_to_group("hud")
	_apply_styles()
	RunState.xp_changed.connect(_on_xp_changed)
	RunState.leveled_up.connect(_on_leveled_up)
	RunState.kills_changed.connect(_on_kills_changed)
	RunState.difficulty_changed.connect(_on_difficulty_changed)
	_modal_watch.changed.connect(_on_modal_changed)
	_on_xp_changed(RunState.xp, RunState.xp_to_next)
	_on_leveled_up(RunState.level)
	_on_kills_changed(RunState.kills)
	_on_difficulty_changed(RunState.difficulty_bonus)
	# Diferido: en co-op los otros jugadores aparecen en RunSystems._ready,
	# que corre después del _ready de este hijo; un salto diferido los ve a todos.
	_bind_party.call_deferred()


func _process(_delta: float) -> void:
	var total := int(RunState.run_time)
	if total != _shown_second:
		_shown_second = total
		_timer_label.text = timer_format % [floori(total / 60.0), total % 60]


# --- API por grupo ("hud" y "boss_ui"): ver la lista arriba. ----------------

## Cartel breve que se desvanece solo. Dentro de un pulso por minuto se
## guarda para la lista de end_event_batch.
func announce(message: String) -> void:
	if _batching:
		_batch.append({"text": message, "kind": _batch_kind})
		return
	_announce.announce(message)


## Empieza a juntar los avisos de un pulso por minuto.
func begin_event_batch() -> void:
	_batching = true
	_batch.clear()
	_batch_kind = ""


## Tipo de los avisos que lleguen desde ahora ("weather", "horde").
func event_batch_kind(kind: String) -> void:
	_batch_kind = kind


## Muestra lo juntado: con un aviso, el cartel normal; con varios, la lista.
func end_event_batch() -> void:
	_batching = false
	if _batch.size() == 1:
		_announce.announce(String(_batch[0]["text"]))
	elif _batch.size() > 1:
		_event_burst.show_events(_batch.duplicate())
	_batch.clear()


## Cartel de recompensa: dorado, con golpe de escala y más tiempo en pantalla.
func announce_major(message: String) -> void:
	_announce.announce_major(message)


## Tarjeta de botín en cola; en co-op sale en la vista de quien la recibió y
## muestra `player_index`.
func show_loot(title: String, description: String, color: Color,
		player_index: int = 0) -> void:
	if _coop_hud.is_active() and _coop_hud.show_loot(title, description, color,
			player_index):
		return
	_loot_toast.show_loot(title, description, color, player_index)


## La barra del jefe pasa a seguir a `boss` con `title` como nombre.
func track_boss(boss: Node3D, title: String) -> void:
	_boss_bar.track(boss, title)


## La flecha de objetivo apunta a `node` mientras no viva un jefe (null la suelta).
func track_objective(node: Node3D) -> void:
	_boss_arrow.track_objective(node)


## Etiqueta de etapa, junto al reloj: "E%d" y, desde que el grupo dio la
## vuelta a la lista de mapas, "E%d · V%d". En pantalla ambos empiezan en 1;
## RunState los guarda desde 0. GLOSARIO regla 6: Nivel/Nv es el jugador,
## Etapa/E el mapa, Vuelta/V la vuelta y Rango una reliquia.
func show_stage_tag(stage_index: int, lap: int) -> void:
	_stage_label.visible = true
	_stage_label.text = stage_format % (stage_index + 1) if lap <= 0 \
			else stage_lap_format % [stage_index + 1, lap + 1]


## Gancho de etapa (también en la etapa 0, así el primer mapa no necesita caso
## especial): refresca el minimapa y el mapa de Tab de cada vista.
func on_stage_started(arena: Node3D = null) -> void:
	_view_widgets.on_stage_started(arena)


## Terremoto: mueve ESTA CanvasLayer, lo que desplaza todo lo que contiene
## (barras, reloj, franjas y minimapas) en una sola escritura. El mapa de Tab
## vive en su propia capa y se queda quieto a propósito: un mapa que tiembla no
## se puede leer.
func set_quake_offset(shift: Vector2) -> void:
	offset = shift


## Cinemática de un jefe: mientras dura, todo el HUD se oculta y los mapas
## de Tab se cierran y no se pueden abrir.
func set_cinematic(active: bool) -> void:
	_cinematic = active
	_refresh_visible()
	_view_widgets.set_cinematic(active)


## El equipo está en la arena de un jefe (o volvió): mientras tanto no hay
## minimapa ni mapa de Tab, que solo saben dibujar el mapa de la etapa.
func set_maps_away(away: bool) -> void:
	_view_widgets.set_away(away)


## Aviso de una StickerNotice en co-op: va a la franja de la partida en vez
## de tapar la vista de un jugador.
func show_seam_notice(title: String, subtitle: String) -> void:
	_coop_hud.show_notice(title, subtitle)


func hide_seam_notice() -> void:
	_coop_hud.hide_notice()


## Color de una barra de vida según la vida (la rampa de HpGauge, en
## HUD.tscn > HpBar). El mapa de Tab pinta con él las barras de cada jugador.
func hp_color(current: float, max_hp: float) -> Color:
	return _hp_bar.color_for(current, max_hp)


# --- grupo de jugadores ------------------------------------------------------

## En solitario une la barra de vida, los puntos, las franjas y los power-ups
## al jugador 1; en co-op CoopHud arma un bloque por vista y la franja de la
## partida. Después crea los mapas de cada vista.
func _bind_party() -> void:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	players.sort_custom(func(a: Node, b: Node) -> bool:
		return int(a.get("player_index")) < int(b.get("player_index")))
	var coop := Coop.is_coop()
	for node: Node in players:
		var health := Health.find_in(node)
		if health == null:
			continue
		# Cada golpe sacude y tiñe la vista de su raider (en solitario, toda
		# la ventana).
		health.damaged.connect(_on_health_damaged.bind(node))
		if not coop and _health == null and int(node.get("player_index")) == 0:
			_health = health
			_bind_main_player(node, health)
	if coop:
		_coop_hud.build(players)
		_view_widgets.build(players.size(), _coop_hud)
	else:
		_view_widgets.build(players.size())


func _bind_main_player(node: Node, health: Health) -> void:
	_hp_bar.bind(health)
	# Señal del jugador, conectada por nombre (player.gd la declara).
	if node.has_signal("points_changed"):
		node.connect("points_changed", _on_points_changed)
		_on_points_changed(int(node.get("points")))
	_build_strip.set_player(node)
	_bag_strip.set_player(node)
	_powerup_row.set_player(node)


## Con una carta, la pausa, la pantalla de fin u otra capa modal abierta el
## HUD se oculta (y los minimapas, que cuelgan de ViewWidgets).
func _on_modal_changed(open: bool) -> void:
	_modal = open
	_refresh_visible()
	_view_widgets.set_modal(open)


func _refresh_visible() -> void:
	visible = not (_cinematic or _modal)


# --- vida ---------------------------------------------------------------------

func _on_health_damaged(_amount: float, _current: float, player: Node) -> void:
	Juice.player_hurt(player)


# --- XP, nivel, bajas, puntos y dificultad ------------------------------------

func _on_xp_changed(current_xp: int, xp_to_next: int) -> void:
	# Un umbral nuevo significa que se subió de nivel: salta a la nueva escala.
	if not is_equal_approx(_xp_bar.max_value, float(xp_to_next)):
		_xp_bar.max_value = xp_to_next
		_xp_bar.value = current_xp
	else:
		if _xp_value_tween != null and _xp_value_tween.is_valid():
			_xp_value_tween.kill()
		_xp_value_tween = create_tween()
		_xp_value_tween.tween_property(_xp_bar, "value", float(current_xp), bar_tween_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_leveled_up(new_level: int) -> void:
	_level_label.text = UiTheme.LEVEL_ABBREV % new_level
	UiTheme.pop(_level_label, level_pop_scale, level_pop_time)


func _on_kills_changed(kills: int) -> void:
	_kills_label.text = kills_format % kills
	if kills <= _last_kills:
		# Contador reiniciado (partida nueva), no una baja: se limpia la racha.
		_last_kills = kills
		_streak.reset()
		return
	_last_kills = kills
	_streak.on_kill()


func _on_points_changed(total: int) -> void:
	_points_label.text = points_format % total
	UiTheme.pop(_points_label, points_pop_scale, points_pop_time)


## Dificultad de la partida (altares demoníacos, Tomo del Peligro, ruleta):
## la ficha junto al reloj, oculta mientras es cero.
func _on_difficulty_changed(bonus: float) -> void:
	_difficulty.show_bonus(bonus)


# --- estilos ------------------------------------------------------------------

## Estilos de UiTheme: la franja de XP en capas (fondo, relleno, línea de
## brillo y borde de avance) y pastillas para nivel, reloj, etapa, bajas y
## puntos. El color del texto de cada pastilla es el de su nodo en HUD.tscn.
## La barra de vida se estiliza sola (HpGauge).
func _apply_styles() -> void:
	# La franja de XP sigue de borde a borde y cuadrada, pero gana la línea de
	# brillo y un borde de avance claro para leer el progreso de un vistazo.
	var xp_trough := UiTheme.flat(xp_trough_color, xp_corner_radius)
	xp_trough.border_width_bottom = xp_line_width
	xp_trough.border_color = xp_line_color
	_xp_bar.add_theme_stylebox_override("background", xp_trough)
	_xp_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(xp_color, xp_corner_radius))
	for label: Label in [_level_label, _kills_label, _points_label, _timer_label,
			_stage_label]:
		UiTheme.style_badge(label, label.get_theme_color(&"font_color"))
	_timer_label.add_theme_font_override("font", UiTheme.spaced_font(timer_letter_spacing))
