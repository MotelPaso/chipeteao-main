class_name PlazaFloor
extends Node3D
## El piso de la plaza del Templo del sol: una sola malla de losas de piedra
## irregulares, casi cuadradas, con juntas oscuras entre ellas. Algunas losas
## tienen musgo, otras están partidas y alguna falta (se ve la tierra); hay
## musgo en las juntas, más hacia el borde. En el centro, un sol de mosaico
## (PlazaEmblem, en plaza_floor/) y desde él, calles de procesión de losas más
## claras y gastadas hacia el norte (la pirámide), el sur (la puerta), el este
## y el oeste. El borde es un anillo de piedras más oscuras.
##
## Va en el origen y no choca con nada: lo que se pisa es el suelo del
## Terrain, que el piso sigue (si es plano, la capa de juntas es un solo
## disco). Las losas quedan bajas a propósito: los avisos de ataque de los
## jefes se dibujan a 4-7 cm del suelo y tienen que verse encima. Todo se
## arma en _ready desde `shape_seed`. No proyecta sombra (es plano) y arde con
## el infierno de Mythos.

## Lados del disco de juntas.
const JOINT_SIDES: int = 56
## Metros entre anillos de la capa de juntas cuando el suelo no es plano.
const JOINT_RING_STEP: float = 3.0
## Diferencia de altura del suelo, en metros, por debajo de la cual se lo toma por plano.
const FLAT_TOLERANCE: float = 0.004
## Superficie mínima de una losa recortada por un borde, en m².
const MIN_STONE_AREA: float = 0.3
## Hueco de la grieta de una losa partida, en metros.
const CRACK_GAP: float = 0.04
## Largo de cada piedra del anillo del borde, en metros.
const EDGE_STONE_LENGTH: float = 2.2
## Piedrita suelta donde falta una losa: probabilidad (0-1) y tamaño mínimo y máximo, en metros.
const PEBBLE_CHANCE: float = 0.4
const PEBBLE_SIZE := Vector2(0.1, 0.18)

@export_group("Piso")
## Semilla del piso: la misma semilla da las mismas losas.
@export var shape_seed: int = 0
## Radio del piso, en metros.
@export var radius: float = 51.5
## Ancho del anillo de piedras del borde, en metros.
@export var edge_width: float = 1.1
## Altura media de la cara de las losas sobre el suelo, en metros. Baja: los avisos de ataque (a 4-7 cm) se dibujan encima.
@export var floor_height: float = 0.03
## Cuánto sube o baja cada losa al azar, en metros.
@export var stone_height_jitter: float = 0.007
## Cuánto se ladea cada losa: metros que sube o baja como mucho una esquina.
@export var stone_tilt: float = 0.008

@export_group("Losas")
## Lado mínimo de una losa, en metros.
@export_range(0.5, 5.0, 0.05) var stone_size_min: float = 1.4
## Lado máximo de una losa, en metros.
@export_range(0.5, 5.0, 0.05) var stone_size_max: float = 1.9
## Ancho de la junta entre losas, en metros.
@export var joint_width: float = 0.08
## Cuánto puede meterse cada esquina de una losa, en metros (más = losas más irregulares y juntas más anchas).
@export var irregularity: float = 0.1
## Probabilidad de que una losa tenga musgo (0-1).
@export_range(0.0, 1.0) var mossy_chance: float = 0.07
## Probabilidad de que una losa esté partida (0-1).
@export_range(0.0, 1.0) var cracked_chance: float = 0.07
## Probabilidad de que falte una losa y se vea la tierra (0-1).
@export_range(0.0, 1.0) var missing_chance: float = 0.035
## Manchas de musgo en las juntas (más cerca del borde).
@export_range(0, 400) var moss_patches: int = 140

@export_group("Sol del centro")
## Radio del sol de mosaico del centro, en metros.
@export var emblem_radius: float = 7.0
## Rayos del sol.
@export_range(4, 32) var emblem_rays: int = 12

@export_group("Calles de procesión")
## Hacia dónde sale cada calle desde el sol, en el plano (X, Z): (0, -1) es el norte (la pirámide), (0, 1) el sur (la puerta).
@export var strip_directions: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0),
		Vector2(-1, 0)]
## Ancho de cada calle, en metros.
@export var strip_width: float = 6.0
## Cuánto más claras y gastadas son sus losas (0 = como las demás, 1 = del todo).
@export_range(0.0, 1.0) var strip_wear: float = 0.75

@export_group("Colores")
## Piedra de las losas.
@export var stone_color: Color = Color(0.62, 0.58, 0.5)
## Piedra gastada de las calles de procesión.
@export var worn_color: Color = Color(0.8, 0.76, 0.66)
## Juntas.
@export var joint_color: Color = Color(0.2, 0.19, 0.17)
## Piedras del anillo del borde.
@export var edge_color: Color = Color(0.5, 0.46, 0.4)
## Musgo.
@export var moss_color: Color = Color(0.3, 0.45, 0.2)
## Tierra de las losas que faltan.
@export var dirt_color: Color = Color(0.32, 0.23, 0.15)
## Oro del sol del centro.
@export var gold_color: Color = Color(0.93, 0.72, 0.28)
## Rojo fuego del sol del centro.
@export var ember_color: Color = Color(0.86, 0.34, 0.14)
## Piedra clara del sol del centro.
@export var pale_color: Color = Color(0.82, 0.77, 0.66)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _flat: bool = true
var _triangles: int = 0


func _ready() -> void:
	_rng.seed = shape_seed
	_terrain = Terrain.find(get_tree())
	if _terrain != null:
		_terrain.ensure_built()
	_flat = _ground_is_flat()
	var mesh := LowPolyMesh.new(shape_seed)
	_build_joints(mesh)
	_build_edge(mesh)
	PlazaEmblem.new(self, mesh, _rng).build()
	_build_paving(mesh)
	_build_moss(mesh)
	_triangles = mesh.face_count()
	var view := mesh.instance("Paving")
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	TempleKit.dress_stone(self)


## Triángulos de la malla (para quien mide el costo de la arena).
func triangle_count() -> int:
	return _triangles


## Altura del suelo en el punto local (x, z), relativa al piso (0 sin Terrain).
func ground_at(x: float, z: float) -> float:
	if _terrain == null or not is_inside_tree():
		return 0.0
	var spot := to_global(Vector3(x, 0.0, z))
	return _terrain.height_at(spot.x, spot.z) - global_position.y


## El punto (X, Z) a `reach` metros del centro en el ángulo `theta` (radianes).
static func polar(theta: float, reach: float) -> Vector2:
	return Vector2(cos(theta), sin(theta)) * reach


## Una losa de cuatro esquinas (X, Z) a la altura del piso más `raise`, con su
## propio alto y ladeo al azar (menos en lo gastado: `smooth` de 0 a 1). Sigue
## el suelo en cada esquina.
func stone(mesh: LowPolyMesh, corners: PackedVector2Array, color: Color, raise: float,
		smooth: float = 0.0) -> void:
	var center := Vector2.ZERO
	for corner: Vector2 in corners:
		center += corner * 0.25
	var keep := 1.0 - smooth * 0.6
	var lift := floor_height + raise \
			+ _rng.randf_range(-stone_height_jitter, stone_height_jitter) * keep
	# El ladeo de las dos direcciones juntas no pasa de stone_tilt en ninguna esquina.
	var tilt_x := _rng.randf_range(-stone_tilt, stone_tilt) * keep
	var tilt_z := _rng.randf_range(-1.0, 1.0) * maxf(stone_tilt * keep - absf(tilt_x), 0.0)
	var half := Vector2(0.01, 0.01)
	for corner: Vector2 in corners:
		half = half.max((corner - center).abs())
	var points := PackedVector3Array()
	for corner: Vector2 in corners:
		var lean := (corner - center) / half
		points.append(Vector3(corner.x, ground_at(corner.x, corner.y) + lift + tilt_x * lean.x
				+ tilt_z * lean.y, corner.y))
	mesh.plate(points[0], points[1], points[2], points[3], color, Vector3(center.x, -10.0, center.y))


## Una losa con esquinas dadas en (ángulo, radio), con media junta de margen
## alrededor: las del anillo del borde y las del sol del centro.
func polar_stone(mesh: LowPolyMesh, corners: Array[Vector2], color: Color, raise: float) -> void:
	var flat := PackedVector2Array()
	for corner: Vector2 in corners:
		flat.append(polar(corner.x, corner.y))
	stone(mesh, _inset(flat, joint_width * 0.5), color, raise)


## Lo más bajo que llega la cara de una losa sobre el suelo: la capa de
## juntas, el musgo de las juntas y la tierra van por debajo, en ese orden.
func _stone_floor() -> float:
	return maxf(floor_height - stone_height_jitter - stone_tilt, 0.01)


## True si el suelo bajo el piso tiene la misma altura en todas partes.
func _ground_is_flat() -> bool:
	if _terrain == null:
		return true
	var first := ground_at(0.0, 0.0)
	for ring in 6:
		for index in 12:
			var spot := polar(TAU * float(index) / 12.0, radius * float(ring + 1) / 6.0)
			if absf(ground_at(spot.x, spot.y) - first) > FLAT_TOLERANCE:
				return false
	return true


## La capa oscura de las juntas, bajo las losas: un disco si el suelo es
## plano; si no, anillos que siguen el suelo.
func _build_joints(mesh: LowPolyMesh) -> void:
	mesh.role = TempleKit.ROLE_CHANNEL
	_lay_joints(mesh)
	mesh.role = TempleKit.ROLE_PLAIN


func _lay_joints(mesh: LowPolyMesh) -> void:
	var lift := _stone_floor() * 0.5
	var reach := radius + 0.05
	if _flat:
		var y := ground_at(0.0, 0.0) + lift
		var rim := PackedVector3Array()
		for index in JOINT_SIDES:
			var spot := polar(TAU * float(index) / float(JOINT_SIDES), reach)
			rim.append(Vector3(spot.x, y, spot.y))
		mesh.cap(rim, joint_color, Vector3(0.0, y - 1.0, 0.0))
		return
	var rings := ceili(reach / JOINT_RING_STEP)
	var previous := PackedVector3Array()
	for ring in rings + 1:
		var points := PackedVector3Array()
		for index in JOINT_SIDES:
			var spot := polar(TAU * float(index) / float(JOINT_SIDES), reach * float(ring) / float(rings))
			points.append(Vector3(spot.x, ground_at(spot.x, spot.y) + lift, spot.y))
		if ring > 0:
			for index in JOINT_SIDES:
				var next := (index + 1) % JOINT_SIDES
				mesh.plate(previous[index], previous[next], points[next], points[index], joint_color,
						(previous[index] + points[next]) * 0.5 + Vector3.DOWN)
		previous = points


## El anillo de piedras más oscuras del borde del piso, alguna con musgo.
func _build_edge(mesh: LowPolyMesh) -> void:
	var inner := radius - edge_width
	var count := maxi(roundi(TAU * (inner + edge_width * 0.5) / EDGE_STONE_LENGTH), 8)
	var sector := TAU / float(count)
	for index in count:
		var from := sector * float(index)
		var color := edge_color.lerp(joint_color, _rng.randf_range(0.0, 0.2))
		if _rng.randf() < mossy_chance * 2.0:
			color = color.lerp(moss_color, _rng.randf_range(0.25, 0.5))
		polar_stone(mesh, [Vector2(from, inner), Vector2(from + sector, inner),
				Vector2(from + sector, radius), Vector2(from, radius)], color, 0.004)


## Las losas comunes, en filas de fondo al azar con las juntas corridas, del
## sol del centro hasta el anillo del borde.
func _build_paving(mesh: LowPolyMesh) -> void:
	var inner := emblem_radius + joint_width * 0.5
	var outer := radius - edge_width - joint_width * 0.5
	var z := -outer
	while z < outer:
		var depth := _rng.randf_range(stone_size_min, stone_size_max)
		var x := -outer - _rng.randf_range(0.0, stone_size_max)
		while x < outer:
			var width := _rng.randf_range(stone_size_min, stone_size_max)
			_lay_stone(mesh, Rect2(x, z, width, depth), inner, outer)
			x += width
		z += depth


## Una losa en la celda `cell` (X, Z): se achica media junta por lado, cada
## esquina se mete un poco al azar y lo que cae fuera del anillo entre
## `inner` y `outer` se recorta contra él. Alguna falta (queda la tierra) o
## está partida; en las calles, son más claras y no tienen musgo.
func _lay_stone(mesh: LowPolyMesh, cell: Rect2, inner: float, outer: float) -> void:
	var box := cell.grow(-joint_width * 0.5)
	var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
			Vector2(box.position.x, box.end.y)])
	var all_out := true
	var all_in := true
	for index in 4:
		var toward := (box.get_center() - corners[index]).sign()
		corners[index] += toward * Vector2(_rng.randf(), _rng.randf()) * irregularity
		all_out = all_out and corners[index].length() > outer
		all_in = all_in and corners[index].length() < inner + 0.06
	if all_out or all_in:
		return
	# Contra el sol del centro se deja un poco más: el borde recto de una losa
	# no debe montarse sobre la curva de su anillo de afuera.
	for index in 4:
		var reach := corners[index].length()
		if reach > outer:
			corners[index] *= outer / reach
		elif reach < inner + 0.06:
			corners[index] *= (inner + 0.06) / maxf(reach, 0.001)
	if _signed_area(corners) < MIN_STONE_AREA:
		return
	var center := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var wear := _wear(center)
	if _rng.randf() < missing_chance * (1.0 - wear):
		_lay_dirt(mesh, corners, center)
		return
	var color := stone_color.lerp(joint_color if _rng.randf() < 0.5 else worn_color,
			_rng.randf_range(0.0, 0.2)).lerp(worn_color, wear * strip_wear)
	if _rng.randf() < mossy_chance * (1.0 - wear):
		color = color.lerp(moss_color, _rng.randf_range(0.3, 0.6))
	if _rng.randf() < cracked_chance:
		for piece: PackedVector2Array in _crack(corners):
			stone(mesh, piece, color, 0.0, wear)
		return
	stone(mesh, corners, color, 0.0, wear)


## Cuánto pisó la procesión el punto `at` (X, Z): 1 en el medio de una calle,
## 0 fuera de todas. Las calles empiezan en el borde del sol del centro.
func _wear(at: Vector2) -> float:
	var worn := 0.0
	var half := strip_width * 0.5
	for direction: Vector2 in strip_directions:
		var axis := direction.normalized()
		if axis.is_zero_approx() or at.dot(axis) < emblem_radius - 0.5:
			continue
		worn = maxf(worn, 1.0 - smoothstep(half * 0.45, half, absf(at.cross(axis))))
	return worn


## Las dos mitades de una losa partida por una línea entre dos lados opuestos,
## separadas CRACK_GAP metros.
func _crack(corners: PackedVector2Array) -> Array[PackedVector2Array]:
	var first := 0 if _rng.randf() < 0.5 else 1
	var cut := corners[first].lerp(corners[(first + 1) % 4], _rng.randf_range(0.3, 0.7))
	var end := corners[(first + 2) % 4].lerp(corners[(first + 3) % 4], _rng.randf_range(0.3, 0.7))
	var apart := (end - cut).orthogonal().normalized() * CRACK_GAP * 0.5
	if (corners[first] - cut).dot(apart) < 0.0:
		apart = -apart
	return [PackedVector2Array([corners[first], cut + apart, end + apart, corners[(first + 3) % 4]]),
			PackedVector2Array([cut - apart, corners[(first + 1) % 4], corners[(first + 2) % 4],
					end - apart])]


## Donde falta una losa: la tierra, por debajo de las losas, y a veces una
## piedrita suelta.
func _lay_dirt(mesh: LowPolyMesh, corners: PackedVector2Array, center: Vector2) -> void:
	var lift := _stone_floor() * 0.8
	var points := PackedVector3Array()
	for corner: Vector2 in corners:
		points.append(Vector3(corner.x, ground_at(corner.x, corner.y) + lift, corner.y))
	mesh.plate(points[0], points[1], points[2], points[3],
			dirt_color.lerp(moss_color, _rng.randf_range(0.0, 0.3)), Vector3(center.x, -10.0, center.y))
	if _rng.randf() < PEBBLE_CHANCE:
		var size := _rng.randf_range(PEBBLE_SIZE.x, PEBBLE_SIZE.y)
		var at := center + Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3))
		mesh.blob(Vector3(at.x, ground_at(at.x, at.y) + lift + size * 0.2, at.y),
				Vector3(size, size * 0.35, size * 0.8), stone_color.darkened(0.15), 4, 2, 0.15)


## Manchas de musgo en las juntas, debajo de las losas: se ven por las juntas
## y donde falta una losa. Seis de cada diez, cerca del borde; nunca en las
## calles, y sin pisarse entre ellas.
func _build_moss(mesh: LowPolyMesh) -> void:
	var lift := _stone_floor() * 0.65
	var placed: Array[Vector3] = []
	for _patch in moss_patches:
		for _attempt in 4:
			var size := _rng.randf_range(0.7, 1.5)
			var far := radius - edge_width - size
			var reach := (_rng.randf_range(far - 8.0, far) if _rng.randf() < 0.6
					else _rng.randf_range(emblem_radius + 1.0, far))
			var spot := polar(_rng.randf() * TAU, reach)
			if _wear(spot) > 0.3 or _overlaps(placed, spot, size):
				continue
			placed.append(Vector3(spot.x, spot.y, size))
			_moss_patch(mesh, spot, size, lift + _rng.randf_range(0.0, 0.001))
			break


## True si un círculo de `size` metros en `spot` pisa alguno de `placed` (X, Z, radio).
func _overlaps(placed: Array[Vector3], spot: Vector2, size: float) -> bool:
	for other: Vector3 in placed:
		if Vector2(other.x, other.y).distance_to(spot) < other.z + size:
			return true
	return false


## Una mancha de musgo de seis puntas, de hasta `size` metros, que sigue el suelo.
func _moss_patch(mesh: LowPolyMesh, at: Vector2, size: float, lift: float) -> void:
	var points := PackedVector3Array()
	for index in 6:
		var angle := TAU * (float(index) + _rng.randf_range(-0.25, 0.25)) / 6.0
		var spot := at + polar(angle, size * _rng.randf_range(0.6, 1.0))
		points.append(Vector3(spot.x, ground_at(spot.x, spot.y) + lift, spot.y))
	mesh.cap(points, moss_color.lerp(moss_color.darkened(0.25), _rng.randf()),
			Vector3(at.x, -10.0, at.y))


## Superficie con signo del polígono (X, Z): positiva en el orden en que se
## arman las losas; negativa si un recorte lo dio vuelta.
func _signed_area(points: PackedVector2Array) -> float:
	var total := 0.0
	for index in points.size():
		var next := points[(index + 1) % points.size()]
		total += points[index].x * next.y - next.x * points[index].y
	return total * 0.5


## Los puntos de `points` corridos hacia su centro `by` metros (o menos, si el
## polígono es angosto): así quedan juntas entre piedras vecinas.
func _inset(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var center := Vector2.ZERO
	for point: Vector2 in points:
		center += point / float(points.size())
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point.move_toward(center, minf(by, point.distance_to(center) * 0.4)))
	return out
