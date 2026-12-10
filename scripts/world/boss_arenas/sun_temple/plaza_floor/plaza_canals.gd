extends RefCounted
## Las acequias del piso de la plaza: una redonda alrededor del sol del
## centro, otra redonda cerca del borde y rectas entre las dos (en las
## diagonales). Cada una con un bordillo de piedra clara a cada lado; donde
## una recta llega a una redonda, el bordillo se abre y el agua sigue sin
## corte. El agua es TempleKit.ROLE_CANAL: agua en la arena verde, lava en el
## infierno. Las medidas son exports de PlazaFloor, que lo crea con .new().
##
## También dice a las losas dónde no pueden ir: clip() recorta una losa
## contra las acequias y las dos zonas de losas (entre las dos redondas, y de
## la de afuera al anillo del borde).

const Geo := preload("res://scripts/world/boss_arenas/sun_temple/plaza_floor/plaza_geometry.gd")

## Lo que el agua se mete bajo cada bordillo, en metros: así no queda rendija.
const TUCK: float = 0.03
## Largo de cada tramo del agua de una acequia recta, en metros (cada tramo sigue el suelo).
const WATER_SEGMENT: float = 3.0
## Cuánto puede meterse hacia adentro el borde recto de un tramo de acequia
## redonda, en metros: menos que TUCK, para que no quede rendija bajo el bordillo.
const WATER_SAG: float = 0.015
## Margen extra, en metros, para que el borde recto de una losa no pise la curva de una acequia.
const CURVE_MARGIN: float = 0.06
## Cuánto se oscurece la cara del bordillo que cae al agua (0-1).
const LIP_SHADE: float = 0.3

var _floor: PlazaFloor
var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator
## Ángulos de las acequias rectas, en radianes, de menor a mayor.
var _angles: Array[float] = []
var _half: float
## Radios de los bordes del agua: x adentro, y afuera, de la acequia redonda de adentro.
var _inner: Vector2
## Lo mismo, de la acequia redonda de afuera.
var _outer: Vector2
## Medio ancho de una acequia recta con sus bordillos y media junta, en metros.
var _corridor: float
## Zonas de losas (radio desde, radio hasta, 1 si las cortan las rectas).
var _zones: Array[Vector3] = []


func _init(plaza: PlazaFloor, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	_floor = plaza
	_mesh = mesh
	_rng = rng
	for degrees: float in plaza.canal_angles:
		_angles.append(fposmod(deg_to_rad(degrees), TAU))
	_angles.sort()
	_half = plaza.canal_width * 0.5
	var start := plaza.emblem_radius + plaza.canal_ring_gap
	_inner = Vector2(start, start + plaza.canal_width)
	_outer = Vector2(plaza.outer_canal_radius - _half, plaza.outer_canal_radius + _half)
	var joint := plaza.joint_width * 0.5
	_corridor = _half + plaza.curb_width + joint
	_zones = [Vector3(_inner.y + plaza.curb_width + joint + CURVE_MARGIN,
			_outer.x - plaza.curb_width - joint, 1.0),
			Vector3(_outer.y + plaza.curb_width + joint + CURVE_MARGIN * 0.5,
			plaza.radius - plaza.edge_width - joint, 0.0)]


func build() -> void:
	_build_water()
	_build_curbs()


## Radio del borde de adentro del bordillo de adentro de la acequia del centro:
## hasta ahí llega la guarda del sol del centro.
func inner_curb_start() -> float:
	return _inner.x - _floor.curb_width


## True si el punto (X, Z) está a menos de `margin` metros de una acequia o de su bordillo.
func covers(at: Vector2, margin: float) -> bool:
	var reach := at.length()
	var wide := _floor.curb_width + margin
	if absf(reach - (_inner.x + _inner.y) * 0.5) < _half + wide \
			or absf(reach - (_outer.x + _outer.y) * 0.5) < _half + wide:
		return true
	if reach < _inner.y or reach > _outer.x:
		return false
	for theta: float in _angles:
		var axis := PlazaFloor.polar(theta, 1.0)
		if at.dot(axis) > 0.0 and absf(at.dot(axis.orthogonal())) < _half + wide:
			return true
	return false


## Las losas que salen de la celda `corners`: lo que cae en cada zona de
## losas, sin pisar acequias ni bordillos, con cuatro esquinas como mucho.
func clip(corners: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for zone: Vector3 in _zones:
		var piece := _fit_band(corners, zone.x, zone.y)
		if piece.is_empty():
			continue
		var pieces: Array[PackedVector2Array] = [piece]
		if zone.z > 0.5:
			pieces = _cut_straight(pieces)
		for part: PackedVector2Array in pieces:
			if part.size() >= 3:
				var quad := Geo.to_quad(part)
				if _clear(quad):
					out.append(quad)
	return out


## La celda con las esquinas que caen fuera del anillo entre `from` y `to`
## corridas hasta él; vacía si la celda queda entera de un lado.
func _fit_band(corners: PackedVector2Array, from: float, to: float) -> PackedVector2Array:
	var all_out := true
	var all_in := true
	for corner: Vector2 in corners:
		all_out = all_out and corner.length() > to
		all_in = all_in and corner.length() < from
	if all_out or all_in:
		return PackedVector2Array()
	var out := PackedVector2Array()
	for corner: Vector2 in corners:
		var reach := maxf(corner.length(), 0.001)
		out.append(corner * clampf(reach, from, to) / reach)
	return out


## Las piezas partidas por las acequias rectas: queda lo de cada lado.
func _cut_straight(pieces: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	for theta: float in _angles:
		var axis := PlazaFloor.polar(theta, 1.0)
		var side := axis.orthogonal()
		var next: Array[PackedVector2Array] = []
		for piece: PackedVector2Array in pieces:
			var lowest := INF
			var highest := -INF
			var ahead := -INF
			for point: Vector2 in piece:
				lowest = minf(lowest, point.dot(side))
				highest = maxf(highest, point.dot(side))
				ahead = maxf(ahead, point.dot(axis))
			if ahead <= 0.0 or lowest >= _corridor or highest <= -_corridor:
				next.append(piece)
				continue
			for normal: Vector2 in [side, -side]:
				var part := Geo.clip_half(piece, normal, _corridor)
				if part.size() >= 3:
					next.append(part)
		pieces = next
	return pieces


## True si ninguna esquina cae en el pasillo de una acequia recta.
func _clear(quad: PackedVector2Array) -> bool:
	for point: Vector2 in quad:
		var reach := point.length()
		if reach < _inner.y or reach > _outer.x:
			continue
		for theta: float in _angles:
			var axis := PlazaFloor.polar(theta, 1.0)
			if point.dot(axis) > 0.0 and absf(point.dot(axis.orthogonal())) < _corridor - 0.01:
				return false
	return true


## El agua: las dos redondas (con un vértice justo donde llega cada recta) y las rectas.
func _build_water() -> void:
	var f := _floor
	var tuck := _half + TUCK
	var pieces: Array[PackedVector2Array] = []
	for radii: Vector2 in [Vector2(_inner.x - TUCK, _inner.y + TUCK),
			Vector2(_outer.x - TUCK, _outer.y + TUCK)]:
		# El largo de cuerda que se mete WATER_SAG metros en el radio de afuera.
		pieces.append_array(_ring(radii, tuck, sqrt(8.0 * radii.y * WATER_SAG), 0.0, true))
	for theta: float in _angles:
		var axis := PlazaFloor.polar(theta, 1.0)
		var side := axis.orthogonal()
		var from := sqrt(pow(_inner.y + TUCK, 2.0) - tuck * tuck)
		var to := sqrt(pow(_outer.x - TUCK, 2.0) - tuck * tuck)
		var count := maxi(ceili((to - from) / WATER_SEGMENT), 1)
		for index in count:
			var a := lerpf(from, to, float(index) / float(count))
			var b := lerpf(from, to, float(index + 1) / float(count))
			pieces.append(PackedVector2Array([axis * a - side * tuck, axis * b - side * tuck,
					axis * b + side * tuck, axis * a + side * tuck]))
	_mesh.role = TempleKit.ROLE_CANAL
	for piece: PackedVector2Array in pieces:
		var points := _lift(piece, f.floor_height - f.canal_depth)
		var middle := Geo.centroid(piece)
		_mesh.plate(points[0], points[1], points[2], points[3],
				f.canal_color.lerp(f.canal_color.darkened(0.2), _rng.randf()),
				Vector3(middle.x, points[0].y - 1.0, middle.y))
	_mesh.role = TempleKit.ROLE_PLAIN


## Los bordillos: dos por acequia redonda (el que da a una recta se abre) y
## dos por recta, de piedras de `curb_length` metros con su junta.
func _build_curbs() -> void:
	var f := _floor
	var open := _half + f.curb_width
	var gap := f.joint_width * 0.5
	for piece: PackedVector2Array in _ring(Vector2(_inner.x - f.curb_width, _inner.x), 0.0,
			f.curb_length, gap, false):
		_curb(piece, 2)
	for piece: PackedVector2Array in _ring(Vector2(_inner.y, _inner.y + f.curb_width), open,
			f.curb_length, gap, false):
		_curb(piece, 0)
	for piece: PackedVector2Array in _ring(Vector2(_outer.x - f.curb_width, _outer.x), open,
			f.curb_length, gap, false):
		_curb(piece, 2)
	for piece: PackedVector2Array in _ring(Vector2(_outer.y, _outer.y + f.curb_width), 0.0,
			f.curb_length, gap, false):
		_curb(piece, 0)
	for theta: float in _angles:
		var axis := PlazaFloor.polar(theta, 1.0)
		for sign_side: float in [-1.0, 1.0]:
			var side := axis.orthogonal() * sign_side
			var near := Vector2(sqrt(_inner.y * _inner.y - _half * _half),
					sqrt(_outer.x * _outer.x - _half * _half))
			var far := Vector2(sqrt(_inner.y * _inner.y - open * open),
					sqrt(_outer.x * _outer.x - open * open))
			var count := maxi(ceili((near.y - near.x) / f.curb_length), 1)
			for index in count:
				var t := Vector2(float(index), float(index + 1)) / float(count)
				var a := lerpf(near.x, near.y, t.x) + gap
				var b := lerpf(near.x, near.y, t.y) - gap
				var c := lerpf(far.x, far.y, t.y) - gap
				var d := lerpf(far.x, far.y, t.x) + gap
				_curb(PackedVector2Array([axis * a + side * _half, axis * b + side * _half,
						axis * c + side * open, axis * d + side * open]), 0)


## Una piedra del bordillo (esquinas X, Z) y su cara que cae al agua, en el
## lado que va de la esquina `lip` a la siguiente. Más musgo y alguna que
## falta hacia el borde del piso.
func _curb(corners: PackedVector2Array, lip: int) -> void:
	var f := _floor
	var middle := Geo.centroid(corners)
	var ruin := f.ruin(middle)
	if _rng.randf() < ruin * f.curb_missing_chance:
		return
	var color := f.curb_color.lerp(f.joint_color, _rng.randf_range(0.0, 0.15))
	if _rng.randf() < ruin * 0.6:
		color = color.lerp(f.moss_color, _rng.randf_range(0.2, 0.45))
	var top := _lift(corners, f.floor_height + f.curb_raise - _rng.randf_range(0.0, 0.003))
	var inside := Vector3(middle.x, top[0].y - 1.0, middle.y)
	_mesh.plate(top[0], top[1], top[2], top[3], color, inside)
	var low := _lift(corners, f.floor_height - f.canal_depth)
	var next := (lip + 1) % 4
	_mesh.plate(top[lip], top[next], low[next], low[lip], color.darkened(LIP_SHADE),
			Vector3(middle.x, top[0].y, middle.y))


## Las esquinas (X, Z) a `height` metros sobre el suelo, cada una donde está.
func _lift(corners: PackedVector2Array, height: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for corner: Vector2 in corners:
		points.append(Vector3(corner.x, _floor.ground_at(corner.x, corner.y) + height, corner.y))
	return points


## Piezas (adentro desde, adentro hasta, afuera hasta, afuera desde) de un
## anillo entre los radios `radii`, de unos `step` metros, con `gap` metros de
## junta en cada punta. Si `open` > 0 se abre donde llega cada recta, a `open`
## metros de su eje; con `fill`, también devuelve las piezas de esas aberturas.
func _ring(radii: Vector2, open: float, step: float, gap: float,
		fill: bool) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	if open <= 0.0 or _angles.is_empty():
		var start := _angles[0] if not _angles.is_empty() else 0.0
		_arc(pieces, radii, Vector4(start, start + TAU, start, start + TAU), step, gap)
		return pieces
	var spread := Vector2(asin(minf(open / radii.x, 1.0)), asin(minf(open / radii.y, 1.0)))
	for index in _angles.size():
		var theta := _angles[index]
		var next := _angles[(index + 1) % _angles.size()]
		if next <= theta:
			next += TAU
		_arc(pieces, radii, Vector4(theta + spread.x, next - spread.x, theta + spread.y,
				next - spread.y), step, gap)
		if fill:
			pieces.append(PackedVector2Array([PlazaFloor.polar(theta - spread.x, radii.x),
					PlazaFloor.polar(theta + spread.x, radii.x),
					PlazaFloor.polar(theta + spread.y, radii.y),
					PlazaFloor.polar(theta - spread.y, radii.y)]))
	return pieces


## Agrega a `pieces` el arco entre los ángulos `spans` (x a y en el radio de
## adentro, z a w en el de afuera), partido en piezas de unos `step` metros.
func _arc(pieces: Array[PackedVector2Array], radii: Vector2, spans: Vector4, step: float,
		gap: float) -> void:
	var count := maxi(ceili((spans.w - spans.z) * (radii.x + radii.y) * 0.5 / step), 1)
	for index in count:
		var t := Vector2(float(index), float(index + 1)) / float(count)
		pieces.append(PackedVector2Array([
				PlazaFloor.polar(lerpf(spans.x, spans.y, t.x) + gap / radii.x, radii.x),
				PlazaFloor.polar(lerpf(spans.x, spans.y, t.y) - gap / radii.x, radii.x),
				PlazaFloor.polar(lerpf(spans.z, spans.w, t.y) - gap / radii.y, radii.y),
				PlazaFloor.polar(lerpf(spans.z, spans.w, t.x) + gap / radii.y, radii.y)]))
