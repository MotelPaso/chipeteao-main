class_name BrokenShaft
extends StaticBody3D
## Una columna rota del Templo del sol en ruinas: el muñón parado (un plinto
## cuadrado y uno o dos tambores estriados con la punta quebrada) y el resto
## del fuste caído, con su punta quebrada apoyada en el borde de arriba del
## muñón y la otra en el suelo. El capitel se soltó al caer y quedó tirado más
## allá, chato sobre su ábaco. Caliza clara con ocre y musgo. Es una
## cobertura de la pelea; el fuste cae hacia +X, girado `lean_yaw_degrees`.
##
## Frenan una caja derecha para el muñón entero y, a lo largo del fuste, una
## caja derecha por tramo de unos SHAFT_STEP metros, desde bajo el suelo hasta
## lo más alto del tramo, solo donde el tramo sube LOW_PIECE_HEIGHT o más. Con
## un fuste de casi 2 m de grueso eso es todo el fuste; el capitel tirado y los
## cascotes no llegan a ese alto y son adorno. La huella se corre para quedar
## centrada en el origen. Todo sale de `shape_seed`.

## Grupo que lee quien marca el suelo tapado por las coberturas.
const COVER_GROUP: StringName = &"boss_cover"
## Metros que las cajas bajan bajo el suelo.
const SINK: float = 0.5
## Metros de holgura entre la malla y las cajas.
const PAD: float = 0.2
## Una pieza que no sube más que esto sobre el suelo, en metros, es adorno y no
## frena: con una caja tan baja un raider se quedaría parado encima.
const LOW_PIECE_HEIGHT: float = 1.0
## Metros que la malla del plinto baja bajo el suelo.
const MESH_SINK: float = 0.3
## Metros que la punta de abajo del fuste y el capitel muerden el suelo.
const GROUND_BITE: float = 0.1
## Metros que la punta quebrada del fuste pasa del borde del muñón.
const OVERHANG: float = 0.45
## Largo de cada tramo con caja, en metros.
const SHAFT_STEP: float = 1.5
## Anillos a lo largo del fuste.
const SHAFT_RINGS: int = 12
## Radio de la punta de abajo del fuste, relativo al de la quebrada (se angosta).
const TAPER: float = 0.86
## Estrías de la columna y su hondura, relativa al radio.
const FLUTES: int = 20
const FLUTE_DEPTH: float = 0.07
## Metros que se astillan las puntas quebradas del fuste.
const END_JAG: float = 0.3
## Radianes, a cada lado del lado +X, en que la punta del muñón queda entera.
const CONTACT_SPAN: float = 0.6
## Parte del alto del capitel que es el ábaco, lados del equino e inclinación (grados).
const ABACUS_SHARE: float = 0.45
const CAPITAL_SIDES: int = 16
const CAPITAL_TILT: float = 5.0
## Cuánto ocre mancha una cara como mucho (0-1) y desde qué normal.y hay musgo.
const OCHRE_STAIN: float = 0.35
const MOSS_SLOPE: float = 0.45

@export_group("Forma")
## Semilla de la forma: la misma semilla da la misma columna.
@export var shape_seed: int = 0
## Hacia dónde cae el fuste respecto del plinto, en grados (0 = +X).
@export_range(-180.0, 180.0) var lean_yaw_degrees: float = 0.0

@export_group("Muñón")
## Lado del plinto cuadrado, en metros.
@export var base_size: float = 2.6
## Alto del plinto, en metros.
@export var base_height: float = 0.9
## Radio de los tambores del muñón, en metros.
@export var drum_radius: float = 1.0
## Alto total del muñón sobre el suelo, en metros (donde apoya el fuste).
@export var stump_height: float = 2.8
## Tambores estriados sobre el plinto (1 o 2).
@export_range(1, 2) var stump_drums: int = 2
## Metros que baja la punta quebrada del muñón lejos del fuste.
@export var top_jag: float = 0.45

@export_group("Fuste caído")
## Radio del fuste en su punta quebrada, en metros.
@export var shaft_radius: float = 0.95
## Largo del fuste caído, en metros (más largo = menos empinado y la huella crece).
@export var shaft_length: float = 5.5

@export_group("Capitel")
## Lado del ábaco (la losa cuadrada), en metros.
@export var capital_size: float = 2.2
## Alto del capitel tirado, en metros (bajo LOW_PIECE_HEIGHT es adorno).
@export var capital_height: float = 0.8
## Metros entre la punta de abajo del fuste y el capitel.
@export var capital_gap: float = 1.2

@export_group("Desgaste")
## Musgo en las caras de arriba y al pie (0 = nada, 1 = mucho).
@export_range(0.0, 1.0) var moss_amount: float = 0.5
## Cascotes sueltos al pie del muñón y del fuste (adorno, no frenan).
@export_range(0, 12) var fragments: int = 7

@export_group("Colores")
## Color de la caliza clara.
@export var stone_color: Color = Color(0.8, 0.76, 0.66)
## Color de las manchas de ocre.
@export var ochre_color: Color = Color(0.74, 0.55, 0.3)
## Color del musgo.
@export var moss_color: Color = Color(0.34, 0.48, 0.24)

var _rng := RandomNumberGenerator.new()
## Giro de la caída alrededor del muñón y corrimiento que centra la huella.
var _fall := Basis.IDENTITY
var _shift := Vector3.ZERO
## El fuste en el marco de la caída: punta quebrada arriba, dirección de su
## eje hacia la punta de abajo y dónde queda esa punta.
var _upper := Vector3.ZERO
var _axis := Vector3.RIGHT
var _lower := Vector3.ZERO
## Dónde quedó el capitel, en el marco de la caída (origen al pie del ábaco).
var _capital := Transform3D.IDENTITY


func _enter_tree() -> void:
	add_to_group(COVER_GROUP)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rng.seed = shape_seed
	_fall = Basis(Vector3.UP, deg_to_rad(lean_yaw_degrees))
	_solve_lean()
	_plan_capital()
	# Primero lo que frena: se mide la huella y se corre para centrarla en el origen.
	_add_boxes(_cover_boxes())
	var mesh := LowPolyMesh.new(shape_seed)
	_build_stump(mesh)
	_build_shaft(mesh)
	_build_capital(mesh)
	_build_rubble(mesh)
	var view := mesh.instance("Column")
	view.transform = Transform3D(_fall, _shift)
	add_child(view)
	TempleKit.dress_stone(self)


## Ubica el fuste: su panza toca el borde de arriba del muñón (lado +X) y el
## canto de su punta de abajo muerde el suelo GROUND_BITE metros.
func _solve_lean() -> void:
	var contact := Vector3(drum_radius, stump_height, 0.0)
	var reach := maxf(shaft_length - OVERHANG, 1.0)
	var lean := 0.0
	for attempt in 4:
		var rise := contact.y + GROUND_BITE + shaft_radius * (1.0 - TAPER) * cos(lean)
		lean = asin(clampf(rise / reach, 0.0, 0.95))
	_axis = Vector3(cos(lean), -sin(lean), 0.0)
	var resting := contact + Vector3(sin(lean), cos(lean), 0.0) * shaft_radius
	_upper = resting - _axis * OVERHANG
	_lower = resting + _axis * reach


## Dónde quedó el capitel: más allá de la punta de abajo, chato sobre el
## ábaco, girado e inclinado un poco y mordiendo el suelo.
func _plan_capital() -> void:
	var at := Vector3(_lower.x + capital_gap + capital_size * 0.5, -GROUND_BITE,
			_rng.randf_range(-0.6, 0.6))
	var toward := _rng.randf() * TAU
	var tilt := Basis(Vector3(cos(toward), 0.0, sin(toward)), deg_to_rad(CAPITAL_TILT))
	_capital = Transform3D(tilt * Basis(Vector3.UP, _rng.randf() * TAU), at)


## Las cajas que frenan, como {name, frame, size} en el cuerpo y sin correr: el
## muñón entero y cada tramo del fuste (o el capitel) que suba LOW_PIECE_HEIGHT o más.
func _cover_boxes() -> Array[Dictionary]:
	var side := base_size + PAD * 2.0
	var boxes: Array[Dictionary] = []
	if stump_height >= LOW_PIECE_HEIGHT:
		boxes.append({"name": "StumpCover",
				"frame": Transform3D(Basis.IDENTITY, Vector3.UP * (stump_height - SINK) * 0.5),
				"size": Vector3(side, stump_height + SINK, side)})
	var steps := maxi(ceili(shaft_length / SHAFT_STEP), 1)
	for step in steps:
		var from := -END_JAG if step == 0 else shaft_length * float(step) / float(steps)
		var to := shaft_length + END_JAG if step == steps - 1 \
				else shaft_length * float(step + 1) / float(steps)
		var points := _shaft_ring(from, 0.0)
		points.append_array(_shaft_ring(to, 0.0))
		_box_around(boxes, points, "ShaftCover%d" % step)
	var corners := PackedVector3Array()
	var half := capital_size * 0.5
	for y: float in [0.0, capital_height]:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(_capital * Vector3(corner.x * half, y, corner.y * half))
	_box_around(boxes, corners, "CapitalCover")
	return boxes


## Suma a `boxes` una caja derecha, girada con la caída, que encierra `points`
## (marco de la caída) si suben LOW_PIECE_HEIGHT o más sobre el suelo.
func _box_around(boxes: Array[Dictionary], points: PackedVector3Array, node_name: String) -> void:
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for point: Vector3 in points:
		low = low.min(point)
		high = high.max(point)
	if high.y < LOW_PIECE_HEIGHT:
		return
	var center := Vector3((low.x + high.x) * 0.5, (high.y - SINK) * 0.5, (low.z + high.z) * 0.5)
	boxes.append({"name": node_name, "frame": Transform3D(_fall, _fall * center),
			"size": Vector3(high.x - low.x + PAD * 2.0, high.y + SINK, high.z - low.z + PAD * 2.0)})


## Corre la huella de `boxes` para centrarla en el origen y cuelga una forma
## de colisión por caja.
func _add_boxes(boxes: Array[Dictionary]) -> void:
	if boxes.is_empty():
		return
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for box: Dictionary in boxes:
		var frame: Transform3D = box.frame
		var half: Vector3 = box.size * 0.5
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var point := frame * Vector3(half.x * corner.x, 0.0, half.z * corner.y)
			low = low.min(Vector2(point.x, point.z))
			high = high.max(Vector2(point.x, point.z))
	var middle := (low + high) * 0.5
	_shift = Vector3(-middle.x, 0.0, -middle.y)
	for box: Dictionary in boxes:
		var shape := BoxShape3D.new()
		shape.size = box.size
		var holder := CollisionShape3D.new()
		holder.name = box.name
		holder.shape = shape
		holder.transform = (box.frame as Transform3D).translated(_shift)
		add_child(holder)


## El muñón: el plinto (derecho en el cuerpo aunque el fuste caiga girado), una
## moldura y los tambores estriados; el de arriba, quebrado lejos del fuste.
func _build_stump(mesh: LowPolyMesh) -> void:
	var plinth := Transform3D(_fall.inverse(), Vector3.UP * (base_height - MESH_SINK) * 0.5)
	mesh.block(plinth, Vector3(base_size, base_height + MESH_SINK, base_size),
			stone_color.lerp(ochre_color, 0.25))
	var molding_low := mesh.ring(Vector3.UP * base_height, drum_radius * 1.12, 16)
	var molding_high := mesh.ring(Vector3.UP * (base_height + 0.2), drum_radius * 1.05, 16)
	_ring_band(mesh, molding_low, molding_high)
	mesh.cap(molding_high, stone_color, Vector3.UP * base_height)
	var count := clampi(stump_drums, 1, 2)
	var drum := (stump_height - base_height - 0.2) / float(count)
	for index in count:
		var bottom := base_height + 0.2 + drum * float(index)
		var turn := _rng.randf() * TAU
		var rings: Array[PackedVector3Array] = []
		for share: float in [0.0, 0.34, 0.67, 1.0]:
			rings.append(_fluted_ring(Vector3.UP * (bottom + drum * share), Vector3.UP, drum_radius,
					turn))
		if index == count - 1:
			rings[3] = _break_top(rings[3])
			_broken_cap(mesh, rings[3], Vector3.UP, top_jag * 0.4)
		for step in 3:
			_ring_band(mesh, rings[step], rings[step + 1])


## La punta del muñón quebrada: lejos del lado +X (donde apoya el fuste) cada
## punto baja hasta `top_jag` metros.
func _break_top(ring: PackedVector3Array) -> PackedVector3Array:
	var broken := PackedVector3Array()
	for point: Vector3 in ring:
		var away := absf(atan2(point.z, point.x))
		var drop := 0.0
		if away > CONTACT_SPAN:
			drop = top_jag * _rng.randf_range(0.4, 1.0) * (away - CONTACT_SPAN) / (PI - CONTACT_SPAN)
		broken.append(point + Vector3.DOWN * drop)
	return broken


## El fuste caído: anillos estriados que se angostan hacia la punta de abajo,
## con las dos puntas quebradas.
func _build_shaft(mesh: LowPolyMesh) -> void:
	var turn := _rng.randf() * TAU
	var rings: Array[PackedVector3Array] = []
	for step in SHAFT_RINGS + 1:
		rings.append(_shaft_ring(shaft_length * float(step) / float(SHAFT_RINGS), turn))
	rings[0] = _jag_end(rings[0], -_axis)
	rings[SHAFT_RINGS] = _jag_end(rings[SHAFT_RINGS], _axis)
	for step in SHAFT_RINGS:
		_ring_band(mesh, rings[step], rings[step + 1])
	_broken_cap(mesh, rings[0], -_axis, END_JAG * 0.5)
	_broken_cap(mesh, rings[SHAFT_RINGS], _axis, END_JAG * 0.5)


## Un anillo estriado del fuste a `along` metros de su punta quebrada.
func _shaft_ring(along: float, turn: float) -> PackedVector3Array:
	var radius := shaft_radius * lerpf(1.0, TAPER, clampf(along / shaft_length, 0.0, 1.0))
	return _fluted_ring(_upper + _axis * along, _axis, radius, turn)


## Astilla la punta de un fuste: cada punto de `ring` sale hasta END_JAG
## metros hacia `outward`.
func _jag_end(ring: PackedVector3Array, outward: Vector3) -> PackedVector3Array:
	var broken := PackedVector3Array()
	for point: Vector3 in ring:
		broken.append(point + outward * _rng.randf_range(0.0, END_JAG))
	return broken


## El capitel tirado, del revés como cayó: el ábaco (la losa) abajo y encima
## el equino (el cojín redondo), quebrado donde se unía al fuste.
func _build_capital(mesh: LowPolyMesh) -> void:
	var slab := capital_height * ABACUS_SHARE
	mesh.block(_capital.translated_local(Vector3.UP * slab * 0.5),
			Vector3(capital_size, slab, capital_size), stone_color.lerp(ochre_color, 0.2))
	var rings: Array[PackedVector3Array] = []
	for share: float in [0.0, 0.4, 1.0]:
		var reach := lerpf(capital_size * 0.47, shaft_radius * TAPER, share * share)
		var ring := PackedVector3Array()
		for index in CAPITAL_SIDES:
			var angle := TAU * float(index) / float(CAPITAL_SIDES)
			ring.append(_capital * Vector3(cos(angle) * reach,
					slab + (capital_height - slab) * share, sin(angle) * reach))
		rings.append(ring)
	_ring_band(mesh, rings[0], rings[1])
	_ring_band(mesh, rings[1], rings[2])
	_broken_cap(mesh, rings[2], _capital.basis.y, 0.08)


## Cascotes y matas de musgo (adorno, no frenan): al pie del muñón y a los
## lados de donde la punta de abajo del fuste muerde el suelo.
func _build_rubble(mesh: LowPolyMesh) -> void:
	for index in fragments + roundi(moss_amount * 6.0):
		var tuft := index >= fragments
		var near_stump := index % 2 == 0
		var around := Vector3.ZERO if near_stump else Vector3(_lower.x, 0.0, _lower.z)
		var gap := (base_size * 0.75 if near_stump else shaft_radius + 0.4) + _rng.randf_range(0.0, 0.8)
		var angle := _rng.randf() * TAU
		if not near_stump:
			angle = (0.5 if index % 4 == 1 else 1.5) * PI + _rng.randf_range(-0.6, 0.6)
		var at := around + Vector3(cos(angle), 0.0, sin(angle)) * gap
		var size := _rng.randf_range(0.2, 0.5)
		var radii := Vector3(size, size * (0.35 if tuft else 0.6), size * _rng.randf_range(0.7, 1.0))
		var color := moss_color if tuft else stone_color.lerp(ochre_color, _rng.randf() * 0.4)
		mesh.blob(at + Vector3.UP * radii.y * 0.3, radii, color, 6 if tuft else 5, 3, 0.25)


## La cara quebrada de una punta: un abanico hundido `hollow` metros hacia el
## centro, de piedra fresca con algo de musgo. `outward` sale de la pieza.
func _broken_cap(mesh: LowPolyMesh, ring: PackedVector3Array, outward: Vector3,
		hollow: float) -> void:
	var middle := Vector3.ZERO
	for point: Vector3 in ring:
		middle += point / float(ring.size())
	var deep := middle - outward * hollow
	for index in ring.size():
		var color := moss_color if _rng.randf() < moss_amount * 0.3 else stone_color.lightened(0.12)
		mesh.triangle(deep, ring[index], ring[(index + 1) % ring.size()], color, middle - outward)


## Un anillo de FLUTES estrías alrededor de `center`, perpendicular a `along`:
## aristas a `radius` y canales FLUTE_DEPTH más adentro. El ángulo 0 mira a +X
## en un tambor parado.
func _fluted_ring(center: Vector3, along: Vector3, radius: float,
		turn: float) -> PackedVector3Array:
	var across := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
	var other := across.cross(along).normalized()
	var points := PackedVector3Array()
	for index in FLUTES * 2:
		var angle := turn + PI * float(index) / float(FLUTES)
		var reach := radius * (1.0 if index % 2 == 0 else 1.0 - FLUTE_DEPTH)
		points.append(center + (across * cos(angle) + other * sin(angle)) * reach)
	return points


## Las caras entre dos anillos, cada una de caliza, ocre o musgo según hacia
## dónde mira.
func _ring_band(mesh: LowPolyMesh, lower: PackedVector3Array, upper: PackedVector3Array) -> void:
	var inside := Vector3.ZERO
	for index in lower.size():
		inside += (lower[index] + upper[index]) / float(lower.size() * 2)
	for index in lower.size():
		var next := (index + 1) % lower.size()
		var upward := ((lower[index] + upper[next]) * 0.5 - inside).normalized().y
		var color := stone_color.lerp(ochre_color, _rng.randf() * OCHRE_STAIN)
		if upward > MOSS_SLOPE and _rng.randf() < moss_amount:
			color = moss_color
		mesh.quad(lower[index], lower[next], upper[next], upper[index], color, inside)
