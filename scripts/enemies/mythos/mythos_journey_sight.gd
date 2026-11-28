class_name MythosJourneySight
extends RefCounted
## La VISTA LIBRE del viaje de Mythos (la usa MythosJourney en sus dos actos):
## junta las mallas del mundo vivo que podrían tapar un plano, esconde la
## decoración chica que cruza la vista mientras dura ese plano y cuenta lo que
## sigue tapando.
## Lo chico (un helecho, un tronco, una piedra) se mide como una esfera y se
## puede esconder. Lo grande (la pirámide, un árbol gigante, una meseta) no
## se esconde: se mide contra sus triángulos de verdad, así una copa ancha
## cuenta solo si de verdad cruza la vista. De dejarlo fuera de los planos se
## ocupa quien los arma; aquí solo se cuenta.

## Grupos de un mapa de etapa de los que cuelga su decoración.
const SCENERY_GROUPS: Array[StringName] = [&"arena_bounds", &"scatter_keepout"]
## Radio, en metros, con que se cuenta un raider que cruza la vista.
const BODY_RADIUS: float = 1.0

## Metros alrededor de cada línea de vista que tienen que quedar libres de lo chico.
var clearance: float = 0.6
## La decoración de más de estos metros de radio no se esconde: se mide entera.
var hide_radius_limit: float = 9.0

## Lo chico: [malla, centro en el mundo, radio].
var _small: Array[Array] = []
## Lo grande: [malla, sus triángulos].
var _large: Array[Array] = []
## Lo que tapó en la última medida (blocking): la ruta de cada malla.
var last_blockers: Array[String] = []
## Lo que el plano en curso escondió, para devolverlo cuando termine.
var _hidden: Array[Node3D] = []
## Los triángulos de cada malla ya medida (por id de su Mesh).
var _triangles: Dictionary[int, TriangleMesh] = {}


## Junta las mallas que cuelgan de `holders`, menos las de `skip` (el jefe,
## los raiders, la propia cinemática). `keep` es un punto sobre el que no se
## esconde nada (los pies de a quien se filma).
func collect(holders: Array[Node], skip: Array[Node], keep: Vector3) -> void:
	clear()
	for holder: Node in holders:
		if holder == null or not is_instance_valid(holder):
			continue
		for node: Node in holder.find_children("*", "MeshInstance3D", true, false):
			var view := node as MeshInstance3D
			if view.mesh == null or not view.is_visible_in_tree() or _skipped(view, skip):
				continue
			var box := view.get_aabb()
			var stretch := view.global_basis.get_scale()
			var radius := maxf(box.size.x, maxf(box.size.y, box.size.z)) * 0.5 \
					* maxf(stretch.x, maxf(stretch.y, stretch.z))
			var center := view.global_transform * box.get_center()
			if radius > hide_radius_limit:
				_large.append([view, _triangles_of(view.mesh)])
			elif center.distance_to(keep) > radius:
				_small.append([view, center, radius])


## Las mallas de un mapa de etapa: las que cuelgan de sus grupos de decoración.
static func stage_holders(tree: SceneTree) -> Array[Node]:
	var holders: Array[Node] = []
	for group: StringName in SCENERY_GROUPS:
		holders.append_array(tree.get_nodes_in_group(group))
	return holders


## Esconde lo chico que cruza la vista entre algún punto de `eyes` y alguno de
## `targets`. Lo que queda lejos de la caja que los envuelve a todos ni se mide.
func hide_crossing(eyes: Array[Vector3], targets: Array[Vector3]) -> void:
	var span := AABB(eyes[0] if not eyes.is_empty() else Vector3.ZERO, Vector3.ZERO)
	for point: Vector3 in eyes + targets:
		span = span.expand(point)
	for entry: Array in _small:
		var view := entry[0] as MeshInstance3D
		if not is_instance_valid(view) or not view.visible:
			continue
		if not span.grow(float(entry[2]) + clearance).has_point(entry[1]):
			continue
		if crosses(entry[1], float(entry[2]), eyes, targets):
			view.visible = false
			_hidden.append(view)


## Cuántas cosas tapan la vista entre `eyes` y `targets`: lo chico que quedó a
## la vista y cruza, lo grande cuyos triángulos corta alguna línea, y los
## raiders de `bodies` que se cruzan.
func blocking(eyes: Array[Vector3], targets: Array[Vector3], bodies: Array[Node3D]) -> int:
	var count := 0
	last_blockers.clear()
	for entry: Array in _small:
		var view := entry[0] as MeshInstance3D
		if is_instance_valid(view) and view.visible \
				and crosses(entry[1], float(entry[2]), eyes, targets):
			count += 1
			last_blockers.append(String(view.get_path()))
	for entry: Array in _large:
		if _large_cuts(entry, eyes, targets):
			count += 1
			last_blockers.append(String((entry[0] as Node).get_path()))
	for body: Node3D in bodies:
		if is_instance_valid(body) and crosses(body.global_position + Vector3.UP * BODY_RADIUS,
				BODY_RADIUS, eyes, targets):
			count += 1
	return count


## Cuánto de lo grande (lo que no se esconde) tapa la vista entre `eyes` y `targets`.
func large_blocking(eyes: Array[Vector3], targets: Array[Vector3]) -> int:
	var count := 0
	for entry: Array in _large:
		if _large_cuts(entry, eyes, targets):
			count += 1
	return count


## Devuelve a la vista lo que el plano anterior escondió.
func show_hidden() -> void:
	for node: Node3D in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()


func hidden_count() -> int:
	return _hidden.size()


## Suelta todo: lo escondido vuelve y lo juntado se olvida (los triángulos
## medidos quedan para el próximo plano).
func clear() -> void:
	show_hidden()
	_small.clear()
	_large.clear()


## True si una esfera de `radius` metros en `center` queda a menos de
## `clearance` de alguna línea entre un punto de `eyes` y uno de `targets`.
func crosses(center: Vector3, radius: float, eyes: Array[Vector3],
		targets: Array[Vector3]) -> bool:
	var reach := radius + clearance
	for eye: Vector3 in eyes:
		for target: Vector3 in targets:
			var line := target - eye
			var along := clampf((center - eye).dot(line) / maxf(line.length_squared(), 0.0001),
					0.0, 1.0)
			if center.distance_to(eye + line * along) < reach:
				return true
	return false


# --- privados ---------------------------------------------------------------------

## True si alguna línea de vista corta un triángulo de la malla grande de
## `entry`. Antes descarta, con la esfera que envuelve la malla, las líneas
## que le pasan lejos: es lo que deja medir varios lados en un frame.
func _large_cuts(entry: Array, eyes: Array[Vector3], targets: Array[Vector3]) -> bool:
	var view := entry[0] as MeshInstance3D
	if not is_instance_valid(view) or not view.is_visible_in_tree():
		return false
	var box := view.get_aabb()
	var stretch := view.global_basis.get_scale()
	var bound := box.size.length() * 0.5 * maxf(stretch.x, maxf(stretch.y, stretch.z))
	if not crosses(view.global_transform * box.get_center(), bound, eyes, targets):
		return false
	return _cuts(view, entry[1] as TriangleMesh, eyes, targets)


## True si alguna línea de vista corta un triángulo de `view`.
func _cuts(view: MeshInstance3D, triangles: TriangleMesh, eyes: Array[Vector3],
		targets: Array[Vector3]) -> bool:
	if triangles == null:
		return false
	var to_local := view.global_transform.affine_inverse()
	for eye: Vector3 in eyes:
		for target: Vector3 in targets:
			if not triangles.intersect_segment(to_local * eye, to_local * target).is_empty():
				return true
	return false


func _triangles_of(mesh: Mesh) -> TriangleMesh:
	var id := mesh.get_instance_id()
	if not _triangles.has(id):
		_triangles[id] = mesh.generate_triangle_mesh()
	return _triangles[id]


func _skipped(view: Node, skip: Array[Node]) -> bool:
	for node: Node in skip:
		if node != null and is_instance_valid(node) and (node == view or node.is_ancestor_of(view)):
			return true
	return false
