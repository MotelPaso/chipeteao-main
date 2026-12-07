class_name PlayerPanel
extends Control
## HUD de UN jugador (PlayerPanel.tscn), del tamaño de la parte útil de su
## vista: dentro del margen seguro de TV y sin la franja de la partida.
## CoopHud crea uno por jugador, también en solitario, y lo une con setup();
## desde ahí el bloque se dibuja solo. Arriba a la izquierda de la vista, igual
## en todas: etiqueta J1-J4 con el color del jugador en el mapa (solo en
## co-op), vida, puntos, armas y tomos, el contador de objetos (oculto en 0; la
## lista completa está en su mapa de Tab) y los power-ups. Abajo al centro, su
## tarjeta de botín. En co-op, en el centro, el aviso de caído mientras su
## vida está en cero.

@export_group("Textos")
## Etiqueta del jugador; %d es su número (1-4).
@export var tag_format: String = UiTheme.PLAYER_TAG
## Etiqueta mientras está caído (vida en 0).
@export var knocked_out_format: String = "J%d K.O."
## Puntos del jugador.
@export var points_format: String = UiTheme.POINTS_AMOUNT
## Contador de objetos de la bolsa (todas las copias).
@export var items_format: String = "Objetos %d"
@export_group("Etiqueta")
## Tinte de la etiqueta mientras está caído.
@export var knocked_out_tint: Color = Color(1.0, 0.45, 0.4)
@export_group("Aviso de caído")
## Título del aviso.
@export var down_title: String = "CAÍDO"
## Línea bajo el título.
@export var down_hint: String = "Espera a un compañero"
## Fondo del aviso. El texto es tinta: sobre este rojo se lee a más de 4.5:1.
@export var down_color: Color = UiTheme.ACCENT_RED
## Color del título y de la línea.
@export var down_text_color: Color = UiTheme.INK
## Grosor del contorno de tinta, en píxeles.
@export var down_border_width: int = 4
## Sombra dura del aviso (desplazamiento en píxeles).
@export var down_shadow_offset: Vector2 = Vector2(0.0, 6.0)
## Márgenes internos del aviso (horizontal, vertical), en píxeles.
@export var down_padding: Vector2 = Vector2(28.0, 10.0)
@export_group("Animación")
## Segundos de la entrada del bloque al empezar la partida.
@export var enter_time: float = 0.22
## Píxeles que sube el bloque al entrar.
@export var enter_rise: float = 8.0
## Escala máxima del golpe de los puntos al cambiar.
@export var points_pop_scale: float = 1.15
## Duración de ese golpe, en segundos.
@export var points_pop_time: float = 0.18
## Escala desde la que entra el aviso de caído (nunca 0: nada aparece de la nada).
@export var down_pop_from: float = 0.9
## Segundos de la entrada del aviso de caído.
@export var down_enter_time: float = 0.2
## Segundos de la salida del aviso de caído (al revivir).
@export var down_exit_time: float = 0.15

var _slot: int = 0
## En solitario no hay etiqueta J1 ni aviso de caído (nadie viene a revivir).
var _solo: bool = false
var _bag: ItemBag = null
var _down: bool = false
var _down_tween: Tween = null

@onready var _block: Control = %Block
@onready var _tag: Label = %Tag
@onready var _hp_bar: HpGauge = %HpBar
@onready var _points: Label = %Points
@onready var _build_strip: LoadoutStrip = %BuildStrip
@onready var _items: Label = %Items
@onready var _powerups: PowerUpRow = %PowerUpRow
@onready var _loot_toast: LootToast = %LootToast
@onready var _down_banner: PanelContainer = %DownBanner
@onready var _down_title: Label = %DownTitle
@onready var _down_hint: Label = %DownHint


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label: Label in [_points, _items]:
		UiTheme.style_badge(label, label.get_theme_color(&"font_color"))
	_style_down_banner()
	_down_banner.visible = false


## Une el bloque al jugador en `slot` y lo ancla a `area` (anclas 0-1: su
## vista ya recortada por el margen seguro). `strip_insets` son los píxeles
## que la franja de la partida ocupa arriba (x) y abajo (y) de esa área.
## `solo` quita la etiqueta y el aviso de caído. `delay` escalona la entrada
## entre jugadores.
func setup(slot: int, body: Node, health: Health, area: Rect2,
		strip_insets: Vector2, solo: bool, delay: float = 0.0) -> void:
	_slot = slot
	_solo = solo
	anchor_left = area.position.x
	anchor_top = area.position.y
	anchor_right = area.end.x
	anchor_bottom = area.end.y
	offset_left = 0.0
	offset_top = strip_insets.x
	offset_right = 0.0
	offset_bottom = -strip_insets.y
	UiTheme.style_badge(_tag, UiTheme.INK, MapDraw.player_color(slot))
	_tag.text = tag_format % (slot + 1)
	_tag.visible = not solo
	_hp_bar.bind(health)
	# Un golpe llega por damaged, una cura o el rescate por hp_changed.
	health.hp_changed.connect(_on_hp_changed)
	health.damaged.connect(_on_damaged)
	health.died.connect(_set_down.bind(true))
	_set_down(health.current_hp <= 0.0)
	if body.has_signal("points_changed"):
		_points.text = points_format % int(body.get("points"))
		body.connect("points_changed", _on_points_changed)
	else:
		# Cuerpos sin billetera (p. ej. un sustituto en una escena de prueba).
		_points.visible = false
	_build_strip.set_player(body)
	_powerups.set_player(body)
	_bag = ItemBag.find_in(body)
	if _bag != null:
		_bag.items_changed.connect(_on_items_changed)
	_refresh_items()
	_play_entrance(delay)


## Tarjeta de botín de este jugador, en su vista.
func show_loot(title: String, description: String, color: Color) -> void:
	_loot_toast.show_loot(title, description, color, _slot)


## Color de la barra de vida para esa vida (la rampa de su HpGauge).
func hp_color(current: float, max_hp: float) -> Color:
	return _hp_bar.color_for(current, max_hp)


## Las fichas que la prueba del HUD llena con su caso extremo.
func build_strip() -> LoadoutStrip:
	return _build_strip


func powerup_row() -> PowerUpRow:
	return _powerups


func _on_hp_changed(current: float, _max_hp: float) -> void:
	_set_down(current <= 0.0)


func _on_damaged(_amount: float, current: float) -> void:
	_set_down(current <= 0.0)


func _set_down(down: bool) -> void:
	if _solo:
		return
	_tag.text = (knocked_out_format if down else tag_format) % (_slot + 1)
	_tag.modulate = knocked_out_tint if down else Color.WHITE
	if down != _down:
		_down = down
		_show_down_banner(down)


func _on_points_changed(total: int) -> void:
	_points.text = points_format % total
	UiTheme.pop(_points, points_pop_scale, points_pop_time)


func _on_items_changed(_item_id: String, _count: int) -> void:
	_refresh_items()


func _refresh_items() -> void:
	var total := 0
	if _bag != null and is_instance_valid(_bag):
		for item_id: String in _bag.carried_ids():
			total += _bag.count(item_id)
	_items.text = items_format % total
	_items.visible = total > 0


## El bloque sube y aparece una vez, al empezar la partida.
func _play_entrance(delay: float) -> void:
	var rest := _block.position.y
	_block.modulate.a = 0.0
	_block.position.y = rest + enter_rise
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_block, "modulate:a", 1.0, enter_time).set_delay(delay) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tween.tween_property(_block, "position:y", rest, enter_time).set_delay(delay) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


## Entra con un golpe corto desde down_pop_from y sale con un desvanecido;
## un cambio a mitad parte desde donde quedó la animación anterior.
func _show_down_banner(down: bool) -> void:
	if _down_tween != null and _down_tween.is_valid():
		_down_tween.kill()
	_down_banner.pivot_offset = _down_banner.size * 0.5
	_down_tween = create_tween().set_parallel(true)
	if down:
		if not _down_banner.visible:
			_down_banner.modulate.a = 0.0
			_down_banner.scale = Vector2.ONE * down_pop_from
		_down_banner.visible = true
		_down_tween.tween_property(_down_banner, "modulate:a", 1.0, down_enter_time) \
				.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_down_tween.tween_property(_down_banner, "scale", Vector2.ONE, down_enter_time) \
				.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		return
	_down_tween.tween_property(_down_banner, "modulate:a", 0.0, down_exit_time) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_down_tween.chain().tween_callback(_down_banner.hide)


func _style_down_banner() -> void:
	var style := UiTheme.flat(down_color, UiTheme.RADIUS)
	style.border_color = UiTheme.INK
	style.set_border_width_all(down_border_width)
	style.content_margin_left = down_padding.x
	style.content_margin_right = down_padding.x
	style.content_margin_top = down_padding.y
	style.content_margin_bottom = down_padding.y
	UiTheme.add_hard_shadow(style, down_shadow_offset)
	_down_banner.add_theme_stylebox_override("panel", style)
	_down_title.text = down_title
	_down_title.add_theme_font_override("font", UiTheme.display_font())
	_down_title.add_theme_color_override("font_color", down_text_color)
	_down_hint.text = down_hint
	_down_hint.add_theme_color_override("font_color", down_text_color)
