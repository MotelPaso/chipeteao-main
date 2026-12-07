class_name SeamStrip
extends Panel
## Franja de la partida (HUD.tscn > SeamStrip): una banda de tinta con lo que
## es de todo el grupo, una sola vez. A la izquierda nivel, reloj, etapa,
## dificultad y clima; a la derecha la barra del jefe, las bajas y, si está
## activado, los FPS; abajo, de borde a borde, la XP. En co-op va sobre la
## costura horizontal entre las vistas y lleva además, al centro, los avisos
## (cartel, lista de eventos y tarjeta de aviso) y la racha. En solitario va
## al pie de la pantalla, dentro del margen seguro, y los avisos y la racha se
## quedan grandes donde están en HUD.tscn.
## open() toma los nodos del HUD (reparent) y les pide su modo compacto: cada
## uno decide cómo se ve en una sola línea. Su alto es el de este nodo en
## HUD.tscn (offset_top y offset_bottom); CoopHud lo usa para que los bloques
## y los minimapas no queden debajo.

@export_group("Aspecto")
## Color de la banda.
@export var band_color: Color = Color(UiTheme.INK, 0.92)
## Tamaño de letra de nivel, reloj, etapa, clima y bajas dentro de la franja, en píxeles.
@export var label_font_size: int = 15
## Alto de la barra de XP al pie de la franja, en píxeles del lienzo de
## 1280x720 (a 1080p se ve 1.5 veces más alta). El resto del alto de la
## franja es la fila de nivel, reloj y bajas.
@export var xp_height: float = 11.0
@export_group("Tarjeta de aviso")
## Texto del aviso: título y línea de abajo (presagio de un jefe, portal de regreso).
@export var notice_format: String = "%s · %s"
## Fondo de la ficha del aviso.
@export var notice_color: Color = UiTheme.SHARD_BLUE
## Color del texto del aviso.
@export var notice_text_color: Color = UiTheme.INK
@export_group("Animación")
## Segundos de la entrada de la franja al empezar la partida.
@export var enter_time: float = 0.2
## Segundos del fundido del aviso cuando un cartel pasa por encima.
@export var notice_fade_time: float = 0.15
@export_group("Partes del HUD")
@export var level_label: Label
@export var run_info: Container
@export var weather_badge: WeatherBadge
@export var kills_label: Label
@export var fps_badge: Label
@export var xp_bar: ProgressBar
@export var boss_bar: BossBar
@export var streak: StreakPopup
@export var announce: AnnounceBanner
@export var event_burst: EventBurst

var _notice_tween: Tween = null
## Alto de la franja según HUD.tscn, leído antes de moverla.
var _height: float = 0.0

@onready var _row: HBoxContainer = $Row
@onready var _left: HBoxContainer = %Left
@onready var _center: Control = %Center
@onready var _right: HBoxContainer = %Right
@onready var _streak_slot: Control = %StreakSlot
@onready var _notice: Label = %Notice


func _ready() -> void:
	_height = offset_bottom - offset_top
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiTheme.flat(band_color, 0))
	UiTheme.style_badge(_notice, notice_text_color, notice_color)
	_notice.visible = false


## Muestra la franja y se lleva a ella las partes compartidas del HUD. En
## solitario (`solo`) va al pie de la pantalla; en co-op, sobre la costura.
## `safe_margin` es la fracción de la ventana que queda libre en cada borde.
func open(solo: bool, safe_margin: float) -> void:
	if visible:
		return
	_adopt_row(solo)
	if solo:
		_dock_bottom(safe_margin)
	else:
		_adopt_center()
		# La banda va de borde a borde; su contenido, dentro del margen seguro.
		_row.anchor_left = safe_margin
		_row.anchor_right = 1.0 - safe_margin
	_adopt_xp()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, enter_time) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


## Alto de la franja, en píxeles.
func height() -> float:
	return _height


## Píxeles que la franja ocupa a cada lado de la costura.
func half_height() -> float:
	return _height * 0.5


## La tarjeta de aviso (StickerNotice) en co-op: una ficha al centro. Se
## queda hasta hide_notice(); un cartel que pasa por encima la tapa un momento.
func show_notice(title: String, subtitle: String) -> void:
	_notice.text = notice_format % [title, subtitle] if not subtitle.is_empty() else title
	_notice.visible = true
	_refresh_notice()


func hide_notice() -> void:
	_notice.visible = false


func _adopt_row(solo: bool) -> void:
	for label: Label in [level_label, kills_label, fps_badge]:
		label.add_theme_font_size_override("font_size", label_font_size)
	for child: Node in run_info.get_children():
		var label := child as Label
		if label != null:
			label.add_theme_font_size_override("font_size", label_font_size)
	level_label.reparent(_left, false)
	run_info.reparent(_left, false)
	# El clima cuelga del reloj en solitario; en la franja va en la misma fila.
	weather_badge.reparent(run_info, false)
	weather_badge.add_theme_font_size_override("font_size", label_font_size)
	weather_badge.set_compact()
	boss_bar.reparent(_right, false)
	boss_bar.set_compact()
	_right.move_child(boss_bar, 0)
	kills_label.reparent(_right, false)
	fps_badge.reparent(_right, false)
	for control: Control in [level_label, run_info, boss_bar, kills_label, fps_badge]:
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_streak_slot.visible = not solo
	if solo:
		return
	streak.reparent(_streak_slot, false)
	_fill(streak)
	streak.set_compact()


## Solitario: la franja deja la costura y va al pie del área segura, del
## mismo alto.
func _dock_bottom(safe_margin: float) -> void:
	anchor_left = safe_margin
	anchor_right = 1.0 - safe_margin
	anchor_top = 1.0 - safe_margin
	anchor_bottom = 1.0 - safe_margin
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -_height
	offset_bottom = 0.0


func _adopt_center() -> void:
	for message: Control in [announce, event_burst]:
		message.reparent(_center, false)
		_fill(message)
		message.visibility_changed.connect(_on_message_visibility.bind(message))
	announce.set_compact()
	event_burst.set_compact()


func _adopt_xp() -> void:
	xp_bar.reparent(self, false)
	xp_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	xp_bar.offset_left = 0.0
	xp_bar.offset_right = 0.0
	xp_bar.offset_top = -xp_height
	xp_bar.offset_bottom = 0.0
	_row.offset_bottom = -xp_height


## Un cartel a la vez: el que entra esconde al que estaba, y la ficha de
## aviso se aparta mientras haya uno.
func _on_message_visibility(message: Control) -> void:
	if message.visible:
		for other: Control in [announce, event_burst]:
			if other != message and other.visible:
				other.visible = false
	_refresh_notice()


func _refresh_notice() -> void:
	var covered := announce.visible or event_burst.visible
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_property(_notice, "modulate:a", 0.0 if covered else 1.0,
			notice_fade_time).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


static func _fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
