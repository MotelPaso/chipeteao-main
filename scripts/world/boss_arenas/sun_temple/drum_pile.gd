class_name DrumPile
extends StaticBody3D
## Un montón de tambores de columna gigantes del Templo del sol en ruinas: dos
## tambores estriados apilados en el origen (el de arriba corrido y girado), un
## tercero volcado que apoya de canto contra la pila hacia +X, y un capitel
## roto tirado del otro lado. Caliza clara con ocre y musgo. Es una cobertura
## de la pelea.
##
## Frenan cajas derechas que nacen SINK bajo el suelo: una para la pila hasta
## su tope y otra para la parte alta del tambor volcado, sus tajadas (a lo
## largo de X, desde la pila) mientras cada una suba LOW_PIECE_HEIGHT o más,
## hasta lo más alto de ellas. El borde bajo de ese tambor, el capitel y los
## cascotes son adorno. La huella se corre para quedar centrada en el origen.
## Todo sale de `shape_seed`.

## Grupo que lee quien marca el suelo tapado por las coberturas.
const COVER_GROUP: StringName = &"boss_cover"
## Metros que las cajas bajan bajo el suelo.
const SINK: float = 0.5
## Metros de holgura entre la malla y las cajas.
const PAD: float = 0.2
## Una pieza que no sube más que esto sobre el suelo, en metros, es adorno y no
## frena: con una caja tan baja un raider se quedaría parado encima.
const LOW_PIECE_HEIGHT: float = 1.0
## Metros que el tambor de abajo baja bajo el suelo y que muerden el suelo el
## tambor volcado y el capitel.
const MESH_SINK: float = 0.3
const GROUND_BITE: float = 0.1
## Metros de luz entre la pila y el tambor volcado.
const CONTACT_SLACK: float = 0.03
## Ancho de cada tajada con que se mide el tambor volcado, en metros.
const SLICE: float = 0.2
## Estrías de cada tambor, su hondura relativa al radio y anillos por tambor.
const FLUTES: int = 24
const FLUTE_DEPTH: float = 0.06
const DRUM_RINGS: int = 6
## Lados del equino del capitel, parte del alto que es el ábaco e inclinación (grados).
const CAPITAL_SIDES: int = 16
const ABACUS_SHARE: float = 0.45
const CAPITAL_TILT: float = 10.0
## Metros entre la pila y el capitel tirado.
const CAPITAL_GAP: float = 0.6
## Cuánto ocre mancha una cara como mucho (0-1), desde qué normal.y hay musgo y
## chance de que una cara esté desportillada (más clara).
const OCHRE_STAIN: float = 0.35
const MOSS_SLOPE: float = 0.45
const CHIP_CHANCE: float = 0.05

@export_group("Forma")
## Semilla de la forma: la misma semilla da el mismo montón.
@export var shape_seed: int = 0

@export_group("Pila")
## Radio de los dos tambores apilados, en metros.
@export var drum_radius: float = 1.3
## Alto de cada tambor apilado, en metros (la pila mide el doble).
@export var drum_height: float = 1.35
## Metros que el tambor de arriba puede correrse del de abajo, como mucho.
@export var stack_offset: float = 0.18

@export_group("Tambor volcado")
## Radio del tambor volcado, en metros.
@export var fallen_radius: float = 1.3
## Alto (grosor) del tambor volcado, en metros.
@export var fallen_height: float = 1.35
## Cuánto se recuesta su cara contra la pila, en grados desde la vertical.
@export_range(5.0, 60.0) var lean_degrees: float = 25.0

@export_group("Capitel roto")
## Lado del ábaco (la losa), en metros.
@export var capital_size: float = 1.9
## Alto del capitel roto, en metros (bajo LOW_PIECE_HEIGHT es adorno).
@export var capital_height: float = 0.75

@export_group("Desgaste")
## Musgo en las caras de arriba y al pie (0 = nada, 1 = mucho).
@export_range(0.0, 1.0) var moss_amount: float = 0.5
## Cascotes sueltos al pie (adorno, no frenan).
@export_range(0, 14) var fragments: int = 8

@export_group("Colores")
## Color de la caliza clara.
@export var stone_color: Color = Color(0.78, 0.74, 0.64)
## Color de las manchas de ocre.
@export var ochre_color: Color = Color(0.74, 0.55, 0.3)
## Color del musgo.
@export var moss_color: Color = Color(0.34, 0.48, 0.24)

var _rng := RandomNumberGenerator.new()
## Corrimiento del tambor de arriba y giro de las estrías de cada tambor.
var _offset := Vector3.ZERO
var _turns := PackedFloat32Array()
## Centro y eje del tambor volcado.
var _fallen_center := Vector3.ZERO
var _fallen_axis := Vector3.UP
## Dónde quedó el capitel (origen al pie del ábaco).
var _capital := Transform3D.IDENTITY
## Corrimiento que centra la huella en el origen.
var _shift := Vector3.ZERO


func _enter_tree() -> void:
	add_to_group(COVER_GROUP)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rng.seed = shape_seed
	_plan()
	# Primero lo que frena: se mide la huella y se corre para centrarla en el origen.
	var boxes: Array[Dictionary] = []
	_box_around(boxes, _stack_points(), "StackCover")
	_box_around(boxes, _fallen_high_points(), "FallenCover")
	_box_around(boxes, _capital_corners(), "CapitalCover")
	_add_boxes(boxes)
	var mesh := LowPolyMesh.new(shape_seed)
	_build_drum(mesh, Vector3.DOWN * MESH_SINK, Vector3.UP, drum_radius, drum_height + MESH_SINK,
			_turns[0])
	_build_drum(mesh, _offset + Vector3.UP * drum_height, Vector3.UP, drum_radius, drum_height,
			_turns[1])
	_build_drum(mesh, _fallen_center - _fallen_axis * fallen_height * 0.5, _fallen_axis,
			fallen_radius, fallen_height, _turns[2])
	_build_capital(mesh)
	_build_rubble(mesh)
	var view := mesh.instance("Drums")
	view.position = _shift
	add_child(view)
	TempleKit.dress_stone(self)


## Elige lo que sale al azar y ubica el tambor volcado: su cara de adentro
## apoya arriba contra la pila y su canto de abajo muerde el suelo.
func _plan() -> void:
	var toward := _rng.randf() * TAU
	_offset = Vector3(cos(toward), 0.0, sin(toward)) * _rng.randf_range(0.3, 1.0) * stack_offset
	_turns = PackedFloat32Array([_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU])
	var lean := deg_to_rad(lean_degrees)
	_fallen_axis = Vector3(cos(lean), sin(lean), 0.0)
	# Apoya en el tambor de arriba: su cara, en la Z del tambor volcado.
	var across := _rng.randf_range(-0.25, 0.25)
	var stack_reach := _offset.x + CONTACT_SLACK \
			+ sqrt(maxf(drum_radius * drum_radius - pow(across - _offset.z, 2.0), 0.0))
	_fallen_center = Vector3(
			stack_reach + fallen_radius * sin(lean) + fallen_height * 0.5 * cos(lean),
			fallen_radius * cos(lean) + fallen_height * 0.5 * sin(lean) - GROUND_BITE, across)
	var side := _rng.randf_range(-1.0, 1.0)
	var at := Vector3(-(drum_radius + CAPITAL_GAP + capital_size * 0.5), -GROUND_BITE, side)
	var tilt_toward := _rng.randf() * TAU
	var tilt := Basis(Vector3(cos(tilt_toward), 0.0, sin(tilt_toward)), deg_to_rad(CAPITAL_TILT))
	_capital = Transform3D(tilt * Basis(Vector3.UP, _rng.randf() * TAU), at)


## Los anillos de abajo y de arriba de los dos tambores apilados.
func _stack_points() -> PackedVector3Array:
	var points := _ring(Vector3.ZERO, Vector3.UP, drum_radius, 0.0)
	points.append_array(_ring(Vector3.UP * drum_height, Vector3.UP, drum_radius, 0.0))
	points.append_array(_ring(_offset + Vector3.UP * drum_height, Vector3.UP, drum_radius, 0.0))
	points.append_array(_ring(_offset + Vector3.UP * drum_height * 2.0, Vector3.UP, drum_radius, 0.0))
	return points


## Los puntos del tambor volcado que caen en sus tajadas altas: desde la pila
## hacia +X, mientras cada tajada suba LOW_PIECE_HEIGHT o más.
func _fallen_high_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	for step in DRUM_RINGS:
		var share := float(step) / float(DRUM_RINGS - 1) - 0.5
		points.append_array(_ring(_fallen_center + _fallen_axis * fallen_height * share,
				_fallen_axis, fallen_radius, 0.0))
	var left := INF
	var right := -INF
	for point: Vector3 in points:
		left = minf(left, point.x)
		right = maxf(right, point.x)
	var kept := PackedVector3Array()
	var from := left
	while from <= right:
		var slice := PackedVector3Array()
		var top := -INF
		for point: Vector3 in points:
			if point.x >= from and point.x < from + SLICE:
				slice.append(point)
				top = maxf(top, point.y)
		from += SLICE
		if slice.is_empty():
			continue
		if top < LOW_PIECE_HEIGHT:
			break
		kept.append_array(slice)
	return kept


## Las ocho esquinas de la caja que encierra al capitel.
func _capital_corners() -> PackedVector3Array:
	var corners := PackedVector3Array()
	var half := capital_size * 0.5
	for y: float in [0.0, capital_height]:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(_capital * Vector3(corner.x * half, y, corner.y * half))
	return corners


## Suma a `boxes` una caja derecha que encierra `points` (en planta, hasta el
## más alto) si suben LOW_PIECE_HEIGHT o más sobre el suelo.
func _box_around(boxes: Array[Dictionary], points: PackedVector3Array, node_name: String) -> void:
	if points.is_empty():
		return
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for point: Vector3 in points:
		low = low.min(point)
		high = high.max(point)
	if high.y < LOW_PIECE_HEIGHT:
		return
	boxes.append({"name": node_name,
			"low": Vector3(low.x - PAD, -SINK, low.z - PAD),
			"high": Vector3(high.x + PAD, high.y, high.z + PAD)})


## Corre las cajas para centrar su huella en el origen y cuelga una forma de
## colisión por caja.
func _add_boxes(boxes: Array[Dictionary]) -> void:
	if boxes.is_empty():
		return
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for box: Dictionary in boxes:
		var corner_low: Vector3 = box.low
		var corner_high: Vector3 = box.high
		low = low.min(Vector2(corner_low.x, corner_low.z))
		high = high.max(Vector2(corner_high.x, corner_high.z))
	var middle := (low + high) * 0.5
	_shift = Vector3(-middle.x, 0.0, -middle.y)
	for box: Dictionary in boxes:
		var corner_low: Vector3 = box.low
		var corner_high: Vector3 = box.high
		var shape := BoxShape3D.new()
		shape.size = corner_high - corner_low
		var holder := CollisionShape3D.new()
		holder.name = box.name
		holder.shape = shape
		holder.position = (corner_low + corner_high) * 0.5 + _shift
		add_child(holder)


## Un tambor estriado que nace en `base` y crece `height` metros a lo largo de
## `axis`, con sus dos tapas (la de arriba, con musgo).
func _build_drum(mesh: LowPolyMesh, base: Vector3, axis: Vector3, radius: float, height: float,
		turn: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for step in DRUM_RINGS:
		var share := float(step) / float(DRUM_RINGS - 1)
		var wobble := 1.0 + _rng.randf_range(-0.015, 0.015)
		rings.append(_ring(base + axis * height * share, axis, radius * wobble, turn))
	for step in DRUM_RINGS - 1:
		_ring_band(mesh, rings[step], rings[step + 1])
	var middle := base + axis * height * 0.5
	# La tapa de abajo de un tambor enterrado no se ve.
	if base.y >= 0.0:
		_cap(mesh, rings[0], middle, 0.0)
	_cap(mesh, rings[DRUM_RINGS - 1], middle, moss_amount)


## El capitel roto: el ábaco con una esquina arrancada y encima el equino,
## quebrado donde se unía al fuste.
func _build_capital(mesh: LowPolyMesh) -> void:
	var slab := capital_height * ABACUS_SHARE
	var half := capital_size * 0.5
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 0.2), Vector2(0.2, 1),
			Vector2(-1, 1)]:
		lower.append(_capital * Vector3(corner.x * half, 0.0, corner.y * half))
		upper.append(_capital * Vector3(corner.x * half, slab, corner.y * half))
	var color := stone_color.lerp(ochre_color, 0.3)
	mesh.band(lower, upper, color)
	mesh.cap(upper, color, _capital.origin)
	mesh.cap(lower, color, _capital * (Vector3.UP * slab))
	var rings: Array[PackedVector3Array] = []
	for share: float in [0.0, 0.4, 1.0]:
		var reach := lerpf(half * 0.8, half * 0.6, share * share)
		var ring := PackedVector3Array()
		for index in CAPITAL_SIDES:
			var angle := TAU * float(index) / float(CAPITAL_SIDES)
			ring.append(_capital * Vector3(cos(angle) * reach,
					slab + (capital_height - slab) * share, sin(angle) * reach))
		rings.append(ring)
	_ring_band(mesh, rings[0], rings[1])
	_ring_band(mesh, rings[1], rings[2])
	_cap(mesh, rings[2], _capital * (Vector3.UP * slab), moss_amount * 0.3, 0.06)


## Cascotes y matas de musgo (adorno, no frenan): del lado -X de la pila y
## por fuera del canto de abajo del tambor volcado.
func _build_rubble(mesh: LowPolyMesh) -> void:
	for index in fragments + roundi(moss_amount * 6.0):
		var tuft := index >= fragments
		var by_fallen := index % 3 == 2
		var angle := _rng.randf_range(-0.5, 0.5) * PI if by_fallen else _rng.randf_range(0.45, 1.55) * PI
		var gap := (0.0 if by_fallen else drum_radius) + (0.05 if tuft else _rng.randf_range(0.35, 1.2))
		var around := Vector3.ZERO
		if by_fallen:
			around = Vector3(_fallen_center.x + fallen_radius * 0.8, 0.0, _fallen_center.z)
		var at := around + Vector3(cos(angle), 0.0, sin(angle)) * gap
		var size := _rng.randf_range(0.2, 0.5)
		var radii := Vector3(size, size * (0.35 if tuft else 0.6), size * _rng.randf_range(0.7, 1.0))
		var color := moss_color if tuft else stone_color.lerp(ochre_color, _rng.randf() * 0.4)
		mesh.blob(at + Vector3.UP * radii.y * 0.3, radii, color, 6 if tuft else 5, 3, 0.25)


## Una tapa de `ring` en abanico, hundida `hollow` metros hacia `inside`, con
## cada cara de musgo con chance `moss`.
func _cap(mesh: LowPolyMesh, ring: PackedVector3Array, inside: Vector3, moss: float,
		hollow: float = 0.0) -> void:
	var middle := Vector3.ZERO
	for point: Vector3 in ring:
		middle += point / float(ring.size())
	var deep := middle.move_toward(inside, hollow)
	for index in ring.size():
		var color := moss_color if _rng.randf() < moss else stone_color.lightened(0.06)
		mesh.triangle(deep, ring[index], ring[(index + 1) % ring.size()], color, inside)


## Un anillo de FLUTES estrías alrededor de `center`, perpendicular a `along`:
## aristas a `radius` y canales FLUTE_DEPTH más adentro.
func _ring(center: Vector3, along: Vector3, radius: float, turn: float) -> PackedVector3Array:
	var across := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
	var other := across.cross(along).normalized()
	var points := PackedVector3Array()
	for index in FLUTES * 2:
		var angle := turn + PI * float(index) / float(FLUTES)
		var reach := radius * (1.0 if index % 2 == 0 else 1.0 - FLUTE_DEPTH)
		points.append(center + (across * cos(angle) + other * sin(angle)) * reach)
	return points


## Las caras entre dos anillos, cada una de caliza, ocre, musgo o desportillada
## según hacia dónde mira.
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
		elif _rng.randf() < CHIP_CHANCE:
			color = stone_color.lightened(0.18)
		mesh.quad(lower[index], lower[next], upper[next], upper[index], color, inside)
