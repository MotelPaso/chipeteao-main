class_name ColossalHeadShape
extends RefCounted
## La FORMA de una cabeza colosal (la usa ColossalHead): su perfil de abajo
## arriba, el contorno de cada corte y la Z de la cara. Solo geometría: los
## colores, el desgaste y lo que frena los arma la cabeza.

## Perfil de abajo arriba: (alto / alto de la coronilla, ancho y fondo
## relativos). La banda del casco es el escalón entre 0,72 y 0,82.
const PROFILE: Array[Vector3] = [Vector3(0.0, 0.82, 0.8), Vector3(0.1, 0.88, 0.86),
		Vector3(0.24, 0.95, 0.93), Vector3(0.4, 1.0, 0.97), Vector3(0.55, 1.0, 1.0),
		Vector3(0.66, 0.99, 1.0), Vector3(0.705, 0.98, 0.99), Vector3(0.72, 1.06, 1.07),
		Vector3(0.82, 1.06, 1.07), Vector3(0.835, 0.97, 0.98), Vector3(0.92, 0.88, 0.9),
		Vector3(0.97, 0.68, 0.72), Vector3(1.0, 0.36, 0.4)]
## Curvatura de la cara y de la nuca (superelipse: más alto, más plano).
const FRONT_POWER: float = 3.4
const BACK_POWER: float = 2.3

var _width: float = 4.6
var _depth: float = 4.2
var _crown: float = 4.4


## Una cabeza de `width` metros de ancho y `depth` de fondo, con la coronilla a `crown` metros.
func _init(width: float, depth: float, crown: float) -> void:
	_width = width
	_depth = depth
	_crown = maxf(crown, 0.01)


## Medio ancho y medio fondo de la cabeza a `y` metros sobre el suelo, según PROFILE.
func half_at(y: float) -> Vector2:
	var share := y / _crown
	var reached := PROFILE[0]
	for entry: Vector3 in PROFILE:
		if entry.x >= share:
			var k := clampf((share - reached.x) / maxf(entry.x - reached.x, 0.001), 0.0, 1.0)
			reached = reached.lerp(entry, k)
			break
		reached = entry
	return Vector2(reached.y * _width, reached.z * _depth) * 0.5


## Z de la cara (el lado +Z) en `x` a `y` metros.
func front_z(x: float, y: float) -> float:
	var half := half_at(y)
	var across := clampf(absf(x) / half.x, 0.0, 1.0)
	return half.y * pow(1.0 - pow(across, FRONT_POWER), 1.0 / FRONT_POWER)


## Contorno a `angle` radianes (0 = +X, PI/2 = la cara): superelipse más plana de frente.
static func outline(angle: float, half: Vector2) -> Vector2:
	var c := cos(angle)
	var s := sin(angle)
	var power := FRONT_POWER if s > 0.0 else BACK_POWER
	return Vector2(half.x * signf(c) * pow(absf(c), 2.0 / power),
			half.y * signf(s) * pow(absf(s), 2.0 / power))


## Une las secciones `sections` (anillos de igual cantidad de puntos) y tapa
## las dos puntas; la sección vecina de cada punta queda del lado de adentro.
static func sweep(mesh: LowPolyMesh, sections: Array[PackedVector3Array], color: Color) -> void:
	for index in sections.size() - 1:
		mesh.band(sections[index], sections[index + 1], color)
	var last := sections.size() - 1
	mesh.cap(sections[0], color, sections[1][0])
	mesh.cap(sections[last], color, sections[last - 1][0])
