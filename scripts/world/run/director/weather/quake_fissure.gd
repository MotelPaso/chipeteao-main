class_name QuakeFissure
extends Node3D
## Una grieta abierta del terremoto (Earthquake): una franja oscura y dentada
## con los bordes encendidos, de un punto a otro, sobre el suelo real
## (AttackFloor: el terreno o lo que se pisa encima, como un puente). Se abre
## de golpe, late mientras está abierta y se cierra sola pasados los segundos
## que pide Earthquake. covers() dice si alguien tiene los pies dentro, con la
## misma forma y la misma altura que se ven; el daño lo decide Earthquake.
## Va bajo el mapa de la etapa (RunRoot.stage_parent), así se va con ella.
## No va en ninguna escena: su aspecto se edita aquí; los colores, los tiempos
## y el daño, en el nodo Weather (grupo «Terremoto»).

## Edita aquí: cómo se ve la grieta.
## Largo de cada tramo que sigue el suelo, en metros.
const PIECE_LENGTH: float = 1.0
## Metros sobre el suelo, para que no parpadee contra el terreno.
const LIFT: float = 0.05
## Color del fondo de la grieta.
const DEPTH_COLOR: Color = Color(0.05, 0.03, 0.02)
## Segundos que tarda en abrirse.
const OPEN_SECONDS: float = 0.18
## Segundos que tarda en cerrarse.
const CLOSE_SECONDS: float = 0.5
## Cuánto más arriba (metros) que el suelo de la grieta pueden estar unos pies
## y seguir dentro: más alto es otro piso (un puente sobre el barranco).
const FEET_ABOVE: float = 1.5
## Cuánto más abajo (metros) que el suelo de la grieta pueden estar unos pies.
const FEET_BELOW: float = 1.0

const SHADER: Shader = preload("res://assets/shaders/quake_fissure.gdshader")
const AttackFloor := preload("res://scripts/fx/attack_floor.gd")

var _material: ShaderMaterial = null
var _tween: Tween = null
var _from: Vector2 = Vector2.ZERO
## Rumbo de la grieta y su costado, en el plano XZ (unitarios).
var _forward: Vector2 = Vector2.RIGHT
var _side: Vector2 = Vector2.DOWN
var _length: float = 0.0
var _width: float = 1.0
## Altura del suelo de cada tramo, en orden desde `from`.
var _heights: PackedFloat32Array = PackedFloat32Array()


## Crea la grieta de `from` a `to`, de `width` metros de ancho, abierta
## `seconds` segundos, con los bordes de color `glow`.
static func spawn(host: Node, from: Vector3, to: Vector3, width: float, seconds: float,
		glow: Color) -> QuakeFissure:
	var parent := RunRoot.stage_parent(host.get_tree())
	if parent == null:
		parent = host
	var fissure := QuakeFissure.new()
	parent.add_child(fissure)
	fissure._build(from, to, width, glow)
	fissure._play(seconds)
	return fissure


## True si `point` (los pies de alguien) está dentro de la grieta, con
## `margin` metros de más a cada lado (el radio de un cuerpo grande).
func covers(point: Vector3, margin: float) -> bool:
	if _heights.is_empty():
		return false
	var rel := Vector2(point.x, point.z) - _from
	var along := rel.dot(_forward)
	if along < 0.0 or along > _length:
		return false
	if absf(rel.dot(_side)) > _width * 0.5 + margin:
		return false
	var index := clampi(int(along / _length * float(_heights.size())), 0, _heights.size() - 1)
	var rise := point.y - _heights[index]
	return rise <= FEET_ABOVE and rise >= -FEET_BELOW


## Se cierra ya (el terremoto terminó). Una que ya se está cerrando no cambia.
func close_now() -> void:
	_close(CLOSE_SECONDS * 0.6)


func _build(from: Vector3, to: Vector3, width: float, glow: Color) -> void:
	global_transform = Transform3D.IDENTITY
	var span := Vector2(to.x - from.x, to.z - from.z)
	_length = maxf(span.length(), 0.01)
	_from = Vector2(from.x, from.z)
	_forward = span / _length
	_side = Vector2(-_forward.y, _forward.x)
	_width = width
	var count := maxi(ceili(_length / PIECE_LENGTH), 1)
	var piece := _length / float(count)
	var forward := Vector3(_forward.x, 0.0, _forward.y)
	var right := Vector3(_side.x, 0.0, _side.y)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	multimesh.mesh = plane
	multimesh.instance_count = count
	_heights.resize(count)
	for index: int in count:
		var at := from + forward * (piece * (float(index) + 0.5))
		at.y = AttackFloor.height(self, at)
		_heights[index] = at.y
		at.y += LIFT
		multimesh.set_instance_transform(index, Transform3D(
				Basis(right * width, Vector3.UP, forward * piece), at))
		multimesh.set_instance_custom_data(index,
				Color(float(index) / float(count), 1.0 / float(count), 0.0, 0.0))
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"glow_color", glow)
	_material.set_shader_parameter(&"depth_color", DEPTH_COLOR)
	_material.set_shader_parameter(&"seed", randf() * 100.0)
	_material.set_shader_parameter(&"open", 0.0)
	var strip := MultiMeshInstance3D.new()
	strip.multimesh = multimesh
	strip.material_override = _material
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)


## Se abre de golpe, queda abierta `seconds` y se cierra.
func _play(seconds: float) -> void:
	_tween = create_tween()
	_tween.tween_method(_set_open, 0.0, 1.0, OPEN_SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(maxf(seconds - OPEN_SECONDS, 0.0))
	_tween.tween_method(_set_open, 1.0, 0.0, CLOSE_SECONDS)
	_tween.tween_callback(queue_free)


func _close(seconds: float) -> void:
	if _material == null or is_queued_for_deletion():
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var now := float(_material.get_shader_parameter(&"open"))
	_tween = create_tween()
	_tween.tween_method(_set_open, now, 0.0, seconds)
	_tween.tween_callback(queue_free)


func _set_open(amount: float) -> void:
	_material.set_shader_parameter(&"open", amount)
