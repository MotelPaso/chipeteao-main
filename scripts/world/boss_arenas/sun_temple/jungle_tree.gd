class_name JungleTree
extends Node3D
## Un ÁRBOL GIGANTE de la selva del Templo del sol, una ceiba: raíces
## tabulares que se abren al pie como aletas, un tronco recto y grueso, unas
## pocas ramas grandes cerca de la punta y una copa ancha y chata en capas,
## con lianas que cuelgan de las ramas y bromelias pegadas al tronco. Todo
## sale de `shape_seed`: la misma semilla da el mismo árbol. Las raíces y el
## pie del tronco bajan hasta el suelo del Terrain, así una loma no los deja
## en el aire.
##
## Es decorado: una sola malla (LowPolyMesh, color de vértice) que proyecta
## sombra y no tiene colisión, por eso va fuera del claro de pelea. Arde con
## el infierno de Mythos: las hojas y el musgo se encienden, la corteza se
## carboniza.

const JungleParts := preload("res://scripts/world/boss_arenas/sun_temple/jungle_parts.gd")

## Lados del tronco, de cada rama grande, de cada rama chica y de cada liana.
const TRUNK_SIDES: int = 10
const BRANCH_SIDES: int = 6
const TWIG_SIDES: int = 4
const VINE_SIDES: int = 4
## El tronco de abajo arriba: (altura en fracción del árbol, radio en
## fracción de trunk_radius). Se ensancha al pie y se afina hacia la copa.
const TRUNK: Array[Vector2] = [Vector2(0.0, 1.3), Vector2(0.04, 1.14), Vector2(0.1, 1.0),
		Vector2(0.32, 0.93), Vector2(0.55, 0.86), Vector2(0.72, 0.8), Vector2(0.93, 0.62)]
## Cuánto se ondulan los anillos del tronco (0-1 de su radio).
const TRUNK_WOBBLE: float = 0.06
## Secciones de cada raíz tabular, del tronco a la punta (0-1).
const ROOT_STEPS: Array[float] = [0.0, 0.2, 0.42, 0.68, 1.0]
## Metros que las raíces y el pie del tronco se hunden bajo el suelo.
const SINK: float = 0.6
## Bultos al sol sobre la masa de lo alto de la copa.
const CROWN_CAPS: int = 4
## Bultos alrededor del lóbulo de la punta de cada rama.
const LOBE_SATELLITES: int = 3
## Bultos de la capa de abajo de la copa, en sombra.
const UNDER_LAYER: int = 6
## Tramos de cada liana, y metros sobre el suelo hasta donde baja como mucho.
const VINE_SEGMENTS: int = 5
const VINE_CLEARANCE: float = 2.5
## Hojas de una bromelia, como mínimo y como máximo.
const ROSETTE_MIN: int = 6
const ROSETTE_MAX: int = 8
## Metros bajo la punta de cada rama de donde cuelga una liana de JungleLianas.
const ANCHOR_DROP: float = 0.6

@export_group("Forma")
## Alto del árbol hasta lo más alto de la copa, en metros.
@export var height: float = 38.0
## Radio del tronco sobre las raíces, en metros (1.75 = un tronco de 3.5 m de ancho).
@export var trunk_radius: float = 1.75
## Ancho de la copa de lado a lado, en metros.
@export var canopy_spread: float = 18.0
## Semilla de la forma: la misma semilla da el mismo árbol.
@export var shape_seed: int = 0

@export_group("Raíces y ramas")
## Raíces tabulares (aletas) al pie del tronco.
@export_range(3, 8) var root_count: int = 5
## Hasta qué altura del tronco suben las raíces, en metros.
@export var root_height: float = 5.0
## Cuánto se alejan las raíces del tronco, en metros.
@export var root_reach: float = 6.0
## Ramas grandes que salen cerca de la punta y sostienen la copa.
@export_range(2, 7) var branch_count: int = 4

@export_group("Lianas y bromelias")
## Lianas que cuelgan de las ramas.
@export_range(0, 30) var vine_count: int = 10
## Largo mínimo de una liana, en metros.
@export var vine_length_min: float = 5.0
## Largo máximo de una liana, en metros.
@export var vine_length_max: float = 15.0
## Matas de bromelias pegadas al tronco y a las ramas.
@export_range(0, 30) var epiphyte_count: int = 8
## Fracción de las bromelias que tienen flor (0-1).
@export_range(0.0, 1.0) var bloom_chance: float = 0.4

@export_group("Colores")
## Corteza del tronco y de las ramas.
@export var bark_color: Color = Color(0.52, 0.48, 0.42)
## Corteza de las raíces y del pie del tronco, más oscura y húmeda.
@export var bark_dark_color: Color = Color(0.38, 0.33, 0.27)
## Musgo sobre la corteza.
@export var moss_color: Color = Color(0.32, 0.5, 0.17)
## Cuánto musgo hay en las raíces y el pie del tronco (0-1); hacia arriba hay cada vez menos.
@export_range(0.0, 1.0) var moss_amount: float = 0.45
## Hojas de la capa de abajo de la copa, en sombra.
@export var leaf_dark_color: Color = Color(0.13, 0.35, 0.1)
## Hojas del medio de la copa.
@export var leaf_mid_color: Color = Color(0.2, 0.46, 0.13)
## Hojas al sol, arriba de la copa.
@export var leaf_bright_color: Color = Color(0.38, 0.6, 0.2)
## Lianas.
@export var vine_color: Color = Color(0.26, 0.36, 0.14)
## Flor de las bromelias.
@export var bloom_color: Color = Color(0.86, 0.3, 0.32)

var _rng := RandomNumberGenerator.new()
var _terrain: Terrain = null
## Cuánto se corre la punta del eje del tronco respecto del pie, en metros.
var _lean := Vector3.ZERO
## Puntas de las ramas, en el espacio de este nodo (ver crown_anchors).
var _anchors := PackedVector3Array()
## La línea de cada rama (grande o chica), de donde cuelgan las lianas y donde
## se apoyan las bromelias.
var _limbs: Array[PackedVector3Array] = []
var _faces: int = 0


func _ready() -> void:
	_rng.seed = shape_seed
	_terrain = JungleParts.terrain_of(self)
	var mesh := LowPolyMesh.new(shape_seed)
	var turn := _rng.randf() * TAU
	_lean = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)) * height * 0.012
	_build_roots(mesh, turn)
	_build_trunk(mesh, turn)
	var tips := _build_branches(mesh, turn)
	_build_canopy(mesh, tips)
	_build_vines(mesh)
	_build_epiphytes(mesh)
	_faces = mesh.face_count()
	var view := mesh.instance("Tree")
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(view)
	TempleKit.dress_jungle(self)


## Puntos bajo las puntas de las ramas, en coordenadas de mundo: de ahí
## pueden colgar las lianas de JungleLianas. Válidos después de _ready.
func crown_anchors() -> PackedVector3Array:
	var out := PackedVector3Array()
	for point: Vector3 in _anchors:
		out.append(to_global(point))
	return out


## Triángulos del árbol (para medir su costo).
func triangle_count() -> int:
	return _faces


# --- partes del árbol --------------------------------------------------------------

## Las raíces tabulares: aletas altas y finas que salen del tronco y bajan
## curvas hasta el suelo, ondulando un poco hacia un costado. Cada sección es
## un trapecio (ancho abajo, angosto arriba) que llega hasta bajo el suelo.
func _build_roots(mesh: LowPolyMesh, turn: float) -> void:
	var girth := trunk_radius / 1.75
	for root in root_count:
		var angle := turn + TAU * (float(root) + _rng.randf_range(-0.18, 0.18)) / float(root_count)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x)
		var reach := root_reach * _rng.randf_range(0.75, 1.15)
		var rise := root_height * _rng.randf_range(0.8, 1.15)
		var sway := _rng.randf_range(-0.7, 0.7)
		var sections: Array[PackedVector3Array] = []
		for step: float in ROOT_STEPS:
			var center := out * (trunk_radius * 0.6 + (reach + trunk_radius * 0.4) * step) \
					+ side * sway * sin(step * PI)
			var ground := JungleParts.ground_y(self, _terrain, center)
			var low := Vector3.UP * (ground - SINK)
			var high := Vector3.UP * (ground + rise * pow(1.0 - step, 1.7) + 0.3)
			var half := lerpf(0.42, 0.12, step) * girth
			sections.append(PackedVector3Array([center + side * half + low,
					center - side * half + low, center - side * half * 0.45 + high,
					center + side * half * 0.45 + high]))
		_fin(mesh, sections)


## Una aleta de raíz a partir de sus secciones: los costados de corteza oscura
## y el lomo con más musgo; la base queda bajo el suelo y la punta se tapa.
func _fin(mesh: LowPolyMesh, sections: Array[PackedVector3Array]) -> void:
	for index in range(1, sections.size()):
		var back := sections[index - 1]
		var ahead := sections[index]
		var inside := Vector3.ZERO
		for corner in 4:
			inside += back[corner] + ahead[corner]
		inside /= 8.0
		# Costados (1-2 y 3-0) y lomo (2-3).
		for face: Vector2i in [Vector2i(1, 2), Vector2i(3, 0), Vector2i(2, 3)]:
			var mossy := moss_amount * (0.9 if face == Vector2i(2, 3) else 0.35)
			var tone := moss_color if _rng.randf() < mossy else bark_dark_color
			mesh.plate(back[face.x], back[face.y], ahead[face.y], ahead[face.x], tone, inside)
	var tip := sections[sections.size() - 1]
	var before := sections[sections.size() - 2]
	mesh.plate(tip[0], tip[1], tip[2], tip[3], bark_dark_color,
			(before[0] + before[1] + before[2] + before[3]) * 0.25)


## El tronco: anillos de TRUNK_SIDES lados, cada vez más finos, con parches de
## musgo que abundan en el pie y escasean hacia la copa.
func _build_trunk(mesh: LowPolyMesh, turn: float) -> void:
	var foot := _foot_y() - SINK
	var lower := PackedVector3Array()
	for step in TRUNK.size():
		var center := _axis(TRUNK[step].x)
		if step == 0:
			center.y = minf(center.y, foot)
		var upper := mesh.ring(center, trunk_radius * TRUNK[step].y, TRUNK_SIDES, turn,
				TRUNK_WOBBLE)
		if step > 0:
			var mossy := moss_amount * pow(1.0 - TRUNK[step - 1].x, 3.0)
			_patchy_band(mesh, lower, upper, bark_dark_color if step == 1 else bark_color, mossy)
		lower = upper


## Las caras entre dos anillos del tronco: cada una de `bark` o, con
## probabilidad `mossy`, de musgo.
func _patchy_band(mesh: LowPolyMesh, lower: PackedVector3Array, upper: PackedVector3Array,
		bark: Color, mossy: float) -> void:
	var inside := Vector3.ZERO
	for index in lower.size():
		inside += lower[index] + upper[index]
	inside /= float(lower.size() * 2)
	for index in lower.size():
		var next := (index + 1) % lower.size()
		var tone := moss_color if _rng.randf() < mossy else bark
		mesh.plate(lower[index], lower[next], upper[next], upper[index], tone, inside)


## Las ramas grandes: salen del tronco cerca de la punta, se abren casi
## horizontales y suben hacia la copa; la mayoría echa una rama chica.
## Devuelve dónde termina cada rama (grande o chica): ahí van los lóbulos.
func _build_branches(mesh: LowPolyMesh, turn: float) -> PackedVector3Array:
	var tips := PackedVector3Array()
	var spread := canopy_spread * 0.5
	var ceiling := height - spread * 0.3
	for branch in branch_count:
		var angle := turn + TAU * (float(branch) + 0.5 + _rng.randf_range(-0.2, 0.2)) \
				/ float(branch_count)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var start := _axis(_rng.randf_range(0.64, 0.8))
		var reach := spread * _rng.randf_range(0.55, 0.8)
		var climb := _rng.randf_range(0.25, 0.6)
		var bend := start + (out + Vector3.UP * climb).normalized() * reach * 0.55
		var tip := bend + (out + Vector3.UP * (climb + 0.45)).normalized() * reach * 0.5
		tip.y = minf(tip.y, ceiling)
		var girth := trunk_radius * _rng.randf_range(0.3, 0.4)
		var limb := PackedVector3Array([start, bend, tip])
		JungleParts.tube(mesh, _rng, limb, PackedFloat32Array([girth, girth * 0.7, girth * 0.42]),
				BRANCH_SIDES, bark_color, moss_color, moss_amount * 0.3)
		_limbs.append(limb)
		tips.append(tip)
		if _rng.randf() < 0.7:
			var swing := _rng.randf_range(0.6, 0.9) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var fork := out.rotated(Vector3.UP, swing)
			var twig := bend + (fork + Vector3.UP * (climb + 0.3)).normalized() * reach * 0.5
			twig.y = minf(twig.y, ceiling)
			var sprig := PackedVector3Array([bend, twig])
			JungleParts.tube(mesh, _rng, sprig, PackedFloat32Array([girth * 0.55, girth * 0.3]),
					TWIG_SIDES, bark_color)
			_limbs.append(sprig)
			tips.append(twig)
	for tip: Vector3 in tips:
		_anchors.append(tip + Vector3.DOWN * ANCHOR_DROP)
	return tips


## La copa en capas: una masa chata en lo alto del tronco con bultos al sol
## encima, un lóbulo con satélites en la punta de cada rama y una capa de
## abajo en sombra. Cada bulto es una esfera aplastada (LowPolyMesh.blob).
func _build_canopy(mesh: LowPolyMesh, tips: PackedVector3Array) -> void:
	var spread := canopy_spread * 0.5
	var crown := _axis(1.0) + Vector3.DOWN * spread * 0.22
	mesh.blob(crown, Vector3(spread * 0.55, spread * 0.2, spread * 0.55), leaf_mid_color,
			12, 6, 0.16)
	for cap in CROWN_CAPS:
		var around := TAU * (float(cap) + _rng.randf_range(-0.3, 0.3)) / float(CROWN_CAPS)
		var size := spread * _rng.randf_range(0.24, 0.32)
		var offset := Vector3(cos(around), 0.0, sin(around)) * spread * _rng.randf_range(0.2, 0.45)
		mesh.blob(crown + offset + Vector3.UP * spread * 0.12, Vector3(size, size * 0.42, size),
				leaf_bright_color, 9, 4, 0.2)
	for tip: Vector3 in tips:
		var lobe := spread * _rng.randf_range(0.36, 0.48)
		mesh.blob(tip + Vector3.UP * lobe * 0.25, Vector3(lobe, lobe * 0.36, lobe), _leaf_tone(),
				12, 5, 0.18)
		for _satellite in LOBE_SATELLITES:
			var around := _rng.randf() * TAU
			var offset := Vector3(cos(around), 0.0, sin(around)) * lobe \
					* _rng.randf_range(0.5, 0.85)
			var size := lobe * _rng.randf_range(0.45, 0.65)
			mesh.blob(tip + offset + Vector3.UP * lobe * _rng.randf_range(-0.15, 0.3),
					Vector3(size, size * 0.42, size), _leaf_tone(), 9, 4, 0.2)
	for under in UNDER_LAYER:
		var around := TAU * (float(under) + _rng.randf_range(-0.3, 0.3)) / float(UNDER_LAYER)
		var size := spread * _rng.randf_range(0.22, 0.3)
		var offset := Vector3(cos(around), 0.0, sin(around)) * spread * _rng.randf_range(0.3, 0.6)
		mesh.blob(_axis(_rng.randf_range(0.66, 0.74)) + offset, Vector3(size, size * 0.38, size),
				leaf_dark_color, 9, 4, 0.2)


## Lianas que cuelgan de las ramas: tubos finos que bajan con una curva suave
## y hojas a lo largo, sin llegar al suelo.
func _build_vines(mesh: LowPolyMesh) -> void:
	if _limbs.is_empty():
		return
	for _vine in vine_count:
		var start := _on_limb(_rng.randf_range(0.35, 1.0)) + Vector3.DOWN * 0.3
		var lowest := JungleParts.ground_y(self, _terrain, start) + VINE_CLEARANCE
		var drop := minf(_rng.randf_range(vine_length_min, vine_length_max), start.y - lowest)
		if drop < 1.0:
			continue
		var drift := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)) * 0.8
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step in VINE_SEGMENTS + 1:
			var t := float(step) / float(VINE_SEGMENTS)
			path.append(start + Vector3.DOWN * drop * t + drift * sin(t * PI * 0.9))
			radii.append(lerpf(0.09, 0.06, t))
		JungleParts.tube(mesh, _rng, path, radii, VINE_SIDES, vine_color)
		for step in range(1, path.size()):
			if _rng.randf() < 0.6:
				var around := _rng.randf() * TAU
				var hang := Vector3(cos(around), -0.5, sin(around)).normalized()
				JungleParts.leaf(mesh, path[step], path[step] + hang * 0.7, Vector3.UP, 0.34,
						leaf_mid_color)


## Bromelias pegadas al tronco y a las ramas: una roseta de hojas que se abre
## hacia afuera y arriba, a veces con una flor en el centro.
func _build_epiphytes(mesh: LowPolyMesh) -> void:
	for _clump in epiphyte_count:
		var spot := Vector3.ZERO
		var out := Vector3.RIGHT
		if _limbs.is_empty() or _rng.randf() < 0.65:
			var around := _rng.randf() * TAU
			out = Vector3(cos(around), 0.0, sin(around))
			spot = _axis(_rng.randf_range(0.15, 0.6)) + out * trunk_radius * 0.88
		else:
			spot = _on_limb(_rng.randf_range(0.3, 0.7)) + Vector3.UP * 0.3
			var flat := Vector3(spot.x, 0.0, spot.z)
			out = flat.normalized() if flat.length_squared() > 0.01 else Vector3.RIGHT
		_rosette(mesh, spot, out)


## Una roseta de hojas con el pie en `spot`, abierta en abanico hacia `out` y
## arriba.
func _rosette(mesh: LowPolyMesh, spot: Vector3, out: Vector3) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var leaves := _rng.randi_range(ROSETTE_MIN, ROSETTE_MAX)
	var reach := _rng.randf_range(0.8, 1.3)
	var tone := leaf_bright_color if _rng.randf() < 0.5 else leaf_mid_color
	for index in leaves:
		var angle := PI * (float(index) + 0.5) / float(leaves)
		var aim := (out * 0.55 + side * cos(angle)
				+ Vector3.UP * (sin(angle) * 0.9 + 0.2)).normalized()
		var face := Vector3.UP - aim * aim.y
		if face.length_squared() < 0.01:
			face = out
		JungleParts.leaf(mesh, spot, spot + aim * reach, face, reach * 0.24, tone)
	if _rng.randf() < bloom_chance:
		mesh.blob(spot + out * 0.15 + Vector3.UP * 0.25, Vector3.ONE * 0.22, bloom_color,
				5, 3, 0.15)


# --- ayudas ------------------------------------------------------------------------

## Un punto del eje del tronco a la fracción `at` de su alto. El tronco se
## inclina apenas (_lean): ninguno queda a plomo.
func _axis(at: float) -> Vector3:
	return Vector3.UP * at * height + _lean * at


## Un punto de una rama al azar, a la fracción `at` de su largo (0 = donde
## nace, 1 = la punta).
func _on_limb(at: float) -> Vector3:
	var limb := _limbs[_rng.randi() % _limbs.size()]
	var along := clampf(at, 0.0, 1.0) * float(limb.size() - 1)
	var index := mini(int(along), limb.size() - 2)
	return limb[index].lerp(limb[index + 1], along - float(index))


## La altura más baja del suelo alrededor del pie del tronco.
func _foot_y() -> float:
	var lowest := JungleParts.ground_y(self, _terrain, Vector3.ZERO)
	for spoke in 6:
		var angle := TAU * float(spoke) / 6.0
		var around := Vector3(cos(angle), 0.0, sin(angle)) * trunk_radius * 1.4
		lowest = minf(lowest, JungleParts.ground_y(self, _terrain, around))
	return lowest


## Uno de los tres verdes de la copa, al azar (el del medio sale más seguido).
func _leaf_tone() -> Color:
	var roll := _rng.randf()
	if roll < 0.3:
		return leaf_dark_color
	return leaf_mid_color if roll < 0.75 else leaf_bright_color
