class_name ColossalHead
extends StaticBody3D
## Una cabeza colosal de piedra en la plaza del Templo del sol en ruinas: un
## guardián de cara ancha, ceño pesado, ojos cerrados, nariz chata, labios
## gruesos y orejeras, con un casco cuya banda echa por la nuca un abanico de
## plumas de fénix talladas. Basalto gastado, agrietado y con musgo, hundido en
## el empedrado y apenas inclinado. Es una cobertura; la cara mira hacia +Z.
##
## La malla se arma derecha y su nodo la inclina y la corre para centrar la
## huella en el origen. Frenan COLUMNS cajas derechas (franjas de X) que nacen
## SINK bajo el suelo y suben hasta lo más alto que tocan: toda la cabeza pasa
## de LOW_PIECE_HEIGHT de sobra. Los cascotes y el musgo del pie son adorno y
## no frenan. Todo sale de `shape_seed`.

## Grupo que lee quien marca el suelo tapado por las coberturas.
const COVER_GROUP: StringName = &"boss_cover"
## Metros que las cajas bajan bajo el suelo.
const SINK: float = 0.5
## Metros de holgura entre la malla y las cajas.
const PAD: float = 0.2
## Una pieza que no sube más que esto sobre el suelo, en metros, es adorno y no
## frena: con una caja tan baja un raider se quedaría parado encima.
const LOW_PIECE_HEIGHT: float = 1.0
## Cajas de colisión (franjas iguales a lo largo de X) y puntos de cada anillo.
const COLUMNS: int = 3
const SIDES: int = 24
const BAND_LOW: float = 0.72
const BAND_HIGH: float = 0.82
## Parte del alto que es la coronilla; lo que sobra lo suben las plumas.
const CROWN_SHARE: float = 0.88
## Alto de cada rasgo, relativo a la coronilla.
const BROW_HEIGHT: float = 0.66
const EYE_HEIGHT: float = 0.585
const NOSE_TOP: float = 0.62
const NOSE_BASE: float = 0.33
const MOUTH_HEIGHT: float = 0.215
const EAR_HEIGHT: float = 0.47
## Plumas: cuántas, apertura en la nuca (radianes desde cada costado),
## inclinación desde la vertical en las puntas y al medio (grados), ancho y
## grosor (metros).
const FEATHERS: int = 9
const FEATHER_SPREAD: float = 0.55
const FEATHER_LEAN_SIDE: float = 34.0
const FEATHER_LEAN_MIDDLE: float = 16.0
const FEATHER_WIDTH: float = 0.5
const FEATHER_THICKNESS: float = 0.14
## Grietas como mucho, anillos que baja cada una, ancho y despegue (metros).
const MAX_CRACKS: int = 9
const CRACK_STEPS: int = 4
const CRACK_WIDTH: float = 0.09
const CRACK_LIFT: float = 0.03
## Chance de desportilladura por punto (por crack_amount) y metros que se hunde.
const CHIP_CHANCE: float = 0.12
const CHIP_DEPTH: float = 0.16
## Cuánto ocre mancha una cara como mucho (0-1) y desde qué normal.y hay musgo.
const OCHRE_STAIN: float = 0.3
const MOSS_SLOPE: float = 0.35
## Metros hasta donde llegan los cascotes desde el origen.
const FRAGMENT_REACH: float = 3.0

@export_group("Forma")
## Semilla de la forma: la misma semilla da la misma cabeza.
@export var shape_seed: int = 0
## Ancho de la cabeza, en metros (las orejeras asoman un poco más).
@export var head_width: float = 4.6
## Alto sobre el suelo hasta la punta de las plumas, en metros.
@export var head_height: float = 5.0
## Fondo de la cabeza, de la cara a la nuca, en metros.
@export var head_depth: float = 4.2
## Metros que la cabeza está hundida en el empedrado.
@export_range(0.4, 0.8) var sink_depth: float = 0.6
## Inclinación hacia la cara, en grados (negativo = mira hacia arriba).
@export_range(-8.0, 8.0) var tilt_forward_degrees: float = -4.0
## Inclinación de costado, en grados (positivo = la coronilla va hacia -X).
@export_range(-8.0, 8.0) var tilt_side_degrees: float = 5.0

@export_group("Desgaste")
## Grietas y desportilladuras (0 = ninguna, 1 = muchas).
@export_range(0.0, 1.0) var crack_amount: float = 0.6
## Musgo en las caras de arriba y al pie (0 = nada, 1 = mucho).
@export_range(0.0, 1.0) var moss_amount: float = 0.5
## Cascotes sueltos al pie (adorno, no frenan).
@export_range(0, 12) var fragments: int = 6

@export_group("Colores")
## Color del basalto gastado.
@export var stone_color: Color = Color(0.46, 0.45, 0.42)
## Color del ocre: manchas, banda del casco y plumas.
@export var ochre_color: Color = Color(0.74, 0.52, 0.26)
## Color del musgo.
@export var moss_color: Color = Color(0.32, 0.47, 0.22)
## Color de las incrustaciones talladas (jade: orejeras, disco de sol, plumas alternas).
@export var inlay_color: Color = Color(0.3, 0.62, 0.55)
## Color de las grietas y los surcos.
@export var crack_color: Color = Color(0.15, 0.14, 0.13)

var _rng := RandomNumberGenerator.new()
## Alto de la coronilla, en metros.
var _crown: float = 0.0
## La forma de esta cabeza (perfil, contorno y cara).
var _shape: ColossalHeadShape = null
## Anillos de la cabeza de abajo arriba; el primero queda bajo el suelo.
var _rings: Array[PackedVector3Array] = []
## Puntos desportillados, como Vector2i(anillo, punto).
var _chipped: Dictionary[Vector2i, bool] = {}


func _enter_tree() -> void:
	add_to_group(COVER_GROUP)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rng.seed = shape_seed
	_crown = head_height * CROWN_SHARE
	_shape = ColossalHeadShape.new(head_width, head_depth, _crown)
	var mesh := LowPolyMesh.new(shape_seed)
	_build_mass(mesh)
	_build_brow_and_nose(mesh)
	_build_eyes_lips_ears(mesh)
	_build_feathers(mesh)
	_build_cracks(mesh)
	# Lo que frena se mide con la cabeza ya inclinada; los cascotes van después.
	var frame := _place_and_collide(mesh.arrays()[Mesh.ARRAY_VERTEX])
	_build_fragments(mesh, frame)
	var view := mesh.instance("Head")
	view.transform = frame
	add_child(view)
	TempleKit.dress_stone(self)


## Inclina `solid`, lo centra en planta y arma las cajas; devuelve dónde va la malla.
func _place_and_collide(solid: PackedVector3Array) -> Transform3D:
	var tilt := Basis.from_euler(Vector3(deg_to_rad(tilt_forward_degrees), 0.0,
			deg_to_rad(tilt_side_degrees)))
	var placed := PackedVector3Array()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point: Vector3 in solid:
		var turned := tilt * point
		placed.append(turned)
		low = low.min(Vector2(turned.x, turned.z))
		high = high.max(Vector2(turned.x, turned.z))
	var middle := (low + high) * 0.5
	var offset := Vector3(-middle.x, 0.0, -middle.y)
	for index in placed.size():
		placed[index] += offset
	_add_column_boxes(placed, low.x - middle.x, high.x - middle.x)
	return Transform3D(tilt, offset)


## Una caja derecha por franja de X entre `left` y `right`: llega al fondo y
## al alto de todo triángulo de `vertices` (de a tres) que toque la franja,
## así ninguno queda afuera. Una franja que no sube LOW_PIECE_HEIGHT no frena.
func _add_column_boxes(vertices: PackedVector3Array, left: float, right: float) -> void:
	var width := (right - left) / float(COLUMNS)
	for column in COLUMNS:
		var from := left + width * float(column)
		var low := Vector3(from - (PAD if column == 0 else 0.0), -SINK, INF)
		var high := Vector3(from + width + (PAD if column == COLUMNS - 1 else 0.0), -INF, -INF)
		for index in range(0, vertices.size(), 3):
			var a := vertices[index]
			var b := vertices[index + 1]
			var c := vertices[index + 2]
			if maxf(a.x, maxf(b.x, c.x)) < from or minf(a.x, minf(b.x, c.x)) > from + width:
				continue
			low.z = minf(low.z, minf(a.z, minf(b.z, c.z)) - PAD)
			high.z = maxf(high.z, maxf(a.z, maxf(b.z, c.z)) + PAD)
			high.y = maxf(high.y, maxf(a.y, maxf(b.y, c.y)))
		if high.y < LOW_PIECE_HEIGHT:
			continue
		var shape := BoxShape3D.new()
		shape.size = high - low
		var holder := CollisionShape3D.new()
		holder.name = "HeadCover%d" % column
		holder.shape = shape
		holder.position = (low + high) * 0.5
		add_child(holder)


## La masa: los anillos del perfil unidos por caras, y la coronilla apenas abombada.
func _build_mass(mesh: LowPolyMesh) -> void:
	_rings.clear()
	_rings.append(_mass_ring(-sink_depth, _shape.half_at(0.0) * 0.97, 0))
	for entry: Vector3 in ColossalHeadShape.PROFILE:
		_rings.append(_mass_ring(entry.x * _crown, _shape.half_at(entry.x * _crown), _rings.size()))
	for row in _rings.size() - 1:
		for index in SIDES:
			var next := (index + 1) % SIDES
			var a := _rings[row][index]
			var b := _rings[row][next]
			var c := _rings[row + 1][next]
			var d := _rings[row + 1][index]
			var inside := Vector3(0.0, (a.y + c.y) * 0.5, 0.0)
			var normal := (b - a).cross(d - a).normalized()
			if normal.dot((a + c) * 0.5 - inside) < 0.0:
				normal = -normal
			var color := _face_color(row, index, (a.y + c.y) * 0.5 / _crown, normal.y)
			mesh.quad(a, b, c, d, color, inside)
	var top := _rings[_rings.size() - 1]
	var apex := Vector3(0.0, _crown + 0.12, 0.0)
	for index in SIDES:
		var color := moss_color if _rng.randf() < moss_amount else stone_color
		mesh.triangle(apex, top[index], top[(index + 1) % SIDES], color, Vector3.UP * (_crown - 1.0))


## Un anillo de la cabeza a `y` metros, de medio ancho y medio fondo `half`.
## La cara queda lisa para que asienten los rasgos; el resto se gasta y se
## desportilla.
func _mass_ring(y: float, half: Vector2, row: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in SIDES:
		var edge := ColossalHeadShape.outline(TAU * float(index) / float(SIDES), half)
		var face := edge.y > 0.0 and absf(edge.x) < half.x * 0.75
		var reach := 1.0 + _rng.randf_range(-1.0, 1.0) * (0.008 if face else 0.03)
		if not face and row >= 2 and _rng.randf() < crack_amount * CHIP_CHANCE:
			_chipped[Vector2i(row, index)] = true
			reach -= CHIP_DEPTH / maxf(edge.length(), 0.5)
		points.append(Vector3(edge.x * reach, y, edge.y * reach))
	return points


## Color de la cara de `row` y `index`, a `middle` de alto relativo y mirando `upward` arriba.
func _face_color(row: int, index: int, middle: float, upward: float) -> Color:
	var next := (index + 1) % SIDES
	for corner: Vector2i in [Vector2i(row, index), Vector2i(row, next), Vector2i(row + 1, index),
			Vector2i(row + 1, next)]:
		if _chipped.has(corner):
			return stone_color.lightened(0.22)
	if middle > BAND_LOW and middle < BAND_HIGH:
		return stone_color.lerp(ochre_color, 0.45)
	if upward > MOSS_SLOPE and _rng.randf() < moss_amount:
		return moss_color
	if row <= 2 and _rng.randf() < moss_amount * 0.5:
		return stone_color.lerp(moss_color, 0.6)
	return stone_color.lerp(ochre_color, _rng.randf() * OCHRE_STAIN)


## El ceño (una barra que sigue la curva de la cara) y la nariz chata hasta las aletas.
func _build_brow_and_nose(mesh: LowPolyMesh) -> void:
	var brow_y := BROW_HEIGHT * _crown
	var brow: Array[PackedVector3Array] = []
	for step in 7:
		var x := lerpf(-0.68, 0.68, float(step) / 6.0) * head_width * 0.5
		var at := Vector3(x, brow_y, _shape.front_z(x, brow_y))
		var dz := _shape.front_z(x - 0.05, brow_y) - _shape.front_z(x + 0.05, brow_y)
		var out := Vector3(dz, 0.0, 0.1).normalized()
		brow.append(PackedVector3Array([at + Vector3.DOWN * 0.2 - out * 0.1,
				at + Vector3.DOWN * 0.1 + out * 0.34, at + Vector3.UP * 0.16 + out * 0.22,
				at + Vector3.UP * 0.2 - out * 0.1]))
	ColossalHeadShape.sweep(mesh, brow, stone_color)
	var nose: Array[PackedVector3Array] = []
	for step in 5:
		var share := float(step) / 4.0
		var y := lerpf(NOSE_TOP, NOSE_BASE, share) * _crown
		var z := _shape.front_z(0.0, y)
		var wide := lerpf(0.2, 0.64, share)
		var reach := lerpf(0.12, 0.46, share)
		nose.append(PackedVector3Array([Vector3(-wide, y, z - 0.12),
				Vector3(-wide * 0.75, y, z + reach * 0.6), Vector3(0.0, y, z + reach),
				Vector3(wide * 0.75, y, z + reach * 0.6), Vector3(wide, y, z - 0.12)]))
	ColossalHeadShape.sweep(mesh, nose, stone_color)
	var base_y := NOSE_BASE * _crown
	for side: float in [-1.0, 1.0]:
		var nostril := Vector3(side * 0.52, base_y + 0.1, _shape.front_z(0.0, base_y) + 0.16)
		mesh.blob(nostril, Vector3(0.26, 0.2, 0.24), stone_color, 8, 4, 0.04)


## Ojos cerrados, labios gruesos, orejas con orejeras de jade y el disco de sol de la banda.
func _build_eyes_lips_ears(mesh: LowPolyMesh) -> void:
	var eye_y := EYE_HEIGHT * _crown
	for side: float in [-1.0, 1.0]:
		var x := side * 0.33 * head_width * 0.5
		var lid := Vector3(x, eye_y, _shape.front_z(x, eye_y))
		mesh.blob(lid, Vector3(0.44, 0.17, 0.15), stone_color, 10, 4, 0.04)
		mesh.box(Transform3D(Basis.IDENTITY, lid + Vector3(0.0, -0.01, 0.14)),
				Vector3(0.76, 0.04, 0.05), crack_color)
	var mouth_y := MOUTH_HEIGHT * _crown
	var z := _shape.front_z(0.0, mouth_y)
	var lips := stone_color.lerp(ochre_color, 0.2)
	mesh.blob(Vector3(0.0, mouth_y + 0.17, z + 0.08), Vector3(0.8, 0.2, 0.27), lips, 12, 5, 0.04)
	mesh.blob(Vector3(0.0, mouth_y - 0.18, z + 0.06), Vector3(0.68, 0.19, 0.25), lips, 12, 5, 0.04)
	mesh.box(Transform3D(Basis.IDENTITY, Vector3(0.0, mouth_y, z + 0.22)),
			Vector3(1.25, 0.05, 0.1), crack_color)
	var ear_y := EAR_HEIGHT * _crown
	var half := _shape.half_at(ear_y)
	for side: float in [-1.0, 1.0]:
		var ear := Vector3(side * half.x, ear_y, -0.15 * half.y)
		mesh.blob(ear, Vector3(0.24, 0.78, 0.44), stone_color, 8, 4, 0.05)
		var spool := ear + Vector3(side * 0.2, -0.3, 0.05)
		mesh.blob(spool, Vector3(0.13, 0.42, 0.42), inlay_color, 12, 4, 0.0)
		mesh.blob(spool + Vector3.RIGHT * side * 0.1, Vector3(0.06, 0.17, 0.17), crack_color, 8, 3, 0.0)
	var band_y := (BAND_LOW + BAND_HIGH) * 0.5 * _crown
	var sun := Vector3(0.0, band_y, _shape.half_at(band_y).y)
	mesh.blob(sun, Vector3(0.5, 0.5, 0.14), inlay_color, 12, 4, 0.0)
	mesh.blob(sun + Vector3.BACK * 0.1, Vector3(0.26, 0.26, 0.08), ochre_color, 10, 3, 0.0)


## El abanico de plumas de la nuca: las del medio, más largas y paradas, llegan a `head_height`.
func _build_feathers(mesh: LowPolyMesh) -> void:
	var root_y := BAND_HIGH * _crown
	var half := _shape.half_at(root_y)
	for index in FEATHERS:
		var share := float(index) / float(FEATHERS - 1)
		var middle := 1.0 - absf(share - 0.5) * 2.0
		var angle := lerpf(PI + FEATHER_SPREAD, TAU - FEATHER_SPREAD, share)
		var edge := ColossalHeadShape.outline(angle, half)
		var out := Vector3(edge.x, 0.0, edge.y).normalized()
		var lean := deg_to_rad(lerpf(FEATHER_LEAN_SIDE, FEATHER_LEAN_MIDDLE, middle))
		var along := (Vector3.UP * cos(lean) + out * sin(lean)).normalized()
		var across := along.cross(out).normalized()
		var normal := across.cross(along).normalized()
		var root := Vector3(edge.x, root_y, edge.y) - along * 0.15
		var length := (head_height - root.y) / along.y * lerpf(0.72, 1.0, middle)
		var front := PackedVector3Array()
		var back := PackedVector3Array()
		for corner: Vector2 in [Vector2(0.0, -0.3), Vector2(0.4, -1.0), Vector2(1.0, 0.0),
				Vector2(0.4, 1.0), Vector2(0.0, 0.3)]:
			var point := root + along * corner.x * length + across * corner.y * FEATHER_WIDTH * 0.5
			front.append(point + normal * FEATHER_THICKNESS * 0.5)
			back.append(point - normal * FEATHER_THICKNESS * 0.5)
		var color := ochre_color if index % 2 == 0 else ochre_color.lerp(inlay_color, 0.5)
		var heart := root + along * length * 0.4
		mesh.band(back, front, color)
		mesh.cap(front, color, heart)
		mesh.cap(back, color, heart)
		mesh.box(Transform3D(Basis(across, along, normal), heart + normal * FEATHER_THICKNESS * 0.5),
				Vector3(0.05, length * 0.7, 0.04), crack_color)


## Grietas que bajan de anillo en anillo, apenas despegadas; una desportilladura las corta.
func _build_cracks(mesh: LowPolyMesh) -> void:
	for index in roundi(crack_amount * float(MAX_CRACKS)):
		var row := _rng.randi_range(5, _rings.size() - 3)
		var column := _rng.randi() % SIDES
		var along := _rng.randf()
		var previous := _crack_point(row, column, along)
		for step in CRACK_STEPS:
			row -= 1
			along += _rng.randf_range(-0.6, 0.6)
			column = posmod(column + floori(along), SIDES)
			along -= floorf(along)
			if _chipped.has(Vector2i(row, column)) or _chipped.has(Vector2i(row, (column + 1) % SIDES)):
				break
			var point := _crack_point(row, column, along)
			var out := Vector3(point.x, 0.0, point.z).normalized()
			var width := CRACK_WIDTH * (1.0 - float(step) / float(CRACK_STEPS + 1))
			var side := (point - previous).cross(out).normalized() * width * 0.5
			mesh.plate(previous - side, previous + side, point + side * 0.6, point - side * 0.6,
					crack_color, Vector3(0.0, point.y, 0.0))
			previous = point


## Un punto del anillo `row` entre `column` y el siguiente, CRACK_LIFT metros afuera.
func _crack_point(row: int, column: int, along: float) -> Vector3:
	var point := _rings[row][column].lerp(_rings[row][(column + 1) % SIDES], along)
	return point + Vector3(point.x, 0.0, point.z).normalized() * CRACK_LIFT


## Cascotes y matas de musgo al pie (adorno, no frenan), en el suelo del
## cuerpo y a FRAGMENT_REACH metros del origen como mucho. `frame` es dónde va
## la malla: cada pieza se pasa a ella para no quedar inclinada en el aire.
func _build_fragments(mesh: LowPolyMesh, frame: Transform3D) -> void:
	var to_mesh := frame.affine_inverse()
	var half := _shape.half_at(0.3)
	var tufts := roundi(moss_amount * 8.0)
	for index in fragments + tufts:
		var tuft := index >= fragments
		var edge := ColossalHeadShape.outline(_rng.randf() * TAU, half)
		var gap := 0.05 if tuft else _rng.randf_range(0.3, 0.8)
		var flat := edge + edge.normalized() * gap + Vector2(frame.origin.x, frame.origin.z)
		flat = flat.limit_length(FRAGMENT_REACH)
		var size := _rng.randf_range(0.25, 0.45) if tuft else _rng.randf_range(0.2, 0.55)
		var radii := Vector3(size, size * (0.35 if tuft else 0.6), size * _rng.randf_range(0.7, 1.0))
		var color := moss_color if tuft else stone_color.lerp(moss_color, _rng.randf() * 0.3)
		mesh.blob(to_mesh * Vector3(flat.x, radii.y * 0.35, flat.y), radii, color,
				6 if tuft else 5, 3, 0.25)
