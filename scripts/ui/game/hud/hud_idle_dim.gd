class_name HudIdleDim
extends CanvasModulate
## Con «Cuidado OLED» en Ajustes, baja el brillo de todo el HUD tras un rato
## sin que nadie toque nada, para que barras, textos y minimapas quietos no
## marquen una pantalla OLED; cualquier toque lo devuelve en el acto. Es un
## CanvasModulate dentro de la capa del HUD (nodo IdleDim de HUD.tscn), así que
## solo tiñe el HUD: el mundo 3D sigue igual. No mueve la capa, porque su
## `offset` es del terremoto. El velo de toda la pantalla, más tarde, es
## ScreenIdleDim.

@export_group("Atenuado")
## Segundos sin tocar nada antes de bajar el brillo del HUD.
@export var idle_seconds: float = 20.0
## Brillo del HUD atenuado (1 = normal, 0 = negro).
@export_range(0.0, 1.0, 0.05) var idle_brightness: float = 0.4
## Segundos que tarda en atenuarse.
@export var fade_in_seconds: float = 2.0
## Segundos que tarda en volver al tocar algo.
@export var wake_seconds: float = 0.15

var _dimmed := false
var _tween: Tween = null


func _process(_delta: float) -> void:
	var want := SaveData.oled_care and DisplayOptions.idle_seconds() >= idle_seconds
	if want != _dimmed:
		_set_dimmed(want)


func _set_dimmed(on: bool) -> void:
	_dimmed = on
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var target := Color(idle_brightness, idle_brightness, idle_brightness) if on else Color.WHITE
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.tween_property(self, "color", target, fade_in_seconds if on else wake_seconds)
