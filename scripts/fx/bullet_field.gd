class_name BulletField
extends Node3D
## El campo de proyectiles de un jefe: cientos de orbes y dardos de fuego que
## vuelan en línea recta, dibujados en UNA llamada (un MultiMesh cuyo shader
## mueve cada proyectil, assets/shaders/bullet_field.gdshader) y golpeados
## aquí con cuentas simples, sin un nodo ni un área de física por proyectil.
## Lo usan los ataques de patrón de Mythos (anillos, cortinas, espirales) y
## los de burbujas de la Langosta Azul, con su propio aspecto: BulletField.of()
## recibe la ruta del shader que los dibuja y los valores de sus uniforms.
##
## Cada proyectil sale de un punto a ras de suelo, vuela FLIGHT_HEIGHT metros
## sobre él y lleva debajo una marca en el suelo del tamaño de lo que golpea.
## Daña al primer raider en pie que toca y desaparece; también desaparece al
## entrar en una cobertura de la arena (BossField), al chocar con una subida
## del terreno o cuando se le acaba el alcance. Con el «Tiempo detenido»
## queda colgado en el aire y no golpea (`frozen`, grupo FREEZE_GROUP).
## El campo cuelga de la arena viva (muere con ella) y es de quien lo pidió:
## BulletField.of(jefe). clear() apaga todo lo suyo.
## Ninguna escena usa este script: se crea con of().

## Forma del proyectil: orbe redondo o dardo que se estira hacia donde va.
enum Style { ORB, DART }

# --- Edita aquí ---------------------------------------------------------------
## Shader que dibuja y mueve los proyectiles (sus colores se editan ahí).
const SHADER_PATH := "res://assets/shaders/bullet_field.gdshader"
## Proyectiles vivos a la vez, como mucho (los que no caben no salen).
const CAPACITY: int = 900
## Metros sobre el suelo a los que vuelan.
const FLIGHT_HEIGHT: float = 1.15
## Radio del cuerpo de un raider y altura de su pecho, en metros.
const RAIDER_RADIUS: float = 0.4
const RAIDER_CHEST: float = 0.9
## Metros de diferencia de altura con el pecho del raider hasta los que
## golpea: el proyectil normal (no se salta) y el que se puede saltar.
const TALL_WINDOW: float = 2.6
const LOW_WINDOW: float = 0.95
## Cada cuántas pasadas se mira si un proyectil entró en una cobertura o chocó con el terreno.
const WORLD_EVERY: int = 2
## Metros que el terreno puede subir bajo un proyectil antes de apagarlo.
const TERRAIN_RISE: float = 0.8
## Radio del volumen en que se dibuja, en metros (más que cualquier arena).
const DRAW_REACH: float = 400.0
# -------------------------------------------------------------------------------

## Grupo de los campos (contrato por nombre: lo leen el harness y el jefe).
const GROUP := &"bullet_fields"
## Grupo de lo que el «Tiempo detenido» deja colgado con su bandera `frozen`.
const FREEZE_GROUP := &"time_stop_hangs"
## Floats por proyectil en el buffer del MultiMesh (una matriz de 3x4).
const STRIDE: int = 12

## Quién dispara: el atacante de cada golpe (Reflejo y las espinas se lo devuelven).
var launcher: Node3D = null
## Shader que lo dibuja y valores de sus uniforms (los pone of() al crearlo).
var look: String = SHADER_PATH
var look_settings: Dictionary = {}
## Lo marca EnemySpawner.freeze_enemies: todo queda quieto en el aire y nada golpea.
var frozen: bool = false

var _count: int = 0
var _time: float = 0.0
var _pass: int = 0
var _dirty: bool = false
## Lo que el shader necesita de cada proyectil, en el orden del MultiMesh.
var _buffer := PackedFloat32Array()
## Lo que solo usa la CPU: radio de golpe al cuadrado, ventana de altura y daño.
var _reach := PackedFloat32Array()
var _window := PackedFloat32Array()
var _damage := PackedFloat32Array()
var _multimesh: MultiMesh = null
var _material: ShaderMaterial = null
var _field: BossField = null
var _terrain: Terrain = null
## Las coberturas de la arena: el círculo que envuelve a cada una (centro y
## radio al cuadrado) y su contorno. Se arman en el primer disparo.
var _covers_read: bool = false
var _cover_x := PackedFloat32Array()
var _cover_z := PackedFloat32Array()
var _cover_reach := PackedFloat32Array()
var _cover_outlines: Array[PackedVector2Array] = []


## El campo de `owner_boss` en la arena viva; lo crea la primera vez, con
## el shader `shader_path` y esos valores de sus uniforms (`settings`).
static func of(owner_boss: Node3D, shader_path: String = SHADER_PATH,
		settings: Dictionary = {}) -> BulletField:
	var found := existing(owner_boss)
	if found != null:
		return found
	var tree := owner_boss.get_tree()
	var field := BulletField.new()
	field.name = "BulletField"
	field.launcher = owner_boss
	field.look = shader_path
	field.look_settings = settings
	var parent := RunRoot.stage_parent(tree)
	if parent == null:
		parent = owner_boss.get_parent()
	parent.add_child(field)
	return field


## El campo de `owner_boss` si ya existe, o null (sin crearlo).
static func existing(owner_boss: Node3D) -> BulletField:
	if owner_boss == null or not owner_boss.is_inside_tree():
		return null
	for node: Node in owner_boss.get_tree().get_nodes_in_group(GROUP):
		var found := node as BulletField
		if found != null and found.launcher == owner_boss and not found.is_queued_for_deletion():
			return found
	return null


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(FREEZE_GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_buffer.resize(CAPACITY * STRIDE)
	_reach.resize(CAPACITY)
	_window.resize(CAPACITY)
	_damage.resize(CAPACITY)
	_field = get_tree().get_first_node_in_group(&"arena_bounds") as BossField
	_terrain = Terrain.find(get_tree())
	_build_view()


func _process(_delta: float) -> void:
	if _material == null:
		return
	if _dirty:
		_dirty = false
		_multimesh.buffer = _buffer
		_multimesh.visible_instance_count = _count
	# Entre dos pasos de física el reloj sigue corriendo: el vuelo se ve parejo.
	var ahead := 0.0 if frozen else Engine.get_physics_interpolation_fraction() \
			* get_physics_process_delta_time()
	_material.set_shader_parameter(&"field_time", _time + ahead)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(launcher):
		queue_free()
		return
	if frozen:
		return
	_time += delta
	if _count > 0:
		_sweep()
	elif _time > 60.0:
		# Vacío: el reloj vuelve a cero, así los tiempos siguen chicos y exactos.
		_time = 0.0


## Proyectiles vivos ahora.
func count() -> int:
	return _count


## Dispara un proyectil desde `from` (a ras de suelo) hacia `heading`, a
## `speed` metros por segundo, hasta `reach` metros. `radius` es su tamaño y
## lo que golpea; con `jumpable` pasa bajo un raider que salta. `delay` lo
## deja esperando ese tiempo donde nace y `accel` le cambia la velocidad
## (metros por segundo cada segundo). `tone` 1 lo pinta del color alterno
## (los apuntados) y `early` lo muestra latiendo mientras espera.
func shoot(from: Vector3, heading: Vector3, speed: float, damage: float, radius: float,
		reach: float, style: Style = Style.ORB, jumpable: bool = false, delay: float = 0.0,
		accel: float = 0.0, tone: float = 0.0, early: bool = false) -> void:
	if _count >= CAPACITY or _multimesh == null:
		return
	if not _covers_read:
		_read_covers()
	var flat := Vector2(heading.x, heading.z)
	if flat.length_squared() < 0.000001:
		return
	flat = flat.normalized()
	var index := _count
	var at := index * STRIDE
	var kind := float(style) + (2.0 if early else 0.0)
	# Fila a fila: (base.x.x, base.y.x, base.z.x, origen.x, …) con
	# base.x = (rumbo.x, rumbo.z, velocidad), base.y = (arranque, aceleración,
	# vida) y base.z = (radio, clase, tono).
	_buffer[at] = flat.x
	_buffer[at + 1] = _time + delay
	_buffer[at + 2] = radius
	_buffer[at + 3] = from.x
	_buffer[at + 4] = flat.y
	_buffer[at + 5] = accel
	_buffer[at + 6] = kind
	_buffer[at + 7] = from.y + FLIGHT_HEIGHT
	_buffer[at + 8] = speed
	_buffer[at + 9] = _flight_seconds(speed, accel, reach)
	_buffer[at + 10] = tone
	_buffer[at + 11] = from.z
	var touch := radius + RAIDER_RADIUS
	_reach[index] = touch * touch
	_window[index] = LOW_WINDOW if jumpable else TALL_WINDOW
	_damage[index] = damage
	_count += 1
	_dirty = true


## Anillo de `count` proyectiles que se abre desde `center`. `gaps` son
## huecos: pares (ángulo del centro del hueco en radianes, ancho en radianes)
## dentro de los que no sale ninguno. `turn` gira el anillo entero.
func ring(center: Vector3, count: int, speed: float, damage: float, radius: float,
		reach: float, turn: float = 0.0, gaps: PackedVector2Array = PackedVector2Array(),
		style: Style = Style.ORB, jumpable: bool = false, accel: float = 0.0) -> void:
	for index: int in maxi(count, 1):
		var angle := turn + TAU * float(index) / float(maxi(count, 1))
		if _in_gap(angle, gaps):
			continue
		shoot(center, Vector3(cos(angle), 0.0, sin(angle)), speed, damage, radius, reach, style,
				jumpable, 0.0, accel)


## Abanico de `count` proyectiles desde `from` alrededor de `heading`,
## abierto `spread` radianes.
func fan(from: Vector3, heading: Vector3, count: int, spread: float, speed: float,
		damage: float, radius: float, reach: float, style: Style = Style.DART,
		jumpable: bool = true, tone: float = 1.0) -> void:
	var base := atan2(heading.z, heading.x)
	var step := spread / float(maxi(count - 1, 1))
	for index: int in maxi(count, 1):
		var angle := base + (float(index) - float(count - 1) * 0.5) * step
		shoot(from, Vector3(cos(angle), 0.0, sin(angle)), speed, damage, radius, reach, style,
				jumpable, 0.0, 0.0, tone)


## Apaga todos los proyectiles del campo.
func clear() -> void:
	_count = 0
	_dirty = true


# --- privados ---------------------------------------------------------------------

## Una pasada: la mitad de los proyectiles por paso de física (un proyectil
## avanza menos que su radio entre dos pasadas). Apaga los que terminaron su
## vuelo, golpea a los raiders en pie y, cada WORLD_EVERY pasadas, mira las
## coberturas y el terreno.
func _sweep() -> void:
	_pass += 1
	var spots := PackedVector3Array()
	var healths: Array[Health] = []
	for player: Node3D in Coop.alive_players(get_tree()):
		var health := Health.find_in(player)
		if health != null and not health.is_dead:
			spots.append(player.global_position + Vector3.UP * RAIDER_CHEST)
			healths.append(health)
	var targets := spots.size()
	var now := _time
	var world_turn := (_pass >> 1) % WORLD_EVERY
	var index := _count - 1
	if (index & 1) != (_pass & 1):
		index -= 1
	while index >= 0:
		var at := index * STRIDE
		var age := now - _buffer[at + 1]
		if age < 0.0:
			index -= 2
			continue
		if age >= _buffer[at + 9]:
			_remove(index)
			index -= 2
			continue
		var travel := (_buffer[at + 8] + 0.5 * _buffer[at + 5] * age) * age
		var x := _buffer[at + 3] + _buffer[at] * travel
		var z := _buffer[at + 11] + _buffer[at + 4] * travel
		var y := _buffer[at + 7]
		var spent := false
		for target: int in targets:
			var spot := spots[target]
			var dx := x - spot.x
			var dz := z - spot.z
			if dx * dx + dz * dz <= _reach[index] and absf(y - spot.y) <= _window[index]:
				healths[target].take_damage(_damage[index], false, launcher)
				spent = true
				break
		if not spent and (index >> 1) % WORLD_EVERY == world_turn:
			spent = _blocked(x, y, z)
		if spent:
			_remove(index)
		index -= 2


## True si en ese punto el proyectil entró en una cobertura o, en un mapa
## con relieve, chocó con una subida del terreno (el piso de una arena de
## jefe es plano: ahí no se mira).
func _blocked(x: float, y: float, z: float) -> bool:
	for cover: int in _cover_x.size():
		var dx := x - _cover_x[cover]
		var dz := z - _cover_z[cover]
		if dx * dx + dz * dz <= _cover_reach[cover] \
				and Geometry2D.is_point_in_polygon(Vector2(x, z), _cover_outlines[cover]):
			return true
	return _field == null and _terrain != null and is_instance_valid(_terrain) \
			and _terrain.height_at(x, z) > y - FLIGHT_HEIGHT + TERRAIN_RISE


## Lee las huellas de las coberturas de la arena (si es el campo de un jefe).
func _read_covers() -> void:
	_covers_read = true
	if _field == null or not is_instance_valid(_field):
		return
	for outline: PackedVector2Array in _field.cover_outlines():
		if outline.size() < 3:
			continue
		var middle := Vector2.ZERO
		for corner: Vector2 in outline:
			middle += corner / float(outline.size())
		var reach := 0.0
		for corner: Vector2 in outline:
			reach = maxf(reach, corner.distance_squared_to(middle))
		_cover_x.append(middle.x)
		_cover_z.append(middle.y)
		_cover_reach.append(reach)
		_cover_outlines.append(outline)


## Saca el proyectil `index`: el último ocupa su lugar.
func _remove(index: int) -> void:
	var last := _count - 1
	if index != last:
		var from := last * STRIDE
		var to := index * STRIDE
		for offset: int in STRIDE:
			_buffer[to + offset] = _buffer[from + offset]
		_reach[index] = _reach[last]
		_window[index] = _window[last]
		_damage[index] = _damage[last]
	_count = last
	_dirty = true


## Segundos que tarda en recorrer `reach` metros (o en frenarse del todo).
func _flight_seconds(speed: float, accel: float, reach: float) -> float:
	if absf(accel) < 0.001:
		return reach / maxf(speed, 0.01)
	var inside := speed * speed + 2.0 * accel * reach
	if inside < 0.0:
		return -speed / accel
	return (-speed + sqrt(inside)) / accel


func _in_gap(angle: float, gaps: PackedVector2Array) -> bool:
	for gap: Vector2 in gaps:
		if absf(angle_difference(angle, gap.x)) <= gap.y * 0.5:
			return true
	return false


## El MultiMesh: dos cuadrados por proyectil (él y su marca en el suelo).
func _build_view() -> void:
	var shader := load(look) as Shader
	if shader == null:
		push_warning("BulletField: missing shader %s" % look)
		return
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter(&"flight_height", FLIGHT_HEIGHT)
	for key: Variant in look_settings:
		_material.set_shader_parameter(StringName(str(key)), look_settings[key])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var parts := PackedVector2Array()
	var indices := PackedInt32Array()
	for part: int in 2:
		var first := vertices.size()
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5),
				Vector2(-0.5, 0.5)]:
			vertices.append(Vector3(corner.x, corner.y, 0.0))
			uvs.append(corner + Vector2(0.5, 0.5))
			parts.append(Vector2(float(part), 0.0))
		indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2,
				first + 3]))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = parts
	arrays[Mesh.ARRAY_INDEX] = indices
	var quad := ArrayMesh.new()
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	quad.surface_set_material(0, _material)
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.mesh = quad
	_multimesh.instance_count = CAPACITY
	_multimesh.visible_instance_count = 0
	_multimesh.custom_aabb = AABB(Vector3.ONE * -DRAW_REACH, Vector3.ONE * DRAW_REACH * 2.0)
	var view := MultiMeshInstance3D.new()
	view.name = "Bullets"
	view.multimesh = _multimesh
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
