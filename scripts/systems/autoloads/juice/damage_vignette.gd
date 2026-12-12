extends CanvasLayer
## Viñeta de daño de Juice: un panel por zona de la pantalla (toda la ventana
## en solitario, la vista de cada raider en co-op), cada uno con su propia
## intensidad, así dos golpes a la vez no se pisan. Un panel apagado se
## oculta y no se dibuja. El color, la fuerza y los tiempos son de Juice
## (grupo «Viñeta de daño» de Juice.tscn): aquí no hay valores para editar.

## Shader de cada panel. Su color llega por setup() al uniform `tint`; el vec3
## de abajo solo es su respaldo.
const SHADER_CODE: String = """
shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint = vec3(0.82, 0.06, 0.05);

void fragment() {
	float edge = smoothstep(0.3, 0.75, length(UV - vec2(0.5)));
	COLOR = vec4(tint, edge * intensity);
}
"""
## Toda la ventana, en anclas (espacio 0-1).
const FULL_WINDOW := Rect2(0.0, 0.0, 1.0, 1.0)

var _shader: Shader = null
var _tint: Vector3 = Vector3.ZERO
## Panel y tween vivos por zona, con la zona en anclas como clave: hay a lo
## sumo una por celda de pantalla dividida más la ventana entera.
var _panes: Dictionary[Rect2, ColorRect] = {}
var _tweens: Dictionary[Rect2, Tween] = {}


## La llama Juice una vez, al armarse.
func setup(color: Color) -> void:
	# Sobre la escena 3D y bajo el HUD (el orden está en UiLayers).
	layer = UiLayers.JUICE_VIGNETTE
	_shader = Shader.new()
	_shader.code = SHADER_CODE
	# Como vec3 y sin conversión de color: el shader recibe los mismos números
	# que muestra el Inspector.
	_tint = Vector3(color.r, color.g, color.b)


## Enciende la viñeta de la zona `anchors` a `strength` y la apaga en `fade`
## segundos tras `hold`. Un golpe nuevo en la misma zona la reinicia.
func pulse(anchors: Rect2, strength: float, hold: float, fade: float) -> void:
	if _shader == null:
		return
	var pane := _pane_for(anchors)
	var material := pane.material as ShaderMaterial
	var running: Tween = _tweens.get(anchors, null)
	if running != null and running.is_valid():
		running.kill()
	material.set_shader_parameter("intensity", strength)
	pane.visible = true
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(material, "shader_parameter/intensity", 0.0, fade).set_delay(hold)
	tween.tween_callback(pane.hide)
	_tweens[anchors] = tween


func _pane_for(anchors: Rect2) -> ColorRect:
	var pane: ColorRect = _panes.get(anchors, null)
	if pane != null:
		return pane
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("tint", _tint)
	material.set_shader_parameter("intensity", 0.0)
	pane = ColorRect.new()
	pane.material = material
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.visible = false
	pane.anchor_left = anchors.position.x
	pane.anchor_top = anchors.position.y
	pane.anchor_right = anchors.end.x
	pane.anchor_bottom = anchors.end.y
	add_child(pane)
	_panes[anchors] = pane
	return pane
