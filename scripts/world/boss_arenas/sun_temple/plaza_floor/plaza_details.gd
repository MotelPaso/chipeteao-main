extends RefCounted
## Lo chico del piso de la plaza: la tierra donde falta una losa (con
## piedritas, un pedazo de losa caído y matas de pasto aplastadas), el sol
## de oro de las losas con sol y las manchas de musgo bajo las juntas. Todo
## queda por debajo de `floor_height` + 1 cm: los avisos de ataque se dibujan
## a 4-7 cm del suelo. Las medidas y colores son exports de PlazaFloor, que
## lo crea con .new().

const Geo := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_geometry.gd")
const PlazaCanals := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_canals.gd")

## Piedritas por hueco: mínimo y máximo.
const PEBBLES := Vector2i(0, 3)
## Tamaño de una piedrita, en metros: mínimo y máximo.
const PEBBLE_SIZE := Vector2(0.08, 0.2)
## Alto de una piedrita, en metros (son chatas).
const PEBBLE_HEIGHT: float = 0.012
## Probabilidad (0-1) de que en un hueco quede un pedazo de la losa caído.
const SHARD_CHANCE: float = 0.45
## Matas de pasto por hueco: mínimo y máximo.
const TUFTS := Vector2i(1, 3)
## Hojas de una mata: mínimo y máximo.
const BLADES := Vector2i(5, 8)
## Largo de una hoja de pasto, en metros: mínimo y máximo.
const BLADE_LENGTH := Vector2(0.14, 0.32)
## Ancho de la base de una hoja, en metros.
const BLADE_WIDTH: float = 0.045
## Rayos del sol de una losa.
const GLYPH_RAYS: int = 8
## Radios del sol de una losa, en fracción de su tamaño: el disco, el
## comienzo de los rayos y la punta de los rayos cortos (los largos llegan a 1).
const GLYPH_RINGS := Vector3(0.34, 0.46, 0.76)
## Altura del sol de una losa sobre la cara de la losa, en metros (lo justo para que no titile).
const GLYPH_LIFT: float = 0.0015

var _floor: PlazaFloor
var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator


func _init(plaza: PlazaFloor, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	_floor = plaza
	_mesh = mesh
	_rng = rng


## Donde falta una losa (esquinas X, Z): la tierra, por debajo de las losas,
## y encima lo que dejó la ruina.
func hole(corners: PackedVector2Array) -> void:
	var f := _floor
	var center := Geo.centroid(corners)
	var lift := f.stone_floor() * 0.8
	var points := _lift(corners, lift)
	_mesh.plate(points[0], points[1], points[2], points[3],
			f.dirt_color.lerp(f.moss_color, _rng.randf_range(0.0, 0.35)),
			Vector3(center.x, -10.0, center.y))
	var room := Geo.inner_reach(corners, center)
	if room < 0.2:
		return
	for _pebble in _rng.randi_range(PEBBLES.x, PEBBLES.y):
		_pebble_at(center + _scatter(room * 0.7), lift)
	if _rng.randf() < SHARD_CHANCE and room > 0.4:
		_shard(center + _scatter(room * 0.35), minf(room * 0.6, 0.45), lift)
	for _tuft in _rng.randi_range(TUFTS.x, TUFTS.y):
		tuft(center + _scatter(maxf(room - 0.3, 0.0)), lift)


## Una mata de pasto aplastada en (X, Z): hojas chatas en abanico, desde
## `lift` metros sobre el suelo hasta 1 cm bajo la cara media de las losas.
func tuft(at: Vector2, lift: float) -> void:
	var f := _floor
	var ground := f.ground_at(at.x, at.y)
	var base := Vector3(at.x, ground + lift, at.y)
	var top := maxf(f.floor_height + 0.01 - lift, 0.003)
	var facing := _rng.randf() * TAU
	var spread := _rng.randf_range(1.6, TAU)
	var count := _rng.randi_range(BLADES.x, BLADES.y)
	for index in count:
		var angle := facing + spread * (float(index) / float(count - 1) - 0.5) \
				+ _rng.randf_range(-0.15, 0.15)
		var reach := _rng.randf_range(BLADE_LENGTH.x, BLADE_LENGTH.y)
		var tip2 := at + PlazaFloor.polar(angle, reach)
		var tip := Vector3(tip2.x, ground + lift + _rng.randf_range(0.3, 1.0) * top, tip2.y)
		var across := PlazaFloor.polar(angle + PI * 0.5, BLADE_WIDTH * 0.5)
		var color := f.grass_color.lerp(f.moss_color, _rng.randf_range(0.0, 0.5))
		_mesh.triangle(base + Vector3(across.x, 0.0, across.y), base - Vector3(across.x, 0.0, across.y),
				tip, color.lightened(0.1 * float(index % 2)), base + Vector3.DOWN)


## El sol de oro de una losa con sol: un disco y ocho rayos, largos y cortos
## alternados, de `size` metros de radio, centrado en (X, Z) y justo encima
## de una losa sin ladeo (PlazaFloor.level_stone).
func glyph(at: Vector2, size: float) -> void:
	var f := _floor
	var height := f.floor_height + GLYPH_LIFT
	var disc := PackedVector3Array()
	for index in GLYPH_RAYS:
		var spot := at + PlazaFloor.polar(TAU * (float(index) + 0.5) / float(GLYPH_RAYS),
				size * GLYPH_RINGS.x)
		disc.append(_point(spot, height))
	_mesh.role = TempleKit.ROLE_GOLD
	_mesh.cap(disc, f.gold_color.lightened(0.05), _point(at, height - 1.0))
	var half := TAU / float(GLYPH_RAYS) * 0.28
	for index in GLYPH_RAYS:
		var theta := TAU * float(index) / float(GLYPH_RAYS)
		var reach := size if index % 2 == 0 else size * GLYPH_RINGS.z
		_mesh.triangle(_point(at + PlazaFloor.polar(theta - half, size * GLYPH_RINGS.y), height),
				_point(at + PlazaFloor.polar(theta + half, size * GLYPH_RINGS.y), height),
				_point(at + PlazaFloor.polar(theta, reach), height),
				f.gold_color if index % 2 == 0 else f.ember_color, _point(at, height - 1.0))
	_mesh.role = TempleKit.ROLE_PLAIN


## Manchas de musgo de seis puntas bajo las juntas: se ven por las juntas y
## donde falta una losa. Más hacia el borde; nunca en las calles, en una
## acequia ni pisándose entre ellas.
func moss(canals: PlazaCanals) -> void:
	var f := _floor
	var lift := f.stone_floor() * 0.65
	var placed: Array[Vector3] = []
	for _patch in f.moss_patches:
		for _attempt in 4:
			var size := _rng.randf_range(0.7, 1.5)
			var far := f.radius - f.edge_width - size
			var reach := lerpf(f.emblem_radius + 2.0, far, pow(_rng.randf(), 0.5))
			var spot := PlazaFloor.polar(_rng.randf() * TAU, reach)
			if f.wear(spot) > 0.3 or canals.covers(spot, size) or _overlaps(placed, spot, size):
				continue
			placed.append(Vector3(spot.x, spot.y, size))
			_moss_patch(spot, size, lift + _rng.randf_range(0.0, 0.001))
			break


## Una piedrita chata en (X, Z), sobre la tierra a `lift` metros del suelo.
func _pebble_at(at: Vector2, lift: float) -> void:
	var size := _rng.randf_range(PEBBLE_SIZE.x, PEBBLE_SIZE.y)
	var color := _floor.stone_color.darkened(_rng.randf_range(0.05, 0.25))
	_mesh.blob(_point(at, lift + PEBBLE_HEIGHT * 0.3), Vector3(size, PEBBLE_HEIGHT, size * 0.75),
			color, 5, 2, 0.12)


## Un pedazo de losa caído en la tierra: cuatro puntas, chato y un poco ladeado.
func _shard(at: Vector2, size: float, lift: float) -> void:
	var f := _floor
	var turn := _rng.randf() * TAU
	var points := PackedVector3Array()
	for index in 4:
		var spot := at + PlazaFloor.polar(turn + TAU * float(index) / 4.0
				+ _rng.randf_range(-0.35, 0.35), size * _rng.randf_range(0.55, 1.0))
		points.append(_point(spot, lift + 0.004 + _rng.randf_range(0.0, 0.008)))
	var color := f.stone_color.lerp(f.joint_color, _rng.randf_range(0.1, 0.35))
	_mesh.plate(points[0], points[1], points[2], points[3], color, _point(at, -1.0))


## Una mancha de musgo de seis puntas, de hasta `size` metros, que sigue el suelo.
func _moss_patch(at: Vector2, size: float, lift: float) -> void:
	var points := PackedVector3Array()
	for index in 6:
		var angle := TAU * (float(index) + _rng.randf_range(-0.25, 0.25)) / 6.0
		points.append(_point(at + PlazaFloor.polar(angle, size * _rng.randf_range(0.6, 1.0)), lift))
	var color := _floor.moss_color
	_mesh.cap(points, color.lerp(color.darkened(0.25), _rng.randf()), _point(at, -10.0))


## True si un círculo de `size` metros en `spot` pisa alguno de `placed` (X, Z, radio).
func _overlaps(placed: Array[Vector3], spot: Vector2, size: float) -> bool:
	for other: Vector3 in placed:
		if Vector2(other.x, other.y).distance_to(spot) < other.z + size:
			return true
	return false


## Un punto al azar a menos de `reach` metros del origen, en el plano (X, Z).
func _scatter(reach: float) -> Vector2:
	return PlazaFloor.polar(_rng.randf() * TAU, reach * sqrt(_rng.randf()))


## El punto (X, Z) a `height` metros sobre el suelo.
func _point(at: Vector2, height: float) -> Vector3:
	return Vector3(at.x, _floor.ground_at(at.x, at.y) + height, at.y)


## Las esquinas (X, Z) a `height` metros sobre el suelo.
func _lift(corners: PackedVector2Array, height: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for corner: Vector2 in corners:
		points.append(_point(corner, height))
	return points
