class_name TornadoFunnel
extends Node3D
## El dibujo del tornado del clima: embudo de viento, corazón oscuro que gira
## más rápido, nube de polvo en la base y escombros que dan vueltas
## (tornado_funnel.gdshader). Solo es dibujo: lo que atrapa y lanza lo lleva
## TornadoStorm, que lo mueve con follow(). Nace creciendo y al terminar se
## deshace solo (dissipate) y se borra.
## No va en ninguna escena: edita los valores aquí (las vetas, en el shader).

## Edita aquí: tamaño y colores del tornado.
## Alto del embudo y radio arriba (metros); abajo mide BASE_RATIO de ese radio.
const HEIGHT: float = 34.0
const TOP_RADIUS: float = 13.0
const BASE_RATIO: float = 0.16
## Radio arriba del corazón, relativo a TOP_RADIUS.
const CORE_SCALE: float = 0.55
## Radio y alto (metros) de la nube de polvo de la base.
const DUST_RADIUS: float = 4.5
const DUST_HEIGHT: float = 4.5
## Colores: vetas y fondo del embudo, del corazón y del polvo.
const FUNNEL_STREAK: Color = Color(0.88, 0.88, 0.86)
const FUNNEL_BODY: Color = Color(0.45, 0.46, 0.5)
const CORE_STREAK: Color = Color(0.55, 0.55, 0.58)
const CORE_BODY: Color = Color(0.18, 0.18, 0.22)
const DUST_STREAK: Color = Color(0.72, 0.62, 0.48)
const DUST_BODY: Color = Color(0.45, 0.37, 0.27)
## Vueltas por segundo del embudo, del corazón y del polvo.
const FUNNEL_SPIN: float = 0.7
const CORE_SPIN: float = 1.4
const DUST_SPIN: float = 1.0
## Escombros que dan vueltas y su color.
const DEBRIS_COUNT: int = 28
const DEBRIS_COLOR: Color = Color(0.36, 0.28, 0.2)
## Segundos que tarda en formarse.
const FORM_TIME: float = 1.5

const SHADER: Shader = preload("res://assets/shaders/tornado_funnel.gdshader")

var _layers: Array[MeshInstance3D] = []
## Cada escombro: {"node", "angle", "radius", "height", "speed"}.
var _debris: Array[Dictionary] = []
var _form: float = 0.0
var _fading: bool = false
var _fade_time: float = 1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Crea el tornado bajo el mapa de la etapa, en `at`.
static func spawn(host: Node, at: Vector3, seed_value: int) -> TornadoFunnel:
	# Del mapa y no de current_scene (la raíz persistente): se va con la etapa
	# y no queda dibujado en la arena de un jefe.
	var parent := RunRoot.stage_parent(host.get_tree())
	if parent == null:
		parent = host
	var funnel := TornadoFunnel.new()
	funnel._rng.seed = seed_value
	parent.add_child(funnel)
	funnel.global_position = at
	funnel._build()
	return funnel


func _build() -> void:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_add_layer(material, TOP_RADIUS, TOP_RADIUS * BASE_RATIO, HEIGHT,
			FUNNEL_STREAK, FUNNEL_BODY, FUNNEL_SPIN, 0.8)
	_add_layer(material, TOP_RADIUS * CORE_SCALE, TOP_RADIUS * BASE_RATIO * 0.7, HEIGHT * 0.95,
			CORE_STREAK, CORE_BODY, CORE_SPIN, 0.8)
	_add_layer(material, DUST_RADIUS * 1.6, DUST_RADIUS, DUST_HEIGHT,
			DUST_STREAK, DUST_BODY, DUST_SPIN, 0.9)
	_build_debris()
	_apply_form()


func _add_layer(material: ShaderMaterial, top: float, bottom: float, height: float,
		streak: Color, body: Color, spin: float, opacity: float) -> void:
	# El shader cuenta con un cilindro de alto 1 (y de -0.5 a 0.5): el alto
	# real lo da la escala del nodo.
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = 1.0
	mesh.radial_segments = 32
	mesh.rings = 14
	mesh.cap_top = false
	mesh.cap_bottom = false
	var layer := MeshInstance3D.new()
	layer.mesh = mesh
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.scale = Vector3(1.0, height, 1.0)
	layer.position.y = height * 0.5
	layer.set_instance_shader_parameter(&"spin_speed", spin)
	layer.set_instance_shader_parameter(&"streak_color", Vector3(streak.r, streak.g, streak.b))
	layer.set_instance_shader_parameter(&"body_color", Vector3(body.r, body.g, body.b))
	layer.set_instance_shader_parameter(&"opacity", opacity)
	add_child(layer)
	_layers.append(layer)


func _build_debris() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = DEBRIS_COLOR
	material.roughness = 1.0
	for i in DEBRIS_COUNT:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(_rng.randf_range(0.2, 0.7), _rng.randf_range(0.1, 0.3),
				_rng.randf_range(0.3, 1.1))
		var chunk := MeshInstance3D.new()
		chunk.mesh = mesh
		chunk.material_override = material
		add_child(chunk)
		var height := _rng.randf_range(0.5, HEIGHT * 0.8)
		_debris.append({
			"node": chunk, "angle": _rng.randf() * TAU, "height": height,
			"radius": lerpf(TOP_RADIUS * BASE_RATIO, TOP_RADIUS, height / HEIGHT) * 1.05,
			"speed": _rng.randf_range(2.0, 4.0),
		})


## Va a `at` (sobre el suelo).
func follow(at: Vector3) -> void:
	global_position = at


## Se deshace en `seconds` y se borra.
func dissipate(seconds: float) -> void:
	if _fading:
		return
	_fading = true
	_fade_time = maxf(seconds, 0.1)


func _process(delta: float) -> void:
	if _fading:
		_form -= delta / _fade_time
		if _form <= 0.0:
			queue_free()
			return
	elif _form < 1.0:
		_form = minf(_form + delta / FORM_TIME, 1.0)
	_apply_form()
	for chunk: Dictionary in _debris:
		var node := chunk["node"] as MeshInstance3D
		var angle := float(chunk["angle"]) + float(chunk["speed"]) * delta
		chunk["angle"] = angle
		var height := float(chunk["height"]) + delta * 2.0
		if height > HEIGHT * 0.85:
			height = 0.5
		chunk["height"] = height
		var radius := lerpf(TOP_RADIUS * BASE_RATIO, TOP_RADIUS, height / HEIGHT) * 1.05
		node.position = Vector3(cos(angle) * radius, height, sin(angle) * radius)
		node.rotation += Vector3(3.1, 4.3, 2.2) * delta
		node.visible = _form > 0.05


func _apply_form() -> void:
	var shown := smoothstep(0.0, 1.0, _form)
	for layer: MeshInstance3D in _layers:
		layer.set_instance_shader_parameter(&"form", shown)
	# Crece desde el suelo al formarse y se encoge al deshacerse.
	scale = Vector3(lerpf(0.4, 1.0, shown), shown, lerpf(0.4, 1.0, shown)).max(Vector3.ONE * 0.01)
