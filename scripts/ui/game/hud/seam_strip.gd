class_name SeamStrip
extends Panel
## Franja de la partida en co-op (HUD.tscn > SeamStrip): una banda de tinta
## sobre la costura horizontal entre las vistas, con lo que es de todo el
## grupo, una sola vez. A la izquierda nivel, reloj, etapa y dificultad (el
## clima no: se anuncia en el cartel); al centro los avisos (cartel, lista de
## eventos y tarjeta de aviso); a la
## derecha la barra del jefe con sus plumas de carga, la racha, las bajas y,
## si está activado, los FPS; abajo, de borde a borde, la XP compartida. En
## solitario queda oculta y esos nodos se quedan donde están en HUD.tscn.
## open() toma los nodos del HUD (reparent) y les pide su modo compacto: cada
## uno decide cómo se ve en una sola línea. Su alto es el de este nodo en
## HUD.tscn (offset_top y offset_bottom); CoopHud lo usa para que los bloques
## y los minimapas de las vistas de abajo empiecen debajo.

@export_group("Aspecto")
## Color de la banda.
@export var band_color: Color = Color(UiTheme.INK, 0.92)
## Tamaño de letra de nivel, reloj, etapa y bajas dentro de la franja, en
## píxeles del lienzo (16 = 18,9 px a 1512x982; la franja solo sale en co-op).
@export var label_font_size: int = 16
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
## Título y línea de abajo de la tarjeta de aviso que se muestra.
var _notice_title: String = ""
var _notice_subtitle: String = ""
## Alto de la franja según HUD.tscn.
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
	_center.resized.connect(_fit_notice)


## Muestra la franja y se lleva a ella las partes compartidas del HUD.
## `safe_margin` es la fracción de la ventana que queda libre en cada borde.
func open(safe_margin: float) -> void:
	if visible:
		return
	_adopt_row()
	_adopt_center()
	# La banda va de borde a borde; su contenido, dentro del margen seguro.
	_row.anchor_left = safe_margin
	_row.anchor_right = 1.0 - safe_margin
	_adopt_xp()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, enter_time) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


## Píxeles que la franja ocupa a cada lado de la costura.
func half_height() -> float:
	return _height * 0.5


## La tarjeta de aviso (StickerNotice) en co-op: una ficha al centro. Se
## queda hasta hide_notice(); un cartel que pasa por encima la tapa un momento.
func show_notice(title: String, subtitle: String) -> void:
	_notice_title = title
	_notice_subtitle = subtitle
	_notice.visible = true
	_fit_notice()
	_refresh_notice()


func hide_notice() -> void:
	_notice.visible = false


func _adopt_row() -> void:
	for label: Label in [level_label, kills_label, fps_badge]:
		label.add_theme_font_size_override("font_size", label_font_size)
	for child: Node in run_info.get_children():
		var label := child as Label
		if label != null:
			label.add_theme_font_size_override("font_size", label_font_size)
	level_label.reparent(_left, false)
	run_info.reparent(_left, false)
	weather_badge.hide_in_strip()
	boss_bar.reparent(_right, false)
	boss_bar.set_compact()
	_right.move_child(boss_bar, 0)
	# Las plumas de carga del jefe van al lado de su barra: debajo no hay lugar.
	var charge := boss_bar.charge_pips()
	charge.reparent(_right, false)
	_right.move_child(charge, 1)
	kills_label.reparent(_right, false)
	fps_badge.reparent(_right, false)
	for control: Control in [level_label, run_info, boss_bar, charge, kills_label, fps_badge]:
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	streak.reparent(_streak_slot, false)
	_fill(streak)
	streak.set_compact()


func _adopt_center() -> void:
	for message: Control in [announce, event_burst]:
		message.reparent(_center, false)
		_fill(message)
		message.visibility_changed.connect(_on_message_visibility.bind(message))
	# El cartel lleva su propia ficha: centrado y del ancho de su texto.
	announce.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	announce.grow_horizontal = Control.GROW_DIRECTION_BOTH
	announce.grow_vertical = Control.GROW_DIRECTION_BOTH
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


## Título y línea de abajo si caben en el centro; si no, solo el título, así
## la ficha nunca tapa el reloj ni las bajas.
func _fit_notice() -> void:
	if not _notice.visible:
		return
	_notice.text = _notice_title
	if _notice_subtitle.is_empty():
		return
	var full := notice_format % [_notice_title, _notice_subtitle]
	var width := _notice_width(full)
	if _center.size.x <= 0.0 or width <= _center.size.x:
		_notice.text = full


func _notice_width(text: String) -> float:
	var font := _notice.get_theme_font(&"font")
	var font_size := _notice.get_theme_font_size(&"font_size")
	var box := _notice.get_theme_stylebox(&"normal")
	var margins := box.get_minimum_size().x if box != null else 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + margins


static func _fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
