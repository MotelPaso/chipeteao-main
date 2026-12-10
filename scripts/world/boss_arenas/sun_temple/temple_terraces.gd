class_name TempleTerraces
extends Node3D
## Las GRADAS del Templo del sol en ruinas: tres escalones de piedra gastada
## alrededor de la plaza, como un anfiteatro, con aberturas hacia la pirámide
## (norte), la puerta (sur) y la cascada (oeste). Cada escalón es una fila de
## sillares con juntas a la vista (canales por donde corre la lava cuando
## Mythos quema la arena), algunos partidos, ladeados o que faltan, con musgo y
## pasto en las pisadas. El de arriba lleva un friso tallado con glifos de oro.
## En `breaches` tramos los escalones se derrumbaron en un montón de bloques.
## Encima hay estelas sueltas y tambores de columna caídos; a cada lado de
## cada abertura, una estela más alta que la marca.
##
## Va en el origen de la arena y no choca con nada: es puro dibujo (el muro
## invisible del borde de la plaza ya encierra a los jugadores). Todo se arma
## en _ready desde `shape_seed` en tres mallas (una por tercio del anillo) que
## arden con el infierno de Mythos; los sillares siguen el suelo del Terrain.
## Los sillares los pone TerraceBlocks y lo de encima, TerraceDressing (los
## dos en temple_terraces/, junto a este script).

const TerraceBlocks := preload(
		"res://scripts/world/boss_arenas/sun_temple/temple_terraces/terrace_blocks.gd")
const TerraceDressing := preload(
		"res://scripts/world/boss_arenas/sun_temple/temple_terraces/terrace_dressing.gd")

## Tercios del anillo, de a 120° desde el norte (-Z) hacia el este (+X).
const SECTOR_NAMES: Array[String] = ["TerracesNortheast", "TerracesSouth", "TerracesNorthwest"]
## Intentos para ubicar cada derrumbe sin pisar otro ni una abertura.
const BREACH_TRIES: int = 12
## Metros de escalón entero que quedan como mínimo entre un derrumbe y una abertura.
const BREACH_MARGIN: float = 3.0

@export_group("Gradas")
## Semilla de la forma: la misma semilla da las mismas gradas.
@export var shape_seed: int = 0
## Radio del frente del primer escalón, el que da a la plaza, en metros.
@export var inner_radius: float = 53.5
## Escalones, de adentro hacia afuera.
@export_range(1, 6) var step_count: int = 3
## Alto de cada escalón sobre el de adelante, en metros.
@export var step_height: float = 0.9
## Fondo de cada escalón (su pisada), en metros.
@export var step_depth: float = 2.8
## Aberturas: (centro, ancho) en grados, desde el norte (-Z) hacia el este (+X).
@export var openings: PackedVector2Array = PackedVector2Array([Vector2(0.0, 52.0),
		Vector2(180.0, 26.0), Vector2(270.0, 34.0)])

@export_group("Sillares")
## Largo mínimo de un sillar, en metros.
@export_range(0.5, 6.0, 0.1) var block_length_min: float = 2.0
## Largo máximo de un sillar, en metros.
@export_range(0.5, 6.0, 0.1) var block_length_max: float = 3.4
## Ancho de la junta entre sillares, en metros.
@export_range(0.0, 0.3, 0.01) var joint_width: float = 0.08
## Cuánto sube o baja al azar la pisada de cada sillar, en metros.
@export_range(0.0, 0.3, 0.01) var height_jitter: float = 0.06
## Cuánto se corre al azar el frente de cada sillar hacia la plaza, en metros.
@export_range(0.0, 0.3, 0.01) var offset_jitter: float = 0.08
## Canto gastado de arriba de cada sillar, en metros.
@export_range(0.0, 0.4, 0.01) var bevel: float = 0.12
## Probabilidad de que un sillar esté partido (0-1).
@export_range(0.0, 1.0) var cracked_chance: float = 0.12
## Probabilidad de que un sillar esté ladeado y hundido (0-1).
@export_range(0.0, 1.0) var tilted_chance: float = 0.08
## Probabilidad de que falte un sillar (0-1).
@export_range(0.0, 1.0) var missing_chance: float = 0.04
## Metros que los sillares bajan bajo el suelo.
@export var ground_sink: float = 0.3

@export_group("Derrumbes")
## Tramos donde los escalones se derrumbaron (los elige la semilla).
@export_range(0, 12) var breaches: int = 5
## Largo mínimo de un derrumbe, en metros (medido en el escalón del medio).
@export var breach_length_min: float = 5.0
## Largo máximo de un derrumbe, en metros.
@export var breach_length_max: float = 11.0
## Bloques caídos por metro de derrumbe.
@export var rubble_per_meter: float = 2.2

@export_group("Musgo y pasto")
## Probabilidad de que la pisada de un sillar esté verde de musgo (0-1).
@export_range(0.0, 1.0) var mossy_tread_chance: float = 0.3
## Probabilidad de que un sillar tenga una mancha de musgo encima (0-1).
@export_range(0.0, 1.0) var moss_patch_chance: float = 0.35
## Probabilidad de que crezca una mata de pasto al fondo de una pisada (0-1).
@export_range(0.0, 1.0) var grass_chance: float = 0.5

@export_group("Friso")
## Alto de la banda tallada del escalón de arriba, en metros.
@export var frieze_height: float = 0.42
## Probabilidad de que un sillar del friso lleve un glifo de oro (0-1).
@export_range(0.0, 1.0) var glyph_chance: float = 0.3

@export_group("Estelas y tambores")
## Estelas sueltas sobre las pisadas (además de las que marcan las aberturas).
@export_range(0, 40) var stela_count: int = 10
## Alto de una estela suelta, en metros (las que marcan las aberturas, un 30 % más).
@export var stela_height: float = 2.1
## Tambores de columna tirados sobre las pisadas.
@export_range(0, 40) var drum_count: int = 9
## Radio de un tambor de columna, en metros.
@export var drum_radius: float = 0.55

@export_group("Colores")
## Piedra de los frentes de los escalones.
@export var stone_color: Color = Color(0.62, 0.57, 0.48)
## Piedra oscura: escombros, juntas por dentro.
@export var stone_dark_color: Color = Color(0.45, 0.41, 0.35)
## Pisadas, gastadas y más claras.
@export var tread_color: Color = Color(0.7, 0.65, 0.55)
## Friso, estelas y piedra tallada.
@export var carving_color: Color = Color(0.74, 0.68, 0.56)
## Musgo.
@export var moss_color: Color = Color(0.32, 0.47, 0.22)
## Pasto de las juntas.
@export var grass_color: Color = Color(0.38, 0.56, 0.24)
## Juntas y grietas (se llenan de lava en el infierno).
@export var crack_color: Color = Color(0.16, 0.14, 0.12)
## Glifos de oro.
@export var gold_color: Color = Color(0.92, 0.72, 0.3)
## Detalles rojo fuego de las estelas.
@export var ember_color: Color = Color(0.85, 0.36, 0.16)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _meshes: Array[LowPolyMesh] = []
var _triangles: int = 0


func _ready() -> void:
	_rng.seed = shape_seed
	_terrain = Terrain.find(get_tree())
	if _terrain != null:
		_terrain.ensure_built()
	for sector in SECTOR_NAMES.size():
		_meshes.append(LowPolyMesh.new(shape_seed + sector))
	var solid := free_arcs()
	var fallen := _pick_breaches(solid)
	var blocks := TerraceBlocks.new(self, _rng)
	for arc: Vector2 in _cut(solid, fallen):
		blocks.lay_arc(arc, _touches_opening(arc, solid))
	var dressing := TerraceDressing.new(self, _rng)
	for breach: Vector2 in fallen:
		dressing.rubble_heap(breach)
	dressing.dress(blocks.clean_tops(), blocks.flank_spots())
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


## Radio del frente del escalón `step` (0 = el de adentro), en metros.
func step_front(step: int) -> float:
	return inner_radius + step_depth * float(step)


## Radio del fondo de las gradas, en metros.
func outer_radius() -> float:
	return step_front(step_count)


## Altura de la pisada del escalón `step` sobre el suelo, en metros.
func step_top(step: int) -> float:
	return step_height * float(step + 1)


## Altura del suelo bajo el punto local `local` (solo cuentan X y Z), relativa
## a las gradas (0 sin Terrain).
func ground_y(local: Vector3) -> float:
	if _terrain == null or not is_inside_tree():
		return 0.0
	var spot := to_global(local)
	return _terrain.height_at(spot.x, spot.z) - global_position.y


## Los arcos (desde, hasta) en radianes, de 0 a TAU, que no caen en ninguna
## abertura. Una abertura que cruza el norte parte el arco en dos.
func free_arcs() -> Array[Vector2]:
	var closed: Array[Vector2] = []
	for opening: Vector2 in openings:
		var half := deg_to_rad(clampf(opening.y, 0.0, 360.0)) * 0.5
		var from := fposmod(deg_to_rad(opening.x) - half, TAU)
		var to := from + half * 2.0
		if to > TAU:
			closed.append(Vector2(from, TAU))
			closed.append(Vector2(0.0, to - TAU))
		else:
			closed.append(Vector2(from, to))
	return _cut([Vector2(0.0, TAU)], closed)


# --- privados ---------------------------------------------------------------------

## Los derrumbes: `breaches` tramos (desde, hasta) dentro de los arcos libres,
## lejos de las aberturas y sin pisarse entre ellos.
func _pick_breaches(solid: Array[Vector2]) -> Array[Vector2]:
	var picked: Array[Vector2] = []
	var middle := (inner_radius + outer_radius()) * 0.5
	var margin := BREACH_MARGIN / middle
	for _breach in breaches:
		for _try in BREACH_TRIES:
			var arc := solid[_rng.randi_range(0, solid.size() - 1)] if not solid.is_empty() \
					else Vector2.ZERO
			var width := _rng.randf_range(breach_length_min, breach_length_max) / middle
			if arc.y - arc.x < width + margin * 2.0:
				continue
			var from := _rng.randf_range(arc.x + margin, arc.y - margin - width)
			var span := Vector2(from, from + width)
			if not _overlaps(span, picked, margin):
				picked.append(span)
				break
	return picked


## True si `span` queda a menos de `margin` radianes de alguno de `others`.
static func _overlaps(span: Vector2, others: Array[Vector2], margin: float) -> bool:
	for other: Vector2 in others:
		if span.x < other.y + margin and other.x < span.y + margin:
			return true
	return false


## Los tramos de `arcs` que quedan al sacarles los tramos `holes`.
static func _cut(arcs: Array[Vector2], holes: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = arcs.duplicate()
	for hole: Vector2 in holes:
		var next: Array[Vector2] = []
		for arc: Vector2 in out:
			if hole.y <= arc.x or hole.x >= arc.y:
				next.append(arc)
				continue
			if hole.x - arc.x > 0.0005:
				next.append(Vector2(arc.x, hole.x))
			if arc.y - hole.y > 0.0005:
				next.append(Vector2(hole.y, arc.y))
		out = next
	return out


## A qué da cada punta de `arc` (la de inicio en x, la de fin en y): 1 = a
## una abertura (ahí van las estelas que la marcan), 2 = a un derrumbe (el
## sillar de la punta queda roto), 0 = a nada (la costura del norte, si no
## hay abertura ahí).
static func _touches_opening(arc: Vector2, solid: Array[Vector2]) -> Vector2i:
	var ends := Vector2i(2 if arc.x > 0.0005 else 0, 2 if arc.y < TAU - 0.0005 else 0)
	for free: Vector2 in solid:
		if absf(free.x - arc.x) < 0.0005 and ends.x != 0:
			ends.x = 1
		if absf(free.y - arc.y) < 0.0005 and ends.y != 0:
			ends.y = 1
	return ends
