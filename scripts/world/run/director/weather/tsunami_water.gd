class_name TsunamiWater
extends Node3D
## El agua de la ola del tsunami: un muro de agua con cresta, labio que se
## riza y espuma (tsunami_wave.gdshader) que viaja con el borde de adelante de
## TsunamiWave; los enemigos de la ola surfean en su cara. Solo es dibujo:
## el empujón y los enemigos los lleva TsunamiWave. Crece al nacer, y al
## soltar a los enemigos sigue de largo hundiéndose y se borra sola.
## No va en ninguna escena: edita los valores aquí (el color, en el shader).

## Edita aquí: forma de la ola de agua.
## Metros de agua a cada lado, más allá del ancho de la ola de enemigos.
const SIDE_MARGIN: float = 6.0
## Metros que el agua va por delante de la fila de adelante.
const LEAD: float = 1.5
## Metros de agua detrás de la cresta.
const TAIL: float = 14.0
## Metros que la cresta sube por encima de la fila más alta de enemigos.
const CREST_EXTRA: float = 1.2
## Cuánto se adelanta el labio de la cresta (metros).
const CURL: float = 2.6
## Segundos que tarda en levantarse al nacer.
const RISE_TIME: float = 0.9
## Segundos que tarda en hundirse al terminar.
const SINK_TIME: float = 1.6
## Subdivisiones del plano a lo ancho y a lo largo (más = ola más suave).
const SUBDIVIDE_WIDTH: int = 64
const SUBDIVIDE_DEPTH: int = 40

const SHADER: Shader = preload("res://assets/shaders/tsunami_wave.gdshader")

var _material: ShaderMaterial = null
var _rise: float = 0.0
var _sinking: bool = false
## Velocidad (m/s, en XZ) con que sigue de largo mientras se hunde.
var _drift: Vector3 = Vector3.ZERO


## Crea el agua bajo el mapa de la etapa. `width` (metros) es el de la ola de
## enemigos, `crest_back` cuántos metros hay hasta su fila más alta y
## `crest_height` la altura de esa fila.
static func spawn(host: Node, width: float, crest_back: float,
		crest_height: float) -> TsunamiWater:
	# Del mapa y no de current_scene (la raíz persistente): se va con la etapa
	# y no queda dibujado en la arena de un jefe.
	var parent := RunRoot.stage_parent(host.get_tree())
	if parent == null:
		parent = host
	var water := TsunamiWater.new()
	parent.add_child(water)
	water._build(width + SIDE_MARGIN * 2.0, crest_back + LEAD, crest_height + CREST_EXTRA)
	return water


func _build(width: float, crest_back: float, crest: float) -> void:
	var depth := crest_back + TAIL
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(width, depth)
	mesh.subdivide_width = SUBDIVIDE_WIDTH
	mesh.subdivide_depth = SUBDIVIDE_DEPTH
	# El borde de adelante queda en z = LEAD y el agua se extiende hacia -z.
	mesh.center_offset = Vector3(0.0, 0.0, LEAD - depth * 0.5)
	# El shader levanta los vértices: la caja de visibilidad tiene que
	# contar con la cresta o la ola desaparecería al mirarla de cerca.
	mesh.custom_aabb = AABB(Vector3(-width * 0.5, -1.0, LEAD - depth - 1.0),
			Vector3(width, crest + 3.0, depth + CURL + 2.0))
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"crest", crest)
	_material.set_shader_parameter(&"crest_back", crest_back)
	_material.set_shader_parameter(&"depth", depth)
	_material.set_shader_parameter(&"lead", LEAD)
	_material.set_shader_parameter(&"curl", CURL)
	_material.set_shader_parameter(&"width", width)
	_material.set_shader_parameter(&"rise", 0.0)
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.material_override = _material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)


## Pone el borde de adelante en `front` (XZ), mirando hacia `dir` (XZ,
## normalizado), sobre el suelo a la altura `ground_y`.
func follow(front: Vector2, dir: Vector2, ground_y: float) -> void:
	if _sinking:
		return
	var forward := Vector3(dir.x, 0.0, dir.y)
	global_position = Vector3(front.x, ground_y, front.y)
	# looking_at apunta -Z al objetivo: mirando hacia atrás, +Z queda adelante.
	global_basis = Basis.looking_at(-forward, Vector3.UP)


## La ola soltó a sus enemigos: sigue de largo a `speed` m/s y se hunde.
func sink(speed: float) -> void:
	if _sinking:
		return
	_sinking = true
	_drift = global_basis.z * speed


func _process(delta: float) -> void:
	if _sinking:
		global_position += _drift * delta
		_rise -= delta / SINK_TIME
		if _rise <= 0.0:
			queue_free()
			return
	elif _rise < 1.0:
		_rise = minf(_rise + delta / RISE_TIME, 1.0)
	_material.set_shader_parameter(&"rise", smoothstep(0.0, 1.0, _rise))
