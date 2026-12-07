class_name JungleUndergrowth
extends Node3D
## El SOTOBOSQUE de la selva del Templo del sol: helechos grandes, plantas de
## hoja ancha, orejas de elefante gigantes, helechos arborescentes,
## heliconias, arbustos, arbolitos, rocas con musgo o con helechos y troncos
## caídos en el anillo que va del borde de la plaza (inner_radius) al borde de
## la arena (outer_radius, recortado al cuadrado de square_half). Los primeros
## `near_band` metros son una pared de plantas a la altura de los ojos: la
## densidad mayor, más plantas altas (wall_mix) y más grandes (near_lift), y
## se siembran primero, con su parte del tope de triángulos (wall_share). Hacia afuera
## las plantas son menos y más grandes, para tapar el suelo con menos piezas
## (jungle/undergrowth_plants.gd arma cada tipo). Nada crece dentro de los
## `keepouts` (la pirámide, la poza, la calzada) y ninguna planta se abre
## hacia la plaza ni hacia un keepout. Todo sale de `shape_seed`: la misma
## semilla da el mismo sotobosque, y cada planta se arma con su propio RNG
## (cambiar un keepout no cambia la forma de las demás).
##
## Es decorado: el nodo va en el origen de la arena y arma una malla por
## sector (LowPolyMesh, color de vértice), así la cámara no dibuja lo que tiene
## a la espalda. No tiene colisión. Arde con el infierno de Mythos: lo verde se
## enciende, la roca y la madera se carbonizan.

## Tipos de planta, en el orden de sus pesos del grupo «Mezcla».
enum Kind { FERN, BROADLEAF, BUSH, SAPLING, BOULDER, LOG, ELEPHANT_EAR, TREE_FERN, HELICONIA,
		FERN_ROCK }

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")
const Plants := preload("res://scripts/world/boss_arenas/sun_temple/jungle/undergrowth_plants.gd")
## Los tipos altos: los únicos que salen cuando wall_mix pide una planta alta.
const TALL_KINDS: Array[Kind] = [Kind.BROADLEAF, Kind.BUSH, Kind.SAPLING, Kind.ELEPHANT_EAR,
		Kind.TREE_FERN, Kind.HELICONIA]
## Mallas en que se parte el anillo: sectores iguales alrededor del centro.
const SECTORS: int = 8
## Triángulos de la planta más grande: así el tope de max_triangles se respeta entero.
const PLANT_FACES_MAX: int = 200
## Puntos a lo largo de un tronco caído en que se mira si cabe.
const LOG_SAMPLES: int = 5

@export_group("Lugar")
## Distancia al centro donde empieza el sotobosque, en metros (el borde de la plaza).
@export var inner_radius: float = 52.8
## Distancia al centro donde termina, en metros.
@export var outer_radius: float = 98.0
## Medio lado del cuadrado al que se recorta el anillo, en metros (el borde del suelo de la arena).
@export var square_half: float = 99.0
## Lugares donde no crece nada: cada uno (x, z, radio, sin uso) en metros y en el espacio de este nodo. De fábrica: la pirámide, la poza, el acantilado de la cascada y la calzada (de la puerta sur al borde).
@export var keepouts: Array[Vector4] = [Vector4(0.0, -78.0, 27.0, 0.0),
		Vector4(-70.0, -8.0, 13.0, 0.0), Vector4(-88.0, -8.0, 17.0, 0.0),
		Vector4(0.0, 54.0, 6.0, 0.0), Vector4(0.0, 59.0, 6.0, 0.0), Vector4(0.0, 64.0, 6.0, 0.0),
		Vector4(0.0, 69.0, 6.0, 0.0), Vector4(0.0, 74.0, 6.0, 0.0), Vector4(0.0, 79.0, 6.0, 0.0),
		Vector4(0.0, 84.0, 6.0, 0.0), Vector4(0.0, 89.0, 6.0, 0.0), Vector4(0.0, 94.0, 6.0, 0.0),
		Vector4(0.0, 99.0, 6.0, 0.0)]
## Semilla de la forma: la misma semilla da el mismo sotobosque.
@export var shape_seed: int = 0

@export_group("Densidad")
## Plantas por cada 100 m² junto a la plaza (parejo en la mitad de adentro de la franja tupida).
@export var density_near: float = 16.0
## Plantas por cada 100 m² en el borde de afuera.
@export var density_far: float = 2.0
## Ancho de la franja tupida junto a la plaza, en metros: más ancho = la selva espesa llega más lejos.
@export var near_band: float = 12.0
## Cuántas veces más grandes son las plantas del borde de afuera que las de junto a la plaza (1 = iguales).
@export var far_scale: float = 1.7
## Fracción (0-1) de las plantas de la franja tupida que salen de los tipos altos (hoja ancha, arbusto, arbolito, oreja gigante, helecho arborescente, heliconia).
@export_range(0.0, 1.0) var wall_mix: float = 0.6
## Cuántas veces más grandes son las plantas en el borde de la plaza; baja a 1 al final de la franja tupida.
@export var near_lift: float = 1.3
## Tope de triángulos de todo el sotobosque: al llegar no se agregan más plantas.
@export var max_triangles: int = 60000
## Fracción (0-1) de max_triangles que puede gastar la franja tupida; el resto queda para lo de afuera.
@export_range(0.0, 1.0) var wall_share: float = 0.5
## Si las mallas proyectan sombra (cuesta: son decenas de miles de triángulos).
@export var cast_shadows: bool = false

@export_group("Mezcla")
## Peso de los helechos en el sorteo de cada planta (los pesos no tienen que sumar 1).
@export var fern_weight: float = 0.3
## Peso de las plantas bajas de hoja ancha.
@export var broadleaf_weight: float = 0.1
## Peso de los arbustos.
@export var bush_weight: float = 0.18
## Peso de los arbolitos.
@export var sapling_weight: float = 0.07
## Peso de las rocas con musgo.
@export var boulder_weight: float = 0.06
## Peso de los troncos caídos.
@export var log_weight: float = 0.04
## Peso de las orejas de elefante gigantes.
@export var elephant_ear_weight: float = 0.12
## Peso de los helechos arborescentes.
@export var tree_fern_weight: float = 0.07
## Peso de las heliconias (flores cálidas: brillan en el infierno, mejor pocas).
@export var heliconia_weight: float = 0.05
## Peso de las rocas grandes con helechos arriba.
@export var fern_rock_weight: float = 0.04

@export_group("Tamaños")
## Largo mínimo de una fronda de helecho, en metros.
@export var fern_reach_min: float = 1.2
## Largo máximo de una fronda de helecho, en metros.
@export var fern_reach_max: float = 2.0
## Largo mínimo de la hoja de una planta baja de hoja ancha, en metros.
@export var leaf_length_min: float = 0.9
## Largo máximo de la hoja de una planta baja de hoja ancha, en metros.
@export var leaf_length_max: float = 1.6
## Alto mínimo de los tallos de una oreja de elefante gigante, en metros.
@export var ear_height_min: float = 1.5
## Alto máximo de los tallos de una oreja de elefante gigante, en metros.
@export var ear_height_max: float = 2.5
## Largo mínimo de una hoja de oreja gigante, en metros.
@export var ear_leaf_min: float = 1.0
## Largo máximo de una hoja de oreja gigante, en metros.
@export var ear_leaf_max: float = 1.6
## Alto mínimo del tronco de un helecho arborescente, en metros.
@export var tree_fern_height_min: float = 2.0
## Alto máximo del tronco de un helecho arborescente, en metros.
@export var tree_fern_height_max: float = 4.0
## Largo mínimo de una fronda de helecho arborescente, en metros.
@export var tree_fern_reach_min: float = 1.6
## Largo máximo de una fronda de helecho arborescente, en metros.
@export var tree_fern_reach_max: float = 2.4
## Alto mínimo de una heliconia, en metros.
@export var heliconia_height_min: float = 1.2
## Alto máximo de una heliconia, en metros.
@export var heliconia_height_max: float = 2.0
## Radio mínimo de un arbusto, en metros.
@export var bush_radius_min: float = 0.6
## Radio máximo de un arbusto, en metros.
@export var bush_radius_max: float = 1.3
## Alto mínimo de un arbolito, en metros.
@export var sapling_height_min: float = 3.0
## Alto máximo de un arbolito, en metros.
@export var sapling_height_max: float = 6.5
## Radio mínimo de una roca, en metros.
@export var boulder_radius_min: float = 0.7
## Radio máximo de una roca, en metros.
@export var boulder_radius_max: float = 2.2
## Largo mínimo de un tronco caído, en metros.
@export var log_length_min: float = 4.0
## Largo máximo de un tronco caído, en metros.
@export var log_length_max: float = 8.0

@export_group("Colores")
## Helecho, tono oscuro (cada helecho toma un tono entre este y el claro).
@export var fern_color: Color = Color(0.16, 0.42, 0.12)
## Helecho, tono claro.
@export var fern_bright_color: Color = Color(0.34, 0.58, 0.18)
## Hoja ancha, tono oscuro.
@export var broadleaf_color: Color = Color(0.14, 0.4, 0.15)
## Hoja ancha, tono claro.
@export var broadleaf_bright_color: Color = Color(0.3, 0.55, 0.2)
## Arbustos y copas de los arbolitos, tono oscuro.
@export var bush_color: Color = Color(0.15, 0.36, 0.11)
## Arbustos y copas de los arbolitos, tono claro.
@export var bush_bright_color: Color = Color(0.28, 0.5, 0.15)
## Tallo de los arbolitos.
@export var stem_color: Color = Color(0.4, 0.34, 0.25)
## Roca.
@export var stone_color: Color = Color(0.46, 0.45, 0.41)
## Musgo de las rocas y de los troncos caídos.
@export var moss_color: Color = Color(0.3, 0.47, 0.16)
## Corteza de los troncos caídos.
@export var log_color: Color = Color(0.36, 0.28, 0.2)
## Madera cortada en las puntas de los troncos caídos.
@export var log_end_color: Color = Color(0.58, 0.46, 0.32)
## Tronco de los helechos arborescentes.
@export var tree_fern_trunk_color: Color = Color(0.3, 0.24, 0.18)
## Flores de las heliconias, abajo de la espiga.
@export var heliconia_color: Color = Color(0.86, 0.18, 0.12)
## Flores de las heliconias, en la punta de la espiga.
@export var heliconia_tip_color: Color = Color(0.95, 0.72, 0.18)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _plants: int = 0
var _faces: int = 0
## Plantas y triángulos de cada tipo (índice = Kind).
var _kind_plants := PackedInt32Array()
var _kind_faces := PackedInt32Array()


func _ready() -> void:
	_rng.seed = shape_seed
	_terrain = JungleParts.terrain_of(self)
	var meshes: Array[LowPolyMesh] = []
	for sector in SECTORS:
		meshes.append(LowPolyMesh.new(shape_seed + sector))
	_plant(meshes)
	for sector in SECTORS:
		if meshes[sector].is_empty():
			continue
		var view := meshes[sector].instance("Undergrowth%d" % sector)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
	TempleKit.dress_jungle(self)


## Plantas puestas (para medir su costo).
func plant_count() -> int:
	return _plants


## Triángulos de todo el sotobosque (para medir su costo).
func triangle_count() -> int:
	return _faces


## Plantas y triángulos de cada tipo: { "FERN": Vector2i(plantas, triángulos), … }.
func kind_report() -> Dictionary:
	var out := {}
	for kind in Kind.size():
		out[Kind.keys()[kind]] = Vector2i(_kind_plants[kind], _kind_faces[kind])
	return out


## Metros que una planta con el pie en `xz` (espacio de este nodo) puede
## abrirse sin entrar a la plaza, a un keepout ni salir del cuadrado.
func room_at(xz: Vector2) -> float:
	return _room(xz)


# --- siembra -----------------------------------------------------------------------

## Siembra el anillo: puntos parejos por superficie, aceptados según la
## densidad a su distancia de la plaza y solo donde la planta cabe entera.
## Cada punto saca siempre los mismos números del RNG del nodo; su planta se
## arma con un RNG propio sembrado desde ahí. Primero se siembra la franja
## tupida y después el resto, hasta el tope de triángulos.
func _plant(meshes: Array[LowPolyMesh]) -> void:
	_kind_plants.resize(Kind.size())
	_kind_faces.resize(Kind.size())
	var inner := maxf(inner_radius, 0.0)
	var outer := maxf(outer_radius, inner + 1.0)
	var most := maxf(maxf(density_near, density_far), 0.01)
	var tries := ceili(PI * (outer * outer - inner * inner) / 100.0 * most)
	var weights := PackedFloat32Array([fern_weight, broadleaf_weight, bush_weight,
			sapling_weight, boulder_weight, log_weight, elephant_ear_weight, tree_fern_weight,
			heliconia_weight, fern_rock_weight])
	var tall_weights := PackedFloat32Array()
	for kind in Kind.size():
		tall_weights.append(weights[kind] if TALL_KINDS.has(kind) else 0.0)
	var near: Array[Vector4] = []
	var far: Array[Vector4] = []
	var seeds := PackedInt64Array()
	for _attempt in tries:
		var reach := sqrt(lerpf(inner * inner, outer * outer, _rng.randf()))
		var angle := _rng.randf() * TAU
		var keep := _rng.randf() * most
		var tall := _rng.randf() < wall_mix
		var roll := _rng.randf()
		var plant_seed := _rng.randi()
		var depth := reach - inner
		if keep > _density(depth):
			continue
		var in_band := depth < near_band
		var kind := _pick(tall_weights if tall and in_band else weights, roll)
		if kind >= 0:
			(near if in_band else far).append(Vector4(reach, angle, kind, seeds.size()))
			seeds.append(plant_seed)
	var caps := PackedInt32Array([int(max_triangles * clampf(wall_share, 0.0, 1.0)), max_triangles])
	for batch in 2:
		for spot: Vector4 in near if batch == 0 else far:
			if _faces + PLANT_FACES_MAX > caps[batch]:
				break
			_place(meshes, spot, seeds[int(spot.w)], inner, outer)


## Plantas por cada 100 m² a `depth` metros del borde de la plaza: parejo a
## density_near en la mitad de adentro de la franja tupida y desde ahí baja
## hacia density_far.
func _density(depth: float) -> float:
	var band := maxf(near_band, 0.1)
	return density_far + (density_near - density_far) * exp(-maxf(depth - band * 0.5, 0.0) / band)


## Pone la planta de `spot` (distancia al centro, ángulo, tipo) armada con
## `plant_seed`, si cabe, y suma su costo.
func _place(meshes: Array[LowPolyMesh], spot: Vector4, plant_seed: int, inner: float,
		outer: float) -> void:
	var xz := Vector2(cos(spot.y), sin(spot.y)) * spot.x
	var room := _room(xz)
	if room <= 0.0:
		return
	var depth := spot.x - inner
	var grow := lerpf(1.0, far_scale, clampf(depth / (outer - inner), 0.0, 1.0)) \
			* lerpf(near_lift, 1.0, clampf(depth / maxf(near_band, 0.1), 0.0, 1.0))
	var plant_rng := RandomNumberGenerator.new()
	plant_rng.seed = plant_seed
	var kind := int(spot.z)
	var mesh := meshes[_sector_of(spot.y)]
	var before := mesh.face_count()
	_grow(mesh, plant_rng, kind, xz, grow, room)
	var added := mesh.face_count() - before
	if added > 0:
		_plants += 1
		_faces += added
		_kind_plants[kind] += 1
		_kind_faces[kind] += added


## Arma una planta de tipo `kind` con el pie en `xz`, `grow` veces más grande
## que lo normal y sin abrirse más de `room` metros.
func _grow(mesh: LowPolyMesh, rng: RandomNumberGenerator, kind: int, xz: Vector2, grow: float,
		room: float) -> void:
	var foot := Vector3(xz.x, _ground(xz), xz.y)
	match kind:
		Kind.FERN:
			Plants.fern(self, mesh, rng, foot, grow, room)
		Kind.BROADLEAF:
			Plants.broadleaf(self, mesh, rng, foot, grow, room)
		Kind.BUSH:
			Plants.bush(self, mesh, rng, foot, grow, room)
		Kind.SAPLING:
			Plants.sapling(self, mesh, rng, foot, grow, room)
		Kind.BOULDER:
			Plants.boulder(self, mesh, rng, foot, grow, room)
		Kind.LOG:
			_log(mesh, rng, xz, grow)
		Kind.ELEPHANT_EAR:
			Plants.elephant_ear(self, mesh, rng, foot, grow)
		Kind.TREE_FERN:
			Plants.tree_fern(self, mesh, rng, foot, grow)
		Kind.HELICONIA:
			Plants.heliconia(self, mesh, rng, foot, grow, room)
		Kind.FERN_ROCK:
			Plants.fern_rock(self, mesh, rng, foot, grow, room)


# --- plantas -----------------------------------------------------------------------

## Un tronco caído: un prisma de seis lados tendido en el suelo, con musgo
## por arriba y la madera clara en las puntas. No se pone si alguna parte suya
## cae en la plaza, en un keepout o fuera del cuadrado.
func _log(mesh: LowPolyMesh, rng: RandomNumberGenerator, xz: Vector2, grow: float) -> void:
	var along := Vector2.from_angle(rng.randf() * TAU)
	var length := rng.randf_range(log_length_min, log_length_max) * minf(grow, 1.3)
	var radius := rng.randf_range(0.35, 0.6) * minf(grow, 1.3)
	for sample in LOG_SAMPLES:
		var point := xz + along * length * (float(sample) / float(LOG_SAMPLES - 1) - 0.5)
		if _room(point) < radius:
			return
	var path := PackedVector3Array()
	for end: Vector2 in [xz - along * length * 0.5, xz + along * length * 0.5]:
		path.append(Vector3(end.x, _ground(end) + radius * 0.55, end.y))
	var rings := JungleParts.tube_rings(path, PackedFloat32Array([radius, radius]), 6)
	JungleParts.mossy_band(mesh, rng, rings[0], rings[1], log_color, moss_color, 0.3, radius)
	mesh.cap(rings[0], log_end_color, path[1])
	mesh.cap(rings[1], log_end_color, path[0])


# --- ayudas ------------------------------------------------------------------------

## Metros que una planta con el pie en `xz` puede abrirse sin entrar a la
## plaza, a un keepout ni salir del cuadrado; 0 o menos si el pie ya cae adentro.
func _room(xz: Vector2) -> float:
	var room := xz.length() - inner_radius
	room = minf(room, square_half - maxf(absf(xz.x), absf(xz.y)))
	for spot: Vector4 in keepouts:
		room = minf(room, xz.distance_to(Vector2(spot.x, spot.y)) - spot.z)
	return room


## La altura del suelo bajo `xz`, en el espacio de este nodo.
func _ground(xz: Vector2) -> float:
	return JungleParts.ground_y(self, _terrain, Vector3(xz.x, 0.0, xz.y))


## El sector (la malla) donde cae el ángulo `angle`.
func _sector_of(angle: float) -> int:
	return clampi(int(fposmod(angle, TAU) / TAU * float(SECTORS)), 0, SECTORS - 1)


## El tipo de planta que toca a `roll` (0-1) según los pesos; -1 si todos son 0.
func _pick(weights: PackedFloat32Array, roll: float) -> int:
	var total := 0.0
	for weight: float in weights:
		total += maxf(weight, 0.0)
	if total <= 0.0:
		return -1
	var left := roll * total
	for index in weights.size():
		left -= maxf(weights[index], 0.0)
		if left < 0.0:
			return index
	return weights.size() - 1
