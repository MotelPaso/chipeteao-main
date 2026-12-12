class_name QuestCard
extends PanelContainer
## Tarjeta sticker de una misión en el Registro de misiones (QuestCard.tscn):
## ficha con el icono propio de la misión, nombre, descripción corta, barra de
## progreso gruesa con el número adentro y la recompensa en esquirlas con su
## icono. Según su estado:
##   - en curso: nada más;
##   - lista para reclamar: borde verde que late suave y botón Reclamar;
##   - reclamada: atenuada, con un visto bueno en la ficha y RECLAMADA.
## Al reclamarla, el registro llama stamp(): cae el sello «¡COMPLETADA!».
## Quien la usa le pasa la fila del catálogo, el estado y el avance
## (show_quest) y escucha claim_pressed; el aspecto vive aquí y en la escena.

## El jugador apretó Reclamar en esta tarjeta.
signal claim_pressed(quest_id: String)

## Estados de una misión; se excluyen entre sí.
enum State {
	IN_PROGRESS, ## Falta avance.
	CLAIMABLE, ## Completa, con el premio sin cobrar.
	CLAIMED, ## Premio ya cobrado.
}

## Icono de la ficha de recompensa.
const SHARD_ICON: Texture2D = preload("res://assets/ui/icons/shard.svg")

@export_group("Tarjeta")
## Fondo de la tarjeta.
@export var body_color: Color = UiTheme.CARD_BG
## Fondo de la tarjeta de una misión lista para reclamar.
@export var claimable_body_color: Color = UiTheme.CARD_BG_HOVER
## Contorno de la tarjeta.
@export var border_color: Color = UiTheme.INK
## Grosor del contorno, en píxeles.
@export var border_width: int = 4
## Radio de las esquinas, en píxeles.
@export var corner_radius: int = UiTheme.RADIUS + 2
## Margen interno de la tarjeta, en píxeles (lados, arriba/abajo).
@export var padding: Vector2 = Vector2(16.0, 12.0)
## Sombra dura bajo la tarjeta (desplazamiento en píxeles).
@export var shadow_offset: Vector2 = Vector2(0.0, 5.0)
## Modulate de una tarjeta ya reclamada (atenuada).
@export var claimed_modulate: Color = Color(1.0, 1.0, 1.0, 0.55)

@export_group("Borde de lista para reclamar")
## Color del borde de una misión lista para reclamar, en reposo (verde:
## completada; el amarillo queda para el botón Reclamar).
@export var claimable_border_color: Color = UiTheme.ACCENT_MINT
## Color al que late el borde.
@export var claimable_border_peak: Color = Color("c4f7de")
## Grosor del borde, en píxeles.
@export var claimable_border_width: int = 5
## Segundos que tarda el borde en ir de un color al otro (ida o vuelta).
@export var pulse_half_period: float = 0.8

@export_group("Letras")
## Tamaño del nombre, en píxeles.
@export var name_font_size: int = 24
## Color del nombre.
@export var name_color: Color = UiTheme.PAPER
## Tamaño de la descripción, en píxeles.
@export var description_font_size: int = 19
## Color de la descripción.
@export var description_color: Color = UiTheme.TEXT_NORMAL
## Tamaño del número dentro de la barra, en píxeles.
@export var count_font_size: int = 19
## Tamaño del número de la recompensa, en píxeles.
@export var reward_font_size: int = 26
## Tamaño del texto del botón Reclamar, en píxeles.
@export var claim_font_size: int = 20
## Tamaño del rótulo RECLAMADA, en píxeles.
@export var claimed_font_size: int = 16
## Color del rótulo RECLAMADA.
@export var claimed_color: Color = UiTheme.TEXT_FAINT
## Espacio extra entre las letras del rótulo RECLAMADA, en píxeles.
@export var claimed_spacing: int = 1

@export_group("Fichas")
## Fondo de la ficha con el icono de la misión.
@export var type_chip_color: Color = UiTheme.PAPER
## Radio de las esquinas de las fichas (icono y recompensa), en píxeles.
@export var chip_radius: int = 14
## Aire entre el contorno de la ficha del icono y su dibujo, en píxeles.
@export var type_chip_padding: int = 8
## Fondo de la ficha de recompensa.
@export var reward_chip_color: Color = UiTheme.PAPER
## Margen interno de la ficha de recompensa, en píxeles (lados, arriba/abajo).
@export var reward_chip_padding: Vector2 = Vector2(12.0, 4.0)

@export_group("Barra de progreso")
## Relleno de la barra mientras la misión sigue en curso.
@export var progress_color: Color = UiTheme.SHARD_BLUE
## Relleno de la barra de una misión completa.
@export var complete_color: Color = UiTheme.ACCENT_MINT
## Radio de las esquinas de la barra, en píxeles.
@export var bar_radius: int = 9
## Margen entre el canal de la barra y su relleno, en píxeles.
@export var bar_inset: int = 4

@export_group("Sello")
## Fondo del sello «¡COMPLETADA!».
@export var stamp_color: Color = UiTheme.ACCENT_MINT
## Tamaño de letra del sello, en píxeles.
@export var stamp_font_size: int = 32
## Giro del sello, en grados.
@export var stamp_tilt: float = -7.0
## Margen interno del sello, en píxeles (lados, arriba/abajo).
@export var stamp_padding: Vector2 = Vector2(18.0, 4.0)
## Escala desde la que cae el sello (más grande = cae desde más cerca).
@export var stamp_start_scale: float = 1.7
## Duración de la caída del sello, en segundos.
@export var stamp_time: float = 0.16

@export_group("Animación")
## Escala desde la que entra la tarjeta al abrir el registro.
@export var entrance_start_scale: float = 0.96
## Duración de la entrada de la tarjeta, en segundos.
@export var entrance_time: float = 0.2
## Duración de la salida de la tarjeta reclamada, en segundos.
@export var leave_time: float = 0.16

@export_group("Textos")
## Avance dentro de la barra: actual y meta.
@export var count_format: String = "%d / %d"
## Recompensa en esquirlas, dentro de su ficha.
@export var reward_format: String = "+%d"
## Tooltip de la ficha de recompensa.
@export var reward_tip_format: String = UiTheme.SHARDS_GAIN
## Botón de una misión completa sin reclamar.
@export var claim_text: String = "Reclamar"
## Rótulo de una misión ya reclamada.
@export var claimed_text: String = "RECLAMADA"
## Sello que cae al reclamar.
@export var stamp_text: String = "¡COMPLETADA!"

var _quest_id: String = ""
var _state: State = State.IN_PROGRESS
var _pulse: Tween = null

@onready var _type_chip: PanelContainer = %TypeChip
@onready var _type_icon: TextureRect = %TypeIcon
@onready var _check: TextureRect = %Check
@onready var _name: Label = %Name
@onready var _description: Label = %Description
@onready var _bar: ProgressBar = %Bar
@onready var _count: Label = %Count
@onready var _reward_chip: PanelContainer = %RewardChip
@onready var _reward_icon: TextureRect = %RewardIcon
@onready var _reward: Label = %Reward
@onready var _claim: Button = %ClaimButton
@onready var _claimed_stamp: Label = %ClaimedStamp
@onready var _stamp: Label = %Stamp


func _ready() -> void:
	_type_chip.add_theme_stylebox_override("panel", _chip_style(type_chip_color,
			Vector2.ONE * type_chip_padding))
	_reward_chip.add_theme_stylebox_override("panel", _chip_style(reward_chip_color,
			reward_chip_padding))
	_reward_icon.texture = SHARD_ICON
	_style_label(_name, UiTheme.display_font(), name_font_size, name_color)
	_style_label(_description, UiTheme.text_font(), description_font_size, description_color)
	_style_label(_count, UiTheme.display_font(), count_font_size, UiTheme.PAPER)
	_count.add_theme_color_override("font_outline_color", UiTheme.INK)
	_count.add_theme_constant_override("outline_size", 6)
	_style_label(_reward, UiTheme.display_font(), reward_font_size, UiTheme.INK)
	_style_label(_claimed_stamp, UiTheme.spaced_font(claimed_spacing), claimed_font_size,
			claimed_color)
	_claimed_stamp.text = claimed_text
	_claim.text = claim_text
	UiRoles.primary(_claim)
	_claim.add_theme_font_size_override("font_size", claim_font_size)
	_claim.pressed.connect(_on_claim_pressed)
	_style_stamp()
	# La tarjeta escala desde su centro y el sello desde el suyo; los tamaños
	# los decide el layout.
	resized.connect(_center_pivot)
	_stamp.resized.connect(_center_pivot)
	_center_pivot()


## Pinta la tarjeta para `quest` (fila de QuestCatalog) en `state`, con
## `current` como valor de su contador. Llamar después de agregarla al árbol.
func show_quest(quest: Dictionary, state: State, current: int) -> void:
	_quest_id = String(quest.id)
	_state = state
	var target := int(quest.target)
	var complete := state != State.IN_PROGRESS
	var done := target if complete else mini(current, target)
	_apply_body(state)
	modulate = claimed_modulate if state == State.CLAIMED else Color.WHITE
	_type_icon.texture = QuestTypes.quest_texture(quest)
	_check.visible = state == State.CLAIMED
	_name.text = String(quest.display_name)
	_description.text = String(quest.description)
	# La barra se acota a la meta: pasarse se lee llena.
	_bar.max_value = float(target)
	_bar.value = float(done)
	UiTheme.style_bar(_bar, complete_color if complete else progress_color,
			bar_radius, bar_inset)
	_count.text = count_format % [done, target]
	_reward.text = reward_format % int(quest.reward)
	_reward_chip.tooltip_text = reward_tip_format % int(quest.reward)
	_claim.visible = state == State.CLAIMABLE
	# Sin foco mientras está oculto: MetaScreen recorre con el control todo
	# botón enfocable de la lista.
	_claim.focus_mode = Control.FOCUS_ALL if state == State.CLAIMABLE \
			else Control.FOCUS_NONE
	_claimed_stamp.visible = state == State.CLAIMED


## Id de la misión que muestra.
func quest_id() -> String:
	return _quest_id


## Estado con el que se pintó por última vez.
func state() -> State:
	return _state


## Centro del icono de la recompensa, en coordenadas de pantalla: de ahí
## salen las esquirlas que vuelan al contador.
func reward_center() -> Vector2:
	return _reward_icon.get_global_rect().get_center()


## Cae el sello «¡COMPLETADA!» sobre la tarjeta. El registro ignora otro
## Reclamar mientras dura la animación.
func stamp() -> void:
	_stop_pulse()
	_stamp.visible = true
	_stamp.scale = Vector2.ONE * stamp_start_scale
	_stamp.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_stamp, "scale", Vector2.ONE, stamp_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_stamp, "modulate:a", 1.0, stamp_time * 0.5) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## La tarjeta reclamada se va: se desvanece y se encoge apenas.
func leave() -> void:
	var tween := create_tween().set_parallel()
	tween.set_ignore_time_scale(true)
	tween.tween_property(self, "modulate:a", 0.0, leave_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE * 0.97, leave_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Entrada al abrir el registro: aparece y crece un poco, tras `delay`
## segundos. Termina en el modulate de su estado (una reclamada queda atenuada).
func play_entrance(delay: float) -> void:
	var rest := modulate
	modulate = Color(rest, 0.0)
	scale = Vector2.ONE * entrance_start_scale
	var tween := create_tween().set_parallel()
	tween.set_ignore_time_scale(true)
	tween.tween_property(self, "modulate", rest, entrance_time).set_delay(delay) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, entrance_time).set_delay(delay) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


func _apply_body(state_value: State) -> void:
	var claimable := state_value == State.CLAIMABLE
	var body := UiTheme.flat(claimable_body_color if claimable else body_color,
			corner_radius)
	body.border_color = claimable_border_color if claimable else border_color
	body.set_border_width_all(claimable_border_width if claimable else border_width)
	body.content_margin_left = padding.x
	body.content_margin_right = padding.x
	body.content_margin_top = padding.y
	body.content_margin_bottom = padding.y
	UiTheme.add_hard_shadow(body, shadow_offset)
	add_theme_stylebox_override("panel", body)
	_stop_pulse()
	if claimable:
		# Latido suave del borde: solo el color, sin mover la tarjeta.
		_pulse = create_tween().set_loops()
		_pulse.set_ignore_time_scale(true)
		_pulse.tween_property(body, "border_color", claimable_border_peak,
				pulse_half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulse.tween_property(body, "border_color", claimable_border_color,
				pulse_half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_pulse() -> void:
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_pulse = null


func _style_stamp() -> void:
	var box := UiTheme.flat(stamp_color, UiTheme.RADIUS_SMALL)
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.content_margin_left = stamp_padding.x
	box.content_margin_right = stamp_padding.x
	box.content_margin_top = stamp_padding.y
	box.content_margin_bottom = stamp_padding.y
	UiTheme.add_hard_shadow(box, shadow_offset)
	_stamp.add_theme_stylebox_override("normal", box)
	_style_label(_stamp, UiTheme.display_font(1), stamp_font_size, UiTheme.INK)
	_stamp.text = stamp_text
	_stamp.rotation_degrees = stamp_tilt


func _style_label(label: Label, font: Font, font_size: int, color: Color) -> void:
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)


func _center_pivot() -> void:
	pivot_offset = size * 0.5
	_stamp.pivot_offset = _stamp.size * 0.5


func _chip_style(color: Color, margin: Vector2) -> StyleBoxFlat:
	var box := UiTheme.flat(color, chip_radius)
	box.border_color = border_color
	box.set_border_width_all(border_width - 1)
	box.content_margin_left = margin.x
	box.content_margin_right = margin.x
	box.content_margin_top = margin.y
	box.content_margin_bottom = margin.y
	return box


func _on_claim_pressed() -> void:
	claim_pressed.emit(_quest_id)
