class_name SeaMine
extends Node3D
## Una mina del cementerio de barcos (scenes/enemies/blue_lobster/SeaMine.tscn):
## una esfera de hierro oxidado con púas que flota anclada a la arena por su
## cadena, se mece despacio y lleva una banda y una luz DORADAS que laten con
## el pulso de la canción (lo dorado es del jugador). Baja desde lo alto al
## aparecer. Las pone y las hace estallar LobsterMines: este nodo solo sabe
## verse, mecerse, dejarse arrastrar y estallar. No le hace nada a los
## raiders: es lo que el equipo usa contra la langosta.
## Su forma se arma en código en su _ready (primitivas que comparten dos
## materiales), como las piezas de la arena.

## Grupo de las minas vivas (lo lee el harness).
const GROUP := &"sea_mines"

@export_group("Forma")
## Radio de la esfera, en metros.
@export var radius: float = 0.95
## Metros del centro de la esfera sobre la arena.
@export var float_height: float = 1.6
## Púas alrededor de la esfera y su largo, en metros.
@export var spikes: int = 10
@export var spike_length: float = 0.4
## Grosor de la cadena, en metros.
@export var chain_radius: float = 0.05
## Lado del bloque que la ancla a la arena, en metros.
@export var anchor_size: float = 0.8
## Radio del aro dorado que la marca sobre la arena, en metros (0 = sin aro): se ve de lejos.
@export var floor_ring_radius: float = 1.6

@export_group("Colores")
## Hierro oxidado de la esfera, las púas y la cadena.
@export var rust_color: Color = Color(0.62, 0.32, 0.16)
## Brillo del hierro bajo la luz del mar (0 = mate).
@export_range(0.0, 1.0) var rust_metallic: float = 0.55
## Material de la banda y la luz doradas (late con el pulso).
@export var glow_material: ShaderMaterial = preload("res://assets/materials/sea_mine_glow.tres")

@export_group("Movimiento")
## Metros que sube y baja al mecerse, y segundos de cada vaivén.
@export var bob_metres: float = 0.14
@export var bob_seconds: float = 2.6
## Metros desde los que baja al aparecer y segundos que tarda.
@export var drop_height: float = 14.0
@export var drop_seconds: float = 1.6
## Sonido al llegar abajo (fila de Sfx.SOUND_LIBRARY).
@export var drop_sfx: StringName = &"sea_mine_drop"
## Giro de la mina mientras flota, en radianes por segundo.
@export var spin_speed: float = 0.3
## Segundos que tarda en hundirse cuando se va sin estallar.
@export var sink_seconds: float = 0.6

var _float: Node3D = null
var _chain: MeshInstance3D = null
var _drop_left: float = 0.0
var _phase: float = 0.0
var _gone: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_phase = randf() * TAU
	_build()
	_drop_left = drop_seconds
	_place_float(drop_height)


func _process(delta: float) -> void:
	if _gone:
		return
	_phase += TAU * delta / maxf(bob_seconds, 0.1)
	if _drop_left > 0.0:
		_drop_left -= delta
		var t := 1.0 - clampf(_drop_left / maxf(drop_seconds, 0.01), 0.0, 1.0)
		_place_float(lerpf(drop_height, 0.0, 1.0 - pow(1.0 - t, 3.0)))
		if _drop_left <= 0.0:
			Sfx.play(drop_sfx)
		return
	_place_float(sin(_phase) * bob_metres)
	_float.rotation.y += delta * spin_speed


## True si ya llegó abajo y sigue entera: solo así puede estallar.
func is_armed() -> bool:
	return not _gone and _drop_left <= 0.0


## Centro de la esfera, en el mundo.
func core() -> Vector3:
	return _float.global_position if _float != null else global_position


## La arrastra una corriente (el Remolino): se desliza por la arena con su ancla.
func drift(by: Vector3) -> void:
	if _gone:
		return
	global_position += Vector3(by.x, 0.0, by.z)


## Estalla: desaparece ya (el estallido lo dibuja quien la hizo estallar) y se
## libera en el frame siguiente.
func explode() -> void:
	if _gone:
		return
	_gone = true
	remove_from_group(GROUP)
	visible = false
	queue_free()


## Se va sin estallar (la langosta murió): se hunde de a poco y se libera.
func sink_away() -> void:
	if _gone:
		return
	_gone = true
	remove_from_group(GROUP)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, sink_seconds)
	tween.tween_callback(queue_free)


# --- privados ---------------------------------------------------------------------

func _place_float(extra: float) -> void:
	if _float == null:
		return
	_float.position.y = float_height + extra
	if _chain != null:
		var top := maxf(_float.position.y - radius, 0.1)
		_chain.scale = Vector3(1.0, top, 1.0)
		_chain.position.y = top * 0.5


func _build() -> void:
	var rust := StandardMaterial3D.new()
	rust.albedo_color = rust_color
	rust.metallic = rust_metallic
	rust.roughness = 0.75
	_float = Node3D.new()
	_float.name = "Float"
	add_child(_float)
	_build_float(rust)
	_build_anchor(rust)


## La esfera con sus púas, la banda dorada y la luz de arriba (lo que se mece).
func _build_float(rust: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 14
	sphere.rings = 8
	_add_mesh(_float, sphere, rust, Transform3D.IDENTITY)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius * 0.16
	cone.height = spike_length
	cone.radial_segments = 6
	cone.rings = 1
	for index: int in maxi(spikes, 0):
		var dir := _fibonacci(index, maxi(spikes, 1))
		var basis := Basis(Quaternion(Vector3.UP, dir))
		var at := dir * (radius + spike_length * 0.4)
		_add_mesh(_float, cone, rust, Transform3D(basis, at))
	var band := TorusMesh.new()
	band.inner_radius = radius * 0.96
	band.outer_radius = radius * 1.1
	band.rings = 16
	band.ring_segments = 6
	_add_mesh(_float, band, glow_material, Transform3D.IDENTITY)
	var lamp := SphereMesh.new()
	lamp.radius = radius * 0.2
	lamp.height = radius * 0.4
	lamp.radial_segments = 8
	lamp.rings = 4
	var light := _add_mesh(_float, lamp, glow_material,
			Transform3D(Basis.IDENTITY, Vector3.UP * radius * 0.98))
	light.set_instance_shader_parameter(&"blink", 1.0)


## La cadena, el bloque que la ancla y el aro dorado sobre la arena.
func _build_anchor(rust: Material) -> void:
	var link := CylinderMesh.new()
	link.top_radius = chain_radius
	link.bottom_radius = chain_radius
	link.height = 1.0
	link.radial_segments = 5
	link.rings = 1
	_chain = _add_mesh(self, link, rust, Transform3D.IDENTITY)
	var block := BoxMesh.new()
	block.size = Vector3(anchor_size, anchor_size * 0.5, anchor_size)
	_add_mesh(self, block, rust, Transform3D(Basis.IDENTITY, Vector3.UP * anchor_size * 0.2))
	if floor_ring_radius > 0.0:
		var ring := TorusMesh.new()
		ring.inner_radius = floor_ring_radius * 0.88
		ring.outer_radius = floor_ring_radius
		ring.rings = 24
		ring.ring_segments = 4
		_add_mesh(self, ring, glow_material, Transform3D(Basis.IDENTITY.scaled(
				Vector3(1.0, 0.15, 1.0)), Vector3.UP * 0.04))


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material,
		place: Transform3D) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.transform = place
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return view


## Dirección `index` de `count` repartidas parejas sobre una esfera.
func _fibonacci(index: int, count: int) -> Vector3:
	var y := 1.0 - (float(index) + 0.5) / float(count) * 2.0
	var ring := sqrt(maxf(1.0 - y * y, 0.0))
	var angle := float(index) * 2.39996
	return Vector3(cos(angle) * ring, y, sin(angle) * ring)
