class_name ConfirmLeave
extends PanelContainer
## «¿Salir de la incursión?» (PauseMenu.tscn > Root/Center/Row/ConfirmLeave): el
## paso de confirmación de Extraerse y de Salir al menú. Seguir jugando tiene el
## foco al abrir; Volver del mando (B / Círculo) y Esc también cancelan y
## devuelven a la pausa. El botón de salir es rojo: abandona la partida.
## El menú de pausa decide qué hace cada acción; aquí solo se pregunta.

## El jugador confirmó: `action` es Action.EXTRACT o Action.QUIT.
signal confirmed(action: Action)
## El jugador se arrepintió (botón, B / Círculo o Esc).
signal cancelled

enum Action { EXTRACT, QUIT }

@export_group("Textos")
## Título del cuadro (igual para las dos acciones).
@export var title_text: String = "¿Salir de la incursión?"
## Explicación y botón rojo al venir de «Extraerse».
@export var extract_body_text: String = "Terminas la incursión y te llevas lo que ganaste."
@export var extract_button_text: String = "Extraerse"
## Explicación y botón rojo al venir de «Salir al menú».
@export var quit_body_text: String = "Vuelves al selector. Lo de esta incursión no se guarda."
@export var quit_button_text: String = "Salir"
## Indicaciones de botón bajo los botones.
@export var accept_hint_text: String = "Elegir"
@export var cancel_hint_text: String = "Seguir jugando"

@export_group("Panel")
## Margen interior del cuadro, en píxeles (horizontal, vertical).
@export var panel_margin: Vector2 = Vector2(40.0, 26.0)

var _action: Action = Action.QUIT
var _tween: Tween = null

@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _stay_button: Button = %StayButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	add_theme_stylebox_override("panel",
			UiTheme.panel(UiTheme.PANEL_BG, UiTheme.BORDER_DIM, panel_margin.x, panel_margin.y))
	_title.text = title_text
	UiRoles.style_title(_title)
	UiRoles.primary(_stay_button)
	UiRoles.danger(_leave_button)
	_stay_button.pressed.connect(cancel)
	_leave_button.pressed.connect(func() -> void: confirmed.emit(_action))
	_stay_button.get_parent().get_parent().add_child(InputHints.build([
			["ui_accept", accept_hint_text], ["ui_cancel", cancel_hint_text]]))


## Abre el cuadro para `action`, con el foco en Seguir jugando.
func ask(action: Action) -> void:
	_action = action
	var extract := action == Action.EXTRACT
	_body.text = extract_body_text if extract else quit_body_text
	_leave_button.text = extract_button_text if extract else quit_button_text
	_kill_tween()
	visible = true
	_stay_button.grab_focus()
	_tween = UiRoles.modal_in(null, self)


## Cierra con la salida corta y avisa a la pausa.
func cancel() -> void:
	if not visible:
		return
	_kill_tween()
	_tween = UiRoles.modal_out(null, self, _hide)
	cancelled.emit()


## Cierre inmediato (la partida se va o la pausa se cerró de golpe).
func close_now() -> void:
	_kill_tween()
	_hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		cancel()


func _hide() -> void:
	visible = false
	scale = Vector2.ONE
	modulate.a = 1.0


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
