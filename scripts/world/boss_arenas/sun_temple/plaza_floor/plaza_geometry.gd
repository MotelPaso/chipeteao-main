extends RefCounted
## Cuentas con polígonos (X, Z) del piso de la plaza: recortar contra una
## recta, dejar en cuatro esquinas, achicar, partir y medir. Solo funciones
## estáticas; PlazaFloor y sus ayudantes de esta carpeta lo cargan con preload.


## Superficie con signo del polígono: positiva en el orden en que se arman
## las losas; negativa si un recorte lo dio vuelta.
static func signed_area(points: PackedVector2Array) -> float:
	var total := 0.0
	for index in points.size():
		var next := points[(index + 1) % points.size()]
		total += points[index].x * next.y - next.x * points[index].y
	return total * 0.5


## El promedio de las esquinas.
static func centroid(points: PackedVector2Array) -> Vector2:
	var center := Vector2.ZERO
	for point: Vector2 in points:
		center += point / float(points.size())
	return center


## Los puntos corridos hacia su centro `by` metros (o menos, si el polígono es
## angosto): así quedan juntas entre piedras vecinas.
static func inset(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var center := centroid(points)
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point.move_toward(center, minf(by, point.distance_to(center) * 0.4)))
	return out


## Lo del polígono que queda del lado de la recta donde `point.dot(normal)`
## es al menos `offset` (Sutherland-Hodgman con un solo borde).
static func clip_half(points: PackedVector2Array, normal: Vector2, offset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := points.size()
	for index in count:
		var a := points[index]
		var b := points[(index + 1) % count]
		var from := a.dot(normal) - offset
		var to := b.dot(normal) - offset
		if from >= 0.0:
			out.append(a)
		if (from >= 0.0) != (to >= 0.0):
			out.append(a.lerp(b, from / (from - to)))
	return out


## El polígono con cuatro esquinas como mucho: saca las que menos superficie
## aportan (así el recorte solo achica la losa). Un triángulo repite su última
## esquina, que es como PlazaFloor.stone() arma una losa de tres puntas.
static func to_quad(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	while out.size() > 4:
		var weakest := 0
		var least := INF
		for index in out.size():
			var before := out[(index + out.size() - 1) % out.size()]
			var after := out[(index + 1) % out.size()]
			var area := absf((out[index] - before).cross(after - before))
			if area < least:
				least = area
				weakest = index
		out.remove_at(weakest)
	if out.size() == 3:
		out.append(out[2])
	return out


## True si las cuatro esquinas son distintas (no es un triángulo con la última repetida).
static func is_quad(points: PackedVector2Array) -> bool:
	return points.size() == 4 and points[2].distance_squared_to(points[3]) > 0.0001


## La distancia más corta de `center` a los lados del polígono, en metros:
## cuánto cabe alrededor de ese punto sin salirse.
static func inner_reach(points: PackedVector2Array, center: Vector2) -> float:
	var reach := INF
	for index in points.size():
		var a := points[index]
		var b := points[(index + 1) % points.size()]
		if a.distance_squared_to(b) < 0.0001:
			continue
		reach = minf(reach, Geometry2D.get_closest_point_to_segment(center, a, b).distance_to(center))
	return reach


## Las dos mitades de una losa de cuatro esquinas partida por una línea entre
## dos lados opuestos, separadas `gap` metros.
static func crack(corners: PackedVector2Array, rng: RandomNumberGenerator,
		gap: float) -> Array[PackedVector2Array]:
	var first := 0 if rng.randf() < 0.5 else 1
	var cut := corners[first].lerp(corners[(first + 1) % 4], rng.randf_range(0.3, 0.7))
	var end := corners[(first + 2) % 4].lerp(corners[(first + 3) % 4], rng.randf_range(0.3, 0.7))
	var apart := (end - cut).orthogonal().normalized() * gap * 0.5
	if (corners[first] - cut).dot(apart) < 0.0:
		apart = -apart
	return [PackedVector2Array([corners[first], cut + apart, end + apart, corners[(first + 3) % 4]]),
			PackedVector2Array([cut - apart, corners[(first + 1) % 4], corners[(first + 2) % 4],
					end - apart])]
