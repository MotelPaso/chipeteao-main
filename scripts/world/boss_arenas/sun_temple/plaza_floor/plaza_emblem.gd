class_name PlazaEmblem
extends RefCounted
## El sol de mosaico del centro de un PlazaFloor: un botón y un disco de oro,
## un anillo rojo fuego, uno de piedra clara, los rayos (oro y rojo
## alternados, de base ancha y en punta, cada uno en dos piedras) con piedra
## clara entre ellos y un anillo de afuera de piedras de oro y rojo
## alternadas. Afuera del sol, hasta el bordillo de la acequia redonda, una
## guarda de dientes de oro que apuntan hacia afuera, con piedra clara entre
## ellos. Lo crea PlazaFloor con .new(); el radio, la cantidad de rayos y los
## colores son exports de él, que esta clase lee del piso que recibe.

## Radios del mosaico en fracción de emblem_radius: el botón, el disco de oro,
## el anillo rojo, el anillo claro, la cintura de los rayos y el comienzo del
## anillo de afuera (que llega hasta 1).
const RINGS: Array[float] = [0.05, 0.21, 0.33, 0.41, 0.66, 0.87]
## Medio ancho de la base de un rayo, en fracción de la porción del círculo que le toca.
const RAY_BASE: float = 0.4
## Ancho de un rayo en su cintura, en fracción de su base.
const RAY_WAIST: float = 0.45
## Dientes de oro de la guarda de afuera del sol.
const COLLAR_TEETH: int = 36
## Guarda más angosta que esto, en metros, no se dibuja.
const COLLAR_MIN_WIDTH: float = 0.25

var _floor: PlazaFloor
var _mesh: LowPolyMesh
var _rng: RandomNumberGenerator


## `plaza` da el radio, los rayos, los colores y las losas; `mesh` es la malla
## del piso; `rng` es su generador.
func _init(plaza: PlazaFloor, mesh: LowPolyMesh, rng: RandomNumberGenerator) -> void:
	_floor = plaza
	_mesh = mesh
	_rng = rng


## Arma el sol y, si `collar_to` (metros) deja lugar, la guarda de dientes
## entre el borde del sol y ese radio.
func build(collar_to: float = -1.0) -> void:
	var f := _floor
	var size := f.emblem_radius
	_hub(size * RINGS[0])
	_ring(Vector2(size * RINGS[0], size * RINGS[1]), 8, f.gold_color, f.gold_color.darkened(0.1))
	_ring(Vector2(size * RINGS[1], size * RINGS[2]), 12, f.ember_color,
			f.ember_color.darkened(0.12))
	_ring(Vector2(size * RINGS[2], size * RINGS[3]), 16, f.pale_color, f.pale_color.darkened(0.08))
	_rays(size * RINGS[3], size * RINGS[4], size * RINGS[5])
	_ring(Vector2(size * RINGS[5], size), 24, f.gold_color, f.ember_color)
	if collar_to - size >= COLLAR_MIN_WIDTH:
		_collar(size, collar_to)


## El botón del medio: un octógono de oro.
func _hub(reach: float) -> void:
	var f := _floor
	var inner := maxf(reach - f.joint_width * 0.5, 0.05)
	var points := PackedVector3Array()
	for index in 8:
		var spot := PlazaFloor.polar(TAU * (float(index) + 0.5) / 8.0, inner)
		points.append(Vector3(spot.x, f.ground_at(spot.x, spot.y) + f.floor_height, spot.y))
	_mesh.cap(points, f.gold_color.lightened(0.1), Vector3(0.0, -10.0, 0.0))


## Un anillo de `count` piedras entre los radios `radii`, alternando `a` y `b`.
func _ring(radii: Vector2, count: int, a: Color, b: Color) -> void:
	var sector := TAU / float(count)
	for index in count:
		var from := sector * float(index)
		var color := (a if index % 2 == 0 else b).lerp(_floor.joint_color, _rng.randf_range(0.0, 0.1))
		_floor.polar_stone(_mesh, [Vector2(from, radii.x), Vector2(from + sector, radii.x),
				Vector2(from + sector, radii.y), Vector2(from, radii.y)], color, 0.0)


## Los rayos, de `start` hasta la punta en `tip`, partidos en dos piedras en
## `waist`, con piedra clara entre un rayo y el siguiente.
func _rays(start: float, waist: float, tip: float) -> void:
	var f := _floor
	var count := maxi(f.emblem_rays, 4)
	var sector := TAU / float(count)
	var base := sector * RAY_BASE
	var narrow := base * RAY_WAIST
	for index in count:
		var theta := sector * float(index)
		var next := theta + sector
		var middle := theta + sector * 0.5
		var color := f.gold_color if index % 2 == 0 else f.ember_color
		var pale := f.pale_color.lerp(f.joint_color, _rng.randf_range(0.0, 0.1))
		f.polar_stone(_mesh, [Vector2(theta - base, start), Vector2(theta + base, start),
				Vector2(theta + narrow, waist), Vector2(theta - narrow, waist)], color, 0.0)
		# La punta es un triángulo: su última esquina va dos veces.
		f.polar_stone(_mesh, [Vector2(theta - narrow, waist), Vector2(theta + narrow, waist),
				Vector2(theta, tip), Vector2(theta, tip)], color, 0.0)
		f.polar_stone(_mesh, [Vector2(theta + base, start), Vector2(next - base, start),
				Vector2(next - narrow, waist), Vector2(theta + narrow, waist)], pale, 0.0)
		f.polar_stone(_mesh, [Vector2(theta + narrow, waist), Vector2(middle, waist),
				Vector2(middle, tip), Vector2(theta, tip)], pale, 0.0)
		f.polar_stone(_mesh, [Vector2(middle, waist), Vector2(next - narrow, waist),
				Vector2(next, tip), Vector2(middle, tip)], pale, 0.0)


## La guarda: dientes de oro con la base en `from` y la punta en `to`, y
## dientes de piedra clara al revés entre ellos.
func _collar(from: float, to: float) -> void:
	var f := _floor
	var sector := TAU / float(COLLAR_TEETH)
	for index in COLLAR_TEETH:
		var theta := sector * float(index)
		var gold := (f.gold_color if index % 2 == 0 else f.gold_color.darkened(0.08)).lerp(
				f.joint_color, _rng.randf_range(0.0, 0.08))
		var pale := f.pale_color.lerp(f.joint_color, _rng.randf_range(0.0, 0.12))
		# Un triángulo: su última esquina va dos veces.
		f.polar_stone(_mesh, [Vector2(theta, from), Vector2(theta + sector, from),
				Vector2(theta + sector * 0.5, to), Vector2(theta + sector * 0.5, to)], gold, 0.0)
		f.polar_stone(_mesh, [Vector2(theta + sector * 0.5, to), Vector2(theta + sector, from),
				Vector2(theta + sector * 1.5, to), Vector2(theta + sector * 1.5, to)], pale, 0.0)
