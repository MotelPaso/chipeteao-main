class_name JungleLianas
extends Node3D
## Las LIANAS de la selva del Templo del sol: tallos finos que cuelgan en
## arcos entre las copas de los árboles que rodean la plaza (si son varios por
## arco, se enroscan entre sí) y lianas sueltas que caen de las copas y de los
## arcos con un manojo de hojas en la punta; algunas llevan una sarta de
## flores chicas (rosadas: no brillan en el infierno). Las anclas (`anchors`) son puntos
## de las copas en el espacio de este nodo; sin anclas el nodo arma su propio
## anillo, así se ve aunque esté solo. Todo sale de `shape_seed`: la misma
## semilla da las mismas lianas.
##
## Es decorado: va en el origen de la arena, es una sola malla (LowPolyMesh,
## color de vértice) sin sombra y no tiene colisión. Arde con el infierno de
## Mythos: las hojas y el musgo se encienden, los tallos se carbonizan.

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

## Lados del tubo de cada liana.
const SIDES: int = 5
## Tramos de cada liana suelta.
const HANG_SEGMENTS: int = 6
## Hojas del manojo de la punta de una liana suelta.
const TUFT_LEAVES: int = 4
## Cuánto se aleja una liana de su compañera cuando se enroscan, en radios de la más gruesa.
const CURL_REACH: float = 1.4

@export_group("Anclas")
## Puntos de las copas de donde cuelgan las lianas, en metros y en el espacio de este nodo. Vacío = un anillo propio (ring_radius, count y las alturas de abajo).
@export var anchors: PackedVector3Array = PackedVector3Array()
## Radio del anillo de anclas propio, en metros.
@export var ring_radius: float = 66.0
## Anclas del anillo propio.
@export_range(3, 64) var count: int = 18
## Altura mínima de un ancla del anillo propio, en metros.
@export var height_min: float = 22.0
## Altura máxima de un ancla del anillo propio, en metros.
@export var height_max: float = 34.0
## Semilla de la forma: la misma semilla da las mismas lianas.
@export var shape_seed: int = 0

@export_group("Arcos")
## Con cuántas de sus vecinas más cercanas se une cada ancla.
@export_range(1, 4) var links_per_anchor: int = 2
## Largo máximo de un arco, en metros: dos anclas más lejanas no se unen.
@export var max_span: float = 42.0
## Cuánto baja como mínimo el centro de un arco, en metros.
@export var sag_min: float = 4.0
## Cuánto baja como máximo el centro de un arco, en metros.
@export var sag_max: float = 9.0
## Lianas por arco como máximo (se enroscan entre sí).
@export_range(1, 4) var strands_max: int = 2
## Radio mínimo de una liana, en metros.
@export var thickness_min: float = 0.1
## Radio máximo de una liana, en metros.
@export var thickness_max: float = 0.2
## Tramos rectos de cada arco: más tramos, curva más suave (y más triángulos).
@export_range(4, 24) var segments: int = 10
## Probabilidad (0-1) de que un tramo de arco lleve una hoja.
@export_range(0.0, 1.0) var leaf_chance: float = 0.35

@export_group("Colgantes")
## Lianas sueltas que cuelgan de las anclas y de los arcos.
@export_range(0, 120) var hanging_count: int = 24
## Largo mínimo de una liana suelta, en metros.
@export var hang_length_min: float = 5.0
## Largo máximo de una liana suelta, en metros.
@export var hang_length_max: float = 14.0
## Metros sobre el suelo hasta donde baja, como mucho, la punta de una liana suelta.
@export var hang_clearance: float = 4.0
## Tamaño del manojo de hojas de la punta, en metros.
@export var tuft_size: float = 1.0

@export_group("Colores")
## Tallo de las lianas.
@export var liana_color: Color = Color(0.34, 0.3, 0.2)
## Musgo sobre los tallos.
@export var moss_color: Color = Color(0.3, 0.46, 0.16)
## Probabilidad (0-1) de que un tramo de tallo tenga musgo.
@export_range(0.0, 1.0) var moss_chance: float = 0.3
## Hojas.
@export var leaf_color: Color = Color(0.2, 0.46, 0.13)
## Hojas nuevas, más claras.
@export var leaf_bright_color: Color = Color(0.4, 0.62, 0.2)

@export_group("Flores")
## Probabilidad (0-1) de que una liana lleve una sarta de flores.
@export_range(0.0, 1.0) var bloom_chance: float = 0.45
## Flores de cada sarta, como máximo.
@export_range(1, 12) var blooms_per_string: int = 5
## Radio de cada flor, en metros.
@export var bloom_size: float = 0.18
## Color de las flores (un rosado: con rojo > verde > azul y muy vivo, brillaría en el infierno).
@export var bloom_color: Color = Color(0.86, 0.36, 0.62)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _view: MeshInstance3D = null
var _faces: int = 0
## La línea de cada liana de arco, para colgar de ellas las sueltas.
var _arc_paths: Array[PackedVector3Array] = []
## La línea de cada liana suelta, para las flores.
var _hang_paths: Array[PackedVector3Array] = []


func _ready() -> void:
	rebuild()


## Arma las lianas (o las vuelve a armar) con las anclas de ahora: sirve si
## alguien llena `anchors` desde código después de _ready.
func rebuild() -> void:
	if _view != null:
		remove_child(_view)
		_view.queue_free()
		_view = null
	_rng.seed = shape_seed
	_terrain = JungleParts.terrain_of(self)
	_arc_paths.clear()
	_hang_paths.clear()
	var points := anchors if not anchors.is_empty() else _ring_anchors()
	var mesh := LowPolyMesh.new(shape_seed)
	for pair: Vector2i in _pairs(points):
		_build_arc(mesh, points[pair.x], points[pair.y])
	_build_hanging(mesh, points)
	_build_blooms(mesh)
	_faces = mesh.face_count()
	if mesh.is_empty():
		return
	_view = mesh.instance("Lianas")
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	TempleKit.dress_jungle(self)


## Triángulos de todas las lianas (para medir su costo).
func triangle_count() -> int:
	return _faces


# --- privados ---------------------------------------------------------------------

## Las anclas del anillo propio: `count` puntos repartidos alrededor del
## centro, a ring_radius metros (un poco más o menos) y a alturas al azar.
func _ring_anchors() -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in count:
		var angle := TAU * (float(index) + _rng.randf_range(-0.25, 0.25)) / float(count)
		var reach := ring_radius * _rng.randf_range(0.94, 1.06)
		points.append(Vector3(cos(angle) * reach, _rng.randf_range(height_min, height_max),
				sin(angle) * reach))
	return points


## Los arcos: cada ancla con sus `links_per_anchor` vecinas más cercanas, sin
## repetir un par ni unir anclas a más de max_span metros.
func _pairs(points: PackedVector3Array) -> Array[Vector2i]:
	var taken: Dictionary[Vector2i, bool] = {}
	var out: Array[Vector2i] = []
	for index in points.size():
		var from := points[index]
		var others: Array[int] = []
		for other in points.size():
			if other != index:
				others.append(other)
		others.sort_custom(func(a: int, b: int) -> bool:
			return from.distance_squared_to(points[a]) < from.distance_squared_to(points[b]))
		for rank in mini(links_per_anchor, others.size()):
			var pair := Vector2i(mini(index, others[rank]), maxi(index, others[rank]))
			if taken.has(pair) or from.distance_to(points[others[rank]]) > max_span:
				continue
			taken[pair] = true
			out.append(pair)
	return out


## Las lianas de un arco entre `from` y `to`: cuelgan con una panza de sag_min
## a sag_max metros y, si son varias, se enroscan una con otra.
func _build_arc(mesh: LowPolyMesh, from: Vector3, to: Vector3) -> void:
	var strands := _rng.randi_range(1, strands_max)
	var sag := _rng.randf_range(sag_min, sag_max)
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var side := Vector3(-flat.z, 0.0, flat.x).normalized() if flat.length_squared() > 0.01 \
			else Vector3.RIGHT
	var twist := _rng.randf_range(2.0, 4.0)
	var curl := 0.0 if strands == 1 else thickness_max * CURL_REACH
	for strand in strands:
		var phase := TAU * float(strand) / float(strands)
		var thick := _rng.randf_range(thickness_min, thickness_max)
		var own_sag := sag * _rng.randf_range(0.9, 1.1)
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step in segments + 1:
			var t := float(step) / float(segments)
			var turn := phase + twist * TAU * t
			path.append(from.lerp(to, t) + Vector3.DOWN * own_sag * 4.0 * t * (1.0 - t)
					+ (side * cos(turn) + Vector3.UP * sin(turn)) * curl)
			radii.append(thick)
		JungleParts.tube(mesh, _rng, path, radii, SIDES, liana_color, moss_color, moss_chance)
		_dress_arc(mesh, path, side)
		_arc_paths.append(path)


## Hojas sueltas a lo largo de una liana de arco, colgando hacia un costado.
func _dress_arc(mesh: LowPolyMesh, path: PackedVector3Array, side: Vector3) -> void:
	for step in range(1, path.size() - 1):
		if _rng.randf() >= leaf_chance:
			continue
		var lean := side * (1.0 if _rng.randf() < 0.5 else -1.0)
		var size := _rng.randf_range(0.5, 0.85)
		var hang := (lean + Vector3.DOWN).normalized()
		var tone := leaf_color if _rng.randf() < 0.6 else leaf_bright_color
		JungleParts.leaf(mesh, path[step], path[step] + hang * size, lean + Vector3.UP, size * 0.5,
				tone)


## Las lianas sueltas: caen de un ancla o de un punto de un arco con una curva
## suave y terminan en un manojo de hojas, sin llegar al suelo.
func _build_hanging(mesh: LowPolyMesh, points: PackedVector3Array) -> void:
	if points.is_empty():
		return
	for _strand in hanging_count:
		var start := points[_rng.randi() % points.size()]
		if not _arc_paths.is_empty() and _rng.randf() < 0.6:
			var arc := _arc_paths[_rng.randi() % _arc_paths.size()]
			start = arc[_rng.randi_range(1, arc.size() - 2)]
		var lowest := JungleParts.ground_y(self, _terrain, start) + hang_clearance
		var drop := minf(_rng.randf_range(hang_length_min, hang_length_max), start.y - lowest)
		if drop < 1.0:
			continue
		var drift := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)) * 0.6
		var thick := _rng.randf_range(thickness_min, (thickness_min + thickness_max) * 0.5)
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step in HANG_SEGMENTS + 1:
			var t := float(step) / float(HANG_SEGMENTS)
			path.append(start + Vector3.DOWN * drop * t + drift * sin(t * PI * 0.8))
			radii.append(thick * lerpf(1.0, 0.7, t))
		JungleParts.tube(mesh, _rng, path, radii, SIDES, liana_color, moss_color, moss_chance)
		_tuft(mesh, path[path.size() - 1])
		_hang_paths.append(path)


## Sartas de flores chicas a lo largo de algunas lianas. Usan su propio RNG:
## agregarlas no cambia la forma de las lianas.
func _build_blooms(mesh: LowPolyMesh) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed + 1
	for path: PackedVector3Array in _arc_paths + _hang_paths:
		if rng.randf() >= bloom_chance:
			continue
		var start := rng.randi_range(1, maxi(path.size() - 3, 1))
		for step in range(start, mini(start + blooms_per_string, path.size())):
			var spot := path[step] + Vector3(rng.randf_range(-0.15, 0.15), -0.12,
					rng.randf_range(-0.15, 0.15))
			var tone := bloom_color.lightened(rng.randf() * 0.2)
			mesh.blob(spot, Vector3(bloom_size, bloom_size * 0.7, bloom_size), tone, 4, 2, 0.2)


## El manojo de hojas de la punta de una liana suelta: un bulto chico y unas
## hojas que caen alrededor.
func _tuft(mesh: LowPolyMesh, tip: Vector3) -> void:
	var tone := leaf_color.lerp(leaf_bright_color, _rng.randf())
	mesh.blob(tip, Vector3(tuft_size, tuft_size * 0.7, tuft_size) * 0.42, tone, 6, 3, 0.25)
	var turn := _rng.randf() * TAU
	for index in TUFT_LEAVES:
		var around := turn + TAU * float(index) / float(TUFT_LEAVES)
		var hang := Vector3(cos(around), -1.1, sin(around)).normalized()
		var face := Vector3(cos(around), 0.9, sin(around))
		JungleParts.leaf(mesh, tip, tip + hang * tuft_size, face, tuft_size * 0.45, tone)
