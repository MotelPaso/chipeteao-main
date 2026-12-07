class_name SunMark
extends Node3D
## Una marca DORADA de la pelea con Mythos, de las que son del jugador:
##   seal()     el sello del Rito del sol: un disco en el suelo que se llena
##              mientras alguien lo pisa, con una columna tenue para encontrarlo
##              que se enciende con él
##   feather()  una pluma solar: flota sobre un charco de luz, con su columna
##   strike()   el rayo del golpe solar: cae del cielo, suelta una onda y chispas
##   pop()      una onda suelta: algo del jugador acaba de pasar aquí
##   halo()     la aureola que le da vueltas a Mythos mientras está aturdido
## No decide nada: quien la crea le dice cuánto se llenó, si se encendió y
## cuándo se va. Sus colores están en assets/shaders/sun_mark.gdshader.
## Ninguna escena usa este script.

# --- Edita aquí ---------------------------------------------------------------
## Shader de las marcas.
const SHADER_PATH := "res://assets/shaders/sun_mark.gdshader"
## Metros sobre el suelo a los que va un disco (encima de las losas y de los avisos).
const DISC_LIFT: float = 0.1
## Ancho y alto de la columna de un sello, en metros.
const SEAL_COLUMN := Vector2(1.6, 18.0)
## Ancho y alto de la columna que marca una pluma, y cuánto brilla (0-1).
const FEATHER_COLUMN := Vector2(0.55, 10.0)
const FEATHER_COLUMN_LIGHT: float = 0.75
## Tamaño de la pluma (ancho, alto), altura a la que flota y cuánto sube y baja, en metros.
const FEATHER_SIZE := Vector2(1.9, 3.3)
const FEATHER_HEIGHT: float = 2.4
const FEATHER_BOB: float = 0.25
## Radio del charco de luz bajo una pluma, en metros.
const FEATHER_POOL: float = 1.3
## Alto del rayo del golpe solar en metros, y cuántas veces su radio mide de ancho.
const STRIKE_HEIGHT: float = 46.0
const STRIKE_WIDTH: float = 1.3
## Cuántas veces su radio llega a medir una onda mientras se apaga, y desde cuánto arranca.
const WAVE_GROWTH: float = 2.4
const WAVE_START: float = 0.5
## Segundos que dura la onda de un sello que se enciende.
const LIGHT_POP_SECONDS: float = 0.5
## Chispas del golpe solar: cuántas, metros por segundo, segundos que viven y tamaño en metros.
const SPARKS: int = 36
const SPARK_SPEED: float = 12.0
const SPARK_SECONDS: float = 0.9
const SPARK_SIZE: float = 0.24
const SPARK_COLOR := Color(1.0, 0.86, 0.4)
## Segundos que tarda en aparecer y en irse.
const FADE_SECONDS: float = 0.3
# -------------------------------------------------------------------------------

## Lo que dibuja cada malla (el instance uniform `part` del shader).
const PART_SEAL: float = 0.0
const PART_COLUMN: float = 1.0
const PART_FEATHER: float = 2.0
const PART_POOL: float = 3.0
const PART_WAVE: float = 4.0
const PART_HALO: float = 5.0

var _material: ShaderMaterial = null
var _views: Array[MeshInstance3D] = []
var _disc: MeshInstance3D = null
var _column: MeshInstance3D = null
var _plume: MeshInstance3D = null
var _wave: MeshInstance3D = null
var _radius: float = 2.0
var _fade: float = 0.0
var _leaving: bool = false
var _fade_seconds: float = FADE_SECONDS
var _time: float = 0.0


## Un sello de `radius` metros en `at` (a ras de suelo), vacío.
static func seal(parent: Node, at: Vector3, radius: float) -> SunMark:
	var mark := _make(parent, "SunSeal", at, radius)
	mark._disc = mark._flat(PART_SEAL, radius)
	mark._column = mark._tall(SEAL_COLUMN, 0.0)
	return mark


## Una pluma solar en `at` (a ras de suelo).
static func feather(parent: Node, at: Vector3) -> SunMark:
	var mark := _make(parent, "SunFeather", at, FEATHER_POOL)
	mark._flat(PART_POOL, FEATHER_POOL)
	mark._column = mark._tall(FEATHER_COLUMN, FEATHER_COLUMN_LIGHT)
	var quad := QuadMesh.new()
	quad.size = FEATHER_SIZE
	mark._plume = mark._hang("Plume", quad, PART_FEATHER)
	mark._plume.position.y = FEATHER_HEIGHT
	return mark


## El rayo del golpe solar sobre `at`, de `radius` metros: se apaga solo en `seconds`.
static func strike(parent: Node, at: Vector3, radius: float, seconds: float) -> SunMark:
	var mark := _make(parent, "SunStrike", at, radius)
	mark._column = mark._tall(Vector2(radius * STRIKE_WIDTH, STRIKE_HEIGHT), 1.0)
	# Un rayo: brilla igual de arriba abajo.
	mark._column.set_instance_shader_parameter(&"urgency", 1.0)
	mark._wave = mark._flat(PART_WAVE, radius)
	mark._throw_sparks()
	mark._burn_out(seconds)
	return mark


## Una onda dorada de `radius` metros en `at`: se apaga sola en `seconds`.
static func pop(parent: Node, at: Vector3, radius: float, seconds: float) -> SunMark:
	var mark := _make(parent, "SunPop", at, radius)
	mark._wave = mark._flat(PART_WAVE, radius)
	mark._burn_out(seconds)
	return mark


## La aureola del aturdimiento, de `radius` metros. Quien la crea la mueve
## (global_position) y la despide (dismiss).
static func halo(parent: Node, radius: float) -> SunMark:
	var mark := _make(parent, "SunHalo", Vector3.ZERO, radius)
	mark._flat(PART_HALO, radius).position.y = 0.0
	return mark


func _process(delta: float) -> void:
	_time += delta
	_fade = move_toward(_fade, 0.0 if _leaving else 1.0, delta / _fade_seconds)
	for view: MeshInstance3D in _views:
		view.set_instance_shader_parameter(&"fade", _fade)
	if _plume != null:
		_plume.position.y = FEATHER_HEIGHT + sin(_time * 2.4) * FEATHER_BOB
	if _wave != null:
		var grown := lerpf(WAVE_GROWTH, WAVE_START, _fade)
		_wave.scale = Vector3(grown, 1.0, grown)
	if _leaving and _fade <= 0.0:
		queue_free()


## Cuánto se llenó el sello (0-1) y qué tan poco tiempo queda (0-1).
func fill(progress: float, urgency: float) -> void:
	if _disc == null:
		return
	_disc.set_instance_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
	_disc.set_instance_shader_parameter(&"urgency", clampf(urgency, 0.0, 1.0))


## El sello queda encendido: lleno, brillante, con su columna plena y una onda.
func light() -> void:
	if _disc == null:
		return
	_disc.set_instance_shader_parameter(&"lit", 1.0)
	_disc.set_instance_shader_parameter(&"progress", 1.0)
	if _column != null:
		_column.set_instance_shader_parameter(&"lit", 1.0)
	SunMark.pop(get_parent(), global_position, _radius, LIGHT_POP_SECONDS)


## Se va: se apaga en un instante y se libera sola.
func dismiss() -> void:
	_leaving = true


# --- privados ---------------------------------------------------------------------

static func _make(parent: Node, node_name: String, at: Vector3, radius: float) -> SunMark:
	var mark := SunMark.new()
	mark.name = node_name
	mark._radius = radius
	mark.top_level = true
	mark._material = ShaderMaterial.new()
	mark._material.shader = load(SHADER_PATH) as Shader
	parent.add_child(mark)
	mark.global_transform = Transform3D(Basis.IDENTITY, at)
	return mark


## Aparece entera de golpe y se apaga sola en `seconds`.
func _burn_out(seconds: float) -> void:
	_fade = 1.0
	_fade_seconds = maxf(seconds, 0.05)
	_leaving = true
	for view: MeshInstance3D in _views:
		view.set_instance_shader_parameter(&"fade", 1.0)


## Un disco de `radius` metros a ras de suelo que dibuja `part`.
func _flat(part: float, radius: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var view := _hang("Disc", plane, part)
	view.position.y = DISC_LIFT
	return view


## Una columna de luz de `size` (ancho, alto) metros, con `light` de brillo (0-1).
func _tall(size: Vector2, light: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var view := _hang("Column", quad, PART_COLUMN)
	view.position.y = size.y * 0.5
	# La columna gira hacia la cámara en el shader: el margen evita que se recorte al girar.
	view.extra_cull_margin = size.x
	view.set_instance_shader_parameter(&"lit", light)
	return view


func _hang(node_name: String, mesh: Mesh, part: float) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = node_name
	view.mesh = mesh
	view.material_override = _material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.set_instance_shader_parameter(&"part", part)
	view.set_instance_shader_parameter(&"fade", _fade)
	add_child(view)
	_views.append(view)
	return view


## Las chispas del golpe solar: saltan una vez y se van con la marca.
func _throw_sparks() -> void:
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * SPARK_SIZE
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = SPARK_COLOR
	bit.material = paint
	var sparks := CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.mesh = bit
	sparks.amount = SPARKS
	sparks.lifetime = SPARK_SECONDS
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector3.UP
	sparks.spread = 65.0
	sparks.initial_velocity_min = SPARK_SPEED * 0.45
	sparks.initial_velocity_max = SPARK_SPEED
	sparks.gravity = Vector3(0.0, -16.0, 0.0)
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	sparks.emitting = true
