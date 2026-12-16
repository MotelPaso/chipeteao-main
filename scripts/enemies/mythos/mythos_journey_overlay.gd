class_name MythosJourneyOverlay
extends CanvasLayer
## La PANTALLA del viaje de Mythos (nodo Overlay de MythosJourney.tscn): las
## franjas de cine de todo el viaje, el FUEGO que sube hasta tapar la pantalla
## al final del acto del bosque, el TÚNEL de fuego por el que el equipo es
## llevado (ahí dentro va el cambio de mundo) y su centro, que se abre al
## llegar a la plaza (nodo Cover, con fire_cover.gdshader). El cartel con su
## nombre lo dibuja la cinemática de la llegada (MythosCinematicOverlay).
## Capa 9 (UiLayers), la de los carteles de jefe.

@export_group("Fuego que tapa")
## Segundos que tarda el fuego en volverse un túnel cuando ya tapó la pantalla.
@export var tunnel_in_seconds: float = 0.25
## Segundos que tarda el túnel en abrirse desde el centro cuando empieza la plaza.
@export var clear_seconds: float = 0.5

@export_group("Franjas de cine")
## Segundos que tardan las franjas negras en entrar.
@export var bar_seconds: float = 0.55

## Cuánto tapa ahora (0-1), cuánto corre como túnel y cuánto se abrió su centro.
var _amount: float = 0.0
var _rush: float = 0.0
var _eye: float = 0.0
var _clearing: bool = false
## Alto de cada franja, como fracción del alto de la pantalla, y cuánto de él muestran.
var _bar_ratio: float = 0.0
var _bars: float = 0.0
var _bar_tween: Tween = null

@onready var _cover: ColorRect = $Cover
@onready var _bar_top: ColorRect = $BarTop
@onready var _bar_bottom: ColorRect = $BarBottom


func _ready() -> void:
	clear()


## Empieza el viaje: entran las franjas, de `bar_ratio` del alto de la
## pantalla cada una (el mismo de las de la llegada, que las siguen).
func open(bar_ratio: float) -> void:
	_bar_ratio = bar_ratio
	visible = true
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	_bar_tween = create_tween()
	_bar_tween.tween_method(_set_bars, 0.0, 1.0, bar_seconds) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Tapa la pantalla en la fracción `amount` (0-1): el fuego sube desde abajo.
func cover(amount: float) -> void:
	_clearing = false
	_amount = clampf(amount, 0.0, 1.0)
	_rush = 0.0
	_eye = 0.0
	_write()


## Un frame del túnel, con la pantalla ya tapada: lleva `seconds` segundos.
func rush(seconds: float) -> void:
	_amount = 1.0
	_rush = clampf(seconds / maxf(tunnel_in_seconds, 0.01), 0.0, 1.0)
	_write()


## True mientras el fuego tapa la pantalla entera.
func is_covered() -> bool:
	return _amount >= 1.0 and _eye <= 0.0


## El centro del túnel empieza a abrirse (lo sigue tick).
func begin_clear() -> void:
	_clearing = true
	_rush = 1.0


## Un frame del viaje: si se está abriendo, se abre un poco más.
func tick(delta: float) -> void:
	if not _clearing:
		return
	_eye += delta / maxf(clear_seconds, 0.01)
	if _eye >= 1.0:
		_clearing = false
		_amount = 0.0
	_write()


## Saca todo de la pantalla, ya. Se puede llamar siempre.
func clear() -> void:
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	_clearing = false
	_amount = 0.0
	_rush = 0.0
	_eye = 0.0
	_set_bars(0.0)
	_write()
	visible = false


# --- privados ---------------------------------------------------------------------

func _write() -> void:
	if _cover == null:
		return
	_cover.visible = _amount > 0.0 and _eye < 1.0
	if not _cover.visible:
		return
	var material := _cover.material as ShaderMaterial
	material.set_shader_parameter(&"level", _amount)
	material.set_shader_parameter(&"rush", _rush)
	material.set_shader_parameter(&"eye", clampf(_eye, 0.0, 1.0))


func _set_bars(amount: float) -> void:
	_bars = amount
	if _bar_top == null:
		return
	var height := _bar_ratio * amount
	_bar_top.anchor_bottom = height
	_bar_bottom.anchor_top = 1.0 - height
	_bar_top.visible = height > 0.0
	_bar_bottom.visible = height > 0.0
