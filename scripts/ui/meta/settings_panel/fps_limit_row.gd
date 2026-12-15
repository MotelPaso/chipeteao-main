class_name FpsLimitRow
extends HBoxContainer
## Fila «Límite de FPS» de Ajustes (nodo FpsLimitRow de SettingsPanel.tscn):
## un botón por opción, en un ButtonGroup, con el estilo de opción elegida de
## UiTheme como Calidad y Reescalado. Solo muestra y avisa: quien guarda y
## aplica es SettingsPanel (por Settings.set_max_fps).

## Se eligió otro límite (en FPS; 0 = sin límite).
signal chosen(fps: int)

@export_group("Opciones")
## Opciones del límite, en FPS y en este orden; 0 = sin límite. El valor de
## una partida nueva es SaveData.DEFAULT_MAX_FPS.
@export var options: Array[int] = [30, 60, 120, 144, 240, 0]
## Texto del botón sin tope (la opción 0).
@export var unlimited_text: String = "Sin límite"

@export_group("Botones")
## Tamaño mínimo de cada botón, en píxeles.
@export var button_min_size: Vector2 = Vector2(48.0, 34.0)
## Tamaño de letra de los botones, en píxeles.
@export var button_font_size: int = 15

## Los botones en el orden de `options`.
var buttons: Array[Button] = []

@onready var _box: HBoxContainer = %FpsLimitButtons


func _ready() -> void:
	var group := ButtonGroup.new()
	for fps: int in options:
		var button := Button.new()
		button.name = "Fps%d" % fps if fps > 0 else "FpsUnlimited"
		button.text = str(fps) if fps > 0 else unlimited_text
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = button_min_size
		button.add_theme_font_size_override("font_size", button_font_size)
		UiTheme.style_choice(button)
		button.toggled.connect(_on_toggled.bind(fps))
		_box.add_child(button)
		buttons.append(button)


## Enciende el botón de `fps` sin avisar; si no es una opción, ninguno.
func show_value(fps: int) -> void:
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(options[i] == fps)


## Un ButtonGroup también APAGA la opción anterior; solo el que se encendió
## trae una decisión.
func _on_toggled(on: bool, fps: int) -> void:
	if on:
		chosen.emit(fps)
