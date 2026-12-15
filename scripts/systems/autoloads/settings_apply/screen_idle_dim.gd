class_name ScreenIdleDim
extends CanvasLayer
## Con «Cuidado OLED» en Ajustes, cubre toda la pantalla con un velo oscuro
## tras un rato sin que nadie toque nada: un menú, la pausa o una partida
## olvidada no dejan una imagen quieta a todo brillo en una pantalla OLED.
## Cualquier toque lo quita, y ese toque igual llega al juego. Es el nodo
## IdleDim del nodo Display de Settings (DisplayOptions.tscn): dibuja sobre
## todo, incluso sobre el fundido de ScreenFade (capa 110 en la escena), y
## nunca recibe el mouse. El velo se crea aquí, con dim_color.

@export_group("Atenuado")
## Segundos sin tocar nada antes de oscurecer la pantalla.
@export var idle_seconds: float = 90.0
## Color del velo; su alfa es cuánto oscurece (1 = negro total).
@export var dim_color: Color = Color(0.0, 0.0, 0.0, 0.85)
## Segundos que tarda en oscurecer.
@export var fade_in_seconds: float = 3.0
## Segundos que tarda en volver al tocar algo.
@export var wake_seconds: float = 0.12

var _dimmed := false
var _tween: Tween = null
var _shade: ColorRect


func _ready() -> void:
	_shade = ColorRect.new()
	_shade.color = dim_color
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.modulate.a = 0.0
	_shade.visible = false
	add_child(_shade)


func _process(_delta: float) -> void:
	# Una tecla o un botón sostenido no manda eventos nuevos: también cuenta.
	if Input.is_anything_pressed():
		DisplayOptions.note_input()
	var want := SaveData.oled_care and DisplayOptions.idle_seconds() >= idle_seconds
	if want != _dimmed:
		_set_dimmed(want)


## True mientras el velo cubre la pantalla (para las pruebas).
func is_dimmed() -> bool:
	return _dimmed


func _set_dimmed(on: bool) -> void:
	_dimmed = on
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_shade.visible = true
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.tween_property(_shade, "modulate:a", 1.0 if on else 0.0,
			fade_in_seconds if on else wake_seconds)
	if not on:
		_tween.tween_callback(_shade.hide)
	# Una línea por cambio (convención de RunManager).
	print("Display: idle dim=%s" % on)
