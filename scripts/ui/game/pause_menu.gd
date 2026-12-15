extends CanvasLayer
## Menú de pausa con Esc (capa 30, procesa siempre), instanciado en
## RunSystems.tscn: pausa el árbol, libera el mouse y ofrece Continuar, Ajustes
## (el SettingsPanel compartido reemplaza a los botones), Extraerse y Salir al
## menú; estos dos pasan antes por el cuadro «¿Salir de la incursión?» (hijo
## ConfirmLeave). Esc lo vuelve a cerrar y recaptura el mouse. Al cerrar, el
## panel sale con un ease-out corto (UiRoles.modal_out).
##
## Dueño de la pausa: este menú solo quita una pausa que puso ÉL, y
## `_pause_owned` es lo que lo garantiza. Esc también se ignora mientras algún
## miembro de "ui_blocking" responde is_blocking() (el selector de cartas,
## incluida su ventana previa, y la pantalla de fin), así que nunca les roba ni
## les suelta la pausa. Un miembro del grupo sin is_blocking() cuenta como
## bloqueante: si alguien olvida el contrato, falla del lado SEGURO.

@export_group("Panel")
## Margen interior del panel, en píxeles (horizontal, vertical).
@export var panel_margin: Vector2 = Vector2(40.0, 26.0)

@export_group("Entrada")
## Segundos que tarda en subir el fondo oscuro al abrir.
@export var dim_fade_time: float = 0.15
## Segundos que tarda el panel en aparecer al abrir.
@export var panel_fade_time: float = 0.14
## Escala desde la que crece el panel al abrir.
@export var panel_start_scale: float = 0.94
## Segundos que tarda el panel en llegar a su tamaño, con un rebote al final.
@export var panel_grow_time: float = 0.2

@export_group("Textos")
## Indicación del botón de aceptar bajo los botones.
@export var accept_hint_text: String = "Elegir"
## Indicación del botón de volver bajo los botones.
@export var cancel_hint_text: String = "Continuar"

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _menu_panel: PanelContainer = %MenuPanel
@onready var _title_label: Label = %TitleLabel
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _extract_button: Button = %ExtractButton
@onready var _quit_button: Button = %QuitButton
@onready var _settings_panel: SettingsPanel = %SettingsPanel
@onready var _confirm: ConfirmLeave = %ConfirmLeave
@onready var _controls: ControlsCard = %ControlsCard

var _open_tween: Tween = null
var _close_tween: Tween = null
## true solo entre el _open() que pausó el árbol y su _close().
var _pause_owned: bool = false


func _ready() -> void:
	visible = false
	# Este menú es dueño de la pausa mientras está arriba, y las demás capas que
	# bloquean deciden si sueltan una pausa preguntándole a este grupo: fuera de
	# él, una tienda abierta sobre el menú devolvería el mundo al cerrarse.
	add_to_group(BlockingUi.GROUP)
	# MusicDirector baja la música mientras este menú está visible.
	add_to_group(MusicDirector.PAUSE_MENU_GROUP)
	_apply_styles()
	_resume_button.pressed.connect(_close)
	_settings_button.pressed.connect(_on_settings_pressed)
	_extract_button.pressed.connect(_on_extract_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_settings_panel.closed.connect(_on_settings_closed)
	_confirm.confirmed.connect(_on_leave_confirmed)
	_confirm.cancelled.connect(_on_leave_cancelled)
	# Indicaciones de botón bajo los botones; siguen al último dispositivo usado.
	_resume_button.get_parent().add_child(InputHints.build([
			["ui_accept", accept_hint_text], ["ui_cancel", cancel_hint_text]]))


## pause_game (Esc / Start) abre y cierra el menú. ui_cancel (B en un control)
## solo lo CIERRA: B es "volver" en todo el juego, pero no lo abre porque en la
## partida B queda libre para jugar.
func _unhandled_input(event: InputEvent) -> void:
	var toggle := event.is_action_pressed("pause_game")
	var back := visible and event.is_action_pressed("ui_cancel")
	if not toggle and not back:
		return
	if _settings_panel.visible or _confirm.visible:
		return  # el panel y el cuadro manejan Esc / B por su cuenta y vuelven aquí
	if visible and not _is_closing():
		_close()
		get_viewport().set_input_as_handled()
		return
	if not RunState.run_active or BlockingUi.any_open(get_tree()):
		return
	_open()
	get_viewport().set_input_as_handled()


## Contrato "ui_blocking" (BlockingUi): true mientras este menú es dueño de la
## pausa. La comprobación de Esc (BlockingUi.any_open) no se salta a este menú,
## así que esto debe contestar con la verdad, y lo hace: con el menú visible, Esc
## lo cierra antes de llegar a esa comprobación.
func is_blocking() -> bool:
	return visible and not _is_closing()


func _open() -> void:
	if get_tree().paused:
		return  # otro ya es dueño de la pausa; nunca se la roba
	get_tree().paused = true
	_pause_owned = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_kill_close_tween()
	_confirm.close_now()
	_menu_panel.visible = true
	_controls.show_party()
	_root.visible = true
	visible = true
	_resume_button.grab_focus()
	# Entrada: el fondo oscuro sube y el panel crece. Se puede interrumpir:
	# presionar Esc muchas veces mata el tween y _close deja el estado final.
	_kill_open_tween()
	_dim.modulate.a = 0.0
	_menu_panel.pivot_offset = _menu_panel.size * 0.5
	_menu_panel.scale = Vector2.ONE * panel_start_scale
	_menu_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel()
	_open_tween.set_ignore_time_scale(true)
	_open_tween.tween_property(_dim, "modulate:a", 1.0, dim_fade_time)
	_open_tween.tween_property(_menu_panel, "modulate:a", 1.0, panel_fade_time)
	_open_tween.tween_property(_menu_panel, "scale", Vector2.ONE, panel_grow_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Suelta la pausa en el acto y deja que el panel salga con su ease-out; al
## terminar, _hide_now oculta la capa.
func _close() -> void:
	_kill_open_tween()
	_kill_close_tween()
	_close_tween = UiRoles.modal_out(_dim, _menu_panel, _hide_now)
	if not _pause_owned:
		return  # la pausa (y el mouse) son de quien los tomó
	_pause_owned = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _hide_now() -> void:
	visible = false
	_kill_close_tween()
	_dim.modulate.a = 1.0
	_menu_panel.scale = Vector2.ONE
	_menu_panel.modulate.a = 1.0


## true mientras el panel sale: para la pausa ya está cerrado.
func _is_closing() -> bool:
	return _close_tween != null and _close_tween.is_valid()


func _kill_close_tween() -> void:
	if _close_tween != null and _close_tween.is_valid():
		_close_tween.kill()


func _kill_open_tween() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()


func _on_settings_pressed() -> void:
	_root.visible = false
	_settings_panel.open()


func _on_settings_closed() -> void:
	# También se dispara si el panel se cierra al desmontar la escena: solo se
	# devuelven los botones si el menú sigue arriba.
	if visible:
		_root.visible = true
		_resume_button.grab_focus()


func _on_extract_pressed() -> void:
	_ask(ConfirmLeave.Action.EXTRACT)


func _on_quit_pressed() -> void:
	_ask(ConfirmLeave.Action.QUIT)


## Cambia los botones por el cuadro de confirmación (el velo se queda).
func _ask(action: ConfirmLeave.Action) -> void:
	_menu_panel.visible = false
	_confirm.ask(action)


func _on_leave_cancelled() -> void:
	_menu_panel.visible = true
	_resume_button.grab_focus()


func _on_leave_confirmed(action: ConfirmLeave.Action) -> void:
	_confirm.close_now()
	_menu_panel.visible = true
	if action == ConfirmLeave.Action.EXTRACT:
		_extract()
	else:
		_quit()


## Extraerse: la partida no tiene reloj, así que irse es decisión del jugador. A
## diferencia de Salir, esto TERMINA la partida como corresponde: RunManager la
## califica (victoria si pasó la meta de supervivencia), la suma al guardado
## meta y abre la pantalla de fin, que desde ahí es dueña de la pausa.
func _extract() -> void:
	var manager := get_tree().get_first_node_in_group("run_manager")
	if manager == null:
		return
	visible = false
	_kill_open_tween()
	_pause_owned = false  # RunManager vuelve a pausar para la pantalla de fin
	get_tree().paused = false
	manager.extract_run()


## Abandona la partida: nada se suma al guardado meta (a propósito: los
## contadores que RunState.reset() descarta nunca llegan al registro). Ocultar el
## menú primero cierra la ventana en la que un Esc durante el fundido llamaría a
## _close() y le daría a la partida abandonada un frame vivo y sin pausa.
func _quit() -> void:
	if not ScreenFade.leave_run(ScenePaths.CHARACTER_SELECT):
		return  # ya hay un corte en curso; no se tocó nada
	visible = false
	_kill_open_tween()
	_pause_owned = false


## Roles de UiRoles: panel de modal, título de pantalla, Continuar como
## principal y lo demás como secundario.
func _apply_styles() -> void:
	_menu_panel.add_theme_stylebox_override("panel",
			UiTheme.panel(UiTheme.PANEL_BG, UiTheme.BORDER_DIM, panel_margin.x, panel_margin.y))
	UiRoles.style_title(_title_label)
	UiRoles.primary(_resume_button)
	for button: Button in [_settings_button, _extract_button, _quit_button]:
		UiRoles.secondary(button)
