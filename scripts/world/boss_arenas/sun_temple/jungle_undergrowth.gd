class_name JungleUndergrowth
extends Node3D
## El SOTOBOSQUE de la selva del Templo del sol: helechos grandes, plantas de
## hoja ancha (orejas de elefante), arbustos, arbolitos, rocas con musgo y
## troncos caídos en el anillo que va del borde de la plaza (inner_radius) al
## borde de la arena (outer_radius, recortado al cuadrado de square_half).
## Mucho más tupido junto a la plaza; hacia afuera las plantas son menos y más
## grandes, para tapar el suelo con menos piezas. Nada crece dentro de los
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
enum Kind { FERN, BROADLEAF, BUSH, SAPLING, BOULDER, LOG }

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")
## Mallas en que se parte el anillo: sectores iguales alrededor del centro.
const SECTORS: int = 8
## Triángulos de la planta más grande: así el tope de max_triangles se respeta entero.
const PLANT_FACES_MAX: int = 160
## Puntos a lo largo de un tronco caído en que se mira si cabe.
const LOG_SAMPLES: int = 5
## El borde de una hoja de oreja de elefante, del ápice a la escotadura y de
## vuelta: (a lo largo, de lado) en largos de hoja.
const HEART: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.55, 0.36), Vector2(-0.06, 0.28),
		Vector2(0.03, 0.0), Vector2(-0.06, -0.28), Vector2(0.55, -0.36)]
## Cuánto más oscuro es el revés de una hoja ancha (0-1).
const HEART_BACK_SHADE: float = 0.25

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
## Plantas por cada 100 m² junto a la plaza.
@export var density_near: float = 16.0
## Plantas por cada 100 m² en el borde de afuera.
@export var density_far: float = 2.0
## Ancho de la franja tupida junto a la plaza, en metros: más ancho = la selva espesa llega más lejos.
@export var near_band: float = 12.0
## Cuántas veces más grandes son las plantas del borde de afuera que las de junto a la plaza (1 = iguales).
@export var far_scale: float = 1.7
## Tope de triángulos de todo el sotobosque: al llegar no se agregan más plantas.
@export var max_triangles: int = 60000
## Si las mallas proyectan sombra (cuesta: son decenas de miles de triángulos).
@export var cast_shadows: bool = false

@export_group("Mezcla")
## Peso de los helechos en el sorteo de cada planta (los pesos no tienen que sumar 1).
@export var fern_weight: float = 0.32
## Peso de las orejas de elefante (hoja ancha).
@export var broadleaf_weight: float = 0.18
## Peso de los arbustos.
@export var bush_weight: float = 0.24
## Peso de los arbolitos.
@export var sapling_weight: float = 0.1
## Peso de las rocas con musgo.
@export var boulder_weight: float = 0.11
## Peso de los troncos caídos.
@export var log_weight: float = 0.05

@export_group("Tamaños")
## Largo mínimo de una fronda de helecho, en metros.
@export var fern_reach_min: float = 1.2
## Largo máximo de una fronda de helecho, en metros.
@export var fern_reach_max: float = 2.0
## Largo mínimo de la hoja de una oreja de elefante, en metros.
@export var leaf_length_min: float = 0.9
## Largo máximo de la hoja de una oreja de elefante, en metros.
@export var leaf_length_max: float = 1.6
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

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
var _plants: int = 0
var _faces: int = 0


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


# --- siembra -----------------------------------------------------------------------

## Siembra el anillo: puntos parejos por superficie, aceptados según la
## densidad a su distancia de la plaza y solo donde la planta cabe entera.
## Cada punto saca siempre los mismos números del RNG del nodo; su planta se
## arma con un RNG propio sembrado desde ahí.
func _plant(meshes: Array[LowPolyMesh]) -> void:
	var inner := maxf(inner_radius, 0.0)
	var outer := maxf(outer_radius, inner + 1.0)
	var most := maxf(maxf(density_near, density_far), 0.01)
	var tries := ceili(PI * (outer * outer - inner * inner) / 100.0 * most)
	var weights := PackedFloat32Array([fern_weight, broadleaf_weight, bush_weight,
			sapling_weight, boulder_weight, log_weight])
	var plant_rng := RandomNumberGenerator.new()
	for _attempt in tries:
		var reach := sqrt(lerpf(inner * inner, outer * outer, _rng.randf()))
		var angle := _rng.randf() * TAU
		var keep := _rng.randf() * most
		var kind := _pick(weights, _rng.randf())
		plant_rng.seed = _rng.randi()
		var depth := reach - inner
		if keep > density_far + (density_near - density_far) * exp(-depth / maxf(near_band, 0.1)):
			continue
		var xz := Vector2(cos(angle), sin(angle)) * reach
		var room := _room(xz)
		if room <= 0.0 or kind < 0:
			continue
		var grow := lerpf(1.0, far_scale, clampf(depth / (outer - inner), 0.0, 1.0))
		var mesh := meshes[_sector_of(angle)]
		var before := mesh.face_count()
		_grow(mesh, plant_rng, kind, xz, grow, room)
		if mesh.face_count() > before:
			_plants += 1
			_faces += mesh.face_count() - before
		if _faces + PLANT_FACES_MAX > max_triangles:
			return


## Arma una planta de tipo `kind` con el pie en `xz`, `grow` veces más grande
## que lo normal y sin abrirse más de `room` metros.
func _grow(mesh: LowPolyMesh, rng: RandomNumberGenerator, kind: int, xz: Vector2, grow: float,
		room: float) -> void:
	var foot := Vector3(xz.x, _ground(xz), xz.y)
	match kind:
		Kind.FERN:
			_fern(mesh, rng, foot, grow, room)
		Kind.BROADLEAF:
			_broadleaf(mesh, rng, foot, grow, room)
		Kind.BUSH:
			_bush(mesh, rng, foot, grow, room)
		Kind.SAPLING:
			_sapling(mesh, rng, foot, grow, room)
		Kind.BOULDER:
			_boulder(mesh, rng, foot, grow, room)
		Kind.LOG:
			_log(mesh, rng, xz, grow)


# --- plantas -----------------------------------------------------------------------

## Un helecho grande: un abanico de 6 a 9 frondas que se arquean desde el pie.
func _fern(mesh: LowPolyMesh, rng: RandomNumberGenerator, foot: Vector3, grow: float,
		room: float) -> void:
	var reach := minf(rng.randf_range(fern_reach_min, fern_reach_max) * grow, room)
	if reach < fern_reach_min * 0.6:
		return
	var fronds := rng.randi_range(6, 9)
	var turn := rng.randf() * TAU
	var tone := fern_color.lerp(fern_bright_color, rng.randf())
	for index in fronds:
		var angle := turn + TAU * (float(index) + rng.randf_range(-0.2, 0.2)) / float(fronds)
		var length := reach * rng.randf_range(0.75, 1.0)
		JungleParts.frond(mesh, foot + Vector3.UP * 0.05, Vector3(cos(angle), 0.0, sin(angle)),
				length, length * 0.38, length * rng.randf_range(0.45, 0.75), tone)


## Una oreja de elefante: tres a cinco hojas grandes en forma de corazón, cada
## una en la punta de un tallo largo, abiertas hacia afuera e inclinadas.
func _broadleaf(mesh: LowPolyMesh, rng: RandomNumberGenerator, foot: Vector3, grow: float,
		room: float) -> void:
	var size := rng.randf_range(leaf_length_min, leaf_length_max) * grow
	var leaves := rng.randi_range(3, 5)
	var turn := rng.randf() * TAU
	var tone := broadleaf_color.lerp(broadleaf_bright_color, rng.randf())
	for index in leaves:
		var angle := turn + TAU * (float(index) + rng.randf_range(-0.25, 0.25)) / float(leaves)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var top := foot + (out * rng.randf_range(0.25, 0.55) + Vector3.UP).normalized() \
				* size * rng.randf_range(0.7, 1.1)
		var droop := rng.randf_range(0.2, 0.5)
		if Vector2(top.x - foot.x, top.z - foot.z).length() + size > room:
			continue
		JungleParts.tube(mesh, rng, PackedVector3Array([foot, top]),
				PackedFloat32Array([0.05 * grow, 0.03 * grow]), 3, tone.lightened(0.2))
		_heart(mesh, top, out, size, droop, tone)


## La hoja de una oreja de elefante: un corazón de `size` metros que sale de
## `top` hacia `out`, caído `droop` radianes, con el revés más oscuro.
func _heart(mesh: LowPolyMesh, top: Vector3, out: Vector3, size: float, droop: float,
		tone: Color) -> void:
	var along := (out * cos(droop) + Vector3.DOWN * sin(droop)) * size
	var across := Vector3(-out.z, 0.0, out.x) * size
	var face := across.cross(along).normalized()
	if face.y < 0.0:
		face = -face
	var middle := top + along * 0.38 + face * size * 0.06
	var rim := PackedVector3Array()
	for point: Vector2 in HEART:
		rim.append(top + along * point.x + across * point.y)
	var back := tone.darkened(HEART_BACK_SHADE)
	for index in rim.size():
		var next := (index + 1) % rim.size()
		mesh.triangle(middle, rim[index], rim[next], tone, middle - face)
		mesh.triangle(middle, rim[index], rim[next], back, middle + face)


## Un arbusto: dos o tres bultos de hojas apretados.
func _bush(mesh: LowPolyMesh, rng: RandomNumberGenerator, foot: Vector3, grow: float,
		room: float) -> void:
	var radius := minf(rng.randf_range(bush_radius_min, bush_radius_max) * grow, room / 1.6)
	if radius < bush_radius_min * 0.5:
		return
	var tone := bush_color.lerp(bush_bright_color, rng.randf())
	mesh.blob(foot + Vector3.UP * radius * 0.55, Vector3(radius, radius * 0.8, radius), tone,
			6, 4, 0.2)
	for _lump in rng.randi_range(1, 2):
		var around := rng.randf() * TAU
		var size := radius * rng.randf_range(0.55, 0.75)
		mesh.blob(foot + Vector3(cos(around), 0.0, sin(around)) * radius * 0.6
				+ Vector3.UP * size * 0.5, Vector3(size, size * 0.75, size), tone.darkened(0.1),
				5, 3, 0.2)


## Un arbolito: un tallo fino apenas torcido y dos o tres copas chicas arriba.
func _sapling(mesh: LowPolyMesh, rng: RandomNumberGenerator, foot: Vector3, grow: float,
		room: float) -> void:
	var tall := rng.randf_range(sapling_height_min, sapling_height_max) * grow
	var crown := minf(tall * rng.randf_range(0.2, 0.28), room / 1.7)
	if crown < 0.6:
		return
	var lean := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * tall * 0.05
	var top := foot + Vector3.UP * tall + lean
	var girth := 0.07 + tall * 0.012
	JungleParts.tube(mesh, rng, PackedVector3Array([foot + Vector3.DOWN * 0.3,
			foot + Vector3.UP * tall * 0.5 + lean * 0.25, top]),
			PackedFloat32Array([girth, girth * 0.8, girth * 0.55]), 5, stem_color)
	var tone := bush_color.lerp(bush_bright_color, rng.randf())
	mesh.blob(top, Vector3(crown, crown * 0.6, crown), tone, 7, 4, 0.2)
	for _lump in rng.randi_range(1, 2):
		var around := rng.randf() * TAU
		var size := crown * rng.randf_range(0.5, 0.7)
		mesh.blob(top + Vector3(cos(around), -0.35, sin(around)) * crown * 0.6,
				Vector3(size, size * 0.6, size), tone.darkened(0.08), 6, 3, 0.2)


## Una roca con musgo arriba, hundida un poco en el suelo.
func _boulder(mesh: LowPolyMesh, rng: RandomNumberGenerator, foot: Vector3, grow: float,
		room: float) -> void:
	var radius := minf(rng.randf_range(boulder_radius_min, boulder_radius_max) * grow, room / 1.4)
	if radius < boulder_radius_min * 0.6:
		return
	var tall := radius * rng.randf_range(0.55, 0.85)
	JungleParts.rock(mesh, rng, foot + Vector3.UP * tall * 0.35,
			Vector3(radius, tall, radius * rng.randf_range(0.75, 1.15)), stone_color, moss_color,
			0.25, 7, 4, 0.2)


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
