class_name SunBeam
extends Node3D
## El haz del Rayo solar de Mythos: fuego recto, de un punto hasta donde
## llegue, que no daña a nadie (a quién quema lo decide MythosSunbeam). Dos
## láminas cruzadas lo dibujan desde cualquier ángulo y una tercera, en el
## suelo, su resplandor. aim() lo coloca en cada frame; con `power` bajo y
## `warning` es el aviso: un hilo fino. Sus colores están en su shader.
## Ninguna escena usa este script: se crea con SunBeam.make().

# --- Edita aquí ---------------------------------------------------------------
## Shader del haz.
const SHADER_PATH := "res://assets/shaders/sun_beam.gdshader"
## Alto de la lámina de pie, en veces el ancho del haz.
const TALL_RATIO: float = 1.25
## Ancho del resplandor del suelo, en veces el del haz.
const GROUND_RATIO: float = 2.6
## Ancho del hilo de aviso, en veces el del haz.
const WARN_RATIO: float = 0.14
## Metros sobre el suelo a los que va la lámina del resplandor.
const GROUND_LIFT: float = 0.09
# -------------------------------------------------------------------------------

var _material: ShaderMaterial = null
var _flat: MeshInstance3D = null
var _tall: MeshInstance3D = null
var _ground: MeshInstance3D = null


## Un haz nuevo, apagado: quien lo pide lo cuelga donde quiera y lo libera.
static func make() -> SunBeam:
	var beam := SunBeam.new()
	beam.name = "SunBeam"
	beam.top_level = true
	return beam


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	var shader := load(SHADER_PATH) as Shader
	if shader == null:
		push_warning("SunBeam: missing shader %s" % SHADER_PATH)
		return
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter(&"power", 0.0)
	var sheet := _sheet()
	_flat = _hang("Flat", sheet, 0.0)
	_tall = _hang("Tall", sheet, 0.0)
	_ground = _hang("Ground", sheet, 1.0)
	visible = false


## Coloca el haz: de `from` hacia `direction`, `length` metros de largo y
## `width` de ancho, con el suelo a la altura `floor_y`. `power` es su fuerza
## (0-1) y con `warning` se dibuja solo el hilo fino del aviso.
func aim(from: Vector3, direction: Vector3, length: float, width: float, floor_y: float,
		power: float, warning: bool = false) -> void:
	if _material == null:
		return
	var along := Vector3(direction.x, 0.0, direction.z)
	if along.length_squared() < 0.0001 or length <= 0.05:
		visible = false
		return
	along = along.normalized()
	var side := along.cross(Vector3.UP)
	var wide := width * (WARN_RATIO if warning else 1.0)
	visible = true
	_material.set_shader_parameter(&"power", clampf(power, 0.0, 1.0))
	_material.set_shader_parameter(&"beam_length", length)
	_flat.global_transform = Transform3D(Basis(along * length, side * wide, Vector3.UP), from)
	_tall.global_transform = Transform3D(Basis(along * length, Vector3.UP * wide * TALL_RATIO,
			side), from)
	_ground.visible = not warning
	_ground.global_transform = Transform3D(Basis(along * length, side * wide * GROUND_RATIO,
			Vector3.UP), Vector3(from.x, floor_y + GROUND_LIFT, from.z))


## Lo apaga sin liberarlo.
func hide_beam() -> void:
	visible = false


# --- privados ---------------------------------------------------------------------

func _hang(node_name: String, sheet: ArrayMesh, ground: float) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = node_name
	view.mesh = sheet
	view.material_override = _material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.set_instance_shader_parameter(&"ground", ground)
	# El haz crece y gira: que nunca lo recorte la cámara por su caja de antes.
	view.extra_cull_margin = 200.0
	add_child(view)
	return view


## Una lámina de 1 x 1: x de 0 a 1 (a lo largo) e y de -0,5 a 0,5 (de borde a borde).
func _sheet() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0.0, -0.5, 0.0),
			Vector3(1.0, -0.5, 0.0), Vector3(1.0, 0.5, 0.0), Vector3(0.0, 0.5, 0.0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0),
			Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return sheet
