class_name HpGauge
extends ProgressBar
## Barra de vida de un jugador: la del HUD en solitario (HUD.tscn > HpBar) y la
## del bloque de cada jugador en co-op (PlayerPanel.tscn > HpBar). Se une a un
## Health con bind() y desde ahí se dibuja sola: texto, color según la vida
## (rampa de hp_low_color a hp_full_color), suavizado del valor y latido con
## vida baja. Las dos barras usan los valores de este script; el radio de las
## esquinas cambia por escena.

@export_group("Colores")
## Color de la barra desde hp_full_ratio hacia arriba.
@export var hp_full_color: Color = UiTheme.ACCENT_MINT
## Color de la barra casi en cero; entre ambos se mezclan.
@export var hp_low_color: Color = UiTheme.ACCENT_RED
## Fracción de vida (0-1) desde la que la barra usa hp_full_color.
@export var hp_full_ratio: float = 0.6
## Radio base de la barra (px): el relleno usa este valor - 1 y el fondo + 1.
@export var corner_radius: int = 8
@export_group("Texto")
## Texto sobre la barra: vida actual y máxima.
@export var value_format: String = "%d / %d"
## Label hijo donde se escribe ese texto.
@export var value_label: Label
## Muestra ese texto sobre la barra. En co-op va apagado: en un cuarto de
## pantalla, de lejos basta la barra.
@export var show_value: bool = true
@export_group("Latido de vida baja")
## Bajo esta fracción de vida (0-1) la barra late para empujar al jugador hacia
## los orbes de vida; al curarse por encima, se detiene.
@export var low_hp_pulse_ratio: float = 0.35
## Un latido completo (bajar y volver) dura el doble de estos segundos.
@export var low_hp_pulse_half_period: float = 0.45
## Opacidad más baja de la barra durante el latido (0-1).
@export var low_hp_pulse_alpha: float = 0.6
## Escala más alta de la barra durante el latido.
@export var low_hp_pulse_scale: Vector2 = Vector2(1.03, 1.08)
@export_group("Animación")
## Segundos que tarda la barra en llegar a su nuevo valor.
@export var tween_time: float = 0.15

var _health: Health = null
var _fill: StyleBoxFlat = null
## Últimos (actual, máximo) que dibujó refresh. NAN nunca es igual a nada,
## así que la primera llamada siempre dibuja.
var _drawn_current: float = NAN
var _drawn_max: float = NAN
var _value_tween: Tween = null
var _pulse_tween: Tween = null
var _pulsing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_percentage = false
	_fill = UiTheme.style_bar(self, hp_full_color, corner_radius)
	if value_label != null:
		value_label.add_theme_font_override("font", UiTheme.display_font())
		value_label.visible = show_value


## Une la barra a `health` y la dibuja con sus valores de ahora.
func bind(health: Health) -> void:
	_health = health
	# Conexiones a métodos de la barra: se cortan solas cuando se libera.
	health.hp_changed.connect(refresh)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	refresh(health.current_hp, health.max_hp)


## Color de una barra de vida según la vida: hp_low_color en 0, mezclado hasta
## hp_full_color en hp_full_ratio y por encima.
func color_for(current: float, max_hp: float) -> Color:
	var ratio := clampf(current / max_hp, 0.0, 1.0) if max_hp > 0.0 else 0.0
	return hp_low_color.lerp(hp_full_color, clampf(ratio / hp_full_ratio, 0.0, 1.0))


func refresh(current: float, max_hp: float) -> void:
	# Repetir los números ya dibujados, con la barra quieta en ellos (misma
	# escala, valor exacto y sin animación en curso), no hace nada: el texto,
	# el color y el latido dependen solo de estos dos números. El robo de vida
	# manda justo eso en cada golpe con la vida llena. Si falta cualquier
	# condición corre el camino normal, así una animación cortada se reinicia.
	if current == _drawn_current and max_hp == _drawn_max \
			and max_value == max_hp and value == current \
			and (_value_tween == null or not _value_tween.is_valid()):
		return
	_drawn_current = current
	_drawn_max = max_hp
	# Salta directo cuando cambia la escala (partida nueva o más vida máxima)
	# para no animar entre dos escalas distintas; si no, se suaviza.
	if not is_equal_approx(max_value, max_hp):
		max_value = max_hp
		value = current
	else:
		_tween_value(current)
	if value_label != null:
		# ceili, para que un último pedazo de vida se lea "1" y no un "0" adelantado.
		value_label.text = value_format % [ceili(current), roundi(max_hp)]
	UiTheme.recolor_fill(_fill, color_for(current, max_hp))
	var ratio := clampf(current / max_hp, 0.0, 1.0) if max_hp > 0.0 else 0.0
	_update_pulse(current > 0.0 and ratio < low_hp_pulse_ratio)


func _on_damaged(_amount: float, current: float) -> void:
	refresh(current, _health.max_hp)


func _on_died() -> void:
	refresh(0.0, _health.max_hp)


## Mata el suavizado anterior primero para que los golpes seguidos converjan
## en vez de apilarse.
func _tween_value(target: float) -> void:
	if _value_tween != null and _value_tween.is_valid():
		_value_tween.kill()
	_value_tween = create_tween()
	_value_tween.tween_property(self, "value", target, tween_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Inicia o detiene el latido de vida baja; idempotente por estado, así el
## daño seguido no reinicia el ciclo a mitad. Con vida cero (caído o muerto)
## también se detiene.
func _update_pulse(should_pulse: bool) -> void:
	if should_pulse == _pulsing:
		return
	_pulsing = should_pulse
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
		_pulse_tween = null
	pivot_offset = size * 0.5
	if not should_pulse:
		modulate.a = 1.0
		scale = Vector2.ONE
		return
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(self, "modulate:a", low_hp_pulse_alpha,
			low_hp_pulse_half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.parallel().tween_property(self, "scale", low_hp_pulse_scale,
			low_hp_pulse_half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.chain().tween_property(self, "modulate:a", 1.0,
			low_hp_pulse_half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.parallel().tween_property(self, "scale", Vector2.ONE,
			low_hp_pulse_half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
