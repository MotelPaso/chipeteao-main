class_name MythosJourneyOverlay
extends CanvasLayer
## La PANTALLA del viaje de Mythos (nodo Overlay de MythosJourney.tscn): el
## fuego que tapa la pantalla entera al final del acto del bosque y se abre
## al empezar el acto de la plaza. El cartel con su nombre lo dibuja la
## cinemática de la llegada (MythosCinematicOverlay).
## Capa 9 (UiLayers), la de los carteles de jefe.

@export_group("Fuego que tapa")
## Color del fuego que tapa la pantalla.
@export var cover_color: Color = Color(1.0, 0.42, 0.08)
## Segundos que tarda en abrirse cuando empieza la plaza.
@export var clear_seconds: float = 0.7

## Cuánto tapa ahora (0-1) y si se está abriendo.
var _amount: float = 0.0
var _clearing: bool = false

@onready var _cover: ColorRect = $Cover


func _ready() -> void:
	_cover.color = Color(cover_color, 0.0)
	visible = false


## Tapa la pantalla en la fracción `amount` (0-1).
func cover(amount: float) -> void:
	_clearing = false
	_set_amount(amount)


## True mientras el fuego tapa la pantalla entera.
func is_covered() -> bool:
	return _amount >= 1.0


## El fuego empieza a abrirse (lo sigue tick).
func begin_clear() -> void:
	_clearing = true


## Un frame del viaje: si se está abriendo, se abre un poco más.
func tick(delta: float) -> void:
	if _clearing:
		_set_amount(_amount - delta / maxf(clear_seconds, 0.01))
		if _amount <= 0.0:
			_clearing = false


## Saca todo de la pantalla, ya. Se puede llamar siempre.
func clear() -> void:
	_clearing = false
	_set_amount(0.0)


func _set_amount(amount: float) -> void:
	_amount = clampf(amount, 0.0, 1.0)
	if _cover == null:
		return
	_cover.color = Color(cover_color, _amount)
	visible = _amount > 0.0
