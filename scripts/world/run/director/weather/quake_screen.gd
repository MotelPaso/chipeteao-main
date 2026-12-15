class_name QuakeScreen
extends CanvasLayer
## Capa del terremoto que mueve toda la imagen del mundo (en co-op, todas las
## vistas a la vez): corre, gira y amplía lo ya dibujado con
## quake_screen.gdshader. Va en la capa 4, debajo del HUD (capa 5), que tiembla
## aparte con set_quake_offset. Earthquake la crea con QuakeScreen.spawn() y
## le pasa el movimiento cada frame; si deja de recibirlo (cambio de etapa,
## viaje a la arena de un jefe) se apaga sola.
## No va en ninguna escena: edita los valores aquí.

## Edita aquí: cómo se ve el temblor de la pantalla.
## Capa de canvas (el HUD es 5: la imagen del mundo queda debajo).
const LAYER: int = 4
## Separación de colores en un sacudón completo, en fracción de la pantalla.
const JOLT_SPLIT: float = 0.004
## Oscurecido de los bordes en un sacudón completo (0-1).
const JOLT_VIGNETTE: float = 0.35
## Segundos sin movimiento nuevo tras los que la capa se apaga sola.
const IDLE_TIMEOUT: float = 0.15

const SHADER: Shader = preload("res://assets/shaders/quake_screen.gdshader")

var _rect: ColorRect = null
var _material: ShaderMaterial = null
var _idle: float = 0.0


## Crea la capa bajo la escena actual y la devuelve.
static func spawn(host: Node) -> QuakeScreen:
	var parent := host.get_tree().current_scene
	if parent == null:
		parent = host
	var screen := QuakeScreen.new()
	parent.add_child(screen)
	return screen


func _ready() -> void:
	layer = LAYER
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	visible = false


## Movimiento de este frame: `shift` en fracción de pantalla, `tilt` en
## radianes y `jolt` (0-1) cuánto pesa el sacudón (colores y bordes).
func set_motion(shift: Vector2, tilt: float, jolt: float) -> void:
	_idle = 0.0
	var still := shift.length_squared() < 0.0000001 and absf(tilt) < 0.0001 and jolt <= 0.001
	visible = not still
	if still:
		return
	# Ampliación justa para que ni el corrimiento ni el giro muestren el borde.
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(view.y, 1.0)
	var zoom := 1.0 + 2.0 * maxf(absf(shift.x), absf(shift.y)) + absf(tilt) * (aspect + 1.0) * 0.5
	_material.set_shader_parameter(&"shift", shift)
	_material.set_shader_parameter(&"tilt", tilt)
	_material.set_shader_parameter(&"zoom", zoom)
	_material.set_shader_parameter(&"split", JOLT_SPLIT * jolt)
	_material.set_shader_parameter(&"vignette", JOLT_VIGNETTE * jolt)


func _process(delta: float) -> void:
	_idle += delta
	if _idle > IDLE_TIMEOUT:
		visible = false
