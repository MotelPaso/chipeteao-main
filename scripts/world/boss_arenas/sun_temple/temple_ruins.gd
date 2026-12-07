class_name TempleRuins
extends Node3D
## El cerco en ruinas del patio del Templo del sol, todo por FUERA de la
## plaza y detrás de las gradas (TempleTerraces): un anillo de muros
## escalonados (cada escalón más alto hacia afuera, contados desde
## `wall_base`, el alto de las gradas) partido en tramos, con derrumbes llenos
## de bloques caídos, trechos caídos sin sus escalones de arriba, musgo,
## lianas y algún bloque suelto arriba. Deja tres aberturas: al norte, donde
## baja la escalera de la pirámide, al oeste, la de la cascada, y al sur, la
## entrada, con una puerta de dos pilares y dintel tallado y la calzada de
## losas que sale por ella, con un par de estelas cada tanto. Por el cerco hay
## estelas y estatuas rotas con soles tallados.
##
## Va en el origen de la arena y no choca con nada: es puro dibujo. Todo se
## arma en _ready desde `shape_seed` en tres mallas (una por tercio del
## anillo, así la cámara no dibuja lo que tiene a la espalda) que arden con el
## infierno de Mythos; los muros y la calzada siguen el suelo del Terrain. La
## puerta y la calzada las arma RuinGate; las estelas, RuinStelae; las de la
## calzada, RuinRoadStelae; los derrumbes y trechos caídos, RuinCollapse (todos
## en temple_ruins/, junto a este script).

const RuinCollapse := preload(
		"res://scripts/world/boss_arenas/sun_temple/temple_ruins/ruin_collapse.gd")
const RuinMasonry := preload(
		"res://scripts/world/boss_arenas/sun_temple/temple_ruins/ruin_masonry.gd")
const RuinRoadStelae := preload(
		"res://scripts/world/boss_arenas/sun_temple/temple_ruins/ruin_road_stelae.gd")

## Tercios del anillo, de a 120° desde el norte (-Z) hacia el este (+X):
## noreste, sur (con la puerta y la calzada) y noroeste.
const SECTOR_NAMES: Array[String] = ["RuinsNortheast", "RuinsSouth", "RuinsNorthwest"]
## Cuánto sobresale hacia la plaza el remate de cada escalón, en metros.
const COPING_PROUD: float = 0.1
## Cuánto puede sobresalir un sillar común, en metros (cada uno, al azar).
const BLOCK_PROUD_MAX: float = 0.05
## Junta entre sillares vecinos de una hilada, en metros: deja ver la piedra
## oscura de atrás.
const BLOCK_JOINT: float = 0.06
## Metros que la primera hilada y los rellenos bajan bajo el suelo.
const GROUND_SINK: float = 0.4
## Metros entre el borde de un escalón y lo que se tira encima de él.
const EDGE_MARGIN: float = 0.5

@export_group("Cerco")
## Semilla de la forma: la misma semilla da las mismas ruinas.
@export var shape_seed: int = 0
## Radio donde empieza el cerco (el borde del remate que mira a la plaza), en metros: detrás de las gradas.
@export var inner_radius: float = 62.5
## Radio donde termina el cerco, en metros.
@export var outer_radius: float = 67.0
## Altura sobre el suelo desde donde se cuentan los escalones del muro, en metros (el alto de las gradas de delante).
@export var wall_base: float = 2.7
## Alto de cada escalón del cerco, de adentro hacia afuera, en metros (uno por escalón).
@export var step_heights: PackedFloat32Array = PackedFloat32Array([1.2, 2.1, 3.0])
## Medio ancho de la abertura norte, por donde baja la escalera de la pirámide, en metros de X.
@export var north_opening: float = 13.0
## Medio ancho de la abertura sur, la de la puerta, en metros de X.
@export var south_opening: float = 6.0
## Medio ancho de la abertura oeste, la de la cascada, en metros de Z (0 = sin abertura).
@export var west_opening: float = 19.0
## Zonas (X, Z, ancho, fondo) donde no va ningún muro: el pie de la pirámide.
@export var keep_clear: Array[Rect2] = [Rect2(-21.0, -99.0, 42.0, 41.5)]

@export_group("Muros")
## Largo mínimo de un tramo de muro entero, en metros.
@export var segment_length_min: float = 9.0
## Largo máximo de un tramo de muro entero, en metros.
@export var segment_length_max: float = 20.0
## Largo mínimo de un derrumbe entre tramos, en metros.
@export var breach_length_min: float = 2.5
## Largo máximo de un derrumbe entre tramos, en metros.
@export var breach_length_max: float = 6.0
## Largo de cada trozo de muro, en metros (cada trozo tiene su propio alto).
@export_range(1.0, 10.0, 0.1) var chunk_length: float = 3.6
## Alto buscado de cada hilada de sillares, en metros.
@export_range(0.3, 2.0, 0.05) var course_height: float = 0.65
## Largo mínimo de un sillar, en metros.
@export_range(0.4, 6.0, 0.1) var block_length_min: float = 1.3
## Largo máximo de un sillar, en metros.
@export_range(0.4, 6.0, 0.1) var block_length_max: float = 2.4
## Probabilidad de que un trozo esté desmoronado arriba (0-1).
@export_range(0.0, 1.0) var crumble_chance: float = 0.35
## Cuánto baja como mucho un trozo desmoronado, en fracción de su alto (0-1).
@export_range(0.0, 1.0) var crumble_depth: float = 0.35
## Probabilidad de que un tramo tenga un trecho caído, sin sus escalones de arriba (0-1).
@export_range(0.0, 1.0) var fallen_chance: float = 0.5
## Largo mínimo de un trecho caído, en metros.
@export var fallen_length_min: float = 4.0
## Largo máximo de un trecho caído, en metros.
@export var fallen_length_max: float = 8.0

@export_group("Escombros y desgaste")
## Bloques caídos por metro de derrumbe.
@export var rubble_per_meter: float = 1.6
## Probabilidad de que un escalón de un trozo tenga un bloque suelto encima (0-1).
@export_range(0.0, 1.0) var loose_block_chance: float = 0.15
## Probabilidad de que un escalón de un trozo tenga musgo arriba (0-1).
@export_range(0.0, 1.0) var moss_chance: float = 0.4
## Probabilidad de que un escalón de un trozo tenga una liana colgando hacia la plaza (0-1).
@export_range(0.0, 1.0) var vine_chance: float = 0.22
## Probabilidad de que un sillar tenga musgo (0-1).
@export_range(0.0, 1.0) var mossy_block_chance: float = 0.16

@export_group("Estelas")
## Estelas y estatuas rotas repartidas por el cerco (las que caen en una abertura no van).
@export_range(0, 24) var stela_count: int = 8
## Alto de una estela entera, en metros (las rotas, menos).
@export var stela_height: float = 3.2
## Probabilidad de que una estela esté partida (0-1).
@export_range(0.0, 1.0) var broken_stela_chance: float = 0.5

@export_group("Puerta y calzada")
## X de cada pilar de la puerta (uno a cada lado), en metros.
@export var gate_pillar_x: float = 5.0
## Z de la puerta, en metros.
@export var gate_z: float = 57.0
## Alto de los pilares, en metros (el dintel va encima).
@export var gate_height: float = 9.0
## Lado de cada pilar, en metros.
@export var gate_pillar_width: float = 1.7
## Alto del dintel, en metros.
@export var lintel_height: float = 1.3
## Z donde empieza la calzada, en metros.
@export var causeway_start: float = 56.0
## Z donde termina la calzada, en metros.
@export var causeway_end: float = 97.0
## Ancho de la calzada con sus piedras de borde, en metros.
@export var causeway_width: float = 7.0
## Matas de maleza en la calzada.
@export_range(0, 200) var causeway_weeds: int = 50
## Probabilidad de que falte una losa de la calzada (0-1).
@export_range(0.0, 1.0) var missing_flag_chance: float = 0.06
## Metros finales de la calzada en que faltan cada vez más losas (se pierde en la selva).
@export var causeway_fade: float = 10.0
## Metros entre un par de estelas de la calzada y el siguiente (el primero, a esa distancia de la puerta).
@export var road_stela_spacing: float = 12.0
## Alto de una estela de la calzada, en metros.
@export var road_stela_height: float = 2.8
## Metros entre el borde de la calzada y cada estela.
@export var road_stela_margin: float = 1.0
## Cuánto se hunde el último par de estelas, en fracción de su alto (0-1).
@export_range(0.0, 0.9) var road_last_sink: float = 0.45
## Cuánto se ladea el último par de estelas, en radianes.
@export_range(0.0, 0.8) var road_last_lean: float = 0.3

@export_group("Colores")
## Piedra de los muros.
@export var stone_color: Color = Color(0.64, 0.58, 0.48)
## Piedra oscura de atrás de las juntas y de los rellenos.
@export var stone_dark_color: Color = Color(0.46, 0.42, 0.36)
## Remate de los muros, relieves y losas de la calzada.
@export var carving_color: Color = Color(0.72, 0.66, 0.55)
## Musgo.
@export var moss_color: Color = Color(0.32, 0.47, 0.22)
## Lianas.
@export var vine_color: Color = Color(0.24, 0.4, 0.18)
## Maleza de la calzada.
@export var weed_color: Color = Color(0.36, 0.55, 0.24)
## Grietas.
@export var crack_color: Color = Color(0.15, 0.14, 0.13)
## Incrustaciones de oro.
@export var gold_color: Color = Color(0.92, 0.72, 0.3)
## Incrustaciones rojo fuego.
@export var ember_color: Color = Color(0.85, 0.36, 0.16)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _meshes: Array[LowPolyMesh] = []
var _triangles: int = 0
## Lo alto de cada trozo del escalón de adentro: (desde, hasta, alto) en radianes y metros.
var _inner_tops: Array[Vector3] = []
var _collapse: RuinCollapse = null


func _ready() -> void:
	_rng.seed = shape_seed
	_terrain = Terrain.find(get_tree())
	if _terrain != null:
		_terrain.ensure_built()
	for sector in SECTOR_NAMES.size():
		_meshes.append(LowPolyMesh.new(shape_seed + sector))
	_collapse = RuinCollapse.new(self, _rng)
	if not step_heights.is_empty():
		for arc: Vector2 in _arcs():
			_build_arc(arc)
	RuinStelae.new(self, _rng).build(_inner_tops, _collapse.breaches())
	RuinGate.new(self, _rng).build()
	RuinRoadStelae.new(self, _rng).build()
	for sector in SECTOR_NAMES.size():
		if not _meshes[sector].is_empty():
			_triangles += _meshes[sector].face_count()
			add_child(_meshes[sector].instance(SECTOR_NAMES[sector]))
	TempleKit.dress_stone(self)


## Triángulos de las tres mallas (para quien mide el costo de la arena).
func triangle_count() -> int:
	return _triangles


## La malla del tercio del anillo donde cae el ángulo `theta` (radianes desde
## el norte, hacia el este).
func mesh_at(theta: float) -> LowPolyMesh:
	var sector := int(fposmod(theta, TAU) / (TAU / float(SECTOR_NAMES.size())))
	return _meshes[clampi(sector, 0, SECTOR_NAMES.size() - 1)]


## El punto local a `radius` metros del centro, en el ángulo `theta`
## (radianes desde el norte, -Z, hacia el este, +X).
static func polar(theta: float, radius: float) -> Vector3:
	return Vector3(sin(theta) * radius, 0.0, -cos(theta) * radius)


## Ancho de cada escalón del cerco, en metros.
func step_width() -> float:
	return (outer_radius - inner_radius) / float(maxi(step_heights.size(), 1))


## Altura del suelo bajo el punto local `local` (solo cuentan X y Z), relativa
## a las ruinas (0 sin Terrain).
func ground_y(local: Vector3) -> float:
	if _terrain == null or not is_inside_tree():
		return 0.0
	var spot := to_global(local)
	return _terrain.height_at(spot.x, spot.z) - global_position.y


## True si alguna esquina del trozo cae en una zona libre (el pie de la pirámide).
func kept_clear(angles: Vector2, radii: Vector2) -> bool:
	for theta: float in [angles.x, angles.y]:
		for radius: float in [radii.x, radii.y]:
			if in_keep_clear(polar(theta, radius)):
				return true
	return false


## True si el punto local `spot` cae en una zona libre (solo cuentan X y Z).
func in_keep_clear(spot: Vector3) -> bool:
	for zone: Rect2 in keep_clear:
		if zone.has_point(Vector2(spot.x, spot.z)):
			return true
	return false


## Los arcos (desde, hasta) en radianes donde puede haber muro: entre la
## abertura norte, la sur y, si la hay, la oeste.
func _arcs() -> Array[Vector2]:
	var north := asin(clampf(north_opening / inner_radius, 0.0, 1.0))
	var south := asin(clampf(south_opening / inner_radius, 0.0, 1.0))
	var west := asin(clampf(west_opening / inner_radius, 0.0, 1.0))
	var arcs: Array[Vector2] = [Vector2(north, PI - south)]
	if west > 0.0:
		arcs.append(Vector2(PI + south, PI * 1.5 - west))
		arcs.append(Vector2(PI * 1.5 + west, TAU - north))
	else:
		arcs.append(Vector2(PI + south, TAU - north))
	var out: Array[Vector2] = []
	for arc: Vector2 in arcs:
		if arc.y - arc.x > 0.001:
			out.append(arc)
	return out


## Reparte un arco en tramos de muro separados por derrumbes. Los extremos
## del arco (las aberturas) quedan con el muro entero.
func _build_arc(arc: Vector2) -> void:
	var middle := (inner_radius + outer_radius) * 0.5
	var at := arc.x
	var after_breach := false
	while arc.y - at > 0.0005:
		var length := maxf(_rng.randf_range(segment_length_min, segment_length_max), 1.0) / middle
		var gap := maxf(_rng.randf_range(breach_length_min, breach_length_max), 0.0) / middle
		if arc.y - (at + length) < (segment_length_min * 0.5 + breach_length_min) / middle:
			length = arc.y - at
			gap = 0.0
		# Un derrumbe nunca llega a la abertura: después de él queda al menos un metro de muro.
		gap = maxf(minf(gap, arc.y - (at + length) - 1.0 / middle), 0.0)
		_build_segment(Vector2(at, at + length), after_breach, gap > 0.0)
		if gap > 0.0:
			_collapse.breach(Vector2(at + length, at + length + gap))
		after_breach = gap > 0.0
		at += length + gap


## Un tramo de muro entre los ángulos `span`: cada escalón partido en trozos.
## Los trozos que dan a un derrumbe quedan más desmoronados; los de un trecho
## caído pierden sus escalones de arriba, que quedan tirados encima.
func _build_segment(span: Vector2, ragged_start: bool, ragged_end: bool) -> void:
	var fallen := _fallen_span(span)
	for step in step_heights.size():
		var inner := inner_radius + step_width() * float(step)
		var radii := Vector2(inner + (COPING_PROUD if step == 0 else 0.0), inner + step_width())
		var count := maxi(roundi((span.y - span.x) * (radii.x + radii.y) * 0.5 / chunk_length), 1)
		var slice := (span.y - span.x) / float(count)
		for index in count:
			var chunk := Vector2(span.x + slice * float(index), span.x + slice * float(index + 1))
			var middle := (chunk.x + chunk.y) * 0.5
			var ragged := (ragged_start and index == 0) or (ragged_end and index == count - 1)
			_build_chunk(step, chunk, radii, ragged, middle > fallen.x and middle < fallen.y)
	if fallen.y > fallen.x:
		_collapse.fallen(fallen)


## Dónde cae el trecho caído del tramo `span` (desde, hasta, en radianes), o
## un tramo vacío si este no tiene. Deja al menos un metro entero a cada lado.
func _fallen_span(span: Vector2) -> Vector2:
	var middle := (inner_radius + outer_radius) * 0.5
	var room := (span.y - span.x) * middle - 2.0
	if _rng.randf() >= fallen_chance or room < fallen_length_min:
		return Vector2.ZERO
	var length := minf(_rng.randf_range(fallen_length_min, fallen_length_max), room) / middle
	var from := _rng.randf_range(span.x + 1.0 / middle, span.y - 1.0 / middle - length)
	return Vector2(from, from + length)


## Un trozo de un escalón: el relleno oscuro bajo él (salvo el de adentro), la
## piedra oscura detrás de sus juntas, sus hiladas con el remate arriba y lo
## que tiene encima o colgando. Los escalones se cuentan desde `wall_base`;
## en un trecho caído (`fallen`) los de atrás quedan a la altura del primero.
func _build_chunk(step: int, angles: Vector2, radii: Vector2, ragged: bool,
		fallen: bool) -> void:
	if kept_clear(angles, radii):
		return
	var nominal := step_heights[step]
	var height := nominal
	if fallen and step > 0:
		height = step_heights[0] * _rng.randf_range(0.5, 1.0)
	elif ragged or fallen:
		height -= nominal * _rng.randf_range(crumble_depth * 0.6, crumble_depth * 1.4)
	elif _rng.randf() < crumble_chance:
		height -= nominal * _rng.randf_range(0.1, crumble_depth)
	var theta := (angles.x + angles.y) * 0.5
	var ground := ground_y(polar(theta, (radii.x + radii.y) * 0.5))
	var top := ground + wall_base + maxf(height, 0.3)
	var bottom := ground - GROUND_SINK
	var mesh := mesh_at(theta)
	if step > 0:
		bottom = minf(ground + wall_base + step_heights[step - 1] - 0.3, top - 0.3)
		RuinMasonry.fill(self, mesh, angles, radii, Vector2(ground - GROUND_SINK, bottom + 0.01))
	RuinMasonry.back(self, mesh, angles, radii.x, Vector2(bottom, top))
	# Lo que queda detrás de las gradas es un zócalo de una sola hilada alta.
	var podium := ground + wall_base
	if step == 0 and wall_base > course_height and top - podium > 0.25:
		RuinMasonry.course(self, _rng, mesh, angles, radii, Vector2(bottom, podium), 1, false)
		bottom = podium
	var courses := maxi(roundi((top - bottom) / course_height), 1)
	var course := (top - bottom) / float(courses)
	for row in courses:
		RuinMasonry.course(self, _rng, mesh, angles, radii, Vector2(bottom + course * float(row),
				bottom + course * float(row + 1)), row, row == courses - 1)
	if step == 0:
		_inner_tops.append(Vector3(angles.x, angles.y, top))
	_dress_chunk(mesh, angles, radii, top, bottom)


## Lo que tiene un trozo encima o colgando: musgo arriba, una liana hacia la
## plaza, un bloque suelto.
func _dress_chunk(mesh: LowPolyMesh, angles: Vector2, radii: Vector2, top: float,
		bottom: float) -> void:
	var theta := lerpf(angles.x, angles.y, _rng.randf_range(0.2, 0.8))
	var middle := (radii.x + radii.y) * 0.5
	if _rng.randf() < moss_chance:
		var spot := polar(theta, middle) + Vector3.UP * (top + _rng.randf_range(0.0, 0.01))
		ShrineKit.moss(mesh, PackedVector3Array([spot]), (radii.y - radii.x) * 0.4, moss_color, _rng)
	# Una liana necesita un frente más alto que el remate para colgar.
	if _rng.randf() < vine_chance and top - bottom > course_height * 1.3:
		var face := polar(theta, radii.x - COPING_PROUD - 0.02)
		var wall := polar(theta, radii.x - BLOCK_PROUD_MAX - 0.02)
		var drift := Vector3(cos(theta), 0.0, sin(theta))
		var low := maxf(bottom, top - _rng.randf_range(0.8, 2.2))
		var points := PackedVector3Array([face + Vector3.UP * (top + 0.01),
				face + Vector3.UP * (top - course_height * 0.9),
				wall + drift * _rng.randf_range(-0.2, 0.2) + Vector3.UP * lerpf(top, low, 0.65),
				wall + drift * _rng.randf_range(-0.3, 0.3) + Vector3.UP * low])
		var width := _rng.randf_range(0.3, 0.5)
		TempleCarving.strip(mesh, points, -polar(theta, 1.0), width, width * 0.45,
				vine_color.lerp(moss_color, _rng.randf() * 0.4))
	if _rng.randf() < loose_block_chance and radii.y - radii.x > EDGE_MARGIN * 2.0 + 0.4:
		var reach := _rng.randf_range(radii.x + EDGE_MARGIN, radii.y - EDGE_MARGIN)
		RuinCollapse.rubble(mesh, _rng, polar(theta, reach) + Vector3.UP * top, Vector2(0.5, 1.1),
				stone_color, stone_dark_color)
