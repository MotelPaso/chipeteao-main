extends RefCounted
## Las losas del piso de la plaza: filas de fondo al azar con las juntas
## corridas, recortadas por las acequias (PlazaCanals). Cerca del centro
## están enteras; hacia el borde hay más partidas, con musgo, y grupos de 2 a
## 5 que faltan (PlazaDetails pone la tierra, las piedritas y el pasto). Las
## calles de procesión quedan claras y casi sanas, y algunas losas llevan un
## sol de oro: a lo largo de cada calle y en un anillo. Las medidas son
## exports de PlazaFloor, que lo crea con .new().

const Geo := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_geometry.gd")
const PlazaCanals := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_canals.gd")
const PlazaDetails := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_details.gd")

## Superficie mínima de una losa recortada, en m².
const MIN_STONE_AREA: float = 0.3
## Hueco de la grieta de una losa partida, en metros.
const CRACK_GAP: float = 0.04
## Metros alrededor de un grupo de losas que faltan donde las losas suelen estar partidas.
const CLUSTER_BORDER: float = 1.0
## Probabilidad (0-1) de que una losa junto a un grupo que falta esté partida.
const BORDER_CRACK_CHANCE: float = 0.55
## Intentos por grupo de losas que faltan antes de darlo por imposible.
const CLUSTER_TRIES: int = 30
## Margen del sol de una losa contra los lados de la losa (fracción del espacio libre).
const GLYPH_FIT: float = 0.85

var _floor: PlazaFloor
var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator
var _canals: PlazaCanals
var _details: PlazaDetails
## Grupos de losas que faltan: (X, Z, radio).
var _clusters: Array[Vector3] = []
## Dónde va cada losa con sol, y si ya tiene losa.
var _glyphs := PackedVector2Array()
var _glyph_taken: Array[bool] = []


func _init(plaza: PlazaFloor, mesh: LowPolyMesh, rng: RandomNumberGenerator, canals: PlazaCanals,
		details: PlazaDetails) -> void:
	_floor = plaza
	_mesh = mesh
	_rng = rng
	_canals = canals
	_details = details


func build() -> void:
	_place_glyphs()
	_place_clusters()
	var f := _floor
	var outer := f.radius - f.edge_width - f.joint_width * 0.5
	var z := -outer
	while z < outer:
		var depth := _rng.randf_range(f.stone_size_min, f.stone_size_max)
		var x := -outer - _rng.randf_range(0.0, f.stone_size_max)
		while x < outer:
			var width := _rng.randf_range(f.stone_size_min, f.stone_size_max)
			_lay_cell(Rect2(x, z, width, depth))
			x += width
		z += depth


## Las losas con sol: cada `glyph_spacing` metros a lo largo de cada calle y
## `glyph_ring_count` en el anillo de `glyph_ring_radius` metros, a medio
## camino entre una calle y una acequia recta.
func _place_glyphs() -> void:
	var f := _floor
	for direction: Vector2 in f.strip_directions:
		var axis := direction.normalized()
		if axis.is_zero_approx():
			continue
		var reach := f.glyph_street_start
		while reach < f.outer_canal_radius - f.canal_width - 1.5:
			_glyphs.append(axis * reach)
			reach += maxf(f.glyph_spacing, 1.0)
	for index in f.glyph_ring_count:
		var theta := TAU * (float(index) + 0.5) / float(maxi(f.glyph_ring_count, 1))
		_glyphs.append(PlazaFloor.polar(theta, f.glyph_ring_radius))
	_glyph_taken.resize(_glyphs.size())
	_glyph_taken.fill(false)


## Los grupos de losas que faltan: más hacia el borde, nunca en una calle,
## en una acequia, sobre una losa con sol ni encima de otro grupo.
func _place_clusters() -> void:
	var f := _floor
	var far := f.radius - f.edge_width - 1.0
	for _cluster in f.broken_clusters:
		for _attempt in CLUSTER_TRIES:
			var size := _rng.randf_range(f.cluster_radius.x, f.cluster_radius.y)
			var reach := lerpf(f.ruin_start, far, pow(_rng.randf(), 0.6))
			var spot := PlazaFloor.polar(_rng.randf() * TAU, reach)
			if _rng.randf() > f.ruin(spot) + 0.15 or not _cluster_fits(spot, size):
				continue
			_clusters.append(Vector3(spot.x, spot.y, size))
			break


func _cluster_fits(spot: Vector2, size: float) -> bool:
	if _canals.covers(spot, size + 0.3) or _floor.wear(spot) > 0.0:
		return false
	for index in 8:
		if _floor.wear(spot + PlazaFloor.polar(TAU * float(index) / 8.0, size + 0.5)) > 0.05:
			return false
	for glyph: Vector2 in _glyphs:
		if glyph.distance_to(spot) < size + 1.5:
			return false
	for other: Vector3 in _clusters:
		if Vector2(other.x, other.y).distance_to(spot) < other.z + size + 2.0:
			return false
	return true


## Una celda (X, Z) de la grilla: se achica media junta por lado, cada
## esquina se mete un poco al azar, y las acequias la recortan.
func _lay_cell(cell: Rect2) -> void:
	var f := _floor
	var box := cell.grow(-f.joint_width * 0.5)
	var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
			Vector2(box.position.x, box.end.y)])
	for index in 4:
		var toward := (box.get_center() - corners[index]).sign()
		corners[index] += toward * Vector2(_rng.randf(), _rng.randf()) * f.irregularity
	var glyph := _take_glyph(cell)
	for piece: PackedVector2Array in _canals.clip(corners):
		if Geo.signed_area(piece) >= MIN_STONE_AREA:
			_lay_piece(piece, glyph)


## True si una losa con sol cae en la celda (y la marca como usada). Se mira
## la celda entera: las celdas cubren todo el piso, así que ninguna se pierde
## en una junta.
func _take_glyph(cell: Rect2) -> bool:
	for index in _glyphs.size():
		if not _glyph_taken[index] and cell.has_point(_glyphs[index]):
			_glyph_taken[index] = true
			return true
	return false


## Una losa ya recortada: falta (queda la tierra), lleva sol, está partida o
## está entera. Las de las calles son más claras y no tienen musgo.
func _lay_piece(corners: PackedVector2Array, glyph: bool) -> void:
	var f := _floor
	var center := Geo.centroid(corners)
	var wear := f.wear(center)
	var ruin := f.ruin(center)
	var border := _cluster_distance(center)
	if not glyph and (border < 0.0
			or _rng.randf() < f.missing_chance * ruin * (1.0 - 0.85 * wear)):
		_details.hole(corners)
		return
	var color := f.stone_color.lerp(f.joint_color if _rng.randf() < 0.5 else f.worn_color,
			_rng.randf_range(0.0, 0.2)).lerp(f.worn_color, wear * f.strip_wear)
	if glyph:
		f.level_stone(_mesh, corners, color, 0.0)
		_details.glyph(center, minf(f.glyph_size, Geo.inner_reach(corners, center) * GLYPH_FIT))
		return
	if _rng.randf() < f.mossy_chance * (0.25 + 1.5 * ruin) * (1.0 - wear):
		color = color.lerp(f.moss_color, _rng.randf_range(0.3, 0.6))
	var crack_chance := f.cracked_chance * (0.35 + 1.3 * ruin) * (1.0 - 0.5 * wear)
	if border < CLUSTER_BORDER:
		crack_chance = maxf(crack_chance, BORDER_CRACK_CHANCE)
		color = color.lerp(f.joint_color, 0.15)
	if Geo.is_quad(corners) and _rng.randf() < crack_chance:
		_lay_cracked(corners, color, wear, ruin)
		return
	f.stone(_mesh, corners, color, 0.0, wear)


## Una losa partida en dos (o en tres, en lo más roto); hacia el borde, a
## veces falta uno de los pedazos.
func _lay_cracked(corners: PackedVector2Array, color: Color, wear: float, ruin: float) -> void:
	var f := _floor
	var halves := Geo.crack(corners, _rng, CRACK_GAP)
	var lost := -1
	if _rng.randf() < ruin * 0.3 * (1.0 - wear):
		lost = _rng.randi_range(0, 1)
	for index in 2:
		var half := halves[index]
		if index == lost:
			_details.hole(half)
		elif index == 1 and Geo.is_quad(half) and _rng.randf() < ruin * 0.35:
			for piece: PackedVector2Array in Geo.crack(half, _rng, CRACK_GAP):
				f.stone(_mesh, piece, color, 0.0, wear)
		else:
			f.stone(_mesh, half, color, 0.0, wear)


## Metros de `at` al borde del grupo de losas que faltan más cercano
## (negativo si está dentro de uno).
func _cluster_distance(at: Vector2) -> float:
	var closest := INF
	for cluster: Vector3 in _clusters:
		closest = minf(closest, Vector2(cluster.x, cluster.y).distance_to(at) - cluster.z)
	return closest
